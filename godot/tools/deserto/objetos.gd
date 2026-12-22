## CÂNION RUBRO — objetos do cenário feitos em código (ferramenta, não vai para o jogo).
##  - objeto(): peças únicas do layout (caixa d'água, poço, coreto, placas, tanques, carros velhos, torre da mina,
##    vagões, muro da base, heliponto, torre de rádio, contêineres, sacos de areia, aviões abandonados, tendas,
##    silos, cata-vento, fardos, trator, cerca da roça, antena) gravadas no bloco de 256 m de cada uma, com colisão;
##  - deco(): modelos repetidos (cacto, cacto-bola, moita, pedras, árvore seca, palmeira) montados na origem para
##    virarem MultiMesh (o build_deserto.gd espalha as cópias e soma a colisão de cada uma).
## Usa as peças de obras.gd (bx, P, corrimao, escada...) com T = posição, giro e escala do objeto.
extends "res://tools/deserto/obras.gd"

const KIT = preload("res://tools/deserto/kit.gd")

var alt: Callable           # altura do chão (x, z) do mundo, igual à malha do terreno
var trilho: Callable        # altura do topo do trilho em x (ferrovia), para os vagões
var estradas: Array = []    # [[Vector2...], largura] para abrir portões no muro
var e := 1.0                # escala do objeto atual
var conta_obj := {}

const RAIO := {"caixa_agua": 2.0, "poco": 1.1, "banco_praca": 0.9, "coreto": 5.0, "placa_posto": 0.4, "outdoor": 4.0,
	"tanque_comb": 3.5, "carro_velho": 2.0, "torre_mina": 3.0, "esteira": 2.0, "monte_minerio": 2.5, "vagonete": 0.8,
	"torre_radio": 1.0, "conteiner": 2.5, "sacos": 1.8, "aviao_grande": 4.0, "aviao_pequeno": 1.5, "tenda": 2.5,
	"silo": 3.0, "cata_vento": 1.2, "feno": 0.6, "trator": 1.6, "antena": 1.0}

# ================================================================ entrada
func objeto(kit, o: Array) -> void:
	K = kit
	var tipo := String(o[0])
	var x := float(o[1])
	var z := float(o[2])
	var rot := float(o[3])
	e = float(o[4])
	rng.seed = hash(str(o))
	var y := 0.0
	if tipo == "vagao" and trilho.is_valid():
		y = float(trilho.call(x, z))
	elif RAIO.has(tipo):
		y = _assento(x, z, float(RAIO[tipo]) * e)
	else:
		y = float(alt.call(x, z))
	T = Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(e, e, e)), Vector3(x, y, z))
	K.sel(Vector3(x, 0, z))
	K.alvo = "pred"
	K.tinta = Color.WHITE
	match tipo:
		"caixa_agua": caixa_agua()
		"poco": poco()
		"banco_praca": banco_praca()
		"coreto": coreto()
		"placa_posto": placa_posto()
		"outdoor": outdoor(x)
		"tanque_comb": tanque_comb()
		"carro_velho": carro_velho()
		"torre_mina": torre_mina()
		"esteira": esteira()
		"monte_minerio": monte_minerio()
		"vagonete": vagonete()
		"vagao": vagao()
		"muro_base": muro_base()
		"heliponto": heliponto(x, z)
		"torre_radio": torre_radio()
		"conteiner": conteiner()
		"sacos": sacos()
		"aviao_grande": aviao_grande()
		"aviao_pequeno": aviao_pequeno()
		"tenda": tenda()
		"silo": silo()
		"cata_vento": cata_vento()
		"feno": feno()
		"trator": trator()
		"cerca_roca": cerca_roca(x, z)
		"antena": antena()
		_:
			return
	conta_obj[tipo] = int(conta_obj.get(tipo, 0)) + 1

## o chão mais baixo embaixo do objeto (nada fica no ar; o lado mais alto enterra um pouco)
func _assento(x: float, z: float, r: float) -> float:
	var y := float(alt.call(x, z))
	for i in 8:
		var a := TAU * i / 8.0
		y = minf(y, float(alt.call(x + cos(a) * r, z + sin(a) * r)))
	return y

# ================================================================ peças (coordenadas locais do objeto)
## caixa de colisão girada junto com o objeto
func _col(lo: Vector3, hi: Vector3) -> void:
	var c := (lo + hi) * 0.5
	K.col(Transform3D(T.basis.orthonormalized(), T * c), (hi - lo).abs() * e)

func vg(m: String, a: Vector3, b2: Vector3, w2: float, h: float, c := Color.WHITE, colide := false) -> void:
	K.viga(m, P(a), P(b2), w2 * e, h * e, c)
	if colide:
		var d := b2 - a
		var L := d.length()
		if L < 0.01:
			return
		var zz := d / L
		var up := Vector3.UP if absf(zz.y) < 0.95 else Vector3.FORWARD
		var xx := up.cross(zz).normalized()
		var yy := zz.cross(xx).normalized()
		var bl := T.basis.orthonormalized() * Basis(xx, yy, zz)
		K.col(Transform3D(bl, P((a + b2) * 0.5)), Vector3(w2, h, L) * e)

func cil(m: String, p: Vector3, r: float, h: float, seg := 10, c := Color.WHITE, tampa := true, rt := -1.0) -> void:
	K.cilindro(m, P(p), r * e, h * e, seg, c, tampa, rt * e if rt >= 0.0 else -1.0)

func tb(m: String, a: Vector3, b2: Vector3, r: float, seg := 8, c := Color.WHITE, tampas := true, rb := -1.0) -> void:
	K.tubo(m, P(a), P(b2), r * e, seg, c, tampas, rb * e if rb >= 0.0 else -1.0)

func trn(m: String, p: Vector3, perfil: Array, seg := 12, c := Color.WHITE, inv := false, urep := -1.0) -> void:
	var pf := []
	for q in perfil:
		pf.append((q as Vector2) * e)
	K.torno(m, P(p), pf, seg, c, Vector3.ONE, inv, urep)

## quadrilátero (normal local n); dois = desenha também o verso
func fq(m: String, a: Vector3, b2: Vector3, c2: Vector3, d2: Vector3, n2: Vector3, cor := Color.WHITE, dois := false) -> void:
	var nw := (T.basis * n2).normalized()
	K.face_n(m, P(a), P(b2), P(c2), P(d2), nw, cor)
	if dois:
		K.face_n(m, P(a), P(b2), P(c2), P(d2), -nw, cor)

func tq(m: String, a: Vector3, b2: Vector3, c2: Vector3, n2: Vector3, cor := Color.WHITE, dois := false) -> void:
	var nw := (T.basis * n2).normalized()
	K.tri_w(m, P(a), P(b2), P(c2), nw, cor)
	if dois:
		K.tri_w(m, P(a), P(b2), P(c2), -nw, cor)

func ctri(a: Vector3, b2: Vector3, c2: Vector3) -> void:
	K.col_tri(P(a), P(b2), P(c2))

func cquad(a: Vector3, b2: Vector3, c2: Vector3, d2: Vector3) -> void:
	K.col_quad(P(a), P(b2), P(c2), P(d2))

## sólido de 8 cantos (0-3 em volta em cima, 4-7 embaixo, na mesma ordem): faces com a normal para fora
func hexa(m, A: Array, cor := Color.WHITE, colide := false, uvr := Rect2()) -> void:
	var cen := Vector3.ZERO
	for q in A:
		cen += q
	cen /= 8.0
	var F := [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]
	for fi in F.size():
		var f: Array = F[fi]
		var a: Vector3 = A[f[0]]
		var b2: Vector3 = A[f[1]]
		var c2: Vector3 = A[f[2]]
		var d2: Vector3 = A[f[3]]
		var nn := (c2 - a).cross(d2 - b2)
		if nn.length() < 1e-6:
			nn = (b2 - a).cross(c2 - a)
		nn = nn.normalized()
		if nn.dot((a + b2 + c2 + d2) * 0.25 - cen) < 0.0:
			nn = -nn
		var mm: String = m if m is String else String(m[fi])
		if mm == "":
			continue
		if uvr.size.x > 0.0 and fi == 0:
			var nw := (T.basis * nn).normalized()
			K.quad(mm, P(a), P(b2), P(c2), P(d2), nw, Vector2(uvr.position.x, uvr.end.y), Vector2(uvr.end.x, uvr.end.y), Vector2(uvr.end.x, uvr.position.y), Vector2(uvr.position.x, uvr.position.y), cor)
		else:
			fq(mm, a, b2, c2, d2, nn, cor)
		if colide:
			cquad(a, b2, c2, d2)

## colisão de um tubo (prisma de seg lados com tampas)
func ctubo(a: Vector3, b2: Vector3, r: float, seg := 8) -> void:
	var d := b2 - a
	var L := d.length()
	if L < 0.01:
		return
	var zz := d / L
	var up := Vector3.UP if absf(zz.y) < 0.95 else Vector3.RIGHT
	var xx := up.cross(zz).normalized()
	var yy := zz.cross(xx).normalized()
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := (xx * cos(a0) + yy * sin(a0)) * r
		var d1 := (xx * cos(a1) + yy * sin(a1)) * r
		cquad(a + d0, a + d1, b2 + d1, b2 + d0)
		ctri(a, a + d0, a + d1)
		ctri(b2, b2 + d0, b2 + d1)

## colisão de um cilindro em pé (dois quadrados cruzados = octógono)
func ccil(p: Vector3, r: float, h: float) -> void:
	var s := r * 0.86
	K.col(Transform3D(T.basis.orthonormalized(), P(p + Vector3(0, h * 0.5, 0))), Vector3(s * 2, h, s * 2) * e)
	K.col(Transform3D(T.basis.orthonormalized() * Basis(Vector3.UP, PI * 0.25), P(p + Vector3(0, h * 0.5, 0))), Vector3(s * 2, h, s * 2) * e)

func _W(m: String) -> Array:
	return [m, m, m, m, m, m]

# ================================================================ vila
func caixa_agua() -> void:
	var ht := 7.0
	var cor_t: Color = [Color(0.78, 0.8, 0.8), Color(0.62, 0.7, 0.74), Color(0.86, 0.82, 0.72)][rng.randi() % 3]
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			vg("metal_escuro", Vector3(sx * 1.75, -0.3, sz * 1.75), Vector3(sx * 1.2, ht, sz * 1.2), 0.18, 0.18, Color.WHITE, true)
	# travessas em X em cada lado, duas alturas
	for i in 4:
		var a0 := TAU * i / 4.0 + PI * 0.25
		var a1 := a0 + PI * 0.5
		var c0 := Vector3(cos(a0), 0, sin(a0)) * 1.414
		var c1 := Vector3(cos(a1), 0, sin(a1)) * 1.414
		for lv in [[0.4, 3.6], [3.6, 6.8]]:
			var f0: float = lerpf(1.75, 1.2, float(lv[0]) / ht) / 1.0
			var f1: float = lerpf(1.75, 1.2, float(lv[1]) / ht) / 1.0
			vg("metal_escuro", c0 * f0 + Vector3(0, lv[0], 0), c1 * f1 + Vector3(0, lv[1], 0), 0.06, 0.06)
			vg("metal_escuro", c1 * f0 + Vector3(0, lv[0], 0), c0 * f1 + Vector3(0, lv[1], 0), 0.06, 0.06)
	# plataforma, tanque e tampa
	bx(["metal", "metal", "metal", "metal", "metal", "metal"], Vector3(-1.6, ht, -1.6), Vector3(1.6, ht + 0.12, 1.6), true, Color(0.55, 0.55, 0.55))
	corrimao(Vector3(-1.6, ht + 0.12, 1.6), Vector3(1.6, ht + 0.12, 1.6), 0.9, false)
	corrimao(Vector3(1.6, ht + 0.12, -1.6), Vector3(1.6, ht + 0.12, 1.6), 0.9, false)
	cil("metal", Vector3(0, ht + 0.12, 0), 1.45, 2.6, 16, cor_t, false)
	cil("metal", Vector3(0, ht + 2.72, 0), 1.55, 0.8, 16, cor_t * 0.9, true, 0.08)
	ccil(Vector3(0, ht, 0), 1.5, 3.5)
	# escada de marinheiro numa perna
	var la := Vector3(1.75, -0.3, 1.75)
	var lb := Vector3(1.2, ht, 1.2)
	var off := Vector3(0.25, 0, -0.25)
	vg("metal_escuro", la + off, lb + off, 0.04, 0.04)
	vg("metal_escuro", la - off, lb - off, 0.04, 0.04)
	for i in 22:
		var t := (i + 0.5) / 22.0
		var q := la.lerp(lb, t)
		vg("metal_escuro", q + off, q - off, 0.03, 0.03)

func poco() -> void:
	cil("pedra", Vector3.ZERO + Vector3(0, -0.3, 0), 1.0, 1.1, 14, Color(0.9, 0.82, 0.74), false)
	trn("pedra", Vector3(0, -0.3, 0), [Vector2(0.78, 1.1), Vector2(0.78, 0.0)], 14, Color(0.7, 0.64, 0.58), true)
	trn("pedra", Vector3(0, 0.8, 0), [Vector2(1.0, 0.0), Vector2(0.78, 0.0)], 14, Color(0.9, 0.82, 0.74))
	cil("borracha", Vector3(0, 0.25, 0), 0.78, 0.02, 14, Color(0.25, 0.3, 0.32), true)
	ccil(Vector3(0, -0.3, 0), 1.0, 1.1)
	for s: float in [-1.0, 1.0]:
		bx(_W("madeira_escura"), Vector3(s * 0.95 - 0.07, 0.0, -0.07), Vector3(s * 0.95 + 0.07, 2.1, 0.07), true)
	tb("madeira_escura", Vector3(-1.0, 1.75, 0), Vector3(1.0, 1.75, 0), 0.06, 8)
	# telhadinho de duas águas
	for s: float in [-1.0, 1.0]:
		var a := Vector3(-1.25, 2.05, 0)
		var b2 := Vector3(1.25, 2.05, 0)
		var c2 := Vector3(1.25, 1.65, s * 0.85)
		var d2 := Vector3(-1.25, 1.65, s * 0.85)
		fq("telha", a, b2, c2, d2, Vector3(0, 0.9, s * 0.42).normalized(), Color.WHITE, true)
	# corda e balde
	vg("tecido", Vector3(0.2, 1.72, 0), Vector3(0.2, 1.1, 0), 0.02, 0.02, Color(0.7, 0.6, 0.4))
	cil("madeira", Vector3(0.2, 0.82, 0), 0.16, 0.28, 8, Color(0.75, 0.62, 0.48), true, 0.19)

func banco_praca() -> void:
	for i in 3:
		bx(_W("madeira"), Vector3(-0.9, 0.42, -0.25 + i * 0.16), Vector3(0.9, 0.46, -0.13 + i * 0.16), false, Color(0.86, 0.7, 0.5))
	for i in 2:
		var y := 0.62 + i * 0.16
		var a := Vector3(-0.9, y, 0.27)
		bx(_W("madeira"), a, Vector3(0.9, y + 0.11, 0.31), false, Color(0.86, 0.7, 0.5))
	for s: float in [-0.75, 0.75]:
		bx(_W("metal_escuro"), Vector3(s - 0.03, -0.2, -0.25), Vector3(s + 0.03, 0.42, -0.19), false)
		bx(_W("metal_escuro"), Vector3(s - 0.03, -0.2, 0.22), Vector3(s + 0.03, 0.95, 0.28), false)
		bx(_W("metal_escuro"), Vector3(s - 0.03, 0.36, -0.25), Vector3(s + 0.03, 0.42, 0.28), false)
	_col(Vector3(-0.9, 0.0, -0.27), Vector3(0.9, 0.46, 0.31))

func coreto() -> void:
	var R := 4.2
	# dois degraus em octógono (colisão = dois quadrados cruzados)
	for nv in [[R + 0.6, -0.4, 0.3, "concreto"], [R, -0.2, 0.6, "ceramica"]]:
		var rr: float = nv[0]
		var y0: float = nv[1]
		var y1: float = nv[2]
		var mt: String = nv[3]
		var perfil := [Vector2(rr, y0), Vector2(rr, y1)]
		trn("concreto", Vector3.ZERO, perfil, 8, Color(0.9, 0.88, 0.84))
		# tampa de cima (leque)
		for i in 8:
			var a0 := TAU * (i + 0.5) / 8.0
			var a1 := TAU * (i + 1.5) / 8.0
			tq(mt, Vector3(0, y1, 0), Vector3(cos(a0) * rr, y1, sin(a0) * rr), Vector3(cos(a1) * rr, y1, sin(a1) * rr), Vector3.UP, Color(0.95, 0.92, 0.88))
		var s := rr * 0.9239 * 2.0
		K.col(Transform3D(T.basis.orthonormalized() * Basis(Vector3.UP, PI / 8.0), P(Vector3(0, (y0 + y1) * 0.5, 0))), Vector3(s, y1 - y0, s) * e)
		K.col(Transform3D(T.basis.orthonormalized() * Basis(Vector3.UP, PI / 8.0 + PI * 0.25), P(Vector3(0, (y0 + y1) * 0.5, 0))), Vector3(s, y1 - y0, s) * e)
	# colunas, guarda-corpo (menos na frente) e telhado em cone
	var H := 3.4
	var cor_c := Color(0.96, 0.94, 0.9)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var p := Vector3(cos(a), 0, sin(a)) * (R - 0.3)
		cil("pintura", p + Vector3(0, 0.6, 0), 0.12, H, 8, cor_c)
		ccil(p + Vector3(0, 0.6, 0), 0.13, H)
		var a1 := TAU * (i + 1.5) / 8.0
		var p1 := Vector3(cos(a1), 0, sin(a1)) * (R - 0.3)
		var frente := absf(((p + p1) * 0.5).normalized().dot(Vector3(0, 0, 1))) > 0.9 and (p + p1).z > 0.0
		if not frente:
			corrimao(p + Vector3(0, 0.6, 0), p1 + Vector3(0, 0.6, 0), 0.9, true, "pintura", cor_c)
	var yb := 0.6 + H
	var topo := Vector3(0, yb + 2.0, 0)
	for i in 8:
		var a0 := TAU * (i + 0.5) / 8.0
		var a1 := TAU * (i + 1.5) / 8.0
		var q0 := Vector3(cos(a0), 0, sin(a0)) * (R + 0.5) + Vector3(0, yb - 0.2, 0)
		var q1 := Vector3(cos(a1), 0, sin(a1)) * (R + 0.5) + Vector3(0, yb - 0.2, 0)
		var nn := (q1 - q0).cross(topo - q0).normalized()
		if nn.y < 0.0:
			nn = -nn
		tq("telha", q0, q1, topo, nn, Color(0.78, 0.36, 0.28))
		tq("madeira", q0 - Vector3(0, 0.06, 0), q1 - Vector3(0, 0.06, 0), topo - Vector3(0, 0.08, 0), -nn, Color(0.8, 0.74, 0.66))
		ctri(q0, q1, topo)
	cil("metal", topo - Vector3(0, 0.1, 0), 0.06, 0.8, 6, Color(0.5, 0.45, 0.3))

# ================================================================ posto
func placa_posto() -> void:
	tb("pintura", Vector3(0, -0.3, 0), Vector3(0, 7.6, 0), 0.22, 10, Color(0.85, 0.2, 0.16))
	ccil(Vector3(0, -0.3, 0), 0.25, 7.9)
	var uv := Rect2(0, 0.004, 1, 1.0 / 8.0 - 0.008)
	bx(["pintura", "pintura", "placas", "placas", "pintura", "pintura"], Vector3(-2.4, 7.2, -0.18), Vector3(2.4, 8.5, 0.18), true, Color.WHITE, {"uvr": uv})
	bx(_W("pintura"), Vector3(-2.5, 8.5, -0.22), Vector3(2.5, 8.62, 0.22), false, Color(0.85, 0.2, 0.16))
	# painel de preços (branco com tarjas)
	bx(_W("pintura"), Vector3(-1.4, 5.1, -0.14), Vector3(1.4, 7.0, 0.14), true, Color(0.97, 0.97, 0.95))
	for i in 3:
		var y := 5.3 + i * 0.55
		for s: float in [-1.0, 1.0]:
			bx(_W("metal_escuro"), Vector3(-1.2, y, s * 0.15 - 0.01), Vector3(1.2, y + 0.38, s * 0.15 + 0.01), false, Color(0.4, 0.4, 0.42))

func outdoor(x: float) -> void:
	for s: float in [-1.0, 1.0]:
		bx(_W("metal_escuro"), Vector3(s * 2.6 - 0.15, -0.4, -0.15), Vector3(s * 2.6 + 0.15, 4.6, 0.15), true)
	var band := 1 if x < 400.0 else 5
	var uv := Rect2(0, band / 8.0 + 0.004, 1, 1.0 / 8.0 - 0.008)
	bx(["metal", "metal", "placas", "metal", "metal", "metal"], Vector3(-4.2, 4.6, -0.12), Vector3(4.2, 7.4, 0.12), true, Color.WHITE, {"uvr": uv})
	bx(_W("metal_escuro"), Vector3(-4.3, 7.4, -0.16), Vector3(4.3, 7.52, 0.16), false)
	bx(_W("metal"), Vector3(-4.0, 4.4, 0.12), Vector3(4.0, 4.48, 0.9), false, Color(0.5, 0.5, 0.5))

func tanque_comb() -> void:
	var cor: Color = [Color(0.95, 0.95, 0.93), Color(0.86, 0.3, 0.22), Color(0.9, 0.84, 0.6)][rng.randi() % 3]
	for zs: float in [-2.2, 2.2]:
		bx(_W("concreto"), Vector3(-1.1, -0.4, zs - 0.3), Vector3(1.1, 0.55, zs + 0.3), true, Color(0.85, 0.83, 0.8))
	tb("metal", Vector3(0, 1.75, -3.6), Vector3(0, 1.75, 3.6), 1.3, 16, cor, false)
	for s: float in [-1.0, 1.0]:
		# tampas abauladas
		var c := Vector3(0, 1.75, s * 3.6)
		for i in 16:
			var a0 := TAU * i / 16.0
			var a1 := TAU * (i + 1) / 16.0
			var q0 := c + Vector3(cos(a0) * 1.3, sin(a0) * 1.3, 0)
			var q1 := c + Vector3(cos(a1) * 1.3, sin(a1) * 1.3, 0)
			tq("metal", q0, q1, c + Vector3(0, 0, s * 0.35), Vector3(0, 0, s), cor * 0.95)
	_col(Vector3(-1.3, 0.45, -3.9), Vector3(1.3, 3.05, 3.9))
	# escadinha e passarela em cima
	bx(_W("metal"), Vector3(-0.4, 3.05, -2.0), Vector3(0.4, 3.12, 2.0), false, Color(0.5, 0.5, 0.5))
	for i in 7:
		vg("metal_escuro", Vector3(1.32, 0.3 + i * 0.4, 0.0), Vector3(1.32, 0.3 + i * 0.4, 0.5), 0.03, 0.03)
	vg("metal_escuro", Vector3(1.35, 0.0, 0.0), Vector3(1.35, 3.0, 0.0), 0.04, 0.04)
	vg("metal_escuro", Vector3(1.35, 0.0, 0.5), Vector3(1.35, 3.0, 0.5), 0.04, 0.04)

func carro_velho() -> void:
	var cores := [Color(0.62, 0.5, 0.42), Color(0.5, 0.56, 0.6), Color(0.7, 0.56, 0.36), Color(0.48, 0.52, 0.42), Color(0.66, 0.42, 0.36)]
	var c: Color = cores[rng.randi() % cores.size()]
	var m := "ferrugem" if rng.randf() < 0.5 else "pintura"
	var sk := rng.randf_range(-0.25, 0.0)
	# carroceria baixa (afundada, sem rodas)
	var A := [Vector3(-0.88, 0.95 + sk, -2.15), Vector3(0.88, 0.95 + sk, -2.15), Vector3(0.88, 0.9 + sk, 2.15), Vector3(-0.88, 0.9 + sk, 2.15),
		Vector3(-0.9, 0.25 + sk, -2.2), Vector3(0.9, 0.25 + sk, -2.2), Vector3(0.9, 0.25 + sk, 2.2), Vector3(-0.9, 0.25 + sk, 2.2)]
	hexa(m, A, c)
	# cabine (vidros escuros nas laterais)
	var B := [Vector3(-0.72, 1.45 + sk, -0.9), Vector3(0.72, 1.45 + sk, -0.9), Vector3(0.72, 1.45 + sk, 0.5), Vector3(-0.72, 1.45 + sk, 0.5),
		Vector3(-0.85, 0.94 + sk, -1.3), Vector3(0.85, 0.94 + sk, -1.3), Vector3(0.85, 0.92 + sk, 1.1), Vector3(-0.85, 0.92 + sk, 1.1)]
	hexa([m, m, "metal_escuro", "metal_escuro", "metal_escuro", "metal_escuro"], B, c)
	# aros das rodas aparecendo
	for sx: float in [-0.92, 0.92]:
		for sz: float in [-1.35, 1.4]:
			tb("metal_escuro", Vector3(sx - 0.06, 0.3 + sk, sz), Vector3(sx + 0.06, 0.3 + sk, sz), 0.33, 10, Color(0.4, 0.36, 0.33))
	_col(Vector3(-0.9, 0.0, -2.2), Vector3(0.9, 1.45 + sk, 2.2))

# ================================================================ mina
func torre_mina() -> void:
	var H := 17.0
	var cm := Color(0.55, 0.32, 0.22)
	var base := [Vector3(-3, 0, -3), Vector3(3, 0, -3), Vector3(3, 0, 3), Vector3(-3, 0, 3)]
	var topo := [Vector3(-1.1, H, -1.1), Vector3(1.1, H, -1.1), Vector3(1.1, H, 1.1), Vector3(-1.1, H, 1.1)]
	for i in 4:
		vg("ferrugem", (base[i] as Vector3) + Vector3(0, -0.5, 0), topo[i], 0.35, 0.35, cm, true)
	# travessas e X por nível
	var nv := 5
	for j in nv:
		var t0 := float(j) / nv
		var t1 := float(j + 1) / nv
		for i in 4:
			var a0: Vector3 = (base[i] as Vector3).lerp(topo[i], t0)
			var b0: Vector3 = (base[(i + 1) % 4] as Vector3).lerp(topo[(i + 1) % 4], t0)
			var a1: Vector3 = (base[i] as Vector3).lerp(topo[i], t1)
			var b1: Vector3 = (base[(i + 1) % 4] as Vector3).lerp(topo[(i + 1) % 4], t1)
			vg("ferrugem", a1, b1, 0.18, 0.18, cm)
			vg("ferrugem", a0, b1, 0.1, 0.1, cm)
	# perna inclinada de escora (para trás)
	vg("ferrugem", Vector3(-1.0, H - 1.0, -1.0), Vector3(-2.0, -0.5, -10.0), 0.4, 0.4, cm, true)
	vg("ferrugem", Vector3(1.0, H - 1.0, -1.0), Vector3(2.0, -0.5, -10.0), 0.4, 0.4, cm, true)
	# plataforma em cima e a roda grande (polia)
	bx(_W("metal"), Vector3(-1.6, H, -1.6), Vector3(1.6, H + 0.15, 1.6), true, Color(0.45, 0.45, 0.45))
	var rc := Vector3(0, H + 2.0, 0)
	var nr := 20
	for i in nr:
		var a0 := TAU * i / nr
		var a1 := TAU * (i + 1) / nr
		tb("metal_escuro", rc + Vector3(-0.15, cos(a0) * 1.8, sin(a0) * 1.8), rc + Vector3(-0.15, cos(a1) * 1.8, sin(a1) * 1.8), 0.09, 6, Color.WHITE, false)
		if i % 4 == 0:
			vg("metal_escuro", rc + Vector3(-0.15, 0, 0), rc + Vector3(-0.15, cos(a0) * 1.8, sin(a0) * 1.8), 0.06, 0.06)
	tb("metal_escuro", rc + Vector3(-0.5, 0, 0), rc + Vector3(0.3, 0, 0), 0.16, 8)
	for s: float in [-1.0, 1.0]:
		vg("ferrugem", Vector3(-0.5, H + 0.15, s * 1.2), rc + Vector3(-0.5, 0, 0), 0.14, 0.14, cm)
	# cabo descendo
	vg("metal_escuro", rc + Vector3(-0.15, 0, 1.8), Vector3(-0.15, 0.5, 1.8), 0.04, 0.04)
	# casinha do poço embaixo
	bx(["zinco", "zinco", "zinco", "zinco", "zinco", "zinco"], Vector3(-2.2, -0.4, -2.2), Vector3(2.2, 3.0, 2.2), true, Color(0.75, 0.62, 0.5))

func esteira() -> void:
	var a := Vector3(0, 1.2, 9.0)
	var b2 := Vector3(0, 9.0, -9.0)
	var d := (b2 - a)
	var L := d.length()
	var dir := d / L
	var side := Vector3(1, 0, 0)
	var up := dir.cross(side).normalized()
	if up.y < 0.0:
		up = -up
	var w2 := 0.8
	# laterais da treliça
	for s: float in [-1.0, 1.0]:
		vg("ferrugem", a + side * s * w2, b2 + side * s * w2, 0.12, 0.5, Color(0.6, 0.4, 0.28))
	# correia (faixa escura)
	var p0 := a + up * 0.3 - side * (w2 - 0.1)
	var p1 := a + up * 0.3 + side * (w2 - 0.1)
	var p2 := b2 + up * 0.3 + side * (w2 - 0.1)
	var p3 := b2 + up * 0.3 - side * (w2 - 0.1)
	fq("borracha", p0, p1, p2, p3, up, Color(0.3, 0.3, 0.3), true)
	cquad(p0, p1, p2, p3)
	# pés
	for i in 4:
		var t := (i + 0.5) / 4.0
		var q := a.lerp(b2, t)
		for s: float in [-1.0, 1.0]:
			vg("ferrugem", Vector3(q.x + s * w2, -0.5, q.z), q + side * s * w2, 0.16, 0.16, Color(0.6, 0.4, 0.28), true)
	# casinha de cima (moega)
	bx(_W("zinco"), b2 + Vector3(-1.4, -1.0, -2.5), b2 + Vector3(1.4, 1.6, 0.0), true, Color(0.7, 0.6, 0.5))

func monte_minerio() -> void:
	K.pedra("cascalho", P(Vector3(0, -0.6, 0)), 3.6 * e, rng.randi(), 0.42, 1, Color(0.62, 0.52, 0.46))
	var rr := 3.6 * e
	# colisão: pirâmide baixa de 8 lados
	var top := P(Vector3(0, 1.0, 0))
	for i in 8:
		var a0 := TAU * i / 8.0
		var a1 := TAU * (i + 1) / 8.0
		K.col_tri(P(Vector3(cos(a0) * 3.6, -0.6, sin(a0) * 3.6)), P(Vector3(cos(a1) * 3.6, -0.6, sin(a1) * 3.6)), top)

func vagonete() -> void:
	var c := Color(0.6, 0.42, 0.3)
	# caçamba aberta (paredes finas, dentro escuro)
	var h0 := 0.45
	var h1 := 1.2
	bx(_W("ferrugem"), Vector3(-0.55, h0, -0.8), Vector3(0.55, h0 + 0.08, 0.8), false, c)
	for s: float in [-1.0, 1.0]:
		bx(_W("ferrugem"), Vector3(s * 0.55 - 0.04, h0, -0.8), Vector3(s * 0.55 + 0.04, h1, 0.8), false, c)
		bx(_W("ferrugem"), Vector3(-0.55, h0, s * 0.8 - 0.04), Vector3(0.55, h1, s * 0.8 + 0.04), false, c)
	bx(_W("cascalho"), Vector3(-0.5, h1 - 0.25, -0.75), Vector3(0.5, h1 - 0.18, 0.75), false, Color(0.55, 0.48, 0.44))
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			tb("metal_escuro", Vector3(sx - 0.05, 0.22, sz), Vector3(sx + 0.05, 0.22, sz), 0.22, 8)
	_col(Vector3(-0.6, 0.0, -0.85), Vector3(0.6, h1, 0.85))

# ================================================================ estação
func vagao() -> void:
	var cores := [Color(0.6, 0.32, 0.24), Color(0.42, 0.46, 0.5), Color(0.58, 0.5, 0.36), Color(0.36, 0.42, 0.34)]
	var c: Color = cores[rng.randi() % cores.size()]
	var L := 13.0
	var W := 1.45
	var y0 := 1.15
	var y1 := 3.9
	# caixa (laterais de zinco pintado), teto curvo baixo
	bx(["zinco", "zinco", "metal", "metal", "", "metal_escuro"], Vector3(-L * 0.5, y0, -W), Vector3(L * 0.5, y1, W), false, c)
	_col(Vector3(-L * 0.5, y0, -W), Vector3(L * 0.5, y1 + 0.3, W))
	var segs := 6
	for i in segs:
		var a0 := PI * i / segs
		var a1 := PI * (i + 1) / segs
		var q0 := Vector3(0, y1 + sin(a0) * 0.3, -cos(a0) * W)
		var q1 := Vector3(0, y1 + sin(a1) * 0.3, -cos(a1) * W)
		var nn := Vector3(0, sin((a0 + a1) * 0.5), -cos((a0 + a1) * 0.5))
		fq("metal", q0 + Vector3(-L * 0.5 - 0.05, 0, 0), q0 + Vector3(L * 0.5 + 0.05, 0, 0), q1 + Vector3(L * 0.5 + 0.05, 0, 0), q1 + Vector3(-L * 0.5 - 0.05, 0, 0), nn, c * 0.85)
	for s: float in [-1.0, 1.0]:
		for i in segs:
			var a0 := PI * i / segs
			var a1 := PI * (i + 1) / segs
			tq("metal", Vector3(s * L * 0.5, y1, 0), Vector3(s * L * 0.5, y1 + sin(a0) * 0.3, -cos(a0) * W), Vector3(s * L * 0.5, y1 + sin(a1) * 0.3, -cos(a1) * W), Vector3(s, 0, 0), c * 0.85)
	# portas de correr (dos dois lados) e frisos
	for s: float in [-1.0, 1.0]:
		bx(_W("metal"), Vector3(-1.2, y0 + 0.1, s * W - 0.04), Vector3(1.2, y1 - 0.15, s * W + 0.04), false, c * 0.8)
		bx(_W("metal_escuro"), Vector3(-1.5, y1 - 0.2, s * W - 0.06), Vector3(1.5, y1 - 0.12, s * W + 0.06), false)
		for i in 9:
			var x := -L * 0.5 + 0.6 + i * (L - 1.2) / 8.0
			if absf(x) < 1.5:
				continue
			bx(_W("metal"), Vector3(x - 0.05, y0, s * W - 0.03), Vector3(x + 0.05, y1, s * W + 0.03), false, c * 0.75)
	# chassi, truques e rodas (em cima do trilho, bitola 1,6 m)
	bx(_W("metal_escuro"), Vector3(-L * 0.5 - 0.3, y0 - 0.3, -0.9), Vector3(L * 0.5 + 0.3, y0, 0.9), false)
	for bxp: float in [-L * 0.32, L * 0.32]:
		bx(_W("metal_escuro"), Vector3(bxp - 1.3, 0.35, -0.95), Vector3(bxp + 1.3, 0.85, 0.95), true)
		for dx: float in [-0.85, 0.85]:
			for s: float in [-0.8, 0.8]:
				tb("metal_escuro", Vector3(bxp + dx, 0.42, s - 0.06), Vector3(bxp + dx, 0.42, s + 0.06), 0.42, 10, Color(0.45, 0.42, 0.4))
	# engates
	for s: float in [-1.0, 1.0]:
		bx(_W("metal_escuro"), Vector3(s * (L * 0.5 + 0.3), y0 - 0.25, -0.15), Vector3(s * (L * 0.5 + 0.75), y0 - 0.05, 0.15), false)

# ================================================================ base militar
## muro em volta da base (os portões ficam onde a estrada cruza)
func muro_base() -> void:
	T = Transform3D()
	e = 1.0
	var x0 := 520.0
	var x1 := 720.0
	var z0 := 606.0
	var z1 := 770.0
	var lados := [[Vector2(x0, z0), Vector2(x1, z0)], [Vector2(x1, z0), Vector2(x1, z1)], [Vector2(x1, z1), Vector2(x0, z1)], [Vector2(x0, z1), Vector2(x0, z0)]]
	for L in lados:
		var a: Vector2 = L[0]
		var b2: Vector2 = L[1]
		var comp := a.distance_to(b2)
		var dir := (b2 - a) / comp
		# portões: onde alguma estrada cruza este lado
		var gates := []
		for est in estradas:
			var pts: Array = est[0]
			for i in pts.size() - 1:
				var q0: Vector2 = pts[i]
				var q1: Vector2 = pts[i + 1]
				var hit = Geometry2D.segment_intersects_segment(a, b2, q0, q1)
				if hit != null:
					gates.append((hit as Vector2 - a).dot(dir))
		var t := 0.0
		var passo := 4.0
		while t < comp - 0.01:
			var t1 := minf(t + passo, comp)
			var meio := (t + t1) * 0.5
			var no_portao := false
			for g in gates:
				if absf(meio - float(g)) < 5.5:
					no_portao = true
			var p0 := a + dir * t
			var p1 := a + dir * t1
			if not no_portao:
				var h0 := float(alt.call(p0.x, p0.y))
				var h1 := float(alt.call(p1.x, p1.y))
				var hb := minf(h0, h1) - 0.6
				var ht := (h0 + h1) * 0.5 + 2.7
				var n2 := Vector2(-dir.y, dir.x)
				var c0 := Vector3(p0.x, hb, p0.y)
				var c1 := Vector3(p1.x, ht, p1.y)
				var cen := (Vector3(p0.x, 0, p0.y) + Vector3(p1.x, 0, p1.y)) * 0.5
				var ang := atan2(-dir.y, dir.x)
				var xf := Transform3D(Basis(Vector3.UP, ang), Vector3(cen.x, (hb + ht) * 0.5, cen.z))
				var sz := Vector3(t1 - t + 0.02, ht - hb, 0.3)
				K.caixa(["concreto", "concreto", "concreto", "concreto", "concreto", "concreto"], xf, sz, Color(0.86, 0.84, 0.78))
				K.col(xf, sz)
				# capa e arame farpado (dois fios em cima)
				var xf2 := Transform3D(Basis(Vector3.UP, ang), Vector3(cen.x, ht + 0.06, cen.z))
				K.caixa("concreto", xf2, Vector3(t1 - t + 0.02, 0.12, 0.42), Color(0.92, 0.9, 0.86))
				for k in 2:
					var yk := ht + 0.35 + k * 0.25
					K.viga("metal_escuro", Vector3(p0.x, yk, p0.y), Vector3(p1.x, yk, p1.y), 0.03, 0.03)
				K.viga("metal_escuro", Vector3(p0.x, ht, p0.y), Vector3(p0.x, ht + 0.75, p0.y), 0.05, 0.05)
			t = t1
		# guaritas e cancela nos portões
		for g in gates:
			var pg := a + dir * float(g)
			var n2 := Vector2(-dir.y, dir.x)
			var pb := pg + dir * 7.5 + n2 * 2.5
			var hg := float(alt.call(pb.x, pb.y))
			var ang := atan2(-dir.y, dir.x)
			T = Transform3D(Basis(Vector3.UP, ang), Vector3(pb.x, hg, pb.y))
			bx(_W("concreto"), Vector3(-1.5, -0.5, -1.5), Vector3(1.5, 2.6, 1.5), true, Color(0.84, 0.82, 0.76))
			bx(_W("concreto"), Vector3(-1.8, 2.6, -1.8), Vector3(1.8, 2.8, 1.8), true, Color(0.9, 0.88, 0.84))
			T = Transform3D(Basis(Vector3.UP, ang), Vector3(pg.x, float(alt.call(pg.x, pg.y)), pg.y))
			bx(_W("pintura"), Vector3(4.6, -0.3, -0.15), Vector3(4.9, 1.1, 0.15), false, Color(0.9, 0.9, 0.88))
			for i in 8:
				var cor := Color(0.85, 0.15, 0.12) if i % 2 == 0 else Color(0.96, 0.96, 0.94)
				bx(_W("pintura"), Vector3(4.6 - (i + 1) * 1.1, 0.95, -0.06), Vector3(4.6 - i * 1.1, 1.1, 0.06), false, cor)
			T = Transform3D()

## heliponto: placa de concreto com o H por cima do chão (segue o terreno)
func heliponto(x: float, z: float) -> void:
	T = Transform3D()
	var R := 10.0
	var n := 10
	for j in n:
		for i in n:
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var v0 := float(j) / n
			var v1 := float(j + 1) / n
			var q := []
			for uv in [[u0, v0], [u1, v0], [u1, v1], [u0, v1]]:
				var px: float = x - R + uv[0] * 2 * R
				var pz: float = z - R + uv[1] * 2 * R
				q.append(Vector3(px, float(alt.call(px, pz)) + 0.03, pz))
			K.quad("heli", q[0], q[1], q[2], q[3], Vector3.UP, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
	# luzes de borda
	for i in 12:
		var a := TAU * i / 12.0
		var px := x + cos(a) * (R + 0.6)
		var pz := z + sin(a) * (R + 0.6)
		K.cilindro("pintura", Vector3(px, float(alt.call(px, pz)) - 0.1, pz), 0.12, 0.3, 6, Color(0.95, 0.8, 0.2))

func torre_radio() -> void:
	var H := 32.0
	var r := 0.75
	var pernas := []
	for i in 3:
		var a := TAU * i / 3.0
		pernas.append(Vector3(cos(a) * r, 0, sin(a) * r))
	var nv := int(H / 2.0)
	for j in nv:
		var y0 := j * 2.0
		var y1 := y0 + 2.0
		var cor := Color(0.85, 0.18, 0.14) if (j / 2) % 2 == 0 else Color(0.95, 0.95, 0.93)
		for i in 3:
			var p: Vector3 = pernas[i]
			var q: Vector3 = pernas[(i + 1) % 3]
			vg("pintura", p + Vector3(0, y0, 0), p + Vector3(0, y1, 0), 0.08, 0.08, cor)
			vg("pintura", p + Vector3(0, y0, 0), q + Vector3(0, y1, 0), 0.04, 0.04, cor)
			vg("pintura", q + Vector3(0, y1, 0), p + Vector3(0, y1, 0), 0.04, 0.04, cor)
	ccil(Vector3(0, -0.3, 0), r + 0.1, H)
	# antenas no topo e luz
	cil("metal", Vector3(0, H, 0), 0.05, 4.0, 6, Color(0.7, 0.7, 0.7))
	for i in 2:
		bx(_W("pintura"), Vector3(-0.3, H - 3.0 - i * 2.5, -0.5), Vector3(0.3, H - 1.8 - i * 2.5, 0.5), false, Color(0.92, 0.92, 0.9))
	# cabos de sustentação
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var ch := Vector3(cos(a) * 14.0, -0.2, sin(a) * 14.0)
		vg("metal_escuro", Vector3(0, H * 0.7, 0), ch, 0.03, 0.03)
		bx(_W("concreto"), ch + Vector3(-0.4, -0.4, -0.4), ch + Vector3(0.4, 0.3, 0.4), false, Color(0.8, 0.78, 0.74))
	# casinha dos equipamentos
	bx(["bloco", "bloco", "bloco", "bloco", "concreto", "concreto"], Vector3(2.0, -0.4, -1.4), Vector3(4.8, 2.5, 1.4), true, Color(0.86, 0.85, 0.82))

func conteiner() -> void:
	var cores := [Color(0.72, 0.24, 0.18), Color(0.2, 0.36, 0.56), Color(0.3, 0.46, 0.32), Color(0.85, 0.52, 0.2), Color(0.6, 0.6, 0.58), Color(0.5, 0.3, 0.45)]
	var c: Color = cores[rng.randi() % cores.size()]
	var L := 6.06
	var W := 2.44
	var H := 2.59
	bx(["metal", "metal", "zinco", "zinco", "metal", "metal_escuro"], Vector3(-W * 0.5, 0.0, -L * 0.5), Vector3(W * 0.5, H, L * 0.5), true, c)
	# portas no fundo (+x local = ponta)
	for s: float in [-1.0, 1.0]:
		bx(_W("metal"), Vector3(-W * 0.5 + 0.08, 0.1, s * (L * 0.5) - 0.02 * s), Vector3(W * 0.5 - 0.08, H - 0.1, s * (L * 0.5) + 0.02 * s), false, c * 0.9)
	for i in 4:
		var xx := -0.85 + i * 0.57
		bx(_W("metal_escuro"), Vector3(xx - 0.02, 0.15, L * 0.5 + 0.02), Vector3(xx + 0.02, H - 0.15, L * 0.5 + 0.06), false)
	# cantos reforçados
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			bx(_W("metal_escuro"), Vector3(sx * W * 0.5 - 0.09, 0.0, sz * L * 0.5 - 0.09), Vector3(sx * W * 0.5 + 0.09, H + 0.02, sz * L * 0.5 + 0.09), false, Color(0.6, 0.6, 0.6))

func sacos() -> void:
	var L := 4.0
	bx(["sacos", "sacos", "sacos", "sacos", "sacos", "terra_piso"], Vector3(-L * 0.5, -0.3, -0.35), Vector3(L * 0.5, 1.05, 0.35), true, Color(0.95, 0.9, 0.8))
	bx(_W("sacos"), Vector3(-L * 0.5 + 0.2, 1.05, -0.28), Vector3(L * 0.5 - 0.2, 1.25, 0.28), false, Color(0.9, 0.86, 0.76))

# ================================================================ cemitério de aviões
func aviao_grande() -> void:
	var cores := [[Color(0.95, 0.95, 0.94), Color(0.2, 0.34, 0.62)], [Color(0.92, 0.92, 0.9), Color(0.74, 0.18, 0.16)],
		[Color(0.86, 0.86, 0.84), Color(0.2, 0.5, 0.4)], [Color(0.75, 0.76, 0.78), Color(0.85, 0.55, 0.18)]]
	var cc: Array = cores[rng.randi() % cores.size()]
	var cb: Color = cc[0]
	var cf: Color = cc[1]
	var yc := 3.0
	var R := 2.0
	var z0 := -15.0
	var z1 := 14.0
	# fuselagem, nariz e cauda
	tb("aluminio", Vector3(0, yc, z0), Vector3(0, yc, z1), R, 14, cb, false)
	tb("aluminio", Vector3(0, yc, z1), Vector3(0, yc - 0.35, z1 + 3.2), R, 14, cb, true, 0.35)
	tb("aluminio", Vector3(0, yc, z0), Vector3(0, yc + 1.1, z0 - 5.5), R, 14, cb, true, 0.35)
	ctubo(Vector3(0, yc, z0 - 4.0), Vector3(0, yc, z1 + 2.5), R, 8)
	# faixa colorida e janelas (dos dois lados)
	for s: float in [-1.0, 1.0]:
		var xs: float = s * (R + 0.005)
		fq("pintura", Vector3(xs, yc - 0.15, z0 + 1.0), Vector3(xs, yc - 0.15, z1 + 0.5), Vector3(xs, yc + 0.18, z1 + 0.5), Vector3(xs, yc + 0.18, z0 + 1.0), Vector3(s, 0, 0), cf)
		fq("metal_escuro", Vector3(xs, yc + 0.42, z0 + 2.0), Vector3(xs, yc + 0.42, z1 - 1.0), Vector3(xs, yc + 0.68, z1 - 1.0), Vector3(xs, yc + 0.68, z0 + 2.0), Vector3(s, 0, 0), Color(0.5, 0.55, 0.6))
	# janelas da cabine
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 0.4, yc + 0.85, z1 + 1.6)
		var b2 := Vector3(s * 1.25, yc + 0.7, z1 + 1.1)
		tq("metal_escuro", a, b2, Vector3(s * 0.4, yc + 0.5, z1 + 2.1), Vector3(s * 0.4, 0.8, 0.5).normalized(), Color(0.4, 0.45, 0.5))
	# asas (enflechadas, com diedro) e motores
	for s: float in [-1.0, 1.0]:
		var rt0 := Vector3(s * 1.6, yc - 1.2, 2.5)
		var rt1 := Vector3(s * 1.6, yc - 1.2, -4.5)
		var tp0 := Vector3(s * 15.0, yc - 0.3, -4.5)
		var tp1 := Vector3(s * 15.0, yc - 0.3, -6.8)
		var A := [rt0 + Vector3(0, 0.3, 0), tp0 + Vector3(0, 0.08, 0), tp1 + Vector3(0, 0.08, 0), rt1 + Vector3(0, 0.3, 0),
			rt0 - Vector3(0, 0.25, 0), tp0 - Vector3(0, 0.06, 0), tp1 - Vector3(0, 0.06, 0), rt1 - Vector3(0, 0.25, 0)]
		hexa("aluminio", A, cb * 0.96, true)
		var ex := s * 6.0
		var ez := 0.6
		var ey := yc - 1.9
		if rng.randf() < 0.8:
			tb("aluminio", Vector3(ex, ey, ez + 2.0), Vector3(ex, ey, ez - 2.2), 0.95, 12, cb * 0.9, false, 0.75)
			fq("metal_escuro", Vector3(ex - 0.8, ey - 0.8, ez + 2.01), Vector3(ex + 0.8, ey - 0.8, ez + 2.01), Vector3(ex + 0.8, ey + 0.8, ez + 2.01), Vector3(ex - 0.8, ey + 0.8, ez + 2.01), Vector3(0, 0, 1), Color(0.3, 0.3, 0.32))
			vg("aluminio", Vector3(ex, ey + 0.8, ez + 0.5), Vector3(ex, yc - 0.95 + absf(ex) / 15.0 * 0.9, ez - 0.5), 0.3, 0.6, cb * 0.9)
			ctubo(Vector3(ex, ey, ez + 2.0), Vector3(ex, ey, ez - 2.2), 0.95, 6)
	# cauda: deriva e estabilizadores
	var D := [Vector3(0, yc + 1.6, z0 - 1.0), Vector3(0, yc + 7.0, z0 - 4.8), Vector3(0, yc + 7.0, z0 - 6.8), Vector3(0, yc + 1.6, z0 - 6.2),
		Vector3(0, yc + 1.6, z0 - 1.0), Vector3(0, yc + 7.0, z0 - 4.8), Vector3(0, yc + 7.0, z0 - 6.8), Vector3(0, yc + 1.6, z0 - 6.2)]
	for i in 4:
		D[i] = (D[i] as Vector3) + Vector3(0.22 if i < 2 or i == 3 else 0.08, 0, 0)
		D[i + 4] = (D[i + 4] as Vector3) - Vector3(0.22 if i < 2 or i == 3 else 0.08, 0, 0)
	# (deriva: 0-3 lado +x, 4-7 lado -x)
	var Dv := [D[0], D[1], D[2], D[3], D[4], D[5], D[6], D[7]]
	hexa("aluminio", Dv, cf, true)
	for s: float in [-1.0, 1.0]:
		var A := [Vector3(s * 0.8, yc + 0.9, z0 - 2.5), Vector3(s * 6.5, yc + 1.2, z0 - 5.2), Vector3(s * 6.5, yc + 1.2, z0 - 6.4), Vector3(s * 0.8, yc + 0.9, z0 - 5.8),
			Vector3(s * 0.8, yc + 0.65, z0 - 2.5), Vector3(s * 6.5, yc + 1.08, z0 - 5.2), Vector3(s * 6.5, yc + 1.08, z0 - 6.4), Vector3(s * 0.8, yc + 0.65, z0 - 5.8)]
		hexa("aluminio", A, cb * 0.95)
	# trem de pouso
	for s: float in [-1.0, 1.0]:
		vg("metal_escuro", Vector3(s * 3.2, 0.55, -1.0), Vector3(s * 3.2, yc - 1.2, -1.0), 0.2, 0.2, Color.WHITE, true)
		tb("borracha", Vector3(s * 3.2 - 0.35, 0.55, -1.0), Vector3(s * 3.2 + 0.35, 0.55, -1.0), 0.55, 10)
	vg("metal_escuro", Vector3(0, 0.45, z1 - 1.0), Vector3(0, yc - 1.6, z1 - 1.0), 0.15, 0.15, Color.WHITE, true)
	tb("borracha", Vector3(-0.25, 0.45, z1 - 1.0), Vector3(0.25, 0.45, z1 - 1.0), 0.45, 10)

func aviao_pequeno() -> void:
	var cores := [[Color(0.95, 0.95, 0.94), Color(0.75, 0.2, 0.16)], [Color(0.95, 0.85, 0.35), Color(0.25, 0.25, 0.28)],
		[Color(0.92, 0.94, 0.96), Color(0.2, 0.36, 0.66)], [Color(0.6, 0.68, 0.56), Color(0.92, 0.92, 0.88)]]
	var cc: Array = cores[rng.randi() % cores.size()]
	var cb: Color = cc[0]
	var cf: Color = cc[1]
	var yc := 1.45
	tb("aluminio", Vector3(0, yc, 3.0), Vector3(0, yc + 0.25, -4.2), 0.72, 10, cb, true, 0.18)
	tb("aluminio", Vector3(0, yc, 3.0), Vector3(0, yc - 0.05, 3.9), 0.72, 10, cf, true, 0.42)
	ctubo(Vector3(0, yc, 3.9), Vector3(0, yc + 0.2, -4.0), 0.7, 6)
	# hélice (duas pás) torta
	var ang := rng.randf() * PI
	var dv := Vector3(cos(ang), sin(ang), 0)
	vg("metal_escuro", Vector3(0, yc - 0.05, 3.95) - dv * 0.95, Vector3(0, yc - 0.05, 3.95) + dv * 0.95, 0.14, 0.03)
	# janelas
	for s: float in [-1.0, 1.0]:
		fq("metal_escuro", Vector3(s * 0.72, yc + 0.05, 1.9), Vector3(s * 0.72, yc + 0.05, 0.4), Vector3(s * 0.66, yc + 0.5, 0.5), Vector3(s * 0.66, yc + 0.5, 1.8), Vector3(s, 0.2, 0).normalized(), Color(0.45, 0.5, 0.55))
	# asa alta e escoras
	var A := [Vector3(-5.6, yc + 0.85, 2.1), Vector3(5.6, yc + 0.85, 2.1), Vector3(5.6, yc + 0.85, 0.5), Vector3(-5.6, yc + 0.85, 0.5),
		Vector3(-5.6, yc + 0.7, 2.1), Vector3(5.6, yc + 0.7, 2.1), Vector3(5.6, yc + 0.7, 0.5), Vector3(-5.6, yc + 0.7, 0.5)]
	hexa("aluminio", A, cb, true)
	for s: float in [-1.0, 1.0]:
		vg("metal", Vector3(s * 0.6, yc - 0.4, 1.3), Vector3(s * 3.0, yc + 0.7, 1.3), 0.06, 0.12, Color(0.6, 0.6, 0.6))
		fq("pintura", Vector3(s * 5.6, yc + 0.851, 2.1), Vector3(s * 4.6, yc + 0.851, 2.1), Vector3(s * 4.6, yc + 0.851, 0.5), Vector3(s * 5.6, yc + 0.851, 0.5), Vector3.UP, cf)
	# cauda
	var D := [Vector3(0.05, yc + 0.4, -3.2), Vector3(0.05, yc + 1.7, -3.9), Vector3(0.05, yc + 1.7, -4.5), Vector3(0.05, yc + 0.4, -4.4),
		Vector3(-0.05, yc + 0.4, -3.2), Vector3(-0.05, yc + 1.7, -3.9), Vector3(-0.05, yc + 1.7, -4.5), Vector3(-0.05, yc + 0.4, -4.4)]
	hexa("aluminio", D, cf)
	var Eh := [Vector3(-1.8, yc + 0.32, -3.6), Vector3(1.8, yc + 0.32, -3.6), Vector3(1.8, yc + 0.32, -4.4), Vector3(-1.8, yc + 0.32, -4.4),
		Vector3(-1.8, yc + 0.26, -3.6), Vector3(1.8, yc + 0.26, -3.6), Vector3(1.8, yc + 0.26, -4.4), Vector3(-1.8, yc + 0.26, -4.4)]
	hexa("aluminio", Eh, cb)
	# trem
	for s: float in [-1.0, 1.0]:
		vg("metal_escuro", Vector3(s * 0.4, yc - 0.6, 1.6), Vector3(s * 1.1, 0.32, 1.6), 0.07, 0.07)
		tb("borracha", Vector3(s * 1.1 - 0.1, 0.3, 1.6), Vector3(s * 1.1 + 0.1, 0.3, 1.6), 0.3, 8)
	tb("borracha", Vector3(-0.05, 0.15, -3.9), Vector3(0.05, 0.15, -3.9), 0.15, 6)

# ================================================================ oásis
func tenda() -> void:
	var cores := [Color(0.92, 0.86, 0.72), Color(0.82, 0.58, 0.42), Color(0.7, 0.62, 0.5), Color(0.9, 0.78, 0.56)]
	var c: Color = cores[rng.randi() % cores.size()]
	var hw2 := 3.0
	var hd2 := 2.2
	var hp := 1.1
	var hr := 2.7
	# telhado de duas águas (lona dos dois lados)
	for s: float in [-1.0, 1.0]:
		var a := Vector3(-hw2 - 0.2, hr, 0)
		var b2 := Vector3(hw2 + 0.2, hr, 0)
		var c2 := Vector3(hw2 + 0.2, hp, s * (hd2 + 0.3))
		var d2 := Vector3(-hw2 - 0.2, hp, s * (hd2 + 0.3))
		var nn := Vector3(0, hd2 + 0.3, s * (hr - hp)).normalized()
		fq("lona", a, b2, c2, d2, nn, c)
		fq("lona", a, b2, c2, d2, -nn, c * 0.8)
		cquad(a, b2, c2, d2)
	# paredes baixas atrás e dos lados (frente aberta = +x)
	fq("lona", Vector3(-hw2, 0, -hd2), Vector3(-hw2, 0, hd2), Vector3(-hw2, hp, hd2 + 0.25), Vector3(-hw2, hp, -hd2 - 0.25), Vector3(-1, 0, 0), c, true)
	for s: float in [-1.0, 1.0]:
		fq("lona", Vector3(-hw2, 0, s * hd2), Vector3(hw2, 0, s * hd2), Vector3(hw2, hp, s * (hd2 + 0.25)), Vector3(-hw2, hp, s * (hd2 + 0.25)), Vector3(0, 0, s), c, true)
		_col(Vector3(-hw2, 0, s * hd2 - 0.05), Vector3(hw2, hp, s * hd2 + 0.05))
	tq("lona", Vector3(-hw2, hp, -hd2 - 0.25), Vector3(-hw2, hp, hd2 + 0.25), Vector3(-hw2, hr, 0), Vector3(-1, 0, 0), c, true)
	_col(Vector3(-hw2 - 0.05, 0, -hd2), Vector3(-hw2 + 0.05, hp, hd2))
	# mastros e tapete
	for xx: float in [-hw2, 0.0, hw2]:
		cil("madeira_escura", Vector3(xx, -0.2, 0), 0.06, hr + 0.25, 6)
	bx(_W("tecido"), Vector3(-hw2 + 0.4, 0.0, -hd2 + 0.4), Vector3(hw2 - 0.6, 0.03, hd2 - 0.4), false, Color(0.75, 0.32, 0.24))
	K.ponto_loot(P(Vector3(-1.0, 0.08, 0.5)))
	conta.loot += 1

# ================================================================ fazenda
func silo() -> void:
	var R := 3.0
	var H := 11.0
	cil("concreto", Vector3(0, -0.5, 0), R + 0.3, 0.9, 16, Color(0.82, 0.8, 0.76))
	cil("zinco", Vector3(0, 0.4, 0), R, H, 18, Color(0.86, 0.88, 0.88), false)
	cil("zinco", Vector3(0, H + 0.4, 0), R + 0.1, 1.6, 18, Color(0.8, 0.82, 0.82), true, 0.4)
	ccil(Vector3(0, -0.5, 0), R, H + 2.5)
	# anéis e escada
	for i in 5:
		cil("metal", Vector3(0, 0.4 + (i + 1) * H / 6.0, 0), R + 0.03, 0.08, 18, Color(0.6, 0.6, 0.6), false)
	for s: float in [-0.25, 0.25]:
		vg("metal_escuro", Vector3(s, 0.4, R + 0.25), Vector3(s, H + 0.4, R + 0.25), 0.04, 0.04)
	for i in int(H / 0.4):
		vg("metal_escuro", Vector3(-0.25, 0.6 + i * 0.4, R + 0.25), Vector3(0.25, 0.6 + i * 0.4, R + 0.25), 0.03, 0.03)

func cata_vento() -> void:
	var H := 9.0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			vg("madeira_escura", Vector3(sx * 1.3, -0.3, sz * 1.3), Vector3(sx * 0.25, H, sz * 0.25), 0.12, 0.12, Color(0.8, 0.76, 0.7), true)
	for j in 4:
		var y := 1.0 + j * 2.0
		var f := lerpf(1.3, 0.25, y / H)
		for i in 4:
			var a0 := TAU * i / 4.0 + PI * 0.25
			var a1 := a0 + PI * 0.5
			vg("madeira_escura", Vector3(cos(a0), 0, sin(a0)) * f * 1.414 + Vector3(0, y, 0), Vector3(cos(a1), 0, sin(a1)) * f * 1.414 + Vector3(0, y, 0), 0.07, 0.07, Color(0.8, 0.76, 0.7))
	# roda de pás (de frente para +z) e leme
	var c := Vector3(0, H + 0.4, 0.5)
	var np := 18
	for i in np:
		var a := TAU * i / np
		var d := Vector3(cos(a), sin(a), 0)
		var dt := Vector3(-sin(a), cos(a), 0)
		var p0 := c + d * 0.4
		var p1 := c + d * 1.6
		fq("metal", p0 - dt * 0.08, p0 + dt * 0.1, p1 + dt * 0.22 + Vector3(0, 0, -0.08), p1 - dt * 0.15, Vector3(0, 0, 1), Color(0.8, 0.8, 0.8), true)
	tb("metal", c + Vector3(0, 0, 0.1), c + Vector3(0, 0, -0.6), 0.12, 8, Color(0.5, 0.5, 0.5))
	vg("metal", c + Vector3(0, 0, -0.5), c + Vector3(0, 0, -2.6), 0.06, 0.06, Color(0.6, 0.6, 0.6))
	fq("metal", c + Vector3(0, -0.5, -1.8), c + Vector3(0, -0.5, -3.0), c + Vector3(0, 0.6, -3.2), c + Vector3(0, 0.4, -1.9), Vector3(1, 0, 0), Color(0.85, 0.82, 0.76), true)
	vg("metal_escuro", c + Vector3(0, -0.2, -0.4), Vector3(0, 0.5, 0), 0.04, 0.04)

func feno() -> void:
	tb("tecido", Vector3(-0.6, 0.7, 0), Vector3(0.6, 0.7, 0), 0.72, 12, Color(0.98, 0.84, 0.48))
	_col(Vector3(-0.6, 0.0, -0.7), Vector3(0.6, 1.4, 0.7))

func trator() -> void:
	var cores := [Color(0.72, 0.2, 0.16), Color(0.3, 0.48, 0.26), Color(0.86, 0.6, 0.18), Color(0.3, 0.36, 0.5)]
	var c: Color = cores[rng.randi() % cores.size()]
	# rodas grandes atrás e pequenas na frente
	for s: float in [-1.0, 1.0]:
		tb("borracha", Vector3(s * 0.95, 0.85, -0.9), Vector3(s * 1.45, 0.85, -0.9), 0.85, 14)
		tb("metal", Vector3(s * 1.46, 0.85, -0.9), Vector3(s * 1.47, 0.85, -0.9), 0.45, 10, c * 0.9)
		tb("borracha", Vector3(s * 0.7, 0.48, 1.5), Vector3(s * 0.98, 0.48, 1.5), 0.48, 12)
	# corpo e capô
	bx(_W("pintura"), Vector3(-0.5, 0.6, 0.0), Vector3(0.5, 1.6, 2.2), true, c)
	bx(_W("pintura"), Vector3(-0.75, 0.6, -1.5), Vector3(0.75, 1.5, 0.0), true, c)
	bx(_W("metal_escuro"), Vector3(-0.42, 0.5, 2.15), Vector3(0.42, 1.45, 2.3), false)
	tb("metal_escuro", Vector3(0.25, 1.6, 1.6), Vector3(0.25, 2.5, 1.6), 0.06, 6)
	# banco, volante e santo antônio
	bx(_W("borracha"), Vector3(-0.3, 1.5, -1.2), Vector3(0.3, 1.62, -0.7), false, Color(0.3, 0.3, 0.3))
	tb("metal_escuro", Vector3(0, 1.6, -0.2), Vector3(0, 2.0, 0.05), 0.03, 6)
	for s: float in [-1.0, 1.0]:
		vg("metal_escuro", Vector3(s * 0.7, 1.5, -1.45), Vector3(s * 0.7, 2.8, -1.45), 0.08, 0.08)
	vg("metal_escuro", Vector3(-0.7, 2.8, -1.45), Vector3(0.7, 2.8, -1.45), 0.08, 0.08)
	_col(Vector3(-1.45, 0.0, -1.75), Vector3(1.45, 1.7, 2.3))

## cerca da roça (retângulo de 70 x 36 m) com sulcos de terra dentro, seguindo o chão
func cerca_roca(x: float, z: float) -> void:
	T = Transform3D()
	var hx := 35.0
	var hz := 18.0
	var cant := [Vector2(x - hx, z - hz), Vector2(x + hx, z - hz), Vector2(x + hx, z + hz), Vector2(x - hx, z + hz)]
	for i in 4:
		var a: Vector2 = cant[i]
		var b2: Vector2 = cant[(i + 1) % 4]
		var comp := a.distance_to(b2)
		var npost := int(ceil(comp / 3.0))
		var prev := Vector3.INF
		for k in npost + 1:
			var p := a.lerp(b2, float(k) / npost)
			var gap := i == 0 and absf(p.x - x) < 3.0     # porteira do lado norte
			var y := float(alt.call(p.x, p.y))
			var base := Vector3(p.x, y, p.y)
			if not gap:
				K.viga("madeira_escura", base - Vector3(0, 0.3, 0), base + Vector3(0, 1.25, 0), 0.1, 0.1)
			if prev != Vector3.INF and not gap:
				for h: float in [0.45, 0.85, 1.15]:
					K.viga("metal", prev + Vector3(0, h, 0), base + Vector3(0, h, 0), 0.015, 0.015, Color(0.6, 0.58, 0.55))
			prev = base if not gap else Vector3.INF
	# sulcos (faixas mais escuras de 1 m a cada 2 m)
	var faixa := 0
	var zz := z - hz + 1.0
	while zz < z + hz - 1.0:
		var xx := x - hx + 1.0
		while xx < x + hx - 1.0:
			var x2 := minf(xx + 4.0, x + hx - 1.0)
			var q := [Vector3(xx, 0, zz), Vector3(x2, 0, zz), Vector3(x2, 0, zz + 1.0), Vector3(xx, 0, zz + 1.0)]
			for qi in 4:
				var v: Vector3 = q[qi]
				v.y = float(alt.call(v.x, v.z)) + 0.03
				q[qi] = v
			K.face_n("terra_piso", q[0], q[1], q[2], q[3], Vector3.UP, Color(0.72, 0.58, 0.44))
			xx = x2
		zz += 2.0
		faixa += 1

# ================================================================ observatório
func antena() -> void:
	cil("concreto", Vector3(0, -0.4, 0), 0.8, 0.7, 10, Color(0.85, 0.84, 0.8))
	tb("metal", Vector3(0, 0.3, 0), Vector3(0, 2.6, 0), 0.25, 10, Color(0.85, 0.86, 0.86))
	ccil(Vector3(0, -0.4, 0), 0.8, 3.0)
	# prato (dos dois lados) virado para o céu do sul, inclinado
	var inc := deg_to_rad(40.0)
	var piv := Vector3(0, 2.9, 0)
	var Tsalvo := T
	T = T * Transform3D(Basis(Vector3.RIGHT, -inc), piv)
	var perfil := []
	for i in 7:
		var r := 3.0 * i / 6.0
		perfil.append(Vector2(r, r * r * 0.09))
	trn("aluminio", Vector3.ZERO, perfil, 20, Color(0.95, 0.95, 0.96))
	trn("aluminio", Vector3(0, 0.03, 0), perfil, 20, Color(0.92, 0.92, 0.93), true)
	# braços do receptor
	var foco := Vector3(0, 2.2, 0)
	for i in 3:
		var a := TAU * i / 3.0
		vg("metal", Vector3(cos(a) * 2.6, 0.62, sin(a) * 2.6), foco, 0.05, 0.05, Color(0.7, 0.7, 0.7))
	bx(_W("metal_escuro"), foco + Vector3(-0.2, -0.1, -0.2), foco + Vector3(0.2, 0.3, 0.2), false)
	T = Tsalvo

# ================================================================ decoração repetida (MultiMesh)
## monta o modelo na origem com um kit só para ele; devolve as malhas e a colisão (locais)
func deco(tipo: String, v := 0) -> Dictionary:
	var kk = KIT.new()
	kk.sel(Vector3(1, 0, 1))
	K = kk
	T = Transform3D()
	e = 1.0
	rng.seed = hash(tipo) + v * 7919
	match tipo:
		"cacto": _cacto(v)
		"cacto_bola": _cacto_bola()
		"arbusto": _arbusto(v)
		"pedra": _pedra(v)
		"pedra_grande": _pedra_grande(v)
		"arvore_seca": _arvore_seca(v)
		"palmeira": _palmeira(v)
	var bl = kk.cur
	return {"pred": bl.pred, "rec": bl.rec, "conc": bl.conc, "col": bl.col}

func _braco_cacto(base: Vector3, dir: Vector3, sai: float, sobe: float, r: float) -> void:
	var cot := base + dir * sai
	tb("cacto", base, cot, r, 8, Color.WHITE, false)
	var esf := [Vector2(r, 0.0), Vector2(r, sobe - r * 0.8), Vector2(r * 0.72, sobe - r * 0.25), Vector2(0.0, sobe)]
	trn("cacto", cot - Vector3(0, r * 0.6, 0), esf, 8, Color.WHITE, false, 1.0)
	cil("cacto", cot - Vector3(0, r * 0.6, 0), r * 0.98, 0.02, 8, Color.WHITE, false)

func _cacto(v: int) -> void:
	var H := 3.8 if v == 0 else 4.6
	var r := 0.3
	var perfil := [Vector2(r * 0.92, -0.2), Vector2(r, 0.3), Vector2(r, H - 0.5), Vector2(r * 0.8, H - 0.18), Vector2(r * 0.45, H - 0.04), Vector2(0.0, H)]
	trn("cacto", Vector3.ZERO, perfil, 10, Color.WHITE, false, 1.5)
	var nb := 1 if v == 0 else 2
	for i in nb:
		var ang := rng.randf() * TAU if i == 0 else 0.0
		var dir := Vector3(cos(ang), 0, sin(ang))
		if i == 1:
			dir = -Vector3(cos(ang), 0, sin(ang))
		var hb := rng.randf_range(1.3, 2.2) if i == 0 else rng.randf_range(1.8, 2.6)
		_braco_cacto(Vector3(0, hb, 0) + dir * 0.1, dir, rng.randf_range(0.55, 0.8), rng.randf_range(1.2, 1.8), 0.2)
	# a segunda variante tem os dois braços em lados opostos (o giro da cópia varia o resto)
	K.col(Transform3D(Basis(), Vector3(0, H * 0.5, 0)), Vector3(0.6, H, 0.6))

func _cacto_bola() -> void:
	var perfil := [Vector2(0.3, -0.1), Vector2(0.42, 0.15), Vector2(0.47, 0.4), Vector2(0.42, 0.66), Vector2(0.26, 0.84), Vector2(0.0, 0.9)]
	trn("cacto", Vector3.ZERO, perfil, 14, Color(1.0, 1.0, 0.92), false, 1.6)
	# florzinhas amarelas no topo
	for i in 5:
		var a := TAU * i / 5.0
		var p := Vector3(cos(a) * 0.12, 0.86, sin(a) * 0.12)
		bx(_W("pintura"), p - Vector3(0.04, 0.0, 0.04), p + Vector3(0.04, 0.07, 0.04), false, Color(1.0, 0.82, 0.2))

## moita do deserto: folhas finas em leque (dos dois lados), cores secas
func _arbusto(v: int) -> void:
	var cores := [Color(0.56, 0.56, 0.36), Color(0.66, 0.6, 0.4), Color(0.48, 0.52, 0.34), Color(0.74, 0.66, 0.46)]
	var nf := 22 if v == 0 else 16
	for i in nf:
		var a := TAU * i / nf + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(a), 0, sin(a))
		var lado := Vector3(-dir.z, 0, dir.x)
		var comp := rng.randf_range(0.45, 0.85) * (1.0 if v == 0 else 1.25)
		var alto := rng.randf_range(0.35, 0.8) * (1.0 if v == 0 else 0.7)
		var base := dir * 0.06
		var meio := dir * comp * 0.5 + Vector3(0, alto * 0.75, 0)
		var ponta := dir * comp + Vector3(0, alto, 0)
		var lw := rng.randf_range(0.06, 0.1)
		var c: Color = cores[rng.randi() % cores.size()]
		var nn := lado.cross(ponta - base).normalized()
		if nn.y < 0.0:
			nn = -nn
		var c2 := c * 0.8
		c2.a = 1.0
		fq("planta", base - lado * lw, base + lado * lw, meio + lado * lw * 0.6, meio - lado * lw * 0.6, nn, c2, true)
		tq("planta", meio - lado * lw * 0.6, meio + lado * lw * 0.6, ponta, nn, c, true)
	# galhos secos no meio
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		vg("madeira_escura", Vector3(0, 0.0, 0), Vector3(cos(a) * 0.35, 0.5, sin(a) * 0.35), 0.03, 0.03, Color(0.6, 0.5, 0.42))

func _pedra(v: int) -> void:
	var c := Color(0.95, 0.72, 0.58) if v == 0 else Color(0.86, 0.76, 0.66)
	K.pedra("pedra", Vector3(0, -0.12, 0), 0.6, 101 + v * 37, 0.68 if v == 0 else 0.42, 1, c)
	# colisão: a mesma pedra mais simples
	var tmp = KIT.new()
	tmp.sel(Vector3(1, 0, 1))
	tmp.pedra("pedra", Vector3(0, -0.12, 0), 0.6, 101 + v * 37, 0.68 if v == 0 else 0.42, 0, c)
	var m = tmp.cur.pred
	for q in range(0, m.i.size(), 3):
		K.col_tri(m.v[m.i[q]], m.v[m.i[q + 1]], m.v[m.i[q + 2]])

func _pedra_grande(v: int) -> void:
	var c := Color(0.92, 0.66, 0.52)
	var lumps := [[Vector3(0, -0.4, 0), 2.4, 0.75], [Vector3(1.6, -0.4, 0.8), 1.5, 0.6], [Vector3(-1.2, -0.4, 1.1), 1.2, 0.55]]
	if v == 1:
		lumps = [[Vector3(0, -0.4, 0), 2.6, 0.55], [Vector3(-1.8, -0.4, -0.6), 1.6, 0.7]]
	var k := 0
	for L in lumps:
		K.pedra("pedra", L[0], float(L[1]), 900 + v * 50 + k, float(L[2]), 2, c * (0.95 + k * 0.03))
		var tmp = KIT.new()
		tmp.sel(Vector3(1, 0, 1))
		tmp.pedra("pedra", L[0], float(L[1]), 900 + v * 50 + k, float(L[2]), 0, c)
		var m = tmp.cur.pred
		for q in range(0, m.i.size(), 3):
			K.col_tri(m.v[m.i[q]], m.v[m.i[q + 1]], m.v[m.i[q + 2]])
		k += 1

func _galho(a: Vector3, dir: Vector3, comp: float, r: float, nivel: int) -> void:
	var b2 := a + dir * comp
	tb("madeira", a, b2, r, 6, Color(0.62, 0.56, 0.5), false, r * 0.6)
	if nivel <= 0:
		return
	var nfilhos := 2 if nivel > 1 else rng.randi_range(1, 3)
	for i in nfilhos:
		var d2 := (dir + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.1, 0.6), rng.randf_range(-0.9, 0.9))).normalized()
		_galho(b2, d2, comp * rng.randf_range(0.55, 0.75), r * 0.6, nivel - 1)

func _arvore_seca(v: int) -> void:
	var lean := Vector3(rng.randf_range(-0.15, 0.15), 1, rng.randf_range(-0.15, 0.15)).normalized()
	var topo := lean * 2.2
	tb("madeira", Vector3(0, -0.3, 0), topo, 0.2, 8, Color(0.62, 0.56, 0.5), false, 0.13)
	var nb := 4 if v == 0 else 3
	for i in nb:
		var a := TAU * i / nb + rng.randf_range(-0.4, 0.4)
		var d := Vector3(cos(a), rng.randf_range(0.5, 1.1), sin(a)).normalized()
		_galho(topo - lean * rng.randf_range(0.0, 0.6), d, rng.randf_range(1.0, 1.6), 0.1, 2)
	K.col(Transform3D(Basis(), Vector3(0, 1.1, 0)), Vector3(0.4, 2.4, 0.4))

func _palmeira(v: int) -> void:
	var H := 7.5 if v == 0 else 6.2
	var curva := Vector3(rng.randf_range(0.6, 1.2), 0, 0)
	var prev := Vector3(0, -0.3, 0)
	var ns := 8
	for i in ns:
		var t := float(i + 1) / ns
		var p := Vector3(0, H * t, 0) + curva * t * t
		tb("palmeira", prev, p, lerpf(0.24, 0.16, t), 8, Color.WHITE, false, lerpf(0.24, 0.16, t + 1.0 / ns))
		prev = p
	var top := prev
	cil("palmeira", top - Vector3(0, 0.3, 0), 0.24, 0.5, 8, Color(0.8, 0.7, 0.5), true, 0.1)
	# folhas (recorte): fitas que arqueiam e caem
	var nf := 12
	for i in nf:
		var a := TAU * i / nf + rng.randf_range(-0.15, 0.15)
		var dir := Vector3(cos(a), 0, sin(a))
		var lado := Vector3(-dir.z, 0, dir.x)
		var comp := rng.randf_range(2.8, 3.6)
		var sobe := rng.randf_range(0.3, 0.9)
		var np := 4
		var pts := []
		for k in np + 1:
			var t := float(k) / np
			pts.append(top + dir * comp * t + Vector3(0, sobe * sin(t * PI * 0.8) - t * t * 1.6, 0))
		for k in np:
			var t0 := float(k) / np
			var t1 := float(k + 1) / np
			var w0 := lerpf(0.55, 0.12, t0)
			var w1 := lerpf(0.55, 0.12, t1)
			var p0: Vector3 = pts[k]
			var p1: Vector3 = pts[k + 1]
			var nn := lado.cross(p1 - p0).normalized()
			if nn.y < 0.0:
				nn = -nn
			K.quad("folha", p0 - lado * w0, p0 + lado * w0, p1 + lado * w1, p1 - lado * w1, nn, Vector2(0.5 - w0 / 1.2, t0), Vector2(0.5 + w0 / 1.2, t0), Vector2(0.5 + w1 / 1.2, t1), Vector2(0.5 - w1 / 1.2, t1), Color(0.9, 0.95, 0.75))
	K.col(Transform3D(Basis(), Vector3(0, 1.6, 0)), Vector3(0.5, 3.2, 0.5))
