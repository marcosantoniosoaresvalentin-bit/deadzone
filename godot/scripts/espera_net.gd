## BUSCA DE JOGADORES NA ILHA DE ESPERA (Battle Royale): junta numa mesma partida as equipes de verdade que
## estão esperando ao mesmo tempo no mesmo modo (Solo/Dupla/Trio/Squad, Ranqueada ou Normal).
##  - cada aparelho manda o próprio estado na ilha (posição, animação, roupa) para os outros se verem;
##  - o dono de cada equipe (ou quem está sozinho) procura uma "sala" aberta: entra na mais antiga que ainda
##    cabe a equipe; sem nenhuma, cria a sua. Quem criou a sala é o dono dela: aceita as equipes que chegam,
##    e cada chegada dá mais um pouco de tempo (até um limite); sala cheia começa logo;
##  - acabou o tempo: o dono monta a partida (semente, todos os jogadores e a equipe de cada um) e manda para
##    todos da sala. Quem faltar para os 100 vira bot (main.gd);
##  - equipe de amigos: o dono da equipe só procura sala depois que todos da equipe chegaram na ilha (celular
##    mais lento não fica para trás); quando ele vai para a partida, deixa guardado no servidor (retido) o aviso
##    da partida dele, e quem da equipe chegar atrasado (ou perder o aviso) entra na mesma partida;
##  - sem internet: espera o tempo normal e começa só com a própria equipe (como antes).
## Sem dado pessoal: nome do jogo, ID do jogo e o que aparece na ilha.
extends Node

const MQTT := preload("res://scripts/mqtt.gd")
const Q := "dz3d/g1/esp/v3/"   # v3: rede nova (0.99.202) — não mistura com versões antigas
const WAIT0 := 25.0          # tempo da sala quando é criada (segundos)
const EXT := 10.0            # cada equipe que chega garante pelo menos isso de tempo
const MAXW := 60.0           # nenhuma sala espera mais que isso desde que foi criada
const LOCK := 4.0            # nos últimos segundos a sala não aceita mais ninguém
const MAX_P := 100
var max_p := MAX_P           # Deserto Rubro: 50 (mapa_perfil.gd)
const TEAM_WAIT := 45.0       # o dono da equipe espera no máximo isso pelos parceiros na ilha antes de procurar sala
const NL_MAX := 90.0          # parceiro: sem sala e sem aviso do dono por tanto tempo...
const LEAD_LOST := 30.0       # ...e o dono sumido da ilha há pelo menos isso: começa só com a equipe
const GO_REP := 8             # quantas vezes o dono da sala manda o aviso de começar (0,3 s entre um e outro)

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
var _round := ""              # partida combinada no saguão (a mesma para toda a equipe)
var _lead_ms := 0             # última vez que vi o dono da minha equipe na ilha
var _team_ok := true          # dono: a equipe toda já chegou na ilha (ou cansou de esperar)
var _went := {}               # dono de equipe: a partida para onde fui (fica retida para os parceiros)
var _done := false            # já fui para a partida (só repito os avisos enquanto fico mais um pouco)
var _tgo_n := 0
var _rec: Array = []          # parceiros de equipe dos últimos 30 min (cs_queue.gd recentes): ficam do meu lado

func start(team_ids: Array, team_lead: String, team_size: int) -> void:
	me = String(Game.profile.id)
	team = team_ids.duplicate()
	lead = team_lead
	is_lead = lead == me
	tsize = maxi(1, team_size)
	key = Q + "br_%s_%s/" % [String(Game.sel.get("team", "solo")), "r" if bool(Game.sel.get("ranked", true)) else "n"]
	# cada mapa tem a sua fila (o Deserto Rubro é menor: 50 jogadores); a Ilha continua com a chave de sempre
	var PERFIL = load("res://scripts/mapa_perfil.gd")
	if PERFIL.de("br", String(Game.sel.get("map", ""))) == "deserto":
		key = key.trim_suffix("/") + "_d/"
		max_p = PERFIL.jogadores()
	_t0 = _now()
	_solo_dl = _t0 + WAIT0
	var mi = Game.sel.get("match", {})
	if mi is Dictionary and mi.has("seed"):
		_round = "%d_%d" % [int(mi.get("seed", 0)), int(mi.get("t0", 0))]
	_team_ok = not is_lead or team.size() <= 1
	_rec = []
	for id in load("res://scripts/cs_queue.gd").recentes():
		if not team.has(String(id)):
			_rec.append(String(id))
	mq = MQTT.new()
	mq.on_message = _rx
	mq.on_connected = _on_conn
	add_child(mq)
	mq.start("dze_" + me + "_" + str(randi() % 100000))

## hora combinada entre os celulares (a do celular corrigida pela da internet quando ele está com o relógio errado)
static func _now() -> float:
	return preload("res://scripts/banimento.gd").hora_partida()

## completar equipe ligado (no Duo/Trio/Squad, equipes incompletas com isso ligado viram parceiras na partida)
static func _fill() -> bool:
	return bool(Game.sel.get("fill", true))

func _on_conn() -> void:
	mq.subscribe(key + "#")
	if is_lead and team.size() > 1:
		if _went.is_empty():
			mq.publish(key + "tgo/" + me, {}, true)        # apaga o aviso guardado da partida anterior
		else:
			_pub_tgo()

## dono de equipe: guarda no servidor (retido) a partida para onde a equipe vai
func _pub_tgo() -> void:
	if mq and mq.connected and not _went.is_empty():
		mq.publish(key + "tgo/" + me, {"info": _went, "r": _round}, true)

## dono de equipe: todos da equipe já estão na ilha (mandando o estado)? Quem saiu da equipe (ou caiu e o
## saguão já tirou) não é esperado
func _team_here() -> bool:
	var so: Node = get_tree().root.get_node_or_null("Social") if is_inside_tree() else null
	var cur: Array = so.members() if so != null and so.has_method("members") else team
	for id in team:
		if String(id) != me and not players.has(String(id)) and cur.has(String(id)):
			return false
	return true

## quanto falta para começar (segundos) e quantos jogadores na minha sala
func left() -> float:
	if _gone:
		return 0.0
	var r := _cur_room()
	if r.is_empty():
		if mq != null and mq.connected:
			return WAIT0          # ainda sem sala (a equipe chegando na ilha): o relógio fica parado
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

## a ilha vai sair da tela: quem montou a partida (e o dono de equipe, que guardou o aviso para os parceiros)
## continua mais um pouco (fora da cena) repetindo o aviso para ninguém perder; os outros desligam já
func linger() -> void:
	if (_go_sent > 0 or not _went.is_empty()) and mq and mq.connected:
		var root := get_tree().root
		_moving = true
		get_parent().remove_child(self)
		root.add_child(self)
		_moving = false
		get_tree().create_timer(GO_REP * 0.3 + 0.6).timeout.connect(func():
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
			if id == lead:
				_lead_ms = Time.get_ticks_msec()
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
		if _in_room(d, lead):
			_lead_ms = Time.get_ticks_msec()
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
	elif k.begins_with("tgo/"):
		# o dono da minha equipe já foi para a partida (aviso guardado): vou para a mesma, mesmo atrasado
		var info = d.get("info", {})
		if not is_lead and k.substr(4) == lead and _round != "" and String(d.get("r", "")) == _round \
				and info is Dictionary and (info.get("m", []) as Array).has(me):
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
	if _done:
		# já fui para a partida: enquanto fico mais um pouco, repito os avisos (sala e equipe)
		_room_t += dt
		if _room_t >= 0.3 and mq and mq.connected:
			_room_t = 0.0
			if _go_sent > 0 and _go_sent < GO_REP:
				_go_sent += 1
				mq.publish(key + "go/" + me, {"info": _go_info})
			_tgo_n += 1
			if _tgo_n % 3 == 0:
				_pub_tgo()
		return
	# sem internet: começa sozinho (só a minha equipe) no tempo normal; o parceiro de equipe espera mais (a
	# conexão pode voltar e o aviso guardado do dono chegar)
	if mq == null or not mq.connected:
		var wait := 0.0 if is_lead or team.size() <= 1 else NL_MAX - WAIT0
		if room_owner == "" and now >= _solo_dl + wait:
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
		# quem não é dono da equipe só segue o dono (a sala dele, o aviso de começar ou o aviso guardado da
		# equipe). Só começa sozinho (com a equipe) se o dono nunca aparecer ou sumir da ilha por muito tempo
		if room_owner == "" and now - _t0 >= NL_MAX and (_lead_ms == 0 or ms - _lead_ms > int(LEAD_LOST * 1000.0)):
			_go(_alone_info())
		return
	if not _team_ok:
		# dono da equipe: espera todos da equipe chegarem na ilha antes de procurar sala (com limite)
		if _team_here() or now - _t0 >= TEAM_WAIT:
			_team_ok = true
			_t0 = now                  # a procura começa agora
		else:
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
			mq.publish(key + "join/" + best, {"L": me, "m": team, "f": _fill(), "r": _rec})
		return
	# ninguém: abre a minha sala
	my_room = {"o": me, "c": now, "dl": now + WAIT0, "teams": [team.duplicate()], "tf": [_fill()], "tr": [_rec.duplicate()],
		"seed": randi() % 1000000, "max": max_p}
	room_owner = me
	_room_t = 1.0

func _fits(r: Dictionary, now: float) -> bool:
	if float(r.get("dl", 0)) - now < LOCK + 1.0:
		return false
	var n := 0
	for t in r.get("teams", []):
		n += (t as Array).size()
	return n + team.size() <= max_p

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
	if n + m.size() > max_p:
		return
	var tf := _tf()                   # (alinhada com as equipes que já estavam)
	var tr := _tr()
	(my_room.teams as Array).append(m.duplicate())
	tf.append(d.get("f") == true)
	var rr = d.get("r", [])
	tr.append((rr as Array).slice(0, 6) if rr is Array else [])
	# cada chegada garante um pouco mais de espera (até o limite); cheia: começa logo
	my_room.dl = minf(float(my_room.c) + MAXW, maxf(float(my_room.dl), now + EXT))
	if n + m.size() >= max_p:
		my_room.dl = minf(float(my_room.dl), now + LOCK)
	mq.publish(key + "room/" + me, my_room)

## completar equipe de cada equipe da sala (na ordem de chegada; sala sem a lista = ninguém completa)
func _tf() -> Array:
	var tf = my_room.get("tf")
	if not (tf is Array):
		tf = []
		my_room["tf"] = tf
	while (tf as Array).size() < (my_room.teams as Array).size():
		(tf as Array).append(false)
	return tf

## parceiros recentes de cada equipe da sala (alinhada com as equipes; sala sem a lista = ninguém)
func _tr() -> Array:
	var tr = my_room.get("tr")
	if not (tr is Array):
		tr = []
		my_room["tr"] = tr
	while (tr as Array).size() < (my_room.teams as Array).size():
		(tr as Array).append([])
	return tr

## lado de cada equipe na partida: no Duo/Trio/Squad, as equipes incompletas com "completar equipe" ligado
## viram parceiras (juntam no mesmo lado até encher, na ordem de chegada); as outras ficam sozinhas no seu lado.
## Solo: cada um no seu lado (todos inimigos).
## Parceiro de equipe recente (a equipe se desfez numa queda da internet e cada um entrou sozinho) e quem já está
## em outra equipe da sala ficam do mesmo lado, se couber: nunca um contra o outro.
func _sides() -> Dictionary:
	var side := {}
	var abertos := []                 # lados que ainda aceitam parceiros do "completar equipe"
	var cont := {}                    # lado -> quantos
	var rec_l := {}                   # lado -> parceiros recentes de quem está nele
	var ns := 0
	var tf := _tf()
	var tr := _tr()
	var teams: Array = my_room.teams
	for i in teams.size():
		var t: Array = teams[i]
		var rr: Array = tr[i] if i < tr.size() and tr[i] is Array else []
		var novos := []
		for id in t:
			if not side.has(String(id)):
				novos.append(String(id))
		if novos.is_empty():
			continue                      # já estão na sala com a outra equipe deles
		var junta: bool = tsize > 1 and i < tf.size() and tf[i] == true and t.size() < tsize
		var s := -1
		if tsize > 1:
			for l in ns:
				if int(cont[l]) + novos.size() <= tsize and _liga(t, rr, l, side, rec_l[l]):
					s = l
					break
		if s < 0 and junta:
			for l in abertos:
				if int(cont[l]) + novos.size() <= tsize:
					s = int(l)
					break
		if s < 0:
			s = ns
			ns += 1
			cont[s] = 0
			rec_l[s] = {}
			if junta:
				abertos.append(s)
		cont[s] = int(cont[s]) + novos.size()
		for id in novos:
			side[id] = s
		for id in rr:
			rec_l[s][String(id)] = true
	return side

## a equipe t (parceiros recentes rr) tem ligação com o lado l: alguém dela já está nele ou é parceiro recente de
## quem está nele, ou um parceiro recente dela está nele
static func _liga(t: Array, rr: Array, l: int, side: Dictionary, rec_l: Dictionary) -> bool:
	for id in t:
		if int(side.get(String(id), -1)) == l or rec_l.has(String(id)):
			return true
	for id in rr:
		if int(side.get(String(id), -1)) == l:
			return true
	return false

func _start_match(now: float) -> void:
	var ids := []
	var side := _sides()
	for t in my_room.teams:
		for id in t:
			if not ids.has(String(id)):
				ids.append(String(id))
	_go_info = {"seed": int(my_room.seed), "tab": "br", "map": Game.sel.map, "team": Game.sel.team, "m": ids,
		"host": me, "t0": int(now) + 12, "side": side, "fill": bool(Game.sel.get("fill", true))}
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
		"host": lead, "t0": int(_now()) + 10, "side": side, "fill": bool(Game.sel.get("fill", true))}

func _go(info: Dictionary) -> void:
	if _gone and _go_sent == 0:
		return
	if _done:
		return
	_done = true
	_room_t = 0.0
	# dono de equipe: deixa guardado para onde a equipe vai (parceiro atrasado ou que perdeu o aviso vai junto)
	if is_lead and team.size() > 1:
		_went = info.duplicate()
		_pub_tgo()
	if on_go.is_valid():
		var cb := on_go
		on_go = Callable()
		cb.call(info)
