## SOCIAL (fica vivo do lobby à partida): amigos, caixa de mensagens e equipe, pelo servidor MQTT público.
##  - cartão da conta (nome, nível, abates, vitórias, partidas, patente, roupa) publicado e guardado no servidor:
##    quem abre o seu cartão vê os seus números de verdade;
##  - online/offline: ao entrar publica "online"; se o jogo fechar ou a conexão cair o servidor avisa "offline";
##  - caixa de mensagens: pedido de amizade e convite para equipe (aceitar/recusar); chegam na hora;
##  - equipe (até 4): o dono convida, quem aceita entra; todos veem todos; o dono pode expulsar; sair a qualquer hora.
## Só vai para o servidor o que aparece no jogo (nome, ID do jogo e números da conta). Nada pessoal.
extends Node

const T := "dz3d/g1/soc/"
const MAX_TEAM := 4
const MQTT := preload("res://scripts/mqtt.gd")

var mq
var me := ""
var cards := {}          # id -> cartão (dados da conta)
var online := {}         # id -> true/false
var inbox: Array = []    # [{k, from, n, tid, t}]
var team := {}           # {"leader": id, "m": [ids]}
var on_change: Callable  # o lobby redesenha
var on_toast: Callable   # aviso de mensagem nova (convite)
var go_cb: Callable      # o dono começou a partida (dados da partida)
var _sub := {}

static func get_or_make() -> Node:
	var root: Window = Game.tree().root
	var s: Node = root.get_node_or_null("Social")
	if s == null:
		s = load("res://scripts/social.gd").new()
		s.name = "Social"
		root.add_child.call_deferred(s)
		s.call_deferred("start")
	return s

func start() -> void:
	me = String(Game.profile.id)
	if me == "":
		return
	if not Game.profile.has("friends") or not (Game.profile.friends is Dictionary):
		Game.profile["friends"] = {}
	if Game.profile.has("inbox") and Game.profile.inbox is Array:
		inbox = Game.profile.inbox
	team = {"leader": me, "m": [me]}
	mq = MQTT.new()
	mq.name = "MQ"
	mq.will_topic = T + "u/" + me + "/on"
	mq.will_msg = JSON.stringify({"on": 0})
	mq.on_message = _rx
	mq.on_connected = _hello
	add_child(mq)
	mq.start("dzs_" + me + "_" + str(randi() % 100000))

func friends() -> Dictionary:
	return Game.profile.friends

func is_friend(id: String) -> bool:
	return friends().has(id)

func leader() -> String:
	return String(team.get("leader", me))

func members() -> Array:
	return team.get("m", [me])

func is_leader() -> bool:
	return leader() == me

func in_team() -> bool:
	return members().size() > 1

## meu cartão: os números da conta
func my_card() -> Dictionary:
	var P: Dictionary = Game.profile
	var o = P.get("outfit", {})
	return {"id": me, "n": String(P.name), "lvl": int(P.level), "xp": int(P.xp), "kills": int(P.kills), "wins": int(P.wins),
		"matches": int(P.matches), "rank": int(P.get("rank_pts", 0)), "pic": int(P.get("pic", 0)),
		"shirt": String(o.get("shirt", "")) if o is Dictionary else "", "shoes": load("res://scripts/outfit.gd").equipped("shoes")}

func card(id: String) -> Dictionary:
	if id == me:
		return my_card()
	return cards.get(id, {"id": id, "n": String(friends().get(id, {}).get("n", id))})

# ---------------- conexão ----------------
func _hello() -> void:
	mq.subscribe(T + "u/" + me + "/in")
	mq.publish(T + "u/" + me + "/on", {"on": 1, "t": int(Time.get_unix_time_from_system())}, true)
	publish_card()
	_sub.clear()
	for f in friends():
		_watch(String(f))
	_watch_team()
	_changed()

func publish_card() -> void:
	if mq and mq.connected:
		mq.publish(T + "u/" + me + "/card", my_card(), true)

func _watch(id: String) -> void:
	if id == me or _sub.has(id) or mq == null:
		return
	_sub[id] = true
	mq.subscribe(T + "u/" + id + "/card")
	mq.subscribe(T + "u/" + id + "/on")

func _watch_team() -> void:
	mq.subscribe(T + "t/" + leader())
	for m in members():
		_watch(String(m))

func _send(to: String, msg: Dictionary) -> void:
	msg["from"] = me
	msg["n"] = String(Game.profile.name)
	msg["t"] = int(Time.get_unix_time_from_system())
	mq.publish(T + "u/" + to + "/in", msg)

func _rx(topic: String, d: Dictionary) -> void:
	var k := topic.substr(T.length())
	var parts := k.split("/")
	if parts[0] == "u" and parts.size() >= 3:
		var id := parts[1]
		match parts[2]:
			"card":
				if not d.is_empty():
					cards[id] = d
					if is_friend(id):
						friends()[id]["n"] = String(d.get("n", id))
			"on":
				online[id] = int(d.get("on", 0)) == 1
			"in":
				_msg(d)
		_changed()
	elif parts[0] == "t" and parts.size() >= 2:
		_roster(parts[1], d)

# ---------------- mensagens ----------------
func _msg(d: Dictionary) -> void:
	var kind := String(d.get("k", ""))
	var from := String(d.get("from", ""))
	if from == "" or from == me:
		return
	match kind:
		"fr":                              # pedido de amizade
			if is_friend(from):
				_send(from, {"k": "fa"})
				return
			_inbox_add({"k": "fr", "from": from, "n": d.get("n", from)})
		"fa":                              # aceitou meu pedido
			friends()[from] = {"n": String(d.get("n", from))}
			Game.save()
			_watch(from)
		"ti":                              # convite para a equipe
			_inbox_add({"k": "ti", "from": from, "n": d.get("n", from), "tid": String(d.get("tid", from))})
		"ta":                              # aceitou entrar na minha equipe
			if is_leader() and not members().has(from) and members().size() < MAX_TEAM:
				team.m.append(from)
				_watch(from)
				_pub_roster()
		"tl":                              # saiu da minha equipe
			if is_leader() and members().has(from):
				team.m.erase(from)
				_pub_roster()
		"kick":
			if String(d.get("tid", "")) == leader():
				_solo()
		"go":                              # o dono começou a partida
			if String(d.get("tid", "")) == leader() and go_cb.is_valid():
				go_cb.call(d)

func _inbox_add(e: Dictionary) -> void:
	for x in inbox:
		if x.k == e.k and x.from == e.from:
			inbox.erase(x)
			break
	e["t"] = int(Time.get_unix_time_from_system())
	inbox.push_front(e)
	while inbox.size() > 30:
		inbox.pop_back()
	Game.profile["inbox"] = inbox.filter(func(x): return x.k == "fr")    # convite de equipe não fica guardado
	Game.save()
	if on_toast.is_valid():
		on_toast.call(e)

func unread() -> int:
	return inbox.size()

# ---------------- ações (botões) ----------------
func add_friend(id: String) -> void:
	id = id.strip_edges().to_upper()
	if id == "" or id == me or is_friend(id):
		return
	_send(id, {"k": "fr"})

func accept(e: Dictionary) -> void:
	inbox.erase(e)
	if e.k == "fr":
		friends()[e.from] = {"n": String(e.n)}
		_send(e.from, {"k": "fa"})
		_watch(e.from)
	elif e.k == "ti":
		join_team(String(e.tid))
	Game.profile["inbox"] = inbox.filter(func(x): return x.k == "fr")
	Game.save()
	_changed()

func refuse(e: Dictionary) -> void:
	inbox.erase(e)
	Game.profile["inbox"] = inbox.filter(func(x): return x.k == "fr")
	Game.save()
	_changed()

func remove_friend(id: String) -> void:
	friends().erase(id)
	Game.save()
	_changed()

func invite(id: String) -> void:
	if not is_leader() or members().size() >= MAX_TEAM:
		return
	_send(id, {"k": "ti", "tid": me})

func join_team(tid: String) -> void:
	if tid == leader():
		return
	leave_team()
	mq.unsubscribe(T + "t/" + leader())
	team = {"leader": tid, "m": [tid, me]}
	_watch(tid)
	mq.subscribe(T + "t/" + tid)
	_send(tid, {"k": "ta"})
	_changed()

func kick(id: String) -> void:
	if not is_leader() or id == me:
		return
	team.m.erase(id)
	_send(id, {"k": "kick", "tid": me})
	_pub_roster()

func leave_team() -> void:
	if not in_team():
		return
	if is_leader():
		for m in members():
			if m != me:
				_send(String(m), {"k": "kick", "tid": me})
		mq.publish(T + "t/" + me, {}, true)          # desfaz a equipe
	else:
		_send(leader(), {"k": "tl"})
	_solo()

func _solo() -> void:
	if mq and leader() != me:
		mq.unsubscribe(T + "t/" + leader())
	team = {"leader": me, "m": [me]}
	if mq and mq.connected:
		mq.subscribe(T + "t/" + me)
	_changed()

func _pub_roster() -> void:
	mq.publish(T + "t/" + me, {"m": team.m}, true)
	_changed()

func _roster(tid: String, d: Dictionary) -> void:
	if tid != leader():
		return
	if tid == me:
		return                                       # eu sou o dono: minha lista é a certa
	var m: Array = d.get("m", [])
	if d.is_empty() or not m.has(me):
		_solo()                                      # equipe desfeita ou fui expulso
		return
	team.m = m
	for x in m:
		_watch(String(x))
	_changed()

## dono começa a partida: avisa todos da equipe
func start_match(info: Dictionary) -> void:
	info["k"] = "go"
	info["tid"] = me
	for m in members():
		if m != me:
			_send(String(m), info.duplicate())

func _changed() -> void:
	if on_change.is_valid():
		on_change.call()
