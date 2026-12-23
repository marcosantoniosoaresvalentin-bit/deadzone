## Veículos da partida (Battle Royale):
##  - BUGGIES em 16 pontos escolhidos: na saída de cada cidade (a Nova Esperança, que é grande, tem 2) e
##    nos locais afastados (Base Militar, Presídio, Pedreira, Usina, Porto, Fazenda) e na Ilha Zênite perto
##    da ponte (para sair da ilha). Estacionados no acostamento, de frente para fora da cidade. Nem demais
##    nem de menos: vão chegar outros tipos de veículo depois.
##  - MOTOS: uma ao lado do buggy em metade desses pontos (um ponto sim, outro não), uns 3,5 m para o lado.
##  - HELICÓPTERO: só um, no heliponto do topo da Torre Zênite. Só dá para entrar estando lá em cima
##    (perto dele e na altura da laje); lá embaixo do prédio não aparece nada.
##  - CORDAS: nos dois poços do saguão da torre; segura e sobe até a casinha do topo (ou desce).
## Mostra o botão certo (entrar no buggy/helicóptero, subir/descer a corda, sair) e passa os comandos da
## tela para o veículo.
extends Node3D

const LATA = preload("res://scripts/lata_chao.gd")
const BUGGY := [
	[310.2, -328.0, 0.594],    # Nova Esperança (norte)
	[363.1, -441.0, 1.772],    # Nova Esperança (leste)
	[412.5, -799.6, -1.723],   # Presídio
	[-203.1, -955.3, -0.708],  # Base Militar
	[-654.0, -504.9, -0.262],  # São Jorge
	[-857.6, -688.1, 0.201],   # Pedreira
	[-661.7, -117.9, 1.430],   # Campo Belo
	[-172.3, 359.8, 0.090],    # Rio Claro
	[-253.4, 817.6, -1.192],   # Vila Serena
	[-523.0, 835.3, -2.889],   # Fazenda
	[-1001.6, 277.1, -1.044],  # Recanto
	[-1452.5, 399.2, 1.348],   # Ilha Zênite (perto da ponte)
	[767.5, 805.1, -0.877],    # Cerro Azul
	[850.7, 190.8, 0.828],     # Monte Alto
	[1027.3, 361.1, -0.306],   # Usina
	[414.5, 1253.8, 2.593],    # Porto
]
const HELI_AT := Vector3(-1530.6, 84.06, 420.0)
const HELI_YAW := PI * 0.5                      # nariz para o leste (entre as duas casinhas das cordas)
const ROPE_X := -1534.6
const ROPE_Y0 := 6.13                           # piso do saguão
const ROPE_Y1 := 84.06                          # laje do topo
const ROPES := [[410.0, 1.0], [430.0, -1.0]]    # z da corda, lado aberto do poço (para o centro)
## ULTRALEVES: perto de 6 locais afastados, num pedaço de chão plano e livre com espaço para correr e decolar
## (procura em volta do ponto até 150 m, sempre igual em todos os aparelhos)
const GLIDERS := [[-203.1, -955.3], [-857.6, -688.1], [-523.0, 835.3], [1027.3, 361.1], [414.5, 1253.8], [-661.7, -117.9]]
const REACH := 3.4                              # distância para entrar no buggy
const HELI_REACH := 5.5

var main
var player
var bots
var list := []
var heli = null
var ropes := []              # {a, b, out_top, out_bot, face}
var near = null              # veículo perto (para entrar)
var near_drv := false        # o banco do motorista dele está livre
var near_pas := -1           # banco de passageiro livre (-1 = nenhum)
var occ := {}                # partida online: índice do veículo -> {banco: ID do parceiro sentado}
var near_rope := {}          # corda perto: {r, up}
var _t := 0.0
var _park_t := 0.0
## carro/moto parado e sem ninguém fica congelado na física assim que assenta no chão (a física dos 24 veículos
## parados custava quase metade do tempo de física de cada quadro; o carro em cima das molas quase nunca
## "dorme" sozinho). Volta ao normal com o jogador a poucos metros (para entrar), com um veículo andando perto
## (para levar a batida), pegando fogo, explodindo ou levando o empurrão de uma explosão.
const AWAKE_NEAR := 12.0      # jogador a menos disso: física normal
const AWAKE_GAP := 16.0       # congela só com o jogador além disso (não fica liga/desliga na divisa)
const PARK_FAR := 90.0        # helicóptero: desliga o script dele além disso (parado no topo da torre)
const PARK_NEAR := 70.0
# largado (ninguém dirigindo): encostar, empurrar ou passar perto não machuca; só atropela quem estiver no caminho
# quando vem rápido de verdade (ladeira abaixo, caindo do céu), com o golpe crescendo com a velocidade
const LARGADO_V := 7.0        # m/s (25 km/h): abaixo disso, largado não machuca ninguém
const LARGADO_MATA := 14.0    # m/s (50 km/h): daí para cima mata; entre os dois, dano pela velocidade

## lugares dos veículos deste mapa (a Ilha usa as listas daqui; o Deserto, as de mapa_perfil.gd)
var _buggy: Array = BUGGY
func setup(m) -> void:
	main = m
	player = m.player
	bots = m.bots
	var ss := get_world_3d().direct_space_state
	var PERFIL = load("res://scripts/mapa_perfil.gd")
	var des: bool = PERFIL.deserto()
	_buggy = PERFIL.BUGGY_DESERTO if des else BUGGY
	for s in _buggy:
		var x: float = s[0]
		var z: float = s[1]
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -50, z))
		var h := ss.intersect_ray(q)
		var y: float = (h.position as Vector3).y if not h.is_empty() else 0.0
		var b: VehicleBody3D = load("res://scripts/buggy.gd").new()
		b.vehicles = self
		add_child(b)
		b.global_transform = Transform3D(Basis(Vector3.UP, float(s[2])), Vector3(x, y + 0.35, z))
		list.append(b)
	var mi := 0
	for s in _buggy:
		mi += 1
		if mi % 2 == 0:
			continue
		var yaw: float = s[2]
		var side := Basis(Vector3.UP, yaw) * Vector3(-3.5, 0, 0.5)
		var x: float = float(s[0]) + side.x
		var z: float = float(s[1]) + side.z
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -50, z))
		var h := ss.intersect_ray(q)
		var y: float = (h.position as Vector3).y if not h.is_empty() else 0.0
		add_moto(Vector3(x, y, z), yaw)
	for gp in (PERFIL.PLANADORES_DESERTO if des else GLIDERS):
		var spot := _runway(ss, Vector2(gp[0], gp[1]))
		if spot.is_empty():
			continue
		var gl: CharacterBody3D = load("res://scripts/glider.gd").new()
		gl.vehicles = self
		add_child(gl)
		gl.place(spot.p + Vector3(0, 0.05, 0), float(spot.yaw))
		list.append(gl)
	heli = load("res://scripts/heli.gd").new()
	heli.vehicles = self
	add_child(heli)
	if des:
		# heliponto da Base Escorpião: a altura vem do chão (raio de cima para baixo)
		var hp: Vector2 = PERFIL.HELI_DESERTO
		var hh := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(hp.x, 400, hp.y), Vector3(hp.x, -50, hp.y)))
		var hy: float = (hh.position as Vector3).y if not hh.is_empty() else 60.0
		heli.place(Vector3(hp.x, hy + 0.05, hp.y), PERFIL.HELI_YAW_DESERTO)
	else:
		heli.place(HELI_AT + Vector3(0, 0.05, 0), HELI_YAW)
	list.append(heli)
	for r in ([] if des else ROPES):
		var z: float = r[0]
		var sg: float = r[1]
		ropes.append({"a": Vector3(ROPE_X, ROPE_Y0, z), "b": Vector3(ROPE_X, ROPE_Y1, z),
			"out_bot": Vector3(ROPE_X, ROPE_Y0 + 0.05, z + sg * 2.2), "out_top": Vector3(ROPE_X, ROPE_Y1 + 0.05, z + sg * 1.2),
			"face": atan2(0.0, -sg), "sg": sg})

## chão plano e livre perto de c (até 150 m): 7 m em volta parados e 60 m de pista para a frente sem nada no
## caminho. Devolve {p, yaw} (vazio se não achou)
func _runway(ss: PhysicsDirectSpaceState3D, c: Vector2) -> Dictionary:
	for ring in 26:
		var r := ring * 6.0
		var n := maxi(1, ring * 6)
		for k in n:
			var a := TAU * float(k) / float(n)
			var p := c + Vector2(cos(a), sin(a)) * r
			var h0 := _ground(ss, p)
			if h0.is_empty() or (h0.n as Vector3).y < 0.96 or (h0.p as Vector3).y < 1.0:
				continue
			var y0: float = (h0.p as Vector3).y
			var ok := true
			for q in [Vector2(3.5, 0), Vector2(-3.5, 0), Vector2(0, 3.5), Vector2(0, -3.5), Vector2(2.5, 2.5), Vector2(-2.5, -2.5)]:
				var h := _ground(ss, p + q)
				if h.is_empty() or absf((h.p as Vector3).y - y0) > 0.45:
					ok = false
					break
			if not ok:
				continue
			# pista: 8 direções, a primeira com 60 m livres (do tamanho do ultraleve, asa inteira) e sem subir muito
			for d in 8:
				var yaw := TAU * float(d) / 8.0
				var f := Vector2(sin(yaw), cos(yaw))
				var free := true
				for st in range(0, 11):
					var sp := p + f * (st * 6.0)
					var hp := _ground(ss, sp)
					if hp.is_empty() or absf((hp.p as Vector3).y - y0) > 1.6 or (hp.n as Vector3).y < 0.9 \
							or not _clear(ss, Vector3(sp.x, (hp.p as Vector3).y, sp.y), yaw):
						free = false
						break
				if free:
					return {"p": Vector3(p.x, y0, p.y), "yaw": yaw}
	return {}

## nada (cerca, poste, casa, árvore, carro) no lugar do ultraleve: caixa da asa e do corpo, um pouco acima do chão
var _box: BoxShape3D
func _clear(ss: PhysicsDirectSpaceState3D, at: Vector3, yaw: float) -> bool:
	if _box == null:
		_box = BoxShape3D.new()
		_box.size = Vector3(7.5, 3.2, 5.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _box
	q.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 2.3, 0))
	return ss.intersect_shape(q, 1).is_empty()

func _ground(ss: PhysicsDirectSpaceState3D, p: Vector2) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 400, p.y), Vector3(p.x, -50, p.y))
	var h := ss.intersect_ray(q)
	if h.is_empty():
		return {}
	return {"p": h.position, "n": h.normal}

## buggy pedido pelo pager (supply.gd): entra no fim da lista em todos os aparelhos, na mesma ordem
func add_buggy(p: Vector3, yaw: float) -> void:
	var b: VehicleBody3D = load("res://scripts/buggy.gd").new()
	b.vehicles = self
	add_child(b)
	b.global_transform = Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.35, 0))
	list.append(b)

## moto (do mapa ou pedida pelo pager): entra no fim da lista, na mesma ordem em todos os aparelhos
func add_moto(p: Vector3, yaw: float) -> void:
	var b: VehicleBody3D = load("res://scripts/moto.gd").new()
	b.vehicles = self
	add_child(b)
	b.global_transform = Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.2, 0))
	list.append(b)

## veículo morreu: quem estava dentro sai (a explosão já machucou)
func vehicle_died(v) -> void:
	(v as Node).set_meta("dead_ms", Time.get_ticks_msec())
	if player and player.veh == v:
		force_out()
	# partida online: explodiu aqui (tiro, granada, batida de quem dirige) — explode para todos
	if not bool(v.get_meta("net_boom", false)):
		var mn = main.get("mnet") if main else null
		if mn and mn.has_method("send_ping"):
			mn.send_ping({"k": "vboom", "i": list.find(v)})

# ---------------- bancos e partida online ----------------
## banco i do veículo está livre (nem eu nem um parceiro sentado nele)
func seat_free(v, i: int) -> bool:
	if v.dead or i >= (v.SEATS as Array).size():
		return false
	if player and player.veh == v and player.veh_seat == i:
		return false
	return not (occ.get(list.find(v), {}) as Dictionary).has(i)

func pas_free(v) -> int:
	for i in range(1, (v.SEATS as Array).size()):
		if seat_free(v, i):
			return i
	return -1

## a partida online diz quem está sentado onde (todo quadro)
func set_occ(o: Dictionary) -> void:
	occ = o
	for i in list.size():
		var v = list[i]
		if v.rdrv != "":
			# sem entrada no occ = ninguém sentado: solta como antes (sem montar um {} vazio por veículo a cada quadro)
			var d = occ.get(i)
			if d == null or String((d as Dictionary).get(0, "")) != v.rdrv:
				v.net_release()
	# eu e um parceiro entramos no mesmo banco ao mesmo tempo: fica quem tem o menor ID
	if player and player.veh != null:
		var me := String(Game.profile.id)
		var vi := list.find(player.veh)
		var who := String((occ.get(vi, {}) as Dictionary).get(player.veh_seat, ""))
		if who != "" and who < me:
			if player.veh_seat == 0:
				var ps := pas_free(player.veh)
				if ps >= 0:
					_to_seat(ps)
					return
			get_out(true)

## estado de quem dirige (vem 10x por segundo). A mensagem é conferida antes: se vier algo estranho (versão velha,
## chave trocada, número quebrado) ela é ignorada — no celular um erro aqui fechava o jogo de quem ia de passageiro.
func net_apply(i: int, pid: String, m: Dictionary) -> void:
	if i < 0 or i >= list.size():
		return
	var c := net_clean(m)
	if c.is_empty():
		return
	var v = list[i]
	if not is_instance_valid(v):
		return
	if player and player.veh == v and player.veh_seat == 0 and String(Game.profile.id) < pid:
		return                                   # eu é que dirijo (ele vai sair do banco)
	v.net_in(pid, c)

## n números de verdade (o JSON traz tudo como float); faltando, texto, NaN ou infinito = [] (descarta)
static func _nums(a, n: int) -> Array:
	if not (a is Array) or (a as Array).size() < n:
		return []
	var out := []
	for k in n:
		var x = a[k]
		if not (x is float or x is int):
			return []
		var f := float(x)
		if is_nan(f) or is_inf(f) or absf(f) > 100000.0:
			return []
		out.append(f)
	return out

## estado do veículo só com o que ele usa, nos tipos certos (net_in de buggy/moto/heli/glider confia nisto)
static func net_clean(m: Dictionary) -> Dictionary:
	var x := _nums(m.get("vx"), 7)
	if x.is_empty():
		return {}
	var c := {"vx": x}
	var l := _nums(m.get("vlv"), 3)
	c["vlv"] = l if not l.is_empty() else [0.0, 0.0, 0.0]
	for k in ["vst", "vg", "vhp", "vf"]:
		var y = m.get(k)
		if (y is float or y is int) and not is_nan(float(y)) and not is_inf(float(y)):
			c[k] = float(y)
	for k in ["ve", "vr"]:
		var y = m.get(k)
		c[k] = (y is bool and y) or ((y is float or y is int) and float(y) != 0.0)
	var vp = m.get("vp")
	if (vp is float or vp is int) and float(vp) >= 0.0 and float(vp) < 256.0:
		c["vp"] = int(vp)
	return c

func net_boom(i: int) -> void:
	if i < 0 or i >= list.size():
		return
	var v = list[i]
	if not v.dead:
		v.set_meta("net_boom", true)
		v.damage(99999.0)

# ---------------- volta para a partida (match_net "vq" / "vsy", partida_viva.gd) ----------------
## onde cada veículo está agora (e o tanque, a lataria, os pneus); os que explodiram vão como {"dead": true}
func net_snapshot() -> Array:
	var out := []
	for v in list:
		if not is_instance_valid(v):
			out.append({})
		elif v.dead:
			out.append({"dead": true})
		else:
			out.append(v.net_state())
	return out

## quem voltou: os veículos parados ficam onde quem roda os bots vê; os que estão com alguém dirigindo seguem quem dirige
func net_restore(arr: Array) -> void:
	for i in mini(arr.size(), list.size()):
		var v = list[i]
		var m = arr[i]
		if not is_instance_valid(v) or not (m is Dictionary) or (m as Dictionary).is_empty() or v.dead:
			continue
		if bool((m as Dictionary).get("dead", false)):
			net_boom(i)
			continue
		if v.rdrv != "" or v.driver != null or (player and player.veh == v) or not (occ.get(i, {}) as Dictionary).is_empty():
			continue
		var c := net_clean(m)
		if c.is_empty():
			continue
		var x: Array = c.vx
		(v as Node3D).global_transform = Transform3D(Basis(Quaternion(x[3], x[4], x[5], x[6]).normalized()), Vector3(x[0], x[1], x[2]))
		if v is RigidBody3D:
			(v as RigidBody3D).linear_velocity = Vector3.ZERO
			(v as RigidBody3D).angular_velocity = Vector3.ZERO
		elif v is CharacterBody3D:
			(v as CharacterBody3D).velocity = Vector3.ZERO
		if c.has("vf"):
			v.fuel = clampf(float(c.vf), 0.0, 100.0)
		if c.has("vhp") and float(c.vhp) > 0.0 and float(c.vhp) < float(v.hp):
			v.hp = float(c.vhp)
		if c.has("vp") and v.has_method("set_furos"):
			v.set_furos(int(c.vp))

func _to_seat(i: int) -> void:
	var v = player.veh
	if v == null or not seat_free(v, i):
		return
	if player.veh_seat == 0:
		v.get_out()
	if i == 0:
		v.get_in(player)
	player.change_seat(i)

## botão de trocar de banco (dentro do veículo)
func swap_seat() -> void:
	var v = player.veh
	if v == null:
		return
	if player.veh_seat == 0:
		var ps := pas_free(v)
		if ps >= 0:
			_to_seat(ps)
	elif seat_free(v, 0) and v.rdrv == "":
		_to_seat(0)

func can_swap() -> bool:
	var v = player.veh
	if v == null or v.dead:
		return false
	if player.veh_seat == 0:
		return pas_free(v) >= 0
	return seat_free(v, 0) and v.rdrv == ""

func last_hit_by_player(v) -> bool:
	return v.driver != null or bool(v.get_meta("shot_by_player", false))

func _physics_process_dz(dt: float) -> void:
	if player == null:
		return
	_park_t -= dt
	if _park_t <= 0.0:
		_park_t = 0.5
		_park()
		_skins()
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.1
	near = null
	near_drv = false
	near_pas = -1
	near_rope = {}
	if player.dead or player.downed or player.veh != null or not player.rope.is_empty() or player.air != DZPlayer.Air.NONE:
		return
	var pp: Vector3 = player.global_position
	var best := 1e9
	for v in list:
		if v.dead or v.driver != null or (not seat_free(v, 0) and pas_free(v) < 0):
			continue
		var vp: Vector3 = (v as Node3D).global_position
		if v.KIND == "heli":
			# só lá em cima, do lado dele e na altura da laje (embaixo do prédio nunca)
			var d := Vector2(pp.x - vp.x, pp.z - vp.z).length()
			if d < HELI_REACH and absf(pp.y - vp.y) < 1.6 and d < best:
				best = d
				near = v
		else:
			var dp := pp.distance_to(v.seat().origin)
			if dp < REACH and dp < best:
				best = dp
				near = v
	if near:
		near_drv = seat_free(near, 0)
		near_pas = pas_free(near)
		return
	for r in ropes:
		var a: Vector3 = r.a
		var b: Vector3 = r.b
		var sg: float = r.sg
		var spot := Vector2(a.x, a.z + sg * 0.8)
		var d2 := Vector2(pp.x, pp.z).distance_to(spot)
		if d2 < 1.7:
			if absf(pp.y - a.y) < 1.2:
				near_rope = {"r": r, "up": true}
			elif absf(pp.y - b.y) < 1.2:
				near_rope = {"r": r, "up": false}

func _park() -> void:
	var cam := get_viewport().get_camera_3d()
	var cp: Vector3 = cam.global_position if cam else (player as Node3D).global_position
	# quem está com alguém dirigindo não muda durante o _park: a lista sai uma vez (antes, uma volta inteira por carro)
	_guiados.clear()
	for o in list:
		if is_instance_valid(o) and o is Node3D and (o.driver != null or String(o.get("rdrv")) != ""):
			_guiados.append(o)
	for i in list.size():
		var v = list[i]
		if not is_instance_valid(v):
			continue
		if v is CharacterBody3D:          # helicóptero: só desliga o script dele (parado lá no topo da torre)
			var hb := v as CharacterBody3D
			var hbusy: bool = v.dead or v.driver != null or String(v.rdrv) != "" or occ.has(i) or player.veh == v
			var hd := cp.distance_to(hb.global_position)
			if hbusy or hd < PARK_NEAR:
				hb.set_physics_process(true)
			elif hd > PARK_FAR and hb.velocity.length() < 0.2 and hb.is_on_floor() and not _soando(v):
				hb.set_physics_process(false)
			continue
		if not (v is VehicleBody3D):
			continue
		var vb := v as VehicleBody3D
		var d := minf(cp.distance_to(vb.global_position), (player as Node3D).global_position.distance_to(vb.global_position))
		var busy: bool = v.driver != null or String(v.rdrv) != "" or occ.has(i) or player.veh == v
		# pegando fogo (explode sozinho daqui a pouco) ou acabou de explodir (voando): física normal
		var hot: bool = busy or (not v.dead and float(v.hp) < float(v.HP) * 0.15) or \
			(v.dead and Time.get_ticks_msec() - int(v.get_meta("dead_ms", 0)) < 15000) or _driven_near(vb)
		if vb.freeze:
			if hot or d < AWAKE_NEAR:
				wake(vb)
			continue
		var calm: bool = vb.sleeping or (vb.linear_velocity.length() < 0.15 and vb.angular_velocity.length() < 0.2)
		var n_calm: int = int(vb.get_meta("calm", 0)) + 1 if calm else 0
		vb.set_meta("calm", n_calm)
		if not hot and d > AWAKE_GAP and n_calm >= 2 and not _soando(v):
			vb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			vb.freeze = true
			vb.set_physics_process(false)

## o motor ainda está soando (acabou de desligar e o som está sumindo): não congela nem para o script dele
## antes de o som acabar, senão o ronco fica tocando para sempre
static func _soando(v) -> bool:
	var a = v.get("motor")
	if a == null:
		a = v.get("snd")
	return a is AudioStreamPlayer3D and (a as AudioStreamPlayer3D).playing

## volta um veículo congelado para a física (antes de levar empurrão, ou alguém chegando)
static func wake(vb: VehicleBody3D) -> void:
	if vb.freeze:
		vb.freeze = false
		vb.sleeping = false
		vb.set_physics_process(true)
		vb.set_meta("calm", 0)

var _guiados: Array = []        # os com motorista, montada no começo do _park (o único que chama _driven_near)
## algum veículo com motorista andando perto (vai bater neste?): quanto mais rápido, de mais longe
func _driven_near(vb: VehicleBody3D) -> bool:
	for o in _guiados:
		if o == vb or not is_instance_valid(o):
			continue
		var sp: float = (o as RigidBody3D).linear_velocity.length() if o is RigidBody3D else 15.0
		if String(o.get("rdrv")) != "":
			sp = maxf(sp, 20.0)      # outro jogador dirigindo (a posição chega pela rede): conta como rápido
		if (o as Node3D).global_position.distance_to(vb.global_position) < 10.0 + sp * 1.2:
			return true
	return false

## botão de ação: entrar no veículo (motorista; se estiver ocupado, passageiro) ou pegar a corda
func act() -> void:
	if player.veh != null:
		get_out()
		return
	if near != null and not near.dead:
		if seat_free(near, 0):
			enter(0)
		else:
			enter(pas_free(near))
		return
	if not near_rope.is_empty():
		player.climb_rope(near_rope.r, near_rope.up)
		near_rope = {}

## entrar no banco i do veículo perto (0 = motorista, 1 = passageiro)
func enter(i: int) -> void:
	if near == null or near.dead or i < 0 or not seat_free(near, i):
		return
	if near is VehicleBody3D:
		wake(near)                   # estava congelado (estacionado): já sai andando
	if i == 0:
		near.get_in(player)
	player.enter_vehicle(near, i)
	near = null

func can_exit() -> bool:
	return player.veh != null and player.veh.can_exit()

## sair: pelo lado do motorista; se estiver bloqueado, pelo outro; do helicóptero bem alto, de paraquedas
func get_out(force := false) -> void:
	var v = player.veh
	if v == null or (not force and not v.can_exit()):
		return
	var si: int = player.veh_seat
	var vb: Basis = v.global_transform.basis
	var face := atan2(vb.z.x, vb.z.z)
	if (v.KIND == "heli" or v.KIND == "glider") and not v.dead and v.height() > 18.0:
		var hv: Vector3 = v.velocity
		var ex: Vector3 = v.exit_of(si)
		var at: Vector3 = v.global_transform * Vector3(ex.x, 0.5, 3.0)
		if si == 0:
			v.get_out()
		player.exit_vehicle(at, face, true, hv * 0.8 + Vector3(0, -2, 0))
		return
	var spot := _free_spot(v, si)
	var spd: float = v.speed()
	if si == 0:
		v.get_out()
	player.exit_vehicle(spot, face)
	if spd > 6.0:
		player.hurt((spd - 6.0) * 4.0)          # pulou com o carro andando

## morreu/caiu ferido dentro do veículo: o corpo vai para o lado dele
func force_out() -> void:
	var v = player.veh
	if v == null:
		return
	var vb: Basis = v.global_transform.basis
	var si: int = player.veh_seat
	var spot := _free_spot(v, si)
	if si == 0:
		v.get_out()
	player.exit_vehicle(spot, atan2(vb.z.x, vb.z.z))

func _free_spot(v, si := 0) -> Vector3:
	var ss := get_world_3d().direct_space_state
	var e: Vector3 = v.exit_of(si)
	for side in [1.0, -1.0]:
		var p: Vector3 = v.global_transform * Vector3(e.x * side, 1.0, e.z)
		var from: Vector3 = v.global_transform * Vector3(0, 1.0, e.z)
		var q := PhysicsRayQueryParameters3D.create(from, p)
		q.exclude = [v.get_rid(), player.get_rid()]
		if ss.intersect_ray(q).is_empty():
			var dq := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 6, 0))
			dq.exclude = [v.get_rid(), player.get_rid()]
			var h := ss.intersect_ray(dq)
			return ((h.position as Vector3) + Vector3(0, 0.05, 0)) if not h.is_empty() else p
	return (v as Node3D).global_position + Vector3(0, 2.5, 0)    # cercado: sai por cima

# ---------------- atropelar / esmagar ----------------
## Quem estiver dentro da área perigosa do veículo (inside(ponto do meio do corpo) -> bool) é ARREMESSADO:
## voa conforme a velocidade e o ponto da batida, cai e aí leva o golpe (cai derrubado; sem parceiro de pé, morre).
## Atropelar de novo quem já está caído finaliza. Vale para bots e jogadores de verdade inimigos (todos veem voar).
## air_too: pega também quem está caindo/de paraquedas (hélice e corpo do helicóptero).
## Quem guiou (ou largou o veículo há pouco) leva o abate; sem ninguém, o abate é do "veículo".
## reach: distância máxima (m) do centro do veículo até um ponto que "inside" pode aceitar (cada veículo passa a dele,
## com folga): quem está mais longe nem é testado (antes eram ~99 chamadas por quadro de física por veículo andando)
func crush(src, inside: Callable, air_too: bool, reach := INF) -> void:
	for lt in LATA.all:
		if is_instance_valid(lt):
			lt.run_over(src, inside, src.hit_vel())
	if bots == null:
		return
	var sv: Vector3 = src.hit_vel()
	# largado (ninguém dirigindo): parado, devagar ou só com a hélice parando não machuca ninguém; vindo rápido,
	# o golpe cresce com a velocidade e só mata acima de LARGADO_MATA
	var dmg := 9999.0
	if src.driver == null:
		var spd := sv.length()
		if spd < LARGADO_V:
			return
		if spd < LARGADO_MATA:
			dmg = (spd - 4.0) * 10.0
	var now := Time.get_ticks_msec()
	var out_ms := int(src.get("out_ms"))
	var mine: bool = src.driver != null or (out_ms > 0 and now - out_ms < 8000)
	var by := "player" if mine else "veiculo"
	var sc: Vector3 = src.global_position
	var side: Vector3 = src.global_transform.basis.x
	var r2 := reach * reach
	var team: bool = bots.team_size > 1 and mine
	for b in bots.list:
		if b.dead:
			continue
		# a distância primeiro (descarta quase todos); os outros testes só leem, a ordem não muda quem é arremessado
		var st = b.st
		var c := (b.n as Node3D).global_position + Vector3(0, 0.35 if st == "down" else 0.9, 0)
		if c.distance_squared_to(sc) > r2:
			continue
		if b.has("fl") or st == "plane" or ((st == "fall" or st == "chute") and not air_too):
			continue
		if team and b.team == 0:
			continue                                    # parceiro: sem fogo amigo
		if now - int(b.get("_ro", 0)) < 300 or not inside.call(c):
			continue
		b["_ro"] = now
		var fv := _throw(sv, sc, side, c)
		bots.fling(b, fv, dmg, by)
		if mine and bots.on_fling.is_valid():
			bots.on_fling.call(int(b.i), fv)
	# jogadores de verdade (inimigos) que eu atropelei: o aparelho deles faz o arremesso (todos veem)
	if mine and bots.remote_ids.is_valid() and bots.on_fling_remote.is_valid():
		var nm := String(Game.profile.get("name", "Jogador")) + "|veiculo"
		for rid in bots.remote_ids.call():
			var e: Dictionary = bots.remote_player.call(rid)
			if e.is_empty() or e.dead or bool(e.get("fl", false)) or int(e.get("vh", -1)) >= 0 or int(e.air) == 1:
				continue
			if int(e.air) != 0 and not air_too:
				continue
			if bots.team_size > 1 and bots._rteam(e) == 0:
				continue                                # parceiro: sem fogo amigo
			var c: Vector3 = (e.pos as Vector3) + Vector3(0, 0.35 if e.downed else 0.9, 0)
			if c.distance_squared_to(sc) > r2 or now - int(e.get("_ro", 0)) < 1800 or not inside.call(c):
				continue
			e["_ro"] = now
			bots.on_fling_remote.call(String(rid), _throw(sv, sc, side, c), dmg, nm)
	# eu, a pé, na frente de um veículo sem ninguém vindo rápido (ex.: helicóptero largado caindo em cima)
	if player and not player.dead and player.veh == null and src.driver == null and now - out_ms > 1500 \
			and player.fling_t <= 0.0 and now - int(player.fling_end_ms) > 1000:
		if player.air != DZPlayer.Air.PLANE and (player.air == DZPlayer.Air.NONE or air_too):
			var c: Vector3 = player.global_position + Vector3(0, 0.35 if player.downed else 0.9, 0)
			if inside.call(c):
				player.fling(_throw(sv, sc, side, c), dmg, "|veiculo")

## para onde o corpo vai: batida de verdade, sem voo maluco. Empurrado para a frente do veículo (e um pouco
## para fora do lado em que bateu), sobe só um pouco e cai deitado a uns 2–3 m. Parado (só a hélice): sai da hélice.
static func _throw(sv: Vector3, center: Vector3, side: Vector3, c: Vector3) -> Vector3:
	var away := c - center
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3(side.x, 0, side.z).normalized()
	var hv := Vector3(sv.x, 0, sv.z)
	var sp := hv.length()
	var dir := (hv.normalized() * 0.8 + away * 0.45).normalized() if sp > 1.0 else away
	var push := clampf(4.0 + sp * 0.2, 4.0, 7.5)
	var v := dir * push
	v.y = clampf(3.0 + sp * 0.05, 3.0, 4.0)
	return v

## ---------------- skins: o veículo começa original; fica com a skin do último motorista que tinha uma ----------------
const SKIN_KIND := {"buggy": "carro", "heli": "heli", "moto": "moto", "glider": "planador"}

static func kind_of(v) -> String:
	return String(SKIN_KIND.get(String(v.KIND), ""))

## skin que o veículo mostra: a do último motorista que tinha skin. Ela fica no veículo depois que ele sai;
## só troca quando outro motorista com skin pega o volante (quem só tem a original não muda nada)
func _want_skin(v) -> String:
	var cur := String(v.get_meta("skin", ""))
	if v.dead:
		return cur
	var s := ""
	if v.driver != null:
		s = preload("res://scripts/veh_skin.gd").equipped(kind_of(v))
	elif String(v.rdrv) != "":
		s = String(v.get_meta("rskin", ""))
	return s if s != "" else cur

## parceiro/inimigo dirigindo avisa a skin dele (match_net.gd)
func net_skin(i: int, skin: String) -> void:
	if i >= 0 and i < list.size():
		list[i].set_meta("rskin", skin)

func _skins() -> void:
	for v in list:
		var s := _want_skin(v)
		if s == String(v.get_meta("skin", "")):
			continue
		v.set_meta("skin", s)
		var g = null
		for c in v.find_children("*", "Node3D", true, false):
			if c.has_meta("skin_g"):
				g = c.get_meta("skin_g")
				break
		if g != null and is_instance_valid(g):
			preload("res://scripts/veh_skin.gd").apply(kind_of(v), g, s)

func _physics_process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_physics_process_dz(dt)
	preload("res://scripts/perf.gd").add("veiculos(f)", t0)

# ---------------- combustível ----------------
## Cada veículo do mapa começa com um pouco no tanque (FUEL0 a FUEL1 %), igual em todos os aparelhos (semente da
## partida); os pedidos pelo pager chegam cheios. Perto de alguns carros estacionados fica um galão no chão.
const FUEL0 := 25.0
const FUEL1 := 80.0
const FUEL_REACH := {"buggy": 3.6, "moto": 2.8, "glider": 4.6, "heli": 5.5}
const GALAO_NEAR := 0.3          # chance de ter um galão perto de cada carro estacionado

func fuel_init(seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	if seed >= 0:
		rng.seed = seed * 31 + 7
	else:
		rng.randomize()
	for v in list:
		v.fuel = snappedf(rng.randf_range(FUEL0, FUEL1), 0.1)
	var lt = main.get("loot") if main else null
	if lt == null:
		return
	var ss := get_world_3d().direct_space_state
	for s in _buggy:
		if rng.randf() > GALAO_NEAR:
			continue
		# do lado direito do carro, um pouco para trás (a moto fica do outro lado)
		var off := Basis(Vector3.UP, float(s[2])) * Vector3(rng.randf_range(1.9, 2.5), 0, rng.randf_range(-2.4, -1.2))
		var h := _ground(ss, Vector2(float(s[0]) + off.x, float(s[1]) + off.z))
		if not h.is_empty():
			lt.add("galao", 1, h.p, rng.randf() * TAU)

## veículo que o galão abasteceria agora (null = nenhum): o que estou dentro, parado no chão; a pé, o mais perto
## de mim. Tanque cheio não conta.
func fuel_target():
	if player == null:
		return null
	if player.veh != null:
		return player.veh if can_fuel(player.veh) else null
	var pp: Vector3 = player.global_position
	var best = null
	var bd := 1e9
	for v in list:
		if not can_fuel(v):
			continue
		var vp: Vector3 = (v as Node3D).global_position
		var d := Vector2(pp.x - vp.x, pp.z - vp.z).length()
		if d < bd:
			bd = d
			best = v
	return best

## dá para abastecer este veículo daqui? (slack: folga a mais na distância, para continuar o que já começou)
func can_fuel(v, slack := 0.0) -> bool:
	if v == null or not is_instance_valid(v) or v.dead or float(v.fuel) >= 99.5 or player == null or player.dead or player.downed:
		return false
	if v.speed() > 1.5:
		return false
	if player.veh != null:
		return player.veh == v and (not (v is CharacterBody3D) or (v as CharacterBody3D).is_on_floor())
	if player.air != DZPlayer.Air.NONE or not player.rope.is_empty() or player.stance == DZPlayer.Stance.PRONE or player.swimming():
		return false
	var pp: Vector3 = player.global_position
	var vp: Vector3 = (v as Node3D).global_position
	return Vector2(pp.x - vp.x, pp.z - vp.z).length() < float(FUEL_REACH.get(v.KIND, 3.6)) + slack and absf(pp.y - vp.y) < 2.2

## o galão terminou de despejar: litros a mais no tanque (todos os aparelhos somam; quem dirige manda o valor dele
## depois). Seco e com motorista, o motor pega de novo
func refuel(v, liters: float) -> void:
	var i := list.find(v)
	if i < 0:
		return
	_add_fuel(v, liters)
	var mn = main.get("mnet") if main else null
	if mn and mn.has_method("send_ping"):
		mn.send_ping({"k": "vfuel", "i": i, "l": liters})

func net_fuel(i: int, liters: float) -> void:
	if i >= 0 and i < list.size():
		_add_fuel(list[i], liters)

func _add_fuel(v, liters: float) -> void:
	if v.dead:
		return
	v.fuel = minf(100.0, float(v.fuel) + liters / float(v.TANK) * 100.0)
	if v.driver != null:
		v.restart()

# ---------------- pneus do buggy ----------------
## O tiro fura o pneu (buggy.gd). Com o item "pneu", a pé e perto da roda furada de um buggy parado, troca.
const PNEU_LARG := 0.165         # metade da largura da roda (m)
const PNEU_PERTO := 1.9          # distância (m) do centro da roda furada para trocar o pneu

## tiro: o primeiro pneu ou aro de buggy na linha o + d * t (0 < t < maxd): {v, w (roda), t, p, n, pneu (true:
## borracha, false: o aro de metal)} ou {} (conta de cilindro: as rodas não têm colisão)
func ray_tire(o: Vector3, d: Vector3, maxd: float) -> Dictionary:
	var best := {}
	var bt := maxd
	var mine = player.veh if player else null
	for v in list:
		if not is_instance_valid(v) or String(v.KIND) != "buggy" or v.dead or v == mine:
			continue
		var c: Vector3 = (v as Node3D).global_position
		var along := (c - o).dot(d)
		if along < -3.0 or along > bt + 3.0 or (o + d * along).distance_to(c) > 3.2:
			continue
		var W: Array = v._wheels
		for i in W.size():
			var vw := W[i] as Node3D
			var xf := vw.global_transform
			var inv := xf.affine_inverse()
			var lo := inv * o
			var ld := (inv.basis * d)
			var furado: bool = v.tem_furo(i)
			var R_out: float = v.ARO_R if furado else float(v._r_cheia[i])
			var hit := _cil(lo, ld, R_out, PNEU_LARG, bt)
			if hit.is_empty():
				continue
			bt = float(hit.t)
			var r: float = hit.r
			best = {"v": v, "w": i, "t": bt, "p": o + d * bt, "n": (xf.basis * (hit.n as Vector3)).normalized(),
				"pneu": not furado and r > float(v.ARO_R)}
	return best

## raio no espaço da roda (eixo em X): a casca de fora (raio R, |x| < L) e as duas tampas (x = ±L, raio < R)
static func _cil(o: Vector3, d: Vector3, R: float, L: float, maxt: float) -> Dictionary:
	var best := {}
	var bt := maxt
	var a := d.y * d.y + d.z * d.z
	if a > 1e-9:
		var b := o.y * d.y + o.z * d.z
		var c := o.y * o.y + o.z * o.z - R * R
		var disc := b * b - a * c
		if disc >= 0.0:
			var t := (-b - sqrt(disc)) / a
			if t > 0.0 and t < bt and absf(o.x + d.x * t) <= L:
				bt = t
				var q := o + d * t
				best = {"t": t, "r": R, "n": Vector3(0, q.y, q.z).normalized()}
	if absf(d.x) > 1e-9:
		for sg: float in [-1.0, 1.0]:
			var t: float = (sg * L - o.x) / d.x
			if t <= 0.0 or t >= bt:
				continue
			var q: Vector3 = o + d * t
			var r := Vector2(q.y, q.z).length()
			if r <= R:
				bt = t
				best = {"t": t, "r": r, "n": Vector3(sg, 0, 0)}
	return best

## roda furada que dá para trocar daqui: {v, w} (a mais perto) ou {}
func tire_target() -> Dictionary:
	if player == null:
		return {}
	var best := {}
	var bd := 1e9
	var pp: Vector3 = player.global_position
	for v in list:
		if not is_instance_valid(v) or String(v.KIND) != "buggy" or int(v.furos) == 0 or v.dead:
			continue
		if (v as Node3D).global_position.distance_to(pp) > 6.0:
			continue
		for i in (v._wheels as Array).size():
			if not v.tem_furo(i) or not can_tire(v, i):
				continue
			var d := _tire_dist(v, i)
			if d < bd:
				bd = d
				best = {"v": v, "w": i}
	return best

func _tire_dist(v, i: int) -> float:
	var wp: Vector3 = ((v._wheels as Array)[i] as Node3D).global_position
	var pp: Vector3 = player.global_position
	return Vector2(pp.x - wp.x, pp.z - wp.z).length()

## dá para trocar o pneu da roda i daqui? (a pé, em pé ou agachado, carro parado e sem ninguém dirigindo; slack:
## folga a mais para continuar o que já começou)
func can_tire(v, i: int, slack := 0.0) -> bool:
	if v == null or not is_instance_valid(v) or v.dead or not v.tem_furo(i) or player == null or player.dead or player.downed:
		return false
	if player.veh != null or v.speed() > 1.0 or v.driver != null or String(v.rdrv) != "":
		return false
	if player.air != DZPlayer.Air.NONE or not player.rope.is_empty() or player.stance == DZPlayer.Stance.PRONE or player.swimming():
		return false
	var wp: Vector3 = ((v._wheels as Array)[i] as Node3D).global_position
	return _tire_dist(v, i) < PNEU_PERTO + slack and absf(player.global_position.y - wp.y) < 1.6

## terminou a troca: pneu novo (aqui e, pela rede, nos outros aparelhos)
func fix_tire(v, i: int) -> void:
	if v != null and is_instance_valid(v) and not v.dead:
		v.fix_tire(i)

## um pneu furou ou foi trocado neste aparelho: avisa os outros
func tire_changed(v, i: int, furou: bool) -> void:
	var vi := list.find(v)
	if vi < 0:
		return
	var mn = main.get("mnet") if main else null
	if mn and mn.has_method("send_ping"):
		mn.send_ping({"k": "vpneu", "i": vi, "w": i, "f": 1 if furou else 0})

func net_tire(i: int, w: int, f: int) -> void:
	if i < 0 or i >= list.size():
		return
	var v = list[i]
	if not is_instance_valid(v) or String(v.KIND) != "buggy":
		return
	if f == 1:
		v.pop_tire(w, false)
	else:
		v.fix_tire(w, false)
