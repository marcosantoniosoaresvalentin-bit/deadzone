## Ferramenta (roda no computador, não vai no jogo): as três mochilas, feitas do zero em código.
##  - nível 1: bolsinha pequena (uns 10 litros) cor areia: zíper, bolso da frente, elástico cruzado e uma fita de cada lado;
##  - nível 2: mochila tática verde-oliva (uns 25 litros): bolso da frente com etiqueta, painel de fitas (MOLLE),
##    bolsos de tela, duas fitas de compressão de cada lado e alça de mão;
##  - nível 3: cargueira grande (uns 50 litros) verde escuro: tampa com bolso e fitas, bolso grande na frente,
##    bolsos laterais altos, isolante enrolado embaixo e duas fitas de compressão de cada lado.
## Cada nível grava (metros; fundo em y = 0, encosto em z = 0, frente da mochila para +z):
##  - mochilaN.res        mochila do chão (alças deitadas no encosto, pontas das fitas penduradas)
##  - mochilaN_corpo.res  só o corpo, que balança nas costas (scripts/mochila_fis.gd)
##  - mochilaN_alcas.res  alças que passam pelos ombros até o peito (presas ao tronco)
## O corpo e as alças levam em metadados os pontos de encaixe e as pontas soltas das fitas (que a física balança).
## uso: godot --headless --path . -s res://tools/build_mochila.gd
extends SceneTree

const TEX := "res://assets/items/mochila_tecido.png"
## altura do fundo de cada nível nas costas do personagem masculino (m) e onde fica o encosto (z)
const Y0 := [1.16, 1.02, 0.86]
const ZB := -0.112
const PIVOT_Y := 1.4         # as alças saem do encosto nessa altura (m, personagem)
## caminho das alças no personagem masculino (x, y, z; de frente para +z): do encosto, por cima do ombro, até o peito
const HARN := [Vector3(0.06, 1.4, -0.112), Vector3(0.07, 1.465, -0.092), Vector3(0.08, 1.498, -0.037), Vector3(0.088, 1.49, 0.038),
	Vector3(0.096, 1.45, 0.106), Vector3(0.104, 1.38, 0.146), Vector3(0.11, 1.29, 0.156), Vector3(0.118, 1.22, 0.148)]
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
var tex: Texture2D

func _init() -> void:
	tex = load(TEX)
	for lv in [1, 2, 3]:
		_colors(lv)
		# corpo (balança nas costas)
		sts.clear(); tails.clear()
		_body(lv)
		var body_tails := tails.duplicate(true)
		var corpo := _mesh()
		corpo.set_meta("tails", body_tails)
		corpo.set_meta("pivot", PIVOT_Y - Y0[lv - 1])
		corpo.set_meta("base", 0.06 if lv < 3 else 0.2)
		corpo.set_meta("box", _box_of(corpo))
		corpo.set_meta("y0", Y0[lv - 1])
		_save(corpo, "res://assets/items/mochila%d_corpo.res" % lv)
		# no chão: corpo + alças deitadas + pontas penduradas
		sts.clear(); tails.clear()
		_body(lv)
		_straps_ground(lv)
		for t: Dictionary in body_tails:
			_hang(t)
		_save(_mesh(), "res://assets/items/mochila%d.res" % lv)
		# alças nas costas
		sts.clear(); tails.clear()
		_harness(lv)
		var al := _mesh()
		al.set_meta("tails", tails.duplicate(true))
		_save(al, "res://assets/items/mochila%d_alcas.res" % lv)
	quit()

func _colors(lv: int) -> void:
	mats.clear()
	var lona: Color = [Color(0.56, 0.47, 0.33), Color(0.32, 0.35, 0.23), Color(0.2, 0.23, 0.19)][lv - 1]
	var fita: Color = [Color(0.3, 0.25, 0.18), Color(0.2, 0.21, 0.15), Color(0.09, 0.1, 0.09)][lv - 1]
	_mat("lona", lona, 0.92, 16.0)
	_mat("fita", fita, 0.85, 30.0)
	_mat("fundo", lona.darkened(0.35), 0.95, 10.0)
	_mat("acolch", Color(0.1, 0.1, 0.095), 0.95, 24.0)
	_mat("tela", lona.darkened(0.5), 0.9, 40.0)
	_mat("plast", Color(0.05, 0.05, 0.05), 0.45, 0.0)
	_mat("metal", Color(0.42, 0.42, 0.4), 0.35, 0.0, 0.8)
	_mat("etiq", Color(0.55, 0.47, 0.33) if lv != 1 else Color(0.32, 0.35, 0.23), 0.9, 30.0)
	_mat("cordao", Color(0.08, 0.08, 0.08), 0.6, 0.0)
	_mat("rolo", Color(0.5, 0.42, 0.28), 0.8, 6.0)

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

## nível 3: cargueira grande com tampa e isolante enrolado embaixo
func _body3() -> void:
	BC = Vector3(0.0, 0.43, 0.105)
	BH = Vector3(0.172, 0.29, 0.1)
	BE = 0.3
	TAPER = 0.08
	BULGE = 0.026
	DROP = 0.1
	blob("lona", BC, BH, BE, body_map, 44, 32)
	blob("fundo", Vector3(0, 0.165, 0.103), Vector3(0.17, 0.032, 0.096), 0.3, Callable(), 28, 12)
	for sx in [-1.0, 1.0]:
		blob("acolch", Vector3(sx * 0.072, 0.45, 0.006), Vector3(0.052, 0.19, 0.02), 0.45, Callable(), 18, 16)
	blob("acolch", Vector3(0, 0.22, 0.004), Vector3(0.14, 0.05, 0.02), 0.45, Callable(), 20, 10)
	# tampa (com bolso e zíper na frente)
	var lc := Vector3(0, 0.712, 0.112)
	var lh := Vector3(0.162, 0.048, 0.112)
	blob("lona", lc, lh, 0.35, func(u: Vector3) -> Vector3:
		var y := lh.y * u.y + (0.012 * maxf(0.0, 1.0 - u.x * u.x) * maxf(0.0, 1.0 - u.z * u.z) if u.y > 0.0 else 0.0)
		return lc + Vector3(lh.x * u.x, y, lh.z * u.z), 36, 18)
	var lz := []
	for i in 21:
		lz.append(ring_pt(lc, lh, 0.35, -0.05, lerpf(25.0, 155.0, i / 20.0)) + Vector3(0, 0, 0.002))
	band("fita", lz, 0.012, 0.005, func(p): return Vector3(0, p.y, lc.z), 1)
	box("metal", (lz[13] as Vector3) + Vector3(0, -0.008, 0.006), Vector3(1, 0, 0), Vector3(0, 1, 0.3), Vector3(0.006, 0.012, 0.0025))
	# fitas da tampa: descem pela frente até as fivelas
	for sx in [-1.0, 1.0]:
		var x: float = sx * 0.085
		var top := ring_pt(lc, lh, 0.35, 0.6, 90.0)
		var pts := [Vector3(x, top.y + 0.004, lc.z + 0.02), Vector3(x, lc.y + 0.01, lc.z + lh.z + 0.004), Vector3(x, lc.y - 0.035, lc.z + lh.z - 0.004)]
		for y in [0.66, 0.63, 0.6]:
			pts.append(front_pt(x, y) + Vector3(0, 0, 0.004))
		band("fita", pts, 0.022, 0.004, func(p): return Vector3(p.x, p.y - 0.05, BC.z - 0.05), 3)
		var bp := front_pt(x, 0.585) + Vector3(0, 0, 0.008)
		box("plast", bp, Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0.015, 0.016, 0.005))
		band("fita", [front_pt(x, 0.57) + Vector3(0, 0, 0.004), front_pt(x, 0.54) + Vector3(0, 0, 0.004)], 0.022, 0.004, func(p): return Vector3(p.x, p.y, 0), 1)
		tails.append({"a": bp + Vector3(0, -0.016, 0.006), "wd": Vector3(1, 0, 0), "w": 0.022, "len": 0.12, "n": 4})
	_pocket(Vector3(0, 0.33, 0.232), Vector3(0.138, 0.13, 0.04), 0.013, Vector2(0.055, 0.032))
	_molle([0.22, 0.37], 40.0, 140.0)
	for sx in [-1.0, 1.0]:
		_mesh_pocket(Vector3(sx * 0.172, 0.33, 0.11), Vector3(0.034, 0.14, 0.07), sx)
	for side in [1, -1]:
		_compress(-0.28, side, -8.0, 62.0, 52.0, 0.034, 0.13)
		_compress(0.42, side, -8.0, 62.0, 52.0, 0.0, 0.13)
	# isolante enrolado embaixo, preso com duas fitas
	var rc := Vector3(0, 0.07, 0.112)
	band("rolo", [rc + Vector3(-0.2, 0, 0), rc + Vector3(0.2, 0, 0)], 0.136, 0.136, func(p): return p + Vector3.DOWN, 1, 1.0)
	for sx in [-1.0, 1.0]:
		var loop := []
		for i in 25:
			var a := TAU * i / 24.0
			loop.append(rc + Vector3(sx * 0.12, sin(a) * 0.072, cos(a) * 0.072))
		band("fita", loop, 0.022, 0.004, func(p): return Vector3(p.x, rc.y, rc.z), 1)
		band("fita", [rc + Vector3(sx * 0.12, 0.068, -0.02), Vector3(sx * 0.12, 0.165, 0.03)], 0.022, 0.004, func(p): return Vector3(p.x, p.y, 0.2), 1)
		box("plast", rc + Vector3(sx * 0.12, -0.02, 0.076), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0.015, 0.016, 0.005))
		tails.append({"a": rc + Vector3(sx * 0.12, -0.04, 0.08), "wd": Vector3(1, 0, 0), "w": 0.022, "len": 0.1, "n": 4})

# ---------------- alças ----------------

## no chão: alças acolchoadas deitadas no encosto, da raiz até os cantos de baixo
func _straps_ground(lv: int) -> void:
	var root_y: float = PIVOT_Y - Y0[lv - 1]
	var low: float = [0.03, 0.06, 0.2][lv - 1]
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

## nas costas: alças do encosto, por cima dos ombros, até o peito; fita do peito com fivela;
## regulagem da ponta da alça até o canto de baixo da mochila (por baixo do braço), com a ponta solta pendurada
func _harness(lv: int) -> void:
	var y0: float = Y0[lv - 1]
	var w: float = [0.046, 0.056, 0.064][lv - 1]
	var low: float = [0.03, 0.06, 0.2][lv - 1]
	var hx: float = [0.105, 0.148, 0.168][lv - 1]
	var torso := func(p: Vector3) -> Vector3: return Vector3(signf(p.x) * 0.05, 0.3 + (1.32 - y0 - 0.3), -0.12)
	for sx in [-1.0, 1.0]:
		var pts := []
		for c: Vector3 in HARN:
			pts.append(_c2p(Vector3(c.x * sx, c.y, c.z), y0))
		band("acolch", pts, w, 0.016, torso, 5)
		var end: Vector3 = pts[-1]
		var corner := Vector3(sx * hx * 0.93, low, 0.0)
		var lw := [end + Vector3(0, 0, -0.002), end + Vector3(sx * 0.012, -0.04, 0.012),
			Vector3(sx * 0.158, lerpf(end.y, corner.y, 0.45), -0.17), Vector3(sx * 0.165, lerpf(end.y, corner.y, 0.75), -0.08), corner]
		band("fita", lw, 0.022, 0.004, func(p): return Vector3(0, p.y, -0.12), 4)
		var bk := end + Vector3(sx * 0.002, -0.005, -0.01)
		box("plast", bk, Vector3(1, 0, 0.2 * sx), Vector3(0, 1, 0), Vector3(0.016, 0.012, 0.005))
		tails.append({"a": bk + Vector3(0, -0.012, -0.004), "wd": Vector3(1, 0, 0), "w": 0.02, "len": [0.07, 0.1, 0.12][lv - 1], "n": 4,
			"zmax": end.z + 0.004})
	# fita do peito com fivela no meio
	var cy := CHEST_Y - y0
	var cz := ZB - 0.16
	band("fita", [Vector3(-0.106, cy, cz), Vector3(0.0, cy, cz - 0.016), Vector3(0.106, cy, cz)], 0.016, 0.004, func(p): return Vector3(0, cy, -0.12), 4)
	box("plast", Vector3(0, cy, cz - 0.021), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0.022, 0.012, 0.005))
