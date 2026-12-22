## Chaveiros top (lote B, pagos com a moeda premium): caveira de gelo, coroa, asas, dragão de jade, granada de ouro e
## tubo de plasma. Ver tools/chav_lib.gd (espaço do pingente: origem no olhal, pendurado para -Y, frente para +Z).
## Os efeitos animados ficam em assets/chaveiros/<id>_<parte>.gdshader (materiais mat_<id>_<parte>.tres via LIB.fx).
extends RefCounted

const LIB = preload("res://tools/chav_lib.gd")

const OURO := Color(1.0, 0.76, 0.33)

# ---------------------------------------------------------------- ajudantes

## base com o eixo Z virado para n (frente da peça) e Y o mais perto possível de cima
static func _base(n: Vector3, cima := Vector3.UP) -> Basis:
	var z := n.normalized()
	var x := cima.cross(z)
	if x.length() < 1e-5:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := z.cross(x)
	return Basis(x, y, z)

## triângulo de faceta lisa: normal da face virada para longe do ponto "dentro"
func _face(L, acab: String, cor: Variant, a: Vector3, b: Vector3, c: Vector3, dentro: Vector3) -> void:
	var nn := (b - a).cross(c - a).normalized()
	if nn.dot((a + b + c) / 3.0 - dentro) < 0.0:
		nn = -nn
	L.tri(acab, cor, a, b, c, nn, nn, nn)

## gema lapidada de facetas lisas: cintura = contorno 2D (plano XY, centro na origem), coroa até z = alt com a mesa
## (pontos do meio das arestas puxados para o centro por k) e o pavilhão de trás até z = -fundo (0 = sem).
func _gema(L, acab: String, cor: Variant, cont: PackedVector2Array, alt: float, k: float, fundo: float, t: Transform3D) -> void:
	L.push(t)
	var g: PackedVector2Array = LIB.ccw(cont.duplicate())
	var n := g.size()
	var m := PackedVector2Array()
	for i in n:
		m.append((g[i] + g[(i + 1) % n]) * 0.5 * k)
	var dentro := Vector3(0, 0, alt * 0.35 - fundo * 0.3)
	var topo := Vector3(0, 0, alt)
	for i in n:
		var j := (i + 1) % n
		var p := (i - 1 + n) % n
		var g0 := Vector3(g[i].x, g[i].y, 0)
		var g1 := Vector3(g[j].x, g[j].y, 0)
		var mi := Vector3(m[i].x, m[i].y, alt)
		var mj := Vector3(m[j].x, m[j].y, alt)
		var mp := Vector3(m[p].x, m[p].y, alt)
		_face(L, acab, cor, topo, mi, mj, dentro)
		_face(L, acab, cor, g0, g1, mi, dentro)
		_face(L, acab, cor, mp, g0, mi, dentro)
		if fundo > 0.0:
			_face(L, acab, cor, g0, g1, Vector3(0, 0, -fundo), dentro)
	L.pop()

## quadradinho de efeito (faísca, halo) que o shader abre virado para a câmera: centro c; na cor vão a fase (r), o
## tamanho relativo (g) e o tipo (b). O shader acha o centro por VERTEX - UV * 1 mm.
func _sprite(L, acab: String, c: Vector3, fase: float, tam := 1.0, tipo := 0.0) -> void:
	var s := 0.001
	var col := Color(fase, tam, tipo, 1.0)
	var n := Vector3.BACK
	var p := [c + Vector3(-s, -s, 0), c + Vector3(s, -s, 0), c + Vector3(s, s, 0), c + Vector3(-s, s, 0)]
	var uv := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	L.tri(acab, col, p[0], p[1], p[2], n, n, n, uv[0], uv[1], uv[2])
	L.tri(acab, col, p[0], p[2], p[3], n, n, n, uv[0], uv[2], uv[3])

## contorno 2D -> laço de pontos 3D no plano z (para tubo de moldura)
static func _laco(cont: PackedVector2Array, z := 0.0) -> Array:
	var o := []
	for p in LIB.ccw(cont.duplicate()):
		o.append(Vector3(p.x, p.y, z))
	o.append(o[0])
	return o

## fita chata (alavanca, tira): passa um retângulo de cantos redondos (meia-largura w na direção "lado", meia-espessura
## e) pelos pontos suavizados, com as pontas fechadas
func _fita(L, acab: String, cor: Variant, pts: Array, w: float, e: float, lado: Vector3, suave := 3, nu := 10) -> void:
	var path: Array = LIB._spline(pts, suave)
	var n := path.size()
	var T := []
	for i in n:
		T.append(((path[mini(i + 1, n - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized())
	var secao := func(i: int, a: float) -> Vector3:
		var t: Vector3 = T[i]
		var b := (lado - t * lado.dot(t)).normalized()
		var nn := t.cross(b)
		return (path[i] as Vector3) + b * (w * LIB.sp(cos(a), 0.35)) + nn * (e * LIB.sp(sin(a), 0.35))
	L.superficie(acab, cor, func(u: float, v: float) -> Vector3:
		return secao.call(clampi(int(round(v * (n - 1))), 0, n - 1), u * TAU), nu, n - 1)
	for k in [0, n - 1]:
		var nt: Vector3 = -(T[0] as Vector3) if k == 0 else T[n - 1]
		for j in nu:
			L.tri(acab, cor, path[k], secao.call(k, TAU * j / nu), secao.call(k, TAU * (j + 1) / nu), nt, nt, nt)

# ---------------------------------------------------------------- coroa

## coroa real de ouro com arcos, pontas com bolinhas, gemas lapidadas, faixa de contas e veludo vermelho por dentro
func m_coroa(L) -> void:
	LIB.fx("coroa_ouro", "coroa_ouro.gdshader", {})
	LIB.fx("coroa_gema", "coroa_gema.gdshader", {})
	LIB.fx("coroa_veludo", "coroa_veludo.gdshader", {})
	LIB.fx("coroa_brilho", "coroa_brilho.gdshader", {})
	var RX := 0.0200
	var RZ := 0.0150
	var ez := RZ / RX
	var yb := -0.0435
	var yt := -0.0295
	var ym := (yb + yt) * 0.5
	# faixa: perfil com as contas em cima e embaixo, elíptica (escala em z)
	L.uv2 = Vector2(1, 0)
	L.push(Transform3D(Basis.from_scale(Vector3(1, 1, ez)), Vector3(0, yb, 0)))
	var pf := [Vector2(0.0180, 0.0004), Vector2(0.0200, 0.0), Vector2(0.0207, 0.0005), Vector2(0.0207, 0.0015),
		Vector2(0.0200, 0.0020), Vector2(0.0200, 0.0120), Vector2(0.0207, 0.0125), Vector2(0.0207, 0.0135),
		Vector2(0.0200, 0.0140), Vector2(0.0180, 0.0136), Vector2(0.0180, 0.0004)]
	L.torno("coroa_ouro", OURO, Vector3.ZERO, pf, 24)
	L.pop()
	L.uv2 = Vector2(2, 0)
	# pontas: altas nos quatro lados (os arcos saem delas), baixas no meio
	var alta := PackedVector2Array([Vector2(-0.0042, -0.0035), Vector2(0.0042, -0.0035), Vector2(0.0040, 0.0005),
		Vector2(0.0024, 0.0045), Vector2(0.0010, 0.0085), Vector2(0.0005, 0.0105), Vector2(-0.0005, 0.0105),
		Vector2(-0.0010, 0.0085), Vector2(-0.0024, 0.0045), Vector2(-0.0040, 0.0005)])
	var baixa := PackedVector2Array([Vector2(-0.0032, -0.0035), Vector2(0.0032, -0.0035), Vector2(0.0028, 0.0010),
		Vector2(0.0012, 0.0045), Vector2(0.0004, 0.0062), Vector2(-0.0004, 0.0062), Vector2(-0.0012, 0.0045),
		Vector2(-0.0028, 0.0010)])
	for i in 8:
		var th := deg_to_rad(45.0 * i)
		var n := Vector3(cos(th) / RX, 0, sin(th) / RZ).normalized()
		var pos := Vector3(0.0191 * cos(th), yt, 0.0191 * ez * sin(th))
		var b := _base(n)
		L.push(Transform3D(b, pos))
		if i % 2 == 0:
			L.chapa("coroa_ouro", OURO, alta, 0.0016, Vector3.ZERO, 0.0005)
			L.esfera("coroa_ouro", OURO, Vector3(0, 0.0122, 0), Vector3.ONE * 0.0021, 8, 5)
		else:
			L.chapa("coroa_ouro", OURO, baixa, 0.0015, Vector3.ZERO, 0.0004)
			L.esfera("coroa_ouro", OURO, Vector3(0, 0.0075, 0), Vector3.ONE * 0.0015, 6, 4)
		L.pop()
	# arcos cruzados (de contas): saem das bolinhas das pontas altas e se encontram embaixo da bola de cima
	L.uv2 = Vector2(4, 0)
	var arco := [Vector3(0.0191, -0.0170, 0), Vector3(0.0178, -0.0138, 0), Vector3(0.0138, -0.0112, 0),
		Vector3(0.0072, -0.0099, 0), Vector3(0.0, -0.0098, 0), Vector3(-0.0072, -0.0099, 0), Vector3(-0.0138, -0.0112, 0),
		Vector3(-0.0178, -0.0138, 0), Vector3(-0.0191, -0.0170, 0)]
	L.tubo("coroa_ouro", OURO, arco, 0.0011, 6, 2, false)
	var arco_z := []
	for p in arco:
		arco_z.append(Vector3(0, p.y - 0.0003, p.x * ez))
	L.tubo("coroa_ouro", OURO, arco_z, 0.0011, 6, 2, false)
	# bola de cima com o olhal
	L.uv2 = Vector2(2, 0)
	L.esfera("coroa_ouro", OURO, Vector3(0, -0.0068, 0), Vector3.ONE * 0.0030, 10, 7)
	L.toro("coroa_ouro", OURO, Vector3(0, -0.0097, 0), Vector3.UP, 0.0016, 0.0006, 10, 4)
	L.olhal(OURO, 0.0034, 0.0011, "coroa_ouro")
	# veludo
	L.uv2 = Vector2(0, 0)
	L.push(Transform3D(Basis.from_scale(Vector3(1, 1, ez)), Vector3.ZERO))
	var pv := [Vector2(0.0177, -0.0400)]
	for i in 5:
		var a := deg_to_rad(22.5 * i)
		pv.append(Vector2(0.0178 * cos(a), -0.0296 + 0.0192 * sin(a)))
	L.torno("coroa_veludo", Color(1, 1, 1), Vector3.ZERO, pv, 22)
	L.pop()
	# gemas na faixa: rubi grande na frente e atrás, safiras e esmeraldas em volta
	var rubi := Color(0.9, 0.04, 0.1)
	var safira := Color(0.1, 0.3, 1.0)
	var esmeralda := Color(0.05, 0.85, 0.35)
	var gemas := [[90.0, rubi, true], [270.0, rubi, true], [45.0, safira, false], [135.0, esmeralda, false],
		[0.0, esmeralda, false], [180.0, safira, false]]
	for gi in gemas.size():
		var gd: Array = gemas[gi]
		var th := deg_to_rad(float(gd[0]))
		var n := Vector3(cos(th) / RX, 0, sin(th) / RZ).normalized()
		var sup := Vector3(0.0200 * cos(th), ym, 0.0200 * ez * sin(th))
		var b := _base(n)
		var grande: bool = gd[2]
		var rx := 0.0032 if grande else 0.0026
		var ry := 0.0042 if grande else 0.0026
		var cont: PackedVector2Array = LIB.elipse2d(rx, ry, 10 if grande else 8)
		L.uv2 = Vector2(3, float(gi) * 0.137)
		_gema(L, "coroa_gema", gd[1], cont, 0.0016 if grande else 0.0013, 0.55, 0.0, Transform3D(b, sup - n * 0.0002))
		L.uv2 = Vector2(2, 0)
		L.push(Transform3D(b * Basis.from_scale(Vector3(rx + 0.0004, ry + 0.0004, 0.004) / 0.004), sup + n * 0.0001))
		L.toro("coroa_ouro", OURO, Vector3.ZERO, Vector3.BACK, 0.004, 0.0005, 10 if grande else 8, 3)
		L.pop()
	# faíscas
	L.uv2 = Vector2.ZERO
	var fs := [Vector3(0.0015, -0.0060, 0.0026), Vector3(0.0191, -0.0173, 0.0), Vector3(0.0, -0.0173, 0.0143),
		Vector3(-0.0191, -0.0173, 0.0), Vector3(0.0080, -0.0372, 0.0142), Vector3(-0.0130, -0.0420, 0.0120),
		Vector3(0.0105, -0.0104, 0.0)]
	for i in fs.size():
		_sprite(L, "coroa_brilho", fs[i], float(i) / fs.size(), 0.7 + 0.3 * float(i % 2))

# ---------------------------------------------------------------- plasma

## tubo de plasma: vidro entre tampas de aço e ouro, com arcos violeta/ciano tremendo entre os eletrodos acesos
func m_plasma(L) -> void:
	LIB.fx("plasma_metal", "plasma_metal.gdshader", {})
	LIB.fx("plasma_vidro", "plasma_vidro.gdshader", {})
	LIB.fx("plasma_arco", "plasma_arco.gdshader", {})
	LIB.fx("plasma_brilho", "plasma_brilho.gdshader", {})
	var escuro := Color(0.13, 0.14, 0.18)
	var prata := Color(0.72, 0.73, 0.78)
	var y0 := -0.0170          # ponta do eletrodo de cima
	var y1 := -0.0450          # ponta do eletrodo de baixo
	# olhal e alça
	L.olhal(OURO, 0.0034, 0.0011, "plasma_metal")
	L.cilindro("plasma_metal", OURO, Vector3(0, -0.0032, 0), Vector3(0, -0.0060, 0), 0.0012, 10)
	L.toro("plasma_metal", OURO, Vector3(0, -0.0057, 0), Vector3.UP, 0.0021, 0.0006, 14, 5)
	# tampa de cima (aço torneado) e a de baixo (espelhada), com faixas de ouro
	var tampa := [Vector2(0, -0.0130), Vector2(0.0076, -0.0130), Vector2(0.0079, -0.0127), Vector2(0.0079, -0.0090),
		Vector2(0.0076, -0.0087), Vector2(0.0076, -0.0080), Vector2(0.0079, -0.0077), Vector2(0.0079, -0.0073),
		Vector2(0.0070, -0.0065), Vector2(0.0050, -0.0060), Vector2(0.0028, -0.0057), Vector2(0, -0.0056)]
	L.torno("plasma_metal", escuro, Vector3.ZERO, tampa, 22)
	var tampa_b := []
	for i in range(tampa.size() - 1, -1, -1):
		var p: Vector2 = tampa[i]
		tampa_b.append(Vector2(p.x, -0.0620 - p.y))
	L.torno("plasma_metal", escuro, Vector3.ZERO, tampa_b, 22)
	for yc in [-0.0103, -0.0517]:
		var fx := [Vector2(0.0079, yc - 0.0011), Vector2(0.0086, yc - 0.0007), Vector2(0.0086, yc + 0.0007),
			Vector2(0.0079, yc + 0.0011)]
		L.torno("plasma_metal", OURO, Vector3.ZERO, fx, 22)
	# ponteira de ouro embaixo
	L.cone("plasma_metal", OURO, Vector3(0, -0.0562, 0), Vector3(0, -0.0614, 0), 0.0024, 0.0, 12)
	L.esfera("plasma_metal", OURO, Vector3(0, -0.0566, 0), Vector3(0.0030, 0.0012, 0.0030), 12, 4)
	# grades de ouro por fora do vidro (atrás e dos lados, a frente fica livre)
	for a in [30.0, 150.0, 270.0]:
		var th := deg_to_rad(a)
		var d := Vector3(cos(th), 0, sin(th)) * 0.0083
		L.cilindro("plasma_metal", OURO, d + Vector3(0, -0.0110, 0), d + Vector3(0, -0.0510, 0), 0.00055, 6)
	# eletrodos
	L.cilindro("plasma_metal", prata, Vector3(0, -0.0128, 0), Vector3(0, y0 + 0.0008, 0), 0.0007, 8)
	L.cilindro("plasma_metal", prata, Vector3(0, -0.0492, 0), Vector3(0, y1 - 0.0008, 0), 0.0007, 8)
	L.esfera("brilho", Color(0.92, 0.85, 1.0), Vector3(0, y0 + 0.0004, 0), Vector3.ONE * 0.0012, 8, 6)
	L.esfera("brilho", Color(0.92, 0.85, 1.0), Vector3(0, y1 - 0.0004, 0), Vector3.ONE * 0.0012, 8, 6)
	# volume de luz do miolo e halos dos eletrodos
	L.uv2 = Vector2(1, 0)
	L.torno("plasma_brilho", Color(1, 1, 1), Vector3.ZERO, [Vector2(0.0056, -0.0470), Vector2(0.0056, -0.0150)], 16)
	L.uv2 = Vector2(2, 0)
	_sprite(L, "plasma_brilho", Vector3(0, y0, 0), 0.0, 1.0)
	_sprite(L, "plasma_brilho", Vector3(0, y1, 0), 0.5, 1.0)
	# arcos: fitas retas no eixo (o shader desloca e vira para a câmera)
	var n := 30
	for k in 4:
		L.uv2 = Vector2(3, 0.17 + 0.23 * k)
		for i in n:
			var ta := float(i) / n
			var tb := float(i + 1) / n
			var ya := lerpf(y0, y1, ta)
			var yb := lerpf(y0, y1, tb)
			var s := 0.0001
			var a := Vector3(-s, ya, 0)
			var b := Vector3(s, ya, 0)
			var c := Vector3(s, yb, 0)
			var d := Vector3(-s, yb, 0)
			L.tri("plasma_arco", Color(1, 1, 1), a, b, c, Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector2(-1, ta), Vector2(1, ta), Vector2(1, tb))
			L.tri("plasma_arco", Color(1, 1, 1), a, c, d, Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector2(-1, ta), Vector2(1, tb), Vector2(-1, tb))
	# vidro (por último: transparente)
	L.uv2 = Vector2.ZERO
	var vd := [Vector2(0.0064, -0.0492), Vector2(0.0068, -0.0472), Vector2(0.0070, -0.0310), Vector2(0.0068, -0.0148),
		Vector2(0.0064, -0.0128)]
	L.torno("plasma_vidro", Color(1, 1, 1), Vector3.ZERO, vd, 24)

# ---------------------------------------------------------------- granada de ouro

## granada de ouro polido com gomos gravados, rubi engastado, alavanca e a argola de puxar como pendurador
func m_granada_ouro(L) -> void:
	LIB.fx("granada_ouro_ouro", "granada_ouro_ouro.gdshader", {})
	LIB.fx("granada_ouro_gema", "granada_ouro_gema.gdshader", {})
	LIB.fx("granada_ouro_brilho", "granada_ouro_brilho.gdshader", {})
	var A := "granada_ouro_ouro"
	var yc := -0.0390
	var AY := 0.0180
	var BR := 0.0136
	# olhal, argola (no plano YZ, presa no olhal) e o laço do pino (no plano XY, preso na argola)
	L.uv2 = Vector2.ZERO
	L.olhal(OURO, 0.0034, 0.0011, A)
	L.toro(A, OURO, Vector3(0, -0.0062, 0), Vector3(1, 0, 1).normalized(), 0.0055, 0.00085, 22, 6)
	L.toro(A, OURO, Vector3(0, -0.0124, 0), Vector3.BACK, 0.0019, 0.00055, 12, 5)
	# espoleta: cabeça e corpo liso, colar com rosca
	L.torno(A, OURO, Vector3.ZERO, [Vector2(0.0, -0.0200), Vector2(0.0042, -0.0200), Vector2(0.0042, -0.0161),
		Vector2(0.0047, -0.0158), Vector2(0.0047, -0.0151), Vector2(0.0039, -0.0143), Vector2(0.0020, -0.0138),
		Vector2(0.0, -0.0137)], 16)
	L.uv2 = Vector2(2, 0)
	L.torno(A, OURO, Vector3.ZERO, [Vector2(0, -0.0228), Vector2(0.0062, -0.0228), Vector2(0.0064, -0.0224),
		Vector2(0.0064, -0.0203), Vector2(0.0060, -0.0199), Vector2(0.0, -0.0199)], 18)
	L.torno(A, OURO, Vector3.ZERO, [Vector2(0, -0.0577), Vector2(0.0028, -0.0577), Vector2(0.0034, -0.0572),
		Vector2(0.0034, -0.0560)], 16)
	# corpo (ovo); os gomos são desenhados pelo shader
	L.uv2 = Vector2(1, 0)
	L.superficie(A, OURO, func(u: float, v: float) -> Vector3:
		var th := u * TAU
		var ph := -PI * 0.5 + v * PI
		var r := BR * cos(ph) * (1.0 - 0.06 * sin(ph))
		return Vector3(r * cos(th), yc + AY * sin(ph), r * sin(th)), 30, 18)
	# alavanca: sai da cabeça da espoleta, passa pelo ombro e desce rente ao corpo (lado direito, um pouco para a frente)
	L.uv2 = Vector2.ZERO
	var tl := deg_to_rad(20.0)
	var rd := Vector3(cos(tl), 0, sin(tl))
	var lado := Vector3(-sin(tl), 0, cos(tl))
	var pl := [[0.30, -1.47], [0.62, -1.52], [0.86, -1.80], [1.04, -2.26], [1.22, -2.80], [1.40, -3.35], [1.48, -3.85],
		[1.45, -4.30], [1.39, -4.55], [1.44, -4.75]]
	var pts := []
	for q in pl:
		pts.append(rd * float(q[0]) * 0.01 + Vector3(0, float(q[1]) * 0.01, 0))
	_fita(L, A, OURO.darkened(0.05), pts, 0.0022, 0.00045, lado, 2)
	# rubi engastado na frente, com aro
	var rx := 0.0038
	var ry := 0.0048
	L.uv2 = Vector2(3, 0.31)
	_gema(L, "granada_ouro_gema", Color(0.95, 0.05, 0.1), LIB.elipse2d(rx, ry, 10), 0.0019, 0.55, 0.0,
		Transform3D(Basis(), Vector3(0, yc, BR - 0.0003)))
	L.uv2 = Vector2.ZERO
	L.push(Transform3D(Basis.from_scale(Vector3(rx + 0.0004, ry + 0.0004, 0.004) / 0.004), Vector3(0, yc, BR)))
	L.toro(A, OURO, Vector3.ZERO, Vector3.BACK, 0.004, 0.0006, 14, 4)
	L.pop()
	# faíscas
	var fs := [Vector3(0.0090, -0.0310, 0.0110), Vector3(-0.0100, -0.0450, 0.0095), Vector3(0.0, -0.0062, 0.0055),
		Vector3(0.0140, -0.0360, 0.0060), Vector3(-0.0060, -0.0260, 0.0100), Vector3(0.0040, -0.0500, 0.0100)]
	for i in fs.size():
		_sprite(L, "granada_ouro_brilho", fs[i], float(i) / fs.size(), 0.75 + 0.25 * float(i % 2))

# ---------------------------------------------------------------- asas

## pena (contorno 2D): da raiz (0, 0) até a ponta (comp, 0); larg = meia-largura (o lado de cima é mais estreito)
static func _pena2d(comp: float, larg: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(comp, 0), Vector2(0.84 * comp, 0.62 * larg), Vector2(0.48 * comp, 0.85 * larg),
		Vector2(0.14 * comp, 0.5 * larg), Vector2(0, 0), Vector2(0.14 * comp, -0.62 * larg), Vector2(0.48 * comp, -larg),
		Vector2(0.84 * comp, -0.78 * larg)])

## uma pena chapada com borda de ouro: raiz em h (relativo à raiz da asa), apontando para o ângulo a (graus), no z dado;
## a cor leva os dados para o shader (ao longo, de lado, borda, fase)
func _pena(L, h: Vector2, a: float, comp: float, larg: float, z: float, fase: float, giro := 0.0) -> void:
	var t := Transform3D(Basis(Vector3.BACK, deg_to_rad(a)) * Basis(Vector3.RIGHT, deg_to_rad(giro)), Vector3(h.x, h.y, z))
	L.push(t)
	var cf := func(p: Vector3) -> Color:
		return Color(clampf(p.x / comp, 0.0, 1.0), clampf(0.5 + 0.5 * p.y / larg, 0.0, 1.0), 0.0, fase)
	var cb := func(p: Vector3) -> Color:
		return Color(clampf(p.x / comp, 0.0, 1.0), 0.5, 1.0, fase)
	L.chapa("asas_pena", cf, _pena2d(comp, larg), 0.0013, Vector3.ZERO, 0.00045, cb)
	L.pop()

## asa direita (no espaço da raiz: x para fora, y para cima); a esquerda é a mesma espelhada. Três fileiras: as
## primárias atrás (longas, em leque), as coberteiras no meio e a placa recortada do braço na frente.
func _asa(L) -> void:
	var cm := 0.01
	var prim := [[1.55, 0.88, -78.0, 2.05, 0.30], [1.36, 0.92, -87.0, 2.10, 0.31], [1.14, 0.88, -96.0, 2.0, 0.31],
		[0.92, 0.78, -105.0, 1.85, 0.30], [0.70, 0.62, -114.0, 1.6, 0.28], [0.48, 0.42, -122.0, 1.3, 0.26]]
	for i in prim.size():
		var q: Array = prim[i]
		_pena(L, Vector2(q[0], q[1]) * cm, float(q[2]), float(q[3]) * cm, float(q[4]) * cm, -0.0042 + 0.00035 * i,
			float(i) / 6.0, 10.0 * (1 - 2 * (i % 2)))
	var cob := [[1.50, 1.0, -80.0, 1.25, 0.30], [1.28, 1.02, -92.0, 1.25, 0.30], [1.05, 0.96, -104.0, 1.15, 0.29],
		[0.80, 0.84, -114.0, 1.05, 0.27], [0.55, 0.64, -124.0, 0.9, 0.25]]
	for i in cob.size():
		var q: Array = cob[i]
		_pena(L, Vector2(q[0], q[1]) * cm, float(q[2]), float(q[3]) * cm, float(q[4]) * cm, -0.0024 + 0.0003 * i,
			0.15 + float(i) / 6.0, -8.0 * (1 - 2 * (i % 2)))
	var pl := PackedVector2Array()
	for q in [[-0.05, 0.10], [0.30, 0.62], [0.75, 0.98], [1.20, 1.16], [1.55, 1.12], [1.78, 0.95], [1.62, 0.55],
			[1.48, 0.70], [1.25, 0.52], [1.10, 0.68], [0.88, 0.45], [0.72, 0.58], [0.50, 0.30], [0.36, 0.38], [0.15, 0.0]]:
		pl.append(Vector2(q[0], q[1]) * cm)
	pl = LIB.arredondar(pl, 0.0007, 1)
	var cf := func(p: Vector3) -> Color:
		return Color(clampf((0.0118 - p.y) / 0.012, 0.0, 1.0) * 0.35, 1.0, 0.0, 0.95)
	var cb := func(p: Vector3) -> Color:
		return Color(0.15, 0.5, 1.0, 0.95)
	L.chapa("asas_pena", cf, pl, 0.0015, Vector3(0, 0, -0.0010), 0.0005, cb)

## par de asas de penas brancas com borda de ouro presas num coração lapidado, com uma gota de cristal pendurada
func m_asas(L) -> void:
	LIB.fx("asas_pena", "asas_pena.gdshader", {})
	LIB.fx("asas_gema", "asas_gema.gdshader", {})
	LIB.fx("asas_brilho", "asas_brilho.gdshader", {})
	var raiz := Vector3(0.0045, -0.0135, -0.0020)
	# asas (a esquerda espelhada)
	for lado in [-1.0, 1.0]:
		L.uv2 = Vector2(1 if lado < 0.0 else 2, 0)
		L.push(Transform3D(Basis.from_scale(Vector3(lado * 0.96, 0.98, 1)), Vector3(0.0045 * lado, raiz.y, raiz.z)))
		_asa(L)
		L.pop()
	# coração lapidado com moldura de ouro
	var yc := -0.0150
	var tam := 0.0085
	var cor_c: PackedVector2Array = LIB.coracao2d(tam, 20)
	L.uv2 = Vector2(1, 0.41)
	_gema(L, "asas_gema", Color(1.0, 0.16, 0.38), cor_c, 0.0036, 0.6, 0.0026, Transform3D(Basis(), Vector3(0, yc, 0.0)))
	L.uv2 = Vector2(3, 0)
	var moldura := []
	for p in LIB.ccw(cor_c.duplicate()):
		moldura.append(Vector3(p.x, p.y + yc, 0.0))
	moldura.append(moldura[0])
	L.tubo("asas_pena", Color(1, 1, 1, 0), moldura, 0.0007, 6, 1, false)
	# alça: olhal, conta e haste até o vão de cima do coração
	L.olhal(OURO, 0.0034, 0.0011, "asas_pena")
	L.cilindro("asas_pena", Color(1, 1, 1, 0), Vector3(0, -0.0030, 0), Vector3(0, yc + 5.0 * tam / 16.0 + 0.0004, 0), 0.0010, 10)
	L.esfera("asas_pena", Color(1, 1, 1, 0), Vector3(0, -0.0072, 0), Vector3(0.0016, 0.0019, 0.0016), 10, 6)
	# argolinha na ponta do coração e a gota de cristal (balança pelo shader)
	var ponta := yc - 17.0 * tam / 16.0
	L.toro("asas_pena", Color(1, 1, 1, 0), Vector3(0, ponta - 0.0011, 0), Vector3.RIGHT, 0.0016, 0.00045, 10, 4)
	var gota := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		gota.append(Vector2(sin(a) * sin(a * 0.5) * 0.0044, cos(a) * 0.0074))
	L.uv2 = Vector2(2, 0.77)
	_gema(L, "asas_gema", Color(0.8, 0.92, 1.0), gota, 0.0022, 0.55, 0.0018, Transform3D(Basis(), Vector3(0, ponta - 0.0100, 0)))
	# faíscas flutuando em volta
	L.uv2 = Vector2.ZERO
	var fs := [Vector3(0.019, -0.006, 0.003), Vector3(-0.020, -0.010, 0.003), Vector3(0.022, -0.020, 0.002),
		Vector3(-0.017, -0.024, 0.003), Vector3(0.010, -0.028, 0.004), Vector3(-0.004, -0.010, 0.006),
		Vector3(0.006, -0.002, 0.004), Vector3(-0.011, -0.002, 0.004)]
	for i in fs.size():
		_sprite(L, "asas_brilho", fs[i], float(i) / fs.size(), 0.65 + 0.35 * float(i % 2))

# ---------------------------------------------------------------- dragão

## dragão-serpente de jade com chifres, bigodes e veios de ouro acesos, enrolado numa pérola que brilha
func m_dragao(L) -> void:
	LIB.fx("dragao_jade", "dragao_jade.gdshader", {})
	LIB.fx("dragao_perola", "dragao_perola.gdshader", {})
	LIB.fx("dragao_aura", "dragao_aura.gdshader", {})
	var J := "dragao_jade"
	var cm := 0.01
	var P := Vector3(0, -3.4, 0) * cm
	var RP := 0.85 * cm
	# pérola
	L.uv2 = Vector2.ZERO
	L.esfera("dragao_perola", Color(1, 1, 1), P, Vector3.ONE * RP, 14, 10)
	# base da cabeça: focinho para a frente, um pouco para a esquerda e para baixo
	var F := Vector3(-0.45, -0.3, 0.84).normalized()
	var U := (Vector3.UP - F * Vector3.UP.dot(F)).normalized()
	var R := U.cross(F)
	var hb := Basis(R, U, F)
	var H := Vector3(0.0, -1.45, 0.1) * cm
	# corpo: sai de dentro da cabeça, desce por trás à direita, passa embaixo, sobe pela esquerda na frente e cruza a
	# frente da pérola até o rabo
	var pts := [H - F * 0.1 * cm, H + (-F * 0.45 - U * 0.25) * cm]
	for q in [[0.85, -2.05, -0.35], [1.3, -2.8, -0.45], [1.25, -3.75, -0.7], [0.5, -4.5, -0.65], [-0.55, -4.6, -0.05],
			[-1.3, -3.95, 0.55], [-1.3, -3.0, 0.85], [-0.6, -2.5, 1.05], [0.35, -2.7, 1.05], [0.95, -3.35, 0.95],
			[1.05, -4.0, 0.75], [0.8, -4.45, 0.6]]:
		pts.append(Vector3(q[0], q[1], q[2]) * cm)
	var raio := func(t: float) -> float:
		return (0.30 + 0.05 * sin(PI * minf(t * 2.5, 1.0))) * (1.0 - 0.78 * smoothstep(0.35, 1.0, t)) * cm
	L.uv2 = Vector2(1, 0)
	L.tubo(J, Color(0.5, 0, 0), pts, raio, 10, 3, true)
	# barbatanas no dorso (para fora da volta) e o rabo de chama
	var path: Array = LIB._spline(pts, 3)
	var n := path.size()
	L.uv2 = Vector2(2, 0)
	var fin := PackedVector2Array([Vector2(-0.25, -0.05), Vector2(0.15, -0.05), Vector2(0.14, 0.06), Vector2(0.30, 0.36),
		Vector2(-0.02, 0.14)])
	for tf in [0.17, 0.27, 0.37, 0.47, 0.57, 0.67, 0.77]:
		var i := int(tf * (n - 1))
		var c: Vector3 = path[i]
		var T: Vector3 = ((path[i + 1] as Vector3) - (path[i - 1] as Vector3)).normalized()
		var O := (c - P)
		O = (O - T * O.dot(T)).normalized()
		var r: float = raio.call(tf)
		var esc := r / (0.32 * cm)
		var fl := PackedVector2Array()
		for p in fin:
			fl.append(p * cm * esc)
		L.push(Transform3D(Basis(T, O, T.cross(O)), c + O * r * 0.75))
		L.chapa(J, Color(0.75, 0, 0), fl, 0.0007 * esc, Vector3.ZERO, 0.0002)
		L.pop()
	var cT: Vector3 = path[n - 1]
	var TT: Vector3 = ((path[n - 1] as Vector3) - (path[n - 3] as Vector3)).normalized()
	var OT := (cT - P)
	OT = (OT - TT * OT.dot(TT)).normalized()
	var chama := PackedVector2Array()
	for q in [[-0.05, 0.08], [0.32, 0.34], [0.30, 0.14], [0.62, 0.12], [0.42, 0.0], [0.58, -0.22], [0.26, -0.12],
			[-0.05, -0.08]]:
		chama.append(Vector2(q[0], q[1]) * cm)
	L.push(Transform3D(Basis(TT, OT, TT.cross(OT)), cT))
	L.chapa(J, Color(0.7, 0, 0), chama, 0.0008, Vector3.ZERO, 0.00025)
	L.pop()
	# cabeça (espaço da cabeça: x = direita dela, y = cima, z = focinho), um pouco maior que o corpo pede
	L.push(Transform3D(hb * Basis.from_scale(Vector3.ONE * 1.3), H))
	L.bloco(J, Color(0.6, 0, 0), Vector3(0, 0.04, -0.04) * cm, Vector3(0.36, 0.30, 0.40) * cm, 0.6, 12, 8)
	L.bloco(J, Color(0.55, 0, 0), Vector3(0, -0.04, 0.50) * cm, Vector3(0.24, 0.17, 0.42) * cm, 0.5, 12, 8)
	L.bloco(J, Color(0.38, 0, 0), Vector3(0, -0.24, 0.40) * cm, Vector3(0.19, 0.08, 0.36) * cm, 0.6, 10, 6)
	# sobrancelhas grossas por cima dos olhos
	for sx in [-1.0, 1.0]:
		L.bloco(J, Color(0.7, 0, 0), Vector3(0.22 * sx, 0.22, 0.20) * cm, Vector3(0.14, 0.07, 0.17) * cm, 0.6, 8, 5)
	# chifres longos para trás
	for sx in [-1.0, 1.0]:
		var ch := []
		for q in [[0.15, 0.24, -0.12], [0.22, 0.46, -0.36], [0.28, 0.60, -0.72], [0.36, 0.64, -1.12], [0.48, 0.58, -1.42]]:
			ch.append(Vector3(float(q[0]) * sx, q[1], q[2]) * cm)
		L.tubo(J, Color(0.75, 0, 0), ch, func(t: float) -> float: return 0.095 * (1.0 - 0.85 * t) * cm, 5, 2, true)
	# crina de chama atrás da cabeça e as barbatanas das bochechas
	var crina := PackedVector2Array()
	for q in [[-0.2, 0.1], [0.3, 0.45], [0.55, 0.38], [0.5, 0.25], [0.85, 0.2], [0.7, 0.08], [1.0, -0.05], [0.6, -0.15],
			[0.0, -0.1]]:
		crina.append(Vector2(q[0], q[1]) * cm)
	L.push(Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(0, 0.12, -0.25) * cm))
	L.chapa(J, Color(0.75, 0, 0), crina, 0.0009, Vector3.ZERO, 0.0003)
	L.pop()
	var boch := PackedVector2Array()
	for q in [[0.0, 0.1], [0.45, 0.16], [0.32, 0.04], [0.62, -0.06], [0.0, -0.1]]:
		boch.append(Vector2(q[0], q[1]) * cm)
	for sx in [-1.0, 1.0]:
		var bx := Vector3(0.45 * sx, 0.0, -0.89).normalized()
		L.push(Transform3D(Basis(bx, Vector3.UP, bx.cross(Vector3.UP)), Vector3(0.30 * sx, -0.10, 0.02) * cm))
		L.chapa(J, Color(0.75, 0, 0), boch, 0.0006, Vector3.ZERO, 0.0002)
		L.pop()
	# olhos acesos, presas e bigodes de ouro (balançam)
	L.uv2 = Vector2(5, 0)
	for sx in [-1.0, 1.0]:
		L.esfera(J, Color(1, 1, 1), Vector3(0.24 * sx, 0.11, 0.25) * cm, Vector3.ONE * 0.075 * cm, 6, 4)
	L.uv2 = Vector2(3, 0)
	for sx in [-1.0, 1.0]:
		L.cone(J, OURO, Vector3(0.11 * sx, -0.16, 0.80) * cm, Vector3(0.11 * sx, -0.33, 0.82) * cm, 0.035 * cm, 0.0, 6)
	L.uv2 = Vector2(4, 0)
	for sx in [-1.0, 1.0]:
		var bg := []
		for q in [[0.20, -0.10, 0.80], [0.48, -0.14, 0.70], [0.78, -0.28, 0.48], [0.96, -0.50, 0.22], [1.02, -0.78, 0.0]]:
			bg.append(Vector3(float(q[0]) * sx, q[1], q[2]) * cm)
		L.tubo(J, OURO, bg, func(t: float) -> float: return 0.04 * (1.0 - 0.7 * t) * cm, 3, 3, false)
	L.pop()
	# olhal de ouro preso numa conta de ouro no alto da cabeça
	L.uv2 = Vector2(3, 0)
	var topo: Vector3 = H + hb * (Vector3(0, 0.42, -0.06) * cm)
	L.olhal(OURO, 0.0034, 0.0011, J)
	L.cilindro(J, OURO, Vector3(0, -0.0030, 0), topo, 0.0010, 8)
	L.esfera(J, OURO, topo, Vector3(0.0018, 0.0014, 0.0018), 8, 5)
	# halo da pérola e faíscas
	L.uv2 = Vector2.ZERO
	var halo := 0.001
	L.tri("dragao_aura", Color(0, 1, 1), P + Vector3(-halo, -halo, 0), P + Vector3(halo, -halo, 0), P + Vector3(halo, halo, 0),
		Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1))
	L.tri("dragao_aura", Color(0, 1, 1), P + Vector3(-halo, -halo, 0), P + Vector3(halo, halo, 0), P + Vector3(-halo, halo, 0),
		Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1))
	var fs := [Vector3(-0.0075, -0.0285, 0.007), Vector3(0.0080, -0.0400, 0.006), Vector3(-0.0040, -0.0430, 0.008),
		Vector3(0.0110, -0.0250, 0.004), Vector3(-0.0150, -0.0350, 0.006)]
	for i in fs.size():
		_sprite(L, "dragao_aura", fs[i], float(i) / fs.size(), 0.7 + 0.3 * float(i % 2), 0.0)

# ---------------------------------------------------------------- caveira de gelo

## elipsoide como distância aproximada (boa perto da superfície): < 0 dentro
static func _elip(p: Vector3, c: Vector3, r: Vector3) -> float:
	var q := (p - c) / r
	var k0 := q.length()
	var k1 := (q / r).length()
	if k1 < 1e-9:
		return -minf(r.x, minf(r.y, r.z))
	return k0 * (k0 - 1.0) / k1

static func _smin(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25

## a caveira em cm (centro do crânio perto da origem, frente para +Z): crânio, rosto, maçãs, queixo, têmporas fundas,
## órbitas, nariz de pera com o septo
static func _caveira(p: Vector3) -> float:
	var m := Vector3(absf(p.x), p.y, p.z)
	var d := _elip(p, Vector3(0, 0.28, -0.12), Vector3(1.1, 1.06, 1.2))
	d = _smin(d, _elip(p, Vector3(0, -0.66, 0.45), Vector3(0.74, 0.58, 0.76)), 0.32)
	d = _smin(d, _elip(m, Vector3(0.64, -0.5, 0.62), Vector3(0.4, 0.24, 0.42)), 0.14)
	d = _smin(d, _elip(p, Vector3(0, -1.2, 0.44), Vector3(0.6, 0.38, 0.62)), 0.22)
	d = -_smin(-d, _elip(m, Vector3(1.2, -0.42, 0.3), Vector3(0.3, 0.42, 0.55)), 0.25)
	d = -_smin(-d, _elip(m, Vector3(0.74, -1.02, 0.55), Vector3(0.3, 0.24, 0.42)), 0.18)
	d = -_smin(-d, _elip(m, Vector3(0.41, -0.28, 1.0), Vector3(0.36, 0.33, 0.42)), 0.1)
	var nx := m.x - (0.07 - 0.2 * (p.y + 0.78))
	d = -_smin(-d, _elip(Vector3(nx, p.y, p.z), Vector3(0, -0.78, 1.12), Vector3(0.12, 0.2, 0.3)), 0.06)
	return d

## dados da caveira para o shader: r = fundo das órbitas, g = nariz, b = faixa dos dentes
static func _caveira_dados(p: Vector3) -> Color:
	var m := Vector3(absf(p.x), p.y, p.z)
	var qo := ((m - Vector3(0.41, -0.28, 1.0)) / Vector3(0.36, 0.33, 0.42)).length()
	var olho := (1.0 - smoothstep(0.95, 1.25, qo)) * clampf((1.3 - p.z) / 0.5, 0.0, 1.0)
	var nx := m.x - (0.07 - 0.2 * (p.y + 0.78))
	var qn := (Vector3(nx, p.y + 0.78, p.z - 1.12) / Vector3(0.12, 0.2, 0.3)).length()
	var nariz := 1.0 - smoothstep(0.95, 1.3, qn)
	var dente := smoothstep(-1.36, -1.3, p.y) * (1.0 - smoothstep(-1.0, -0.95, p.y)) * smoothstep(0.62, 0.85, p.z)
	dente *= 1.0 - smoothstep(0.42, 0.56, m.x)
	return Color(olho, nariz, dente, 1.0)

static func _sdf_normal(f: Callable, p: Vector3) -> Vector3:
	var e := 0.004
	return Vector3(f.call(p + Vector3(e, 0, 0)) - f.call(p - Vector3(e, 0, 0)),
		f.call(p + Vector3(0, e, 0)) - f.call(p - Vector3(0, e, 0)),
		f.call(p + Vector3(0, 0, e)) - f.call(p - Vector3(0, 0, e))).normalized()

## ponto da superfície na direção dir saindo de c: anda de fora (rmax) para dentro até entrar, depois bissecção
static func _sdf_raio(f: Callable, c: Vector3, dir: Vector3, rmax: float) -> Vector3:
	var t := rmax
	var fora := rmax
	while t > 0.0 and float(f.call(c + dir * t)) >= 0.0:
		fora = t
		t -= 0.025
	var a := maxf(t, 0.0)
	var b := fora
	for i in 14:
		var m := (a + b) * 0.5
		if float(f.call(c + dir * m)) < 0.0:
			a = m
		else:
			b = m
	return c + dir * (a + b) * 0.5

## n + 1 valores de a até b com os passos distribuídos pela densidade w (mais pontos onde w é maior)
static func _tabela(w: Callable, a: float, b: float, n: int) -> PackedFloat32Array:
	var fino := 400
	var acc := PackedFloat32Array([0.0])
	var tot := 0.0
	for i in fino:
		tot += float(w.call(a + (b - a) * (i + 0.5) / fino))
		acc.append(tot)
	var out := PackedFloat32Array()
	var k := 0
	for j in n + 1:
		var alvo := tot * j / n
		while k < fino - 1 and acc[k + 1] < alvo:
			k += 1
		var fr := clampf((alvo - acc[k]) / maxf(acc[k + 1] - acc[k], 1e-9), 0.0, 1.0)
		out.append(a + (b - a) * (k + fr) / fino)
	return out

## caveira de gelo que brilha por dentro, olhos acesos, geada que cintila, pingentes pingando e tampa de prata
func m_caveira_gelo(L) -> void:
	var cm := 0.01
	var E := 1.12 * cm
	var xs := Transform3D(Basis.from_scale(Vector3.ONE * E), Vector3(0, -2.58, 0) * cm)
	var sdf := func(p: Vector3) -> float: return _caveira(p)
	LIB.fx("caveira_gelo_gelo", "caveira_gelo_gelo.gdshader", {"nucleo": xs * Vector3(0, -0.2, 0.05), "raio": 1.3 * E,
		"orig": xs.origin, "escala": E, "gota": 0.0011})
	LIB.fx("caveira_gelo_brilho", "caveira_gelo_brilho.gdshader", {})
	var G := "caveira_gelo_gelo"
	var PRATA := Color(0.86, 0.9, 0.97)
	# caveira (mais quadradinhos no rosto)
	var NU := 34
	var NV := 26
	var phis := _tabela(func(a: float) -> float: return 1.0 + 1.5 * exp(-pow(a / 0.85, 2.0)), -PI, PI, NU)
	var ths := _tabela(func(t: float) -> float: return 1.0 + 1.3 * exp(-pow((t - 1.9) / 0.6, 2.0)), 0.0, PI, NV)
	var C := Vector3(0, -0.35, 0.15)
	L.push(xs)
	L.uv2 = Vector2(1, 0)
	L.superficie(G, func(p: Vector3) -> Color: return _caveira_dados(p), func(u: float, v: float) -> Vector3:
		var ph: float = phis[clampi(roundi(u * NU), 0, NU)]
		var th: float = ths[clampi(roundi(v * NV), 0, NV)]
		return _sdf_raio(sdf, C, Vector3(sin(th) * sin(ph), cos(th), sin(th) * cos(ph)), 2.3), NU, NV, true, false)
	# tampa de prata com 5 folhas, colada no alto do crânio, com a borda virada para dentro
	var CC := Vector3(0, 0.25, -0.1)
	var NUC := 30
	var NVC := 6
	L.uv2 = Vector2(4, 0)
	L.superficie(G, PRATA, func(u: float, v: float) -> Vector3:
		var ph := (u - 0.5) * TAU
		var te := 0.6 + 0.36 * pow(maxf(cos(5.0 * ph), 0.0), 1.3)
		var j := roundi(v * NVC)
		var th := te * minf(float(j) / (NVC - 1), 1.0)
		var s := _sdf_raio(sdf, CC, Vector3(sin(th) * sin(ph), cos(th), sin(th) * cos(ph)), 2.3)
		return s + _sdf_normal(sdf, s) * (0.075 if j < NVC else -0.03), NUC, NVC, true, false)
	var topo_l := _sdf_raio(sdf, CC, Vector3.UP, 2.3) + Vector3(0, 0.075, 0)
	# pingentes de gelo embaixo do queixo
	L.uv2 = Vector2(2, 0)
	var ponta := Vector3.ZERO
	for q in [[0.0, 1.05, 0.13], [-0.24, 0.75, 0.1], [0.25, 0.85, 0.1], [-0.45, 0.45, 0.075], [0.46, 0.52, 0.075]]:
		var x: float = q[0]
		var z := 0.66 - 0.35 * absf(x)
		var b := _sdf_raio(sdf, Vector3(x, -1.0, z), Vector3.DOWN, 1.2)
		var lg: float = q[1]
		var r0: float = q[2]
		var rp := 0.06 if x == 0.0 else 0.0
		L.torno(G, Color(0, 0, 0), b + Vector3(0, 0.05, 0), [Vector2(r0, 0.1), Vector2(r0 * 0.85, -0.2 * lg),
			Vector2(r0 * 0.55, -0.5 * lg), Vector2(maxf(r0 * 0.25, rp * 1.3), -0.8 * lg), Vector2(rp, -0.97 * lg),
			Vector2(0, -lg)], 6)
		if x == 0.0:
			ponta = xs * (b + Vector3(0, 0.05 - lg, 0))
	L.pop()
	# gota (o shader faz ela crescer, cair e sumir)
	L.uv2 = Vector2(3, 0)
	L.esfera(G, Color(0, 0, 0), ponta - Vector3(0, 0.0011, 0), Vector3.ONE * 0.0011, 8, 6)
	# olhal e argola de prata até a tampa
	L.uv2 = Vector2(4, 0)
	var topo := xs * topo_l
	L.olhal(PRATA, 0.0034, 0.0011, G)
	L.cilindro(G, PRATA, Vector3(0, -0.0032, 0), topo, 0.0009, 8)
	L.esfera(G, PRATA, topo + Vector3(0, 0.0004, 0), Vector3(0.0017, 0.0012, 0.0017), 8, 5)
	# luz dos olhos e faíscas de geada
	L.uv2 = Vector2.ZERO
	for sx in [-1.0, 1.0]:
		_sprite(L, "caveira_gelo_brilho", xs * Vector3(0.41 * sx, -0.3, 0.78), 0.0, 1.0, 1.0)
	var fs := [Vector3(-0.6, 0.75, 0.95), Vector3(0.9, -0.45, 0.8), Vector3(0.38, 1.15, 0.7), Vector3(0.25, -2.0, 0.6),
		Vector3(-0.55, -1.45, 0.85), Vector3(0.55, 0.45, 1.05)]
	for i in fs.size():
		_sprite(L, "caveira_gelo_brilho", xs * (fs[i] as Vector3), float(i) / fs.size(), 0.7 + 0.3 * float(i % 2), 0.0)
