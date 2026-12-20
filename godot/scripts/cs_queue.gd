## FILA DO CONTRA SQUAD ONLINE: o dono da equipe (ou quem está sozinho) procura outra equipe do mesmo
## tamanho (Trio ou Squad) que também esteja procurando, em qualquer rede (servidor MQTT público).
##  - cada um avisa "estou procurando" a cada segundo, com os membros da equipe;
##  - quando dois se veem, o de ID menor monta a partida (semente, lados, todos os membros) e manda ao outro;
##    o outro confirma e os dois começam juntos (cada dono leva a própria equipe, como no Battle Royale);
##  - quem já está combinando com alguém não aceita outro ao mesmo tempo (sem partida dupla).
## Sem dado pessoal: só o ID do jogo e os IDs da equipe.
extends Node

const MQTT := preload("res://scripts/mqtt.gd")
const Q := "dz3d/g1/q2/"   # q2: ilha recortada (0.99.183) — não mistura com versões antigas

var mq
var me := ""
var party: Array = []
var key := ""
var info0 := {}            # partida da minha equipe (semente, modo, mapa)
var on_match: Callable     # (info) achou adversário: começa
var seekers := {}          # id -> {m, last}
var pending := ""          # para quem mandei a proposta
var _pend_info := {}
var _pend_t := 0.0
var _t := 0.0
var done := false

func start(team_key: String, members: Array, base_info: Dictionary) -> void:
	me = String(Game.profile.id)
	party = members.duplicate()
	info0 = base_info.duplicate()
	key = Q + "sq_" + team_key + "/"
	mq = MQTT.new()
	mq.on_message = _rx
	mq.on_connected = func(): mq.subscribe(key + "#")
	add_child(mq)
	mq.start("dzq_" + me + "_" + str(randi() % 100000))

func stop() -> void:
	if mq:
		if mq.connected:
			mq.publish(key + "seek/" + me, {})
		mq.close()
		mq = null
	queue_free()

func _process(dt: float) -> void:
	if done or mq == null or not mq.connected:
		return
	var now := Time.get_ticks_msec()
	if pending != "":
		_pend_t += dt
		if _pend_t > 3.0:
			pending = ""                 # o outro não confirmou: volta a procurar
		return
	_t -= dt
	if _t <= 0.0:
		_t = 1.0
		mq.publish(key + "seek/" + me, {"id": me, "m": party})
	for id in seekers.keys():
		var e: Dictionary = seekers[id]
		if now - int(e.last) > 3000:
			seekers.erase(id)
			continue
		if String(id) > me:
			_propose(String(id), e.m)
			return

func _propose(id: String, their: Array) -> void:
	var sd := {}
	var all := []
	for m in party:
		sd[String(m)] = 0
		all.append(String(m))
	for m in their:
		if not sd.has(String(m)):
			sd[String(m)] = 1
			all.append(String(m))
	var info := info0.duplicate()
	info["seed"] = randi() % 1000000
	info["host"] = me
	info["m"] = all
	info["side"] = sd
	info["tab"] = "sq"
	info["t0"] = int(Time.get_unix_time_from_system()) + 2
	pending = id
	_pend_info = info
	_pend_t = 0.0
	mq.publish(key + "pair/" + id, info)

func _rx(topic: String, d: Dictionary) -> void:
	if done:
		return
	var k := topic.substr(key.length())
	if k.begins_with("seek/"):
		var id := k.substr(5)
		if id == me:
			return
		if d.is_empty():
			seekers.erase(id)
		else:
			seekers[id] = {"m": d.get("m", [id]), "last": Time.get_ticks_msec()}
	elif k == "pair/" + me:
		if pending != "" or not d.has("side"):
			return                      # já estou combinando com outro
		done = true
		mq.publish(key + "ack/" + String(d.get("host", "")), {"id": me})
		_finish(d)
	elif k == "ack/" + me:
		if pending != "" and String(d.get("id", "")) == pending:
			done = true
			_finish(_pend_info)

func _finish(info: Dictionary) -> void:
	mq.publish(key + "seek/" + me, {})
	if on_match.is_valid():
		on_match.call(info)
