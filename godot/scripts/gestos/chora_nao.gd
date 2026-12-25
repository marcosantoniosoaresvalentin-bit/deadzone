## "Chora Não" (provocação, 4,6 s): deboche de choro falso
## 0-0,1 s: puxa o ar (peito sobe, queixo levanta) e as mãos começam a fechar
## 0,1-0,4 s: os punhos sobem pela frente do peito e encostam nos olhos (0,33 s); cabeça baixa, joelhos dobram
## 0,4-2,2 s: "chora" esfregando os olhos com os punhos (giros alternados); soluços (tranco para cima e o corpo desaba,
##   ombros e joelhos) em 0,46 0,58 0,7 e 1,6 1,71 1,82 1,93 s; "buáá" com a cabeça para cima (0,82-1,05 e 1,95 s);
##   tronco e cabeça balançam; birra (1,05-1,6 s): peso na perna esquerda, joelho direito sobe e o pé bate em 1,36 s
## 2,2-2,5 s: para de repente: as mãos saltam do rosto (2,2-2,3 s) e ficam abertas ao lado da cara ("surpresa!")
## 2,5-4,1 s: aponta o inimigo com o braço direito esticado (cutucadas 2,6 e 2,8 s) e ri da cara dele: tronco para trás,
##   cabeça para cima, mão esquerda na barriga (2,74 s), "rá-rá-rá" sacudindo (5 por segundo) em duas levas:
##   2,6-3,35 s e 3,4-4,05 s (a 2ª começa jogando a cabeça para trás)
## 4,1-4,6 s: o braço que apontava desce pela frente, a mão sai da barriga e volta tudo à pose parada
extends RefCounted

const PO = preload("res://scripts/poses.gd")
const CLIP := "Emote_ChoraNao"
const LEN := 4.6
const ICONE := 1.28

const _PUNHO := [0.8, 1.5, 1.55, 1.55, 1.55]         # punho bem fechado (encosta no olho)
const _APONTA := [0.6, 0.0, 1.2, 1.25, 1.25]          # indicador esticado, os outros fechados
const _ABERTA := [0.05, 0.0, 0.0, 0.03, 0.06]         # mãos abertas, dedos esticados ("surpresa!")
const _BARRIGA := [0.2, 0.12, 0.15, 0.2, 0.25]        # mão espalmada na barriga
const _SOLUCOS := [[0.46, 1.0], [0.58, 0.8], [0.7, 1.0], [1.6, 0.9], [1.71, 0.8], [1.82, 1.0], [1.93, 0.9]]   # [tempo, força]

static var _ref := {}

static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func pose(u: float) -> Dictionary:
	var t := u * LEN
	var B := PO.idle_base()
	B["eyes"] = Vector2.ZERO
	B["rtw"] = 0.0
	B["ltw"] = 0.0
	# puxa o ar antes do "buá": peito sobe, queixo levanta, cotovelos começam a dobrar, mãos fechando
	var A := B.duplicate()
	A.bend = -5.0
	A.neck = 1.0
	A.head = 4.0
	A.hip = PO._stand_hip - 0.002
	A.eyes = Vector2(0, 3)
	A.ra = _v(-0.2, -1, 0.02); A.rf = _v(-0.1, -0.85, 0.5); A.rh = _v(-0.05, -0.8, 0.6)
	A.la = _v(0.2, -1, 0.02); A.lf = _v(0.1, -0.85, 0.5); A.lh = _v(0.05, -0.8, 0.6)
	A.rfg = [0.5, 0.7, 0.75, 0.8, 0.85]
	A.lfg = [0.5, 0.7, 0.75, 0.8, 0.85]
	# punhos subindo pela frente do peito (o caminho até os olhos vem de frente, longe do corpo)
	var M := A.duplicate()
	M.bend = 1.0
	M.neck = -1.0
	M.head = -2.0
	M.hip = PO._stand_hip - 0.01
	M.eyes = Vector2(0, -4)
	M.ra = _v(-0.25, -0.75, 0.6); M.rf = _v(0.35, 0.6, 0.7); M.rh = _v(0.2, 0.9, 0.3)
	M.la = _v(0.25, -0.75, 0.6); M.lf = _v(-0.35, 0.6, 0.7); M.lh = _v(-0.2, 0.9, 0.3)
	M.rtw = 40.0
	M.ltw = 40.0
	M.rfg = _PUNHO
	M.lfg = _PUNHO
	# chorando: corcunda, cabeça baixa, joelhos dobrados; os braços daqui são só o começo (o IK leva os punhos aos olhos)
	var C := B.duplicate()
	C.bend = 4.0
	C.neck = -3.0
	C.head = -6.0
	C.hip = PO._stand_hip - 0.014
	C.eyes = Vector2(0, -10)
	C.ra = _v(0.1, 0.08, 1); C.rf = _v(0.54, 0.71, -0.45); C.rh = _v(0.1, 1, -0.08); C.rtw = 41.0
	C.la = _v(-0.1, 0.08, 1); C.lf = _v(-0.54, 0.71, -0.45); C.lh = _v(-0.1, 1, -0.08); C.ltw = 41.0
	C.rfg = _PUNHO
	C.lfg = _PUNHO
	# "surpresa!": as mãos saltam do rosto e abrem ao lado da cara, corpo reto, olhando o inimigo
	var S1 := B.duplicate()
	S1.bend = -5.0
	S1.neck = 1.0
	S1.head = 3.0
	S1.hip = PO._stand_hip - 0.004
	S1.ra = _v(-0.15, 0.13, 1); S1.rf = _v(0.45, 0.53, -0.72); S1.rh = _v(-0.15, 1, 0); S1.rtw = -114.0
	S1.la = _v(0.15, 0.13, 1); S1.lf = _v(-0.45, 0.53, -0.72); S1.lh = _v(0.15, 1, 0); S1.ltw = -114.0
	S1.rfg = _ABERTA
	S1.lfg = _ABERTA
	var S2 := S1.duplicate()
	S2.bend = -4.0
	S2.head = 2.0
	# aponta e ri: braço direito esticado para o inimigo, tronco para trás, cabeça para cima, mão esquerda na barriga
	var R1 := B.duplicate()
	R1.bend = -10.0
	R1.neck = 3.0
	R1.head = 8.0
	R1.twist = 8.0
	R1.hip = PO._stand_hip - 0.012
	R1.eyes = Vector2(0, -5)
	R1.ra = _v(0.03, 0.04, 1); R1.rf = _v(0.08, 0.14, 1); R1.rh = _v(0.08, 0.08, 1); R1.rtw = 0.0
	R1.rfg = _APONTA
	R1.la = _v(0.09, -0.81, 0.58); R1.lf = _v(-0.76, -0.09, 0.64); R1.lh = _v(-0.98, -0.1, 0.19); R1.ltw = -29.0
	R1.lfg = _BARRIGA
	var R2 := R1.duplicate()
	R2.bend = -22.0
	R2.neck = 5.0
	R2.head = 10.0
	R2.twist = 10.0
	R2.eyes = Vector2(0, -9)
	R2.ra = _v(0.0, -0.06, 1); R2.rf = _v(0.07, 0.05, 1); R2.rh = _v(0.06, 0.03, 1)
	var R3 := R2.duplicate()
	R3.bend = -13.0
	R3.neck = 3.0
	R3.head = 6.0
	R3.twist = 5.0
	R3.eyes = Vector2(0, -5)
	R3.ra = _v(0.0, -0.16, 1); R3.rf = _v(0.06, -0.04, 1); R3.rh = _v(0.05, -0.06, 1)
	# soltando: o braço que apontava desce pela frente, a mão da barriga sai para a frente e desce por fora
	var R4 := PO._mix(R3, B, 0.5)
	R4.ra = _v(-0.1, -0.75, 0.6); R4.rf = _v(-0.02, -0.6, 0.8); R4.rh = _v(0.0, -0.6, 0.8)
	R4.la = _v(0.2, -0.95, 0.25); R4.lf = _v(0.1, -0.8, 0.6); R4.lh = _v(0.05, -0.8, 0.6)
	R4.ltw = 0.0
	R4.rtw = 0.0
	var keys := [[0.0, B], [0.1, A], [0.24, M], [0.4, C], [2.2, C], [2.3, S1], [2.5, S2], [2.62, R1], [2.78, R2], [4.1, R3], [4.32, R4], [LEN, B]]
	var P := PO._seq_t(keys, t)
	# respiração e peso por cima de tudo; somem nas pontas para começar e terminar na pose parada
	var fa := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(4.15, LEN, t))
	if fa > 0.0:
		P = PO._mix(P, PO._alive(P.duplicate(), t), fa)
	# ---- choro (0,4-2,2 s): soluços ("hã-hã-hã" 0,46-0,7 e 1,6-1,93), "buáá" com a cabeça para cima (0,82-1,05 e
	# 1,95-2,2, cortado de repente), balanço do tronco e da cabeça ----
	var ec := smoothstep(0.3, 0.5, t) * (1.0 - smoothstep(2.18, 2.22, t))
	var sob := _soluco(t) * ec
	var sd := 1.0
	for p in _SOLUCOS:
		if t >= float(p[0]):
			sd = -sd
	var sob2 := _soluco(t - 0.09) * ec               # depois do tranco, o corpo "desaba" (joelhos dobram)
	P.bend = float(P.bend) - 4.5 * sob + 2.0 * sob2
	P.head = float(P.head) + 4.0 * sob - 1.5 * sob2
	P.hip = float(P.hip) + 0.009 * sob - 0.013 * sob2
	P.roll = float(P.roll) + 1.5 * sd * sob
	var bua := smoothstep(0.8, 0.9, t) * (1.0 - smoothstep(0.98, 1.1, t)) + smoothstep(1.95, 2.1, t) * ec
	P.head = float(P.head) + 10.0 * bua
	P.neck = float(P.neck) + 4.0 * bua
	P.bend = float(P.bend) - 4.0 * bua
	P.hip = float(P.hip) + 0.008 * bua
	var pe := smoothstep(1.05, 1.2, t) * (1.0 - smoothstep(1.4, 1.62, t))
	var bw := sin(TAU * (t - 0.4) / 1.15) * ec * (1.0 - 0.7 * pe)
	P.twist = float(P.twist) + 8.0 * bw
	P.roll = float(P.roll) + 3.0 * bw
	P.hx = float(P.hx) - 0.006 * bw
	P.hyaw = float(P.hyaw) + 9.0 * sin(TAU * (t - 0.4) / 1.15 + 0.9) * ec
	# ---- birra (1,05-1,6 s): peso na perna esquerda, joelho direito sobe e o pé bate no chão em 1,36 s ----
	var up := 0.0
	if t > 1.16 and t < 1.36:
		up = smoothstep(1.16, 1.29, t) if t < 1.29 else 1.0 - pow((t - 1.29) / 0.07, 2.0)
	var bate := _pulso(t - 1.36, 0.04)
	P.hx = float(P.hx) + 0.016 * pe
	P.roll = float(P.roll) - 1.5 * pe
	P.rfoot = (P.rfoot as Vector3) + _v(0.0, 0.075 * up, 0.012 * up * up)
	P.rheel = float(P.rheel) + 18.0 * up
	P.hip = float(P.hip) + 0.008 * up - 0.02 * bate
	P.bend = float(P.bend) - 3.0 * up + 5.0 * bate
	P.head = float(P.head) + 3.0 * up - 5.0 * bate
	# ---- risada (2,6-4,05 s): "rá-rá-rá" sacudindo ombros, cabeça e joelhos; a 2ª leva joga a cabeça para trás ----
	var lw := smoothstep(2.58, 2.68, t) * (1.0 - smoothstep(3.3, 3.42, t)) + smoothstep(3.38, 3.48, t) * (1.0 - smoothstep(3.95, 4.08, t))
	var ha := (0.5 - 0.5 * cos(TAU * 5.0 * (t - 2.6))) * lw
	var hb := _pulso(t - 3.4, 0.09)
	P.bend = float(P.bend) + 4.0 * ha - 5.0 * hb
	P.head = float(P.head) - 4.0 * ha + 6.0 * hb
	P.neck = float(P.neck) + 2.0 * hb
	P.hip = float(P.hip) - 0.009 * ha
	P.twist = float(P.twist) + 2.0 * sin(TAU * 2.5 * (t - 2.6)) * lw
	P.twist = float(P.twist) + 4.0 * (_pulso(t - 2.6, 0.05) + _pulso(t - 2.8, 0.05))
	# ---- mãos por IK ----
	if PO._D != null and t > 0.22 and t < 4.42:
		_maos(P, t, sob)
	return P

## pulso: sobe rápido (em "a" segundos) e assenta devagar (x = tempo desde o começo)
static func _pulso(x: float, a: float) -> float:
	if x <= 0.0 or x > 12.0 * a:
		return 0.0
	var k := x / a
	return k * exp(1.0 - k)

## soluços somados
static func _soluco(t: float) -> float:
	var s := 0.0
	for p in _SOLUCOS:
		s += float(p[1]) * _pulso(t - float(p[0]), 0.05)
	return s

## referência (em pé olhando à frente): giro e posição da cabeça e do começo da coluna, por esqueleto
static func _referencia() -> Array:
	var D = PO._D
	var id: int = D.get_instance_id()
	if not _ref.has(id):
		PO._apply(PO.stand())
		_ref[id] = [D.wrot["Head"], D.wpos["Head"], D.wrot["Spine"], D.wpos["Spine"]]
	return _ref[id]

static func _ik2(S: Vector3, w: Vector3, L1: float, L2: float, polo: Vector3) -> Array:
	var v := w - S
	var d := clampf(v.length(), absf(L1 - L2) + 0.001, L1 + L2 - 0.001)
	var vn := v.normalized()
	var p := (polo - vn * polo.dot(vn)).normalized()
	var a := (L1 * L1 + d * d - L2 * L2) / (2.0 * d)
	var h := sqrt(maxf(0.0, L1 * L1 - a * a))
	var E := S + vn * a + p * h
	return [(E - S).normalized(), (S + vn * d - E).normalized()]

static func _palma(D, s: String) -> Vector3:
	var across: Vector3 = (D.wpos[s + "HandIndex1"] as Vector3) - (D.wpos[s + "HandPinky1"] as Vector3)
	var along: Vector3 = (D.wpos[s + "HandMiddle1"] as Vector3) - (D.wpos[s + "Hand"] as Vector3)
	return across.cross(along).normalized() * (-1.0 if s == "Left" else 1.0)

## ângulo (rad) de a até b girando em volta de "ax"
static func _ang(a: Vector3, b: Vector3, ax: Vector3) -> float:
	var a2 := (a - ax * a.dot(ax)).normalized()
	var b2 := (b - ax * b.dot(ax)).normalized()
	return atan2(ax.dot(a2.cross(b2)), a2.dot(b2))

## base da mão: eixo (punho -> dedos), palma, lado
static func _base_mao(D, s: String) -> Array:
	var ha: Vector3 = ((D.wpos[s + "HandMiddle1"] as Vector3) - (D.wpos[s + "Hand"] as Vector3)).normalized()
	var pn := _palma(D, s)
	pn = (pn - ha * pn.dot(ha)).normalized()
	return [ha, pn, ha.cross(pn)]

## ponto da mão que encosta: 0 = frente dos dedos do punho fechado (falanges do meio do médio e do anelar, na pele);
## 1 = meio da palma (na pele)
static func _pt(D, s: String, tipo: int) -> Vector3:
	if tipo == 1:
		var c: Vector3 = ((D.wpos[s + "Hand"] as Vector3) + (D.wpos[s + "HandMiddle1"] as Vector3)) * 0.5
		return c + _palma(D, s) * (0.012 / PO._unit)
	var m: Vector3 = ((D.wpos[s + "HandMiddle2"] as Vector3) + (D.wpos[s + "HandMiddle3"] as Vector3)
		+ (D.wpos[s + "HandRing2"] as Vector3) + (D.wpos[s + "HandRing3"] as Vector3)) * 0.25
	return m + _palma(D, s) * (0.009 / PO._unit)

## alvo de uma mão no espaço do rosto: [alvo, direção da mão, palma, polo, tipo do ponto]
## o: (para fora, cima, frente) em metros a partir do olho; h, p: mão e palma (para dentro, cima, frente);
## e: para onde o cotovelo aponta (para fora, cima, frente)
static func _no_rosto(D, s: String, F: Array, o: Vector3, h: Vector3, p: Vector3, e: Vector3, tipo: int, giro: float) -> Array:
	var sd := 1.0 if s == "Left" else -1.0
	var f: Vector3 = F[0]
	var cima: Vector3 = F[1]
	var lx: Vector3 = F[2]
	var g := Quaternion(f, deg_to_rad(giro) * -sd)
	var eye: Vector3 = D.wpos["Bip01_REye" if s == "Right" else "Bip01_LEye"]
	var alvo := eye + (lx * sd * o.x + cima * o.y + f * o.z) / PO._unit
	return [alvo, g * (lx * -sd * h.x + cima * h.y + f * h.z).normalized(), g * (lx * -sd * p.x + cima * p.y + f * p.z).normalized(),
		lx * sd * e.x + cima * e.y + f * e.z, tipo]

## mãos por IK (t em segundos, sob = soluço). Mão direita: punho no olho (0,22-2,2 s) -> mão aberta ao lado da cara
## (2,2-2,5 s) -> solta para a pose de apontar (2,5-2,62 s). Mão esquerda: igual até 2,5 s, depois vai em arco para a
## barriga (2,5-2,74 s), fica lá na risada e solta para a pose parada (4,05-4,35 s). Os alvos seguem o rosto ou a
## coluna. Três passadas de cinemática: a 1ª dá o rosto e a coluna e já põe o braço com a palma certa (o caminho
## punho -> ponto de contato é medido na base da mão), as outras acertam o giro da palma e a posição final.
static func _maos(P: Dictionary, t: float, sob: float) -> void:
	var D = PO._D
	var R := _referencia()
	var un: float = PO._unit
	var yi := Quaternion(Vector3.UP, deg_to_rad(float(P.sway))).inverse()
	var B0 := {}
	for k in ["ra", "rf", "rh", "rtw", "la", "lf", "lh", "ltw"]:
		B0[k] = P[k]
	PO._apply(P)
	var q: Quaternion = (D.wrot["Head"] as Quaternion) * (R[0] as Quaternion).inverse()
	var F := [q * Vector3.BACK, q * Vector3.UP, q * Vector3.RIGHT]
	var qs: Quaternion = (D.wrot["Spine"] as Quaternion) * (R[2] as Quaternion).inverse()
	var rub := TAU * 2.4 * (t - 0.4)
	var er := smoothstep(0.42, 0.55, t) * (1.0 - smoothstep(2.12, 2.2, t))
	var ks := smoothstep(2.2, 2.3, t)                 # punho no olho -> mão aberta ao lado da cara
	var kb := smoothstep(2.5, 2.74, t)                # mão aberta -> barriga (só a esquerda)
	var pesos := {"Right": smoothstep(0.22, 0.4, t) * (1.0 - smoothstep(2.5, 2.62, t)),
		"Left": smoothstep(0.22, 0.4, t) * (1.0 - smoothstep(4.15, 4.42, t))}
	var tf := []      # [lado, punho desejado, mão, palma, polo, alvo exato ou null, tipo]
	for s in ["Right", "Left"]:
		if pesos[s] <= 0.0:
			continue
		var specs := []    # [[spec, peso]]
		if ks < 1.0 and kb <= 0.0:
			var gi: float = 14.0 * sin(rub + (0.0 if s == "Right" else PI)) * er
			var o := _v(0.02 + 0.003 * cos(rub) * er, 0.003 * sin(rub) * er, 0.03)
			specs.append([_no_rosto(D, s, F, o, _v(0.15, 1, 0), _v(0, -0.1, -1), _v(0.6, -0.95 + 0.6 * sob, 0.4), 0, gi), 1.0 - ks])
		if ks > 0.0 and (kb < 1.0 or s == "Right"):
			var st := smoothstep(2.3, 2.5, t)       # assenta um pouco na pausa
			var o2 := _v(0.13, -0.06 - 0.008 * st, 0.035)
			specs.append([_no_rosto(D, s, F, o2, _v(-0.15, 1, 0.1), _v(0, 0, 1), _v(0.5, -0.9, -0.1), 1, 0.0), ks * (1.0 - kb if s == "Left" else 1.0)])
		if s == "Left" and kb > 0.0:
			var bref := _v(0.0, 0.25, 0.17 + 0.07 * smoothstep(4.05, 4.25, t)) / un
			var alvo: Vector3 = (D.wpos["Spine"] as Vector3) + qs * (bref - (R[3] as Vector3))
			specs.append([[alvo, qs * _v(-0.85, -0.1, 0.1).normalized(), qs * _v(0.0, 0.1, -1.0), qs * _v(1.0, -0.5, -0.3), 1], kb])
		# punho desejado de cada alvo (caminho punho -> ponto de contato medido na base da mão) e a mistura
		var bm := _base_mao(D, s)
		var W: Vector3 = D.wpos[s + "Hand"]
		var Wd := Vector3.ZERO
		var hd := Vector3.ZERO
		var pd := Vector3.ZERO
		var pl := Vector3.ZERO
		for sp in specs:
			var a: Array = sp[0]
			var w: float = sp[1]
			var h: Vector3 = a[1]
			var p: Vector3 = ((a[2] as Vector3) - h * (a[2] as Vector3).dot(h)).normalized()
			var off: Vector3 = _pt(D, s, a[4]) - W
			var c := Vector3(off.dot(bm[0]), off.dot(bm[1]), off.dot(bm[2]))
			Wd += ((a[0] as Vector3) - (h * c.x + p * c.y + h.cross(p) * c.z)) * w
			hd += h * w
			pd += p * w
			pl += (a[3] as Vector3) * w
		if s == "Left" and kb > 0.0 and kb < 1.0:
			Wd += qs * Vector3.BACK * (0.09 / un) * sin(PI * kb)        # arco pela frente do peito
		var exato = null
		if specs.size() == 1:
			exato = (specs[0] as Array)[0]
		tf.append([s, Wd, hd.normalized(), pd, pl, exato])
	var n_it := 3
	for it in n_it:
		if it > 0:
			PO._apply(P)
		for ta in tf:
			var s: String = ta[0]
			var k := "r" if s == "Right" else "l"
			var hd: Vector3 = ta[2]
			var pd: Vector3 = ((ta[3] as Vector3) - hd * (ta[3] as Vector3).dot(hd)).normalized()
			if it > 0:
				var bm := _base_mao(D, s)
				var dtw := rad_to_deg(_ang(bm[1], pd, bm[0]))
				P[k + "tw"] = float(P[k + "tw"]) + dtw * (1.0 if s == "Right" else -1.0)
				if it < n_it - 1:
					continue
			var W: Vector3 = D.wpos[s + "Hand"]
			var Wd: Vector3 = ta[1]
			if it == n_it - 1 and ta[5] != null:
				var ex: Array = ta[5]
				Wd = (ex[0] as Vector3) - (_pt(D, s, ex[4]) - W)
			P[k + "h"] = yi * hd
			var S: Vector3 = D.wpos[s + "Arm"]
			var E: Vector3 = D.wpos[s + "ForeArm"]
			var r := _ik2(S, Wd, (E - S).length(), (W - E).length(), ta[4])
			P[k + "a"] = yi * (r[0] as Vector3)
			P[k + "f"] = yi * (r[1] as Vector3)
	# mistura com as poses-chave (entrada e saída do IK)
	for s in ["Right", "Left"]:
		var k := "r" if s == "Right" else "l"
		var w: float = pesos[s]
		for j in ["a", "f", "h"]:
			P[k + j] = (B0[k + j] as Vector3).lerp(P[k + j], w).normalized()
		P[k + "tw"] = lerpf(B0[k + "tw"], P[k + "tw"], w)
