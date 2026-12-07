## Ferramenta (roda no computador, não vai no jogo): mochila nível 1 feita do zero em código.
## Mochila tática de uns 25 litros em lona verde-oliva: corpo acolchoado, bolso da frente com zíper e etiqueta,
## painel de fitas (MOLLE) em cima, bolsos de tela nas laterais, fitas de compressão com fivela, alça de mão,
## fundo reforçado e encosto acolchoado.
## Grava duas malhas (metros; fundo em y = 0, encosto em z = 0 e a frente da mochila para +z):
##  - res://assets/items/mochila1.res        (no chão: alças deitadas no encosto)
##  - res://assets/items/mochila1_costas.res  (nas costas: alças passando por cima dos ombros até o peito)
## uso: godot --headless --path . -s res://tools/build_mochila.gd
extends SceneTree

const OUT := "res://assets/items/mochila1.res"
const OUT_WORN := "res://assets/items/mochila1_costas.res"
const TEX := "res://assets/items/mochila_tecido.png"

## corpo: centro, meia-medida e arredondamento (expoente da superelipse)
const BC := Vector3(0.0, 0.215, 0.08)
const BH := Vector3(0.15, 0.215, 0.08)
const BE := 0.32

var mats := {}
var sts := {}

func _init() -> void:
	var tex: Texture2D = load(TEX)
	_mat("lona", Color(0.32, 0.35, 0.23), 0.92, tex, 16.0)
	_mat("fita", Color(0.2, 0.21, 0.15), 0.85, tex, 30.0)
	_mat("fundo", Color(0.22, 0.23, 0.17), 0.95, tex, 10.0)
	_mat("acolch", Color(0.1, 0.1, 0.095), 0.95, tex, 24.0)
	_mat("tela", Color(0.16, 0.17, 0.13), 0.9, tex, 40.0)
	_mat("plast", Color(0.05, 0.05, 0.05), 0.45, null, 1.0)
	_mat("metal", Color(0.42, 0.42, 0.4), 0.35, null, 1.0, 0.8)
	_mat("etiq", Color(0.55, 0.47, 0.33), 0.9, tex, 30.0)
	_pack()
	_straps_ground()
	_save(OUT)
	sts.clear()
	_pack()
	_straps_worn()
	_save(OUT_WORN)
	quit()

func _mat(nm: String, c: Color, rough: float, tex: Texture2D, sc: float, metal := 0.0) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if tex:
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

func _save(path: String) -> void:
	var mesh := ArrayMesh.new()
	for nm in sts:
		var st: SurfaceTool = sts[nm]
		st.index()
		st.generate_normals()
		st.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, nm)
	var e := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	print(path, " -> ", e, " superfícies ", mesh.get_surface_count(), " aabb ", mesh.get_aabb())

# ---------------- formas ----------------

static func sp(w: float, e: float) -> float:
	return signf(w) * pow(absf(w), e)

## ponto do corpo a partir do ponto da superelipse unitária (afina em cima, estufa na frente, encosto reto)
static func body_map(u: Vector3) -> Vector3:
	var taper := 1.0 - 0.1 * smoothstep(-0.3, 1.0, u.y)
	var x := BH.x * taper * u.x
	var z := BH.z * u.z
	if u.z > 0.0:
		z += 0.022 * maxf(0.0, 1.0 - u.x * u.x) * maxf(0.0, 1.0 - u.y * u.y) * u.z
		z *= 1.0 - 0.18 * smoothstep(0.2, 1.0, u.y)     # a frente desce para o topo
	else:
		z *= 0.8
	return BC + Vector3(x, BH.y * u.y, z)

## ponto da superfície do corpo na altura uy (-1..1), no ângulo a do plano xz (0 = lado +x, 90 = frente)
static func body_at(uy: float, a_deg: float) -> Vector3:
	var n := 2.0 / BE
	var a := deg_to_rad(a_deg)
	var c := cos(a)
	var s := sin(a)
	var r := pow((1.0 - pow(absf(uy), n)) / (pow(absf(c), n) + pow(absf(s), n)), 1.0 / n)
	return body_map(Vector3(r * c, uy, r * s))

## ponto da superfície do corpo no corte uz (frente/trás), no ângulo a do plano xy (90 = topo)
static func body_slice(uz: float, a_deg: float) -> Vector3:
	var n := 2.0 / BE
	var a := deg_to_rad(a_deg)
	var c := cos(a)
	var s := sin(a)
	var r := pow((1.0 - pow(absf(uz), n)) / (pow(absf(c), n) + pow(absf(s), n)), 1.0 / n)
	return body_map(Vector3(r * c, r * s, uz))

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

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	# normais saem da geometria (st.generate_normals no fim junta os vértices iguais e suaviza)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)
	st.add_vertex(a)
	st.add_vertex(d)
	st.add_vertex(c)

## fita/alça: perfil retangular arredondado (largura w, espessura t) varrendo o caminho;
## "ref" = ponto de dentro (a face larga fica virada para longe dele)
func band(mat: String, pts: Array, w: float, t: float, ref: Callable, smooth := 4) -> void:
	var path := _spline(pts, smooth)
	var prof := []
	var k := 10
	for i in k:
		var a := TAU * (i + 0.5) / k
		prof.append(Vector2(sp(cos(a), 0.35) * w * 0.5, sp(sin(a), 0.35) * t * 0.5))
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
				st.add_vertex(cen); st.add_vertex(rings[e][j]); st.add_vertex(rings[e][j2])
			else:
				st.add_vertex(cen); st.add_vertex(rings[e][j2]); st.add_vertex(rings[e][j])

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

# ---------------- a mochila ----------------

func _pack() -> void:
	# corpo principal
	blob("lona", BC, BH, BE, body_map, 40, 28)
	# fundo reforçado
	blob("fundo", Vector3(0, 0.03, 0.078), Vector3(0.148, 0.032, 0.074), 0.3, Callable(), 28, 12)
	# encosto: duas almofadas verticais e a lombar
	for sx in [-1.0, 1.0]:
		blob("acolch", Vector3(sx * 0.066, 0.25, 0.006), Vector3(0.048, 0.14, 0.018), 0.45, Callable(), 18, 14)
	blob("acolch", Vector3(0, 0.075, 0.004), Vector3(0.12, 0.042, 0.018), 0.45, Callable(), 20, 10)
	# bolso da frente
	var pc := Vector3(0, 0.125, 0.168)
	var ph := Vector3(0.112, 0.092, 0.036)
	var pmap := func(u: Vector3) -> Vector3:
		var z := ph.z * u.z
		if u.z > 0.0:
			z += 0.012 * maxf(0.0, 1.0 - u.x * u.x) * maxf(0.0, 1.0 - u.y * u.y) * u.z
		return pc + Vector3(ph.x * (1.0 - 0.06 * u.y) * u.x, ph.y * u.y, z)
	blob("lona", pc, ph, 0.3, pmap, 32, 20)
	# zíper do bolso (arco por cima) com puxador
	var zp := []
	for i in 25:
		var a := lerpf(-15.0, 195.0, i / 24.0)
		var n := 2.0 / 0.3
		var ca := cos(deg_to_rad(a))
		var sa := sin(deg_to_rad(a))
		var uz := 0.62
		var r := pow((1.0 - pow(uz, n)) / (pow(absf(ca), n) + pow(absf(sa), n)), 1.0 / n)
		zp.append(pmap.call(Vector3(r * ca, r * sa, uz)))
	band("fita", zp, 0.012, 0.006, func(p): return Vector3(0, 0.1, 0.17), 1)
	var zpull: Vector3 = zp[17]
	box("metal", zpull + Vector3(0, -0.012, 0.012), Vector3(1, 0, 0), Vector3(0, 1, 0.3), Vector3(0.006, 0.012, 0.0025))
	band("plast", [zpull + Vector3(0, -0.022, 0.016), zpull + Vector3(0, -0.05, 0.022)], 0.008, 0.004, func(p): return Vector3(0, p.y, 0), 1)
	# etiqueta (velcro) no bolso
	box("etiq", pc + Vector3(0, -0.015, 0.05), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0.05, 0.03, 0.004), 0.12)
	# painel de fitas (MOLLE) em cima do bolso: 3 fileiras
	for uy in [0.16, 0.32, 0.48]:
		var row := []
		for i in 17:
			row.append(body_at(uy, lerpf(32.0, 148.0, i / 16.0)))
		band("fita", _out(row, 0.003), 0.022, 0.004, _ctr_xz(), 1)
		for i in [3, 6, 9, 12]:     # costuras das alcinhas (presilhas)
			var p: Vector3 = _out(row, 0.006)[i + 1]
			box("fita", p, Vector3(0, 1, 0), (p - _ctr_xz().call(p)).normalized(), Vector3(0.012, 0.003, 0.003), 0.3)
	# zíper principal: arco pela frente do topo, de um lado ao outro
	var zm := []
	for i in 33:
		zm.append(body_slice(0.55, lerpf(-25.0, 205.0, i / 32.0)))
	band("fita", _out_from(zm, Vector3(0, 0.215, 0.12), 0.002), 0.014, 0.006, func(p): return Vector3(0, 0.215, p.z), 1)
	for i in [13, 19]:      # puxadores deitados no zíper
		var p: Vector3 = zm[i]
		var nrm := (p - Vector3(0, 0.215, p.z)).normalized()
		var tg: Vector3 = (zm[i + 1] - zm[i - 1]).normalized()
		box("metal", p + nrm * 0.007, tg, Vector3(0, 0, 1).cross(tg).normalized() if absf(tg.z) < 0.9 else Vector3.UP, Vector3(0.009, 0.005, 0.0025))
	# alça de mão no topo
	var hp := []
	for i in 13:
		var a := PI * i / 12.0
		hp.append(Vector3(cos(a) * 0.045, 0.428 + sin(a) * 0.03, 0.02))
	band("fita", hp, 0.024, 0.008, func(p): return Vector3(0, 0.41, 0.02), 1)
	# bolsos de tela nas laterais
	for sx in [-1.0, 1.0]:
		var sc := Vector3(sx * 0.15, 0.12, 0.085)
		var sh := Vector3(0.028, 0.085, 0.056)
		blob("tela", sc, sh, 0.4, func(u: Vector3) -> Vector3:
			var y := sh.y * u.y
			var x := sh.x * u.x * (1.0 - 0.35 * smoothstep(-0.4, 1.0, u.y)) if u.x * sx > 0.0 else sh.x * u.x * 0.3
			return sc + Vector3(x, y, sh.z * u.z), 18, 12)
		band("fita", [sc + Vector3(sx * 0.012, 0.085, -0.055), sc + Vector3(sx * 0.03, 0.088, 0.0), sc + Vector3(sx * 0.012, 0.085, 0.055)], 0.008, 0.005, func(p): return Vector3(0, p.y, 0.085), 4)
	# fitas de compressão nas laterais (de trás até a frente, com fivela)
	for uy in [-0.05, 0.55]:
		for side in [[-8.0, 62.0, 52.0], [188.0, 118.0, 128.0]]:
			var pts := []
			for i in 15:
				pts.append(body_at(uy, lerpf(side[0], side[1], i / 14.0)))
			pts = _out(pts, 0.004)
			if uy < 0.2:
				for i in pts.size():
					pts[i] += Vector3(signf(pts[i].x) * 0.03, 0, 0)  # por fora do bolso de tela
			band("fita", pts, 0.02, 0.004, _ctr_xz(), 1)
			var bp: Vector3 = body_at(uy, side[2])
			var nrm: Vector3 = (bp - (_ctr_xz().call(bp) as Vector3)).normalized()
			if uy < 0.2:
				bp += Vector3(signf(bp.x) * 0.03, 0, 0)
			var tg: Vector3 = nrm.cross(Vector3.UP).normalized()
			box("plast", bp + nrm * 0.008, tg, Vector3.UP, Vector3(0.016, 0.014, 0.005))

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

# ---------------- alças ----------------

## no chão: alças acolchoadas deitadas no encosto, do topo até os cantos de baixo
func _straps_ground() -> void:
	for sx in [-1.0, 1.0]:
		var pts := [Vector3(sx * 0.05, 0.4, 0.0), Vector3(sx * 0.07, 0.36, -0.028), Vector3(sx * 0.085, 0.26, -0.034),
			Vector3(sx * 0.1, 0.16, -0.03), Vector3(sx * 0.115, 0.09, -0.024)]
		band("acolch", pts, 0.058, 0.016, func(p): return Vector3(p.x, p.y, 0.1), 5)
		band("fita", [Vector3(sx * 0.115, 0.09, -0.026), Vector3(sx * 0.125, 0.05, -0.02), Vector3(sx * 0.135, 0.02, 0.0)], 0.022, 0.004, func(p): return Vector3(p.x, p.y, 0.1), 4)
		box("plast", Vector3(sx * 0.118, 0.085, -0.034), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0.016, 0.012, 0.005))

## nas costas: as alças sobem do encosto, passam por cima dos ombros e descem pelo peito; fita do peito com fivela
## (o peito fica uns 25 cm à frente do encosto e o alto do ombro uns 47 cm acima do fundo da mochila)
func _straps_worn() -> void:
	var torso := func(p: Vector3) -> Vector3: return Vector3(signf(p.x) * 0.05, 0.3, -0.12)
	for sx in [-1.0, 1.0]:
		var pts := [Vector3(sx * 0.06, 0.38, 0.0), Vector3(sx * 0.07, 0.445, -0.02), Vector3(sx * 0.08, 0.478, -0.075),
			Vector3(sx * 0.088, 0.47, -0.15), Vector3(sx * 0.096, 0.43, -0.218), Vector3(sx * 0.104, 0.36, -0.258),
			Vector3(sx * 0.11, 0.27, -0.268), Vector3(sx * 0.118, 0.2, -0.26)]
		band("acolch", pts, 0.056, 0.016, torso, 5)
		# regulagem: fita da ponta da alça até o canto de baixo da mochila, por baixo do braço
		var lw := [Vector3(sx * 0.118, 0.2, -0.262), Vector3(sx * 0.13, 0.16, -0.25), Vector3(sx * 0.16, 0.1, -0.17),
			Vector3(sx * 0.165, 0.06, -0.08), Vector3(sx * 0.14, 0.03, 0.0)]
		band("fita", lw, 0.022, 0.004, func(p): return Vector3(0, p.y, -0.12), 4)
		box("plast", Vector3(sx * 0.12, 0.195, -0.27), Vector3(1, 0, 0.2 * sx), Vector3(0, 1, 0), Vector3(0.016, 0.012, 0.005))
	# fita do peito com fivela no meio
	band("fita", [Vector3(-0.106, 0.33, -0.272), Vector3(0.0, 0.33, -0.288), Vector3(0.106, 0.33, -0.272)], 0.016, 0.004, func(p): return Vector3(0, 0.33, -0.12), 4)
	box("plast", Vector3(0, 0.33, -0.293), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0.022, 0.012, 0.005))
