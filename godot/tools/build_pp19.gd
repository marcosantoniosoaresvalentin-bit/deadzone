## Monta a PP-19 do Deadzone: submetralhadora fictícia (desenho próprio, não copia arma real nem de jogo), feita só
## com código, peça por peça: caixa de aço estampado preto com o topo arredondado, friso de reforço e rebites dos lados,
## janela de ejeção e o manejo na frente do lado esquerdo; carregador helicoidal de polímero cor de ameixa embaixo do
## cano, com duas nervuras em espiral e quatro furos de contagem com o latão aparecendo; bloco da frente que segura o
## cano, a ponta do carregador e a massa; freio de boca com janelas dos lados e fenda em cima; coronha de tubo em laço
## com dobradiça, apoio de rosto e soleira de ameixa; miras próprias (alça de chapa sextavada com furo redondo e massa
## de aro com poste e ponto ciano).
##   godot --headless --path . -s res://tools/build_pp19.gd
## Saída: assets/weapons/pp19dz.res (miras em pé) e pp19dz_f.res (miras deitadas, para luneta/holográfica).
## Desenho em cm: x para a frente (0 = traseira da caixa), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem no eixo do cano em x = X0.
## Cada vértice leva: COLOR.r = material, COLOR.g = quina (desgaste), COLOR.b = oclusão dos cantos.
extends SceneTree

const X0 := 14.0
const SIGHT_Y := 6.0                # linha de mira (centro do furo da alça e ponto ciano da massa) acima do eixo do cano
const RT := 3.5                     # topo dos dentes do trilho
const OUT := "res://assets/weapons/pp19dz.res"
const OUT_F := "res://assets/weapons/pp19dz_f.res"
const SHADER := "res://assets/weapons/pp19dz.gdshader"
const TEX_N := "res://assets/weapons/m4dz_n.png"
const TEX_V := "res://assets/weapons/m4dz_v.png"

const STAMP := 0      # aço estampado com acabamento preto fosfatizado (caixa, tubo da coronha)
const BRASS := 1      # latão dos cartuchos (furos de contagem do carregador)
const STIPP := 2      # polímero ameixa pontilhado (lados do punho)
const STEEL := 3      # aço fosfatizado (cano, pinos, rebites)
const BRIGHT := 4     # aço polido (ferrolho na janela)
const RUBBER := 5     # soleira
const GLOW := 6       # ponto ciano da massa
const DARK := 7       # furos
const PLUM := 8       # polímero cor de ameixa (caixa de baixo, punho, carregador, apoio de rosto, coronha)
const BLK := 9        # aço preto (trilho, miras, bloco da frente, freio de boca, dobradiça)
const E := 16

enum {SIDE, TOP, FRONT, LOCAL}

var no_ao := false


class Part:
	var v := PackedVector3Array()
	var t := PackedInt32Array()
	var m := PackedInt32Array()
	func vert(p: Vector3) -> int:
		v.append(p)
		return v.size() - 1
	func tri(a: int, b: int, c: int, mat: int) -> void:
		t.append(a)
		t.append(b)
		t.append(c)
		m.append(mat)
	func volume() -> float:
		var s := 0.0
		for i in range(0, t.size(), 3):
			s += v[t[i]].dot(v[t[i + 1]].cross(v[t[i + 2]]))
		return s / 6.0
	func flip() -> void:
		for i in range(0, t.size(), 3):
			var x := t[i + 1]
			t[i + 1] = t[i + 2]
			t[i + 2] = x
	func orient() -> Part:
		if volume() < 0.0:
			flip()
		return self
	func xf(T: Transform3D) -> Part:
		for i in v.size():
			v[i] = T * v[i]
		if T.basis.determinant() < 0.0:
			flip()
		return self
	func add(o: Part) -> Part:
		var b := v.size()
		v.append_array(o.v)
		for i in o.t.size():
			t.append(o.t[i] + b)
		m.append_array(o.m)
		return self

# ---------------- polígonos ----------------
static func area2(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		var q := p[(i + 1) % p.size()]
		a += p[i].x * q.y - q.x * p[i].y
	return a * 0.5

static func ccw(p: PackedVector2Array) -> PackedVector2Array:
	if area2(p) < 0.0:
		var r := p.duplicate()
		r.reverse()
		return r
	return p

## contorno deslocado d (+ para fora, - para dentro), mesmos vértices (quinas em meia-esquadria)
static func off(p: PackedVector2Array, d: float) -> PackedVector2Array:
	if d == 0.0:
		return p
	var n := p.size()
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		var a := p[(i - 1 + n) % n]
		var b := p[i]
		var c := p[(i + 1) % n]
		var e1 := (b - a).normalized()
		var e2 := (c - b).normalized()
		var n1 := Vector2(e1.y, -e1.x)
		var n2 := Vector2(e2.y, -e2.x)
		out[i] = b + (n1 + n2) / maxf(1.0 + n1.dot(n2), 0.35) * d
	return out

static func rrect(x0: float, y0: float, x1: float, y1: float, r: float, seg := 3) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cs := [[x1 - r, y0 + r, -PI * 0.5], [x1 - r, y1 - r, 0.0], [x0 + r, y1 - r, PI * 0.5], [x0 + r, y0 + r, PI]]
	for c in cs:
		for k in seg + 1:
			var a: float = float(c[2]) + PI * 0.5 * float(k) / float(seg)
			out.append(Vector2(float(c[0]) + cos(a) * r, float(c[1]) + sin(a) * r))
	return out

static func circle(r: float, n: int, c := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in n:
		var a := TAU * float(k) / float(n)
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out

## cantos arredondados com raio r (seg pedaços por canto)
static func fillet(P: PackedVector2Array, r: float, seg := 3) -> PackedVector2Array:
	var Q := ccw(P)
	var n := Q.size()
	var out := PackedVector2Array()
	for i in n:
		var a := Q[(i - 1 + n) % n]
		var b := Q[i]
		var c := Q[(i + 1) % n]
		var d1 := (a - b).normalized()
		var d2 := (c - b).normalized()
		var ang := acos(clampf(d1.dot(d2), -1.0, 1.0))
		if ang > PI - 0.05:
			out.append(b)
			continue
		var t := minf(r / tan(ang * 0.5), minf((a - b).length(), (c - b).length()) * 0.45)
		var rr := t * tan(ang * 0.5)
		var p1 := b + d1 * t
		var p2 := b + d2 * t
		var ctr := b + (d1 + d2).normalized() * (rr / sin(ang * 0.5))
		var a1 := (p1 - ctr).angle()
		var da := wrapf((p2 - ctr).angle() - a1, -PI, PI)
		for k in seg + 1:
			out.append(ctr + Vector2.from_angle(a1 + da * float(k) / float(seg)) * rr)
	return out

static func octa(a: float, c: float, cy: float) -> PackedVector2Array:
	var R := a / cos(PI / 8.0)
	var out := PackedVector2Array()
	for k in 8:
		var ang := PI / 8.0 + float(k) * PI / 4.0
		var p := Vector2(cos(ang), sin(ang)) * R
		var pp := Vector2(cos(ang - PI / 4.0), sin(ang - PI / 4.0)) * R
		var pn := Vector2(cos(ang + PI / 4.0), sin(ang + PI / 4.0)) * R
		out.append(p + (pp - p).normalized() * c + Vector2(0, cy))
		out.append(p + (pn - p).normalized() * c + Vector2(0, cy))
	return out

static func xat(pts: Array, y: float) -> float:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if (y - a.y) * (y - b.y) <= 1e-6 and absf(b.y - a.y) > 1e-6:
			return lerpf(a.x, b.x, clampf((y - a.y) / (b.y - a.y), 0.0, 1.0))
	var p0: Vector2 = pts[0]
	var p1: Vector2 = pts[-1]
	return p0.x if absf(y - p0.y) < absf(y - p1.y) else p1.x

static func model(p: Vector3) -> Vector3:
	return Vector3(p.z, p.y, -(p.x - X0)) * 0.01

static func design(q: Vector3) -> Vector3:
	return Vector3(-q.z * 100.0 + X0, q.y * 100.0, q.x * 100.0)

static func about_s(pv: Vector2, ang: float) -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, 1), ang), Vector3(pv.x, pv.y, 0)) * Transform3D(Basis(), Vector3(-pv.x, -pv.y, 0))

static func mirror_s() -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(1, 1, -1)), Vector3.ZERO)

const FRAMES := {
	SIDE: Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3.ZERO),
	TOP: Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3.ZERO),
	FRONT: Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3.ZERO),
	LOCAL: Transform3D.IDENTITY}

# ---------------- sólidos ----------------
func tri_dir(p: Part, a: int, b: int, c: int, mat: int, dir: Vector3) -> void:
	if (p.v[b] - p.v[a]).cross(p.v[c] - p.v[a]).dot(dir) < 0.0:
		p.tri(a, c, b, mat)
	else:
		p.tri(a, b, c, mat)

## tampa de um contorno (índices dos vértices) virada para dir
func cap(p: Part, ids: PackedInt32Array, poly: PackedVector2Array, mat: int, dir: Vector3) -> void:
	var tr := Geometry2D.triangulate_polygon(poly)
	if tr.is_empty():
		push_warning("tampa não triangulou (%d pontos)" % poly.size())
		return
	for i in range(0, tr.size(), 3):
		tri_dir(p, ids[tr[i]], ids[tr[i + 1]], ids[tr[i + 2]], mat, dir)

## extrusão em anéis: rings = [[deslocamento (+ fora/- dentro), w, quina?], ...] do w maior para o menor.
## cap1 = tampa do primeiro anel, cap0 = do último (-2 = mesmo material, -1 = sem tampa); eflags = quinas do contorno
func stack(poly: PackedVector2Array, rings: Array, mat: int, frame := SIDE, cap1 := -2, cap0 := -2, eflags := []) -> Part:
	var P := ccw(poly)
	var n := P.size()
	var part := Part.new()
	var idx := []
	for r in rings:
		var Q := off(P, float(r[0]))
		var row := PackedInt32Array()
		for q in Q:
			row.append(part.vert(Vector3(q.x, q.y, float(r[1]))))
		idx.append(row)
	for k in rings.size() - 1:
		var A: PackedInt32Array = idx[k]
		var B: PackedInt32Array = idx[k + 1]
		var ring_e := bool(rings[k + 1][2])
		for j in n:
			var j2 := (j + 1) % n
			var em := mat | (E if ring_e or (j < eflags.size() and bool(eflags[j])) else 0)
			part.tri(A[j], B[j], B[j2], em)
			part.tri(A[j], B[j2], A[j2], em)
	if cap1 != -1:
		cap(part, idx[0], off(P, float(rings[0][0])), mat if cap1 == -2 else cap1, Vector3(0, 0, 1))
	if cap0 != -1:
		cap(part, idx[-1], off(P, float(rings[-1][0])), mat if cap0 == -2 else cap0, Vector3(0, 0, -1))
	part.xf(FRAMES[frame])
	return part.orient()

## extrusão com quinas arredondadas (bev, passos) entre w0 e w1
func prism(poly: PackedVector2Array, w0: float, w1: float, bev: float, mat: int, steps := 1, frame := SIDE, cap_mat := -2, eflags := []) -> Part:
	var a := minf(w0, w1)
	var b := maxf(w0, w1)
	var rings := []
	if bev <= 0.0:
		rings = [[0.0, b, false], [0.0, a, false]]
	else:
		for k in steps + 1:
			var ph := PI * 0.5 * float(k) / float(steps)
			rings.append([-bev * (1.0 - sin(ph)), b - bev * (1.0 - cos(ph)), k > 0])
		for k in range(steps, -1, -1):
			var ph := PI * 0.5 * float(k) / float(steps)
			rings.append([-bev * (1.0 - sin(ph)), a + bev * (1.0 - cos(ph)), k < steps])
	return stack(poly, rings, mat, frame, cap_mat, cap_mat, eflags)

## sólido de revolução em volta do eixo x do desenho: perfil (x, r); r = 0 fecha num polo; loop = anel fechado
func lathe(prof: PackedVector2Array, seg: int, mat: int, edges := [], loop := false, mats := []) -> Part:
	var part := Part.new()
	var rows := []
	for p in prof:
		if p.y <= 0.00001:
			rows.append(PackedInt32Array([part.vert(Vector3(p.x, 0, 0))]))
		else:
			var row := PackedInt32Array()
			for k in seg:
				var a := TAU * float(k) / float(seg)
				row.append(part.vert(Vector3(p.x, p.y * cos(a), p.y * sin(a))))
			rows.append(row)
	var ns := prof.size() if loop else prof.size() - 1
	for i in ns:
		var A: PackedInt32Array = rows[i]
		var B: PackedInt32Array = rows[(i + 1) % prof.size()]
		var mm: int = (int(mats[i]) if i < mats.size() else mat) | (E if (i < edges.size() and bool(edges[i])) else 0)
		if A.size() == 1 and B.size() == 1:
			continue
		for k in seg:
			var k2 := (k + 1) % seg
			if A.size() == 1:
				part.tri(A[0], B[k], B[k2], mm)
			elif B.size() == 1:
				part.tri(A[k], B[0], A[k2], mm)
			else:
				part.tri(A[k], B[k], B[k2], mm)
				part.tri(A[k], B[k2], A[k2], mm)
	return part.orient()

## seções (s, y) ao longo de x (mesmo número de pontos), tampas nas pontas
func loft(secs: Array, xs: Array, mat: int, edges := []) -> Part:
	var part := Part.new()
	var rows := []
	for i in secs.size():
		var row := PackedInt32Array()
		for q in (secs[i] as PackedVector2Array):
			row.append(part.vert(Vector3(float(xs[i]), q.y, q.x)))
		rows.append(row)
	var n: int = (secs[0] as PackedVector2Array).size()
	for i in secs.size() - 1:
		var A: PackedInt32Array = rows[i]
		var B: PackedInt32Array = rows[i + 1]
		var mm: int = mat | (E if (i < edges.size() and bool(edges[i])) else 0)
		for j in n:
			var j2 := (j + 1) % n
			part.tri(A[j], B[j], B[j2], mm)
			part.tri(A[j], B[j2], A[j2], mm)
	cap(part, rows[0], secs[0], mat, Vector3(-1, 0, 0))
	cap(part, rows[-1], secs[-1], mat, Vector3(1, 0, 0))
	return part.orient()

## sólido por seções horizontais: cada seção é um contorno (x, s) anti-horário na altura ys[i];
## matf(centro, normal) escolhe o material de cada faixa
func ring_loft(secs: Array, ys: Array, matf: Callable, cap_mat: int) -> Part:
	var part := Part.new()
	var rows := []
	for i in secs.size():
		var row := PackedInt32Array()
		for q in (secs[i] as PackedVector2Array):
			row.append(part.vert(Vector3(q.x, float(ys[i]), q.y)))
		rows.append(row)
	var n: int = (secs[0] as PackedVector2Array).size()
	for i in secs.size() - 1:
		var A: PackedInt32Array = rows[i]
		var B: PackedInt32Array = rows[i + 1]
		for j in n:
			var j2 := (j + 1) % n
			var c := (part.v[A[j]] + part.v[B[j2]]) * 0.5
			var nr := (part.v[B[j]] - part.v[A[j]]).cross(part.v[A[j2]] - part.v[A[j]])
			var mm: int = matf.call(c, nr)
			part.tri(A[j], B[j2], B[j], mm)
			part.tri(A[j], A[j2], B[j2], mm)
	cap(part, rows[0], secs[0], cap_mat, Vector3(0, 1, 0) if float(ys[0]) > float(ys[-1]) else Vector3(0, -1, 0))
	cap(part, rows[-1], secs[-1], cap_mat, Vector3(0, -1, 0) if float(ys[0]) > float(ys[-1]) else Vector3(0, 1, 0))
	return part.orient()

## tubo (guarda-mão): seções de fora e de dentro ao longo de x
func tube(outer: Array, inner: Array, xs: Array, mat: int, edges := []) -> Part:
	var part := Part.new()
	var O := []
	var I := []
	for i in xs.size():
		var ro := PackedInt32Array()
		var ri := PackedInt32Array()
		for q in (outer[i] as PackedVector2Array):
			ro.append(part.vert(Vector3(float(xs[i]), q.y, q.x)))
		for q in (inner[i] as PackedVector2Array):
			ri.append(part.vert(Vector3(float(xs[i]), q.y, q.x)))
		O.append(ro)
		I.append(ri)
	var n: int = (outer[0] as PackedVector2Array).size()
	for i in xs.size() - 1:
		var mm: int = mat | (E if (i < edges.size() and bool(edges[i])) else 0)
		var o0: PackedInt32Array = O[i]
		var o1: PackedInt32Array = O[i + 1]
		var i0: PackedInt32Array = I[i]
		var i1: PackedInt32Array = I[i + 1]
		for j in n:
			var j2 := (j + 1) % n
			part.tri(o0[j], o1[j], o1[j2], mm)
			part.tri(o0[j], o1[j2], o0[j2], mm)
			part.tri(i0[j], i1[j2], i1[j], mat)
			part.tri(i0[j], i0[j2], i1[j2], mat)
	for e in [0, xs.size() - 1]:
		var dir := Vector3(-1, 0, 0) if e == 0 else Vector3(1, 0, 0)
		var oe: PackedInt32Array = O[e]
		var ie: PackedInt32Array = I[e]
		for j in n:
			var j2 := (j + 1) % n
			tri_dir(part, oe[j], oe[j2], ie[j2], mat, dir)
			tri_dir(part, oe[j], ie[j2], ie[j], mat, dir)
	return part.orient()

## pino/botão redondo atravessando de s0 a s1 no ponto (x, y)
func pin(x: float, y: float, r: float, s0: float, s1: float, mat: int, seg := 14) -> Part:
	var c := minf(0.05, r * 0.25)
	var p := lathe(PackedVector2Array([Vector2(s0, 0), Vector2(s0, r - c), Vector2(s0 + c, r), Vector2(s1 - c, r), Vector2(s1, r - c), Vector2(s1, 0)]),
		seg, mat, [false, true, false, true, false])
	return p.xf(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(x, y, 0)))

## confere se a malha é fechada (cada aresta usada uma vez em cada sentido)
func check(p: Part, nm: String) -> void:
	var ed := {}
	var bad := 0
	for i in range(0, p.t.size(), 3):
		for k in 3:
			var key := Vector2i(p.t[i + k], p.t[i + (k + 1) % 3])
			if ed.has(key):
				bad += 1
			ed[key] = true
	for key in ed:
		if not ed.has(Vector2i(key.y, key.x)):
			bad += 1
	if bad > 0:
		print("ABERTA ", nm, " arestas ruins ", bad)

# ---------------- cortes (CSG) ----------------
var _dm := {}
func dmat(code: int) -> Material:
	if not _dm.has(code):
		var m := StandardMaterial3D.new()
		m.resource_name = str(code)
		_dm[code] = m
	return _dm[code]

func to_mesh(p: Part) -> ArrayMesh:
	var groups := {}
	for i in p.m.size():
		if not groups.has(p.m[i]):
			groups[p.m[i]] = []
		(groups[p.m[i]] as Array).append(i)
	var am := ArrayMesh.new()
	for code in groups:
		var V := PackedVector3Array()
		var I := PackedInt32Array()
		var map := {}
		for ti in groups[code]:
			for k in [0, 2, 1]:
				var vi: int = p.t[int(ti) * 3 + k]
				if not map.has(vi):
					map[vi] = V.size()
					V.append(model(p.v[vi]))
				I.append(map[vi])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = V
		arr[Mesh.ARRAY_INDEX] = I
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, dmat(int(code)))
	return am

func csg(adds: Array, subs: Array, nm := "") -> Part:
	var root := CSGCombiner3D.new()
	get_root().add_child(root)
	var k := 0
	for p in adds:
		check(p, "%s+%d" % [nm, k])
		k += 1
		var c := CSGMesh3D.new()
		c.mesh = to_mesh(p)
		root.add_child(c)
	for p in subs:
		var c := CSGMesh3D.new()
		c.mesh = to_mesh(p)
		c.operation = CSGShape3D.OPERATION_SUBTRACTION
		root.add_child(c)
	await process_frame
	var am := root.bake_static_mesh()
	root.free()
	var out := Part.new()
	if am == null:
		push_error("CSG vazio: " + nm)
		return out
	for s in am.get_surface_count():
		var mt := am.surface_get_material(s)
		var code := int(String(mt.resource_name)) if mt else BLK
		var a := am.surface_get_arrays(s)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var has_i: bool = a[Mesh.ARRAY_INDEX] != null
		var I := PackedInt32Array(a[Mesh.ARRAY_INDEX]) if has_i else PackedInt32Array()
		var n := I.size() if has_i else V.size()
		for i in range(0, n, 3):
			var ids := []
			for kk in [0, 2, 1]:
				ids.append(out.vert(design(V[I[i + kk]] if has_i else V[i + kk])))
			out.tri(ids[0], ids[1], ids[2], code)
	return out


# ---------------- peças ----------------
## cápsula (cilindro de pontas redondas) ao longo de x, passando por (y, s): fresa das caneluras
func capsule(x0: float, x1: float, r: float, y: float, s: float, mat: int, n := 5) -> Part:
	var prof := PackedVector2Array()
	for k in n + 1:
		var a := PI * 0.5 * float(k) / float(n)
		prof.append(Vector2(x0 + r - cos(a) * r, sin(a) * r))
	for k in n + 1:
		var a := PI * 0.5 * float(k) / float(n)
		prof.append(Vector2(x1 - r + sin(a) * r, cos(a) * r))
	return lathe(prof, 18, mat).xf(Transform3D(Basis(), Vector3(0, y, s)))

## sólido de revolução em volta de um eixo paralelo a s, passando por (x, y): perfil (s, raio)
func slathe(prof: PackedVector2Array, seg: int, mat: int, x: float, y: float, edges := []) -> Part:
	return lathe(prof, seg, mat, edges).xf(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(x, y, 0)))

## cápsula de a até b (pontas redondas)
func capsule3(a: Vector3, b: Vector3, r: float, mat: int, n := 5) -> Part:
	var L := a.distance_to(b)
	var c := capsule(0.0, L, r, 0.0, 0.0, mat, n)
	var bx := (b - a).normalized()
	var by := (Vector3(0, 0, 1) if absf(bx.z) < 0.9 else Vector3(1, 0, 0)).cross(bx).normalized()
	return c.xf(Transform3D(Basis(bx, by, bx.cross(by)), a))

## parafuso de a até b (seg = 6: cabeça sextavada)
func screw(a: Vector3, b: Vector3, r: float, mat: int, seg := 6) -> Part:
	var L := a.distance_to(b)
	var c := minf(0.04, r * 0.25)
	var p := lathe(PackedVector2Array([Vector2(0, 0), Vector2(0, r - c), Vector2(c, r), Vector2(L - c, r), Vector2(L, r - c), Vector2(L, 0)]),
		seg, mat, [false, true, false, true, false])
	var bx := (b - a).normalized()
	var by := (Vector3(0, 0, 1) if absf(bx.z) < 0.9 else Vector3(1, 0, 0)).cross(bx).normalized()
	return p.xf(Transform3D(Basis(bx, by, bx.cross(by)), a))

# ---------------- peças ----------------
static func _pv(a: Array) -> PackedVector2Array:
	return PackedVector2Array(a)

## largura em função de y (pontos (largura, y))
static func _wat(pts: Array, y: float) -> float:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if (y - a.y) * (y - b.y) <= 1e-6 and absf(b.y - a.y) > 1e-6:
			return lerpf(a.x, b.x, clampf((y - a.y) / (b.y - a.y), 0.0, 1.0))
	return (pts[-1] as Vector2).x

## rebaixo no lado direito (s > 0): contorno (x, y) da superfície w0 até o fundo w1, com a borda chanfrada
func recess(poly: PackedVector2Array, w0: float, w1: float, floor_mat: int, wall := BLK, ch := 0.1) -> Part:
	return stack(poly, [[ch, w0 + 0.6, false], [ch, w0 - 0.02, false], [0.0, w0 - 0.02 - ch, true], [0.0, w1, false]], wall, SIDE, -2, floor_mat)

## cilindro em pé (eixo vertical) em (x, s), de y0 a y1
func vcyl(x: float, s: float, y0: float, y1: float, r: float, mat: int, seg := 16) -> Part:
	var c := minf(0.05, r * 0.25)
	var p := lathe(_pv([Vector2(y0, 0), Vector2(y0, r - c), Vector2(y0 + c, r), Vector2(y1 - c, r), Vector2(y1, r - c), Vector2(y1, 0)]), seg, mat,
		[false, true, false, true, false])
	return p.xf(Transform3D(Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), Vector3(x, 0, s)))


# ---------------- peças da PP-19 ----------------
## tubo de raio r ao longo de um caminho (pontos do desenho), seg lados; taper = quantos pontos afinam nas pontas
## (nervura que some na superfície); pontas fechadas
func sweep(path: PackedVector3Array, r: float, mat: int, seg := 14, taper := 0) -> Part:
	var part := Part.new()
	var n := path.size()
	var rows := []
	var t0 := (path[1] - path[0]).normalized()
	var nrm := (Vector3(0, 0, 1) if absf(t0.z) < 0.9 else Vector3(0, 1, 0)).cross(t0).normalized()
	var prev := t0
	for i in n:
		var t := (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
		var ax := prev.cross(t)
		if ax.length() > 1e-7:
			nrm = nrm.rotated(ax.normalized(), prev.angle_to(t))
		nrm = (nrm - t * nrm.dot(t)).normalized()
		var bn := t.cross(nrm)
		prev = t
		var rr := r
		if taper > 0:
			rr = r * sqrt(clampf(minf(float(i) + 0.15, float(n - 1 - i) + 0.15) / float(taper), 0.0, 1.0))
		var row := PackedInt32Array()
		for k in seg:
			var a := TAU * float(k) / float(seg)
			row.append(part.vert(path[i] + (nrm * cos(a) + bn * sin(a)) * rr))
		rows.append(row)
	for i in n - 1:
		var A: PackedInt32Array = rows[i]
		var B: PackedInt32Array = rows[i + 1]
		for k in seg:
			var k2 := (k + 1) % seg
			part.tri(A[k], B[k2], B[k], mat)
			part.tri(A[k], A[k2], B[k2], mat)
	var c0 := part.vert(path[0])
	var c1 := part.vert(path[n - 1])
	var R0: PackedInt32Array = rows[0]
	var R1: PackedInt32Array = rows[n - 1]
	for k in seg:
		var k2 := (k + 1) % seg
		part.tri(c0, R0[k2], R0[k], mat)
		part.tri(c1, R1[k], R1[k2], mat)
	return part.orient()

## caminho (x, y) no plano do meio com as quinas de dentro arredondadas (raio rr[i] em cada ponto)
static func round_path(P: Array, rr: Array, seg := 9) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := P.size()
	for i in n:
		var b: Vector2 = P[i]
		if i == 0 or i == n - 1 or float(rr[i]) <= 0.0:
			out.append(Vector3(b.x, b.y, 0))
			continue
		var a: Vector2 = P[i - 1]
		var c: Vector2 = P[i + 1]
		var d1 := (a - b).normalized()
		var d2 := (c - b).normalized()
		var ang := acos(clampf(d1.dot(d2), -1.0, 1.0))
		var t := minf(float(rr[i]) / tan(ang * 0.5), minf((a - b).length(), (c - b).length()) * 0.45)
		var r := t * tan(ang * 0.5)
		var p1 := b + d1 * t
		var p2 := b + d2 * t
		var ctr := b + (d1 + d2).normalized() * (r / sin(ang * 0.5))
		var a1 := (p1 - ctr).angle()
		var da := wrapf((p2 - ctr).angle() - a1, -PI, PI)
		for k in seg + 1:
			var q := ctr + Vector2.from_angle(a1 + da * float(k) / float(seg)) * r
			out.append(Vector3(q.x, q.y, 0))
	return out

## seção (s, y): fundo reto, lados retos e o topo com quinas de raio rt (faixa plana do trilho no meio)
static func rsec(w: float, y0: float, y1: float, rb: float, rt: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cs := [[w - rb, y0 + rb, -PI * 0.5, rb, 2], [w - rt, y1 - rt, 0.0, rt, 6], [-w + rt, y1 - rt, PI * 0.5, rt, 6], [-w + rb, y0 + rb, PI, rb, 2]]
	for c in cs:
		var nn: int = c[4]
		for k in nn + 1:
			var a: float = float(c[2]) + PI * 0.5 * float(k) / float(nn)
			out.append(Vector2(float(c[0]) + cos(a) * float(c[3]), float(c[1]) + sin(a) * float(c[3])))
	return out

const RW := 1.85                    # meia largura da caixa
const RX1 := 27.0                   # frente da caixa

## caixa (aço estampado preto): topo arredondado, friso de reforço embaixo dos dois lados, janela de ejeção com o
## ferrolho polido (direita) e a fenda do manejo (esquerda)
func receiver() -> Part:
	var sec := rsec(RW, -2.4, 2.5, 0.2, 1.0)
	var body := loft([off(sec, -0.12), sec, sec, off(sec, -0.12)], [0.0, 0.12, RX1 - 0.12, RX1], STAMP, [true, false, true])
	var adds := [body]
	for sd in [1.0, -1.0]:
		adds.append(capsule(1.0, 26.0, 0.2, -1.72, (RW - 0.07) * sd, STAMP))
	var cuts := []
	cuts.append(recess(rrect(13.0, -1.2, 17.4, 0.6, 0.22, 3), RW, 1.05, STEEL, STAMP, 0.06))
	cuts.append(recess(rrect(13.45, -0.8, 16.6, 0.25, 0.15, 2), 1.05, 0.85, BRIGHT, STEEL, 0.04))
	cuts.append(recess(rrect(13.8, -0.45, 15.3, -0.1, 0.1, 2), 0.85, 0.6, DARK, BRIGHT, 0.03))
	cuts.append(recess(rrect(15.2, 0.05, 25.6, 0.55, 0.22, 2), RW, 1.25, DARK, STAMP, 0.04).xf(mirror_s()))
	# painéis estampados rasos: dois à direita (antes e depois da janela), um comprido à esquerda
	for pn in [[2.0, 11.8, 1.0], [18.4, 25.6, 1.0], [2.0, 13.6, -1.0]]:
		var c := recess(rrect(float(pn[0]), -1.15, float(pn[1]), 0.55, 0.45, 3), RW, RW - 0.15, STAMP, STAMP, 0.06)
		cuts.append(c.xf(mirror_s()) if float(pn[2]) < 0.0 else c)
	return await csg(adds, cuts, "caixa")

## rebites dos dois lados, nas pontas da caixa
func rivets() -> Part:
	var p := Part.new()
	for x in [1.0, 26.2]:
		for y in [-0.95, 0.5]:
			p.add(pin(x, y, 0.2, -RW - 0.07, RW + 0.07, STEEL, 10))
	return p

## trilho por cima da caixa
func rail(x0: float, x1: float) -> Part:
	var dy := RT - 3.87
	var base := _pv([Vector2(-0.8, 2.84 + dy), Vector2(0.8, 2.84 + dy), Vector2(0.8, 3.37 + dy), Vector2(1.06, 3.6 + dy), Vector2(-1.06, 3.6 + dy),
		Vector2(-0.8, 3.37 + dy)])
	var p := prism(base, x0, x1, 0.04, BLK, 1, FRONT)
	var tooth := _pv([Vector2(-1.06, 3.52 + dy), Vector2(1.06, 3.52 + dy), Vector2(1.08, 3.62 + dy), Vector2(1.08, 3.79 + dy), Vector2(1.0, RT),
		Vector2(-1.0, RT), Vector2(-1.08, 3.79 + dy), Vector2(-1.08, 3.62 + dy)])
	var x := x0 + 0.26
	while x + 0.477 <= x1 - 0.1:
		p.add(stack(tooth, [[0.0, x + 0.477, false], [0.0, x, false]], BLK, FRONT, -2, -2, [false, false, false, true, false, true, false, false]))
		x += 1.0
	return p

## manejo na frente do lado esquerdo: cursor na fenda, haste curta e a bola achatada
func charging() -> Part:
	var p := prism(rrect(23.9, 0.12, 25.45, 0.48, 0.1, 2), -RW + 0.4, -RW - 0.08, 0.04, STEEL, 1)
	p.add(pin(24.7, 0.3, 0.2, -RW - 0.75, -RW + 0.1, STEEL, 12))
	p.add(slathe(_pv([Vector2(-RW - 0.6, 0), Vector2(-RW - 0.6, 0.38), Vector2(-RW - 0.78, 0.56), Vector2(-RW - 1.12, 0.62), Vector2(-RW - 1.38, 0.5),
		Vector2(-RW - 1.46, 0.26), Vector2(-RW - 1.47, 0)]), 18, BLK, 24.7, 0.3, [false, true, false, true, true, false]))
	return p

## caixa de baixo (ameixa) com o guarda-mato redondo
func lower() -> Part:
	var p := prism(_pv([Vector2(0.4, -2.3), Vector2(14.2, -2.3), Vector2(14.2, -4.1), Vector2(1.0, -4.1), Vector2(0.4, -3.5)]), -1.95, 1.95, 0.15, PLUM, 2)
	p.add(prism(_pv([Vector2(4.2, -4.0), Vector2(4.75, -6.35), Vector2(5.7, -7.0), Vector2(12.1, -7.0), Vector2(13.25, -6.35), Vector2(13.45, -5.3),
		Vector2(13.45, -4.0), Vector2(12.8, -4.0), Vector2(12.8, -5.25), Vector2(12.6, -6.0), Vector2(11.95, -6.35), Vector2(5.95, -6.35),
		Vector2(5.35, -5.9), Vector2(4.95, -4.0)]), -0.7, 0.7, 0.16, PLUM, 2))
	return p

## punho: frente com três apoios entre os dedos, rabo de castor atrás em cima, barriga da palma e pé alargado
static func _gf(y: float) -> float:
	var x := 4.85 + (y + 4.0) * 0.3
	for yb in [-7.7, -9.85, -12.0]:
		x += 0.2 * exp(-pow((y - float(yb)) / 0.42, 2.0))
	return x + smoothstep(-12.9, -13.7, y) * 0.3 - smoothstep(-14.0, -14.3, y) * 0.45

static func _gb(y: float) -> float:
	var x := 4.85 + (y + 4.0) * 0.3 - 4.55
	x -= 0.45 * exp(-pow((y + 4.55) / 0.32, 2.0))
	x -= 0.3 * exp(-pow((y + 9.2) / 2.3, 2.0))
	return x - smoothstep(-12.8, -13.6, y) * 0.3 + smoothstep(-13.9, -14.3, y) * 0.4

static func _gw(y: float) -> float:
	return 1.3 + smoothstep(-4.0, -7.0, y) * 0.2 + smoothstep(-12.6, -13.6, y) * 0.1 - smoothstep(-14.0, -14.3, y) * 0.12

func grip() -> Part:
	var ys := []
	var y := -4.0
	while y > -14.25:
		ys.append(y)
		y -= 0.3
	ys.append(-14.3)
	var secs := []
	for yy in ys:
		secs.append(gsec(_gf(yy), _gb(yy), _gw(yy)))
	for st in [[0.16, -14.43], [0.42, -14.52]]:
		var d: float = st[0]
		secs.append(gsec(_gf(-14.3) - d, _gb(-14.3) + d, _gw(-14.3) - d * 1.1))
		ys.append(st[1])
	var gm := func(c: Vector3, nr: Vector3) -> int:
		var nn := nr.normalized()
		if c.y < -5.2 and c.y > -12.8 and absf(nn.z) > 0.55:
			return STIPP
		return PLUM
	return ring_loft(secs, ys, gm, PLUM)

## carregador helicoidal (ameixa) embaixo do cano: tubo com dois frisos atrás e um na frente, quatro furos de contagem
## do lado direito com o latão aparecendo; a ponta de trás encosta na caixa de baixo e a da frente entra no bloco
const MY := -5.0                    # eixo do carregador
const MR := 2.7                     # raio
const MX0 := 14.3
const MX1 := 38.0
const HX0 := 18.2                   # nervuras em espiral: começo, fim e passo (duas, meia volta uma da outra)
const HX1 := 33.8
const HP := 7.8

func mag() -> Part:
	var g := MR - 0.14
	var prof := _pv([Vector2(MX0, 0), Vector2(MX0, 1.9), Vector2(MX0 + 0.15, 2.35), Vector2(MX0 + 0.45, 2.62), Vector2(MX0 + 0.8, MR),
		Vector2(16.0, MR), Vector2(16.0, g), Vector2(16.3, g), Vector2(16.3, MR), Vector2(16.7, MR), Vector2(16.7, g), Vector2(17.0, g), Vector2(17.0, MR),
		Vector2(34.5, MR), Vector2(34.5, g), Vector2(34.8, g), Vector2(34.8, MR),
		Vector2(MX1 - 0.45, MR), Vector2(MX1 - 0.15, MR - 0.15), Vector2(MX1, MR - 0.45), Vector2(MX1, 1.6), Vector2(MX1 - 0.12, 1.6),
		Vector2(MX1 - 0.12, 1.32), Vector2(MX1, 1.32), Vector2(MX1, 0.85), Vector2(MX1 + 0.3, 0.8), Vector2(MX1 + 0.3, 0)])
	var ed := []
	for i in prof.size() - 1:
		ed.append(false)
	for i in [1, 2, 3, 17, 18]:
		ed[i] = true
	var body := lathe(prof, 44, PLUM, ed).xf(Transform3D(Basis(), Vector3(0, MY, 0)))
	var cuts := []
	for k in 4:
		var x := HX0 + HP * 0.5 * (float(k) + 0.5)
		cuts.append(recess(circle(0.32, 16, Vector2(x, MY)), MR, MR - 0.38, BRASS, PLUM, 0.05))
	var p := await csg([body], cuts, "carregador")
	# chave de dar corda na mola (aço preto) no cubo da frente
	p.add(prism(rrect(-0.68, MY - 0.17, 0.68, MY + 0.17, 0.12, 2), MX1 + 0.22, MX1 + 0.62, 0.05, BLK, 1, FRONT))
	return p

## as duas nervuras em espiral do carregador (somem na superfície nas pontas)
func helix_rib() -> Part:
	var p := Part.new()
	var n := int((HX1 - HX0) / HP * 72.0)
	for j in 2:
		var path := PackedVector3Array()
		for i in n + 1:
			var x := lerpf(HX0, HX1, float(i) / float(n))
			var th := TAU * (x - HX0) / HP + PI * 0.5 + PI * float(j)
			path.append(Vector3(x, MY + cos(th) * (MR - 0.03), sin(th) * (MR - 0.03)))
		p.add(sweep(path, 0.2, PLUM, 10, 6))
	return p

const FT := 3.0                     # topo da torre da massa (baixa: deitada, a massa quase some da janela da holográfica)
## bloco da frente (aço preto): bossa redonda no cano, alma descendo até o colar que abraça a metade de cima da
## ponta do carregador e a torre da massa em cima; furo de passar a bandoleira na torre
func front_block() -> Part:
	var tower := prism(_pv([Vector2(-0.55, FT), Vector2(0.55, FT), Vector2(0.78, 0.8), Vector2(-0.78, 0.8)]), 35.4, 38.0, 0.12, BLK, 2, FRONT)
	var boss := lathe(_pv([Vector2(35.4, 0), Vector2(35.4, 1.2), Vector2(35.55, 1.35), Vector2(37.85, 1.35), Vector2(38.0, 1.2), Vector2(38.0, 0)]), 28, BLK,
		[false, true, false, true, false])
	var web := prism(_pv([Vector2(-0.9, -0.4), Vector2(0.9, -0.4), Vector2(1.45, -2.4), Vector2(-1.45, -2.4)]), 35.6, 37.8, 0.1, BLK, 2, FRONT)
	var collar := lathe(_pv([Vector2(35.4, MR - 0.2), Vector2(35.4, MR + 0.2), Vector2(35.55, MR + 0.35), Vector2(37.85, MR + 0.35), Vector2(38.0, MR + 0.2),
		Vector2(38.0, MR - 0.2)]), 48, BLK, [false, true, false, true, false, false], true).xf(Transform3D(Basis(), Vector3(0, MY, 0)))
	var cuts := []
	cuts.append(lathe(_pv([Vector2(35.0, 0), Vector2(35.0, MR + 0.03), Vector2(38.4, MR + 0.03), Vector2(38.4, 0)]), 48, BLK).xf(Transform3D(Basis(), Vector3(0, MY, 0))))
	cuts.append(prism(_pv([Vector2(35.0, MY - 4.0), Vector2(38.4, MY - 4.0), Vector2(38.4, MY - 0.45), Vector2(35.0, MY - 0.45)]), -4.0, 4.0, 0.0, BLK))
	cuts.append(pin(36.7, 1.95, 0.32, -1.2, 1.2, DARK, 16))
	return await csg([tower, boss, web, collar], cuts, "bloco da frente")

## cano com a porca na frente da caixa
func barrel() -> Part:
	var p := lathe(_pv([Vector2(RX1 - 0.3, 0), Vector2(RX1 - 0.3, 0.9), Vector2(38.3, 0.9), Vector2(38.3, 0)]), 22, STEEL)
	p.add(lathe(_pv([Vector2(RX1 - 0.3, 0), Vector2(RX1 - 0.3, 1.12), Vector2(RX1 - 0.1, 1.25), Vector2(RX1 + 1.0, 1.25), Vector2(RX1 + 1.2, 1.05),
		Vector2(RX1 + 1.2, 0)]), 8, BLK, [false, true, false, true, false]))
	return p

## freio de boca (aço preto): duas janelas atravessando dos lados, fenda comprida em cima, faces da chave atrás
func muzzle() -> Part:
	var body := lathe(_pv([Vector2(38.0, 0.45), Vector2(38.0, 0.92), Vector2(38.15, 1.05), Vector2(43.75, 1.05), Vector2(44.0, 0.86),
		Vector2(44.0, 0.45)]), 24, BLK, [false, true, false, true, false, false], true, [BLK, BLK, BLK, BLK, BLK, DARK])
	var cuts := []
	for w in [[39.35, 40.55], [41.15, 42.35]]:
		cuts.append(prism(rrect(float(w[0]), -0.52, float(w[1]), 0.52, 0.22, 3), -1.5, 1.5, 0.0, DARK))
	cuts.append(prism(rrect(39.55, -0.27, 42.15, 0.27, 0.25, 3), 0.3, 1.5, 0.0, DARK, 1, TOP))
	for sd in [1.0, -1.0]:
		cuts.append(prism(_pv([Vector2(38.2, -1.3), Vector2(38.9, -1.3), Vector2(38.9, 1.3), Vector2(38.2, 1.3)]), 0.88 * sd, 1.4 * sd, 0.0, BLK))
	return await csg([body], cuts, "freio de boca")

## alça: base presa no trilho; em cima, a chapa sextavada com o furo redondo numa haste estreita (rebate para a frente)
func rear_sight(folded: bool) -> Part:
	var b0 := RT - 0.05
	var p := prism(_pv([Vector2(0.9, b0), Vector2(4.5, b0), Vector2(4.5, b0 + 0.6), Vector2(4.15, b0 + 0.95), Vector2(1.25, b0 + 0.95),
		Vector2(0.9, b0 + 0.6)]), -1.3, 1.3, 0.1, BLK, 1)
	p.add(pin(3.8, b0 + 0.45, 0.4, -1.72, -1.3, STEEL))
	var cx := 2.7
	var R := 1.02
	var pv := Vector2(cx, b0 + 0.75)
	var tw := Part.new()
	var hy := SIGHT_Y - R * 0.866
	tw.add(prism(_pv([Vector2(-0.38, b0 + 0.6), Vector2(0.38, b0 + 0.6), Vector2(0.2, hy + 0.15), Vector2(-0.2, hy + 0.15)]), cx - 0.17, cx + 0.17,
		0.03, BLK, 1, FRONT))
	var hx := PackedVector2Array()
	for k in 6:
		var a := TAU * float(k) / 6.0
		hx.append(Vector2(cos(a), sin(a)) * R + Vector2(0, SIGHT_Y))
	var plate := prism(fillet(hx, 0.1, 2), cx - 0.16, cx + 0.16, 0.04, BLK, 1, FRONT)
	var hole := lathe(_pv([Vector2(cx - 0.5, 0), Vector2(cx - 0.5, 0.42), Vector2(cx + 0.5, 0.42), Vector2(cx + 0.5, 0)]), 28, BLK)
	tw.add(await csg([plate], [hole.xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0)))], "sextavada"))
	tw.add(pin(pv.x, pv.y, 0.26, -1.42, 1.42, STEEL))
	if folded:
		tw.xf(about_s(pv, -PI * 0.5))
	p.add(tw)
	return p

## massa: base comprida em cima da torre; aro redondo com o poste e o ponto ciano dentro, numa lâmina (rebate para trás)
const FX := 36.7
func front_sight(folded: bool) -> Part:
	var b0 := FT - 0.05
	var p := prism(_pv([Vector2(33.6, b0 + 0.05), Vector2(37.75, b0), Vector2(37.75, b0 + 0.55), Vector2(37.45, b0 + 0.85), Vector2(33.9, b0 + 0.85),
		Vector2(33.6, b0 + 0.55)]), -0.8, 0.8, 0.1, BLK, 1)
	var pv := Vector2(FX - 0.3, b0 + 0.85)
	var tw := Part.new()
	tw.add(prism(_pv([Vector2(-0.45, b0 + 0.5), Vector2(0.45, b0 + 0.5), Vector2(0.22, SIGHT_Y - 0.7), Vector2(-0.22, SIGHT_Y - 0.7)]), FX - 0.26, FX + 0.26,
		0.03, BLK, 1, FRONT))
	tw.add(lathe(_pv([Vector2(FX - 0.28, 0.62), Vector2(FX - 0.28, 0.8), Vector2(FX + 0.28, 0.8), Vector2(FX + 0.28, 0.62)]), 32, BLK,
		[true, false, true, false], true).xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	tw.add(prism(_pv([Vector2(-0.15, SIGHT_Y - 0.66), Vector2(0.15, SIGHT_Y - 0.66), Vector2(0.09, SIGHT_Y + 0.08), Vector2(-0.09, SIGHT_Y + 0.08)]),
		FX - 0.1, FX + 0.1, 0.0, BLK, 1, FRONT))
	if not folded:
		# deitada, o ponto ficaria virado para cima, aparecendo na janela da holográfica
		tw.add(lathe(_pv([Vector2(FX - 0.15, 0), Vector2(FX - 0.15, 0.085), Vector2(FX - 0.09, 0.085), Vector2(FX - 0.09, 0)]), 14, GLOW)
			.xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	tw.add(pin(pv.x, pv.y, 0.28, -0.95, 0.95, STEEL))
	if folded:
		tw.xf(about_s(pv, PI * 0.5))
	p.add(tw)
	return p

## seletor redondo dos dois lados, pinos, gatilho e a alavanca do carregador na frente do guarda-mato
func controls() -> Part:
	var p := Part.new()
	p.add(pin(2.3, -3.2, 0.5, -2.17, 2.17, BLK, 18))
	for sd in [-1.0, 1.0]:
		var lv := prism(fillet(_pv([Vector2(2.35, -2.95), Vector2(2.35, -3.45), Vector2(0.95, -3.8), Vector2(0.75, -3.55)]), 0.12, 1), 2.02, 2.2, 0.04, BLK, 1)
		p.add(lv.xf(mirror_s()) if sd < 0.0 else lv)
	for pp in [[6.6, -3.45], [9.0, -3.35]]:
		p.add(pin(float(pp[0]), float(pp[1]), 0.18, -2.0, 2.0, STEEL, 12))
	p.add(prism(_pv([Vector2(7.6, -4.1), Vector2(8.0, -4.1), Vector2(7.85, -4.8), Vector2(7.6, -5.35), Vector2(7.25, -5.65), Vector2(7.1, -5.5),
		Vector2(7.37, -5.05), Vector2(7.55, -4.55)]), -0.2, 0.2, 0.04, STEEL, 1))
	p.add(prism(fillet(_pv([Vector2(13.6, -3.9), Vector2(14.2, -3.9), Vector2(14.22, -6.4), Vector2(13.95, -6.75), Vector2(13.6, -6.5)]), 0.1, 1),
		-0.75, 0.75, 0.06, STEEL, 1))
	return p

## coronha: dobradiça (dobra para a direita), tubo de aço em laço, apoio de rosto e soleira de ameixa, borracha atrás
func stock() -> Part:
	var p := Part.new()
	p.add(prism(fillet(_pv([Vector2(-2.5, -3.8), Vector2(0.15, -3.8), Vector2(0.15, 2.35), Vector2(-2.0, 2.35), Vector2(-2.5, 1.8)]), 0.25, 2),
		-1.65, 1.65, 0.2, BLK, 2))
	p.add(vcyl(-1.15, 1.72, -3.6, 2.15, 0.36, STEEL))
	p.add(pin(-1.15, -0.6, 0.38, -1.95, -1.6, STEEL))
	var path := round_path([Vector2(-1.2, 1.2), Vector2(-18.6, 1.85), Vector2(-19.6, -9.7)], [0.0, 2.4, 0.0])
	var b0 := Vector2(-19.6, -9.7)
	var b1 := Vector2(-12.0, -3.2)
	var b2 := Vector2(-1.2, -2.9)
	for k in range(1, 19):
		var t := float(k) / 18.0
		var q := b0 * (1.0 - t) * (1.0 - t) + b1 * 2.0 * (1.0 - t) * t + b2 * t * t
		path.append(Vector3(q.x, q.y, 0))
	p.add(sweep(path, 0.55, STAMP, 14))
	p.add(prism(fillet(_pv([Vector2(-5.6, 0.7), Vector2(-6.7, 2.3), Vector2(-8.1, 2.95), Vector2(-13.7, 3.05), Vector2(-14.9, 2.45), Vector2(-15.2, 0.75),
		Vector2(-14.5, 0.35), Vector2(-6.3, 0.2)]), 0.45, 3), -1.12, 1.12, 0.32, PLUM, 3))
	p.add(prism(fillet(_pv([Vector2(-18.1, 2.6), Vector2(-20.75, 2.95), Vector2(-20.95, -10.4), Vector2(-20.2, -10.95), Vector2(-18.5, -10.5),
		Vector2(-17.95, -8.8), Vector2(-18.35, -4.0), Vector2(-17.95, 0.8)]), 0.5, 3), -1.55, 1.55, 0.36, PLUM, 3))
	p.add(prism(fillet(_pv([Vector2(-21.6, 2.75), Vector2(-20.55, 3.0), Vector2(-20.75, -10.55), Vector2(-21.35, -11.0), Vector2(-21.75, -10.4)]), 0.3, 2),
		-1.68, 1.68, 0.3, RUBBER, 2))
	p.add(qd_cup(-19.45, -7.7, 1.55))
	return p

## copo de engate rápido da bandoleira (dos dois lados), em (x, y)
func qd_cup(x: float, y: float, w: float) -> Part:
	var prof := _pv([Vector2(w - 0.3, 0), Vector2(w - 0.3, 0.6), Vector2(w + 0.04, 0.6), Vector2(w + 0.1, 0.54), Vector2(w + 0.1, 0.36), Vector2(w + 0.02, 0.3),
		Vector2(w + 0.02, 0)])
	var T := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(x, y, 0))
	var p := Part.new()
	for sd in [1.0, -1.0]:
		var c := lathe(prof, 16, STEEL, [false, false, true, false, false, false], false, [STEEL, STEEL, STEEL, STEEL, DARK, DARK]).xf(T)
		p.add(c.xf(mirror_s()) if sd < 0.0 else c)
	return p

## seção do punho (x, s): frente e costas arredondadas, lados quase retos
func gsec(xf: float, xb: float, b: float, n := 28) -> PackedVector2Array:
	var out := PackedVector2Array()
	var xc := (xf + xb) * 0.5
	var a := (xf - xb) * 0.5
	for k in n:
		var t := TAU * k / n
		var c := cos(t)
		var sn := sin(t)
		var ce := signf(c) * pow(absf(c), 0.77)
		var se := signf(sn) * pow(absf(sn), 0.77)
		out.append(Vector2(xc + a * ce, b * (0.9 - 0.1 * c) * se))
	return out

# ---------------- acabamento: normais, oclusão, UV ----------------
static func _key(q: Vector3) -> Vector3i:
	return Vector3i(roundi(q.x * 1e5), roundi(q.y * 1e5), roundi(q.z * 1e5))

func finish(p: Part, mat: Material) -> ArrayMesh:
	var nt := p.t.size() / 3
	var P := PackedVector3Array()
	P.resize(nt * 3)
	var FN := PackedVector3Array()
	FN.resize(nt)
	var CA := PackedFloat32Array()
	CA.resize(nt * 3)
	var ok := PackedByteArray()
	ok.resize(nt)
	for i in nt:
		for k in 3:
			P[i * 3 + k] = model(p.v[p.t[i * 3 + k]])
		var a := P[i * 3]
		var b := P[i * 3 + 1]
		var c := P[i * 3 + 2]
		var cr := (b - a).cross(c - a)
		ok[i] = 1 if cr.length() > 1e-11 else 0
		FN[i] = cr.normalized() if ok[i] == 1 else Vector3.UP
		CA[i * 3] = (b - a).angle_to(c - a)
		CA[i * 3 + 1] = (c - b).angle_to(a - b)
		CA[i * 3 + 2] = (a - c).angle_to(b - c)
	var adj := {}
	for c in nt * 3:
		if ok[c / 3] == 0:
			continue
		var kk := _key(P[c])
		if adj.has(kk):
			(adj[kk] as Array).append(c)
		else:
			adj[kk] = [c]
	var N := PackedVector3Array()
	N.resize(nt * 3)
	var lim := cos(deg_to_rad(36.0))
	for c in nt * 3:
		var f := c / 3
		if ok[f] == 0:
			continue
		var acc := Vector3.ZERO
		for c2 in adj[_key(P[c])]:
			var f2: int = int(c2) / 3
			if FN[f2].dot(FN[f]) >= lim:
				acc += FN[f2] * CA[int(c2)]
		N[c] = acc.normalized() if acc.length_squared() > 1e-20 else FN[f]
	var AO := PackedFloat32Array()
	AO.resize(nt * 3)
	AO.fill(1.0)
	if not no_ao:
		var space := get_root().world_3d.space
		var body := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
		var shp := PhysicsServer3D.concave_polygon_shape_create()
		PhysicsServer3D.shape_set_data(shp, {"faces": P, "backface_collision": true})
		PhysicsServer3D.body_add_shape(body, shp)
		PhysicsServer3D.body_set_space(body, space)
		await physics_frame
		await physics_frame
		var dss := PhysicsServer3D.space_get_direct_state(space)
		var q := PhysicsRayQueryParameters3D.new()
		q.hit_back_faces = true
		var NR := 28
		var dirs: Array[Vector3] = []
		for i in NR:
			var u1 := (float(i) + 0.5) / float(NR)
			var ph := float(i) * 2.39996
			dirs.append(Vector3(sqrt(u1) * cos(ph), sqrt(u1) * sin(ph), sqrt(1.0 - u1)))
		var memo := {}
		for c in nt * 3:
			if ok[c / 3] == 0:
				continue
			var n := N[c]
			var mk := "%s|%d,%d,%d" % [_key(P[c]), roundi(n.x * 40.0), roundi(n.y * 40.0), roundi(n.z * 40.0)]
			if memo.has(mk):
				AO[c] = memo[mk]
				continue
			var tx := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
			var ty := n.cross(tx)
			var o := P[c] + n * 0.0004
			var occ := 0.0
			for d in dirs:
				q.from = o
				q.to = o + (tx * d.x + ty * d.y + n * d.z) * 0.05
				var h := dss.intersect_ray(q)
				if not h.is_empty():
					occ += 1.0 - ((h.position as Vector3) - o).length() / 0.05
			var ao := clampf(1.0 - occ / float(NR) * 1.7, 0.08, 1.0)
			memo[mk] = ao
			AO[c] = ao
		PhysicsServer3D.free_rid(body)
		PhysicsServer3D.free_rid(shp)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var used := 0
	for i in nt:
		if ok[i] == 0:
			continue
		used += 1
		var code := p.m[i]
		var fn := FN[i]
		var ax := absf(fn.x)
		var ay := absf(fn.y)
		var az := absf(fn.z)
		for k in [0, 2, 1]:
			var c: int = i * 3 + k
			var q3 := P[c]
			var uv := Vector2(q3.z, q3.y) if (ax >= ay and ax >= az) else (Vector2(q3.x, q3.z) if ay >= az else Vector2(q3.x, q3.y))
			st.set_color(Color(float(code & 15) / 15.0, 1.0 if (code & E) != 0 else 0.0, AO[c], 1.0))
			st.set_normal(N[c])
			st.set_uv(uv * 20.0)
			st.add_vertex(q3)
	st.index()
	st.generate_tangents()
	var am := st.commit()
	am.surface_set_material(0, mat)
	print("  triângulos: ", used)
	return am



func material() -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(SHADER)
	sm.set_shader_parameter("tex_n", load(TEX_N))
	sm.set_shader_parameter("tex_v", load(TEX_V))
	return sm


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--no-ao":
			no_ao = true
	_run()

func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var common := Part.new()
	common.add(await receiver())
	common.add(rivets())
	common.add(rail(0.6, 26.4))
	common.add(charging())
	common.add(lower())
	common.add(grip())
	common.add(await mag())
	common.add(helix_rib())
	common.add(await front_block())
	common.add(barrel())
	common.add(await muzzle())
	common.add(stock())
	common.add(controls())
	print("peças prontas em ", Time.get_ticks_msec() - t0, " ms")
	var up := Part.new()
	up.add(common)
	up.add(await rear_sight(false))
	up.add(front_sight(false))
	# com luneta/holográfica: as duas miras deitam
	var fo := Part.new()
	fo.add(common)
	fo.add(await rear_sight(true))
	fo.add(front_sight(true))
	var mat := material()
	if OS.get_cmdline_user_args().has("--sem-miras"):
		# lendária com mira especial (scripts/gun_skin.gd): a mesma arma sem a alça e a massa, em <OUT>_s.res;
		# antes confere se o gerador ainda faz o mesmo modelo que está salvo
		var ref_sm: ArrayMesh = load(OUT)
		var up_sm: ArrayMesh = await finish(up, mat)
		var sm_sm: ArrayMesh = await finish(common, mat)
		print("SEM MIRAS ", OUT, " vértices ", up_sm.surface_get_array_len(0), " / salvo ", ref_sm.surface_get_array_len(0),
			" aabb igual ", up_sm.get_aabb().is_equal_approx(ref_sm.get_aabb()), " -> sem miras ", sm_sm.surface_get_array_len(0))
		ResourceSaver.save(sm_sm, OUT.replace(".res", "_s.res"), ResourceSaver.FLAG_COMPRESS)
		quit()
		return
	var m1: ArrayMesh = await finish(up, mat)
	var m2: ArrayMesh = await finish(fo, mat)
	ResourceSaver.save(m1, OUT, ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(m2, OUT_F, ResourceSaver.FLAG_COMPRESS)
	print("PP-19 pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	quit()
