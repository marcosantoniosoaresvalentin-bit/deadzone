## Monta a AK do Deadzone: modelo fictício (desenho próprio, não copia arma real nem de jogo), feito só com código,
## peça por peça: caixa da culatra com painéis rebaixados, tampa com nervuras e trilho, cano, tubo e bloco de gases,
## quebra-chamas de três janelas, guarda-mãos e coronha de madeira, punho quadriculado, pente curvo com nervuras e
## miras de ferro (alça de lâmina com entalhe e dois pontos verdes, massa num anel aberto com ponto laranja).
##   godot --headless --path . -s res://tools/build_ak.gd
## Saída: assets/weapons/akdz.res (alça em pé, tampa lisa) e akdz_f.res (alça deitada e trilho na tampa, para luneta/holográfica).
## Desenho em cm: x para a frente (0 = traseira da caixa da culatra), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem no eixo do cano em x = X0.
## Cada vértice leva: COLOR.r = material, COLOR.g = quina (desgaste), COLOR.b = oclusão dos cantos.
extends SceneTree

const X0 := 19.0
const SIGHT_Y := 5.3                # linha de mira (pontos verdes da alça e ponto laranja da massa) acima do eixo do cano
const OUT := "res://assets/weapons/akdz.res"
const OUT_F := "res://assets/weapons/akdz_f.res"
const SHADER := "res://assets/weapons/akdz.gdshader"
const TEX_N := "res://assets/weapons/m4dz_n.png"
const TEX_V := "res://assets/weapons/m4dz_v.png"
const TEX_W := "res://assets/weapons/akdz_w.png"

const BLUE := 0       # aço oxidado (azulado escuro)
const WOOD := 1       # madeira dos guarda-mãos (veio ao longo do cano)
const WOODG := 2      # madeira do punho (veio ao longo do punho)
const STEEL := 3      # aço fosfatizado (pinos, parafusos)
const BRIGHT := 4     # aço polido (ferrolho e manejo)
const RUBBER := 5
const GLOW := 6       # ponto laranja da massa
const DARK := 7       # furos
const MAGS := 8       # aço do pente
const GLOW2 := 9      # pontos verdes da alça
const CHECK := 10     # madeira quadriculada do punho
const RAIL := 11      # trilho
const WOODS := 12     # madeira da coronha (veio ao longo da coronha)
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
		var code := int(String(mt.resource_name)) if mt else BLUE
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

## caixa da culatra: aço oxidado, janela de ejeção à direita (ferrolho polido no fundo), alojamento do pente embaixo
## e um painel rebaixado de quina chanfrada em cada lado
func receiver() -> Part:
	var body := prism(PackedVector2Array([Vector2(0.0, -3.35), Vector2(0.25, -3.55), Vector2(23.9, -3.55), Vector2(24.6, -2.85),
		Vector2(24.6, 0.95), Vector2(0.0, 0.95)]), -1.62, 1.62, 0.1, BLUE, 1)
	var cuts := []
	cuts.append(prism(rrect(17.15, -5.0, 23.4, -1.0, 0.3), -1.42, 1.42, 0.0, BLUE))
	cuts.append(stack(rrect(12.2, -0.6, 20.4, 1.4, 0.3), [[0.1, 2.6, false], [0.1, 1.62, false], [0.0, 1.52, true], [0.0, 0.95, false]],
		BLUE, SIDE, -2, STEEL))
	for sd in [-1.0, 1.0]:
		var vp := fillet(PackedVector2Array([Vector2(2.6, -3.05), Vector2(15.4, -3.05), Vector2(15.4, -1.75), Vector2(3.5, -1.75),
			Vector2(2.6, -2.35)]), 0.25)
		var c := stack(vp, [[0.08, 2.4, false], [0.08, 1.62, false], [0.0, 1.54, true], [0.0, 1.5, false]], BLUE, SIDE)
		cuts.append(c.xf(mirror_s()) if sd < 0.0 else c)
	return await csg([body], cuts, "caixa")

const DC_SEC := [Vector2(1.71, 0.5), Vector2(1.71, 1.55), Vector2(1.64, 2.15), Vector2(1.45, 2.6), Vector2(1.12, 2.88), Vector2(0.62, 2.98),
	Vector2(-0.62, 2.98), Vector2(-1.12, 2.88), Vector2(-1.45, 2.6), Vector2(-1.64, 2.15), Vector2(-1.71, 1.55), Vector2(-1.71, 0.5)]

## tampa da caixa: arredondada em cima, três nervuras na frente e o botão da trava atrás
func dust_cover() -> Part:
	var s := PackedVector2Array(DC_SEC)
	var p := loft([off(s, -0.14), s, s, off(s, -0.14)], [0.25, 0.4, 24.2, 24.35], BLUE, [true, false, true])
	var rib := PackedVector2Array([Vector2(1.3, 2.0), Vector2(1.74, 2.17), Vector2(1.54, 2.67), Vector2(1.17, 2.97), Vector2(0.64, 3.08),
		Vector2(-0.64, 3.08), Vector2(-1.17, 2.97), Vector2(-1.54, 2.67), Vector2(-1.74, 2.17), Vector2(-1.3, 2.0)])
	for xc in [15.4, 18.6, 21.8]:
		p.add(prism(rib, xc - 0.4, xc + 0.4, 0.05, BLUE, 1, FRONT))
	p.add(prism(rrect(-0.4, 1.25, 0.6, 2.2, 0.25), -0.55, 0.55, 0.08, STEEL, 1))
	return p

## trilho em cima da tampa (luneta e mira holográfica)
func rail(x0: float, x1: float) -> Part:
	var base := PackedVector2Array([Vector2(-0.78, 2.8), Vector2(0.78, 2.8), Vector2(0.78, 3.32), Vector2(1.04, 3.58), Vector2(-1.04, 3.58),
		Vector2(-0.78, 3.32)])
	var p := prism(base, x0, x1, 0.04, RAIL, 1, FRONT)
	var tooth := PackedVector2Array([Vector2(-1.04, 3.5), Vector2(1.04, 3.5), Vector2(1.06, 3.6), Vector2(1.06, 3.77), Vector2(0.98, 3.85),
		Vector2(-0.98, 3.85), Vector2(-1.06, 3.77), Vector2(-1.06, 3.6)])
	var x := x0 + 0.26
	while x + 0.477 <= x1 - 0.1:
		p.add(stack(tooth, [[0.0, x + 0.477, false], [0.0, x, false]], RAIL, FRONT, -2, -2, [false, false, false, true, false, true, false, false]))
		x += 1.0
	return p

## lendária sem miras (--sem-miras): sem a base da alça, a tampa e o guarda-mão de cima ficam com a boca aberta (vista de
## trás parece um anel de mira); esta emenda lisa de aço sobe da tampa até o guarda-mão e fecha o vão
func emenda() -> Part:
	var a := PackedVector2Array(DC_SEC)
	var b := PackedVector2Array(UHG_SEC)
	return loft([off(a, -0.07), a, b, off(b, -0.08)], [24.28, 24.6, 30.7, 31.05], BLUE, [true, false, true])

## alça: base em volta do cano, folha com cursor e a lâmina com entalhe em U e dois pontos verdes atrás.
## folded: lâmina deitada para a frente (com luneta/holográfica)
func rear_sight(folded: bool) -> Part:
	var p := prism(PackedVector2Array([Vector2(24.45, 0.3), Vector2(31.0, 0.3), Vector2(31.0, 2.9), Vector2(30.35, 3.95), Vector2(24.45, 3.95)]),
		-1.42, 1.42, 0.1, BLUE, 1)
	p.add(prism(PackedVector2Array([Vector2(25.3, 3.87), Vector2(30.4, 3.87), Vector2(30.75, 4.0), Vector2(30.4, 4.17), Vector2(25.3, 4.19)]),
		-1.12, 1.12, 0.05, BLUE, 1))
	p.add(prism(rrect(27.6, 3.73, 28.6, 4.4, 0.12), -1.3, 1.3, 0.06, BLUE, 1))
	p.add(pin(28.1, 4.07, 0.2, -1.52, -1.25, STEEL, 12))
	p.add(pin(30.1, 3.5, 0.3, -1.55, 1.55, STEEL, 14))
	var bl := Part.new()
	var poly := PackedVector2Array([Vector2(1.08, 4.11), Vector2(1.3, 4.4), Vector2(1.3, 5.45), Vector2(1.17, 5.6), Vector2(0.5, 5.6),
		Vector2(0.4, 5.5)])
	for k in 13:
		var a := -PI * float(k) / 12.0
		poly.append(Vector2(cos(a) * 0.4, SIGHT_Y - 0.08 + sin(a) * 0.4))
	poly.append_array(PackedVector2Array([Vector2(-0.4, 5.5), Vector2(-0.5, 5.6), Vector2(-1.17, 5.6), Vector2(-1.3, 5.45),
		Vector2(-1.3, 4.4), Vector2(-1.08, 4.11)]))
	bl.add(prism(poly, 25.15, 25.5, 0.03, BLUE, 1, FRONT))
	for sd in [-1.0, 1.0]:
		bl.add(lathe(PackedVector2Array([Vector2(25.1, 0), Vector2(25.1, 0.11), Vector2(25.22, 0.11), Vector2(25.22, 0)]), 14, GLOW2)
			.xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0.74 * sd))))
	if folded:
		bl.xf(about_s(Vector2(25.5, 4.19), -PI * 0.5))
	p.add(bl)
	return p

## massa: cinta no cano, torre, anel aberto em cima (protege a massa) e a massa fina com o ponto laranja atrás
func front_sight() -> Part:
	var p := lathe(PackedVector2Array([Vector2(58.4, 0.0), Vector2(58.4, 1.02), Vector2(58.55, 1.17), Vector2(61.65, 1.17), Vector2(61.8, 1.02),
		Vector2(61.8, 0.0)]), 22, BLUE, [false, true, false, true, false])
	p.add(prism(PackedVector2Array([Vector2(58.75, 0.6), Vector2(61.45, 0.6), Vector2(60.95, 3.3), Vector2(60.75, 4.3), Vector2(59.35, 4.3),
		Vector2(59.15, 3.3)]), -0.55, 0.55, 0.12, BLUE, 2))
	var ring := PackedVector2Array()
	var ro := 1.22
	var ri := 0.96
	var go := acos(0.36 / ro)
	var gi := acos(0.36 / ri)
	for k in 25:
		var a := lerpf(PI - go, TAU + go, float(k) / 24.0)
		ring.append(Vector2(cos(a) * ro, SIGHT_Y + sin(a) * ro))
	for k in 25:
		var a := lerpf(TAU + gi, PI - gi, float(k) / 24.0)
		ring.append(Vector2(cos(a) * ri, SIGHT_Y + sin(a) * ri))
	p.add(prism(ring, 59.35, 60.75, 0.08, BLUE, 1, FRONT))
	p.add(prism(PackedVector2Array([Vector2(-0.2, 4.15), Vector2(0.2, 4.15), Vector2(0.2, 5.4), Vector2(0.14, 5.47), Vector2(-0.14, 5.47),
		Vector2(-0.2, 5.4)]), 59.85, 60.25, 0.0, BLUE, 1, FRONT))
	p.add(lathe(PackedVector2Array([Vector2(59.79, 0), Vector2(59.79, 0.15), Vector2(59.9, 0.15), Vector2(59.9, 0)]), 14, GLOW)
		.xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	return p

func barrel() -> Part:
	return lathe(PackedVector2Array([Vector2(24.45, 0), Vector2(24.45, 1.24), Vector2(30.4, 1.24), Vector2(30.8, 1.07), Vector2(47.5, 1.07),
		Vector2(47.9, 0.93), Vector2(57.9, 0.93), Vector2(58.2, 0.8), Vector2(62.4, 0.8), Vector2(62.4, 0)]), 20, BLUE)

## tubo de gases em cima do cano, com três anéis de resfriamento na frente do guarda-mão
func gas_tube() -> Part:
	var p := lathe(PackedVector2Array([Vector2(30.6, 0), Vector2(30.6, 0.92), Vector2(51.05, 0.92), Vector2(51.2, 0.8), Vector2(51.2, 0)]),
		20, BLUE, [false, false, true])
	for xc in [48.6, 49.4, 50.2]:
		p.add(lathe(PackedVector2Array([Vector2(xc - 0.16, 0), Vector2(xc - 0.16, 1.0), Vector2(xc - 0.1, 1.07), Vector2(xc + 0.1, 1.07),
			Vector2(xc + 0.16, 1.0), Vector2(xc + 0.16, 0)]), 20, BLUE, [false, true, false, true, false]))
	return p.xf(Transform3D(Basis(), Vector3(0, 2.45, 0)))

## bloco de gases: une o cano e o tubo, com o alto de trás inclinado e a tampa do regulador na frente
func gas_block() -> Part:
	var pts := circle(1.3, 24)
	pts.append_array(circle(1.15, 24, Vector2(0, 2.45)))
	var hull := Geometry2D.convex_hull(pts)
	if hull.size() > 1 and hull[0].is_equal_approx(hull[hull.size() - 1]):
		hull.remove_at(hull.size() - 1)
	var body := prism(hull, 51.0, 54.6, 0.12, BLUE, 2, FRONT)
	var wedge := prism(PackedVector2Array([Vector2(50.7, 2.7), Vector2(52.8, 3.72), Vector2(52.8, 4.5), Vector2(50.7, 4.5)]), -2.0, 2.0, 0.0, BLUE)
	var g: Part = await csg([body], [wedge], "bloco de gases")
	g.add(lathe(PackedVector2Array([Vector2(54.5, 0), Vector2(54.5, 0.66), Vector2(54.85, 0.66), Vector2(54.95, 0.56), Vector2(54.95, 0)]),
		16, STEEL, [false, false, true, false]).xf(Transform3D(Basis(), Vector3(0, 2.45, 0))))
	g.add(pin(52.2, -0.55, 0.2, -1.42, 1.42, STEEL, 12))
	return g

## seção do guarda-mão de baixo (s, y), anti-horária: calha rasa em cima, laterais um pouco abauladas, fundo redondo
static func lhg_sec(w: float, bot: float) -> PackedVector2Array:
	var R := [Vector2(0.55, bot + 0.03), Vector2(w - 0.95, bot + 0.2), Vector2(w - 0.45, bot + 0.55), Vector2(w - 0.12, bot + 1.15),
		Vector2(w + 0.04, -0.4), Vector2(w + 0.05, 0.6), Vector2(w, 1.2), Vector2(w - 0.15, 1.45), Vector2(1.85, 1.45), Vector2(1.62, 1.18)]
	var out := PackedVector2Array([Vector2(0.0, bot)])
	for q in R:
		out.append(q)
	for i in range(R.size() - 1, -1, -1):
		var q: Vector2 = R[i]
		out.append(Vector2(-q.x, q.y))
	return out

## guarda-mão de baixo (madeira): abraça o cano, com a ponta da frente descendo (apoio da mão) e duas caneluras de cada lado
func lower_hg() -> Part:
	var st := [[24.62, -2.45, -0.12], [24.78, -2.5, 0.0], [30.0, -2.55, 0.0], [42.8, -2.55, 0.0], [44.2, -2.72, 0.0], [45.2, -3.0, 0.0],
		[45.75, -3.15, 0.0], [46.0, -3.15, 0.0], [46.15, -3.08, -0.12]]
	var secs := []
	var xs := []
	var ed := []
	for e in st:
		secs.append(off(lhg_sec(2.25, float(e[1])), float(e[2])))
		xs.append(float(e[0]))
	for i in st.size() - 1:
		ed.append(i == 0 or i == st.size() - 2)
	var body := loft(secs, xs, WOOD, ed)
	var cuts := []
	for sd in [-1.0, 1.0]:
		cuts.append(capsule(27.2, 43.2, 0.36, 0.35, 2.48 * sd, WOOD))
		cuts.append(capsule(27.2, 43.2, 0.36, -0.85, 2.4 * sd, WOOD))
	return await csg([body], cuts, "guarda-mão de baixo")

## cinta de aço na frente do guarda-mão de baixo
func band() -> Part:
	return lathe(PackedVector2Array([Vector2(46.1, 0), Vector2(46.1, 1.22), Vector2(46.22, 1.34), Vector2(46.88, 1.34), Vector2(47.0, 1.22),
		Vector2(47.0, 0)]), 22, BLUE, [false, true, false, true, false])

const UHG_SEC := [Vector2(2.1, 1.5), Vector2(2.12, 2.2), Vector2(2.0, 2.85), Vector2(1.7, 3.35), Vector2(1.2, 3.68), Vector2(0.6, 3.8),
	Vector2(-0.6, 3.8), Vector2(-1.2, 3.68), Vector2(-1.7, 3.35), Vector2(-2.0, 2.85), Vector2(-2.12, 2.2), Vector2(-2.1, 1.5)]

## guarda-mão de cima (madeira) em volta do tubo de gases, com três respiros escuros de cada lado e a ponteira de aço
func upper_hg() -> Part:
	var s := PackedVector2Array(UHG_SEC)
	var body := loft([off(s, -0.12), s, s, off(s, -0.1)], [30.95, 31.1, 46.88, 47.0], WOOD, [true, false, true])
	var cuts := []
	for sd in [-1.0, 1.0]:
		for xc in [35.0, 38.6, 42.2]:
			var c := stack(rrect(xc - 1.15, 2.32, xc + 1.15, 2.88, 0.26), [[0.07, 3.0, false], [0.07, 2.08, false], [0.0, 2.0, true], [0.0, 1.62, false]],
				WOOD, SIDE, -2, DARK)
			cuts.append(c.xf(mirror_s()) if sd < 0.0 else c)
	var u: Part = await csg([body], cuts, "guarda-mão de cima")
	u.add(prism(off(s, 0.05), 46.95, 47.7, 0.12, BLUE, 2, FRONT))
	return u

## quebra-chamas: três janelas de cada lado, dois furos em cima e a boca cortada em bisel
func brake() -> Part:
	var body := lathe(PackedVector2Array([Vector2(61.75, 0.42), Vector2(61.75, 0.98), Vector2(61.9, 1.15), Vector2(65.75, 1.15), Vector2(66.1, 0.95),
		Vector2(66.1, 0.42)]), 24, BLUE, [false, true, false, true, false, false], true, [BLUE, BLUE, BLUE, BLUE, BLUE, DARK])
	var cuts := []
	for xc in [62.75, 63.65, 64.55]:
		cuts.append(prism(rrect(xc - 0.28, -0.58, xc + 0.28, 0.58, 0.26), -2.0, 2.0, 0.0, BLUE))
	for xc in [63.2, 64.6]:
		cuts.append(lathe(PackedVector2Array([Vector2(0.0, 0), Vector2(0.0, 0.2), Vector2(2.0, 0.2), Vector2(2.0, 0)]), 12, BLUE)
			.xf(Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(xc, 0, 0))))
	cuts.append(prism(PackedVector2Array([Vector2(65.25, 1.6), Vector2(66.6, -0.35), Vector2(66.6, 1.6)]), -2.0, 2.0, 0.0, BLUE))
	return await csg([body], cuts, "quebra-chamas")

static func stk_top(x: float) -> float:
	return 0.95 + x / 21.5 * 3.03

static func stk_bot(x: float) -> float:
	if x >= -1.2:
		return lerpf(-3.5, -3.72, -x / 1.2)
	return -3.72 + (x + 1.2) * 0.515

## seção da coronha (s, y), anti-horária: retângulo de cantos redondos (mais redondos em cima)
static func stk_sec(w: float, top: float, bot: float, rt: float, rb: float, seg := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cs := [[w - rb, bot + rb, -PI * 0.5, rb], [w - rt, top - rt, 0.0, rt], [-w + rt, top - rt, PI * 0.5, rt], [-w + rb, bot + rb, PI, rb]]
	for c in cs:
		for k in seg + 1:
			var a: float = float(c[2]) + PI * 0.5 * float(k) / float(seg)
			out.append(Vector2(float(c[0]) + cos(a) * float(c[3]), float(c[1]) + sin(a) * float(c[3])))
	return out

## coronha de madeira (veio ao longo dela), soleira de aço e as linguetas de aço da caixa em cima e embaixo
func stock() -> Part:
	var xs := [-21.5, -21.32, -18.0, -14.0, -10.0, -6.0, -3.0, -1.2, -0.3, 0.0]
	var secs := []
	for i in xs.size():
		var x: float = xs[i]
		var t := -x / 21.5
		var sec := stk_sec(lerpf(1.62, 1.9, t), stk_top(x), stk_bot(x), lerpf(0.62, 0.92, t), lerpf(0.42, 0.68, t))
		if i == 0:
			sec = off(sec, -0.12)
		secs.append(sec)
	var body := loft(secs, xs, WOODS, [true])
	# duas caneluras de cada lado, paralelas ao alto da coronha (combinam com as do guarda-mão)
	var cuts := []
	for sd in [-1.0, 1.0]:
		for dy in [1.25, 2.3]:
			var a := Vector3(-3.3, stk_top(-3.3) - dy, (lerpf(1.62, 1.9, 3.3 / 21.5) + 0.2) * sd)
			var b := Vector3(-18.2, stk_top(-18.2) - dy, (lerpf(1.62, 1.9, 18.2 / 21.5) + 0.2) * sd)
			cuts.append(capsule3(a, b, 0.36, WOODS))
	var p: Part = await csg([body], cuts, "coronha")
	var tt := PackedVector2Array([Vector2(-5.0, stk_top(-5.0) - 0.2), Vector2(0.3, 0.75), Vector2(0.3, 1.07), Vector2(-4.7, stk_top(-4.7) + 0.12),
		Vector2(-5.0, stk_top(-5.0) + 0.02)])
	p.add(prism(tt, -0.66, 0.66, 0.06, BLUE, 1))
	p.add(screw(Vector3(-4.0, stk_top(-4.0) + 0.05, 0), Vector3(-4.0, stk_top(-4.0) + 0.22, 0), 0.26, STEEL, 6))
	var tb := PackedVector2Array([Vector2(-3.4, stk_bot(-3.4) + 0.25), Vector2(-3.05, stk_bot(-3.05) - 0.12), Vector2(0.5, -3.67), Vector2(0.5, -3.3)])
	p.add(prism(tb, -0.6, 0.6, 0.06, BLUE, 1))
	p.add(prism(off(stk_sec(1.9, stk_top(-21.5), stk_bot(-21.5), 0.92, 0.68), 0.03), -22.3, -21.45, 0.16, BLUE, 2, FRONT))
	return p

## seção do punho (x, s): frente mais estreita que as costas
static func gsec(xf: float, xb: float, b: float, n := 28) -> PackedVector2Array:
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

## valor em função de y (pontos (valor, y))
static func _wat(pts: Array, y: float) -> float:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if (y - a.y) * (y - b.y) <= 1e-6 and absf(b.y - a.y) > 1e-6:
			return lerpf(a.x, b.x, clampf((y - a.y) / (b.y - a.y), 0.0, 1.0))
	return (pts[-1] as Vector2).x

## punho: eixo inclinado (centro em x = 5 no alto), frente com apoio entre os dedos, barriga da palma atrás
const G_FO := [Vector2(0.0, -3.2), Vector2(-0.05, -4.2), Vector2(-0.2, -5.2), Vector2(-0.25, -6.4), Vector2(-0.05, -7.4), Vector2(0.18, -8.3),
	Vector2(-0.08, -9.2), Vector2(-0.2, -10.5), Vector2(-0.12, -11.8), Vector2(0.02, -12.7), Vector2(-0.05, -13.2)]
const G_BO := [Vector2(0.0, -3.2), Vector2(0.12, -4.5), Vector2(0.0, -6.0), Vector2(-0.25, -8.0), Vector2(-0.4, -10.0), Vector2(-0.28, -12.0),
	Vector2(-0.1, -13.2)]
const G_BW := [Vector2(1.36, -3.2), Vector2(1.42, -5.0), Vector2(1.56, -8.0), Vector2(1.6, -10.0), Vector2(1.52, -12.5), Vector2(1.45, -13.2)]

static func gcenter(y: float) -> float:
	return 5.0 + (y + 3.4) * 0.359

## punho de madeira inclinado com painéis quadriculados dos lados
func grip() -> Part:
	var ys := [-3.2, -3.6, -4.1, -4.6, -5.2, -5.8, -6.4, -7.0, -7.6, -8.0, -8.3, -8.6, -9.0, -9.6, -10.2, -10.8, -11.4, -12.0, -12.5, -12.9, -13.2]
	var secs := []
	for y in ys:
		var c := gcenter(y)
		secs.append(gsec(c + 2.0 + _wat(G_FO, y), c - 2.0 + _wat(G_BO, y), _wat(G_BW, y)))
	var yb := -13.2
	var c0 := gcenter(yb)
	var xf0 := c0 + 2.0 + _wat(G_FO, yb)
	var xb0 := c0 - 2.0 + _wat(G_BO, yb)
	var b0 := _wat(G_BW, yb)
	for st in [[0.16, -13.36], [0.45, -13.47]]:
		var d: float = st[0]
		secs.append(gsec(xf0 - d, xb0 + d, b0 - d * 1.1))
		ys.append(st[1])
	var gm := func(c: Vector3, nr: Vector3) -> int:
		var nn := nr.normalized()
		return CHECK if absf(nn.z) > 0.55 and c.y < -5.0 and c.y > -12.3 else WOODG
	return ring_loft(secs, ys, gm, WOODG)

const MC := Vector2(47.25, -3.6)

static func mag_pt(r: float, deg: float) -> Vector2:
	var a := deg_to_rad(deg)
	return MC + Vector2(-cos(a), -sin(a)) * r

## pente curvo de aço com três nervuras curvas de cada lado e a base mais larga
func mag() -> Part:
	var poly := PackedVector2Array([Vector2(23.25, -1.0)])
	for k in 17:
		poly.append(mag_pt(24.0, 40.0 * float(k) / 16.0))
	for k in range(16, -1, -1):
		poly.append(mag_pt(30.0, 40.0 * float(k) / 16.0))
	poly.append(Vector2(17.25, -1.0))
	var p := prism(poly, -1.38, 1.38, 0.14, MAGS, 2)
	var nb := Vector2(sin(deg_to_rad(40.0)), -cos(deg_to_rad(40.0)))
	var F := mag_pt(24.0, 40.0)
	var R := mag_pt(30.0, 40.0)
	var d := (R - F).normalized()
	p.add(prism(fillet(PackedVector2Array([F - d * 0.3 - nb * 0.35, R + d * 0.3 - nb * 0.35, R + d * 0.3 + nb * 0.38, F - d * 0.3 + nb * 0.38]), 0.2, 3),
		-1.52, 1.52, 0.12, MAGS, 2))
	for r in [25.5, 27.0, 28.5]:
		var rb := PackedVector2Array()
		for k in 13:
			rb.append(mag_pt(r + 0.17, lerpf(6.0, 36.0, float(k) / 12.0)))
		for k in 13:
			rb.append(mag_pt(r - 0.17, lerpf(36.0, 6.0, float(k) / 12.0)))
		p.add(prism(rb, 1.28, 1.48, 0.05, MAGS, 1))
		p.add(prism(rb, 1.28, 1.48, 0.05, MAGS, 1).xf(mirror_s()))
	return p

## guarda-mato, gatilho, retém do pente, seletor comprido (direita), manejo (direita), pinos e rebites
func controls() -> Part:
	var p := Part.new()
	p.add(prism(PackedVector2Array([Vector2(5.8, -5.15), Vector2(5.85, -5.85), Vector2(6.6, -6.2), Vector2(8.0, -6.3), Vector2(14.4, -6.3),
		Vector2(15.45, -6.05), Vector2(16.05, -5.35), Vector2(16.15, -3.4), Vector2(15.7, -3.4), Vector2(15.6, -5.05), Vector2(15.25, -5.6),
		Vector2(14.4, -5.85), Vector2(8.1, -5.85), Vector2(6.9, -5.75), Vector2(6.15, -5.4)]), -0.55, 0.55, 0.12, BLUE, 2))
	p.add(prism(PackedVector2Array([Vector2(9.2, -3.45), Vector2(9.9, -3.45), Vector2(9.82, -4.0), Vector2(9.98, -4.6), Vector2(9.9, -5.1),
		Vector2(9.65, -5.45), Vector2(9.44, -5.4), Vector2(9.56, -5.0), Vector2(9.56, -4.6), Vector2(9.3, -4.0)]), -0.28, 0.28, 0.05, STEEL, 1))
	p.add(prism(PackedVector2Array([Vector2(16.4, -3.45), Vector2(17.15, -3.45), Vector2(17.15, -4.35), Vector2(17.0, -5.0), Vector2(16.55, -5.2),
		Vector2(16.3, -5.0), Vector2(16.45, -4.35)]), -0.85, 0.85, 0.08, BLUE, 1))
	# seletor: disco com parafuso e a alavanca comprida com a aba do dedo na frente
	p.add(pin(2.1, -1.3, 0.62, 1.58, 1.84, BLUE, 22))
	p.add(pin(2.1, -1.3, 0.24, 1.8, 1.92, STEEL, 6))
	p.add(prism(PackedVector2Array([Vector2(2.1, -0.92), Vector2(13.9, -2.16), Vector2(14.4, -2.2), Vector2(14.8, -2.5), Vector2(14.72, -3.32),
		Vector2(14.25, -3.42), Vector2(13.8, -3.02), Vector2(13.6, -2.86), Vector2(2.1, -1.68)]), 1.62, 1.8, 0.05, BLUE, 1))
	# manejo: haste presa no ferrolho e o botão com anéis
	p.add(prism(rrect(18.9, -0.45, 20.2, 0.3, 0.15), 1.0, 2.7, 0.05, BRIGHT, 1))
	p.add(slathe(PackedVector2Array([Vector2(2.55, 0), Vector2(2.55, 0.34), Vector2(2.7, 0.34), Vector2(2.85, 0.44), Vector2(3.0, 0.44),
		Vector2(3.05, 0.4), Vector2(3.1, 0.44), Vector2(3.22, 0.47), Vector2(3.4, 0.42), Vector2(3.45, 0.3), Vector2(3.45, 0)]), 18, BRIGHT, 19.55, -0.08))
	# pinos do mecanismo e rebites sextavados
	for xx in [6.6, 9.3, 12.7]:
		p.add(pin(xx, -2.55, 0.2, -1.66, 1.66, STEEL, 12))
	for pp in [[23.95, -2.75], [23.95, -0.35], [1.0, -2.6], [1.0, -0.25]]:
		p.add(pin(float(pp[0]), float(pp[1]), 0.22, -1.7, 1.7, STEEL, 6))
	return p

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
	sm.set_shader_parameter("tex_w", load(TEX_W))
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
	common.add(dust_cover())
	common.add(barrel())
	common.add(gas_tube())
	common.add(await gas_block())
	common.add(await lower_hg())
	common.add(band())
	common.add(await upper_hg())
	common.add(await brake())
	common.add(await stock())
	common.add(grip())
	common.add(mag())
	common.add(controls())
	print("peças prontas em ", Time.get_ticks_msec() - t0, " ms")
	var up := Part.new()
	up.add(common)
	up.add(rear_sight(false))
	up.add(front_sight())
	# com luneta/holográfica: a alça deita e o trilho aparece na tampa (sem ele a mira de ferro fica limpa)
	var fo := Part.new()
	fo.add(common)
	fo.add(rear_sight(true))
	fo.add(front_sight())
	fo.add(rail(1.8, 10.8))
	var mat := material()
	if OS.get_cmdline_user_args().has("--sem-miras"):
		# lendária com mira especial (scripts/gun_skin.gd): a mesma arma sem a alça e a massa, em <OUT>_s.res;
		# antes confere se o gerador ainda faz o mesmo modelo que está salvo
		var ref_sm: ArrayMesh = load(OUT)
		var up_sm: ArrayMesh = await finish(up, mat)
		var sm_p := Part.new()
		sm_p.add(common)
		sm_p.add(emenda())
		var sm_sm: ArrayMesh = await finish(sm_p, mat)
		print("SEM MIRAS ", OUT, " vértices ", up_sm.surface_get_array_len(0), " / salvo ", ref_sm.surface_get_array_len(0),
			" aabb igual ", up_sm.get_aabb().is_equal_approx(ref_sm.get_aabb()), " -> sem miras ", sm_sm.surface_get_array_len(0))
		ResourceSaver.save(sm_sm, OUT.replace(".res", "_s.res"), ResourceSaver.FLAG_COMPRESS)
		# com luneta/holográfica: o trilho na tampa, ainda sem miras
		var sf_sm := Part.new()
		sf_sm.add(common)
		sf_sm.add(emenda())
		sf_sm.add(rail(1.8, 10.8))
		ResourceSaver.save(await finish(sf_sm, mat), OUT.replace(".res", "_sf.res"), ResourceSaver.FLAG_COMPRESS)
		quit()
		return
	var m1: ArrayMesh = await finish(up, mat)
	var m2: ArrayMesh = await finish(fo, mat)
	ResourceSaver.save(m1, OUT, ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(m2, OUT_F, ResourceSaver.FLAG_COMPRESS)
	print("AK pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	quit()
