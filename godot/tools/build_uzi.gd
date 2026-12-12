## Monta a Micro UZI do Deadzone: submetralhadora compacta fictícia (desenho próprio, não copia arma real nem de
## jogo), feita só com código, peça por peça: caixa de cima de alumínio com acabamento cerâmico cor de bronze, nariz
## chanfrado, janela de ejeção com o ferrolho polido, fenda do manejo e duas caneluras compridas dos dois lados, asas
## do manejo na frente; armação de polímero preto com o punho pontilhado que leva o pente por dentro, guarda-mato
## largo e o guarda-mão curto de fundo redondo com o batente da mão na frente; porca do cano com entalhes de chave e
## compensador de aletas com duas janelas em cima; coronha de barra chata vazada com soleira de polímero e borracha;
## miras próprias (alça de chapa em arco com furo redondo e massa de ferradura aberta em cima, com poste e ponto
## magenta).
##   godot --headless --path . -s res://tools/build_uzi.gd
## Saída: assets/weapons/uzidz.res (miras em pé) e uzidz_f.res (miras deitadas, para luneta/holográfica).
## Desenho em cm: x para a frente (0 = traseira da caixa), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem no eixo do cano em x = X0.
## Cada vértice leva: COLOR.r = material, COLOR.g = quina (desgaste), COLOR.b = oclusão dos cantos.
extends SceneTree

const X0 := 5.0
const SIGHT_Y := 5.5                # linha de mira (centro do furo da alça e ponto magenta da massa) acima do eixo do cano
const RT := 3.4                     # topo dos dentes do trilho
const OUT := "res://assets/weapons/uzidz.res"
const OUT_F := "res://assets/weapons/uzidz_f.res"
const SHADER := "res://assets/weapons/uzidz.gdshader"
const TEX_N := "res://assets/weapons/m4dz_n.png"
const TEX_V := "res://assets/weapons/m4dz_v.png"

const BRONZE := 0     # alumínio com acabamento cerâmico cor de bronze (caixa de cima)
const POLY := 1       # polímero preto (armação, guarda-mato, guarda-mão, soleira, pé do pente)
const STIPP := 2      # polímero preto pontilhado (lados do punho e almofadas do guarda-mão)
const STEEL := 3      # aço fosfatizado (cano, pinos, gatilho)
const BRIGHT := 4     # aço polido (ferrolho na janela)
const RUBBER := 5     # borracha da soleira
const GLOW := 6       # ponto magenta da massa
const DARK := 7       # furos
const MAGS := 8       # aço do pente (cinza-azulado escuro)
const BLK := 9        # alumínio anodizado preto (trilho, miras, porca, compensador, coronha, asas do manejo)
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


# ---------------- peças da Micro UZI ----------------
## contorno girado ang em volta de c
static func rot2(P: PackedVector2Array, ang: float, c := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in P:
		out.append(c + (q - c).rotated(ang))
	return out

## estádio (retângulo de pontas redondas) com centro c, comprimento L, altura h, girado ang
static func stadium(c: Vector2, L: float, h: float, ang: float, seg := 8) -> PackedVector2Array:
	var out := PackedVector2Array()
	var r := h * 0.5
	for k in seg + 1:
		var a := -PI * 0.5 + PI * float(k) / float(seg)
		out.append(Vector2(L * 0.5 - r + cos(a) * r, sin(a) * r))
	for k in seg + 1:
		var a := PI * 0.5 + PI * float(k) / float(seg)
		out.append(Vector2(-L * 0.5 + r + cos(a) * r, sin(a) * r))
	var q := rot2(out, ang)
	for i in q.size():
		q[i] += c
	return q

## seção (x, s) do pente: frente com quinas mais redondas (rf) que as de trás (rb)
static func rr2(x0: float, x1: float, w: float, rf: float, rb: float, seg := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cs := [[x1 - rf, -w + rf, -PI * 0.5, rf], [x1 - rf, w - rf, 0.0, rf], [x0 + rb, w - rb, PI * 0.5, rb], [x0 + rb, -w + rb, PI, rb]]
	for c in cs:
		for k in seg + 1:
			var a: float = float(c[2]) + PI * 0.5 * float(k) / float(seg)
			out.append(Vector2(float(c[0]) + cos(a) * float(c[3]), float(c[1]) + sin(a) * float(c[3])))
	return out

const RW := 1.7                     # meia largura da caixa de cima
const UY0 := -1.9                   # fundo da caixa de cima (assenta na armação)
const UY1 := 2.4                    # topo
const RX1 := 24.9                   # frente da caixa (embaixo do chanfro do nariz)
const NX := 23.4                    # começo do chanfro do nariz em cima

## caixa de cima (bronze): nariz chanfrado; janela de ejeção com o ferrolho polido (direita); dos dois lados a fenda
## do manejo e duas caneluras compridas
func upper() -> Part:
	var body := prism(_pv([Vector2(0.0, UY0), Vector2(RX1, UY0), Vector2(RX1, 1.0), Vector2(NX, UY1), Vector2(0.3, UY1), Vector2(0.0, UY1 - 0.3)]),
		-RW, RW, 0.3, BRONZE, 3)
	var cuts := []
	cuts.append(recess(rrect(7.0, -0.85, 11.2, 1.1, 0.25, 3), RW, 0.95, STEEL, BRONZE, 0.06))
	cuts.append(recess(rrect(7.4, -0.5, 10.75, 0.75, 0.15, 2), 0.95, 0.75, BRIGHT, STEEL, 0.04))
	cuts.append(recess(rrect(7.9, -0.12, 9.3, 0.32, 0.1, 2), 0.75, 0.5, DARK, BRIGHT, 0.03))
	for sd in [1.0, -1.0]:
		var cs := []
		cs.append(recess(rrect(12.2, 1.45, 23.0, 1.95, 0.22, 2), RW, RW - 0.45, DARK, BRONZE, 0.04))
		for y in [0.45, -0.7]:
			cs.append(capsule(12.6, 23.2, 0.27, y, RW + 0.09, BRONZE))
		# estrias de puxar atrás (inclinadas)
		for k in 6:
			var x := 1.7 + 0.5 * float(k)
			cs.append(prism(rot2(rrect(x - 0.1, -0.95, x + 0.1, 1.2, 0.09, 2), deg_to_rad(-12.0), Vector2(x, 0.1)), RW - 0.14, RW + 0.6, 0.0, BRONZE))
		for c in cs:
			cuts.append((c as Part).xf(mirror_s()) if sd < 0.0 else c)
	return await csg([body], cuts, "caixa de cima")

## asas do manejo (dos dois lados) na ponta da frente da fenda
func wings() -> Part:
	var p := Part.new()
	var w := fillet(_pv([Vector2(21.2, RW - 0.4), Vector2(22.6, RW - 0.4), Vector2(22.45, RW + 0.45), Vector2(22.05, RW + 0.85), Vector2(21.45, RW + 0.85),
		Vector2(21.2, RW + 0.4)]), 0.15, 2)
	for sd in [1.0, -1.0]:
		var q := prism(w, 1.5, 1.9, 0.06, BLK, 1, TOP)
		p.add(q.xf(mirror_s()) if sd < 0.0 else q)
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

## armação (polímero preto) embaixo da caixa de cima e o guarda-mato largo; a perna de trás do guarda-mato nasce na
## frente do punho
func frame() -> Part:
	var p := prism(_pv([Vector2(0.15, UY0 + 0.02), Vector2(15.0, UY0 + 0.02), Vector2(15.0, -3.0), Vector2(1.1, -3.0), Vector2(0.15, -2.55)]),
		-1.75, 1.75, 0.18, POLY, 2)
	p.add(prism(_pv([Vector2(8.35, -2.9), Vector2(8.25, -5.3), Vector2(8.8, -5.95), Vector2(13.9, -5.95), Vector2(14.75, -5.45), Vector2(15.0, -4.5),
		Vector2(15.0, -2.9), Vector2(14.35, -2.9), Vector2(14.35, -4.35), Vector2(14.15, -4.95), Vector2(13.65, -5.3), Vector2(9.2, -5.3),
		Vector2(8.95, -5.05), Vector2(8.85, -2.9)]), -0.72, 0.72, 0.16, POLY, 2))
	return p

## guarda-mão curto (polímero, fundo redondo) com almofadas pontilhadas e o batente da mão na frente
const HY := -2.5                    # eixo do fundo redondo do guarda-mão
const HR := 1.75
static func _usec(r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.append(Vector2(r, UY0 + 0.02))
	out.append(Vector2(-r, UY0 + 0.02))
	for k in 17:
		var a := PI + PI * float(k) / 16.0
		out.append(Vector2(cos(a) * r, HY + sin(a) * r))
	return out

func handguard() -> Part:
	var p := prism(_usec(HR), 14.5, 23.9, 0.2, POLY, 2, FRONT)
	p.add(prism(_usec(HR + 0.06), 15.3, 23.2, 0.05, STIPP, 1, FRONT))
	var stop := prism(fillet(_pv([Vector2(23.5, UY0 + 0.02), Vector2(24.8, UY0 + 0.02), Vector2(24.8, -3.4), Vector2(24.55, -4.6), Vector2(24.15, -5.3),
		Vector2(23.55, -5.4), Vector2(23.25, -5.0), Vector2(23.4, -4.1), Vector2(23.5, -3.2)]), 0.3, 2), -1.55, 1.55, 0.25, POLY, 2)
	p.add(await csg([stop], [pin(24.05, -4.55, 0.3, -2.0, 2.0, DARK, 16)], "batente"))
	return p

## punho (leva o pente por dentro): frente com três apoios entre os dedos, rabo de castor em cima atrás, barriga da
## palma e a boca do pente alargada embaixo
const GY0 := -2.7                   # topo do punho (dentro da armação)
const GY1 := -12.6                  # boca do pente
const GTAN := 0.176                 # inclinação do punho (10 graus)
static func _xf(y: float) -> float:
	return 9.2 + (y + 3.0) * GTAN

static func _gf(y: float) -> float:
	var x := _xf(y)
	for yb in [-6.65, -8.8, -10.95]:
		x += 0.2 * exp(-pow((y - float(yb)) / 0.42, 2.0))
	return x + smoothstep(-11.9, -12.5, y) * 0.22

static func _gb(y: float) -> float:
	var x := _xf(y) - 4.6
	x -= 1.3 * smoothstep(-4.8, -3.2, y)
	x -= 0.28 * exp(-pow((y + 8.6) / 2.2, 2.0))
	return x - smoothstep(-11.9, -12.5, y) * 0.22

static func _gw(y: float) -> float:
	return 1.42 + smoothstep(-3.6, -6.0, y) * 0.08 + smoothstep(-11.8, -12.5, y) * 0.12

func grip() -> Part:
	var ys := []
	var y := GY0
	while y > GY1 + 0.05:
		ys.append(y)
		y -= 0.3
	ys.append(GY1)
	var secs := []
	for yy in ys:
		secs.append(gsec(_gf(yy), _gb(yy), _gw(yy)))
	for st in [[0.12, GY1 - 0.1], [0.3, GY1 - 0.16]]:
		var d: float = st[0]
		secs.append(gsec(_gf(GY1) - d, _gb(GY1) + d, _gw(GY1) - d))
		ys.append(st[1])
	var gm := func(c: Vector3, nr: Vector3) -> int:
		var nn := nr.normalized()
		if c.y < -3.9 and c.y > -11.9 and absf(nn.z) > 0.55:
			return STIPP
		return POLY
	return ring_loft(secs, ys, gm, POLY)

## pente de aço (cinza-azulado) saindo da boca do punho na mesma inclinação, dois frisos de cada lado e o pé de
## polímero com o lábio da frente
const MD := 1.8                     # meia profundidade do pente (frente-trás)
const MW := 1.15                    # meia largura
const MY0 := -8.0
const MY1 := -17.6
func mag() -> Part:
	var allm := func(_c: Vector3, _n: Vector3) -> int:
		return MAGS
	var ys := [MY0, MY1]
	var secs := []
	for y in ys:
		var c := _xf(y) - 2.3
		secs.append(rr2(c - MD, c + MD, MW, 0.6, 0.3))
	var p := ring_loft(secs, ys, allm, MAGS)
	var pys := [MY1 + 0.1, MY1 - 0.05, MY1 - 0.7, MY1 - 0.85]
	var po := [0.0, 0.15, 0.15, 0.0]
	var psecs := []
	for i in 4:
		var c := _xf(float(pys[i])) - 2.3
		var d: float = po[i]
		psecs.append(rr2(c - MD - d, c + MD + 0.4 + d, MW + d, 0.7, 0.35))
	var polym := func(_c: Vector3, _n: Vector3) -> int:
		return POLY
	p.add(ring_loft(psecs, pys, polym, POLY))
	for sd in [1.0, -1.0]:
		for dx in [-0.75, 0.75]:
			var ya := -13.0
			var yb := MY1 - 0.35
			p.add(capsule3(Vector3(_xf(ya) - 2.3 + dx, ya, (MW - 0.04) * sd), Vector3(_xf(yb) - 2.3 + dx, yb, (MW - 0.04) * sd), 0.12, MAGS, 4))
	return p

## cano e a porca na frente da caixa (seis entalhes de chave)
func barrel() -> Part:
	var p := lathe(_pv([Vector2(RX1 - 0.4, 0), Vector2(RX1 - 0.4, 0.82), Vector2(27.5, 0.82), Vector2(27.5, 0)]), 22, STEEL)
	var nut := lathe(_pv([Vector2(RX1 - 0.05, 0), Vector2(RX1 - 0.05, 1.1), Vector2(RX1 + 0.1, 1.25), Vector2(RX1 + 0.9, 1.25), Vector2(RX1 + 1.05, 1.1),
		Vector2(RX1 + 1.05, 0)]), 30, BLK, [false, true, false, true, false])
	var cuts := []
	for k in 6:
		var a := TAU * float(k) / 6.0 + PI / 6.0
		cuts.append(prism(_pv([Vector2(-0.17, 0.95), Vector2(0.17, 0.95), Vector2(0.17, 1.6), Vector2(-0.17, 1.6)]), RX1 + 0.62, RX1 + 1.3, 0.0, BLK, 1, FRONT)
			.xf(Transform3D(Basis(Vector3(1, 0, 0), a), Vector3.ZERO)))
	p.add(await csg([nut], cuts, "porca"))
	return p

## compensador de aletas (alumínio preto): colar com faces de chave, três aletas e a cabeça com duas janelas em cima
const MZ0 := 27.2
const MZ1 := 31.4
func muzzle() -> Part:
	var pr := [Vector2(MZ0, 0.45), Vector2(MZ0, 0.9), Vector2(MZ0 + 0.12, 1.0), Vector2(MZ0 + 0.75, 1.0)]
	var x := MZ0 + 0.75
	for k in 3:
		pr.append(Vector2(x, 0.8))
		pr.append(Vector2(x + 0.25, 0.8))
		pr.append(Vector2(x + 0.25, 1.08))
		pr.append(Vector2(x + 0.55, 1.08))
		x += 0.55
	pr.append(Vector2(x, 0.8))
	pr.append(Vector2(x + 0.25, 0.8))
	pr.append(Vector2(x + 0.25, 1.02))
	pr.append(Vector2(MZ1 - 0.18, 1.02))
	pr.append(Vector2(MZ1, 0.84))
	pr.append(Vector2(MZ1, 0.45))
	var ed := []
	var mats := []
	for i in pr.size():
		var a: Vector2 = pr[i]
		var b: Vector2 = pr[(i + 1) % pr.size()]
		ed.append(absf(a.y - b.y) > 0.05 and minf(a.y, b.y) > 0.6)
		mats.append(DARK if i == pr.size() - 1 else BLK)
	var body := lathe(PackedVector2Array(pr), 26, BLK, ed, true, mats)
	var cuts := []
	for w in [[MZ1 - 1.35, MZ1 - 0.9], [MZ1 - 0.7, MZ1 - 0.25]]:
		cuts.append(prism(rrect(float(w[0]), -0.3, float(w[1]), 0.3, 0.2, 3), 0.3, 1.6, 0.0, DARK, 1, TOP))
	for sd in [1.0, -1.0]:
		cuts.append(prism(_pv([Vector2(MZ0 + 0.15, -1.3), Vector2(MZ0 + 0.65, -1.3), Vector2(MZ0 + 0.65, 1.3), Vector2(MZ0 + 0.15, 1.3)]), 0.86 * sd, 1.4 * sd,
			0.0, BLK))
	return await csg([body], cuts, "compensador")

## coronha: dobradiça (dobra para a esquerda), barra chata de alumínio com quatro janelas, soleira de polímero com
## borracha atrás e o copo da bandoleira
func stock() -> Part:
	var p := Part.new()
	p.add(prism(fillet(_pv([Vector2(-1.7, -1.35), Vector2(0.15, -1.35), Vector2(0.15, 2.05), Vector2(-1.2, 2.05), Vector2(-1.7, 1.55)]), 0.25, 2),
		-1.45, 1.45, 0.2, BLK, 2))
	p.add(vcyl(-0.85, -1.42, -1.2, 1.9, 0.34, STEEL))
	p.add(pin(-0.85, 0.35, 0.3, 1.3, 1.62, STEEL))
	var t0 := Vector2(-1.3, 1.75)
	var t1 := Vector2(-17.2, 0.45)
	var b0 := Vector2(-1.3, -0.55)
	var b1 := Vector2(-17.2, -1.6)
	var bar := prism(_pv([b0, b1, t1, t0]), -0.3, 0.3, 0.08, BLK, 1)
	var m0 := (t0 + b0) * 0.5
	var m1 := (t1 + b1) * 0.5
	var ang := atan((m1.y - m0.y) / (m1.x - m0.x))
	var cuts := []
	for k in 4:
		var xc := -4.3 - 3.3 * float(k)
		var t := (xc - m0.x) / (m1.x - m0.x)
		var h := lerpf(t0.y - b0.y, t1.y - b1.y, t) - 1.15
		cuts.append(prism(stadium(Vector2(xc, lerpf(m0.y, m1.y, t)), 2.5, h, ang), -1.0, 1.0, 0.0, BLK))
	p.add(await csg([bar], cuts, "barra da coronha"))
	p.add(prism(fillet(_pv([Vector2(-16.6, 2.0), Vector2(-18.6, 2.35), Vector2(-18.85, -8.6), Vector2(-18.2, -9.05), Vector2(-16.75, -8.6),
		Vector2(-16.45, -6.5), Vector2(-16.85, -3.0), Vector2(-16.5, 0.5)]), 0.45, 3), -1.55, 1.55, 0.35, POLY, 3))
	p.add(prism(fillet(_pv([Vector2(-19.5, 2.2), Vector2(-18.45, 2.42), Vector2(-18.65, -8.75), Vector2(-19.2, -9.15), Vector2(-19.65, -8.55)]), 0.3, 2),
		-1.65, 1.65, 0.3, RUBBER, 2))
	p.add(qd_cup(-17.65, -7.0, 1.55))
	return p

## seletor do lado esquerdo, pinos, gatilho e a tecla do pente no pé do punho (atrás)
func controls() -> Part:
	var p := Part.new()
	p.add(pin(4.6, -2.45, 0.42, -1.92, 1.9, BLK, 18))
	p.add(prism(fillet(_pv([Vector2(4.4, -2.15), Vector2(4.75, -2.78), Vector2(6.55, -2.95), Vector2(6.75, -2.7)]), 0.14, 1), -2.08, -1.92, 0.04, BLK, 1))
	for pp in [[2.0, -2.45], [14.1, -2.45]]:
		p.add(pin(float(pp[0]), float(pp[1]), 0.16, -1.8, 1.8, STEEL, 12))
	for pp in [[0.95, -1.3], [23.8, -1.15]]:
		p.add(pin(float(pp[0]), float(pp[1]), 0.2, -RW - 0.06, RW + 0.06, STEEL, 12))
	p.add(prism(_pv([Vector2(11.85, -2.8), Vector2(12.25, -2.8), Vector2(12.1, -3.7), Vector2(11.85, -4.25), Vector2(11.5, -4.55), Vector2(11.35, -4.4),
		Vector2(11.62, -3.95), Vector2(11.8, -3.45)]), -0.21, 0.21, 0.04, STEEL, 1))
	var hb := _gb(-12.3)
	p.add(prism(fillet(_pv([Vector2(hb + 0.25, -11.7), Vector2(hb + 0.25, -12.65), Vector2(hb - 0.3, -12.9), Vector2(hb - 0.45, -12.7), Vector2(hb - 0.2, -11.95)]),
		0.08, 1), -0.55, 0.55, 0.05, STEEL, 1))
	return p

## alça: base presa no trilho; em cima, a chapa em arco com o furo redondo numa haste (rebate para a frente)
func rear_sight(folded: bool) -> Part:
	var b0 := RT - 0.05
	var p := prism(_pv([Vector2(0.9, b0), Vector2(4.0, b0), Vector2(4.0, b0 + 0.55), Vector2(3.65, b0 + 0.9), Vector2(1.25, b0 + 0.9),
		Vector2(0.9, b0 + 0.55)]), -1.25, 1.25, 0.1, BLK, 1)
	p.add(pin(3.3, b0 + 0.42, 0.38, -1.65, -1.25, STEEL))
	var cx := 2.3
	var pv := Vector2(cx, b0 + 0.72)
	var tw := Part.new()
	tw.add(prism(_pv([Vector2(-0.42, b0 + 0.55), Vector2(0.42, b0 + 0.55), Vector2(0.27, SIGHT_Y - 0.9), Vector2(-0.27, SIGHT_Y - 0.9)]), cx - 0.16, cx + 0.16,
		0.03, BLK, 1, FRONT))
	var R := 0.95
	var plate := PackedVector2Array([Vector2(-R, SIGHT_Y - 1.0), Vector2(R, SIGHT_Y - 1.0)])
	for k in 13:
		var a := PI * float(k) / 12.0
		plate.append(Vector2(cos(a) * R, SIGHT_Y + sin(a) * R))
	var pl := prism(fillet(plate, 0.12, 2), cx - 0.16, cx + 0.16, 0.04, BLK, 1, FRONT)
	var hole := lathe(_pv([Vector2(cx - 0.5, 0), Vector2(cx - 0.5, 0.42), Vector2(cx + 0.5, 0.42), Vector2(cx + 0.5, 0)]), 28, BLK)
	tw.add(await csg([pl], [hole.xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0)))], "alça"))
	tw.add(pin(pv.x, pv.y, 0.24, -1.4, 1.4, STEEL))
	if folded:
		tw.xf(about_s(pv, -PI * 0.5))
	p.add(tw)
	return p

## massa: base em cima da caixa, na frente do trilho (deitada, fica abaixo do trilho e some da janela da
## holográfica); ferradura aberta em cima com o poste e o ponto magenta no meio, numa lâmina (rebate para trás)
const FX := 21.7
func front_sight(folded: bool) -> Part:
	var b0 := UY1 - 0.05
	var p := prism(_pv([Vector2(19.8, b0), Vector2(22.9, b0), Vector2(22.9, b0 + 0.55), Vector2(22.55, b0 + 0.85), Vector2(20.15, b0 + 0.85),
		Vector2(19.8, b0 + 0.55)]), -1.0, 1.0, 0.1, BLK, 1)
	p.add(pin(20.6, b0 + 0.42, 0.34, -1.35, -1.0, STEEL))
	var pv := Vector2(FX + 0.35, b0 + 0.7)
	var tw := Part.new()
	tw.add(prism(_pv([Vector2(-0.42, b0 + 0.5), Vector2(0.42, b0 + 0.5), Vector2(0.24, SIGHT_Y - 0.74), Vector2(-0.24, SIGHT_Y - 0.74)]), FX - 0.22, FX + 0.22,
		0.03, BLK, 1, FRONT))
	var shoe := PackedVector2Array()
	for k in 25:
		var a := deg_to_rad(lerpf(128.0, 412.0, float(k) / 24.0))
		shoe.append(Vector2(cos(a), sin(a)) * 0.82 + Vector2(0, SIGHT_Y))
	for k in 25:
		var a := deg_to_rad(lerpf(412.0, 128.0, float(k) / 24.0))
		shoe.append(Vector2(cos(a), sin(a)) * 0.62 + Vector2(0, SIGHT_Y))
	tw.add(prism(shoe, FX - 0.25, FX + 0.25, 0.03, BLK, 1, FRONT))
	tw.add(prism(_pv([Vector2(-0.14, SIGHT_Y - 0.66), Vector2(0.14, SIGHT_Y - 0.66), Vector2(0.08, SIGHT_Y + 0.08), Vector2(-0.08, SIGHT_Y + 0.08)]),
		FX - 0.1, FX + 0.1, 0.0, BLK, 1, FRONT))
	if not folded:
		# deitada, o ponto ficaria virado para cima, aparecendo na janela da holográfica
		tw.add(lathe(_pv([Vector2(FX - 0.16, 0), Vector2(FX - 0.16, 0.085), Vector2(FX - 0.1, 0.085), Vector2(FX - 0.1, 0)]), 14, GLOW)
			.xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	tw.add(pin(pv.x, pv.y, 0.26, -0.85, 0.85, STEEL))
	if folded:
		tw.xf(about_s(pv, PI * 0.5))
	p.add(tw)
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
	common.add(await upper())
	common.add(wings())
	common.add(rail(0.8, 18.6))
	common.add(frame())
	common.add(await handguard())
	common.add(grip())
	common.add(mag())
	common.add(await barrel())
	common.add(await muzzle())
	common.add(await stock())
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
	print("Micro UZI pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	quit()
