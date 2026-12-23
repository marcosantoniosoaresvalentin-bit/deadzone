## ÁGUIA DE RECONHECIMENTO: o pet que acompanha o jogador a partida inteira.
##  - o dono anda: ela voa perto (atrás e ao lado), bate as asas quando precisa subir ou acelerar e plana
##    no resto; inclina nas curvas;
##  - o dono para: ela escolhe um lugar livre do lado dele (no chão, ou em cima do telhado se ele estiver
##    debaixo de um), desce planando, freia batendo forte as asas com as pernas para a frente e pousa;
##    no chão dobra as asas, fica em pé e olha em volta; de vez em quando ajeita as penas;
##  - o dono volta a andar: ela pula, bate as asas forte e sobe de novo;
##  - reconhecimento (recon): decola (se estiver pousada), sobe uns 32 m e acompanha o dono lá de cima
##    por 10 s, depois desce e volta ao normal.
## O modelo é uma pose só; as asas, as pernas e a cabeça mexem pelo shader (assets/pet/aguia.gdshader).
extends Node3D

const S := 2.0                 # escala do modelo: envergadura ~2 m, como uma águia de verdade
const STAND := 0.45            # corpo inclinado quando pousada (rad)
const TUCK := -1.05            # pernas recolhidas no voo
const LEG_UP := -STAND - 0.4   # pousada: pernas retas para baixo (no modelo elas vêm um pouco para a frente)
const RECON_TIME := 10.0
const RECON_H := 32.0
enum St { HIDDEN, FLY, LAND, PERCH, TAKEOFF, RECON }

var src: Callable              # () -> {pos: Vector3 (pés do dono), mode: 0 some / 1 normal, yaw: float}
var st := St.HIDDEN
var recon_t := 0.0             # segundos de reconhecimento que faltam
var vel := Vector3.ZERO
var body: Node3D
var mesh: MeshInstance3D
var mat: ShaderMaterial
var yaw_ := 0.0
var pitch_ := 0.0
var roll_ := 0.0
var phase := 0.0
var amp := 0.0
var fold_ := 1.0
var leg_ := TUCK
var head_ := 0.0
var _head_to := 0.0
var _head_t := 0.0
var _ruffle_t := 9.0
var _ruffle := 0.0
var _beat := true
var _beat_t := 0.0
var _o_pos := Vector3.INF
var _o_vel := Vector3.ZERO
var _o_yaw := 0.0
var _still := 0.0
var _path := {}
var _land_at := Vector3.ZERO   # onde o dono estava quando ela pousou
var _ray_t := 0.0
var _top := 0.0                # chão/telhado embaixo do lugar onde ela quer voar
var _floor_here := -1e9        # chão embaixo dela
var _sfx: AudioStreamPlayer3D
var _wing: AudioStreamPlayer3D
var _last_sin := 0.0
var _orbit := 0.0
var _recon_cry := false
var _visible := true

func _ready() -> void:
	body = Node3D.new()
	add_child(body)
	var sc: Node = load("res://assets/pet/aguia.glb").instantiate()
	var src_mi: MeshInstance3D = _find_mesh(sc)
	mesh = MeshInstance3D.new()
	mesh.mesh = src_mi.mesh if src_mi else null
	sc.free()
	mat = ShaderMaterial.new()
	mat.shader = load("res://assets/pet/aguia.gdshader")
	mat.set_shader_parameter("tex_albedo", load("res://assets/pet/aguia_aguia_0.jpg"))
	mat.set_shader_parameter("tex_orm", load("res://assets/pet/aguia_aguia_1.jpg"))
	mat.set_shader_parameter("tex_normal", load("res://assets/pet/aguia_aguia_2.jpg"))
	mesh.material_override = mat
	mesh.rotation.y = PI * 0.5            # bico do modelo (+X) para a frente do nó (-Z)
	mesh.scale = Vector3.ONE * S
	mesh.extra_cull_margin = 1.0          # o shader mexe as asas para fora da caixa do modelo
	body.add_child(mesh)
	_sfx = _player3d(-2.0, 30.0)
	_wing = _player3d(-9.0, 8.0)
	_wing.stream = load("res://assets/sfx/pet/asa.ogg")
	visible = false

func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r := _find_mesh(c)
		if r:
			return r
	return null

func _player3d(db: float, unit: float) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.volume_db = db
	a.unit_size = unit
	a.max_distance = unit * 9.0
	a.bus = "Master"
	add_child(a)
	return a

func _play(snd: String, pitch := 1.0) -> void:
	_sfx.stream = load("res://assets/sfx/pet/%s.ogg" % snd)
	_sfx.pitch_scale = pitch * randf_range(0.96, 1.04)
	_sfx.play()

## botão de reconhecimento (ou o parceiro ligou o dele)
func start_recon() -> void:
	recon_t = RECON_TIME
	_recon_cry = false
	_orbit = randf() * TAU
	_play("grito")
	if st == St.PERCH:
		_takeoff()
	elif st != St.TAKEOFF and st != St.HIDDEN:
		st = St.RECON

func _process_dz(dt: float) -> void:
	if not src.is_valid():
		return
	var o: Dictionary = src.call()
	var op: Vector3 = o.get("pos", Vector3.ZERO)
	var mode := int(o.get("mode", 0))
	_o_yaw = float(o.get("yaw", _o_yaw))
	# velocidade do dono (suavizada)
	if _o_pos == Vector3.INF:
		_o_pos = op
	var ov := (op - _o_pos) / maxf(dt, 0.001)
	if ov.length() > 80.0:
		ov = Vector3.ZERO                 # teletransporte (renasceu, entrou no veículo...)
	_o_vel = _o_vel.lerp(ov, minf(1.0, dt * 4.0))
	_o_pos = op
	var hs := Vector2(_o_vel.x, _o_vel.z).length()
	_still = _still + dt if hs < 0.5 else 0.0
	if recon_t > 0.0:
		recon_t = maxf(0.0, recon_t - dt)
	# some no avião, na queda e no paraquedas; volta chegando do alto
	if mode == 0:
		if st != St.HIDDEN:
			st = St.HIDDEN
			visible = false
		return
	if st == St.HIDDEN or global_position.distance_to(op) > 170.0:
		_arrive(op)
	_ray_t -= dt
	if _ray_t <= 0.0:
		_ray_t = 0.2
		_probe(op)
	match st:
		St.FLY, St.RECON:
			_fly(dt, op)
		St.LAND, St.TAKEOFF:
			_follow_path(dt, op)
		St.PERCH:
			_perch(dt, op)
	_animate(dt)

## aparece vindo do alto, atrás do dono
func _arrive(op: Vector3) -> void:
	var back := Vector3(sin(_o_yaw), 0, cos(_o_yaw))
	global_position = op + back * 14.0 + Vector3(0, 22, 0)
	vel = -back * 10.0 + Vector3(0, -3, 0)
	yaw_ = _o_yaw
	fold_ = 0.0
	leg_ = TUCK
	pitch_ = 0.0
	st = St.RECON if recon_t > 0.0 else St.FLY
	visible = true

## chão ou telhado embaixo de um ponto (do alto para baixo; gente e veículos não contam)
func _down(x: float, z: float, from_y: float, to_y: float) -> float:
	var w := get_world_3d()
	var rq := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, to_y, z), 1)
	var ex: Array[RID] = []
	for i in 3:
		rq.exclude = ex
		var h := w.direct_space_state.intersect_ray(rq)
		if h.is_empty():
			return -1e9
		if h.collider is StaticBody3D:
			return (h.position as Vector3).y
		ex.append(h.rid)
	return -1e9

func _clear(a: Vector3, b: Vector3) -> bool:
	var rq := PhysicsRayQueryParameters3D.create(a, b, 1)
	var ex: Array[RID] = []
	for i in 3:
		rq.exclude = ex
		var h := get_world_3d().direct_space_state.intersect_ray(rq)
		if h.is_empty():
			return true
		if h.collider is StaticBody3D:
			return false
		ex.append(h.rid)
	return true

## altura do que tem embaixo (para voar por cima das casas e dos morros)
func _probe(op: Vector3) -> void:
	var t := _target(op)
	var a := _down(t.x, t.z, op.y + 60.0, op.y - 30.0)
	var p := global_position
	var ahead := p + Vector3(vel.x, 0, vel.z) * 0.8
	var b := _down(ahead.x, ahead.z, maxf(p.y, op.y) + 60.0, op.y - 40.0)
	_floor_here = _down(p.x, p.z, p.y + 2.0, p.y - 80.0)
	_top = maxf(maxf(a, b), op.y)

## para onde ela quer ir no voo
func _target(op: Vector3) -> Vector3:
	var hs := Vector2(_o_vel.x, _o_vel.z)
	var f := Vector3(-sin(_o_yaw), 0, -cos(_o_yaw))
	if hs.length() > 1.0:
		f = Vector3(hs.x, 0, hs.y).normalized()
	var r := f.cross(Vector3.UP)
	if st == St.RECON:
		return op + Vector3(cos(_orbit), 0, sin(_orbit)) * 10.0
	return op + r * 2.4 - f * 2.0 + _o_vel * 0.35

func _fly(dt: float, op: Vector3) -> void:
	var recon := st == St.RECON
	if recon and recon_t <= 0.0:
		st = St.FLY
		recon = false
	elif not recon and recon_t > 0.0:
		st = St.RECON
		recon = true
	var t := _target(op)
	if recon:
		_orbit += dt * 0.32
		t.y = _top + RECON_H
		if not _recon_cry and global_position.y > _top + RECON_H - 6.0:
			_recon_cry = true
			_play("grito", 0.94)
	else:
		t.y = _top + 3.3
	var p := global_position
	var d := t - p
	var maxs := maxf(14.0, Vector2(_o_vel.x, _o_vel.z).length() + 12.0)
	if recon:
		maxs = maxf(maxs, 22.0)
	var want := d * 1.4 + Vector3(_o_vel.x, 0, _o_vel.z)
	if want.length() > maxs:
		want = want.normalized() * maxs
	var acc := 16.0 if d.length() < 40.0 else 40.0
	var old := vel
	vel = vel.move_toward(want, acc * dt)
	p += vel * dt
	# nunca entra no chão
	if _floor_here > -1e8 and p.y < _floor_here + 1.2:
		p.y = _floor_here + 1.2
		vel.y = maxf(vel.y, 0.0)
	global_position = p
	_orient(dt, old, 1.0)
	# esforço das asas: subir, acelerar e voar devagar cansam; o resto é planado
	var hsp := Vector2(vel.x, vel.z).length()
	var need := 0.3 + clampf(vel.y * 0.12, -0.4, 0.6) + clampf((8.0 - hsp) * 0.06, 0.0, 0.45) + clampf((vel - old).length() / dt * 0.02, 0.0, 0.3)
	_beat_t -= dt
	if _beat_t <= 0.0:
		_beat = not _beat if need < 0.62 else true
		_beat_t = randf_range(1.0, 1.7) if _beat else randf_range(1.4, 3.0)
	var a_to := clampf(need, 0.45, 1.0) if _beat or need >= 0.62 else 0.0
	amp = move_toward(amp, a_to, dt * 2.5)
	fold_ = move_toward(fold_, 0.0, dt * 3.0)
	leg_ = move_toward(leg_, TUCK, dt * 2.0)
	head_ = lerpf(head_, 0.0, minf(1.0, dt * 3.0))
	# dono parado: desce para pousar do lado dele
	if not recon and _still > 1.0:
		_land(op)

## gira para onde voa, inclina nas curvas e aponta o bico para cima/baixo conforme sobe/desce
func _orient(dt: float, old: Vector3, k: float) -> void:
	var h := Vector2(vel.x, vel.z)
	var ny := yaw_
	if h.length() > 0.6:
		ny = atan2(-vel.x, -vel.z)
	var turn := wrapf(ny - yaw_, -PI, PI)
	yaw_ = lerp_angle(yaw_, ny, minf(1.0, dt * 3.5))
	var rate := turn * 3.5
	var p_to := clampf(atan2(vel.y, maxf(h.length(), 2.0)) * 0.6, -0.45, 0.4)
	pitch_ = lerpf(pitch_, p_to * k, minf(1.0, dt * 3.0))
	var r_to := clampf(-rate * h.length() * 0.05, -0.75, 0.75)
	roll_ = lerpf(roll_, r_to * k, minf(1.0, dt * 3.0))

## lugar para pousar do lado do dono: chão livre (com céu aberto em cima) ou o telhado em cima dele
func _land_spot(op: Vector3) -> Vector3:
	var f := Vector3(-sin(_o_yaw), 0, -cos(_o_yaw))
	var r := f.cross(Vector3.UP)
	var chest := op + Vector3(0, 1.2, 0)
	var roof := not _clear(chest + Vector3(0, 0.6, 0), chest + Vector3(0, 40, 0))
	for off in [r * 1.7 - f * 0.9, -r * 1.7 - f * 0.9, -f * 2.0, r * 2.2, -r * 2.2, f * 2.0]:
		var q: Vector3 = op + off
		if roof:
			var y := _down(q.x, q.z, op.y + 45.0, op.y + 2.0)
			if y > -1e8:
				return Vector3(q.x, y, q.z)
			continue
		var g := _down(q.x, q.z, op.y + 1.5, op.y - 3.0)
		if g < -1e8 or absf(g - op.y) > 1.2:
			continue
		var gp := Vector3(q.x, g, q.z)
		if _clear(chest, gp + Vector3(0, 0.5, 0)) and _clear(gp + Vector3(0, 0.4, 0), gp + Vector3(0, 25, 0)):
			return gp
	return Vector3.INF

func _land(op: Vector3) -> void:
	var g := _land_spot(op)
	if g == Vector3.INF:
		return
	# vira para o mesmo lado do dono, um pouco para fora
	var f := Vector3(-sin(_o_yaw), 0, -cos(_o_yaw))
	var face := (f + (g - op).normalized() * 0.6)
	face.y = 0.0
	var end_yaw := atan2(-face.x, -face.z)
	var p1 := g + Vector3(0, -_feet_y(STAND, LEG_UP), 0)
	var dist := global_position.distance_to(p1)
	var T := clampf(dist / 6.5, 1.4, 3.6)
	var v1 := Vector3(-sin(end_yaw), 0, -cos(end_yaw)) * 0.8 + Vector3(0, -0.4, 0)
	_path = {"p0": global_position, "v0": vel, "p1": p1, "v1": v1, "T": T, "t": 0.0, "land": true, "yaw": end_yaw, "snd": false, "g": g}
	_land_at = op
	st = St.LAND

func _takeoff() -> void:
	var to := Vector3(-sin(yaw_), 0, -cos(yaw_))
	var hv := Vector3(_o_vel.x, 0, _o_vel.z)
	if hv.length() > 1.0:
		to = (to + hv.normalized() * 1.5).normalized()
	var p0 := global_position
	var p1 := p0 + to * 3.2 + Vector3(0, 3.0, 0)
	_path = {"p0": p0, "v0": Vector3(0, 4.0, 0) + to * 1.0, "p1": p1, "v1": to * 6.0 + Vector3(0, 2.5, 0), "T": 0.9, "t": 0.0, "land": false}
	st = St.TAKEOFF
	_play("decolar")

## pouso e decolagem: curva suave (Hermite) do ponto de saída ao de chegada
func _follow_path(dt: float, op: Vector3) -> void:
	var P := _path
	P.t = float(P.t) + dt
	var T: float = P.T
	var u := clampf(float(P.t) / T, 0.0, 1.0)
	var u2 := u * u
	var u3 := u2 * u
	var p0: Vector3 = P.p0
	var p1: Vector3 = P.p1
	var v0: Vector3 = P.v0
	var v1: Vector3 = P.v1
	var pos := p0 * (2 * u3 - 3 * u2 + 1) + v0 * T * (u3 - 2 * u2 + u) + p1 * (-2 * u3 + 3 * u2) + v1 * T * (u3 - u2)
	var old := vel
	vel = (p0 * (6 * u2 - 6 * u) + v0 * T * (3 * u2 - 4 * u + 1) + p1 * (-6 * u2 + 6 * u) + v1 * T * (3 * u2 - 2 * u)) / T
	global_position = pos
	if bool(P.land):
		# planando, depois freia: bico para cima, asas fortes e rápidas, pernas para a frente
		var flare := smoothstep(0.55, 0.9, u)
		_orient(dt, old, 1.0 - flare)
		yaw_ = lerp_angle(yaw_, float(P.yaw), flare * minf(1.0, dt * 4.0))
		pitch_ = lerpf(pitch_, 0.85, flare * minf(1.0, dt * 6.0))
		roll_ = lerpf(roll_, 0.0, flare)
		amp = move_toward(amp, 0.3 + flare * 0.75, dt * 3.0)
		leg_ = lerpf(TUCK, -STAND * 0.2, smoothstep(0.45, 0.85, u))
		fold_ = 0.0
		if not bool(P.snd) and float(P.t) > T - 0.62:
			P.snd = true
			_play("pousar")
		# o dono saiu andando antes dela pousar: desiste e volta a voar
		if u < 0.85 and _still <= 0.0 and Vector2(_o_vel.x, _o_vel.z).length() > 2.0:
			st = St.FLY
			return
		if u >= 1.0:
			st = St.PERCH
			vel = Vector3.ZERO
			_head_t = 0.8
			_ruffle_t = randf_range(7.0, 14.0)
	else:
		# decolagem: pula, abre as asas e bate forte subindo; as pernas recolhem
		_orient(dt, old, 1.0)
		pitch_ = lerpf(STAND, 0.25, smoothstep(0.0, 0.6, u))
		fold_ = move_toward(fold_, 0.0, dt * 7.0)
		amp = move_toward(amp, 1.0, dt * 8.0)
		leg_ = lerpf(LEG_UP, TUCK, smoothstep(0.1, 0.8, u))
		if u >= 1.0:
			st = St.RECON if recon_t > 0.0 else St.FLY
			_beat = true
			_beat_t = 1.2

## pousada: asas dobradas, em pé, olhando em volta
func _perch(dt: float, op: Vector3) -> void:
	amp = move_toward(amp, 0.0, dt * 4.0)
	fold_ = move_toward(fold_, 1.0 - _ruffle * 0.35, dt * 2.2)
	pitch_ = lerpf(pitch_, STAND, minf(1.0, dt * 5.0))
	roll_ = lerpf(roll_, 0.0, minf(1.0, dt * 5.0))
	leg_ = lerpf(leg_, LEG_UP, minf(1.0, dt * 6.0))
	_head_t -= dt
	if _head_t <= 0.0:
		_head_t = randf_range(1.2, 3.6)
		_head_to = randf_range(-1.0, 1.0)
		# às vezes olha para o dono
		if randf() < 0.4:
			var to := op - global_position
			_head_to = clampf(wrapf(atan2(-to.x, -to.z) - yaw_, -PI, PI), -1.1, 1.1)
	head_ = lerpf(head_, _head_to, minf(1.0, dt * 7.0))
	# ajeita as penas: abre um pouco as asas e fecha
	_ruffle_t -= dt
	if _ruffle_t <= 0.0:
		_ruffle = 1.0
		_ruffle_t = randf_range(9.0, 18.0)
	_ruffle = move_toward(_ruffle, 0.0, dt * 1.6)
	# fica de pé no chão (o corpo inclina, os pés ficam no lugar)
	var p := global_position
	p.y = lerpf(p.y, _path.get("g", p).y - _feet_y(pitch_, leg_), minf(1.0, dt * 10.0)) if _path.has("g") else p.y
	global_position = p
	if recon_t > 0.0 or op.distance_to(_land_at) > 2.0 or Vector2(_o_vel.x, _o_vel.z).length() > 1.8:
		_takeoff()

## altura dos pés abaixo do centro do corpo (corpo inclinado `pitch`, pernas giradas `lg`)
func _feet_y(pitch: float, lg: float) -> float:
	var H := Vector2(0.04, -0.11)
	var F := Vector2(0.09, -0.229) - H
	var c := cos(lg)
	var s := sin(lg)
	var f := H + Vector2(F.x * c - F.y * s, F.x * s + F.y * c)
	return (f.x * sin(pitch) + f.y * cos(pitch)) * S

## último valor mandado de cada parâmetro do shader (flap, flap2, fold, leg, head): o mesmo valor não vai de novo
var _ult: Array[float] = [NAN, NAN, NAN, NAN, NAN]
func _sp(i: int, k: StringName, v: float) -> void:
	if _ult[i] != v:
		_ult[i] = v
		mat.set_shader_parameter(k, v)

func _animate(dt: float) -> void:
	# (parada ou pousada nada muda: sem reescrever a mesma rotação)
	var br := Vector3(pitch_, 0, roll_)
	if body.rotation != br:
		body.rotation = br
	var ry := Vector3(0, yaw_, 0)
	if rotation != ry:
		rotation = ry
	var cam := get_viewport().get_camera_3d()
	var far := cam != null and cam.global_position.distance_to(global_position) > 220.0
	mesh.visible = not far
	if far:
		return
	# batida: desce rápido e sobe mais devagar; a ponta da asa vem atrás do ombro
	var freq := 2.4 + amp * 1.6
	phase = fmod(phase + dt * freq * TAU, TAU)
	var s := sin(phase + 0.35 * sin(phase))
	var base := 0.14 * (1.0 - fold_)
	_sp(0, &"flap", base + amp * 0.85 * s)
	_sp(1, &"flap2", amp * 0.55 * sin(phase - 0.9) + 0.05 * (1.0 - fold_))
	_sp(2, &"fold", fold_)
	_sp(3, &"leg", leg_)
	_sp(4, &"head", head_)
	# barulho das asas a cada batida forte (no alto da batida, quando começa a descer)
	if _last_sin < 0.97 and s >= 0.97 and amp > 0.55 and st != St.TAKEOFF and not (st == St.LAND and _path.get("snd", false)):
		_wing.pitch_scale = randf_range(0.92, 1.08)
		_wing.volume_db = -14.0 + amp * 6.0
		_wing.play()
	_last_sin = s

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("aguia", t0)
