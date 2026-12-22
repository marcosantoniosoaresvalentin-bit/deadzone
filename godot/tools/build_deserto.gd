## CÂNION RUBRO — monta o mapa do deserto (2 x 2 km, 50 jogadores) em blocos de 256 m (res://map_deserto/tiles), no
## mesmo formato do mapa da ilha (scripts/map.gd): terreno com colisão em mapa de alturas, asfalto e ferrovia, pontes,
## lago do oásis, prédios (casca, interior de cada prédio, recortes), objetos, decoração repetida em MultiMesh e as
## colisões; e os dados do jogo (portas, vidros, pontos de loot, escadas). Ferramenta: não vai para o jogo.
## Uso (de dentro de godot/):
##   python3 tools/deserto/terreno.py && python3 tools/deserto/texturas.py
##   godot --headless --path . -s res://tools/build_deserto.gd -- prep      (Texture2DArray, .import, materiais)
##   godot --headless --path . --import
##   godot --headless --path . -s res://tools/build_deserto.gd              (blocos e dados)
extends SceneTree

const KIT = preload("res://tools/deserto/kit.gd")
const OBJ = preload("res://tools/deserto/objetos.gd")
const DADOS := "res://tools/deserto/dados/"
const OUT := "res://map_deserto/"
const TILE := 256.0
const TOPO_LASTRO := 0.22      # topo das pedras da ferrovia acima do perfil dela
const TOPO_TRILHO := 0.52      # topo do trilho (onde as rodas dos vagões encostam)
const BITOLA := 0.8            # meia bitola
const LOD_MIN := 3000          # malhas com mais triângulos que isso ganham LOD automático

## decoração repetida: [variantes, alcance (m), colisão, raio do pé (m), sombra, pedaço (m)]
const DECO := {
	"arbusto": [2, 170.0, false, 0.5, false, 128.0],
	"cacto_bola": [1, 150.0, false, 0.45, false, 128.0],
	"pedra": [2, 280.0, true, 0.6, false, 128.0],
	"cacto": [2, 420.0, true, 0.35, true, 256.0],
	"arvore_seca": [2, 520.0, true, 0.3, true, 256.0],
	"pedra_grande": [2, 900.0, true, 2.0, true, 256.0],
	"palmeira": [2, 700.0, true, 0.3, true, 256.0],
}

var S := 4.0
var EXT := 1280.0
var N := 641
var H := PackedFloat32Array()
var SPL := PackedByteArray()
var EXB := PackedByteArray()
var L: Dictionary = {}
var K
var ob
var m_pred: Material
var m_rec: Material
var m_terr: Material
var m_agua: Material
var RP := PackedVector2Array()     # ferrovia (para os vagões)
var RH := PackedFloat32Array()
var deco_mesh := {}                # "tipo_v" -> ArrayMesh
var deco_dados := {}               # "tipo_v" -> {conc, col}
var deco_inst := {}                # bloco -> pedaço -> "tipo_v" -> [Transform3D]
var conta := {}

func _init() -> void:
	if OS.get_cmdline_user_args().has("prep"):
		_prep()
	else:
		_monta()
	quit()

# ================================================================ preparação (texturas e materiais)
func _prep() -> void:
	for p in [OUT + "mats", OUT + "tiles", OUT + "deco"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(p))
	var cam := DADOS + "camadas/"
	var lista: Array = []
	for f in DirAccess.get_files_at(cam):
		if f.ends_with(".png"):
			lista.append(f)
	lista.sort()        # predios_00..30 e depois recorte_00..01 (mesma ordem do kit.gd CAMADA)
	var big := Image.create(512, 512 * lista.size(), false, Image.FORMAT_RGBA8)
	for i in lista.size():
		var im := Image.load_from_file(ProjectSettings.globalize_path(cam + String(lista[i])))
		im.convert(Image.FORMAT_RGBA8)
		if im.get_width() != 512 or im.get_height() != 512:
			im.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		big.blit_rect(im, Rect2i(0, 0, 512, 512), Vector2i(0, i * 512))
	big.save_png(ProjectSettings.globalize_path(OUT + "tex/predios_array.png"))
	print("camadas ", lista.size(), " ", lista)
	_imp_array(OUT + "tex/predios_array.png", lista.size())
	for f in ["chao_seco", "chao_areia", "chao_rocha", "chao_barro", "chao_terra", "porta"]:
		_imp_tex(OUT + "tex/" + f + ".png", true)
	_imp_tex(OUT + "tex/chao_camadas.png", false)
	# materiais
	_tres(OUT + "mats/predios.tres", "ShaderMaterial", [["Shader", OUT + "shaders/predios.gdshader"], ["CompressedTexture2DArray", OUT + "tex/predios_array.png"]],
		"shader = ExtResource(\"1\")\nshader_parameter/tex = ExtResource(\"2\")\n")
	_tres(OUT + "mats/recorte.tres", "ShaderMaterial", [["Shader", OUT + "shaders/predios_recorte.gdshader"], ["CompressedTexture2DArray", OUT + "tex/predios_array.png"]],
		"shader = ExtResource(\"1\")\nshader_parameter/tex = ExtResource(\"2\")\n")
	var ext := [["Shader", OUT + "shaders/terreno.gdshader"]]
	var props := "shader = ExtResource(\"1\")\n"
	var nomes := ["seco", "areia", "rocha", "barro", "terra", "camadas"]
	for i in nomes.size():
		ext.append(["Texture2D", OUT + "tex/chao_" + String(nomes[i]) + ".png"])
		props += "shader_parameter/t_%s = ExtResource(\"%d\")\n" % [nomes[i], i + 2]
	_tres(OUT + "mats/terreno.tres", "ShaderMaterial", ext, props)
	_tres(OUT + "mats/agua.tres", "ShaderMaterial", [["Shader", OUT + "shaders/agua.gdshader"]], "shader = ExtResource(\"1\")\n")
	_tres(OUT + "mats/porta.tres", "StandardMaterial3D", [["Texture2D", OUT + "tex/porta.png"]],
		"albedo_color = Color(1, 1, 1, 1)\nalbedo_texture = ExtResource(\"1\")\nroughness = 0.65\ntexture_filter = 5\n")
	_tres(OUT + "mats/macaneta.tres", "StandardMaterial3D", [], "albedo_color = Color(0.788235, 0.698039, 0.478431, 1)\nmetallic = 0.8\nroughness = 0.3\n")
	_tres(OUT + "mats/vidro.tres", "StandardMaterial3D", [], "transparency = 1\ncull_mode = 2\nalbedo_color = Color(0.56, 0.7, 0.76, 0.42)\nmetallic = 0.2\nroughness = 0.05\n")
	_tres(OUT + "mats/vidro2.tres", "StandardMaterial3D", [], "transparency = 1\ncull_mode = 2\nalbedo_color = Color(0.75, 0.84, 0.88, 0.2)\nmetallic = 0.2\nroughness = 0.05\n")
	print("PREP OK")

func _tres(path: String, tipo: String, ext: Array, props: String) -> void:
	var s := "[gd_resource type=\"%s\" load_steps=%d format=3]\n\n" % [tipo, ext.size() + 1]
	for i in ext.size():
		s += "[ext_resource type=\"%s\" path=\"%s\" id=\"%d\"]\n" % [ext[i][0], ext[i][1], i + 1]
	if not ext.is_empty():
		s += "\n"
	s += "[resource]\n" + props
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(s)
	f.close()

func _imp_tex(path: String, vram: bool) -> void:
	var s := "[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[params]\n\n"
	s += "compress/mode=%d\n" % (2 if vram else 0)
	s += "compress/high_quality=false\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\n"
	s += "compress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\n"
	s += "mipmaps/generate=%s\nmipmaps/limit=-1\n" % ("true" if vram else "false")
	s += "roughness/mode=0\nroughness/src_normal=\"\"\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\n"
	s += "process/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\n"
	s += "process/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\n"
	s += "detect_3d/compress_to=%d\n" % (1 if vram else 0)
	var f := FileAccess.open(path + ".import", FileAccess.WRITE)
	f.store_string(s)
	f.close()

func _imp_array(path: String, n: int) -> void:
	var s := "[remap]\n\nimporter=\"2d_array_texture\"\ntype=\"CompressedTexture2DArray\"\n\n[params]\n\n"
	s += "compress/mode=2\ncompress/high_quality=false\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\n"
	s += "compress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/channel_pack=0\nmipmaps/generate=true\n"
	s += "mipmaps/limit=-1\nslices/horizontal=1\nslices/vertical=%d\n" % n
	var f := FileAccess.open(path + ".import", FileAccess.WRITE)
	f.store_string(s)
	f.close()

# ================================================================ dados
func _carrega() -> void:
	L = JSON.parse_string(FileAccess.get_file_as_string(DADOS + "layout.json"))
	S = float(L.S)
	EXT = float(L.EXT)
	N = int(L.N)
	H = FileAccess.get_file_as_bytes(DADOS + "h.bin").to_float32_array()
	SPL = FileAccess.get_file_as_bytes(DADOS + "spl.bin")
	EXB = FileAccess.get_file_as_bytes(DADOS + "ext.bin")
	assert(H.size() == N * N and SPL.size() == N * N * 4 and EXB.size() == N * N * 2)
	for r in L.estradas:
		_limpa_pontes(r)
	_limpa_pontes(L.ferrovia)
	var f: Dictionary = L.ferrovia
	for k in (f.p as Array).size():
		RP.append(Vector2(float(f.p[k][0]), float(f.p[k][1])))
		RH.append(float(f.h[k]))

## trechos marcados como ponte na beira do mapa (fora da borda, onde a linha sai da grade) não são pontes
func _limpa_pontes(r: Dictionary) -> void:
	var p: Array = r.p
	var pt: Array = r.ponte
	var n := pt.size()
	var k := 0
	while k < n:
		if int(pt[k]) == 0:
			k += 1
			continue
		var a := k
		var beira := false
		while k < n and int(pt[k]) == 1:
			if absf(float(p[k][0])) > EXT - 60.0 or absf(float(p[k][1])) > EXT - 60.0:
				beira = true
			k += 1
		if beira:
			for q in range(a, k):
				pt[q] = 0

func hg(i: int, j: int) -> float:
	return H[clampi(j, 0, N - 1) * N + clampi(i, 0, N - 1)]

## altura do chão em (x, z), igual aos triângulos da malha do terreno (a, a+1, a+w / a+1, a+w+1, a+w)
func altura(x: float, z: float) -> float:
	var fx := (x + EXT) / S
	var fz := (z + EXT) / S
	var i := clampi(floori(fx), 0, N - 2)
	var j := clampi(floori(fz), 0, N - 2)
	var u := clampf(fx - i, 0.0, 1.0)
	var v := clampf(fz - j, 0.0, 1.0)
	var h00 := hg(i, j)
	var h10 := hg(i + 1, j)
	var h01 := hg(i, j + 1)
	var h11 := hg(i + 1, j + 1)
	if u + v <= 1.0:
		return h00 + (h10 - h00) * u + (h01 - h00) * v
	return h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v)

func normal_em(x: float, z: float) -> Vector3:
	return Vector3(altura(x - 1.0, z) - altura(x + 1.0, z), 2.0, altura(x, z - 1.0) - altura(x, z + 1.0)).normalized()

## topo do trilho mais perto de (x, z) (vagões em cima dos trilhos)
func trilho_y(x: float, z: float) -> float:
	var q := Vector2(x, z)
	var best := INF
	var bi := 0
	for i in RP.size():
		var dd := RP[i].distance_squared_to(q)
		if dd < best:
			best = dd
			bi = i
	return RH[bi] + TOPO_TRILHO

# ================================================================ montagem
func _monta() -> void:
	var t0 := Time.get_ticks_msec()
	_carrega()
	m_pred = load(OUT + "mats/predios.tres")
	m_rec = load(OUT + "mats/recorte.tres")
	m_terr = load(OUT + "mats/terreno.tres")
	m_agua = load(OUT + "mats/agua.tres")
	K = KIT.new()
	ob = OBJ.new()
	ob.alt = altura
	ob.trilho = trilho_y
	var es: Array = []
	for r in L.estradas:
		var pts: Array = []
		for q in r.p:
			pts.append(Vector2(float(q[0]), float(q[1])))
		es.append([pts, float(r.w)])
	ob.estradas = es
	# prédios (as malhas de dentro de cada um num pedaço só dele: o alcance conta do meio do prédio)
	for pb in L.predios:
		K.cel_fixo = "p%d" % int(pb.id)
		ob.predio(K, pb)
	K.cel_fixo = ""
	print("predios ", (Time.get_ticks_msec() - t0) / 1000.0, " s ", ob.conta)
	# modelos da decoração (MultiMesh) e objetos
	_deco_malhas()
	for o in L.objetos:
		var tipo := String(o[0])
		if DECO.has(tipo):
			_poe_deco(o)
		else:
			ob.objeto(K, o)
	print("objetos ", (Time.get_ticks_msec() - t0) / 1000.0, " s ", ob.conta_obj)
	_asfalto()
	_ferrovia()
	_pontes()
	K.fecha_vidros()
	print("estradas ", (Time.get_ticks_msec() - t0) / 1000.0, " s")
	var nomes: Array = []
	var tot := {}
	for tz in range(floori(-EXT / TILE), ceili(EXT / TILE)):
		for tx in range(floori(-EXT / TILE), ceili(EXT / TILE)):
			var k := _bloco(tx, tz, tot)
			if k != "":
				nomes.append(k)
	var f := FileAccess.open(OUT + "tiles.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(nomes))
	f.close()
	_dados()
	print("TOTAL ", tot)
	print("PRONTO ", nomes.size(), " blocos em ", (Time.get_ticks_msec() - t0) / 1000.0, " s")

# ---------------------------------------------------------------- decoração
func _deco_malhas() -> void:
	for tipo in DECO:
		for v in int(DECO[tipo][0]):
			var r: Dictionary = ob.deco(tipo, v)
			var am := ArrayMesh.new()
			var pm = r.pred
			if pm.i.size() > 0:
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, KIT.arrays(pm, Vector3.ZERO))
				am.surface_set_material(am.get_surface_count() - 1, m_pred)
			var rm = r.rec
			if rm.i.size() > 0:
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, KIT.arrays(rm, Vector3.ZERO))
				am.surface_set_material(am.get_surface_count() - 1, m_rec)
			var tv := "%s_%d" % [tipo, v]
			var path := OUT + "deco/" + tv + ".res"
			ResourceSaver.save(am, path)
			deco_mesh[tv] = load(path)
			deco_dados[tv] = {"conc": r.conc, "col": r.col}
			print("deco ", tv, " tris ", (pm.i.size() + rm.i.size()) / 3, " col ", (r.col as Array).size(), " conc ", (r.conc as PackedVector3Array).size() / 3)

func _poe_deco(o: Array) -> void:
	var tipo := String(o[0])
	var x := float(o[1])
	var z := float(o[2])
	var rot := float(o[3])
	var esc := float(o[4])
	var cfg: Array = DECO[tipo]
	var v := absi(hash(Vector2i(roundi(x * 10.0), roundi(z * 10.0)))) % int(cfg[0])
	var tv := "%s_%d" % [tipo, v]
	var rr := float(cfg[3]) * esc
	var y := altura(x, z)
	for i in 4:
		y = minf(y, altura(x + cos(i * PI * 0.5) * rr, z + sin(i * PI * 0.5) * rr))
	y -= 0.04
	var xf := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(esc, esc, esc)), Vector3(x, y, z))
	var tk := "%d_%d" % [floori(x / TILE), floori(z / TILE)]
	var cs := float(cfg[5])
	var ck := "%d_%d" % [floori(x / cs), floori(z / cs)]
	if not deco_inst.has(tk):
		deco_inst[tk] = {}
	var porb: Dictionary = deco_inst[tk]
	if not porb.has(ck):
		porb[ck] = {}
	var porc: Dictionary = porb[ck]
	if not porc.has(tv):
		porc[tv] = []
	(porc[tv] as Array).append(xf)
	conta[tv] = int(conta.get(tv, 0)) + 1
	if bool(cfg[2]) and (tipo != "pedra" or esc >= 0.9):
		K.sel(Vector3(x, 0, z))
		var dd: Dictionary = deco_dados[tv]
		var conc: PackedVector3Array = dd.conc
		for q in conc.size():
			K.cur.conc.append(xf * conc[q])
		for cb in dd.col:
			var bxf: Transform3D = xf * (cb[0] as Transform3D)
			K.col(Transform3D(bxf.basis.orthonormalized(), bxf.origin), (cb[1] as Vector3) * esc)

# ---------------------------------------------------------------- asfalto
func _perto(pts: PackedVector2Array, q: Vector2, r: float) -> bool:
	var r2 := r * r
	for p in pts:
		if p.distance_squared_to(q) < r2:
			return true
	return false

func _asfalto() -> void:
	K.alvo = "estr"
	K.tinta = Color.WHITE
	var rodovia := PackedVector2Array()
	var ri := 0
	for r in L.estradas:
		if String(r.tipo) != "asfalto":
			continue
		var w := float(r.w)
		var P: Array = []
		var Hs: Array = []
		var Bs: Array = []
		for k in (r.p as Array).size():
			var q := Vector2(float(r.p[k][0]), float(r.p[k][1]))
			if absf(q.x) > EXT - 1.0 or absf(q.y) > EXT - 1.0:
				continue
			P.append(q)
			Hs.append(float(r.h[k]))
			Bs.append(int(r.ponte[k]))
		if ri == 0:
			for q in P:
				rodovia.append(q)
		else:
			# o acesso começa/termina na beira da rodovia (sem pintar por cima dela)
			var a := 0
			var b := P.size() - 1
			while a < b and _perto(rodovia, P[a], 4.2):
				a += 1
			while b > a and _perto(rodovia, P[b], 4.2):
				b -= 1
			P = P.slice(a, b + 1)
			Hs = Hs.slice(a, b + 1)
			Bs = Bs.slice(a, b + 1)
		_faixa_asfalto(P, Hs, Bs, w, 0.05 + 0.012 * ri)
		ri += 1

func _faixa_asfalto(P: Array, Hs: Array, Bs: Array, w: float, lift: float) -> void:
	var n := P.size()
	if n < 2:
		return
	var NC := 4
	var dist := 0.0
	var prev: Array = []
	for k in n:
		var t: Vector2 = ((P[mini(k + 1, n - 1)] as Vector2) - (P[maxi(k - 1, 0)] as Vector2)).normalized()
		var lft := Vector2(-t.y, t.x)
		if k > 0:
			dist += (P[k] as Vector2).distance_to(P[k - 1])
		var row: Array = []
		for c in NC + 1:
			var s := -w * 0.5 + w * float(c) / NC
			var q: Vector2 = (P[k] as Vector2) + lft * s
			var y := 0.0
			var nn := Vector3.UP
			if int(Bs[k]) == 1:
				y = float(Hs[k]) + 0.03
			else:
				y = altura(q.x, q.y) + lift
				nn = normal_em(q.x, q.y)
			row.append([Vector3(q.x, y, q.y), nn, Vector2(float(c) / NC, dist / 8.0)])
		if k > 0:
			var mid: Vector2 = ((P[k] as Vector2) + (P[k - 1] as Vector2)) * 0.5
			K.sel(Vector3(mid.x, 0, mid.y))
			for c in NC:
				var a0: Array = prev[c]
				var a1: Array = prev[c + 1]
				var b1: Array = row[c + 1]
				var b0: Array = row[c]
				K.quad_n("estrada", [a0[0], a1[0], b1[0], b0[0]], [a0[1], a1[1], b1[1], b0[1]], [a0[2], a1[2], b1[2], b0[2]])
		prev = row

# ---------------------------------------------------------------- ferrovia
func _ferrovia() -> void:
	var f: Dictionary = L.ferrovia
	var P: Array = []
	var Hs: Array = []
	var Bs: Array = []
	for k in (f.p as Array).size():
		var q := Vector2(float(f.p[k][0]), float(f.p[k][1]))
		if absf(q.x) > EXT - 1.0 or absf(q.y) > EXT - 1.0:
			continue
		P.append(q)
		Hs.append(float(f.h[k]))
		Bs.append(int(f.ponte[k]))
	var n := P.size()
	K.alvo = "estr"
	K.tinta = Color.WHITE
	var prev := {}
	var dist := 0.0
	var prox_dorm := 0.5
	for k in n:
		var q: Vector2 = P[k]
		var t: Vector2 = ((P[mini(k + 1, n - 1)] as Vector2) - (P[maxi(k - 1, 0)] as Vector2)).normalized()
		var lft := Vector2(-t.y, t.x)
		var y := float(Hs[k])
		var row := {"q": q, "l": lft, "y": y}
		if k > 0:
			var A: Dictionary = prev
			var mid: Vector2 = (q + (A.q as Vector2)) * 0.5
			K.sel(Vector3(mid.x, 0, mid.y))
			var ponte := int(Bs[k]) == 1 and int(Bs[k - 1]) == 1
			if not ponte:
				var p_bl := _pp(A, -2.2, -0.12)
				var p_tl := _pp(A, -1.5, TOPO_LASTRO)
				var p_tr := _pp(A, 1.5, TOPO_LASTRO)
				var p_br := _pp(A, 2.2, -0.12)
				var q_bl := _pp(row, -2.2, -0.12)
				var q_tl := _pp(row, -1.5, TOPO_LASTRO)
				var q_tr := _pp(row, 1.5, TOPO_LASTRO)
				var q_br := _pp(row, 2.2, -0.12)
				var cl := Color(0.92, 0.86, 0.8)
				K.face("cascalho", p_tl, p_tr, q_tr, q_tl, cl)
				K.face("cascalho", p_bl, p_tl, q_tl, q_bl, cl)
				K.face("cascalho", p_tr, p_br, q_br, q_tr, cl)
				K.col_quad(p_tl, p_tr, q_tr, q_tl)
				K.col_quad(p_bl, p_tl, q_tl, q_bl)
				K.col_quad(p_tr, p_br, q_br, q_tr)
			# trilhos
			for sd: float in [-BITOLA, BITOLA]:
				var y0 := TOPO_LASTRO + 0.15
				var a_l := _pp(A, sd - 0.036, TOPO_TRILHO)
				var a_r := _pp(A, sd + 0.036, TOPO_TRILHO)
				var b_l := _pp(row, sd - 0.036, TOPO_TRILHO)
				var b_r := _pp(row, sd + 0.036, TOPO_TRILHO)
				K.face("metal", a_l, a_r, b_r, b_l, Color(0.85, 0.83, 0.8))
				K.face("metal", _pp(A, sd - 0.036, y0), a_l, b_l, _pp(row, sd - 0.036, y0), Color(0.55, 0.45, 0.38))
				K.face("metal", a_r, _pp(A, sd + 0.036, y0), _pp(row, sd + 0.036, y0), b_r, Color(0.55, 0.45, 0.38))
			# dormentes a cada 1 m
			var seg := (q - (A.q as Vector2)).length()
			while prox_dorm <= dist + seg:
				var f2 := (prox_dorm - dist) / maxf(seg, 0.001)
				var cq: Vector2 = (A.q as Vector2).lerp(q, f2)
				var cy := lerpf(float(A.y), y, f2)
				var td := (q - (A.q as Vector2)).normalized()
				var ld := Vector2(-td.y, td.x)
				_dormente(cq, cy, td, ld)
				prox_dorm += 1.0
			dist += seg
		prev = row
	K.alvo = "pred"

func _pp(r: Dictionary, s: float, dy: float) -> Vector3:
	var q: Vector2 = r.q
	var l: Vector2 = r.l
	return Vector3(q.x + l.x * s, float(r.y) + dy, q.y + l.y * s)

func _dormente(q: Vector2, y: float, t: Vector2, l: Vector2) -> void:
	var y0 := y + TOPO_LASTRO
	var y1 := y0 + 0.15
	var c := Color(0.62, 0.55, 0.48)
	var P := func(s: float, a: float, yy: float) -> Vector3:
		return Vector3(q.x + l.x * s + t.x * a, yy, q.y + l.y * s + t.y * a)
	K.face("madeira_escura", P.call(-1.3, -0.11, y1), P.call(1.3, -0.11, y1), P.call(1.3, 0.11, y1), P.call(-1.3, 0.11, y1), c)
	K.face("madeira_escura", P.call(-1.3, -0.11, y0), P.call(1.3, -0.11, y0), P.call(1.3, -0.11, y1), P.call(-1.3, -0.11, y1), c * 0.85)
	K.face("madeira_escura", P.call(1.3, 0.11, y0), P.call(-1.3, 0.11, y0), P.call(-1.3, 0.11, y1), P.call(1.3, 0.11, y1), c * 0.85)

# ---------------------------------------------------------------- pontes
func _pontes() -> void:
	K.alvo = "pred"
	K.tinta = Color.WHITE
	for r in L.estradas:
		_trechos(r.p, r.h, r.ponte, float(r.w), String(r.tipo))
	var f: Dictionary = L.ferrovia
	_trechos(f.p, f.h, f.ponte, 4.0, "trem")

func _trechos(p: Array, h: Array, pt: Array, w: float, tipo: String) -> void:
	var n := p.size()
	var k := 0
	while k < n:
		if int(pt[k]) == 0:
			k += 1
			continue
		var a := k
		while k < n and int(pt[k]) == 1:
			k += 1
		_ponte(p, h, maxi(a - 1, 0), mini(k, n - 1), w, tipo)

func _ponte(p: Array, h: Array, a: int, b: int, w: float, tipo: String) -> void:
	var n := p.size()
	var trem := tipo == "trem"
	var half := w * 0.5
	var calc := 0.0 if trem else 0.6
	var par := 0.4 if trem else 0.3
	var hw := half + calc + par
	var topo := 1.6 if trem else 1.05     # parapeito / viga lateral
	var piso := TOPO_LASTRO if trem else 0.0
	var cc := Color(0.86, 0.8, 0.74)
	var rows: Array = []
	for k in range(a, b + 1):
		var q := Vector2(float(p[k][0]), float(p[k][1]))
		var q0 := Vector2(float(p[maxi(k - 1, 0)][0]), float(p[maxi(k - 1, 0)][1]))
		var q1 := Vector2(float(p[mini(k + 1, n - 1)][0]), float(p[mini(k + 1, n - 1)][1]))
		var t := (q1 - q0).normalized()
		rows.append({"q": q, "l": Vector2(-t.y, t.x), "t": t, "y": float(h[k])})
	for i in range(1, rows.size()):
		var A: Dictionary = rows[i - 1]
		var B: Dictionary = rows[i]
		var mid: Vector2 = ((A.q as Vector2) + (B.q as Vector2)) * 0.5
		K.sel(Vector3(mid.x, 0, mid.y))
		# laje: embaixo e os dois lados de fora (até o topo do parapeito / viga)
		_fc("concreto", _pp(A, hw, -0.9), _pp(A, -hw, -0.9), _pp(B, -hw, -0.9), _pp(B, hw, -0.9), cc * 0.8)
		_fc("concreto", _pp(A, -hw, -0.9), _pp(A, -hw, topo), _pp(B, -hw, topo), _pp(B, -hw, -0.9), cc)
		_fc("concreto", _pp(A, hw, topo), _pp(A, hw, -0.9), _pp(B, hw, -0.9), _pp(B, hw, topo), cc)
		var hi := hw - par
		if trem:
			_fc("concreto", _pp(A, -hi, piso), _pp(A, hi, piso), _pp(B, hi, piso), _pp(B, -hi, piso), cc * 0.9)
		else:
			if tipo != "asfalto":
				# tábuas (estrada de terra)
				_fc("madeira_escura", _pp(A, -half, piso), _pp(A, half, piso), _pp(B, half, piso), _pp(B, -half, piso), Color(0.8, 0.7, 0.6))
			else:
				K.col_quad(_pp(A, -half, piso), _pp(A, half, piso), _pp(B, half, piso), _pp(B, -half, piso))
			# calçadas
			_fc("concreto", _pp(A, -hi, 0.2), _pp(A, -half, 0.2), _pp(B, -half, 0.2), _pp(B, -hi, 0.2), cc)
			_fc("concreto", _pp(A, half, 0.2), _pp(A, hi, 0.2), _pp(B, hi, 0.2), _pp(B, half, 0.2), cc)
			_fc("concreto", _pp(A, -half, 0.2), _pp(A, -half, 0.0), _pp(B, -half, 0.0), _pp(B, -half, 0.2), cc * 0.9)
			_fc("concreto", _pp(A, half, 0.0), _pp(A, half, 0.2), _pp(B, half, 0.2), _pp(B, half, 0.0), cc * 0.9)
		# parapeito / viga: face de dentro e topo
		var base := piso if trem else 0.2
		var mt := "metal_escuro" if trem else "concreto"
		var ct := Color(0.5, 0.36, 0.3) if trem else cc
		_fc(mt, _pp(A, -hi, topo), _pp(A, -hi, base), _pp(B, -hi, base), _pp(B, -hi, topo), ct)
		_fc(mt, _pp(A, hi, base), _pp(A, hi, topo), _pp(B, hi, topo), _pp(B, hi, base), ct)
		_fc(mt, _pp(A, -hw, topo), _pp(A, -hi, topo), _pp(B, -hi, topo), _pp(B, -hw, topo), ct)
		_fc(mt, _pp(A, hi, topo), _pp(A, hw, topo), _pp(B, hw, topo), _pp(B, hi, topo), ct)
	# pilares a cada ~24 m (onde o chão está longe)
	var dist := 0.0
	var prox := 12.0
	for i in range(1, rows.size()):
		var A: Dictionary = rows[i - 1]
		var B: Dictionary = rows[i]
		var seg := ((B.q as Vector2) - (A.q as Vector2)).length()
		while prox <= dist + seg:
			var f2 := (prox - dist) / maxf(seg, 0.001)
			var q: Vector2 = (A.q as Vector2).lerp(B.q, f2)
			var y := lerpf(float(A.y), float(B.y), f2)
			var t: Vector2 = A.t
			var l := Vector2(-t.y, t.x)
			var g := minf(altura(q.x, q.y), minf(altura(q.x + l.x * hw, q.y + l.y * hw), altura(q.x - l.x * hw, q.y - l.y * hw)))
			if y - 0.9 - g > 1.2:
				K.sel(Vector3(q.x, 0, q.y))
				var bs := Basis(Vector3(-l.x, 0, -l.y), Vector3.UP, Vector3(t.x, 0, t.y))
				var alto := y - 0.9 - (g - 1.5)
				K.solido("concreto", Transform3D(bs, Vector3(q.x, g - 1.5 + alto * 0.5, q.y)), Vector3(hw * 2.0 - 1.2, alto, 1.4), cc * 0.92)
				K.solido("concreto", Transform3D(bs, Vector3(q.x, y - 1.2, q.y)), Vector3(hw * 2.0 + 0.2, 0.6, 1.9), cc * 0.85)
			prox += 24.0
		dist += seg
	# cabeceiras (fecham a ponta da laje que encosta no chão)
	for e in 2:
		var R: Dictionary = rows[0] if e == 0 else rows[rows.size() - 1]
		var t2: Vector2 = R.t * (-1.0 if e == 0 else 1.0)
		var q2: Vector2 = R.q
		K.sel(Vector3(q2.x, 0, q2.y))
		var a0 := _pp(R, -hw, -0.9)
		var a1 := _pp(R, hw, -0.9)
		var a2 := _pp(R, hw, topo)
		var a3 := _pp(R, -hw, topo)
		var nn := Vector3(t2.x, 0, t2.y)
		K.face_n("concreto", a0, a1, a2, a3, nn, cc * 0.85)

## face com colisão (as duas faces batem: predios_col é dos dois lados)
func _fc(m: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, cor: Color) -> void:
	K.face(m, a, b, c, d, cor)
	K.col_quad(a, b, c, d)

# ================================================================ blocos
func _terreno(tx: int, tz: int, C: Vector3) -> MeshInstance3D:
	var nq := int(TILE / S)
	var i0 := clampi(roundi((tx * TILE + EXT) / S), 0, N - 1)
	var j0 := clampi(roundi((tz * TILE + EXT) / S), 0, N - 1)
	var i1 := mini(i0 + nq, N - 1)
	var j1 := mini(j0 + nq, N - 1)
	if i1 <= i0 or j1 <= j0:
		return null
	var w := i1 - i0 + 1
	var d := j1 - j0 + 1
	var verts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var cols := PackedColorArray()
	var uv2 := PackedVector2Array()
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			verts.append(Vector3(-EXT + i * S, hg(i, j), -EXT + j * S) - C)
			nrm.append(Vector3(hg(i - 1, j) - hg(i + 1, j), 2.0 * S, hg(i, j - 1) - hg(i, j + 1)).normalized())
			var q := (j * N + i) * 4
			cols.append(Color(SPL[q] / 255.0, SPL[q + 1] / 255.0, SPL[q + 2] / 255.0, SPL[q + 3] / 255.0))
			var e := (j * N + i) * 2
			uv2.append(Vector2(EXB[e] / 255.0, EXB[e + 1] / 255.0))
	var idx := PackedInt32Array()
	for j in d - 1:
		for i in w - 1:
			var a := j * w + i
			idx.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	# LOD automático: de longe o bloco vira bem menos triângulos (grade de 4 m é cara: o mapa inteiro cabe na visão).
	# O Godot mantém todos os vértices da borda em cada nível, então não abre fresta entre blocos vizinhos.
	var imp := ImporterMesh.new()
	imp.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, m_terr)
	imp.generate_lods(25.0, 60.0, [])
	var mesh := imp.get_mesh()
	var mi := MeshInstance3D.new()
	mi.name = "terreno"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = C
	var body := StaticBody3D.new()
	body.name = "chao"
	var cs := CollisionShape3D.new()
	var hs := HeightMapShape3D.new()
	hs.map_width = w
	hs.map_depth = d
	var hd := PackedFloat32Array()
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			hd.append(hg(i, j) / S)
	hs.map_data = hd
	cs.shape = hs
	cs.scale = Vector3(S, S, S)
	cs.position = Vector3(-EXT + (i0 + (w - 1) * 0.5) * S, 0, -EXT + (j0 + (d - 1) * 0.5) * S) - C
	body.add_child(cs)
	mi.add_child(body)
	return mi

func _malha(m, C: Vector3, mat: Material, lod: bool) -> Mesh:
	var arr := KIT.arrays(m, C)
	if lod and m.i.size() / 3 >= LOD_MIN:
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mat)
		im.generate_lods(25.0, 60.0, [])
		return im.get_mesh()
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, mat)
	return am

func _mi(root: Node, pai: Node, nome: String, mesh: Mesh, C: Vector3, alcance: float, sombra: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nome
	mi.mesh = mesh
	mi.position = C
	mi.visibility_range_end = alcance
	if not sombra:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(mi)
	mi.owner = root
	return mi

func _bloco(tx: int, tz: int, tot: Dictionary) -> String:
	var key := "%d_%d" % [tx, tz]
	var C := Vector3((tx + 0.5) * TILE, 0, (tz + 0.5) * TILE)
	var root := Node3D.new()
	root.name = "t_" + key
	var st := {"tri_pred": 0, "tri_int": 0, "tri_rec": 0, "tri_estr": 0, "caixas": 0, "conc": 0, "inst": 0, "mm": 0}
	var t := _terreno(tx, tz, C)
	if t:
		root.add_child(t)
		t.owner = root
		for c in t.get_children():
			c.owner = root
			for cc in c.get_children():
				cc.owner = root
	var bl = K.blocos.get(key)
	if bl != null:
		if bl.pred.i.size() > 0:
			_mi(root, root, "predios", _malha(bl.pred, C, m_pred, true), C, 1500.0, true)
			st.tri_pred = bl.pred.i.size() / 3
		if bl.rec.i.size() > 0:
			_mi(root, root, "recorte", _malha(bl.rec, C, m_rec, false), C, 600.0, true)
			st.tri_rec = bl.rec.i.size() / 3
		if bl.estr.i.size() > 0:
			_mi(root, root, "estrada", _malha(bl.estr, C, m_pred, false), C, 1300.0, false)
			st.tri_estr = bl.estr.i.size() / 3
		for ck in bl.inte:
			var m = bl.inte[ck]
			if m.i.size() == 0:
				continue
			var nd := Node3D.new()
			nd.name = "dentro_" + String(ck)
			root.add_child(nd)
			nd.owner = root
			_mi(root, nd, "interior", _malha(m, C, m_pred, false), C, 70.0, false)
			st.tri_int += m.i.size() / 3
		if not bl.col.is_empty():
			var body := StaticBody3D.new()
			body.name = "colisao"
			root.add_child(body)
			body.owner = root
			for cb in bl.col:
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = cb[1]
				cs.shape = bs
				cs.transform = cb[0]
				body.add_child(cs)
				cs.owner = root
			st.caixas = bl.col.size()
		if bl.conc.size() > 0:
			var body := StaticBody3D.new()
			body.name = "predios_col"
			root.add_child(body)
			body.owner = root
			var sh := ConcavePolygonShape3D.new()
			sh.set_faces(bl.conc)
			sh.backface_collision = true
			var cs := CollisionShape3D.new()
			cs.shape = sh
			body.add_child(cs)
			cs.owner = root
			st.conc = bl.conc.size() / 3
	# decoração (MultiMesh por pedaço e tipo)
	if deco_inst.has(key):
		var porb: Dictionary = deco_inst[key]
		for ck in porb:
			var porc: Dictionary = porb[ck]
			for tv in porc:
				var xs: Array = porc[tv]
				var tipo := String(tv).rsplit("_", true, 1)[0]
				var cfg: Array = DECO[tipo]
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.instance_count = xs.size()
				mm.mesh = deco_mesh[tv]
				var lo := Vector2(INF, INF)
				var hi := Vector2(-INF, -INF)
				# sem tela (headless) o set_instance_transform não grava nada: monta o buffer na mão (12 floats por
				# instância: linhas da base + origem)
				var buf := PackedFloat32Array()
				buf.resize(xs.size() * 12)
				for q in xs.size():
					var xf: Transform3D = xs[q]
					var b: Basis = xf.basis
					var o: Vector3 = xf.origin - C
					var k := q * 12
					buf[k] = b.x.x; buf[k + 1] = b.y.x; buf[k + 2] = b.z.x; buf[k + 3] = o.x
					buf[k + 4] = b.x.y; buf[k + 5] = b.y.y; buf[k + 6] = b.z.y; buf[k + 7] = o.y
					buf[k + 8] = b.x.z; buf[k + 9] = b.y.z; buf[k + 10] = b.z.z; buf[k + 11] = o.z
					lo = Vector2(minf(lo.x, xf.origin.x), minf(lo.y, xf.origin.z))
					hi = Vector2(maxf(hi.x, xf.origin.x), maxf(hi.y, xf.origin.z))
				mm.buffer = buf
				var mmi := MultiMeshInstance3D.new()
				mmi.name = "inst_%s_%s" % [tv, ck]
				mmi.multimesh = mm
				mmi.position = C
				mmi.visibility_range_end = float(cfg[1]) + (hi - lo).length() * 0.5 + 6.0
				if not bool(cfg[4]):
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(mmi)
				mmi.owner = root
				st.inst += xs.size()
				st.mm += 1
	# lago
	var lg: Dictionary = L.lago
	if floori(float(lg.c[0]) / TILE) == tx and floori(float(lg.c[1]) / TILE) == tz:
		root.add_child(_lago(C))
		root.get_child(root.get_child_count() - 1).owner = root
	if root.get_child_count() == 0:
		root.free()
		return ""
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, OUT + "tiles/t_" + key + ".scn", ResourceSaver.FLAG_COMPRESS)
	root.free()
	for k2 in st:
		tot[k2] = int(tot.get(k2, 0)) + int(st[k2])
	if st.tri_pred + st.tri_int + st.inst > 0:
		print("bloco ", key, " ", st)
	return key

func _lago(C: Vector3) -> MeshInstance3D:
	var lg: Dictionary = L.lago
	var c := Vector2(float(lg.c[0]), float(lg.c[1]))
	var r := Vector2(float(lg.r[0]), float(lg.r[1])) * 1.15
	var y := float(lg.agua)
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var idx := PackedInt32Array()
	v.append(Vector3(c.x, y, c.y) - C)
	nn.append(Vector3.UP)
	var seg := 48
	for i in seg:
		var a := TAU * i / seg
		v.append(Vector3(c.x + cos(a) * r.x, y, c.y + sin(a) * r.y) - C)
		nn.append(Vector3.UP)
	for i in seg:
		idx.append_array([0, 1 + (i + 1) % seg, 1 + i])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, m_agua)
	var mi := MeshInstance3D.new()
	mi.name = "agua"
	mi.mesh = am
	mi.position = C
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 1500.0
	return mi

# ================================================================ dados do jogo
func _salva_meta(path: String, metas: Dictionary) -> void:
	var r := Resource.new()
	for k in metas:
		r.set_meta(k, metas[k])
	ResourceSaver.save(r, path)

func _dados() -> void:
	_salva_meta(OUT + "doors.res", {"d": K.portas, "n": 7})
	_salva_meta(OUT + "glass.res", {"v": K.vid_v, "o": K.vid_o, "m": K.vid_m})
	_salva_meta(OUT + "loot.res", {"pts": K.loot})
	var f := FileAccess.open(OUT + "ramps.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(K.rampas))
	f.close()
	var info := {"ext": EXT, "borda": L.borda, "lugares": L.lugares, "lago": L.lago, "chao_marcas": K.chao_marcas}
	f = FileAccess.open(OUT + "info.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(info))
	f.close()
	print("portas ", K.portas.size() / 7, " vidros ", K.vid_o.size() - 1, " loot ", K.loot.size() / 3, " escadas ", K.rampas.size(), " deco ", conta)
