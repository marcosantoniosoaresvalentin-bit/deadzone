## ULTRALEVE (planador a motor, dois lugares em fila: piloto na frente, passageiro atrás).
## Comandos do piloto (os mesmos pedais do buggy): o ACELERADOR (segurar) acelera a hélice de trás; o pedal de
## FREIO/RÉ no chão freia e, parado, dá ré; no ar segura o ultraleve (perde velocidade e vai descendo).
## O analógico pilota: para cima levanta o nariz, para baixo abaixa, para os lados vira (no chão esterça a roda
## da frente; no ar inclina a asa). Decolar: acelerar até ganhar velocidade e puxar o analógico para cima; ele
## vai saindo do chão aos poucos. Pousar: frear devagar e abaixar o nariz, e perto do chão segurar o freio.
## Sem motor (soltou o acelerador) ele plana, descendo devagar; devagar demais no ar perde a sustentação.
## Sem piloto o motor para e ele plana até o chão. Bater forte, tiro e granada tiram vida; sem vida explode.
## O passageiro pode atirar (player.gd / gun.gd); o piloto não.
extends CharacterBody3D

const Parts = preload("res://scripts/veh_parts.gd")
const Fx = preload("res://scripts/veh_fx.gd")
const KIND := "glider"
const HP := 220.0
const MAX_V := 36.0          # 130 km/h com o motor todo
const LIFT_V := 15.0         # velocidade para sair do chão
const STALL := 10.0          # abaixo disso no ar: perde a sustentação
const ACC := 6.0
const CLIMB := 5.5
const DIVE := 9.0
const SINK := 1.8            # planando sem motor: desce devagar
const REV_V := 4.0           # ré no chão
const ROT := 1.1             # decolando: quão rápido a subida cresce (m/s por segundo)
const CLIMB_R := 1.6         # no ar: quão rápido a subida/descida muda (nariz responde devagar)
const YAW_AIR := 0.7
const YAW_GND := 1.2
const CEIL := 380.0
const SEATS := [Vector3(0, 0.5, 0.3), Vector3(0, 0.66, -0.5)]    # piloto (frente) e passageiro (atrás)
const EXIT := Vector3(-1.6, 0.0, 0.0)
const CAM_LEN := 11.0
const CAM_H := 3.0
## combustível: tanque de 60 litros (um galão de 20 L enche um terço); motor todo na velocidade máxima esvazia
## o tanque cheio em uns 5 minutos e meio. Secou no ar: a hélice para e ele plana (o nariz continua obedecendo)
const TANK := 60.0
const BURN := 0.3            # % do tanque por segundo no máximo
## onde as três rodas tocam o chão (frente e as duas de trás), para deitar o ultraleve no morro
const WHEELS := [Vector3(0.0, 0.0, 2.05), Vector3(1.43, 0.0, -1.23), Vector3(-1.43, 0.0, -1.23)]

var driver = null
var out_ms := 0
var rdrv := ""
var _nt := {}
var hp := HP
var dead := false
var engine_on := false
var fuel := 100.0            # % do tanque (a partida sorteia quanto tem: vehicles.gd)
var rpm := 0.0               # 0..1 (hélice)
var thr := 0.0               # acelerador (0..1)
var gas := 0.0               # pedal do acelerador
var rev := 0.0               # pedal de freio/ré
var brk := 0.0               # (o freio de mão do buggy; aqui faz o mesmo que o pedal de freio)
var stick := Vector2.ZERO    # x = virar, y = nariz para cima (+) / para baixo (-)
var _yaw := 0.0
var _v := 0.0                # velocidade para a frente
var _vy := 0.0
var _tilt := Vector2.ZERO    # x = nariz, y = asa
var _prop_a := 0.0
var _air_t := 0.0
var _pre_v := Vector3.ZERO
var _smoke: CPUParticles3D
var _fire: Node3D
var vis: Node3D
var prop: Node3D
var prop_c := Vector3.ZERO
var prop_r := 0.8
var snd: AudioStreamPlayer3D
var vehicles

func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	floor_max_angle = deg_to_rad(35.0)
	floor_snap_length = 0.4
	var M := Parts.glider()
	vis = Node3D.new()
	add_child(vis)
	vis.add_child(M.body)
	prop = M.prop
	prop_c = M.prop_c
	prop_r = M.prop_r
	# armação com os bancos e o motor (levantada do chão, para não bater no morro) e a asa em cima (fina);
	# quem encosta no chão é uma bola embaixo do meio, e o corpo deita sobre as três rodas (_ground_tilt)
	for b in [[Vector3(1.5, 1.1, 3.7), Vector3(0, 1.2, -0.1)], [Vector3(6.0, 0.35, 2.0), Vector3(0, 2.85, -0.3)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[0]
		cs.shape = bs
		cs.position = b[1]
		add_child(cs)
	var fc := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.4
	fc.shape = sp
	fc.position = Vector3(0, 0.4, 0)
	add_child(fc)
	snd = AudioStreamPlayer3D.new()
	var st: AudioStream = load("res://assets/sfx/veiculos/motor.ogg")
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	snd.stream = st
	snd.unit_size = 14.0
	snd.max_distance = 600.0
	snd.position = prop_c
	add_child(snd)
	set_meta("on_shot", func(_p, _d):
		set_meta("shot_by_player", true)
		damage(7.0))
	add_to_group("explosivo")
	add_to_group("veiculo")
	# alcance de desenho (distancias.gd VEICULO): relido quando a qualidade muda
	add_to_group("dz_dist")
	aplicar_dist()
	_yaw = rotation.y


## alcance de desenho: peças miúdas só de perto, o resto até o fim da faixa do tipo (distancias.gd VEICULO)
func aplicar_dist() -> void:
	preload("res://scripts/distancias.gd").veiculo_faixa(self, "planador")

func place(at: Vector3, yaw: float) -> void:
	global_position = at
	_yaw = yaw
	rotation = Vector3(0, yaw, 0)

# ---------------- quem pilota ----------------
func seat() -> Transform3D:
	return seat_at(0)

func seat_at(i: int) -> Transform3D:
	return vis.global_transform * Transform3D(Basis(), SEATS[clampi(i, 0, SEATS.size() - 1)])

func exit_of(i: int) -> Vector3:
	return Vector3(EXIT.x, EXIT.y, (SEATS[clampi(i, 0, SEATS.size() - 1)] as Vector3).z)

func exit_point() -> Vector3:
	return global_transform * EXIT

## armas neste banco (player.gd veh_cfg). Ângulos em volta da frente do banco (rad, + = para a esquerda): "ya".."yb" por
## onde dá para mirar ("two": a mesma faixa dos dois lados), "pa".."pb" para baixo e para cima, "tw" quanto o tronco
## gira, "tb" para onde o tronco fica virado na pose, "o" de onde sai a bala (no banco, mirando para a direita: do outro
## lado o x troca de sinal), "need" o que precisa antes ("out" corpo para fora da janela, "door" porta aberta),
## "nade" granadas. {} = este banco não usa armas
## planador: só o passageiro, para os lados (para a frente tem o piloto; para trás, o motor e a hélice; em cima, a asa)
func arm_cfg(i: int) -> Dictionary:
	if i != 1:
		return {}
	return {"two": true, "ya": 0.55, "yb": 2.5, "pa": -0.5, "pb": 0.3, "tw": 1.9, "o": Vector3(-0.78, 0.9, -0.05)}

func anim() -> String:
	return "Pilot"

func pas_anim() -> String:
	return "Ride"

func cam_len() -> float:
	return CAM_LEN

func cam_h() -> float:
	return CAM_H

func uses_stick() -> bool:
	return true

func speed() -> float:
	return Vector3(velocity.x, _vy, velocity.z).length() if not is_on_floor() else absf(_v)

func height() -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position - Vector3(0, 600, 0))
	q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return global_position.y - ((h.position as Vector3).y if not h.is_empty() else -10.0)

## parado no chão: desce andando; bem alto: salta de paraquedas; no meio do caminho ou correndo: não dá
func can_exit() -> bool:
	if dead:
		return true
	var h := height()
	return (h < 1.5 and absf(_v) < 4.0) or h > 18.0

func get_in(p) -> void:
	driver = p
	restart()

## liga o motor (entrou para pilotar ou abasteceu com o tanque seco): sem combustível não pega
func restart() -> void:
	if not dead and fuel > 0.0:
		engine_on = true

## gasta combustível com o motor ligado (carga 0..1); acabou, o motor morre
func burn(dt: float, load: float) -> void:
	fuel = maxf(0.0, fuel - dt * BURN * (0.1 + 0.9 * clampf(load, 0.0, 1.0)))
	if fuel <= 0.0:
		engine_on = false

func get_out() -> void:
	if driver != null:
		out_ms = Time.get_ticks_msec()
	driver = null
	gas = 0.0
	rev = 0.0
	brk = 0.0
	stick = Vector2.ZERO
	engine_on = false

# ---------------- partida online ----------------
func net_state() -> Dictionary:
	var p := global_position
	return {"vx": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(_yaw, 0.001), snappedf(_tilt.x, 0.001), snappedf(_tilt.y, 0.001), snappedf(rpm, 0.001)],
		"vlv": [snappedf(velocity.x, 0.01), snappedf(_vy, 0.01), snappedf(velocity.z, 0.01)], "ve": engine_on, "vhp": int(ceilf(hp)), "vf": snappedf(fuel, 0.1)}

## de quanto em quanto tempo chegam os estados de quem dirige (sobe rápido, desce devagar): com o limite de envio
## chegam 3-6 por segundo; com 0,35 s fixos o veículo parava e pulava a cada estado
var _niv := 0.1
func net_in(pid: String, m: Dictionary) -> void:
	if dead:
		return
	rdrv = pid
	var x: Array = m.vx
	var l: Array = m.get("vlv", [0.0, 0.0, 0.0])
	if not _nt.is_empty():
		var iv := clampf(float(Time.get_ticks_msec() - int(_nt.t)) / 1000.0, 0.0, 2.0)
		_niv = lerpf(_niv, iv, 0.5 if iv > _niv else 0.15)
	_nt = {"p": Vector3(x[0], x[1], x[2]), "yaw": float(x[3]), "tilt": Vector2(x[4], x[5]), "rpm": float(x[6]), "t": Time.get_ticks_msec(),
		"v": Vector3(l[0], l[1], l[2])}
	_vy = float(l[1])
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
	if not _nt.is_empty():
		global_position = _nt.p
		_yaw = float(_nt.yaw)
		var v: Vector3 = _nt.v
		_v = Vector3(v.x, 0, v.z).length()
	engine_on = false

# ---------------- voo ----------------
func _physics_process_dz(dt: float) -> void:
	if rdrv != "" and not _nt.is_empty():
		var age := minf(clampf(_niv * 1.3, 0.35, 1.0), (Time.get_ticks_msec() - int(_nt.t)) / 1000.0)
		var tp: Vector3 = (_nt.p as Vector3) + (_nt.v as Vector3) * age
		var k := minf(1.0, dt * 10.0)
		global_position = tp if global_position.distance_to(tp) > maxf(15.0, (_nt.v as Vector3).length() * 0.5) else global_position.lerp(tp, k)
		_yaw = lerp_angle(_yaw, float(_nt.yaw), k)
		rotation = Vector3(0, _yaw, 0)
		rpm = move_toward(rpm, float(_nt.rpm), dt * 2.0)
		_tilt = _tilt.lerp(_nt.tilt as Vector2, k)
		vis.rotation = Vector3(_tilt.x, 0, _tilt.y)
		_spin(dt)
		_sound()
		return
	var grounded := is_on_floor()
	if engine_on and not dead and driver != null:
		burn(dt, 0.6 * thr + 0.4 * clampf(_v / MAX_V, 0.0, 1.0))
	var alive := engine_on and not dead
	# motor: o acelerador sobe e desce devagar; a hélice acompanha
	var g := gas if alive else 0.0
	var br := maxf(rev, brk) if driver != null else 0.0
	# o nariz obedece com o motor ligado e também planando sem combustível (com o piloto)
	var pitch := clampf(stick.y, -1.0, 1.0) if (alive or (driver != null and not dead)) else 0.0
	thr = move_toward(thr, g, dt * 1.4)
	rpm = move_toward(rpm, (0.3 + 0.7 * thr) if alive else 0.0, dt * (0.8 if engine_on else 0.6))
	var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
	# velocidade: o motor empurra, o ar segura (equilibra na velocidade máxima com o motor todo)
	var drag := ACC * pow(maxf(_v, 0.0) / MAX_V, 2.0)
	_v += (thr * rpm * ACC - drag) * dt
	if grounded:
		if br > 0.0 and _v > 0.5:
			_v = move_toward(_v, 0.0, dt * 7.0 * br)            # freia
		elif br > 0.0 and g <= 0.0:
			_v = move_toward(_v, -REV_V, dt * 2.5)              # parado: dá ré
		elif _v < 0.0:
			_v = move_toward(_v, 0.0, dt * (3.0 + 6.0 * thr))   # soltou a ré / acelerou
		else:
			_v = move_toward(_v, 0.0, dt * 0.8)
	else:
		_v -= br * 3.0 * dt                        # freio no ar: perde velocidade
		_v -= _vy * 0.3 * dt                       # subindo perde velocidade, mergulhando ganha
	_v = clampf(_v, -REV_V if grounded else 0.0, MAX_V * 1.3)
	var lift := clampf((_v - STALL) / (LIFT_V - STALL), 0.0, 1.0)
	var glue := false
	_air_t = _air_t + dt if not grounded else 0.0
	if grounded:
		# no chão: esterça a roda da frente (precisa estar andando; de ré vira ao contrário)
		_yaw -= stick.x * YAW_GND * clampf(_v / 5.0, -1.0, 1.0) * dt
		# decolando: com velocidade e o analógico puxado para cima a asa vai levantando o ultraleve aos poucos
		var rise := maxf(pitch, 0.0) * lift * CLIMB * 0.6 * (0.4 + 0.6 * thr)
		if rise > 0.0 and not dead:
			_vy = move_toward(maxf(_vy, 0.0), rise, dt * ROT)
			if _vy < 0.3:
				glue = true                    # ainda colado no chão: só o nariz levanta
		else:
			_vy = -1.0
	else:
		_yaw -= stick.x * YAW_AIR * (0.4 + 0.6 * lift) * dt
		var tgt := 0.0
		if pitch > 0.0:
			tgt = pitch * CLIMB * (0.35 + 0.65 * thr)
		elif pitch < 0.0:
			tgt = pitch * (3.0 + 3.0 * thr)       # abaixando o nariz: desce devagar (mais rápido com motor)
		tgt -= SINK * (1.0 - thr)
		tgt -= br * 1.5                            # freando: vai baixando
		if global_position.y > CEIL and tgt > 0.0:
			tgt = 0.0
		tgt = lerpf(-9.0, tgt, lift)                # devagar demais: perde a sustentação e afunda
		var rate := CLIMB_R if tgt > _vy else (CLIMB_R * 1.5 if lift > 0.5 else 4.0)
		# perto do chão o ar embaixo da asa amortece: pousando freado ele encosta devagar
		if _vy < -2.0 and not dead:
			var h := height()
			if h < 9.0:
				var soft := -(1.2 + h * 0.4)
				if tgt < soft:
					tgt = soft
					rate = 6.0
		_vy = move_toward(_vy, tgt, dt * rate)
	rotation = Vector3(0, _yaw, 0)
	velocity = fwd * _v + Vector3(0, -1.0 if glue else _vy, 0)
	var before := velocity
	_pre_v = before
	move_and_slide()
	var after := velocity
	if get_slide_collision_count() > 0:
		if _cacto(before):
			after = before                         # cacto: quebrou e não segura nem machuca (só o pouso duro conta)
		var loss := (before - after).length()
		if (loss > 8.0 and (_air_t > 0.2 or loss > 12.0)) or (before.y < -7.5 and is_on_floor()):
			var hit := maxf(loss, -before.y)
			damage((hit - 6.0) * 13.0)
			if driver:
				driver.hurt((hit - 8.0) * 2.5)
		var vf := Vector3(after.x, 0, after.z).dot(fwd)
		_v = clampf(vf, 0.0, _v) if _v > 0.0 else clampf(vf, _v, 0.0)
		if is_on_floor() and _vy < 0.0 and not glue:
			_vy = 0.0
	# corpo: nariz sobe subindo e desce mergulhando; a asa inclina para o lado da curva
	var tt := Vector2.ZERO
	var gy := 0.0
	var on_gnd := is_on_floor()
	if on_gnd:
		var gt := _ground_tilt()               # deitado no chão: as três rodas encostadas, mesmo no morro
		tt = Vector2(gt.x, gt.y)
		gy = gt.z
		if _vy > 0.0:
			tt.x -= 0.14 * clampf(_vy / 0.8, 0.0, 1.0)  # rodando para decolar: nariz em cima
	if not on_gnd:
		tt.x = -atan2(_vy, maxf(_v, 6.0)) * 0.85
		tt.y = stick.x * 0.5 * lift
	if dead and not grounded:
		tt = Vector2(0.45, 0.7)
	_tilt = _tilt.lerp(tt, minf(1.0, dt * (9.0 if on_gnd else 2.5)))
	vis.rotation = Vector3(_tilt.x, 0, _tilt.y)
	vis.position.y = lerpf(vis.position.y, gy, minf(1.0, dt * 9.0))
	_spin(dt)
	_sound()
	_damage_tick(dt)
	_crush()
	if global_position.y < 0.2 and not dead:
		damage(9999.0)                             # caiu no mar

var _rq: PhysicsRayQueryParameters3D     # a mesma consulta para os 3 raios (só mudam as pontas; o resto é o padrão)
## inclinação do chão embaixo das três rodas: x = nariz (para baixo +), y = asa (lado +X para cima +),
## z = quanto o corpo sobe/desce para as rodas ficarem encostadas
func _ground_tilt() -> Vector3:
	var ss := get_world_3d().direct_space_state
	if _rq == null:
		_rq = PhysicsRayQueryParameters3D.new()
		_rq.exclude = [get_rid()]
	var h := []
	for w in WHEELS:
		var p: Vector3 = global_transform * (w as Vector3)
		_rq.from = p + Vector3(0, 1.2, 0)
		_rq.to = p - Vector3(0, 1.6, 0)
		var r := ss.intersect_ray(_rq)
		h.append(((r.position as Vector3).y if not r.is_empty() else p.y) - global_position.y)
	var back := (float(h[1]) + float(h[2])) * 0.5
	var lz: float = (WHEELS[0] as Vector3).z - (WHEELS[1] as Vector3).z
	var pitch := -atan2(float(h[0]) - back, lz)
	var roll := atan2(float(h[1]) - float(h[2]), (WHEELS[1] as Vector3).x * 2.0)
	# altura do plano das rodas embaixo do centro (o centro fica entre a roda da frente e as de trás)
	var k := -(WHEELS[1] as Vector3).z / lz
	var y0 := lerpf(back, float(h[0]), k)
	return Vector3(clampf(pitch, -0.6, 0.6), clampf(roll, -0.6, 0.6), clampf(y0, -0.6, 0.3))

func _spin(dt: float) -> void:
	_prop_a = fmod(_prop_a + minf(rpm * 50.0 * dt, 0.55), TAU)
	if prop:
		prop.rotation.z = _prop_a

## hélice girando com o motor ligado pega quem chegar perto dela (desligada, parando, não machuca); o corpo
## andando atropela
func _crush() -> void:
	if vehicles == null:
		return
	var spin := rpm > 0.25 and engine_on
	var moving := _pre_v.length() > 3.0
	if not spin and not moving:
		return
	var inv := global_transform.affine_inverse()
	var pc := prop_c
	var pr := prop_r
	vehicles.crush(self, func(c: Vector3) -> bool:
		var q := inv * c
		if spin and absf(q.z - pc.z) < 0.7 and Vector2(q.x - pc.x, q.y - pc.y).length() < pr + 0.2:
			return true
		if not moving:
			return false
		return absf(q.x) < 1.2 and q.y > -1.0 and q.y < 2.0 and q.z > -2.2 and q.z < 2.4, true,
		maxf(3.4, pc.length() + pr + 0.9) + 1.0)     # alcance: canto da caixa (3,35 m) ou a ponta da hélice

func hit_vel() -> Vector3:
	return _pre_v

## encostou no corpo dos cactos do Deserto (cactos.gd): o cacto quebra para o lado da batida e não machuca nem segura
## o veículo (cactos.gd já quebra o que ia bater um pouco antes; aqui o que escapou). true = bateu em cacto
func _cacto(v: Vector3) -> bool:
	var cq := false
	for k in get_slide_collision_count():
		var c := get_slide_collision(k)
		var o := c.get_collider()
		if o != null and o.has_meta("cacto"):
			var C := get_tree().get_first_node_in_group("cactos")
			if C:
				C.call("bateu", c.get_collider_shape_index(), c.get_position(), v, driver != null)
			cq = true
	return cq

func _sound() -> void:
	if rpm < 0.02:
		if snd.playing:
			snd.stop()
		return
	if not snd.playing:
		snd.play()
	snd.pitch_scale = 0.7 + 0.9 * rpm
	# desligado (o piloto saiu): a hélice parando soa cada vez menos, sumindo rápido
	snd.volume_db = linear_to_db(clampf(pow(rpm, 0.7 if engine_on else 1.6), 0.001, 1.0)) + 2.0

func damage(d: float) -> void:
	if dead or d <= 0.0:
		return
	hp -= d
	if hp <= 0.0:
		_explode()

func on_blast(p: Vector3, R: float) -> void:
	var d := p.distance_to(global_position + Vector3(0, 1.0, 0))
	if d < R * 1.4:
		damage(200.0 * (1.0 - d / (R * 1.4)))

func _damage_tick(dt: float) -> void:
	if dead:
		return
	var k := hp / HP
	if k < 0.4 and _smoke == null:
		_smoke = Fx.smoke(vis, prop_c + Vector3(0, 0, 0.6))
	if k < 0.15:
		if _fire == null:
			_fire = Fx.fire(vis, prop_c + Vector3(0, -0.4, 0.7), 0.8)
		hp -= dt * 7.0
		if hp <= 0.0:
			_explode()

func _explode() -> void:
	if dead:
		return
	dead = true
	hp = 0.0
	engine_on = false
	rdrv = ""
	if vehicles:
		vehicles.vehicle_died(self)
	Fx.explode(self, global_position + Vector3(0, 1.0, 0), 1.4, vehicles)
	Fx.burn_look(vis)
	if _fire == null:
		_fire = Fx.fire(vis, Vector3(0, 0.9, 0), 1.4)
	if _smoke == null:
		_smoke = Fx.smoke(vis, Vector3(0, 1.6, 0))
	get_tree().create_timer(30.0).timeout.connect(func():
		if is_instance_valid(_fire):
			_fire.queue_free())

func _physics_process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_physics_process_dz(dt)
	preload("res://scripts/perf.gd").add("veiculos(f)", t0)
