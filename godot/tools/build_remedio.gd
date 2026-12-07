## Ferramenta (roda no computador, não vai no jogo): frasco de remédio a partir do modelo do dono do jogo.
## O original (~2 milhões de triângulos, frasco branco e tampa grudados) vira peças leves:
##  - frasco de vidro transparente (torneado), com o rótulo do original só na frente e no lado da composição
##    (atrás fica o vidro: dá para ver os comprimidos), gargalo com rosca, boca com borda e os comprimidos
##    dentro (empilhados com física de verdade)
##  - tampa de rosca separada (gira e sai na animação), branca, com as ranhuras do original e rosca por dentro
##  - um comprimido solto (os que caem na mão)
## Passos:
##  1. godot --path . -s res://tools/build_remedio.gd -- fotos <remedio.glb> <pasta>   (com tela: desenrola o rótulo)
##  2. python3 tools/remedio_rotulo.py <pasta>   (recorta o rótulo para assets/items/remedio_rotulo.png)
##  3. godot --headless --path . --import
##  4. godot --headless --path . -s res://tools/build_remedio.gd -- malha <remedio.glb>
## Medidas de verdade: frasco de 7,2 cm de altura com a tampa, 4,6 cm de diâmetro (comprimidos de 1 cm).
extends SceneTree

const OUT := "res://assets/items/remedio"
const HT := 0.072                 # altura com a tampa (m)
const TEX := 2048

var V: PackedVector3Array
var N: PackedVector3Array
var ctr := Vector3.ZERO
var y0 := 0.0
var y1 := 0.0
var rmax := 0.0
var mat_src: BaseMaterial3D
var imesh: ImporterMesh
var ZSIGN := "1.0"

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a[0] == "malha":
		await _malha()
		quit()
		return
	_load(a[1])
	if a[0] == "fotos":
		await _fotos(a[2])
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
	var mlo := Vector3(INF, 0, INF)
	var mhi := -mlo
	for v in V:
		if v.y > y0 + (y1 - y0) * 0.3 and v.y < y1 - (y1 - y0) * 0.5:
			mlo = mlo.min(v)
			mhi = mhi.max(v)
	ctr = Vector3((mlo.x + mhi.x) * 0.5, 0, (mlo.z + mhi.z) * 0.5)
	for v in V:
		rmax = maxf(rmax, Vector2(v.x - ctr.x, v.z - ctr.z).length())
	print("y ", y0, " .. ", y1, " rmax ", rmax, " ctr ", ctr)

# ---------------- 1. fotos: a lateral "desenrolada" (rótulo) e a tampa vista de cima ----------------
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
	POSITION = vec4(th / PI, (lp.y - y0) / (y1 - y0) * 2.0 - 1.0, ZSIGN * (length(lp.xz) / rmax - 0.5) * 1.6, 1.0);
}
void fragment() {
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
var _rot := 0.0

func _fotos(dir: String) -> void:
	var mesh := imesh.get_mesh()
	var tex: Texture2D = mat_src.albedo_texture
	var side := await _shot(mesh, UNWRAP.replace("ZSIGN", ZSIGN), tex, Vector2i(TEX, TEX / 2), "", 0.95)
	_rot = PI
	var side2 := await _shot(mesh, UNWRAP.replace("ZSIGN", ZSIGN), tex, Vector2i(TEX, TEX / 2), "", 0.95)
	_rot = 0.0
	for y in TEX / 2:
		for x in TEX:
			if side.get_pixel(x, y).a < 0.5:
				side.set_pixel(x, y, side2.get_pixel((x + TEX / 2) % TEX, y))
	side.flip_y()
	side.save_png(dir + "/lado.png")
	var top := await _shot(mesh, FLAT, tex, Vector2i(1024, 1024), "cima", 0.0)
	top.save_png(dir + "/topo.png")
	var f := FileAccess.open(dir + "/medidas.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"y0": y0, "y1": y1, "rmax": rmax}))
	print("fotos ok")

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
	cam.look_at_from_position(c + Vector3(0, y1 + 1.0, 0), c, Vector3(0, 0, -1))
	if view == "":
		cam.look_at_from_position(c + Vector3(0, 0, 5), c)
	for k in 6:
		await process_frame
	var img := vp.get_texture().get_image()
	if view != "":
		img.convert(Image.FORMAT_RGB8)
	vp.queue_free()
	return img

const NY := 64
func _profile() -> PackedFloat32Array:
	var rs := PackedFloat32Array()
	rs.resize(NY + 1)
	for v in V:
		var i := clampi(roundi((v.y - y0) / (y1 - y0) * NY), 0, NY)
		rs[i] = maxf(rs[i], Vector2(v.x - ctr.x, v.z - ctr.z).length())
	return rs

# ---------------- 2. malha: peças torneadas, rosca, ranhuras e a pilha de comprimidos ----------------
const R := 0.0228                 # raio de fora do vidro (corpo)
const RL := 0.0229                # rótulo (por cima do vidro)
const RLB := 0.02286              # verso do rótulo (visto por dentro, pelo vidro de trás)
const LY0 := 0.0083               # rótulo: de baixo...
const LY1 := 0.04556              # ...até em cima (m, do fundo)
const LA0 := -7.5                 # rótulo: ângulos (graus); a frente "REMÉDIO" em +90 (+Z do modelo)
const LA1 := 142.5
const SEG := 48                   # divisões da volta inteira (7,5 graus: as bordas do rótulo caem nelas)
const RIN := 0.0218               # raio de dentro (comprimidos)
const YIN := 0.0015               # fundo de dentro
const CAP_Y0 := 0.05935           # tampa: de baixo...
const CAP_Y1 := 0.072             # ...até em cima
const CAP_R := 0.02036            # raio da tampa (crista das ranhuras)
const KNURL := 40                 # ranhuras da tampa
const PILL_R := 0.005             # comprimido: 1 cm de diâmetro...
const PILL_H := 0.0042            # ...e 4,2 mm de grossura
const N_PILLS := 64               # "contém 50 comprimidos" (com a folga do frasco, parece isso)
var _ytop := 0.0

func _malha() -> void:
	var tr: Array = await _pile()
	var mats := _mats()
	_save(_bottle(tr, mats, true), "_frasco")
	_save(_cap(mats, true), "_tampa")
	# item do chão / da mochila: frasco fechado mais leve (aparecem vários no mapa)
	var lo := _bottle(tr, mats, false)
	_save(lo, "_loot")
	# comprimido solto (os que caem na mão): mais redondo, é visto de perto
	var ps := SurfaceTool.new()
	ps.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tablet(ps, Transform3D.IDENTITY, 14, true)
	var pm := ArrayMesh.new()
	ps.index()
	ps.commit(pm)
	pm.surface_set_material(0, mats.pill)
	pm.surface_set_name(0, "comprimido")
	_save(pm, "_comprimido")

func _save(m: ArrayMesh, suf: String) -> void:
	ResourceSaver.save(m, OUT + suf + ".res", ResourceSaver.FLAG_COMPRESS)
	_report(suf.substr(1), m)

func _mats() -> Dictionary:
	var pill := StandardMaterial3D.new()
	pill.albedo_color = Color(0.93, 0.925, 0.9)
	pill.roughness = 0.8
	pill.resource_name = "comprimido"
	var lab := StandardMaterial3D.new()
	lab.albedo_texture = load(OUT + "_rotulo.png")
	lab.roughness = 0.48
	lab.resource_name = "rotulo"
	var back := StandardMaterial3D.new()
	back.albedo_color = Color(0.84, 0.84, 0.82)
	back.roughness = 0.9
	back.resource_name = "verso"
	var cap := StandardMaterial3D.new()
	cap.albedo_color = Color(0.95, 0.95, 0.94)
	cap.roughness = 0.42
	cap.resource_name = "tampa"
	return {"pill": pill, "label": lab, "back": back, "cap": cap, "glass": _glass_mats()}

## frasco (sem a tampa; full = o da mão, com rosca e todos os comprimidos que aparecem; senão o do chão, leve e
## com a tampa junto)
func _bottle(tr: Array, M: Dictionary, full: bool) -> ArrayMesh:
	var seg := SEG if full else 24
	var step := 360.0 / seg
	var a0 := deg_to_rad(LA0)
	var a1 := deg_to_rad(LA1)
	var nl := roundi((LA1 - LA0) / step)
	var lab := SurfaceTool.new()
	lab.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(lab, [Vector2(RL, LY0), Vector2(RL, LY1)], a0, a1, nl, Callable(self, "_uv_label"))
	var back := SurfaceTool.new()
	back.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(back, [Vector2(RLB, LY1), Vector2(RLB, LY0)], a0, a1, nl)
	var gl := SurfaceTool.new()
	gl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var A := a0 + TAU
	if full:
		_lathe(gl, [Vector2(0.0, 0.0007), Vector2(0.015, 0.0002), Vector2(0.0198, 0.0), Vector2(0.0217, 0.0002),
			Vector2(0.02252, 0.0008), Vector2(0.02274, 0.0016), Vector2(R, 0.0026), Vector2(R, LY0)],
			a0, A, seg, Callable(), [1.0, 1.0, 1.0, 0.9, 0.6, 0.3, 0.0, 0.0])
	else:
		_lathe(gl, [Vector2(0.0, 0.0007), Vector2(0.0198, 0.0), Vector2(0.02252, 0.0008), Vector2(R, 0.0026), Vector2(R, LY0)],
			a0, A, seg, Callable(), [1.0, 1.0, 0.6, 0.0, 0.0])
	_lathe(gl, [Vector2(R, LY0), Vector2(R, LY1)], a1, A, seg - nl, Callable(), [0.0, 0.0])
	var top: Array
	if full:
		top = [Vector2(R, LY1), Vector2(R, 0.0484), Vector2(0.02262, 0.0495), Vector2(0.02233, 0.05062),
			Vector2(0.02159, 0.05214), Vector2(0.02026, 0.05361), Vector2(0.01909, 0.05437), Vector2(0.0176, 0.055),
			Vector2(0.0169, 0.0556), Vector2(0.01672, 0.0569)]
	else:
		top = [Vector2(R, LY1), Vector2(R, 0.0484), Vector2(0.02233, 0.05062), Vector2(0.02104, 0.05289),
			Vector2(0.01909, 0.05437), Vector2(0.0171, 0.0556), Vector2(0.01672, 0.0569)]
	var tc := []
	for q in top:
		tc.append(0.0)
	_lathe(gl, top, a0, A, seg, Callable(), tc)
	# anel do gargalo; no da mão, o gargalo com rosca (fica dentro da tampa) e a boca com borda grossa
	_lathe(gl, [Vector2(0.01672, 0.0569), Vector2(0.018, 0.05705), Vector2(0.01832, 0.0573), Vector2(0.01832, 0.05895),
		Vector2(0.018, 0.05925)], a0, A, seg, Callable(), [0.3, 0.4, 0.4, 0.4, 0.4])
	var cap := SurfaceTool.new()
	if full:
		_lathe(gl, [Vector2(0.018, 0.05925), Vector2(0.017, 0.0593)], a0, A, seg, Callable(), [0.4, 0.4])
		_lathe(gl, [Vector2(0.017, 0.0593), Vector2(0.017, 0.0702), Vector2(0.01685, 0.07065), Vector2(0.0164, 0.0709),
			Vector2(0.01578, 0.07076), Vector2(0.01552, 0.0703), Vector2(0.01552, 0.064)], a0, A, seg, Callable(), [0.25, 0.25, 0.5, 0.7, 0.7, 0.5, 0.3])
		_helix(gl, 0.017, 0.0009, 0.0606, 0.0034, 1.3, 0.0016, 0.5)
	else:
		# tampa fechada, lisa
		cap.begin(Mesh.PRIMITIVE_TRIANGLES)
		_lathe(cap, [Vector2(0.018, 0.05925), Vector2(0.01985, CAP_Y0), Vector2(CAP_R - 0.0002, 0.06), Vector2(CAP_R - 0.0002, 0.0707),
			Vector2(0.0196, 0.0719), Vector2(0.0185, CAP_Y1), Vector2(0.0, CAP_Y1)], a0, A, seg)
	var pile := SurfaceTool.new()
	pile.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for t in tr:
		var o: Vector3 = (t as Transform3D).origin
		if not full:
			# no leve: só os que dão para ver pelo vidro de trás (fora do rótulo) e os de cima
			var ang := fposmod(rad_to_deg(atan2(o.z, o.x)) - LA0, 360.0)
			var behind := ang > (LA1 - LA0) + 10.0 and ang < 350.0
			if not ((behind and Vector2(o.x, o.z).length() > RIN - PILL_R * 1.3) or o.y > _ytop - PILL_R * 0.6):
				continue
		_tablet(pile, t, 10 if full else 7, false)
		n += 1
	var mesh := ArrayMesh.new()
	var parts := [[lab, M.label, "rotulo"], [back, M.back, "verso"], [pile, M.pill, "comprimidos"]]
	if not full:
		parts.append([cap, M.cap, "tampa"])
	parts.append([gl, M.glass, "vidro"])
	for pr in parts:
		var s: SurfaceTool = pr[0]
		s.index()
		s.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, pr[1])
		mesh.surface_set_name(mesh.get_surface_count() - 1, pr[2])
	print("  ", n, " comprimidos")
	return mesh

## tampa no espaço do frasco (o eixo é o mesmo: gira em volta de Y), com ranhuras e rosca por dentro
func _cap(M: Dictionary, full: bool) -> ArrayMesh:
	var cs := SurfaceTool.new()
	cs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ks := KNURL * 4
	_lathe(cs, [Vector2(0.0187, CAP_Y0), Vector2(0.01985, CAP_Y0)], 0.0, TAU, SEG)
	_lathe(cs, [Vector2(0.01985, CAP_Y0), Vector2(CAP_R, 0.06), Vector2(CAP_R, 0.0707), Vector2(0.01965, 0.07185),
		Vector2(0.0189, CAP_Y1)], 0.0, TAU, ks, Callable(), [], [0.0, 0.6, 0.6, 0.0, 0.0])
	_lathe(cs, [Vector2(0.0189, CAP_Y1), Vector2(0.0147, CAP_Y1), Vector2(0.0143, CAP_Y1 - 0.00016), Vector2(0.0, CAP_Y1 - 0.00016)], 0.0, TAU, SEG)
	_lathe(cs, [Vector2(0.0, 0.071), Vector2(0.0187, 0.071)], 0.0, TAU, SEG)
	_lathe(cs, [Vector2(0.0187, 0.071), Vector2(0.0187, CAP_Y0)], 0.0, TAU, SEG)
	if full:
		_helix(cs, 0.0187, -0.0007, 0.0609, 0.0034, 1.3, 0.0014, -1.0)
	cs.index()
	var cap := ArrayMesh.new()
	cs.commit(cap)
	cap.surface_set_material(0, M.cap)
	cap.surface_set_name(0, "tampa")
	return cap

func _report(n: String, m: ArrayMesh) -> void:
	var t := 0
	for i in m.get_surface_count():
		t += m.surface_get_array_index_len(i) / 3
	print(n, ": ", t, " triângulos, ", m.get_surface_count(), " partes, ", m.get_aabb())

## vidro: duas passadas (primeiro a parede de trás, depois a da frente) para a transparência sair na ordem certa
func _glass_mats() -> Material:
	var back := ShaderMaterial.new()
	back.shader = load("res://assets/items/vidro_fundo.gdshader")
	var front := ShaderMaterial.new()
	front.shader = load("res://assets/items/vidro.gdshader")
	back.next_pass = front
	back.resource_name = "vidro"
	return back

func _uv_label(t: float, y: float) -> Vector2:
	return Vector2((deg_to_rad(LA1) - t) / deg_to_rad(LA1 - LA0), (LY1 - y) / (LY1 - LY0))

## gira o perfil (raio, altura) em volta do eixo Y, de a0 a a1 em "seg" partes. A normal sai do lado direito de
## quem anda pelo perfil (o perfil vai com o sólido à esquerda). uvf(t, y) -> UV; col: grossura do vidro em cada
## ponto (alfa da cor); knurl: quanto as ranhuras da tampa afundam em cada ponto (0 a 1)
func _lathe(st: SurfaceTool, prof: Array, a0: float, a1: float, seg: int, uvf := Callable(), col: Array = [], knurl: Array = []) -> void:
	var n := prof.size()
	var nrm := []
	for i in n:
		var a: Vector2 = prof[maxi(i - 1, 0)]
		var b: Vector2 = prof[mini(i + 1, n - 1)]
		var d := (b - a).normalized()
		nrm.append(Vector2(d.y, -d.x))
	var pos := []
	var nor := []
	for i in n:
		var rowp := []
		var rown := []
		var pr: Vector2 = prof[i]
		var nn: Vector2 = nrm[i]
		for j in seg + 1:
			var t := a0 + (a1 - a0) * float(j) / seg
			var dir := Vector3(cos(t), 0, sin(t))
			var nv := (dir * nn.x + Vector3.UP * nn.y).normalized()
			var k: float = float(knurl[i]) if knurl.size() == n else 0.0
			if k > 0.0:
				# ranhuras: o raio ondula em volta (crista no raio do perfil); normal pela inclinação da onda
				var w := 0.5 - 0.5 * cos(KNURL * t)
				var rr := pr.x - 0.00055 * k * w
				var dw := 0.5 * KNURL * sin(KNURL * t) * 0.00055 * k       # -d(raio)/dt
				var tang := Vector3(-sin(t), 0, cos(t))
				nv = (dir * nn.x * rr + tang * dw + Vector3.UP * nn.y * rr).normalized()
				rowp.append(Vector3(rr * cos(t), pr.y, rr * sin(t)))
			else:
				rowp.append(Vector3(pr.x * cos(t), pr.y, pr.x * sin(t)))
			rown.append(nv)
		pos.append(rowp)
		nor.append(rown)
	for i in n - 1:
		for j in seg:
			var quad := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			for q in [0, 2, 1, 0, 3, 2]:
				var pi: int = quad[q][0]
				var pj: int = quad[q][1]
				var t := a0 + (a1 - a0) * float(pj) / seg
				st.set_normal(nor[pi][pj])
				if uvf.is_valid():
					st.set_uv(uvf.call(t, (prof[pi] as Vector2).y))
				if col.size() == n:
					st.set_color(Color(1, 1, 1, float(col[pi])))
				st.add_vertex(pos[pi][pj])

## rosca: filete em hélice em volta do eixo (dep > 0 para fora, < 0 para dentro), pontas afinando
func _helix(st: SurfaceTool, r0: float, dep: float, ys: float, pitch: float, turns: float, wid: float, thick: float) -> void:
	var ns := roundi(turns * 40.0)
	var rings := []
	for k in ns + 1:
		var f := float(k) / ns
		var t := f * turns * TAU
		var taper := smoothstep(0.0, 0.12, f) * smoothstep(1.0, 0.88, f)
		var y := ys + pitch * turns * f
		var dir := Vector3(cos(t), 0, sin(t))
		var lo := dir * r0 + Vector3.UP * (y - wid * 0.5)
		var hi := dir * r0 + Vector3.UP * (y + wid * 0.5)
		var tip := dir * (r0 + dep * taper) + Vector3.UP * y
		rings.append([lo, tip, hi, dir])
	for k in ns:
		var A: Array = rings[k]
		var B: Array = rings[k + 1]
		# dois lados do filete: de baixo (lo-tip) e de cima (tip-hi)
		for side in 2:
			var p0: Vector3 = A[side]
			var p1: Vector3 = A[side + 1]
			var q0: Vector3 = B[side]
			var q1: Vector3 = B[side + 1]
			var nrm := (q0 - p0).cross(p1 - p0).normalized()
			var out := (A[3] as Vector3) * signf(dep)
			if nrm.dot(out) < 0.0:
				nrm = -nrm
			var tri := [p0, p1, q1, p0, q1, q0]
			# o sentido dos triângulos acompanha a normal (frente no Godot = horário visto de fora)
			if (p1 - p0).cross(q1 - p0).dot(nrm) > 0.0:
				tri = [p0, q1, p1, p0, q0, q1]
			for v in tri:
				st.set_normal(nrm)
				if thick >= 0.0:
					st.set_color(Color(1, 1, 1, thick))
				st.add_vertex(v)

## comprimido (disco com as faces abauladas), eixo Y
func _tablet(st: SurfaceTool, xf: Transform3D, seg: int, fine: bool) -> void:
	var h := PILL_H * 0.5
	var prof: Array
	if fine:
		prof = [Vector2(0, -h), Vector2(0.0025, -h * 0.93), Vector2(0.004, -h * 0.76), Vector2(0.0047, -h * 0.52),
			Vector2(PILL_R, -h * 0.19), Vector2(PILL_R, h * 0.19), Vector2(0.0047, h * 0.52), Vector2(0.004, h * 0.76),
			Vector2(0.0025, h * 0.93), Vector2(0, h)]
	else:
		prof = [Vector2(0, -h), Vector2(0.004, -h * 0.76), Vector2(PILL_R, -h * 0.19), Vector2(PILL_R, h * 0.19),
			Vector2(0.004, h * 0.76), Vector2(0, h)]
	var tmp := SurfaceTool.new()
	tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(tmp, prof, 0.0, TAU, seg)
	var m := tmp.commit()
	st.append_from(m, 0, xf)

## pilha de comprimidos: cai tudo dentro do frasco com física (em escala 20x: a física não gosta de coisa
## de milímetros) e guarda onde cada um parou. Os do meio da pilha (escondidos pelos outros) ficam de fora.
func _pile() -> Array:
	const K := 20.0
	var w := Node3D.new()
	root.add_child(w)
	var sb := StaticBody3D.new()
	w.add_child(sb)
	var fl := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4, 0.4, 4)
	fl.shape = bs
	fl.position = Vector3(0, YIN * K - 0.2, 0)
	sb.add_child(fl)
	const NW := 36
	for i in NW:
		var a := TAU * i / NW
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(0.4, 6.0, 2.0 * RIN * K * tan(PI / NW) + 0.03)
		cs.shape = b
		cs.position = Vector3(cos(a), 0, sin(a)) * (RIN * K + 0.2) + Vector3(0, 3.0, 0)
		cs.rotation = Vector3(0, -a, 0)
		sb.add_child(cs)
	var rng := RandomNumberGenerator.new()
	rng.seed = 50
	var bodies := []
	var pmat := PhysicsMaterial.new()
	pmat.friction = 0.55
	pmat.bounce = 0.05
	for i in N_PILLS:
		var rb := RigidBody3D.new()
		var sh := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = PILL_R * K
		cy.height = PILL_H * K
		sh.shape = cy
		rb.add_child(sh)
		rb.mass = 1.0
		rb.physics_material_override = pmat
		w.add_child(rb)
		var ang := rng.randf() * TAU
		var rad := sqrt(rng.randf()) * (RIN - PILL_R - 0.001) * K
		rb.global_transform = Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)),
			Vector3(cos(ang) * rad, YIN * K + 0.3 + i * 0.09, sin(ang) * rad))
		bodies.append(rb)
	for f in 900:
		await physics_frame
	var out := []
	var ytop := 0.0
	for rb in bodies:
		var t: Transform3D = (rb as RigidBody3D).global_transform
		var p := t.origin / K
		if Vector2(p.x, p.z).length() > RIN + 0.002 or p.y < 0.0:
			push_warning("comprimido fora do frasco: %s" % p)
			continue
		out.append(Transform3D(t.basis.orthonormalized(), p))
		ytop = maxf(ytop, p.y)
	# fica: perto do vidro (dá para ver por fora) ou na camada de cima (aparece pela boca e pelo ombro)
	var kept := out.filter(func(t: Transform3D) -> bool:
		return Vector2(t.origin.x, t.origin.z).length() > RIN - PILL_R * 1.6 or t.origin.y > ytop - PILL_R * 1.1)
	print("pilha: ", out.size(), " comprimidos, topo a ", snappedf(ytop * 100.0, 0.01), " cm; ", kept.size(), " aparecem")
	_ytop = ytop
	w.queue_free()
	return kept
