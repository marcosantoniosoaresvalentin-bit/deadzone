## Base Militar: destroços do helicóptero do jogo no heliponto, só de enfeite (com colisão), os portões
## abertos onde as duas estradas chegam na cerca e uma cancela (levantada) em cada entrada.
extends Node3D

const Parts = preload("res://scripts/veh_parts.gd")
const Fx = preload("res://scripts/veh_fx.gd")

const FLOOR_Y := 22.27
const WRECK_AT := Vector3(-108.0, FLOOR_Y, -991.0)
const WRECK_YAW := -62.0
## portões: dobradiça A, dobradiça B (nas pontas da abertura), lado para onde as folhas abrem (para fora)
const GATES := [
	[Vector3(-192.3, FLOOR_Y, -972.0), Vector3(-183.0, FLOOR_Y, -972.0), Vector3(0, 0, 1)],
	[Vector3(-83.0, FLOOR_Y, -994.5), Vector3(-83.0, FLOOR_Y, -984.0), Vector3(1, 0, 0)],
]

var _metal: StandardMaterial3D
var _body: StaticBody3D

func _ready() -> void:
	_metal = StandardMaterial3D.new()
	_metal.albedo_color = Color(0.22, 0.24, 0.23)
	_metal.metallic = 0.6
	_metal.roughness = 0.55
	_body = StaticBody3D.new()
	_body.name = "base_col"
	add_child(_body)
	_wreck()
	for g in GATES:
		_gate(g[0], g[1], g[2])
		_cancela(g[0], g[1], g[2])

func _wreck() -> void:
	var M := Parts.heli()
	var w := Node3D.new()
	w.name = "heli_destruido"
	add_child(w)
	# caído de lado, com o esqui quebrado: tombado e de nariz baixo
	w.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(WRECK_YAW)) * Basis.from_euler(Vector3(deg_to_rad(4.0), 0.0, deg_to_rad(11.0))), WRECK_AT + Vector3(0, -0.12, 0))
	var body: Node3D = M.body
	w.add_child(body)
	var rotor: Node3D = M.rotor
	if rotor:
		# rotor torto, caído para um lado
		rotor.rotation = Vector3(deg_to_rad(-9.0), deg_to_rad(37.0), deg_to_rad(14.0))
	var tail: Node3D = M.tail
	if tail:
		tail.rotation = Vector3(deg_to_rad(25.0), deg_to_rad(18.0), 0.0)
	Fx.burn_look(w)
	var col := StaticBody3D.new()
	w.add_child(col)
	for b in [[Vector3(2.3, 3.0, 7.6), Vector3(0, 1.5, 2.7)], [Vector3(1.1, 2.2, 5.8), Vector3(0, 2.0, -3.9)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[0]
		cs.shape = bs
		cs.position = b[1]
		col.add_child(cs)
	Fx.fire(w, Vector3(0, 1.4, 1.5), 0.7)
	# chão queimado em volta
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(0.03, 0.03, 0.03, 0.9))
	gr.set_color(1, Color(0.05, 0.05, 0.05, 0.0))
	gr.add_point(0.55, Color(0.05, 0.045, 0.04, 0.6))
	tex.gradient = gr
	var mt := StandardMaterial3D.new()
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_texture = tex
	mt.roughness = 1.0
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for s in [[Vector3(0, 0, 0), 22.0], [Vector3(-9, 0, 3), 12.0], [Vector3(6, 0, -9), 10.0], [Vector3(-14, 0, -4), 9.0]]:
		var q := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(s[1], s[1])
		q.mesh = pm
		q.material_override = mt
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)
		q.global_position = WRECK_AT + (s[0] as Vector3).rotated(Vector3.UP, deg_to_rad(WRECK_YAW)) + Vector3(0, 0.52, 0)
	# fumaça escura subindo devagar do meio da fuselagem
	var sm := CPUParticles3D.new()
	sm.amount = 18
	sm.lifetime = 9.0
	sm.preprocess = 9.0
	sm.local_coords = false
	sm.direction = Vector3.UP
	sm.spread = 12.0
	sm.gravity = Vector3(0.25, 0.35, 0.1)
	sm.initial_velocity_min = 0.8
	sm.initial_velocity_max = 1.4
	sm.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sm.emission_sphere_radius = 1.2
	sm.scale_amount_min = 2.0
	sm.scale_amount_max = 3.5
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.4))
	cv.add_point(Vector2(1, 2.2))
	sm.scale_amount_curve = cv
	var cr := Gradient.new()
	cr.set_color(0, Color(0.12, 0.12, 0.12, 0.0))
	cr.set_color(1, Color(0.3, 0.3, 0.3, 0.0))
	cr.add_point(0.15, Color(0.1, 0.1, 0.1, 0.55))
	cr.add_point(0.7, Color(0.25, 0.25, 0.25, 0.25))
	sm.color_ramp = cr
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var st := GradientTexture2D.new()
	st.fill = GradientTexture2D.FILL_RADIAL
	st.fill_from = Vector2(0.5, 0.5)
	st.fill_to = Vector2(1.0, 0.5)
	var sg := Gradient.new()
	sg.set_color(0, Color(1, 1, 1, 1))
	sg.set_color(1, Color(1, 1, 1, 0))
	st.gradient = sg
	smat.albedo_texture = st
	qm.material = smat
	sm.mesh = qm
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sm)
	sm.global_position = WRECK_AT + Vector3(0, 2.5, 0) + Vector3(0, 0, 2.0).rotated(Vector3.UP, deg_to_rad(WRECK_YAW))

## portão de tela de arame com duas folhas abertas para fora, presas em postes
func _gate(a: Vector3, b: Vector3, inside: Vector3) -> void:
	var fence: Material = load("res://map/mats/m_32.tres") if ResourceLoader.exists("res://map/mats/m_32.tres") else null
	var span := a.distance_to(b)
	var leaf := span * 0.5 - 0.15
	for side in [[a, (b - a).normalized(), 1.0], [b, (a - b).normalized(), -1.0]]:
		var h: Vector3 = side[0]
		var u: Vector3 = side[1]
		# poste
		_box(h + Vector3(0, 1.6, 0), Vector3(0.22, 3.2, 0.22), Basis(), _metal, true)
		# folha aberta (100 graus) para fora
		var ang := deg_to_rad(100.0)
		var d: Vector3 = (u * cos(ang) + inside * sin(ang)).normalized()
		var B := Basis(d, Vector3.UP, d.cross(Vector3.UP))
		var c := h + d * (leaf * 0.5 + 0.15) + Vector3(0, 1.35, 0)
		# quadro (tubos) e tela
		_box(c + Vector3(0, 1.15, 0), Vector3(leaf, 0.07, 0.07), B, _metal, false)
		_box(c - Vector3(0, 1.15, 0), Vector3(leaf, 0.07, 0.07), B, _metal, false)
		_box(c + d * (leaf * 0.5), Vector3(0.07, 2.3, 0.07), B, _metal, false)
		_box(c - d * (leaf * 0.5), Vector3(0.07, 2.3, 0.07), B, _metal, false)
		var panel := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(leaf, 2.25)
		panel.mesh = qm
		if fence:
			panel.material_override = fence
		add_child(panel)
		panel.global_transform = Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), c)
		# colisão da folha
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(leaf, 2.4, 0.1)
		cs.shape = bs
		_body.add_child(cs)
		cs.global_transform = Transform3D(B, c)

func _box(p: Vector3, size: Vector3, B: Basis, mat: Material, col: bool) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	add_child(m)
	m.global_transform = Transform3D(B, p)
	if col:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		_body.add_child(cs)
		cs.global_transform = Transform3D(B, p)

## cancela de entrada: duas bases listradas (uma em cada ponta da abertura, um pouco para dentro) com o
## braço listrado de vermelho e branco levantado, deixando a passagem livre
func _cancela(a: Vector3, b: Vector3, out: Vector3) -> void:
	var yel := StandardMaterial3D.new()
	yel.albedo_color = Color(0.85, 0.68, 0.1)
	yel.roughness = 0.6
	var blk := StandardMaterial3D.new()
	blk.albedo_color = Color(0.06, 0.06, 0.06)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.75, 0.07, 0.06)
	var wht := StandardMaterial3D.new()
	wht.albedo_color = Color(0.92, 0.92, 0.9)
	var span := a.distance_to(b)
	var arm := span * 0.5 - 0.5
	for side in [[a, (b - a).normalized()], [b, (a - b).normalized()]]:
		var u: Vector3 = side[1]
		var p: Vector3 = side[0] + u * 0.55 - out * 3.0
		var B := Basis(u, Vector3.UP, u.cross(Vector3.UP))
		# base com faixas amarelas e pretas
		for i in 4:
			_box(p + Vector3(0, 0.15 + i * 0.27, 0), Vector3(0.42, 0.27, 0.42), B, yel if i % 2 == 0 else blk, false)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.42, 1.1, 0.42)
		cs.shape = bs
		_body.add_child(cs)
		cs.global_transform = Transform3D(B, p + Vector3(0, 0.55, 0))
		# caixa do motor
		_box(p + Vector3(0, 1.22, 0), Vector3(0.5, 0.26, 0.55), B, yel, false)
		# braço levantado (80 graus), em gomos vermelhos e brancos
		var ang := deg_to_rad(80.0)
		var d := (u * cos(ang) + Vector3.UP * sin(ang)).normalized()
		var BA := Basis(d, B.z.cross(d), B.z)
		var seg := 0.5
		var n := int(ceil(arm / seg))
		for i in n:
			var l := minf(seg, arm - i * seg)
			_box(p + Vector3(0, 1.32, 0) + d * (i * seg + l * 0.5), Vector3(l, 0.09, 0.09), BA, red if i % 2 == 0 else wht, false)
