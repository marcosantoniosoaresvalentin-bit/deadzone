## MOTO: moto de trilha com física (VehicleBody3D) para dois (piloto e garupa). Acelera, freia e dá ré (a
## ré é o piloto empurrando com os pés, devagar). Inclina nas curvas (só o desenho: a física fica em pé, como
## se o piloto equilibrasse). Segurando o botão de empinar ela levanta a frente; segurando demais passa do
## ponto e capota para trás (quem está em cima cai). Batida forte também derruba quem está nela. Leva dano
## de tiro, granada e batida; muito dano: fumaça, fogo e explosão. Atropela como o buggy.
## Por baixo são 4 rodas de física bem juntas (duas na frente, duas atrás) para ela não tombar parada; as
## rodas que aparecem são as do modelo, que giram conforme anda e acompanham a suspensão.
extends VehicleBody3D

const Parts = preload("res://scripts/veh_parts.gd")
const Fx = preload("res://scripts/veh_fx.gd")
const KIND := "moto"
const MAX_V := 31.0          # m/s (112 km/h)
const MAX_R := 1.6           # ré (empurrando com os pés)
const ENGINE := 820.0        # força por roda de tração (as duas de trás)
const BRAKE := 14.0
const HP := 150.0
const GEARS := [0.0, 6.0, 12.0, 18.0, 25.0, 31.0]
const SEATS := [Vector3(0, 0.5, -0.22), Vector3(0, 0.56, -0.62)]    # piloto e garupa
const EXIT := Vector3(1.05, 0.0, -0.3)
const CAM_LEN := 4.6
const CAM_H := 1.7
const ANIM_STEER := 0.35
const LEAN := 0.5            # inclinação máxima nas curvas (rad)
const WHEELIE := 900.0       # força para levantar a frente (N·m)
const TRACK := 0.13          # meia distância entre as rodas de física de cada lado
## combustível: tanque de 40 litros (um galão de 20 L enche metade); acelerador todo na velocidade máxima
## esvazia o tanque cheio em uns 5 minutos
const TANK := 40.0
const BURN := 0.33           # % do tanque por segundo no máximo

var driver = null
var out_ms := 0
var rdrv := ""
var _nt := {}
var _nv := Vector3.ZERO
var hp := HP
var dead := false
var gas := 0.0
var brk := 0.0
var rev := 0.0
var wheelie := 0.0           # 0..1 (botão de empinar)
var steer_in := 0.0
var engine_on := false
var fuel := 100.0            # % do tanque (a partida sorteia quanto cada uma tem: vehicles.gd)
var _steer := 0.0
var _lean_a := 0.0
var _gear := 1
var _shift := 0.0
var _rpm := 0.0
var _v_prev := Vector3.ZERO
var _start_t := 0.0
var _flip_t := 0.0
var _fall_t := 0.0
var _wh_t := 0.0             # há quanto tempo está segurando o empinar
var _smoke: CPUParticles3D
var _fire: Node3D
var _wheels := []            # VehicleWheel3D (frente esq, frente dir, trás esq, trás dir)
var _vis_w := []             # {node, c, r, spin}
var _fork: Node3D            # frente que vira com o guidão (garfo, farol, guidão, espelhos)
var _fork_a := 0.0
var _lean: Node3D            # pivô da inclinação (no chão, embaixo do meio da moto)
var _body_vis: Node3D
var motor: AudioStreamPlayer3D
var starter: AudioStreamPlayer3D
var bump: AudioStreamPlayer3D
var vehicles

func _ready() -> void:
	mass = 220.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.42, -0.08)
	inertia = Vector3(150.0, 130.0, 40.0)     # giro para a frente/trás bem mais pesado que o de uma caixa
	continuous_cd = true
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 4
	linear_damp = 0.05
	angular_damp = 0.8
	collision_layer = 1
	collision_mask = 1
	var M := Parts.moto()
	_lean = Node3D.new()
	add_child(_lean)
	_body_vis = M.body
	_lean.add_child(_body_vis)
	_lean.set_meta("skin_g", _lean)        # corpo, frente e rodas: a skin entra quando o dono pilota (vehicles.gd)
	_fork = M.get("steer")
	for w in M.wheels:
		var wn: Node3D = w.node
		wn.position = w.c
		_lean.add_child(wn)
		_vis_w.append({"node": wn, "c": w.c, "r": w.r, "spin": 0.0})
	# corpo: caixa comprida (do farol à rabeta) e uma menor no guidão
	for b in [[Vector3(0.42, 0.55, 1.75), Vector3(0, 0.68, -0.05)], [Vector3(0.7, 0.2, 0.25), Vector3(0, 1.02, 0.36)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[0]
		cs.shape = bs
		cs.position = b[1]
		add_child(cs)
	for i in 4:
		var front := i < 2
		var vw0: Dictionary = _vis_w[0 if front else 1]
		var c: Vector3 = vw0.c
		var vw := VehicleWheel3D.new()
		vw.wheel_radius = float(vw0.r)
		vw.suspension_travel = 0.14
		vw.wheel_rest_length = 0.16
		vw.suspension_stiffness = 40.0
		vw.suspension_max_force = 6000.0
		vw.damping_compression = 2.2
		vw.damping_relaxation = 2.8
		vw.wheel_friction_slip = 2.4
		vw.wheel_roll_influence = 0.0
		vw.use_as_traction = not front
		vw.use_as_steering = front
		vw.position = Vector3(TRACK if i % 2 == 0 else -TRACK, c.y + 0.12, c.z)
		add_child(vw)
		_wheels.append(vw)
	motor = _snd("res://assets/sfx/veiculos/motor.ogg", 8.0, 200.0, true)
	starter = _snd("res://assets/sfx/veiculos/partida.ogg", 7.0, 100.0, false)
	bump = _snd("res://assets/sfx/land_0.wav", 6.0, 60.0, false)
	set_meta("on_shot", func(_p, _d):
		set_meta("shot_by_player", true)
		damage(10.0))
	add_to_group("explosivo")
	add_to_group("veiculo")
	# alcance de desenho (distancias.gd VEICULO): relido quando a qualidade muda
	add_to_group("dz_dist")
	aplicar_dist()


## alcance de desenho: peças miúdas só de perto, o resto até o fim da faixa do tipo (distancias.gd VEICULO)
func aplicar_dist() -> void:
	preload("res://scripts/distancias.gd").veiculo_faixa(self, "moto")

func _snd(path: String, unit: float, far: float, loop: bool) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	var st: AudioStream = load(path)
	if loop and st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	a.stream = st
	a.unit_size = unit
	a.max_distance = far
	a.position = Vector3(0, 0.5, -0.4)
	add_child(a)
	return a

# ---------------- quem pilota ----------------
func seat() -> Transform3D:
	return seat_at(0)

## banco i já com a inclinação da curva (o corpo inclina junto com a moto)
func seat_at(i: int) -> Transform3D:
	return global_transform * _lean.transform * Transform3D(Basis(), SEATS[clampi(i, 0, SEATS.size() - 1)])

func exit_of(i: int) -> Vector3:
	return Vector3(EXIT.x, EXIT.y, (SEATS[clampi(i, 0, SEATS.size() - 1)] as Vector3).z)

func exit_point() -> Vector3:
	return global_transform * EXIT

## armas neste banco (player.gd veh_cfg). Ângulos em volta da frente do banco (rad, + = para a esquerda): "ya".."yb" por
## onde dá para mirar ("two": a mesma faixa dos dois lados), "pa".."pb" para baixo e para cima, "tw" quanto o tronco
## gira, "tb" para onde o tronco fica virado na pose, "o" de onde sai a bala (no banco, mirando para a direita: do outro
## lado o x troca de sinal), "need" o que precisa antes ("out" corpo para fora da janela, "door" porta aberta),
## "nade" granadas. {} = este banco não usa armas
## moto: só a garupa, e só para os lados (para a frente tem o piloto; para trás, não)
func arm_cfg(i: int) -> Dictionary:
	if i != 1:
		return {}
	return {"two": true, "ya": 0.52, "yb": 2.2, "pa": -0.75, "pb": 0.7, "tw": 1.9, "o": Vector3(-0.42, 0.86, 0.02)}

func anim() -> String:
	if rev > 0.0 and fwd_speed() < 0.6:
		return "MotoPush"
	if _steer > ANIM_STEER:
		return "MotoR"
	if _steer < -ANIM_STEER:
		return "MotoL"
	return "Moto"

func pas_anim() -> String:
	return "MotoPas"

func cam_len() -> float:
	return CAM_LEN

func cam_h() -> float:
	return CAM_H

func uses_stick() -> bool:
	return false

func can_exit() -> bool:
	return true

func _lv() -> Vector3:
	return _nv if rdrv != "" else linear_velocity

func speed() -> float:
	return _lv().length()

func fwd_speed() -> float:
	return _lv().dot(global_transform.basis.z)

# ---------------- partida online ----------------
func net_state() -> Dictionary:
	var q := global_transform.basis.get_rotation_quaternion()
	var p := global_position
	var lv := linear_velocity
	return {"vx": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(q.x, 0.001), snappedf(q.y, 0.001), snappedf(q.z, 0.001), snappedf(q.w, 0.001)],
		"vlv": [snappedf(lv.x, 0.01), snappedf(lv.y, 0.01), snappedf(lv.z, 0.01)], "vst": snappedf(steer_in, 0.01),
		"vg": snappedf(maxf(gas, rev), 0.01), "ve": engine_on, "vhp": int(ceilf(hp)), "vr": rev > 0.0, "vf": snappedf(fuel, 0.1)}

## de quanto em quanto tempo chegam os estados de quem dirige (sobe rápido, desce devagar): com o limite de envio
## chegam 3-6 por segundo; com 0,35 s fixos o veículo parava e pulava a cada estado
var _niv := 0.1
func net_in(pid: String, m: Dictionary) -> void:
	if dead:
		return
	if rdrv == "":
		can_sleep = false
		sleeping = false
		if not engine_on and bool(m.get("ve", false)):
			_start_t = 0.6
			starter.play()
	rdrv = pid
	var x: Array = m.vx
	var l: Array = m.get("vlv", [0.0, 0.0, 0.0])
	if not _nt.is_empty():
		var iv := clampf(float(Time.get_ticks_msec() - int(_nt.t)) / 1000.0, 0.0, 2.0)
		_niv = lerpf(_niv, iv, 0.5 if iv > _niv else 0.15)
	_nt = {"p": Vector3(x[0], x[1], x[2]), "q": Quaternion(x[3], x[4], x[5], x[6]).normalized(), "t": Time.get_ticks_msec()}
	_nv = Vector3(l[0], l[1], l[2])
	steer_in = float(m.get("vst", 0.0))
	gas = float(m.get("vg", 0.0))
	rev = 1.0 if bool(m.get("vr", false)) else 0.0
	engine_on = bool(m.get("ve", false))
	fuel = float(m.get("vf", fuel))
	var h := float(m.get("vhp", hp))
	if h < hp:
		hp = h
		if hp <= 0.0:
			_explode()

func net_release() -> void:
	if rdrv == "":
		return
	rdrv = ""
	can_sleep = true
	linear_velocity = _nv
	_nv = Vector3.ZERO
	gas = 0.0
	rev = 0.0
	steer_in = 0.0
	engine_on = false

func _net_follow(_dt: float) -> void:
	if _nt.is_empty():
		return
	sleeping = false
	engine_force = 0.0
	brake = 0.0
	var age := minf(clampf(_niv * 1.3, 0.35, 1.0), (Time.get_ticks_msec() - int(_nt.t)) / 1000.0)
	var tp: Vector3 = (_nt.p as Vector3) + _nv * age
	var q1: Quaternion = _nt.q
	var err := tp - global_position
	if err.length() > maxf(6.0, _nv.length() * 0.4):        # (rápido: erro maior antes de pular)
		global_transform = Transform3D(Basis(q1), tp)
		linear_velocity = _nv
		angular_velocity = Vector3.ZERO
		return
	linear_velocity = _nv + err * 5.0
	var dq := q1 * global_transform.basis.get_rotation_quaternion().inverse()
	if dq.w < 0.0:
		dq = -dq
	var ang := dq.get_angle()
	angular_velocity = dq.get_axis().normalized() * ang * 6.0 if ang > 0.001 else Vector3.ZERO

func get_in(p) -> void:
	driver = p
	can_sleep = false
	sleeping = false
	restart()

## liga o motor (subiu para pilotar ou abasteceu com o tanque seco): sem combustível não pega
func restart() -> void:
	if not dead and fuel > 0.0 and not engine_on:
		engine_on = true
		_start_t = 0.6
		starter.play()

## gasta combustível com o motor ligado (carga 0..1: acelerador e velocidade); acabou, o motor morre
func burn(dt: float, load: float) -> void:
	fuel = maxf(0.0, fuel - dt * BURN * (0.1 + 0.9 * clampf(load, 0.0, 1.0)))
	if fuel <= 0.0:
		engine_on = false

func get_out() -> void:
	if driver != null:
		out_ms = Time.get_ticks_msec()
	driver = null
	can_sleep = true
	gas = 0.0
	rev = 0.0
	brk = 0.0
	wheelie = 0.0
	steer_in = 0.0
	engine_on = false

# ---------------- física ----------------
func _physics_process_dz(dt: float) -> void:
	var v := fwd_speed()
	_visuals(dt, v)
	if rdrv != "":
		_net_follow(dt)
		_steer = move_toward(_steer, steer_in, dt * 3.0)
		_start_t = maxf(0.0, _start_t - dt)
		_engine_sound(dt, v)
		return
	var drive := 0.0
	var br := 0.0
	if dead or driver == null:
		br = 6.0
	else:
		var run := engine_on and _start_t <= 0.0
		if run:
			burn(dt, 0.55 * gas + 0.45 * clampf(absf(v) / MAX_V, 0.0, 1.0))
			run = engine_on
		if brk > 0.0:
			br = BRAKE * brk
			if absf(v) < 0.6:
				br = 6.0
		if run and gas > 0.0:
			if v < -0.5:
				br = maxf(br, BRAKE)
			else:
				drive = ENGINE * gas * clampf(1.0 - v / MAX_V, 0.0, 1.0) * (0.3 if _shift > 0.0 else 1.0)
		elif rev > 0.0:
			# ré: o piloto empurra com os pés (devagar, nem precisa do motor)
			if v > 1.0:
				br = maxf(br, BRAKE)
			else:
				drive = -ENGINE * 0.22 * rev * clampf(1.0 + v / MAX_R, 0.0, 1.0)
		elif gas <= 0.0:
			br = maxf(br, 0.6)
	engine_force = drive
	brake = br
	var lim := lerpf(0.5, 0.06, clampf(absf(v) / (MAX_V * 0.55), 0.0, 1.0))
	_steer = move_toward(_steer, steer_in, dt * 3.0)
	steering = move_toward(steering, -steer_in * lim, dt * 2.2)
	_upright(dt)
	_wheelie(dt, v)
	_start_t = maxf(0.0, _start_t - dt)
	_engine_sound(dt, v)
	_crash(dt)
	_damage_tick(dt)
	_run_over()
	_unflip(dt)
	if global_position.y < -2.5 and not dead:
		damage(9999.0)

## a física não tomba de lado (o piloto equilibra): segura o giro em volta do comprimento da moto.
## Para a frente/trás fica livre (empinar, capotar). Destruída, cai de lado.
func _upright(dt: float) -> void:
	if dead:
		return
	var B := global_transform.basis
	if B.y.y < 0.1:
		return                                   # de cabeça para baixo: deixa cair
	# tira o giro de lado e devolve para em pé, com força só no eixo do comprimento. (No Godot 4.7 mexer
	# direto na velocidade de giro apagava também a curva das rodas: a moto só andava reto.)
	var roll := asin(clampf(B.x.y, -1.0, 1.0))
	var w := angular_velocity.dot(B.z)
	apply_torque(B.z * inertia.z * (-roll * 10.0 - w) * minf(1.0, dt * 30.0) / maxf(dt, 0.001))

## empinar: segurando o botão (andando ou acelerando) a frente sobe aos poucos (quanto mais tempo segura, mais
## alto); soltou, ela desce. Segurando demais passa do ponto e capota para trás.
func _wheelie(dt: float, v: float) -> void:
	if dead or driver == null:
		_wh_t = 0.0
		return
	var B := global_transform.basis
	var pitch := asin(clampf(B.z.y, -1.0, 1.0))
	var held := wheelie > 0.0
	var rear_on: bool = (_wheels[2] as VehicleWheel3D).is_in_contact() or (_wheels[3] as VehicleWheel3D).is_in_contact()
	if held and (v > 1.5 or gas > 0.0) and (rear_on or _wh_t > 0.0):
		_wh_t += dt
	else:
		_wh_t = 0.0
	if pitch > 1.3:
		if held:
			apply_torque(-B.x * 700.0)           # passou do ponto: vai para trás
		return
	var rate := angular_velocity.dot(-B.x)
	if _wh_t > 0.0:
		# a frente sobe uns 20 graus por segundo segurando; passou de uns 75 graus, capota
		var target := minf(0.12 + _wh_t * 0.36, 1.55)
		var grav := mass * 9.8 * 0.45 * cos(pitch)
		apply_torque(-B.x * clampf(grav + (target - pitch) * 2400.0 - rate * 700.0, -1600.0, 2600.0))
	elif pitch > 0.06:
		# soltou: o piloto joga o peso para a frente e a roda da frente desce (sem bater seco: freia a descida
		# perto do chão, senão passava do ponto e a moto ficava de nariz no chão com a traseira para cima)
		apply_torque(-B.x * clampf(-pitch * 1100.0 - rate * 600.0, -1300.0, 700.0))
		engine_force *= 0.3                      # e alivia o acelerador até a frente encostar
	elif pitch < -0.08:
		# de nariz para baixo (traseira levantada): o piloto joga o peso para trás e a traseira volta ao chão
		apply_torque(-B.x * clampf(-pitch * 1500.0 - rate * 500.0, 0.0, 2000.0))

## desenho: rodas giram e acompanham a suspensão; a moto inclina na curva conforme a velocidade
func _visuals(dt: float, v: float) -> void:
	var sp := clampf(absf(v) / 14.0, 0.0, 1.0)
	var want := _steer * LEAN * sp if not dead else 0.0
	_lean_a = lerpf(_lean_a, want, minf(1.0, dt * 4.0))
	_lean.rotation.z = _lean_a
	# guidão: vira junto com a direção (bem visível parado e devagar, menos em alta velocidade)
	var fa := -_steer * lerpf(0.45, 0.2, sp) if not dead else _fork_a
	_fork_a = lerpf(_fork_a, fa, minf(1.0, dt * 10.0))
	var FB := Basis(Parts.MOTO_STEER_A, _fork_a)
	if _fork:
		_fork.basis = FB
	for i in 2:
		var w: Dictionary = _vis_w[i]
		# giro desenhado com limite: rápido demais (6 voltas por segundo a 50 km/h) parece parado na tela
		var wr := clampf(v / float(w.r), -9.0, 9.0)
		w.spin = fmod(float(w.spin) + wr * dt, TAU)
		var a: VehicleWheel3D = _wheels[i * 2]
		var b: VehicleWheel3D = _wheels[i * 2 + 1]
		var hub := to_local((a.global_position + b.global_position) * 0.5)
		var c: Vector3 = w.c
		var n: Node3D = w.node
		var hp := Vector3(0.0, clampf(hub.y, c.y - 0.1, c.y + 0.1), c.z)
		if i == 0:
			# roda da frente: vira com o garfo em volta do eixo da direção
			hp = Parts.MOTO_STEER_P + FB * (hp - Parts.MOTO_STEER_P)
			n.transform = Transform3D(FB * Basis(Vector3.RIGHT, float(w.spin)), hp)
		else:
			n.position = hp
			n.rotation = Vector3(float(w.spin), 0.0, 0.0)

## motor com marchas: acelerando, a rotação sobe dentro da marcha; sem acelerar volta para a marcha lenta
## (só o motor ligado), mesmo andando
func _engine_sound(dt: float, v: float) -> void:
	if not engine_on or dead:
		if motor.playing:
			# desligou (o piloto saiu): o giro cai e o som some
			_rpm = 0.0
			motor.pitch_scale = maxf(0.6, motor.pitch_scale - dt * 1.4)
			motor.volume_db = move_toward(motor.volume_db, -50.0, dt * 55.0)
			if motor.volume_db <= -49.0:
				motor.stop()
		return
	if _start_t > 0.25:
		return
	if not motor.playing:
		motor.volume_db = -30.0
		motor.play()
	var s := absf(v)
	var g := 1
	while g < GEARS.size() - 1 and s > GEARS[g]:
		g += 1
	if g != _gear:
		if g > _gear:
			_shift = 0.18
		_gear = g
	_shift = maxf(0.0, _shift - dt)
	var lo: float = GEARS[_gear - 1]
	var hi: float = GEARS[_gear]
	var in_gear := clampf((s - lo) / maxf(0.1, hi - lo), 0.0, 1.0)
	var load_k := gas
	var tgt := 0.14 + 0.05 * clampf(s / MAX_V, 0.0, 1.0)    # sem acelerar: marcha lenta (só o motor ligado)
	if load_k > 0.05:
		tgt = 0.2 + 0.75 * in_gear + 0.12 * load_k
		if s < 0.5:
			tgt = 0.14 + 0.45 * load_k
		if _shift > 0.0:
			tgt *= 0.7
	_rpm = lerpf(_rpm, tgt, minf(1.0, dt * (8.0 if tgt > _rpm else 4.0)))
	# moto: ronco mais fino que o do buggy
	motor.pitch_scale = 1.05 + _rpm * 1.25
	var vol := lerpf(-12.0, -2.0, clampf(_rpm + load_k * 0.3, 0.0, 1.0))
	motor.volume_db = move_toward(motor.volume_db, vol, dt * 30.0)

## batida forte: dano na moto e quem está nela é jogado longe; capotou (empinou demais, caiu de lado): cai
func _crash(dt: float) -> void:
	var lv := linear_velocity
	var dv := (lv - _v_prev).length()
	var vprev := _v_prev
	_v_prev = lv
	if dt <= 0.0:
		return
	var acc := dv / dt
	if acc > 140.0 and dv > 5.0:
		bump.pitch_scale = randf_range(0.7, 0.9)
		bump.volume_db = clampf(dv - 8.0, -6.0, 8.0)
		bump.play()
		damage((dv - 5.0) * 5.0)
		if dv > 8.0:
			_throw_riders(vprev * 0.55 + Vector3(0, 3.0, 0), (dv - 8.0) * 3.0 + 5.0)
	# virada (de costas ou de lado) com gente em cima: todo mundo cai
	var up := global_transform.basis.y
	if up.y < 0.35:
		_fall_t += dt
		if _fall_t > 0.25:
			_throw_riders(lv * 0.5 + Vector3(0, 2.5, 0), 8.0)
	else:
		_fall_t = 0.0

## quem está nesta moto (neste aparelho) cai dela
func _throw_riders(v: Vector3, dmg: float) -> void:
	if vehicles == null:
		return
	var p = vehicles.player
	if p and p.veh == self:
		vehicles.force_out()
		p.fling(v, dmg, "")

func _run_over() -> void:
	if dead or vehicles == null or linear_velocity.length() < 3.5:
		return
	var inv := global_transform.affine_inverse()
	vehicles.crush(self, func(c: Vector3) -> bool:
		var q := inv * c
		return absf(q.x) < 0.65 and absf(q.z) < 1.25 and q.y > -1.3 and q.y < 2.2, true, 4.0)   # canto da caixa: 2,61 m

func hit_vel() -> Vector3:
	return linear_velocity

## caída e parada por 3 s (sem ninguém): levanta sozinha e fica em pé
func _unflip(dt: float) -> void:
	if dead:
		return
	var up := global_transform.basis.y
	# caída ou parada inclinada para a frente/trás (mais de 35 graus) e quase parada: volta a ficar em pé
	if up.y < 0.82 and linear_velocity.length() < 1.5 and _wh_t <= 0.0:
		_flip_t += dt
	else:
		_flip_t = 0.0
	if _flip_t > (1.0 if driver != null else 3.0):
		var fz := global_transform.basis.z
		var yaw := atan2(fz.x, fz.z)
		var q0 := global_transform.basis.get_rotation_quaternion()
		var q1 := Quaternion(Vector3.UP, yaw)
		var k := minf(1.0, dt * 1.5)
		global_transform = Transform3D(Basis(q0.slerp(q1, k)), global_position + Vector3(0, dt * 0.8, 0))
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		if global_transform.basis.y.y > 0.97:
			_flip_t = 0.0

func damage(d: float) -> void:
	if dead or d <= 0.0:
		return
	hp -= d
	if hp <= 0.0:
		_explode()

func on_blast(p: Vector3, R: float) -> void:
	var d := p.distance_to(global_position + Vector3(0, 0.6, 0))
	if d < R * 1.3:
		load("res://scripts/vehicles.gd").wake(self)     # estacionado e congelado: volta para a física antes do empurrão
		damage(160.0 * (1.0 - d / (R * 1.3)))
		apply_central_impulse((global_position - p).normalized() * 900.0 * (1.0 - d / (R * 1.3)) + Vector3(0, 500, 0))

func _damage_tick(dt: float) -> void:
	if dead:
		return
	var k := hp / HP
	if k < 0.4 and _smoke == null:
		_smoke = Fx.smoke(self, Vector3(0, 0.7, 0.1))
	if k < 0.15:
		if _fire == null:
			_fire = Fx.fire(self, Vector3(0, 0.7, 0.1), 0.5)
		hp -= dt * 9.0
		if driver:
			driver.hurt(dt * 3.0)
		if hp <= 0.0:
			_explode()

func _explode() -> void:
	if dead:
		return
	load("res://scripts/vehicles.gd").wake(self)
	dead = true
	hp = 0.0
	engine_on = false
	rdrv = ""
	if vehicles:
		vehicles.vehicle_died(self)
	Fx.explode(self, global_position + Vector3(0, 0.6, 0), 0.7, vehicles)
	Fx.burn_look(_lean)
	if _fire == null:
		_fire = Fx.fire(self, Vector3(0, 0.6, 0.0), 0.8)
	if _smoke == null:
		_smoke = Fx.smoke(self, Vector3(0, 0.9, 0.0))
	apply_central_impulse(Vector3(randf_range(-150, 150), 1300.0, randf_range(-150, 150)))
	apply_torque_impulse(Vector3(randf_range(-120, 120), 0, randf_range(-220, 220)))
	get_tree().create_timer(22.0).timeout.connect(func():
		if is_instance_valid(_fire):
			_fire.queue_free())

func _physics_process(dt: float) -> void:
	# estacionado e parado (a física pôs para dormir), sem ninguém, motor desligado e já em silêncio: nada para
	# calcular (antes de o som acabar de sumir, segue: senão o ronco ficava tocando para sempre)
	if sleeping and driver == null and rdrv == "" and not engine_on and not dead and not motor.playing:
		return
	var t0 := Time.get_ticks_usec()
	_physics_process_dz(dt)
	preload("res://scripts/perf.gd").add("veiculos(f)", t0)
