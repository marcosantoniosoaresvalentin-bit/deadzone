## ILHA DE PASSEIO (Treinamento > Ilha de Passeio): quem está passeando na ilha ao mesmo tempo se vê andando,
## sentado nos bancos e conversando.
##  - cada aparelho manda o próprio estado (posição, animação, roupa, nome) 5 vezes por segundo;
##  - as mensagens do chat vão num tópico separado e aparecem num balão em cima da cabeça de quem escreveu;
##  - a ilha é dividida em salas de até ROOM_MAX pessoas: quem chega entra na primeira que ainda tem lugar
##    (com muita gente o celular não precisa receber todo mundo);
##  - no máximo SHOW pessoas (as mais perto) aparecem andando na ilha.
## Sem dado pessoal: nome do jogo, ID do jogo e o que aparece na ilha.
extends Node

const MQTT := preload("res://scripts/mqtt.gd")
const Q := "dz3d/g1/passeio/v1/"
const ROOM_MAX := 30
const ROOMS := 20
const SHOW := 24
const MSG_MAX := 80

var mq
var me := ""
var lead := ""                  # (a ilha do BR pinta o nome do parceiro de equipe; aqui não tem equipe)
var room := 0
var get_state: Callable         # () -> {x, y, z, r, a} do meu personagem
var on_chat: Callable           # (id, texto) alguém escreveu
var on_go: Callable             # (não usado: o passeio não vira partida)
var players := {}               # id -> {st, last}
var _st_t := 0.0
var _vis_t := 0.0
var _vis: Array = []
var _room_t := 0.0
var _gone := false

func start() -> void:
	me = String(Game.profile.id)
	mq = MQTT.new()
	mq.will_topic = _k("s/") + me             # caiu a conexão: os outros tiram o boneco na hora
	mq.will_msg = ""
	mq.on_message = _rx
	mq.on_connected = func(): mq.subscribe(_k("#"))
	add_child(mq)
	mq.start("dzp_" + me + "_" + str(randi() % 100000))

func _k(s: String) -> String:
	return Q + "r%d/" % room + s

## manda uma mensagem do chat (o balão aparece em cima da minha cabeça para todos da sala)
func send_chat(txt: String) -> String:
	txt = txt.strip_edges().replace("\n", " ").substr(0, MSG_MAX)
	if txt == "":
		return ""
	if mq and mq.connected:
		mq.publish(_k("c/") + me, {"t": txt})
	return txt

## jogadores que aparecem na ilha: os mais perto de mim (até SHOW)
func visible_ids() -> Array:
	return _vis.filter(func(id): return players.has(id))      # quem saiu some na hora, antes da próxima escolha

func stop() -> void:
	_gone = true
	if mq:
		if mq.connected:
			mq.publish(_k("s/") + me, {})
		mq.close()
		mq.on_connected = Callable()
		mq.on_message = Callable()
		mq.queue_free()
		mq = null

func _exit_tree() -> void:
	if not _gone:
		stop()

func _rx(topic: String, d: Dictionary) -> void:
	var pre := _k("")
	if not topic.begins_with(pre):
		return
	var k := topic.substr(pre.length())
	if k.begins_with("s/"):
		var id := k.substr(2)
		if id == me:
			return
		if d.is_empty():
			players.erase(id)
		else:
			players[id] = {"st": d, "last": Time.get_ticks_msec()}
	elif k.begins_with("c/"):
		var id := k.substr(2)
		var txt := String(d.get("t", "")).strip_edges().substr(0, MSG_MAX)
		if id != me and txt != "" and on_chat.is_valid():
			on_chat.call(id, txt)

func _process(dt: float) -> void:
	if _gone or mq == null or not mq.connected:
		return
	_st_t += dt
	if _st_t >= 0.2:
		_st_t = 0.0
		_send_state()
	var ms := Time.get_ticks_msec()
	for id in players.keys():
		if ms - int(players[id].last) > 6000:
			players.erase(id)
	# sala cheia logo que cheguei: vai para a próxima
	_room_t += dt
	if _room_t > 2.5 and _room_t < 9.0 and players.size() >= ROOM_MAX and room < ROOMS - 1:
		mq.publish(_k("s/") + me, {})
		mq.unsubscribe(_k("#"))
		room += 1
		players.clear()
		_vis = []
		_room_t = 0.0
		mq.subscribe(_k("#"))
	_vis_t -= dt
	if _vis_t <= 0.0:
		_vis_t = 0.5
		_pick_visible()

func _send_state() -> void:
	var st: Dictionary = get_state.call() if get_state.is_valid() else {}
	var OF = load("res://scripts/outfit.gd")
	st["n"] = String(Game.profile.name)
	st["c"] = DZChar.mine()
	st["o"] = OF.equipped()
	st["pa"] = OF.equipped("pants")
	st["sh"] = OF.equipped("shoes")
	st["ac"] = OF.acc_code()
	mq.publish(_k("s/") + me, st)

func _pick_visible() -> void:
	var st: Dictionary = get_state.call() if get_state.is_valid() else {}
	var my := Vector3(float(st.get("x", 0)), float(st.get("y", 0)), float(st.get("z", 0)))
	var ids := []
	for id in players:
		var s: Dictionary = players[id].st
		if s.has("x"):
			ids.append([my.distance_squared_to(Vector3(float(s.x), float(s.y), float(s.z))), id])
	ids.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	_vis = []
	for i in mini(ids.size(), SHOW):
		_vis.append(String(ids[i][1]))
