## Monta a Galil do Deadzone: modelo fictício (desenho próprio, não copia arma real nem de jogo), feito só com código,
## peça por peça: caixa estampada de aço preto com painel rebaixado e rebites, tampa com um trilho inteiriço que segue
## por cima do guarda-mão, manejo do lado direito dobrado para cima, guarda-mão verde-oliva com fendas em duas fileiras
## e batente da mão, bloco de gases com a massa de capuz redondo, compensador com três furos em cima, punho com apoio
## dos dedos, coronha dobrável de dois tubos com apoio de rosto e chapa vazada, pente curvo com degraus em relevo e
## miras de anel (alça de anel fino entre orelhas, massa de capuz redondo com ponto vermelho).
##   godot --headless --path . -s res://tools/build_galil.gd
## Saída: assets/weapons/galildz.res (miras em pé) e galildz_f.res (miras deitadas, para luneta/holográfica).
## Desenho em cm: x para a frente (0 = traseira da caixa), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem no eixo do cano em x = X0.
## Cada vértice leva: COLOR.r = material, COLOR.g = quina (desgaste), COLOR.b = oclusão dos cantos.
extends SceneTree

const X0 := 18.0
const SIGHT_Y := 6.6                # linha de mira (centro do anel da alça e ponto vermelho da massa) acima do eixo do cano
const RT := 3.87                    # topo dos dentes do trilho
const OUT := "res://assets/weapons/galildz.res"
const OUT_F := "res://assets/weapons/galildz_f.res"
const SHADER := "res://assets/weapons/galildz.gdshader"
const TEX_N := "res://assets/weapons/m4dz_n.png"
const TEX_V := "res://assets/weapons/m4dz_v.png"

const BLK := 0        # aço estampado oxidado preto (caixa, bloco de gases, compensador)
const POLY := 1       # polímero verde-oliva (guarda-mão, punho, coronha)
const STIP := 2       # polímero verde-oliva pontilhado (lados do punho)
const STEEL := 3      # aço fosfatizado (cano, tubos da coronha, pinos)
const BRIGHT := 4     # aço polido (ferrolho na janela)
const RUBBER := 5     # soleira
const GLOW := 6       # ponto vermelho da massa
const DARK := 7       # furos
const MAGP := 8       # polímero preto (caixa de baixo, pente, manopla do manejo)
const RAIL := 9       # alumínio anodizado preto (tampa, trilho, miras)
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


# ---------------- peças da Galil ----------------
## caixa estampada (aço preto): painel rebaixado dos dois lados, janela de ejeção com o ferrolho polido no fundo
## (direita) e a fenda do manejo na frente dela
func receiver() -> Part:
	var body := prism(_pv([Vector2(0.0, -2.9), Vector2(24.0, -2.9), Vector2(24.0, 1.95), Vector2(23.65, 2.3), Vector2(0.35, 2.3),
		Vector2(0.0, 1.95)]), -2.0, 2.0, 0.12, BLK, 2)
	var cuts := []
	for sd in [1.0, -1.0]:
		var c := recess(rrect(4.9, -2.3, 11.1, 1.2, 0.45, 3), 2.0, 1.84, BLK, BLK, 0.06)
		cuts.append(c.xf(mirror_s()) if sd < 0.0 else c)
	cuts.append(recess(rrect(11.7, -0.75, 18.6, 1.45, 0.22, 3), 2.0, 1.15, STEEL, BLK, 0.06))
	cuts.append(recess(rrect(12.3, -0.25, 16.2, 0.85, 0.14, 2), 1.15, 0.95, BRIGHT, STEEL, 0.04))
	cuts.append(recess(rrect(12.6, 0.05, 15.0, 0.5, 0.1, 2), 0.95, 0.7, DARK, BRIGHT, 0.03))
	# guia do pente (afundado oval em cima do pente, dos dois lados)
	for sd in [1.0, -1.0]:
		var dm := recess(rrect(15.2, -2.35, 17.4, -1.55, 0.4, 3), 2.0, 1.88, BLK, BLK, 0.05)
		cuts.append(dm.xf(mirror_s()) if sd < 0.0 else dm)
	cuts.append(recess(rrect(18.6, 0.95, 23.2, 1.45, 0.2, 2), 2.0, 1.4, DARK, BLK, 0.04))
	var adds := [body]
	for sd in [1.0, -1.0]:
		adds.append(capsule(0.9, 23.1, 0.17, -2.5, 1.97 * sd, BLK))
	return await csg(adds, cuts, "caixa")

## rebites da caixa (frente e trás, dos dois lados)
func rivets() -> Part:
	var p := Part.new()
	for q in [[21.6, -2.05], [23.0, -2.05], [22.3, 0.85], [1.0, -2.05], [1.0, 1.1], [3.4, 1.1]]:
		p.add(pin(float(q[0]), float(q[1]), 0.27, -2.08, 2.08, STEEL, 12))
	return p

## tampa da caixa (alumínio preto), arredondada; o trilho vai por cima dela e do guarda-mão
const COVER_SEC := [Vector2(-2.02, 2.15), Vector2(2.02, 2.15), Vector2(2.02, 2.45), Vector2(1.72, 2.85), Vector2(1.0, 3.05), Vector2(-1.0, 3.05),
	Vector2(-1.72, 2.85), Vector2(-2.02, 2.45)]
func cover() -> Part:
	var sec := _pv(COVER_SEC)
	return loft([off(sec, -0.1), sec, sec, off(sec, -0.1)], [0.2, 0.32, 23.95, 24.05], RAIL, [true, false, true])

## trilho inteiriço (da alça até o bloco de gases)
func rail(x0: float, x1: float) -> Part:
	var base := _pv([Vector2(-0.8, 2.9), Vector2(0.8, 2.9), Vector2(0.8, 3.37), Vector2(1.06, 3.6), Vector2(-1.06, 3.6), Vector2(-0.8, 3.37)])
	var p := prism(base, x0, x1, 0.04, RAIL, 1, FRONT)
	var tooth := _pv([Vector2(-1.06, 3.52), Vector2(1.06, 3.52), Vector2(1.08, 3.62), Vector2(1.08, 3.79), Vector2(1.0, RT), Vector2(-1.0, RT),
		Vector2(-1.08, 3.79), Vector2(-1.08, 3.62)])
	var x := x0 + 0.26
	while x + 0.477 <= x1 - 0.1:
		p.add(stack(tooth, [[0.0, x + 0.477, false], [0.0, x, false]], RAIL, FRONT, -2, -2, [false, false, false, true, false, true, false, false]))
		x += 1.0
	return p

## manejo do lado direito: haste saindo do ferrolho, dobrada para cima, com a manopla de polímero
func charging() -> Part:
	var p := pin(20.6, 1.2, 0.27, 1.55, 2.95, STEEL)
	p.add(capsule3(Vector3(20.6, 1.2, 2.9), Vector3(20.6, 2.45, 3.05), 0.25, STEEL))
	p.add(vcyl(20.6, 3.05, 2.3, 3.3, 0.42, MAGP))
	return p

## caixa de baixo (polímero preto): alojamento do pente com a boca alargada e o guarda-mato
func lower() -> Part:
	var body := prism(_pv([Vector2(0.2, -2.7), Vector2(24.0, -2.7), Vector2(24.0, -3.35), Vector2(21.3, -3.85), Vector2(20.9, -5.4),
		Vector2(20.45, -5.95), Vector2(12.85, -5.95), Vector2(12.45, -5.35), Vector2(12.2, -4.15), Vector2(0.9, -4.15), Vector2(0.2, -3.6)]),
		-2.05, 2.05, 0.15, MAGP, 2)
	var lip := prism(_pv([Vector2(12.55, -5.2), Vector2(20.85, -5.2), Vector2(20.75, -6.1), Vector2(20.25, -6.55), Vector2(13.05, -6.55),
		Vector2(12.5, -6.05)]), -2.2, 2.2, 0.24, MAGP, 3)
	var guard := prism(_pv([Vector2(4.2, -4.0), Vector2(4.75, -6.35), Vector2(5.6, -7.0), Vector2(10.75, -7.0), Vector2(11.75, -6.3),
		Vector2(11.8, -4.0), Vector2(11.15, -4.0), Vector2(11.15, -5.85), Vector2(10.55, -6.35), Vector2(5.95, -6.35), Vector2(5.35, -5.9),
		Vector2(4.95, -4.0)]), -0.7, 0.7, 0.16, MAGP, 2)
	var cuts := [prism(rrect(13.25, -8.0, 19.75, -4.5, 0.3), -1.5, 1.5, 0.0, DARK)]
	return await csg([body, lip, guard], cuts, "caixa de baixo")

## punho: frente com apoio para três dedos, rabo de castor atrás em cima, barriga da palma e pé alargado
static func _gf(y: float) -> float:
	var x := 4.85 + (y + 4.0) * 0.3
	if y < -5.0 and y > -12.9:
		x += 0.16 * cos((y + 6.5) * TAU / 2.4) + 0.02
	return x + smoothstep(-13.0, -13.8, y) * 0.32 - smoothstep(-14.0, -14.3, y) * 0.45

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
		y -= 0.4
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
		return STIP if absf(nn.z) > 0.55 and c.y < -5.4 and c.y > -12.8 else POLY
	return ring_loft(secs, ys, gm, POLY)

## pente curvo de 35 (polímero preto): frente e costas em arcos do mesmo centro, degraus em relevo dos dois lados,
## base larga com a borda de puxar na frente
const MAG_C := Vector2(46.55, -4.4)
const MAG_RF := 27.0
const MAG_RB := 33.3
const MAG_A := 0.567
static func _mp(r: float, a: float) -> Vector2:
	return MAG_C + Vector2(-cos(a), -sin(a)) * r

func mag() -> Part:
	var pts := PackedVector2Array()
	var n := 12
	for k in n + 1:
		pts.append(_mp(MAG_RF, MAG_A * float(k) / float(n)))
	for k in range(n, -1, -1):
		pts.append(_mp(MAG_RB, MAG_A * float(k) / float(n)))
	var body := prism(pts, -1.3, 1.3, 0.26, MAGP, 3)
	var a := MAG_A
	var d := Vector2(sin(a), -cos(a))
	var bk := Vector2(-cos(a), -sin(a))
	var F := _mp(MAG_RF, a)
	var R := _mp(MAG_RB, a)
	body.add(prism(fillet(_pv([F - bk * 0.25 - d * 0.45, F - bk * 0.3 + d * 0.72, R + bk * 0.3 + d * 0.72, R + bk * 0.25 - d * 0.45]), 0.25, 2),
		-1.5, 1.5, 0.18, MAGP, 2))
	body.add(prism(_pv([F - bk * 0.15 + d * 0.05, F - bk * 0.8 + d * 0.3, F - bk * 0.8 + d * 0.7, F - bk * 0.15 + d * 0.7]), -0.9, 0.9, 0.1, MAGP, 1))
	# degraus em relevo, de lado a lado das costas até o meio do pente
	for i in 6:
		var ai := MAG_A * (0.2 + 0.13 * float(i))
		var r1 := MAG_RF + 2.3
		var r2 := MAG_RB - 0.62
		var da := 0.24 / ((r1 + r2) * 0.5)
		var rib := fillet(_pv([_mp(r1, ai - da), _mp(r2, ai - da), _mp(r2, ai + da), _mp(r1, ai + da)]), 0.12, 2)
		for sd in [1.0, -1.0]:
			var rp := prism(rib, 1.15, 1.43, 0.05, MAGP, 1)
			body.add(rp.xf(mirror_s()) if sd < 0.0 else rp)
	return body

## guarda-mão (polímero verde-oliva): seção octogonal arredondada, fendas em duas fileiras desencontradas dos dois
## lados e o batente da mão embaixo, na frente
const HG_SEC := [Vector2(-1.2, -3.0), Vector2(1.2, -3.0), Vector2(1.95, -2.55), Vector2(2.25, -1.6), Vector2(2.25, 1.6), Vector2(2.0, 2.4),
	Vector2(1.4, 2.95), Vector2(-1.4, 2.95), Vector2(-2.0, 2.4), Vector2(-2.25, 1.6), Vector2(-2.25, -1.6), Vector2(-1.95, -2.55)]
func handguard() -> Part:
	var sec := _pv(HG_SEC)
	var body := loft([off(sec, -0.18), sec, sec, off(sec, -0.18)], [24.0, 24.2, 43.25, 43.45], POLY, [true, false, true])
	var stop := prism(_pv([Vector2(40.3, -2.85), Vector2(43.0, -2.85), Vector2(43.4, -3.7), Vector2(42.95, -4.25), Vector2(42.0, -4.25),
		Vector2(40.85, -3.45)]), -0.85, 0.85, 0.2, POLY, 2)
	var slots := []
	for x in [25.8, 30.0, 34.2, 38.4]:
		slots.append([x, x + 3.1, 0.95])
	for x in [27.9, 32.1, 36.3]:
		slots.append([x, x + 3.1, -0.95])
	var cuts := []
	for sl in slots:
		for sd in [1.0, -1.0]:
			var c := recess(rrect(float(sl[0]), float(sl[2]) - 0.36, float(sl[1]), float(sl[2]) + 0.36, 0.34, 3), 2.25, 1.5, DARK, POLY, 0.07)
			cuts.append(c.xf(mirror_s()) if sd < 0.0 else c)
	return await csg([body, stop], cuts, "guarda-mão")

## bloco de gases (aço preto) em volta do cano e do tubo de gases, com dois pinos
func gas_block() -> Part:
	var p := prism(_pv([Vector2(43.35, -1.45), Vector2(47.3, -1.45), Vector2(47.6, -1.05), Vector2(47.6, 1.0), Vector2(47.25, 2.95),
		Vector2(43.35, 2.95)]), -1.45, 1.45, 0.15, BLK, 2)
	p.add(pin(45.0, -0.6, 0.2, -1.55, 1.55, STEEL))
	p.add(pin(46.6, 1.9, 0.2, -1.55, 1.55, STEEL))
	return p

func barrel() -> Part:
	return lathe(_pv([Vector2(43.0, 0), Vector2(43.0, 1.05), Vector2(47.9, 1.05), Vector2(48.2, 0.92), Vector2(55.6, 0.92), Vector2(55.6, 0)]), 20, STEEL)

## compensador: três furos ovais em cima, uma fenda de cada lado, faces da chave atrás e a boca chanfrada
func muzzle() -> Part:
	var body := lathe(_pv([Vector2(55.2, 0.48), Vector2(55.2, 0.98), Vector2(55.4, 1.1), Vector2(56.5, 1.1), Vector2(56.65, 1.0),
		Vector2(56.85, 1.17), Vector2(61.15, 1.17), Vector2(61.6, 0.92), Vector2(61.6, 0.48)]), 24, BLK,
		[false, true, false, true, true, false, true, false, false], true, [BLK, BLK, BLK, BLK, BLK, BLK, BLK, BLK, DARK])
	var cuts := []
	for x in [57.6, 58.95, 60.3]:
		cuts.append(prism(rrect(x - 0.42, -0.3, x + 0.42, 0.3, 0.28, 3), 0.3, 1.6, 0.0, DARK, 1, TOP))
	for sd in [1.0, -1.0]:
		var sl := prism(rrect(57.2, -0.24, 60.7, 0.24, 0.22, 2), 0.45, 1.6, 0.0, DARK)
		cuts.append(sl.xf(mirror_s()) if sd < 0.0 else sl)
		cuts.append(prism(_pv([Vector2(55.45, -1.5), Vector2(56.4, -1.5), Vector2(56.4, 1.5), Vector2(55.45, 1.5)]), 0.95 * sd, 1.6 * sd, 0.0, BLK))
	return await csg([body], cuts, "compensador")

## alça: base presa no trilho; em cima, o anel fino numa haste estreita entre duas orelhas (rebate para a frente)
func rear_sight(folded: bool) -> Part:
	var b0 := RT - 0.05
	var p := prism(_pv([Vector2(0.9, b0), Vector2(4.9, b0), Vector2(4.9, b0 + 0.65), Vector2(4.5, b0 + 1.0), Vector2(1.3, b0 + 1.0),
		Vector2(0.9, b0 + 0.65)]), -1.35, 1.35, 0.1, RAIL, 1)
	p.add(pin(2.6, b0 + 0.45, 0.42, -1.82, -1.35, STEEL))
	var tw := Part.new()
	var cx := 3.15
	tw.add(prism(_pv([Vector2(-0.4, b0 + 0.95), Vector2(0.4, b0 + 0.95), Vector2(0.2, SIGHT_Y - 0.5), Vector2(-0.2, SIGHT_Y - 0.5)]),
		cx - 0.2, cx + 0.2, 0.04, RAIL, 1, FRONT))
	tw.add(lathe(_pv([Vector2(cx - 0.2, 0.48), Vector2(cx - 0.16, 0.45), Vector2(cx + 0.16, 0.45), Vector2(cx + 0.2, 0.48), Vector2(cx + 0.2, 0.54),
		Vector2(cx + 0.16, 0.57), Vector2(cx - 0.16, 0.57), Vector2(cx - 0.2, 0.54)]), 28, RAIL, [true, false, true, false, true, false, true, false], true)
		.xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	var ear := _pv([Vector2(0.98, b0 + 0.95), Vector2(1.3, b0 + 0.95), Vector2(1.3, SIGHT_Y + 0.2), Vector2(1.16, SIGHT_Y + 0.5), Vector2(0.98, SIGHT_Y + 0.36)])
	tw.add(prism(ear, cx - 0.25, cx + 0.25, 0.03, RAIL, 1, FRONT))
	tw.add(prism(ear, cx - 0.25, cx + 0.25, 0.03, RAIL, 1, FRONT).xf(mirror_s()))
	tw.add(pin(cx, b0 + 1.05, 0.24, -1.45, 1.45, STEEL))
	if folded:
		tw.xf(about_s(Vector2(cx, b0 + 1.05), -PI * 0.5))
	p.add(tw)
	return p

## massa: base no bloco de gases; torre com o capuz redondo e o poste com o ponto vermelho no centro (rebate para trás)
func front_sight(folded: bool) -> Part:
	var p := prism(_pv([Vector2(43.7, 2.85), Vector2(47.2, 2.85), Vector2(47.2, 3.45), Vector2(46.8, 3.85), Vector2(44.1, 3.85),
		Vector2(43.7, 3.45)]), -1.2, 1.2, 0.1, RAIL, 1)
	var pv := Vector2(44.6, 3.6)
	p.add(pin(pv.x, pv.y, 0.34, -1.6, 1.6, STEEL))
	var tw := Part.new()
	var cx := 45.5
	tw.add(prism(_pv([Vector2(-0.6, 3.7), Vector2(0.6, 3.7), Vector2(0.42, SIGHT_Y - 0.9), Vector2(-0.42, SIGHT_Y - 0.9)]), cx - 0.3, cx + 0.3, 0.04, RAIL, 1, FRONT))
	tw.add(prism(_pv([Vector2(pv.x - 0.45, 3.35), Vector2(cx + 0.3, 3.35), Vector2(cx + 0.3, 4.25), Vector2(pv.x - 0.45, 4.0)]), -0.55, 0.55, 0.05, RAIL, 1))
	tw.add(lathe(_pv([Vector2(cx - 0.3, 0.75), Vector2(cx - 0.25, 0.7), Vector2(cx + 0.25, 0.7), Vector2(cx + 0.3, 0.75), Vector2(cx + 0.3, 0.96),
		Vector2(cx + 0.25, 1.01), Vector2(cx - 0.25, 1.01), Vector2(cx - 0.3, 0.96)]), 32, RAIL, [true, false, true, false, true, false, true, false], true)
		.xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	tw.add(prism(_pv([Vector2(-0.17, SIGHT_Y - 0.92), Vector2(0.17, SIGHT_Y - 0.92), Vector2(0.13, SIGHT_Y - 0.12), Vector2(0.09, SIGHT_Y + 0.12),
		Vector2(-0.09, SIGHT_Y + 0.12), Vector2(-0.13, SIGHT_Y - 0.12)]), cx - 0.14, cx + 0.14, 0.0, RAIL, 1, FRONT))
	tw.add(lathe(_pv([Vector2(cx - 0.19, 0), Vector2(cx - 0.19, 0.125), Vector2(cx - 0.12, 0.125), Vector2(cx - 0.12, 0)]), 14, GLOW)
		.xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	if folded:
		tw.xf(about_s(pv, PI * 0.5))
	p.add(tw)
	return p

## seletor de polegar dos dois lados, pinos, gatilho e a trava do pente atrás dele
func controls() -> Part:
	var p := Part.new()
	for sd in [-1.0, 1.0]:
		var lv := prism(_pv([Vector2(1.5, -2.2), Vector2(3.9, -1.95), Vector2(4.15, -1.68), Vector2(3.9, -1.42), Vector2(1.5, -1.2)]), 1.98, 2.17, 0.04, MAGP, 1)
		p.add(lv.xf(mirror_s()) if sd < 0.0 else lv)
	p.add(pin(2.0, -1.7, 0.45, -2.22, 2.22, STEEL))
	for pp in [[6.6, -3.45], [9.0, -3.35]]:
		p.add(pin(float(pp[0]), float(pp[1]), 0.18, -2.1, 2.1, STEEL, 12))
	p.add(prism(_pv([Vector2(7.6, -4.1), Vector2(8.0, -4.1), Vector2(7.85, -4.8), Vector2(7.6, -5.35), Vector2(7.25, -5.65), Vector2(7.1, -5.5),
		Vector2(7.37, -5.05), Vector2(7.55, -4.55)]), -0.2, 0.2, 0.04, STEEL, 1))
	p.add(prism(_pv([Vector2(11.95, -4.0), Vector2(12.45, -4.0), Vector2(12.4, -5.2), Vector2(12.6, -5.95), Vector2(12.3, -6.25), Vector2(11.95, -6.0),
		Vector2(12.0, -5.2)]), -0.75, 0.75, 0.08, BLK, 1))
	return p

## dobradiça da coronha (dobra para a direita) com o botão à esquerda
func hinge() -> Part:
	var p := prism(rrect(-2.4, -3.2, 0.15, 2.1, 0.35), -2.0, 2.0, 0.2, BLK, 2)
	p.add(vcyl(-1.25, 2.02, -2.9, 1.8, 0.45, STEEL))
	p.add(pin(-1.25, -0.55, 0.42, -2.35, -1.95, STEEL))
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

## coronha: dois tubos de aço (o de cima reto, o de baixo descendo), apoio de rosto verde-oliva no tubo de cima,
## chapa da soleira verde-oliva com uma janela, soleira de borracha e copos da bandoleira
func stock() -> Part:
	var p := Part.new()
	p.add(capsule3(Vector3(-2.2, 0.5, 0), Vector3(-22.8, 0.5, 0), 0.62, STEEL))
	p.add(capsule3(Vector3(-2.2, -2.45, 0), Vector3(-22.8, -8.75, 0), 0.62, STEEL))
	p.add(prism(_pv([Vector2(-6.6, -0.35), Vector2(-7.4, 1.55), Vector2(-8.8, 2.7), Vector2(-17.2, 2.95), Vector2(-18.3, 2.45),
		Vector2(-18.5, -0.15), Vector2(-17.7, -0.75), Vector2(-7.4, -0.75)]), -1.45, 1.45, 0.42, POLY, 3))
	var butt := prism(fillet(_pv([Vector2(-22.0, 2.45), Vector2(-24.9, 2.8), Vector2(-24.9, -10.0), Vector2(-24.2, -10.6), Vector2(-22.6, -10.2),
		Vector2(-21.7, -8.6), Vector2(-21.45, -3.6), Vector2(-21.6, 0.6)]), 0.5, 3), -1.7, 1.7, 0.4, POLY, 3)
	var win := fillet(_pv([Vector2(-22.6, -1.5), Vector2(-24.05, -1.3), Vector2(-24.05, -7.7), Vector2(-22.6, -7.2)]), 0.5, 3)
	var cut := stack(win, [[0.14, 3.0, false], [0.14, 1.7, false], [0.0, 1.56, true], [0.0, -1.56, false], [0.14, -1.7, true], [0.14, -3.0, false]], POLY, SIDE)
	p.add(await csg([butt], [cut], "chapa da soleira"))
	p.add(prism(_pv([Vector2(-26.3, 2.5), Vector2(-24.8, 2.95), Vector2(-24.8, -10.15), Vector2(-25.6, -10.65), Vector2(-26.3, -10.1),
		Vector2(-26.5, -6.0), Vector2(-26.5, -1.0)]), -1.85, 1.85, 0.3, RUBBER, 2))
	p.add(qd_cup(-23.7, -9.2, 1.7))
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
	common.add(cover())
	common.add(rail(0.8, 43.3))
	common.add(charging())
	common.add(await lower())
	common.add(grip())
	common.add(mag())
	common.add(await handguard())
	common.add(gas_block())
	common.add(barrel())
	common.add(await muzzle())
	common.add(hinge())
	common.add(await stock())
	common.add(controls())
	print("peças prontas em ", Time.get_ticks_msec() - t0, " ms")
	var up := Part.new()
	up.add(common)
	up.add(rear_sight(false))
	up.add(front_sight(false))
	# com luneta/holográfica: as duas miras deitam
	var fo := Part.new()
	fo.add(common)
	fo.add(rear_sight(true))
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
	print("Galil pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	quit()
