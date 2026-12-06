## Base Militar: destroços do avião (o mesmo do salto) no heliponto, só de enfeite (com colisão), e os
## portões abertos onde as duas estradas chegam na cerca.
extends Node3D

const FLOOR_Y := 22.27
const WRECK_AT := Vector3(-108.0, FLOOR_Y, -991.0)
const WRECK_YAW := -90.0          # nariz para o leste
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

func _wreck() -> void:
	var ps: PackedScene = load("res://assets/vehicles/plane_wreck.scn")
	if ps == null:
		return
	var w: Node3D = ps.instantiate()
	add_child(w)
	w.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(WRECK_YAW)), WRECK_AT)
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
