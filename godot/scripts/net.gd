## VILA DE TREINO ONLINE: todo mundo que estiver na Vila se encontra e se vê (e troca tiro).
##  - conexão: mqtt.gd com conexão própria (o estado 10x por segundo tem o limite de envio dela, sem atrasar amigos e
##    convites na conexão única do celular);
##  - cada jogador manda posição, giro do corpo, animação, postura e arma 10 vezes por segundo;
##  - os outros aparecem com o mesmo personagem e as mesmas animações, sem nome em cima da cabeça (na Vila todo mundo
##    é inimigo; nome em cima da cabeça só de parceiro, como no Battle Royale e no Contra Squad);
##  - tiro: o som e o traçante aparecem para todos; quem acerta manda o dano para quem levou (cabeça em
##    dobro); morreu, volta em 3 s em outro ponto da Vila; contador de online e de abates no alto;
##  - arma do outro nas duas mãos, com a boca para a frente (remote_arms.gd), levantada quando ele mira/atira;
##  - granada: quem joga avisa (saiu da mão, estourou onde); a mesma granada voa e estoura aqui também, e o
##    dano/cegueira/fogo no meu jogador é contado aqui (quem jogou fica com o abate).
## Nenhum dado pessoal: só o nome do jogador no jogo e um número sorteado a cada entrada.
##
## CONEXÃO (0.99.226): antes a Vila abria uma conexão só dela a cada entrada (por cima da do saguão), sempre pelo nome
## do servidor: no 4G com IPv6 a tentativa ficava pendurada para sempre (o servidor não atende IPv6), o servidor
## público deixava sem resposta metade das entradas novas (e a tentativa fechada por falta de resposta podia ficar
## "fechando" sem fim, sem tentar de novo) e uma conexão morta sem aviso (trocou de Wi-Fi para 4G) continuava
## "aberta" sem passar nada, sem ninguém perceber. Cada um ficava sozinho na Vila com o contador em 1.
## Agora a Vila usa mqtt.gd (pelo IPv4, entrada sem resposta tentada de novo, conexão morta trocada sozinha, limite
## de envio do servidor público respeitado): a cada entrada da conexão assina de novo e manda o estado na hora. Quem some sem o "tchau" (conexão
## caiu, jogo fechou) sai da lista quando o estado dele para de chegar (SUMIU_MS); voltou, aparece de novo.
## Tópicos e mensagens iguais aos de antes (quem ainda está na versão anterior se encontra com quem está nesta).
extends Node3D

const TOPIC := "dz3d/g1/trn/"
const DZModels = preload("res://scripts/models.gd")
const LG := preload("res://scripts/lang.gd")
const RA = preload("res://scripts/remote_arms.gd")
const MQTT := preload("res://scripts/mqtt.gd")
const SUMIU_MS := 5000      # estado dele sem chegar há 5 s: sai da lista (caiu ou fechou o jogo sem o "tchau")
const CALADOS_MS := 2500    # todos os outros calados há 2,5 s de uma vez: confere já se a MINHA conexão vive
const CONFERE_MS := 10000   # (no máximo uma conferida a cada 10 s)

var player
var gun
var room := "vila"
var id := ""
var kills := 0
var mq: Node = null         # conexão da Vila (mqtt.gd)
## conectado agora
var connected: bool:
	get:
		return is_instance_valid(mq) and bool(mq.connected)
var _send_t := 0.0
var _rx_ms := 0             # quando chegou o último estado de outro jogador
var _conf_ms := 0           # quando conferi a conexão pela última vez
var peers := {}             # id -> {n, model, ap, tag, pos, tpos, rot, trot, anim, last, dead, hp, wpn, hand, aim, pt}
var _gid := 0               # número das minhas granadas
var on_killed: Callable     # HUD: aviso de abate

func setup(p, g) -> void:
	player = p
	gun = g
	var c := "abcdefghijklmnopqrstuvwxyz0123456789"
	for i in 10:
		id += c[randi() % c.length()]
	mq = MQTT.new()
	mq.name = "MqVila"
	mq.compartilhar = false                     # conexão própria: estado 10x por segundo + tiros têm o limite de envio dela
	var eu := TOPIC + room + "/"
	# a volta do que eu mesmo mando (estado 10 vezes por segundo, tiros e granadas) nem é lida (mqtt.gd pula_eco)
	mq.pula_eco = {eu + "s/" + id: [], eu + "f/" + id: [], eu + "g/" + id: []}
	mq.on_message = _msg
	mq.on_connected = _entrou
	add_child(mq)
	mq.start("dzg_" + id)      # conexão própria com nome sorteado a cada entrada (duas Vilas nunca derrubam uma à outra)

func count() -> int:
	return 1 + peers.size()

# ---------------- conexão (mqtt.gd) ----------------
## a conexão entrou (também a cada reconexão, e logo ao chegar se ela já estava de pé): a conexão nova começa sem
## nada assinado, então assina tudo de novo e manda o meu estado já (quem está na Vila me vê na hora)
func _entrou() -> void:
	if not is_instance_valid(mq):
		return
	mq.subscribe_many([TOPIC + room + "/s/+", TOPIC + room + "/f/+", TOPIC + room + "/g/+", TOPIC + "h/" + id,
		TOPIC + "k/" + id])
	_send_t = 1.0

func _msg(topic: String, data: Dictionary) -> void:
	if topic.begins_with(TOPIC):
		_rx(topic.substr(TOPIC.length()), data)

func _pub(topic: String, msg: Dictionary) -> void:
	if connected:
		mq.publish(TOPIC + topic, msg)

# ---------------- mensagens ----------------
## emote do outro jogador (scripts/emotes.gd): o som começa junto com o clipe e para se ele sair do emote antes do fim
func _emote_som(e: Dictionary, anim: String) -> void:
	var EM = preload("res://scripts/emotes.gd")
	var md = e.get("model")
	if not (md is Node3D) or not is_instance_valid(md):
		return
	var id: String = EM.by_clip(anim)
	if id != "":
		EM.play_sfx(id, md)
	elif String(e.get("anim", "")).begins_with("Emote_"):
		EM.stop_sfx(md)

func _rx(k: String, m: Dictionary) -> void:
	var rp := room + "/"
	if k.begins_with(rp + "s/"):
		var pid := k.substr(rp.length() + 2)
		if pid == id:
			return
		if m.get("bye", false):
			_drop(pid)
			return
		_rx_ms = Time.get_ticks_msec()
		var e: Dictionary = peers.get(pid, {})
		if e.is_empty():
			e = _make_peer(pid, m)
		LG.nome(m.get("n", ""))              # nome de jogador não se traduz
		e.n = String(m.get("n", "Jogador")).substr(0, 18)
		(e.tag as Label3D).text = e.n
		e.tpos = Vector3(float(m.get("x", 0)), float(m.get("y", 0)), float(m.get("z", 0)))
		e.trot = float(m.get("r", 0))
		e.last = Time.get_ticks_msec()
		e.hp = float(m.get("hp", 100))
		var st = m.get("st", 0)
		e["st"] = clampi(int(st), 0, 2) if (st is int or st is float) else 0   # postura (cápsula do tiro); versão antiga: em pé
		var dead: bool = bool(m.get("d", false))
		var anim: String = "Death" if dead else String(m.get("a", "Idle"))
		if anim != e.anim and e.ap and (e.ap as AnimationPlayer).has_animation(anim):
			_emote_som(e, anim)
			e.anim = anim
			(e.ap as AnimationPlayer).play(anim, 0.2)
		e.dead = dead
		preload("res://scripts/asa.gd").rede(e, anim, self)     # asa de planar dele: aberta enquanto plana, poeira no pouso
		e["aim"] = int(m.get("ai", 0)) == 1           # arma levantada (mirando/atirando)
		e["pt"] = float(m.get("pt", 0.0))              # ângulo da mira
		var ln = m.get("ln", 0.0)
		e["ln"] = clampf(float(ln), -1.0, 1.0) if (ln is int or ln is float) else 0.0   # inclinado para o lado (inclinar.gd)
		RA.set_gun(e, String(m.get("w", "")), String(m.get("ws", "")), String(m.get("g", "")))
		var shirt := String(m.get("o", ""))
		if shirt != String(e.get("shirt", "")):
			e["shirt"] = shirt                 # roupa que o outro jogador vestiu no lobby
			load("res://scripts/outfit.gd").apply(e.model, shirt)
		var shoes := String(m.get("t", ""))
		if shoes != String(e.get("shoes", "")):
			e["shoes"] = shoes                 # calçado que o outro jogador calçou
			load("res://scripts/outfit.gd").apply_shoes(e.model, shoes)
		var pants := String(m.get("p", ""))
		if pants != String(e.get("pants", "")):
			e["pants"] = pants                 # calça que o outro jogador vestiu
			load("res://scripts/outfit.gd").apply_pants(e.model, pants)
		var ac := String(m.get("ac", ""))
		if ac != String(e.get("ac", "")):
			e["ac"] = ac                       # óculos e máscara
			load("res://scripts/outfit.gd").apply_acc_code(e.model, ac)
	elif k.begins_with(rp + "f/"):
		var e2: Dictionary = peers.get(k.substr(rp.length() + 2), {})
		if e2.is_empty():
			return
		var o := Vector3(float(m.o[0]), float(m.o[1]), float(m.o[2]))
		var p := Vector3(float(m.p[0]), float(m.p[1]), float(m.p[2]))
		if gun:
			gun._tracer(o, p)
			gun.remote_shot_sound(o, String(m.get("w", "")), int(m.get("s", 0)) == 1, "R:" + k.substr(rp.length() + 2), true)
	elif k.begins_with(rp + "g/"):          # granada de outro jogador: saiu da mão / estourou
		var gp := k.substr(rp.length() + 2)
		if gp != id and gun:
			if String(m.get("e", "")) == "b":
				gun.remote_boom(gp, m, true)
			else:
				gun.remote_nade(gp, m, true)
	elif k == "h/" + id:                  # levei um tiro
		if player == null or player.dead:
			return
		var hp0: float = player.hp
		player.hurt(float(m.get("d", 0)), bool(m.get("h", false)))
		if player.dead and hp0 > 0.0:
			_pub("k/" + String(m.get("from", "")), {"n": Game.profile.name, "id": id})
			if on_killed.is_valid():
				on_killed.call(String(m.get("n", "Jogador")), false)
	elif k == "k/" + id:                  # derrubei alguém
		kills += 1
		if gun and m.has("id"):
			gun.kill_confirmed("p:" + String(m.id))
		if on_killed.is_valid():
			on_killed.call(String(m.get("n", "Jogador")), true)

func _make_peer(pid: String, m: Dictionary) -> Dictionary:
	var model := DZChar.make(String(m.get("c", "m")))
	add_child(model)
	var ap: AnimationPlayer = model.get_node_or_null("DZAnim")
	var tag := Label3D.new()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font = Game.font_body
	tag.font_size = 40
	tag.pixel_size = 0.006
	tag.outline_size = 8
	tag.modulate = Color(1, 1, 1)
	tag.no_depth_test = false
	tag.position = Vector3(0, 2.05, 0)
	tag.visible = false              # inimigo: sem nome em cima da cabeça
	add_child(tag)
	var hand := MeshInstance3D.new()
	add_child(hand)
	var p := Vector3(float(m.get("x", 0)), float(m.get("y", 0)), float(m.get("z", 0)))
	var e := {"n": "Jogador", "model": model, "ap": ap, "tag": tag, "pos": p, "tpos": p, "rot": float(m.get("r", 0)),
		"trot": float(m.get("r", 0)), "anim": "", "last": Time.get_ticks_msec(), "dead": false, "hp": 100.0, "wpn": "", "hand": hand}
	model.global_position = p
	peers[pid] = e
	return e

func _drop(pid: String) -> void:
	var e: Dictionary = peers.get(pid, {})
	if e.is_empty():
		return
	for k in ["model", "tag", "hand"]:
		if is_instance_valid(e[k]):
			(e[k] as Node).queue_free()
	peers.erase(pid)

# ---------------- tiro nos outros ----------------
## o raio do tiro acerta outro jogador? (corpo = cápsula, cabeça no alto)
func ray_hit(o: Vector3, d: Vector3, maxd: float) -> Dictionary:
	var best := {}
	var bd := maxd
	for pid in peers:
		var e: Dictionary = peers[pid]
		if e.dead or Time.get_ticks_msec() - int(e.last) > 1500:
			continue                               # sem estado há 1,5 s: o boneco está num lugar velho (br_net: ACERTO_VELHO)
		var base: Vector3 = (e.model as Node3D).global_position
		# cápsula da postura (em pé 1,58, agachado 1,15, deitado 0,45; igual ao br_net.ray_hit): agachado ou deitado atrás
		# de muro baixo não fica mais com corpo "em pé" sobrando por cima do muro
		var st := clampi(int(e.get("st", 0)), 0, 2)
		var top: float = [1.58, 1.15, 0.45][st]
		# inclinado para o lado (inclinar.gd): o tronco e a cabeça saem para o lado, como ele aparece na tela
		var hr: Dictionary = preload("res://scripts/inclinar.gd").ray(o, d, base, 0.25 if top > 0.6 else 0.1, top,
			float(e.get("lns", 0.0)), float(e.get("rot", 0.0)), st == 0)
		if not hr.is_empty() and float(hr.t) < bd:
			bd = float(hr.t)
			best = {"id": pid, "point": o + d * bd, "head": bool(hr.head)}
	return best

func damage(pid: String, amount: float, head: bool, _wid := "") -> void:
	_pub("h/" + pid, {"from": id, "d": amount, "h": head, "n": Game.profile.name})

func shot(o: Vector3, p: Vector3, w: String, sil := false) -> void:
	var m := {"o": [snappedf(o.x, 0.01), snappedf(o.y, 0.01), snappedf(o.z, 0.01)], "p": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "w": w}
	if sil:
		m["s"] = 1                                       # silenciador (tiros.gd: som baixo, marca só bem perto)
	_pub(room + "/f/" + id, m)

# ---------------- granadas ----------------
static func _v3(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

## joguei uma granada (nade.gd/gun.gd): os outros veem a mesma saindo da minha mão; volta o número dela
func nade_throw(kind: String, p: Vector3, v: Vector3, t: float) -> int:
	_gid += 1
	_pub(room + "/g/" + id, {"e": "t", "g": _gid, "kd": kind, "p": _v3(p), "v": _v3(v), "t": snappedf(t, 0.01)})
	return _gid

## a minha granada estourou: lá ela estoura no mesmo ponto
func nade_boom(g: int, kind: String, p: Vector3) -> void:
	_pub(room + "/g/" + id, {"e": "b", "g": g, "kd": kind, "p": _v3(p)})

## a granada (ou o fogo do molotov) de outro jogador me pegou: na Vila todo mundo é inimigo; derrubou, ele fica
## com o abate
func nade_hit(from: String, dmg: float, fire: bool, at: Vector3) -> void:
	if player == null or player.dead:
		return
	var hp0: float = player.hp
	if not fire:
		player.mark_hit(at)
	player.hurt(dmg, false, not fire, fire)
	if player.dead and hp0 > 0.0:
		_pub("k/" + from, {"n": Game.profile.name, "id": id})
		if on_killed.is_valid():
			on_killed.call(String((peers.get(from, {}) as Dictionary).get("n", "Jogador")), false)

# ---------------- todo quadro ----------------
func _process(dt: float) -> void:
	if connected:
		mq.ler()                            # o que chegou vale já neste quadro (antes de mexer nos bonecos)
	if connected and player:
		_send_t += dt
		if _send_t >= 0.1:
			_send_t = 0.0
			var p: Vector3 = player.global_position
			var w: Dictionary = player.inv.weapon()
			var msg := {"n": Game.profile.name, "x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "z": snappedf(p.z, 0.01),
				"r": snappedf(player.model.rotation.y, 0.01), "a": player._cur_anim, "d": player.dead, "hp": int(player.hp), "w": w.get("id", ""), "ws": preload("res://scripts/gun_skin.gd").equipped(String(w.get("id", ""))) if not w.is_empty() else "", "o": load("res://scripts/outfit.gd").equipped(), "t": load("res://scripts/outfit.gd").equipped("shoes"), "p": load("res://scripts/outfit.gd").equipped("pants"), "ac": load("res://scripts/outfit.gd").acc_code(), "c": DZChar.mine(), "st": int(player.stance)}
			if gun:
				# arma levantada e o ângulo da mira; sem arma na mão, a granada que está na mão
				var am: Array = gun.net_aim()
				if am[0]:
					msg["ai"] = 1
				msg["pt"] = am[1]
				var g: String = gun.net_nade()
				if g != "":
					msg["g"] = g
			if absf(float(player.lean)) > 0.02:
				msg["ln"] = snappedf(float(player.lean), 0.05)    # inclinado para o lado (inclinar.gd)
			_pub(room + "/s/" + id, msg)
	var now := Time.get_ticks_msec()
	# todos os outros calados ao mesmo tempo: pode ser a MINHA conexão que morreu sem aviso (o celular trocou de rede);
	# a conexão confere já (ping com resposta curta) em vez de esperar o ping normal, e troca por outra se morreu
	if connected and not peers.is_empty() and now - _rx_ms > CALADOS_MS and now - _conf_ms > CONFERE_MS:
		_conf_ms = now
		mq.conferir()
	# os outros: andam suave até a última posição recebida
	for pid in peers.keys():
		var e: Dictionary = peers[pid]
		if now - int(e.last) > SUMIU_MS:
			_drop(pid)
			continue
		e.pos = (e.pos as Vector3).lerp(e.tpos, minf(1.0, dt * 10.0))
		e.rot = lerp_angle(float(e.rot), float(e.trot), minf(1.0, dt * 10.0))
		var m: Node3D = e.model
		m.global_position = e.pos
		m.rotation.y = e.rot
		(e.tag as Node3D).global_position = (e.pos as Vector3) + Vector3(0, 2.05, 0)
		(e.tag as Node3D).visible = false          # na Vila todos são inimigos: ninguém tem nome em cima da cabeça
		# arma nas duas mãos, com a boca para a frente dele (remote_arms.gd)
		var hand: MeshInstance3D = e.hand
		hand.visible = hand.mesh != null and not e.dead
		RA.place(e, dt, hand.visible)

## saí da Vila (porta para o Campo, saiu do jogo): o "tchau" tira o meu boneco dos outros na hora (sai antes do
## fim da conexão, mqtt.gd close)
func leave() -> void:
	if mq == null:
		return
	if is_instance_valid(mq):
		if mq.connected:
			mq.publish(TOPIC + room + "/s/" + id, {"bye": true})
		mq.on_connected = Callable()
		mq.on_message = Callable()
		mq.close()
		mq.queue_free()
	mq = null

func _exit_tree() -> void:
	leave()
