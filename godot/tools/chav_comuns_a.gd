## Chaveiros comuns (parte A): cartucho, bússola, mosquetão, apito, lanterna, pimenta, abacaxi, patinho, âncora,
## ferradura e raio. Ver tools/chav_lib.gd (espaço do pingente: origem no olhal, pendurado para -Y, frente para +Z).
extends RefCounted

const LIB = preload("res://tools/chav_lib.gd")

# ---------------------------------------------------------------- ajudantes

## superfície com a cor escolhida por parâmetro: f(u, v) -> [posição, cor]
func _sup(L, acab: String, f: Callable, nu: int, nv: int, fecha_u := true, fecha_v := false) -> void:
	var cores := {}
	var pos := func(u: float, v: float) -> Vector3:
		var r: Array = f.call(u, v)
		cores[r[0]] = r[1]
		return r[0]
	var cor := func(p: Vector3) -> Color:
		return cores.get(p, Color(1, 0, 1))
	L.superficie(acab, cor, pos, nu, nv, fecha_u, fecha_v)

## varredura: a seção sec(t, a) -> Vector2 (deslocamento no plano normal ao caminho) corre pelos pontos (suavizados);
## cor(t, a) -> Color; tampas = fecha as pontas com um leque
func _varre(L, acab: String, pts: Array, sec: Callable, cor: Callable, nu: int, suave := 1, tampas := true) -> void:
	var path: Array = LIB._spline(pts, suave)
	var n := path.size()
	var T := []
	for i in n:
		T.append(((path[mini(i + 1, n - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized())
	var t0: Vector3 = T[0]
	var U := [(Vector3.UP if absf(t0.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).cross(t0).normalized()]
	for i in range(1, n):
		var a: Vector3 = T[i - 1]
		var b: Vector3 = T[i]
		var u: Vector3 = U[i - 1]
		var ax := a.cross(b)
		if ax.length() > 1e-6:
			u = u.rotated(ax.normalized(), a.angle_to(b))
		U.append((u - b * u.dot(b)).normalized())
	var ponto := func(i: int, a: float) -> Vector3:
		var o: Vector2 = sec.call(float(i) / (n - 1), a)
		var w: Vector3 = U[i]
		var tt: Vector3 = T[i]
		return (path[i] as Vector3) + w * o.x + tt.cross(w) * o.y
	_sup(L, acab, func(u: float, v: float) -> Array:
		var i := clampi(int(round(v * (n - 1))), 0, n - 1)
		var a := u * TAU
		return [ponto.call(i, a), cor.call(float(i) / (n - 1), a)], nu, n - 1)
	if tampas:
		for e in [0, n - 1]:
			var c: Vector3 = path[e]
			var nn: Vector3 = -(T[0] as Vector3) if e == 0 else (T[n - 1] as Vector3)
			var ce: Color = cor.call(float(e) / (n - 1), 0.0)
			for j in nu:
				L.tri(acab, ce, c, ponto.call(e, TAU * j / nu), ponto.call(e, TAU * (j + 1) / nu), nn, nn, nn)

## superfície em losangos: f(u, v) -> [posição, cor] (fecha em u; nu par). Cada quadradinho é cortado pela diagonal
## dos vértices ímpares ((i + j) ímpar), então cada vértice par vira o centro de um losango (escamas, recartilha, trança)
func _losangos(L, acab: String, f: Callable, nu: int, nv: int) -> void:
	var P := []
	var C := {}
	for j in nv + 1:
		var row := []
		for i in nu + 1:
			var r: Array = f.call(float(i) / nu, float(j) / nv)
			row.append(r[0])
			C[r[0]] = r[1]
		P.append(row)
	var T := []
	for j in nv:
		for i in nu:
			var a := Vector2i(i, j)
			var b := Vector2i(i + 1, j)
			var c := Vector2i(i + 1, j + 1)
			var d := Vector2i(i, j + 1)
			if (i + j) % 2 == 1:
				T.append([a, b, c])
				T.append([a, c, d])
			else:
				T.append([a, b, d])
				T.append([b, c, d])
	# normais lisas: soma das faces vizinhas (com área); a costura (u = 0 e u = 1) e os polos juntam
	var N := []
	for j in nv + 1:
		var row := []
		row.resize(nu + 1)
		row.fill(Vector3.ZERO)
		N.append(row)
	var cen := Vector3.ZERO
	for row in P:
		for q in row:
			cen += q
	cen /= float((nv + 1) * (nu + 1))
	var fora := 0.0
	for t in T:
		var p0: Vector3 = P[t[0].y][t[0].x]
		var p1: Vector3 = P[t[1].y][t[1].x]
		var p2: Vector3 = P[t[2].y][t[2].x]
		var fn := (p1 - p0).cross(p2 - p0)
		fora += fn.dot((p0 + p1 + p2) / 3.0 - cen)
		for k in 3:
			N[t[k].y][t[k].x] += fn
	for j in nv + 1:
		var sm: Vector3 = N[j][0] + N[j][nu]
		N[j][0] = sm
		N[j][nu] = sm
		var polo := true
		for i in nu + 1:
			if (P[j][i] as Vector3).distance_to(P[j][0]) > 1e-7:
				polo = false
				break
		if polo:
			var s2 := Vector3.ZERO
			for i in nu + 1:
				s2 += N[j][i]
			for i in nu + 1:
				N[j][i] = s2
	var sg := 1.0 if fora >= 0.0 else -1.0
	var cor := func(p: Vector3) -> Color:
		return C.get(p, Color(1, 0, 1))
	for t in T:
		L.tri(acab, cor, P[t[0].y][t[0].x], P[t[1].y][t[1].x], P[t[2].y][t[2].x], (N[t[0].y][t[0].x] as Vector3).normalized() * sg,
			(N[t[1].y][t[1].x] as Vector3).normalized() * sg, (N[t[2].y][t[2].x] as Vector3).normalized() * sg)

## contorno 2D de um retângulo de cantos redondos (centro c, meias-medidas h, girado ang graus)
static func _ret2d(c: Vector2, h: Vector2, r: float, ang := 0.0, k := 3) -> PackedVector2Array:
	var p := PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)])
	var o := LIB.arredondar(p, r, k)
	for i in o.size():
		o[i] = c + o[i].rotated(deg_to_rad(ang))
	return o

# ---------------------------------------------------------------- chaveiros

## cartucho de fuzil: estojo de latão com canaleta do extrator, projétil de cobre com ponta vermelha, espoleta em cima
func m_cartucho(L) -> void:
	var latao := Color(1.0, 0.8, 0.4)
	var K := 1.22                 # engrossa o perfil (raios)
	# parafuso de olhal entrando no meio da espoleta (a base do estojo fica para cima)
	L.olhal(Color(0.8, 0.8, 0.82))
	L.cilindro("metal", Color(0.72, 0.72, 0.75), Vector3(0, -0.003, 0), Vector3(0, -0.0060, 0), 0.0009, 8)
	# estojo: boca, gargalo, ombro, corpo, canaleta do extrator, aro e a base (ponto repetido = quina viva)
	var est := [Vector2(0.0036, -0.0392), Vector2(0.0042, -0.0392), Vector2(0.0042, -0.0392), Vector2(0.0043, -0.0366),
		Vector2(0.0043, -0.0366), Vector2(0.0057, -0.0334), Vector2(0.0057, -0.0334), Vector2(0.0059, -0.0112),
		Vector2(0.0059, -0.0112), Vector2(0.0049, -0.0103), Vector2(0.0049, -0.0094), Vector2(0.0049, -0.0094),
		Vector2(0.0062, -0.0092), Vector2(0.0062, -0.0092), Vector2(0.0062, -0.0066), Vector2(0.0058, -0.0059),
		Vector2(0.0058, -0.0059), Vector2(0.0, -0.0059)]
	for i in est.size():
		est[i] = Vector2(est[i].x * K, est[i].y)
	L.torno("metal_fosco", func(p: Vector3) -> Color:
		return latao.lerp(latao.darkened(0.15), clampf((-0.006 - p.y) / 0.033, 0.0, 1.0)), Vector3.ZERO, est, 20)
	# espoleta (níquel) na base
	L.torno("metal", Color(0.86, 0.84, 0.8), Vector3.ZERO, [Vector2(0.0024 * K, -0.0059), Vector2(0.0024 * K, -0.00575),
		Vector2(0.0024 * K, -0.00575), Vector2(0.0, -0.00575)], 16)
	# projétil: cobre (ogiva pontuda) e a ponta pintada de vermelho
	var ogiva := func(s: float) -> Vector2:
		return Vector2(0.0038 * K * pow(maxf(1.0 - pow(s, 2.2), 0.0), 0.62), -0.0410 - s * 0.0135)
	var bala := [Vector2(0.0038 * K, -0.0386), Vector2(0.0038 * K, -0.0410)]
	for s in [0.2, 0.4, 0.58, 0.72]:
		bala.append(ogiva.call(s))
	L.torno("metal_fosco", Color(1.0, 0.55, 0.34), Vector3.ZERO, bala, 20)
	var ponta := []
	for s in [0.72, 0.84, 0.94, 0.985]:
		ponta.append(ogiva.call(s))
	ponta.append(Vector2(0, -0.0545))
	L.torno("esmalte", Color(0.9, 0.08, 0.05), Vector3.ZERO, ponta, 20)

## bússola de bolso: caixa de latão com aro serrilhado, mostrador azul-marinho com marcas, agulha vermelha e branca, vidro
func m_bussola(L) -> void:
	var lat := Color(0.95, 0.75, 0.38)
	var cy := -0.0278
	var zm := 0.0018              # altura do mostrador
	# olhal, coroa e haste em cima da caixa
	L.olhal(lat.lightened(0.15))
	L.cilindro("metal", lat, Vector3(0, -0.0042, 0), Vector3(0, -0.0071, 0), 0.0026, 12, true, 0.0004)
	L.cilindro("metal", lat.darkened(0.12), Vector3(0, -0.0068, 0), Vector3(0, cy + 0.0182, 0), 0.0015, 10, false)
	# caixa: torno em volta do eixo Z (local Y = frente)
	L.push(LIB.em(Vector3(0, cy, 0), Vector3(90, 0, 0)))
	L.torno("metal", lat, Vector3.ZERO, [Vector2(0, -0.0055), Vector2(0.0150, -0.0055), Vector2(0.0172, -0.0049),
		Vector2(0.0183, -0.0036), Vector2(0.0186, -0.0020), Vector2(0.0186, 0.0006), Vector2(0.0189, 0.0009)], 26)
	# aro serrilhado (os vincos são vértices alternados)
	_sup(L, "metal", func(u: float, v: float) -> Array:
		var a := u * TAU
		var j := int(round(v * 3.0))
		var i := int(round(u * 36.0))
		var alto := (j == 1 or j == 2) and i % 2 == 0
		var r := 0.0189 + (0.0006 if alto else 0.0)
		return [Vector3(cos(a) * r, lerpf(0.0009, 0.0038, v), sin(a) * r), lat.lightened(0.08) if alto else lat.darkened(0.3)], 36, 3)
	L.torno("metal", lat, Vector3.ZERO, [Vector2(0.0189, 0.0038), Vector2(0.0180, 0.0048), Vector2(0.0164, 0.0048),
		Vector2(0.0157, 0.0041), Vector2(0.0157, 0.0016)], 26)
	# mostrador azul-marinho (mais claro no meio)
	L.torno("esmalte", func(p: Vector3) -> Color:
		return Color(0.13, 0.2, 0.42).lerp(Color(0.05, 0.08, 0.2), clampf(Vector2(p.x, p.z).length() / 0.016, 0.0, 1.0)),
		Vector3.ZERO, [Vector2(0.0160, zm), Vector2(0, zm)], 26)
	# vidro abaulado
	L.torno("vidro", Color(0.8, 0.9, 1.0, 0.2), Vector3.ZERO, [Vector2(0.0158, 0.0039), Vector2(0.0110, 0.0051),
		Vector2(0.0055, 0.0056), Vector2(0, 0.0057)], 24)
	L.pop()
	# marcas: pontos cardeais (cunhas, o norte vermelho), colaterais e menores
	var c2 := Vector2(0, cy)
	for k in 16:
		var th := TAU * k / 16.0
		var d := Vector2(sin(th), cos(th))
		var t := Vector2(cos(th), -sin(th))
		var pol := PackedVector2Array()
		var cor := Color(0.95, 0.92, 0.82)
		if k % 4 == 0:
			pol = PackedVector2Array([c2 + d * 0.0106, c2 + d * 0.0151 + t * 0.0019, c2 + d * 0.0151 - t * 0.0019])
			if k == 0:
				cor = Color(0.95, 0.12, 0.08)
		elif k % 2 == 0:
			pol = PackedVector2Array([c2 + d * 0.0127 - t * 0.0005, c2 + d * 0.0127 + t * 0.0005, c2 + d * 0.0151 + t * 0.0005, c2 + d * 0.0151 - t * 0.0005])
		else:
			pol = PackedVector2Array([c2 + d * 0.0139 - t * 0.0003, c2 + d * 0.0139 + t * 0.0003, c2 + d * 0.0151 + t * 0.0003, c2 + d * 0.0151 - t * 0.0003])
		L.chapa("esmalte", cor, pol, 0.0003, Vector3(0, 0, zm + 0.00015), 0.0, null, true, false)
	# agulha (metade vermelha para o norte, um pouco girada) e o pino
	var dn := Vector2(sin(deg_to_rad(24.0)), cos(deg_to_rad(24.0)))
	var tn := Vector2(dn.y, -dn.x)
	L.chapa("esmalte", Color(0.92, 0.1, 0.07), PackedVector2Array([c2 + dn * 0.0128, c2 + tn * 0.0021, c2 - tn * 0.0021]), 0.0006, Vector3(0, 0, zm + 0.0011), 0.0002)
	L.chapa("esmalte", Color(0.96, 0.96, 0.94), PackedVector2Array([c2 - dn * 0.0128, c2 + tn * 0.0021, c2 - tn * 0.0021]), 0.0006, Vector3(0, 0, zm + 0.0011), 0.0002)
	L.cilindro("metal", lat.lightened(0.1), Vector3(0, cy, zm), Vector3(0, cy, zm + 0.0017), 0.0011, 10)
	# reflexo no vidro (arco branco translúcido em cima, à esquerda)
	L.chapa("vidro", Color(1, 1, 1, 0.5), LIB.arco2d(c2, 0.0136, 0.0119, 112.0, 158.0, 6), 0.0002, Vector3(0, 0, 0.0049), 0.0)

## mosquetão de alumínio anodizado laranja com trava de aço e um chaveirinho trançado de paracord azul-petróleo
func m_mosquetao(L) -> void:
	var lar := Color(1.0, 0.42, 0.05)
	var rw := 0.0019
	var ct := Vector2(0.0, -0.0031)       # curva de cima (a argola da corrente passa por dentro dela)
	var rt := 0.0060
	var cb := Vector2(0.0014, -0.0300)    # curva de baixo
	var rb := 0.0100
	# corpo: do bico (em cima, à direita) pela curva de cima, a espinha (esquerda), a curva de baixo até a dobradiça
	var pts := []
	for k in 9:
		var a := deg_to_rad(lerpf(-22.0, 180.0, k / 8.0))
		pts.append(Vector3(ct.x + cos(a) * rt, ct.y + sin(a) * rt, 0))
	var e0 := Vector3(ct.x - rt, ct.y, 0)
	var e1 := Vector3(cb.x - rb, cb.y, 0)
	pts.append(e0.lerp(e1, 0.34))
	pts.append(e0.lerp(e1, 0.67))
	for k in 10:
		var a := deg_to_rad(lerpf(180.0, 360.0, k / 9.0))
		pts.append(Vector3(cb.x + cos(a) * rb, cb.y + sin(a) * rb, 0))
	var dob := Vector3(cb.x + rb - 0.0002, cb.y + 0.0028, 0)
	pts.append(dob)
	L.tubo("metal", lar, pts, rw, 8, 1, true)
	var bico: Vector3 = pts[0]
	L.esfera("metal", lar, bico, Vector3.ONE * (rw * 1.1), 8, 5)
	L.esfera("metal", lar, dob, Vector3.ONE * (rw * 1.05), 8, 4)
	# trava (gatilho) de aço e o pino da dobradiça
	var aco := Color(0.86, 0.87, 0.9)
	L.cilindro("metal", aco, dob + Vector3(-0.0003, 0.0006, 0), bico + Vector3(0.0003, -0.0019, 0), 0.0012, 8)
	L.cilindro("metal", aco.darkened(0.2), dob + Vector3(0, 0, -0.0025), dob + Vector3(0, 0, 0.0025), 0.0008, 8)
	# paracord: duas voltas na barra de baixo e a trança "cobra" (fileiras com laçadas alternando de lado)
	var azul := Color(0.0, 0.55, 0.62)
	var rc := 0.0012
	for sx in [-1.0, 1.0]:
		L.toro("fosco", azul, Vector3(cb.x + sx * 0.0014, cb.y - rb, 0), Vector3.RIGHT, rw + rc * 0.9, rc, 12, 5)
	var yt := cb.y - rb - rw - 2.0 * rc + 0.0012
	var yb := -0.0574
	var W := 0.0049
	var H := 0.0031
	var nvb := 16
	_losangos(L, "fosco", func(u: float, v: float) -> Array:
		var j := int(round(v * nvb))
		var i := int(round(u * 12.0))
		var a := u * TAU
		if j == 0 or j == nvb:
			return [Vector3(cb.x, yt if j == 0 else yb, 0), azul.darkened(0.3)]
		var y := 0.0
		var f := 0.62
		var cor := azul.darkened(0.45)
		if j == 1 or j == nvb - 1:
			y = (yt - 0.0009) if j == 1 else (yb + 0.0009)
		else:
			y = lerpf(yt - 0.0018, yb + 0.0018, float(j - 2) / (nvb - 4))
			var alto := (i + j) % 2 == 0
			f = 1.0 if alto else 0.84
			cor = azul.lightened(0.06) if alto else azul.darkened(0.5)
		return [Vector3(cb.x + LIB.sp(cos(a), 0.7) * W * f, y, LIB.sp(sin(a), 0.7) * H * f), cor], 12, nvb)
	# pontas do cordão derretidas
	for sx in [-1.0, 1.0]:
		var fim := Vector3(cb.x + sx * 0.0026, yb - 0.0030, 0.0002)
		L.tubo("fosco", azul, [Vector3(cb.x + sx * 0.0012, yb + 0.0012, 0), Vector3(cb.x + sx * 0.0021, yb - 0.0014, 0.0002), fim], 0.0010, 6, 2, false)
		L.esfera("plastico", Color(0.04, 0.1, 0.12), fim, Vector3(0.0012, 0.0012, 0.0012), 6, 4)

## apito de sobrevivência laranja: câmara redonda, bocal com janela de ar, frisos de pegada e argola da cordinha
func m_apito(L) -> void:
	var lar0 := Color(1.0, 0.40, 0.03)
	var lar := func(p: Vector3) -> Color:
		return lar0.lightened(0.12).lerp(lar0.darkened(0.12), clampf(0.5 - p.y / 0.02, 0.0, 1.0))
	var Rb := 0.0095
	var aa := deg_to_rad(75.0)
	var Pr := Vector3(cos(aa), sin(aa), 0) * (Rb + 0.0021)     # argola, no espaço do apito
	var B := Basis.from_euler(Vector3(deg_to_rad(14.0), 0, deg_to_rad(32.0))) * Basis.from_scale(Vector3.ONE * 1.15)
	# argola da cordinha na origem (a corrente passa por ela)
	L.toro("plastico", lar0, Vector3.ZERO, Vector3.BACK, 0.0027, 0.0013, 14, 7)
	L.push(Transform3D(B, -(B * Pr)))
	var dr := Pr.normalized()
	L.cilindro("plastico", lar0, dr * (Rb - 0.0012), Pr - dr * 0.0018, 0.0012, 8, false)
	# câmara: cilindro deitado (eixo Z), frente com aro e o miolo rebaixado
	L.push(LIB.em(Vector3.ZERO, Vector3(90, 0, 0)))
	L.torno("plastico", func(p: Vector3) -> Color:
		return lar0.lightened(0.1).lerp(lar0.darkened(0.15), clampf(0.5 + p.z / 0.02 + p.x / 0.03, 0.0, 1.0)), Vector3.ZERO, [Vector2(0, -0.0058), Vector2(0.0082, -0.0058), Vector2(0.0092, -0.0053),
		Vector2(Rb, -0.0043), Vector2(Rb, 0.0043), Vector2(0.0092, 0.0053), Vector2(0.0082, 0.0058),
		Vector2(0.0068, 0.0058), Vector2(0.0064, 0.0049), Vector2(0.0, 0.0049)], 26)
	L.pop()
	# bocal encostado no alto da câmara, apontando para -X
	L.bloco("plastico", lar, Vector3(-0.0175, 0.0053, 0), Vector3(0.0135, 0.0040, 0.0042), 0.32, 16, 10)
	# janela de ar em cima do bocal (abertura escura e a quina laranja do lado da câmara)
	L.push(LIB.em(Vector3(-0.0072, 0.0091, 0), Vector3(-90, 0, 0)))
	L.chapa("plastico", Color(0.05, 0.03, 0.02), _ret2d(Vector2.ZERO, Vector2(0.0024, 0.0029), 0.0008), 0.0008, Vector3.ZERO, 0.0002)
	L.chapa("plastico", lar0.lightened(0.08), _ret2d(Vector2(0.0013, 0), Vector2(0.0009, 0.0025), 0.0004), 0.0008, Vector3(0, 0, 0.0002), 0.0002)
	L.pop()
	# boca do bocal (fenda escura na ponta)
	L.push(LIB.em(Vector3(-0.0311, 0.0053, 0), Vector3(0, -90, 0)))
	L.chapa("plastico", Color(0.05, 0.03, 0.02), _ret2d(Vector2.ZERO, Vector2(0.0026, 0.0007), 0.0005), 0.0006, Vector3.ZERO, 0.0)
	L.pop()
	# frisos de pegada na frente do bocal
	for k in 4:
		var x := -0.0282 + k * 0.0030
		L.tubo("plastico", lar0.darkened(0.1), [Vector3(x, 0.0023, 0.0041), Vector3(x, 0.0083, 0.0041)], 0.00055, 6, 1, true)
	L.pop()

## lanterna de bolso: corpo preto anodizado com recartilha, aro de aço, lente acesa e botão laranja na tampa traseira
func m_lanterna(L) -> void:
	var preto := Color(0.11, 0.11, 0.12)
	var aco := Color(0.82, 0.83, 0.86)
	var lar := Color(1.0, 0.45, 0.08)
	# argola traseira: olhal e o parafuso no fundo da tampa
	L.olhal(aco)
	L.cilindro("metal", aco.darkened(0.1), Vector3(0, -0.003, 0), Vector3(0, -0.0062, 0), 0.0010, 8)
	# tampa traseira e o vinco
	L.torno("metal", preto, Vector3.ZERO, [Vector2(0, -0.0058), Vector2(0.0040, -0.0058), Vector2(0.0051, -0.0063),
		Vector2(0.0056, -0.0072), Vector2(0.0056, -0.0142), Vector2(0.0056, -0.0142), Vector2(0.0050, -0.0148),
		Vector2(0.0050, -0.0160)], 16)
	# recartilha: losangos em relevo, as pontas mais claras
	_losangos(L, "metal", func(u: float, v: float) -> Array:
		var a := u * TAU
		var i := int(round(u * 20.0))
		var j := int(round(v * 12.0))
		var alto := (i + j) % 2 == 0 and j > 0 and j < 12
		var r := 0.0050 + (0.0006 if alto else 0.0)
		return [Vector3(cos(a) * r, lerpf(-0.0160, -0.0340, v), sin(a) * r), Color(0.4, 0.4, 0.44) if alto else Color(0.04, 0.04, 0.05)], 20, 12)
	# anel laranja e a cabeça alargada
	L.torno("metal", lar, Vector3.ZERO, [Vector2(0.0049, -0.0340), Vector2(0.0054, -0.0344), Vector2(0.0049, -0.0349)], 16)
	L.torno("metal", preto, Vector3.ZERO, [Vector2(0.0050, -0.0346), Vector2(0.0053, -0.0352), Vector2(0.0067, -0.0392),
		Vector2(0.0069, -0.0428)], 18)
	# aro de aço, lente acesa saliente e o facho de luz (cone somado que some no fim)
	L.torno("metal", aco, Vector3.ZERO, [Vector2(0.0069, -0.0426), Vector2(0.0073, -0.0429), Vector2(0.0073, -0.0466),
		Vector2(0.0068, -0.0472), Vector2(0.0060, -0.0472), Vector2(0.0058, -0.0466)], 18)
	L.torno("brilho", Color(1.0, 0.95, 0.78), Vector3.ZERO, [Vector2(0.0059, -0.0464), Vector2(0.0054, -0.0479),
		Vector2(0.0036, -0.0490), Vector2(0, -0.0494)], 18)
	L.cone("brilho_add", func(p: Vector3) -> Color:
		return Color(1.0, 0.85, 0.55, 0.42 * clampf(1.0 - p.y / 0.012, 0.0, 1.0)), Vector3(0, -0.0482, 0), Vector3(0, -0.0600, 0), 0.0050, 0.0105, 16, false)
	# botão de borracha laranja na tampa traseira (frente)
	L.bloco("fosco", lar, Vector3(0, -0.0104, 0.0052), Vector3(0.0021, 0.0027, 0.0012), 0.5, 8, 6)

## pimenta vermelha brilhante, curva e afinando, com cálice e cabinho verdes; olhal na ponta do cabo
func m_pimenta(L) -> void:
	var verde := Color(0.22, 0.58, 0.12)
	# olhal e o parafusinho na ponta do cabo
	L.olhal(Color(0.8, 0.8, 0.82))
	L.cilindro("metal", Color(0.72, 0.72, 0.75), Vector3(0, -0.003, 0), Vector3(-0.0003, -0.0056, 0), 0.0008, 8)
	# corpo: varredura com a seção levemente lobada (3 gomos), afinando até a ponta virada
	var pts := [Vector3(0.0, -0.0118, 0), Vector3(0.0003, -0.0185, 0), Vector3(0.0013, -0.0275, 0), Vector3(0.0042, -0.0372, 0),
		Vector3(0.0088, -0.0450, 0), Vector3(0.0142, -0.0493, 0), Vector3(0.0186, -0.0500, 0)]
	var raio := func(t: float) -> float:
		if t < 0.1:
			return lerpf(0.0046, 0.0066, smoothstep(0.0, 1.0, t / 0.1))
		return lerpf(0.0066, 0.0004, pow((t - 0.1) / 0.9, 1.25))
	var sec := func(t: float, a: float) -> Vector2:
		var r: float = raio.call(t) * (1.0 + 0.05 * cos(3.0 * a) * (1.0 - t))
		return Vector2(cos(a), sin(a)) * r
	var cor := func(t: float, _a: float) -> Color:
		return Color(0.96, 0.14, 0.07).lerp(Color(0.6, 0.02, 0.03), t)
	_varre(L, "esmalte", pts, sec, cor, 12, 4, true)
	# cálice: cobre o ombro e desce em 5 pontas
	var rs := func(y: float) -> float:
		return lerpf(0.0046, 0.0066, smoothstep(0.0, 1.0, (-0.0118 - y) / 0.0040))
	_sup(L, "plastico", func(u: float, v: float) -> Array:
		var a := u * TAU
		var lobo := pow(0.5 + 0.5 * cos(5.0 * a), 1.5)
		var p := Vector3.ZERO
		if v <= 0.34:
			var k := v / 0.34
			p = Vector3(cos(a) * 0.0050 * k, -0.0112 + 0.0005 * (1.0 - k * k), sin(a) * 0.0050 * k)
		else:
			var k := (v - 0.34) / 0.66
			var y := -0.0114 - (0.0014 + 0.0036 * lobo) * k
			var r: float = rs.call(y) + 0.0005 * (1.0 - k * 0.6)
			p = Vector3(cos(a) * r, y, sin(a) * r)
		return [p, verde.lerp(verde.darkened(0.3), v)], 30, 6)
	# cabinho curvo
	L.tubo("plastico", verde.darkened(0.1), [Vector3(0, -0.0110, 0), Vector3(0.0006, -0.0090, 0), Vector3(0.0002, -0.0070, 0),
		Vector3(-0.0003, -0.0055, 0)], func(t: float) -> float: return lerpf(0.0017, 0.0011, t), 8, 2, true)

## abacaxi dourado com escamas em losango e coroa de folhas pontudas; olhal em cima da coroa
func m_abacaxi(L) -> void:
	var cy := -0.0400
	var R := 0.0128
	var H := 0.0152
	var nu := 24
	var nv := 14
	L.olhal(Color(1.0, 0.8, 0.4))
	L.cone("metal", Color(0.95, 0.75, 0.38), Vector3(0, -0.0036, 0), Vector3(0, -0.0072, 0), 0.0010, 0.0016, 8)
	# corpo: escamas em losango douradas com os vincos escuros
	_losangos(L, "plastico", func(u: float, v: float) -> Array:
		var i := int(round(u * nu))
		var j := int(round(v * nv))
		var th := u * TAU
		var ph := -PI * 0.5 + v * PI
		var alto := (i + j) % 2 == 0 and j > 1 and j < nv - 1
		var rr := R * pow(cos(ph), 0.85) * (1.06 if alto else 0.985)
		var ouro := Color(0.86, 0.5, 0.08).lerp(Color(1.0, 0.76, 0.2), v)
		return [Vector3(cos(th) * rr, cy + sin(ph) * H, sin(th) * rr), ouro if alto else Color(0.42, 0.22, 0.04)], nu, nv)
	# coroa: folhas largas caídas por fora, médias, e o miolo fechado (pontas juntas embaixo do olhal)
	var voltas := [[8, 58.0, 0.0115, 0.0034, 0.0, 1.25], [6, 30.0, 0.0150, 0.0020, 0.5, 1.1], [3, -4.0, 0.0183, 0.0016, 0.17, 1.0]]
	for vt in voltas:
		var nf: int = vt[0]
		var alfa := deg_to_rad(float(vt[1]))
		var comp: float = vt[2]
		var r0: float = vt[3]
		var lg: float = vt[5]
		var cont := PackedVector2Array([Vector2(-0.0017 * lg, 0), Vector2(-0.0021 * lg, comp * 0.28), Vector2(-0.0012 * lg, comp * 0.62),
			Vector2(0, comp), Vector2(0.0012 * lg, comp * 0.62), Vector2(0.0021 * lg, comp * 0.28), Vector2(0.0017 * lg, 0)])
		for f in nf:
			var th := TAU * (f + float(vt[4])) / nf
			var d := Vector3(sin(alfa) * cos(th), cos(alfa), sin(alfa) * sin(th))
			var w := Vector3(-sin(th), 0, cos(th))
			L.push(Transform3D(Basis(w, d, w.cross(d)), Vector3(cos(th) * r0, cy + H - 0.0012, sin(th) * r0)))
			L.chapa("plastico", func(p: Vector3) -> Color:
				return Color(0.1, 0.38, 0.12).lerp(Color(0.42, 0.78, 0.2), clampf(p.y / comp, 0.0, 1.0)), cont, 0.0009, Vector3.ZERO, 0.0)
			L.pop()

## patinho de borracha amarelo com bico laranja e um capacetinho militar camuflado
func m_patinho(L) -> void:
	var am := Color(1.0, 0.82, 0.1)
	L.olhal(Color(0.8, 0.8, 0.82))
	L.cilindro("metal", Color(0.72, 0.72, 0.75), Vector3(0, -0.003, 0), Vector3(0, -0.0078, 0), 0.0009, 8)
	L.push(LIB.em(Vector3.ZERO, Vector3(0, -32, 0)))     # pato virado 3/4 para a direita
	var cab := Vector3(0, -0.0185, 0)
	L.esfera("plastico", am, cab, Vector3(0.0090, 0.0088, 0.0088), 14, 9)
	L.esfera("plastico", am, Vector3(-0.0055, -0.0345, 0), Vector3(0.0140, 0.0098, 0.0112), 14, 8)
	# rabinho em pé
	L.push(LIB.em(Vector3(-0.0178, -0.0290, 0), Vector3(0, 0, 38)))
	L.esfera("plastico", am, Vector3.ZERO, Vector3(0.0040, 0.0062, 0.0050), 8, 6)
	L.pop()
	# asas
	for s in [-1.0, 1.0]:
		L.push(LIB.em(Vector3(-0.0068, -0.0335, s * 0.0102), Vector3(0, 0, 14)))
		L.esfera("plastico", am.darkened(0.06), Vector3.ZERO, Vector3(0.0075, 0.0045, 0.0022), 8, 5)
		L.pop()
	# bico
	L.bloco("plastico", Color(1.0, 0.5, 0.06), Vector3(0.0098, -0.0205, 0), Vector3(0.0042, 0.0017, 0.0040), 0.6, 10, 6)
	# olhos com brilho
	for s in [-1.0, 1.0]:
		var d := Vector3(0.42, 0.28, s * 0.86).normalized()
		var po := cab + d * 0.0080
		L.esfera("esmalte", Color(0.04, 0.04, 0.05), po, Vector3(0.0017, 0.0020, 0.0017), 7, 4)
		L.esfera("brilho", Color(1, 1, 1), po + d * 0.0014 + Vector3(0, 0.0007, 0), Vector3.ONE * 0.0005, 4, 3)
	# capacete camuflado, um pouco inclinado para trás
	var camo := func(p: Vector3) -> Color:
		var n := sin(p.x * 900.0 + 1.3) + sin(p.z * 1100.0 - 0.4) + sin((p.x + p.z) * 700.0 + p.y * 900.0)
		if n > 1.0:
			return Color(0.2, 0.25, 0.1)
		elif n < -0.8:
			return Color(0.55, 0.5, 0.3)
		return Color(0.34, 0.4, 0.18)
	# jugular do capacete: passa por baixo do queixo
	var e2 := Vector3(0.45, -0.89, 0).normalized()
	var jug := [Vector3(-0.0010, -0.0142, -0.0098)]
	for gr in [-100.0, -60.0, -20.0, 20.0, 60.0, 100.0]:
		var f := deg_to_rad(gr)
		jug.append(cab + (Vector3.BACK * sin(f) + e2 * cos(f)) * 0.0093)
	jug.append(Vector3(-0.0010, -0.0142, 0.0098))
	L.tubo("fosco", Color(0.24, 0.22, 0.13), jug, 0.0006, 5, 2, true)
	L.push(LIB.em(Vector3(0.0003, -0.0136, 0), Vector3(0, 0, 8)))
	L.torno("fosco", camo, Vector3.ZERO, [Vector2(0, 0.0064), Vector2(0.0040, 0.0058), Vector2(0.0068, 0.0040),
		Vector2(0.0086, 0.0013), Vector2(0.0091, 0.0), Vector2(0.0104, -0.0004), Vector2(0.0106, -0.0010), Vector2(0.0092, -0.0010)], 16)
	L.pop()
	L.pop()

## âncora de metal escuro com corda torcida enrolada na haste; a argola de cima é o olhal
func m_ancora(L) -> void:
	var fe := Color(0.33, 0.36, 0.43)
	# argola grande em cima (o próprio olhal) e a bolinha no topo da haste
	L.olhal(fe.lightened(0.15), 0.0042, 0.0013)
	L.esfera("metal", fe, Vector3(0, -0.0060, 0), Vector3(0.0028, 0.0024, 0.0028), 8, 5)
	# cruzeta com as pontas redondas
	L.cilindro("metal", fe, Vector3(-0.0130, -0.0105, 0), Vector3(0.0130, -0.0105, 0), 0.0017, 10, false)
	for sx in [-1.0, 1.0]:
		L.esfera("metal", fe, Vector3(sx * 0.0135, -0.0105, 0), Vector3.ONE * 0.0025, 8, 5)
	# haste (engrossa para baixo)
	L.cone("metal", fe, Vector3(0, -0.0062, 0), Vector3(0, -0.0480, 0), 0.0021, 0.0026, 12, false)
	# braços em arco e as unhas (pontas de flecha chanfradas)
	var cA := Vector3(0, -0.0315, 0)
	var RA := 0.0170
	L.toro("metal", fe, cA, Vector3.BACK, RA, 0.0026, 12, 7, 140.0, 200.0)
	var unha := PackedVector2Array([Vector2(0, 0.0082), Vector2(-0.0052, -0.0008), Vector2(-0.0021, 0.0005), Vector2(0, -0.0014),
		Vector2(0.0021, 0.0005), Vector2(0.0052, -0.0008)])
	for ang in [200.0, 340.0]:
		var a := deg_to_rad(ang)
		var sg := -1.0 if ang < 270.0 else 1.0
		var tg := Vector3(-sin(a), cos(a), 0) * sg
		var px := Vector3(tg.y, -tg.x, 0)
		L.push(Transform3D(Basis(px, tg, Vector3.BACK), cA + Vector3(cos(a), sin(a), 0) * RA + tg * 0.0012))
		L.chapa("metal", fe, unha, 0.0036, Vector3.ZERO, 0.0010)
		L.pop()
	L.esfera("metal", fe, Vector3(0, -0.0487, 0), Vector3(0.0036, 0.0030, 0.0032), 8, 5)
	# corda torcida (duas pernas: listras em espiral) dando três voltas na haste; as pontas ficam atrás
	var pts := []
	var nr := 36
	for k in nr + 1:
		var t := float(k) / nr
		var a := -PI * 0.5 + t * 3.0 * TAU
		var rh := lerpf(0.0035, 0.0039, t)
		pts.append(Vector3(cos(a) * rh, lerpf(-0.0145, -0.0395, t), sin(a) * rh))
	var corda := Color(0.95, 0.8, 0.52)
	var sec := func(t: float, a: float) -> Vector2:
		return Vector2(cos(a), sin(a)) * 0.0013 * (1.0 + 0.2 * cos(2.0 * a + t * 56.0))
	var cor := func(t: float, a: float) -> Color:
		return corda.lightened(0.05).lerp(Color(0.45, 0.3, 0.14), pow(0.5 - 0.5 * cos(2.0 * a + t * 56.0), 1.5))
	_varre(L, "fosco", pts, sec, cor, 8, 1, true)

## ferradura de aço gasto com sulco e furos dos cravos, pendurada por dois arames na argola, com a abertura para cima
func m_ferradura(L) -> void:
	var aco := Color(0.66, 0.67, 0.7)
	var t := 0.0024              # meia espessura
	var g := 0.0007              # fundo do sulco
	# caminho do meio: perna esquerda (do talão para baixo), a pinça (meia-volta embaixo) e a perna direita
	var C := Vector2(0, -0.0330)
	var RT := 0.0140
	var Lg := 0.0150
	var HL := Vector2(-0.0114, -0.0180)
	var tot := 2.0 * Lg + PI * RT
	var meio := func(s: float) -> Vector3:
		var d := s * tot
		if d < Lg:
			var k := d / Lg
			return Vector3(-RT + (RT + HL.x) * pow(1.0 - k, 2.0), lerpf(HL.y, C.y, k), 0)
		elif d > Lg + PI * RT:
			var k := (tot - d) / Lg
			return Vector3(RT - (RT + HL.x) * pow(1.0 - k, 2.0), lerpf(HL.y, C.y, k), 0)
		var th := PI + (d - Lg) / RT
		return Vector3(C.x + cos(th) * RT, C.y + sin(th) * RT, 0)
	var tang := func(s: float) -> Vector3:
		return ((meio.call(minf(s + 0.002, 1.0)) as Vector3) - (meio.call(maxf(s - 0.002, 0.0)) as Vector3)).normalized()
	var fora := func(s: float) -> Vector3:
		var tg: Vector3 = tang.call(s)
		return Vector3(tg.y, -tg.x, 0)
	var larg := func(s: float) -> float:
		return lerpf(0.0037, 0.0048, pow(sin(s * PI), 1.5))
	# seção (x = para fora no plano, y = z): quinas do sulco repetidas (vivas)
	var secao := func(w: float) -> Array:
		var ch := 0.0006
		return [Vector2(w, -t + ch), Vector2(w, t - ch), Vector2(w - ch, t), Vector2(0.55 * w, t), Vector2(0.55 * w, t),
			Vector2(0.43 * w, t - g), Vector2(0.43 * w, t - g), Vector2(-0.17 * w, t - g), Vector2(-0.17 * w, t - g),
			Vector2(-0.29 * w, t), Vector2(-0.29 * w, t), Vector2(-w + ch, t), Vector2(-w, t - ch), Vector2(-w, -t + ch),
			Vector2(-w + ch, -t), Vector2(w - ch, -t)]
	var nP := 28
	var ns := 16
	_sup(L, "metal_fosco", func(u: float, v: float) -> Array:
		var w: float = larg.call(v)
		var sc: Array = secao.call(w)
		var q: Vector2 = sc[int(round(u * ns)) % ns]
		var p: Vector3 = (meio.call(v) as Vector3) + (fora.call(v) as Vector3) * q.x + Vector3(0, 0, q.y)
		var cor := aco
		if q.y < t - g * 0.5 and absf(q.x) < 0.5 * w:
			cor = aco.darkened(0.42)
		elif q.y > t - 0.0001:
			cor = aco.lightened(0.12)
		return [p, cor.darkened(0.08 * (0.5 + 0.5 * sin(v * 23.0)))], ns, nP)
	# tampas das pontas (talões)
	for e in [0.0, 1.0]:
		var sc: Array = secao.call(larg.call(e))
		var pol := PackedVector2Array()
		for q in sc:
			if pol.is_empty() or pol[-1].distance_to(q) > 1e-7:
				pol.append(q)
		var idx := Geometry2D.triangulate_polygon(pol)
		var nn: Vector3 = (tang.call(e) as Vector3) * (-1.0 if e == 0.0 else 1.0)
		for k in range(0, idx.size(), 3):
			var vs := []
			for m in 3:
				var q: Vector2 = pol[idx[k + m]]
				vs.append((meio.call(e) as Vector3) + (fora.call(e) as Vector3) * q.x + Vector3(0, 0, q.y))
			L.tri("metal_fosco", aco, vs[0], vs[1], vs[2], nn, nn, nn)
	# furos dos cravos (escuros, no fundo do sulco), 4 de cada lado
	for s0 in [0.08, 0.18, 0.28, 0.38]:
		for s in [s0, 1.0 - s0]:
			var tg: Vector3 = tang.call(s)
			var nf: Vector3 = fora.call(s)
			var pc: Vector3 = (meio.call(s) as Vector3) + nf * (0.13 * larg.call(s)) + Vector3(0, 0, t - g)
			L.caixa("esmalte", Color(0.04, 0.04, 0.05), pc, Vector3(0.0011, 0.0007, 0.0002), Basis(tg, nf, Vector3.BACK))
	# argola e os dois arames de latão até os talões (com rebite)
	var lat := Color(1.0, 0.78, 0.36)
	L.olhal(lat)
	for e in [0.0, 1.0]:
		var sx := -1.0 if e == 0.0 else 1.0
		var pt: Vector3 = meio.call(e)
		L.tubo("metal", lat, [pt, Vector3(sx * 0.0080, -0.0105, 0), Vector3(sx * 0.0021, -0.0029, 0)], 0.0008, 6, 3, false)
		L.esfera("metal", lat, pt + Vector3(0, -0.0012, t), Vector3(0.0013, 0.0013, 0.0007), 8, 4)

## raio de esmalte amarelo com contorno de metal escuro chanfrado e um brilho; alcinha de metal em cima
func m_raio(L) -> void:
	var raio := PackedVector2Array()
	for q in [Vector2(-0.73, -0.75), Vector2(0.73, -0.75), Vector2(-0.19, -2.59), Vector2(0.80, -2.59), Vector2(-1.26, -5.80),
			Vector2(-0.70, -3.27), Vector2(-1.41, -3.27)]:
		raio.append(q * 0.01)
	raio = LIB.ccw(raio)
	# quinas vivas: o chanfro da chapa (1 mm para dentro) não cabe em cantos arredondados menores que ele
	var borda: PackedVector2Array = LIB.encolher(raio, -0.0011)
	var miolo := raio
	# contorno de metal escuro (chapa grossa chanfrada)
	L.chapa("metal", Color(0.17, 0.17, 0.21), borda, 0.0046, Vector3.ZERO, 0.0010)
	# esmalte amarelo estufado por cima (degradê do amarelo claro ao laranja)
	L.chapa("esmalte", func(p: Vector3) -> Color:
		var k := clampf((-p.y - 0.008) / 0.05 * 0.75 + (p.x + 0.004) / 0.03 * 0.3, 0.0, 1.0)
		return Color(1.0, 0.93, 0.22).lerp(Color(1.0, 0.6, 0.04), k), miolo, 0.0052, Vector3.ZERO, 0.0012)
	# brilho (estrelinha e ponto) na parte de cima
	L.chapa("brilho", Color(1, 1, 1), LIB.estrela2d(4, 0.0030, 0.0007, Vector2(-0.0036, -0.0145)), 0.0004, Vector3(0, 0, 0.0028), 0.0)
	L.esfera("brilho", Color(1, 0.98, 0.9), Vector3(-0.0012, -0.0115, 0.0026), Vector3(0.0009, 0.0009, 0.0004), 6, 4)
	# alcinha: olhal e o pino com a capinha encaixada no topo do raio
	L.olhal(Color(0.8, 0.8, 0.82))
	L.cilindro("metal", Color(0.75, 0.75, 0.78), Vector3(0, -0.003, 0), Vector3(0, -0.0075, 0), 0.0010, 8)
	L.bloco("metal", Color(0.78, 0.78, 0.81), Vector3(0, -0.0071, 0), Vector3(0.0026, 0.0013, 0.0029), 0.45, 10, 6)
