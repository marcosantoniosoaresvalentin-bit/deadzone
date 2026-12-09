## Monta a mira holográfica 1x do Deadzone: desenho próprio (não copia mira real nem de jogo), feito só com código, no
## jeito das holográficas de verdade: corpo de alumínio anodizado preto com os cantos arredondados, capô em volta da
## janela retangular (vidro de trás e a placa do holograma na frente, um pouco inclinada), pilha atravessada na frente com
## a tampa serrilhada na direita, dois botões de borracha atrás (sobe e desce o brilho), janelinha do sensor de luz,
## trava no trilho com as duas garras, porca serrilhada na direita e o parafuso sextavado na esquerda.
## O retículo (anel com ponto) é desenhado no infinito pelo shader assets/items/holo_reticulo.gdshader.
##   godot --headless --path . -s res://tools/build_holo.gd [-- --no-ao] [--out=caminho.res]
## Saída: assets/items/holodz.res (corpo, vidros e retículo). Metas para a mira: "eye_y" = altura do centro da janela
## acima do trilho e "eye_z" = olho atrás da origem (m).
## Desenho em cm: x para a frente (0 = traseira do corpo), y para cima (0 = topo do trilho), s para a direita.
## Modelo: metros, frente para -Z, origem no topo do trilho, no meio da trava (x = X0).
## Cada vértice leva: COLOR.r = material, COLOR.g = quina (desgaste), COLOR.b = oclusão dos cantos.
extends SceneTree

const X0 := 5.0
const OUT := "res://assets/items/holodz.res"         # --out=caminho salva em outro lugar (para comparar)
const SHADER := "res://assets/weapons/m110dz.gdshader"      # mesmo material das armas novas (já montado no celular)
const TEX_N := "res://assets/weapons/m4dz_n.png"
const TEX_V := "res://assets/weapons/m4dz_v.png"
const SH_VIDRO := "res://assets/items/holo_vidro.gdshader"
const SH_RETICULO := "res://assets/items/holo_reticulo.gdshader"

const METAL := 0
const POLY := 1
const STIPP := 2
const STEEL := 3      # aço (parafusos)
const BRIGHT := 4
const RUBBER := 5     # borracha (botões)
const GLOW := 6
const DARK := 7       # furos, fenda, lente do sensor
const MAGS := 8       # polímero preto (setas dos botões)
const BLK := 9        # alumínio anodizado preto (corpo, capô, trava)
const E := 16
const WEAR := 0.35    # quina gasta bem de leve (peça pequena: com o desgaste cheio parecia camuflado)
const UVS := 32.0     # detalhe da textura mais miúdo que nas armas (repete a cada ~3 cm): peça pequena vista de perto

enum {SIDE, TOP, FRONT, LOCAL}

var no_ao := false
var out_path := OUT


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
func tube(outer: Array, inner: Array, xs: Array, mat: int, edges := [], inner_mat := -1) -> Part:
	var im := mat if inner_mat < 0 else inner_mat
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
			part.tri(i0[j], i1[j2], i1[j], im)
			part.tri(i0[j], i0[j2], i1[j2], im)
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

# ---------------- holográfica: medidas (cm) ----------------
const L := 9.4                      # comprimento do corpo
const BW := 1.85                    # meia largura do corpo
const BY0 := 0.3                    # fundo do corpo (em cima da base da trava)
const BY1 := 1.95                   # topo do corpo
const HX0 := 0.1                    # traseira do capô
const HX1 := 4.2                    # frente do capô
const HW := 1.95                    # meia largura do capô por fora
const HY0 := 1.6                    # fundo do capô (entra no corpo)
const HY1 := 4.98                   # topo do capô
const IW := 1.64                    # meia largura da janela
const IY0 := 2.14                   # fundo da janela
const IY1 := 4.62                   # topo da janela
const CX0 := 2.5                    # trava no trilho: começo e fim
const CX1 := 7.5
const CY0 := -0.95                  # fundo das garras
const BATX := 7.7                   # pilha atravessada: centro
const BATY := 1.12
const NUTX := 5.0                   # parafuso da trava
const NUTY := -0.45
const RET_X := 2.1                  # placa do retículo (dentro do capô)
const GL_R := 0.62                  # vidro de trás
const GL_F := 3.84                  # placa do holograma (frente)
const WY := (IY0 + IY1) * 0.5       # centro da janela (altura do olho)
const FLARE_O := 0.06               # o capô abre para a frente: por fora 6 %
const FLARE_I := 0.12               # e a janela 12 % (na mira o túnel por dentro quase não aparece)
const EYE_BACK := 11.0              # olho atrás da janela na mira (cm)

## retângulo de cantos redondos (s, y) com raio de baixo rb e de cima rt; sempre 4 * (seg + 1) pontos, anti-horário
static func rr4(s0: float, y0: float, s1: float, y1: float, rb: float, rt: float, seg := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cs := [[s1 - rb, y0 + rb, -PI * 0.5, rb], [s1 - rt, y1 - rt, 0.0, rt], [s0 + rt, y1 - rt, PI * 0.5, rt], [s0 + rb, y0 + rb, PI, rb]]
	for c in cs:
		for k in seg + 1:
			var a: float = float(c[2]) + PI * 0.5 * float(k) / float(seg)
			out.append(Vector2(float(c[0]) + cos(a) * float(c[3]), float(c[1]) + sin(a) * float(c[3])))
	return out

## serrilhado: n dentes de profundidade d em volta de (cx, cy)
static func gear(cx: float, cy: float, r: float, n: int, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in n * 4:
		var a := TAU * float(k) / float(n * 4)
		var rr := r if (k % 4 == 0 or k % 4 == 1) else r - d
		out.append(Vector2(cx + cos(a) * rr, cy + sin(a) * rr))
	return out

## corpo: bloco de cantos redondos, frente chanfrada
func body() -> Part:
	var prof := fillet(_pv([Vector2(0.0, BY0), Vector2(L, BY0), Vector2(L, 1.25), Vector2(L - 0.7, BY1), Vector2(0.0, BY1)]), 0.22, 3)
	return prism(prof, -BW, BW, 0.2, BLK, 2, SIDE)

## quanto o capô já abriu no x (1 atrás)
static func hood_f(x: float, k: float) -> float:
	return 1.0 + k * (x - HX0) / (HX1 - HX0)

## perfil (s, y) aberto f vezes em volta do centro da janela
static func _flare(poly: PackedVector2Array, f: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in poly:
		out.append(Vector2(q.x * f, WY + (q.y - WY) * f))
	return out

## capô: tubo em volta da janela, abrindo um pouco para a frente, com as bordas da frente e de trás chanfradas (ali o
## anodizado gasta); por dentro é preto fosco
func hood() -> Part:
	var xs := [HX0, HX0 + 0.16, HX1 - 0.24, HX1]
	var outer := []
	var inner := []
	for i in xs.size():
		var x: float = xs[i]
		var edge := i == 0 or i == xs.size() - 1
		var co := 0.1 if edge else 0.0
		var ci := 0.09 if edge else 0.0
		outer.append(_flare(rr4(-HW + co, HY0, HW - co, HY1 - co, 0.2, 0.72 - co * 0.5, 4), hood_f(x, FLARE_O)))
		inner.append(_flare(rr4(-IW - ci, IY0 - ci, IW + ci, IY1 + ci, 0.4 + ci, 0.4 + ci, 4), hood_f(x, FLARE_I)))
	return tube(outer, inner, xs, BLK, [true, false, true], MAGS)

## trava no trilho: base, duas garras, porca serrilhada (direita) e cabeça sextavada do parafuso (esquerda)
func mount() -> Part:
	var p := Part.new()
	p.add(prism(rrect(CX0, -0.02, CX1, BY0 + 0.12, 0.12, 2), -1.5, 1.5, 0.1, BLK, 1, SIDE))
	var jaw := _pv([Vector2(0.98, 0.02), Vector2(1.56, 0.02), Vector2(1.56, CY0 + 0.2), Vector2(1.36, CY0), Vector2(0.98, CY0)])
	p.add(prism(jaw, CX0 + 0.25, CX1 - 0.25, 0.07, BLK, 1, FRONT))
	p.add(prism(jaw, CX0 + 0.25, CX1 - 0.25, 0.07, BLK, 1, FRONT).xf(mirror_s()))
	p.add(prism(gear(NUTX, NUTY, 0.62, 22, 0.05), 1.54, 2.1, 0.0, BLK, 1, SIDE))
	p.add(slathe(_pv([Vector2(2.08, 0.0), Vector2(2.08, 0.46), Vector2(2.18, 0.38), Vector2(2.18, 0.0)]), 22, BLK, NUTX, NUTY, [false, true, false]))
	p.add(screw(Vector3(NUTX, NUTY, -1.54), Vector3(NUTX, NUTY, -1.84), 0.34, STEEL, 6))
	return p

## botões de borracha atrás, embaixo da janela: o da direita sobe o brilho, o da esquerda desce (setas em relevo)
func controls() -> Part:
	var p := Part.new()
	for sd in [-1.0, 1.0]:
		var cx: float = sd * 0.68
		var cy := 1.1
		p.add(prism(rrect(cx - 0.42, cy - 0.27, cx + 0.42, cy + 0.27, 0.16, 3), -0.12, 0.06, 0.05, RUBBER, 2, FRONT))
		var up: bool = sd > 0.0
		var yb := cy + (-0.08 if up else 0.08)
		var yt := cy + (0.1 if up else -0.1)
		p.add(prism(_pv([Vector2(cx - 0.15, yb), Vector2(cx + 0.15, yb), Vector2(cx, yt)]), -0.16, -0.1, 0.0, MAGS, 1, FRONT))
	return p

## pilha atravessada na frente: tampa serrilhada na direita (com a fenda da moeda) e a tampa lisa na esquerda
func battery() -> Part:
	var p := Part.new()
	p.add(prism(gear(BATX, BATY, 0.8, 26, 0.045), BW - 0.05, BW + 0.36, 0.0, BLK, 1, SIDE))
	p.add(slathe(_pv([Vector2(BW + 0.34, 0.0), Vector2(BW + 0.34, 0.7), Vector2(BW + 0.44, 0.62), Vector2(BW + 0.44, 0.0)]), 26, BLK, BATX, BATY, [false, true, false]))
	p.add(prism(rrect(BATX - 0.34, BATY - 0.045, BATX + 0.34, BATY + 0.045, 0.03, 1), BW + 0.425, BW + 0.447, 0.0, DARK, 1, SIDE))
	p.add(slathe(_pv([Vector2(-BW - 0.07, 0.0), Vector2(-BW - 0.07, 0.74), Vector2(-BW + 0.02, 0.82), Vector2(-BW + 0.02, 0.0)]), 26, BLK, BATX, BATY, [false, true, false]))
	return p

## parafusos do capô e do corpo
func screws() -> Part:
	var p := Part.new()
	for sd in [-1.0, 1.0]:
		for x in [0.75, 3.5]:
			var f := hood_f(x, FLARE_O)
			var y := WY + (4.3 - WY) * f
			p.add(screw(Vector3(x, y, sd * (HW * f - 0.02)), Vector3(x, y, sd * (HW * f + 0.06)), 0.15, STEEL, 10))
		for x in [1.2, 6.2]:
			p.add(screw(Vector3(x, 1.3, sd * (BW - 0.02)), Vector3(x, 1.3, sd * (BW + 0.05)), 0.13, STEEL, 10))
	return p

## janelinha do sensor de luz em cima do corpo, na frente do capô
func sensor() -> Part:
	var p := Part.new()
	p.add(vcyl(5.35, -1.0, BY1 - 0.06, BY1 + 0.03, 0.27, STEEL, 18))
	p.add(vcyl(5.35, -1.0, BY1 - 0.06, BY1 + 0.05, 0.19, DARK, 18))
	return p

# ---------------- vidros e retículo (superfícies próprias) ----------------
## vidro: placa no x = xc cobrindo a janela (entra nas paredes do capô), inclinada (topo para a frente)
func glass_pane(st: SurfaceTool, xc: float, tilt_deg: float, th: float) -> void:
	var yc := WY
	var fl := hood_f(xc, FLARE_I)
	var hy := (IY1 - IY0) * 0.5 * fl + 0.1
	var hs := IW * fl + 0.1
	var T := Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(-tilt_deg)), Vector3(xc, yc, 0))
	var c := []
	for dx in [-th * 0.5, th * 0.5]:
		for dy in [-hy, hy]:
			for ds in [-hs, hs]:
				c.append(model(T * Vector3(dx, dy, ds)))
	var ctr := model(Vector3(xc, yc, 0))
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		var q := [c[f[0]], c[f[1]], c[f[2]], c[f[3]]]
		var n: Vector3 = ((q[1] as Vector3) - (q[0] as Vector3)).cross((q[2] as Vector3) - (q[0] as Vector3)).normalized()
		var mid: Vector3 = ((q[0] as Vector3) + (q[2] as Vector3)) * 0.5
		if n.dot(mid - ctr) < 0.0:
			n = -n
			q.reverse()
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n)
			st.add_vertex(q[k])

## placa do retículo: quadrado na janela, no meio do capô
func reticle_quad(st: SurfaceTool) -> void:
	var f := hood_f(RET_X, FLARE_I)
	var h := (IY1 - IY0) * 0.5 * f + 0.05
	var w := IW * f + 0.05
	var a := model(Vector3(RET_X, WY - h, -w))
	var b := model(Vector3(RET_X, WY - h, w))
	var c := model(Vector3(RET_X, WY + h, w))
	var d := model(Vector3(RET_X, WY + h, -w))
	for v in [a, c, b, a, d, c]:
		st.set_normal(Vector3(0, 0, 1))
		st.add_vertex(v)

func material() -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(SHADER)
	sm.set_shader_parameter("tex_n", load(TEX_N))
	sm.set_shader_parameter("tex_v", load(TEX_V))
	return sm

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
			st.set_color(Color(float(code & 15) / 15.0, WEAR if (code & E) != 0 else 0.0, AO[c], 1.0))
			st.set_normal(N[c])
			st.set_uv(uv * UVS)
			st.add_vertex(q3)
	st.index()
	st.generate_tangents()
	var am := st.commit()
	am.surface_set_material(0, mat)
	print("  triângulos: ", used)
	return am

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--no-ao":
			no_ao = true
		if a.begins_with("--out="):
			out_path = a.substr(6)
	_run()

func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var p := Part.new()
	p.add(body())
	p.add(hood())
	p.add(mount())
	p.add(controls())
	p.add(battery())
	p.add(screws())
	p.add(sensor())
	var am: ArrayMesh = await finish(p, material())
	var sg := SurfaceTool.new()
	sg.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass_pane(sg, GL_R, 0.0, 0.1)
	glass_pane(sg, GL_F, 9.0, 0.12)
	sg.commit(am)
	var gm := ShaderMaterial.new()
	gm.shader = load(SH_VIDRO)
	am.surface_set_material(am.get_surface_count() - 1, gm)
	var sr := SurfaceTool.new()
	sr.begin(Mesh.PRIMITIVE_TRIANGLES)
	reticle_quad(sr)
	sr.commit(am)
	var rm := ShaderMaterial.new()
	rm.shader = load(SH_RETICULO)
	rm.render_priority = 1
	am.surface_set_material(am.get_surface_count() - 1, rm)
	am.set_meta("eye_y", WY / 100.0)
	am.set_meta("eye_z", (X0 - HX0 + EYE_BACK) / 100.0)
	ResourceSaver.save(am, out_path, ResourceSaver.FLAG_COMPRESS)
	print("HOLO pronta: ", am.get_aabb(), " superfícies ", am.get_surface_count(), " em ", Time.get_ticks_msec() - t0, " ms")
	quit()
