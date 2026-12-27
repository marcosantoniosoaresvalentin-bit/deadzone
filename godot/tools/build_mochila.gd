## Ferramenta (roda no computador, não vai no jogo): as três mochilas, feitas do zero em código.
##  - nível 1: bolsinha pequena (uns 10 litros) cor areia: zíper, bolso da frente, elástico cruzado e uma fita de cada lado;
##  - nível 2: mochila tática verde-oliva (uns 25 litros): bolso da frente com etiqueta, painel de fitas (MOLLE),
##    bolsos de tela, duas fitas de compressão de cada lado e alça de mão;
##  - nível 3: mochila tática grande (uns 35 litros) verde escuro, no estilo da nível 2 e um pouco maior: bolso da frente
##    maior, bolsinho de zíper em cima, painel de fitas, bolsos de tela e duas fitas de compressão de cada lado.
## Cada nível grava (metros; fundo em y = 0, encosto em z = 0, frente da mochila para +z):
##  - mochilaN.res        mochila do chão (alças deitadas no encosto, pontas das fitas penduradas)
##  - mochilaN_corpo.res  só o corpo, que balança nas costas (scripts/mochila_fis.gd)
##  - mochilaN_alcas.res  alças que passam pelos ombros até o peito (presas ao tronco), na personagem feminina
##  - mochilaN_alcas_m.res as mesmas alças no corpo masculino
## O corpo e as alças levam em metadados os pontos de encaixe e as pontas soltas das fitas (que a física balança).
## Chaveiros (scripts/chaveiros.gd): seis argolinhas de metal presas por presilhas, duas na fita de compressão de cada
## lado e duas no bolso da frente; o corpo leva em "ganchos" onde cada chaveiro prende e o plano em que ele encosta.
## As alças levam em "baixo" o caminho da regulagem de baixo (do peito até o canto da mochila): ela fica numa superfície
## própria ("fita_baixo") porque, nas costas, a física a desenha esticando até o canto da mochila que balança.
## uso: godot --headless --path . -s res://tools/build_mochila.gd [-- --ch=m|f] [--out=pasta]
## --ch: só as alças (e regulagens de baixo) desse personagem (o corpo e a do chão são dos dois: só sem --ch);
## --out: outra pasta (conferência: comparar com as que estão no jogo sem mexer nelas)
extends SceneTree

const TEX := "res://assets/items/mochila_tecido.png"
## altura do fundo de cada nível nas costas do personagem masculino (m) e onde fica o encosto (z)
const Y0 := [1.16, 1.02, 0.95]
const ZB := -0.112
const PIVOT_Y := 1.4         # as alças saem do encosto nessa altura (m, personagem)
## caminho das alças (x, y, z; de frente para +z): do encosto, por cima do ombro, até o peito.
## HARN_F: personagem feminina, em metros no espaço dela (pose de descanso), medida por cima da camiseta dela em toda a
## largura da alça (o meio da alça 1 cm por fora do ponto mais alto embaixo dela): sai de dentro do encosto, sobe rente
## às costas, passa pelo trapézio, desce esticada até o busto e embaixo dele vai reta até a fivela. Cada nível converte com o encaixe
## dela (scripts/mochila.gd FIT["f"], _q2p): a mochila (e as alças) vão escaladas e no lugar dela
const HARN_F := [Vector3(0.0715, 1.3486, -0.1527), Vector3(0.0750, 1.4054, -0.1414), Vector3(0.0778, 1.4591, -0.1204),
	Vector3(0.0804, 1.4999, -0.0806), Vector3(0.0829, 1.5020, -0.0242), Vector3(0.0843, 1.4757, 0.0269), Vector3(0.0852, 1.4361, 0.0694),
	Vector3(0.0861, 1.3962, 0.1116), Vector3(0.0871, 1.3555, 0.1531), Vector3(0.0879, 1.3054, 0.1812), Vector3(0.0883, 1.2493, 0.1713),
	Vector3(0.0886, 1.2114, 0.1288)]
## fita do peito da personagem (no espaço dela): acima do busto; x = meio da alça naquela altura, z na frente das alças
const CHEST_F := Vector3(0.086, 1.402, 0.1151)
## regulagens de baixo da personagem, por nível: os dois pontos rente ao lado do tronco, 1 cm por fora da camiseta solta
## (x, z no espaço dela; as alturas são as mesmas do masculino, entre a ponta da alça e o canto da mochila)
const LADO_F := [[Vector2(0.1642, 0.04), Vector2(0.1624, -0.045)], [Vector2(0.1579, 0.04), Vector2(0.1459, -0.045)],
	[Vector2(0.1572, 0.04), Vector2(0.1733, -0.045)]]
## centro do tronco da personagem (referência para virar a espessura das alças)
const TORSO_F := Vector3(0.045, 1.315, -0.015)
## HARN_M: corpo masculino (na medida da mochila: scripts/mochila.gd leva o encaixe dele até ela), medido na pele com a camiseta (o meio da alça 9 mm por fora dela): sai de dentro do encosto,
## sobe rente às costas, passa pelo trapézio e desce pelo peitoral; embaixo do peitoral vai reta, esticada, até a fivela
const HARN_M := [Vector3(0.064, 1.37, -0.143), Vector3(0.072, 1.4, -0.137), Vector3(0.075, 1.435, -0.127),
	Vector3(0.078, 1.471, -0.113), Vector3(0.081, 1.506, -0.09), Vector3(0.084, 1.521, -0.051), Vector3(0.087, 1.512, -0.01),
	Vector3(0.09, 1.495, 0.023), Vector3(0.094, 1.472, 0.063), Vector3(0.099, 1.441, 0.097), Vector3(0.102, 1.403, 0.123),
	Vector3(0.106, 1.36, 0.143), Vector3(0.11, 1.315, 0.154), Vector3(0.115, 1.267, 0.137), Vector3(0.12, 1.22, 0.123)]
const CHEST_Y := 1.35

var BC := Vector3.ZERO       # corpo: centro, meia-medida, arredondamento, afinar em cima, estufar a frente, descer a frente no topo
var BH := Vector3.ONE
var BE := 0.32
var TAPER := 0.1
var BULGE := 0.022
var DROP := 0.18
var mats := {}
var sts := {}
var tails := []              # pontas soltas: {a, wd, w, len, n}
var ganchos := []            # chaveiros: {p, o, n, t}
var baixo := []              # regulagens de baixo das alças: {pts, w, t}
var PK_C := Vector3.ZERO     # bolso da frente (centro e meias-medidas), para os ganchos da frente
var PK_H := Vector3.ONE
var tex: Texture2D
var FIT_F: Array = [0.0, -0.12, 0.94]     # encaixe da personagem (lido de scripts/mochila.gd)
var OUT := "res://assets/items"

func _init() -> void:
	tex = load(TEX)
	var ch := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ch="):
			ch = a.substr(5)
		elif a.begins_with("--out="):
			OUT = a.substr(6)
	FIT_F = (load("res://scripts/mochila.gd").FIT["f"] as Array).duplicate()
	for lv in [1, 2, 3]:
		_colors(lv)
		if ch != "":
			# só as alças desse personagem
			_alcas(lv, ch == "m")
			continue
		# corpo (balança nas costas)
		sts.clear(); tails.clear()
		_body(lv)
		var body_tails := tails.duplicate(true)
		var corpo := _mesh()
		corpo.set_meta("tails", body_tails)
		corpo.set_meta("pivot", PIVOT_Y - Y0[lv - 1])
		corpo.set_meta("base", [0.06, 0.06, 0.07][lv - 1])
		corpo.set_meta("box", _box_of(corpo))
		corpo.set_meta("y0", Y0[lv - 1])
		corpo.set_meta("ganchos", ganchos.duplicate(true))
		_save(corpo, OUT + "/mochila%d_corpo.res" % lv)
		# no chão: corpo + alças deitadas + pontas penduradas
		sts.clear(); tails.clear()
		_body(lv)
		_straps_ground(lv)
		for t: Dictionary in body_tails:
			_hang(t)
		_save(_mesh(), OUT + "/mochila%d.res" % lv)
		# alças nas costas
		sts.clear(); tails.clear()
		for masc in [false, true]:
			_alcas(lv, masc)
	quit()

## alças nas costas de um personagem e a regulagem de baixo (numa malha própria: a física desenha ela esticando de perto)
func _alcas(lv: int, masc: bool) -> void:
	sts.clear(); tails.clear(); baixo.clear()
	_harness(lv, masc)
	var stb: SurfaceTool = sts["fita_baixo"]
	sts.erase("fita_baixo")
	var al := _mesh()
	al.set_meta("tails", tails.duplicate(true))
	al.set_meta("baixo", baixo.duplicate(true))
	_save(al, OUT + "/mochila%d_alcas%s.res" % [lv, "_m" if masc else ""])
	sts.clear()
	sts["fita"] = stb
	_save(_mesh(), OUT + "/mochila%d_baixo%s.res" % [lv, "_m" if masc else ""])

func _colors(lv: int) -> void:
	mats.clear()
	var lona: Color = [Color(0.56, 0.47, 0.33), Color(0.32, 0.35, 0.23), Color(0.2, 0.23, 0.19)][lv - 1]
	var fita: Color = [Color(0.3, 0.25, 0.18), Color(0.2, 0.21, 0.15), Color(0.09, 0.1, 0.09)][lv - 1]
	_mat("lona", lona, 0.92, 16.0)
	_mat("fita", fita, 0.85, 30.0)
	mats["fita_baixo"] = mats["fita"]
	_mat("fundo", lona.darkened(0.35), 0.95, 10.0)
	_mat("acolch", Color(0.1, 0.1, 0.095), 0.95, 24.0)
	_mat("tela", lona.darkened(0.5), 0.9, 40.0)
	_mat("plast", Color(0.05, 0.05, 0.05), 0.45, 0.0)
	_mat("metal", Color(0.42, 0.42, 0.4), 0.35, 0.0, 0.8)
	_mat("etiq", Color(0.55, 0.47, 0.33) if lv != 1 else Color(0.32, 0.35, 0.23), 0.9, 30.0)
	_mat("cordao", Color(0.08, 0.08, 0.08), 0.6, 0.0)

func _mat(nm: String, c: Color, rough: float, sc: float, metal := 0.0) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if sc > 0.0:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_triplanar_sharpness = 2.0
		m.uv1_scale = Vector3.ONE * sc
	m.resource_name = nm
	mats[nm] = m

func _st(nm: String) -> SurfaceTool:
	if not sts.has(nm):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mats[nm])
		sts[nm] = st
	return sts[nm]

func _mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for nm in sts:
		var st: SurfaceTool = sts[nm]
		st.index()
		st.generate_normals()
		st.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, nm)
	return mesh

func _save(mesh: ArrayMesh, path: String) -> void:
	var e := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	print(path, " -> ", e, " superfícies ", mesh.get_surface_count(), " aabb ", mesh.get_aabb())

## caixa do corpo para a colisão das pontas soltas: meia-largura, altura, profundidade
func _box_of(m: ArrayMesh) -> Vector3:
	var a := m.get_aabb()
	return Vector3(BH.x * (1.0 - TAPER * 0.3), a.end.y, BC.z + BH.z)

# ---------------- formas ----------------

static func sp(w: float, e: float) -> float:
	return signf(w) * pow(absf(w), e)

## ponto do corpo a partir do ponto da superelipse unitária (afina em cima, estufa na frente, encosto reto)
func body_map(u: Vector3) -> Vector3:
	var taper := 1.0 - TAPER * smoothstep(-0.3, 1.0, u.y)
	var x := BH.x * taper * u.x
	var z := BH.z * u.z
	if u.z > 0.0:
		z += BULGE * maxf(0.0, 1.0 - u.x * u.x) * maxf(0.0, 1.0 - u.y * u.y) * u.z
		z *= 1.0 - DROP * smoothstep(0.2, 1.0, u.y)
	else:
		z *= 0.8
	return BC + Vector3(x, BH.y * u.y, z)

## ponto da superfície do corpo na altura uy (-1..1), no ângulo a do plano xz (0 = lado +x, 90 = frente)
func body_at(uy: float, a_deg: float) -> Vector3:
	var n := 2.0 / BE
	var a := deg_to_rad(a_deg)
	var c := cos(a)
	var s := sin(a)
	var r := pow((1.0 - pow(absf(uy), n)) / (pow(absf(c), n) + pow(absf(s), n)), 1.0 / n)
	return body_map(Vector3(r * c, uy, r * s))

## ponto da superfície do corpo no corte uz (frente/trás), no ângulo a do plano xy (90 = topo)
func body_slice(uz: float, a_deg: float) -> Vector3:
	var n := 2.0 / BE
	var a := deg_to_rad(a_deg)
	var c := cos(a)
	var s := sin(a)
	var r := pow((1.0 - pow(absf(uz), n)) / (pow(absf(c), n) + pow(absf(s), n)), 1.0 / n)
	return body_map(Vector3(r * c, r * s, uz))

## ponto da frente do corpo em (x, y) (m)
func front_pt(x: float, y: float) -> Vector3:
	var n := 2.0 / BE
	var uy := clampf((y - BC.y) / BH.y, -0.999, 0.999)
	var taper := 1.0 - TAPER * smoothstep(-0.3, 1.0, uy)
	var ux := clampf(x / (BH.x * taper), -0.999, 0.999)
	var uz := pow(maxf(0.0, 1.0 - pow(absf(ux), n) - pow(absf(uy), n)), 1.0 / n)
	return body_map(Vector3(ux, uy, uz))

## superelipsoide (caixa arredondada) com deformação opcional
func blob(mat: String, c: Vector3, h: Vector3, e: float, map := Callable(), nu := 32, nv := 20) -> void:
	var st := _st(mat)
	var P := []
	for j in nv + 1:
		var phi := -PI * 0.5 + PI * j / nv
		var row := []
		for i in nu + 1:
			var th := TAU * i / nu
			var u := Vector3(sp(cos(phi), e) * sp(cos(th), e), sp(sin(phi), e), sp(cos(phi), e) * sp(sin(th), e))
			row.append(map.call(u) if map.is_valid() else c + u * h)
		P.append(row)
	for j in nv:
		for i in nu:
			_quad(st, P[j][i], P[j][i + 1], P[j + 1][i + 1], P[j + 1][i])

## ponto da superelipsoide c/h/e no meio da altura, no ângulo a do plano xz
static func ring_pt(c: Vector3, h: Vector3, e: float, uy: float, a_deg: float) -> Vector3:
	var n := 2.0 / e
	var a := deg_to_rad(a_deg)
	var r := pow((1.0 - pow(absf(uy), n)) / (pow(absf(cos(a)), n) + pow(absf(sin(a)), n)), 1.0 / n)
	return c + Vector3(r * cos(a) * h.x, uy * h.y, r * sin(a) * h.z)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)

## fita/alça: perfil retangular arredondado (largura w, espessura t; pe = 1 é redondo) varrendo o caminho;
## "ref" = ponto de dentro (a face larga fica virada para longe dele)
func band(mat: String, pts: Array, w: float, t: float, ref: Callable, smooth := 4, pe := 0.35) -> void:
	var path := _spline(pts, smooth)
	var prof := []
	var k := 10 if pe < 0.9 else 14
	for i in k:
		var a := TAU * (i + 0.5) / k
		prof.append(Vector2(sp(cos(a), pe) * w * 0.5, sp(sin(a), pe) * t * 0.5))
	var st := _st(mat)
	var rings := []
	for i in path.size():
		var p: Vector3 = path[i]
		var T: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var N: Vector3 = p - (ref.call(p) as Vector3)
		N = (N - T * N.dot(T)).normalized()
		var B := T.cross(N).normalized()
		var r := []
		for q: Vector2 in prof:
			r.append(p + B * q.x + N * q.y)
		rings.append(r)
	for i in rings.size() - 1:
		for j in k:
			var j2 := (j + 1) % k
			_quad(st, rings[i][j], rings[i][j2], rings[i + 1][j2], rings[i + 1][j])
	for e in [0, rings.size() - 1]:
		var cen := Vector3.ZERO
		for q: Vector3 in rings[e]:
			cen += q / k
		for j in k:
			var j2 := (j + 1) % k
			if e == 0:
				st.add_vertex(cen); st.add_vertex(rings[e][j2]); st.add_vertex(rings[e][j])
			else:
				st.add_vertex(cen); st.add_vertex(rings[e][j]); st.add_vertex(rings[e][j2])

static func _spline(pts: Array, sub: int) -> Array:
	if pts.size() < 3 or sub <= 1:
		return pts
	var out := []
	for i in pts.size() - 1:
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for s in sub:
			var t := float(s) / sub
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	out.append(pts[-1])
	return out

## caixa orientada (fivela, puxador): centro, eixos e meias-medidas
func box(mat: String, c: Vector3, ax: Vector3, ay: Vector3, h: Vector3, e := 0.25) -> void:
	var az := ax.cross(ay).normalized()
	var b := Basis(ax.normalized(), ay.normalized(), az)
	blob(mat, c, h, e, func(u: Vector3) -> Vector3: return c + b * (u * h), 12, 8)

func _ctr_xz() -> Callable:
	return func(p: Vector3) -> Vector3: return Vector3(0, p.y, BC.z - 0.01)

func _out(pts: Array, d: float) -> Array:
	var c := _ctr_xz()
	var o := []
	for p: Vector3 in pts:
		var n := p - (c.call(p) as Vector3)
		o.append(p + n.normalized() * d)
	return o

func _out_from(pts: Array, c: Vector3, d: float) -> Array:
	var o := []
	for p: Vector3 in pts:
		var n := Vector3(p.x - c.x, p.y - c.y, 0.0)
		o.append(p + n.normalized() * d)
	return o

## ponta pendurada reta para baixo (versão do chão das pontas que balançam nas costas)
func _hang(t: Dictionary) -> void:
	var a: Vector3 = t.a
	var L: float = t.len
	var wd: Vector3 = t.wd
	var out := wd.cross(Vector3.DOWN).normalized()
	band("fita", [a, a + Vector3(0, -L * 0.5, 0) + out * 0.003, a + Vector3(0, -L, 0) + out * 0.006], float(t.w), 0.003,
		func(p): return p - out, 3)

# ---------------- partes comuns ----------------

## zíper em arco pela frente do topo do corpo, com puxadores
func _main_zip(uz: float, w: float, pulls: Array) -> void:
	var zm := []
	for i in 33:
		zm.append(body_slice(uz, lerpf(-25.0, 205.0, i / 32.0)))
	band("fita", _out_from(zm, Vector3(0, BC.y, 0), 0.002), w, 0.006, func(p): return Vector3(0, BC.y, p.z), 1)
	for i: int in pulls:
		var p: Vector3 = zm[i]
		var nrm := (p - Vector3(0, BC.y, p.z)).normalized()
		var tg: Vector3 = (zm[i + 1] - zm[i - 1]).normalized()
		box("metal", p + nrm * 0.007, tg, Vector3(0, 0, 1).cross(tg).normalized() if absf(tg.z) < 0.9 else Vector3.UP, Vector3(0.009, 0.005, 0.0025))

## bolso da frente (caixa arredondada estufada) com zíper em arco e puxador
func _pocket(pc: Vector3, ph: Vector3, zip_w: float, patch: Vector2) -> void:
	PK_C = pc
	PK_H = ph
	var pmap := func(u: Vector3) -> Vector3:
		var z := ph.z * u.z
		if u.z > 0.0:
			z += 0.012 * maxf(0.0, 1.0 - u.x * u.x) * maxf(0.0, 1.0 - u.y * u.y) * u.z
		return pc + Vector3(ph.x * (1.0 - 0.06 * u.y) * u.x, ph.y * u.y, z)
	blob("lona", pc, ph, 0.3, pmap, 32, 20)
	var zp := []
	for i in 25:
		var a := lerpf(-15.0, 195.0, i / 24.0)
		var n := 2.0 / 0.3
		var ca := cos(deg_to_rad(a))
		var sa := sin(deg_to_rad(a))
		var uz := 0.62
		var r := pow((1.0 - pow(uz, n)) / (pow(absf(ca), n) + pow(absf(sa), n)), 1.0 / n)
		zp.append(pmap.call(Vector3(r * ca, r * sa, uz)))
	band("fita", zp, zip_w, 0.006, func(p): return Vector3(0, pc.y - 0.02, pc.z + 0.002), 1)
	var zpull: Vector3 = zp[17]
	box("metal", zpull + Vector3(0, -0.012, 0.012), Vector3(1, 0, 0), Vector3(0, 1, 0.3), Vector3(0.006, 0.012, 0.0025))
	band("plast", [zpull + Vector3(0, -0.022, 0.016), zpull + Vector3(0, -0.05, 0.022)], 0.008, 0.004, func(p): return Vector3(0, p.y, 0), 1)
	if patch.x > 0.0:
		box("etiq", pc + Vector3(0, -0.015, ph.z + 0.014), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(patch.x, patch.y, 0.004), 0.12)

## fileiras de fitas (MOLLE) na frente do corpo
func _molle(rows: Array, a0: float, a1: float) -> void:
	for uy: float in rows:
		var row := []
		for i in 17:
			row.append(body_at(uy, lerpf(a0, a1, i / 16.0)))
		band("fita", _out(row, 0.003), 0.022, 0.004, _ctr_xz(), 1)
		var o := _out(row, 0.006)
		for i in [3, 6, 9, 12]:
			var p: Vector3 = o[i + 1]
			box("fita", p, Vector3(0, 1, 0), (p - _ctr_xz().call(p)).normalized(), Vector3(0.012, 0.003, 0.003), 0.3)

## fita de compressão de um lado (de trás até a frente) com fivela e a ponta solta pendurada
func _compress(uy: float, side: int, a_back: float, a_front: float, a_buckle: float, push: float, tail_len: float) -> void:
	var s0 := a_back if side > 0 else 180.0 - a_back
	var s1 := a_front if side > 0 else 180.0 - a_front
	var sb := a_buckle if side > 0 else 180.0 - a_buckle
	var pts := []
	for i in 15:
		var p := body_at(uy, lerpf(s0, s1, i / 14.0))
		pts.append(p)
	pts = _out(pts, 0.004)
	for i in pts.size():
		pts[i] += Vector3(signf(pts[i].x) * push, 0, 0)
	band("fita", pts, 0.02, 0.004, _ctr_xz(), 1)
	var bp := body_at(uy, sb)
	var nrm: Vector3 = (bp - (_ctr_xz().call(bp) as Vector3)).normalized()
	bp += Vector3(signf(bp.x) * push, 0, 0)
	var tg: Vector3 = nrm.cross(Vector3.UP).normalized()
	box("plast", bp + nrm * 0.008, tg, Vector3.UP, Vector3(0.016, 0.014, 0.005))
	tails.append({"a": bp + nrm * 0.012 + Vector3(0, -0.012, 0), "wd": tg, "w": 0.02, "len": tail_len, "n": 4})

## bolso de tela num lado
func _mesh_pocket(sc: Vector3, sh: Vector3, sx: float) -> void:
	blob("tela", sc, sh, 0.4, func(u: Vector3) -> Vector3:
		var y := sh.y * u.y
		var x := sh.x * u.x * (1.0 - 0.35 * smoothstep(-0.4, 1.0, u.y)) if u.x * sx > 0.0 else sh.x * u.x * 0.3
		return sc + Vector3(x, y, sh.z * u.z), 18, 12)
	band("fita", [sc + Vector3(sx * sh.x * 0.43, sh.y, -sh.z), sc + Vector3(sx * sh.x * 1.07, sh.y * 1.03, 0.0), sc + Vector3(sx * sh.x * 0.43, sh.y, sh.z)],
		0.008, 0.005, func(p): return Vector3(0, p.y, sc.z), 4)

## alça de mão em arco no topo
func _handle(y: float, z: float, r: float, w: float) -> void:
	var hp := []
	for i in 13:
		var a := PI * i / 12.0
		hp.append(Vector3(cos(a) * r, y + sin(a) * r * 0.66, z))
	band("fita", hp, w, 0.008, func(p): return Vector3(0, y - 0.02, z), 1)

# ---------------- os corpos ----------------

func _body(lv: int) -> void:
	match lv:
		1: _body1()
		2: _body2()
		3: _body3()
	_ganchos(lv)

# ---------------- ganchos dos chaveiros ----------------

## argolinha de metal (arame redondo) de raio R em volta de c, no plano perpendicular a n
func _argola(c: Vector3, n: Vector3, R: float) -> void:
	var x := n.cross(Vector3.UP if absf(n.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
	var y := n.cross(x).normalized()
	var pts := []
	for i in 13:
		var a := TAU * i / 12.0
		pts.append(c + (x * cos(a) + y * sin(a)) * R)
	band("metal", pts, 0.0022, 0.0022, func(_p): return c, 1, 0.8)

## ponto da frente do bolso (u.x, u.y de -1 a 1) e a normal dele ali
func _pk_map(u: Vector3) -> Vector3:
	var z := PK_H.z * u.z
	if u.z > 0.0:
		z += 0.012 * maxf(0.0, 1.0 - u.x * u.x) * maxf(0.0, 1.0 - u.y * u.y) * u.z
	return PK_C + Vector3(PK_H.x * (1.0 - 0.06 * u.y) * u.x, PK_H.y * u.y, z)

func _pk_front(ux: float, uy: float) -> Vector3:
	var n := 2.0 / 0.3
	var uz := pow(maxf(0.0, 1.0 - pow(absf(ux), n) - pow(absf(uy), n)), 1.0 / n)
	return _pk_map(Vector3(ux, uy, uz))

func _pk_normal(ux: float, uy: float) -> Vector3:
	var e := 0.02
	var dx := _pk_front(ux + e, uy) - _pk_front(ux - e, uy)
	var dy := _pk_front(ux, uy + e) - _pk_front(ux, uy - e)
	var nn := dx.cross(dy).normalized()
	return nn if nn.z > 0.0 else -nn

## seis ganchos: [esquerda (-x) atrás, esquerda frente, direita (+x) atrás, direita frente, frente esquerda, frente direita].
## Dos lados: argolinha pendurada na borda de baixo da fita de compressão de cima, presa por uma presilha; na frente:
## presilha costurada no bolso com a argolinha embaixo. "p" = fundo da argola (onde o mosquetão prende), "o"/"n" = plano
## em que o pingente encosta, "t" = direção de lado da superfície ali.
func _ganchos(lv: int) -> void:
	ganchos.clear()
	var uy: float = [0.05, 0.55, 0.55][lv - 1]
	var angs: Array = [[-3.0, 30.0], [-3.0, 30.0], [-3.0, 30.0]][lv - 1]
	var R := 0.0052
	for side in [-1, 1]:
		for a0: float in angs:
			var a: float = a0 if side > 0 else 180.0 - a0
			var p := body_at(uy, a)
			var n := Vector3(p.x, 0.0, p.z - (BC.z - 0.01)).normalized()
			var tg := n.cross(Vector3.UP).normalized()
			var ps := p + n * 0.004
			var rc := ps - Vector3.UP * (0.010 + R - 0.0014) + n * 0.0016
			_argola(rc, n, R)
			box("fita", ps + Vector3.UP * -0.0085 + n * 0.0033, tg, Vector3.UP, Vector3(0.0055, 0.0042, 0.0012))
			# plano do lado, mais embaixo (onde o pingente encosta)
			var pl := body_at(clampf(uy - 0.4, -0.9, 0.9), a)
			var nl := Vector3(pl.x, 0.0, pl.z - (BC.z - 0.01)).normalized()
			ganchos.append({"p": rc - Vector3.UP * R, "o": pl, "n": nl, "t": tg})
	var xs: float = [0.030, 0.045, 0.05][lv - 1]
	for sx in [-1.0, 1.0]:
		var ux: float = sx * xs / PK_H.x
		var uyp := 0.74
		var p := _pk_front(ux, uyp)
		var n := _pk_normal(ux, uyp)
		var tg := Vector3.UP.cross(n).normalized()
		var vt := n.cross(tg).normalized()          # "para cima" na superfície
		if vt.y < 0.0:
			vt = -vt
		box("fita", p + n * 0.0013 + vt * 0.0015, tg, vt, Vector3(0.0055, 0.0045, 0.0012))
		var rc := p + n * 0.0024 - vt * (R + 0.0016)
		_argola(rc, n, R)
		var pn := _pk_normal(ux, -0.2)
		ganchos.append({"p": rc - vt * R, "o": _pk_front(ux, -0.2) + pn * 0.006, "n": pn, "t": tg})

## nível 1: bolsinha pequena
func _body1() -> void:
	BC = Vector3(0.0, 0.155, 0.056)
	BH = Vector3(0.108, 0.155, 0.054)
	BE = 0.38
	TAPER = 0.14
	BULGE = 0.014
	DROP = 0.12
	blob("lona", BC, BH, BE, body_map, 36, 24)
	blob("fundo", Vector3(0, 0.02, 0.055), Vector3(0.105, 0.022, 0.05), 0.32, Callable(), 24, 10)
	blob("acolch", Vector3(0, 0.165, 0.004), Vector3(0.075, 0.105, 0.014), 0.45, Callable(), 18, 14)
	_main_zip(0.45, 0.012, [14, 18])
	_pocket(Vector3(0, 0.088, 0.113), Vector3(0.078, 0.06, 0.022), 0.01, Vector2(0.026, 0.016))
	# elástico cruzado em cima do bolso, preso em 4 ganchinhos de cada lado
	var hooks := []
	for k in 3:
		var y := 0.175 + k * 0.042
		for sx in [-1.0, 1.0]:
			var p := front_pt(sx * 0.072, y)
			hooks.append(p)
			box("plast", p + Vector3(0, 0, 0.004), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0.008, 0.006, 0.004))
	var cord := []
	for i in [0, 3, 2, 5, 4, 1, 0]:
		cord.append(hooks[i] + Vector3(0, 0, 0.007))
	var path := []
	for i in cord.size() - 1:
		for s in 6:
			var t := s / 6.0
			var p: Vector3 = (cord[i] as Vector3).lerp(cord[i + 1], t)
			path.append(front_pt(p.x, p.y) + Vector3(0, 0, 0.007))
	path.append(cord[-1])
	band("cordao", path, 0.005, 0.005, func(p): return Vector3(0, p.y, 0), 1, 1.0)
	_handle(0.305, 0.03, 0.03, 0.018)
	for side in [1, -1]:
		_compress(0.05, side, -8.0, 55.0, 46.0, 0.0, 0.08)

## nível 2: mochila tática média (a primeira que foi feita)
func _body2() -> void:
	BC = Vector3(0.0, 0.215, 0.08)
	BH = Vector3(0.15, 0.215, 0.08)
	BE = 0.32
	TAPER = 0.1
	BULGE = 0.022
	DROP = 0.18
	blob("lona", BC, BH, BE, body_map, 40, 28)
	blob("fundo", Vector3(0, 0.03, 0.078), Vector3(0.148, 0.032, 0.074), 0.3, Callable(), 28, 12)
	for sx in [-1.0, 1.0]:
		blob("acolch", Vector3(sx * 0.066, 0.25, 0.006), Vector3(0.048, 0.14, 0.018), 0.45, Callable(), 18, 14)
	blob("acolch", Vector3(0, 0.075, 0.004), Vector3(0.12, 0.042, 0.018), 0.45, Callable(), 20, 10)
	_pocket(Vector3(0, 0.125, 0.168), Vector3(0.112, 0.092, 0.036), 0.012, Vector2(0.05, 0.03))
	_molle([0.16, 0.32, 0.48], 32.0, 148.0)
	_main_zip(0.55, 0.014, [13, 19])
	_handle(0.428, 0.02, 0.045, 0.024)
	for sx in [-1.0, 1.0]:
		_mesh_pocket(Vector3(sx * 0.15, 0.12, 0.085), Vector3(0.028, 0.085, 0.056), sx)
	for side in [1, -1]:
		_compress(-0.05, side, -8.0, 62.0, 52.0, 0.03, 0.11)
		_compress(0.55, side, -8.0, 62.0, 52.0, 0.0, 0.11)

## nível 3: mochila tática grande, no mesmo estilo da nível 2 e um pouco maior: bolso da frente maior com um bolsinho
## de zíper em cima, painel de fitas, bolsos de tela mais altos e fitas de compressão dos dois lados
func _body3() -> void:
	BC = Vector3(0.0, 0.25, 0.092)
	BH = Vector3(0.17, 0.25, 0.092)
	BE = 0.31
	TAPER = 0.1
	BULGE = 0.026
	DROP = 0.17
	blob("lona", BC, BH, BE, body_map, 44, 30)
	blob("fundo", Vector3(0, 0.034, 0.09), Vector3(0.168, 0.036, 0.086), 0.3, Callable(), 28, 12)
	for sx in [-1.0, 1.0]:
		blob("acolch", Vector3(sx * 0.074, 0.29, 0.006), Vector3(0.054, 0.165, 0.02), 0.45, Callable(), 18, 14)
	blob("acolch", Vector3(0, 0.085, 0.004), Vector3(0.136, 0.046, 0.02), 0.45, Callable(), 20, 10)
	_pocket(Vector3(0, 0.14, 0.192), Vector3(0.128, 0.105, 0.04), 0.013, Vector2(0.056, 0.032))
	_molle([0.12, 0.26, 0.4], 32.0, 148.0)
	_main_zip(0.56, 0.015, [13, 19])
	# bolsinho de zíper em cima, na frente (só o zíper com puxador, como um compartimento de acesso rápido)
	var tz := []
	for i in 13:
		tz.append(front_pt(lerpf(-0.085, 0.085, i / 12.0), 0.41) + Vector3(0, 0, 0.003))
	band("fita", tz, 0.012, 0.004, func(p): return Vector3(0, p.y, 0), 1)
	box("metal", (tz[9] as Vector3) + Vector3(0, -0.012, 0.005), Vector3(1, 0, 0), Vector3(0, 1, 0.3), Vector3(0.006, 0.013, 0.0025))
	_handle(0.497, 0.02, 0.05, 0.026)
	for sx in [-1.0, 1.0]:
		_mesh_pocket(Vector3(sx * 0.17, 0.14, 0.098), Vector3(0.032, 0.105, 0.064), sx)
	for side in [1, -1]:
		_compress(-0.05, side, -8.0, 62.0, 52.0, 0.034, 0.12)
		_compress(0.55, side, -8.0, 62.0, 52.0, 0.0, 0.12)

# ---------------- alças ----------------

## no chão: alças acolchoadas deitadas no encosto, da raiz até os cantos de baixo
func _straps_ground(lv: int) -> void:
	var root_y: float = PIVOT_Y - Y0[lv - 1]
	var low: float = [0.03, 0.06, 0.07][lv - 1]
	var hx: float = BH.x
	var w: float = [0.045, 0.058, 0.066][lv - 1]
	for sx in [-1.0, 1.0]:
		var pts := [Vector3(sx * 0.05, root_y, 0.0), Vector3(sx * 0.065, root_y - 0.04, -0.028), Vector3(sx * hx * 0.57, lerpf(root_y, low, 0.4), -0.034),
			Vector3(sx * hx * 0.67, lerpf(root_y, low, 0.75), -0.03), Vector3(sx * hx * 0.77, low + 0.06, -0.024)]
		band("acolch", pts, w, 0.016, func(p): return Vector3(p.x, p.y, 0.1), 5)
		band("fita", [Vector3(sx * hx * 0.77, low + 0.06, -0.026), Vector3(sx * hx * 0.83, low + 0.02, -0.02), Vector3(sx * hx * 0.9, low - 0.01, 0.0)], 0.022, 0.004, func(p): return Vector3(p.x, p.y, 0.1), 4)
		box("plast", Vector3(sx * hx * 0.79, low + 0.055, -0.034), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0.016, 0.012, 0.005))

## no personagem: posição de um ponto do personagem masculino na medida da mochila do nível lv
static func _c2p(c: Vector3, y0: float) -> Vector3:
	return Vector3(c.x, c.y - y0, ZB - c.z)

## na personagem: ponto do espaço dela (m, de frente para +z) na medida da mochila do nível (fundo em y0), desfazendo o
## encaixe de scripts/mochila.gd (mochila_fis.gd: personagem = virada para trás, escalada, fundo em y0 + FIT[0], encosto
## em z = FIT[1])
func _q2p(q: Vector3, y0: float) -> Vector3:
	var s: float = FIT_F[2]
	return Vector3(q.x / s, (q.y - y0 - float(FIT_F[0])) / s, (float(FIT_F[1]) - q.z) / s)

## nas costas: alças do encosto, por cima dos ombros, até o peito; fita do peito com fivela;
## regulagem da ponta da alça até o canto de baixo da mochila (por baixo do braço), com a ponta solta pendurada
func _harness(lv: int, masc: bool) -> void:
	var y0: float = Y0[lv - 1]
	var w: float = [0.046, 0.056, 0.064][lv - 1]
	var low: float = [0.03, 0.06, 0.07][lv - 1]
	var hx: float = [0.105, 0.148, 0.168][lv - 1]
	var torso := func(p: Vector3) -> Vector3: return Vector3(signf(p.x) * 0.05, 0.3 + (1.32 - y0 - 0.3), -0.12)
	if not masc:
		w *= 0.85            # alças um pouco mais estreitas na personagem (passam por cima do busto)
		var tr := _q2p(TORSO_F, y0)
		torso = func(p: Vector3) -> Vector3: return Vector3(signf(p.x) * tr.x, tr.y, tr.z)
	for sx in [-1.0, 1.0]:
		var pts := []
		if masc:
			for c: Vector3 in HARN_M:
				pts.append(_c2p(Vector3(c.x * sx, c.y, c.z), y0))
		else:
			for q: Vector3 in HARN_F:
				pts.append(_q2p(Vector3(q.x * sx, q.y, q.z), y0))
		band("acolch", pts, w, 0.016, torso, 5)
		var end: Vector3 = pts[-1]
		var corner := Vector3(sx * hx * 0.93, low, 0.0)
		# rente ao lado do tronco (no masculino um pouco mais para fora: a camiseta solta na cintura)
		var lx: Array = [0.16, 0.168]
		var lz: Array = [-0.17, -0.08]
		var desce := Vector3(sx * 0.012, -0.04, 0.012)
		if not masc:
			for i in 2:
				var ld: Vector2 = LADO_F[lv - 1][i]
				var lp := _q2p(Vector3(ld.x, 0.0, ld.y), y0)
				lx[i] = lp.x
				lz[i] = lp.z
			desce = Vector3(sx * 0.012, -0.04, 0.0)      # por fora da camiseta solta embaixo do busto
		var lw := [end + Vector3(0, 0, -0.002), end + desce,
			Vector3(sx * lx[0], lerpf(end.y, corner.y, 0.45), lz[0]), Vector3(sx * lx[1], lerpf(end.y, corner.y, 0.75), lz[1]), corner]
		band("fita_baixo", lw, 0.022, 0.004, func(p): return Vector3(0, p.y, -0.12), 4)
		baixo.append({"pts": lw.duplicate(), "w": 0.022, "t": 0.004})
		var bk := end + Vector3(sx * 0.002, -0.005, -0.01)
		box("plast", bk, Vector3(1, 0, 0.2 * sx), Vector3(0, 1, 0), Vector3(0.016, 0.012, 0.005))
		tails.append({"a": bk + Vector3(0, -0.012, -0.004), "wd": Vector3(1, 0, 0), "w": 0.02, "len": [0.07, 0.1, 0.12][lv - 1], "n": 4,
			"zmax": end.z + 0.004})
	# fita do peito com fivela no meio (no masculino esticada por cima das alças e dos peitorais)
	var cy := CHEST_Y - y0
	if masc:
		var ce := ZB - 0.155
		var cm := ZB - 0.157
		band("fita", [Vector3(-0.106, cy, ce), Vector3(-0.045, cy, cm), Vector3(0.0, cy, cm), Vector3(0.045, cy, cm), Vector3(0.106, cy, ce)],
			0.016, 0.004, func(p): return Vector3(0, cy, -0.12), 4)
		box("plast", Vector3(0, cy, cm - 0.005), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0.022, 0.012, 0.005))
		return
	# na personagem: acima do busto, de uma alça à outra, quase reta
	var cq := _q2p(CHEST_F, y0)
	var cyf := cq.y
	band("fita", [Vector3(-cq.x, cyf, cq.z), Vector3(0.0, cyf, cq.z - 0.002), Vector3(cq.x, cyf, cq.z)], 0.016, 0.004,
		func(p): return Vector3(0, cyf, -0.12), 4)
	box("plast", Vector3(0, cyf, cq.z - 0.007), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0.022, 0.012, 0.005))
