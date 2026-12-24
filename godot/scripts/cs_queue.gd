## FILA DO CONTRA SQUAD ONLINE: o dono da equipe (ou quem está sozinho) procura outra equipe do mesmo
## tamanho (Trio ou Squad) que também esteja procurando, em qualquer rede (servidor MQTT público).
##  - cada um avisa "estou procurando" a cada segundo, com os membros da equipe;
##  - quando dois se veem, o de ID menor monta a partida (semente, lados, todos os membros) e manda ao outro;
##    o outro confirma e os dois começam juntos (cada dono leva a própria equipe, como no Battle Royale);
##  - quem já está combinando com alguém não aceita outro ao mesmo tempo (sem partida dupla);
##  - parceiro de equipe (ou de uma equipe recente, que se desfez numa queda da internet) nunca cai contra mim: se
##    os dois estão procurando, vão juntos do mesmo lado (se couber); senão cada um segue procurando outra equipe.
## Sem dado pessoal: só o ID do jogo e os IDs da equipe.
extends Node

const MQTT := preload("res://scripts/mqtt.gd")
const Q := "dz3d/g1/q3/"   # q3: rede nova (0.99.202) — não mistura com versões antigas

var mq
var me := ""
var party: Array = []
var key := ""
var info0 := {}            # partida da minha equipe (semente, modo, mapa)
var on_match: Callable     # (info) achou adversário: começa
var seekers := {}          # id -> {m, r, last}
var rec := {}              # parceiros de equipe dos últimos 30 min (social.gd _note_recent): nunca contra mim
var cap := 4               # vagas por lado (Trio 3, Squad 4)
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
	cap = 3 if team_key == "trio" else 4
	rec = recentes()
	for m in party:
		rec.erase(String(m))
	mq = MQTT.new()
	mq.on_message = _rx
	mq.on_connected = func(): mq.subscribe(key + "#")
	add_child(mq)
	mq.start("dzq_" + me + "_" + str(randi() % 100000))

## parceiros de equipe dos últimos 30 min (social.gd _note_recent guarda quem jogou na mesma equipe e quando)
static func recentes() -> Dictionary:
	var out := {}
	var R = Game.profile.get("recent", {})
	if not (R is Dictionary):
		return out
	var now := int(Time.get_unix_time_from_system())
	var L := []
	for id in R:
		var e = R[id]
		if e is Dictionary and now - int(e.get("t", 0)) <= 1800:
			L.append([int(e.get("t", 0)), String(id)])
	L.sort()
	L.reverse()
	for i in mini(L.size(), 6):
		out[String(L[i][1])] = true
	return out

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
		if _pend_t > 6.0:
			pending = ""                 # o outro não confirmou (6 s: uma travada da internet não perde a resposta)
		return
	_t -= dt
	if _t <= 0.0:
		_t = 1.0
		mq.publish(key + "seek/" + me, {"id": me, "m": party, "r": rec.keys()})
	for id in seekers.keys():
		if now - int(seekers[id].last) > 3000:
			seekers.erase(id)
	# 1º: alguém da minha equipe (ou parceiro recente) procurando sozinho: vamos juntos, do mesmo lado
	for id in seekers.keys():
		var e: Dictionary = seekers[id]
		if String(id) > me and _amiga(e) and _cabem(e.m):
			_propose(String(id), e.m, true)
			return
	# depois: outra equipe de verdade (adversária). Parceiro que não cabe na minha equipe também não joga contra
	for id in seekers.keys():
		var e: Dictionary = seekers[id]
		if String(id) > me and not _amiga(e):
			_propose(String(id), e.m)
			return

## a outra equipe tem alguém da minha equipe ou parceiro recente meu (ou eu sou parceiro recente de alguém dela)
func _amiga(e: Dictionary) -> bool:
	for m in e.get("m", []):
		if party.has(String(m)) or rec.has(String(m)):
			return true
	for r in e.get("r", []):
		if party.has(String(r)):
			return true
	return false

## as duas equipes juntas cabem num lado
func _cabem(their: Array) -> bool:
	var u := {}
	for m in party + their:
		u[String(m)] = true
	return u.size() <= cap

## a proposta não me põe contra alguém da minha equipe nem contra parceiro recente
func _lados_ok(sd) -> bool:
	if not (sd is Dictionary) or not (sd as Dictionary).has(me):
		return false
	var meu := int(sd[me])
	for id in sd:
		if int(sd[id]) != meu and (party.has(String(id)) or rec.has(String(id))):
			return false
	return true

## junta = true: parceiros (as duas equipes do mesmo lado, o outro lado fica com bots)
func _propose(id: String, their: Array, junta := false) -> void:
	var sd := {}
	var all := []
	for m in party:
		sd[String(m)] = 0
		all.append(String(m))
	for m in their:
		if not sd.has(String(m)):
			sd[String(m)] = 0 if junta else 1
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
			var mm = d.get("m", [id])
			var rr = d.get("r", [])
			seekers[id] = {"m": mm if mm is Array else [id], "r": rr if rr is Array else [], "last": Time.get_ticks_msec()}
	elif k == "pair/" + me:
		if pending != "" or not d.has("side"):
			return                      # já estou combinando com outro
		if not _lados_ok(d.get("side")):
			return                      # me punha contra alguém da minha equipe (ou parceiro recente): não aceito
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
