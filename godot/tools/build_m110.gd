## Monta a M110 do Deadzone: fuzil de precisão semiautomático fictício (desenho próprio, não copia arma real nem de
## jogo), feito só com código, peça por peça: caixa de cima e de baixo em cerâmica cinza-azulada com a janela de ejeção
## e o ferrolho polido, fenda do manejo na esquerda com a alavanca inclinada e caneluras dos dois lados; guarda-mão
## longo de oito faces com seis fendas inclinadas atravessando (o cano aparece por elas) e o trilho corrido em cima;
## cano canelado (seis caneluras) e freio de boca de três câmaras com a coroa dentada; punho com barriga da palma e
## apoios dos dedos; pente curto de dez tiros com friso e pé verde; coronha fixa verde-oliva com o vão triangular,
## apoio de bochecha em dois pinos, soleira de borracha e copo da bandoleira; trilho curto e copo da bandoleira embaixo
## da ponta do guarda-mão; miras próprias (alça dióptrica de anel fino escareado e massa de túnel com poste e ponto
## âmbar), que deitam quando há luneta ou holográfica.
##   godot --headless --path . -s res://tools/build_m110.gd
## Saída: assets/weapons/m110dz.res (miras em pé) e m110dz_f.res (miras deitadas, para luneta/holográfica).
## Desenho em cm: x para a frente (0 = traseira da caixa), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem no eixo do cano em x = X0.
## Cada vértice leva: COLOR.r = material, COLOR.g = quina (desgaste), COLOR.b = oclusão dos cantos.
extends SceneTree

const X0 := 20.0
const SIGHT_Y := 6.3                # linha de mira (centro do furo da alça e ponto âmbar da massa) acima do eixo do cano
const RT := 3.5                     # topo dos dentes do trilho
const OUT := "res://assets/weapons/m110dz.res"
const OUT_F := "res://assets/weapons/m110dz_f.res"
const SHADER := "res://assets/weapons/m110dz.gdshader"
const TEX_N := "res://assets/weapons/m4dz_n.png"
const TEX_V := "res://assets/weapons/m4dz_v.png"

const METAL := 0      # cerâmica cinza-azulada (caixas de cima e de baixo, guarda-mão)
const POLY := 1       # polímero verde-oliva (coronha, punho, pé do pente)
const STIPP := 2      # polímero verde-oliva áspero (lados do punho e apoio de bochecha)
const STEEL := 3      # aço fosfatizado (cano, pinos, gatilho)
const BRIGHT := 4     # aço polido (ferrolho na janela)
const RUBBER := 5     # borracha (soleira)
const GLOW := 6       # ponto âmbar da massa
const DARK := 7       # furos
const MAGS := 8       # polímero preto do pente
const BLK := 9        # alumínio anodizado preto (trilho, miras, freio, botões)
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

# ---------------- peças da M110 ----------------
## seção (x, s) do pente: frente com quinas mais redondas (rf) que as de trás (rb)
static func rr2(x0: float, x1: float, w: float, rf: float, rb: float, seg := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cs := [[x1 - rf, -w + rf, -PI * 0.5, rf], [x1 - rf, w - rf, 0.0, rf], [x0 + rb, w - rb, PI * 0.5, rb], [x0 + rb, -w + rb, PI, rb]]
	for c in cs:
		for k in seg + 1:
			var a: float = float(c[2]) + PI * 0.5 * float(k) / float(seg)
			out.append(Vector2(float(c[0]) + cos(a) * float(c[3]), float(c[1]) + sin(a) * float(c[3])))
	return out

## oito faces: retângulo (meia largura w, de y0 a y1) com as quinas chanfradas c
static func octo(w: float, y0: float, y1: float, c: float) -> PackedVector2Array:
	return _pv([Vector2(w, y0 + c), Vector2(w, y1 - c), Vector2(w - c, y1), Vector2(-w + c, y1), Vector2(-w, y1 - c), Vector2(-w, y0 + c),
		Vector2(-w + c, y0), Vector2(w - c, y0)])

const RW := 1.6                     # meia largura da caixa de cima
const UY0 := -1.5                   # fundo da caixa de cima
const UY1 := 2.5                    # topo da caixa de cima e do guarda-mão (base do trilho)
const UX1 := 22.6                   # frente da caixa de cima
const LW := 1.62                    # meia largura da caixa de baixo
const LB := -3.9                    # fundo da caixa de baixo atrás do pente
const HX0 := 22.7                   # começo do guarda-mão
const HX1 := 55.0                   # fim do guarda-mão
const HW := 2.0                     # meia largura do guarda-mão
const HY0 := -2.7                   # fundo do guarda-mão

## caixa de cima: janela de ejeção com o ferrolho polido (direita), fenda do manejo (esquerda) e caneluras dos dois
## lados (duas na frente da janela e uma atrás)
func upper() -> Part:
	var body := prism(_pv([Vector2(0.0, UY0), Vector2(UX1, UY0), Vector2(UX1, UY1), Vector2(0.5, UY1), Vector2(0.0, UY1 - 0.5)]), -RW, RW, 0.2, METAL, 2)
	var cuts := []
	cuts.append(recess(rrect(7.8, -0.55, 14.2, 1.05, 0.25, 3), RW, 0.85, STEEL, METAL, 0.06))
	cuts.append(recess(rrect(8.2, -0.25, 13.8, 0.8, 0.16, 2), 0.85, 0.62, BRIGHT, STEEL, 0.04))
	cuts.append(recess(rrect(9.0, 0.1, 10.7, 0.55, 0.1, 2), 0.62, 0.38, DARK, BRIGHT, 0.03))
	cuts.append(recess(rrect(4.0, 1.2, 18.6, 1.8, 0.22, 2), RW, RW - 0.45, DARK, METAL, 0.04).xf(mirror_s()))
	for sd in [1.0, -1.0]:
		for g in [[15.6, 21.7, 0.15], [15.6, 21.7, -0.85], [1.3, 6.6, -0.85]]:
			cuts.append(capsule(float(g[0]), float(g[1]), 0.28, float(g[2]), (RW + 0.08) * sd, METAL, 4))
	return await csg([body], cuts, "caixa de cima")

## caixa de baixo: poço do pente com a boca alargada e o guarda-mato
func lower() -> Part:
	var pts := _pv([Vector2(-0.2, UY0 + 0.05), Vector2(22.4, UY0 + 0.05), Vector2(22.95, -2.3), Vector2(22.95, -6.3), Vector2(23.25, -7.15),
		Vector2(13.05, -7.15), Vector2(13.35, -6.3), Vector2(13.35, LB), Vector2(0.2, LB), Vector2(-0.4, -3.4), Vector2(-0.4, -2.0)])
	var body := prism(fillet(pts, 0.3, 2), -LW, LW, 0.2, METAL, 2)
	var cuts := [prism(rrect(14.55, -1.2, 21.75, 1.2, 0.35, 3), -7.8, -2.2, 0.0, DARK, 1, TOP)]
	# painel rebaixado dos dois lados do poço do pente
	for sd in [1.0, -1.0]:
		var r := recess(rrect(14.7, -6.45, 21.6, -3.15, 0.45, 3), LW, LW - 0.12, METAL, METAL, 0.05)
		cuts.append(r.xf(mirror_s()) if sd < 0.0 else r)
	var p := await csg([body], cuts, "caixa de baixo")
	var go := prism(fillet(_pv([Vector2(5.2, LB + 0.1), Vector2(13.5, LB + 0.1), Vector2(13.5, -5.9), Vector2(12.7, -6.5), Vector2(6.4, -6.5),
		Vector2(5.2, -5.4)]), 0.35, 2), -0.62, 0.62, 0.15, METAL, 2)
	var gi := prism(fillet(_pv([Vector2(6.0, LB - 0.15), Vector2(12.85, LB - 0.15), Vector2(12.85, -5.75), Vector2(12.45, -5.95), Vector2(6.7, -5.95),
		Vector2(6.0, -5.3)]), 0.25, 2), -1.0, 1.0, 0.0, METAL)
	p.add(await csg([go], [gi], "guarda-mato"))
	return p

## guarda-mão longo de oito faces, oco, com seis fendas inclinadas atravessando os dois lados (o cano aparece por elas)
func handguard() -> Part:
	var body := prism(octo(HW, HY0, UY1, 0.75), HX0, HX1, 0.18, METAL, 2, FRONT)
	var cuts := []
	cuts.append(lathe(_pv([Vector2(HX0 - 0.5, 0), Vector2(HX0 - 0.5, 1.7), Vector2(HX1 - 0.7, 1.7), Vector2(HX1 - 0.7, 0)]), 24, BLK))
	cuts.append(lathe(_pv([Vector2(HX1 - 0.9, 0), Vector2(HX1 - 0.9, 1.3), Vector2(HX1 + 0.5, 1.3), Vector2(HX1 + 0.5, 0)]), 24, BLK))
	for k in 6:
		var xa := 25.6 + 3.7 * float(k)
		var sl := _pv([Vector2(xa, -1.45), Vector2(xa + 1.25, -1.45), Vector2(xa + 2.35, 1.3), Vector2(xa + 1.1, 1.3)])
		cuts.append(prism(fillet(sl, 0.3, 3), -3.0, 3.0, 0.0, METAL))
	var p := await csg([body], cuts, "guarda-mão")
	# trilho curto embaixo na frente (bipé ou punho) e o copo da bandoleira dos dois lados
	p.add(rail(45.6, 54.4).xf(Transform3D(Basis.from_scale(Vector3(1, -1, 1)), Vector3(0, HY0 + 0.03 + (2.84 + RT - 3.87), 0))))
	p.add(qd_cup(51.8, -0.9, HW))
	return p

## trilho por cima da caixa e do guarda-mão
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

## cano (aço fosfatizado): liso dentro do guarda-mão, com seis caneluras na parte de fora e o colar antes do freio
func barrel() -> Part:
	var p := lathe(_pv([Vector2(21.5, 0), Vector2(21.5, 1.05), Vector2(55.6, 1.05), Vector2(55.6, 0)]), 22, STEEL)
	var sec := PackedVector2Array()
	var n := 72
	for k in n:
		var a := TAU * float(k) / float(n)
		var f := smoothstep(0.3, 0.9, cos(6.0 * a))
		sec.append(Vector2(cos(a), sin(a)) * (1.3 - 0.2 * f))
	p.add(prism(sec, 55.3, 70.4, 0.0, STEEL, 1, FRONT))
	p.add(lathe(_pv([Vector2(70.2, 0), Vector2(70.2, 1.3), Vector2(71.8, 1.3), Vector2(72.15, 1.15), Vector2(72.15, 0)]), 28, STEEL,
		[false, false, true, false]))
	return p

## freio de boca de três câmaras (alumínio preto): três janelas de cada lado, dois furos em cima e a coroa com quatro
## dentes na frente
const MZ0 := 72.0
const MZ1 := 78.2
func muzzle() -> Part:
	var body := lathe(_pv([Vector2(MZ0, 0), Vector2(MZ0, 1.3), Vector2(MZ0 + 0.25, 1.48), Vector2(MZ1 - 0.4, 1.48), Vector2(MZ1, 1.15), Vector2(MZ1, 0)]),
		28, BLK, [false, true, false, true, false])
	var cuts := []
	cuts.append(lathe(_pv([Vector2(MZ0 - 1.0, 0), Vector2(MZ0 - 1.0, 0.55), Vector2(MZ1 + 1.0, 0.55), Vector2(MZ1 + 1.0, 0)]), 20, DARK))
	for pr in [[MZ0 + 0.75, MZ0 + 2.05], [MZ0 + 2.6, MZ0 + 3.9], [MZ0 + 4.45, MZ0 + 5.4]]:
		cuts.append(prism(rrect(float(pr[0]), -0.85, float(pr[1]), 0.85, 0.32, 3), -3.0, 3.0, 0.0, BLK))
	for xh in [MZ0 + 1.4, MZ0 + 3.25]:
		cuts.append(vcyl(xh, 0.0, 0.0, 2.0, 0.3, DARK, 14))
	for k in 4:
		var a := PI * 0.25 + PI * 0.5 * float(k)
		var d := Vector2(cos(a), sin(a))
		var t := Vector2(-d.y, d.x)
		cuts.append(prism(_pv([d * 0.95 - t * 0.3, d * 1.9 - t * 0.3, d * 1.9 + t * 0.3, d * 0.95 + t * 0.3]), MZ1 - 0.6, MZ1 + 0.6, 0.0, BLK, 1, FRONT))
	return await csg([body], cuts, "freio")

## punho: frente com dois apoios entre os dedos, barriga da palma atrás e pé alargado
const GY0 := -3.6                   # topo do punho (dentro da caixa de baixo)
const GY1 := -12.3                  # fundo
const GTAN := 0.3                   # inclinação do punho (17 graus)
static func _xf(y: float) -> float:
	return 4.55 + (y - LB) * GTAN

static func _gf(y: float) -> float:
	var x := _xf(y) + 0.1 * exp(-pow((y + 8.6) / 2.4, 2.0))
	for yb in [-7.6, -9.7]:
		x += 0.18 * exp(-pow((y - float(yb)) / 0.45, 2.0))
	return x + smoothstep(-11.6, -12.2, y) * 0.22

static func _gb(y: float) -> float:
	var x := _xf(y) - 4.3
	x -= 0.9 * smoothstep(LB - 1.6, LB - 0.1, y)
	x -= 0.3 * exp(-pow((y + 8.0) / 2.0, 2.0))
	return x - smoothstep(-11.6, -12.2, y) * 0.22

static func _gw(y: float) -> float:
	return 1.42 + 0.1 * exp(-pow((y + 8.0) / 2.5, 2.0)) + smoothstep(-11.6, -12.2, y) * 0.12

func grip() -> Part:
	var ys := []
	var y := GY0
	while y > GY1 + 0.05:
		ys.append(y)
		y -= 0.25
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
		if c.y < -4.8 and c.y > -11.6 and absf(nn.z) > 0.55:
			return STIPP
		return POLY
	return ring_loft(secs, ys, gm, POLY)

## pente curto de dez tiros (polímero preto) com dois frisos de cada lado e o pé verde com o lábio da frente
const MD := 3.35                    # meia profundidade (frente-trás)
const MW := 1.08                    # meia largura
const MXC := 18.15                  # centro
const MY0 := -2.4
const MY1 := -11.6
func mag() -> Part:
	var allm := func(_c: Vector3, _n: Vector3) -> int:
		return MAGS
	var ys := [MY0, MY1]
	var secs := []
	for y in ys:
		secs.append(rr2(MXC - MD, MXC + MD, MW, 0.6, 0.35))
	var p := ring_loft(secs, ys, allm, MAGS)
	var pys := [MY1 + 0.1, MY1 - 0.05, MY1 - 0.85, MY1 - 1.0]
	var po := [0.0, 0.18, 0.18, 0.0]
	var psecs := []
	for i in 4:
		var d: float = po[i]
		psecs.append(rr2(MXC - MD - d, MXC + MD + 0.45 + d, MW + d, 0.75, 0.4))
	var polym := func(_c: Vector3, _n: Vector3) -> int:
		return POLY
	p.add(ring_loft(psecs, pys, polym, POLY))
	for sd in [1.0, -1.0]:
		for yr in [-8.7, -10.1]:
			p.add(capsule3(Vector3(MXC - MD + 0.7, yr, (MW - 0.03) * sd), Vector3(MXC + MD - 0.8, yr, (MW - 0.03) * sd), 0.14, MAGS, 4))
	return p

## coronha fixa (polímero verde-oliva): vão embaixo, fenda de alívio em cima, pé reto atrás (apoio no saco de areia),
## apoio de bochecha em dois pinos com o botão da trava na esquerda, espaçador e soleira de borracha atrás, copo da
## bandoleira e o anel da trava na frente
const SBX := -24.5                  # traseira da coronha (antes da soleira)
func stock() -> Part:
	var p := Part.new()
	p.add(lathe(_pv([Vector2(-1.4, 0), Vector2(-1.4, 1.45), Vector2(-1.2, 1.62), Vector2(0.05, 1.62), Vector2(0.05, 0)]), 24, BLK,
		[false, true, false, false]))
	var outer := _pv([Vector2(-1.2, 2.0), Vector2(-5.0, 3.2), Vector2(SBX + 3.2, 3.2), Vector2(SBX + 2.7, 3.6), Vector2(SBX + 0.4, 3.6), Vector2(SBX, 3.1),
		Vector2(SBX, -10.9), Vector2(SBX + 0.6, -11.6), Vector2(SBX + 6.0, -11.6), Vector2(SBX + 7.0, -10.9), Vector2(-5.6, -3.4), Vector2(-2.8, -2.5),
		Vector2(-1.2, -1.9)])
	var body := prism(fillet(outer, 0.4, 3), -1.55, 1.55, 0.35, POLY, 3)
	var cuts := []
	cuts.append(prism(fillet(_pv([Vector2(-6.2, -1.8), Vector2(SBX + 4.4, -1.8), Vector2(SBX + 4.4, -9.7), Vector2(SBX + 5.5, -9.7)]), 1.0, 4), -3.0, 3.0, 0.0, POLY))
	cuts.append(prism(rrect(-18.0, -0.1, -8.4, 1.5, 0.8, 4), -3.0, 3.0, 0.0, POLY))
	p.add(await csg([body], cuts, "coronha"))
	p.add(prism(fillet(_pv([Vector2(-7.8, 3.42), Vector2(-19.0, 3.42), Vector2(-19.0, 4.35), Vector2(-17.8, 4.85), Vector2(-9.4, 4.85), Vector2(-7.8, 4.2)]), 0.6, 3),
		-1.48, 1.48, 0.3, STIPP, 3))
	for xr in [-10.0, -16.6]:
		p.add(vcyl(xr, 0.0, 3.0, 3.6, 0.42, STEEL))
	var knob := lathe(_pv([Vector2(1.45, 0), Vector2(1.45, 0.5), Vector2(1.9, 0.5), Vector2(2.05, 0.38), Vector2(2.05, 0)]), 14, BLK, [false, false, true, false])
	p.add(knob.xf(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(-13.3, 2.4, 0))).xf(mirror_s()))
	p.add(prism(_pv([Vector2(SBX + 0.2, 3.5), Vector2(SBX - 0.2, 3.5), Vector2(SBX - 0.2, -11.45), Vector2(SBX + 0.2, -11.45)]), -1.6, 1.6, 0.06, BLK, 1))
	p.add(prism(fillet(_pv([Vector2(SBX - 0.15, 3.55), Vector2(SBX - 1.4, 3.7), Vector2(SBX - 1.55, -11.3), Vector2(SBX - 1.0, -11.75), Vector2(SBX - 0.15, -11.6)]),
		0.35, 2), -1.68, 1.68, 0.2, RUBBER, 2))
	p.add(qd_cup(SBX + 2.6, 0.6, 1.55))
	return p

## seletor e retém do ferrolho na esquerda, trava do pente na direita, pinos, gatilho de face reta, alavanca do manejo
## na esquerda e o eixo da tampa da janela
func controls() -> Part:
	var p := Part.new()
	p.add(pin(2.4, -2.65, 0.42, -LW - 0.2, LW + 0.15, BLK, 18))
	p.add(prism(fillet(_pv([Vector2(2.15, -2.35), Vector2(2.6, -3.0), Vector2(4.65, -3.25), Vector2(4.8, -2.95)]), 0.14, 1), -LW - 0.36, -LW - 0.2, 0.04, BLK, 1))
	p.add(pin(13.95, -3.05, 0.36, LW - 0.3, LW + 0.26, BLK, 16))
	p.add(prism(fillet(_pv([Vector2(12.9, -1.85), Vector2(13.9, -1.85), Vector2(13.9, -3.0), Vector2(13.3, -3.3)]), 0.15, 1), -LW - 0.26, -LW + 0.2, 0.05, BLK, 1))
	for pp in [[1.0, -2.5, 0.2], [22.0, -2.3, 0.2], [9.9, -2.95, 0.16], [6.6, -2.85, 0.16]]:
		p.add(pin(float(pp[0]), float(pp[1]), float(pp[2]), -LW - 0.06, LW + 0.06, STEEL, 12))
	p.add(prism(_pv([Vector2(9.65, LB + 0.2), Vector2(10.2, LB + 0.2), Vector2(10.05, -4.6), Vector2(9.95, -5.3), Vector2(9.6, -5.55), Vector2(9.48, -5.35),
		Vector2(9.6, -4.7)]), -0.22, 0.22, 0.04, STEEL, 1))
	var kn := lathe(_pv([Vector2(RW - 0.5, 0), Vector2(RW - 0.5, 0.26), Vector2(RW + 0.35, 0.26), Vector2(RW + 0.45, 0.42), Vector2(RW + 1.0, 0.46),
		Vector2(RW + 1.12, 0.36), Vector2(RW + 1.12, 0)]), 16, BLK, [false, false, true, false, true, false])
	kn.xf(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(18.0, 1.5, 0)))
	p.add(kn.xf(mirror_s()))
	p.add(capsule(7.5, 14.5, 0.13, -0.85, RW + 0.04, STEEL, 3))
	return p

## alça dióptrica: base presa no trilho; anel fino com a borda escareada do lado do olho, numa haste estreita (rebate
## para a frente)
const RX := 2.3
func rear_sight(folded: bool) -> Part:
	var b0 := RT - 0.05
	var p := prism(_pv([Vector2(0.7, b0), Vector2(4.1, b0), Vector2(4.1, b0 + 0.5), Vector2(3.75, b0 + 0.85), Vector2(1.05, b0 + 0.85),
		Vector2(0.7, b0 + 0.5)]), -1.2, 1.2, 0.1, BLK, 1)
	p.add(pin(3.4, b0 + 0.42, 0.36, -1.6, -1.2, STEEL))
	var pv := Vector2(RX, b0 + 0.68)
	var tw := Part.new()
	tw.add(prism(_pv([Vector2(-0.5, b0 + 0.5), Vector2(0.5, b0 + 0.5), Vector2(0.21, SIGHT_Y - 0.47), Vector2(-0.21, SIGHT_Y - 0.47)]), RX - 0.18, RX + 0.16,
		0.03, BLK, 1, FRONT))
	var ring := lathe(_pv([Vector2(RX - 0.2, 0.45), Vector2(RX - 0.2, 0.54), Vector2(RX + 0.18, 0.54), Vector2(RX + 0.18, 0.4), Vector2(RX - 0.04, 0.4)]),
		32, BLK, [], true)
	tw.add(ring.xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	tw.add(pin(pv.x, pv.y, 0.24, -1.35, 1.35, STEEL))
	if folded:
		tw.xf(about_s(pv, -PI * 0.5))
	p.add(tw)
	return p

## massa de túnel: base no trilho da frente do guarda-mão; anel curto com o poste fino dentro e o ponto âmbar na ponta,
## numa lâmina (rebate para trás)
const FXS := 52.9
func front_sight(folded: bool) -> Part:
	var b0 := RT - 0.05
	var p := prism(_pv([Vector2(51.4, b0), Vector2(54.3, b0), Vector2(54.3, b0 + 0.5), Vector2(53.95, b0 + 0.85), Vector2(51.75, b0 + 0.85),
		Vector2(51.4, b0 + 0.5)]), -1.2, 1.2, 0.1, BLK, 1)
	p.add(pin(52.1, b0 + 0.42, 0.33, -1.6, -1.2, STEEL))
	var pv := Vector2(FXS + 0.35, b0 + 0.68)
	var tw := Part.new()
	tw.add(prism(_pv([Vector2(-0.48, b0 + 0.45), Vector2(0.48, b0 + 0.45), Vector2(0.32, SIGHT_Y - 0.8), Vector2(-0.32, SIGHT_Y - 0.8)]), FXS - 0.25, FXS + 0.25,
		0.03, BLK, 1, FRONT))
	tw.add(lathe(_pv([Vector2(FXS - 0.6, 0.8), Vector2(FXS - 0.6, 1.0), Vector2(FXS + 0.6, 1.0), Vector2(FXS + 0.6, 0.8)]), 32, BLK, [],
		true).xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	tw.add(prism(_pv([Vector2(-0.16, SIGHT_Y - 0.85), Vector2(0.16, SIGHT_Y - 0.85), Vector2(0.075, SIGHT_Y + 0.02), Vector2(-0.075, SIGHT_Y + 0.02)]),
		FXS - 0.08, FXS + 0.08, 0.0, BLK, 1, FRONT))
	if not folded:
		# deitada, o ponto ficaria virado para cima, aparecendo na janela da holográfica
		tw.add(lathe(_pv([Vector2(FXS - 0.16, 0), Vector2(FXS - 0.16, 0.17), Vector2(FXS - 0.08, 0.17), Vector2(FXS - 0.08, 0)]), 16, GLOW)
			.xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	tw.add(pin(pv.x, pv.y, 0.24, -0.8, 0.8, STEEL))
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
	common.add(await lower())
	common.add(await handguard())
	common.add(rail(0.3, 54.6))
	common.add(barrel())
	common.add(await muzzle())
	common.add(grip())
	common.add(mag())
	common.add(await stock())
	common.add(controls())
	print("peças prontas em ", Time.get_ticks_msec() - t0, " ms")
	var up := Part.new()
	up.add(common)
	up.add(await rear_sight(false))
	up.add(await front_sight(false))
	# com luneta/holográfica: as duas miras deitam
	var fo := Part.new()
	fo.add(common)
	fo.add(await rear_sight(true))
	fo.add(await front_sight(true))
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
	print("M110 pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	quit()
