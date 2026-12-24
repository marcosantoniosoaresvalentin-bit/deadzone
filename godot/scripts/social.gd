## SOCIAL (fica vivo do lobby à partida): amigos, caixa de mensagens e equipe, pelo servidor MQTT público.
##  - cartão da conta (nome, nível, abates, vitórias, partidas, patente, roupa) publicado e guardado no servidor:
##    quem abre o seu cartão vê os seus números de verdade;
##  - online/offline: ao entrar publica "online"; se o jogo fechar ou a conexão cair o servidor avisa "offline";
##  - pedidos de amizade (recebidos e enviados), amigos, bloqueados e "visto por último": tela de AMIGOS (friends_screen.gd);
##  - caixa de mensagens (cartinha): só avisos do jogo e convite para equipe (aceitar/recusar); chegam na hora;
##  - equipe (até 4): o dono convida, quem aceita entra; todos veem todos; o dono pode expulsar; sair a qualquer hora.
## Só vai para o servidor o que aparece no jogo (nome, ID do jogo e números da conta). Nada pessoal.
extends Node

const T := "dz3d/g1/soc/"
const MAX_TEAM := 4
const MQTT := preload("res://scripts/mqtt.gd")
const LG := preload("res://scripts/lang.gd")
const RT := "dz3d/g1/rank/u/"   # lista pública dos jogadores (nome, foto, patente, visto por último): busca por nome

var mq
var me := ""
var cards := {}          # id -> cartão (dados da conta)
var online := {}         # id -> true/false
var playing := {}        # id -> true: está numa partida ("Em jogo")
var chat: Array = []     # conversa da equipe [{from, n, txt, t}]
var on_chat: Callable    # chegou mensagem no bate-papo
var _in_game := false
var inbox: Array = []    # avisos do jogo e convites de equipe [{k: "ti"|"nt", from, n, tid, txt, t}]
var requests: Array = [] # pedidos de amizade recebidos [{from, n, t}]
var dir := {}            # jogadores do servidor (busca): id -> {n, pic, lvl, t}
var seen := {}           # id -> quando esteve online por último (segundos unix)
var _dir_on := false
var _beat := 0.0
var team := {}           # {"leader": id, "m": [ids]}
var prontos := {}          # quem da equipe apertou PRONTO (id -> true); o dono não precisa
var mode := {}           # modo escolhido pelo dono (tab, team, map, ranked, fill): os outros seguem
var on_mode: Callable    # o dono mudou o modo (o lobby atualiza o quadro do modo)
var on_change: Callable  # o lobby redesenha
var on_toast: Callable   # aviso de mensagem nova (convite)
var go_cb: Callable      # o dono começou a partida (dados da partida)
var _go_last := ""       # última partida avisada pelo dono (o aviso vem repetido: vale só uma vez)
var _sub := {}
var _join_t := -100000   # quando entrei na equipe (a lista antiga guardada no servidor ainda não tem meu nome)
var on_team_msg: Callable  # aviso da equipe (alguém saiu, ficou offline, novo dono)
var _off_since := {}     # membro -> quando ficou offline (ms)
var _chk_t := 0.0
const OFF_DROP := 90000  # offline por mais que isso: sai da equipe (o dono tira; se for o dono, o próximo assume).
                         # 90 s: uma queda curta da internet do celular (ou um carregamento longo) não desfaz a equipe
## PEDIDOS DE AMIZADE GUARDADOS NO SERVIDOR (0.99.206): cada par tem uma caixa T + "p/<para>/<de>" que guarda (retida)
## a última mensagem de amizade de <de> para <para>: pedido (fr), cancelou (fc), aceitou (fa), recusou (fd) ou excluiu
## (fx). Quem está offline recebe ao abrir o jogo; quem lê uma resposta apaga a caixa; o pedido fica até ser aceito ou
## recusado. Sem internet na hora, a mensagem espera em Game.profile.fout e sai ao conectar. Os pedidos ainda sem
## resposta são publicados de novo a cada conexão (o mesmo pedido, com a mesma hora: quem já recusou não vê de novo)
var _rep_t := -1.0       # segundos até publicar de novo os pedidos sem resposta (depois de conectar)

static func get_or_make() -> Node:
	var root: Window = Game.tree().root
	var s: Node = root.get_node_or_null("Social")
	if s == null:
		s = load("res://scripts/social.gd").new()
		s.name = "Social"
		root.add_child.call_deferred(s)
		s.call_deferred("start")
	return s

## saiu da conta (ou outro celular entrou nela): desliga do servidor e some; o saguão cria outro com o ID novo.
## offline: avisa os amigos que saiu (quando a conta foi para outro celular não avisa: ela continua online lá)
func parar(offline: bool) -> void:
	name = "Social_parado"
	_seen_sujo = false        # a conta sai deste celular: nada mais grava o perfil por aqui
	if mq:
		if offline and me != "" and mq.connected:
			mq.publish(T + "u/" + me + "/on", {"on": 0, "t": int(Time.get_unix_time_from_system())}, true)
		mq.on_message = Callable()
		mq.on_connected = Callable()
		mq.encerrar()     # DISCONNECT: o servidor descarta o "último aviso" (não marca a conta offline)
	on_change = Callable()
	on_toast = Callable()
	go_cb = Callable()
	on_chat = Callable()
	on_mode = Callable()
	on_team_msg = Callable()
	set_process(false)
	# o MQTT continua um pouco (manda o que falta e fecha direito); depois some
	get_tree().create_timer(1.5, true).timeout.connect(queue_free)

## conta excluída: apaga o que ficava guardado no servidor de mensagens com o ID dela (cartão público, online e
## ranking). Mensagem vazia guardada = o servidor apaga a anterior; quem recebe já trata a vazia como "sem dado"
func apagar_publico() -> void:
	if mq == null or me == "" or not mq.connected:
		return
	for t in [T + "u/" + me + "/card", T + "u/" + me + "/on", RT + me]:
		mq.publish(t, {}, true)

func start() -> void:
	me = String(Game.profile.id)
	if me == "":
		return
	if not Game.profile.has("friends") or not (Game.profile.friends is Dictionary):
		Game.profile["friends"] = {}
	if Game.profile.has("inbox") and Game.profile.inbox is Array:
		inbox = Game.profile.inbox
	if Game.profile.has("freq") and Game.profile.freq is Array:
		requests = Game.profile.freq
	# versões antigas guardavam o pedido de amizade na caixa de mensagens: passa para os pedidos
	for e in inbox.duplicate():
		if String(e.get("k", "")) == "fr":
			inbox.erase(e)
			if not requests.any(func(x): return x.from == e.from):
				requests.append({"from": String(e.from), "n": String(e.get("n", e.from)), "t": int(e.get("t", 0))})
	for k in ["fsent", "blocked", "soc_cfg"]:
		if not (Game.profile.get(k, null) is Dictionary):
			Game.profile[k] = {}
	# nomes guardados (amigos, pedidos, enviados, bloqueados): ficam como estão em qualquer língua
	for k in ["friends", "fsent", "blocked"]:
		for id in Game.profile[k]:
			var v = Game.profile[k][id]
			if v is Dictionary:
				LG.nome(v.get("n", ""))
	for e in requests + inbox:
		if e is Dictionary:
			LG.nome(e.get("n", ""))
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

func blocked() -> Dictionary:
	return Game.profile.blocked

func is_blocked(id: String) -> bool:
	return blocked().has(id)

## pedidos que eu mandei e ainda não responderam: id -> {n, t}
func sent() -> Dictionary:
	return Game.profile.fsent

## configurações da parte social: "req" (aceita pedidos de amizade), "inv" (convite de equipe: 0 todos, 1 só amigos)
func cfg(k: String, def):
	return Game.profile.soc_cfg.get(k, def)

func set_cfg(k: String, v) -> void:
	Game.profile.soc_cfg[k] = v
	Game.save()
	_changed()

func has_request(id: String) -> bool:
	return requests.any(func(x): return String(x.from) == id)

## quando esteve online por último (segundos unix; 0 = não sei). Online agora = agora.
func last_seen(id: String) -> int:
	if id == me or is_online(id):
		return int(Time.get_unix_time_from_system())
	var t := int(seen.get(id, 0))
	t = maxi(t, int(friends().get(id, {}).get("seen", 0)))
	t = maxi(t, int(dir.get(id, {}).get("t", 0)))
	return t

## texto de "visto por último" (online, em jogo, há 5 min, há 3 h, há 2 dias, há mais de um mês)
func seen_text(id: String) -> String:
	var st := status(id)
	if st == 2:
		return "Em jogo"
	if st == 1:
		return "Online agora"
	var t := last_seen(id)
	if t <= 0:
		return "Offline"
	var d := maxi(0, int(Time.get_unix_time_from_system()) - t)
	if d < 120:
		return "Último online: agora há pouco"
	if d < 3600:
		return Game.t("Último online: %d min atrás") % (d / 60)
	if d < 86400:
		return Game.t("Último online: %dh atrás") % (d / 3600)
	if d < 30 * 86400:
		var n := d / 86400
		return (Game.t("Último online: %d dia atrás") if n == 1 else Game.t("Último online: %d dias atrás")) % n
	if d < 365 * 86400:
		var m := d / (30 * 86400)
		return (Game.t("Último online: %d mês atrás") if m == 1 else Game.t("Último online: %d meses atrás")) % m
	return "Último online: mais de um ano atrás"

## abre a lista pública de jogadores (para buscar pelo nome)
func dir_open() -> void:
	if _dir_on or mq == null or not mq.connected:
		return
	_dir_on = true
	mq.subscribe(RT + "+")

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
		"matches": int(P.matches), "rank": load("res://scripts/rank_temporada.gd").pontos(), "pic": int(P.get("pic", 0)),
		"bio": String(P.get("bio", "")), "hs": int(P.get("hs", 0)), "best": int(P.get("best_kills", 0)), "likes": int(P.get("likes", 0)),
		# camisa vestida (com conjunto, a parte de cima dele), como a partida e a ilha mandam
		"shirt": load("res://scripts/outfit.gd").equipped(), "shoes": load("res://scripts/outfit.gd").equipped("shoes"), "pants": load("res://scripts/outfit.gd").equipped("pants"),
		"ac": load("res://scripts/outfit.gd").acc_code(), "ch": DZChar.mine(), "plane": String(load("res://scripts/veh_skin.gd").equipped("aviao")),
		# mapas baixados neste celular (scripts/baixar.gd): a equipe só joga no mapa que todos têm
		"mp": load("res://scripts/baixar.gd").mapas_ok(),
		# posso jogar a Ranqueada (rank_temporada.gd: na 1ª temporada só do nível 10 do Passe para cima)
		"rq": load("res://scripts/rank_temporada.gd").pode_ranqueada(),
		# versão do jogo (version.json): versões diferentes não caem na mesma partida, o dono vê quem precisa atualizar
		"b": int(Game.version.get("build", 0))}

func card(id: String) -> Dictionary:
	if id == me:
		return my_card()
	return cards.get(id, {"id": id, "n": String(friends().get(id, {}).get("n", id))})

# ---------------- conexão ----------------
func _hello() -> void:
	mq.subscribe(T + "u/" + me + "/in")
	mq.subscribe(T + "p/" + me + "/+")          # pedidos e respostas de amizade guardados no servidor
	var fo := _fout()
	for to in fo.keys():
		if fo[to] is Dictionary and String(to) != "":
			mq.publish(T + "p/" + String(to) + "/" + me, fo[to], true)
	if not fo.is_empty():
		fo.clear()
		Game.save()
	_rep_t = 6.0                                    # antes chegam as respostas guardadas (pedido já respondido não volta)
	# um aparelho por conta (conta.gd): assina o aviso de "entrou em outro celular" e avisa se este acabou de entrar
	var C: Node = get_tree().root.get_node_or_null("Conta")
	if C != null and C.has_method("mqtt_ligou"):
		C.mqtt_ligou(mq)
	_pub_on()
	publish_card()
	_sub.clear()
	for f in friends():
		_watch(String(f))
	for e in requests:
		_watch(String(e.from))
	for id in sent():
		_watch(String(id))
	_watch_team()
	if _dir_on:
		_dir_on = false
		dir_open()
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

## RANKING MUNDIAL (ranking.gd, regras em rank_temporada.gd): meus pontos da temporada ficam guardados no servidor
## para todos verem ("s" = temporada, "top" = hora em que cheguei na última patente). Quando a temporada vira, o
## resultado final da que acabou vai junto, separado (rank/f/<temporada>/<id>), para a classificação final dela.
func publish_rank() -> void:
	if mq and mq.connected:
		var P: Dictionary = Game.profile
		var RTS = load("res://scripts/rank_temporada.gd")
		var R: Dictionary = RTS.pub()
		# personagem e roupa (o pódio do Top 3 na ilha de espera mostra cada um com a skin que está usando)
		var OF = load("res://scripts/outfit.gd")
		mq.publish(RT + me, {"n": String(P.name), "p": int(R.p), "s": int(R.s), "top": int(R.top), "pic": int(P.get("pic", 0)),
			"lvl": int(P.get("level", 1)), "t": int(Time.get_unix_time_from_system()),
			"c": DZChar.mine(), "o": OF.equipped(), "pa": OF.equipped("pants"), "sh": OF.equipped("shoes"), "ac": OF.acc_code()}, true)
		for f in RTS.finais_pendentes():
			mq.publish(RTS.RF + str(f[0]) + "/" + me, f[1], true)
			RTS.final_publicado(int(f[0]))

func _watch(id: String) -> void:
	if id == me or _sub.has(id) or mq == null:
		return
	_sub[id] = true
	mq.subscribe(T + "u/" + id + "/card")
	mq.subscribe(T + "u/" + id + "/on")
	mq.subscribe(RT + id)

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
	LG.nome(d.get("n", ""))                  # nome de jogador não se traduz (lang.gd)
	if topic.begins_with("dz3d/g1/sess/"):
		var C: Node = get_tree().root.get_node_or_null("Conta")
		if C != null and C.has_method("aviso_sessao"):
			C.aviso_sessao(topic, d)
		return
	if topic.begins_with(RT):
		var rid := topic.substr(RT.length())
		if rid != "" and not d.is_empty():
			dir[rid] = {"n": String(d.get("n", "Jogador")).substr(0, 18), "pic": int(d.get("pic", 0)), "lvl": int(d.get("lvl", 0)),
				"t": int(d.get("t", 0))}
			_note_seen(rid, int(d.get("t", 0)))
			_changed()
		return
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
				var was: bool = bool(online.get(id, false))
				online[id] = int(d.get("on", 0)) == 1
				playing[id] = int(d.get("g", 0)) == 1
				if online[id]:
					_note_seen(id, int(Time.get_unix_time_from_system()))
				elif was:
					_note_seen(id, int(Time.get_unix_time_from_system()))     # acabou de sair
			"in":
				_msg(d)
		_changed()
	elif parts[0] == "t" and parts.size() >= 2:
		_roster(parts[1], d)
	elif parts[0] == "p" and parts.size() >= 3 and parts[1] == me and not d.is_empty():
		_fbox(parts[2], d)

func _note_seen(id: String, t: int) -> void:
	if t <= int(seen.get(id, 0)):
		return
	seen[id] = t
	if is_friend(id) and t > int(friends()[id].get("seen", 0)) + 300:
		friends()[id]["seen"] = t                     # guardado: aparece mesmo sem internet
		_seen_sujo = true                             # vai para o disco fora da partida (_process_dz), uma vez só

## "visto por último" de amigo mudou e ainda não foi para o disco: Game.save() grava o perfil inteiro e travava o
## quadro no meio da partida a cada aviso de amigo (e em rajada quando o MQTT reconecta). Na memória já está certo
var _seen_sujo := false

func _notification(what: int) -> void:
	if (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST) and _seen_sujo:
		_seen_sujo = false
		Game.save()

# ---------------- mensagens ----------------
func _msg(d: Dictionary) -> void:
	var kind := String(d.get("k", ""))
	var from := String(d.get("from", ""))
	if from == "" or from == me or is_blocked(from):
		return                                         # bloqueado: nada dele chega
	match kind:
		"fr":                              # pedido de amizade
			var rt := _num(d.get("t"))             # hora do pedido (a de quem pediu): o mesmo pedido chega de novo a cada conexão dele
			if is_friend(from):
				_fclear(from)
				_fsend(from, {"k": "fa"})
				return
			if sent().has(from):                   # os dois pediram: viram amigos
				_make_friend(from, String(d.get("n", from)))
				_fclear(from)
				_fsend(from, {"k": "fa"})
				return
			if not bool(cfg("req", true)) or (_fdone().has(from) and _num(_fdone()[from]) == rt):
				_fclear(from)
				return                             # não aceita pedidos de amizade / esse pedido eu já recusei
			for x in requests:
				if String(x.from) == from:
					if _num(x.get("rt")) == rt and rt > 0:
						return                     # o mesmo pedido de novo: já está na lista
					requests.erase(x)
					break
			requests.push_front({"from": from, "n": String(d.get("n", from)), "t": int(Time.get_unix_time_from_system()), "rt": rt})
			while requests.size() > 50:
				requests.pop_back()
			_save_req()
			_watch(from)
			if on_toast.is_valid():
				on_toast.call(_extra({"k": "fr", "from": from, "n": String(d.get("n", from))}, d))
		"fa":                              # aceitou meu pedido
			var had := sent().has(from) or not is_friend(from)
			_make_friend(from, String(d.get("n", from)))
			if had:
				_notice(from, "%s aceitou seu pedido de amizade" % String(d.get("n", from)))
		"fc":                              # cancelou o pedido que tinha me mandado
			for x in requests:
				if String(x.from) == from:
					requests.erase(x)
					_save_req()
					break
		"fd":                              # recusou o meu pedido
			sent().erase(from)
			Game.save()
		"fx":                              # me tirou dos amigos
			friends().erase(from)
			Game.save()
		"ti":                              # convite para a equipe
			if int(cfg("inv", 0)) == 1 and not is_friend(from):
				return                             # só aceita convite de amigos
			_inbox_add(_extra({"k": "ti", "from": from, "n": d.get("n", from), "tid": String(d.get("tid", from))}, d))
		"ta":                              # aceitou entrar na minha equipe (entra como "aguardando")
			if is_leader() and not members().has(from) and members().size() < MAX_TEAM:
				team.m.append(from)
				prontos.erase(from)
				_watch(from)
				_pub_roster()
				if on_toast.is_valid():
					on_toast.call({"k": "tj", "from": from, "n": str(d.get("n", from))})
		"td":                              # recusou o meu convite para a equipe
			if is_leader() and on_toast.is_valid():
				on_toast.call({"k": "td", "from": from, "n": str(d.get("n", from))})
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
			# também vale se a lista da equipe aqui ficou para trás (internet oscilou): o dono me pôs na partida
			var gm = d.get("m", [])
			var mine: bool = String(d.get("tid", "")) == leader() or (not in_team() and gm is Array and gm.has(me))
			var gk := "%d_%d" % [int(d.get("seed", 0)), int(d.get("t0", 0))]
			if mine and gk != _go_last and go_cb.is_valid():
				_go_last = gk
				go_cb.call(d)

## foto, patente, vagas e modo que vêm no convite e no pedido de amizade (convite_aviso.gd mostra). Dado da rede:
## só número de verdade entra (int() em nulo ou lista fecha o APK de lançamento) e o modo só com textos
func _extra(e: Dictionary, d: Dictionary) -> Dictionary:
	for k in ["pic", "lvl", "tm"]:
		var v = d.get(k)
		if v is int or v is float:
			e[k] = clampi(int(v), 0, 99)
	var md = d.get("md")
	if md is Dictionary:
		e["md"] = {"tab": str(md.get("tab", "")), "team": str(md.get("team", "")), "ranked": md.get("ranked") == true}
	return e

func _inbox_add(e: Dictionary) -> void:
	for x in inbox:
		if x.k == e.k and x.from == e.from:
			inbox.erase(x)
			break
	e["t"] = int(Time.get_unix_time_from_system())
	inbox.push_front(e)
	while inbox.size() > 30:
		inbox.pop_back()
	Game.profile["inbox"] = inbox.filter(func(x): return x.k == "nt")    # convite de equipe não fica guardado
	Game.save()
	if on_toast.is_valid() and e.k == "ti":
		on_toast.call(e)
	_changed()              # o número do envelope e a tela MENSAGENS aberta mostram na hora

## aviso do jogo na caixa de mensagens (cartinha)
func _notice(from: String, txt: String) -> void:
	_inbox_add({"k": "nt", "from": from, "n": String(card(from).get("n", from)), "txt": txt})

func dismiss(e: Dictionary) -> void:
	inbox.erase(e)
	Game.profile["inbox"] = inbox.filter(func(x): return x.k == "nt")
	Game.save()
	_changed()

## mensagem da caixa de amizade de <de> para mim (só vale se veio mesmo de <de>). Resposta lida some do servidor; o
## pedido fica guardado até eu aceitar ou recusar
func _fbox(de: String, d: Dictionary) -> void:
	if de == "" or de == me or String(d.get("from", "")) != de:
		return
	if is_blocked(de):
		_fclear(de)                                    # bloqueado: nada dele chega
		return
	var k := String(d.get("k", ""))
	if not k in ["fr", "fa", "fd", "fc", "fx"]:
		return
	if k != "fr":
		_fclear(de)
	_msg(d)

## manda uma mensagem de amizade para a caixa do par (guardada no servidor até a pessoa ler). Sem internet agora:
## espera e sai ao conectar (_hello)
func _fsend(to: String, msg: Dictionary) -> void:
	if to == "" or to == me:
		return
	msg["from"] = me
	msg["n"] = String(Game.profile.name)
	if _num(msg.get("t")) <= 0:
		msg["t"] = int(Time.get_unix_time_from_system())
	var fo := _fout()
	if mq and mq.connected:
		mq.publish(T + "p/" + to + "/" + me, msg, true)
		if fo.has(to):
			fo.erase(to)
			Game.save()
	else:
		fo[to] = msg
		Game.save()

## apaga do servidor a caixa de <de> para mim (já li)
func _fclear(de: String) -> void:
	if mq and mq.connected and de != "":
		mq.publish(T + "p/" + me + "/" + de, {}, true)

## o que ficou esperando a internet (para -> mensagem)
func _fout() -> Dictionary:
	if not (Game.profile.get("fout", null) is Dictionary):
		Game.profile["fout"] = {}
	return Game.profile.fout

## pedidos que eu recusei (de -> hora do pedido): o mesmo pedido publicado de novo não volta para a lista
func _fdone() -> Dictionary:
	if not (Game.profile.get("fdone", null) is Dictionary):
		Game.profile["fdone"] = {}
	return Game.profile.fdone

## número de verdade vindo da rede ou do perfil (outra coisa = 0)
static func _num(v) -> int:
	return int(v) if (v is int or v is float) else 0

## publica de novo os pedidos que mandei e ainda não responderam (o mesmo pedido, com a mesma hora)
func _repost_sent() -> void:
	var S := sent()
	var now := int(Time.get_unix_time_from_system())
	for id in S.keys():
		var v = S[id]
		if not (v is Dictionary):
			v = {"n": String(id)}
			S[id] = v
		if _num(v.get("t")) <= 0:
			v["t"] = now
		_fsend(String(id), {"k": "fr", "t": _num(v.get("t")), "pic": int(Game.profile.get("pic", 0)),
			"lvl": int(Game.profile.get("level", 1))})

func _save_req() -> void:
	Game.profile["freq"] = requests
	Game.save()
	_changed()

func _make_friend(id: String, n: String) -> void:
	friends()[id] = {"n": n, "since": int(Time.get_unix_time_from_system())}
	sent().erase(id)
	for x in requests:
		if String(x.from) == id:
			requests.erase(x)
			break
	Game.profile["freq"] = requests
	Game.save()
	_watch(id)
	_changed()

func unread() -> int:
	return inbox.size()

# ---------------- ações (botões) ----------------
func add_friend(id: String, n := "") -> void:
	id = id.strip_edges().to_upper()
	if id == "" or id == me or is_friend(id):
		return
	if has_request(id):                       # ele já tinha me pedido: aceita
		accept_req(id)
		return
	if is_blocked(id):
		unblock(id)
	if n == "":
		n = String(dir.get(id, card(id)).get("n", id))
	var t := int(Time.get_unix_time_from_system())
	sent()[id] = {"n": n, "t": t}
	Game.save()
	_watch(id)
	_fsend(id, {"k": "fr", "t": t, "pic": int(Game.profile.get("pic", 0)), "lvl": int(Game.profile.get("level", 1))})
	_changed()

func cancel_req(id: String) -> void:
	sent().erase(id)
	Game.save()
	_fsend(id, {"k": "fc"})
	_changed()

func accept_req(id: String) -> void:
	var n := id
	for x in requests:
		if String(x.from) == id:
			n = String(x.n)
	_make_friend(id, n)
	_fclear(id)
	_fsend(id, {"k": "fa"})

func refuse_req(id: String) -> void:
	for x in requests:
		if String(x.from) == id:
			_fdone()[id] = _num(x.get("rt"))          # esse pedido não volta (quem pediu publica de novo ao conectar)
			requests.erase(x)
			break
	while _fdone().size() > 300:
		_fdone().erase(_fdone().keys()[0])
	_fclear(id)
	_fsend(id, {"k": "fd"})
	_save_req()

## convite de equipe (caixa de mensagens / aviso do canto); pedido de amizade vai para accept_req
func accept(e: Dictionary) -> void:
	if e.k == "fr":
		accept_req(String(e.from))
		return
	inbox.erase(e)
	if e.k == "ti":
		join_team(String(e.tid))
	Game.profile["inbox"] = inbox.filter(func(x): return x.k == "nt")
	Game.save()
	_changed()

func refuse(e: Dictionary) -> void:
	if e.k == "fr":
		refuse_req(String(e.from))
		return
	inbox.erase(e)
	if e.k == "ti" and mq and mq.connected:
		_send(String(e.from), {"k": "td"})      # quem convidou fica sabendo (aviso no alto da tela dele)
	Game.profile["inbox"] = inbox.filter(func(x): return x.k == "nt")
	Game.save()
	_changed()

## excluir amigo: sai da lista dos dois
func remove_friend(id: String) -> void:
	friends().erase(id)
	Game.save()
	_fsend(id, {"k": "fx"})
	_changed()

## bloquear: deixa de ser amigo, some dos pedidos e nada dele chega mais (pedido, convite, mensagem)
func block(id: String, n := "") -> void:
	if id == "" or id == me:
		return
	if n == "":
		n = String(card(id).get("n", dir.get(id, {}).get("n", id)))
	if is_friend(id):
		remove_friend(id)
	sent().erase(id)
	for x in requests.duplicate():
		if String(x.from) == id:
			requests.erase(x)
	Game.profile["freq"] = requests
	for x in inbox.duplicate():
		if String(x.get("from", "")) == id:
			inbox.erase(x)
	blocked()[id] = {"n": n, "t": int(Time.get_unix_time_from_system())}
	_fclear(id)
	Game.save()
	if members().has(id) and is_leader():
		kick(id)
	_changed()

func unblock(id: String) -> void:
	blocked().erase(id)
	Game.save()
	_changed()

func invite(id: String) -> void:
	if not is_leader() or members().size() >= MAX_TEAM:
		return
	# o cartão do convite (convite_aviso.gd) mostra a foto, a patente, as vagas e o modo de quem chamou
	var s: Dictionary = Game.sel
	var md := {"tab": str(s.get("tab", "br")), "team": str(s.get("team", "squad")), "ranked": s.get("ranked") == true}
	_send(id, {"k": "ti", "tid": me, "pic": int(Game.profile.get("pic", 0)), "lvl": int(Game.profile.get("level", 1)),
		"tm": members().size(), "md": md})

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
		"ranked": Game.sel.tab == "br" and bool(Game.sel.get("ranked", false)), "fill": bool(Game.sel.get("fill", true)),
		"m": members(), "host": me, "t0": int(preload("res://scripts/banimento.gd").hora_partida()) + 2}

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
func _process_dz(dt: float) -> void:
	if _seen_sujo and not _in_game:
		_seen_sujo = false
		Game.save()
	if _rep_t > 0.0:
		_rep_t -= dt
		if _rep_t <= 0.0 and mq and mq.connected:
			_repost_sent()
	_beat -= dt
	if _beat <= 0.0 and mq and mq.connected:
		_beat = 120.0
		publish_rank()                               # "visto por último" dos outros sobre mim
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
	_say(Game.t("%s ficou offline. Novo dono: %s") % [String(card(old).get("n", old)), String(card(nl).get("n", nl))])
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
	info["b"] = int(Game.version.get("build", 0))      # versão do dono: quem está com outra não entra (lobby.gd _team_go)
	prontos.clear()                                    # na volta da partida todos aguardam de novo
	if in_team():
		_pub_roster()
	_send_go(info)
	# o aviso vai de novo daqui a pouco: quem estava com a internet oscilando não fica para trás no saguão
	for dl in [1.5, 4.0]:
		get_tree().create_timer(dl).timeout.connect(_send_go.bind(info.duplicate()))

func _send_go(info: Dictionary) -> void:
	if mq == null:
		return
	for m in members():
		if m != me:
			_send(String(m), info.duplicate())

func _changed() -> void:
	if in_team():
		_note_recent()
	if on_change.is_valid():
		on_change.call()

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("social", t0)
