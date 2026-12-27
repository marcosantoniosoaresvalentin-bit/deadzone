## "Passinho" (dança, 6,4 s; 120 BPM: uma batida a cada 0,5 s, batida 1 = 0,3 s ... batida 12 = 5,8 s).
## Em todas as batidas os joelhos quicam (embaixo na batida, em cima no "e"), a cabeça e os ombros marcam, o quadril
## gira um pouco e os braços soltos, de cotovelo dobrado, balançam alternados (o direito à frente nas ímpares).
## 0,0-0,3  prepara: os joelhos dobram e o peso vai para o pé esquerdo
## 1  (0,3) batida no lugar: o calcanhar direito estala para dentro (joelho para dentro)
## 2  (0,8) passo do pé direito para o lado (sai no "e" de 1); o peso cai na direita
## 3  (1,3) a ponta do pé esquerdo toca cruzando na frente do direito (o quadril gira e empurra para a direita)
## 4  (1,8) passo do pé esquerdo para o lado; o peso cai na esquerda
## 5  (2,3) a ponta do pé direito toca cruzando na frente do esquerdo
## 6  (2,8) o direito sobe o joelho no "e" de 5 (2,55) e pisa aberto: base larga
## 7-8 (3,3-4,3) as mãos rolam uma em volta da outra na frente do peito, indo da direita para a esquerda; os
##     joelhos estalam alternados a cada 0,25 s (calcanhar esquerdo na batida, direito no "e") e o quadril balança
## 9  (4,3) meio giro do tronco: quadril e peito giram para a esquerda (o calcanhar direito gira na ponta do pé) e
##     o braço direito varre cruzando o peito
## 10 (4,8) os braços passam por baixo e varrem para a direita, o tronco gira para a direita
## 11 (5,3) volta de frente afundando os joelhos, o pé direito fecha para o lugar e arma: a mão direita vai até o
##     quadril esquerdo, o punho esquerdo para a cintura
## 12 (5,8) pose final: a direita sobe varrendo na diagonal e aponta para o alto (passa um pouco e assenta), a
##     perna esquerda cruza na frente (só a ponta do pé no chão), quadril para a direita, queixo para cima;
##     segura até 6,1
## 6,1-6,4 o pé esquerdo volta ao lugar e tudo volta à pose parada
extends RefCounted

const PO = preload("res://scripts/poses.gd")
const CLIP := "Emote_Passinho"
const LEN := 6.4
const ICONE := 6.0

const T0 := 0.3            # batida 1
const BT := 0.5            # uma batida (120 BPM)
const MM := 1.0 / 1.71     # metros -> fração da altura do corpo (as medidas abaixo são em metros)
## em uso: o masculino (MM e ombro 0,2145 m) ou o da feminina, medido no esqueleto dela (_medidas)
static var _MM: float = MM
static var _OMBRO: float = 0.2145

static func _medidas() -> void:
	_MM = MM
	_OMBRO = 0.2145
	if PO._fem and PO._D != null and PO._D.lpos.has("RightArm"):
		var D = PO._D
		D.base_rot = PO._base
		for b in D.names:
			D.lrot[b] = PO._l0t[b]
		D.update()
		_MM = 1.0 / (PO._H * PO._unit)
		_OMBRO = absf(((D.wpos["LeftArm"] as Vector3).x - (D.wpos["RightArm"] as Vector3).x) * 0.5) * PO._unit

const _SOLTA := [0.2, 0.25, 0.32, 0.38, 0.45]          # dedos da pose parada
const _DANCA := [0.15, 0.18, 0.25, 0.32, 0.4]          # mão solta dançando
const _ROLA := [0.4, 0.6, 0.68, 0.72, 0.76]            # mão meio fechada rolando
const _ABERTA := [0.1, 0.04, 0.06, 0.1, 0.15]          # mão aberta varrendo
const _APONTA := [0.55, 0.0, 0.95, 0.95, 0.95]         # indicador esticado
const _PUNHO := [0.6, 0.95, 0.95, 0.95, 0.95]          # punho na cintura

static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

## curva por chaves [tempo, valor]: passa pelas chaves sem parar (só para nas chaves de máximo/mínimo) e sem
## passar do ponto (cúbica monótona)
static func _curva(K: Array, t: float) -> float:
	var n := K.size()
	if t <= float(K[0][0]):
		return float(K[0][1])
	if t >= float(K[n - 1][0]):
		return float(K[n - 1][1])
	var i := 0
	while i < n - 2 and t > float(K[i + 1][0]):
		i += 1
	var t0: float = K[i][0]
	var y0: float = K[i][1]
	var y1: float = K[i + 1][1]
	var h: float = maxf(0.0001, float(K[i + 1][0]) - t0)
	var m0 := _tang(K, i)
	var m1 := _tang(K, i + 1)
	var s := (t - t0) / h
	var s2 := s * s
	var s3 := s2 * s
	return (2.0 * s3 - 3.0 * s2 + 1.0) * y0 + (s3 - 2.0 * s2 + s) * h * m0 + (3.0 * s2 - 2.0 * s3) * y1 + (s3 - s2) * h * m1

static func _tang(K: Array, i: int) -> float:
	if i <= 0 or i >= K.size() - 1:
		return 0.0
	var h0: float = maxf(0.0001, float(K[i][0]) - float(K[i - 1][0]))
	var h1: float = maxf(0.0001, float(K[i + 1][0]) - float(K[i][0]))
	var d0: float = (float(K[i][1]) - float(K[i - 1][1])) / h0
	var d1: float = (float(K[i + 1][1]) - float(K[i][1])) / h1
	if d0 * d1 <= 0.0:
		return 0.0
	var w1 := 2.0 * h1 + h0
	var w2 := h1 + 2.0 * h0
	return (w1 + w2) / (w1 / d0 + w2 / d1)

## passagem A -> C passando por M sem parar em M (curva de Bézier com M no meio), k 0..1
static func _passa(A: Dictionary, M: Dictionary, C: Dictionary, k: float) -> Dictionary:
	var Mc := {}
	for key in A:
		if A[key] is Vector3:
			Mc[key] = (M[key] as Vector3) * 2.0 - ((A[key] as Vector3) + (C[key] as Vector3)) * 0.5
		elif A[key] is Array:
			var arr := []
			for i in (A[key] as Array).size():
				arr.append(2.0 * float(M[key][i]) - 0.5 * (float(A[key][i]) + float(C[key][i])))
			Mc[key] = arr
		else:
			Mc[key] = 2.0 * float(M[key]) - 0.5 * (float(A[key]) + float(C[key]))
	return PO._mix(PO._mix(A, Mc, k), PO._mix(Mc, C, k), k)

## quique: 1 = joelhos embaixo (na batida), 0 = em cima (no "e"); desce rápido para a batida e sobe macio
static func _quica(t: float) -> float:
	var ph := fposmod(t - T0, BT) / BT
	return 1.0 - (0.6 * absf(sin(PI * ph)) + 0.4 * (0.5 - 0.5 * cos(TAU * ph)))

## balanço dos braços: +1 nas batidas ímpares (direito à frente), -1 nas pares
static func _onda(t: float) -> float:
	var c := cos(PI * (t - T0) / BT)
	return signf(c) * pow(absf(c), 0.7)

## pé: chaves [tempo, dx, dz (m, da ponta do pé parada), calcanhar (graus), giro (graus, + = para a esquerda),
## altura do passo que termina nesta chave (m; 0 = no chão)]. Devolve [dx, dz, calcanhar, giro, altura].
## No passo o pé sobe primeiro e só depois anda (nada de arrastar no chão); no chão a ponta não sai do lugar.
static func _pe(K: Array, t: float) -> Array:
	if t <= float(K[0][0]):
		var k0: Array = K[0]
		return [k0[1], k0[2], k0[3], k0[4], 0.0]
	for i in K.size() - 1:
		var a: Array = K[i]
		var b: Array = K[i + 1]
		if t <= float(b[0]):
			var s: float = (t - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0]))
			var h: float = b[5]
			var e := smoothstep(0.0, 1.0, s)
			var y := 0.0
			var hl := lerpf(float(a[3]), float(b[3]), e)
			if h > 0.0:
				e = smoothstep(0.12, 0.88, s)
				y = h * pow(sin(PI * s), 0.6)
				hl += 14.0 * sin(PI * s)                 # no ar a ponta do pé aponta para baixo
			return [lerpf(float(a[1]), float(b[1]), e), lerpf(float(a[2]), float(b[2]), e), hl,
				lerpf(float(a[4]), float(b[4]), e), y]
	var kl: Array = K[K.size() - 1]
	return [kl[1], kl[2], kl[3], kl[4], 0.0]

## põe o pé na pose: a ponta do pé (base dos dedos) fica no lugar pedido; o tornozelo é calculado do giro
static func _pe_poe(P: Dictionary, k: String, st: Array, toe0: Vector2, td: float, tl: float) -> void:
	var yaw := deg_to_rad(float(st[3]))
	var dir := Vector2(sin(yaw), cos(yaw))
	var ank := toe0 + Vector2(float(st[0]), float(st[1])) * _MM - dir * td
	P[k + "foot"] = _v(ank.x, float(st[4]) * _MM, ank.y)
	P[k + "t"] = _v(dir.x, 0.0, dir.y) * tl      # mesmo tamanho do vetor da pose parada
	P[k + "heel"] = float(st[2])

## distância (fração) da base dos dedos ao tornozelo, na horizontal, com a sola reta (a mesma conta do IK)
static func _td() -> float:
	if PO._foot_len.has("Left") and PO._toe_dir.has("Left"):
		var r: Vector3 = PO._toe_dir["Left"]
		return float(PO._foot_len["Left"]) * cos(asin(clampf(-r.y, -1.0, 1.0))) / PO._H
	return 0.0736

## altura máxima do quadril (fração) em que as duas pernas ainda alcançam os pés (a mesma conta de poses._apply)
static func _quadril_max(P: Dictionary) -> float:
	if not (PO._hipj.has("Left") and PO._footref.has("Left") and PO._toe_dir.has("Left")):
		return 9.0
	var H: float = PO._H
	var body := Quaternion(Vector3.UP, deg_to_rad(float(P.pyaw))) * Quaternion(Vector3.BACK, deg_to_rad(float(P.roll)))
	var hc := Vector3(0.0, PO._hipref, 0.0)
	if PO._D != null and PO._D.wpos.has("Hips"):
		hc = PO._D.wpos["Hips"]
	var need := -1e9
	for s in ["Left", "Right"]:
		var k := "l" if s == "Left" else "r"
		var fr: Vector3 = PO._footref[s]
		var off: Vector3 = P[k + "foot"]
		var ank := Vector3(fr.x + (off.x - float(P.hx)) * H, fr.y + off.y * H, fr.z + off.z * H)
		var heel := deg_to_rad(float(P[k + "heel"]))
		if heel > 0.0:
			var tv: Vector3 = P[k + "t"]
			var hd := Vector3(tv.x, 0.0, tv.z).normalized()
			var r: Vector3 = PO._toe_dir[s]
			var e0 := asin(clampf(-r.y, -1.0, 1.0))
			var fl: float = PO._foot_len[s]
			var e := e0 + minf(heel, PO.HEEL_MAX)
			ank += Vector3(0.0, fl * (sin(e) - sin(e0)), 0.0) + hd * fl * (cos(e0) - cos(e))
		var hj: Vector3 = hc + body * ((PO._hipj[s] as Vector3) - hc)
		var L: float = (float(PO._len1[s]) + float(PO._len2[s])) * 0.985
		var hor := Vector2(ank.x - hj.x, ank.z - hj.z).length_squared()
		need = maxf(need, hj.y - ank.y - sqrt(maxf(0.0, L * L - hor)))
	return (PO._hipref - PO._ground - need) / H

## mínimo suave (sem quina quando o limite entra)
static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)

## braço solto balançando (no espaço do peito): s, sl, sh = balanço do braço, antebraço e mão (-1 atrás .. 1 à
## frente; o antebraço e a mão vêm um pouco atrasados, soltos); sd = 1 esquerdo, -1 direito
static func _balanco(s: float, sl: float, sh: float, sd: float) -> Array:
	var a := deg_to_rad(6.0 + 40.0 * s)
	var ua := _v(sd * (0.28 - 0.1 * maxf(0.0, s) + 0.16 * maxf(0.0, -s)), -cos(a), sin(a))
	var f := deg_to_rad(76.0 + 36.0 * sl)
	var fa := _v(sd * (0.2 - 0.55 * maxf(0.0, sl)), -cos(f), sin(f))
	var h := deg_to_rad(48.0 + 36.0 * sh)
	var ha := _v(fa.x * 0.6, -cos(h), sin(h))
	return [ua, fa, ha]

## braço por IK no espaço do peito (m, a partir do meio dos ombros; medidas do personagem masculino, que viram
## fração da altura): o pulso vai para w, o cotovelo aponta para "pole"; devolve [braço, antebraço]
static func _ik(sd: float, w: Vector3, pole: Vector3) -> Array:
	var L1 := 0.261 * _MM      # braço
	var L2 := 0.218 * _MM      # antebraço
	if PO._D != null and PO._D.lpos.has("RightForeArm") and PO._D.lpos.has("RightHand"):
		L1 = (PO._D.lpos["RightForeArm"] as Vector3).length() / PO._H
		L2 = (PO._D.lpos["RightHand"] as Vector3).length() / PO._H
	var s := _v(sd * _OMBRO, 0.0, 0.0) * _MM
	var v := w * _MM - s
	var d := clampf(v.length(), 0.05, L1 + L2 - 0.001)
	var vn := v.normalized()
	var p := (pole - vn * pole.dot(vn)).normalized()
	var a := (L1 * L1 + d * d - L2 * L2) / (2.0 * d)
	var e := s + vn * a + p * sqrt(maxf(0.0, L1 * L1 - a * a))
	return [(e - s).normalized(), (s + vn * d - e).normalized()]

## mãos rolando uma em volta da outra na frente do peito (ph em voltas; cx = para que lado o rolo vai, m)
static func _rolo(ph: float, sd: float, cx: float) -> Array:
	var p := TAU * ph + (0.0 if sd < 0.0 else PI)
	var w := _v(-sd * 0.035 + cx, -0.18 + 0.095 * cos(p), 0.38 + 0.095 * sin(p))
	var ar := _ik(sd, w, _v(sd * 0.7, -1.0, -0.3))
	var fa: Vector3 = ar[1]
	return [ar[0], fa, (fa + _v(0.0, -0.08, 0.12)).normalized()]

## os braços de uma pose (no espaço do peito) num dicionário só deles
static func _bracos(r: Array, l: Array, rtw: float, ltw: float, rfg: Array, lfg: Array) -> Dictionary:
	return {"ra": r[0], "rf": r[1], "rh": r[2], "la": l[0], "lf": l[1], "lh": l[2], "rtw": rtw, "ltw": ltw,
		"rfg": rfg, "lfg": lfg}

static func pose(u: float) -> Dictionary:
	_medidas()
	var t := u * LEN
	var B := PO.idle_base()
	B["eyes"] = Vector2.ZERO
	B["pyaw"] = 0.0
	B["rtw"] = 0.0
	B["ltw"] = 0.0
	var P: Dictionary = B.duplicate()
	var td := _td()
	# envelope da dança: entra de 0 a 0,3 s e sai de 6,1 a 6,4 s
	var dz := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(6.1, 6.4, t))
	var qk := _quica(t)

	# ---------------- pés ----------------
	var yl := rad_to_deg(atan2((B.lt as Vector3).x, (B.lt as Vector3).z))
	var yr := rad_to_deg(atan2((B.rt as Vector3).x, (B.rt as Vector3).z))
	var tl0 := Vector2((B.lfoot as Vector3).x, (B.lfoot as Vector3).z) + Vector2(sin(deg_to_rad(yl)), cos(deg_to_rad(yl))) * td
	var tr0 := Vector2((B.rfoot as Vector3).x, (B.rfoot as Vector3).z) + Vector2(sin(deg_to_rad(yr)), cos(deg_to_rad(yr))) * td
	var RW := [-0.10, -0.01]          # direito aberto (base larga)
	var LW := [0.10, -0.02]           # esquerdo aberto
	var KR := [[0.0, 0.0, 0.0, 0.0, yr, 0.0], [0.12, 0.0, 0.0, 0.0, yr, 0.0],
		[0.30, 0.0, 0.0, 34.0, 12.0, 0.0],                      # 1: calcanhar estala para dentro
		[0.48, 0.0, 0.0, 22.0, -6.0, 0.0],
		[0.80, RW[0], RW[1], 12.0, -20.0, 0.11],                # 2: passo para a direita
		[0.92, RW[0], RW[1], 0.0, -20.0, 0.0],
		[1.96, RW[0], RW[1], 0.0, -20.0, 0.0], [2.06, RW[0], RW[1], 18.0, -20.0, 0.0],
		[2.30, 0.35, 0.17, 45.0, 16.0, 0.10],                   # 5: ponta cruza na frente do esquerdo
		[2.42, 0.35, 0.17, 42.0, 16.0, 0.0],
		[2.80, RW[0], RW[1], 10.0, -20.0, 0.17],                # 6: sobe o joelho e pisa aberto
		[2.92, RW[0], RW[1], 0.0, -20.0, 0.0],
		[3.37, RW[0], RW[1], 0.0, -20.0, 0.0], [3.55, RW[0], RW[1], 32.0, 6.0, 0.0],   # 7 e: calcanhar estala
		[3.72, RW[0], RW[1], 0.0, -20.0, 0.0],
		[3.87, RW[0], RW[1], 0.0, -20.0, 0.0], [4.05, RW[0], RW[1], 30.0, 8.0, 0.0],   # 8 e: estala e já
		[4.30, RW[0], RW[1], 36.0, 22.0, 0.0],                  # 9: gira na ponta do pé
		[4.62, RW[0], RW[1], 0.0, -20.0, 0.0],
		[5.02, RW[0], RW[1], 0.0, -20.0, 0.0], [5.10, RW[0], RW[1], 14.0, -20.0, 0.0],
		[5.30, 0.0, 0.0, 6.0, yr, 0.08],                        # 11: fecha para o lugar
		[5.40, 0.0, 0.0, 0.0, yr, 0.0], [LEN, 0.0, 0.0, 0.0, yr, 0.0]]
	var KL := [[0.0, 0.0, 0.0, 0.0, yl, 0.0], [0.96, 0.0, 0.0, 0.0, yl, 0.0], [1.06, 0.0, 0.0, 20.0, yl, 0.0],
		[1.30, -0.35, 0.14, 45.0, -16.0, 0.10],                 # 3: ponta cruza na frente do direito
		[1.42, -0.35, 0.14, 42.0, -16.0, 0.0],
		[1.80, LW[0], LW[1], 12.0, 20.0, 0.11],                 # 4: passo para a esquerda
		[1.92, LW[0], LW[1], 0.0, 20.0, 0.0],
		[3.12, LW[0], LW[1], 0.0, 20.0, 0.0], [3.30, LW[0], LW[1], 34.0, -6.0, 0.0],   # 7: calcanhar estala
		[3.47, LW[0], LW[1], 0.0, 20.0, 0.0],
		[3.62, LW[0], LW[1], 0.0, 20.0, 0.0], [3.80, LW[0], LW[1], 34.0, -6.0, 0.0],   # 8: calcanhar estala
		[3.97, LW[0], LW[1], 0.0, 20.0, 0.0],
		[4.60, LW[0], LW[1], 0.0, 20.0, 0.0], [4.80, LW[0], LW[1], 36.0, -22.0, 0.0],  # 10: gira na ponta do pé
		[5.06, LW[0], LW[1], 0.0, 20.0, 0.0],
		[5.40, LW[0], LW[1], 0.0, 20.0, 0.0], [5.50, LW[0], LW[1], 16.0, 20.0, 0.0],
		[5.80, -0.33, 0.10, 50.0, -20.0, 0.10],                 # 12: cruza na frente do direito (ponta)
		[6.10, -0.33, 0.10, 50.0, -20.0, 0.0],
		[6.34, 0.0, 0.0, 6.0, yl, 0.08], [LEN, 0.0, 0.0, 0.0, yl, 0.0]]
	_pe_poe(P, "r", _pe(KR, t), tr0, td, (B.rt as Vector3).length())
	_pe_poe(P, "l", _pe(KL, t), tl0, td, (B.lt as Vector3).length())

	# ---------------- quadril: peso, giro, altura ----------------
	var HX := [[0.0, 0.0], [0.30, 0.05], [0.55, 0.055], [0.80, -0.03], [1.0, -0.12], [1.3, -0.145], [1.55, -0.10],
		[1.80, 0.02], [2.0, 0.12], [2.3, 0.145], [2.55, 0.11], [2.8, -0.01], [3.0, -0.03],
		[3.3, -0.01], [4.05, 0.03], [4.3, 0.08], [4.8, -0.08],
		[5.05, 0.06], [5.3, 0.0], [5.45, -0.07], [5.8, -0.09], [6.1, -0.085], [LEN, 0.0]]
	# 7-8: os joelhos estalam alternados no contratempo (calcanhar esquerdo na batida, direito no "e"): o quadril
	# vai de um lado para o outro a cada 0,25 s
	var shw := smoothstep(3.1, 3.3, t) * (1.0 - smoothstep(4.05, 4.3, t))
	var shim := cos(TAU * (t - 3.3) / BT) * shw
	P.hx = (_curva(HX, t) - 0.05 * shim) * _MM
	var PY := [[0.0, 0.0], [0.3, 7.0], [0.8, -6.0], [1.3, -16.0], [1.8, 6.0], [2.3, 16.0], [2.8, -5.0],
		[3.3, 0.0], [4.05, 2.0], [4.3, 28.0], [4.8, -26.0], [5.05, -6.0], [5.3, 6.0],
		[5.5, 8.0], [5.8, -12.0], [6.1, -12.0], [LEN, 0.0]]
	P.pyaw = _curva(PY, t) - 8.0 * shim
	P.roll = -70.0 * float(P.hx)
	var baixo := _curva([[0.0, 0.0], [0.3, 0.022], [5.1, 0.022], [5.3, 0.04], [5.6, 0.018], [5.8, 0.027], [5.95, 0.017],
		[6.1, 0.015], [LEN, 0.0]], t)
	var amp := 0.022 * dz * (1.0 - smoothstep(5.55, 5.8, t))
	P.hip = PO._stand_hip - 0.006 - baixo - amp * qk

	# ---------------- tronco, cabeça ----------------
	var sw := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(3.0, 3.3, t))      # balanço dos braços (batidas 1-6)
	var s0 := _onda(t)
	var TW := [[0.0, 0.0], [3.05, 0.0], [3.3, -5.0], [3.8, 5.0], [4.05, 4.0], [4.3, 38.0],
		[4.8, -36.0], [5.05, -8.0], [5.3, 14.0], [5.5, 16.0], [5.8, 10.0], [6.1, 10.0], [LEN, 0.0]]
	P.pyaw = float(P.pyaw) - 6.0 * s0 * sw
	P.twist = _curva(TW, t) + sw * (15.0 * s0 - 0.45 * float(P.pyaw)) + 5.0 * shim
	P.bend = _curva([[0.0, -2.5], [0.3, 6.0], [5.1, 6.0], [5.3, 9.0], [5.8, -6.0], [6.1, -5.0], [LEN, -2.5]], t) + 2.5 * qk * dz
	P.neck = -1.0 - 2.0 * qk * dz
	P.head = _curva([[0.0, 1.0], [0.3, 0.0], [5.1, 0.0], [5.3, -6.0], [5.5, -6.0], [5.8, 9.0], [6.1, 8.0],
		[LEN, 1.0]], t) - 6.0 * qk * dz
	var HY := [[0.0, 0.0], [0.3, 6.0], [0.8, -10.0], [1.3, -6.0], [1.8, 10.0], [2.3, 6.0], [2.8, -8.0],
		[3.3, -10.0], [3.8, 10.0], [4.05, 0.0], [5.05, 0.0], [5.3, 12.0], [5.5, 10.0],
		[5.8, -8.0], [6.1, -8.0], [LEN, 0.0]]
	var giro := float(P.pyaw) + float(P.twist)
	var wt := smoothstep(4.0, 4.3, t) * (1.0 - smoothstep(5.05, 5.3, t))
	P.hyaw = _curva(HY, t) + 0.3 * giro * wt + 4.0 * s0 * sw
	var hw := 0.1 * giro + float(P.hyaw)
	P.eyes = Vector2(clampf(-hw, -18.0, 18.0), clampf(-0.6 * (float(P.head) + float(P.neck)) + 2.0 * dz, -10.0, 10.0))

	# ---------------- braços ----------------
	var A0 := {"ra": B.ra, "rf": B.rf, "rh": B.rh, "la": B.la, "lf": B.lf, "lh": B.lh, "rtw": 0.0, "ltw": 0.0,
		"rfg": _SOLTA, "lfg": _SOLTA}
	var sl := _onda(t - 0.05)
	var sh := _onda(t - 0.1)
	var Asw := _bracos(_balanco(s0, sl, sh, -1.0), _balanco(-s0, -sl, -sh, 1.0), 0.0, 0.0, _DANCA, _DANCA)
	var rph := (t - 3.3) / BT
	var cx := _curva([[3.1, 0.0], [3.3, -0.1], [3.55, -0.08], [3.8, 0.1], [4.05, 0.08], [4.3, 0.0]], t)
	var Aro := _bracos(_rolo(rph, -1.0, cx), _rolo(rph, 1.0, cx), -30.0, -30.0, _ROLA, _ROLA)
	# meio giro: o braço da frente varre cruzando o peito na altura do ombro, o outro abre para o lado e para trás
	var gr := _ik(-1.0, _v(0.2, -0.06, 0.34), _v(-1.0, -0.5, 0.1))
	var gl := _ik(1.0, _v(0.6, -0.12, -0.08), _v(0.1, -1.0, 0.3))
	var GL := _bracos([gr[0], gr[1], ((gr[1] as Vector3) + _v(0, 0.15, 0)).normalized()], [gl[0], gl[1], gl[1]],
		0.0, 30.0, _ABERTA, _ABERTA)
	gr = _ik(-1.0, _v(-0.6, -0.12, -0.08), _v(-0.1, -1.0, 0.3))
	gl = _ik(1.0, _v(-0.2, -0.06, 0.34), _v(1.0, -0.5, 0.1))
	var GR := _bracos([gr[0], gr[1], gr[1]], [gl[0], gl[1], ((gl[1] as Vector3) + _v(0, 0.15, 0)).normalized()],
		30.0, 0.0, _ABERTA, _ABERTA)
	# 11: arma o golpe: a mão direita vai até o quadril esquerdo, o punho esquerdo já na cintura
	var fl := _ik(1.0, _v(0.26, -0.42, 0.05), _v(1.0, 0.1, -0.9))
	var cr := _ik(-1.0, _v(0.12, -0.48, 0.25), _v(-1.0, 0.0, 0.4))
	var CR := _bracos([cr[0], cr[1], ((cr[1] as Vector3) + _v(0, -0.4, 0)).normalized()],
		[fl[0], fl[1], _v(-0.55, -0.5, -0.2)], 0.0, 0.0, _ROLA, _PUNHO)
	# passagem (as mãos vêm pela frente do corpo, sem atravessar a barriga)
	cr = _ik(-1.0, _v(-0.12, -0.3, 0.36), _v(-1.0, -0.3, 0.0))
	var cl := _ik(1.0, _v(0.2, -0.3, 0.32), _v(1.0, -0.3, -0.3))
	var CR0 := _bracos([cr[0], cr[1], cr[1]], [cl[0], cl[1], cl[1]], 0.0, 0.0, _ROLA, _ROLA)
	# 12: a direita sobe varrendo na diagonal e aponta para o alto (cotovelo quase reto), punho esquerdo na cintura
	var FIM := _bracos([_v(-0.58, 0.56, 0.5), _v(-0.5, 0.68, 0.53), _v(-0.46, 0.7, 0.55)],
		[fl[0], fl[1], _v(-0.55, -0.5, -0.2)], 0.0, 0.0, _APONTA, _PUNHO)
	var MID := _bracos(_balanco(0.0, 0.0, 0.0, -1.0), _balanco(0.0, 0.0, 0.0, 1.0), 15.0, 15.0, _ABERTA, _ABERTA)
	var Ak: Dictionary
	if t < 3.3:
		Ak = PO._mix(A0, Asw, smoothstep(0.0, 0.3, t))
		Ak = PO._mix(Ak, Aro, smoothstep(3.05, 3.3, t))
	elif t < 4.3:
		Ak = PO._mix(Aro, GL, smoothstep(4.05, 4.3, t))
	elif t < 4.8:
		# os braços varrem de um lado para o outro passando por baixo (pêndulo), sem parar no meio
		Ak = _passa(GL, MID, GR, smoothstep(4.38, 4.8, t))
	elif t < 5.3:
		Ak = _passa(GR, CR0, CR, smoothstep(4.96, 5.3, t))
	elif t < 5.5:
		Ak = CR
	elif t < 6.1:
		# sobe varrendo, chega na batida 12 (5,8 s), passa um pouco do ponto e assenta
		var k := (t - 5.5) / 0.6
		var kb := 1.0 + 2.2 * pow(k - 1.0, 3.0) + 1.2 * pow(k - 1.0, 2.0)
		Ak = PO._mix(CR, FIM, kb)
		Ak.rfg = PO._lerp_arr(_ROLA, _APONTA, smoothstep(0.15, 0.4, k))
	else:
		Ak = PO._mix(FIM, A0, smoothstep(6.1, LEN, t))
	# os braços giram junto com o peito
	var q := Quaternion(Vector3.UP, deg_to_rad(float(P.pyaw))) * Quaternion(Vector3.BACK, deg_to_rad(float(P.roll))) \
		* Quaternion(Vector3.UP, deg_to_rad(float(P.twist))) * Quaternion(Vector3.RIGHT, deg_to_rad(float(P.bend) - float(B.bend)))
	for k in ["ra", "rf", "rh", "la", "lf", "lh"]:
		P[k] = q * (Ak[k] as Vector3)
	P.rtw = Ak.rtw
	P.ltw = Ak.ltw
	P.rfg = Ak.rfg
	P.lfg = Ak.lfg

	# altura do quadril: o mais alto que as pernas alcançam (base larga e peso de lado descem o corpo)
	P.hip = lerpf(float(P.hip), _smin(float(P.hip), _quadril_max(P), 0.008), dz)
	return P
