## Chaveiros comuns, parte B: estrela, lua, caveira, granadinha, chave, bola, cacto, peixe, ficha DZ e capacete.
## Ver tools/chav_lib.gd (espaço do pingente: origem no olhal, pendurado para -Y, frente para +Z).
extends RefCounted

const LIB = preload("res://tools/chav_lib.gd")

const PRATA := Color(0.80, 0.80, 0.83)
const OURO := Color(1.0, 0.76, 0.33)


# ---------------------------------------------------------------- ajudantes

## pino da argolinha (origem) até y1, entrando na peça
func _pino(L, cor: Color, y1: float, r := 0.0011) -> void:
	L.cilindro("metal", cor, Vector3(0, -0.0028, 0), Vector3(0, y1, 0), r, 10)

## 0 em a, 1 em b, curva suave (a > b também serve)
static func _liso(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## transformação com o Y local na direção n, no ponto p (peças de torno em cima de uma superfície)
static func _sobre(p: Vector3, n: Vector3) -> Transform3D:
	var y := n.normalized()
	var x := (Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).cross(y).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), p)

## transformação com o Z local (frente das peças chapadas) na direção n e o Y local o mais para cima possível
static func _virado(p: Vector3, n: Vector3) -> Transform3D:
	var z := n.normalized()
	var x := Vector3.UP.cross(z)
	if x.length() < 1e-4:
		x = Vector3.RIGHT
	x = x.normalized()
	return Transform3D(Basis(x, z.cross(x), z), p)

## superfície com cor por parâmetro: f(u, v) -> [ponto, cor] (a cor fica guardada pelo ponto exato)
func _sup(L, acab: String, f: Callable, nu: int, nv: int, fecha_u := true) -> void:
	var mapa := {}
	var cor := func(p: Vector3) -> Color:
		return mapa.get(p, Color(1, 0, 1))
	var g := func(u: float, v: float) -> Vector3:
		var r: Array = f.call(u, v)
		mapa[r[0]] = r[1]
		return r[0]
	L.superficie(acab, cor, g, nu, nv, fecha_u)

## fita chata (alavanca, jugular): retângulo arredondado de largura w e espessura e passando pelos pontos, pontas
## fechadas. dir = direção da largura (fixa) se largura_fixa, senão para onde a face larga olha.
func _fita(L, acab: String, cor: Variant, pts: Array, dir: Vector3, largura_fixa: bool, w: float, e: float, nu := 8, suave := 3) -> void:
	var path: Array = LIB._spline(pts, suave)
	var n := path.size()
	var f := func(u: float, v: float) -> Vector3:
		var j := clampi(int(round(v * (n + 1))), 0, n + 1)
		var i := clampi(j - 1, 0, n - 1)
		if j == 0 or j == n + 1:
			return path[i]
		var t: Vector3 = ((path[mini(i + 1, n - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
		var s: Vector3
		if largura_fixa:
			s = (dir - t * dir.dot(t)).normalized()
		else:
			s = dir.cross(t).normalized()
		var nn := t.cross(s).normalized()
		var a := u * TAU
		return (path[i] as Vector3) + s * (LIB.sp(cos(a), 0.35) * w * 0.5) + nn * (LIB.sp(sin(a), 0.35) * e * 0.5)
	L.superficie(acab, cor, f, nu, n + 1)

## coluna com gomos (cacto): círculo com nerv gomos (amplitude amp) passando pelos pontos (sem suavizar), raio por
## ponto; cor(a, i) -> Color. Devolve [tangentes, moldura] para pôr os espinhos.
func _gomos(L, acab: String, path: Array, raios: Array, nerv: int, amp: float, nu: int, cor: Callable) -> Array:
	var n := path.size()
	var T := []
	for i in n:
		T.append(((path[mini(i + 1, n - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized())
	var t0: Vector3 = T[0]
	var U := [(Vector3.FORWARD if absf(t0.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).cross(t0).normalized()]
	for i in range(1, n):
		var a: Vector3 = T[i - 1]
		var b: Vector3 = T[i]
		var w: Vector3 = U[i - 1]
		var ax := a.cross(b)
		if ax.length() > 1e-6:
			w = w.rotated(ax.normalized(), a.angle_to(b))
		U.append((w - b * w.dot(b)).normalized())
	var f := func(u: float, v: float) -> Array:
		var i := clampi(int(round(v * (n - 1))), 0, n - 1)
		var a := u * TAU
		var w: Vector3 = U[i]
		var bn := (T[i] as Vector3).cross(w)
		var r: float = float(raios[i]) * (1.0 + amp * cos(nerv * a))
		return [(path[i] as Vector3) + (w * cos(a) + bn * sin(a)) * r, cor.call(a, i)]
	_sup(L, acab, f, nu, n - 1)
	return [T, U]

## ponto na crista de um gomo (para os espinhos)
static func _crista(path: Array, raios: Array, fr: Array, i: int, a: float, amp: float) -> Vector3:
	var T: Vector3 = fr[0][i]
	var U: Vector3 = fr[1][i]
	return (path[i] as Vector3) + (U * cos(a) + T.cross(U) * sin(a)) * (float(raios[i]) * (1.0 + amp) + 0.00015)


# ---------------------------------------------------------------- chaveiros

## estrela militar estufada de esmalte verde-oliva com aro de prata e estrelinha branca no meio
func m_estrela(L) -> void:
	var re := 0.0215
	var cy := -0.0062 - re
	var c2 := Vector2(0, cy)
	var forma: PackedVector2Array = LIB.arredondar(LIB.estrela2d(5, re, re * 0.46, c2), 0.0028, 3)
	var miolo: PackedVector2Array = LIB.encolher(LIB.ccw(forma.duplicate()), 0.0010)
	var verde := func(p: Vector3) -> Color:
		var t := clampf((p.y - cy + re * 0.8) / (re * 1.8), 0.0, 1.0)
		return Color(0.19, 0.24, 0.07).lerp(Color(0.44, 0.50, 0.17), t)
	L.almofada("esmalte", verde, miolo, 0.0115, Vector3.ZERO, 4, c2)
	# aro de prata em volta
	var borda := []
	for p in LIB.ccw(forma.duplicate()):
		borda.append(Vector3(p.x, p.y, 0.0))
	borda.append(borda[0])
	L.tubo("metal", PRATA, borda, 0.0013, 6, 1, false)
	# estrelinha branca estufada no meio
	var mini: PackedVector2Array = LIB.arredondar(LIB.estrela2d(5, 0.0071, 0.0071 * 0.45, c2), 0.0008, 1)
	L.almofada("esmalte", Color(0.97, 0.96, 0.91), mini, 0.0030, Vector3(0, 0, 0.0115 * 0.5 - 0.0004), 2, c2)
	L.olhal(PRATA)
	_pino(L, PRATA, cy + re - 0.0018)

## lua crescente creme brilhante com crateras e uma estrelinha de ouro pendurada na ponta de cima
func m_lua(L) -> void:
	var R := 0.0200
	var d := 0.0090
	var R2 := 0.0168
	var O := Vector2(0.0, -0.0064 - R)         # centro do círculo de fora
	var O2 := O + Vector2(d, 0)                # centro do círculo que recorta
	var HW := (R - (R2 - d)) * 0.5             # meia-largura atrás (a mais grossa)
	var HZ := 0.0046
	var larg := func(a: float) -> float:
		var r := deg_to_rad(a)
		var t := d * cos(r) + sqrt(maxf(R2 * R2 - d * d * sin(r) * sin(r), 0.0))
		return (R - t) * 0.5
	var lo := 50.0
	var hi := 120.0
	for k in 30:
		var m := (lo + hi) * 0.5
		if float(larg.call(m)) < 0.0013:
			lo = m
		else:
			hi = m
	var a0 := hi
	var a1 := 360.0 - a0
	# seção no ângulo a (graus, em volta de O): [meio, direção radial, meia-largura, meia-espessura]
	var secao := func(a: float) -> Array:
		var hw: float = larg.call(a)
		var r := deg_to_rad(a)
		var ur := Vector2(cos(r), sin(r))
		var m2 := O + ur * (R - hw)
		return [Vector3(m2.x, m2.y, 0), Vector3(ur.x, ur.y, 0), hw, HZ * pow(hw / HW, 0.7)]
	var corpo := func(a: float, fi: float) -> Vector3:
		var sc: Array = secao.call(a)
		return (sc[0] as Vector3) + (sc[1] as Vector3) * (float(sc[2]) * cos(fi)) + Vector3.BACK * (float(sc[3]) * sin(fi))
	var s0: Array = secao.call(a0)
	var s1: Array = secao.call(a1)
	var q0: Array = secao.call(a0 + 1.0)
	var q1: Array = secao.call(a1 - 1.0)
	var tA: Vector3 = ((s0[0] as Vector3) - (q0[0] as Vector3)).normalized()
	var tB: Vector3 = ((s1[0] as Vector3) - (q1[0] as Vector3)).normalized()
	var nc := 3
	var nb := 20
	var nv := nb + 2 * nc
	var ponto := func(u: float, v: float) -> Vector3:
		var j := clampi(int(round(v * nv)), 0, nv)
		var fi := u * TAU
		if j > nc and j < nc + nb:
			return corpo.call(lerpf(a0, a1, float(j - nc) / nb), fi)
		# pontas arredondadas
		var e := 1.0 - float(j) / nc if j <= nc else float(j - nc - nb) / nc
		var sc: Array = s0 if j <= nc else s1
		var tt: Vector3 = tA if j <= nc else tB
		var esc := cos(e * PI * 0.5)
		var desl := tt * (float(sc[2]) * 1.5 * sin(e * PI * 0.5))
		return (sc[0] as Vector3) + desl + ((sc[1] as Vector3) * (float(sc[2]) * cos(fi)) + Vector3.BACK * (float(sc[3]) * sin(fi))) * esc
	var creme := func(p: Vector3) -> Color:
		var k := clampf((Vector2(p.x, p.y).distance_to(O2) - R2) / (R + d - R2), 0.0, 1.0)
		return Color(0.97, 0.75, 0.34).lerp(Color(1.0, 0.93, 0.66), sqrt(k))
	L.superficie("esmalte", creme, ponto, 12, nv)
	# crateras rasas (pratinho com beirada) na frente
	for cr in [[152.0, 1.80, 0.0026], [212.0, 1.30, 0.0019], [250.0, 1.70, 0.0014]]:
		var a: float = cr[0]
		var fi: float = cr[1]
		var rc: float = cr[2]
		var p0: Vector3 = corpo.call(a, fi)
		var da: Vector3 = (corpo.call(a + 0.5, fi) as Vector3) - (corpo.call(a - 0.5, fi) as Vector3)
		var df: Vector3 = (corpo.call(a, fi + 0.02) as Vector3) - (corpo.call(a, fi - 0.02) as Vector3)
		var nn := da.cross(df).normalized()
		if nn.z < 0.0:
			nn = -nn
		var base: Color = creme.call(p0)
		var cc := func(p: Vector3) -> Color:
			var r := Vector2(p.x, p.z).length() / rc
			return base.darkened(0.22).lerp(base.lightened(0.04), _liso(0.5, 1.0, r))
		L.push(_sobre(p0, nn))
		L.torno("esmalte", cc, Vector3.ZERO, [Vector2(0, -0.0007), Vector2(rc + 0.00035, -0.0007), Vector2(rc + 0.00025, -0.00005),
			Vector2(rc - 0.0001, 0.00012), Vector2(rc * 0.6, -0.0002), Vector2(0, -0.00032)], 14)
		L.pop()
	# estrelinha de ouro pendurada na ponta de cima por uma argolinha
	var ponta: Vector3 = (s0[0] as Vector3) + tA * (float(s0[2]) * 1.5)
	var ca := ponta + Vector3(-0.0007, -0.0008, 0)
	L.toro("metal", OURO, ca, Vector3.RIGHT, 0.0014, 0.00038, 12, 5)
	var ce := Vector2(ca.x, ca.y - 0.0014 - 0.0050)
	var est: PackedVector2Array = LIB.arredondar(LIB.estrela2d(5, 0.0056, 0.0025, ce), 0.0008, 2)
	L.almofada("metal", OURO, est, 0.0030, Vector3.ZERO, 2, ce)
	L.olhal(OURO)
	_pino(L, OURO, O.y + R - 0.0008)

## caveira de prata com olhos, nariz e boca fundos e escurecidos (oxidados), dentes e dois ossos cruzados atrás
func m_caveira(L) -> void:
	var prata := Color(0.82, 0.82, 0.85)
	var escuro := Color(0.05, 0.042, 0.038)
	var cy := -0.0238
	var C := Vector2(0, cy)
	var cc := Vector2(0, cy + 0.0040)          # crânio
	var rc := 0.0130
	var cq := Vector2(0, cy - 0.0082)          # queixo
	var hq := Vector2(0.0071, 0.0056)
	var dentro := func(p: Vector2) -> bool:
		if p.distance_to(cc) < rc:
			return true
		# maçãs do rosto
		if Vector2(absf(p.x) - 0.0072, p.y - (cy - 0.0028)).length() < 0.0042:
			return true
		var q := (p - cq).abs()
		return pow(q.x / hq.x, 2.4) + pow(q.y / hq.y, 2.4) < 1.0
	# contorno: distância do centro até a borda, por ângulo
	var n := 26
	var borda: Array[float] = []
	for i in n + 1:
		var a := TAU * i / n
		var dd := Vector2(cos(a), sin(a))
		var lo := 0.0
		var hi := 0.03
		for k in 22:
			var m := (lo + hi) * 0.5
			if dentro.call(C + dd * m):
				lo = m
			else:
				hi = m
		borda.append(lo)
	var raio := func(a: float) -> float:
		var x := fposmod(a, TAU) / TAU * n
		var i := mini(int(x), n - 1)
		return lerpf(borda[i], borda[i + 1], x - i)
	# órbitas (superelipse, um pouco caídas para fora); em volta delas a prata fica oxidada
	var orbita := func(p: Vector2, sx: float) -> float:
		var q := (p - Vector2(sx * 0.0049, cy + 0.0013)).rotated(sx * 0.08)
		return pow(absf(q.x) / 0.0037, 2.4) + pow(absf(q.y) / 0.0034, 2.4)
	var halo := func(p: Vector2) -> float:
		return _liso(1.9, 1.0, minf(float(orbita.call(p, -1.0)), float(orbita.call(p, 1.0))))
	# fundos: nariz (coração de ponta-cabeça) e boca
	var fundo := func(p: Vector2) -> float:
		var f := 0.0
		for sx in [-1.0, 1.0]:
			var q2 := (p - Vector2(sx * 0.00085, cy - 0.0041)).rotated(sx * 0.45)
			var e2 := pow(q2.x / 0.00095, 2.0) + pow(q2.y / 0.0019, 2.0)
			f = maxf(f, _liso(1.0, 0.35, e2) * 0.85)
		var q3 := (p - Vector2(0, cy - 0.0094)).abs()
		var e3 := pow(q3.x / 0.0060, 4.0) + pow(q3.y / 0.0023, 4.0)
		f = maxf(f, _liso(1.0, 0.45, e3) * 0.75)
		return f
	var HF := 0.0088
	var HB := 0.0060
	var aneis_t := [0.0, 0.5, 0.866]
	var aneis_f := [1.0, 0.975, 0.92, 0.83, 0.70, 0.54, 0.36, 0.18, 0.0]
	var nb := aneis_t.size()
	var nvv := nb + aneis_f.size() - 1
	var prof := 0.0028
	var f := func(u: float, v: float) -> Array:
		var j := clampi(int(round(v * nvv)), 0, nvv)
		var i := clampi(int(round(u * n)), 0, n)
		var a := TAU * i / n
		var dd := Vector2(cos(a), sin(a)) * borda[i]
		var s: float
		var z: float
		var k := 0.0
		var h := 0.0
		if j < nb:
			s = aneis_t[j]
			z = -HB * sqrt(maxf(1.0 - s * s, 0.0))
		else:
			s = aneis_f[j - nb]
			k = fundo.call(C + dd * s)
			h = halo.call(C + dd * s)
			z = HF * pow(maxf(1.0 - pow(s, 2.4), 0.0), 1.0 / 2.4) - prof * k
		var p2 := C + dd * s
		return [Vector3(p2.x, p2.y, z), prata.lerp(escuro, _liso(0.06, 0.32, k)).darkened(0.38 * h)]
	_sup(L, "metal_fosco", f, n, nvv)
	# órbitas de esmalte preto fosco embutidas na cara (contorno limpo)
	var zcara := func(p: Vector2) -> float:
		var d := p - C
		var s := d.length() / float(raio.call(d.angle()))
		return HF * pow(maxf(1.0 - pow(s, 2.4), 0.0), 1.0 / 2.4)
	for sx in [-1.0, 1.0]:
		var c2 := Vector2(sx * 0.0049, cy + 0.0013)
		var olho := PackedVector2Array()
		for q in 16:
			var aq := TAU * q / 16.0
			var o := Vector2(0.0037 * signf(cos(aq)) * pow(absf(cos(aq)), 0.833), 0.0034 * signf(sin(aq)) * pow(absf(sin(aq)), 0.833))
			olho.append(o.rotated(-sx * 0.08))
		var gx := (float(zcara.call(c2 + Vector2(0.0005, 0))) - float(zcara.call(c2 - Vector2(0.0005, 0)))) / 0.001
		var gy := (float(zcara.call(c2 + Vector2(0, 0.0005))) - float(zcara.call(c2 - Vector2(0, 0.0005)))) / 0.001
		var nn := Vector3(-gx, -gy, 1.0).normalized()
		L.push(_virado(Vector3(c2.x, c2.y, float(zcara.call(c2))) - nn * 0.00035, nn))
		L.almofada("fosco", Color(0.012, 0.011, 0.010), olho, 0.0014, Vector3.ZERO, 2)
		L.pop()
	# dentes de cima
	for t in 5:
		var x := (t - 2) * 0.00215
		var y := cy - 0.0095
		var p2 := Vector2(x, y) - C
		var s := p2.length() / float(raio.call(p2.angle()))
		var z := HF * pow(maxf(1.0 - pow(s, 2.4), 0.0), 1.0 / 2.4)
		L.bloco("metal_fosco", prata.lightened(0.06), Vector3(x, y, z - 0.0011), Vector3(0.00088, 0.0017, 0.0011), 0.45, 6, 4)
	# ossos cruzados atrás
	var osso := Color(0.80, 0.80, 0.83)
	var cb := Vector3(0, cy - 0.0010, -0.0038)
	for sg in [-1.0, 1.0]:
		var dir := Vector3(cos(deg_to_rad(34.0)) * sg, sin(deg_to_rad(34.0)), 0)
		var perp := Vector3(-dir.y, dir.x, 0)
		var Lh := 0.0205
		L.cilindro("metal", osso, cb - dir * Lh, cb + dir * Lh, 0.0016, 8, false)
		for e in [-1.0, 1.0]:
			var pe: Vector3 = cb + dir * ((Lh + 0.0004) * e)
			for q in [-1.0, 1.0]:
				L.esfera("metal", osso, pe + perp * (0.0016 * q), Vector3.ONE * 0.0023, 7, 4)
	L.olhal(PRATA)
	_pino(L, PRATA, cc.y + rc - 0.0005)

## granada de mão verde-oliva de gomos com faixa amarela, espoleta de aço, alavanca e a argola de puxar (pendura nela)
func m_granadinha(L) -> void:
	var aco := Color(0.64, 0.65, 0.68)
	var y0 := -0.0442
	var y1 := -0.0130
	var Rm := 0.0112
	var raio := func(y: float) -> float:
		var t := (y - y0) / (y1 - y0)
		var k := (t - 0.45) / (0.45 if t < 0.45 else 0.55)
		return Rm * sqrt(maxf(1.0 - k * k, 0.0))
	var lin := 4
	var col := 8
	var ta := 0.14
	var tb := 0.82
	var gd := 0.0010
	var bojo := 0.0004
	var claro := Color(0.44, 0.48, 0.21)
	var sulco := Color(0.15, 0.18, 0.06)
	var amarelo := Color(0.98, 0.78, 0.12)
	var yf0 := lerpf(y0, y1, 0.872)
	var yf1 := lerpf(y0, y1, 0.908)
	var cor := func(p: Vector3) -> Color:
		if p.y > yf0 - 0.00005 and p.y < yf1 + 0.00005:
			return amarelo
		var R: float = raio.call(p.y)
		var k := clampf((Vector2(p.x, p.z).length() - (R - gd)) / (gd + bojo), 0.0, 1.0)
		return sulco.lerp(claro, k)
	# gomos: cada um é uma pirâmide de 8 triângulos com normais de almofada (sulco vivo entre eles)
	var anel := [0, 1, 2, 5, 8, 7, 6, 3]
	for r in lin:
		for c in col:
			var P := []
			var N := []
			for j in 3:
				var y := lerpf(y0, y1, lerpf(ta, tb, (r + j * 0.5) / lin))
				var R: float = raio.call(y)
				var dR := (float(raio.call(y + 0.0001)) - float(raio.call(y - 0.0001))) / 0.0002
				for i in 3:
					var ang := TAU * (c + (i - 1) * 0.5) / col
					var rad := Vector3(cos(ang), 0, sin(ang))
					var tg := Vector3(-sin(ang), 0, cos(ang))
					var ty := (rad * dR + Vector3.UP).normalized()
					var nb := (rad - Vector3.UP * dR).normalized()
					var meio := i == 1 and j == 1
					P.append(rad * (R + (bojo if meio else -gd)) + Vector3(0, y, 0))
					N.append((nb + (tg * (i - 1) + ty * (j - 1)) * 0.8).normalized())
			for k in 8:
				var a: int = anel[k]
				var b: int = anel[(k + 1) % 8]
				L.tri("plastico", cor, P[4], P[a], P[b], N[4], N[a], N[b])
	# tampas lisas de baixo e de cima (com a faixa amarela)
	var yta := lerpf(y0, y1, ta)
	var ytb := lerpf(y0, y1, tb)
	var pf_b := [Vector2(0, y0)]
	for t in [0.025, 0.06, 0.10]:
		var y := lerpf(y0, y1, t)
		pf_b.append(Vector2(raio.call(y), y))
	pf_b.append(Vector2(float(raio.call(yta)) - gd, yta))
	L.torno("plastico", cor, Vector3.ZERO, pf_b, 16)
	var pf_t := [Vector2(float(raio.call(ytb)) - gd, ytb)]
	for t in [0.85, 0.872, 0.908, 0.93]:
		var y := lerpf(y0, y1, t)
		pf_t.append(Vector2(raio.call(y), y))
	pf_t.append(Vector2(0.0052, y1 - 0.0007))
	pf_t.append(Vector2(0.0047, y1))
	pf_t.append(Vector2(0, y1))
	L.torno("plastico", cor, Vector3.ZERO, pf_t, 16)
	# tampão de baixo
	L.cilindro("metal", aco.darkened(0.25), Vector3(0, y0 - 0.0007, 0), Vector3(0, y0 + 0.0015, 0), 0.0024, 12)
	# espoleta: corpo, cabeça e a orelhinha do pino (a argola passa nela)
	L.torno("metal", aco, Vector3(0, y1 - 0.0010, 0), [Vector2(0, 0), Vector2(0.0040, 0), Vector2(0.0040, 0.0040),
		Vector2(0.0034, 0.0047), Vector2(0, 0.0047)], 14)
	L.torno("metal", aco.lightened(0.05), Vector3(0, -0.0092, 0), [Vector2(0, 0), Vector2(0.0025, 0), Vector2(0.0025, 0.0028),
		Vector2(0.0020, 0.0034), Vector2(0, 0.0034)], 12)
	L.toro("metal", aco, Vector3(0, -0.0048, 0), Vector3.RIGHT, 0.0011, 0.00035, 10, 4)
	# alavanca (colher) descendo pela frente-direita
	L.push(Transform3D(Basis(Vector3.UP, deg_to_rad(-45.0)), Vector3.ZERO))
	var cam := [Vector3(0.0012, -0.0061, 0), Vector3(0.0030, -0.0066, 0), Vector3(0.0043, -0.0079, 0), Vector3(0.0046, -0.0098, 0),
		Vector3(0.0054, -0.0126, 0)]
	for y in [-0.0148, -0.0178, -0.0208, -0.0236, -0.0262]:
		cam.append(Vector3(float(raio.call(y)) + bojo + 0.0005, y, 0))
	_fita(L, "metal", aco.darkened(0.22), cam, Vector3.BACK, true, 0.0028, 0.0007, 6, 1)
	L.pop()
	# argola de puxar: é o olhal do chaveiro
	L.toro("metal", PRATA, Vector3.ZERO, Vector3.BACK, 0.0048, 0.0008, 22, 6)

## chave antiga de latão: argola com trevo de argolinhas e pedra vermelha, colar torneado, haste comprida e palhetão dentado
func m_chave(L) -> void:
	var latao := Color(0.95, 0.70, 0.33)
	var bronze := Color(0.80, 0.53, 0.22)
	var yb := -0.0150
	var Rb := 0.0080
	L.olhal(latao)
	_pino(L, latao, yb + Rb + 0.0008)
	L.toro("metal", latao, Vector3(0, yb, 0), Vector3.BACK, Rb, 0.0015, 22, 7)
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		L.toro("metal", bronze, Vector3(cos(a), sin(a), 0) * 0.0036 + Vector3(0, yb, 0), Vector3.BACK, 0.0023, 0.0006, 12, 4)
	L.esfera("esmalte", func(p: Vector3) -> Color:
		return Color(0.55, 0.0, 0.04).lerp(Color(1.0, 0.25, 0.25), clampf((p.y - yb) / 0.0038 + 0.5, 0.0, 1.0)),
		Vector3(0, yb, 0), Vector3(0.0019, 0.0019, 0.0015), 10, 6)
	# colar torneado entre a argola e a haste
	var yc := yb - Rb - 0.0010
	L.torno("metal", latao, Vector3(0, yc, 0), [Vector2(0, 0.0004), Vector2(0.0024, 0.0004), Vector2(0.0029, -0.0006),
		Vector2(0.0023, -0.0015), Vector2(0.0021, -0.0019), Vector2(0.0027, -0.0027), Vector2(0.0021, -0.0036), Vector2(0, -0.0036)], 10)
	# haste com um anel no meio
	var ye := -0.0545
	L.cilindro("metal", latao, Vector3(0, yc - 0.0034, 0), Vector3(0, ye, 0), 0.0019, 10)
	L.toro("metal", bronze, Vector3(0, -0.0365, 0), Vector3.UP, 0.0020, 0.0006, 10, 4)
	L.esfera("metal", latao, Vector3(0, ye, 0), Vector3.ONE * 0.0021, 10, 5)
	# palhetão com dentes
	var ya := ye + 0.0006
	var pal := PackedVector2Array([Vector2(0.0010, ya), Vector2(0.0042, ya), Vector2(0.0042, ya + 0.0016), Vector2(0.0060, ya + 0.0016),
		Vector2(0.0060, ya), Vector2(0.0090, ya), Vector2(0.0090, ya + 0.0034), Vector2(0.0074, ya + 0.0034), Vector2(0.0074, ya + 0.0052),
		Vector2(0.0090, ya + 0.0052), Vector2(0.0090, ya + 0.0083), Vector2(0.0010, ya + 0.0083)])
	L.chapa("metal", latao, pal, 0.0026, Vector3.ZERO, 0.0004)

## bola de futebol clássica: gomos brancos e pentágonos pretos com costura, parafuso de olhal de metal
func m_bola(L) -> void:
	var R := 0.0160
	var c := Vector3(0, -0.0060 - R, 0)
	var ph := (1.0 + sqrt(5.0)) * 0.5
	var V: Array[Vector3] = []
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			V.append(Vector3(0, a, b * ph))
			V.append(Vector3(a, b * ph, 0))
			V.append(Vector3(b * ph, 0, a))
	var E := []
	for i in 12:
		for j in range(i + 1, 12):
			if absf(V[i].distance_to(V[j]) - 2.0) < 1e-4:
				E.append([i, j])
	# um pentágono de frente (+Z) e o meio de uma aresta em cima (+Y)
	var z0 := V[0].normalized()
	var y0 := Vector3.UP
	for e in E:
		var m: Vector3 = ((V[e[0]] + V[e[1]]) * 0.5).normalized()
		if absf(m.dot(z0)) < 1e-4:
			y0 = m
			break
	var rot := Basis(y0.cross(z0), y0, z0).transposed()
	for i in 12:
		V[i] = (rot * V[i]).normalized()
	var viz := []
	for i in 12:
		viz.append([])
	for e in E:
		viz[e[0]].append(e[1])
		viz[e[1]].append(e[0])
	var paineis := []
	for i in 12:
		var v := V[i]
		var t1: Vector3 = (V[viz[i][0]] - v * v.dot(V[viz[i][0]])).normalized()
		var t2 := v.cross(t1)
		var lista := []
		for j in viz[i]:
			var dd: Vector3 = V[j] - v
			lista.append([atan2(dd.dot(t2), dd.dot(t1)), j])
		lista.sort_custom(func(p, q): return p[0] < q[0])
		var cantos := []
		for it in lista:
			cantos.append((v + (V[it[1]] - v) / 3.0).normalized())
		paineis.append([cantos, true])
	for i in 12:
		for j in viz[i]:
			for k in viz[i]:
				if j > i and k > j and k in viz[j]:
					var a: Vector3 = V[i]
					var b: Vector3 = V[j]
					var cc: Vector3 = V[k]
					var cantos := [a + (b - a) / 3.0, b + (a - b) / 3.0, b + (cc - b) / 3.0, cc + (b - cc) / 3.0, cc + (a - cc) / 3.0, a + (cc - a) / 3.0]
					for q in 6:
						cantos[q] = (cantos[q] as Vector3).normalized()
					paineis.append([cantos, false])
	var ins := 0.010
	for pn in paineis:
		var cantos: Array = pn[0]
		var preto: bool = pn[1]
		var m := Vector3.ZERO
		for q in cantos:
			m += q
		m = m.normalized()
		var cor := func(p: Vector3) -> Color:
			var bd := (p - c).length() < R * (1.0 - ins * 0.5)
			if preto:
				return Color(0.025, 0.025, 0.03) if bd else Color(0.08, 0.08, 0.09)
			return Color(0.74, 0.74, 0.76) if bd else Color(0.97, 0.97, 0.96)
		var nk := cantos.size()
		for q in nk:
			var A: Vector3 = cantos[q]
			var B: Vector3 = cantos[(q + 1) % nk]
			var mA := (m + A).normalized()
			var mB := (m + B).normalized()
			var mE := (A + B).normalized()
			for t in [[m, 0, mA, 1, mB, 1], [mA, 1, A, 2, mE, 2], [mB, 1, mE, 2, B, 2], [mA, 1, mE, 2, mB, 1]]:
				var P := []
				var N := []
				for w in 3:
					var dd: Vector3 = t[w * 2]
					var tipo: int = t[w * 2 + 1]
					var fora := (dd - m) - dd * dd.dot(dd - m)
					fora = fora.normalized() if fora.length() > 1e-6 else Vector3.ZERO
					var afunda: float = [0.0, ins * 0.12, ins][tipo]
					var incl: float = [0.0, 0.12, 0.5][tipo]
					P.append(c + dd * (R * (1.0 - afunda)))
					N.append((dd + fora * incl).normalized())
				L.tri("esmalte", cor, P[0], P[1], P[2], N[0], N[1], N[2])
	# parafuso de olhal
	L.olhal(PRATA)
	_pino(L, PRATA, c.y + R - 0.0004)
	L.cilindro("metal", PRATA.darkened(0.08), Vector3(0, c.y + R - 0.0006, 0), Vector3(0, c.y + R + 0.0007, 0), 0.0024, 12)

## cacto de vaso: tronco de gomos com dois braços, espinhos claros, florzinha rosa e vaso de terracota com borda
func m_cacto(L) -> void:
	var yt := -0.0064
	var ys := -0.0368          # nível da terra
	var R0 := 0.0060
	var crista := Color(0.42, 0.80, 0.30)
	var vale := Color(0.08, 0.38, 0.14)
	var verde := func(a: float, nerv: int, y: float) -> Color:
		var k := 0.5 + 0.5 * cos(nerv * a)
		return vale.lerp(crista, k * k).lightened(clampf((y - ys) / (yt - ys), 0.0, 1.0) * 0.12)
	# tronco
	var tp := []
	var tr := []
	var ycap := yt - R0
	for k in 6:
		tp.append(Vector3(0, lerpf(ys - 0.0025, ycap, k / 5.0), 0))
		tr.append(R0)
	for k in range(1, 5):
		var f := k * PI / 8.0
		tp.append(Vector3(0, ycap + R0 * sin(f), 0))
		tr.append(R0 * cos(f))
	var ft: Array = _gomos(L, "plastico", tp, tr, 8, 0.09, 16, func(a: float, i: int) -> Color:
		return verde.call(a, 8, (tp[i] as Vector3).y))
	# braços (com a ponta redonda)
	var bracos := [[[Vector3(-0.0015, -0.0262, 0), Vector3(-0.0075, -0.0262, 0), Vector3(-0.0112, -0.0250, 0), Vector3(-0.0130, -0.0222, 0),
		Vector3(-0.0134, -0.0188, 0), Vector3(-0.0134, -0.0168, 0)], 0.0040],
		[[Vector3(0.0015, -0.0210, 0), Vector3(0.0068, -0.0210, 0), Vector3(0.0102, -0.0199, 0), Vector3(0.0118, -0.0172, 0),
		Vector3(0.0121, -0.0142, 0), Vector3(0.0121, -0.0125, 0)], 0.0037]]
	var pontas := []
	var esp := Color(1.0, 0.97, 0.84)
	for br in bracos:
		var pts: Array = (br[0] as Array).duplicate()
		var ra: float = br[1]
		var rs := []
		for k in pts.size():
			rs.append(ra * lerpf(1.06, 0.96, float(k) / (pts.size() - 1)))
		var ult: Vector3 = pts[-1]
		var tf: Vector3 = (ult - (pts[-2] as Vector3)).normalized()
		for k in range(1, 4):
			var f := k * PI / 6.0
			pts.append(ult + tf * (ra * 0.96 * sin(f)))
			rs.append(ra * 0.96 * cos(f))
		pontas.append(ult + tf * ra * 0.96)
		var fb: Array = _gomos(L, "plastico", pts, rs, 6, 0.08, 12, func(a: float, i: int) -> Color:
			return verde.call(a, 6, (pts[i] as Vector3).y))
		# espinhos nas cristas da frente
		for e in [[2, 240.0], [3, 300.0], [4, 240.0], [5, 300.0], [1, 300.0]]:
			L.esfera("plastico", esp, _crista(pts, rs, fb, e[0], deg_to_rad(e[1]), 0.08), Vector3.ONE * 0.00055, 4, 2)
	# espinhos do tronco (cristas viradas para a frente e para os lados)
	for e in [[2, 270.0], [4, 270.0], [6, 270.0], [3, 225.0], [5, 225.0], [3, 315.0], [5, 315.0], [7, 225.0], [7, 315.0],
			[2, 180.0], [4, 180.0], [2, 0.0], [4, 0.0], [8, 270.0]]:
		L.esfera("plastico", esp, _crista(tp, tr, ft, e[0], deg_to_rad(e[1]), 0.09), Vector3.ONE * 0.00055, 4, 2)
	# florzinha rosa na ponta do braço direito
	var flor := PackedVector2Array()
	for k in 25:
		var a := TAU * k / 25.0
		flor.append(Vector2(cos(a), sin(a)) * (0.0036 * (0.60 + 0.40 * pow(absf(cos(a * 2.5)), 0.6))))
	L.push(_virado((pontas[1] as Vector3) + Vector3(0, 0.0004, 0.0006), Vector3(0, 0.72, 0.69)))
	L.almofada("plastico", func(p: Vector3) -> Color:
		return Color(1.0, 0.36, 0.62).lerp(Color(1.0, 0.72, 0.84), clampf(Vector2(p.x, p.y).length() / 0.0036, 0.0, 1.0)),
		flor, 0.0016, Vector3.ZERO, 2)
	L.esfera("plastico", Color(1.0, 0.84, 0.2), Vector3(0, 0, 0.0007), Vector3(0.0011, 0.0011, 0.0007), 6, 4)
	L.pop()
	# vaso de terracota com borda e terra
	var yp0 := -0.0530
	var yp1 := -0.0408
	var yp2 := ys + 0.0010
	var rb := 0.0076
	var rt := 0.0098
	var rr := 0.0113
	var pf := [Vector2(0, yp0), Vector2(rb - 0.0008, yp0), Vector2(rb, yp0 + 0.0008), Vector2(rt, yp1), Vector2(rt, yp1),
		Vector2(rr - 0.0004, yp1), Vector2(rr, yp1 + 0.0005), Vector2(rr, yp2 - 0.0005), Vector2(rr - 0.0005, yp2),
		Vector2(rt - 0.0003, yp2), Vector2(rt - 0.0008, ys), Vector2(0, ys)]
	L.torno("plastico", func(p: Vector3) -> Color:
		if p.y < ys + 0.0003 and Vector2(p.x, p.z).length() < rt - 0.0006:
			return Color(0.28, 0.17, 0.10)
		return Color(0.66, 0.30, 0.16).lerp(Color(0.90, 0.50, 0.30), clampf((p.y - yp0) / (yp2 - yp0), 0.0, 1.0)),
		Vector3.ZERO, pf, 14)
	L.olhal(PRATA)
	_pino(L, PRATA, yt - 0.0005)

## peixinho em degradê turquesa-amarelo com fileiras de escamas, nadadeiras laranja listradas e olho grande brilhante
func m_peixe(L) -> void:
	var xt := -0.0110
	var xn := 0.0165
	var yc := -0.0245
	var H := 0.0115
	var meia := func(s: float) -> float:
		return H * pow(maxf(sin(PI * pow(s, 1.16)), 0.0), 0.6)
	var pos := func(s: float, a: float) -> Vector3:
		var h: float = meia.call(s)
		return Vector3(lerpf(xt, xn, s), yc + h * sin(a), h * lerpf(0.34, 0.50, s) * cos(a))
	# fileiras de escamas: a beirada de cada fileira sobe um pouco e brilha, logo atrás fica mais escuro
	var linhas := [0.0, 0.03, 0.07, 0.12, 0.18, 0.25, 0.31, 0.37, 0.43, 0.49, 0.55, 0.61, 0.67, 0.73, 0.79, 0.85, 0.91, 0.96, 1.0]
	var beira := [0.37, 0.49, 0.61, 0.73]
	var sombra := [0.31, 0.43, 0.55, 0.67]
	var cor := func(s: float, a: float) -> Color:
		var c := Color(1.0, 0.80, 0.10).lerp(Color(0.15, 0.80, 0.55), _liso(0.12, 0.55, s)).lerp(Color(0.0, 0.60, 0.86), _liso(0.55, 0.95, s))
		var sy := sin(a)
		if s in beira:
			c = c.lightened(0.12)
		elif s in sombra:
			c = c.darkened(0.14)
		if sy < 0.0:
			c = c.lerp(Color(1, 1, 0.92), _liso(-0.1, -0.95, sy) * 0.5)
		else:
			c = c.darkened(_liso(0.3, 1.0, sy) * 0.15)
		return c
	var f := func(u: float, v: float) -> Array:
		var j := clampi(int(round(v * (linhas.size() - 1))), 0, linhas.size() - 1)
		var s: float = linhas[j]
		var a := u * TAU
		var p: Vector3 = pos.call(s, a)
		if s in beira:
			p = Vector3(p.x, yc + (p.y - yc) * 1.015, p.z * 1.03)
		return [p, cor.call(s, a)]
	_sup(L, "esmalte", f, 13, linhas.size() - 1)
	var topo := func(x: float) -> float:
		return yc + float(meia.call(clampf((x - xt) / (xn - xt), 0.0, 1.0)))
	# nadadeiras estufadas com raios (listras que saem da base)
	var nadadeira := func(contorno: PackedVector2Array, base: Vector2, esp: float, raios: float) -> void:
		var fc := func(p: Vector3) -> Color:
			var d := Vector2(p.x, p.y) - base
			var c := Color(1.0, 0.74, 0.14).lerp(Color(1.0, 0.40, 0.20), clampf(d.length() / 0.011, 0.0, 1.0))
			return c.darkened(0.16 * _liso(0.55, 1.0, 0.5 + 0.5 * cos(d.angle() * raios)) * clampf(d.length() / 0.003, 0.0, 1.0))
		L.almofada("plastico", fc, contorno, esp, Vector3.ZERO, 2, base)
	var cauda := PackedVector2Array([Vector2(xt + 0.0035, yc + 0.0032), Vector2(xt - 0.0040, yc + 0.0085), Vector2(xt - 0.0092, yc + 0.0115),
		Vector2(xt - 0.0108, yc + 0.0090), Vector2(xt - 0.0088, yc + 0.0030), Vector2(xt - 0.0062, yc), Vector2(xt - 0.0088, yc - 0.0030),
		Vector2(xt - 0.0108, yc - 0.0090), Vector2(xt - 0.0092, yc - 0.0115), Vector2(xt - 0.0040, yc - 0.0085), Vector2(xt + 0.0035, yc - 0.0032)])
	nadadeira.call(LIB.arredondar(cauda, 0.0016, 1), Vector2(xt + 0.0028, yc), 0.0024, 9.0)
	# nadadeira de cima (o olhal prende nela)
	var dors := PackedVector2Array([Vector2(0.0062, float(topo.call(0.0062)) - 0.0012), Vector2(0.0040, -0.0112), Vector2(0.0012, -0.0074),
		Vector2(-0.0008, -0.0066), Vector2(-0.0040, -0.0080), Vector2(-0.0075, -0.0110), Vector2(-0.0092, float(topo.call(-0.0092)) - 0.0004)])
	nadadeira.call(LIB.arredondar(dors, 0.0012, 1), Vector2(-0.0005, float(topo.call(-0.0005)) - 0.0010), 0.0024, 9.0)
	# nadadeira de baixo
	var anal := PackedVector2Array([Vector2(0.0010, yc - float(meia.call((0.001 - xt) / (xn - xt))) + 0.0012), Vector2(-0.0025, yc - 0.0128),
		Vector2(-0.0062, yc - 0.0118), Vector2(-0.0078, yc - float(meia.call((-0.0078 - xt) / (xn - xt))) + 0.0008)])
	nadadeira.call(LIB.arredondar(anal, 0.0010, 1), Vector2(-0.0030, yc - float(meia.call((-0.003 - xt) / (xn - xt))) + 0.0012), 0.0020, 9.0)
	# nadadeiras do peito (dos dois lados)
	# leque: base estreita no corpo e a borda de trás larga e redonda, um pouco para baixo
	var peito := PackedVector2Array([Vector2(0.0005, 0.0008)])
	for q in 6:
		var aq := deg_to_rad(155.0 + q * 13.0)
		peito.append(Vector2(cos(aq), sin(aq)) * 0.0056)
	peito.append(Vector2(0.0005, -0.0008))
	for sz in [1.0, -1.0]:
		var sp: Vector3 = pos.call(0.60, -0.42)
		sp.z *= sz
		L.push(_virado(sp + Vector3(0, 0, -0.0003 * sz), Vector3(0.50, -0.12, 0.86 * sz)))
		nadadeira.call(LIB.arredondar(peito, 0.0010, 1), Vector2(0.0002, 0), 0.0016, 11.0)
		L.pop()
	# olhos grandes (pupila achatada na frente do branco)
	var pe: Vector3 = pos.call(0.78, 0.31)
	var sr := Vector3(0.0038, 0.0038, 0.0019)
	var pr := Vector3(0.0024, 0.0025, 0.0007)
	var zp := sr.z * sqrt(1.0 - pow((pr.x - 0.0002) / sr.x, 2.0)) + 0.00005
	for sz in [1.0, -1.0]:
		var c0 := Vector3(pe.x, pe.y, (pe.z - 0.0012) * sz)
		var cp := c0 + Vector3(0.0002, 0.0, zp * sz)
		if sz > 0.0:
			L.esfera("esmalte", Color(0.98, 0.98, 0.97), c0, sr, 12, 6)
			L.esfera("esmalte", Color(0.03, 0.03, 0.05), cp, pr, 12, 5)
			L.esfera("brilho", Color(1, 1, 1), cp + Vector3(-0.0006, 0.0009, pr.z * 0.8), Vector3(0.0007, 0.0007, 0.0003), 6, 3)
		else:
			L.esfera("esmalte", Color(0.98, 0.98, 0.97), c0, sr, 8, 4)
			L.esfera("esmalte", Color(0.03, 0.03, 0.05), cp, pr, 8, 3)
	# boquinha
	L.esfera("esmalte", Color(1.0, 0.45, 0.40), Vector3(xn - 0.0003, yc - 0.0012, 0), Vector3(0.0016, 0.0012, 0.0017), 6, 4)
	L.olhal(PRATA)
	_pino(L, PRATA, -0.0074)

## ficha de jogo de ouro: aro alto, anel de esmalte vermelho e "DZ" em relevo nas duas faces
func m_ficha_dz(L) -> void:
	var Rc := 0.0175
	var cy := -0.0060 - Rc
	var ouro := Color(1.0, 0.78, 0.35)
	var fundo := Color(1.0, 0.72, 0.28)
	var zf := 0.0013
	var zr := 0.0022
	var ri := 0.0141
	var pf := [Vector2(0, -zf), Vector2(ri, -zf), Vector2(ri, -zf), Vector2(ri + 0.0005, -zr), Vector2(Rc - 0.0006, -zr),
		Vector2(Rc, -zr * 0.35), Vector2(Rc, zr * 0.35), Vector2(Rc - 0.0006, zr),
		Vector2(ri + 0.0005, zr), Vector2(ri, zf), Vector2(ri, zf), Vector2(0, zf)]
	L.push(LIB.em(Vector3(0, cy, 0), Vector3(90, 0, 0)))
	L.torno("metal", func(p: Vector3) -> Color:
		return fundo if absf(p.y) < zf + 0.0001 and Vector2(p.x, p.z).length() < ri + 0.0001 else ouro, Vector3.ZERO, pf, 26)
	for s in [1.0, -1.0]:
		L.torno("esmalte", func(p: Vector3) -> Color:
			return Color(0.62, 0.02, 0.05).lerp(Color(0.92, 0.10, 0.12), clampf((p.x * 0.6 - p.z + 0.012) / 0.024, 0.0, 1.0)),
			Vector3.ZERO, [Vector2(0.0100, s * (zf - 0.0002)), Vector2(0.0100, s * (zf + 0.0004)), Vector2(0.0134, s * (zf + 0.0004)),
			Vector2(0.0134, s * (zf - 0.0002))], 26)
	L.pop()
	# letras DZ em relevo (a de trás espelhada para ler certo do outro lado)
	var h := 0.0084
	var lw := h * 0.78
	var gap := 0.0011
	var x0 := -(lw * 2.0 + gap) * 0.5
	var y0 := cy - h * 0.5
	var pecas := []
	var d: Array = LIB.letra2d("D", h, Vector2(x0, y0))
	# barras do D numa peça só (entram um pouco no arco para não marcar a emenda)
	var xr := x0 + lw - h * 0.5
	var barras: PackedVector2Array = d[0]
	for k in [1, 2]:
		var b: PackedVector2Array = (d[k] as PackedVector2Array).duplicate()
		for q in b.size():
			if b[q].x > xr - 1e-6:
				b[q].x = xr + 0.0004
		var mg: Array = Geometry2D.merge_polygons(barras, b)
		barras = mg[0]
	pecas.append(barras)
	# arco do D com menos segmentos (mesma forma do letra2d) para caber no orçamento
	pecas.append(LIB.arco2d(Vector2(xr, y0 + h * 0.5), h * 0.5, h * 0.5 - h * 0.24, -90.0, 90.0, 8))
	for z in LIB.letra2d("Z", h, Vector2(x0 + lw + gap, y0)):
		pecas.append(z)
	for pc in pecas:
		L.chapa("metal_fosco", Color(1.0, 0.84, 0.45), pc, 0.0012, Vector3(0, 0, zf + 0.0002), 0.0003, null, true, false)
		var esp := PackedVector2Array()
		for p in (pc as PackedVector2Array):
			esp.append(Vector2(-p.x, p.y))
		L.chapa("metal_fosco", Color(1.0, 0.84, 0.45), esp, 0.0012, Vector3(0, 0, -zf - 0.0002), 0.0003, null, false, true)
	L.olhal(OURO)
	_pino(L, OURO, cy + Rc - 0.0005)

## capacete militar verde-oliva com borda de borracha, óculos de proteção âmbar e jugular de couro com fivela
func m_capacete(L) -> void:
	var oliva := Color(0.27, 0.33, 0.12)
	var borracha := Color(0.07, 0.07, 0.065)
	var preto := Color(0.13, 0.13, 0.12)
	var k := 0.86                  # escala do desenho (medidas abaixo em tamanho de projeto)
	var Hd := 0.0195
	var ez := 1.06
	var inc := deg_to_rad(14.0)
	# perfil da casca (raio, altura): por fora do topo até a borda de borracha e de volta por dentro
	var pf := [Vector2(0, Hd), Vector2(0.0068, Hd - 0.0011), Vector2(0.0116, Hd - 0.0046), Vector2(0.0147, Hd - 0.0093),
		Vector2(0.0164, 0.0052), Vector2(0.0170, 0.0023), Vector2(0.0176, 0.0018), Vector2(0.0181, 0.0008),
		Vector2(0.0179, -0.0002), Vector2(0.0166, -0.0003), Vector2(0.0158, 0.0006), Vector2(0.0150, 0.0060),
		Vector2(0.0110, Hd - 0.0055), Vector2(0, Hd - 0.0022)]
	var fora := func(y: float) -> float:
		for q in 5:
			var a: Vector2 = pf[q]
			var b: Vector2 = pf[q + 1]
			if y <= a.y and y >= b.y:
				return lerpf(a.x, b.x, (a.y - y) / maxf(a.y - b.y, 1e-6))
		return 0.0170
	# ponto mais alto depois de inclinar: fica na origem do desenho (o pino entra ali)
	var giro := Basis(Vector3.RIGHT, inc)
	var alto := Vector3(0, -1, 0)
	for q in 6:
		var v: Vector2 = pf[q]
		var w := giro * Vector3(0, v.y, -v.x * ez)
		if w.y > alto.y:
			alto = w
	var top := -0.0062
	var org := -alto
	var cor := func(p: Vector3) -> Color:
		var r := Vector2(p.x, p.z).length()
		if p.y < 0.00195 and r > 0.0155:
			return borracha
		if p.y > 0.0006 and r < float(fora.call(p.y)) - 0.0008:
			return oliva.darkened(0.45)
		return oliva.lerp(oliva.lightened(0.20), clampf(p.y / Hd, 0.0, 1.0))
	L.push(Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3(0, top, 0)))
	L.push(Transform3D(giro, org))
	L.push(Transform3D(Basis.from_scale(Vector3(1, 1, ez)), Vector3.ZERO))
	L.torno("plastico", cor, Vector3.ZERO, pf, 18)
	L.pop()
	# óculos de proteção na frente, com elástico em volta
	var sup := func(th: float, y: float) -> Vector3:
		var r: float = fora.call(y)
		return Vector3(r * cos(th), y, ez * r * sin(th))
	var yg := 0.0080
	var lentes := []
	for sx in [-1.0, 1.0]:
		var th: float = PI * 0.5 - sx * 0.40
		var s0: Vector3 = sup.call(th, yg)
		var dth: Vector3 = (sup.call(th + 0.02, yg) as Vector3) - (sup.call(th - 0.02, yg) as Vector3)
		var dy: Vector3 = (sup.call(th, yg + 0.0005) as Vector3) - (sup.call(th, yg - 0.0005) as Vector3)
		var nn := dth.cross(dy).normalized()
		if nn.dot(s0 - Vector3(0, yg, 0)) < 0.0:
			nn = -nn
		lentes.append([s0, nn])
		L.toro("plastico", preto, s0 + nn * 0.0011, nn, 0.0034, 0.0010, 12, 4)
		L.push(_virado(s0 + nn * 0.0012, nn))
		L.esfera("esmalte", func(p: Vector3) -> Color:
			return Color(0.95, 0.42, 0.04).lerp(Color(1.0, 0.82, 0.30), clampf(p.y / 0.006 + 0.5, 0.0, 1.0)),
			Vector3.ZERO, Vector3(0.0030, 0.0030, 0.0011), 8, 4)
		L.pop()
	var la: Array = lentes[0]
	var lb: Array = lentes[1]
	L.cilindro("plastico", preto, (la[0] as Vector3) + (la[1] as Vector3) * 0.0011 + Vector3(0.0030, 0, 0),
		(lb[0] as Vector3) + (lb[1] as Vector3) * 0.0011 - Vector3(0.0030, 0, 0), 0.0007, 6)
	var faixa := []
	for q in 13:
		var th := PI * 0.5 + 0.70 + q * (TAU - 1.40) / 12.0
		var v: Vector3 = sup.call(th, yg)
		faixa.append(v + (v - Vector3(0, yg, 0)).normalized() * 0.0004)
	L.tubo("plastico", preto, faixa, 0.0008, 4, 1, true)
	L.pop()
	# jugular de couro pendurada e fivela
	var xf := Transform3D(giro, org)
	var pa: Vector3 = xf * Vector3(-0.0172, 0.0030, 0.0)
	var pb: Vector3 = xf * Vector3(0.0172, 0.0030, 0.0)
	var yb := org.y - 0.0125
	var zb := pa.z + 0.0040
	var jug := [pa, Vector3(pa.x + 0.0003, pa.y - 0.0045, pa.z + 0.0012), Vector3(-0.0150, yb + 0.0060, zb - 0.0010),
		Vector3(-0.0095, yb + 0.0012, zb), Vector3(0.0, yb, zb), Vector3(0.0095, yb + 0.0012, zb), Vector3(0.0150, yb + 0.0060, zb - 0.0010),
		Vector3(pb.x - 0.0003, pb.y - 0.0045, pb.z + 0.0012), pb]
	_fita(L, "plastico", Color(0.42, 0.25, 0.12), jug, Vector3.BACK, false, 0.0028, 0.0007, 6, 1)
	var fiv := []
	for p in LIB.arredondar(PackedVector2Array([Vector2(-0.0026, -0.0021), Vector2(0.0026, -0.0021), Vector2(0.0026, 0.0021), Vector2(-0.0026, 0.0021)]), 0.0008, 1):
		fiv.append(Vector3(p.x, yb + p.y, zb + 0.0006))
	fiv.append(fiv[0])
	L.tubo("metal", PRATA, fiv, 0.00055, 4, 1, false)
	L.cilindro("metal", PRATA, Vector3(0.0, yb - 0.0021, zb + 0.0009), Vector3(0.0, yb + 0.0021, zb + 0.0009), 0.0004, 6)
	L.pop()
	# parafuso de olhal no alto
	L.olhal(PRATA)
	_pino(L, PRATA, top - 0.0006)
	L.esfera("metal", PRATA.darkened(0.08), Vector3(0, top - 0.0002, 0), Vector3(0.0019, 0.0012, 0.0019), 10, 5)
