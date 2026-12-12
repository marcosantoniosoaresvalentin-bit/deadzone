## Monta a M4 do Deadzone: modelo fictício (desenho próprio, não copia arma real nem de jogo), feito só com código,
## peça por peça: receptores, guarda-mão vazado, cano, compensador, coronha, punho, pente e miras de ferro.
##   godot --headless --path . -s res://tools/build_m4.gd
## Saída: assets/weapons/m4dz.res (miras de ferro em pé) e m4dz_f.res (miras rebatidas, com luneta/holográfica).
## Com --skin=labareda: a M4 LABAREDA (skin de fogo) em m4lab.res (só o braseiro da mira especial no
## trilho, sem as miras de ferro) e m4lab_f.res (sem o braseiro nem as miras, para a luneta), com a coroa de chamas no lugar do compensador.
## Desenho em cm: x para a frente (0 = traseira do receptor de cima), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem no eixo do cano em x = X0.
## Cada vértice leva: COLOR.r = material, COLOR.g = quina (desgaste), COLOR.b = oclusão dos cantos.
extends SceneTree

const X0 := 14.0
const SIGHT_Y := 6.6                # linha de mira (centro da alça e ponta da massa) acima do eixo do cano
const OUT := "res://assets/weapons/m4dz.res"
const OUT_F := "res://assets/weapons/m4dz_f.res"
const SHADER := "res://assets/weapons/m4dz.gdshader"
const TEX_N := "res://assets/weapons/m4dz_n.png"
const TEX_V := "res://assets/weapons/m4dz_v.png"

const ALU := 0
const POLY := 1
const STIP := 2
const STEEL := 3
const BRIGHT := 4
const RUBBER := 5
const GLOW := 6
const DARK := 7
const MAGP := 8
const GOLD := 9
const LAVA := 10
const LENS := 11
const E := 16

enum {SIDE, TOP, FRONT, LOCAL}

var no_ao := false
var skin := ""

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
		var code := int(String(mt.resource_name)) if mt else ALU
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
func upper() -> Part:
	var sec := PackedVector2Array([Vector2(-1.45, -1.5), Vector2(1.45, -1.5), Vector2(1.55, -1.4), Vector2(1.55, 1.05),
		Vector2(1.42, 1.62), Vector2(1.05, 2.08), Vector2(-1.05, 2.08), Vector2(-1.42, 1.62), Vector2(-1.55, 1.05), Vector2(-1.55, -1.4)])
	var body := loft([off(sec, -0.12), sec, sec, off(sec, -0.12)], [0.0, 0.12, 17.68, 17.8], ALU, [true, false, true])
	# caixa do retém do ferrolho (lado direito, atrás) e o defletor de cápsulas
	var fa := prism(PackedVector2Array([Vector2(5.6, -0.3), Vector2(5.6, 0.8), Vector2(4.9, 1.25), Vector2(2.4, 1.25), Vector2(1.5, 0.85),
		Vector2(1.35, 0.25), Vector2(1.65, -0.4), Vector2(2.4, -0.65), Vector2(4.9, -0.65)]), 1.0, 2.05, 0.16, ALU, 2)
	var defl := prism(PackedVector2Array([Vector2(6.1, -0.2), Vector2(7.35, -0.2), Vector2(7.35, 1.5), Vector2(6.75, 1.5), Vector2(6.1, 0.6)]), 1.0, 2.35, 0.1, ALU, 1)
	# janela de ejeção: rebaixo com o ferrolho polido no fundo e a borda chanfrada
	var port := stack(rrect(7.4, -0.7, 13.4, 1.0, 0.22), [[0.12, 2.6, false], [0.12, 1.55, false], [0.0, 1.43, true], [0.0, 1.12, false]], ALU, SIDE, -2, STEEL)
	var u: Part = await csg([body, fa, defl], [port], "superior")
	# êmbolo do retém, tampa da janela aberta (pendurada) e a haste da dobradiça
	u.add(lathe(PackedVector2Array([Vector2(0, 0), Vector2(0, 0.42), Vector2(1.05, 0.42), Vector2(1.25, 0.32), Vector2(1.25, 0)]), 16, STEEL, [false, false, true, false])
		.xf(Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(1.55, 0.3, 1.6))))
	u.add(prism(rrect(7.5, -2.55, 13.3, -1.0, 0.12), 1.62, 1.76, 0.03, ALU, 1))
	u.add(prism(rrect(12.0, -2.45, 12.9, -1.2, 0.1), 1.7, 1.86, 0.03, ALU, 1))
	u.add(lathe(PackedVector2Array([Vector2(7.1, 0), Vector2(7.1, 0.11), Vector2(13.7, 0.11), Vector2(13.7, 0)]), 8, STEEL).xf(Transform3D(Basis(), Vector3(0, -0.95, 1.62))))
	u.add(lathe(PackedVector2Array([Vector2(7.6, 0), Vector2(7.6, 0.78), Vector2(13.2, 0.78), Vector2(13.2, 0)]), 24, STEEL).xf(Transform3D(Basis(), Vector3(0, 0.15, 0.45))))
	return u

static func parallelogram(l: float, h: float, sl: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-l * 0.5 - sl * 0.5, -h * 0.5), Vector2(l * 0.5 - sl * 0.5, -h * 0.5), Vector2(l * 0.5 + sl * 0.5, h * 0.5), Vector2(-l * 0.5 + sl * 0.5, h * 0.5)])

## corte vazado numa face do octógono (ang = direção da face no plano s, y)
func slot(xc: float, ang_deg: float, a: float, cy: float, poly: PackedVector2Array) -> Part:
	var ch := 0.07
	var p := stack(poly, [[ch, a + 0.5, false], [ch, a, false], [0.0, a - ch, true], [0.0, a - 0.75, false]], ALU, LOCAL)
	var ang := deg_to_rad(ang_deg)
	var n := Vector2(cos(ang), sin(ang))
	var t := Vector2(-sin(ang), cos(ang))
	return p.xf(Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, t.y, t.x), Vector3(0, n.y, n.x)), Vector3(xc, cy, 0)))

func handguard() -> Part:
	var cy := -0.1
	var o := octa(2.1, 0.12, cy)
	var i := octa(1.83, 0.1, cy)
	var hg := tube([off(o, -0.12), o, o, off(o, -0.15)], [i, i, i, i], [17.85, 17.97, 47.55, 47.75], ALU, [true, false, true])
	var cuts := []
	for side in [0.0, 180.0]:
		for k in 7:
			cuts.append(slot(21.4 + float(k) * 3.6, side, 2.1, cy, parallelogram(2.3, 0.6, 0.3 if side == 0.0 else -0.3)))
	for side in [225.0, 315.0]:
		for k in 6:
			cuts.append(slot(23.2 + float(k) * 3.6, side, 2.1, cy, rrect(-0.6, -0.22, 0.6, 0.22, 0.18)))
	for side in [45.0, 135.0]:
		for k in 13:
			cuts.append(slot(20.2 + float(k) * 1.95, side, 2.1, cy, circle(0.2, 10)))
	for k in 6:
		cuts.append(slot(21.4 + float(k) * 3.6, 270.0, 2.1, cy, rrect(-1.15, -0.3, 1.15, 0.3, 0.26)))
	# batente da mão na frente, embaixo (desenho próprio, em cunha)
	var stop := prism(PackedVector2Array([Vector2(43.6, -2.05), Vector2(46.9, -2.05), Vector2(47.4, -2.85), Vector2(47.1, -3.35), Vector2(46.3, -3.35), Vector2(44.6, -2.6)]), -0.75, 0.75, 0.15, ALU, 2)
	return await csg([hg, stop], cuts, "guarda-mão")

func barrel() -> Part:
	var p := lathe(PackedVector2Array([Vector2(16.0, 0), Vector2(16.0, 0.98), Vector2(46.8, 0.98), Vector2(47.3, 0.86), Vector2(52.2, 0.86), Vector2(52.2, 0)]), 20, STEEL)
	p.add(lathe(PackedVector2Array([Vector2(17.6, 0), Vector2(17.6, 1.72), Vector2(17.75, 1.82), Vector2(19.3, 1.82), Vector2(19.45, 1.72), Vector2(19.45, 0)]), 20, STEEL, [false, true, false, true]))
	p.add(prism(rrect(37.2, -1.05, 39.6, 1.45, 0.15), -1.05, 1.05, 0.08, STEEL, 1))
	p.add(lathe(PackedVector2Array([Vector2(17.5, 0), Vector2(17.5, 0.24), Vector2(37.4, 0.24), Vector2(37.4, 0)]), 8, STEEL).xf(Transform3D(Basis(), Vector3(0, 1.3, 0))))
	return p

func muzzle() -> Part:
	var body := lathe(PackedVector2Array([Vector2(52.0, 0.42), Vector2(52.0, 0.95), Vector2(52.2, 1.12), Vector2(56.25, 1.12), Vector2(56.55, 0.98), Vector2(56.55, 0.42)]),
		24, STEEL, [false, true, false, true, false, false], true, [STEEL, STEEL, STEEL, STEEL, STEEL, DARK])
	var cuts := []
	for xc in [53.7, 54.5, 55.3]:
		cuts.append(prism(rrect(xc - 0.17, 0.3, xc + 0.17, 1.6, 0.08), -0.4, 0.4, 0.0, STEEL))
	for xc in [53.6, 55.0]:
		cuts.append(prism(PackedVector2Array([Vector2(xc - 0.22, -0.34), Vector2(xc + 0.22, -0.34), Vector2(xc + 0.42, 0.34), Vector2(xc - 0.02, 0.34)]), -2.0, 2.0, 0.0, STEEL))
	for k in 4:
		cuts.append(prism(rrect(56.2, 0.75, 57.0, 1.6, 0.05), -0.2, 0.2, 0.0, STEEL).xf(Transform3D(Basis(Vector3(1, 0, 0), PI * 0.25 + float(k) * PI * 0.5), Vector3.ZERO)))
	for sd in [-1.0, 1.0]:
		cuts.append(prism(PackedVector2Array([Vector2(52.25, -1.5), Vector2(53.0, -1.5), Vector2(53.0, 1.5), Vector2(52.25, 1.5)]), 0.92 * sd, 1.6 * sd, 0.0, STEEL))
	return await csg([body], cuts, "compensador")

## M4 LABAREDA: compensador em coroa de chamas (corpo de ouro com respiros de brasa e seis pontas de obsidiana)
func crown() -> Part:
	var body := lathe(PackedVector2Array([Vector2(52.0, 0.42), Vector2(52.0, 0.98), Vector2(52.15, 1.13), Vector2(55.15, 1.13), Vector2(55.35, 0.98), Vector2(55.35, 0.42)]),
		24, GOLD, [false, true, false, true, false, false], true, [GOLD, GOLD, GOLD, GOLD, LAVA, DARK])
	var cuts := []
	for xc in [53.0, 53.75, 54.5]:
		cuts.append(prism(rrect(xc - 0.16, 0.3, xc + 0.16, 1.6, 0.08), -0.38, 0.38, 0.0, LAVA))
	for sd in [-1.0, 1.0]:
		for x0 in [52.7, 53.9]:
			cuts.append(prism(PackedVector2Array([Vector2(x0, -0.3), Vector2(x0 + 0.6, -0.3), Vector2(x0 + 0.85, 0.3), Vector2(x0 + 0.25, 0.3)]), 0.6 * sd, 1.6 * sd, 0.0, LAVA))
	var c: Part = await csg([body], cuts, "coroa")
	for k in 6:
		var tip := 58.55 if k % 2 == 0 else 57.8
		var f := (tip - 55.0) / 3.55
		var pr := PackedVector2Array([Vector2(55.0, 0.6), Vector2(55.0, 1.08), Vector2(55.0 + 1.1 * f, 1.23), Vector2(55.0 + 1.55 * f, 1.33),
			Vector2(55.0 + 1.72 * f, 1.21), Vector2(55.0 + 2.35 * f, 1.14), Vector2(55.0 + 3.0 * f, 0.98), Vector2(tip, 0.8),
			Vector2(55.0 + 2.75 * f, 0.66), Vector2(55.0 + 1.8 * f, 0.63), Vector2(55.0 + 0.9 * f, 0.6)])
		var p := prism(pr, -0.17, 0.17, 0.05, ALU, 1)
		c.add(p.xf(Transform3D(Basis(Vector3(1, 0, 0), PI / 6.0 + float(k) * PI / 3.0), Vector3.ZERO)))
	return c

## M4 LABAREDA: braseiro da mira especial no trilho, atrás da massa (a holografia da mira aparece em cima dele)
func brazier() -> Part:
	var p := prism(rrect(40.3, 2.98, 44.1, 3.62, 0.14), -1.12, 1.12, 0.1, ALU, 1)
	for sd in [-1.0, 1.0]:
		p.add(prism(PackedVector2Array([Vector2(40.6, 2.5), Vector2(43.8, 2.5), Vector2(43.8, 3.3), Vector2(40.6, 3.3)]), 1.0 * sd, 1.3 * sd, 0.05, ALU, 1))
	# taça (perfil altura, raio girado em volta de um eixo de pé) com as brasas por dentro
	var bowl := lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.55), Vector2(0.25, 0.7), Vector2(0.75, 0.98), Vector2(1.0, 1.06),
		Vector2(1.08, 1.0), Vector2(0.9, 0.84), Vector2(0.78, 0.0)]), 24, ALU, [false, false, false, true, true, false, false], false,
		[ALU, ALU, ALU, GOLD, GOLD, LAVA, LAVA])
	p.add(bowl.xf(Transform3D(Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), Vector3(42.2, 3.55, 0.0))))
	# quatro pétalas de fogo em volta das brasas, abrindo para fora
	var pet := PackedVector2Array([Vector2(-0.2, 0.0), Vector2(0.2, 0.0), Vector2(0.26, 0.42), Vector2(0.15, 0.82), Vector2(-0.06, 1.2),
		Vector2(0.0, 0.74), Vector2(-0.17, 0.5)])
	for k in 4:
		var a := PI * 0.25 + float(k) * PI * 0.5
		var pp := prism(pet, -0.055, 0.055, 0.02, GOLD, 1)
		var b := Basis(Vector3(0, 1, 0), PI * 0.5 - a) * Basis(Vector3(1, 0, 0), -0.38)
		p.add(pp.xf(Transform3D(b, Vector3(42.2 + cos(a) * 0.92, 4.35, sin(a) * 0.92))))
	return p

func lower() -> Part:
	var body := prism(PackedVector2Array([Vector2(-0.5, -4.3), Vector2(16.9, -4.3), Vector2(16.9, -2.9), Vector2(17.25, -2.55), Vector2(17.25, -1.5), Vector2(0.3, -1.5), Vector2(-0.5, -2.1)]), -1.2, 1.2, 0.12, ALU, 1)
	var well := prism(PackedVector2Array([Vector2(9.05, -6.3), Vector2(9.65, -6.6), Vector2(17.15, -7.1), Vector2(17.5, -6.6), Vector2(17.3, -3.0), Vector2(16.95, -2.45), Vector2(9.05, -2.45)]), -1.68, 1.68, 0.2, ALU, 2)
	var lip := prism(PackedVector2Array([Vector2(8.95, -6.3), Vector2(9.6, -6.68), Vector2(17.2, -7.2), Vector2(17.62, -6.62), Vector2(17.55, -5.45), Vector2(8.95, -5.3)]), -1.86, 1.86, 0.24, ALU, 3)
	var guard := prism(PackedVector2Array([Vector2(2.75, -6.45), Vector2(4.6, -6.6), Vector2(8.5, -6.7), Vector2(9.35, -6.3), Vector2(9.45, -5.0), Vector2(8.9, -5.5), Vector2(8.3, -5.9), Vector2(5.0, -5.9), Vector2(4.0, -5.75), Vector2(3.0, -5.3)]), -0.7, 0.7, 0.15, ALU, 2)
	var tower := lathe(PackedVector2Array([Vector2(-1.45, 0), Vector2(-1.45, 1.5), Vector2(-1.3, 1.62), Vector2(0.2, 1.62), Vector2(0.2, 0)]), 20, ALU, [false, true, false, false])
	var cuts := [prism(rrect(9.6, -8.5, 16.75, -2.7, 0.3), -1.33, 1.33, 0.0, ALU)]
	# rebaixos nas laterais do alojamento do pente (desenho próprio)
	for sd in [-1.0, 1.0]:
		var vp := fillet(PackedVector2Array([Vector2(10.9, -3.3), Vector2(16.0, -3.3), Vector2(16.0, -4.05), Vector2(15.1, -4.95), Vector2(10.9, -4.95)]), 0.3)
		var c := stack(vp, [[0.06, 2.4, false], [0.06, 1.68, false], [0.0, 1.58, true], [0.0, 1.44, false]], ALU, SIDE)
		cuts.append(c.xf(mirror_s()) if sd < 0.0 else c)
	return await csg([body, well, lip, guard, tower], cuts, "inferior")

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

func grip() -> Part:
	var fr := [Vector2(3.75, -3.45), Vector2(3.6, -3.8), Vector2(3.35, -4.6), Vector2(2.85, -5.9), Vector2(2.3, -7.2), Vector2(1.98, -8.15),
		Vector2(1.93, -8.75), Vector2(1.72, -9.45), Vector2(1.2, -10.6), Vector2(0.7, -12.0), Vector2(0.32, -13.2), Vector2(0.05, -13.8), Vector2(-0.3, -14.15)]
	var bk := [Vector2(-1.5, -3.45), Vector2(-1.55, -3.7), Vector2(-1.7, -4.12), Vector2(-1.3, -4.4), Vector2(-0.98, -4.75), Vector2(-1.1, -5.4),
		Vector2(-1.4, -6.3), Vector2(-2.05, -8.3), Vector2(-2.75, -10.8), Vector2(-3.08, -12.6), Vector2(-3.1, -13.45), Vector2(-2.88, -13.95), Vector2(-2.55, -14.15)]
	var bw := [Vector2(1.3, -3.45), Vector2(1.42, -4.4), Vector2(1.52, -5.6), Vector2(1.58, -8.0), Vector2(1.64, -10.2), Vector2(1.58, -12.6), Vector2(1.5, -14.15)]
	var ys := [-3.45, -3.7, -3.95, -4.12, -4.28, -4.45, -4.75, -5.1, -5.6, -6.2, -6.9, -7.6, -8.2, -8.75, -9.4, -10.0, -10.7, -11.4, -12.1, -12.7, -13.2, -13.6, -13.9, -14.15]
	var secs := []
	for y in ys:
		secs.append(gsec(xat(fr, y), xat(bk, y), _wat(bw, y)))
	# fundo arredondado: dois anéis recolhidos e a tampa
	var yb := -14.15
	var xf0 := xat(fr, yb)
	var xb0 := xat(bk, yb)
	var b0 := _wat(bw, yb)
	for st in [[0.16, -14.3], [0.42, -14.4]]:
		var d: float = st[0]
		secs.append(gsec(xf0 - d, xb0 + d, b0 - d * 1.1))
		ys.append(st[1])
	var gm := func(c: Vector3, nr: Vector3) -> int:
		var nn := nr.normalized()
		return STIP if absf(nn.z) > 0.55 and c.y < -5.3 and c.y > -13.2 else POLY
	return ring_loft(secs, ys, gm, POLY)

## largura em função de y (pontos (largura, y))
static func _wat(pts: Array, y: float) -> float:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if (y - a.y) * (y - b.y) <= 1e-6 and absf(b.y - a.y) > 1e-6:
			return lerpf(a.x, b.x, clampf((y - a.y) / (b.y - a.y), 0.0, 1.0))
	return (pts[-1] as Vector2).x

func mag() -> Part:
	var fr := [Vector2(16.65, -1.7), Vector2(16.7, -7.0), Vector2(16.95, -10.0), Vector2(17.45, -13.0), Vector2(18.25, -16.0), Vector2(19.25, -19.0), Vector2(19.95, -21.1)]
	var F: Vector2 = fr[-1]
	var d: Vector2 = (F - (fr[-2] as Vector2)).normalized()
	var back := Vector2(d.y, -d.x)
	var R := F + back * 6.45
	var rear := [R, Vector2(12.85, -20.0), Vector2(11.75, -17.0), Vector2(10.9, -14.0), Vector2(10.4, -11.0), Vector2(10.22, -8.0), Vector2(10.2, -1.7)]
	var poly := PackedVector2Array(fr + rear)
	var p := prism(poly, -1.25, 1.25, 0.14, MAGP, 2)
	var fp := PackedVector2Array([F - back * 0.3 - d * 0.5, F - back * 0.32 + d * 0.2, F - back * 0.1 + d * 0.62, R + back * 0.1 + d * 0.62, R + back * 0.32 + d * 0.2, R + back * 0.3 - d * 0.5])
	p.add(prism(fp, -1.42, 1.42, 0.12, MAGP, 2))
	var rr := rear.duplicate()
	rr.reverse()
	for yk in [-12.4, -13.8, -15.2]:
		var xf_ := xat(fr, yk)
		var xr_ := xat(rr, yk)
		var rib := prism(rrect(xr_ + 0.75, yk - 0.16, xf_ - 0.75, yk + 0.16, 0.1), 1.15, 1.33, 0.04, MAGP, 1)
		p.add(rib)
		var rib2 := prism(rrect(xr_ + 0.75, yk - 0.16, xf_ - 0.75, yk + 0.16, 0.1), -1.33, -1.15, 0.04, MAGP, 1)
		p.add(rib2)
	return p

func buffer() -> Part:
	var p := lathe(PackedVector2Array([Vector2(-19.9, 0), Vector2(-19.9, 1.3), Vector2(-19.75, 1.47), Vector2(-1.45, 1.47), Vector2(-1.45, 0)]), 24, ALU, [false, true, false, false])
	p.add(lathe(PackedVector2Array([Vector2(-2.55, 0), Vector2(-2.55, 1.68), Vector2(-2.45, 1.78), Vector2(-1.65, 1.78), Vector2(-1.55, 1.68), Vector2(-1.55, 0)]), 24, STEEL, [false, true, false, true, false]))
	p.add(lathe(PackedVector2Array([Vector2(-1.55, 0), Vector2(-1.55, 1.95), Vector2(-1.45, 1.95), Vector2(-1.45, 0)]), 24, ALU, [false, true, false]))
	return p

func stock() -> Part:
	var sleeve := prism(PackedVector2Array([Vector2(-17.5, -2.15), Vector2(-11.2, -2.15), Vector2(-10.5, -1.6), Vector2(-10.5, 1.55), Vector2(-11.1, 2.05), Vector2(-17.5, 2.45)]), -1.75, 1.75, 0.45, POLY, 3)
	var butt := prism(PackedVector2Array([Vector2(-25.1, -9.6), Vector2(-24.4, -10.25), Vector2(-22.6, -9.4), Vector2(-19.2, -5.4), Vector2(-16.9, -3.2), Vector2(-15.4, -2.3),
		Vector2(-15.4, 2.35), Vector2(-18.0, 2.6), Vector2(-23.9, 3.2), Vector2(-24.75, 2.95), Vector2(-25.0, 2.2)]), -2.05, 2.05, 0.5, POLY, 3)
	var win := fillet(PackedVector2Array([Vector2(-23.7, -1.4), Vector2(-23.7, -8.0), Vector2(-19.6, -4.4)]), 0.6, 4)
	var cut := stack(win, [[0.14, 3.0, false], [0.14, 2.05, false], [0.0, 1.91, true], [0.0, -1.91, false], [0.14, -2.05, true], [0.14, -3.0, false]], POLY, SIDE)
	var s: Part = await csg([sleeve, butt], [cut], "coronha")
	# soleira de borracha, alavanca de ajuste e painéis pontilhados dos lados
	s.add(prism(PackedVector2Array([Vector2(-26.1, 2.65), Vector2(-25.4, 3.05), Vector2(-24.9, 2.6), Vector2(-25.2, -9.4), Vector2(-24.7, -10.1), Vector2(-25.5, -10.5), Vector2(-26.4, -9.8)]), -2.15, 2.15, 0.3, RUBBER, 2))
	s.add(prism(PackedVector2Array([Vector2(-15.8, -2.0), Vector2(-12.2, -2.0), Vector2(-12.0, -2.45), Vector2(-15.0, -2.75), Vector2(-15.8, -2.5)]), -0.55, 0.55, 0.08, POLY, 1))
	var pan := prism(rrect(-23.2, 0.2, -18.9, 1.95, 0.35), 1.88, 2.12, 0.06, POLY, 1, SIDE, STIP)
	s.add(pan)
	s.add(prism(rrect(-23.2, 0.2, -18.9, 1.95, 0.35), 1.88, 2.12, 0.06, POLY, 1, SIDE, STIP).xf(mirror_s()))
	return s

func charging() -> Part:
	var poly := PackedVector2Array([Vector2(-0.1, -0.45), Vector2(-0.1, 0.45), Vector2(-0.9, 0.45), Vector2(-1.05, 2.3), Vector2(-1.4, 2.65), Vector2(-1.85, 2.5),
		Vector2(-1.95, 1.2), Vector2(-1.95, -1.2), Vector2(-1.85, -2.5), Vector2(-1.4, -2.65), Vector2(-1.05, -2.3), Vector2(-0.9, -0.45)])
	return prism(poly, 1.62, 2.12, 0.08, ALU, 1, TOP)

func rail(x0: float, x1: float) -> Part:
	var base := PackedVector2Array([Vector2(-0.78, 2.0), Vector2(0.78, 2.0), Vector2(0.78, 2.52), Vector2(1.04, 2.78), Vector2(-1.04, 2.78), Vector2(-0.78, 2.52)])
	var p := prism(base, x0, x1, 0.04, ALU, 1, FRONT)
	var tooth := PackedVector2Array([Vector2(-1.04, 2.7), Vector2(1.04, 2.7), Vector2(1.06, 2.8), Vector2(1.06, 2.97), Vector2(0.98, 3.05), Vector2(-0.98, 3.05), Vector2(-1.06, 2.97), Vector2(-1.06, 2.8)])
	var x := x0 + 0.26
	while x + 0.477 <= x1 - 0.1:
		p.add(stack(tooth, [[0.0, x + 0.477, false], [0.0, x, false]], ALU, FRONT, -2, -2, [false, false, false, true, false, true, false, false]))
		x += 1.0
	return p

func rear_sight(folded: bool) -> Part:
	var p := prism(PackedVector2Array([Vector2(0.6, 2.25), Vector2(3.95, 2.25), Vector2(3.95, 3.3), Vector2(3.55, 3.7), Vector2(1.0, 3.7), Vector2(0.6, 3.3)]), -1.25, 1.25, 0.08, ALU, 1)
	p.add(pin(2.3, 2.62, 0.48, -1.72, -1.2, STEEL))
	var tw := Part.new()
	tw.add(prism(PackedVector2Array([Vector2(-0.3, 3.55), Vector2(0.3, 3.55), Vector2(0.21, 6.1), Vector2(-0.21, 6.1)]), 1.95, 2.3, 0.04, ALU, 1, FRONT))
	tw.add(lathe(PackedVector2Array([Vector2(1.95, 0.47), Vector2(2.03, 0.40), Vector2(2.3, 0.40), Vector2(2.3, 0.60), Vector2(2.27, 0.63), Vector2(1.98, 0.63), Vector2(1.95, 0.60)]),
		40, ALU, [true, false, false, true, false, true, false], true).xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	var wpoly := PackedVector2Array([Vector2(0.84, 3.55), Vector2(1.06, 3.55), Vector2(1.06, 5.72), Vector2(0.97, 5.92), Vector2(0.84, 5.8)])
	tw.add(prism(wpoly, 1.85, 2.4, 0.03, ALU, 1, FRONT))
	tw.add(prism(wpoly, 1.85, 2.4, 0.03, ALU, 1, FRONT).xf(mirror_s()))
	tw.add(pin(2.12, 4.3, 0.3, 1.08, 1.42, STEEL))
	if folded:
		tw.xf(about_s(Vector2(2.12, 3.7), -PI * 0.5))
	p.add(tw)
	return p

func front_sight(folded: bool) -> Part:
	var p := prism(PackedVector2Array([Vector2(44.4, 2.25), Vector2(47.75, 2.25), Vector2(47.75, 3.3), Vector2(47.35, 3.7), Vector2(44.8, 3.7), Vector2(44.4, 3.3)]), -1.25, 1.25, 0.08, ALU, 1)
	p.add(pin(46.6, 2.62, 0.48, -1.72, -1.2, STEEL))
	var tw := Part.new()
	tw.add(prism(PackedVector2Array([Vector2(-0.55, 3.55), Vector2(0.55, 3.55), Vector2(0.36, 5.4), Vector2(-0.36, 5.4)]), 45.85, 46.75, 0.05, ALU, 1, FRONT))
	tw.add(lathe(PackedVector2Array([Vector2(45.7, 1.23), Vector2(45.8, 1.15), Vector2(46.8, 1.15), Vector2(46.9, 1.23), Vector2(46.9, 1.33), Vector2(46.8, 1.41), Vector2(45.8, 1.41), Vector2(45.7, 1.33)]),
		36, ALU, [true, false, true, false, true, false, true, false], true).xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	tw.add(prism(PackedVector2Array([Vector2(-0.16, 5.3), Vector2(0.16, 5.3), Vector2(0.13, 6.62), Vector2(0.09, 6.73), Vector2(-0.09, 6.73), Vector2(-0.13, 6.62)]), 46.2, 46.44, 0.0, ALU, 1, FRONT))
	tw.add(lathe(PackedVector2Array([Vector2(46.15, 0), Vector2(46.15, 0.15), Vector2(46.22, 0.15), Vector2(46.22, 0)]), 14, GLOW).xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	if folded:
		tw.xf(about_s(Vector2(46.3, 3.7), PI * 0.5))
	p.add(tw)
	return p

func controls() -> Part:
	var p := Part.new()
	# seletor (esquerda), botão do pente com proteção (direita), retém do ferrolho (esquerda), pinos e gatilho
	p.add(prism(PackedVector2Array([Vector2(1.5, -3.2), Vector2(3.9, -3.05), Vector2(4.1, -2.85), Vector2(3.9, -2.65), Vector2(1.5, -2.55)]), -1.5, -1.3, 0.04, ALU, 1))
	p.add(pin(2.0, -2.88, 0.45, -1.38, -1.18, ALU))
	p.add(pin(8.2, -3.3, 0.4, 1.12, 1.48, STEEL))
	p.add(prism(PackedVector2Array([Vector2(7.4, -4.15), Vector2(9.0, -4.15), Vector2(9.1, -3.9), Vector2(7.3, -3.9)]), 1.12, 1.42, 0.05, ALU, 1))
	p.add(prism(PackedVector2Array([Vector2(9.3, -2.45), Vector2(10.6, -2.3), Vector2(10.7, -1.7), Vector2(9.6, -1.55), Vector2(9.25, -1.9)]), -1.45, -1.18, 0.04, ALU, 1))
	for pp in [[0.9, -2.25, 0.3], [16.45, -2.1, 0.3], [5.9, -3.75, 0.18], [4.2, -3.35, 0.18]]:
		p.add(pin(float(pp[0]), float(pp[1]), float(pp[2]), -1.27, 1.27, STEEL))
	p.add(prism(PackedVector2Array([Vector2(6.35, -4.25), Vector2(6.75, -4.25), Vector2(6.6, -4.9), Vector2(6.35, -5.45), Vector2(6.0, -5.75), Vector2(5.85, -5.6), Vector2(6.12, -5.15), Vector2(6.3, -4.65)]), -0.2, 0.2, 0.04, STEEL, 1))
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
	sm.shader = load(SHADER if skin == "" else "res://assets/weapons/m4lab.gdshader")
	if ResourceLoader.exists(TEX_N):
		sm.set_shader_parameter("tex_n", load(TEX_N))
	if ResourceLoader.exists(TEX_V):
		sm.set_shader_parameter("tex_v", load(TEX_V))
	if skin != "":
		sm.set_shader_parameter("tex_d", load("res://assets/weapons/m4lab_d.png"))
		sm.set_shader_parameter("tex_t", load("res://assets/weapons/m4lab_t.png"))
	return sm

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--no-ao":
			no_ao = true
		if a.begins_with("--skin="):
			skin = a.substr(7)
	_run()

func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var common := Part.new()
	common.add(await upper())
	common.add(await handguard())
	common.add(barrel())
	if skin == "labareda":
		common.add(await crown())
	else:
		common.add(await muzzle())
	common.add(await lower())
	common.add(grip())
	common.add(mag())
	common.add(buffer())
	common.add(await stock())
	common.add(charging())
	common.add(rail(0.6, 17.75))
	common.add(rail(17.95, 47.65))
	common.add(controls())
	print("peças prontas em ", Time.get_ticks_msec() - t0, " ms")
	var up := Part.new()
	up.add(common)
	var fo := Part.new()
	fo.add(common)
	if skin == "":
		up.add(rear_sight(false))
		up.add(front_sight(false))
		fo.add(rear_sight(true))
		fo.add(front_sight(true))
	elif skin == "labareda":
		up.add(brazier())       # M4 LABAREDA: só a mira especial (sem as miras de ferro, nem deitadas; com luneta também)
	var mat := material()
	var m1: ArrayMesh = await finish(up, mat)
	var m2: ArrayMesh = await finish(fo, mat)
	ResourceSaver.save(m1, OUT if skin == "" else "res://assets/weapons/m4lab.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(m2, OUT_F if skin == "" else "res://assets/weapons/m4lab_f.res", ResourceSaver.FLAG_COMPRESS)
	print("M4 pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	quit()
