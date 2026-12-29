## FILA DO CONTRA SQUAD ONLINE: o dono da equipe (ou quem está sozinho) procura outra equipe do mesmo
## tamanho (Trio ou Squad) que também esteja procurando, em qualquer rede (servidor MQTT público).
##  - cada um avisa "estou procurando" a cada segundo, com os membros da equipe;
##  - quando dois se veem, o de ID menor monta a partida (semente, lados, todos os membros) e manda ao outro;
##    o outro confirma e os dois começam juntos (cada dono leva a própria equipe, como no Battle Royale);
##  - a confirmação vai 12 vezes (a cada 0,5 s, por 5,5 s), com a semente da proposta: quem confirma já vai para a
##    partida, e uma confirmação perdida deixava ele lá esperando quem nunca vinha. A confirmação atrasada da minha
##    proposta (internet travada uns segundos) ainda vale por ACK_TARDE, e enquanto ela vale eu não proponho para outro
##    nem largo a procura (o saguão espera: em_proposta());
##  - proposta minha que caducou (ou que larguei ao cancelar): aviso "saí" guardado na sala dela — se o outro já tinha
##    aceitado, a partida dele sabe na hora que eu não vou (assume e completa, em vez de esperar 16 s sozinho);
##  - quem não aceita a proposta (ela me punha contra alguém da minha equipe) responde "não": quem propôs para de
##    esperar na hora e não propõe de novo para ele nesta procura (antes ficava 6 s calado e propunha de novo);
##  - quem já está combinando com alguém não aceita outro ao mesmo tempo (sem partida dupla);
##  - parceiro de equipe (ou de uma equipe recente, que se desfez numa queda da internet) nunca cai contra mim: se
##    os dois estão procurando, vão juntos do mesmo lado (se couber); senão cada um segue procurando outra equipe.
## Sem dado pessoal: só o ID do jogo e os IDs da equipe.
extends Node

const MQTT := preload("res://scripts/mqtt.gd")
const Q := "dz3d/g1/q4/"   # q4: pacote (0.99.228) e a versão (build) na chave — não mistura com versões antigas
const ACK_N := 12          # confirmações mandadas (uma a cada ACK_DT s): uma queda curta da internet não perde todas
const ACK_DT := 0.5
const SALA := "dz3d/g1/m4/"   # = match_net.gd ROOT (a sala da partida: ROOT + host + "_" + semente + "/")
const ACK_TARDE := 10.0    # s: confirmação atrasada de uma proposta minha ainda vale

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
var _props := {}           # semente -> {id, info, ms}: minhas propostas recentes (confirmação atrasada ainda vale)
var _recusou := {}         # quem respondeu "não" à minha proposta nesta procura: não proponho de novo
var _ack_ate := 0          # ms até a última repetição da confirmação que mandei (o MQTT não fecha antes)
var _t := 0.0
var done := false
var sem_novas := false     # o saguão já ia desistir: só espero a resposta da proposta que está no ar
var _foi := -1             # semente da partida para onde fui

## tenho proposta no ar que o outro pode já ter aceitado (o saguão espera em vez de começar sozinho)
func em_proposta() -> bool:
	return not done and (pending != "" or not _props.is_empty())

## larguei a proposta (caducou ou cancelei): aviso guardado de "saí" na sala dela. Se o outro já aceitou e foi, a
## partida dele vê na hora que eu não vou (assume os bots e completa a equipe; a lista da voz também me tira)
func _desiste(sem: int) -> void:
	if mq and mq.connected and sem != _foi and sem >= 0:
		mq.publish(SALA + me + "_" + str(sem) + "/e", {"k": "bye", "from": me}, true)

func start(team_key: String, members: Array, base_info: Dictionary) -> void:
	me = String(Game.profile.id)
	party = members.duplicate()
	info0 = base_info.duplicate()
	key = Q + "b%d/" % int(Game.version.get("build", 0)) + "sq_" + team_key + "/"   # só a mesma versão se encontra
	# cada mapa tem a sua fila: o mapa próprio do Contra Squad ganha "_cs1"; as Arenas da Ilha ficam com a chave de sempre
	var PERFIL = load("res://scripts/mapa_perfil.gd")
	if PERFIL.de("sq", String(info0.get("map", Game.sel.get("map", "")))) == "cs1":
		key = key.trim_suffix("/") + "_cs1/"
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
		if not done:
			for s in _props.keys():
				_desiste(int(s))         # cancelei com proposta no ar: quem aceitou não fica me esperando
		if mq.connected:
			mq.publish(key + "seek/" + me, {})
		var resta := float(_ack_ate - Time.get_ticks_msec()) / 1000.0
		var pp = mq.get("papel")
		if resta > 0.0 and pp is int and pp == 1:
			_solta_depois(mq, resta)     # a confirmação ainda tem repetições para mandar
		else:
			mq.close()
		mq = null
	queue_free()

## o saguão chama stop() logo que a partida é combinada e some na troca de cena: o MQTT (cliente da conexão única do
## celular, mqtt.gd) passa para a raiz e manda as repetições da confirmação que faltam; depois fecha
func _solta_depois(m: Node, resta: float) -> void:
	var tr := get_tree() if is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	m.set("on_message", Callable())
	m.set("on_connected", Callable())
	if tr == null:
		m.call("close")
		return
	if m.get_parent() == self:
		remove_child(m)
		tr.root.add_child.call_deferred(m)
	tr.create_timer(resta + 0.3).timeout.connect(Callable(m, "close"))
	tr.create_timer(resta + 0.6).timeout.connect(Callable(m, "queue_free"))

func _process(dt: float) -> void:
	if done or mq == null or not mq.connected:
		return
	var now := Time.get_ticks_msec()
	if pending != "":
		_pend_t += dt
		if _pend_t > ACK_TARDE:
			pending = ""                 # o outro não confirmou (uma travada da internet ainda não perde a resposta)
		return
	_t -= dt
	if _t <= 0.0:
		_t = 1.0
		mq.publish(key + "seek/" + me, {"id": me, "m": party, "r": rec.keys()})
	for id in seekers.keys():
		if now - int(seekers[id].last) > 3000:
			seekers.erase(id)
	for s in _props.keys():
		if now - int(_props[s].ms) > int(ACK_TARDE * 1000.0):
			_desiste(int(s))
			_props.erase(s)
	if sem_novas:
		return                           # o saguão vai começar: não proponho mais para ninguém
	# 1º: alguém da minha equipe (ou parceiro recente) procurando sozinho: vamos juntos, do mesmo lado
	for id in seekers.keys():
		var e: Dictionary = seekers[id]
		if String(id) > me and not _recusou.has(id) and _amiga(e) and _cabem(e.m):
			_propose(String(id), e.m, true)
			return
	# depois: outra equipe de verdade (adversária). Parceiro que não cabe na minha equipe também não joga contra
	for id in seekers.keys():
		var e: Dictionary = seekers[id]
		if String(id) > me and not _recusou.has(id) and not _amiga(e):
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
	_props[int(info.seed)] = {"id": id, "info": info, "ms": Time.get_ticks_msec()}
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
		var host := _txt(d.get("host"))
		if pending != "" or not d.has("side") or host == "":
			return                      # já estou combinando com outro
		var sem := _num(d.get("seed"))
		if not _lados_ok(d.get("side")):
			# me punha contra alguém da minha equipe (ou parceiro recente): não aceito e digo (quem propôs segue já)
			mq.publish(key + "no/" + host, {"id": me, "s": sem})
			return
		done = true
		_confirma(key + "ack/" + host, {"id": me, "s": sem})
		_finish(d)
	elif k == "ack/" + me:
		var id := _txt(d.get("id"))
		var info := {}
		if d.has("s"):
			var p = _props.get(_num(d.get("s")))
			if p is Dictionary and String(p.id) == id and Time.get_ticks_msec() - int(p.ms) <= int(ACK_TARDE * 1000.0) \
					and (pending == "" or pending == id):
				# a confirmação da minha proposta, mesmo atrasada e eu já parado de esperar (com proposta nova para
				# outro esperando resposta não: ele pode já ter aceitado — quem confirmou tarde joga com bots)
				info = p.info
		elif pending != "" and id == pending:
			info = _pend_info               # versão antiga: a confirmação vem sem a semente
		if not info.is_empty():
			done = true
			_finish(info)
	elif k == "no/" + me:
		var id := _txt(d.get("id"))
		if id == "":
			return
		_recusou[id] = true
		if id == pending and (not d.has("s") or _num(d.get("s")) == int(_pend_info.get("seed", -1))):
			pending = ""                    # recusou: volto a procurar já (e não proponho de novo para ele)
		_props.erase(_num(d.get("s"), -2))

## manda a confirmação agora e mais ACK_N - 1 vezes (as repetições ficam com o MQTT: stop() espera elas saírem)
func _confirma(topic: String, d: Dictionary) -> void:
	mq.publish(topic, d)
	var tr := get_tree() if is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	if tr == null:
		return
	for i in range(1, ACK_N):
		tr.create_timer(ACK_DT * float(i)).timeout.connect(mq.publish.bind(topic, d, false))
	_ack_ate = Time.get_ticks_msec() + int(ACK_DT * float(ACK_N - 1) * 1000.0) + 100

func _finish(info: Dictionary) -> void:
	_foi = _num(info.get("seed"), -1)
	mq.publish(key + "seek/" + me, {})
	if on_match.is_valid():
		on_match.call(info)

## texto que chegou da rede (outro tipo: vazio; String(número) fecha o jogo de lançamento)
static func _txt(v) -> String:
	return String(v) if v is String or v is StringName else ""

## número inteiro que chegou da rede (JSON traz float; outro tipo: o padrão)
static func _num(v, padrao := -1) -> int:
	if v is int:
		return v
	if v is float and not is_nan(v) and not is_inf(v):
		return int(clampf(v, -1.0e9, 1.0e9))
	return padrao
