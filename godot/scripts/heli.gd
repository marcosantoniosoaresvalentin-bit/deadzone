## HELICÓPTERO (o único do mapa, no heliponto do topo da Torre Zênite).
## Ligou: o rotor começa a girar devagar e vai ganhando rotação (o som acompanha, do "tuc... tuc" lento ao
## ronco cheio); só sai do chão com o rotor na rotação toda. Subir/descer nos botões; o analógico inclina o
## nariz (frente/trás) e gira para os lados; parado no ar ele fica pairando. Sem piloto, o rotor perde
## rotação e ele cai. Bater forte, tiro e granada tiram vida; sem vida, explode no ar e cai em chamas.
extends CharacterBody3D

const Parts = preload("res://scripts/veh_parts.gd")
const Fx = preload("res://scripts/veh_fx.gd")
const KIND := "heli"
const HP := 300.0
const SPOOL_UP := 7.0        # s do rotor parado até a rotação toda
const SPOOL_DOWN := 14.0
const SPOOL_OFF := 6.0        # s para o rotor parar quando o piloto sai (desligou: o som some junto)
const LIFT_AT := 0.93        # rotação mínima para sair do chão
const V_UP := 7.5
const V_DOWN := 6.0
const ACC := 10.0            # aceleração para a frente com o analógico todo
const MAX_V := 52.0          # 187 km/h
const YAW_V := 1.15
const CEIL := 420.0
const SEAT := Vector3(-0.45, 0.68, 3.75)    # piloto: banco da direita da cabine
const EXIT := Vector3(-2.5, 0.0, 3.4)      # desce pela porta do piloto
const SEATS := [SEAT, Vector3(0.45, 0.68, 3.75)]    # piloto e copiloto (passageiro)
const CAM_LEN := 15.0
const CAM_H := 3.4
## combustível: tanque de 90 litros (um galão de 20 L enche menos de um quarto); voando rápido e subindo
## o tanque cheio dura uns 4 minutos e meio, pairando bem mais. Secou no ar: o motor morre e o rotor gira
## com o vento (autorrotação): desce a uns 8 m/s, ainda dá para ir para a frente e escolher onde pousar
const TANK := 90.0
const BURN := 0.38           # % do tanque por segundo no máximo
const AUTOROT_V := 8.0
var _flare_t := 0.0
var _flare_h := 99.0

var driver = null
var out_ms := 0              # quando o piloto daqui saiu (quem largou o helicóptero leva o abate)
var rdrv := ""               # partida online: parceiro pilotando (o helicóptero segue o que ele manda)
var _nt := {}
var hp := HP
var dead := false
var rpm := 0.0               # 0..1
var up_in := 0.0             # 1 subir, -1 descer
var stick := Vector2.ZERO    # x = girar, y = frente/trás
var engine_on := false
var fuel := 100.0            # % do tanque (a partida sorteia quanto tem: vehicles.gd)
var _yaw := 0.0
var _tilt := Vector2.ZERO    # inclinação do corpo (x = nariz, y = lado)
var _hv := Vector3.ZERO      # velocidade no plano
var _vy := 0.0
var _rot_a := 0.0
var _tail_a := 0.0
var _v_prev := Vector3.ZERO
var _smoke: CPUParticles3D
var _fire: Node3D
var _air_t := 0.0
var _pre_v := Vector3.ZERO     # velocidade antes de bater (o que esmaga quem está embaixo)
var vis: Node3D              # corpo que inclina (a colisão não inclina)
var rotor: Node3D
var tail: Node3D
var rotor_r := 7.0
var snd: AudioStreamPlayer3D
var vehicles

func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	floor_max_angle = deg_to_rad(30.0)
	var M := Parts.heli()
	vis = Node3D.new()
	add_child(vis)
	vis.add_child(M.body)
	rotor = M.rotor
	tail = M.tail
	rotor_r = float(M.get("rotor_r", 7.0))
	# fuselagem (caixa) e disco do rotor (as pás não entram na parede)
	for b in [[Vector3(2.3, 3.2, 7.6), Vector3(0, 1.6, 2.7)], [Vector3(1.1, 2.4, 5.8), Vector3(0, 2.1, -3.9)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[0]
		cs.shape = bs
		cs.position = b[1]
		add_child(cs)
	var rc := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = rotor_r * 0.92
	cy.height = 0.35
	rc.shape = cy
	rc.position = Vector3(rotor.position.x, rotor.position.y + 0.1, rotor.position.z)
	add_child(rc)
	snd = AudioStreamPlayer3D.new()
	var st: AudioStream = load("res://assets/sfx/veiculos/heli.ogg")
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	snd.stream = st
	snd.unit_size = 22.0
	snd.max_distance = 900.0
	snd.position = Vector3(0, 2.5, 1.0)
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
	preload("res://scripts/distancias.gd").veiculo_faixa(self, "heli")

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
	return Vector3(EXIT.x * signf((SEATS[clampi(i, 0, SEATS.size() - 1)] as Vector3).x), EXIT.y, EXIT.z)

# ---------------- partida online ----------------
func net_state() -> Dictionary:
	var p := global_position
	return {"vx": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(_yaw, 0.001), snappedf(_tilt.x, 0.001), snappedf(_tilt.y, 0.001), snappedf(rpm, 0.001)],
		"vlv": [snappedf(_hv.x, 0.01), snappedf(_vy, 0.01), snappedf(_hv.z, 0.01)], "ve": engine_on, "vhp": int(ceilf(hp)), "vf": snappedf(fuel, 0.1)}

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
	_nt = {"p": Vector3(x[0], x[1], x[2]), "yaw": float(x[3]), "tilt": Vector2(x[4], x[5]), "rpm": float(x[6]), "t": Time.get_ticks_msec()}
	_hv = Vector3(l[0], 0, l[2])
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
	engine_on = false

func exit_point() -> Vector3:
	return global_transform * EXIT

## armas neste banco (player.gd veh_cfg). Ângulos em volta da frente do banco (rad, + = para a esquerda): "ya".."yb" por
## onde dá para mirar ("two": a mesma faixa dos dois lados), "pa".."pb" para baixo e para cima, "tw" quanto o tronco
## gira, "tb" para onde o tronco fica virado na pose, "o" de onde sai a bala (no banco, mirando para a direita: do outro
## lado o x troca de sinal), "need" o que precisa antes ("out" corpo para fora da janela, "door" porta aberta),
## "nade" granadas. {} = este banco não usa armas
## helicóptero: piloto e copiloto não usam armas
func arm_cfg(_i: int) -> Dictionary:
	return {}

func anim() -> String:
	return "Pilot"

func cam_len() -> float:
	return CAM_LEN

func cam_h() -> float:
	return CAM_H

func uses_stick() -> bool:
	return true

func speed() -> float:
	return Vector3(_hv.x, _vy, _hv.z).length()

func height() -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position - Vector3(0, 600, 0))
	q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return global_position.y - ((h.position as Vector3).y if not h.is_empty() else -10.0)

## pousado (ou quase): sai andando; bem alto: salta de paraquedas; no meio do caminho: não dá
func can_exit() -> bool:
	if dead:
		return true
	var h := height()
	return (h < 2.2 and speed() < 4.0) or h > 18.0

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
	up_in = 0.0
	stick = Vector2.ZERO
	engine_on = false

# ---------------- voo ----------------
func _physics_process_dz(dt: float) -> void:
	if rdrv != "" and not _nt.is_empty():
		var age := minf(clampf(_niv * 1.3, 0.35, 1.0), (Time.get_ticks_msec() - int(_nt.t)) / 1000.0)
		var tp: Vector3 = (_nt.p as Vector3) + (_hv + Vector3(0, _vy, 0)) * age
		var k := minf(1.0, dt * 10.0)
		global_position = tp if global_position.distance_to(tp) > maxf(15.0, (_hv + Vector3(0, _vy, 0)).length() * 0.5) else global_position.lerp(tp, k)
		_yaw = lerp_angle(_yaw, float(_nt.yaw), k)
		rotation = Vector3(0, _yaw, 0)
		rpm = move_toward(rpm, float(_nt.rpm), dt)
		_tilt = _tilt.lerp(_nt.tilt as Vector2, k)
		vis.rotation = Vector3(_tilt.x, 0, _tilt.y)
		_rot_a = fmod(_rot_a + _blade_step(rpm * 30.0 * dt), TAU)
		_tail_a = fmod(_tail_a + _blade_step(rpm * 120.0 * dt), TAU)
		if rotor:
			rotor.rotation.y = _rot_a
		if tail:
			tail.rotation.x = _tail_a
		_sound(dt)
		return
	# rotor: liga devagar, desliga mais devagar ainda
	if engine_on and not dead:
		rpm = minf(1.0, rpm + dt / SPOOL_UP * (0.6 + 0.8 * rpm))
		if driver != null and rpm > 0.05:
			burn(dt, 0.3 + 0.4 * clampf(_hv.length() / MAX_V, 0.0, 1.0) + 0.3 * maxf(up_in, 0.0))
	else:
		rpm = maxf(0.0, rpm - dt / (SPOOL_DOWN if driver != null else SPOOL_OFF))
	var lift := rpm >= LIFT_AT and not dead
	var grounded := is_on_floor()
	# sem combustível no ar com o piloto: o vento gira o rotor (autorrotação) e segura a queda
	var autorot := not lift and not dead and driver != null and fuel <= 0.0 and not grounded and rpm > 0.0
	if autorot:
		rpm = maxf(rpm, 0.55)
	# vertical
	var tgt_vy := 0.0
	if lift:
		tgt_vy = V_UP * up_in if up_in > 0.0 else V_DOWN * up_in
		if global_position.y > CEIL and tgt_vy > 0.0:
			tgt_vy = 0.0
		if grounded and up_in <= 0.0:
			tgt_vy = -1.0
		_vy = move_toward(_vy, tgt_vy, dt * 7.0)
	elif autorot:
		_vy = maxf(_vy - 9.8 * dt * 0.6, -AUTOROT_V)
		# perto do chão o piloto puxa o nariz (o rotor que ainda gira freia a descida): pousa sem quebrar
		_flare_t -= dt
		if _flare_t <= 0.0:
			_flare_t = 0.1
			_flare_h = height()
		if _flare_h < 9.0:
			_vy = move_toward(_vy, -3.0, dt * 10.0)
	else:
		# sem rotação: o pouco de rotor que sobra só segura um pouco a queda
		_vy -= 9.8 * dt * (1.0 - 0.65 * rpm)
		if grounded:
			_vy = maxf(_vy, -0.5)
	# horizontal: inclina o nariz e vai; solto, freia sozinho (ar)
	_air_t = _air_t + dt if not grounded else 0.0
	var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
	var side := Vector3(cos(_yaw), 0, -sin(_yaw))
	if lift and not grounded:
		_hv += fwd * stick.y * ACC * dt
		_yaw -= stick.x * YAW_V * dt
		_hv -= _hv * (ACC / MAX_V) * dt * (1.0 if absf(stick.y) > 0.05 else 1.8)
	elif autorot:
		# descendo em autorrotação: ainda responde (menos) para a frente e para os lados
		_hv += fwd * stick.y * ACC * 0.45 * dt
		_yaw -= stick.x * YAW_V * 0.6 * dt
		_hv -= _hv * (ACC / MAX_V) * dt * 0.8
	elif grounded:
		_hv = _hv.move_toward(Vector3.ZERO, dt * 12.0)
		if lift:
			_yaw -= stick.x * YAW_V * 0.5 * dt        # no chão com o rotor cheio: gira no lugar
	else:
		_hv -= _hv * 0.25 * dt
	rotation = Vector3(0, _yaw, 0)
	velocity = _hv + Vector3(0, _vy, 0)
	var before := velocity
	_pre_v = before
	move_and_slide()
	# o que a batida tirou de velocidade
	var after := velocity
	if get_slide_collision_count() > 0:
		if _cacto(before):
			after = before                         # cacto: quebrou e não segura nem machuca (só o pouso duro conta)
		var loss := (before - after).length()
		if loss > 7.0 and _air_t > 0.0 or (before.y < -7.0 and is_on_floor()):
			var hit := maxf(loss, -before.y)
			damage((hit - 6.0) * 14.0)
			if driver:
				driver.hurt((hit - 8.0) * 2.5)
		_hv = Vector3(after.x, 0, after.z)
		if is_on_floor() and _vy < 0.0:
			_vy = 0.0
	# corpo inclina com o analógico e com a velocidade (o nariz abaixa indo para a frente)
	var fs := _hv.dot(fwd)
	var ss := _hv.dot(side)
	var tt := Vector2(0.0, 0.0)
	if not grounded:
		tt = Vector2(stick.y * 0.2 + fs / MAX_V * 0.1, stick.x * 0.22 - ss / MAX_V * 0.15)
	if dead and not grounded:
		tt = Vector2(0.35, 0.6)
	_tilt = _tilt.lerp(tt, minf(1.0, dt * 2.5))
	vis.rotation = Vector3(_tilt.x, 0, _tilt.y)
	# pás girando: devagar dá para ver cada pá; rápido viram um borrão
	_rot_a = fmod(_rot_a + _blade_step(rpm * 30.0 * dt), TAU)
	_tail_a = fmod(_tail_a + _blade_step(rpm * 120.0 * dt), TAU)
	if rotor:
		rotor.rotation.y = _rot_a
	if tail:
		tail.rotation.x = _tail_a
	_sound(dt)
	_damage_tick(dt)
	_crush()
	# caiu no mar: acabou (o motor afoga e explode)
	if global_position.y < 0.2 and not dead:
		damage(9999.0)

## hélice girando com o motor ligado pega quem passar por ela (até caindo ou de paraquedas); desligado (o
## piloto saiu), o rotor parando não machuca. O corpo andando, caindo ou batendo esmaga quem estiver no caminho
func _crush() -> void:
	if vehicles == null:
		return
	var spin := rpm > 0.3 and engine_on
	var moving := _pre_v.length() > 3.0
	if not spin and not moving:
		return
	var inv := global_transform.affine_inverse()
	var rc := rotor.position if rotor else Vector3(0, 3.6, 0)
	var rr := rotor_r
	vehicles.crush(self, func(c: Vector3) -> bool:
		var q := inv * c
		if spin and q.y > rc.y - 1.4 and q.y < rc.y + 1.0 and Vector2(q.x - rc.x, q.z - rc.z).length() < rr:
			return true
		if not moving:
			return false
		if absf(q.x) < 1.75 and q.y > -2.2 and q.y < 3.7 and q.z > -1.6 and q.z < 7.1:
			return true
		return absf(q.x) < 1.15 and q.y > -1.2 and q.y < 3.8 and q.z > -7.4 and q.z < -1.0, true,
		maxf(8.5, Vector2(rc.x, rc.z).length() + rr + absf(rc.y) + 1.4) + 1.0)   # alcance: cantos das caixas (8,4 m) ou a ponta do rotor

func hit_vel() -> Vector3:
	return _pre_v

## encostou no corpo dos cactos do Deserto (cactos.gd): o cacto quebra para o lado da batida e não machuca nem segura
## o helicóptero (cactos.gd já quebra o que ia bater um pouco antes; aqui o que escapou). true = bateu em cacto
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

func _sound(dt: float) -> void:
	if rpm < 0.02:
		if snd.playing:
			snd.stop()
		return
	if not snd.playing:
		snd.play()
	# rotação baixa: grave e lento; cheia: o ronco certo; subindo com força: um pouco mais agudo.
	# Motor desligado (o piloto saiu): a turbina apaga e só o rotor parando ainda soa, sumindo rápido
	snd.pitch_scale = 0.32 + 0.68 * rpm + 0.04 * maxf(up_in, 0.0) * rpm
	if engine_on:
		snd.volume_db = linear_to_db(clampf(pow(rpm, 0.8), 0.001, 1.0)) + 4.0
	else:
		snd.volume_db = linear_to_db(clampf(pow(rpm, 3.0), 0.001, 1.0)) + 1.0

func damage(d: float) -> void:
	if dead or d <= 0.0:
		return
	hp -= d
	if hp <= 0.0:
		_explode()

func on_blast(p: Vector3, R: float) -> void:
	var d := p.distance_to(global_position + Vector3(0, 1.2, 0))
	if d < R * 1.4:
		damage(200.0 * (1.0 - d / (R * 1.4)))

func _damage_tick(dt: float) -> void:
	if dead:
		return
	var k := hp / HP
	if k < 0.4 and _smoke == null:
		_smoke = Fx.smoke(vis, Vector3(0, 2.6, -0.5))
	if k < 0.15:
		if _fire == null:
			_fire = Fx.fire(vis, Vector3(0, 2.4, -0.3), 1.0)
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
	Fx.explode(self, global_position + Vector3(0, 1.6, 0), 1.6, vehicles)
	Fx.burn_look(vis)
	if _fire == null:
		_fire = Fx.fire(vis, Vector3(0, 1.6, 0.5), 1.8)
	if _smoke == null:
		_smoke = Fx.smoke(vis, Vector3(0, 2.4, 0))
	get_tree().create_timer(30.0).timeout.connect(func():
		if is_instance_valid(_fire):
			_fire.queue_free())

## quanto as pás andam neste quadro. Com o FPS baixo, a volta inteira por quadro passava perto de 90° (uma pá
## caía quase no lugar da outra) e o olho via as pás quase paradas ou girando para trás enquanto o miolo
## girava rápido (parecia solto das pás). Limitado a ~31° por quadro: sempre gira para a frente e rápido.
static func _blade_step(a: float) -> float:
	return minf(a, 0.55)

func _physics_process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_physics_process_dz(dt)
	preload("res://scripts/perf.gd").add("veiculos(f)", t0)
