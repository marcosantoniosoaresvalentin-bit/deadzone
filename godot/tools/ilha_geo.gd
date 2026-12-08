## Ferramenta (não vai para o jogo em si): monta as malhas da ilha de espera juntando as peças por
## REGIÃO e por MATERIAL (cada região vira um nó; cada material, uma parte dele = poucas chamadas de
## desenho, e a câmera descarta a região que não vê). Toda peça já sai com normal, tangente (para o relevo
## das texturas), UV em metros dividido pelo tamanho da textura e cor do vértice (tinge a textura).
## Godot: a face da frente é a que tem os vértices no sentido horário (vista de fora).
extends RefCounted

class Grp:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

var G := {}              # "região/material" -> Grp
var reg := "geral"       # região atual

func grp(mat: String) -> Grp:
	var k := reg + "/" + mat
	if not G.has(k):
		G[k] = Grp.new()
	return G[k]

## um vértice; w = sinal da binormal (Godot: binormal = cross(n, t) * w e o verde da textura de relevo
## aponta para o "v diminuindo", isto é, para cima na imagem)
func vtx(g: Grp, p: Vector3, n: Vector3, t: Vector3, uv: Vector2, c: Color, w := 1.0) -> int:
	var k := g.v.size()
	g.v.append(p)
	g.n.append(n)
	g.t.append(t.x)
	g.t.append(t.y)
	g.t.append(t.z)
	g.t.append(w)
	g.uv.append(uv)
	g.c.append(c)
	return k

## triângulo com a frente para o lado das normais dos vértices
func tri(g: Grp, a: int, b: int, c: int) -> void:
	var fn := (g.v[b] - g.v[a]).cross(g.v[c] - g.v[a])
	if fn.dot(g.n[a] + g.n[b] + g.n[c]) > 0.0:
		g.i.append(a)
		g.i.append(c)
		g.i.append(b)
	else:
		g.i.append(a)
		g.i.append(b)
		g.i.append(c)

func quad(g: Grp, a: int, b: int, c: int, d: int) -> void:
	tri(g, a, b, c)
	tri(g, a, c, d)

# ---------------- caixa ----------------
const FACES := [
	[Vector3(1, 0, 0), Vector3(0, 0, -1)], [Vector3(-1, 0, 0), Vector3(0, 0, 1)],
	[Vector3(0, 0, 1), Vector3(1, 0, 0)], [Vector3(0, 0, -1), Vector3(-1, 0, 0)],
	[Vector3(0, 1, 0), Vector3(1, 0, 0)], [Vector3(0, -1, 0), Vector3(1, 0, 0)]]
const F_PX := 1
const F_NX := 2
const F_PZ := 4
const F_NZ := 8
const F_PY := 16
const F_NY := 32

## caixa centrada em xf (sem escala no xf). opts: skip (bits F_*), rot (textura girada 90°),
## wuv (UV pelo mundo: peças vizinhas continuam a textura), off (deslocamento do UV), cols (cor por face)
func box(mat: String, xf: Transform3D, size: Vector3, col := Color.WHITE, tile := Vector2.ONE, opts := {}) -> void:
	var g := grp(mat)
	var h := size * 0.5
	var skip: int = opts.get("skip", 0)
	var rot: bool = opts.get("rot", false)
	var wuv: bool = opts.get("wuv", false)
	var off: Vector2 = opts.get("off", Vector2.ZERO)
	var cols: Array = opts.get("cols", [])
	for f in 6:
		if skip & (1 << f):
			continue
		var n: Vector3 = FACES[f][0]
		var t: Vector3 = FACES[f][1]
		if rot:
			t = n.cross(t)
		var b := n.cross(t)
		var hn := absf(n.dot(h))
		var ht := absf(t.dot(h))
		var hb := absf(b.dot(h))
		var c := n * hn
		var P := [c - t * ht + b * hb, c + t * ht + b * hb, c + t * ht - b * hb, c - t * ht - b * hb]
		var nw := (xf.basis * n).normalized()
		var tw := (xf.basis * t).normalized()
		var bw := (xf.basis * b).normalized()
		var fc: Color = cols[f] if f < cols.size() else col
		var k0 := g.v.size()
		for p in P:
			var wp: Vector3 = xf * p
			var uv := Vector2(wp.dot(tw) / tile.x, -wp.dot(bw) / tile.y) if wuv else Vector2((p as Vector3).dot(t) / tile.x, -(p as Vector3).dot(b) / tile.y)
			vtx(g, wp, nw, tw, uv + off, fc)
		quad(g, k0, k0 + 1, k0 + 2, k0 + 3)

## caixa de "a" até "b" (viga, tábua, poste deitado): largura w, altura h; "up" escolhe o giro
func beam(mat: String, a: Vector3, b: Vector3, w: float, h: float, col := Color.WHITE, tile := Vector2.ONE, up := Vector3.UP, opts := {}) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.001:
		return
	var z := d / L
	var u := up
	if absf(z.dot(u)) > 0.98:
		u = Vector3.FORWARD
	var x := u.cross(z).normalized()
	var y := z.cross(x).normalized()
	var o := opts.duplicate()
	if not o.has("rot"):
		o["rot"] = true                 # veio da madeira ao longo da viga
	box(mat, Transform3D(Basis(x, y, z), (a + b) * 0.5), Vector3(w, h, L), col, tile, o)

# ---------------- torno (sólido de revolução em volta do eixo Y local) ----------------
## prof: pontos (raio, altura) de baixo para cima (para a normal sair para fora); seg: lados.
## opts: cols (cor por trecho do perfil), gores (cor por gomo em volta: balão, guarda-sol),
## a0/a1 (pedaço do giro), smooth (graus: abaixo disso a quina fica lisa), flat (lados retos, pedestal
## sextavado), rref (raio para o tamanho da textura em volta), vfix (v começa em 0 embaixo e cresce para
## baixo da imagem: textura em pé)
func lathe(mat: String, xf: Transform3D, prof: PackedVector2Array, seg: int, col := Color.WHITE, tile := Vector2.ONE, opts := {}) -> void:
	var g := grp(mat)
	var cols: Array = opts.get("cols", [])
	var gores: Array = opts.get("gores", [])
	var a0: float = opts.get("a0", 0.0)
	var a1: float = opts.get("a1", TAU)
	var smooth_cos := cos(deg_to_rad(float(opts.get("smooth", 35.0))))
	var flat: bool = opts.get("flat", false)
	var full := absf(a1 - a0 - TAU) < 0.001
	var np := prof.size()
	# normais dos trechos
	var sn: Array[Vector2] = []
	var slen: Array[float] = []
	var total := 0.0
	var rmax := 0.0
	for s in np - 1:
		var d := prof[s + 1] - prof[s]
		slen.append(d.length())
		total += d.length()
		sn.append(Vector2(d.y, -d.x).normalized() if d.length() > 0.00001 else Vector2.UP)
	for p in prof:
		rmax = maxf(rmax, p.x)
	var rref: float = opts.get("rref", rmax)
	var rep := maxf(1.0, roundf((a1 - a0) * rref / tile.x)) if full else (a1 - a0) * rref / tile.x
	var acc := 0.0
	var nb := basis_norm(xf.basis)
	for s in np - 1:
		var L: float = slen[s]
		if L < 0.00001 or (prof[s].x < 0.00001 and prof[s + 1].x < 0.00001):
			acc += L
			continue
		var n0: Vector2 = sn[s]
		var n1: Vector2 = sn[s]
		if s > 0 and sn[s - 1].dot(sn[s]) > smooth_cos and slen[s - 1] > 0.00001:
			n0 = (sn[s - 1] + sn[s]).normalized()
		if s < np - 2 and sn[s + 1].dot(sn[s]) > smooth_cos and slen[s + 1] > 0.00001:
			n1 = (sn[s + 1] + sn[s]).normalized()
		var c: Color = cols[s] if s < cols.size() else col
		var v0 := (total - acc) / tile.y
		var v1 := (total - acc - L) / tile.y
		var p0: Vector2 = prof[s]
		var p1: Vector2 = prof[s + 1]
		if gores.is_empty() and not flat:
			var k0 := g.v.size()
			for j in seg + 1:
				var th := a0 + (a1 - a0) * j / seg
				var sn_ := sin(th)
				var cs := cos(th)
				var tg := nb * Vector3(cs, 0, -sn_)
				var u := float(j) / seg * rep
				vtx(g, xf * Vector3(p0.x * sn_, p0.y, p0.x * cs), (nb * Vector3(n0.x * sn_, n0.y, n0.x * cs)).normalized(), tg.normalized(), Vector2(u, v0), c)
				vtx(g, xf * Vector3(p1.x * sn_, p1.y, p1.x * cs), (nb * Vector3(n1.x * sn_, n1.y, n1.x * cs)).normalized(), tg.normalized(), Vector2(u, v1), c)
			for j in seg:
				var a := k0 + j * 2
				quad(g, a + 1, a + 3, a + 2, a)
		else:
			for j in seg:
				var tA := a0 + (a1 - a0) * j / seg
				var tB := a0 + (a1 - a0) * (j + 1) / seg
				var gc: Color = gores[j % gores.size()] if not gores.is_empty() else c
				if not gores.is_empty() and s < cols.size():
					gc = gc * (cols[s] as Color)
				var k0 := g.v.size()
				var tm := (tA + tB) * 0.5
				for q in 4:
					var th: float = tA if (q == 0 or q == 3) else tB
					var pp: Vector2 = p1 if q < 2 else p0
					var nn: Vector2 = n1 if q < 2 else n0
					var ta := tm if flat else th
					var sn_ := sin(th)
					var cs := cos(th)
					var nrm := Vector3(nn.x * sin(ta), nn.y, nn.x * cos(ta))
					var tg := Vector3(cos(ta), 0, -sin(ta))
					var u := (th - a0) / (a1 - a0) * rep
					vtx(g, xf * Vector3(pp.x * sn_, pp.y, pp.x * cs), (nb * nrm).normalized(), (nb * tg).normalized(), Vector2(u, v1 if q < 2 else v0), gc)
				quad(g, k0, k0 + 1, k0 + 2, k0 + 3)
		acc += L

static func basis_norm(b: Basis) -> Basis:
	return Basis(b.x.normalized(), b.y.normalized(), b.z.normalized())

## cilindro / tronco de cone em pé (base em xf), com tampas
func cyl(mat: String, xf: Transform3D, rb: float, rt: float, h: float, seg: int, col := Color.WHITE, tile := Vector2.ONE, caps := 3, opts := {}) -> void:
	var p := PackedVector2Array()
	if caps & 1:
		p.append(Vector2(0, 0))
	p.append(Vector2(rb, 0))
	p.append(Vector2(rt, h))
	if caps & 2:
		p.append(Vector2(0, h))
	var o := opts.duplicate()
	if not o.has("smooth"):
		o["smooth"] = 30.0
	lathe(mat, xf, p, seg, col, tile, o)

## disco virado para cima com UV do mundo (piso redondo)
func disk(mat: String, c: Vector3, r: float, seg: int, col := Color.WHITE, tile := Vector2.ONE, rings := 1, r_in := 0.0) -> void:
	var g := grp(mat)
	var k0 := g.v.size()
	var rr := rings + (0 if r_in > 0.0 else 0)
	for k in rr + 1:
		var rk := lerpf(r_in, r, float(k) / rr)
		for j in seg + 1:
			var th := TAU * j / seg
			var p := c + Vector3(sin(th) * rk, 0, cos(th) * rk)
			vtx(g, p, Vector3.UP, Vector3.RIGHT, Vector2(p.x / tile.x, p.z / tile.y), col)
	for k in rr:
		for j in seg:
			var a := k0 + k * (seg + 1) + j
			var b := a + seg + 1
			if k == 0 and r_in <= 0.0:
				tri(g, a, b, b + 1)
			else:
				quad(g, a, b, b + 1, a + 1)

# ---------------- tubo ao longo de uma curva ----------------
## pts: pontos da curva; radii: raio em cada ponto; seg: lados. opts: cols (cor por ponto), cap0/cap1,
## urep (quantas vezes a textura dá a volta)
func tube(mat: String, pts: PackedVector3Array, radii: PackedFloat32Array, seg: int, col := Color.WHITE, tile := Vector2.ONE, opts := {}) -> void:
	var g := grp(mat)
	var n := pts.size()
	if n < 2:
		return
	var cols: Array = opts.get("cols", [])
	var urep: float = opts.get("urep", maxf(1.0, roundf(TAU * radii[0] / tile.x)))
	# referenciais que andam junto com a curva (sem torcer)
	var T: Array[Vector3] = []
	for i in n:
		var d: Vector3
		if i == 0:
			d = pts[1] - pts[0]
		elif i == n - 1:
			d = pts[n - 1] - pts[n - 2]
		else:
			d = pts[i + 1] - pts[i - 1]
		T.append(d.normalized())
	var N: Vector3 = T[0].cross(Vector3.UP if absf(T[0].y) < 0.9 else Vector3.RIGHT).normalized()
	var s := 0.0
	var k0 := g.v.size()
	for i in n:
		if i > 0:
			s += pts[i].distance_to(pts[i - 1])
			var ax := T[i - 1].cross(T[i])
			if ax.length() > 0.00001:
				N = N.rotated(ax.normalized(), T[i - 1].angle_to(T[i]))
		var B := T[i].cross(N).normalized()
		var c: Color = cols[i] if i < cols.size() else col
		for j in seg + 1:
			var ph := TAU * j / seg
			var dir := N * cos(ph) + B * sin(ph)
			var tg := (-N * sin(ph) + B * cos(ph)).normalized()
			var w := 1.0 if dir.cross(tg).dot(-T[i]) >= 0.0 else -1.0
			vtx(g, pts[i] + dir * radii[i], dir, tg, Vector2(float(j) / seg * urep, s / tile.y), c, w)
	for i in n - 1:
		for j in seg:
			var a := k0 + i * (seg + 1) + j
			var b := a + seg + 1
			quad(g, a, b, b + 1, a + 1)
	if opts.get("cap1", false):
		_cap(g, pts[n - 1], T[n - 1], k0 + (n - 1) * (seg + 1), seg, cols[n - 1] if n - 1 < cols.size() else col)
	if opts.get("cap0", false):
		_cap(g, pts[0], -T[0], k0, seg, cols[0] if cols.size() > 0 else col)

func _cap(g: Grp, c: Vector3, nrm: Vector3, ring: int, seg: int, col: Color) -> void:
	var t := nrm.cross(Vector3.UP if absf(nrm.y) < 0.9 else Vector3.RIGHT).normalized()
	var ci := vtx(g, c, nrm, t, Vector2(0.5, 0.5), col)
	var k0 := g.v.size()
	for j in seg:
		var p: Vector3 = g.v[ring + j]
		var q := p - c
		vtx(g, p, nrm, t, Vector2(0.5 + q.dot(t), 0.5 + q.dot(nrm.cross(t))), col)
	for j in seg:
		tri(g, ci, k0 + j, k0 + (j + 1) % seg)

# ---------------- esfera (icosaedro dividido) ----------------
static func icosphere(sub: int) -> Dictionary:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var V: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for i in V.size():
		V[i] = V[i].normalized()
	var F: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2],
		[10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11],
		[6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for k in sub:
		var mid := {}
		var F2: Array = []
		for f in F:
			var m := []
			for e in 3:
				var a: int = f[e]
				var b: int = f[(e + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not mid.has(key):
					mid[key] = V.size()
					V.append(((V[a] + V[b]) * 0.5).normalized())
				m.append(mid[key])
			F2.append([f[0], m[0], m[2]])
			F2.append([f[1], m[1], m[0]])
			F2.append([f[2], m[2], m[1]])
			F2.append([m[0], m[1], m[2]])
		F = F2
	return {"v": V, "f": F}

## malha solta (vértices + faces) com normais lisas: rochas, cocos, bolas
func blob(mat: String, xf: Transform3D, V: Array, F: Array, col := Color.WHITE, tile := Vector2.ONE, cols := []) -> void:
	var g := grp(mat)
	var nrm: Array[Vector3] = []
	nrm.resize(V.size())
	for i in V.size():
		nrm[i] = Vector3.ZERO
	for f in F:
		var a: Vector3 = V[f[0]]
		var b1: Vector3 = V[f[1]]
		var b2: Vector3 = V[f[2]]
		var fn := (b1 - a).cross(b2 - a)
		for e in 3:
			nrm[f[e]] += fn
	var k0 := g.v.size()
	var it := xf.basis.inverse().transposed()
	for i in V.size():
		var nw := (it * nrm[i]).normalized()
		var tg := nw.cross(Vector3.FORWARD if absf(nw.y) > 0.9 else Vector3.UP).normalized()
		var wp: Vector3 = xf * (V[i] as Vector3)
		vtx(g, wp, nw, tg, Vector2(wp.x + wp.y * 0.7, wp.z - wp.y * 0.3) / tile, cols[i] if i < cols.size() else col)
	for f in F:
		tri(g, k0 + f[0], k0 + f[1], k0 + f[2])

# ---------------- montar ----------------
## devolve {região: {material: ArrayMesh}} (uma malha por grupo)
func commit() -> Dictionary:
	var out := {}
	for k in G:
		var g: Grp = G[k]
		if g.i.is_empty():
			continue
		var parts := String(k).split("/")
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g.v
		arr[Mesh.ARRAY_NORMAL] = g.n
		arr[Mesh.ARRAY_TANGENT] = g.t
		arr[Mesh.ARRAY_TEX_UV] = g.uv
		arr[Mesh.ARRAY_COLOR] = g.c
		arr[Mesh.ARRAY_INDEX] = g.i
		if not out.has(parts[0]):
			out[parts[0]] = {}
		out[parts[0]][parts[1]] = arr
	return out

func vcount() -> int:
	var n := 0
	for k in G:
		n += (G[k] as Grp).v.size()
	return n
