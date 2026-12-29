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
var caixa_vao := false     # caixa d'água com um tanque deitado passando por baixo (eixo x): sem as travessas de baixo nos lados x

const RAIO := {"caixa_agua": 2.0, "poco": 1.1, "banco_praca": 0.9, "coreto": 5.0, "placa_posto": 0.4, "outdoor": 4.0,
	"tanque_comb": 3.5, "carro_velho": 2.0, "torre_mina": 3.0, "esteira": 2.0, "monte_minerio": 2.5, "vagonete": 0.8,
	"torre_radio": 2.8, "conteiner": 2.5, "sacos": 1.8, "aviao_grande": 4.0, "aviao_pequeno": 1.5, "tenda": 2.5,
	"silo": 3.0, "cata_vento": 1.2, "feno": 0.6, "trator": 1.6, "antena": 0.8,
	"radiotelescopio": 3.3, "poste_obs": 0.3, "solar_obs": 2.0, "placa_obs": 2.4}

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
		"radiotelescopio": radiotelescopio(o)
		"cerca_obs": cerca_obs(o)
		"piso_obs": piso_obs(o)
		"poste_obs": poste_obs()
		"solar_obs": solar_obs()
		"placa_obs": placa_obs()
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
			if caixa_vao and i % 2 == 1 and float(lv[0]) < 1.0:
				continue          # o tanque atravessa estes dois lados (x = ±1,75) por baixo
			var f0: float = lerpf(1.75, 1.2, float(lv[0]) / ht) / 1.0
			var f1: float = lerpf(1.75, 1.2, float(lv[1]) / ht) / 1.0
			vg("metal_escuro", c0 * f0 + Vector3(0, lv[0], 0), c1 * f1 + Vector3(0, lv[1], 0), 0.06, 0.06)
			vg("metal_escuro", c1 * f0 + Vector3(0, lv[0], 0), c0 * f1 + Vector3(0, lv[1], 0), 0.06, 0.06)
	# plataforma, tanque e tampa
	bx(_W("tinta"), Vector3(-1.6, ht, -1.6), Vector3(1.6, ht + 0.12, 1.6), true, Color(0.42, 0.43, 0.42))
	corrimao(Vector3(-1.6, ht + 0.12, 1.6), Vector3(1.6, ht + 0.12, 1.6), 0.9, false)
	corrimao(Vector3(1.6, ht + 0.12, -1.6), Vector3(1.6, ht + 0.12, 1.6), 0.9, false)
	cil("tinta", Vector3(0, ht + 0.12, 0), 1.45, 2.6, 16, cor_t, false)
	cil("tinta", Vector3(0, ht + 1.3, 0), 1.47, 0.12, 16, cor_t * 0.72, false)
	cil("tinta", Vector3(0, ht + 2.72, 0), 1.55, 0.8, 16, cor_t * 0.9, true, 0.08)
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
	var cv := Color(0.85, 0.2, 0.16)
	tb("tinta", Vector3(0, -0.3, 0), Vector3(0, 7.6, 0), 0.22, 10, cv)
	ccil(Vector3(0, -0.3, 0), 0.25, 7.9)
	# caixa da marca (placas, faixa 0) com bordas vermelhas e o painel de preços (letreiros, faixa 7)
	var uv := Rect2(0, 0.004, 1, 1.0 / 8.0 - 0.008)
	bx(["tinta", "tinta", "placas", "placas", "tinta", "tinta"], Vector3(-2.5, 7.45, -0.26), Vector3(2.5, 8.25, 0.26), true, Color.WHITE, {"uvr": uv, "cols": [cv, cv, Color.WHITE, Color.WHITE, cv, cv]})
	bx(_W("tinta"), Vector3(-2.6, 8.25, -0.3), Vector3(2.6, 8.45, 0.3), false, cv)
	bx(_W("tinta"), Vector3(-2.6, 7.3, -0.3), Vector3(2.6, 7.45, 0.3), false, cv)
	var up := Rect2(0.0, 7.0 / 8.0 + 0.004, 1.0, 1.0 / 8.0 - 0.008)
	var cg := Color(0.2, 0.21, 0.23)
	bx(["tinta", "tinta", "letreiros", "letreiros", "tinta", "tinta"], Vector3(-1.7, 6.3, -0.26), Vector3(1.7, 6.85, 0.26), true, Color.WHITE, {"uvr": up, "cols": [cg, cg, Color.WHITE, Color.WHITE, cg, cg]})
	bx(_W("tinta"), Vector3(-1.75, 6.85, -0.28), Vector3(1.75, 6.95, 0.28), false, Color(0.92, 0.92, 0.9))

func outdoor(x: float) -> void:
	for s: float in [-1.0, 1.0]:
		bx(_W("metal_escuro"), Vector3(s * 2.6 - 0.15, -0.4, -0.15), Vector3(s * 2.6 + 0.15, 4.6, 0.15), true, Color.WHITE, {"skip": 32})
	var uv: Rect2 = RD_OUTDOOR[0 if x < 400.0 else 1]
	var cg := Color(0.55, 0.56, 0.56)
	bx(["tinta", "tinta", "detalhes", "tinta", "tinta", "tinta"], Vector3(-4.2, 4.6, -0.12), Vector3(4.2, 6.95, 0.12), true, Color.WHITE, {"uvr": uv, "cols": [cg, cg, Color.WHITE, cg, cg, cg]})
	bx(_W("tinta"), Vector3(-4.3, 6.95, -0.16), Vector3(4.3, 7.07, 0.16), false, cg)
	bx(_W("tinta"), Vector3(-4.3, 4.48, -0.16), Vector3(4.3, 4.6, 0.16), false, cg)
	# passarela e duas luminárias em braço
	bx(_W("metal_escuro"), Vector3(-4.0, 4.4, 0.16), Vector3(4.0, 4.48, 0.9), false)
	for lx: float in [-2.2, 2.2]:
		vg("metal_escuro", Vector3(lx, 7.07, 0.0), Vector3(lx, 7.4, 0.9), 0.05, 0.05)
		bx(_W("tinta"), Vector3(lx - 0.25, 7.3, 0.8), Vector3(lx + 0.25, 7.42, 1.1), false, Color(0.3, 0.3, 0.32))

func tanque_comb() -> void:
	var cor: Color = [Color(0.95, 0.95, 0.93), Color(0.86, 0.3, 0.22), Color(0.9, 0.84, 0.6), Color(0.8, 0.84, 0.82)][rng.randi() % 4]
	var yc := 1.75
	var R := 1.3
	for zs: float in [-2.2, 2.2]:
		bx(_W("concreto"), Vector3(-1.1, -0.4, zs - 0.3), Vector3(1.1, 0.55, zs + 0.3), true, Color(0.85, 0.83, 0.8), {"skip": 32})
		tb("tinta", Vector3(0, yc, zs - 0.06), Vector3(0, yc, zs + 0.06), R + 0.025, 16, Color(0.32, 0.32, 0.33), false)
	tb("tinta", Vector3(0, yc, -3.6), Vector3(0, yc, 3.6), R, 16, cor, false)
	for s: float in [-1.0, 1.0]:
		# tampas abauladas
		var c := Vector3(0, yc, s * 3.6)
		for i in 16:
			var a0 := TAU * i / 16.0
			var a1 := TAU * (i + 1) / 16.0
			var q0 := c + Vector3(cos(a0) * R, sin(a0) * R, 0)
			var q1 := c + Vector3(cos(a1) * R, sin(a1) * R, 0)
			tq("tinta", q0, q1, c + Vector3(0, 0, s * 0.35), Vector3(0, 0, s), cor * 0.95)
		# avisos: faixa PERIGO INFLAMÁVEL no meio de cada lado e o losango perto das pontas
		var sk := (2 if s > 0.0 else 1) + 32
		bx(["letreiros", "letreiros", "tinta", "tinta", "tinta", "tinta"], Vector3(s * R, yc - 0.2, -1.6), Vector3(s * (R + 0.03), yc + 0.2, 1.6), false, Color.WHITE, {"uvr": Rect2(0.0, 6.0 / 8.0 + 0.004, 1.0, 1.0 / 8.0 - 0.008), "skip": sk})
		for zz: float in [-2.75, 2.75]:
			bx(["detalhes", "detalhes", "tinta", "tinta", "tinta", "tinta"], Vector3(s * R, yc - 0.28, zz - 0.28), Vector3(s * (R + 0.03), yc + 0.28, zz + 0.28), false, Color.WHITE, {"uvr": RD_INFLAMAVEL, "skip": sk})
	_col(Vector3(-R, 0.45, -3.9), Vector3(R, yc + R, 3.9))
	# boca de visita, respiro, passarela e escadinha na ponta, saída de baixo
	cil("tinta", Vector3(0, yc + R - 0.08, 1.4), 0.32, 0.2, 10, cor * 0.9)
	tb("tinta", Vector3(0, yc + R - 0.1, 2.6), Vector3(0, yc + R + 0.45, 2.6), 0.05, 6, Color(0.4, 0.4, 0.4))
	bx(_W("tinta"), Vector3(-0.4, yc + R, -3.2), Vector3(0.4, yc + R + 0.07, 0.8), false, Color(0.45, 0.46, 0.45), {"skip": 32})
	for i in 7:
		vg("metal_escuro", Vector3(1.32, 0.3 + i * 0.4, -3.55), Vector3(1.32, 0.3 + i * 0.4, -3.1), 0.03, 0.03)
	vg("metal_escuro", Vector3(1.35, 0.0, -3.55), Vector3(1.35, yc + R, -3.55), 0.04, 0.04)
	vg("metal_escuro", Vector3(1.35, 0.0, -3.1), Vector3(1.35, yc + R, -3.1), 0.04, 0.04)
	tb("tinta", Vector3(0.0, yc - R + 0.05, 3.0), Vector3(0.0, 0.3, 3.0), 0.07, 6, Color(0.36, 0.36, 0.37))
	tb("tinta", Vector3(-0.2, 0.3, 3.0), Vector3(0.5, 0.3, 3.0), 0.07, 6, Color(0.36, 0.36, 0.37))

func carro_velho() -> void:
	var cores := [Color(0.62, 0.5, 0.42), Color(0.5, 0.56, 0.6), Color(0.7, 0.56, 0.36), Color(0.48, 0.52, 0.42), Color(0.66, 0.42, 0.36), Color(0.82, 0.8, 0.74)]
	var c: Color = cores[rng.randi() % cores.size()]
	var m := "ferrugem" if rng.randf() < 0.4 else "tinta"
	var sk := rng.randf_range(-0.25, 0.0)
	# carroceria (afundada na areia até o meio das rodas)
	var A := [Vector3(-0.88, 0.95 + sk, -2.15), Vector3(0.88, 0.95 + sk, -2.15), Vector3(0.88, 0.9 + sk, 2.15), Vector3(-0.88, 0.9 + sk, 2.15),
		Vector3(-0.9, 0.25 + sk, -2.2), Vector3(0.9, 0.25 + sk, -2.2), Vector3(0.9, 0.25 + sk, 2.2), Vector3(-0.9, 0.25 + sk, 2.2)]
	hexa([m, "", "", m, "", m], A, c)
	# frente (grade, faróis, para-choque) e traseira (lanternas, placa) do atlas
	var rf: Rect2 = RD_CARRO_F
	var rt: Rect2 = RD_CARRO_T
	var oz := Vector3(0, 0, 0.012)
	_gq("detalhes", A[3] + oz, A[2] + oz, A[6] + oz, A[7] + oz, Vector3(0, 0, 1), rf.position, Vector2(rf.end.x, rf.position.y), rf.end, Vector2(rf.position.x, rf.end.y), c)
	_gq("detalhes", A[1] - oz, A[0] - oz, A[4] - oz, A[5] - oz, Vector3(0, 0, -1), rt.position, Vector2(rt.end.x, rt.position.y), rt.end, Vector2(rt.position.x, rt.end.y), c)
	# cabine: teto da cor do carro e vidros escuros
	var B := [Vector3(-0.72, 1.45 + sk, -0.9), Vector3(0.72, 1.45 + sk, -0.9), Vector3(0.72, 1.45 + sk, 0.5), Vector3(-0.72, 1.45 + sk, 0.5),
		Vector3(-0.85, 0.94 + sk, -1.3), Vector3(0.85, 0.94 + sk, -1.3), Vector3(0.85, 0.92 + sk, 1.1), Vector3(-0.85, 0.92 + sk, 1.1)]
	hexa([m, "", "", "", "", ""], B, c)
	hexa(["", "", "tinta", "tinta", "tinta", "tinta"], B, Color(0.16, 0.19, 0.23))
	# rodas meio enterradas
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.35, 1.4]:
			_roda(Vector3(sx * 0.8, 0.3 + sk, sz), Vector3(1, 0, 0), 0.34, 0.22, Color(0.7, 0.68, 0.64))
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
	var cor := Color(0.84, 0.58, 0.44)
	trn("pedra", Vector3(0, -0.6, 0), [Vector2(3.7, 0.0), Vector2(2.9, 0.6), Vector2(1.7, 1.35), Vector2(0.6, 1.7), Vector2(0.0, 1.76)], 10, cor)
	var a := rng.randf() * TAU
	trn("pedra", Vector3(cos(a) * 2.2, -0.6, sin(a) * 2.2), [Vector2(1.9, 0.0), Vector2(1.2, 0.55), Vector2(0.4, 0.9), Vector2(0.0, 0.94)], 8, cor * Color(0.95, 0.92, 0.9))
	# colisão: pirâmide baixa de 8 lados
	var top := P(Vector3(0, 1.1, 0))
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
	var cores := [Color(0.62, 0.3, 0.22), Color(0.42, 0.46, 0.5), Color(0.6, 0.5, 0.34), Color(0.36, 0.44, 0.34), Color(0.7, 0.62, 0.5)]
	var c: Color = cores[rng.randi() % cores.size()]
	var cf := c * Color(0.78, 0.78, 0.78)
	var L := 13.0
	var W := 1.45
	var y0 := 1.15
	var y1 := 3.9
	# caixa de chapa ondulada pintada (pontas também), teto curvo baixo e passarela de madeira
	bx(["chapa", "chapa", "chapa", "chapa", "", ""], Vector3(-L * 0.5, y0, -W), Vector3(L * 0.5, y1, W), false, c)
	_col(Vector3(-L * 0.5, y0, -W), Vector3(L * 0.5, y1 + 0.3, W))
	var segs := 6
	for i in segs:
		var a0 := PI * i / segs
		var a1 := PI * (i + 1) / segs
		var q0 := Vector3(0, y1 + sin(a0) * 0.3, -cos(a0) * W)
		var q1 := Vector3(0, y1 + sin(a1) * 0.3, -cos(a1) * W)
		var nn := Vector3(0, sin((a0 + a1) * 0.5), -cos((a0 + a1) * 0.5))
		fq("chapa", q0 + Vector3(-L * 0.5 - 0.05, 0, 0), q0 + Vector3(L * 0.5 + 0.05, 0, 0), q1 + Vector3(L * 0.5 + 0.05, 0, 0), q1 + Vector3(-L * 0.5 - 0.05, 0, 0), nn, c * 0.86)
	for s: float in [-1.0, 1.0]:
		for i in segs:
			var a0 := PI * i / segs
			var a1 := PI * (i + 1) / segs
			tq("tinta", Vector3(s * L * 0.5, y1, 0), Vector3(s * L * 0.5, y1 + sin(a0) * 0.3, -cos(a0) * W), Vector3(s * L * 0.5, y1 + sin(a1) * 0.3, -cos(a1) * W), Vector3(s, 0, 0), cf)
	bx(_W("madeira_escura"), Vector3(-L * 0.5 + 0.3, y1 + 0.3, -0.3), Vector3(L * 0.5 - 0.3, y1 + 0.36, 0.3), false, Color.WHITE, {"skip": 32})
	# portas de correr com trilhos e trinco; colunas e longarinas por fora; alças nas pontas
	for s: float in [-1.0, 1.0]:
		var fz := s * W
		var oz := s * (W + 0.06)
		bx(_W("chapa"), Vector3(-1.25, y0 + 0.08, fz), Vector3(1.25, y1 - 0.12, oz), false, c * Color(0.88, 0.88, 0.88), {"skip": 40 if s > 0.0 else 36})
		bx(_W("metal_escuro"), Vector3(-2.6, y1 - 0.14, fz), Vector3(2.6, y1 - 0.06, s * (W + 0.1)), false, Color.WHITE, {"skip": 32})
		bx(_W("metal_escuro"), Vector3(-2.6, y0, fz), Vector3(2.6, y0 + 0.08, s * (W + 0.1)), false, Color.WHITE, {"skip": 32})
		bx(_W("metal_escuro"), Vector3(1.0, y0 + 0.9, oz), Vector3(1.07, y0 + 1.9, s * (W + 0.11)), false, Color.WHITE, {"skip": 48})
		for i in 9:
			var x := -L * 0.5 + 0.6 + i * (L - 1.2) / 8.0
			if absf(x) < 2.7:
				continue
			bx(_W("tinta"), Vector3(x - 0.06, y0, fz), Vector3(x + 0.06, y1, s * (W + 0.05)), false, cf, {"skip": 48})
		bx(_W("tinta"), Vector3(-L * 0.5, y1 - 0.1, fz), Vector3(L * 0.5, y1, s * (W + 0.06)), false, cf, {"skip": 32})
		bx(_W("tinta"), Vector3(-L * 0.5, y0, fz), Vector3(L * 0.5, y0 + 0.14, s * (W + 0.06)), false, cf, {"skip": 32})
		for k in 4:
			var yk := y0 + 0.45 + k * 0.48
			vg("metal_escuro", Vector3(s * (L * 0.5 + 0.08), yk, s * (W - 0.12)), Vector3(s * (L * 0.5 + 0.08), yk, s * (W - 0.55)), 0.03, 0.03)
	tb("metal_escuro", Vector3(L * 0.5 + 0.06, y1 - 0.55, -0.5), Vector3(L * 0.5 + 0.14, y1 - 0.55, -0.5), 0.28, 8)
	# chassi, truques e rodas (em cima do trilho, bitola 1,6 m)
	bx(_W("metal_escuro"), Vector3(-L * 0.5 - 0.3, y0 - 0.3, -0.9), Vector3(L * 0.5 + 0.3, y0, 0.9), false)
	for bxp: float in [-L * 0.32, L * 0.32]:
		bx(_W("metal_escuro"), Vector3(bxp - 1.3, 0.35, -0.95), Vector3(bxp + 1.3, 0.85, 0.95), true)
		for dx: float in [-0.85, 0.85]:
			for s: float in [-0.8, 0.8]:
				tb("metal_escuro", Vector3(bxp + dx, 0.42, s - 0.06), Vector3(bxp + dx, 0.42, s + 0.06), 0.42, 8, Color(0.45, 0.42, 0.4))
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
				K.caixa(["concreto", "concreto", "concreto", "concreto", "concreto", "concreto"], xf, sz, Color(0.86, 0.84, 0.78), {"skip": 32})
				K.col(xf, sz)
				# capa e arame farpado (dois fios em cima)
				var xf2 := Transform3D(Basis(Vector3.UP, ang), Vector3(cen.x, ht + 0.06, cen.z))
				K.caixa("concreto", xf2, Vector3(t1 - t + 0.02, 0.12, 0.42), Color(0.92, 0.9, 0.86), {"skip": 32})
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

## torre de telecomunicações (treliça autoportante de 30 m, ver _torre_trelica no fim do arquivo)
func torre_radio() -> void:
	_torre_trelica()

func conteiner() -> void:
	var cores := [Color(0.72, 0.24, 0.18), Color(0.2, 0.36, 0.56), Color(0.3, 0.46, 0.32), Color(0.85, 0.52, 0.2), Color(0.62, 0.62, 0.6), Color(0.5, 0.3, 0.45), Color(0.86, 0.84, 0.78)]
	var c: Color = cores[rng.randi() % cores.size()]
	var L := 6.06
	var W := 2.44
	var H := 2.59
	var hw2 := W * 0.5
	var hl := L * 0.5
	var cf := c * Color(0.8, 0.8, 0.8)
	# corpo: laterais e cabeceira de chapa ondulada (ondas em pé), teto liso; portas no +z (atlas)
	bx(["chapa", "chapa", "", "chapa", "tinta", ""], Vector3(-hw2 + 0.03, 0.14, -hl + 0.03), Vector3(hw2 - 0.03, H - 0.12, hl - 0.03), false, c)
	bx(["", "", "detalhes", "", "", ""], Vector3(-hw2 + 0.1, 0.14, hl - 0.06), Vector3(hw2 - 0.1, H - 0.12, hl - 0.02), false, c, {"uvr": RD_CONT})
	_col(Vector3(-hw2, 0.0, -hl), Vector3(hw2, H, hl))
	# quadro de aço: colunas dos cantos e longarinas de cima e de baixo
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			bx(_W("tinta"), Vector3(sx * hw2, 0.0, sz * hl), Vector3(sx * (hw2 - 0.14), H, sz * (hl - 0.14)), false, cf, {"skip": 32})
		bx(_W("tinta"), Vector3(sx * hw2, 0.0, -hl + 0.14), Vector3(sx * (hw2 - 0.08), 0.16, hl - 0.14), false, cf, {"skip": 32})
		bx(_W("tinta"), Vector3(sx * hw2, H - 0.13, -hl + 0.14), Vector3(sx * (hw2 - 0.08), H, hl - 0.14), false, cf, {"skip": 32})
	for sz: float in [-1.0, 1.0]:
		bx(_W("tinta"), Vector3(-hw2 + 0.14, 0.0, sz * hl), Vector3(hw2 - 0.14, 0.16, sz * (hl - 0.08)), false, cf, {"skip": 32})
		bx(_W("tinta"), Vector3(-hw2 + 0.14, H - 0.13, sz * hl), Vector3(hw2 - 0.14, H, sz * (hl - 0.08)), false, cf, {"skip": 32})

func sacos() -> void:
	var L := 4.0
	var cs := Color(0.95, 0.9, 0.8)
	# muro de sacos em talude (mais largo embaixo), fiada de cima desencontrada e um saco solto
	var A := [Vector3(-L * 0.5, 1.05, -0.26), Vector3(L * 0.5, 1.05, -0.26), Vector3(L * 0.5, 1.05, 0.26), Vector3(-L * 0.5, 1.05, 0.26),
		Vector3(-L * 0.5 - 0.1, -0.3, -0.48), Vector3(L * 0.5 + 0.1, -0.3, -0.48), Vector3(L * 0.5 + 0.1, -0.3, 0.48), Vector3(-L * 0.5 - 0.1, -0.3, 0.48)]
	hexa(["sacos", "", "sacos", "sacos", "sacos", "sacos"], A, cs)
	_col(Vector3(-L * 0.5, -0.3, -0.4), Vector3(L * 0.5, 1.25, 0.4))
	bx_rot(_W("sacos"), Vector3(-0.25, 1.15, 0.02), Vector3(L - 1.1, 0.2, 0.46), 0.03, false, cs * 0.94)
	bx_rot(_W("sacos"), Vector3(L * 0.5 + 0.35, 0.1, 0.55), Vector3(0.55, 0.2, 0.32), 0.5, false, cs * 0.9)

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
	# janelas (atlas) na faceta de cima de cada lado, faixa da cor da companhia na de baixo, matrícula perto da cauda
	var st := TAU / 14.0
	for s: float in [-1.0, 1.0]:
		var ab := 0.0 if s > 0.0 else PI
		var at := ab + st * s
		var al := ab - st * s
		var pb := Vector3(cos(ab) * R, yc + sin(ab) * R, 0)
		var pt := Vector3(cos(at) * R, yc + sin(at) * R, 0)
		var pl := Vector3(cos(al) * R, yc + sin(al) * R, 0)
		var nj := Vector3(cos((ab + at) * 0.5), sin((ab + at) * 0.5), 0)
		var nb := Vector3(cos((ab + al) * 0.5), sin((ab + al) * 0.5), 0)
		var zm := (z0 + 4.6 + z1 - 1.0) * 0.5
		_ofaceta(RD_JAN_AVIAO, pb, pt, z0 + 4.6, zm, s, nj, cb)
		_ofaceta(RD_JAN_AVIAO, pb, pt, zm, z1 - 1.0, s, nj, cb)
		_ofaceta(RD_MATRICULA, pb.lerp(pt, 0.18), pb.lerp(pt, 0.82), z0 + 0.5, z0 + 4.1, s, nj, cb)
		var o := nb * 0.012
		_gq("tinta", pl + o + Vector3(0, 0, z0 + 0.5), pb + o + Vector3(0, 0, z0 + 0.5), pb + o + Vector3(0, 0, z1 - 0.2), pl + o + Vector3(0, 0, z1 - 0.2), nb, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, cf)
	# janelas da cabine
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 0.4, yc + 0.85, z1 + 1.6)
		var b2 := Vector3(s * 1.25, yc + 0.7, z1 + 1.1)
		tq("tinta", a, b2, Vector3(s * 0.4, yc + 0.5, z1 + 2.1), Vector3(s * 0.4, 0.8, 0.5).normalized(), Color(0.14, 0.17, 0.22))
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
			tb("tinta", Vector3(ex, ey, ez + 1.9), Vector3(ex, ey, ez + 1.96), 0.92, 10, Color(0.13, 0.13, 0.14))
			tb("tinta", Vector3(ex, ey, ez + 1.96), Vector3(ex, ey, ez + 2.3), 0.24, 8, Color(0.8, 0.8, 0.78), true, 0.02)
			vg("aluminio", Vector3(ex, ey + 0.8, ez + 0.5), Vector3(ex, yc - 0.95 + absf(ex) / 15.0 * 0.9, ez - 0.5), 0.3, 0.6, cb * 0.9)
			ctubo(Vector3(ex, ey, ez + 2.0), Vector3(ex, ey, ez - 2.2), 0.95, 6)
	# cauda: deriva e estabilizadores
	var D := [Vector3(0, yc + 1.6, z0 - 1.0), Vector3(0, yc + 7.0, z0 - 4.8), Vector3(0, yc + 7.0, z0 - 6.8), Vector3(0, yc + 1.6, z0 - 6.2),
		Vector3(0, yc + 1.6, z0 - 1.0), Vector3(0, yc + 7.0, z0 - 4.8), Vector3(0, yc + 7.0, z0 - 6.8), Vector3(0, yc + 1.6, z0 - 6.2)]
	for i in 4:
		D[i] = (D[i] as Vector3) + Vector3(0.22 if i < 2 or i == 3 else 0.08, 0, 0)
		D[i + 4] = (D[i + 4] as Vector3) - Vector3(0.22 if i < 2 or i == 3 else 0.08, 0, 0)
	hexa("aluminio", D, cf, true)
	for s: float in [-1.0, 1.0]:
		var A := [Vector3(s * 0.8, yc + 0.9, z0 - 2.5), Vector3(s * 6.5, yc + 1.2, z0 - 5.2), Vector3(s * 6.5, yc + 1.2, z0 - 6.4), Vector3(s * 0.8, yc + 0.9, z0 - 5.8),
			Vector3(s * 0.8, yc + 0.65, z0 - 2.5), Vector3(s * 6.5, yc + 1.08, z0 - 5.2), Vector3(s * 6.5, yc + 1.08, z0 - 6.4), Vector3(s * 0.8, yc + 0.65, z0 - 5.8)]
		hexa("aluminio", A, cb * 0.95)
	# trem de pouso
	for s: float in [-1.0, 1.0]:
		vg("metal_escuro", Vector3(s * 3.2, 0.55, -1.0), Vector3(s * 3.2, yc - 1.2, -1.0), 0.2, 0.2, Color.WHITE, true)
		_roda(Vector3(s * 3.2, 0.55, -1.0), Vector3(1, 0, 0), 0.55, 0.45, Color(0.85, 0.85, 0.83))
	vg("metal_escuro", Vector3(0, 0.45, z1 - 1.0), Vector3(0, yc - 1.6, z1 - 1.0), 0.15, 0.15, Color.WHITE, true)
	_roda(Vector3(0, 0.45, z1 - 1.0), Vector3(1, 0, 0), 0.45, 0.4, Color(0.85, 0.85, 0.83))

## quadrilátero do atlas colado por fora numa faceta lateral da fuselagem: pa/pt = borda de baixo/de cima (no plano xy),
## de za a zb; s = lado (+x / -x), com o desenho lido de fora
func _ofaceta(reg: Rect2, pa: Vector3, pt: Vector3, za: float, zb: float, s: float, n: Vector3, cor: Color) -> void:
	var o := n * 0.012
	var zl := zb if s > 0.0 else za
	var zr := za if s > 0.0 else zb
	_gq("detalhes", pa + o + Vector3(0, 0, zl), pa + o + Vector3(0, 0, zr), pt + o + Vector3(0, 0, zr), pt + o + Vector3(0, 0, zl), n,
		Vector2(reg.position.x, reg.end.y), reg.end, Vector2(reg.end.x, reg.position.y), reg.position, cor)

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
	tb("tinta", Vector3(0, yc - 0.05, 3.9), Vector3(0, yc - 0.05, 4.22), 0.2, 8, cf, true, 0.03)
	# janelas
	for s: float in [-1.0, 1.0]:
		fq("tinta", Vector3(s * 0.72, yc + 0.05, 1.9), Vector3(s * 0.72, yc + 0.05, 0.4), Vector3(s * 0.66, yc + 0.5, 0.5), Vector3(s * 0.66, yc + 0.5, 1.8), Vector3(s, 0.2, 0).normalized(), Color(0.16, 0.2, 0.26))
	# asa alta e escoras
	var A := [Vector3(-5.6, yc + 0.85, 2.1), Vector3(5.6, yc + 0.85, 2.1), Vector3(5.6, yc + 0.85, 0.5), Vector3(-5.6, yc + 0.85, 0.5),
		Vector3(-5.6, yc + 0.7, 2.1), Vector3(5.6, yc + 0.7, 2.1), Vector3(5.6, yc + 0.7, 0.5), Vector3(-5.6, yc + 0.7, 0.5)]
	hexa("aluminio", A, cb, true)
	for s: float in [-1.0, 1.0]:
		vg("tinta", Vector3(s * 0.6, yc - 0.4, 1.3), Vector3(s * 3.0, yc + 0.7, 1.3), 0.06, 0.12, cb * 0.9)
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
		_roda(Vector3(s * 1.1, 0.3, 1.6), Vector3(1, 0, 0), 0.3, 0.2, Color(0.85, 0.85, 0.83))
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
		cil("tinta", Vector3(0, 0.4 + (i + 1) * H / 6.0, 0), R + 0.03, 0.08, 18, Color(0.74, 0.74, 0.72), false)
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
		fq("tinta", p0 - dt * 0.08, p0 + dt * 0.1, p1 + dt * 0.22 + Vector3(0, 0, -0.08), p1 - dt * 0.15, Vector3(0, 0, 1), Color(0.8, 0.8, 0.8), true)
	tb("tinta", c + Vector3(0, 0, 0.1), c + Vector3(0, 0, -0.6), 0.12, 8, Color(0.5, 0.5, 0.5))
	vg("tinta", c + Vector3(0, 0, -0.5), c + Vector3(0, 0, -2.6), 0.06, 0.06, Color(0.6, 0.6, 0.6))
	fq("tinta", c + Vector3(0, -0.5, -1.8), c + Vector3(0, -0.5, -3.0), c + Vector3(0, 0.6, -3.2), c + Vector3(0, 0.4, -1.9), Vector3(1, 0, 0), Color(0.85, 0.82, 0.76), true)
	vg("metal_escuro", c + Vector3(0, -0.2, -0.4), Vector3(0, 0.5, 0), 0.04, 0.04)

func feno() -> void:
	tb("palha", Vector3(-0.6, 0.7, 0), Vector3(0.6, 0.7, 0), 0.72, 10, Color(1.0, 0.94, 0.8))
	_col(Vector3(-0.6, 0.0, -0.7), Vector3(0.6, 1.4, 0.7))

func trator() -> void:
	var cores := [Color(0.72, 0.2, 0.16), Color(0.3, 0.48, 0.26), Color(0.86, 0.6, 0.18), Color(0.3, 0.36, 0.5)]
	var c: Color = cores[rng.randi() % cores.size()]
	# rodas grandes atrás e pequenas na frente (pneu com cravos, aro pintado), para-lamas e faróis
	for s: float in [-1.0, 1.0]:
		_roda(Vector3(s * 1.2, 0.85, -0.9), Vector3(1, 0, 0), 0.85, 0.5, c, true, 12)
		_roda(Vector3(s * 0.84, 0.48, 1.5), Vector3(1, 0, 0), 0.48, 0.28, c, true, 10)
		bx(_W("tinta"), Vector3(s * 0.92, 1.76, -1.85), Vector3(s * 1.5, 1.82, 0.05), false, c)
		bx(_W("tinta"), Vector3(s * 0.5, 1.3, 2.0), Vector3(s * 0.62, 1.44, 2.12), false, Color(0.95, 0.92, 0.7))
	# corpo, capô com a grade e escapamento
	bx(_W("tinta"), Vector3(-0.5, 0.6, 0.0), Vector3(0.5, 1.6, 2.2), true, c)
	bx(_W("tinta"), Vector3(-0.75, 0.6, -1.5), Vector3(0.75, 1.5, 0.0), true, c)
	bx(["tinta", "tinta", "detalhes", "tinta", "tinta", "tinta"], Vector3(-0.42, 0.55, 2.2), Vector3(0.42, 1.45, 2.3), false, Color(0.75, 0.75, 0.72), {"uvr": RD_GRELHA})
	tb("tinta", Vector3(0.25, 1.6, 1.6), Vector3(0.25, 2.5, 1.6), 0.06, 6, Color(0.22, 0.22, 0.22))
	# banco, volante e santo antônio
	bx(_W("borracha"), Vector3(-0.3, 1.5, -1.2), Vector3(0.3, 1.62, -0.7), false, Color(0.3, 0.3, 0.3))
	bx(_W("borracha"), Vector3(-0.3, 1.62, -1.25), Vector3(0.3, 2.0, -1.15), false, Color(0.3, 0.3, 0.3))
	tb("metal_escuro", Vector3(0, 1.6, -0.2), Vector3(0, 2.0, 0.05), 0.03, 6)
	tb("tinta", Vector3(0, 1.98, 0.03), Vector3(0, 2.02, 0.06), 0.2, 8, Color(0.15, 0.15, 0.15))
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
## antena parabólica de satélite (ver _antena_sat no fim do arquivo)
func antena() -> void:
	_antena_sat()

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

## cacto com gomos de verdade: cristas redondas (com os espinhos da textura) e vincos nos vales. A casca é uma série
## de anéis de 2n pontos (par = vale, ímpar = crista) ligados em faixas e fechada em cima numa ponta redonda.
const GOMO_VALE := 0.86         # raio do vale entre dois gomos (fração do raio da crista)

## anel de gomos em volta de c, no plano (ex, ey)
func _anel_gomos(c: Vector3, ex: Vector3, ey: Vector3, r: float, n: int) -> Array:
	var pts: Array = []
	for j in 2 * n:
		var a := PI * j / n
		pts.append(c + (ex * cos(a) + ey * sin(a)) * r * (GOMO_VALE if j % 2 == 0 else 1.0))
	return pts

## casca de gomos: anéis (de baixo para cima), centro de cada anel, v da textura de cada anel e a ponta de cima
func _casca_gomos(aneis: Array, cens: Array, vs: Array, n: int, apice: Vector3) -> void:
	var na := aneis.size()
	var m := 2 * n
	# faixas: normais das faces (k = gomo, f = 0 do vale à crista, 1 da crista ao vale seguinte); a última faixa é a ponta
	var fn: Array = []
	for i in na:
		var linha: Array = []
		var A: Array = aneis[i]
		var cm: Vector3 = cens[i]
		for k in n:
			for f in 2:
				var a0: Vector3 = A[(2 * k + f) % m]
				var a1: Vector3 = A[(2 * k + f + 1) % m]
				var nn: Vector3
				var meio: Vector3
				if i + 1 < na:
					var B: Array = aneis[i + 1]
					var b0: Vector3 = B[(2 * k + f) % m]
					var b1: Vector3 = B[(2 * k + f + 1) % m]
					nn = (b1 - a0).cross(b0 - a1)
					meio = (a0 + a1 + b0 + b1) * 0.25 - ((cm + (cens[i + 1] as Vector3)) * 0.5)
				else:
					nn = (a1 - a0).cross(apice - a0)
					meio = (a0 + a1 + apice) / 3.0 - cm
				nn = nn.normalized()
				if nn.dot(meio) < 0.0:
					nn = -nn
				linha.append(nn)
		fn.append(linha)
	# normal de cada canto de cada face: crista = média das 4 faces em volta (redonda); vale = só o lado da face (vinco)
	var u0 := 1.0 / 24.0             # a textura tem 12 gomos de largura: vale em k/12, crista em (k + 0.5)/12
	for i in na:
		var A: Array = aneis[i]
		for k in n:
			for f in 2:
				var jf := 2 * k + f
				var nf := []
				for lado in 2:                       # 0 = canto jf, 1 = canto jf + 1
					var j := jf + lado
					var lst := [i]
					if i > 0:
						lst.append(i - 1)
					var soma := Vector3.ZERO
					for ii in lst:
						if j % 2 == 1:
							var kk := (j - 1) / 2
							soma += (fn[ii][kk * 2] as Vector3) + (fn[ii][kk * 2 + 1] as Vector3)
						else:
							soma += fn[ii][k * 2 + f] as Vector3
					var nv := soma.normalized()
					if j % 2 == 0:
						# vale: puxa um pouco para a média dos dois lados (vinco macio)
						var kd := (j / 2) % n
						var ko := (kd - 1 + n) % n
						var dois: Vector3 = Vector3.ZERO
						for ii in lst:
							dois += (fn[ii][kd * 2] as Vector3) + (fn[ii][ko * 2 + 1] as Vector3)
						nv = (nv * 0.75 + dois.normalized() * 0.25).normalized()
					nf.append(nv)
				var a0: Vector3 = A[jf % m]
				var a1: Vector3 = A[(jf + 1) % m]
				var ua := jf * u0
				var ub := (jf + 1) * u0
				if i + 1 < na:
					var B: Array = aneis[i + 1]
					var b0: Vector3 = B[jf % m]
					var b1: Vector3 = B[(jf + 1) % m]
					# normais de cima: as mesmas regras na faixa de cima (a de cima e esta)
					var nb := []
					for lado in 2:
						var j := jf + lado
						var lst2 := [i]
						if i + 1 < na:
							lst2.append(i + 1)
						var soma2 := Vector3.ZERO
						for ii in lst2:
							if ii >= fn.size():
								continue
							if j % 2 == 1:
								var kk := (j - 1) / 2
								soma2 += (fn[ii][kk * 2] as Vector3) + (fn[ii][kk * 2 + 1] as Vector3)
							else:
								soma2 += fn[ii][k * 2 + f] as Vector3
						var nv2 := soma2.normalized()
						if j % 2 == 0:
							var kd := (j / 2) % n
							var ko := (kd - 1 + n) % n
							var dois2 := Vector3.ZERO
							for ii in lst2:
								if ii >= fn.size():
									continue
								dois2 += (fn[ii][kd * 2] as Vector3) + (fn[ii][ko * 2 + 1] as Vector3)
							nv2 = (nv2 * 0.75 + dois2.normalized() * 0.25).normalized()
						nb.append(nv2)
					K.quad_n("cacto", [P(a0), P(a1), P(b1), P(b0)], [_nw(nf[0]), _nw(nf[1]), _nw(nb[1]), _nw(nb[0])],
						[Vector2(ua, -float(vs[i])), Vector2(ub, -float(vs[i])), Vector2(ub, -float(vs[i + 1])), Vector2(ua, -float(vs[i + 1]))], Color.WHITE)
				else:
					var va := -float(vs[i])
					var vp := va - (apice - (cens[i] as Vector3)).length()
					K.tri_n("cacto", [P(a0), P(a1), P(apice)], [_nw(nf[0]), _nw(nf[1]), _nw((apice - (cens[i] as Vector3)).normalized())],
						[Vector2(ua, va), Vector2(ub, va), Vector2((ua + ub) * 0.5, vp)], Color.WHITE)

func _nw(nl: Vector3) -> Vector3:
	return (T.basis * nl).normalized()

## braço: sai do tronco na horizontal, faz a curva redonda para cima (sem buraco embaixo) e termina numa ponta redonda
func _braco_cacto(dir: Vector3, hb: float, dv: float, topo: float, r: float, n: int) -> void:
	var L := Vector3.UP.cross(dir).normalized()
	var rb := clampf(dv * 0.5, 0.3, 0.45)           # raio da curva
	var d1 := dv - rb                                 # onde a curva começa (distância do eixo do tronco)
	var aneis: Array = []
	var cens: Array = []
	var vs: Array = []
	var comp := 0.0
	var ant := Vector3.ZERO
	# [centro, direção do braço, raio]
	var pas: Array = [[dir * 0.1 + Vector3(0, hb, 0), dir, r * 0.84], [dir * d1 + Vector3(0, hb, 0), dir, r * 0.95]]
	for g: float in [30.0, 60.0, 90.0]:
		var t := deg_to_rad(g)
		pas.append([dir * (d1 + rb * sin(t)) + Vector3(0, hb + rb * (1.0 - cos(t)), 0), (dir * cos(t) + Vector3.UP * sin(t)).normalized(), r])
	var yc := maxf(topo - 0.17, hb + rb + 0.1)
	pas.append([dir * dv + Vector3(0, yc, 0), Vector3.UP, r])
	pas.append([dir * dv + Vector3(0, topo - 0.06, 0), Vector3.UP, r * 0.62])
	for q in pas.size():
		var c: Vector3 = pas[q][0]
		var tg: Vector3 = pas[q][1]
		var M := tg.cross(L).normalized()
		aneis.append(_anel_gomos(c, L, M, float(pas[q][2]), n))
		cens.append(c)
		if q > 0:
			comp += c.distance_to(ant)
		vs.append(comp)
		ant = c
	_casca_gomos(aneis, cens, vs, n, dir * dv + Vector3(0, topo, 0))

func _cacto(v: int) -> void:
	var H := 3.8 if v == 0 else 4.6
	var r := 0.3
	# tronco: 8 gomos, pé um pouco mais fino, topo redondo
	var nt := 8
	var perfil := [Vector2(r * 0.93, -0.2), Vector2(r, 0.35), Vector2(r * 0.98, H - 0.55), Vector2(r * 0.8, H - 0.24), Vector2(r * 0.42, H - 0.07)]
	var aneis: Array = []
	var cens: Array = []
	var vs: Array = []
	var giro := rng.randf() * TAU
	var ex := Vector3(cos(giro), 0, sin(giro))
	var ez := Vector3(-ex.z, 0, ex.x)
	var comp := 0.0
	for q in perfil.size():
		var pf: Vector2 = perfil[q]
		var c := Vector3(0, pf.y, 0)
		aneis.append(_anel_gomos(c, ex, ez, pf.x, nt))
		cens.append(c)
		if q > 0:
			comp += Vector2(pf.x - (perfil[q - 1] as Vector2).x, pf.y - (perfil[q - 1] as Vector2).y).length()
		vs.append(comp)
	_casca_gomos(aneis, cens, vs, nt, Vector3(0, H, 0))
	# braços (a segunda variante tem dois, em lados opostos; o giro da cópia varia o resto)
	var nb := 1 if v == 0 else 2
	var ang := rng.randf() * TAU
	for i in nb:
		var dir := Vector3(cos(ang), 0, sin(ang)) * (1.0 if i == 0 else -1.0)
		var hb := rng.randf_range(1.3, 2.2) if i == 0 else rng.randf_range(1.8, 2.6)
		var dv := 0.1 + rng.randf_range(0.55, 0.8)
		var topo := hb - 0.12 + rng.randf_range(1.2, 1.8)
		_braco_cacto(dir, hb, dv, topo, 0.2, 6)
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

# ================================================================ observatório: radiotelescópio, cerca, pátio, postes, painéis, placa
## materiais dos objetos do observatório (mesmas camadas da textura dos prédios)
func _ob_mats_obj() -> void:
	_ob_mats()
	if K.MAT.has("ob_prato"):
		return
	K._m("ob_prato", "branco", 0.55, 0.12, Color(0.95, 0.95, 0.94), Vector2(4, 4))
	K._m("ob_solar", "branco", 0.12, 0.45, Color(0.16, 0.22, 0.38), Vector2(1, 1))
	K._m("ob_faixa", "branco", 0.85, 0.0, Color(0.93, 0.93, 0.9), Vector2(1, 1), 2)
	K._m("ob_vidro_lamp", "branco", 0.2, 0.0, Color(1.0, 0.98, 0.9), Vector2(1, 1))

## colisão de um segmento (caixa girada) em coordenadas locais do objeto
func _ob_cseg(a: Vector3, b2: Vector3, w2: float, h: float) -> void:
	var d := b2 - a
	var L := d.length()
	if L < 0.01:
		return
	var zz := d / L
	var up := Vector3.UP if absf(zz.y) < 0.95 else Vector3.FORWARD
	var xx := up.cross(zz).normalized()
	var yy := zz.cross(xx).normalized()
	K.col(Transform3D(T.basis.orthonormalized() * Basis(xx, yy, zz), P((a + b2) * 0.5)), Vector3(w2, h, L) * e)

## prato parabólico: vértice V, eixo a (para onde olha), "cima" wv (perpendicular a a), raio R, foco fo; nr anéis x ns gomos.
## Frente (côncava) clara com os anéis de painéis, costas cinza, aro na borda.
func _prato(V: Vector3, a: Vector3, wv: Vector3, R: float, fo: float, nr: int, ns: int, cf: Color, cc: Color) -> void:
	var u := wv.cross(a).normalized()
	var Tb := T.basis.orthonormalized()
	var tp: Vector2 = K.MAT["ob_prato"].t
	var esp := 0.025 + 0.012 * R
	for j in nr:
		var r0 := R * j / nr
		var r1 := R * (j + 1) / nr
		var s0 := r0 * r0 / (4.0 * fo)
		var s1 := r1 * r1 / (4.0 * fo)
		var tom := cf if j % 2 == 0 else cf * Color(0.955, 0.955, 0.96)
		for i in ns:
			var f0 := TAU * i / ns
			var f1 := TAU * (i + 1) / ns
			var e0 := u * cos(f0) + wv * sin(f0)
			var e1 := u * cos(f1) + wv * sin(f1)
			var A := V + a * s0 + e0 * r0
			var B := V + a * s0 + e1 * r0
			var C := V + a * s1 + e1 * r1
			var D := V + a * s1 + e0 * r1
			var nA := (a - e0 * (r0 / (2.0 * fo))).normalized()
			var nB := (a - e1 * (r0 / (2.0 * fo))).normalized()
			var nC := (a - e1 * (r1 / (2.0 * fo))).normalized()
			var nD := (a - e0 * (r1 / (2.0 * fo))).normalized()
			var U := [Vector2(f0 * maxf(r0, 0.3) / tp.x, r0 / tp.y), Vector2(f1 * maxf(r0, 0.3) / tp.x, r0 / tp.y), Vector2(f1 * r1 / tp.x, r1 / tp.y), Vector2(f0 * r1 / tp.x, r1 / tp.y)]
			K.quad_n("ob_prato", [P(A), P(B), P(C), P(D)], [Tb * nA, Tb * nB, Tb * nC, Tb * nD], U, tom)
			K.quad_n("ob_prato", [P(A - nA * esp), P(B - nB * esp), P(C - nC * esp), P(D - nD * esp)], [-(Tb * nA), -(Tb * nB), -(Tb * nC), -(Tb * nD)], U, cc)
	var sR := R * R / (4.0 * fo)
	var nR := (a - u * (R / (2.0 * fo))).normalized()
	_ob_anel("ob_aco", V + a * (sR - esp - 0.06 * R / 6.0), V + a * (sR + 0.03), R + 0.04 * R / 6.0 + 0.02, R - 0.02, ns, cf * 0.93, cc)

## radiotelescópio (e = 1: prato de 12 m): sapata, torre redonda com porta, rolamento de azimute, plataforma giratória com
## guarda-corpo, garfo com o eixo de elevação, prato com treliça atrás, quadripé com a cabine do receptor no foco,
## macaco de elevação, escada de marinheiro e casinha de equipamentos. o[5] = elevação (graus); o prato olha para +z local.
func radiotelescopio(o: Array) -> void:
	_ob_mats_obj()
	var elv := deg_to_rad(float(o[5]) if o.size() > 5 else 55.0)
	var R := 6.0
	var fo := 4.8
	var bco := Color(0.95, 0.95, 0.94)
	var cz := Color(0.72, 0.73, 0.75)
	var esc := Color(0.22, 0.23, 0.25)
	# sapata e torre
	trn("concreto", Vector3(0, -0.9, 0), [Vector2(3.3, 0.0), Vector2(3.3, 1.25), Vector2(3.05, 1.35), Vector2(0.0, 1.35)], 28, Color(0.82, 0.81, 0.78))
	ccil(Vector3(0, -0.9, 0), 3.3, 1.35)
	trn("ob_aco", Vector3(0, 0.45, 0), [Vector2(1.55, 0.0), Vector2(1.2, 3.9), Vector2(0.0, 3.9)], 24, bco)
	ccil(Vector3(0, 0.45, 0), 1.45, 3.9)
	# porta (no lado +z) e respiros
	var rz := 1.55 - 0.35 * (0.1 / 3.9)
	K.quad("porta", P(Vector3(-0.42, 0.5, rz + 0.03)), P(Vector3(0.42, 0.5, rz + 0.03)), P(Vector3(0.42, 2.5, rz - 0.15)), P(Vector3(-0.42, 2.5, rz - 0.15)),
		(T.basis * Vector3(0, 0.17, 1)).normalized(), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Color(0.75, 0.8, 0.85))
	for k in 2:
		var ang := PI * 0.5 + k * PI
		var dv := Vector3(sin(ang), 0, cos(ang))
		var rr := 1.55 - 0.35 * (3.0 / 3.9)
		bx(_W("metal_escuro"), dv * (rr - 0.05) + Vector3(-0.3, 3.3, -0.3) * Vector3(absf(dv.z), 1, absf(dv.x)), dv * (rr + 0.04) + Vector3(0.3, 3.6, 0.3) * Vector3(absf(dv.z), 1, absf(dv.x)), false, esc)
	# rolamento de azimute e plataforma giratória
	cil("metal_escuro", Vector3(0, 4.33, 0), 1.65, 0.38, 28, esc)
	cil("ob_aco", Vector3(0, 4.55, 0), 1.75, 0.1, 28, cz)
	bx(["ob_aco", "ob_aco", "ob_aco", "ob_aco", "metal", "ob_aco"], Vector3(-2.3, 4.65, -1.5), Vector3(2.3, 5.25, 1.5), true, bco)
	corrimao(Vector3(-2.25, 5.25, -1.45), Vector3(-0.45, 5.25, -1.45), 1.0, false, "ob_aco", bco)
	corrimao(Vector3(0.45, 5.25, -1.45), Vector3(2.25, 5.25, -1.45), 1.0, false, "ob_aco", bco)
	# garfo: dois braços afinando até o eixo de elevação
	var ye := 7.6
	for sg: float in [-1.0, 1.0]:
		var xi := sg * 1.45
		var xo := sg * 2.15
		var xi2 := sg * 1.55
		var xo2 := sg * 2.05
		hexa("ob_aco", [Vector3(xi2, ye + 0.3, -0.45), Vector3(xo2, ye + 0.3, -0.45), Vector3(xo2, ye + 0.3, 0.45), Vector3(xi2, ye + 0.3, 0.45),
			Vector3(xi, 5.25, -1.2), Vector3(xo, 5.25, -1.2), Vector3(xo, 5.25, 1.2), Vector3(xi, 5.25, 1.2)], bco, true)
		tb("metal_escuro", Vector3(sg * 1.4, ye, 0), Vector3(sg * 2.3, ye, 0), 0.42, 16, esc)
	tb("metal", Vector3(-1.45, ye, 0), Vector3(1.45, ye, 0), 0.22, 12, cz)
	# prato e estrutura de trás
	var a := Vector3(0, sin(elv), cos(elv))
	var wv := Vector3(0, cos(elv), -sin(elv))
	var u := wv.cross(a).normalized()
	var E := Vector3(0, ye, 0)
	var V := E + a * 1.5
	tb("ob_aco", E - a * 0.4, V + a * 0.02, 1.0, 20, cz)
	_prato(V, a, wv, R, fo, 8, 36, bco, Color(0.8, 0.81, 0.82))
	var nrib := 8
	for k in nrib:
		var fk := TAU * (k + 0.5) / nrib
		var ek := u * cos(fk) + wv * sin(fk)
		var tops := []
		var bots := []
		for q in 4:
			var r := lerpf(1.0, R - 0.1, q / 3.0)
			var s := r * r / (4.0 * fo)
			var nn := (a - ek * (r / (2.0 * fo))).normalized()
			var tp := V + a * s + ek * r - nn * 0.1
			tops.append(tp)
			bots.append(tp - a * lerpf(0.95, 0.15, q / 3.0))
		for q in 3:
			vg("metal", tops[q], tops[q + 1], 0.09, 0.09, cz)
			vg("metal", bots[q], bots[q + 1], 0.09, 0.09, cz)
			vg("metal", tops[q + 1], bots[q], 0.06, 0.06, cz)
			vg("metal", tops[q], bots[q], 0.06, 0.06, cz)
	# anel de travamento atrás (liga as treliças no meio)
	for k in nrib:
		var f0 := TAU * (k + 0.5) / nrib
		var f1 := TAU * (k + 1.5) / nrib
		var r := lerpf(1.0, R - 0.1, 2.0 / 3.0)
		var s := r * r / (4.0 * fo)
		var e0 := u * cos(f0) + wv * sin(f0)
		var e1 := u * cos(f1) + wv * sin(f1)
		var dpt := lerpf(0.95, 0.15, 2.0 / 3.0)
		vg("metal", V + a * (s - dpt) + e0 * r, V + a * (s - dpt) + e1 * r, 0.06, 0.06, cz)
	# quadripé e cabine do receptor no foco
	var F := V + a * fo
	for k in 4:
		var fk := TAU * k / 4.0 + PI * 0.25
		var ek := u * cos(fk) + wv * sin(fk)
		var rb2 := R * 0.9
		tb("ob_aco", V + a * (rb2 * rb2 / (4.0 * fo)) + ek * rb2, F - a * 0.25 + ek * 0.32, 0.07, 8, bco, false)
	tb("ob_aco", F - a * 0.3, F + a * 0.75, 0.46, 16, bco)
	tb("metal_escuro", F - a * 0.3, F - a * 0.78, 0.3, 14, esc, true, 0.12)
	tb("plastico", F + a * 0.75, F + a * 0.82, 0.2, 10, Color(0.9, 0.15, 0.1))
	# macaco de elevação (da plataforma até as costas do prato)
	var rj := 3.0
	var pj := V + a * (rj * rj / (4.0 * fo) - 0.75) - wv * rj
	var bj := Vector3(0, 5.25, 1.15)
	tb("metal_escuro", bj, bj.lerp(pj, 0.55), 0.17, 12, esc)
	tb("metal", bj.lerp(pj, 0.5), pj, 0.1, 10, cz)
	vg("metal", pj - wv * 0.2, pj + a * 0.72 - wv * 0.2, 0.12, 0.12, cz)
	vg("metal", pj + wv * 0.2, pj + a * 0.72 + wv * 0.2, 0.12, 0.12, cz)
	bx(_W("metal_escuro"), bj + Vector3(-0.3, 0.0, -0.25), bj + Vector3(0.3, 0.25, 0.25), false, esc)
	# escada de marinheiro atrás da torre (de 0,45 até a plataforma)
	var zl := -1.68
	for sx: float in [-0.22, 0.22]:
		vg("metal", Vector3(sx, 0.45, zl), Vector3(sx, 5.25, zl), 0.05, 0.05, cz)
	for k in 15:
		var yk := 0.75 + k * 0.3
		vg("metal", Vector3(-0.22, yk, zl), Vector3(0.22, yk, zl), 0.03, 0.03, cz)
	for yk: float in [1.2, 3.6]:
		var rr := 1.55 - 0.35 * ((yk - 0.45) / 3.9)
		for sx: float in [-0.22, 0.22]:
			vg("metal", Vector3(sx, yk, -rr + 0.05), Vector3(sx, yk, zl), 0.04, 0.04, cz)
	# casinha de equipamentos (com ar-condicionado) ao lado
	var cs := Vector3(4.6, 0.0, -2.4)
	bx(_W("concreto"), cs + Vector3(-1.5, -0.6, -1.3), cs + Vector3(1.5, 0.15, 1.3), true, Color(0.8, 0.79, 0.76))
	bx(["ob_aco", "ob_aco", "ob_aco", "ob_aco", "ob_aco", "ob_aco"], cs + Vector3(-1.3, 0.15, -1.1), cs + Vector3(1.3, 2.55, 1.1), true, Color(0.93, 0.93, 0.9))
	bx(_W("ob_aco"), cs + Vector3(-1.4, 2.55, -1.2), cs + Vector3(1.4, 2.65, 1.2), false, Color(0.85, 0.86, 0.86))
	K.quad("porta", P(cs + Vector3(-0.45, 0.15, 1.115)), P(cs + Vector3(0.45, 0.15, 1.115)), P(cs + Vector3(0.45, 2.2, 1.115)), P(cs + Vector3(-0.45, 2.2, 1.115)),
		(T.basis * Vector3(0, 0, 1)).normalized(), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Color(0.75, 0.8, 0.85))
	bx(_W("metal"), cs + Vector3(1.3, 0.9, -0.45), cs + Vector3(1.65, 1.6, 0.45), false, Color(0.88, 0.88, 0.86))
	tb("metal_escuro", cs + Vector3(1.65, 1.25, 0), cs + Vector3(1.67, 1.25, 0), 0.25, 10, esc)
	# cabos da casinha até a torre
	vg("metal_escuro", cs + Vector3(-1.3, 2.2, 0.6), Vector3(1.2, 2.2, -0.9), 0.3, 0.06, esc)

## torre de telecomunicações autoportante (e = 1: 30 m): treliça de 3 pernas afinando, pintada em faixas vermelhas e
## brancas, escada no meio, plataformas com guarda-corpo, antenas de painel, pratos de micro-ondas, mastro com
## para-raios e luz de aviso; casinha de equipamentos e esteira de cabos
func _torre_trelica() -> void:
	_ob_mats_obj()
	var H := 30.0
	var rb := 2.6
	var rt := 0.7
	var npan := 10
	var verm := Color(0.82, 0.18, 0.13)
	var bco := Color(0.96, 0.96, 0.94)
	var cz := Color(0.7, 0.71, 0.72)
	var esc := Color(0.22, 0.23, 0.25)
	var dirs: Array[Vector3] = []
	for i in 3:
		var ang := TAU * i / 3.0 + PI / 6.0
		dirs.append(Vector3(sin(ang), 0, cos(ang)))
	# sapatas e chapas de base
	for i in 3:
		var p := dirs[i] * rb
		cil("concreto", p + Vector3(0, -0.7, 0), 0.5, 1.0, 10, Color(0.8, 0.79, 0.76))
		bx(_W("metal_escuro"), p + Vector3(-0.28, 0.3, -0.28), p + Vector3(0.28, 0.34, 0.28), false, esc)
		_ob_cseg(p, dirs[i] * rt + Vector3(0, H, 0), 0.22, 0.22)
	# painéis: pernas, travessas e X em cada face
	for j in npan:
		var y0 := H * j / npan
		var y1 := H * (j + 1) / npan
		var cor := verm if (j / 2) % 2 == 0 else bco
		var r0 := lerpf(rb, rt, y0 / H)
		var r1 := lerpf(rb, rt, y1 / H)
		for i in 3:
			var d0 := dirs[i]
			var d1 := dirs[(i + 1) % 3]
			var p0 := d0 * r0 + Vector3(0, y0 + (0.32 if j == 0 else 0.0), 0)
			var p1 := d0 * r1 + Vector3(0, y1, 0)
			var q0 := d1 * r0 + Vector3(0, y0, 0)
			var q1 := d1 * r1 + Vector3(0, y1, 0)
			vg("ob_aco", p0, p1, 0.16, 0.16, cor)
			vg("ob_aco", p1, q1, 0.07, 0.07, cor)
			vg("ob_aco", d0 * r0 + Vector3(0, y0, 0), q1, 0.05, 0.05, cor)
			vg("ob_aco", q0, p1, 0.05, 0.05, cor)
	# escada no meio (trilhos e degraus)
	for sx: float in [-0.2, 0.2]:
		vg("metal", Vector3(sx, 0.3, 0), Vector3(sx, H, 0), 0.05, 0.05, cz)
	var ndg := int(H / 0.5)
	for k in ndg:
		bx(_W("metal"), Vector3(-0.2, 0.5 + k * 0.5, -0.015), Vector3(0.2, 0.53 + k * 0.5, 0.015), false, cz, {"skip": K.F_PX | K.F_NX})
	# plataformas (no meio e em cima) com guarda-corpo
	for yp: float in [H * 0.6, H]:
		var rp := lerpf(rb, rt, yp / H) + 0.75
		trn("metal", Vector3(0, yp - 0.08, 0), [Vector2(rp, 0.0), Vector2(rp, 0.08), Vector2(0.0, 0.08)], 6, Color(0.5, 0.52, 0.54))
		for k in 6:
			var a0 := TAU * k / 6.0
			var a1 := TAU * (k + 1) / 6.0
			var c0 := Vector3(cos(a0), 0, sin(a0)) * (rp - 0.05)
			var c1 := Vector3(cos(a1), 0, sin(a1)) * (rp - 0.05)
			vg("ob_aco", c0 + Vector3(0, yp, 0), c0 + Vector3(0, yp + 1.0, 0), 0.04, 0.04, bco)
			vg("ob_aco", c0 + Vector3(0, yp + 1.0, 0), c1 + Vector3(0, yp + 1.0, 0), 0.04, 0.04, bco)
			vg("ob_aco", c0 + Vector3(0, yp + 0.5, 0), c1 + Vector3(0, yp + 0.5, 0), 0.03, 0.03, bco)
	# antenas de painel (3 setores, 2 por setor) na plataforma de cima
	var rp2 := rt + 0.75
	for k in 3:
		var ang := TAU * k / 3.0
		var dv := Vector3(sin(ang), 0, cos(ang))
		var lat := Vector3(dv.z, 0, -dv.x)
		for sl: float in [-0.35, 0.35]:
			var base := dv * (rp2 - 0.1) + lat * sl
			vg("metal", base + Vector3(0, H - 0.6, 0), base + Vector3(0, H + 2.4, 0), 0.06, 0.06, cz)
			var pc := base + dv * 0.14 + Vector3(0, H + 1.0, 0)
			var bp := Basis(lat, Vector3.UP, dv)
			K.caixa("ob_aco", T * Transform3D(bp, pc), Vector3(0.3, 1.6, 0.12), bco)
	# pratos de micro-ondas (tambores com radome) nas faces
	for k in 2:
		var yk := H * (0.72 + k * 0.1)
		var ang := PI * 0.5 + k * TAU / 3.0
		var dv := Vector3(sin(ang), 0, cos(ang))
		var rk := lerpf(rb, rt, yk / H)
		var c := dv * (rk * 0.5 + 0.55) + Vector3(0, yk, 0)
		tb("ob_aco", c - dv * 0.2, c + dv * 0.15, 0.55, 18, Color(0.88, 0.88, 0.87))
		tb("pintura", c + dv * 0.15, c + dv * 0.24, 0.5, 18, Color(0.97, 0.97, 0.96))
		vg("metal", c - dv * 0.2, c - dv * (rk * 0.5 + 0.3), 0.08, 0.08, cz)
	# mastro, para-raios e luz de aviso
	tb("metal", Vector3(0, H - 0.5, 0), Vector3(0, H + 4.5, 0), 0.08, 8, cz)
	tb("metal", Vector3(0, H + 4.5, 0), Vector3(0, H + 5.6, 0), 0.02, 4, cz)
	tb("plastico", Vector3(0, H + 4.2, 0), Vector3(0, H + 4.45, 0), 0.12, 8, Color(0.95, 0.12, 0.08))
	tb("plastico", Vector3(0, H * 0.6 + 1.1, rt), Vector3(0, H * 0.6 + 1.3, rt), 0.09, 8, Color(0.95, 0.12, 0.08))
	# casinha de equipamentos e esteira de cabos
	var cs := Vector3(5.2, 0.0, 0.0)
	bx(_W("concreto"), cs + Vector3(-1.7, -0.6, -1.5), cs + Vector3(1.7, 0.15, 1.5), true, Color(0.8, 0.79, 0.76))
	bx(_W("ob_aco"), cs + Vector3(-1.5, 0.15, -1.3), cs + Vector3(1.5, 2.6, 1.3), true, Color(0.92, 0.92, 0.89))
	bx(_W("ob_aco"), cs + Vector3(-1.6, 2.6, -1.4), cs + Vector3(1.6, 2.7, 1.4), false, Color(0.84, 0.85, 0.85))
	K.quad("porta", P(cs + Vector3(-0.45, 0.15, 1.315)), P(cs + Vector3(0.45, 0.15, 1.315)), P(cs + Vector3(0.45, 2.2, 1.315)), P(cs + Vector3(-0.45, 2.2, 1.315)),
		(T.basis * Vector3(0, 0, 1)).normalized(), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Color(0.75, 0.8, 0.85))
	bx(_W("metal"), cs + Vector3(1.5, 0.9, -0.45), cs + Vector3(1.85, 1.6, 0.45), false, Color(0.88, 0.88, 0.86))
	tb("metal_escuro", cs + Vector3(1.85, 1.25, 0), cs + Vector3(1.87, 1.25, 0), 0.25, 10, esc)
	var yc := 2.3
	vg("metal", cs + Vector3(-1.5, yc, 0), Vector3(0.3, yc, 0), 0.4, 0.06, cz)
	for xk: float in [3.0, 2.0]:
		vg("metal", Vector3(xk, 0.0, 0), Vector3(xk, yc - 0.03, 0), 0.06, 0.06, cz)
		bx(_W("concreto"), Vector3(xk - 0.15, -0.3, -0.15), Vector3(xk + 0.15, 0.1, 0.15), false, Color(0.8, 0.79, 0.76))

## antena parabólica de satélite (prato de 2,4 m) num pé de cano com base de concreto, escoras, braço do alimentador
## e caixa de equipamentos; olha para +z local
func _antena_sat() -> void:
	_ob_mats_obj()
	var bco := Color(0.95, 0.95, 0.94)
	var cz := Color(0.72, 0.73, 0.75)
	var esc := Color(0.22, 0.23, 0.25)
	bx(["concreto", "concreto", "concreto", "concreto", "concreto", "concreto"], Vector3(-0.8, -0.6, -0.8), Vector3(0.8, 0.25, 0.8), true, Color(0.82, 0.81, 0.78))
	tb("metal", Vector3(0, 0.25, 0), Vector3(0, 2.25, 0), 0.1, 10, cz)
	cil("metal", Vector3(0, 0.25, 0), 0.22, 0.06, 10, cz)
	for sx: float in [-1.0, 1.0]:
		vg("metal", Vector3(sx * 0.62, 0.25, -0.62), Vector3(0, 1.45, 0), 0.05, 0.05, cz)
	var el := deg_to_rad(38.0)
	var a := Vector3(0, sin(el), cos(el))
	var wv := Vector3(0, cos(el), -sin(el))
	var E := Vector3(0, 2.35, 0)
	bx(_W("metal_escuro"), E + Vector3(-0.17, -0.2, -0.17), E + Vector3(0.17, 0.12, 0.17), false, esc)
	vg("metal_escuro", E, E + a * 0.32, 0.2, 0.2, esc)
	var V := E + a * 0.32
	var Rr := 1.2
	var fo := 0.78
	_prato(V, a, wv, Rr, fo, 4, 24, bco, Color(0.82, 0.83, 0.84))
	var F := V + a * fo
	var pb := V + a * (Rr * 0.85 * Rr * 0.85 / (4.0 * fo)) - wv * (Rr * 0.85)
	tb("metal", pb, F - a * 0.1, 0.03, 6, cz, false)
	for sx: float in [-1.0, 1.0]:
		var ps := V + a * (0.36 / (4.0 * fo)) + wv.cross(a).normalized() * (sx * 0.6)
		tb("metal", ps, F - a * 0.1, 0.018, 4, cz, false)
	tb("metal_escuro", F - a * 0.12, F + a * 0.12, 0.07, 10, esc)
	tb("plastico", F + a * 0.12, F + a * 0.2, 0.05, 10, Color(0.9, 0.9, 0.88))
	# caixa do equipamento presa no pé
	bx(_W("ob_aco"), Vector3(0.11, 0.7, -0.2), Vector3(0.45, 1.3, 0.2), false, Color(0.9, 0.9, 0.88))
	ccil(Vector3(0, -0.6, 0), 0.75, 3.0)

## cerca de alambrado: o[5] = pontos [x, z] do mundo (polígono fechado), o[6] = vãos [x, z, largura, tipo] (tipo 0 =
## portão, 1 = buraco com a tela caída); mourões a cada ~3,5 m seguindo o chão, tela (recorte), travessa em cima e faixa
## de arame farpado inclinada para fora; portão grande de correr (aberto, encostado por dentro), pequenos de abrir
func cerca_obs(o: Array) -> void:
	T = Transform3D()
	e = 1.0
	_ob_mats_obj()
	var pts: Array = o[5] if o.size() > 5 else []
	var gates: Array = o[6] if o.size() > 6 else []
	var n := pts.size()
	if n < 3:
		return
	var area := 0.0
	for i in n:
		var a0: Array = pts[i]
		var a1: Array = pts[(i + 1) % n]
		area += float(a0[0]) * float(a1[1]) - float(a1[0]) * float(a0[1])
	var H := 2.1
	for i in n:
		var pa: Array = pts[i]
		var pb: Array = pts[(i + 1) % n]
		var a := Vector2(float(pa[0]), float(pa[1]))
		var b2 := Vector2(float(pb[0]), float(pb[1]))
		var comp := a.distance_to(b2)
		if comp < 0.1:
			continue
		var dir := (b2 - a) / comp
		var fora := Vector2(dir.y, -dir.x) if area > 0.0 else Vector2(-dir.y, dir.x)
		var gl: Array[Vector3] = []
		for g0 in gates:
			var g: Array = g0
			var pg := Vector2(float(g[0]), float(g[1]))
			var t := (pg - a).dot(dir)
			var lg := float(g[2])
			if absf((pg - a).dot(fora)) < 2.0 and t > lg * 0.5 + 0.3 and t < comp - lg * 0.5 - 0.3:
				gl.append(Vector3(t - lg * 0.5, t + lg * 0.5, float(g[3]) if g.size() > 3 else 0.0))
		var cortes: Array[float] = [0.0, comp]
		for g in gl:
			cortes.append(g.x)
			cortes.append(g.y)
		cortes.sort()
		for k in cortes.size() - 1:
			var t0: float = cortes[k]
			var t1: float = cortes[k + 1]
			if t1 - t0 < 0.05:
				continue
			var no_portao := false
			for g in gl:
				if (t0 + t1) * 0.5 > g.x and (t0 + t1) * 0.5 < g.y:
					no_portao = true
			if no_portao:
				continue
			var nsg := maxi(1, ceili((t1 - t0) / 3.5))
			for s in nsg:
				var u0 := lerpf(t0, t1, float(s) / nsg)
				var u1 := lerpf(t0, t1, float(s + 1) / nsg)
				_cerca_vao(a + dir * u0, a + dir * u1, fora, H)
		for g in gl:
			if g.z > 0.5:
				_buraco_obs(a + dir * g.x, a + dir * g.y, dir, fora, H)
			else:
				_portao_obs(a + dir * g.x, a + dir * g.y, dir, fora, H)

func _cerca_alt(p: Vector2) -> float:
	return float(alt.call(p.x, p.y))

## barra de seção w x h de a até b (mundo, sem T), sem as pontas (skip padrão) para economizar triângulos
func _ob_barra(nome: String, a: Vector3, b2: Vector3, w2: float, h: float, c: Color, skip := 12) -> void:
	var d := b2 - a
	var L := d.length()
	if L < 0.001:
		return
	var zz := d / L
	var up := Vector3.UP if absf(zz.y) < 0.95 else Vector3.FORWARD
	var xx := up.cross(zz).normalized()
	var yy := zz.cross(xx).normalized()
	K.caixa(nome, Transform3D(Basis(xx, yy, zz), (a + b2) * 0.5), Vector3(w2, h, L), c, {"skip": skip})

## um vão da cerca de p0 a p1 (mundo): mourão em p0, tela, travessa e a faixa de arame farpado inclinada para fora
func _cerca_vao(p0: Vector2, p1: Vector2, fora: Vector2, H: float) -> void:
	K.sel(Vector3((p0.x + p1.x) * 0.5, 0, (p0.y + p1.y) * 0.5))
	var y0 := _cerca_alt(p0)
	var y1 := _cerca_alt(p1)
	var cm := Color(0.66, 0.68, 0.7)
	var A := Vector3(p0.x, y0, p0.y)
	var B := Vector3(p1.x, y1, p1.y)
	var up := Vector3.UP
	_cerca_mourao(p0, fora, H, cm)
	_ob_barra("metal", A + up * H, B + up * H, 0.05, 0.05, cm)
	var L := p0.distance_to(p1)
	var nn := Vector3(fora.x, 0, fora.y)
	var u0 := (p0.x * 0.7 + p0.y * 0.3) / 2.0
	var u1 := u0 + L / 2.0
	K.quad("grade", A + up * 0.04, B + up * 0.04, B + up * H, A + up * H, nn, Vector2(u0, (H - 0.04) / 2.0), Vector2(u1, (H - 0.04) / 2.0), Vector2(u1, 0.0), Vector2(u0, 0.0), Color(0.85, 0.87, 0.9))
	var fo3 := nn * 0.32
	K.quad("grade", A + up * (H + 0.05), B + up * (H + 0.05), B + up * (H + 0.38) + fo3, A + up * (H + 0.38) + fo3, (nn + up).normalized(),
		Vector2(u0, 0.2), Vector2(u1, 0.2), Vector2(u1, 0.0), Vector2(u0, 0.0), Color(0.7, 0.72, 0.75))
	var cen := (A + B) * 0.5 + up * ((H + 0.3) * 0.5)
	var ang := atan2(-(p1.y - p0.y), p1.x - p0.x)
	K.col(Transform3D(Basis(Vector3.UP, ang), cen), Vector3(L, H + 0.3 + absf(y1 - y0), 0.08))

## mourão da cerca (meio metro enterrado) com o braço do arame farpado
func _cerca_mourao(p: Vector2, fora: Vector2, H: float, cm: Color) -> void:
	var y := _cerca_alt(p)
	var A := Vector3(p.x, y, p.y)
	K.caixa("metal", Transform3D(Basis(), A + Vector3.UP * ((H - 0.5) * 0.5)), Vector3(0.08, H + 0.5, 0.08), cm, {"skip": K.F_NY})
	_ob_barra("metal", A + Vector3.UP * (H - 0.06), A + Vector3.UP * (H + 0.4) + Vector3(fora.x, 0, fora.y) * 0.33, 0.04, 0.04, cm)

## buraco na cerca: o pano de tela caído no chão (para dentro) e o mourão da ponta
func _buraco_obs(a: Vector2, b2: Vector2, dir: Vector2, fora: Vector2, H: float) -> void:
	K.sel(Vector3((a.x + b2.x) * 0.5, 0, (a.y + b2.y) * 0.5))
	var cm := Color(0.66, 0.68, 0.7)
	_cerca_mourao(a, fora, H, cm)
	var dentro := Vector3(-fora.x, 0, -fora.y)
	var d3 := Vector3(dir.x, 0, dir.y)
	var lg := a.distance_to(b2)
	var A := Vector3(a.x, _cerca_alt(a), a.y) + d3 * 0.2 + dentro * 0.15
	var B := A + d3 * (lg - 0.6) + dentro * 0.5
	var A2 := A + dentro * (H - 0.2) - d3 * 0.3
	var B2 := B + dentro * (H - 0.35) + d3 * 0.2
	var q := [A, B, B2, A2]
	for k in 4:
		var p: Vector3 = q[k]
		q[k] = Vector3(p.x, _cerca_alt(Vector2(p.x, p.z)) + 0.06 + 0.04 * k, p.z)
	K.quad("grade", q[0], q[1], q[2], q[3], Vector3.UP, Vector2(0, 0), Vector2(lg / 2.0, 0), Vector2(lg / 2.0, H / 2.0), Vector2(0, H / 2.0), Color(0.8, 0.82, 0.85))
	_ob_barra("metal", q[3] + Vector3.UP * 0.02, q[2] + Vector3.UP * 0.02, 0.05, 0.05, cm, 0)

## portão no vão de a até b (mundo): mourões grossos; largo (> 3 m) = folha de correr aberta, encostada por dentro;
## estreito = folha aberta para dentro
func _portao_obs(a: Vector2, b2: Vector2, dir: Vector2, fora: Vector2, H: float) -> void:
	K.sel(Vector3((a.x + b2.x) * 0.5, 0, (a.y + b2.y) * 0.5))
	var cm := Color(0.62, 0.64, 0.66)
	var cv := Color(0.9, 0.9, 0.88)
	var lg := a.distance_to(b2)
	for p in [a, b2]:
		var q: Vector2 = p
		var y := _cerca_alt(q)
		K.caixa("metal_escuro", Transform3D(Basis(), Vector3(q.x, y + (H + 0.5 - 0.5) * 0.5, q.y)), Vector3(0.16, H + 1.0, 0.16), cm, {"skip": K.F_NY})
		K.col(Transform3D(Basis(), Vector3(q.x, y + H * 0.5, q.y)), Vector3(0.16, H + 0.3, 0.16))
	var dentro := -fora
	var ang := atan2(-dir.y, dir.x)
	var up := Vector3.UP
	if lg > 3.0:
		var c0 := a - dir * (lg + 0.2) + dentro * 0.35
		var c1 := a - dir * 0.2 + dentro * 0.35
		var yb := minf(_cerca_alt(c0), _cerca_alt(c1))
		var A := Vector3(c0.x, yb + 0.15, c0.y)
		var B := Vector3(c1.x, yb + 0.15, c1.y)
		var hf := H - 0.1
		for pr in [[A, B], [A + up * hf, B + up * hf], [A + up * (hf * 0.5), B + up * (hf * 0.5)]]:
			_ob_barra("ob_aco", pr[0], pr[1], 0.07, 0.07, cv, 0)
		for t in 5:
			var pq := A.lerp(B, t / 4.0)
			_ob_barra("ob_aco", pq, pq + up * hf, 0.06, 0.06, cv)
		for t in 2:
			var pq := A.lerp(B, t * 0.5)
			var pr2 := A.lerp(B, t * 0.5 + 0.5)
			_ob_barra("ob_aco", pq + up * 0.03, pr2 + up * (hf - 0.03), 0.04, 0.04, cv)
		var nn := Vector3(fora.x, 0, fora.y)
		var uu := lg / 2.0
		K.quad("grade", A, B, B + up * hf, A + up * hf, nn, Vector2(0, hf / 2.0), Vector2(uu, hf / 2.0), Vector2(uu, 0), Vector2(0, 0), Color(0.85, 0.87, 0.9))
		for t in 3:
			var pq := A.lerp(B, 0.15 + t * 0.35)
			K.cilindro("borracha", pq - up * 0.15, 0.1, 0.12, 6, Color.WHITE)
		K.col(Transform3D(Basis(Vector3.UP, ang), (A + B) * 0.5 + up * (hf * 0.5)), Vector3(lg, hf, 0.1))
	else:
		var y := _cerca_alt(a)
		var A := Vector3(a.x, y + 0.1, a.y) + Vector3(dentro.x, 0, dentro.y) * 0.08
		var B := A + Vector3(dentro.x, 0, dentro.y) * (lg - 0.15)
		var hf := H - 0.3
		for pr in [[A, B], [A + up * hf, B + up * hf]]:
			_ob_barra("ob_aco", pr[0], pr[1], 0.05, 0.05, cv, 0)
		_ob_barra("ob_aco", B, B + up * hf, 0.05, 0.05, cv)
		var nn := Vector3(dir.x, 0, dir.y)
		K.quad("grade", A, B, B + up * hf, A + up * hf, nn, Vector2(0, hf / 2.0), Vector2(lg / 2.0, hf / 2.0), Vector2(lg / 2.0, 0), Vector2(0, 0), Color(0.85, 0.87, 0.9))

## piso (asfalto, vagas ou calçada) que segue o chão: retângulo o[5] x o[6] (local, girado com o objeto), o[7] = tipo
## ("asfalto" | "vagas" | "calcada"); vagas = estacionamento com as faixas brancas dos dois lados
func piso_obs(o: Array) -> void:
	_ob_mats_obj()
	var w2 := float(o[5]) if o.size() > 5 else 20.0
	var d2 := float(o[6]) if o.size() > 6 else 10.0
	var tp := String(o[7]) if o.size() > 7 else "asfalto"
	var c := Vector3(float(o[1]), 0, float(o[2]))
	var B := Basis(Vector3.UP, float(o[3]))
	T = Transform3D()
	e = 1.0
	var m: String = "asfalto" if tp != "calcada" else String(K.decal("concreto", 1))
	var cor := Color(0.92, 0.92, 0.92) if tp != "calcada" else Color(0.86, 0.84, 0.8)
	var nx := maxi(1, ceili(w2 / 4.0))
	var nz := maxi(1, ceili(d2 / 4.0))
	var tl: Vector2 = K.MAT[m].t
	for j in nz:
		for i in nx:
			var q := []
			var uv := []
			for k in 4:
				var ii := i + (1 if k == 1 or k == 2 else 0)
				var jj := j + (1 if k >= 2 else 0)
				var lx := -w2 * 0.5 + w2 * ii / nx
				var lz := -d2 * 0.5 + d2 * jj / nz
				var wp := c + B * Vector3(lx, 0, lz)
				q.append(Vector3(wp.x, float(alt.call(wp.x, wp.z)) + 0.04, wp.z))
				uv.append(Vector2(wp.x / tl.x, wp.z / tl.y))
			K.quad(m, q[0], q[1], q[2], q[3], Vector3.UP, uv[0], uv[1], uv[2], uv[3], cor)
	if tp == "vagas":
		var nv := int((w2 - 2.0) / 2.6)
		for side: float in [-1.0, 1.0]:
			var z0 := side * (d2 * 0.5 - 0.3)
			var z1 := side * (d2 * 0.5 - 5.0)
			for k in nv + 1:
				var lx := -w2 * 0.5 + 1.0 + (w2 - 2.0 - nv * 2.6) * 0.5 + k * 2.6
				_ob_faixa_chao(c, B, Vector3(lx, 0, z0), Vector3(lx, 0, z1), 0.12)
			_ob_faixa_chao(c, B, Vector3(-w2 * 0.5 + 1.0, 0, z1), Vector3(w2 * 0.5 - 1.0, 0, z1), 0.1)
	if tp == "calcada":
		# meio-fio nas beiradas compridas
		for side: float in [-1.0, 1.0]:
			for i in nx:
				var la := c + B * Vector3(-w2 * 0.5 + w2 * i / nx, 0, side * d2 * 0.5)
				var lb := c + B * Vector3(-w2 * 0.5 + w2 * (i + 1) / nx, 0, side * d2 * 0.5)
				var ya := float(alt.call(la.x, la.z))
				var yb := float(alt.call(lb.x, lb.z))
				K.viga("concreto", Vector3(la.x, ya, la.z), Vector3(lb.x, yb, lb.z), 0.15, 0.24, Color(0.85, 0.84, 0.8))

## faixa pintada no chão (decalque), de a até b (locais do piso), largura lw
func _ob_faixa_chao(c: Vector3, B: Basis, a: Vector3, b2: Vector3, lw: float) -> void:
	var d := (b2 - a)
	var L := d.length()
	if L < 0.05:
		return
	var n := maxi(1, ceili(L / 4.0))
	var lat := Vector3(-d.z, 0, d.x).normalized() * (lw * 0.5)
	for k in n:
		var pa := a + d * (float(k) / n)
		var pb := a + d * (float(k + 1) / n)
		var q := []
		for p in [pa - lat, pb - lat, pb + lat, pa + lat]:
			var wp: Vector3 = c + B * (p as Vector3)
			q.append(Vector3(wp.x, float(alt.call(wp.x, wp.z)) + 0.05, wp.z))
		K.quad("ob_faixa", q[0], q[1], q[2], q[3], Vector3.UP, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))

## poste de luz (7 m): base de concreto, poste afinando, braço e luminária
func poste_obs() -> void:
	_ob_mats_obj()
	var cz := Color(0.66, 0.68, 0.7)
	cil("concreto", Vector3(0, -0.4, 0), 0.28, 0.7, 8, Color(0.8, 0.79, 0.76))
	tb("metal", Vector3(0, 0.3, 0), Vector3(0, 7.0, 0), 0.1, 8, cz, false, 0.06)
	tb("metal", Vector3(0, 6.8, 0), Vector3(0, 7.15, 1.3), 0.045, 6, cz, false)
	bx(_W("metal"), Vector3(-0.18, 7.0, 1.1), Vector3(0.18, 7.18, 1.75), false, Color(0.55, 0.56, 0.58))
	bx(_W("ob_vidro_lamp"), Vector3(-0.15, 6.97, 1.14), Vector3(0.15, 7.0, 1.7), false, Color(1, 1, 0.95))
	ccil(Vector3(0, -0.4, 0), 0.15, 7.4)

## mesa de painéis solares: 2 fileiras de 5 painéis, inclinada 25 graus para +z local, em pés de aço
func solar_obs() -> void:
	_ob_mats_obj()
	var cz := Color(0.7, 0.71, 0.72)
	var inc := deg_to_rad(25.0)
	var L := 5.4
	var Dp := 3.5
	var dz := cos(inc) * Dp
	var dy := sin(inc) * Dp
	var y0 := 0.6
	var bt := Basis(Vector3.RIGHT, inc)
	# pés e longarinas
	for xk: float in [-2.4, 0.0, 2.4]:
		vg("metal", Vector3(xk, -0.3, dz * 0.5 - 0.15), Vector3(xk, y0 - 0.05, dz * 0.5 - 0.15), 0.08, 0.08, cz)
		vg("metal", Vector3(xk, -0.3, -dz * 0.5 + 0.15), Vector3(xk, y0 + dy - 0.1, -dz * 0.5 + 0.15), 0.08, 0.08, cz)
		vg("metal", Vector3(xk, y0 - 0.06, dz * 0.5), Vector3(xk, y0 + dy - 0.06, -dz * 0.5), 0.06, 0.1, cz)
		vg("metal", Vector3(xk, 0.0, dz * 0.5 - 0.15), Vector3(xk, y0 + dy - 0.4, -dz * 0.5 + 0.15), 0.05, 0.05, cz)
	# painéis (duas fileiras) com moldura clara e as divisões
	var cen := Vector3(0, y0 + dy * 0.5, 0)
	K.caixa(["metal", "metal", "metal", "metal", "ob_solar", "metal"], T * Transform3D(bt, cen), Vector3(L, 0.05, Dp), Color(1, 1, 1))
	for k in 6:
		var xk := -L * 0.5 + L * k / 5.0
		K.caixa("metal", T * Transform3D(bt, cen + bt * Vector3(xk, 0.03, 0)), Vector3(0.04, 0.012, Dp), Color(0.85, 0.86, 0.88))
	for k in 3:
		var zk := -Dp * 0.5 + Dp * k / 2.0
		K.caixa("metal", T * Transform3D(bt, cen + bt * Vector3(0, 0.03, zk)), Vector3(L, 0.012, 0.04), Color(0.85, 0.86, 0.88))
	_col(Vector3(-L * 0.5, -0.3, -dz * 0.5), Vector3(L * 0.5, y0 + dy, dz * 0.5))

## placa da entrada: muro baixo de pedra com o painel do nome dos dois lados e uma cupulazinha em cima
func placa_obs() -> void:
	_ob_mats_obj()
	var uv := Rect2(0, 6 / 8.0 + 0.004, 1, 1.0 / 8.0 - 0.008)
	bx(_W("pedra"), Vector3(-2.6, -0.5, -0.3), Vector3(2.6, 1.15, 0.3), true, Color(0.95, 0.9, 0.85))
	bx(_W("concreto"), Vector3(-2.7, 1.15, -0.36), Vector3(2.7, 1.27, 0.36), false, Color(0.92, 0.91, 0.88))
	for sz: float in [-1.0, 1.0]:
		bx(["metal_escuro", "metal_escuro", "placas2" if sz > 0 else "metal_escuro", "placas2" if sz < 0 else "metal_escuro", "metal_escuro", "metal_escuro"],
			Vector3(-2.15, 0.3, sz * 0.3 - (0.05 if sz < 0 else 0.0)), Vector3(2.15, 1.0, sz * 0.3 + (0.05 if sz > 0 else 0.0)), false, Color.WHITE, {"uvr": uv})
	# pilar com a cupulazinha
	bx(_W("concreto"), Vector3(2.0, 1.27, -0.3), Vector3(2.6, 1.9, 0.3), false, Color(0.92, 0.91, 0.88))
	K.cupula("ob_domo", P(Vector3(2.3, 1.9, 0)), 0.28, 12, 4, Color(0.96, 0.97, 0.98))
	bx(_W("pintura"), Vector3(1.98, 1.62, -0.31), Vector3(2.62, 1.72, 0.31), false, OB_AZUL)
