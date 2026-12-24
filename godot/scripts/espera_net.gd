## BUSCA DE JOGADORES NA ILHA DE ESPERA (Battle Royale): junta numa mesma partida as equipes de verdade que
## estão esperando ao mesmo tempo no mesmo modo (Solo/Dupla/Trio/Squad, Ranqueada ou Normal).
##  - cada aparelho manda o próprio estado na ilha (posição, animação, roupa) para os outros se verem;
##  - o dono de cada equipe (ou quem está sozinho) procura uma "sala" aberta: entra na mais antiga que ainda
##    cabe a equipe; sem nenhuma, cria a sua. Quem criou a sala é o dono dela: aceita as equipes que chegam,
##    e cada chegada dá mais um pouco de tempo (até um limite); sala cheia começa logo;
##  - acabou o tempo: o dono monta a partida (semente, todos os jogadores e a equipe de cada um) e manda para
##    todos da sala. Quem faltar para os 100 vira bot (main.gd);
##  - equipe de amigos: o dono da equipe só procura sala depois que todos da equipe chegaram na ilha (celular
##    mais lento não fica para trás); cada um da equipe, quando vai para a partida, deixa guardado no servidor
##    (retido) o aviso da partida dele, e quem da equipe ainda estiver na ilha (atrasado, sem internet na hora ou
##    que perdeu o aviso) entra na mesma partida. O primeiro aviso da equipe vale para todos;
##  - sem internet: espera o tempo normal e começa só com a própria equipe (como antes). Só conta como sem internet
##    depois de um tempo SEGUIDO sem conexão (ela cai e volta em segundos). A equipe começa na hora combinada no
##    saguão (a mesma nos dois celulares): quem chega depois entra atrasado na mesma partida, no mesmo ponto do avião
##    e da zona, e não numa outra começando do zero.
## Os tempos de espera daqui contam pelo relógio do celular desde que o jogo abriu (não pula quando a hora da internet
## corrige a do celular, conta.gd); a hora combinada (banimento.gd hora_partida) só vale para o que os celulares
## precisam ter igual: começo da partida e prazo das salas nas mensagens.
## Sem dado pessoal: nome do jogo, ID do jogo e o que aparece na ilha.
extends Node

const MQTT := preload("res://scripts/mqtt.gd")
const Q := "dz3d/g1/esp/v4/"   # v4: pacote (0.99.228) e a versão (build) na chave — não mistura com versões antigas
const WAIT0 := 25.0          # tempo da sala quando é criada (segundos)
const EXT := 10.0            # cada equipe que chega garante pelo menos isso de tempo
const MAXW := 60.0           # nenhuma sala espera mais que isso desde que foi criada
const LOCK := 4.0            # nos últimos segundos a sala não aceita mais ninguém
const MAX_P := 100
var max_p := MAX_P           # Deserto Rubro: 50 (mapa_perfil.gd)
const TEAM_WAIT := 45.0       # o dono da equipe espera isso pelos parceiros na ilha (desde a 1ª conexão) antes de procurar sala
const TEAM_MAX := 80.0        # ...e até isso enquanto um parceiro que falta ainda está a caminho (online ou visto agora há pouco)
const NL_MAX := 90.0          # equipe: sem sala e sem aviso da equipe por tanto tempo na ilha...
const LEAD_LOST := 30.0       # ...e (parceiro) o dono sumido da ilha há pelo menos isso: começa só com a equipe
const GO_REP := 8             # quantas vezes o dono da sala manda o aviso de começar (0,3 s entre um e outro)
const OFF_MIN := 18.0         # sem conexão por tanto tempo SEGUIDO antes de começar só com a equipe
const VOLTA_OK := 3.0         # a conexão só conta como de volta depois de ficar de pé isso (a que pisca não zera a conta)
const SO_T0 := 120            # partida só da equipe: começa nesta hora depois da combinada no saguão (igual nos celulares)
const SO_TARDE := 60          # ...valendo até este atraso (mais tarde: começa agora, a partida já estaria longe)
const SO_ANTES := 10.0        # sai da ilha isso antes do começo (o tempo de carregar a partida)
const TGO_ESPERA := 2.0       # parceiro: chegou o aviso de começar de uma sala; espera isso pelo aviso do dono
const RE_TGO := 4.0           # equipe sem sala: pede de novo os avisos guardados da equipe a cada tanto
const LINGER_MAX := 60.0      # já foi para a partida sem conexão: espera ela voltar até isso para deixar os avisos
const GO_VELHO := 60.0        # aviso de começar com o começo há mais que isso: velho (partida que já foi)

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
var rooms := {}               # dono -> sala (com "seen" e "dlm": o prazo dela no relógio deste celular)
var room_owner := ""          # sala em que a minha equipe está
var my_room := {}             # minha sala (quando eu sou o dono)
var _st_t := 0.0
var _room_t := 0.0
var _join_t := 0.0
var _go_sent := 0
var _go_info := {}
var _gone := false
var _moving := false
var _round := ""              # partida combinada no saguão (a mesma para toda a equipe)
var _lead_ms := 0             # última vez que vi o dono da minha equipe na ilha
var _team_ok := true          # dono: a equipe toda já chegou na ilha (ou cansou de esperar)
var _went := {}               # equipe: a partida para onde fui (fica retida para os parceiros)
var _done := false            # já fui para a partida (só repito os avisos enquanto fico mais um pouco)
var _tgo_n := 0
var _tgo_ok := false          # o servidor devolveu o meu aviso da equipe: ficou guardado (pode desligar)
var _rec: Array = []          # parceiros de equipe dos últimos 30 min (cs_queue.gd recentes): ficam do meu lado
# relógio do celular (Time.get_ticks_msec): não pula quando a hora da internet corrige a do celular
var _ini_ms := 0              # a ilha começou
var _busca_ms := 0            # a procura de sala começou
var _solo_ms := 0             # sem internet (sozinho): quando começa
var _con1_ms := 0             # 1ª conexão na ilha (a espera da equipe conta daqui)
var _off_ms := 0              # desde quando estou sem conexão (0 = conectado)
var _on_ms := 0               # desde quando a conexão está de pé
var _c_ms := 0                # minha sala: quando abriu
var _dl_ms := 0               # minha sala: quando começa
var _visto := {}              # parceiro de equipe -> última vez que apareceu na ilha
var _go_pend := {}            # parceiro: aviso de começar de uma sala esperando um instante o aviso do dono
var _go_pend_ms := 0
var _re_tgo_ms := 0
var _so_t0 := 0               # começo só da equipe já decidido: a hora combinada (0 = não)
var _linger_ms := 0           # fora da cena repetindo os avisos desde
var _fim_ms := 0
static var _ficando: Array = []   # ilhas anteriores ainda fora da cena deixando os avisos

func start(team_ids: Array, team_lead: String, team_size: int) -> void:
	# a ilha da partida anterior que ainda esperava a conexão para deixar os avisos: já não vale (outra partida)
	for n in _ficando.duplicate():
		if is_instance_valid(n) and n != self:
			n.call("_fim")
	_ficando.clear()
	me = String(Game.profile.id)
	team = team_ids.duplicate()
	lead = team_lead
	is_lead = lead == me
	tsize = maxi(1, team_size)
	key = Q + "b%d/" % int(Game.version.get("build", 0)) + "br_%s_%s/" % [String(Game.sel.get("team", "solo")), "r" if bool(Game.sel.get("ranked", true)) else "n"]
	# cada mapa tem a sua fila (o Deserto Rubro é menor: 50 jogadores); a Ilha continua com a chave de sempre
	var PERFIL = load("res://scripts/mapa_perfil.gd")
	if PERFIL.de("br", String(Game.sel.get("map", ""))) == "deserto":
		key = key.trim_suffix("/") + "_d/"
		max_p = PERFIL.jogadores()
	_ini_ms = Time.get_ticks_msec()
	_busca_ms = _ini_ms
	_solo_ms = _ini_ms + int(WAIT0 * 1000.0)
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
	if _con1_ms == 0:
		_con1_ms = Time.get_ticks_msec()
	if _done:
		_tgo_confere()             # já fui (fora da cena): só deixo o aviso da equipe, sem ouvir a ilha
		return
	_busca_ms = Time.get_ticks_msec()   # (re)conectou: olha as salas abertas de novo antes de abrir a minha
	mq.subscribe(key + "#")
	if team.size() > 1:
		_re_tgo_ms = Time.get_ticks_msec()
		if _went.is_empty():
			mq.publish(key + "tgo/" + me, {}, true)        # apaga o aviso guardado da partida anterior
		else:
			_pub_tgo()

## equipe: guarda no servidor (retido) a partida para onde fui
func _pub_tgo() -> void:
	if mq and mq.connected and not _went.is_empty():
		mq.publish(key + "tgo/" + me, {"info": _went, "r": _round}, true)

## já fui: deixa o aviso da equipe e assina o meu próprio tópico dele para ver o servidor devolver (só aí ele ficou
## guardado; numa conexão morta que ainda parece viva o aviso some sem ninguém saber)
func _tgo_confere() -> void:
	if mq == null or not mq.connected or _went.is_empty() or _tgo_ok:
		return
	mq.subscribe(key + "tgo/" + me)
	_pub_tgo()

## o aviso que o servidor devolveu é o da partida para onde fui agora?
func _tgo_igual(d: Dictionary) -> bool:
	var info = d.get("info", {})
	return info is Dictionary and String(d.get("r", "")) == _round and int(info.get("t0", 0)) == int(_went.get("t0", 0)) \
			and String(info.get("host", "")) == String(_went.get("host", "")) \
			and int(info.get("seed", -1)) == int(_went.get("seed", -2))

## dono de equipe: todos da equipe já estão na ilha (mandando o estado)? Quem saiu da equipe (ou caiu e o
## saguão já tirou) não é esperado
func _team_here() -> bool:
	var so: Node = get_tree().root.get_node_or_null("Social") if is_inside_tree() else null
	var cur: Array = so.members() if so != null and so.has_method("members") else team
	for id in team:
		if String(id) != me and not players.has(String(id)) and cur.has(String(id)):
			return false
	return true

## dono: ainda espera a equipe chegar na ilha? TEAM_WAIT desde a 1ª conexão (antes dela não dá para ver ninguém) e até
## TEAM_MAX enquanto quem falta ainda está a caminho: online (carregando a ilha) ou visto na ilha agora há pouco (a
## conexão dele caiu e está voltando)
func _team_espera(ms: int) -> bool:
	if _con1_ms == 0:
		return true
	var t := ms - _con1_ms
	if t < int(TEAM_WAIT * 1000.0):
		return true
	return t < int(TEAM_MAX * 1000.0) and _a_caminho(ms)

func _a_caminho(ms: int) -> bool:
	var so: Node = get_tree().root.get_node_or_null("Social") if is_inside_tree() else null
	var cur: Array = so.members() if so != null and so.has_method("members") else team
	for id in team:
		var s := String(id)
		if s == me or players.has(s) or not cur.has(s):
			continue
		if ms - int(_visto.get(s, -100000)) < 20000:
			return true
		if so != null and so.has_method("is_online") and bool(so.is_online(s)):
			return true
	return false

## quanto falta para começar (segundos) e quantos jogadores na minha sala
func left() -> float:
	if _gone or _done:
		return 0.0
	var ms := Time.get_ticks_msec()
	if _so_t0 > 0:
		return maxf(0.0, float(_so_t0) - SO_ANTES - _now())
	var r := _cur_room()
	if r.is_empty():
		if team.size() > 1 or (mq != null and mq.connected):
			return WAIT0          # ainda sem sala (a equipe chegando na ilha): a ilha mostra que está aguardando
		var fim := _solo_ms
		if _off_ms > 0:
			fim = maxi(fim, _off_ms + int(OFF_MIN * 1000.0))
		return maxf(0.0, float(fim - ms) / 1000.0)
	return maxf(0.0, float(_dl_de(r) - ms) / 1000.0)

## a ilha mostra que está aguardando no lugar do relógio parado: 1 = dono esperando a equipe chegar na ilha (ou a
## conexão voltar), 2 = parceiro esperando o dono (a sala dele ou o aviso guardado da equipe), 0 = relógio normal
func aguardando() -> int:
	if _gone or _done or team.size() <= 1 or _so_t0 > 0 or not _cur_room().is_empty():
		return 0
	if is_lead:
		return 1 if not _team_ok or mq == null or not mq.connected else 0
	return 2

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

## prazo da sala (a minha ou a que eu sigo) no relógio deste celular
func _dl_de(r: Dictionary) -> int:
	if room_owner == me and not my_room.is_empty() and r.get("o", "") == me:
		return _dl_ms
	return int(r.get("dlm", 0))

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

## a ilha vai sair da tela: quem montou a partida (repete o aviso de começar) e quem é de equipe (deixa guardado
## para onde foi, até o servidor devolver o aviso) continuam mais um pouco fora da cena. Sem conexão na hora, esperam
## ela voltar (até LINGER_MAX) para deixar os avisos. Os outros desligam já. (A conexão é a mesma do jogo todo: mudar
## de pai não derruba nada)
func linger() -> void:
	if not _done or (_go_sent == 0 and _went.is_empty()):
		stop()
		return
	_linger_ms = Time.get_ticks_msec()
	_room_t = 0.0
	_ficando.append(self)
	if mq and mq.connected:
		mq.publish(key + "s/" + me, {})              # sumo da ilha dos outros já
		mq.unsubscribe(key + "#")                    # não preciso mais ouvir a ilha
		for id in team:
			if String(id) != me:
				mq.unsubscribe(key + "tgo/" + String(id))
		_tgo_confere()                               # (equipe) até o servidor devolver o meu aviso
	var root := get_tree().root
	_moving = true
	get_parent().remove_child(self)
	root.add_child(self)
	_moving = false

## acabou de deixar os avisos (ou a conexão não voltou a tempo): desliga
func _fim() -> void:
	_ficando.erase(self)
	if not _gone:
		stop()
	if not is_queued_for_deletion():
		queue_free()

func _exit_tree() -> void:
	if not _gone and not _moving:
		stop()

# ---------------- receber ----------------
func _rx(topic: String, d: Dictionary) -> void:
	if _done:
		# já fui: só interessa o servidor devolvendo o meu aviso da equipe (ficou guardado)
		if not _went.is_empty() and topic == key + "tgo/" + me and _tgo_igual(d):
			_tgo_ok = true
		return
	var k := topic.substr(key.length())
	if k.begins_with("s/"):
		var id := k.substr(2)
		if id == me:
			return
		if d.is_empty():
			players.erase(id)
		else:
			var ms := Time.get_ticks_msec()
			players[id] = {"st": d, "last": ms}
			if id == lead:
				_lead_ms = ms
			if team.has(id):
				_visto[id] = ms
	elif k.begins_with("room/"):
		var o := k.substr(5)
		if o == me:
			return
		if bool(d.get("x", false)) or d.is_empty():
			rooms.erase(o)
			if room_owner == o:
				room_owner = ""
			return
		var ms := Time.get_ticks_msec()
		d["seen"] = ms
		d["dlm"] = ms + int((float(d.get("dl", 0.0)) - _now()) * 1000.0)
		rooms[o] = d
		if _in_room(d, lead):
			_lead_ms = ms
		# a minha equipe entrou nesta sala
		if room_owner != o and _in_room(d, lead):
			if room_owner == me:
				_close_mine()
			room_owner = o
	elif k.begins_with("join/"):
		if k.substr(5) == me and room_owner == me:
			_accept(d)
	elif k.begins_with("go/"):
		var info = d.get("info", {})
		if not (info is Dictionary) or not (info.get("m", []) as Array).has(me):
			return
		if float(info.get("t0", 0)) < _now() - GO_VELHO:
			return                                    # aviso de uma partida que já começou faz tempo
		if not is_lead and team.size() > 1 and k.substr(3) != lead:
			# parceiro: a equipe pode estar em duas salas ao mesmo tempo; espera um instante o aviso do dono e vai para
			# a mesma partida que ele (sem o aviso dele, vai nesta)
			if _go_pend.is_empty():
				_go_pend = info
				_go_pend_ms = Time.get_ticks_msec()
			return
		_go(info)
	elif k.begins_with("tgo/"):
		# alguém da minha equipe já foi para a partida (aviso guardado): vou para a mesma, mesmo atrasado
		var id := k.substr(4)
		var info = d.get("info", {})
		if id != me and team.has(id) and _round != "" and String(d.get("r", "")) == _round \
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
	if _done:
		if _linger_ms > 0:
			_linger_tick(dt)
		return
	var ms := Time.get_ticks_msec()
	var now := _now()
	var ok: bool = mq != null and mq.connected
	# desde quando estou sem conexão (a que volta e cai de novo em poucos segundos não zera a conta)
	if ok:
		if _on_ms == 0:
			_on_ms = ms
		if _off_ms > 0 and ms - _on_ms >= int(VOLTA_OK * 1000.0):
			_off_ms = 0
		_st_t += dt
		if _st_t >= _st_cada():
			_st_t = 0.0
			_send_state()
	else:
		_on_ms = 0
		if _off_ms == 0:
			_off_ms = ms
	# salas e jogadores que pararam de dar notícia (sem conexão também: sala sem notícia não vale mais)
	for o in rooms.keys():
		if ms - int(rooms[o].get("seen", 0)) > 5000:
			rooms.erase(o)
			if room_owner == o:
				room_owner = ""
	var some := maxi(6000, int(_st_cada() * 4000.0))     # sumiu da ilha (com muita gente cada um manda menos)
	for id in players.keys():
		if ms - int(players[id].last) > some:
			players.erase(id)
	# parceiro: o aviso de começar de uma sala esperou o do dono e ele não veio: vou nesse
	if not _go_pend.is_empty() and ms - _go_pend_ms >= int(TGO_ESPERA * 1000.0):
		_go(_go_pend)
		return
	# equipe sem sala: pede de novo os avisos guardados da equipe (assinar de novo faz o servidor mandar outra vez a
	# mensagem retida: o aviso que chegou enquanto a conexão estava ruim não fica perdido)
	if ok and team.size() > 1 and _sem_sala(ms) and ms - _re_tgo_ms >= int(RE_TGO * 1000.0):
		_re_tgo_ms = ms
		var l := []
		for id in team:
			if String(id) != me:
				l.append(key + "tgo/" + String(id))
		mq.subscribe_many(l)
	# começar só com a minha equipe (sem internet por um tempo seguido; parceiro: o dono sumiu da ilha)
	if _so_quer(ms, ok):
		if _so_t0 == 0:
			_so_t0 = _so_hora(now)
		if now >= float(_so_t0) - SO_ANTES:
			_go(_alone_info(_so_t0))
			return
	else:
		_so_t0 = 0
	if not ok:
		_sem_conexao(ms, now)
		return
	if not is_lead:
		# quem não é dono da equipe só segue o dono (a sala dele, o aviso de começar ou o aviso guardado da
		# equipe). Só começa sozinho (com a equipe) se o dono nunca aparecer ou sumir da ilha por muito tempo
		return
	if not _team_ok:
		# dono da equipe: espera todos da equipe chegarem na ilha antes de procurar sala (com limite)
		if _team_here() or not _team_espera(ms):
			_team_ok = true
			_busca_ms = ms             # a procura começa agora
		else:
			return
	if room_owner == me:
		_owner_tick(dt, ms, now)
	elif room_owner == "":
		_search(dt, ms, now)
	else:
		# estou na sala de outro: se ela não começar no tempo dela (dono sumiu), procura de novo
		var r: Dictionary = rooms.get(room_owner, {})
		if not r.is_empty() and ms > int(r.get("dlm", 0)) + 8000:
			rooms.erase(room_owner)
			room_owner = ""

## sem conexão: o dono de uma sala com outras equipes começa na hora dela (o aviso sai quando a conexão voltar); a
## sala só com a minha equipe fecha depois de um tempo sem conexão (a equipe vai pelo começo combinado)
func _sem_conexao(ms: int, now: float) -> void:
	if room_owner != me or my_room.is_empty():
		return
	if (my_room.teams as Array).size() > 1:
		if ms >= _dl_ms:
			_start_match(now)
	elif _off_ms > 0 and ms - _off_ms >= int(OFF_MIN * 1000.0):
		my_room = {}
		room_owner = ""

## sem sala para seguir (ou a que eu seguia já passou da hora e o aviso não veio)
func _sem_sala(ms: int) -> bool:
	if room_owner == "":
		return true
	if room_owner == me:
		return false
	var r: Dictionary = rooms.get(room_owner, {})
	return r.is_empty() or ms > int(r.get("dlm", 0))

## começar só com a minha equipe? Sozinho: sem conexão (um tempo seguido) no tempo normal. Equipe: depois de NL_MAX
## na ilha, sem conexão um tempo seguido (dono e parceiro esperam igual) ou, conectado, com o dono sumido da ilha
func _so_quer(ms: int, ok: bool) -> bool:
	if room_owner != "":
		return false
	var fora := not ok and _off_ms > 0 and ms - _off_ms >= int(OFF_MIN * 1000.0)
	if team.size() <= 1:
		return fora and ms >= _solo_ms
	if ms - _ini_ms < int(NL_MAX * 1000.0):
		return false
	if not ok:
		return fora
	return not is_lead and (_lead_ms == 0 or ms - _lead_ms > int(LEAD_LOST * 1000.0))

## começo da partida só da equipe: a hora combinada no saguão + SO_T0, a mesma nos celulares da equipe (quem desiste
## antes espera essa hora na ilha; quem desiste depois entra atrasado na mesma partida). Sozinho, ou tarde demais
## para isso: agora (mais o tempo de carregar)
func _so_hora(now: float) -> int:
	var mi = Game.sel.get("match", {})
	if team.size() > 1 and mi is Dictionary and int(mi.get("t0", 0)) > 0:
		var t := int(mi.get("t0", 0)) + SO_T0
		if now <= float(t + SO_TARDE) and float(t) - now <= 150.0:
			return t
	return int(now + SO_ANTES)

## de quanto em quanto tempo mando a minha posição na ilha: a ilha usa a conexão única do celular (a mesma dos amigos,
## convites e do aviso de começar), e o servidor público atrasa tudo de quem recebe mais de ~20 mensagens por segundo.
## Cada um recebe a posição de todos: com mais gente na ilha, cada um manda menos (no total ~10 por segundo chegando em
## cada um; 2 na ilha: 3,3/s cada; 10: 1/s). Os bonecos andam suave entre uma e outra (espera.gd)
func _st_cada() -> float:
	return clampf(float(players.size() + 1) / 10.0, 0.3, 2.5)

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
func _search(dt: float, ms: int, now: float) -> void:
	if ms - _busca_ms < 1500:
		return
	var best := ""
	var bc := INF
	for o in rooms:
		var r: Dictionary = rooms[o]
		if not _fits(r, ms):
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
	_c_ms = ms
	_dl_ms = ms + int(WAIT0 * 1000.0)
	my_room = {"o": me, "c": now, "dl": now + WAIT0, "teams": [team.duplicate()], "tf": [_fill()], "tr": [_rec.duplicate()],
		"seed": randi() % 1000000, "max": max_p}
	room_owner = me
	_room_t = 1.0

func _fits(r: Dictionary, ms: int) -> bool:
	if int(r.get("dlm", 0)) - ms < int((LOCK + 1.0) * 1000.0):
		return false
	var n := 0
	for t in r.get("teams", []):
		n += (t as Array).size()
	return n + team.size() <= max_p

## dono da sala: publica a sala, junta com uma sala mais antiga se a minha só tem a minha equipe, e começa no fim
func _owner_tick(dt: float, ms: int, now: float) -> void:
	# outra sala mais antiga aberta e eu sozinho na minha: fecho a minha e vou para lá
	if (my_room.teams as Array).size() == 1:
		for o in rooms:
			var r: Dictionary = rooms[o]
			var c := float(r.get("c", now))
			if _fits(r, ms) and (c < float(my_room.c) or (c == float(my_room.c) and String(o) < me)):
				_close_mine()
				room_owner = ""
				_join_t = 0.0
				return
	if ms >= _dl_ms:
		_start_match(now)
		return
	_room_t += dt
	if _room_t >= 1.0:
		_room_t = 0.0
		_pub_room(ms, now)

## publica a minha sala: o prazo conta aqui pelo relógio do celular e vai na mensagem pela hora combinada
func _pub_room(ms: int, now: float) -> void:
	my_room.dl = now + float(_dl_ms - ms) / 1000.0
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
	var ms := Time.get_ticks_msec()
	var L := String(d.get("L", ""))
	var m: Array = d.get("m", [L])
	if L == "" or m.is_empty() or ms > _dl_ms - int(LOCK * 1000.0):
		return
	if _in_room(my_room, L):
		_pub_room(ms, _now())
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
	_dl_ms = mini(_c_ms + int(MAXW * 1000.0), maxi(_dl_ms, ms + int(EXT * 1000.0)))
	if n + m.size() >= max_p:
		_dl_ms = mini(_dl_ms, ms + int(LOCK * 1000.0))
	_pub_room(ms, _now())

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
	if mq and mq.connected:
		mq.publish(key + "go/" + me, {"info": _go_info})
	_go(_go_info)

## partida só com a minha equipe (ninguém mais / sem internet). Equipe: semente e dono do saguão e o começo
## combinado (_so_hora): os dois celulares que desistirem caem na mesma partida e no mesmo tempo dela
func _alone_info(t0 := 0) -> Dictionary:
	var side := {}
	for id in team:
		side[String(id)] = 0
	var mi = Game.sel.get("match", {})
	var seed := int(mi.get("seed", randi() % 1000000)) if mi is Dictionary else randi() % 1000000
	if t0 <= 0:
		t0 = _so_hora(_now())
	return {"seed": seed, "tab": "br", "map": Game.sel.map, "team": Game.sel.team, "m": team.duplicate(),
		"host": lead, "t0": t0, "side": side, "fill": bool(Game.sel.get("fill", true))}

func _go(info: Dictionary) -> void:
	if _gone and _go_sent == 0:
		return
	if _done:
		return
	_done = true
	_room_t = 0.0
	_so_t0 = 0
	_go_pend = {}
	# a minha sala não é a desta partida (fui com a equipe para outra): fecho já (quem estava nela procura outra)
	if room_owner == me and _go_sent == 0:
		_close_mine()
	# equipe: deixa guardado para onde fui (parceiro atrasado, sem internet na hora ou que perdeu o aviso vai junto)
	if team.size() > 1:
		_went = info.duplicate()
		_pub_tgo()
	if on_go.is_valid():
		var cb := on_go
		on_go = Callable()
		cb.call(info)

## já fui para a partida (fora da cena): repito o aviso de começar (dono da sala) e deixo o aviso da equipe até o
## servidor devolver ele (ficou guardado); sem conexão, espero ela voltar. Tudo até LINGER_MAX
func _linger_tick(dt: float) -> void:
	var ms := Time.get_ticks_msec()
	if _fim_ms > 0:
		if ms >= _fim_ms:
			_fim()
		return
	if ms - _linger_ms > int(LINGER_MAX * 1000.0):
		_fim()
		return
	if mq == null or not mq.connected:
		return
	_room_t += dt
	if _room_t < 0.3:
		return
	_room_t = 0.0
	if _go_sent > 0 and _go_sent < GO_REP:
		_go_sent += 1
		mq.publish(key + "go/" + me, {"info": _go_info})
	if not _went.is_empty() and not _tgo_ok:
		_tgo_n += 1
		if _tgo_n <= 7:
			if _tgo_n % 3 == 1:
				_pub_tgo()                 # mais 3 vezes, 0,9 s entre uma e outra
		elif _tgo_n % 15 == 0:
			# o servidor não devolveu: confere já se a conexão vive (a morta cai, volta e o aviso sai de novo)
			_pub_tgo()
			mq.conferir()
	if (_go_sent == 0 or _go_sent >= GO_REP) and (_went.is_empty() or _tgo_ok):
		_fim_ms = ms + 600             # um instante para o último aviso sair
