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
var playing := {}        # id -> true: está numa partida ("Em jogo")
var chat: Array = []     # conversa da equipe [{from, n, txt, t}]
var on_chat: Callable    # chegou mensagem no bate-papo
var _in_game := false
var inbox: Array = []    # [{k, from, n, tid, t}]
var team := {}           # {"leader": id, "m": [ids]}
var prontos := {}          # quem da equipe apertou PRONTO (id -> true); o dono não precisa
var mode := {}           # modo escolhido pelo dono (tab, team, map, ranked, fill): os outros seguem
var on_mode: Callable    # o dono mudou o modo (o lobby atualiza o quadro do modo)
var on_change: Callable  # o lobby redesenha
var on_toast: Callable   # aviso de mensagem nova (convite)
var go_cb: Callable      # o dono começou a partida (dados da partida)
var _sub := {}
var _join_t := -100000   # quando entrei na equipe (a lista antiga guardada no servidor ainda não tem meu nome)
var on_team_msg: Callable  # aviso da equipe (alguém saiu, ficou offline, novo dono)
var _off_since := {}     # membro -> quando ficou offline (ms)
var _chk_t := 0.0
const OFF_DROP := 30000  # offline por mais que isso: sai da equipe (o dono tira; se for o dono, o próximo assume)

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

func is_ready(id: String) -> bool:
	return id == leader() or bool(prontos.get(id, false))

## todos (menos o dono) apertaram PRONTO
func all_ready() -> bool:
	for m in members():
		if not is_ready(String(m)):
			return false
	return true

func ready_count() -> Array:
	var n := 0
	for m in members():
		if is_ready(String(m)):
			n += 1
	return [n, members().size()]

## eu (não sou o dono) aperto/solto PRONTO: o dono guarda e avisa a equipe
func set_ready(on: bool) -> void:
	if is_leader() or not in_team():
		return
	prontos[me] = on
	_send(leader(), {"k": "rd", "on": on})
	_changed()

## dono mudou o modo: avisa a equipe (só quando muda de verdade)
func sync_mode() -> void:
	if not is_leader():
		return
	var m := {"tab": Game.sel.tab, "team": Game.sel.team, "map": Game.sel.map, "ranked": Game.sel.ranked, "fill": Game.sel.fill}
	if m == mode:
		return
	mode = m
	if in_team():
		_pub_roster()

## meu cartão: os números da conta
func my_card() -> Dictionary:
	var P: Dictionary = Game.profile
	var o = P.get("outfit", {})
	return {"id": me, "n": String(P.name), "lvl": int(P.level), "xp": int(P.xp), "kills": int(P.kills), "wins": int(P.wins),
		"matches": int(P.matches), "rank": int(P.get("rank_pts", 0)), "pic": int(P.get("pic", 0)),
		"bio": String(P.get("bio", "")), "hs": int(P.get("hs", 0)), "best": int(P.get("best_kills", 0)), "likes": int(P.get("likes", 0)),
		"shirt": String(o.get("shirt", "")) if o is Dictionary else "", "shoes": load("res://scripts/outfit.gd").equipped("shoes")}

func card(id: String) -> Dictionary:
	if id == me:
		return my_card()
	return cards.get(id, {"id": id, "n": String(friends().get(id, {}).get("n", id))})

# ---------------- conexão ----------------
func _hello() -> void:
	mq.subscribe(T + "u/" + me + "/in")
	_pub_on()
	publish_card()
	_sub.clear()
	for f in friends():
		_watch(String(f))
	_watch_team()
	_changed()

func _pub_on() -> void:
	if mq and mq.connected:
		mq.publish(T + "u/" + me + "/on", {"on": 1, "g": 1 if _in_game else 0, "t": int(Time.get_unix_time_from_system())}, true)

## entrei/saí de uma partida: os amigos veem "Em jogo"
func set_playing(on: bool) -> void:
	_in_game = on
	_pub_on()

## 0 offline · 1 online · 2 em jogo
func status(id: String) -> int:
	if id == me:
		return 2 if _in_game else 1
	if not bool(online.get(id, false)):
		return 0
	return 2 if bool(playing.get(id, false)) else 1

## quem jogou na minha equipe nos últimos 7 dias (mais recente primeiro)
func recents() -> Array:
	var R = Game.profile.get("recent", {})
	if not (R is Dictionary):
		return []
	var now := int(Time.get_unix_time_from_system())
	var ids: Array = (R as Dictionary).keys().filter(func(k): return now - int(R[k].get("t", 0)) < 7 * 86400 and k != me)
	ids.sort_custom(func(a, b): return int(R[a].t) > int(R[b].t))
	return ids

func _note_recent() -> void:
	var R = Game.profile.get("recent", {})
	if not (R is Dictionary):
		R = {}
	var now := int(Time.get_unix_time_from_system())
	var dirty := false
	for m in members():
		var id := String(m)
		if id == me:
			continue
		if not R.has(id) or now - int(R[id].get("t", 0)) > 600:
			R[id] = {"n": String(card(id).get("n", id)), "t": now}
			dirty = true
	if dirty:
		# só os 7 dias e no máximo 40
		for k in R.keys():
			if now - int(R[k].get("t", 0)) > 7 * 86400:
				R.erase(k)
		Game.profile["recent"] = R
		Game.save()

## bate-papo da equipe (vai para todos da equipe)
func send_chat(txt: String) -> void:
	txt = txt.strip_edges().substr(0, 120)
	if txt == "":
		return
	_chat_add({"from": me, "n": String(Game.profile.name), "txt": txt})
	for m in members():
		if String(m) != me:
			_send(String(m), {"k": "ch", "txt": txt})

func _chat_add(e: Dictionary) -> void:
	e["t"] = int(Time.get_unix_time_from_system())
	chat.append(e)
	while chat.size() > 40:
		chat.pop_front()
	if on_chat.is_valid():
		on_chat.call(e)

func publish_card() -> void:
	if mq and mq.connected:
		mq.publish(T + "u/" + me + "/card", my_card(), true)
	publish_rank()

## RANKING MUNDIAL (ranking.gd): meus pontos ficam guardados no servidor para todos verem
func publish_rank() -> void:
	if mq and mq.connected:
		var P: Dictionary = Game.profile
		mq.publish("dz3d/g1/rank/u/" + me, {"n": String(P.name), "p": int(P.get("rank_pts", 0)), "pic": int(P.get("pic", 0)),
			"t": int(Time.get_unix_time_from_system())}, true)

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
				playing[id] = int(d.get("g", 0)) == 1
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
		"ta":                              # aceitou entrar na minha equipe (entra como "aguardando")
			if is_leader() and not members().has(from) and members().size() < MAX_TEAM:
				team.m.append(from)
				prontos.erase(from)
				_watch(from)
				_pub_roster()
		"tl":                              # saiu da minha equipe
			if is_leader() and members().has(from):
				team.m.erase(from)
				prontos.erase(from)
				_pub_roster()
		"rd":                              # alguém da minha equipe apertou/soltou PRONTO
			if is_leader() and members().has(from):
				prontos[from] = bool(d.get("on", false))
				_pub_roster()
		"ch":                              # bate-papo da equipe
			if members().has(from):
				_chat_add({"from": from, "n": String(d.get("n", from)), "txt": String(d.get("txt", "")).substr(0, 120)})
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
	prontos.clear()
	_join_t = Time.get_ticks_msec()
	_watch(tid)
	mq.subscribe(T + "t/" + tid)
	_send(tid, {"k": "ta"})
	_changed()

func kick(id: String) -> void:
	if not is_leader() or id == me:
		return
	team.m.erase(id)
	prontos.erase(id)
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
	prontos.clear()
	mode = {}
	if mq and mq.connected:
		mq.subscribe(T + "t/" + me)
	_changed()

func _pub_roster() -> void:
	var r := {}
	for m in members():
		if bool(prontos.get(m, false)):
			r[m] = true
	if mode.is_empty():
		mode = {"tab": Game.sel.tab, "team": Game.sel.team, "map": Game.sel.map, "ranked": Game.sel.ranked, "fill": Game.sel.fill}
	mq.publish(T + "t/" + me, {"m": team.m, "r": r, "mode": mode}, true)
	_changed()

func _roster(tid: String, d: Dictionary) -> void:
	if tid != leader():
		return
	if tid == me:
		return                                       # eu sou o dono: minha lista é a certa
	var m: Array = d.get("m", [])
	if d.is_empty() or not m.has(me):
		if Time.get_ticks_msec() - _join_t < 8000:
			return                                   # acabei de entrar: é a lista de antes, a nova vem já
		_solo()                                      # equipe desfeita ou fui expulso
		return
	team.m = m
	var r = d.get("r", {})
	prontos = (r as Dictionary).duplicate() if r is Dictionary else {}
	var md = d.get("mode", {})
	if md is Dictionary and not md.is_empty() and md != mode:
		mode = md
		if on_mode.is_valid():
			on_mode.call(md)
	for x in m:
		_watch(String(x))
	_changed()

## dados de uma partida nova (o mesmo para o lobby e para o "jogar novamente" do fim de partida)
func new_match_info() -> Dictionary:
	return {"seed": randi() % 1000000, "tab": Game.sel.tab, "map": Game.sel.map, "team": Game.sel.team,
		"m": members(), "host": me, "t0": int(Time.get_unix_time_from_system()) + 2}

## fim de partida: "jogar novamente" / "pronto" (o dono também confirma; o estado vai para todos pela lista da equipe)
func set_rematch(on: bool) -> void:
	if not in_team():
		return
	if is_leader():
		prontos[me] = on
		_pub_roster()
	else:
		set_ready(on)

## quem confirmou a nova partida (no fim de partida o dono também precisa confirmar)
func rematch_ready(id: String) -> bool:
	return bool(prontos.get(id, false))

func rematch_all() -> bool:
	for m in members():
		if not rematch_ready(String(m)) or not is_online(String(m)):
			return false
	return true

func is_online(id: String) -> bool:
	return id == me or bool(online.get(id, false))

## membro offline há muito tempo não pode travar a equipe: o dono tira da equipe; se quem caiu foi o dono,
## o próximo da lista (que está online) vira o dono — todos fazem a mesma conta e chegam no mesmo nome
func _process(dt: float) -> void:
	_chk_t -= dt
	if _chk_t > 0.0 or not in_team() or mq == null or not mq.connected:
		return
	_chk_t = 2.0
	var now := Time.get_ticks_msec()
	for m in members():
		var id := String(m)
		if id == me:
			continue
		if online.has(id) and not bool(online[id]):
			if not _off_since.has(id):
				_off_since[id] = now
		else:
			_off_since.erase(id)
	var ld := leader()
	if ld != me and _off_since.has(ld) and now - int(_off_since[ld]) > OFF_DROP:
		_new_leader(ld)
		return
	if is_leader():
		var drop := []
		for id in _off_since:
			if members().has(id) and now - int(_off_since[id]) > OFF_DROP:
				drop.append(id)
		for id in drop:
			team.m.erase(id)
			prontos.erase(id)
			_off_since.erase(id)
			_say("%s ficou offline e saiu da equipe" % String(card(id).get("n", id)))
		if not drop.is_empty():
			_pub_roster()

func _new_leader(old: String) -> void:
	var rest: Array = members().filter(func(x): return String(x) != old)
	var nl := ""
	for x in rest:
		if is_online(String(x)):
			nl = String(x)
			break
	_off_since.erase(old)
	mq.unsubscribe(T + "t/" + old)
	prontos.clear()
	if nl == "" or rest.size() <= 1:
		_solo()
		_say("A equipe foi desfeita (o dono ficou offline)")
		return
	team = {"leader": nl, "m": rest}
	_say("%s ficou offline. Novo dono: %s" % [String(card(old).get("n", old)), String(card(nl).get("n", nl))])
	if nl == me:
		mq.subscribe(T + "t/" + me)
		_pub_roster()
	else:
		_join_t = Time.get_ticks_msec()          # a lista do novo dono chega já
		mq.subscribe(T + "t/" + nl)
		_changed()

func _say(txt: String) -> void:
	if on_team_msg.is_valid():
		on_team_msg.call(txt)

## dono começa a partida: avisa todos da equipe
func start_match(info: Dictionary) -> void:
	info["k"] = "go"
	info["tid"] = me
	prontos.clear()                                    # na volta da partida todos aguardam de novo
	if in_team():
		_pub_roster()
	for m in members():
		if m != me:
			_send(String(m), info.duplicate())

func _changed() -> void:
	if in_team():
		_note_recent()
	if on_change.is_valid():
		on_change.call()
