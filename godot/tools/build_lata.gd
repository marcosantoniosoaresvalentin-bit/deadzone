## Ferramenta (roda no computador, não vai no jogo): lata do energético a partir do modelo do dono do jogo.
## O original (~520 mil triângulos, texturas de 10 MB) vira uma lata torneada leve (~2 mil triângulos)
## com o rótulo, a tampa e o fundo copiados do original para uma textura só. Passos:
##  1. godot --path . -s res://tools/build_lata.gd -- fotos <lata.glb>   (com tela: copia rótulo/tampa/fundo)
##  2. godot --headless --path . --import
##  3. godot --headless --path . -s res://tools/build_lata.gd -- malha <lata.glb>
## Resultado: res://assets/items/lata_energetico.res (base da lata na origem, em pé, metros) e as texturas.
## Tamanho real de uma lata de 750 ml com essas proporções: ~7,6 cm de diâmetro, 16,7 cm de altura.
extends SceneTree

const OUT := "res://assets/items/lata_energetico"
const H := 0.167
const TEX := 1024
const SEG := 32
var ZSIGN := "1.0"
var _rot := 0.0

var V: PackedVector3Array
var N: PackedVector3Array
var ctr := Vector3.ZERO
var y0 := 0.0
var y1 := 0.0
var rmax := 0.0
var mat_src: BaseMaterial3D
var imesh: ImporterMesh

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	_load(a[1])
	if a.size() > 2:
		ZSIGN = a[2]
	match a[0]:
		"fotos": await _fotos()
		"malha": _malha()
	quit()

func _load(glb: String) -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(glb, st)
	imesh = (st.get_meshes()[0] as GLTFMesh).mesh
	var arr := imesh.get_surface_arrays(0)
	V = arr[Mesh.ARRAY_VERTEX]
	N = arr[Mesh.ARRAY_NORMAL]
	mat_src = imesh.get_surface_material(0) as BaseMaterial3D
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for v in V:
		lo = lo.min(v)
		hi = hi.max(v)
	y0 = lo.y
	y1 = hi.y
	# eixo da lata pelo meio da lateral (o lacre em cima sai do centro e puxaria a caixa toda)
	var mlo := Vector3(INF, 0, INF)
	var mhi := -mlo
	for v in V:
		if v.y > y0 + (y1 - y0) * 0.3 and v.y < y1 - (y1 - y0) * 0.3:
			mlo = mlo.min(v)
			mhi = mhi.max(v)
	ctr = Vector3((mlo.x + mhi.x) * 0.5, 0, (mlo.z + mhi.z) * 0.5)
	for v in V:
		rmax = maxf(rmax, Vector2(v.x - ctr.x, v.z - ctr.z).length())

# ---------------- 1. fotos: desenha o original "desenrolado" (lateral) e de cima/de baixo (tampa e fundo) ----------------
const UNWRAP := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 ctr;
uniform float y0;
uniform float y1;
uniform float rmax;
uniform float rmin;
uniform float rot;
uniform float prof[65];
varying vec3 lp;
varying float th;
void vertex() {
	lp = VERTEX - ctr;
	th = mod(atan(lp.z, lp.x) + rot + PI, 2.0 * PI) - PI;
	POSITION = vec4(th / PI, (lp.y - y0) / (y1 - y0) * 2.0 - 1.0, ZSIGN * (length(lp.xz) / rmax - 0.5) * 1.6, 1.0);   // o de fora (raio maior) fica na frente
}
void fragment() {
	// triângulo que cruza a costura (de -180 a 180 graus) e a parte de dentro da lata: fora
	if (abs(mod(atan(lp.z, lp.x) + rot + PI, 2.0 * PI) - PI - th) > 0.3 || fwidth(th) > 0.15 || length(lp.xz) < prof[clamp(int(round((lp.y - y0) / (y1 - y0) * 64.0)), 0, 64)] * rmin) {
		discard;
	}
	ALBEDO = texture(tex, UV).rgb;
}
"""
const FLAT := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void fragment() {
	ALBEDO = texture(tex, UV).rgb;
}
"""

func _fotos() -> void:
	# a lateral: só a casca de fora (perto do maior raio daquela altura); o lacre e o lado de dentro ficam fora
	var mesh := imesh.get_mesh()
	for kind in ["cor", "mr"]:
		var tex: Texture2D = mat_src.albedo_texture if kind == "cor" else mat_src.metallic_texture
		var side := await _shot(mesh, UNWRAP.replace("ZSIGN", ZSIGN), tex, Vector2i(TEX, TEX / 2), "", 0.93)
		# a costura cortada no desenho: um segundo desenho girado meia volta cobre o pedaço que faltou
		_rot = PI
		var side2 := await _shot(mesh, UNWRAP.replace("ZSIGN", ZSIGN), tex, Vector2i(TEX, TEX / 2), "", 0.93)
		_rot = 0.0
		for y in TEX / 2:
			for x in TEX:
				if side.get_pixel(x, y).a < 0.5:
					side.set_pixel(x, y, side2.get_pixel((x + TEX / 2) % TEX, y))
		# o desenho fora da câmera sai de cabeça para baixo; e a costura (cortada no desenho) é preenchida
		side.flip_y()
		_fill_rows(side)
		var top := await _shot(mesh, FLAT, tex, Vector2i(TEX / 2, TEX / 2), "cima", 0.0)
		var bot := await _shot(mesh, FLAT, tex, Vector2i(TEX / 2, TEX / 2), "baixo", 0.0)
		var atlas := Image.create(TEX, TEX, false, Image.FORMAT_RGB8)
		atlas.blit_rect(side, Rect2i(0, 0, TEX, TEX / 2), Vector2i(0, 0))
		atlas.blit_rect(top, Rect2i(0, 0, TEX / 2, TEX / 2), Vector2i(0, TEX / 2))
		atlas.blit_rect(bot, Rect2i(0, 0, TEX / 2, TEX / 2), Vector2i(TEX / 2, TEX / 2))
		if kind == "mr":
			atlas.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		atlas.save_png(OUT + ("" if kind == "cor" else "_mr") + ".png")

## buracos (transparentes) de cada linha ganham a cor do pixel bom mais perto na mesma linha (dá a volta)
func _fill_rows(img: Image) -> void:
	var w := img.get_width()
	for y in img.get_height():
		var ok := PackedByteArray()
		ok.resize(w)
		var n := 0
		for x in w:
			ok[x] = 1 if img.get_pixel(x, y).a > 0.5 else 0
			n += ok[x]
		if n == 0 or n == w:
			continue
		# distância e pixel bom mais perto indo para a esquerda e para a direita (dando a volta)
		var lx := PackedInt32Array()
		var rx := PackedInt32Array()
		lx.resize(w)
		rx.resize(w)
		var last := -1
		for k in w * 2:
			var x := k % w
			if ok[x]:
				last = k
			if k >= w:
				lx[x] = last
		last = -1
		for k in range(w * 2 - 1, -1, -1):
			var x := k % w
			if ok[x]:
				last = k
			if k < w:
				rx[x] = last
		for x in w:
			if ok[x]:
				continue
			var dl := (x + w) - lx[x]
			var dr := rx[x] - x
			img.set_pixel(x, y, img.get_pixel((lx[x] % w) if dl <= dr else (rx[x] % w), y))
	img.convert(Image.FORMAT_RGB8)

func _shot(mesh: Mesh, code: String, tex: Texture2D, size: Vector2i, view: String, rmin: float) -> Image:
	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = view == ""
	root.add_child(vp)
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("ctr", ctr)
	m.set_shader_parameter("y0", y0)
	m.set_shader_parameter("y1", y1)
	m.set_shader_parameter("rmax", rmax)
	m.set_shader_parameter("rmin", rmin)
	m.set_shader_parameter("rot", _rot)
	m.set_shader_parameter("prof", _profile())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.extra_cull_margin = 16384.0
	vp.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = rmax * 2.0
	cam.near = 0.01
	cam.far = 10.0
	vp.add_child(cam)
	var c := Vector3(ctr.x, 0, ctr.z)
	if view == "baixo":
		cam.look_at_from_position(c + Vector3(0, y0 - 1.0, 0), c, Vector3(0, 0, -1))
	else:
		cam.look_at_from_position(c + Vector3(0, y1 + 1.0, 0), c, Vector3(0, 0, -1))
	if view == "":
		# lateral: o vértice já sai na tela pronto; a câmera só precisa existir (e não cortar nada)
		cam.look_at_from_position(c + Vector3(0, 0, 5), c)
	for k in 6:
		await process_frame
	var img := vp.get_texture().get_image()
	if view != "":
		img.convert(Image.FORMAT_RGB8)
	vp.queue_free()
	return img

## lateral: maior raio em cada faixa de altura (NY + 1 faixas)
const NY := 64
func _profile() -> PackedFloat32Array:
	var rs := PackedFloat32Array()
	rs.resize(NY + 1)
	for v in V:
		var i := clampi(roundi((v.y - y0) / (y1 - y0) * NY), 0, NY)
		rs[i] = maxf(rs[i], Vector2(v.x - ctr.x, v.z - ctr.z).length())
	return rs

# ---------------- 3. malha torneada ----------------
func _malha() -> void:
	var sc := H / (y1 - y0)
	var rs := _profile()
	# tampa e fundo: altura típica (mediana) em cada anel, só do que olha para cima / para baixo (o anel do
	# lacre levanta só um pedaço de um anel: a mediana ignora)
	const NR := 14
	var tops := []
	var bots := []
	for k in NR + 1:
		tops.append([])
		bots.append([])
	for i in V.size():
		var v := V[i]
		var r := Vector2(v.x - ctr.x, v.z - ctr.z).length()
		var k := clampi(roundi(r / rmax * NR), 0, NR)
		if N[i].y > 0.6 and v.y > y1 - (y1 - y0) * 0.2:
			tops[k].append(v.y)
		elif N[i].y < -0.6 and v.y < y0 + (y1 - y0) * 0.2:
			bots[k].append(v.y)
	# perfil da lateral (de baixo para cima), tirando anéis que não mudam a forma
	var side := []
	for i in NY + 1:
		side.append(Vector2(rs[i], y0 + (y1 - y0) * float(i) / NY))
	side = _simplify(side, rmax * 0.004)
	var top := []      # da borda para o centro
	var bot := []
	for k in range(NR, -1, -1):
		var r := rmax * float(k) / NR
		if k == NR:
			continue
		if (tops[k] as Array).size() > 0:
			top.append(Vector2(r, _median(tops[k])))
		if (bots[k] as Array).size() > 0:
			bot.append(Vector2(r, _median(bots[k])))
	# tampa e fundo só por dentro da borda (o ombro da lata também olha para cima)
	var rim_t: float = (side[side.size() - 1] as Vector2).x * 0.97
	var rim_b: float = (side[0] as Vector2).x * 0.97
	top = top.filter(func(q: Vector2) -> bool: return q.x < rim_t)
	bot = bot.filter(func(q: Vector2) -> bool: return q.x < rim_b)
	top = [side[side.size() - 1]] + top
	bot = [side[0]] + bot
	if (top[top.size() - 1] as Vector2).x > 0.0:
		top.append(Vector2(0.0, (top[top.size() - 1] as Vector2).y))
	if (bot[bot.size() - 1] as Vector2).x > 0.0:
		bot.append(Vector2(0.0, (bot[bot.size() - 1] as Vector2).y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(st, side, sc, 0, true)
	_lathe(st, top, sc, 1, true)
	_lathe(st, bot, sc, 2, false)
	st.index()
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(OUT + ".png")
	m.metallic = 1.0
	m.roughness = 1.0
	m.metallic_texture = load(OUT + "_mr.png")
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.roughness_texture = load(OUT + "_mr.png")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.resource_name = "lata"
	mesh.surface_set_material(0, m)
	mesh.surface_set_name(0, "lata")
	ResourceSaver.save(mesh, OUT + ".res", ResourceSaver.FLAG_COMPRESS)
	print("lata: ", mesh.surface_get_array_index_len(0) / 3, " triângulos, ", mesh.get_aabb(), " perfil ", side.size(), "+", top.size(), "+", bot.size())

func _median(a: Array) -> float:
	a.sort()
	return a[a.size() / 2]

## tira pontos do perfil que estão quase na reta entre os vizinhos
func _simplify(p: Array, tol: float) -> Array:
	var out := [p[0]]
	for i in range(1, p.size() - 1):
		var a: Vector2 = out[out.size() - 1]
		var b: Vector2 = p[i + 1]
		var c: Vector2 = p[i]
		var t := clampf((c - a).dot(b - a) / maxf((b - a).length_squared(), 1e-9), 0.0, 1.0)
		if (a + (b - a) * t).distance_to(c) > tol:
			out.append(c)
	out.append(p[p.size() - 1])
	return out

## gira o perfil (raio, altura) em volta do eixo. part: 0 lateral (rótulo desenrolado na metade de cima
## da textura), 1 tampa (vista de cima, quarto de baixo à esquerda), 2 fundo (de baixo, à direita)
func _lathe(st: SurfaceTool, prof: Array, sc: float, part: int, outward_up: bool) -> void:
	var n := prof.size()
	var nrm := []
	for i in n:
		var a: Vector2 = prof[maxi(i - 1, 0)]
		var b: Vector2 = prof[mini(i + 1, n - 1)]
		var d := (b - a).normalized()
		var nn := Vector2(d.y, -d.x) if outward_up else Vector2(-d.y, d.x)
		nrm.append(nn)
	for i in n - 1:
		for j in SEG:
			var quad := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			var tri := [0, 2, 1, 0, 3, 2] if outward_up else [0, 1, 2, 0, 2, 3]   # sentido horário visto de fora (frente no Godot)
			for q in tri:
				var pi: int = quad[q][0]
				var pj: int = quad[q][1]
				var pr: Vector2 = prof[pi]
				var t := -PI + TAU * float(pj) / SEG
				var dir := Vector3(cos(t), 0, sin(t))
				var nn: Vector2 = nrm[pi]
				st.set_normal((dir * nn.x + Vector3.UP * nn.y).normalized())
				var uv: Vector2
				match part:
					0: uv = Vector2(float(pj) / SEG, 0.5 * (y1 - pr.y) / (y1 - y0))
					1: uv = Vector2((pr.x * cos(t) / rmax + 1.0) * 0.25, 0.5 + (pr.x * sin(t) / rmax + 1.0) * 0.25)
					_: uv = Vector2(0.5 + (-pr.x * cos(t) / rmax + 1.0) * 0.25, 0.5 + (pr.x * sin(t) / rmax + 1.0) * 0.25)
				st.set_uv(uv)
				st.add_vertex(Vector3(pr.x * cos(t), pr.y - y0, pr.x * sin(t)) * sc)
