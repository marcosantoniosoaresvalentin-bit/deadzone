## BUGGY: carro de verdade com física (VehicleBody3D): 4 rodas com suspensão que giram conforme anda e as
## da frente esterçam, tração nas 4, motor com marchas (o som sobe e cai a cada troca), acelerador,
## freio e ré. Volante gira junto com a direção. Leva dano de tiro, granada e batida; muito dano: fumaça,
## depois fogo e explosão (fica a carcaça queimada).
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
const SEAT := Vector3(0.43, 0.30, -0.62)       # onde fica a origem do personagem sentado (no carro)
const EXIT := Vector3(1.7, 0.0, -0.4)
const CAM_LEN := 6.2
const CAM_H := 1.9
const ANIM_STEER := 0.35

var driver = null            # jogador dirigindo
var hp := HP
var dead := false
var gas := 0.0               # 0..1
var brk := 0.0
var rev := 0.0
var steer_in := 0.0          # -1 esquerda .. 1 direita
var engine_on := false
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
	for b in [[Vector3(1.8, 0.62, 3.55), Vector3(0, 0.78, -0.08)], [Vector3(1.45, 0.6, 1.9), Vector3(0, 1.38, -0.45)]]:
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
	motor = _snd("res://assets/sfx/veiculos/motor.ogg", 9.0, 220.0, true)
	starter = _snd("res://assets/sfx/veiculos/partida.ogg", 8.0, 120.0, false)
	bump = _snd("res://assets/sfx/land_0.wav", 6.0, 60.0, false)
	set_meta("on_shot", func(_p, _d):
		set_meta("shot_by_player", true)
		damage(10.0))
	add_to_group("explosivo")
	add_to_group("veiculo")
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).visibility_range_end = 700.0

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
	return global_transform * Transform3D(Basis(), SEAT)

func exit_point() -> Vector3:
	return global_transform * EXIT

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

func speed() -> float:
	return linear_velocity.length()

## velocidade para a frente (negativa = de ré)
func fwd_speed() -> float:
	return linear_velocity.dot(global_transform.basis.z)

func get_in(p) -> void:
	driver = p
	sleeping = false
	if not dead:
		engine_on = true
		_start_t = 0.9
		starter.play()

func get_out() -> void:
	driver = null
	gas = 0.0
	rev = 0.0
	steer_in = 0.0
	brk = 0.0
	engine_on = false

# ---------------- física ----------------
func _physics_process(dt: float) -> void:
	var v := fwd_speed()
	var drive := 0.0
	var br := 0.0
	if dead or driver == null:
		br = 6.0 if absf(v) < 2.0 else 1.5     # sem motorista: o carro vai parando
	else:
		var run := engine_on and _start_t <= 0.0
		if brk > 0.0:
			br = BRAKE * brk
		if run and gas > 0.0:
			if v < -1.0:
				br = maxf(br, BRAKE)          # estava de ré: freia antes de ir para a frente
			else:
				drive = ENGINE * gas * clampf(1.0 - v / MAX_V, 0.0, 1.0) * (0.25 if _shift > 0.0 else 1.0)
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
	_steer = move_toward(_steer, steer_in, dt * 3.0)
	steering = move_toward(steering, tgt, dt * 1.8)
	if _steer_node:
		_steer_node.rotation.z = -steering / 0.55 * 2.4
	_start_t = maxf(0.0, _start_t - dt)
	_engine_sound(dt, v)
	_crash(dt)
	_damage_tick(dt)
	_run_over(v)
	_unflip(dt)
	# caiu no mar / fora do mapa
	if global_position.y < -2.5 and not dead:
		damage(9999.0)

## motor com marchas: a rotação sobe dentro da marcha e cai na troca
func _engine_sound(dt: float, v: float) -> void:
	if not engine_on or dead:
		if motor.playing:
			motor.volume_db = move_toward(motor.volume_db, -50.0, dt * 40.0)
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
	var tgt := 0.18 + 0.7 * in_gear + 0.12 * load_k
	if s < 0.5:
		tgt = 0.12 + 0.35 * load_k             # parado acelerando: ronca no lugar
	if _shift > 0.0:
		tgt *= 0.7
	_rpm = lerpf(_rpm, tgt, minf(1.0, dt * (6.0 if tgt > _rpm else 4.0)))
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

## atropelar: inimigo na frente do carro andando rápido
func _run_over(v: float) -> void:
	if absf(v) < 6.0 or vehicles == null or vehicles.bots == null:
		return
	var fp := global_transform * Vector3(0, 0.6, signf(v) * 1.6)
	for b in vehicles.bots.list:
		if b.get("dead", false) or b.get("air", false):
			continue
		var n: Node3D = b.n
		if n.global_position.distance_to(fp) < 1.9 and Time.get_ticks_msec() - int(b.get("_ro", 0)) > 500:
			b["_ro"] = Time.get_ticks_msec()
			vehicles.bots.cause = "veiculo"
			vehicles.bots.damage(b, absf(v) * 7.0, false)
			vehicles.bots.cause = ""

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

func damage(d: float) -> void:
	if dead or d <= 0.0:
		return
	hp -= d
	if hp <= 0.0:
		_explode()

func on_blast(p: Vector3, R: float) -> void:
	var d := p.distance_to(global_position + Vector3(0, 0.6, 0))
	if d < R * 1.3:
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
	dead = true
	hp = 0.0
	engine_on = false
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
