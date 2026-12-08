## Gera a ILHA DE ESPERA pronta em res://assets/ilha/ilha.scn (tudo feito aqui em código, nada baixado).
## Rodar de dentro da pasta godot/:   godot --headless --path . -s tools/build_ilha.gd
## O jogo só carrega a cena pronta (espera.gd): terreno, mar e lagoa, morro com cachoeira, pedras, coqueiros,
## árvores, capim e flores, e as construções (ilha_obras.gd). Também grava um mapa de cima (para conferir)
## no caminho passado em --mapa=ARQUIVO.png.
extends SceneTree

const GEO := preload("res://tools/ilha_geo.gd")
const TEX := "res://assets/ilha/tex/"
const DIR := "res://assets/ilha/"
const OUT := "res://assets/ilha/ilha.scn"
const PLAZA_Y := 2.0
const HALF := 128                  # mapas de profundidade e de chão: 256 x 256 m (1 pixel = 1 m)
const TR := 112                    # terreno: de -112 a 112 m (1 m entre pontos)
const NG := TR * 2 + 1
const HILL := Vector2(-4, -66)     # topo do morro
const LH := Vector2(66, -33)       # farol
const LAGOA := Vector2(-3, -40)    # lagoa ao pé da cachoeira
const FALL := Vector2(-3, -49.4)   # beirada de onde a água cai
const SEA_WALL := 101.0            # parede invisível no mar (ninguém nada para longe)

var geo
var isle: Node3D
var nz_land := FastNoiseLite.new()
var nz_det := FastNoiseLite.new()
var nz_patch := FastNoiseLite.new()
var H := PackedFloat32Array()      # altura do chão em cada ponto da grade
var S := PackedColorArray()        # peso de areia/grama/rocha/terra em cada ponto da grade
var PW := PackedFloat32Array()     # quanto cada ponto é caminho
var EX := PackedByteArray()        # 1 = não nasce planta (obras, pedras, árvores)
var paths: Array = []              # [{p: PackedVector2Array, w: float}]
var flats: Array = []              # [{a, b, r, blend, y}] lugares aplainados
var ramps: Array = []              # [{p, y, w, blend}] trilhas cortadas no chão (altura em cada ponto)
var holes: Array = []              # [Vector3(x, z, r)]: o terreno não é desenhado embaixo (piso por cima)
var excl: Array = []               # [Vector3(x, z, r)]: não nasce planta
var rocks: Array = []              # pedras: {xf: Transform3D, v: int, r: float}
var terr_mat: ShaderMaterial       # material do chão (a ilhota da placa usa o mesmo)
var palm_meshes: Array = []        # malhas dos dois coqueiros (a ilhota da placa usa as mesmas)
var kind_img: Image
var mats := {}
var bodies := {}                   # tipo de chão -> StaticBody3D
var nodes := {}                    # região -> Node3D
var stats := {}

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	isle = Node3D.new()
	isle.name = "Ilha"
	geo = GEO.new()
	_noise()
	_layout()
	_heights()
	print("alturas ", Time.get_ticks_msec() - t0, " ms")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--alturas="):          # grade de alturas (float32, NG x NG) para conferir lugares
			var f := FileAccess.open(a.substr(10), FileAccess.WRITE)
			f.store_buffer(H.to_byte_array())
			f.close()
			quit()
			return
	_materials()
	kind_img = Image.create(HALF * 2, HALF * 2, false, Image.FORMAT_L8)
	var ob = load("res://tools/ilha_obras.gd").new()
	ob.plan(self)                    # as obras marcam onde ficam (buracos no terreno, sem planta, chão)
	_splats()
	print("mistura do chão ", Time.get_ticks_msec() - t0, " ms")
	_terrain()
	print("terreno ", Time.get_ticks_msec() - t0, " ms")
	_rocks()
	_sea()
	_waterfall()
	ob.build(self)
	_palms()
	_trees()
	_bushes()
	_grass()
	_far()
	load("res://tools/ilha_placa.gd").new().build(self)      # ilhota com a placa, só aparece na luneta
	_commit()
	_save()
	print("pronto em ", Time.get_ticks_msec() - t0, " ms  ", stats)
	quit()

# ---------------------------------------------------------------- ruído e desenho geral
func _noise() -> void:
	nz_land.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz_land.frequency = 0.022
	nz_land.fractal_octaves = 3
	nz_land.seed = 11
	nz_det.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz_det.frequency = 0.09
	nz_det.fractal_octaves = 2
	nz_det.seed = 23
	nz_patch.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz_patch.frequency = 0.045
	nz_patch.fractal_octaves = 2
	nz_patch.seed = 37

func _layout() -> void:
	# lugares planos: praça + palco, área de diversão, campo do balão, alto do farol
	flats.append({"a": Vector2(0, 0), "b": Vector2(0, -6), "r": 18.0, "blend": 8.0, "y": PLAZA_Y})
	flats.append({"a": Vector2(-42, -2), "b": Vector2(-42, -2), "r": 13.0, "blend": 7.0, "y": 2.2})
	flats.append({"a": Vector2(44, 12), "b": Vector2(44, 12), "r": 9.0, "blend": 6.0, "y": 2.3})
	flats.append({"a": LH, "b": LH + Vector2(0, 5), "r": 7.5, "blend": 4.0, "y": 7.0})
	# caminhos de terra batida (os da praça começam lá dentro: o piso de pedra cobre o começo)
	paths.append({"p": PackedVector2Array([Vector2(8, -5), Vector2(28, -14), Vector2(44, -22), Vector2(55, -28), Vector2(61, -31)]), "w": 1.6})
	paths.append({"p": PackedVector2Array([Vector2(5, 8), Vector2(9, 13), Vector2(16, 30), Vector2(21, 46), Vector2(24, 58)]), "w": 1.6})
	paths.append({"p": PackedVector2Array([Vector2(-5, 8), Vector2(-9, 13), Vector2(-18, 28), Vector2(-27, 40), Vector2(-33, 47)]), "w": 1.6})
	paths.append({"p": PackedVector2Array([Vector2(-10, -2), Vector2(-24, -3), Vector2(-31, -3)]), "w": 1.6})
	paths.append({"p": PackedVector2Array([Vector2(-40, -12), Vector2(-40, -26), Vector2(-40.5, -37)]), "w": 1.3})
	paths.append({"p": PackedVector2Array([Vector2(10, 1.5), Vector2(28, 8), Vector2(37, 10)]), "w": 1.4})
	paths.append({"p": PackedVector2Array([Vector2(-8.5, -10.5), Vector2(-11, -16), Vector2(-13, -23), Vector2(-11, -28)]), "w": 1.2})
	paths.append({"p": PackedVector2Array([Vector2(8.5, -10.5), Vector2(11, -16), Vector2(13, -23), Vector2(10, -28)]), "w": 1.2})
	# trilha do morro: sai do caminho do farol, sobe pelo lado leste e chega no alto da cachoeira (rampa no chão)
	var tr := PackedVector2Array([Vector2(37, -25), Vector2(40, -36), Vector2(40.5, -46), Vector2(35, -55.5), Vector2(27.5, -62), Vector2(18.5, -63.5), Vector2(10, -59), Vector2(4.5, -55)])
	paths.append({"p": tr, "w": 1.3})
	ramps.append({"p": tr, "y": PackedFloat32Array([2.6, 2.4, 3.6, 8.0, 12.4, 16.2, 16.9, 16.6]), "w": 1.5, "blend": 3.4})

# ---------------------------------------------------------------- o chão
func coast_r(a: float) -> float:
	var r := 78.0 + 5.0 * sin(3.0 * a + 0.4) + 3.0 * sin(5.0 * a + 1.3) + 1.8 * sin(11.0 * a + 0.2)
	r += 9.0 * _bump(a, 1.1, 0.2)        # ponta do farol
	r -= 7.0 * _bump(a, PI, 0.55)        # baía da praia grande (sul)
	r += 5.0 * _bump(a, 0.0, 0.55)       # morro (norte)
	return r

## smoothstep que aceita as bordas em qualquer ordem (a do Godot devolve 1 se "de" > "até")
static func ss(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func _bump(a: float, c: float, w: float) -> float:
	var d := angle_difference(a, c)
	return exp(-(d * d) / (w * w))

## distância do ponto até a linha (caminho, canal)
static func seg_dist(p: Vector2, pts: PackedVector2Array) -> float:
	var best := 1e9
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var ab := b - a
		var l2 := ab.length_squared()
		var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0) if l2 > 0.000001 else 0.0
		best = minf(best, p.distance_to(a + ab * t))
	return best

func coast_s(x: float, z: float) -> float:
	return sqrt(x * x + z * z) - coast_r(atan2(x, -z))

func _hill(x: float, z: float) -> float:
	var dx := (x - HILL.x) / (70.0 if x > HILL.x else 40.0)
	var dz := (z - HILL.y) / (34.0 if z > HILL.y else 24.0)
	var e := sqrt(dx * dx + dz * dz)
	var hh := 13.0 * ss(1.0, 0.5, e) + 6.0 * ss(0.62, 0.0, e)
	hh *= 1.0 + 0.1 * nz_det.get_noise_2d(x, z)
	# paredão (sul) da cachoeira: a encosta cai de uma vez; dos lados ela desce aos poucos
	var zc := -49.0 - 0.012 * (x + 3.0) * (x + 3.0)
	var wcut := lerpf(2.2, 20.0, ss(14.0, 28.0, absf(x + 3.0)))
	return hh * (1.0 - ss(zc - 0.6, zc + wcut, z))

func _headland(x: float, z: float) -> float:
	var d := Vector2(x, z).distance_to(LH)
	return 4.6 * ss(16.0, 7.0, d) + 1.4 * ss(24.0, 12.0, d)

const CANAL := [Vector2(-17, -42), Vector2(-30, -45.5), Vector2(-44, -46.5), Vector2(-58, -48.5), Vector2(-75, -52), Vector2(-100, -57)]

## altura do chão (sem cache): mar em volta, praia, grama ondulando, morro, promontório, lagoa, canal, riacho
func h_raw(x: float, z: float) -> float:
	var s := coast_s(x, z)
	var und := nz_land.get_noise_2d(x, z)
	var h: float
	if s >= 0.0:
		h = -0.15 - 0.12 * minf(s, 8.0) - 5.4 * ss(8.0, 34.0, s)
	else:
		var u := -s
		h = 1.25 * ss(0.0, 13.0, u) + (0.75 + 0.6 * und) * ss(10.0, 26.0, u)
	var land := 1.0 - ss(-4.0, 7.0, s)
	h += _hill(x, z) * land
	h += _headland(x, z) * (1.0 - ss(-2.0, 10.0, s))
	for f in flats:
		var d := seg_dist(Vector2(x, z), PackedVector2Array([f.a, f.b]))
		var k := 1.0 - ss(float(f.r), float(f.r) + float(f.blend), d)
		h = lerpf(h, float(f.y), k)
	for r in ramps:
		var q := _ramp_at(Vector2(x, z), r)
		if q.x < float(r.w) + float(r.blend):
			h = lerpf(h, q.y, 1.0 - ss(float(r.w), float(r.w) + float(r.blend), q.x))
	# riacho no alto do morro: sai de baixo das pedras da nascente e desce num leito cavado até a beirada da
	# cachoeira (a água fica sempre dentro do leito, sem boiar por cima da grama)
	var cd := seg_dist(Vector2(x, z), PackedVector2Array([Vector2(-3, -59.3), Vector2(-3, -49.2)]))
	if cd < 3.6 and z < -48.5:
		var bed := stream_y(z) - 0.22 + 0.9 * ss(1.0, 2.6, cd)
		h = minf(h, lerpf(h, bed, (1.0 - ss(2.6, 3.6, cd)) * ss(-60.3, -59.3, z)))
	# lagoa (mesmo nível do mar) e o poço fundo onde a água cai
	var e := sqrt(pow((x - LAGOA.x) / 19.0, 2.0) + pow((z - LAGOA.y) / 11.0, 2.0))
	var lg := lerpf(-3.0, 0.25, ss(0.3, 1.0, e)) if e < 1.0 else 0.25 + (e - 1.0) * 9.0
	var pd := Vector2(x, z).distance_to(Vector2(FALL.x, FALL.y + 2.5))
	lg = minf(lg, -3.8 + pd * 0.55)
	var zc := -49.0 - 0.012 * (x + 3.0) * (x + 3.0)
	if z > zc - 0.4:                # atrás do paredão é o morro (a lagoa e o poço não cavam ali)
		h = minf(h, lg + nz_det.get_noise_2d(x * 2.0, z * 2.0) * 0.15)
	# canal da lagoa até o mar (dá para nadar; a ponte passa por cima)
	var chd := seg_dist(Vector2(x, z), PackedVector2Array(CANAL))
	var cut := -2.0 + maxf(0.0, chd - 2.8) * 0.75
	cut += maxf(0.0, zc + 1.0 - z) * 6.0 * ss(-30.0, -18.0, x)     # não come o paredão da cachoeira
	h = minf(h, cut)
	return h

## altura da água do riacho do alto do morro (desce da nascente, embaixo das pedras, até a beirada da cachoeira)
static func stream_y(z: float) -> float:
	return 18.45 - 0.2685 * (z + 59.0)

## distância até a trilha (x) e a altura dela no ponto mais perto (y)
func _ramp_at(p: Vector2, r: Dictionary) -> Vector2:
	var pts: PackedVector2Array = r.p
	var ys: PackedFloat32Array = r.y
	var best := Vector2(1e9, 0.0)
	for i in pts.size() - 1:
		var a := pts[i]
		var ab := pts[i + 1] - a
		var l2 := ab.length_squared()
		var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0) if l2 > 0.000001 else 0.0
		var d := p.distance_to(a + ab * t)
		if d < best.x:
			best = Vector2(d, lerpf(ys[i], ys[i + 1], t))
	return best

func _heights() -> void:
	H.resize(NG * NG)
	EX.resize(NG * NG)
	EX.fill(0)
	for j in NG:
		for i in NG:
			H[j * NG + i] = h_raw(i - TR, j - TR)

func _splats() -> void:
	S.resize(NG * NG)
	PW.resize(NG * NG)
	for j in NG:
		for i in NG:
			var x := float(i - TR)
			var z := float(j - TR)
			var pw := path_w(x, z) if absf(x) < 100.0 and absf(z) < 100.0 else 0.0
			PW[j * NG + i] = pw
			S[j * NG + i] = splat_raw(x, z, pw)

## bilinear numa grade (cache)
func _bil(x: float, z: float) -> Vector4:
	var fx := clampf(x + TR, 0.0, NG - 1.001)
	var fz := clampf(z + TR, 0.0, NG - 1.001)
	var i := int(fx)
	var j := int(fz)
	return Vector4(fx - i, fz - j, i, j)

func splat(x: float, z: float) -> Color:
	var q := _bil(x, z)
	var i := int(q.z)
	var j := int(q.w)
	var a := S[j * NG + i].lerp(S[j * NG + i + 1], q.x)
	var b := S[(j + 1) * NG + i].lerp(S[(j + 1) * NG + i + 1], q.x)
	return a.lerp(b, q.y)

func pathw(x: float, z: float) -> float:
	var q := _bil(x, z)
	var i := int(q.z)
	var j := int(q.w)
	return lerpf(lerpf(PW[j * NG + i], PW[j * NG + i + 1], q.x), lerpf(PW[(j + 1) * NG + i], PW[(j + 1) * NG + i + 1], q.x), q.y)

## marca um círculo onde não nasce planta
func add_excl(x: float, z: float, r: float) -> void:
	excl.append(Vector3(x, z, r))
	for j in range(int(floor(z - r)), int(ceil(z + r)) + 1):
		for i in range(int(floor(x - r)), int(ceil(x + r)) + 1):
			if absf(i) <= TR and absf(j) <= TR and Vector2(i - x, j - z).length() <= r + 0.5:
				EX[(j + TR) * NG + i + TR] = 1

## altura do chão em (x, z) (da grade, igual à colisão)
func ground(x: float, z: float) -> float:
	var fx := clampf(x + TR, 0.0, NG - 1.001)
	var fz := clampf(z + TR, 0.0, NG - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var a := H[j * NG + i]
	var b := H[j * NG + i + 1]
	var c := H[(j + 1) * NG + i]
	var d := H[(j + 1) * NG + i + 1]
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), v)

func normal_at(x: float, z: float) -> Vector3:
	var hl := ground(x - 1.0, z)
	var hr := ground(x + 1.0, z)
	var hd := ground(x, z - 1.0)
	var hu := ground(x, z + 1.0)
	return Vector3(hl - hr, 2.0, hd - hu).normalized()

func path_w(x: float, z: float) -> float:
	var best := 0.0
	var wob := 0.0
	var first := true
	for p in paths:
		if not p.has("box"):
			var bx := Rect2((p.p as PackedVector2Array)[0], Vector2.ZERO)
			for q in p.p:
				bx = bx.expand(q)
			p["box"] = bx.grow(float(p.w) + 2.0)
		if not (p.box as Rect2).has_point(Vector2(x, z)):
			continue
		if first:
			wob = nz_det.get_noise_2d(x * 1.7, z * 1.7) * 0.35
			first = false
		var d := seg_dist(Vector2(x, z), p.p)
		best = maxf(best, 1.0 - ss(float(p.w) * 0.55 + wob, float(p.w) + 0.6 + wob, d))
	return best

## peso de areia, grama, rocha e terra num ponto (r, g, b, a)
func splat_raw(x: float, z: float, pw: float) -> Color:
	var h := ground(x, z)
	var n := normal_at(x, z)
	var pt := nz_patch.get_noise_2d(x, z)
	var rock := ss(0.83, 0.64, n.y)
	# pedra aparecendo no alto do morro e no promontório do farol
	var top := ss(9.0, 13.0, h) * ss(0.15, 0.45, pt + nz_det.get_noise_2d(x, z) * 0.4)
	var hd := Vector2(x, z).distance_to(LH)
	var head := ss(15.0, 9.0, hd) * ss(-0.1, 0.35, pt + nz_det.get_noise_2d(x * 1.3, z * 1.3) * 0.5) * (1.0 - ss(6.5, 5.5, hd))
	rock = maxf(rock, maxf(top, head))
	var sand := ss(1.75, 1.05, h + pt * 0.25)
	var dirt := pw
	# terra gasta aqui e ali na grama
	dirt = maxf(dirt, ss(0.62, 0.8, nz_patch.get_noise_2d(x * 2.3 + 40.0, z * 2.3)) * 0.8 * (1.0 - sand))
	var c := Color(0, 0, 0, 0)
	c.b = rock
	var rest := 1.0 - rock
	c.a = dirt * rest
	rest *= 1.0 - dirt
	c.r = sand * rest
	c.g = (1.0 - sand) * rest
	return c

## região (cada uma vira um nó: a câmera descarta o que não está vendo)
static func region(x: float, z: float) -> String:
	return "r%d%d" % [clampi(int(floor((x + 120.0) / 80.0)), 0, 2), clampi(int(floor((z + 120.0) / 80.0)), 0, 2)]

func paint_kind(x: float, z: float, r: float, code: int) -> void:
	for j in range(int(z - r) - 1, int(z + r) + 2):
		for i in range(int(x - r) - 1, int(x + r) + 2):
			if Vector2(i + 0.5 - x, j + 0.5 - z).length() <= r:
				var px := i + HALF
				var pz := j + HALF
				if px >= 0 and pz >= 0 and px < HALF * 2 and pz < HALF * 2:
					kind_img.set_pixel(px, pz, Color8(code, code, code))

# ---------------------------------------------------------------- materiais
func tex(n: String) -> Texture2D:
	return load(TEX + n)

func _std(name: String, c: String, nmap: String, rough: float, extra := {}) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = name
	if c != "":
		m.albedo_texture = tex(c)
	if nmap != "":
		m.normal_enabled = true
		m.normal_texture = tex(nmap)
		m.normal_scale = float(extra.get("ns", 1.0))
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.metallic = float(extra.get("metal", 0.0))
	m.metallic_specular = float(extra.get("spec", 0.5))
	if extra.get("cull", true) == false:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if extra.get("unshaded", false):
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if extra.has("emit"):
		m.emission_enabled = true
		m.emission = extra.emit
		m.emission_energy_multiplier = float(extra.get("emit_e", 1.0))
	if extra.has("alpha"):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
	return m

func _shader(path: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func _materials() -> void:
	mats["pedra"] = _std("pedra", "pedra_c.jpg", "pedra_n.png", 0.86)
	mats["reboco"] = _std("reboco", "reboco_c.jpg", "reboco_n.png", 0.9)
	mats["madeira"] = _std("madeira", "madeira_c.jpg", "madeira_n.png", 0.78)
	mats["palha"] = _std("palha", "palha_c.jpg", "palha_n.png", 0.95, {"cull": false})
	mats["telha"] = _std("telha", "telha_c.jpg", "telha_n.png", 0.8)
	mats["tecido"] = _std("tecido", "tecido_c.jpg", "tecido_n.png", 0.95, {"cull": false})
	mats["vime"] = _std("vime", "vime_c.jpg", "vime_n.png", 0.9)
	mats["areia"] = _std("areia", "areia_c.jpg", "areia_n.png", 0.95)
	mats["tronco"] = _std("tronco", "coqueiro_c.jpg", "coqueiro_n.png", 0.9)
	mats["pintado"] = _std("pintado", "reboco_c.jpg", "", 0.45, {"spec": 0.6})
	mats["metal"] = _std("metal", "", "", 0.38, {"metal": 0.75})
	mats["luz"] = _std("luz", "", "", 1.0, {"unshaded": true})
	mats["vidro"] = _std("vidro", "", "", 0.06, {"metal": 0.6, "spec": 0.9})
	mats["rede"] = _std("rede", "rede_c.png", "", 0.9, {"cull": false, "alpha": true})
	mats["rocha"] = _shader(DIR + "rocha.gdshader", {"t_rock": tex("rocha_c.jpg"), "n_rock": tex("rocha_n.png"), "t_moss": tex("grama_c.jpg"), "tint": Color(0.74, 0.69, 0.62)})
	mats["folha"] = _shader(DIR + "folhagem.gdshader", {"tex": tex("folha_coqueiro_c.png"), "sway": 0.2, "freq": 1.25, "cut": 0.4, "up_bias": 0.22, "back": 0.3, "tint": Color(0.78, 0.84, 0.6)})
	mats["capim"] = _shader(DIR + "folhagem.gdshader", {"tex": tex("capim_c.png"), "sway": 0.1, "freq": 2.1, "cut": 0.38, "up_bias": 0.7, "fade_far": 46.0, "back": 0.25, "tint": Color(0.84, 0.88, 0.66)})
	mats["flores"] = _shader(DIR + "folhagem.gdshader", {"tex": tex("flores_c.png"), "sway": 0.06, "freq": 2.4, "cut": 0.4, "up_bias": 0.5, "fade_far": 40.0, "atlas": true, "back": 0.15})
	mats["moita"] = _shader(DIR + "folhagem.gdshader", {"tex": load("res://assets/props/arvore/folhas.png"), "sway": 0.06, "freq": 1.5, "cut": 0.45, "up_bias": 0.45, "back": 0.3})
	mats["fogo"] = _shader(DIR + "fogo.gdshader", {"t_noise": tex("espuma_c.png")})
	var vt := _std("vidro_t", "", "", 0.05, {"metal": 0.2, "spec": 0.9})
	vt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vt.albedo_color = Color(0.8, 0.9, 0.95, 0.22)
	mats["vidro_t"] = vt
	mats["buganvilia"] = _shader(DIR + "folhagem.gdshader", {"tex": tex("flores_c.png"), "sway": 0.05, "freq": 1.8, "cut": 0.4, "up_bias": 0.4, "back": 0.2, "tint": Color(1.0, 0.38, 0.72)})
	mats["flores_fixas"] = _shader(DIR + "folhagem.gdshader", {"tex": tex("flores_c.png"), "sway": 0.06, "freq": 2.4, "cut": 0.4, "up_bias": 0.5, "back": 0.15})
	mats["facho"] = _shader(DIR + "facho.gdshader", {})
	mats["gaivota"] = _shader(DIR + "gaivota.gdshader", {})

# ---------------------------------------------------------------- terreno
func _terrain() -> void:
	var sh := load(DIR + "terreno.gdshader")
	var tm := ShaderMaterial.new()
	tm.shader = sh
	terr_mat = tm
	for k in ["sand:areia", "grass:grama", "rock:rocha", "dirt:terra"]:
		var p: PackedStringArray = k.split(":")
		tm.set_shader_parameter("t_" + p[0], tex(p[1] + "_c.jpg"))
		tm.set_shader_parameter("n_" + p[0], tex(p[1] + "_n.png"))
	var node := Node3D.new()
	node.name = "Terreno"
	isle.add_child(node)
	# 9 pedaços (3 x 3), só onde o chão não é fundo demais (o mar opaco esconde o resto)
	var verts := 0
	for cz in 3:
		for cx in 3:
			var x0 := -TR + cx * 75
			var x1 := mini(TR, x0 + 75)
			var z0 := -TR + cz * 75
			var z1 := mini(TR, z0 + 75)
			var V := PackedVector3Array()
			var N := PackedVector3Array()
			var C := PackedColorArray()
			var I := PackedInt32Array()
			var idx := {}
			for j in range(z0, z1):
				for i in range(x0, x1):
					var hs: Array[float] = [H[(j + TR) * NG + i + TR], H[(j + TR) * NG + i + 1 + TR], H[(j + 1 + TR) * NG + i + TR], H[(j + 1 + TR) * NG + i + 1 + TR]]
					if maxf(maxf(hs[0], hs[1]), maxf(hs[2], hs[3])) < -7.5:
						continue
					var cc := Vector2(i + 0.5, j + 0.5)
					var hole := false
					for ho in holes:
						if cc.distance_to(Vector2(ho.x, ho.y)) < float(ho.z) - 0.75:
							hole = true
							break
					if hole:
						continue
					var q: Array[int] = []
					for k in 4:
						var gi := i + (k & 1)
						var gj := j + (k >> 1)
						var key := gj * 1000 + gi
						if not idx.has(key):
							idx[key] = V.size()
							var hh := H[(gj + TR) * NG + gi + TR]
							V.append(Vector3(gi, hh, gj))
							N.append(normal_at(gi, gj))
							C.append(S[(gj + TR) * NG + gi + TR])
						q.append(idx[key])
					# frente = horário visto de cima
					I.append_array([q[0], q[1], q[3], q[0], q[3], q[2]])
			if I.is_empty():
				continue
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = V
			arr[Mesh.ARRAY_NORMAL] = N
			arr[Mesh.ARRAY_COLOR] = C
			arr[Mesh.ARRAY_INDEX] = I
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(0, tm)
			var mi := MeshInstance3D.new()
			mi.name = "Chao%d%d" % [cx, cz]
			mi.mesh = am
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mi)
			verts += V.size()
	stats["terreno_v"] = verts
	# colisão: grade de alturas (1 m)
	var body := StaticBody3D.new()
	body.name = "ChaoColisao"
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = NG
	hm.map_depth = NG
	hm.map_data = H
	cs.shape = hm
	body.add_child(cs)
	node.add_child(body)
	# tipo de chão (som dos passos) por metro: pinta o que as obras não marcaram
	for j in HALF * 2:
		for i in HALF * 2:
			if kind_img.get_pixel(i, j).r8 != 0:
				continue
			var x := i - HALF + 0.5
			var z := j - HALF + 0.5
			var s := splat(x, z) if absf(x) < TR - 1 and absf(z) < TR - 1 else Color(1, 0, 0, 0)
			var code := 6
			if s.b > 0.5:
				code = 1
			elif s.a > 0.5:
				code = 9
			elif s.r > s.g:
				code = 11
			kind_img.set_pixel(i, j, Color8(code, code, code))
	body.set_meta("piso", "mapa")
	body.set_meta("kind", kind_img)

# ---------------------------------------------------------------- pedras e rochedos
var _rock_src: Array = []           # variações: {v: Array[Vector3], f: Array}

func _rock_shapes() -> void:
	var ico := GEO.icosphere(2)
	for k in 5:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 1.1
		n.fractal_octaves = 3
		n.seed = 100 + k
		var n2 := FastNoiseLite.new()
		n2.noise_type = FastNoiseLite.TYPE_CELLULAR
		n2.frequency = 1.6
		n2.seed = 200 + k
		var V: Array = []
		for p in ico.v:
			var q: Vector3 = p
			var d := 1.0 + 0.3 * n.get_noise_3dv(q * 1.3) - 0.14 * absf(n2.get_noise_3dv(q))
			var w := q * d
			# achata a base (assenta no chão) e corta faces retas (rocha partida)
			if w.y < -0.35:
				w.y = -0.35 + (w.y + 0.35) * 0.25
			for c in 4:
				var cut := Vector3(sin(k * 1.7 + c * 2.1), 0.25 + 0.5 * sin(c * 1.3 + k), cos(k * 2.3 + c * 1.6)).normalized()
				var over := w.dot(cut) - (0.5 + 0.06 * c)
				if over > 0.0:
					w -= cut * over * 0.85
			V.append(w)
		_rock_src.append({"v": V, "f": ico.f})

## põe uma pedra: posição do pé, tamanho (x, y, z), giro; afundada um pouco no chão
func rock(pos: Vector3, size: Vector3, yaw: float, tilt := 0.0, var_i := -1) -> void:
	if _rock_src.is_empty():
		_rock_shapes()
	var vi := var_i if var_i >= 0 else (rocks.size() * 7 + 3) % _rock_src.size()
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	var xf := Transform3D(b * Basis.from_scale(size), pos)
	rocks.append({"xf": xf, "v": vi, "r": maxf(size.x, size.z)})
	add_excl(pos.x, pos.z, maxf(size.x, size.z) * 1.1)

func _rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# cachoeira: o paredão é a própria rocha do terreno; nele só blocos meio enterrados (quebram a parede
	# lisa sem virar um monte de pedras), pedras no pé meio dentro d'água e duas pequenas na beirada da queda
	for d in [[-5.6, 2.5, 1.6], [-7.5, 7.0, 2.0], [-6.2, 11.8, 1.5], [-10.5, 3.6, 2.2], [-11.5, 9.8, 2.0],
			[-14.5, 6.2, 2.2], [-15.5, 12.0, 1.6], [-18.0, 4.0, 1.9],
			[5.0, 2.6, 1.6], [6.6, 7.4, 2.0], [9.8, 3.8, 2.2], [10.8, 10.4, 1.9], [13.8, 6.6, 2.1], [16.8, 6.0, 1.8], [17.6, 10.6, 1.7]]:
		var x: float = FALL.x + float(d[0])
		var zw := -49.4 - 0.012 * (x + 3.0) * (x + 3.0)
		var s: float = d[2]
		rock(Vector3(x, float(d[1]), zw - s * 0.3), Vector3(s * 1.15, s * 0.8, s * 0.7), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.15, 0.15))
	for d in [[-7.0, 1.3], [-12.5, 1.5], [5.5, 1.2], [11.5, 1.5], [-17.0, 1.1], [15.0, 1.2]]:
		var x: float = FALL.x + float(d[0])
		var s: float = d[1]
		var z := -49.4 - 0.012 * (x + 3.0) * (x + 3.0) + 1.0 + s * 0.5
		rock(Vector3(x, ground(x, z) - s * 0.25, z), Vector3(s * 1.3, s, s * 1.1), rng.randf() * TAU, 0.1)
	for d in [[-3.0, 0.9, 0.4], [3.0, 0.8, 1.7]]:
		var x: float = FALL.x + float(d[0])
		var s: float = d[1]
		if _blocked(x, FALL.y - 0.9, s):
			continue
		rock(Vector3(x, ground(x, FALL.y - 1.2) + s * 0.1, FALL.y - 0.9), Vector3(s * 1.2, s, s * 1.3), float(d[2]))
	# nascente: uma pedra grande deitada por cima do começo do riacho (a água sai do buraco escuro embaixo
	# dela), duas nas margens fechando os lados, uma pequena em cima e pedrinhas dentro d'água mais abaixo
	rock(Vector3(FALL.x - 0.1, stream_y(-59.0) + 0.95, -59.0), Vector3(2.4, 1.05, 1.45), 0.12, -0.1, 2)
	rock(Vector3(FALL.x - 2.7, ground(FALL.x - 2.7, -57.8) + 0.05, -57.8), Vector3(1.3, 1.0, 1.15), 2.2, 0.0, 0)
	rock(Vector3(FALL.x + 2.5, ground(FALL.x + 2.5, -57.5), -57.5), Vector3(1.2, 0.9, 1.25), 0.9, 0.0, 3)
	rock(Vector3(FALL.x + 1.2, ground(FALL.x + 1.2, -60.6) + 0.1, -60.6), Vector3(0.9, 0.6, 0.8), 1.7, 0.1, 1)
	for d in [[0.8, -55.6, 0.36], [-0.9, -53.9, 0.3], [0.5, -52.2, 0.26]]:
		var sx: float = FALL.x + float(d[0])
		var sz: float = d[1]
		var r: float = d[2]
		rock(Vector3(sx, stream_y(sz) - 0.1, sz), Vector3(r * 1.3, r * 0.8, r), rng.randf() * TAU, 0.0, 4)
	# beira da lagoa
	for k in 9:
		var a := TAU * k / 9.0 + rng.randf_range(-0.2, 0.2)
		var x := LAGOA.x + sin(a) * 19.5
		var z := LAGOA.y + cos(a) * 11.5
		if z < -46.0 or (x < -14.0 and z < -40.0):
			continue
		var s := rng.randf_range(0.7, 1.6)
		rock(Vector3(x, ground(x, z) - s * 0.35, z), Vector3(s * 1.3, s, s * 1.1), rng.randf() * TAU)
	# promontório do farol: rochedos na beira, alguns dentro d'água
	for k in 16:
		var a := TAU * k / 16.0 + rng.randf_range(-0.12, 0.12)
		var rr := rng.randf_range(11.0, 16.5)
		var x := LH.x + sin(a) * rr
		var z := LH.y + cos(a) * rr
		if coast_s(x, z) < -6.0:
			continue
		var s := rng.randf_range(2.0, 4.2)
		rock(Vector3(x, ground(x, z) - s * 0.4, z), Vector3(s * 1.2, s, s), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))
	# costa norte (embaixo do morro) e a ponta oeste do canal
	for k in 22:
		var a := rng.randf_range(-1.15, 0.75)
		var r := coast_r(a) + rng.randf_range(-3.0, 4.0)
		var x := sin(a) * r
		var z := -cos(a) * r
		var s := rng.randf_range(2.2, 4.8)
		rock(Vector3(x, ground(x, z) - s * 0.45, z), Vector3(s * 1.3, s * rng.randf_range(0.8, 1.2), s), rng.randf() * TAU, rng.randf_range(-0.25, 0.25))
	# alto do morro: lajes aparecendo
	for k in 8:
		var x := HILL.x + rng.randf_range(-22.0, 26.0)
		var z := HILL.y + rng.randf_range(-12.0, 10.0)
		if absf(x - FALL.x) < 4.0 and z > -60.0:
			continue
		var s := rng.randf_range(1.2, 2.6)
		if _blocked(x, z, s * 1.6):
			continue
		rock(Vector3(x, ground(x, z) - s * 0.5, z), Vector3(s * 1.6, s * 0.8, s * 1.2), rng.randf() * TAU, rng.randf_range(-0.15, 0.15))
	# praia: pedrinhas soltas
	for k in 18:
		var a := rng.randf_range(0.0, TAU)
		var r := coast_r(a) + rng.randf_range(-10.0, 2.0)
		var x := sin(a) * r
		var z := -cos(a) * r
		var s := rng.randf_range(0.3, 0.8)
		if _blocked(x, z, s + 0.4):
			continue
		rock(Vector3(x, ground(x, z) - s * 0.3, z), Vector3(s * 1.3, s * 0.8, s), rng.randf() * TAU)
	# malhas (pedras de cada região juntas) e colisão (casca convexa de cada uma)
	var body := _body("duro")
	for r in rocks:
		var src: Dictionary = _rock_src[r.v]
		var xf: Transform3D = r.xf
		geo.reg = region(xf.origin.x, xf.origin.z)
		geo.blob("rocha", xf, src.v, src.f, Color.WHITE, Vector2(3, 3))
		if float(r.r) > 0.45:
			var pts := PackedVector3Array()
			for i in 42:
				pts.append(xf * (src.v[i] as Vector3))
			var cs := CollisionShape3D.new()
			var cv := ConvexPolygonShape3D.new()
			cv.points = pts
			cs.shape = cv
			body.add_child(cs)
	stats["pedras"] = rocks.size()

func _body(kind: String) -> StaticBody3D:
	if not bodies.has(kind):
		var b := StaticBody3D.new()
		b.name = "Colisao_" + kind
		b.set_meta("piso", kind)
		isle.add_child(b)
		bodies[kind] = b
	return bodies[kind]

## colisões das obras
func col_box(kind: String, xf: Transform3D, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(GEO.basis_norm(xf.basis), xf.origin)
	_body(kind).add_child(cs)

func col_cyl(kind: String, base: Vector3, r: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	cs.shape = c
	cs.position = base + Vector3(0, h * 0.5, 0)
	_body(kind).add_child(cs)

func col_capsule(kind: String, a: Vector3, b: Vector3, r: float) -> void:
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = r
	c.height = a.distance_to(b) + r * 2.0
	cs.shape = c
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	cs.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	_body(kind).add_child(cs)

func col_convex(kind: String, pts: PackedVector3Array) -> void:
	var cs := CollisionShape3D.new()
	var cv := ConvexPolygonShape3D.new()
	cv.points = pts
	cs.shape = cv
	_body(kind).add_child(cs)

# ---------------------------------------------------------------- mar, lagoa, fundo e parede
func _sea() -> void:
	# mapa de profundidade (R) e de fundo de pedra (G)
	var img := Image.create(HALF * 2, HALF * 2, false, Image.FORMAT_RG8)
	for j in HALF * 2:
		for i in HALF * 2:
			var x := i - HALF + 0.5
			var z := j - HALF + 0.5
			var h := ground(x, z) if absf(x) < TR and absf(z) < TR else -9.0
			var rk := 0.0
			if h < 0.5 and absf(x) < TR - 1 and absf(z) < TR - 1:
				rk = splat(x, z).b
			img.set_pixel(i, j, Color(clampf(-h / 8.0, 0.0, 1.0), rk, 0))
	# pedras dentro d'água: rasinho em volta (espuma batendo) e fundo de pedra
	for r in rocks:
		var xf: Transform3D = r.xf
		var o := xf.origin
		var top := o.y + xf.basis.y.length() * 0.9
		if top < -0.6:
			continue
		var rr: float = float(r.r) * 0.95
		for j in range(int(o.z - rr - 2), int(o.z + rr + 3)):
			for i in range(int(o.x - rr - 2), int(o.x + rr + 3)):
				var px := i + HALF
				var pz := j + HALF
				if px < 0 or pz < 0 or px >= HALF * 2 or pz >= HALF * 2:
					continue
				var d := Vector2(i + 0.5 - o.x, j + 0.5 - o.z).length()
				var k := 1.0 - ss(rr * 0.75, rr + 1.6, d)
				if k <= 0.0:
					continue
				var c := img.get_pixel(px, pz)
				c.r = lerpf(c.r, minf(c.r, 0.02), k)
				c.g = maxf(c.g, k)
				img.set_pixel(px, pz, c)
	var dt := ImageTexture.create_from_image(img)
	var sm := _shader(DIR + "mar.gdshader", {"n_wave": tex("agua_n.png"), "t_foam": tex("espuma_c.png"), "t_sand": tex("areia_c.jpg"),
		"t_caus": tex("causticas_c.png"), "depth_map": dt, "half_size": float(HALF), "max_depth": 8.0,
		"fall": Vector4(FALL.x, 0.0, FALL.y + 1.9, 3.2)})
	var sea := MeshInstance3D.new()
	sea.name = "Mar"
	var pm := PlaneMesh.new()
	pm.size = Vector2(3000, 3000)
	pm.subdivide_width = 31
	pm.subdivide_depth = 31
	sea.mesh = pm
	sea.material_override = sm
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	isle.add_child(sea)
	# fundo do mar longe (só aparece mergulhando)
	var fl := MeshInstance3D.new()
	fl.name = "FundoMar"
	var cm := CylinderMesh.new()
	cm.top_radius = 600.0
	cm.bottom_radius = 600.0
	cm.height = 0.2
	cm.radial_segments = 24
	cm.rings = 1
	fl.mesh = cm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.42, 0.45, 0.4)
	fm.roughness = 1.0
	fl.material_override = fm
	fl.position = Vector3(0, -8.6, 0)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	isle.add_child(fl)
	# parede invisível no mar
	var wall := StaticBody3D.new()
	wall.name = "ParedeMar"
	for k in 36:
		var a := TAU * k / 36.0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(19.0, 40.0, 2.0)
		cs.shape = bs
		cs.transform = Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * (SEA_WALL + 1.0), 6.0, cos(a) * (SEA_WALL + 1.0)))
		wall.add_child(cs)
	isle.add_child(wall)

# ---------------------------------------------------------------- cachoeira
func _waterfall() -> void:
	var node := Node3D.new()
	node.name = "Cachoeira"
	isle.add_child(node)
	var lip_y := ground(FALL.x, FALL.y - 0.4) + 0.12
	var mat := _shader(DIR + "cachoeira.gdshader", {"t_foam": tex("espuma_c.png"), "speed": 1.25})
	# duas camadas: a de trás mais estreita e firme, a da frente mais larga e rala
	var layers := [[4.4, 6.0, 0.0, 1.0], [5.4, 7.4, 0.35, 0.6]]
	var am := ArrayMesh.new()
	for L in layers:
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var UV := PackedVector2Array()
		var I := PackedInt32Array()
		var C := PackedColorArray()
		var segs := 18
		for k in segs + 1:
			var t := float(k) / segs
			# sai da beirada quase na horizontal e cai (parábola)
			var drop := t * t
			var y := lip_y - (lip_y + 0.05) * drop
			var z := FALL.y + 0.15 + float(L[2]) + 2.1 * t - 0.4 * t * t
			var w := lerpf(float(L[0]), float(L[1]), t) * 0.5
			for sx in [-1.0, 1.0]:
				V.append(Vector3(FALL.x + sx * w, y, z))
				N.append(Vector3(0, 0.3, 1).normalized())
				UV.append(Vector2(0.0 if sx < 0.0 else 1.0, t * 3.2))
				C.append(Color(1, 1, 1, float(L[3])))
		for k in segs:
			var a := k * 2
			I.append_array([a, a + 1, a + 3, a, a + 3, a + 2])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = V
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_TEX_UV] = UV
		arr[Mesh.ARRAY_COLOR] = C
		arr[Mesh.ARRAY_INDEX] = I
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, mat)
	# riacho em cima: a água correndo até a beirada
	var V2 := PackedVector3Array()
	var N2 := PackedVector3Array()
	var UV2 := PackedVector2Array()
	var I2 := PackedInt32Array()
	var C2 := PackedColorArray()
	var rs := 12
	for k in rs + 1:
		var t := float(k) / rs
		var z := lerpf(-59.2, FALL.y + 0.15, t)
		var y := ground(FALL.x, z) + 0.22
		var hw := lerpf(1.75, 2.1, ss(-51.0, -49.3, z))
		for sx in [-1.0, 1.0]:
			V2.append(Vector3(FALL.x + sx * hw, y, z))
			N2.append(Vector3.UP)
			UV2.append(Vector2(0.0 if sx < 0.0 else 1.0, t * 1.6 - 1.6))
			C2.append(Color(1, 1, 1, 0.55))
	for k in rs:
		var a := k * 2
		I2.append_array([a, a + 1, a + 3, a, a + 3, a + 2])
	var arr2 := []
	arr2.resize(Mesh.ARRAY_MAX)
	arr2[Mesh.ARRAY_VERTEX] = V2
	arr2[Mesh.ARRAY_NORMAL] = N2
	arr2[Mesh.ARRAY_TEX_UV] = UV2
	arr2[Mesh.ARRAY_COLOR] = C2
	arr2[Mesh.ARRAY_INDEX] = I2
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2)
	am.surface_set_material(am.get_surface_count() - 1, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Agua"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	# boca da nascente: o escuro embaixo da pedra grande, de onde a água sai
	var bz := -59.15
	var by := stream_y(bz) - 0.03
	var VB := PackedVector3Array([Vector3(FALL.x, by, bz)])
	for k in 13:
		var a := PI * float(k) / 12.0
		VB.append(Vector3(FALL.x + cos(a) * 1.75, by + sin(a) * 0.75, bz))
	var IB := PackedInt32Array()
	for k in 12:
		IB.append_array([0, k + 2, k + 1])
	var arr3 := []
	arr3.resize(Mesh.ARRAY_MAX)
	arr3[Mesh.ARRAY_VERTEX] = VB
	arr3[Mesh.ARRAY_INDEX] = IB
	var bam := ArrayMesh.new()
	bam.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr3)
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.015, 0.02, 0.018)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bam.surface_set_material(0, bm)
	var boca := MeshInstance3D.new()
	boca.name = "Boca"
	boca.mesh = bam
	boca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(boca)
	# névoa subindo onde a água bate
	var pt := CPUParticles3D.new()
	pt.name = "Nevoa"
	pt.amount = 26
	pt.lifetime = 2.6
	pt.preprocess = 3.0
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(2.4, 0.2, 1.0)
	pt.direction = Vector3(0, 1, 0.4)
	pt.spread = 30.0
	pt.initial_velocity_min = 0.6
	pt.initial_velocity_max = 1.6
	pt.gravity = Vector3(0, 0.15, 0)
	pt.scale_amount_min = 1.6
	pt.scale_amount_max = 3.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 1.0))
	pt.scale_amount_curve = sc
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0.0))
	gr.add_point(0.2, Color(1, 1, 1, 0.32))
	gr.set_color(gr.get_point_count() - 1, Color(1, 1, 1, 0.0))
	pt.color_ramp = gr
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.vertex_color_use_as_albedo = true
	pm.albedo_texture = _soft_dot()
	pm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = pm
	pt.mesh = qm
	pt.position = Vector3(FALL.x, 0.3, FALL.y + 2.2)
	node.add_child(pt)
	node.set_meta("som", Vector3(FALL.x, 2.0, FALL.y + 2.0))

func _soft_dot() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := Vector2(x + 0.5 - s * 0.5, y + 0.5 - s * 0.5).length() / (s * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)

# ---------------------------------------------------------------- coqueiros
## um coqueiro (tronco curvado, cocos e folhas caindo); devolve a malha com 2 partes (tronco, folhas)
func _palm_mesh(seed_: int, height: float, lean: float, nf: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var g = GEO.new()
	g.reg = "p"
	var pts := PackedVector3Array()
	var rad := PackedFloat32Array()
	var n := 16
	for i in n + 1:
		var t := float(i) / n
		var off := lean * (2.0 * t - t * t)
		pts.append(Vector3(0.04 * sin(t * 7.0), t * height, off))
		rad.append(lerpf(0.2, 0.14, t) + 0.12 * exp(-t * 16.0))
	g.tube("tronco", pts, rad, 10, Color(1, 1, 1), Vector2(0.9, 1.1), {"urep": 2.0, "cap1": true})
	var top := pts[n]
	var fwd := (pts[n] - pts[n - 1]).normalized()
	# cocos
	var ico := GEO.icosphere(1)
	for k in 6:
		var a := TAU * k / 6.0 + rng.randf_range(-0.3, 0.3)
		var p := top - fwd * rng.randf_range(0.15, 0.35) + Vector3(sin(a), 0, cos(a)) * 0.2
		var s := rng.randf_range(0.11, 0.14)
		var cc := Color(0.42, 0.45, 0.16).lerp(Color(0.4, 0.27, 0.12), rng.randf())
		g.blob("tronco", Transform3D(Basis.from_scale(Vector3(s, s * 1.15, s)), p), ico.v, ico.f, cc, Vector2(30, 30))
	# folhas: saem do topo, sobem um pouco e caem em arco
	for k in nf:
		var az := TAU * k / nf + rng.randf_range(-0.22, 0.22)
		var dry := k == 0
		var up := rng.randf_range(0.25, 0.85) if not dry else -1.6
		var L := rng.randf_range(3.5, 4.5) if not dry else 2.6
		_frond(g, top + Vector3(0, 0.05, 0), az, up, L, rng.randf(), 1.0 if dry else 0.0, rng)
	var d: Dictionary = g.commit()["p"]
	var am := ArrayMesh.new()
	for k in ["tronco", "folha"]:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d[k])
		am.surface_set_material(am.get_surface_count() - 1, mats[k])
	return am

func _frond(g, base: Vector3, az: float, up: float, L: float, shade: float, dry: float, rng: RandomNumberGenerator) -> void:
	var gr = g.grp("folha")
	var dir := Vector3(sin(az), 0, cos(az))
	var side := dir.cross(Vector3.UP).normalized()
	var W := rng.randf_range(1.05, 1.3)
	var segs := 9
	var droop := 1.15 + rng.randf_range(-0.2, 0.25)
	var k0: int = gr.v.size()
	var prev := base
	for i in segs + 1:
		var t := float(i) / segs
		var s := t * L
		var p := base + dir * s * 0.93 + Vector3.UP * (s * up - droop * s * s / L)
		var along := (p - prev).normalized() if i > 0 else (dir + Vector3.UP * up).normalized()
		prev = p
		var nrm := along.cross(side).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		var w := W * 0.5 * (0.25 + 0.75 * sin(PI * minf(1.0, t * 1.15 + 0.08)))
		var fold := w * 0.32
		var col := Color(t, shade, dry)
		g.vtx(gr, p - side * w - nrm * fold, nrm, along, Vector2(0.0, 1.0 - t), col)
		g.vtx(gr, p, nrm, along, Vector2(0.5, 1.0 - t), col)
		g.vtx(gr, p + side * w - nrm * fold, nrm, along, Vector2(1.0, 1.0 - t), col)
	for i in segs:
		var a := k0 + i * 3
		g.quad(gr, a, a + 1, a + 4, a + 3)
		g.quad(gr, a + 1, a + 2, a + 5, a + 4)

var palm_spots: Array = []         # [pos, inclinação para onde, variação, escala] (obras também põem)

func palm(pos: Vector3, lean_dir: float, v := -1, s := 1.0) -> void:
	palm_spots.append([pos, lean_dir, v if v >= 0 else palm_spots.size() % 2, s])
	add_excl(pos.x, pos.z, 1.2)

func _palms() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	# anel da praia: inclinados para o mar
	var tries := 0
	while tries < 900:
		tries += 1
		var a := rng.randf_range(-PI, PI)
		var r := coast_r(a) - rng.randf_range(6.0, 17.0)
		var x := sin(a) * r
		var z := -cos(a) * r
		var h := ground(x, z)
		if h < 0.7 or h > 3.4:
			continue
		if normal_at(x, z).y < 0.9:
			continue
		if _blocked(x, z, 4.5):
			continue
		if Vector2(x, z).distance_to(HILL) < 30.0:
			continue
		palm(Vector3(x, h - 0.05, z), PI - a + rng.randf_range(-0.5, 0.5), -1, rng.randf_range(0.85, 1.15))
		if palm_spots.size() >= 44:
			break
	# beira da lagoa
	for p in [Vector2(-21, -31), Vector2(15, -33), Vector2(17.5, -37), Vector2(-24, -36)]:
		if not _blocked(p.x, p.y, 2.0):
			palm(Vector3(p.x, ground(p.x, p.y) - 0.05, p.y), atan2(LAGOA.x - p.x, LAGOA.y - p.y), 1, 0.9)
	var meshes := [_palm_mesh(3, 8.8, 2.3, 12), _palm_mesh(8, 6.6, 1.1, 11)]
	palm_meshes = meshes
	for v in 2:
		var list := palm_spots.filter(func(e): return int(e[2]) == v)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[v]
		mm.instance_count = list.size()
		for i in list.size():
			var e: Array = list[i]
			var pos: Vector3 = e[0]
			var s: float = e[3]
			var b := Basis(Vector3.UP, float(e[1])).scaled(Vector3.ONE * s)
			mm.set_instance_transform(i, Transform3D(b, pos))
			# colisão: o pé do tronco (inclinado como ele)
			var h: float = (8.8 if v == 0 else 6.6) * s
			var lean: float = (2.3 if v == 0 else 1.1) * s
			var t := 3.0 / h
			var tip := pos + Basis(Vector3.UP, float(e[1])) * Vector3(0, 3.0, lean * (2.0 * t - t * t))
			col_capsule("madeira", pos + Vector3(0, 0.3, 0), tip, 0.24 * s)
		var mi := MultiMeshInstance3D.new()
		mi.name = "Coqueiros%d" % v
		mi.multimesh = mm
		isle.add_child(mi)
	stats["coqueiros"] = palm_spots.size()

func _blocked(x: float, z: float, r: float) -> bool:
	for k in 9:
		var px := x
		var pz := z
		if k > 0:
			var a := TAU * k / 8.0
			px += sin(a) * r
			pz += cos(a) * r
		var i := int(roundf(px)) + TR
		var j := int(roundf(pz)) + TR
		if i < 0 or j < 0 or i >= NG or j >= NG:
			return true
		if EX[j * NG + i] != 0:
			return true
		if k == 0 and pathw(px, pz) > 0.05:
			return true
	return false

# ---------------------------------------------------------------- árvores do jogo e moitas
func _trees() -> void:
	var src: ArrayMesh = load("res://assets/props/arvore/perto.res")
	var mesh := ArrayMesh.new()
	for s in src.get_surface_count():
		mesh.add_surface_from_arrays(src.surface_get_primitive_type(s), src.surface_get_arrays(s))
		var m := (src.surface_get_material(s) as ShaderMaterial).duplicate() as ShaderMaterial
		m.set_shader_parameter("rmin", 0.0)
		m.set_shader_parameter("rmax", 100000.0)
		m.set_shader_parameter("cam", Vector3.ZERO)
		mesh.surface_set_material(s, m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var pts: Array = []
	var tries := 0
	while pts.size() < 18 and tries < 3000:
		tries += 1
		var x := rng.randf_range(-70.0, 50.0)
		var z := rng.randf_range(-80.0, 30.0)
		var h := ground(x, z)
		if h < 2.2 or normal_at(x, z).y < 0.86 or coast_s(x, z) > -10.0 or _blocked(x, z, 4.0):
			continue
		# morro e o lado oeste (nada na frente do palco nem na praça)
		if Vector2(x, z).distance_to(Vector2(0, -6)) < 34.0:
			continue
		pts.append(Vector3(x, h - 0.1, z))
		add_excl(x, z, 3.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = pts.size()
	for i in pts.size():
		var s := rng.randf_range(0.85, 1.2)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), pts[i]))
		col_cyl("madeira", pts[i], 0.4 * s, 4.0 * s)
	var mi := MultiMeshInstance3D.new()
	mi.name = "Arvores"
	mi.multimesh = mm
	isle.add_child(mi)
	stats["arvores"] = pts.size()

## moita: placas cruzadas com as folhas das árvores do jogo (pedaço de cima à esquerda da textura)
func _bush_mesh() -> ArrayMesh:
	var g = GEO.new()
	g.reg = "m"
	var gr = g.grp("moita")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for k in 7:
		var a := TAU * k / 7.0 + rng.randf_range(-0.3, 0.3)
		var tilt := rng.randf_range(0.2, 0.7)
		var c := Vector3(sin(a) * 0.35, rng.randf_range(0.45, 0.8), cos(a) * 0.35)
		var right := Vector3(cos(a), 0, -sin(a))
		var upv := Vector3(sin(a) * tilt, 1.0, cos(a) * tilt).normalized()
		var s := rng.randf_range(0.65, 0.9)
		var nrm := right.cross(upv).normalized()
		var k0: int = gr.v.size()
		var shade := rng.randf()
		for q in 4:
			var ux := -1.0 if (q == 0 or q == 3) else 1.0
			var uy := 1.0 if q < 2 else -1.0
			var p := c + right * ux * s + upv * uy * s
			g.vtx(gr, p, nrm, right, Vector2(0.02 + (ux * 0.5 + 0.5) * 0.46, 0.02 + (0.5 - uy * 0.5) * 0.46), Color(clampf(p.y, 0.0, 1.0), shade, 0))
		g.quad(gr, k0, k0 + 1, k0 + 2, k0 + 3)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g.commit()["m"]["moita"])
	am.surface_set_material(0, mats["moita"])
	return am

func _bushes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var xs: Array = []
	var tries := 0
	while xs.size() < 70 and tries < 6000:
		tries += 1
		var x := rng.randf_range(-95.0, 95.0)
		var z := rng.randf_range(-95.0, 95.0)
		var h := ground(x, z)
		if h < 1.4 or coast_s(x, z) > -7.0 or normal_at(x, z).y < 0.8 or _blocked(x, z, 1.2):
			continue
		if Vector2(x, z).distance_to(Vector2(0, -4)) < 24.0:
			continue
		var s := rng.randf_range(0.8, 1.6)
		xs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.1), s)), Vector3(x, h - 0.15, z)))
		add_excl(x, z, 0.8 * s)
	_mm("Moitas", _bush_mesh(), xs)
	stats["moitas"] = xs.size()

func _mm(name: String, mesh: Mesh, xs: Array, custom := []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not custom.is_empty()
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
		if not custom.is_empty():
			mm.set_instance_custom_data(i, custom[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = name
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	isle.add_child(mi)
	return mi

# ---------------------------------------------------------------- capim e flores
func _cards_mesh(mat: String, n: int, w: float, h: float) -> ArrayMesh:
	var g = GEO.new()
	g.reg = "c"
	var gr = g.grp(mat)
	for k in n:
		var a := PI * k / n
		var right := Vector3(cos(a), 0, -sin(a))
		var nrm := right.cross(Vector3.UP).normalized()
		var k0: int = gr.v.size()
		for q in 4:
			var ux := -1.0 if (q == 0 or q == 3) else 1.0
			var top := q < 2
			var p := right * ux * w * 0.5 + Vector3.UP * (h if top else 0.0)
			g.vtx(gr, p, nrm, right, Vector2(ux * 0.5 + 0.5, 0.0 if top else 1.0), Color(1.0 if top else 0.0, 0.5, 0))
		g.quad(gr, k0, k0 + 1, k0 + 2, k0 + 3)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g.commit()["c"][mat])
	am.surface_set_material(0, mats[mat])
	return am

func _grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var tuft := _cards_mesh("capim", 3, 0.95, 0.75)
	var flower := _cards_mesh("flores", 2, 0.6, 0.5)
	# capim em pedaços (cada pedaço some de longe sozinho)
	var cells := {}
	var count := 0
	var tries := 0
	var cust := {}
	while count < 2300 and tries < 60000:
		tries += 1
		var x := rng.randf_range(-100.0, 100.0)
		var z := rng.randf_range(-100.0, 100.0)
		if coast_s(x, z) > -4.0:
			continue
		# touceiras: só onde a mancha deixa (e em volta, mais ralo)
		var pn := nz_patch.get_noise_2d(x * 2.2 + 13.0, z * 2.2)
		if rng.randf() > clampf((pn + 0.05) * 2.2, 0.0, 1.0):
			continue
		var sp := splat(x, z)
		if sp.g < 0.7 or _blocked(x, z, 0.3):
			continue
		var s := rng.randf_range(0.45, 1.0)
		var key := region(x, z)
		if not cells.has(key):
			cells[key] = []
			cust[key] = []
		(cells[key] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.75, 1.25), s)), Vector3(x, ground(x, z) - 0.04, z)))
		(cust[key] as Array).append(Color(0, rng.randf_range(-0.15, 0.08), 0.45 if rng.randf() < 0.12 else 0.0, 0))
		count += 1
	for k in cells:
		_mm("Capim_" + k, tuft, cells[k], cust[k])
	stats["capim"] = count
	# flores em manchas (cada mancha de uma cor)
	var fx: Array = []
	var fc: Array = []
	var patches := 0
	tries = 0
	while patches < 46 and tries < 5000:
		tries += 1
		var x := rng.randf_range(-95.0, 95.0)
		var z := rng.randf_range(-95.0, 95.0)
		if coast_s(x, z) > -6.0 or splat(x, z).g < 0.8 or _blocked(x, z, 1.0):
			continue
		patches += 1
		var kind := rng.randi() % 4
		for i in rng.randi_range(5, 12):
			var px := x + rng.randfn(0.0, 1.1)
			var pz := z + rng.randfn(0.0, 1.1)
			if _blocked(px, pz, 0.2) or splat(px, pz).g < 0.6:
				continue
			var s := rng.randf_range(0.7, 1.15)
			fx.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(px, ground(px, pz) - 0.02, pz)))
			fc.append(Color(kind, 0, 0, 0))
	_mm("Flores", flower, fx, fc)
	stats["flores"] = fx.size()

# ---------------------------------------------------------------- ilhas ao longe
func _far() -> void:
	var g = GEO.new()
	g.reg = "longe"
	var gr = g.grp("longe")
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var nz := FastNoiseLite.new()
	nz.frequency = 0.02
	for isl in [[Vector2(-420, -560), 160.0, 52.0], [Vector2(610, -260), 120.0, 34.0], [Vector2(380, 620), 90.0, 24.0], [Vector2(-700, 300), 200.0, 60.0], [Vector2(-80, 820), 70.0, 18.0]]:
		var c: Vector2 = isl[0]
		var R: float = isl[1]
		var Hh: float = isl[2]
		var rings := 7
		var seg := 28
		var k0: int = gr.v.size()
		for r in rings + 1:
			var t := float(r) / rings
			for s in seg:
				var a := TAU * s / seg
				var rr := R * t * (1.0 + 0.25 * nz.get_noise_2d(cos(a) * 80.0 + c.x, sin(a) * 80.0 + c.y))
				var x := c.x + cos(a) * rr
				var z := c.y + sin(a) * rr
				var y := Hh * pow(1.0 - t, 1.6) * (0.75 + 0.5 * nz.get_noise_2d(x, z)) - 1.5 * t
				var col := Color(0.09, 0.16, 0.08).lerp(Color(0.5, 0.46, 0.36), ss(0.82, 1.0, t))
				g.vtx(gr, Vector3(x, y, z), Vector3.UP, Vector3.RIGHT, Vector2.ZERO, col)
		for r in rings:
			for s in seg:
				var a := k0 + r * seg + s
				var b := k0 + r * seg + (s + 1) % seg
				g.quad(gr, a, b, b + seg, a + seg)
	# normais lisas
	var nn: Array[Vector3] = []
	nn.resize(gr.v.size())
	for i in nn.size():
		nn[i] = Vector3.ZERO
	for i in range(0, gr.i.size(), 3):
		var a: int = gr.i[i]
		var b: int = gr.i[i + 1]
		var c: int = gr.i[i + 2]
		var fn: Vector3 = (gr.v[c] - gr.v[a]).cross(gr.v[b] - gr.v[a])
		nn[a] += fn
		nn[b] += fn
		nn[c] += fn
	for i in nn.size():
		gr.n[i] = nn[i].normalized() if nn[i].length() > 0.0 else Vector3.UP
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g.commit()["longe"]["longe"])
	am.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.name = "IlhasLonge"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	isle.add_child(mi)

# ---------------------------------------------------------------- juntar e gravar
func _commit() -> void:
	var out: Dictionary = geo.commit()
	for r in out:
		var am := ArrayMesh.new()
		var keys: Array = (out[r] as Dictionary).keys()
		keys.sort()
		for k in keys:
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out[r][k])
			am.surface_set_material(am.get_surface_count() - 1, mats[k])
		var mi := MeshInstance3D.new()
		mi.name = "Obras_" + String(r)
		mi.mesh = am
		isle.add_child(mi)
		stats["sup_" + String(r)] = am.get_surface_count()
	stats["obras_v"] = geo.vcount()

func _own(n: Node) -> void:
	for c in n.get_children():
		c.owner = isle
		_own(c)

func _save() -> void:
	_own(isle)
	var ps := PackedScene.new()
	var err := ps.pack(isle)
	if err != OK:
		push_error("pack falhou: %d" % err)
		return
	err = ResourceSaver.save(ps, OUT, ResourceSaver.FLAG_COMPRESS)
	print("gravado ", OUT, " erro=", err)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mapa="):
			_map(a.substr(7))

## mapa de cima para conferir (cores do chão, água pela fundura, pedras e coqueiros)
func _map(path: String) -> void:
	var S := 448
	var img := Image.create(S, S, false, Image.FORMAT_RGB8)
	for j in S:
		for i in S:
			var x := (i + 0.5) / S * 224.0 - 112.0
			var z := (j + 0.5) / S * 224.0 - 112.0
			var h := ground(x, z)
			var c: Color
			if h < 0.0:
				c = Color(0.3, 0.85, 0.8).lerp(Color(0.02, 0.2, 0.4), clampf(-h / 7.0, 0.0, 1.0))
			else:
				var s := splat(x, z)
				c = Color(0.86, 0.78, 0.58) * s.r + Color(0.33, 0.55, 0.2) * s.g + Color(0.5, 0.48, 0.45) * s.b + Color(0.55, 0.4, 0.26) * s.a
				c = c.darkened(clampf(-normal_at(x, z).x * 0.6, -0.3, 0.3))
				c = c.lightened(clampf(h / 40.0, 0.0, 0.3))
			img.set_pixel(i, j, c)
	for r in rocks:
		var o: Vector3 = (r.xf as Transform3D).origin
		_dot(img, o.x, o.z, float(r.r) * 0.5, Color(0.35, 0.33, 0.32), S)
	for e in palm_spots:
		_dot(img, (e[0] as Vector3).x, (e[0] as Vector3).z, 1.0, Color(0.1, 0.35, 0.08), S)
	img.save_png(path)
	print("mapa: ", path)

func _dot(img: Image, x: float, z: float, r: float, c: Color, S: int) -> void:
	var cx := (x + 112.0) / 224.0 * S
	var cz := (z + 112.0) / 224.0 * S
	var rp := maxf(1.0, r / 224.0 * S)
	for j in range(int(cz - rp), int(cz + rp) + 1):
		for i in range(int(cx - rp), int(cx + rp) + 1):
			if i >= 0 and j >= 0 and i < S and j < S and Vector2(i - cx, j - cz).length() <= rp:
				img.set_pixel(i, j, c)
