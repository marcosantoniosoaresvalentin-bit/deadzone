## Efeitos dos veículos: explosão (clarão, bola de fogo, fumaça preta subindo, destroços, estrondo perto
## ou abafado de longe, tremor), fogo e fumaça que ficam na carcaça e a lataria queimada.
## O dano da explosão vale para o jogador e os bots perto (parede no meio protege).
extends RefCounted

const DIST = preload("res://scripts/distancias.gd")

## partículas (explosão, fogo, fumaça, pó do pneu estourado): o quadrado e o material são os mesmos em todas (a cor e
## o tamanho vêm da color_ramp e da curva de cada uma). Prontos uma vez só; ninguém pode mudar depois de prontos
static var _fx_q: QuadMesh
static var _fx_m: StandardMaterial3D
static var _burn: StandardMaterial3D

static func fx_quad() -> QuadMesh:
	if _fx_q == null:
		_fx_q = QuadMesh.new()
		_fx_q.size = Vector2(1, 1)
	return _fx_q

static func fx_mat() -> StandardMaterial3D:
	if _fx_m == null:
		var m := StandardMaterial3D.new()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		gt.gradient = gr
		m.albedo_texture = gt
		_fx_m = m
	return _fx_m

## lataria queimada (um material só para todas as carcaças)
static func _burn_mat() -> StandardMaterial3D:
	if _burn == null:
		_burn = StandardMaterial3D.new()
		_burn.albedo_color = Color(0.07, 0.065, 0.06)
		_burn.roughness = 1.0
		_burn.metallic = 0.15
	return _burn

## aquecer.gd: shader das partículas (desenhadas em multimesh) e o da lataria queimada, montados no carregamento
static func aquecer_mats() -> Array:
	return [[fx_mat(), true], _burn_mat()]

static func _ps(parent: Node, at: Vector3, n: int, life: float, vmin: float, vmax: float, col: Color, size: Vector2, grav: float,
		spread := 180.0, dir := Vector3.UP, start := 0.4, one := true, expl := 0.92) -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	ps.one_shot = one
	ps.amount = n
	ps.lifetime = life
	ps.explosiveness = expl if one else 0.0
	ps.direction = dir
	ps.spread = spread
	ps.initial_velocity_min = vmin
	ps.initial_velocity_max = vmax
	ps.gravity = Vector3(0, grav, 0)
	ps.damping_min = 1.5
	ps.damping_max = 3.5
	ps.scale_amount_min = size.x
	ps.scale_amount_max = size.y
	ps.mesh = fx_quad()
	ps.material_override = fx_mat()
	var cr := Gradient.new()
	cr.set_color(0, col)
	cr.set_color(1, Color(col.r * 0.6, col.g * 0.6, col.b * 0.6, 0.0))
	ps.color_ramp = cr
	var sc := Curve.new()
	sc.add_point(Vector2(0, start))
	sc.add_point(Vector2(1, 1.0))
	ps.scale_amount_curve = sc
	ps.angle_min = 0.0
	ps.angle_max = 360.0
	parent.add_child(ps)
	ps.global_position = at
	ps.emitting = true
	if one:
		parent.get_tree().create_timer(life + 0.6).timeout.connect(ps.queue_free)
	return ps

## explosão grande (buggy k = 1, helicóptero k = 1.6)
static func explode(src: Node3D, at: Vector3, k: float, vehicles) -> void:
	var sc: Node = src.get_tree().current_scene
	_ps(sc, at, 5, 0.16, 0.0, 0.5, Color(1.0, 0.96, 0.85, 1.0), Vector2(7.0, 9.0) * k, 0.0)                                  # clarão
	_ps(sc, at, 34, 0.9, 3.0, 11.0 * k, Color(1.0, 0.55, 0.15, 0.95), Vector2(2.6, 4.6) * k, 3.0, 180.0, Vector3.UP, 0.5)      # bola de fogo
	_ps(sc, at + Vector3(0, 1, 0), 26, 1.3, 4.0, 9.0 * k, Color(1.0, 0.78, 0.3, 0.8), Vector2(1.2, 2.4) * k, 6.0, 50.0, Vector3.UP, 0.6)  # chamas subindo
	_ps(sc, at, 44, 6.5, 2.0, 7.0 * k, Color(0.09, 0.08, 0.075, 0.85), Vector2(4.0, 8.0) * k, 1.6, 70.0, Vector3.UP, 0.4)    # fumaça preta
	_ps(sc, at, 56, 2.2, 8.0, 22.0 * k, Color(0.12, 0.1, 0.09, 1.0), Vector2(0.1, 0.3), -9.8, 75.0)                            # destroços
	_ps(sc, at, 30, 1.0, 6.0, 16.0 * k, Color(1.0, 0.7, 0.3, 1.0), Vector2(0.05, 0.12), -9.8, 80.0)                             # faíscas
	if DIST.luz_efeito():
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.3)
		l.omni_range = 30.0 * k
		l.light_energy = 14.0
		sc.add_child(l)
		l.global_position = at + Vector3(0, 1.5, 0)
		var tw := l.create_tween()
		tw.tween_property(l, "light_energy", 0.0, 0.7)
		tw.tween_callback(l.queue_free)
	# estrondo: perto o seco, longe o abafado
	var cam := src.get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(at) if cam else 0.0
	for f in (["explosao", "explosao_longe"] if d < 160.0 else ["explosao_longe"]):
		var a := AudioStreamPlayer3D.new()
		a.stream = load("res://assets/sfx/armas/%s.ogg" % f)
		a.unit_size = 55.0 * k
		a.max_distance = 2000.0
		a.volume_db = 6.0
		a.pitch_scale = 0.8 if f == "explosao" else 0.9
		sc.add_child(a)
		a.global_position = at
		a.play()
		a.finished.connect(a.queue_free)
	if vehicles == null:
		return
	# dano em volta (até 8 m no buggy, 11 m no helicóptero)
	var R := 8.0 * (1.0 if k <= 1.0 else 1.35)
	var ex: Array[RID] = []
	if src is CollisionObject3D:
		ex.append((src as CollisionObject3D).get_rid())
	var p = vehicles.player
	if p and not p.dead:
		var pc: Vector3 = p.global_position + Vector3(0, 1.0, 0)
		var dd := pc.distance_to(at)
		if p.veh == src:
			p.hurt(400.0, false, true)             # dentro do veículo que explodiu
		elif dd < R and _clear(src, at, pc, ex, p):
			p.hurt(170.0 * pow(1.0 - dd / R, 1.3), false, true)
		if p.has_method("shake"):
			p.shake(clampf(1.0 - dd / 70.0, 0.0, 1.0))
	if vehicles.bots:
		vehicles.bots.cause = "veiculo"
		for b in vehicles.bots.list:
			if b.get("dead", false):
				continue
			var bp: Vector3 = (b.n as Node3D).global_position + Vector3(0, 1.0, 0)
			var d2 := bp.distance_to(at)
			if d2 < R and _clear(src, at, bp, ex, null):
				vehicles.bots.damage(b, 170.0 * pow(1.0 - d2 / R, 1.3), false, "player" if vehicles.last_hit_by_player(src) else "veiculo")
		vehicles.bots.cause = ""
	# outros veículos perto pegam o tranco
	for v in src.get_tree().get_nodes_in_group("veiculo"):
		if v != src and is_instance_valid(v) and (v as Node3D).global_position.distance_to(at) < R * 1.2:
			v.call("on_blast", at, R)
	if vehicles.main and vehicles.main.doors:
		vehicles.main.doors.blast(at, R * 0.8, 300.0)
	if vehicles.main and vehicles.main.glass:
		vehicles.main.glass.blast(at, R)
	# cactos do Deserto (cactos.gd): cada aparelho explode o veículo e quebra os de perto
	src.get_tree().call_group("cactos", "blast", at, R * 0.7, false)

static func _clear(src: Node3D, a: Vector3, b: Vector3, ex: Array[RID], p) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 0.6, 0), b)
	var e := ex.duplicate()
	if p:
		e.append(p.get_rid())
	q.exclude = e
	return src.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## fumaça contínua (motor avariado / carcaça)
static func smoke(parent: Node3D, off: Vector3) -> CPUParticles3D:
	var ps := _ps(parent, parent.global_transform * off, 26, 3.2, 1.0, 2.4, Color(0.16, 0.15, 0.14, 0.55), Vector2(1.2, 2.6), 1.2, 18.0, Vector3.UP, 0.35, false)
	ps.position = off
	ps.local_coords = false
	return ps

## fogo contínuo (chamas tremendo e luz alaranjada piscando)
static func fire(parent: Node3D, off: Vector3, k: float) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = off
	var f := _ps(n, n.global_position, 30, 0.7, 1.2, 3.2, Color(1.0, 0.55, 0.14, 0.9), Vector2(0.7, 1.3) * k, 2.5, 22.0, Vector3.UP, 0.7, false)
	f.position = Vector3.ZERO
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 0.5 * k
	var f2 := _ps(n, n.global_position, 16, 0.5, 0.8, 2.2, Color(1.0, 0.85, 0.4, 0.85), Vector2(0.4, 0.8) * k, 2.0, 15.0, Vector3.UP, 0.7, false)
	f2.position = Vector3.ZERO
	if DIST.luz_efeito():
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.22)
		l.omni_range = 9.0 * k
		l.light_energy = 2.2
		n.add_child(l)
		l.position = Vector3(0, 0.8, 0)
		var tw := l.create_tween().set_loops()
		tw.tween_property(l, "light_energy", 1.4, 0.13)
		tw.tween_property(l, "light_energy", 2.6, 0.11)
	var a := AudioStreamPlayer3D.new()
	var st: AudioStream = load("res://assets/sfx/armas/fumaca.ogg") if ResourceLoader.exists("res://assets/sfx/armas/fumaca.ogg") else null
	if st:
		# cópia: o mesmo som (em cache) é o chiado da granada de fumaça, que não pode ficar repetindo
		st = st.duplicate()
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		a.stream = st
		a.volume_db = -14.0
		a.pitch_scale = 0.55
		a.unit_size = 4.0
		a.max_distance = 40.0
		n.add_child(a)
		a.play()
	return n

## lataria queimada: tudo fica preto/marrom fosco
static func burn_look(root: Node) -> void:
	var m := _burn_mat()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).material_override = m
	if root is MeshInstance3D:
		(root as GeometryInstance3D).material_override = m
