## BUSCA DE JOGADORES NA ILHA DE ESPERA (Battle Royale): junta numa mesma partida as equipes de verdade que
## estão esperando ao mesmo tempo no mesmo modo (Solo/Dupla/Trio/Squad, Ranqueada ou Normal).
##  - cada aparelho manda o próprio estado na ilha (posição, animação, roupa) para os outros se verem;
##  - o dono de cada equipe (ou quem está sozinho) procura uma "sala" aberta: entra na mais antiga que ainda
##    cabe a equipe; sem nenhuma, cria a sua. Quem criou a sala é o dono dela: aceita as equipes que chegam,
##    e cada chegada dá mais um pouco de tempo (até um limite); sala cheia começa logo;
##  - acabou o tempo: o dono monta a partida (semente, todos os jogadores e a equipe de cada um) e manda para
##    todos da sala. Quem faltar para os 100 vira bot (main.gd);
##  - sem internet: espera o tempo normal e começa só com a própria equipe (como antes).
## Sem dado pessoal: nome do jogo, ID do jogo e o que aparece na ilha.
extends Node

const MQTT := preload("res://scripts/mqtt.gd")
const Q := "dz3d/g1/esp/v1/"
const WAIT0 := 25.0          # tempo da sala quando é criada (segundos)
const EXT := 10.0            # cada equipe que chega garante pelo menos isso de tempo
const MAXW := 60.0           # nenhuma sala espera mais que isso desde que foi criada
const LOCK := 4.0            # nos últimos segundos a sala não aceita mais ninguém
const MAX_P := 100

var mq
var me := ""
var key := ""
var team: Array = []          # minha equipe (o primeiro é o dono)
var lead := ""                # dono da minha equipe
var is_lead := false
var tsize := 1
var on_go: Callable           # (info) começou: vai para a partida
var get_state: Callable       # () -> {x, y, z, r, a} do meu personagem
var players := {}             # id -> {st, last} dos outros na ilha
var rooms := {}               # dono -> sala (com "seen")
var room_owner := ""          # sala em que a minha equipe está
var my_room := {}             # minha sala (quando eu sou o dono)
var _t0 := 0.0
var _st_t := 0.0
var _room_t := 0.0
var _join_t := 0.0
var _go_sent := 0
var _go_info := {}
var _gone := false
var _solo_dl := 0.0           # sem internet: quando começa
var _moving := false

func start(team_ids: Array, team_lead: String, team_size: int) -> void:
	me = String(Game.profile.id)
	team = team_ids.duplicate()
	lead = team_lead
	is_lead = lead == me
	tsize = maxi(1, team_size)
	key = Q + "br_%s_%s/" % [String(Game.sel.get("team", "solo")), "r" if bool(Game.sel.get("ranked", true)) else "n"]
	_t0 = _now()
	_solo_dl = _t0 + WAIT0
	mq = MQTT.new()
	mq.on_message = _rx
	mq.on_connected = func(): mq.subscribe(key + "#")
	add_child(mq)
	mq.start("dze_" + me + "_" + str(randi() % 100000))

static func _now() -> float:
	return Time.get_unix_time_from_system()

## quanto falta para começar (segundos) e quantos jogadores na minha sala
func left() -> float:
	if _gone:
		return 0.0
	var r := _cur_room()
	if r.is_empty():
		return maxf(0.0, _solo_dl - _now())
	return maxf(0.0, float(r.dl) - _now())

func count() -> int:
	var r := _cur_room()
	if r.is_empty():
		return team.size()
	var n := 0
	for t in r.teams:
		n += (t as Array).size()
	return n

func _cur_room() -> Dictionary:
	if room_owner == me:
		return my_room
	if room_owner != "" and rooms.has(room_owner):
		return rooms[room_owner]
	return {}

## jogadores que eu vejo na ilha: os da minha sala (vão cair na mesma partida)
func visible_ids() -> Array:
	var r := _cur_room()
	var out := []
	if r.is_empty():
		for id in team:
			if String(id) != me and players.has(String(id)):
				out.append(String(id))
		return out
	for t in r.teams:
		for id in t:
			if String(id) != me and players.has(String(id)):
				out.append(String(id))
	return out

func stop() -> void:
	_gone = true
	if mq:
		if mq.connected:
			mq.publish(key + "s/" + me, {})
			if room_owner == me and not my_room.is_empty():
				var r := my_room.duplicate()
				r["x"] = true                         # sala fechada: quem estava nela procura outra
				mq.publish(key + "room/" + me, r)
		mq.close()
		mq.on_connected = Callable()
		mq.on_message = Callable()
		mq.queue_free()
		mq = null

## a ilha vai sair da tela: quem montou a partida continua mais um pouco (fora da cena) repetindo o aviso
## para ninguém da sala perder; os outros desligam já
func linger() -> void:
	if _go_sent > 0 and mq and mq.connected:
		var root := get_tree().root
		_moving = true
		get_parent().remove_child(self)
		root.add_child(self)
		_moving = false
		get_tree().create_timer(1.6).timeout.connect(func():
			stop()
			queue_free())
	else:
		stop()

func _exit_tree() -> void:
	if not _gone and not _moving:
		stop()

# ---------------- receber ----------------
func _rx(topic: String, d: Dictionary) -> void:
	var k := topic.substr(key.length())
	if k.begins_with("s/"):
		var id := k.substr(2)
		if id == me:
			return
		if d.is_empty():
			players.erase(id)
		else:
			players[id] = {"st": d, "last": Time.get_ticks_msec()}
	elif k.begins_with("room/"):
		var o := k.substr(5)
		if o == me:
			return
		if bool(d.get("x", false)) or d.is_empty():
			rooms.erase(o)
			if room_owner == o:
				room_owner = ""
			return
		d["seen"] = Time.get_ticks_msec()
		rooms[o] = d
		# a minha equipe entrou nesta sala
		if room_owner != o and _in_room(d, lead):
			if room_owner == me:
				_close_mine()
			room_owner = o
	elif k.begins_with("join/"):
		if k.substr(5) == me and room_owner == me:
			_accept(d)
	elif k.begins_with("go/"):
		var info: Dictionary = d.get("info", {})
		if (info.get("m", []) as Array).has(me):
			_go(info)

static func _in_room(r: Dictionary, id: String) -> bool:
	for t in r.get("teams", []):
		if (t as Array).has(id):
			return true
	return false

# ---------------- todo quadro ----------------
func _process(dt: float) -> void:
	if _gone:
		return
	var now := _now()
	# sem internet: começa sozinho (só a minha equipe) no tempo normal
	if mq == null or not mq.connected:
		if room_owner == "" and now >= _solo_dl + (0.0 if is_lead else 6.0):
			_go(_alone_info())
		return
	_st_t += dt
	if _st_t >= 0.2:
		_st_t = 0.0
		_send_state()
	# salas que pararam de dar notícia
	var ms := Time.get_ticks_msec()
	for o in rooms.keys():
		if ms - int(rooms[o].get("seen", 0)) > 5000:
			rooms.erase(o)
			if room_owner == o:
				room_owner = ""
	for id in players.keys():
		if ms - int(players[id].last) > 6000:
			players.erase(id)
	if not is_lead:
		# quem não é dono da equipe só segue: se o dono sumir, começa sozinho com a equipe no tempo normal
		if room_owner == "" and now >= _solo_dl + 8.0:
			_go(_alone_info())
		return
	if _go_sent > 0:
		_room_t += dt
		if _room_t >= 0.3 and _go_sent < 4:
			_room_t = 0.0
			_go_sent += 1
			mq.publish(key + "go/" + me, {"info": _go_info})
		return
	if room_owner == me:
		_owner_tick(dt, now)
	elif room_owner == "":
		_search(dt, now)
	else:
		# estou na sala de outro: se ela não começar no tempo dela (dono sumiu), procura de novo
		var r: Dictionary = rooms.get(room_owner, {})
		if not r.is_empty() and now > float(r.dl) + 8.0:
			rooms.erase(room_owner)
			room_owner = ""

func _send_state() -> void:
	var st: Dictionary = get_state.call() if get_state.is_valid() else {}
	var OF = load("res://scripts/outfit.gd")
	st["n"] = String(Game.profile.name)
	st["c"] = DZChar.mine()
	st["o"] = OF.equipped()
	st["pa"] = OF.equipped("pants")
	st["sh"] = OF.equipped("shoes")
	st["ac"] = OF.acc_code()
	st["L"] = lead
	mq.publish(key + "s/" + me, st)

## procurando sala: a mais antiga aberta onde a equipe cabe; sem nenhuma (depois de olhar um pouco), cria
func _search(dt: float, now: float) -> void:
	if now - _t0 < 1.5:
		return
	var best := ""
	var bc := INF
	for o in rooms:
		var r: Dictionary = rooms[o]
		if not _fits(r, now):
			continue
		var c := float(r.get("c", now))
		if c < bc or (c == bc and String(o) < best):
			bc = c
			best = String(o)
	if best != "":
		_join_t -= dt
		if _join_t <= 0.0:
			_join_t = 1.0
			mq.publish(key + "join/" + best, {"L": me, "m": team})
		return
	# ninguém: abre a minha sala
	my_room = {"o": me, "c": now, "dl": now + WAIT0, "teams": [team.duplicate()], "seed": randi() % 1000000,
		"max": MAX_P}
	room_owner = me
	_room_t = 1.0

func _fits(r: Dictionary, now: float) -> bool:
	if float(r.get("dl", 0)) - now < LOCK + 1.0:
		return false
	var n := 0
	for t in r.get("teams", []):
		n += (t as Array).size()
	return n + team.size() <= MAX_P

## dono da sala: publica a sala, junta com uma sala mais antiga se a minha só tem a minha equipe, e começa no fim
func _owner_tick(dt: float, now: float) -> void:
	# outra sala mais antiga aberta e eu sozinho na minha: fecho a minha e vou para lá
	if (my_room.teams as Array).size() == 1:
		for o in rooms:
			var r: Dictionary = rooms[o]
			var c := float(r.get("c", now))
			if _fits(r, now) and (c < float(my_room.c) or (c == float(my_room.c) and String(o) < me)):
				_close_mine()
				room_owner = ""
				_join_t = 0.0
				return
	if now >= float(my_room.dl):
		_start_match(now)
		return
	_room_t += dt
	if _room_t >= 1.0:
		_room_t = 0.0
		mq.publish(key + "room/" + me, my_room)

func _close_mine() -> void:
	if my_room.is_empty():
		return
	var r := my_room.duplicate()
	r["x"] = true
	if mq and mq.connected:
		mq.publish(key + "room/" + me, r)
	my_room = {}

func _accept(d: Dictionary) -> void:
	var now := _now()
	var L := String(d.get("L", ""))
	var m: Array = d.get("m", [L])
	if L == "" or m.is_empty() or now > float(my_room.dl) - LOCK:
		return
	if _in_room(my_room, L):
		mq.publish(key + "room/" + me, my_room)
		return
	var n := count()
	if n + m.size() > MAX_P:
		return
	(my_room.teams as Array).append(m.duplicate())
	# cada chegada garante um pouco mais de espera (até o limite); cheia: começa logo
	my_room.dl = minf(float(my_room.c) + MAXW, maxf(float(my_room.dl), now + EXT))
	if n + m.size() >= MAX_P:
		my_room.dl = minf(float(my_room.dl), now + LOCK)
	mq.publish(key + "room/" + me, my_room)

func _start_match(now: float) -> void:
	var ids := []
	var side := {}
	var ti := 0
	for t in my_room.teams:
		for id in t:
			ids.append(String(id))
			side[String(id)] = ti
		ti += 1
	_go_info = {"seed": int(my_room.seed), "tab": "br", "map": Game.sel.map, "team": Game.sel.team, "m": ids,
		"host": me, "t0": int(now) + 12, "side": side}
	_go_sent = 1
	_room_t = 0.0
	mq.publish(key + "go/" + me, {"info": _go_info})
	_go(_go_info)

## partida só com a minha equipe (ninguém mais / sem internet)
func _alone_info() -> Dictionary:
	var side := {}
	for id in team:
		side[String(id)] = 0
	var mi = Game.sel.get("match", {})
	var seed := int(mi.get("seed", randi() % 1000000)) if mi is Dictionary else randi() % 1000000
	return {"seed": seed, "tab": "br", "map": Game.sel.map, "team": Game.sel.team, "m": team.duplicate(),
		"host": lead, "t0": int(_now()) + 10, "side": side}

func _go(info: Dictionary) -> void:
	if _gone and _go_sent == 0:
		return
	if on_go.is_valid():
		var cb := on_go
		on_go = Callable()
		cb.call(info)
