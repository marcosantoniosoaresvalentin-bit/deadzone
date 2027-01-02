## BUGGY: carro de verdade com física (VehicleBody3D): 4 rodas com suspensão que giram conforme anda e as
## da frente esterçam, tração nas 4, motor com marchas (o som sobe e cai a cada troca), acelerador,
## freio e ré. Volante gira junto com a direção. Leva dano de tiro, granada e batida; muito dano: fumaça,
## depois fogo e explosão (fica a carcaça queimada).
## PNEUS: tiro no pneu fura (o pneu some e a roda anda só no aro: menor, quase sem aderência e arrastando, o carro
## baixa daquele lado e puxa para ele, sacode e não corre tanto). Um furado já fica difícil de segurar; dois ou mais,
## quase impossível. No asfalto o aro solta faísca, na terra abre um sulco (pneus.gd). Troca com o item "pneu".
extends VehicleBody3D

const Parts = preload("res://scripts/veh_parts.gd")
const Fx = preload("res://scripts/veh_fx.gd")
const KIND := "buggy"
const MAX_V := 27.0          # m/s (97 km/h)
const MAX_R := 7.0           # ré
const ENGINE := 2600.0       # força do motor (N, por roda de tração)
const BRAKE := 38.0
const HP := 260.0
const GEARS := [0.0, 7.5, 13.5, 20.0, 27.0]    # velocidade em que cada marcha termina
const SEAT := Vector3(0.4, 0.42, -0.2)       # onde fica a origem do personagem sentado (no carro)
const SEATS := [SEAT, Vector3(-0.4, 0.42, -0.2)]   # motorista e passageiro
const EXIT := Vector3(1.75, 0.0, -0.2)
const CAM_LEN := 6.2
const CAM_H := 1.9
const ANIM_STEER := 0.35
## combustível: tanque de 55 litros (um galão de 20 L enche pouco mais de um terço); gasta mais acelerando e
## correndo: acelerador todo na velocidade máxima esvazia o tanque cheio em uns 5 minutos e meio
const TANK := 55.0
const BURN := 0.3            # % do tanque por segundo no máximo
const ARO_R := Parts.ARO_R   # raio da roda sem o pneu (só o aro)
const ARO_ATRITO := 0.85      # aderência da roda no aro (com pneu: 2,6)
const ARO_ARRASTO := 10.0     # freio do aro arrastando no chão (puxa o carro para o lado dele)
const FURO_MOTOR := 0.45      # força do motor que sobra na roda sem pneu (o aro patina)
const FURO_VMAX := [1.0, 0.68, 0.5, 0.38, 0.3]        # velocidade máxima com 0, 1, 2, 3 e 4 pneus furados
## pneu furado, com 0, 1, 2, 3 e 4 furos: o aro batendo sacode o carro para os lados (SACODE: força da guinada) e o
## volante treme sozinho (TREME, rad) e puxa para o lado do aro (PUXA, rad por pneu da frente; o de trás puxa 60%).
## Com um furo dá para segurar o carro, com muito trabalho no volante (no teste com reação de 0,25 s: até ~30° para
## os lados); com dois ou três, as guinadas são longas e fortes (o carro roda ou sai da estrada: quase impossível).
const FURO_SACODE := [0.0, 1.0, 12.0, 16.0, 17.0]
const FURO_TREME := [0.0, 0.05, 0.3, 0.38, 0.42]
const FURO_PUXA := 0.055
const FURO_WOB := [[0.1, 0.35], [0.45, 1.0]]     # cada guinada dura isso (s): com um furo e com dois ou mais
const FURO_WOB_V := [6.0, 3.5]                   # quão rápido o tranco troca de lado (com um e com dois ou mais)
const FURO_KV := 6.0          # com dois ou mais furos o tranco já é forte a 6 m/s (com um, a 10 m/s)

var driver = null            # jogador dirigindo (neste aparelho)
var out_ms := 0              # quando o motorista daqui saiu (abate de quem largou o carro andando)
var rdrv := ""               # partida online: ID do parceiro que está dirigindo (o carro segue o que ele manda)
var _nt := {}                # último estado recebido de quem dirige
var _nv := Vector3.ZERO
var hp := HP
var dead := false
var gas := 0.0               # 0..1
var brk := 0.0
var rev := 0.0
var steer_in := 0.0          # -1 esquerda .. 1 direita
var engine_on := false
var fuel := 100.0            # % do tanque (a partida sorteia quanto cada um tem: vehicles.gd)
var _steer := 0.0
var _gear := 1
var _shift := 0.0
var _rpm := 0.0
var _v_prev := Vector3.ZERO
var _start_t := 0.0
var _burn := 0.0
var _flip_t := 0.0
var _smoke: CPUParticles3D
var _fire: Node3D
var _wheels := []
var _steer_node: Node3D
var _body_vis: Node3D
var motor: AudioStreamPlayer3D
var starter: AudioStreamPlayer3D
var bump: AudioStreamPlayer3D
var vehicles                 # o gerente (vehicles.gd)
var furos := 0               # pneus furados (bit i = roda i: frente esq., frente dir., trás esq., trás dir.)
var _pn = null               # faísca, sulco e estouro (pneus.gd, criado no primeiro furo)
var _pneu_mi := []           # malha do pneu de cada roda (some quando fura)
var _r_cheia := []           # raio de cada roda com o pneu
var _furo_ms := -100000      # quando um pneu furou ou foi trocado aqui (a rede não desfaz logo em seguida)
var _wob := 0.0              # sacudida do aro (-1..1)
var _puxa := 0.0             # para que lado os aros puxam o volante (+ esquerda, - direita)
var _macaco := -1            # roda com o canto do carro levantado (alguém trocando o pneu dela)
var _wob_alvo := 0.0
var _wob_t := 0.0

func _ready() -> void:
	mass = 850.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.12, -0.05)      # bem baixo: o buggy é largo e não capota à toa
	continuous_cd = true
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 4
	linear_damp = 0.05
	angular_damp = 0.6
	collision_layer = 1
	collision_mask = 1
	var M := Parts.buggy()
	_body_vis = M.body
	add_child(_body_vis)
	_steer_node = M.steer
	# carroceria: caixa da lataria + caixa da gaiola (capotar não atravessa o chão)
	for b in [[Vector3(1.65, 0.55, 3.7), Vector3(0, 0.76, 0.0)], [Vector3(1.5, 0.62, 2.0), Vector3(0, 1.33, -0.35)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[0]
		cs.shape = bs
		cs.position = b[1]
		add_child(cs)
	for i in (M.wheels as Array).size():
		var w: Dictionary = M.wheels[i]
		var vw := VehicleWheel3D.new()
		var c: Vector3 = w.c
		vw.wheel_radius = float(w.r)
		vw.suspension_travel = 0.22
		vw.wheel_rest_length = 0.26
		vw.suspension_stiffness = 38.0
		vw.suspension_max_force = 9000.0
		vw.damping_compression = 1.9
		vw.damping_relaxation = 2.4
		vw.wheel_friction_slip = 2.6
		vw.wheel_roll_influence = 0.04
		vw.use_as_traction = true
		vw.use_as_steering = c.z > 0.0
		vw.position = Vector3(c.x, c.y + 0.18, c.z)
		vw.add_child(w.node)
		add_child(vw)
		_wheels.append(vw)
		_r_cheia.append(float(w.r))
		_pneu_mi.append((w.node as Node).get_node_or_null("pneu"))
	motor = _snd("res://assets/sfx/veiculos/motor.ogg", 9.0, 220.0, true)
	starter = _snd("res://assets/sfx/veiculos/partida.ogg", 8.0, 120.0, false)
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
	preload("res://scripts/distancias.gd").veiculo_faixa(self, "buggy")

func _snd(path: String, unit: float, far: float, loop: bool) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	var st: AudioStream = load(path)
	if loop and st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	a.stream = st
	a.unit_size = unit
	a.max_distance = far
	a.position = Vector3(0, 0.7, -1.2)
	add_child(a)
	return a

# ---------------- quem dirige ----------------
func seat() -> Transform3D:
	return seat_at(0)

func seat_at(i: int) -> Transform3D:
	return global_transform * Transform3D(Basis(), SEATS[clampi(i, 0, SEATS.size() - 1)])

## saída do banco i (o passageiro desce pelo outro lado)
func exit_of(i: int) -> Vector3:
	return Vector3(EXIT.x * signf((SEATS[clampi(i, 0, SEATS.size() - 1)] as Vector3).x), EXIT.y, EXIT.z)

func exit_point() -> Vector3:
	return global_transform * EXIT

## armas neste banco (player.gd veh_cfg). Ângulos em volta da frente do banco (rad, + = para a esquerda): "ya".."yb" por
## onde dá para mirar ("two": a mesma faixa dos dois lados), "pa".."pb" para baixo e para cima, "tw" quanto o tronco
## gira, "tb" para onde o tronco fica virado na pose, "o" de onde sai a bala (no banco, mirando para a direita: do outro
## lado o x troca de sinal), "need" o que precisa antes ("out" corpo para fora da janela, "door" porta aberta),
## "nade" granadas, "ln" quanto o tronco tomba para fora (rad, para a direita). {} = este banco não usa armas
## carro: só o passageiro, e só com o corpo para fora da janela dele (lado direito): para o lado, para a frente e para
## trás por fora da lataria (para dentro do carro não)
func arm_cfg(i: int) -> Dictionary:
	if i != 1:
		return {}
	return {"need": "out", "ya": -2.9, "yb": 0.26, "pa": -0.6, "pb": 1.0, "tw": 1.9, "tb": -0.6, "ln": 0.5, "o": Vector3(-0.62, 0.9, 0.05)}

func anim() -> String:
	if _steer > ANIM_STEER:
		return "DriveR"
	if _steer < -ANIM_STEER:
		return "DriveL"
	return "Drive"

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

## velocidade para a frente (negativa = de ré)
func fwd_speed() -> float:
	return _lv().dot(global_transform.basis.z)

# ---------------- partida online ----------------
## o que vai para os parceiros quando eu dirijo
func net_state() -> Dictionary:
	var q := global_transform.basis.get_rotation_quaternion()
	var p := global_position
	var lv := linear_velocity
	return {"vx": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(q.x, 0.001), snappedf(q.y, 0.001), snappedf(q.z, 0.001), snappedf(q.w, 0.001)],
		"vlv": [snappedf(lv.x, 0.01), snappedf(lv.y, 0.01), snappedf(lv.z, 0.01)], "vst": snappedf(steer_in, 0.01),
		"vg": snappedf(maxf(gas, rev), 0.01), "ve": engine_on, "vhp": int(ceilf(hp)), "vf": snappedf(fuel, 0.1), "vp": furos}

## um parceiro está dirigindo: o carro vai para onde ele manda (sem física própria aqui)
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
			_start_t = 0.9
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
	engine_on = bool(m.get("ve", false))
	fuel = float(m.get("vf", fuel))
	if m.has("vp") and Time.get_ticks_msec() - _furo_ms > 1500:
		set_furos(int(m.vp))
	var h := float(m.get("vhp", hp))
	if h < hp:
		hp = h
		if hp <= 0.0:
			_explode()

## o parceiro desceu: o carro volta a ter física aqui, do lugar onde ele deixou
func net_release() -> void:
	if rdrv == "":
		return
	rdrv = ""
	can_sleep = true
	linear_velocity = _nv
	_nv = Vector3.ZERO
	gas = 0.0
	steer_in = 0.0
	engine_on = false

## segue quem dirige puxando pela velocidade (continua com física: rodas, suspensão e batidas iguais)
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
	can_sleep = false            # com motorista não "dorme" (dormindo, a física ignora o acelerador)
	sleeping = false
	restart()

## liga o motor (entrou para dirigir ou abasteceu com o tanque seco): sem combustível não pega
func restart() -> void:
	if not dead and fuel > 0.0 and not engine_on:
		engine_on = true
		_start_t = 0.9
		starter.play()

func get_out() -> void:
	if driver != null:
		out_ms = Time.get_ticks_msec()
	driver = null
	can_sleep = true
	gas = 0.0
	rev = 0.0
	steer_in = 0.0
	brk = 0.0
	engine_on = false

## gasta combustível com o motor ligado (carga 0..1: acelerador e velocidade); acabou, o motor morre
func burn(dt: float, load: float) -> void:
	fuel = maxf(0.0, fuel - dt * BURN * (0.1 + 0.9 * clampf(load, 0.0, 1.0)))
	if fuel <= 0.0:
		engine_on = false

# ---------------- física ----------------
func _physics_process_dz(dt: float) -> void:
	var v := fwd_speed()
	if rdrv != "":
		_net_follow(dt)
		_steer = move_toward(_steer, steer_in, dt * 3.0)
		steering = move_toward(steering, -steer_in * lerpf(0.55, 0.11, clampf(absf(v) / (MAX_V * 0.75), 0.0, 1.0)), dt * 1.8)
		if _steer_node:
			_steer_node.rotation.z = -steering / 0.55 * 2.4
		_start_t = maxf(0.0, _start_t - dt)
		_engine_sound(dt, v)
		if _pn:
			_pn.tick(dt)
		return
	var vmax: float = MAX_V * float(FURO_VMAX[mini(n_furos(), 4)])
	var drive := 0.0
	var br := 0.0
	if dead or driver == null:
		br = 10.0                              # sem motorista: freio de mão (não desce a ladeira sozinho)
	else:
		var run := engine_on and _start_t <= 0.0
		if run:
			burn(dt, 0.55 * maxf(gas, rev) + 0.45 * clampf(absf(v) / MAX_V, 0.0, 1.0))
			run = engine_on
		if brk > 0.0:
			br = BRAKE * brk
			if absf(v) < 0.6:
				br = 10.0                         # freio: quase parado segura de vez (não desce nem anda)
		if run and gas > 0.0:
			if v < -1.0:
				br = maxf(br, BRAKE)          # estava de ré: freia antes de ir para a frente
			else:
				drive = ENGINE * gas * clampf(1.0 - v / vmax, 0.0, 1.0) * (0.25 if _shift > 0.0 else 1.0)
		elif run and rev > 0.0:
			if v > 1.0:
				br = maxf(br, BRAKE)          # andando para a frente: a ré primeiro freia
			else:
				drive = -ENGINE * 0.7 * rev * clampf(1.0 + v / MAX_R, 0.0, 1.0)
		elif gas <= 0.0 and rev <= 0.0:
			br = maxf(br, 1.2)                # tirou o pé: freio motor
	engine_force = drive
	brake = br
	# direção: vira menos quanto mais rápido (não capota à toa)
	var lim := lerpf(0.55, 0.11, clampf(absf(v) / (MAX_V * 0.75), 0.0, 1.0))
	var tgt := -steer_in * lim
	if furos != 0:
		tgt += _furo_volante(dt, v)
	_steer = move_toward(_steer, steer_in, dt * 3.0)
	steering = move_toward(steering, tgt, dt * (1.8 if furos == 0 else 2.6))
	if _steer_node:
		_steer_node.rotation.z = -steering / 0.55 * 2.4
	if furos != 0:
		_furo_fisica(dt, v)
	if _pn:
		_pn.tick(dt)
	_start_t = maxf(0.0, _start_t - dt)
	_engine_sound(dt, v)
	_crash(dt)
	_damage_tick(dt)
	_run_over(v)
	_unflip(dt)
	# caiu no mar / fora do mapa
	if global_position.y < -2.5 and not dead:
		damage(9999.0)

## motor com marchas: acelerando, a rotação sobe dentro da marcha e cai na troca; sem acelerar volta para a
## marcha lenta (só o motor ligado), mesmo andando. Desligado (o motorista saiu): o giro cai e o som some
func _engine_sound(dt: float, v: float) -> void:
	if not engine_on or dead:
		if motor.playing:
			_rpm = 0.0
			motor.pitch_scale = maxf(0.45, motor.pitch_scale - dt * 1.1)
			motor.volume_db = move_toward(motor.volume_db, -50.0, dt * 55.0)
			if motor.volume_db <= -49.0:
				motor.stop()
		return
	if _start_t > 0.35:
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
			_shift = 0.25
		_gear = g
	_shift = maxf(0.0, _shift - dt)
	var lo: float = GEARS[_gear - 1]
	var hi: float = GEARS[_gear]
	var in_gear := clampf((s - lo) / maxf(0.1, hi - lo), 0.0, 1.0)
	var load_k := maxf(gas, rev)
	var tgt := 0.12 + 0.05 * clampf(s / MAX_V, 0.0, 1.0)    # sem acelerar: marcha lenta (só o motor ligado)
	if load_k > 0.05:
		tgt = 0.18 + 0.7 * in_gear + 0.12 * load_k
		if s < 0.5:
			tgt = 0.12 + 0.35 * load_k         # parado acelerando: ronca no lugar
		if _shift > 0.0:
			tgt *= 0.7
	_rpm = lerpf(_rpm, tgt, minf(1.0, dt * (6.0 if tgt > _rpm else 3.5)))
	motor.pitch_scale = 0.72 + _rpm * 0.95
	var vol := lerpf(-10.0, 0.0, clampf(_rpm + load_k * 0.3, 0.0, 1.0))
	motor.volume_db = move_toward(motor.volume_db, vol, dt * 30.0)

## batida: mudança brusca de velocidade (bateu em parede, árvore, outro carro)
func _crash(dt: float) -> void:
	var lv := linear_velocity
	var dv := (lv - _v_prev).length()
	_v_prev = lv
	if dt <= 0.0:
		return
	var acc := dv / dt
	if acc > 160.0 and dv > 6.0:
		bump.pitch_scale = randf_range(0.6, 0.8)
		bump.volume_db = clampf(dv - 8.0, -6.0, 8.0)
		bump.play()
		damage((dv - 6.0) * 7.0)
		if driver and dv > 11.0:
			driver.hurt((dv - 11.0) * 3.0)

## atropelar: quem encostar na lataria com o carro andando (frente, ré ou de lado) morre na hora
func _run_over(_v: float) -> void:
	if dead or vehicles == null or linear_velocity.length() < 3.5:
		return
	var inv := global_transform.affine_inverse()
	vehicles.crush(self, func(c: Vector3) -> bool:
		var q := inv * c
		return absf(q.x) < 1.35 and absf(q.z) < 2.45 and q.y > -1.3 and q.y < 2.3, true, 5.0)   # canto da caixa: 3,62 m

## velocidade de quem o carro atropela (arremesso)
func hit_vel() -> Vector3:
	return linear_velocity

## capotado e parado por 3 s: desvira devagar (como se alguém empurrasse) e assenta nas rodas
func _unflip(dt: float) -> void:
	if dead:
		return
	var up := global_transform.basis.y
	if up.y < 0.45 and linear_velocity.length() < 1.5:
		_flip_t += dt
	else:
		_flip_t = 0.0
	if _flip_t > 3.0:
		var yaw := atan2(global_transform.basis.z.x, global_transform.basis.z.z)
		var q0 := global_transform.basis.get_rotation_quaternion()
		var q1 := Quaternion(Vector3.UP, yaw)
		var k := minf(1.0, dt * 1.5)
		global_transform = Transform3D(Basis(q0.slerp(q1, k)), global_position + Vector3(0, dt * 1.2, 0))
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		if global_transform.basis.y.y > 0.97:
			_flip_t = 0.0

# ---------------- pneus ----------------
func tem_furo(i: int) -> bool:
	return (furos & (1 << i)) != 0

func n_furos() -> int:
	var n := 0
	for i in _wheels.size():
		if tem_furo(i):
			n += 1
	return n

## tiro na roda i (gun.gd): no pneu fura; no aro é tiro na lataria
func tire_shot(i: int, pneu: bool) -> void:
	set_meta("shot_by_player", true)
	if pneu:
		pop_tire(i)
	else:
		damage(10.0)

## fura o pneu da roda i (avisa: manda para os outros aparelhos; fx: estouro com pedaços e som)
func pop_tire(i: int, avisa := true, fx := true) -> void:
	if i < 0 or i >= _wheels.size() or tem_furo(i) or _pneu_mi.size() <= i or _pneu_mi[i] == null:
		return
	furos |= 1 << i
	_furo_ms = Time.get_ticks_msec()
	_roda(i)
	if fx and _pn:
		_pn.estouro(i)
	if avisa and vehicles:
		vehicles.tire_changed(self, i, true)

## pneu novo na roda i (terminou a troca aqui ou chegou pela rede)
func fix_tire(i: int, avisa := true) -> void:
	if i < 0 or i >= _wheels.size() or not tem_furo(i):
		return
	furos &= ~(1 << i)
	_furo_ms = Time.get_ticks_msec()
	_roda(i)
	if avisa and vehicles:
		vehicles.tire_changed(self, i, false)

## estado inteiro dos pneus (quem dirige manda): sem estouro, só corrige
func set_furos(mask: int) -> void:
	for i in _wheels.size():
		var f := (mask & (1 << i)) != 0
		if f and not tem_furo(i):
			pop_tire(i, false, false)
		elif not f and tem_furo(i):
			fix_tire(i, false)

## trocando o pneu da roda i: o canto do carro sobe aos poucos, como num macaco (k: 0 no aro, 1 na altura do pneu
## cheio), para o pneu novo entrar sem afundar no chão; i = -1 baixa de novo
func macaco(i: int, k: float) -> void:
	if _macaco >= 0 and _macaco != i:
		var j := _macaco
		_macaco = -1
		_roda(j)
	if i < 0 or i >= _wheels.size() or not tem_furo(i):
		return
	var vw := _wheels[i] as VehicleWheel3D
	var r := lerpf(ARO_R, float(_r_cheia[i]), clampf(k, 0.0, 1.0))
	if _macaco != i or absf(vw.wheel_radius - r) > 0.002:
		_macaco = i
		vw.wheel_radius = r
		load("res://scripts/vehicles.gd").wake(self)
		sleeping = false

## a roda i com ou sem pneu: malha, raio e aderência
func _roda(i: int) -> void:
	var f := tem_furo(i)
	if _pn == null and f:
		_pn = load("res://scripts/pneus.gd").new()
		_pn.setup(self)
		add_child(_pn)
	var mi := _pneu_mi[i] as Node3D
	if mi:
		mi.visible = not f
	var vw := _wheels[i] as VehicleWheel3D
	vw.wheel_radius = ARO_R if f else float(_r_cheia[i])
	if _macaco == i:
		_macaco = -1
	vw.wheel_friction_slip = ARO_ATRITO if f else 2.6
	_puxa = 0.0
	for j in _wheels.size():
		if tem_furo(j):
			var wp := (_wheels[j] as Node3D).position
			_puxa += signf(wp.x) * (1.0 if wp.z > 0.0 else 0.6)
	load("res://scripts/vehicles.gd").wake(self)        # estacionado e congelado: assenta no aro
	sleeping = false

## andando com pneu furado: o aro arrasta (puxa para o lado dele) e bate no chão (sacode para os lados)
func _furo_fisica(dt: float, v: float) -> void:
	var sp := absf(v)
	var chao := false
	for i in _wheels.size():
		var vw := _wheels[i] as VehicleWheel3D
		if vw.is_in_contact():
			chao = true
		if tem_furo(i):
			vw.brake = maxf(vw.brake, ARO_ARRASTO * clampf(sp / 5.0, 0.3, 1.0))
			vw.engine_force *= FURO_MOTOR
	if not chao or sp < 1.0 or dead:
		return
	var n := n_furos()
	var k := float(FURO_SACODE[mini(n, 4)]) * (clampf(sp / 10.0, 0.2, 1.5) if n <= 1 else clampf(sp / FURO_KV, 0.4, 1.5))
	apply_torque(global_basis.y * _wob * k * 1100.0)
	# solavanco: o aro amassado pula um pouco a cada volta
	if randf() < dt * sp * 0.25:
		apply_central_impulse(global_basis.y * randf_range(150.0, 420.0) * minf(k, 2.0))

## volante com pneu furado: o aro puxa para o lado dele e o volante treme sozinho, mais forte quanto mais rápido e
## quanto mais pneus furados (devolve quanto somar no ângulo das rodas da frente)
func _furo_volante(dt: float, v: float) -> float:
	var sp := absf(v)
	if sp < 1.0 or dead:
		return 0.0
	_wob_t -= dt
	if _wob_t <= 0.0:
		var wi := 0 if n_furos() <= 1 else 1
		_wob_t = randf_range(float(FURO_WOB[wi][0]), float(FURO_WOB[wi][1]))
		_wob_alvo = randf_range(-1.0, 1.0)
	_wob = move_toward(_wob, _wob_alvo, dt * float(FURO_WOB_V[0 if n_furos() <= 1 else 1]))
	return (_puxa * FURO_PUXA + _wob * float(FURO_TREME[mini(n_furos(), 4)])) * clampf(sp / 12.0, 0.25, 1.0)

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
		# pneu bem perto da explosão fura (acontece igual em todos os aparelhos: não precisa avisar)
		for i in _wheels.size():
			if (_wheels[i] as Node3D).global_position.distance_to(p) < R * 0.45:
				pop_tire(i, false)
		damage(180.0 * (1.0 - d / (R * 1.3)))
		apply_central_impulse((global_position - p).normalized() * 3000.0 * (1.0 - d / (R * 1.3)) + Vector3(0, 2000, 0))

## pouca vida: fumaça; quase nada: pega fogo e explode sozinho em alguns segundos
func _damage_tick(dt: float) -> void:
	if dead:
		return
	var k := hp / HP
	if k < 0.4 and _smoke == null:
		_smoke = Fx.smoke(self, Vector3(0, 0.9, -1.3))
	if k < 0.15:
		if _fire == null:
			_fire = Fx.fire(self, Vector3(0, 0.8, -1.2), 0.8)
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
	Fx.explode(self, global_position + Vector3(0, 0.8, 0), 1.0, vehicles)
	Fx.burn_look(_body_vis)
	for w in _wheels:
		Fx.burn_look(w)
	if _fire == null:
		_fire = Fx.fire(self, Vector3(0, 0.8, -0.4), 1.3)
	if _smoke == null:
		_smoke = Fx.smoke(self, Vector3(0, 1.2, -0.4))
	apply_central_impulse(Vector3(randf_range(-600, 600), 5200.0, randf_range(-600, 600)))
	apply_torque_impulse(Vector3(randf_range(-900, 900), 0, randf_range(-1400, 1400)))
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
