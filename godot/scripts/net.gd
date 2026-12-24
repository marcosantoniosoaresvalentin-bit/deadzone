## VILA DE TREINO ONLINE: todo mundo que estiver na Vila se encontra e se vê (e troca tiro).
##  - conexão pelo servidor público MQTT (o mesmo tipo de servidor das salas do jogo antigo), por WebSocket;
##  - cada jogador manda posição, giro do corpo, animação, postura e arma 10 vezes por segundo;
##  - os outros aparecem com o mesmo personagem e as mesmas animações, sem nome em cima da cabeça (na Vila todo mundo
##    é inimigo; nome em cima da cabeça só de parceiro, como no Battle Royale e no Contra Squad);
##  - tiro: o som e o traçante aparecem para todos; quem acerta manda o dano para quem levou (cabeça em
##    dobro); morreu, volta em 3 s em outro ponto da Vila; contador de online e de abates no alto;
##  - arma do outro nas duas mãos, com a boca para a frente (remote_arms.gd), levantada quando ele mira/atira;
##  - granada: quem joga avisa (saiu da mão, estourou onde); a mesma granada voa e estoura aqui também, e o
##    dano/cegueira/fogo no meu jogador é contado aqui (quem jogou fica com o abate).
## Nenhum dado pessoal: só o nome do jogador no jogo e um número sorteado a cada entrada.
extends Node3D

const TOPIC := "dz3d/g1/trn/"
const URL := "wss://broker.hivemq.com:8884/mqtt"   # o mesmo servidor de mensagens do resto do jogo (mqtt.gd)
const DZModels = preload("res://scripts/models.gd")
const LG := preload("res://scripts/lang.gd")
const RA = preload("res://scripts/remote_arms.gd")
const MQTT := preload("res://scripts/mqtt.gd")

var player
var gun
var room := "vila"
var id := ""
var kills := 0
var ws := WebSocketPeer.new()
var connected := false
var _buf := PackedByteArray()
var _send_t := 0.0
var _ping_t := 0.0
var _retry := 0.0
var _con_ms := 0            # quando começou a tentativa atual (mqtt.gd CON_MAX)
var _open_ms := 0           # quando o WebSocket abriu (esperando o servidor aceitar a entrada)
var _hello_ok := false      # já pedi a entrada nesta conexão (uma vez só por conexão)
var peers := {}             # id -> {n, model, ap, tag, pos, tpos, rot, trot, anim, last, dead, hp, wpn, hand, aim, pt}
var _gid := 0               # número das minhas granadas
var on_killed: Callable     # HUD: aviso de abate

func setup(p, g) -> void:
	player = p
	gun = g
	var c := "abcdefghijklmnopqrstuvwxyz0123456789"
	for i in 10:
		id += c[randi() % c.length()]
	_connect()

func _url() -> String:
	for a in Game.args():
		if a.begins_with("--broker="):
			return a.substr(9)
	return URL

func _connect() -> void:
	ws = WebSocketPeer.new()
	ws.supported_protocols = PackedStringArray(["mqtt"])
	_con_ms = Time.get_ticks_msec()
	_hello_ok = false
	ws.connect_to_url(_url())
	connected = false
	_buf.clear()

func count() -> int:
	return 1 + peers.size()

# ---------------- MQTT (o mínimo: conectar, assinar, publicar, ping) ----------------
static func _varlen(n: int) -> PackedByteArray:
	var out := PackedByteArray()
	while true:
		var b := n % 128
		n = n / 128
		if n > 0:
			b |= 128
		out.append(b)
		if n == 0:
			break
	return out

static func _str(s: String) -> PackedByteArray:
	var u := s.to_utf8_buffer()
	var out := PackedByteArray([u.size() >> 8, u.size() & 255])
	out.append_array(u)
	return out

func _packet(head: int, body: PackedByteArray) -> void:
	var p := PackedByteArray([head])
	p.append_array(_varlen(body.size()))
	p.append_array(body)
	ws.send(p, WebSocketPeer.WRITE_MODE_BINARY)

func _mqtt_connect() -> void:
	var b := _str("MQTT")
	b.append_array(PackedByteArray([4, 2, 0, 30]))
	b.append_array(_str("dzg_" + id))
	_packet(0x10, b)

func _subscribe(topic: String) -> void:
	var b := PackedByteArray([0, 1])
	b.append_array(_str(topic))
	b.append(0)
	_packet(0x82, b)

func _pub(topic: String, msg: Dictionary) -> void:
	if not connected:
		return
	var b := _str(TOPIC + topic)
	b.append_array(JSON.stringify(msg).to_utf8_buffer())
	_packet(0x30, b)

func _read() -> void:
	while ws.get_available_packet_count() > 0:
		_buf.append_array(ws.get_packet())
	var at := 0                            # começo da próxima mensagem: o que já foi lido sai do buffer uma vez só, no fim
	while _buf.size() - at >= 2:
		var mult := 1
		var len := 0
		var i := at + 1
		var ok := false
		while i < _buf.size() and i < at + 5:
			var b := _buf[i]
			len += (b & 127) * mult
			mult *= 128
			i += 1
			if b & 128 == 0:
				ok = true
				break
		if not ok or _buf.size() < i + len:
			break
		var head := _buf[at]
		var body := _buf.slice(i, i + len)
		at = i + len
		var kind := head >> 4
		if kind == 2:                      # CONNACK
			if body.size() >= 2 and body[1] != 0:
				_buf = _buf.slice(at)
				ws.close()                     # recusado: fecha e tenta de novo depois
				return
			connected = true
			_subscribe(TOPIC + room + "/s/+")
			_subscribe(TOPIC + room + "/f/+")
			_subscribe(TOPIC + room + "/g/+")
			_subscribe(TOPIC + "h/" + id)
			_subscribe(TOPIC + "k/" + id)
		elif kind == 3 and body.size() >= 2:    # PUBLISH (sempre traz os 2 bytes do tópico; torta não trava a leitura)
			var tl := (body[0] << 8) | body[1]
			var topic := body.slice(2, 2 + tl).get_string_from_utf8()
			var off := 2 + tl
			if (head >> 1) & 3 > 0:
				off += 2
			var data = JSON.parse_string(body.slice(off).get_string_from_utf8())
			if data is Dictionary and topic.begins_with(TOPIC):
				_rx(topic.substr(TOPIC.length()), data)
	if at > 0:
		_buf = _buf.slice(at)              # (antes cortava o resto do buffer a cada mensagem: lento depois de um soluço da rede)

# ---------------- mensagens ----------------
func _rx(k: String, m: Dictionary) -> void:
	var rp := room + "/"
	if k.begins_with(rp + "s/"):
		var pid := k.substr(rp.length() + 2)
		if pid == id:
			return
		if m.get("bye", false):
			_drop(pid)
			return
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
	ws.poll()
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _hello_ok:
			_mqtt_connect()                 # o pedido de entrada vai uma vez só por conexão
			_hello_ok = true
			_open_ms = Time.get_ticks_msec()
		_read()
		if not connected and Time.get_ticks_msec() - _open_ms > MQTT.ACK_MAX:
			ws.close()                      # aberto mas sem resposta da entrada: começa de novo
	elif st == WebSocketPeer.STATE_CONNECTING:
		if Time.get_ticks_msec() - _con_ms > MQTT.CON_MAX:
			_connect()                      # sem resposta: tenta de novo
	elif st == WebSocketPeer.STATE_CLOSED:
		connected = false
		_hello_ok = false
		_retry -= dt
		if _retry <= -3.0:
			_retry = 0.0
			_connect()
	_retry -= dt
	if connected and player:
		_ping_t += dt
		if _ping_t > 20.0:
			_ping_t = 0.0
			_packet(0xC0, PackedByteArray())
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
	# os outros: andam suave até a última posição recebida
	var now := Time.get_ticks_msec()
	for pid in peers.keys():
		var e: Dictionary = peers[pid]
		if now - int(e.last) > 5000:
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

func leave() -> void:
	if connected:
		_pub(room + "/s/" + id, {"bye": true})
		ws.poll()

func _exit_tree() -> void:
	leave()
	ws.close()
