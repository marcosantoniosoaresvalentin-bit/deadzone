## ILHA DA PLACA: ilhota lá longe no mar, bem na frente da luneta do mirante, com a placa gigante do nome do jogo.
## Fica escondida (IlhaPlaca.visible = false): o jogo só mostra quando alguém olha pela luneta.
## Tudo feito aqui em código: chão da ilhota (o mesmo material do chão da ilha), morro atrás, coqueiros, pedras
## e espuma na beira; a placa tem três colunas de treliça de aço, letras gigantes em 3D (DEAD branco e ZONE
## amarelo, acesas por dentro, laterais de chapa escura), coroa dourada em cima, faixa vermelha BATTLE ROYALE
## com lâmpadas em volta, passarela com guarda-corpo e refletores.
## Usado por build_ilha.gd (depois das obras: precisa do marcador "Luneta").
extends RefCounted

const GEO := preload("res://tools/ilha_geo.gd")
const FONT := "res://assets/fonts/Anton-Regular.ttf"
const YEL := Color("ffc933")
const RED := Color(0.8, 0.07, 0.09)
const R := 46.0                    # raio da ilhota
const DIST := 570.0                # distância da luneta até o meio da ilhota
const HC := 9.0                    # altura das letras grandes
const Y0 := 13.6                   # pé das letras (acima do chão da placa)

var b                              # build_ilha.gd
var g                              # malhas (GEO)
var root: Node3D
var C := Vector3.ZERO              # meio da ilhota (no nível do mar)
var nz := FastNoiseLite.new()
var font: Font
var cap := 1.0                     # altura de uma letra maiúscula no tamanho base do TextMesh
var base_y := 0.0                  # onde fica a linha de base das letras no TextMesh
var _gcache := {}

func build(builder) -> void:
	b = builder
	font = load(FONT)
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.seed = 77
	nz.frequency = 0.035
	nz.fractal_octaves = 3
	var lu: Node3D = b.isle.get_node("Luneta")
	var eye: Vector3 = lu.position + Vector3(0, 1.2, -0.4)
	C = Vector3(eye.x + 28.0, 0.0, eye.z + DIST)
	root = Node3D.new()
	root.name = "IlhaPlaca"
	root.visible = false
	b.isle.add_child(root)
	g = GEO.new()
	g.reg = "placa"
	_ground()
	var foot := Vector3(C.x, C.y + h_at(0.0, -11.0), C.z - 11.0)
	var yaw := atan2(eye.x - foot.x, eye.z - foot.z)
	var xf := Transform3D(Basis(Vector3.UP, yaw), foot)
	_sign(xf)
	_rocks()
	_commit()
	_palms()
	_foam()
	var mk := Marker3D.new()
	mk.name = "Alvo"                 # para onde a luneta aponta quando a pessoa começa a olhar
	mk.position = xf * Vector3(0, 15.5, 0)
	root.add_child(mk)

static func ss(a: float, c: float, x: float) -> float:
	if a == c:
		return 1.0 if x >= c else 0.0
	var t := clampf((x - a) / (c - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

# ---------------------------------------------------------------- chão da ilhota
## altura do chão (x, z em volta do meio da ilhota)
func h_at(x: float, z: float) -> float:
	var a := atan2(z, x)
	var rr := R * (1.0 + 0.12 * sin(3.0 * a + 0.7) + 0.06 * sin(5.0 * a + 2.1))
	var rn := Vector2(x, z).length() / rr
	var h: float
	if rn >= 1.0:
		h = -0.25 - 3.5 * ss(1.0, 1.25, rn)
	else:
		h = 1.0 * ss(1.0, 0.82, rn) + 2.9 * ss(0.8, 0.45, rn) + 0.7 * nz.get_noise_2d(x, z) * ss(0.85, 0.6, rn)
	# morro atrás da placa (sul), com a encosta virada para a luneta
	h += 12.0 * exp(-(pow(x + 5.0, 2.0) + pow(z - 16.0, 2.0)) / (2.0 * 12.5 * 12.5)) * ss(1.08, 0.7, rn)
	# terreiro plano onde a placa fica
	var bx := maxf(absf(x) - 23.0, absf(z + 11.0) - 5.0)
	var k := 1.0 - ss(0.0, 6.0, bx)
	h = lerpf(h, 4.3, k)
	return h

func _ground() -> void:
	var gr = g.grp("chao")
	var rings := 34
	var seg := 84
	var e := 0.6
	var center: int = g.vtx(gr, C + Vector3(0, h_at(0, 0), 0), Vector3.UP, Vector3.RIGHT, Vector2.ZERO, _splat(0.0, 0.0))
	var k0: int = gr.v.size()
	for r in range(1, rings + 1):
		var t := float(r) / rings
		var rad := R * 1.32 * pow(t, 0.85)
		for s in seg:
			var a := TAU * s / seg
			var x := cos(a) * rad
			var z := sin(a) * rad
			var y := h_at(x, z)
			var n := Vector3(h_at(x - e, z) - h_at(x + e, z), 2.0 * e, h_at(x, z - e) - h_at(x, z + e)).normalized()
			g.vtx(gr, C + Vector3(x, y, z), n, Vector3.RIGHT, Vector2.ZERO, _splat(x, z))
	for s in seg:
		g.tri(gr, center, k0 + s, k0 + (s + 1) % seg)
	for r in rings - 1:
		for s in seg:
			var a := k0 + r * seg + s
			var c := k0 + r * seg + (s + 1) % seg
			g.quad(gr, a, c, c + seg, a + seg)

## mistura do chão: r areia, g grama, b rocha, a terra
func _splat(x: float, z: float) -> Color:
	var h := h_at(x, z)
	var sand := ss(1.9, 1.1, h)
	var dirt := (1.0 - ss(0.0, 3.0, maxf(absf(x) - 21.0, absf(z + 11.0) - 4.0))) * 0.85
	var rock := ss(9.0, 13.0, h) * 0.6
	var grass := maxf(0.0, 1.0 - sand - dirt - rock)
	var c := Color(sand, grass, rock, dirt)
	var sum := c.r + c.g + c.b + c.a
	return Color(c.r / sum, c.g / sum, c.b / sum, c.a / sum)

# ---------------------------------------------------------------- a placa
func _sign(xf: Transform3D) -> void:
	# letras grandes uma a uma: DEAD branco, ZONE amarelo, com espaço entre elas (mais legível de longe)
	var word := ["D", "E", "A", "D", "Z", "O", "N", "E"]
	var gaps := [0.55, 0.55, 0.55, 1.5, 0.55, 0.55, 0.55, 0.0]
	var total := 0.0
	var gl: Array = []
	for i in word.size():
		var m := _glyph(word[i], HC, 1.1)
		gl.append(m)
		total += float(m.w) + float(gaps[i])
	var W := total
	var x := -W * 0.5
	for i in word.size():
		var m: Dictionary = gl[i]
		_put(m, xf * Transform3D(Basis(), Vector3(x, Y0, 1.05)), "face_b" if i < 4 else "face_y", "lado")
		x += float(m.w) + float(gaps[i])
	var xl := -W * 0.5 - 1.2
	var xr := W * 0.5 + 1.2
	var yb := Y0 - 0.5
	var yt := Y0 + HC + 0.5
	var ym := (yb + yt) * 0.5
	var steel := Color.WHITE
	# treliça atrás das letras (duas faces, uma na frente e outra atrás, presas uma na outra)
	for zz: float in [-0.45, 0.45]:
		_bm(xf, Vector3(xl, yb, zz), Vector3(xr, yb, zz), 0.28)
		_bm(xf, Vector3(xl, yt, zz), Vector3(xr, yt, zz), 0.28)
		_bm(xf, Vector3(xl, ym, zz), Vector3(xr, ym, zz), 0.18)
	var n := int(ceil((xr - xl) / 3.2))
	for i in n + 1:
		var x0 := lerpf(xl, xr, float(i) / n)
		for zz: float in [-0.45, 0.45]:
			_bm(xf, Vector3(x0, yb, zz), Vector3(x0, yt, zz), 0.2)
		for yy: float in [yb, ym, yt]:
			_bm(xf, Vector3(x0, yy, -0.45), Vector3(x0, yy, 0.45), 0.12)
		if i < n:
			var x1 := lerpf(xl, xr, float(i + 1) / n)
			for zz: float in [-0.45, 0.45]:
				if i % 2 == 0:
					_bm(xf, Vector3(x0, yb, zz), Vector3(x1, ym, zz), 0.12)
					_bm(xf, Vector3(x0, yt, zz), Vector3(x1, ym, zz), 0.12)
				else:
					_bm(xf, Vector3(x0, ym, zz), Vector3(x1, yb, zz), 0.12)
					_bm(xf, Vector3(x0, ym, zz), Vector3(x1, yt, zz), 0.12)
	# três colunas de treliça (torres quadradas) do chão até o alto, em sapatas de concreto
	for cx: float in [-W * 0.34, 0.0, W * 0.34]:
		_tower(xf, cx, 0.0, yt + 0.3, 1.5)
		g.box("concreto", xf * Transform3D(Basis(), Vector3(cx, 0.1, 0)), Vector3(2.8, 1.0, 2.8), Color(0.78, 0.77, 0.74))
	# faixa vermelha BATTLE ROYALE com moldura escura e lâmpadas em volta
	var BW := 24.0
	var BH := 3.8
	var BY := 8.2
	var BZ := 1.1
	g.box("faixa", xf * Transform3D(Basis(), Vector3(0, BY + BH * 0.5, BZ)), Vector3(BW, BH, 0.3), Color.WHITE)
	for e in [[Vector3(0, BY + BH + 0.15, BZ), Vector3(BW + 0.6, 0.3, 0.5)], [Vector3(0, BY - 0.15, BZ), Vector3(BW + 0.6, 0.3, 0.5)],
			[Vector3(-BW * 0.5 - 0.15, BY + BH * 0.5, BZ), Vector3(0.3, BH + 0.6, 0.5)], [Vector3(BW * 0.5 + 0.15, BY + BH * 0.5, BZ), Vector3(0.3, BH + 0.6, 0.5)]]:
		g.box("lado", xf * Transform3D(Basis(), e[0]), e[1], Color.WHITE)
	var ico = GEO.icosphere(1)
	var per := 2.0 * (BW + BH + 0.6)
	var nb := int(per / 0.95)
	for i in nb:
		var p := _rect_pt(BW + 0.3, BH + 0.3, float(i) / nb * per)
		g.blob("luz", xf * Transform3D(Basis.from_scale(Vector3.ONE * 0.19), Vector3(p.x, BY + BH * 0.5 + p.y, BZ + 0.42)), ico.v, ico.f, Color.WHITE)
	var sub := "BATTLE ROYALE"
	var sw := 0.0
	var sg: Array = []
	for ch in sub:
		if ch == " ":
			sg.append({})
			sw += 0.9
			continue
		var m := _glyph(ch, 2.3, 0.3)
		sg.append(m)
		sw += float(m.w) + 0.32
	sw -= 0.32
	var sx := -sw * 0.5
	for m: Dictionary in sg:
		if m.is_empty():
			sx += 0.9
			continue
		_put(m, xf * Transform3D(Basis(), Vector3(sx, BY + (BH - 2.3) * 0.5, BZ + 0.45)), "face_b", "face_b")
		sx += float(m.w) + 0.32
	# a faixa presa nas colunas (braços curtos)
	for cx: float in [-W * 0.34 + 0.75, -0.75, 0.75, W * 0.34 - 0.75]:
		if absf(cx) > BW * 0.5:
			continue
		for yy: float in [BY + 0.6, BY + BH - 0.6]:
			_bm(xf, Vector3(cx, yy, 0.75), Vector3(cx, yy, BZ - 0.15), 0.14)
	for cx: float in [-W * 0.34, W * 0.34]:
		for yy: float in [BY + 0.6, BY + BH - 0.6]:
			var ex := signf(cx) * BW * 0.5
			_bm(xf, Vector3(cx, yy, 0.0), Vector3(ex, yy, BZ - 0.15), 0.14)
	# passarela entre a faixa e as letras, com guarda-corpo e refletores virados para as letras
	var DY := BY + BH + 0.75
	g.box("metal", xf * Transform3D(Basis(), Vector3(0, DY, 1.7)), Vector3(xr - xl, 0.14, 2.6), steel)
	for cx: float in [-W * 0.34, 0.0, W * 0.34]:
		_bm(xf, Vector3(cx, DY - 0.1, 0.0), Vector3(cx, DY - 0.1, 3.0), 0.2)
		if cx != 0.0:                # a do meio ficaria na frente da faixa
			_bm(xf, Vector3(cx, DY - 0.1, 3.0), Vector3(cx, DY - 2.2, 0.75), 0.14)
	var rz := 2.95
	_bm(xf, Vector3(xl, DY + 1.1, rz), Vector3(xr, DY + 1.1, rz), 0.09)
	_bm(xf, Vector3(xl, DY + 0.55, rz), Vector3(xr, DY + 0.55, rz), 0.07)
	var np := int((xr - xl) / 1.6)
	for i in np + 1:
		var px := lerpf(xl, xr, float(i) / np)
		_bm(xf, Vector3(px, DY, rz), Vector3(px, DY + 1.1, rz), 0.07)
	for i in 7:
		var px := lerpf(-W * 0.43, W * 0.43, float(i) / 6.0)
		var lb := Basis(Vector3.RIGHT, -2.2)
		var lp := Vector3(px, DY + 0.45, 2.55)
		_bm(xf, Vector3(px, DY + 0.07, 2.55), lp, 0.08)
		g.box("lado", xf * Transform3D(lb, lp + lb.y * 0.2), Vector3(0.7, 0.4, 0.55), Color.WHITE)
		g.box("luz", xf * Transform3D(lb, lp + lb.y * 0.42), Vector3(0.6, 0.04, 0.45), Color.WHITE)
	# coroa dourada em cima, no meio (com bolinhas nas pontas e pedras vermelhas na faixa)
	var cy := yt + 0.6
	_crown(xf * Transform3D(Basis(), Vector3(0, cy, 0.9)), 6.6)
	for cx: float in [-1.8, 1.8]:
		_bm(xf, Vector3(cx, yt, 0.0), Vector3(cx, cy + 0.6, 0.0), 0.2)
		_bm(xf, Vector3(cx, cy + 0.6, 0.0), Vector3(cx, cy + 0.6, 0.5), 0.14)
	# luz vermelha no alto das colunas (aviso para avião)
	for cx: float in [-W * 0.34, W * 0.34]:
		g.blob("aviso", xf * Transform3D(Basis.from_scale(Vector3.ONE * 0.3), Vector3(cx, yt + 0.75, 0)), ico.v, ico.f, Color.WHITE)

## ponto ao longo da borda de um retângulo (centro no meio, d = distância andada a partir do canto de baixo à esquerda)
func _rect_pt(w: float, h: float, d: float) -> Vector2:
	if d < w:
		return Vector2(-w * 0.5 + d, -h * 0.5)
	d -= w
	if d < h:
		return Vector2(w * 0.5, -h * 0.5 + d)
	d -= h
	if d < w:
		return Vector2(w * 0.5 - d, h * 0.5)
	d -= w
	return Vector2(-w * 0.5, h * 0.5 - minf(d, h))

func _bm(xf: Transform3D, a: Vector3, c: Vector3, w: float) -> void:
	var up := Vector3.UP if absf((c - a).normalized().y) < 0.95 else Vector3.FORWARD
	g.beam("metal", xf * a, xf * c, w, w, Color.WHITE, Vector2.ONE, xf.basis * up)

## torre de treliça de seção quadrada (lado s) de y0 até y1
func _tower(xf: Transform3D, cx: float, y0: float, y1: float, s: float) -> void:
	var hs := s * 0.5
	var cs := [Vector2(-hs, -hs), Vector2(hs, -hs), Vector2(hs, hs), Vector2(-hs, hs)]
	for c: Vector2 in cs:
		_bm(xf, Vector3(cx + c.x, y0, c.y), Vector3(cx + c.x, y1, c.y), 0.26)
	var nseg := int(ceil((y1 - y0) / 2.2))
	for k in nseg + 1:
		var y := lerpf(y0 + 0.6, y1, float(k) / nseg)
		for i in 4:
			var a: Vector2 = cs[i]
			var c: Vector2 = cs[(i + 1) % 4]
			_bm(xf, Vector3(cx + a.x, y, a.y), Vector3(cx + c.x, y, c.y), 0.12)
			if k < nseg:
				var y2 := lerpf(y0 + 0.6, y1, float(k + 1) / nseg)
				if (k + i) % 2 == 0:
					_bm(xf, Vector3(cx + a.x, y, a.y), Vector3(cx + c.x, y2, c.y), 0.1)
				else:
					_bm(xf, Vector3(cx + c.x, y, c.y), Vector3(cx + a.x, y2, a.y), 0.1)

## coroa: contorno com cinco pontas, grossa, com bolinhas nas pontas e três pedras na faixa de baixo
func _crown(xf: Transform3D, w: float) -> void:
	var k := w / 6.4
	var P := PackedVector2Array([Vector2(-2.6, 0), Vector2(2.6, 0), Vector2(2.9, 1.1), Vector2(3.2, 3.5), Vector2(2.2, 2.0),
		Vector2(1.55, 4.0), Vector2(0.75, 2.15), Vector2(0, 4.5), Vector2(-0.75, 2.15), Vector2(-1.55, 4.0), Vector2(-2.2, 2.0),
		Vector2(-3.2, 3.5), Vector2(-2.9, 1.1)])
	for i in P.size():
		P[i] *= k
	_extrude(xf, P, 0.8, "face_y", "ouro")
	var ico = GEO.icosphere(1)
	for t: Vector2 in [Vector2(3.2, 3.5), Vector2(1.55, 4.0), Vector2(0, 4.5), Vector2(-1.55, 4.0), Vector2(-3.2, 3.5)]:
		g.blob("face_y", xf * Transform3D(Basis.from_scale(Vector3.ONE * 0.38 * k), Vector3(t.x * k, t.y * k + 0.25, 0)), ico.v, ico.f, Color.WHITE)
	g.box("ouro", xf * Transform3D(Basis(), Vector3(0, 0.55 * k, 0.42)), Vector3(5.6 * k, 0.5 * k, 0.12), Color.WHITE)
	for gx: float in [-1.6, 0.0, 1.6]:
		g.box("gema", xf * Transform3D(Basis(Vector3.FORWARD, PI * 0.25), Vector3(gx * k, 0.55 * k, 0.5)), Vector3(0.5, 0.5, 0.14) * k, Color.WHITE)

## extruda um contorno 2D (xy) com espessura d (frente em +z)
func _extrude(xf: Transform3D, P: PackedVector2Array, d: float, mf: String, ms: String) -> void:
	var tri := Geometry2D.triangulate_polygon(P)
	var gf = g.grp(mf)
	var nf: Vector3 = (xf.basis * Vector3.BACK).normalized()
	var nb := -nf
	for side: float in [1.0, -1.0]:
		var ids := []
		for p in P:
			ids.append(g.vtx(gf if side > 0.0 else g.grp(ms), xf * Vector3(p.x, p.y, d * 0.5 * side), nf if side > 0.0 else nb, xf.basis.x, Vector2.ZERO, Color.WHITE))
		for i in range(0, tri.size(), 3):
			g.tri(gf if side > 0.0 else g.grp(ms), ids[tri[i]], ids[tri[i + 1]], ids[tri[i + 2]])
	var gs = g.grp(ms)
	for i in P.size():
		var a := P[i]
		var c := P[(i + 1) % P.size()]
		var dv := (c - a).normalized()
		var n2 := Vector2(dv.y, -dv.x)
		if Geometry2D.is_point_in_polygon((a + c) * 0.5 + n2 * 0.02, P):
			n2 = -n2                 # a normal da lateral aponta para fora
		var n3: Vector3 = (xf.basis * Vector3(n2.x, n2.y, 0)).normalized()
		var i0: int = g.vtx(gs, xf * Vector3(a.x, a.y, d * 0.5), n3, xf.basis.z, Vector2.ZERO, Color.WHITE)
		var i1: int = g.vtx(gs, xf * Vector3(c.x, c.y, d * 0.5), n3, xf.basis.z, Vector2.ZERO, Color.WHITE)
		var i2: int = g.vtx(gs, xf * Vector3(c.x, c.y, -d * 0.5), n3, xf.basis.z, Vector2.ZERO, Color.WHITE)
		var i3: int = g.vtx(gs, xf * Vector3(a.x, a.y, -d * 0.5), n3, xf.basis.z, Vector2.ZERO, Color.WHITE)
		g.quad(gs, i0, i1, i2, i3)

## uma letra em 3D (TextMesh da fonte Anton) com a altura de maiúscula h e espessura d;
## devolve {v, n, i, w} com o pé da letra em y = 0 e a esquerda em x = 0
func _glyph(ch: String, h: float, d: float) -> Dictionary:
	var key := "%s_%.2f_%.2f" % [ch, h, d]
	if _gcache.has(key):
		return _gcache[key]
	if cap == 1.0:
		var e := _tm("E", 0.01, 0.1)
		var ab := _aabb(e[Mesh.ARRAY_VERTEX])
		cap = ab.size.y / 0.01
		base_y = ab.position.y / 0.01
	var px := h / cap
	var arr := _tm(ch, px, d)
	var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ab := _aabb(V)
	var off := Vector3(-ab.position.x, -base_y * px, 0)
	for i in V.size():
		V[i] += off
	var out := {"v": V, "n": arr[Mesh.ARRAY_NORMAL], "i": arr[Mesh.ARRAY_INDEX], "w": ab.size.x}
	_gcache[key] = out
	return out

func _tm(ch: String, px: float, d: float) -> Array:
	var tm := TextMesh.new()
	tm.font = font
	tm.text = ch
	tm.font_size = 64
	tm.pixel_size = px
	tm.depth = d
	tm.curve_step = 2.0
	return tm.get_mesh_arrays()

func _aabb(V: PackedVector3Array) -> AABB:
	var ab := AABB(V[0], Vector3.ZERO)
	for v in V:
		ab = ab.expand(v)
	return ab

## põe uma letra: a frente (+z) com o material mf, as laterais e o fundo com ms
func _put(m: Dictionary, xf: Transform3D, mf: String, ms: String) -> void:
	var V: PackedVector3Array = m.v
	var N: PackedVector3Array = m.n
	var I: PackedInt32Array = m.i
	var maps := {mf: {}, ms: {}}
	for t in range(0, I.size(), 3):
		var a := V[I[t]]
		var c := V[I[t + 1]]
		var e := V[I[t + 2]]
		var fn := (c - a).cross(e - a)
		var front := absf(fn.z) > 0.5 * fn.length() and (N[I[t]].z + N[I[t + 1]].z + N[I[t + 2]].z) > 0.0
		var k := mf if front else ms
		var gr = g.grp(k)
		var mp: Dictionary = maps[k]
		var ids := []
		for j in 3:
			var vi: int = I[t + j]
			if not mp.has(vi):
				mp[vi] = g.vtx(gr, xf * V[vi], (xf.basis * N[vi]).normalized(), xf.basis.x, Vector2.ZERO, Color.WHITE)
			ids.append(mp[vi])
		g.tri(gr, ids[0], ids[1], ids[2])

# ---------------------------------------------------------------- pedras, coqueiros e espuma
func _rocks() -> void:
	if b._rock_src.is_empty():
		b._rock_shapes()
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var n := 0
	var tries := 0
	while n < 26 and tries < 400:
		tries += 1
		var a := rng.randf() * TAU
		var r := R * rng.randf_range(0.86, 1.08)
		var x := cos(a) * r
		var z := sin(a) * r
		if z < -10.0 and absf(x) < 26.0:
			continue                 # a frente da placa fica livre
		var s := rng.randf_range(1.2, 3.4)
		var src: Dictionary = b._rock_src[rng.randi() % b._rock_src.size()]
		var bs := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s * 1.3, s * rng.randf_range(0.7, 1.1), s))
		g.blob("rocha", Transform3D(bs, C + Vector3(x, h_at(x, z) - s * 0.35, z)), src.v, src.f, Color.WHITE, Vector2(3, 3))
		n += 1
	# lajes no morro atrás da placa
	for k in 7:
		var x := -5.0 + rng.randf_range(-11.0, 11.0)
		var z := 16.0 + rng.randf_range(-8.0, 9.0)
		var s := rng.randf_range(2.0, 4.0)
		var src: Dictionary = b._rock_src[k % b._rock_src.size()]
		var bs := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s * 1.5, s * 0.8, s * 1.2))
		g.blob("rocha", Transform3D(bs, C + Vector3(x, h_at(x, z) - s * 0.45, z)), src.v, src.f, Color.WHITE, Vector2(3, 3))

func _palms() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 92
	var spots := [[], []]
	var tries := 0
	var placed: Array[Vector2] = []
	while placed.size() < 30 and tries < 900:
		tries += 1
		var a := rng.randf() * TAU
		var rn := rng.randf_range(0.35, 0.86)
		var x := cos(a) * R * rn
		var z := sin(a) * R * rn
		var h := h_at(x, z)
		if h < 0.9 or h > 9.0:
			continue
		if absf(x) < 31.0 and z < 4.0:
			continue                 # nada na frente da placa (a luneta vê a placa inteira)
		var ok := true
		for q in placed:
			if q.distance_to(Vector2(x, z)) < 6.0:
				ok = false
				break
		if not ok:
			continue
		placed.append(Vector2(x, z))
		var v := rng.randi() % 2
		var s := rng.randf_range(1.1, 1.5)
		var out := atan2(x, z) + rng.randf_range(-0.6, 0.6)
		(spots[v] as Array).append(Transform3D(Basis(Vector3.UP, out).scaled(Vector3.ONE * s), C + Vector3(x, h - 0.1, z)))
	for v in 2:
		var list: Array = spots[v]
		if list.is_empty() or b.palm_meshes.size() <= v:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = b.palm_meshes[v]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Coqueiros%d" % v
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

## espuma branca onde a onda bate na beira
func _foam() -> void:
	var V := PackedVector3Array()
	var Cc := PackedColorArray()
	var I := PackedInt32Array()
	var seg := 120
	for s in seg + 1:
		var a := TAU * s / seg
		var rr := R * (1.0 + 0.12 * sin(3.0 * a + 0.7) + 0.06 * sin(5.0 * a + 2.1))
		# acha a beira de verdade (onde o chão passa do nível do mar) andando para fora
		var r0 := rr * 0.85
		while r0 < rr * 1.3 and h_at(cos(a) * r0, sin(a) * r0) > 0.02:
			r0 += 0.25
		var al := 0.55 + 0.35 * sin(a * 23.0) * sin(a * 7.0 + 1.0)
		var rs: Array[float] = [-1.2, 0.6, 3.4]
		var al3: Array[float] = [0.0, al, 0.0]
		for k in 3:
			var r: float = r0 + rs[k]
			V.append(C + Vector3(cos(a) * r, 0.07, sin(a) * r))
			Cc.append(Color(1, 1, 1, al3[k]))
	for s in seg:
		for k in 2:
			var a := s * 3 + k
			I.append_array([a, a + 3, a + 1, a + 1, a + 3, a + 4])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_COLOR] = Cc
	arr[Mesh.ARRAY_INDEX] = I
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.95, 0.98, 1.0)
	am.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.name = "Espuma"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

# ---------------------------------------------------------------- materiais e malha
func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.5
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m

func _commit() -> void:
	var mt := {
		"chao": b.terr_mat,
		"rocha": b.mats["rocha"],
		"concreto": b.mats["reboco"],
		"metal": _mat(Color(0.34, 0.36, 0.38), 0.45, 0.7),
		"lado": _mat(Color(0.09, 0.09, 0.1), 0.4, 0.6),
		"ouro": _mat(Color(0.78, 0.55, 0.12), 0.3, 0.9),
		"face_b": _glow(Color(1.0, 0.99, 0.95), 1.3),
		"face_y": _glow(YEL, 1.3),
		"faixa": _glow(RED, 0.6),
		"gema": _glow(Color(0.9, 0.05, 0.08), 1.2),
		"aviso": _glow(Color(1.0, 0.1, 0.05), 3.0),
		"luz": _glow(Color(1.0, 0.93, 0.78), 2.2),
	}
	var out: Dictionary = g.commit()
	var am := ArrayMesh.new()
	for k in out["placa"]:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out["placa"][k])
		am.surface_set_material(am.get_surface_count() - 1, mt[k])
	var mi := MeshInstance3D.new()
	mi.name = "Placa"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	b.stats["placa_v"] = g.vcount()
