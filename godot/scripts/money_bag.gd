## Saco de moedas DZ no chão: o saco preto com as moedas de ouro (modelo enviado pelo dono do jogo),
## pó de ouro subindo em volta, brilhinhos piscando, um anel dourado no chão pulsando e raios de luz
## fracos subindo (como na imagem de referência). Tudo leve: só aparece de perto (loot.gd).
extends Node3D

const MODEL := "res://assets/items/saco_moedas.glb"
const SCALE := 0.78
static var _mats := {}
static var _scene: PackedScene      # guardado: sem isso o modelo era lido do disco de novo a cada saco (travada)
static var _texs := {}

static func warm() -> void:
	if _scene == null:
		_scene = load(MODEL)
	_soft_tex(true)
	_soft_tex(false)

static func _soft_tex(ring: bool) -> GradientTexture2D:
	if _texs.has(ring):
		return _texs[ring]
	var gt := GradientTexture2D.new()
	gt.width = 128
	gt.height = 128
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	if ring:
		gr.offsets = PackedFloat32Array([0.0, 0.72, 0.84, 0.92, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.05), Color(1, 1, 1, 1), Color(1, 1, 1, 0.15), Color(1, 1, 1, 0)])
	else:
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gr
	_texs[ring] = gt
	return gt

static func _add_mat(key: String, col: Color, tex: Texture2D, billboard: int) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = col
	m.albedo_texture = tex
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = billboard
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	_mats[key] = m
	return m

func _ready() -> void:
	warm()
	var ps: PackedScene = _scene
	if ps:
		var m: Node3D = ps.instantiate()
		m.scale = Vector3.ONE * SCALE
		add_child(m)
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# anel dourado no chão
	var ring := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5)
	ring.mesh = q
	ring.rotation.x = -PI * 0.5
	ring.position.y = 0.02
	ring.material_override = _add_mat("anel", Color(1.0, 0.78, 0.2, 0.85), _soft_tex(true), BaseMaterial3D.BILLBOARD_DISABLED)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var glow := MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(1.2, 1.2)
	glow.mesh = q2
	glow.rotation.x = -PI * 0.5
	glow.position.y = 0.015
	glow.material_override = _add_mat("brilho", Color(1.0, 0.72, 0.15, 0.35), _soft_tex(false), BaseMaterial3D.BILLBOARD_DISABLED)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	var tw := create_tween().set_loops()
	tw.tween_property(ring, "scale", Vector3.ONE * 1.08, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_property(ring, "scale", Vector3.ONE * 0.94, 1.1).set_trans(Tween.TRANS_SINE)
	# pó de ouro subindo em volta
	var dust := CPUParticles3D.new()
	dust.amount = 26
	dust.lifetime = 2.2
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = 0.5
	dust.emission_ring_inner_radius = 0.15
	dust.emission_ring_height = 0.05
	dust.direction = Vector3.UP
	dust.spread = 18.0
	dust.initial_velocity_min = 0.25
	dust.initial_velocity_max = 0.6
	dust.gravity = Vector3(0, 0.08, 0)
	dust.scale_amount_min = 0.025
	dust.scale_amount_max = 0.06
	var dq := QuadMesh.new()
	dq.size = Vector2(1, 1)
	dust.mesh = dq
	dust.material_override = _add_mat("po", Color(1.0, 0.85, 0.35, 1.0), _soft_tex(false), BaseMaterial3D.BILLBOARD_PARTICLES)
	var cr := Gradient.new()
	cr.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	cr.colors = PackedColorArray([Color(1, 0.9, 0.5, 0), Color(1, 0.88, 0.45, 1), Color(1, 0.75, 0.25, 0.8), Color(1, 0.7, 0.2, 0)])
	dust.color_ramp = cr
	dust.position.y = 0.05
	add_child(dust)
	# brilhinhos piscando (quadradinhos de luz em volta, como na imagem)
	var sp := CPUParticles3D.new()
	sp.amount = 10
	sp.lifetime = 1.2
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sp.emission_box_extents = Vector3(0.55, 0.3, 0.55)
	sp.direction = Vector3.UP
	sp.spread = 0.0
	sp.initial_velocity_min = 0.05
	sp.initial_velocity_max = 0.15
	sp.gravity = Vector3.ZERO
	sp.scale_amount_min = 0.05
	sp.scale_amount_max = 0.09
	var sq := QuadMesh.new()
	sq.size = Vector2(1, 1)
	sp.mesh = sq
	sp.material_override = _add_mat("brilhinho", Color(1.0, 0.95, 0.6, 1.0), null, BaseMaterial3D.BILLBOARD_PARTICLES)
	var cr2 := Gradient.new()
	cr2.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	cr2.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 0.95, 0.6, 1), Color(1, 1, 1, 0)])
	sp.color_ramp = cr2
	sp.position.y = 0.35
	add_child(sp)
	# raios de luz fracos subindo
	for i in 3:
		var ray := MeshInstance3D.new()
		var rq := QuadMesh.new()
		rq.size = Vector2(0.16 + 0.06 * i, 1.6)
		ray.mesh = rq
		ray.position = Vector3(-0.22 + 0.22 * i, 0.85, -0.05 + 0.08 * (i % 2))
		var gt := GradientTexture2D.new()
		gt.fill_from = Vector2(0.5, 1.0)
		gt.fill_to = Vector2(0.5, 0.0)
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
		gt.gradient = gr
		ray.material_override = _add_mat("raio", Color(1.0, 0.8, 0.3, 0.22), gt, BaseMaterial3D.BILLBOARD_FIXED_Y)
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ray)
