## ILHA DE ESPERA do Battle Royale: um mapinha separado (não fica no mapa da partida) onde os jogadores de
## verdade esperam a partida começar. Tudo feito aqui no código (nada baixado): pátio de concreto com faixas,
## barracão em arco, torre de controle com bandeiras vermelhas da coroa, placa grande com o nome do jogo,
## contêineres, barreiras, cerca, morro com torre de rádio, árvores do jogo e o mar em volta.
## Na frente da torre fica o PÓDIO do Top 3 do Ranking Mundial: três pedestais (o 1º no meio, mais alto), cada
## um com o personagem e a roupa que o jogador está usando, parado respirando, com o nome em cima da cabeça.
## Quem está procurando partida no mesmo modo aparece andando na ilha (espera_net.gd); o relógio em cima
## mostra quanto falta. Acabou: vai para a partida (Loading -> Match), que já estava carregando por trás.
extends Node3D

const NET := preload("res://scripts/espera_net.gd")
const MQTT := preload("res://scripts/mqtt.gd")
const RT := "dz3d/g1/rank/u/"
const RED := Color(0.78, 0.07, 0.09)
const RED_D := Color(0.35, 0.02, 0.03)
const GOLD := Color(1.0, 0.79, 0.2)
const SILVER := Color(0.78, 0.86, 0.95)
const BRONZE := Color(0.86, 0.52, 0.27)
const FLOOR_Y := 0.2
const WALK := 2.4
const RUN := 5.6
const PODIUM := Vector3(0, 0, -11)

var net
var body: CharacterBody3D
var model: Node3D
var ap: AnimationPlayer
var cam: Camera3D
var cam_yaw := 0.0
var cam_pitch := -0.2
var move := Vector2.ZERO
var _anim := ""
var _vy := 0.0
var _touch_move := -2
var _touch_look := -2
var _stick_c := Vector2.ZERO
var _stick_p := Vector2.ZERO
var _look_last := Vector2.ZERO
var stick_ui: Control
var time_lbl: Label
var count_lbl: Label
var avatars := {}            # id -> {model, ap, tag, pos, tpos, rot, trot, anim, look}
var podium := []             # 3 pedestais: {top, node, tag, num, id, look}
var rank := {}               # id -> dados do ranking (nome, pontos, roupa)
var rmq
var _rank_t := 0.0
var _rank_dirty := false
var _leaving := false
var _mats := {}
var _tree_mats: Array[ShaderMaterial] = []

func _ready() -> void:
	Game.init()
	_environment()
	_build()
	_podium()
	_player()
	_ui()
	_rank_net()
	var mi = Game.sel.get("match", {})
	var team: Array = [String(Game.profile.id)]
	var lead := String(Game.profile.id)
	if mi is Dictionary and (mi.get("m", []) as Array).size() > 0:
		team = (mi.m as Array).duplicate()
		lead = String(mi.get("host", lead))
	net = NET.new()
	add_child(net)
	net.get_state = _my_state
	net.on_go = _go
	var S: int = {"solo": 1, "duo": 2, "trio": 3, "squad": 4}.get(String(Game.sel.get("team", "solo")), 1)
	net.start(team, lead, S)

# ---------------- ambiente ----------------
func _environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://map/shaders/sky.gdshader")
	sm.set_shader_parameter("top_color", Color(0.28, 0.5, 0.86))
	sm.set_shader_parameter("horizon_color", Color(0.74, 0.83, 0.93))
	sm.set_shader_parameter("ground_horizon", Color(0.74, 0.83, 0.93))
	sm.set_shader_parameter("ground_bottom", Color(0.66, 0.75, 0.85))
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.012
	nz.fractal_type = FastNoiseLite.FRACTAL_NONE
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.generate_mipmaps = true
	nt.noise = nz
	sm.set_shader_parameter("noise", nt)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# luz ambiente neutra e sem reflexo do céu (com o céu o concreto e a grama ficavam azulados e estourados)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.72)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.83, 0.93)
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -40, 0)
	sun.light_energy = 1.05
	sun.shadow_enabled = Game.quality() > 0
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)

# ---------------- materiais (texturas feitas aqui) ----------------
func _noise_tex(freq: float, c0: Color, c1: Color, size := 128) -> ImageTexture:
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX
	nz.frequency = freq
	nz.fractal_octaves = 4
	nz.seed = int(freq * 1000.0)
	var src := nz.get_seamless_image(size, size)
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, c0.lerp(c1, clampf(src.get_pixel(x, y).r, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _mat(k: String) -> StandardMaterial3D:
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	match k:
		"concreto":
			m.albedo_texture = _noise_tex(0.05, Color(0.27, 0.265, 0.255), Color(0.43, 0.42, 0.4))
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.12, 0.12, 0.12)
			m.roughness = 0.95
		"concreto_esc":
			m.albedo_texture = _noise_tex(0.07, Color(0.27, 0.265, 0.26), Color(0.44, 0.43, 0.41))
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.25, 0.25, 0.25)
			m.roughness = 0.92
		"grama":
			m.albedo_texture = _noise_tex(0.045, Color(0.15, 0.27, 0.08), Color(0.3, 0.43, 0.14))
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.08, 0.08, 0.08)
			m.roughness = 1.0
		"areia":
			m.albedo_texture = _noise_tex(0.06, Color(0.66, 0.58, 0.42), Color(0.8, 0.73, 0.56))
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.1, 0.1, 0.1)
			m.roughness = 1.0
		"rocha":
			m.albedo_texture = _noise_tex(0.05, Color(0.3, 0.29, 0.26), Color(0.48, 0.46, 0.42))
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.06, 0.06, 0.06)
			m.roughness = 1.0
		"metal":
			m.albedo_texture = _ribs(Color(0.5, 0.52, 0.5), Color(0.66, 0.68, 0.66))
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.6, 0.6, 0.6)
			m.metallic = 0.55
			m.roughness = 0.5
		"aco":
			m.albedo_color = Color(0.2, 0.21, 0.22)
			m.metallic = 0.7
			m.roughness = 0.45
		"aco_claro":
			m.albedo_color = Color(0.62, 0.62, 0.6)
			m.metallic = 0.6
			m.roughness = 0.45
		"vidro":
			m.albedo_color = Color(0.15, 0.28, 0.36, 0.55)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic = 0.6
			m.roughness = 0.08
		"escuro":
			m.albedo_color = Color(0.06, 0.06, 0.07)
			m.roughness = 0.8
		"amarelo":
			m.albedo_color = Color(0.95, 0.72, 0.1)
			m.roughness = 0.8
		"faixa":
			m.albedo_texture = _stripes()
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.7, 0.7, 0.7)
			m.roughness = 0.8
		"podio":
			m.albedo_color = Color(0.08, 0.09, 0.11)
			m.metallic = 0.8
			m.roughness = 0.3
	_mats[k] = m
	return m

func _ribs(a: Color, b: Color) -> ImageTexture:
	var img := Image.create(32, 4, false, Image.FORMAT_RGB8)
	for x in 32:
		var k := 0.5 + 0.5 * sin(float(x) / 32.0 * TAU * 2.0)
		for y in 4:
			img.set_pixel(x, y, a.lerp(b, k))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _stripes() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for x in 32:
		for y in 32:
			var on := int(floor(float(x + y) / 8.0)) % 2 == 0
			img.set_pixel(x, y, Color(0.95, 0.72, 0.1) if on else Color(0.06, 0.06, 0.06))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _cmat(c: Color, emis := 0.0, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.5
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emis
	return m

## bandeira/emblema: fundo vermelho escuro com faixas pretas e a coroa do jogo no meio (desenhada aqui)
func _emblem_img(w: int, h: int, banner: bool) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var c: Color
			if banner:
				var k := float(y) / float(h)
				c = RED.lerp(RED_D, k * 0.8)
				if x < w * 0.06 or x > w * 0.94 or y < h * 0.03:
					c = Color(0.05, 0.05, 0.05)
			else:
				c = Color(0, 0, 0, 0)
			img.set_pixel(x, y, c)
	# coroa: base, três pontas e as bolinhas em cima
	var cx := w * 0.5
	var cy := h * (0.42 if banner else 0.5)
	var s := w * 0.36
	var crown := PackedVector2Array([
		Vector2(-1.0, 0.55), Vector2(-1.0, -0.35), Vector2(-0.5, 0.1), Vector2(0.0, -0.75),
		Vector2(0.5, 0.1), Vector2(1.0, -0.35), Vector2(1.0, 0.55)])
	var band := PackedVector2Array([Vector2(-1.0, 0.62), Vector2(1.0, 0.62), Vector2(1.0, 0.85), Vector2(-1.0, 0.85)])
	var col := Color(0.97, 0.95, 0.92) if banner else RED
	for y in h:
		for x in w:
			var p := Vector2((x - cx) / s, (y - cy) / s)
			if Geometry2D.is_point_in_polygon(p, crown) or Geometry2D.is_point_in_polygon(p, band):
				img.set_pixel(x, y, col)
			for b in [Vector2(-1.0, -0.47), Vector2(0.0, -0.88), Vector2(1.0, -0.47)]:
				if p.distance_to(b) < 0.14:
					img.set_pixel(x, y, col)
			# "V" de asas embaixo da coroa (só na bandeira)
			if banner:
				var q := Vector2(p.x, p.y - 1.35)
				if absf(q.y - absf(q.x) * 0.55) < 0.09 and absf(q.x) < 0.95:
					img.set_pixel(x, y, Color(0.05, 0.05, 0.05))
	img.generate_mipmaps()
	return img

func _banner_mat() -> StandardMaterial3D:
	if _mats.has("bandeira"):
		return _mats["bandeira"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(_emblem_img(96, 256, true))
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["bandeira"] = m
	return m

# ---------------- peças ----------------
func _box(size: Vector3, pos: Vector3, mat: Material, collide := true, rot := 0.0, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot
	(parent if parent else self).add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

func _cyl(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, seg := 32, collide := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = seg
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = maxf(r_top, r_bot)
		sh.height = h
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

## viga entre dois pontos (torre de rádio, andaime da placa)
func _beam(a: Vector3, b: Vector3, w: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, w, a.distance_to(b))
	mi.mesh = bm
	mi.material_override = mat
	add_child(mi)
	var mid := (a + b) * 0.5
	var up := Vector3.UP if absf((b - a).normalized().dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(b - a, up), mid)

func _label(text: String, pos: Vector3, size: int, col: Color, title := true, rot := 0.0, parent: Node3D = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Game.font_title if title else Game.font_body
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.rotation.y = rot
	l.double_sided = false
	(parent if parent else self).add_child(l)
	return l

# ---------------- a ilha ----------------
func _build() -> void:
	# mar
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1600, 1600)
	pm.subdivide_width = 0
	sea.mesh = pm
	var wm := ShaderMaterial.new()
	wm.shader = load("res://map/shaders/water.gdshader")
	sea.material_override = wm
	sea.position = Vector3(0, -1.4, 0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	# praia e chão de grama
	_cyl(102, 112, 3.0, Vector3(0, -2.6, 0), _mat("areia"), 48, false)
	_cyl(88, 100, 2.2, Vector3(0, -1.1, 0), _mat("grama"), 48, false)
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gsh := CylinderShape3D.new()
	gsh.radius = 98
	gsh.height = 2.0
	gs.shape = gsh
	gs.position = Vector3(0, -1.0, 0)
	ground.add_child(gs)
	add_child(ground)
	# borda invisível: ninguém cai no mar
	for i in 24:
		var a := TAU * i / 24.0
		var w := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(26, 8, 1)
		cs.shape = bs
		w.add_child(cs)
		w.position = Vector3(sin(a) * 84, 3, cos(a) * 84)
		w.rotation.y = a
		add_child(w)
	# pátio de concreto com faixas amarelas
	_box(Vector3(78, 0.4, 66), Vector3(0, 0.0, 0), _mat("concreto"))
	for x in [-30.0, 30.0]:
		_box(Vector3(0.35, 0.02, 60), Vector3(x, FLOOR_Y + 0.01, 0), _mat("amarelo"), false)
	for k in 9:
		_box(Vector3(0.3, 0.02, 3.2), Vector3(0, FLOOR_Y + 0.01, 26 - k * 6.0), _mat("amarelo"), false)
	_box(Vector3(22, 0.02, 0.3), Vector3(-14, FLOOR_Y + 0.01, 10), _mat("amarelo"), false)
	_box(Vector3(14, 0.02, 0.3), Vector3(20, FLOOR_Y + 0.01, 22), _mat("amarelo"), false)
	for k in 6:
		_box(Vector3(0.25, 0.02, 2.0), Vector3(14 + k * 2.4, FLOOR_Y + 0.01, 24), _mat("amarelo"), false, 0.6)
	_tower(Vector3(0, FLOOR_Y, -26))
	_hangar(Vector3(25, FLOOR_Y, -14))
	_billboard(Vector3(-25, FLOOR_Y, -12), 0.35)
	_hill_mast(Vector3(-48, 0, -60))
	# contêineres (empilhados) e barreiras
	_container(Vector3(-13, FLOOR_Y, -22), 0.0, Color(0.55, 0.13, 0.1))
	_container(Vector3(-13, FLOOR_Y + 2.6, -22), 0.0, Color(0.15, 0.27, 0.42))
	_container(Vector3(-20, FLOOR_Y, -24), 1.2, Color(0.2, 0.36, 0.22))
	_container(Vector3(12, FLOOR_Y, -27), 0.0, Color(0.42, 0.35, 0.25))
	_container(Vector3(33, FLOOR_Y, 14), 1.57, Color(0.55, 0.13, 0.1))
	for b in [[Vector3(30, 0, 24), 0.0], [Vector3(32.2, 0, 24), 0.0], [Vector3(-32, 0, 20), 1.57], [Vector3(-32, 0, 22.2), 1.57],
			[Vector3(8, 0, 27), 0.0], [Vector3(-8, 0, 27), 0.0]]:
		_barrier(b[0] + Vector3(0, FLOOR_Y, 0), float(b[1]))
	_fence()
	_trees()

func _tower(at: Vector3) -> void:
	_box(Vector3(6, 16, 6), at + Vector3(0, 8, 0), _mat("concreto_esc"))
	_box(Vector3(2.0, 2.8, 0.1), at + Vector3(0, 1.4, 3.02), _mat("escuro"), false)          # porta
	for x in [-1.5, 1.5]:
		var bn := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.9, 5.2)
		bn.mesh = q
		bn.material_override = _banner_mat()
		bn.position = at + Vector3(x, 10.3, 3.03)
		add_child(bn)
	# cabine com vidro, sacada com grade, teto e antena
	_box(Vector3(9.4, 0.5, 9.4), at + Vector3(0, 16.25, 0), _mat("concreto_esc"))
	_box(Vector3(7.6, 3.0, 7.6), at + Vector3(0, 18.0, 0), _mat("vidro"), false)
	for c in [Vector3(-3.8, 0, -3.8), Vector3(3.8, 0, -3.8), Vector3(-3.8, 0, 3.8), Vector3(3.8, 0, 3.8)]:
		_box(Vector3(0.3, 3.0, 0.3), at + c + Vector3(0, 18.0, 0), _mat("aco"), false)
	_box(Vector3(8.4, 0.5, 8.4), at + Vector3(0, 19.75, 0), _mat("concreto_esc"), false)
	_box(Vector3(0.12, 4.0, 0.12), at + Vector3(1.5, 22.0, 1.5), _mat("aco"), false)
	for s in 4:
		var a := s * PI * 0.5
		var d := Vector3(sin(a), 0, cos(a))
		var r := Vector3(cos(a), 0, -sin(a))
		_box(Vector3(9.4, 0.08, 0.08) if s % 2 == 1 else Vector3(9.4, 0.08, 0.08), at + d * 4.6 + Vector3(0, 17.5, 0), _mat("aco_claro"), false, a + PI * 0.5)
		for k in 7:
			_box(Vector3(0.06, 1.0, 0.06), at + d * 4.6 + r * (-4.5 + k * 1.5) + Vector3(0, 17.0, 0), _mat("aco_claro"), false)
	# letreiro da torre
	_label("DEAD ZONE", at + Vector3(0, 14.6, 3.05), 110, Color(0.95, 0.95, 0.95))

## barracão em arco (chapa ondulada), aberto na frente com o portão grande
func _hangar(at: Vector3) -> void:
	var R := 10.0
	var L := 24.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := 40
	for i in N:
		var a0 := PI * i / N
		var a1 := PI * (i + 1) / N
		var p0 := Vector3(cos(a0) * R, sin(a0) * R, 0)
		var p1 := Vector3(cos(a1) * R, sin(a1) * R, 0)
		var n0 := Vector3(cos(a0), sin(a0), 0)
		var n1 := Vector3(cos(a1), sin(a1), 0)
		var zf := Vector3(0, 0, L * 0.5)
		var zb := Vector3(0, 0, -L * 0.5)
		var u0 := a0 * R * 0.5
		var u1 := a1 * R * 0.5
		for tri in [[p0 + zb, n0, Vector2(u0, 0)], [p1 + zb, n1, Vector2(u1, 0)], [p1 + zf, n1, Vector2(u1, L * 0.5)],
				[p0 + zb, n0, Vector2(u0, 0)], [p1 + zf, n1, Vector2(u1, L * 0.5)], [p0 + zf, n0, Vector2(u0, L * 0.5)]]:
			st.set_normal(tri[1])
			st.set_uv(tri[2])
			st.add_vertex(tri[0])
	var shell := MeshInstance3D.new()
	shell.mesh = st.commit()
	var mm := _mat("metal").duplicate() as StandardMaterial3D
	mm.uv1_triplanar = false
	mm.uv1_scale = Vector3(1, 1, 1)
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	shell.material_override = mm
	shell.position = at
	add_child(shell)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cps := shell.mesh.create_trimesh_shape() as ConcavePolygonShape3D
	cps.backface_collision = true
	cs.shape = cps
	sb.add_child(cs)
	shell.add_child(sb)
	# paredes da frente (com o vão do portão) e do fundo
	for z in [L * 0.5, -L * 0.5]:
		var outline := PackedVector2Array()
		if z > 0.0:
			outline.append_array([Vector2(-R, 0), Vector2(-6, 0), Vector2(-6, 7), Vector2(6, 7), Vector2(6, 0), Vector2(R, 0)])
		else:
			outline.append_array([Vector2(-R, 0), Vector2(R, 0)])
		for i in range(1, N):
			var a := PI * i / N
			outline.append(Vector2(cos(a) * R, sin(a) * R))
		var idx := Geometry2D.triangulate_polygon(outline)
		var ws := SurfaceTool.new()
		ws.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in idx:
			var v := outline[i]
			ws.set_normal(Vector3(0, 0, 1 if z > 0.0 else -1))
			ws.set_uv(Vector2(v.x, v.y) * 0.5)
			ws.add_vertex(Vector3(v.x, v.y, z))
		var wall := MeshInstance3D.new()
		wall.mesh = ws.commit()
		wall.material_override = mm
		wall.position = at
		add_child(wall)
		var wb := StaticBody3D.new()
		var wcs := CollisionShape3D.new()
		var wsh := wall.mesh.create_trimesh_shape() as ConcavePolygonShape3D
		wsh.backface_collision = true
		wcs.shape = wsh
		wb.add_child(wcs)
		wall.add_child(wb)
	# portão aberto (folhas recolhidas dos lados), bandeiras e o emblema em cima do portão
	_box(Vector3(0.3, 7.2, 0.3), at + Vector3(-6.1, 3.6, L * 0.5 + 0.1), _mat("aco"), false)
	_box(Vector3(0.3, 7.2, 0.3), at + Vector3(6.1, 3.6, L * 0.5 + 0.1), _mat("aco"), false)
	_box(Vector3(12.5, 0.35, 0.3), at + Vector3(0, 7.1, L * 0.5 + 0.1), _mat("aco"), false)
	for x in [-8.2, 8.2]:
		var bn := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.8, 4.6)
		bn.mesh = q
		bn.material_override = _banner_mat()
		bn.position = at + Vector3(x, 3.6, L * 0.5 + 0.05)
		add_child(bn)
	var em := MeshInstance3D.new()
	var eq := QuadMesh.new()
	eq.size = Vector2(1.7, 1.7)
	em.mesh = eq
	em.material_override = _banner_mat()
	em.position = at + Vector3(0, 8.4, L * 0.5 + 0.05)
	add_child(em)
	# caixas dentro
	for c in [Vector3(-4, 0.6, -6), Vector3(-2.6, 0.6, -6.2), Vector3(-3.4, 1.8, -6), Vector3(4, 0.6, -2), Vector3(5.2, 0.6, -2.4)]:
		_box(Vector3(1.2, 1.2, 1.2), at + c, _cmat(Color(0.45, 0.36, 0.22)))

## placa grande com o nome do jogo (em cima de um andaime)
func _billboard(at: Vector3, rot: float) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = rot
	add_child(root)
	for x in [-5.0, 5.0]:
		_box(Vector3(0.45, 7.5, 0.45), Vector3(x, 3.75, 0), _mat("aco"), true, 0.0, root)
		_box(Vector3(0.25, 0.25, 3.0), Vector3(x, 0.4, 0), _mat("aco"), false, 0.0, root)
	_box(Vector3(13.4, 6.8, 0.4), Vector3(0, 9.6, 0), _mat("aco"), false, 0.0, root)
	_box(Vector3(12.8, 6.2, 0.05), Vector3(0, 9.6, 0.21), _cmat(Color(0.07, 0.06, 0.07)), false, 0.0, root)
	_box(Vector3(12.8, 0.35, 0.06), Vector3(0, 6.75, 0.22), _cmat(RED, 0.6), false, 0.0, root)
	_box(Vector3(12.8, 0.35, 0.06), Vector3(0, 12.45, 0.22), _cmat(RED, 0.6), false, 0.0, root)
	# passarela embaixo da placa
	_box(Vector3(13.0, 0.2, 1.4), Vector3(0, 6.0, 0.9), _mat("aco"), false, 0.0, root)
	var crown := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 2.6)
	crown.mesh = q
	var cm := StandardMaterial3D.new()
	cm.albedo_texture = ImageTexture.create_from_image(_emblem_img(128, 128, false))
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	cm.emission_enabled = true
	cm.emission = RED
	cm.emission_energy_multiplier = 0.5
	crown.material_override = cm
	crown.position = Vector3(0, 11.2, 0.25)
	root.add_child(crown)
	_label("DEAD ZONE", Vector3(0, 9.2, 0.26), 150, Color(0.97, 0.97, 0.97), true, 0.0, root)
	_label("BATTLE ROYALE", Vector3(0, 7.6, 0.26), 90, Color(0.92, 0.12, 0.13), true, 0.0, root)

## morro atrás da ilha com a torre de rádio de treliça
func _hill_mast(at: Vector3) -> void:
	var hill := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 30
	sm.height = 34
	hill.mesh = sm
	hill.material_override = _mat("rocha")
	hill.position = at + Vector3(0, -4, 0)
	hill.scale = Vector3(1, 0.75, 1)
	add_child(hill)
	var top := at + Vector3(0, 8.6, 0)
	var H := 26.0
	var legs := []
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		legs.append([Vector3(cos(a), 0, sin(a)) * 2.4, Vector3(cos(a), 0, sin(a)) * 0.35])
	for k in 4:
		var b0: Vector3 = top + legs[k][0]
		var t0: Vector3 = top + legs[k][1] + Vector3(0, H, 0)
		_beam(b0, t0, 0.14, _mat("aco_claro"))
		var nk := (k + 1) % 4
		for s in 6:
			var f0 := float(s) / 6.0
			var f1 := float(s + 1) / 6.0
			var a0: Vector3 = top + (legs[k][0] as Vector3).lerp(legs[k][1], f0) + Vector3(0, H * f0, 0)
			var a1: Vector3 = top + (legs[nk][0] as Vector3).lerp(legs[nk][1], f1) + Vector3(0, H * f1, 0)
			var c0: Vector3 = top + (legs[nk][0] as Vector3).lerp(legs[nk][1], f0) + Vector3(0, H * f0, 0)
			_beam(a0, a1, 0.07, _mat("aco_claro"))
			_beam(a0, c0, 0.07, _mat("aco_claro"))
	_beam(top + Vector3(0, H, 0), top + Vector3(0, H + 5, 0), 0.1, _mat("aco_claro"))
	var lamp := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.25
	lm.height = 0.5
	lamp.mesh = lm
	lamp.material_override = _cmat(Color(1, 0.15, 0.1), 3.0)
	lamp.position = top + Vector3(0, H + 5.2, 0)
	add_child(lamp)

func _container(at: Vector3, rot: float, col: Color) -> void:
	var m := _mat("metal").duplicate() as StandardMaterial3D
	m.albedo_color = col * 1.6
	_box(Vector3(6.1, 2.6, 2.44), at + Vector3(0, 1.3, 0), m, true, rot)

func _barrier(at: Vector3, rot: float) -> void:
	_box(Vector3(2.0, 0.5, 0.7), at + Vector3(0, 0.25, 0), _mat("concreto"), true, rot)
	_box(Vector3(2.0, 0.55, 0.42), at + Vector3(0, 0.77, 0), _mat("faixa"), true, rot)

func _fence() -> void:
	var post := _mat("aco")
	var net_m := StandardMaterial3D.new()
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for x in 16:
		for y in 16:
			var on := (x + y) % 8 == 0 or (x - y + 16) % 8 == 0
			img.set_pixel(x, y, Color(0.6, 0.62, 0.6, 0.9) if on else Color(0, 0, 0, 0))
	img.generate_mipmaps()
	net_m.albedo_texture = ImageTexture.create_from_image(img)
	net_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	net_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	net_m.uv1_scale = Vector3(6, 1.2, 1)
	for side in [-1.0, 1.0]:
		for k in 6:
			var z := -30.0 + k * 9.0
			var x: float = side * 39.5
			_box(Vector3(0.12, 2.4, 0.12), Vector3(x, FLOOR_Y + 1.2, z), post, false)
			var mi := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(9.0, 2.2)
			mi.mesh = q
			mi.material_override = net_m
			mi.position = Vector3(x, FLOOR_Y + 1.15, z + 4.5)
			mi.rotation.y = PI * 0.5
			add_child(mi)

## árvores do jogo (as mesmas do mapa) em volta do pátio
func _trees() -> void:
	var src: ArrayMesh = load("res://assets/props/arvore/perto.res")
	if src == null:
		return
	var mesh := ArrayMesh.new()
	for s in src.get_surface_count():
		mesh.add_surface_from_arrays(src.surface_get_primitive_type(s), src.surface_get_arrays(s))
		var m := (src.surface_get_material(s) as ShaderMaterial).duplicate() as ShaderMaterial
		m.set_shader_parameter("rmin", 0.0)
		m.set_shader_parameter("rmax", 100000.0)
		m.set_shader_parameter("cam", Vector3.ZERO)
		mesh.surface_set_material(s, m)
		_tree_mats.append(m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var pts := []
	while pts.size() < 34:
		var a := rng.randf() * TAU
		var r := rng.randf_range(46.0, 80.0)
		var p := Vector3(sin(a) * r, 0.0, cos(a) * r)
		if Vector2(p.x + 48, p.z + 60).length() < 32.0:
			continue                                      # não no morro
		var ok := true
		for q in pts:
			if (q as Vector3).distance_to(p) < 9.0:
				ok = false
		if ok:
			pts.append(p)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = pts.size()
	for i in pts.size():
		var s := rng.randf_range(0.9, 1.25)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), pts[i]))
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.42 * s
		cy.height = 5.0 * s
		cs.shape = cy
		sb.add_child(cs)
		sb.position = (pts[i] as Vector3) + Vector3(0, 2.3 * s, 0)
		add_child(sb)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)

# ---------------- pódio do Top 3 ----------------
func _podium() -> void:
	# base: plataforma escura com borda vermelha acesa
	_cyl(7.0, 7.4, 0.3, PODIUM + Vector3(0, FLOOR_Y + 0.15, 0), _mat("podio"), 6)
	_cyl(7.42, 7.42, 0.06, PODIUM + Vector3(0, FLOOR_Y + 0.2, 0), _cmat(RED, 2.0), 6, false)      # só a borda aparece
	var defs := [[Vector3(0, 0, 0), 2.0, GOLD, "1"], [Vector3(-3.6, 0, 0.6), 1.35, SILVER, "2"], [Vector3(3.6, 0, 0.6), 0.9, BRONZE, "3"]]
	for d in defs:
		var base: Vector3 = PODIUM + (d[0] as Vector3) + Vector3(0, FLOOR_Y + 0.3, 0)
		var h: float = d[1]
		var col: Color = d[2]
		# pedestal de seis lados com uma face reta virada para a frente (onde fica o número)
		_cyl(1.35, 1.5, h, base + Vector3(0, h * 0.5, 0), _mat("podio"), 6).rotation.y = PI / 6.0
		# anéis acesos (tecnológico) em cima e no meio
		_cyl(1.37, 1.37, 0.07, base + Vector3(0, h - 0.04, 0), _cmat(col, 2.5), 6, false).rotation.y = PI / 6.0
		_cyl(1.47, 1.47, 0.04, base + Vector3(0, h * 0.45, 0), _cmat(Color(0.2, 0.85, 1.0), 2.0), 6, false).rotation.y = PI / 6.0
		# degrau na frente
		_box(Vector3(1.6, 0.22, 0.6), base + Vector3(0, 0.11, 1.45), _mat("podio"))
		# número grande na frente
		var num := _label(String(d[3]), base + Vector3(0, 0.22 + (h - 0.22) * 0.5, 1.24), clampi(int((h - 0.3) * 80.0), 45, 110), col)
		num.outline_size = 0
		# anel de holograma girando em cima
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.82
		tm.outer_radius = 0.9
		tm.rings = 32
		ring.mesh = tm
		var rm := _cmat(col, 3.0)
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.albedo_color = Color(col.r, col.g, col.b, 0.6)
		ring.material_override = rm
		ring.position = base + Vector3(0, h + 0.05, 0)
		add_child(ring)
		var tag := Label3D.new()
		tag.font = Game.font_body
		tag.font_size = 56
		tag.pixel_size = 0.008
		tag.outline_size = 14
		tag.modulate = col.lightened(0.2)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position = base + Vector3(0, h + 2.15, 0)
		tag.text = ""
		add_child(tag)
		podium.append({"top": base + Vector3(0, h, 0), "node": null, "tag": tag, "ring": ring, "id": "", "look": ""})

## o pódio mostra quem está em 1º, 2º e 3º no Ranking Mundial agora (troca quando muda)
func _rank_net() -> void:
	rmq = MQTT.new()
	rmq.on_message = func(topic: String, d: Dictionary):
		var id := topic.substr(RT.length())
		if d.is_empty():
			rank.erase(id)
		else:
			rank[id] = d
		_rank_dirty = true
	rmq.on_connected = func(): rmq.subscribe(RT + "+")
	add_child(rmq)
	rmq.start("dzr_" + String(Game.profile.id) + "_" + str(randi() % 100000))

func _update_podium() -> void:
	var ids := rank.keys().filter(func(i): return int((rank[i] as Dictionary).get("p", 0)) > 0)
	ids.sort_custom(func(a, b):
		var pa := int(rank[a].get("p", 0))
		var pb := int(rank[b].get("p", 0))
		return pa > pb or (pa == pb and String(a) < String(b)))
	for i in 3:
		var slot: Dictionary = podium[i]
		var id := String(ids[i]) if i < ids.size() else ""
		var d: Dictionary = rank.get(id, {})
		var look := "%s|%s|%s|%s|%s" % [id, d.get("c", "m"), d.get("o", ""), d.get("pa", ""), d.get("sh", "")]
		(slot.tag as Label3D).text = String(d.get("n", "")).substr(0, 18) if id != "" else ""
		if look == String(slot.look):
			continue
		slot.look = look
		if slot.node != null:
			(slot.node as Node3D).queue_free()
			slot.node = null
		if id == "":
			continue
		var ch := String(d.get("c", "m"))
		var m := DZChar.make(ch if ch in DZChar.KINDS else "m")
		add_child(m)
		var OF = load("res://scripts/outfit.gd")
		OF.apply(m, String(d.get("o", "")))
		OF.apply_pants(m, String(d.get("pa", "")))
		OF.apply_shoes(m, String(d.get("sh", "")))
		m.global_position = slot.top
		m.rotation.y = 0.0
		var a: AnimationPlayer = m.get_node_or_null("DZAnim")
		if a and a.has_animation("Idle"):
			a.play("Idle")
			a.seek(randf() * 2.0, true)
		slot.node = m

# ---------------- meu personagem ----------------
func _player() -> void:
	body = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	body.add_child(cs)
	add_child(body)
	body.position = Vector3(randf_range(-8, 8), FLOOR_Y + 0.05, randf_range(12, 20))
	model = DZChar.make(DZChar.mine())
	body.add_child(model)
	var OF = load("res://scripts/outfit.gd")
	OF.apply(model, OF.equipped())
	OF.apply_pants(model, OF.equipped("pants"))
	OF.apply_shoes(model, OF.equipped("shoes"))
	preload("res://scripts/mochila.gd").wear(model, 0)
	ap = model.get_node_or_null("DZAnim")
	model.rotation.y = PI                       # de frente para a torre
	cam = Camera3D.new()
	cam.fov = 70
	cam.far = 1500
	add_child(cam)
	cam.current = true
	_play("Idle")

func _play(a: String) -> void:
	if a == _anim or ap == null or not ap.has_animation(a):
		return
	_anim = a
	ap.play(a, 0.2)

func _my_state() -> Dictionary:
	var p := body.global_position
	return {"x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "z": snappedf(p.z, 0.01), "r": snappedf(model.rotation.y, 0.01), "a": _anim}

func _physics_process(dt: float) -> void:
	if body == null:
		return
	var mv := move
	# teclado (teste no computador)
	var kb := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_down", "ui_up"))
	if kb.length() > 0.1:
		mv = kb.limit_length(1.0)
	var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var dir := right * mv.x + fwd * mv.y
	var amt := minf(mv.length(), 1.0)
	var sp := RUN if amt > 0.7 else WALK
	if amt > 0.05:
		dir = dir.normalized()
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), minf(1.0, dt * 12.0))
		_play("Run" if amt > 0.7 else "Walk")
	else:
		_play("Idle")
	_vy = 0.0 if body.is_on_floor() else _vy - 20.0 * dt
	body.velocity = dir * sp * (1.0 if amt > 0.05 else 0.0) + Vector3(0, _vy, 0)
	body.move_and_slide()
	if body.global_position.y < -5.0:
		body.global_position = Vector3(0, FLOOR_Y + 0.5, 16)

func _process(dt: float) -> void:
	if body == null:
		return
	# câmera atrás do ombro, sem entrar na parede
	var tgt := body.global_position + Vector3(0, 1.65, 0)
	var back := Vector3(sin(cam_yaw) * cos(cam_pitch), -sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch))
	var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var want := tgt + back * 4.3 + right * 0.55
	var q := PhysicsRayQueryParameters3D.create(tgt, want)
	q.exclude = [body.get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty():
		want = (h.position as Vector3) - (want - tgt).normalized() * 0.25
	cam.global_position = want
	cam.look_at(tgt + right * 0.55, Vector3.UP)
	# anéis do pódio girando
	for s in podium:
		(s.ring as Node3D).rotation.y += dt * 0.8
		(s.ring as Node3D).position.y = (s.top as Vector3).y + 0.05 + sin(Time.get_ticks_msec() * 0.002) * 0.04
	_rank_t -= dt
	if _rank_dirty and _rank_t <= 0.0:
		_rank_t = 1.0
		_rank_dirty = false
		_update_podium()
	_avatars(dt)
	if net and time_lbl:
		var s := int(ceilf(net.left()))
		time_lbl.text = "%02d:%02d" % [s / 60, s % 60]
		var n: int = net.count()
		count_lbl.text = "%d JOGADOR%s" % [n, "" if n == 1 else "ES"]
	if stick_ui:
		stick_ui.queue_redraw()

## outros jogadores na ilha (da mesma sala): aparecem andando com a roupa deles e o nome em cima
func _avatars(dt: float) -> void:
	var want := {}
	for id in net.visible_ids():
		want[id] = true
	for id in avatars.keys():
		if not want.has(id):
			(avatars[id].model as Node3D).queue_free()
			(avatars[id].tag as Node3D).queue_free()
			avatars.erase(id)
	for id in want:
		var st: Dictionary = net.players[id].st
		if not st.has("x"):
			continue
		var e: Dictionary = avatars.get(id, {})
		var look := "%s|%s|%s|%s" % [st.get("c", "m"), st.get("o", ""), st.get("pa", ""), st.get("sh", "")]
		if e.is_empty() or String(e.look) != look:
			if not e.is_empty():
				(e.model as Node3D).queue_free()
				(e.tag as Node3D).queue_free()
			var ch := String(st.get("c", "m"))
			var m := DZChar.make(ch if ch in DZChar.KINDS else "m")
			add_child(m)
			var OF = load("res://scripts/outfit.gd")
			OF.apply(m, String(st.get("o", "")))
			OF.apply_pants(m, String(st.get("pa", "")))
			OF.apply_shoes(m, String(st.get("sh", "")))
			var tag := Label3D.new()
			tag.font = Game.font_body
			tag.font_size = 40
			tag.pixel_size = 0.005
			tag.outline_size = 8
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			add_child(tag)
			var p := Vector3(float(st.x), float(st.y), float(st.z))
			e = {"model": m, "ap": m.get_node_or_null("DZAnim"), "tag": tag, "pos": p, "rot": float(st.get("r", 0)), "anim": "", "look": look}
			avatars[id] = e
		var tp := Vector3(float(st.x), float(st.y), float(st.z))
		e.pos = (e.pos as Vector3).lerp(tp, minf(1.0, dt * 10.0))
		e.rot = lerp_angle(float(e.rot), float(st.get("r", 0)), minf(1.0, dt * 10.0))
		(e.model as Node3D).global_position = e.pos
		(e.model as Node3D).rotation.y = float(e.rot)
		var tag: Label3D = e.tag
		tag.text = String(st.get("n", "Jogador")).substr(0, 18)
		# parceiro de equipe em azul, os outros em branco
		tag.modulate = Color(0.4, 0.85, 1.0) if String(st.get("L", "")) == net.lead else Color(1, 1, 1)
		tag.global_position = (e.pos as Vector3) + Vector3(0, 2.1, 0)
		var an := String(st.get("a", "Idle"))
		if an != String(e.anim) and e.ap and (e.ap as AnimationPlayer).has_animation(an):
			e.anim = an
			(e.ap as AnimationPlayer).play(an, 0.2)

# ---------------- tela ----------------
func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	# relógio em cima (placa escura com pontas vermelhas)
	var top := Control.new()
	top.anchor_left = 0.5
	top.anchor_right = 0.5
	top.offset_left = -230
	top.offset_right = 230
	top.offset_top = 8
	top.offset_bottom = 112
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.draw.connect(func():
		var w := top.size.x
		var poly := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w - 34, 92), Vector2(34, 92)])
		top.draw_colored_polygon(poly, Color(0.06, 0.08, 0.11, 0.9))
		top.draw_polyline(PackedVector2Array([Vector2(0, 0), Vector2(34, 92), Vector2(w - 34, 92), Vector2(w, 0)]), Color(0.3, 0.35, 0.42), 2.0)
		top.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(22, 0), Vector2(46, 64), Vector2(34, 92)]), RED)
		top.draw_colored_polygon(PackedVector2Array([Vector2(w, 0), Vector2(w - 22, 0), Vector2(w - 46, 64), Vector2(w - 34, 92)]), RED))
	root.add_child(top)
	var t1 := DZUI.label(top, "A PARTIDA VAI COMEÇAR EM:", Vector2(0, 8), 20, Color(0.93, 0.95, 0.97), false, true)
	t1.size = Vector2(460, 28)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_lbl = DZUI.label(top, "00:25", Vector2(0, 30), 50, DZUI.YEL, true)
	time_lbl.size = Vector2(460, 60)
	time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_lbl = DZUI.label(root, "", Vector2(0, 0), 15, Color(0.85, 0.9, 0.95), false, true)
	count_lbl.anchor_left = 0.5
	count_lbl.anchor_right = 0.5
	count_lbl.offset_left = -120
	count_lbl.offset_right = 120
	count_lbl.offset_top = 112
	count_lbl.offset_bottom = 134
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# sair (volta ao lobby)
	var back := DZUI.panel(root, Vector2(18, 16), Vector2(54, 54), Color(0.04, 0.06, 0.09, 0.62), 10)
	DZUI.icon(back, "back", Vector2(11, 11), 32)
	DZUI.hit(back, _leave)
	# analógico desenhado onde o dedo encostou
	stick_ui = Control.new()
	stick_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	stick_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick_ui.draw.connect(func():
		if _touch_move == -2:
			return
		stick_ui.draw_circle(_stick_c, 92.0, Color(1, 1, 1, 0.12))
		stick_ui.draw_arc(_stick_c, 92.0, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
		stick_ui.draw_circle(_stick_c + (_stick_p - _stick_c).limit_length(92.0), 38.0, Color(1, 1, 1, 0.55)))
	root.add_child(stick_ui)
	root.move_child(stick_ui, 0)

func _input(ev: InputEvent) -> void:
	var vw := get_viewport().get_visible_rect().size.x
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			if t.position.x < vw * 0.45 and _touch_move == -2:
				_touch_move = t.index
				_stick_c = t.position
				_stick_p = t.position
			elif t.position.x >= vw * 0.45 and _touch_look == -2:
				_touch_look = t.index
				_look_last = t.position
		else:
			if t.index == _touch_move:
				_touch_move = -2
				move = Vector2.ZERO
			if t.index == _touch_look:
				_touch_look = -2
	elif ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		if d.index == _touch_move:
			_stick_p = d.position
			var v := (_stick_p - _stick_c) / 92.0
			move = Vector2(v.x, -v.y).limit_length(1.0)
		elif d.index == _touch_look:
			var dl := d.position - _look_last
			_look_last = d.position
			_turn(dl)
	elif ev is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_turn((ev as InputEventMouseMotion).relative)

func _turn(dl: Vector2) -> void:
	var k := 0.0045 * float(Game.settings.get("sens", 70)) / 70.0
	cam_yaw -= dl.x * k
	cam_pitch = clampf(cam_pitch - dl.y * k, -0.9, 0.35)

# ---------------- sair / começar ----------------
func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	if net:
		net.stop()
	Game.sel.erase("match")
	Game.go_lobby()

func _go(info: Dictionary) -> void:
	if _leaving:
		return
	_leaving = true
	Game.sel["match"] = info
	Game.sel["island_done"] = true
	if net:
		net.linger()            # quem montou a partida ainda repete o aviso por um instante
	get_tree().change_scene_to_file("res://scenes/Loading.tscn")

func _exit_tree() -> void:
	if rmq:
		rmq.close()
