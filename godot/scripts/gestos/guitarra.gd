## "Solo de Guitarra" (dança, guitarra holográfica, 6,0 s; 120 BPM: batidas em 0,7 / 1,2 / 1,7 ... 5,2 s):
## 0-0,36 s: as mãos vão para a posição de tocar, os joelhos dobram (0,22) e ele sai do chão na ponta dos pés
## 0,4-0,7 s: a guitarra materializa durante o pulo (voa ~11 cm abrindo as pernas, toca o chão em 0,62);
##   1ª palhetada forte em 0,7 s, agachando fundo até 0,8
## 0,7-2,7 s: base de rock: pernas abertas, joelhos dobrados, cabeça batendo em cada batida (embaixo logo depois
##   dela), palhetada com o antebraço (desce em cada colcheia e volta no meio, acento forte em cada batida);
##   mão esquerda desliza da casa 4 para a casa 8 (chega em 1,7) e volta (2,2); sobe para o solo em 2,55-2,72
## 2,7-4,2 s: solo agudo: mão esquerda nas casas 12-14, a guitarra gira até ~50° para cima (o braço dela sobe em
##   3,2 e 3,7), tronco e cabeça para trás pulsando nas batidas, trinado e vibrato na esquerda, palhetada
##   alternada miúda e rápida na direita (3,0-4,0)
## 4,2-5,2 s: final: a direita sai das cordas e dá o moinho (para baixo 4,3, para trás 4,42, no alto 4,52, na frente
##   4,6) e bate a palhetada forte em 4,7 s agachando; a mão sai para a direita e sobe com o chifrinho (5,0)
## 5,2-5,6 s: a guitarra some (5,2-5,54) e o braço direito desce; 5,5-6,0 s: fecha as pernas (pé direito 5,52-5,7,
##   esquerdo 5,72-5,89; cada pé sobe, passa por cima do lugar e desce reto) e volta à pose parada
## As mãos são postas na guitarra por IK (a guitarra segue o peito: as mesmas chaves de OBJ, calculadas aqui).
extends RefCounted

const PO = preload("res://scripts/poses.gd")
const CLIP := "Emote_Guitarra"
const LEN := 6.0
## mãos segurando objeto ([início, fim (s), "r"/"l"/"rl", "fixa"/"leva"]): no corpo feminino o ajuste dos braços
## (_clr_pega em scripts/poses.gd) mantém a pegada nessas horas
const PEGA := [[0.35, 5.3, "l", "fixa"], [0.35, 4.22, "r", "fixa"], [4.62, 4.88, "r", "fixa"]]
const ICONE := 5.1
const OBJ = preload("res://scripts/gestos/obj_guitarra.gd").OBJ   # dados do objeto em arquivo separado (a partida não carrega a animação)

const BATIDA := 0.5
const T1 := 0.7                 # primeira batida (cai do pulo com a palhetada)
const PALHETA := [0.45, 0.55, 0.7, 0.75, 0.75]        # segurando a palheta (polegar e indicador)
const CASA := [0.7, 0.85, 0.88, 0.9, 0.85]           # mão esquerda apertando as cordas
const CHIFRE := [0.75, 0.0, 0.98, 0.98, 0.0]          # chifrinho (indicador e mínimo esticados)

static func pose(u: float) -> Dictionary:
	var t := u * LEN
	var B := PO.idle_base()
	B["eyes"] = Vector2.ZERO
	B["rtw"] = 0.0
	B["ltw"] = 0.0
	var sh: float = PO._stand_hip
	# preparo do pulo: joelhos dobram, tronco vem um pouco à frente (a altura do quadril no pulo é calculada à parte)
	var PREP := B.duplicate()
	PREP.hip = sh - 0.026
	PREP.bend = 6.0
	PREP.head = -4.0
	PREP.eyes = Vector2(0, -4)
	# impulso: pernas esticam, sai na ponta dos pés
	var TKO := B.duplicate()
	TKO.hip = sh + 0.016
	TKO.bend = -3.0
	TKO.head = 5.0
	TKO.lheel = 28.0          # impulso na ponta dos pés (graus)
	TKO.rheel = 28.0
	# no ar: primeiro os pés sobem, depois abrem
	var AIR1 := TKO.duplicate()
	AIR1.bend = -5.0
	AIR1.head = 7.0
	AIR1.lfoot = Vector3(0.06, 0.0, 0.004)     # no voo a altura dos pés é calculada em pose() (y = 0 aqui)
	AIR1.rfoot = Vector3(-0.058, 0.0, 0.004)
	AIR1.lt = Vector3(0.25, -0.3, 0.9)
	AIR1.rt = Vector3(-0.25, -0.3, 0.9)
	AIR1.lheel = 32.0
	AIR1.rheel = 32.0
	var AIR2 := AIR1.duplicate()
	AIR2.lfoot = Vector3(0.095, 0.0, 0.0)
	AIR2.rfoot = Vector3(-0.095, 0.0, 0.012)
	AIR2.lt = Vector3(0.35, -0.25, 0.88)
	AIR2.rt = Vector3(-0.35, -0.25, 0.88)
	AIR2.bend = -2.0
	AIR2.head = 4.0
	AIR2.lheel = 20.0
	AIR2.rheel = 20.0
	# toca o chão com a ponta dos pés, pernas abertas
	var LAND := AIR2.duplicate()
	LAND.hip = sh - 0.004
	LAND.lfoot = Vector3(0.095, 0.0, 0.0)
	LAND.rfoot = Vector3(-0.095, 0.0, 0.012)
	LAND.lt = Vector3(0.36, 0, 0.88)
	LAND.rt = Vector3(-0.36, 0, 0.88)
	LAND.lheel = 14.0          # chega pela ponta do pé e o calcanhar desce
	LAND.rheel = 14.0
	LAND.bend = 3.0
	LAND.head = 0.0
	# amortece: agacha fundo com a 1ª palhetada
	var DOWN := LAND.duplicate()
	DOWN.hip = sh - 0.07
	DOWN.lheel = 0.0
	DOWN.rheel = 0.0
	DOWN.bend = 12.0
	DOWN.head = -10.0
	DOWN.twist = -4.0
	# base de rock: pernas abertas, joelhos dobrados, tronco um pouco à frente
	var BASE := DOWN.duplicate()
	BASE.hip = sh - 0.05
	BASE.bend = 7.0
	BASE.head = 0.0
	BASE.twist = -4.0
	# solo: tronco e cabeça para trás, joelhos à frente, peso na perna direita
	var SOLO := BASE.duplicate()
	SOLO.hip = sh - 0.06
	SOLO.bend = -16.0
	SOLO.twist = -2.0
	SOLO.neck = 5.0
	SOLO.head = 17.0
	SOLO.hx = -0.01
	SOLO.roll = 2.5
	SOLO.eyes = Vector2(0, 8)
	# moinho: sobe o corpo e gira o peito para a direita (o braço vai para trás e por cima)
	var MO1 := BASE.duplicate()
	MO1.hip = sh - 0.035
	MO1.bend = -2.0
	MO1.twist = -16.0
	MO1.head = 6.0
	MO1.eyes = Vector2(-8, 4)
	var MO2 := MO1.duplicate()
	MO2.hip = sh - 0.015
	MO2.bend = -9.0
	MO2.twist = -10.0
	MO2.head = 14.0
	MO2.eyes = Vector2(-6, 10)
	MO2.rheel = 6.0
	# palhetada forte: agacha fundo, peito gira de volta, cabeça bate; o braço segue para baixo e para fora
	var HIT := BASE.duplicate()
	HIT.hip = sh - 0.088
	HIT.bend = 15.0
	HIT.twist = 6.0
	HIT.head = -16.0
	HIT.neck = -4.0
	HIT.eyes = Vector2(0, -6)
	HIT.ra = Vector3(-0.45, -0.85, 0.25)
	HIT.rf = Vector3(-0.5, -0.55, 0.65)
	HIT.rh = Vector3(-0.45, -0.45, 0.75)
	HIT.rfg = PALHETA
	var HIT2 := HIT.duplicate()
	HIT2.hip = sh - 0.08
	HIT2.bend = 9.0
	HIT2.head = -6.0
	HIT2.ra = Vector3(-0.6, -0.6, 0.45)
	HIT2.rf = Vector3(-0.55, -0.2, 0.8)
	HIT2.rh = Vector3(-0.5, -0.1, 0.85)
	# pose final: peito aberto, queixo para cima, braço direito no alto com o chifrinho
	var FIM := BASE.duplicate()
	FIM.hip = sh - 0.06
	FIM.bend = -8.0
	FIM.twist = 4.0
	FIM.head = 12.0
	FIM.neck = 3.0
	FIM.eyes = Vector2(0, 3)
	FIM.ra = Vector3(-0.42, 0.9, 0.12)
	FIM.rf = Vector3(-0.2, 1.0, 0.1)
	FIM.rh = Vector3(-0.1, 1.0, 0.25)
	FIM.rtw = 60.0
	FIM.rfg = CHIFRE
	var FIM2 := FIM.duplicate()
	FIM2.hip = sh - 0.055
	FIM2.head = 10.0
	FIM2.bend = -6.0
	# fecha as pernas: o braço direito desce, o peso vai para a esquerda e o pé direito vem (sobe, passa por cima do
	# lugar e desce reto); o peso passa para a direita e o pé esquerdo vem do mesmo jeito (o peso é uma curva à parte)
	var ST1 := FIM2.duplicate()        # 5,52: braço embaixo, calcanhar direito sobe
	ST1.ra = B.ra
	ST1.rf = B.rf
	ST1.rh = B.rh
	ST1.rtw = 0.0
	ST1.rfg = B.rfg
	ST1.hip = sh - 0.035
	ST1.bend = -2.0
	ST1.head = 3.0
	ST1.neck = 0.0
	ST1.twist = 0.0
	ST1.rheel = 16.0
	var ST2 := ST1.duplicate()         # 5,58: pé direito no ar
	ST2.rfoot = Vector3(-0.088, 0.035, 0.012)
	ST2.rheel = 10.0
	ST2.hip = sh - 0.03
	var ST2b := ST2.duplicate()        # 5,64: em cima do lugar
	ST2b.rfoot = Vector3(-0.034, 0.03, -0.01)
	ST2b.rt = B.rt
	var ST3 := ST2b.duplicate()        # 5,7: apoia
	ST3.rfoot = B.rfoot
	ST3.rheel = 0.0
	ST3.lheel = 16.0
	ST3.hip = sh - 0.025
	var ST4 := ST3.duplicate()         # 5,77: pé esquerdo no ar
	ST4.lfoot = Vector3(0.09, 0.035, 0.0)
	ST4.lheel = 10.0
	var ST4b := ST4.duplicate()        # 5,83: em cima do lugar
	ST4b.lfoot = Vector3(0.036, 0.03, 0.014)
	ST4b.lt = B.lt
	ST4b.hip = sh - 0.02
	var ST5 := B.duplicate()           # 5,89: apoia e assenta
	ST5.hip = sh - 0.016
	var keys := [[0.0, B], [0.22, PREP], [0.36, TKO], [0.45, AIR1], [0.54, AIR2], [0.62, LAND], [0.8, DOWN],
		[1.05, BASE], [2.65, BASE], [3.0, SOLO], [3.95, SOLO], [4.25, MO1], [4.5, MO2], [4.72, HIT], [4.86, HIT2], [5.02, FIM],
		[5.27, FIM2], [5.52, ST1], [5.58, ST2], [5.64, ST2b], [5.7, ST3], [5.77, ST4], [5.83, ST4b], [5.89, ST5],
		[LEN, B]]
	var P := PO._seq_t(keys, t)
	# pulo: o quadril sobe acelerando, voa numa parábola e amortece na queda (sem parar no ar como as chaves)
	if t > 0.22 and t < 0.8:
		P.hip = _pulo(t, sh)
	# fechamento: o peso passa da esquerda para a direita e volta ao meio numa curva só
	if t > 5.27:
		P.hx = float(P.hx) + 0.014 * smoothstep(5.27, 5.5, t) - 0.026 * smoothstep(5.58, 5.8, t) + 0.012 * smoothstep(5.82, 5.98, t)
	# no voo os pés acompanham o quadril (os joelhos encolhem um pouco no meio) e batem no chão com velocidade
	if t > 0.36 and t < 0.62:
		var sv := (t - 0.36) / 0.26
		var lift := float(P.hip) - lerpf(sh + 0.016, sh - 0.004, sv) + 0.016 * sin(PI * sv)
		var lf0: Vector3 = P.lfoot
		var rf0: Vector3 = P.rfoot
		P.lfoot = Vector3(lf0.x, lift, lf0.z)
		P.rfoot = Vector3(rf0.x, lift, rf0.z)
	# cabeça e joelhos na batida (base de rock)
	var kb := _janela(t, 0.72, 0.85, 2.55, 2.75)
	if kb > 0.0:
		var b := _bate((t - T1) / BATIDA)
		P.head = float(P.head) - 20.0 * b * kb + 5.0 * (1.0 - b) * kb
		P.neck = float(P.neck) - 4.0 * b * kb
		P.hip = float(P.hip) - 0.008 * b * kb
		P.bend = float(P.bend) + 2.0 * b * kb
	# solo: em cada batida inclina mais para trás e os joelhos dobram; o tronco balança e a cabeça rola de lado
	var ks := _janela(t, 2.9, 3.1, 3.9, 4.1)
	if ks > 0.0:
		var pu := 0.5 + 0.5 * cos(TAU * (t - T1 - 0.05) / BATIDA)
		P.bend = float(P.bend) - 5.0 * pu * ks
		P.hip = float(P.hip) - 0.008 * pu * ks
		P.head = float(P.head) + 4.0 * pu * ks
		P.hx = float(P.hx) + 0.008 * sin(TAU * (t - 3.0) / 1.0) * ks
		P.roll = float(P.roll) - 1.5 * sin(TAU * (t - 3.0) / 1.0) * ks
		P.hyaw = float(P.hyaw) + 9.0 * sin(TAU * (t - 3.0) / 1.0) * ks
	# moinho: o braço direito esticado dá a volta (para baixo, para trás, por cima e para a frente)
	var km := _janela(t, 4.18, 4.27, 4.6, 4.68)
	if km > 0.0:
		var d := _moinho(_th_moinho(t))
		P.ra = (P.ra as Vector3).normalized().lerp(d, km)
		P.rf = (P.rf as Vector3).normalized().lerp(d, km)
		P.rh = (P.rh as Vector3).normalized().lerp(d, km)
		P.rfg = PO._lerp_arr(P.rfg, PALHETA, km)
	P = PO._alive(P, t)
	_bracos(P, t)
	return P

## altura do quadril no pulo (fração da altura): impulso (0,22-0,36), voo (0,36-0,62) e amortecida (0,62-0,8)
static func _pulo(t: float, sh: float) -> float:
	var g := 9.8 / (PO._H * PO._unit if PO._fem else 1.71)    # gravidade em frações da altura do corpo
	var h0 := sh + 0.016
	var h1 := sh - 0.004
	var T := 0.26
	var v0 := (h1 - h0) / T + g * T * 0.5
	if t < 0.36:
		return _herm(t, 0.22, 0.36, sh - 0.026, h0, 0.0, v0)
	if t < 0.62:
		var tau := t - 0.36
		return h0 + v0 * tau - 0.5 * g * tau * tau
	return _herm(t, 0.62, 0.8, h1, sh - 0.07, v0 - g * T, 0.0)

## curva de Hermite entre (ta, a) e (tb, b) com velocidades va e vb (por segundo)
static func _herm(t: float, ta: float, tb: float, a: float, b: float, va: float, vb: float) -> float:
	var d := tb - ta
	var k := clampf((t - ta) / d, 0.0, 1.0)
	var k2 := k * k
	var k3 := k2 * k
	return (2.0 * k3 - 3.0 * k2 + 1.0) * a + (k3 - 2.0 * k2 + k) * va * d + (-2.0 * k3 + 3.0 * k2) * b + (k3 - k2) * vb * d

## ângulo do moinho (graus) no tempo t: 0 = braço para baixo, 90 = para trás, 180 = para cima, 270 = para a frente
static func _th_moinho(t: float) -> float:
	var K := [[4.1, -60.0], [4.2, -30.0], [4.3, 5.0], [4.42, 95.0], [4.52, 185.0], [4.6, 255.0], [4.68, 300.0], [4.8, 330.0]]
	for i in K.size() - 1:
		if t <= float(K[i + 1][0]) or i == K.size() - 2:
			var a0: Array = K[maxi(i - 1, 0)]
			var a1: Array = K[i]
			var a2: Array = K[i + 1]
			var a3: Array = K[mini(i + 2, K.size() - 1)]
			var k := clampf((t - float(a1[0])) / (float(a2[0]) - float(a1[0])), 0.0, 1.0)
			# Catmull-Rom (passa por todos os pontos, sem parar em cada um)
			var m1 := (float(a2[1]) - float(a0[1])) / maxf(0.001, float(a2[0]) - float(a0[0])) * (float(a2[0]) - float(a1[0]))
			var m2 := (float(a3[1]) - float(a1[1])) / maxf(0.001, float(a3[0]) - float(a1[0])) * (float(a2[0]) - float(a1[0]))
			var k2 := k * k
			var k3 := k2 * k
			return (2.0 * k3 - 3.0 * k2 + 1.0) * float(a1[1]) + (k3 - 2.0 * k2 + k) * m1 + (-2.0 * k3 + 3.0 * k2) * float(a2[1]) + (k3 - k2) * m2
	return 0.0

## direção do braço direito esticado no moinho (cone aberto para a direita do personagem)
static func _moinho(th: float) -> Vector3:
	var a := deg_to_rad(th)
	return Vector3(-0.42, -cos(a), -sin(a)).normalized()

## palhetada: deslocamento da palheta (espaço da guitarra, m: x = para o braço, y = acima do meio das cordas,
## z = para fora da guitarra) e giro do punho (graus) em w
static func _palheta(t: float) -> Vector4:
	# a mão sobe enquanto a guitarra aparece e desce com tudo na 1ª batida
	var s := 0.05 * (smoothstep(0.3, 0.6, t) - smoothstep(0.6, 0.72, t))
	var fl := -10.0 * (smoothstep(0.3, 0.6, t) - smoothstep(0.62, 0.74, t))
	# base: colcheias (desce em cada colcheia, sobe entre elas), mais forte perto de cada batida; embaixo só passa
	# um pouco das cordas (o antebraço fica apoiado na borda do corpo)
	var w8 := _janela(t, 0.62, 0.72, 2.6, 2.74)
	if w8 > 0.0:
		var ph := TAU * (t - T1) / 0.25
		var ac := 0.5 + 0.5 * cos(TAU * (t - T1) / BATIDA)
		var am := 0.024 + 0.012 * ac
		s += (0.008 - am * sin(ph)) * w8
		fl += (9.0 + 5.0 * ac) * sin(ph - 0.3) * w8
	# solo: palhetada alternada miúda e rápida (8 idas e voltas por segundo)
	var ws := _janela(t, 2.8, 2.95, 3.95, 4.08)
	if ws > 0.0:
		s += 0.009 * sin(TAU * 8.0 * t) * ws
		fl += 4.0 * sin(TAU * 8.0 * t - 0.3) * ws
	var x := 0.0
	var z := 0.0
	# antes do moinho a mão sai das cordas para a direita e para fora
	var wm := _janela(t, 4.08, 4.22, 4.5, 4.58)
	if wm > 0.0:
		s = lerpf(s, -0.05, wm)
		x = -0.2 * wm
		z = 0.12 * wm
	# palhetada forte do final (em 4,7 s): de bem acima das cordas até logo abaixo delas, e a mão sai para a direita
	# e para a frente (a guitarra fica tocando)
	var wf := _janela(t, 4.5, 4.58, 4.9, 4.98)
	if wf > 0.0:
		var bt := smoothstep(4.64, 4.74, t)
		var sai := smoothstep(4.72, 4.88, t)
		s = lerpf(s, 0.11 - 0.17 * bt - 0.05 * sai, wf)
		fl = lerpf(fl, -16.0 + 34.0 * bt, wf)
		x = lerpf(x, -0.26 * sai, wf)
		z = lerpf(z, 0.03 * bt + 0.1 * sai, wf)
	return Vector4(x, s, z, fl)

## mão esquerda: onde as pontas dos dedos apertam no braço (x da guitarra, m) no tempo t
static func _casa(t: float) -> float:
	var c := 0.445
	c = lerpf(c, 0.35, smoothstep(1.6, 1.7, t))
	c = lerpf(c, 0.445, smoothstep(2.1, 2.2, t))
	c = lerpf(c, 0.235, smoothstep(2.55, 2.72, t))
	c = lerpf(c, 0.40, smoothstep(4.02, 4.3, t))
	return c

## 0 fora da janela, 1 dentro (sobe de a até b, desce de c até d)
static func _janela(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t))

## cabeça batendo: 1 = embaixo (logo depois da batida), 0 = em cima; ps = batidas desde a 1ª
static func _bate(ps: float) -> float:
	var q := fposmod(ps - 0.05, 1.0)
	if q < 0.7:
		return 0.5 + 0.5 * cos(PI * q / 0.7)
	return 0.5 - 0.5 * cos(PI * (q - 0.7) / 0.3)

## guitarra no espaço da âncora "peito" (metros) no tempo t: igual a scripts/gesto_obj.gd
static func _guit(t: float) -> Transform3D:
	var K: Array = OBJ.chaves
	var i := 0
	while i < K.size() - 1 and t > float(K[i + 1][0]):
		i += 1
	var a: Array = K[i]
	var b: Array = K[mini(i + 1, K.size() - 1)]
	var k := 0.0
	if float(b[0]) > float(a[0]):
		k = clampf((t - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
		if b.size() < 5 or String(b[4]) != "lin":
			k = smoothstep(0.0, 1.0, k)
	var p: Vector3 = (a[2] as Vector3).lerp(b[2], k)
	var r: Vector3 = (a[3] as Vector3).lerp(b[3], k)
	return Transform3D(Basis.from_euler(r * (PI / 180.0)), p)

## âncora "peito" no esqueleto que está sendo montado (unidades do esqueleto)
static func _peito(D) -> Transform3D:
	var x: Vector3 = ((D.wpos["LeftArm"] as Vector3) - (D.wpos["RightArm"] as Vector3)).normalized()
	var up: Vector3 = (D.wpos["Neck"] as Vector3) - (D.wpos["Spine"] as Vector3)
	var y := (up - x * up.dot(x)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), D.wpos["Spine2"])

## braço de 2 ossos: direções do braço e do antebraço para o punho chegar no alvo (cotovelo para o lado do polo)
static func _ik(D, s: String, alvo: Vector3, polo: Vector3) -> Array:
	var S: Vector3 = D.wpos[s + "Arm"]
	var E0: Vector3 = D.wpos[s + "ForeArm"]
	var L1 := (E0 - S).length()
	var L2 := ((D.wpos[s + "Hand"] as Vector3) - E0).length()
	var v := alvo - S
	var d := clampf(v.length(), absf(L1 - L2) + 0.001, L1 + L2 - 0.001)
	var vn := v.normalized()
	var p := (polo - vn * polo.dot(vn)).normalized()
	var a := (L1 * L1 + d * d - L2 * L2) / (2.0 * d)
	var h := sqrt(maxf(0.0, L1 * L1 - a * a))
	var E := S + vn * a + p * h
	return [(E - S).normalized(), (S + vn * d - E).normalized()]

## giro da palma (graus, convenção de rtw/ltw) que falta para a palma olhar para "nd" (medido no esqueleto)
static func _giro(D, s: String, nd: Vector3) -> float:
	var w: Vector3 = D.wpos[s + "Hand"]
	var h: Vector3 = ((D.wpos[s + "HandMiddle1"] as Vector3) - w).normalized()
	var n: Vector3 = ((D.wpos[s + "HandIndex1"] as Vector3) - w).cross((D.wpos[s + "HandPinky1"] as Vector3) - w).normalized()
	if s == "Left":
		n = -n
	var a := (n - h * n.dot(h)).normalized()
	var b := (nd - h * nd.dot(h)).normalized()
	var ang := rad_to_deg(atan2(h.dot(a.cross(b)), a.dot(b)))
	return ang if s == "Right" else -ang

## ponta do dedo (estendida a partir da última junta), no esqueleto
static func _ponta(D, s: String, fg: String) -> Vector3:
	var b2: Vector3 = D.wpos[s + "Hand" + fg + "2"]
	var b3: Vector3 = D.wpos[s + "Hand" + fg + "3"]
	return b3 + (b3 - b2) * 0.85

## ponto de contato: esquerda = pontas do indicador, médio e anelar (na escala); direita = a palheta (entre o
## polegar e a última junta do indicador)
static func _contato(D, s: String) -> Vector3:
	if s == "Left":
		return (_ponta(D, s, "Index") + _ponta(D, s, "Middle") + _ponta(D, s, "Ring")) / 3.0
	return (_ponta(D, s, "Thumb") + (D.wpos[s + "HandIndex3"] as Vector3)) * 0.5

static var dbg := false

## braços: as mãos vão para a guitarra (IK no esqueleto que está sendo montado) misturando com as poses livres.
## Cada mão tem um ponto de contato (espaço da guitarra, metros), a direção da mão e para onde a palma olha; o punho
## é corrigido medindo onde o contato caiu, e o giro da palma é medido e corrigido também.
static func _bracos(P: Dictionary, t: float) -> void:
	var D = PO._D
	if D == null or not D.wpos.has("LeftArm"):
		return
	# peso do IK: esquerda segura o braço da guitarra, direita fica nas cordas (sai no moinho e no fim)
	var wl := smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(5.3, 5.62, t))
	var wr := smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(4.2, 4.32, t)) + smoothstep(4.58, 4.67, t) * (1.0 - smoothstep(4.84, 4.96, t))
	if wl <= 0.0 and wr <= 0.0:
		return
	PO._apply(P)
	var A := _peito(D)
	var U: float = PO._unit
	var G := _guit(t)
	var gb: Basis = A.basis * G.basis
	var gi: Basis = gb.inverse()
	var go: Vector3 = A.origin + A.basis * (G.origin / U)
	var yqi := Quaternion(Vector3.UP, -deg_to_rad(float(P.sway)))
	var Q := P.duplicate()
	# ---- alvos (espaço da guitarra) ----
	# esquerda: pontas dos dedos na casa; no solo, vibrato (a corda vai e volta no braço)
	var vib := 0.006 * sin(TAU * 6.0 * t) * _janela(t, 2.85, 3.0, 4.0, 4.1)
	var cl := Vector3(_casa(t), vib, 0.031)
	var hl := Vector3(0.12, 0.6, 0.79)
	var nl := Vector3(0.0, 0.8, -0.6)
	var polol := Vector3(0.3, -1.0, -0.2)
	# direita: a palheta passa pelas cordas (perto do corpo) e o punho gira junto
	var pa := _palheta(t)
	var so := _janela(t, 2.7, 3.05, 3.95, 4.3)          # no solo a guitarra gira: a mão gira ao contrário
	var cr := Vector3(lerpf(-0.02, -0.005, so) + pa.x, pa.y, 0.042 + pa.z)
	var gm := Basis(Vector3.BACK, deg_to_rad(-18.0 * so)) * Basis(Vector3.RIGHT, deg_to_rad(pa.w))
	var hr := (gm * Vector3(0.25, -0.95, 0.15)).normalized()
	var nr := gm * Vector3(0.1, -0.1, -1.0)
	var polor := Vector3(-0.7, -0.1, -0.8)
	# chute do punho e correção pelo contato medido
	var pl := cl + Vector3(-0.01, -0.12, -0.04)
	var pr := cr + Vector3(-0.01, 0.1, 0.05)
	var res := ""
	for it in 3:
		var rL := _ik(D, "Left", go + gb * (pl / U), A.basis * polol)
		Q.la = yqi * (rL[0] as Vector3)
		Q.lf = yqi * (rL[1] as Vector3)
		Q.lh = yqi * (gb * hl).normalized()
		Q.lfg = CASA
		var rR := _ik(D, "Right", go + gb * (pr / U), A.basis * polor)
		Q.ra = yqi * (rR[0] as Vector3)
		Q.rf = yqi * (rR[1] as Vector3)
		Q.rh = yqi * (gb * hr).normalized()
		Q.rfg = PALHETA
		if it == 0:
			Q.ltw = 0.0
			Q.rtw = 0.0
		PO._apply(Q)
		Q.ltw = float(Q.ltw) + _giro(D, "Left", gb * nl)
		Q.rtw = float(Q.rtw) + _giro(D, "Right", gb * nr)
		if it == 2:
			break
		PO._apply(Q)
		var eL: Vector3 = cl - gi * (_contato(D, "Left") - go) * U
		var eR: Vector3 = cr - gi * (_contato(D, "Right") - go) * U
		pl += eL
		pr += eR
		res += " eL=%.4f eR=%.4f" % [eL.length(), eR.length()]
	if dbg:
		print("DBG t=%.2f ltw=%.1f rtw=%.1f res:%s" % [t, float(Q.ltw), float(Q.rtw), res])
	for k in ["la", "lf", "lh"]:
		P[k] = (P[k] as Vector3).normalized().lerp(Q[k], wl)
	for k in ["ra", "rf", "rh"]:
		P[k] = (P[k] as Vector3).normalized().lerp(Q[k], wr)
	P.ltw = lerpf(float(P.ltw), float(Q.ltw), wl)
	P.rtw = lerpf(float(P.rtw), float(Q.rtw), wr)
	# solo: dedos da esquerda tremendo (anelar e mínimo martelam alternados, o médio acompanha)
	var tr := _janela(t, 2.9, 3.05, 3.95, 4.05)
	if tr > 0.0:
		var f1 := 0.5 + 0.5 * sin(TAU * 8.0 * t)
		var f2 := 0.5 + 0.5 * sin(TAU * 8.0 * t + PI)
		Q.lfg = [CASA[0], CASA[1], CASA[2] - 0.2 * f2 * tr, CASA[3] - 0.45 * f1 * tr, CASA[4] - 0.5 * f2 * tr]
	P.lfg = PO._lerp_arr(P.lfg, Q.lfg, wl)
	P.rfg = PO._lerp_arr(P.rfg, Q.rfg, wr)
