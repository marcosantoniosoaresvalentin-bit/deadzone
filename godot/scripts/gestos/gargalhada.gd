## "Gargalhada" (provocação, 4,2 s): risada exagerada apontando para o inimigo.
## 0-0,5 s: cabeça vai para trás de leve ("hã?") e o braço direito arma; aponta para a frente com o indicador, o corpo
##   indo um pouco para a frente ("HA!" quando o dedo chega, 0,33 s), e a mão esquerda já vai para a barriga;
## 0,5-1,9 s: explode de rir: dobra o corpo para a frente segurando a barriga com as duas mãos, os joelhos cedem e o
##   tronco, os ombros e a cabeça tremem a cada "ha" (5 por segundo);
## 1,9-3,0 s: puxa o ar e joga o tronco para trás com a cabeça erguida (2,1 s); a mão esquerda continua na barriga e a
##   direita sobe, palma para baixo, e bate na coxa direita duas vezes (2,30 e 2,70 s, junto com um "ha"): a cada tapa o
##   corpo balança para a frente e os joelhos dobram, e volta para trás entre eles (2,5 s);
## 3,0-3,6 s: endireita, ainda tremendo de leve, e limpa uma lágrima do olho esquerdo com o indicador (3,15-3,4 s);
## 3,6-4,2 s: a mão desce pela frente do peito, solta o ar balançando a cabeça ("ai, ai") e volta à pose parada.
## Picos dos "ha": 0,33 | 0,63 0,83 1,03 1,23 1,43 1,63 1,83 | 2,10 2,30 2,50 2,70 2,90 | 3,10 3,30 3,50 s (fracos no fim).
## As mãos que encostam (barriga, coxa, olho) são calculadas com IK nos ossos de verdade, a cada quadro.
extends RefCounted

const PO = preload("res://scripts/poses.gd")
const CLIP := "Emote_Gargalhada"
const LEN := 4.2
const ICONE := 2.05     # tronco jogado para trás, cabeça erguida, mão na barriga e a outra armada para o tapa

# dedos: [polegar, indicador, médio, anelar, mínimo]
const _APONTA := [0.55, 0.0, 0.95, 0.95, 0.95]
const _ARMA := [0.45, 0.25, 0.7, 0.75, 0.8]
const _BARRIGA := [-0.25, 0.42, 0.45, 0.45, 0.42]
const _BARRIGA_E := [-0.55, 0.22, 0.2, 0.12, 0.08]
const _ABERTA := [-0.3, 0.04, 0.05, 0.08, 0.12]
const _LAGRIMA := [0.55, 0.0, 0.85, 0.92, 0.95]

# "ha": [pico (s), força]; cada um dura 0,2 s e o pico vem 1/3 depois do começo
const _HA_PER := 0.2
const _HAS := [[0.33, 0.7],
	[0.6333, 1.0], [0.8333, 0.95], [1.0333, 0.9], [1.2333, 0.9], [1.4333, 0.85], [1.6333, 0.8], [1.8333, 0.75],
	[2.1, 0.85], [2.3, 1.0], [2.5, 0.85], [2.7, 1.0], [2.9, 0.7],
	[3.1, 0.45], [3.3, 0.32], [3.5, 0.2]]
const _TAPAS := [2.3, 2.7]
const _TW_ARMA := -108.0    # giro da palma direita armada (palma para baixo)
const _TW_TAPA := -44.0     # e no tapa (palma na coxa)

# alvos das mãos, medidos na pose parada (metros a partir do osso; frente +Z, esquerda +X)
const _BAR_D := Vector3(-0.094, 0.15, 0.152)      # meio da palma direita na barriga (a partir do Spine)
const _BAR_DD := Vector3(0.9, 0.0, 0.45)          # dedos para o umbigo, acompanhando a barriga
const _BAR_E := Vector3(0.108, 0.055, 0.164)
const _BAR_ED := Vector3(-0.9, -0.15, 0.33)
const _W_S1 := 0.6                                 # quanto a mão na barriga segue o Spine1 (a pele de cima da barriga)
const _BAR_N := Vector3(0.0, 0.0, 1.0)            # para fora da barriga (folga extra quando dobra)
const _BAR_PD := Vector3(-0.85, -0.2, -0.45)      # cotovelos para fora e para trás
const _BAR_PE := Vector3(0.85, -0.2, -0.45)
const _COXA_T := Vector3(-0.127, -0.072, 0.115)    # meio da palma no tapa: frente da coxa direita (a partir do RightUpLeg)
const _COXA_TD := Vector3(0.2, -0.95, 0.23)
const _COXA_TP := Vector3(-0.75, 0.1, -0.65)
const _COXA_FORA := Vector3(-0.7, 0.15, 0.7)
const _COXA_A := Vector3(-0.24, 0.3, 0.05)        # mão armada, em cima e para fora
const _COXA_AD := Vector3(-0.3, 0.1, 0.95)
const _COXA_AP := Vector3(-0.85, 0.1, -0.5)
const _OLHO_A := Vector3(0.010, -0.018, 0.023)    # ponta do indicador: começa embaixo do olho esquerdo...
const _OLHO_B := Vector3(0.026, -0.008, 0.008)    # ...e vai para o canto de fora (a partir do Bip01_LEye)
const _OLHO_D := Vector3(-0.35, 0.85, -0.25)
const _OLHO_P := Vector3(0.5, -0.85, -0.1)

static var _rD: DZAnim.Rig = null
static var _ref := {}

static func pose(u: float) -> Dictionary:
	var t := u * LEN
	var B := PO.idle_base()
	B["eyes"] = Vector2.ZERO
	B["rtw"] = 0.0
	B["ltw"] = 0.0
	B["rb"] = 0.0      # peso da mão direita na barriga
	B["rs"] = 0.0      # peso da mão direita no tapa (coxa)
	B["lb"] = 0.0      # peso da mão esquerda na barriga
	B["lo"] = 0.0      # peso do indicador esquerdo no olho
	var h0: float = B.hip
	# "hã?": o peito e a cabeça vão para trás e a mão direita sobe para perto do ombro, armando o dedo
	var A0 := B.duplicate()
	A0.bend = -6.0
	A0.neck = 1.0
	A0.head = 6.0
	A0.hip = h0 + 0.003
	A0.eyes = Vector2(0, -3)
	A0.ra = PO._v(-0.25, -0.92, -0.1); A0.rf = PO._v(0.05, 0.35, 0.93); A0.rh = PO._v(0.0, 0.35, 0.93)
	A0.rfg = _ARMA
	A0.la = PO._v(0.21, -0.97, 0.02)
	# aponta: o braço direito dispara para a frente com o indicador, o peito vira e vai para a frente
	var A1 := B.duplicate()
	A1.bend = 7.0
	A1.twist = 10.0
	A1.neck = -1.0
	A1.head = 3.0
	A1.hyaw = -3.0
	A1.hx = -0.008
	A1.hip = h0 - 0.006
	A1.ra = PO._v(-0.04, 0.12, 1.0); A1.rf = PO._v(-0.03, 0.14, 1.0); A1.rh = PO._v(-0.02, 0.1, 1.0)
	A1.rfg = _APONTA
	A1.la = PO._v(0.3, -0.92, 0.18); A1.lf = PO._v(0.12, -0.55, 0.83); A1.lh = PO._v(0.02, -0.45, 0.9)
	# o riso escapa: a mão esquerda já vai segurar a barriga enquanto a direita ainda aponta
	var A1b := A1.duplicate()
	A1b.lb = 1.0
	A1b.lfg = _BARRIGA_E
	A1b.ltw = -45.0
	A1b.bend = 9.0
	# a risada começa: o braço cai e o tronco encolhe
	var A2 := A1b.duplicate()
	A2.bend = 12.0
	A2.twist = 6.0
	A2.neck = 2.0
	A2.head = 0.0
	A2.hip = h0 - 0.012
	A2.ra = PO._v(-0.04, -0.1, 1.0); A2.rf = PO._v(-0.02, -0.05, 1.0); A2.rh = PO._v(-0.02, -0.1, 1.0)
	# dobrado de rir, mãos na barriga, joelhos cedendo, balançando de um lado para o outro
	var F1 := B.duplicate()
	F1.lay = 9.0
	F1.bend = 25.0
	F1.twist = -3.0
	F1.roll = -2.0
	F1.hx = 0.01
	F1.neck = 8.0
	F1.head = 10.0
	F1.eyes = Vector2(0, 8)
	F1.hip = h0 - 0.03
	F1.rb = 1.0
	F1.lb = 1.0
	F1.rfg = _BARRIGA
	F1.lfg = _BARRIGA_E
	F1.rtw = -62.0
	F1.ltw = -65.0
	var F2 := F1.duplicate()
	F2.lay = 12.0
	F2.bend = 32.0
	F2.twist = 4.0
	F2.roll = 3.0
	F2.hx = -0.012
	F2.head = 13.0
	F2.hip = h0 - 0.042
	var F3 := F1.duplicate()
	F3.lay = 10.0
	F3.bend = 26.0
	F3.twist = -2.5
	F3.roll = -1.5
	F3.hx = 0.006
	F3.hip = h0 - 0.032
	# para trás, cabeça erguida (a esquerda na barriga, a direita armada em cima, para fora) e, a cada tapa, o corpo
	# balança para a frente e os joelhos dobram para a mão alcançar a coxa
	var T1 := B.duplicate()
	T1.lay = -5.0
	T1.bend = -19.0
	T1.twist = -5.0
	T1.hx = -0.006
	T1.neck = 7.0
	T1.head = 13.0
	T1.eyes = Vector2(0, -6)
	T1.hip = h0 - 0.012
	T1.rs = 1.0
	T1.lb = 1.0
	T1.rfg = _ABERTA
	T1.lfg = _BARRIGA_E
	T1.ltw = -46.0
	var T2 := T1.duplicate()
	T2.lay = 6.0
	T2.bend = 9.0
	T2.twist = -8.0
	T2.roll = 3.5
	T2.neck = 5.0
	T2.head = 7.0
	T2.hip = h0 - 0.05
	var T3 := T1.duplicate()
	T3.lay = -4.0
	T3.bend = -16.0
	T3.head = 13.0
	T3.hip = h0 - 0.015
	var T4 := T2.duplicate()
	T4.bend = 10.0
	T4.hip = h0 - 0.052
	var T5 := T1.duplicate()
	T5.lay = 0.0
	T5.bend = -6.0
	T5.head = 8.0
	T5.hip = h0 - 0.012
	# endireita e limpa a lágrima (a direita solta ao lado do corpo)
	var L1 := B.duplicate()
	L1.bend = 3.0
	L1.twist = 3.0
	L1.head = -2.0
	L1.hyaw = 5.0
	L1.eyes = Vector2(0, -6)
	L1.hip = h0 - 0.008
	L1.lo = 1.0
	L1.lfg = _LAGRIMA
	L1.ra = PO._v(-0.2, -1.0, 0.02); L1.rf = PO._v(-0.06, -1.0, 0.25); L1.rh = PO._v(-0.02, -1.0, 0.25)
	L1.la = PO._v(0.1, -0.48, 0.87); L1.lf = PO._v(-0.46, 0.86, -0.21); L1.lh = PO._v(-0.35, 0.85, -0.25)  # perto da IK do olho
	var L2 := L1.duplicate()
	L2.head = -5.0
	L2.hyaw = 7.0
	# a mão esquerda desce num arco pela frente do peito (sem virar o antebraço de uma vez)
	var L3 := L2.duplicate()
	L3.lo = 0.0
	L3.head = -2.0
	L3.la = PO._v(0.18, -0.88, 0.42); L3.lf = PO._v(-0.3, 0.5, 0.81); L3.lh = PO._v(-0.2, 0.55, 0.81)
	L3.lfg = PO._lerp_arr(_LAGRIMA, B.lfg, 0.5)
	var L4 := L3.duplicate()
	L4.hyaw = 2.0
	L4.head = 0.0
	L4.la = PO._v(0.18, -0.95, 0.22); L4.lf = PO._v(0.0, -0.55, 0.84); L4.lh = PO._v(0.0, -0.45, 0.89)
	L4.lfg = B.lfg
	var keys := [[0.0, B], [0.16, A0], [0.32, A1], [0.44, A1b], [0.52, A2], [0.68, F1], [1.25, F2], [1.78, F3],
		[2.1, T1], [2.3, T2], [2.5, T3], [2.7, T4], [2.9, T5], [3.1, L1], [3.45, L2], [3.69, L3], [3.9, L4], [LEN, B]]
	var P := PO._seq_t(keys, t)
	# o braço que aponta passa um pouco do ponto e volta (ricochete)
	if t > 0.32 and t < 0.54:
		var r := 0.07 * exp(-3.0 * (t - 0.32) / 0.22) * sin(TAU * (t - 0.32) / 0.16)
		P.rf = (P.rf as Vector3) + PO._v(0.0, r, 0.0)
		P.rh = (P.rh as Vector3) + PO._v(0.0, 1.6 * r, 0.0)
		P.ra = (P.ra as Vector3) + PO._v(0.0, 0.4 * r, 0.0)
	# risada: cada "ha" encolhe a barriga (o tronco vai para a frente), os joelhos dão uma cedida e a cabeça vai junto
	var k := _ha(t)
	var kd := _ha(t - 0.035)
	P.bend = float(P.bend) + 4.5 * k
	P.hip = float(P.hip) - 0.007 * k
	P.neck = float(P.neck) - 1.5 * kd
	P.head = float(P.head) - 3.0 * kd
	P.twist = float(P.twist) + 1.5 * _ha_lado(t)
	P.hyaw = float(P.hyaw) - 2.0 * _ha_lado(t - 0.035)
	# tapas: o corpo sente o golpe
	for tc in _TAPAS:
		var x: float = (t - float(tc)) / 0.07
		if x > 0.0 and x < 6.0:
			var im := x * exp(1.0 - x)
			P.bend = float(P.bend) + 2.0 * im
			P.hip = float(P.hip) - 0.006 * im
	P["tapa"] = _tapa(t)
	# a palma da mão direita: para baixo quando armada, para a coxa no tapa
	P.rtw = lerpf(float(P.rtw), lerpf(_TW_ARMA, _TW_TAPA, float(P.tapa)), clampf(float(P.rs), 0.0, 1.0))
	P["lw"] = smoothstep(3.14, 3.4, t)
	# "ai, ai": balança a cabeça soltando o ar
	if t > 3.6 and t < 4.12:
		var x2 := (t - 3.6) / 0.52
		P.hyaw = float(P.hyaw) + 7.0 * sin(TAU * 2.0 * x2) * sin(PI * x2)
		P.bend = float(P.bend) + 3.0 * sin(PI * x2)
	# o "vivo" de sempre (respiração, peso, dedos) entra e sai suave: começa e termina exatamente na pose parada
	var e := smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(LEN - 0.45, LEN, t))
	if e > 0.0:
		var Q: Dictionary = PO._alive(P.duplicate(), t)
		for c in ["bend", "neck", "hx", "roll", "hyaw", "head"]:
			P[c] = lerpf(float(P[c]), float(Q[c]), e)
		for c in ["la", "ra"]:
			P[c] = (P[c] as Vector3).lerp(Q[c] as Vector3, e)
		for c in ["lfg", "rfg"]:
			P[c] = PO._lerp_arr(P[c], Q[c], e)
	_maos(P)
	for c in ["rb", "rs", "lb", "lo", "tapa", "lw"]:
		P.erase(c)
	return P

## soma dos pulsos de "ha" (0..1): subida rápida e descida mais lenta
static func _ha(t: float) -> float:
	var k := 0.0
	for h in _HAS:
		var x: float = (t - (float(h[0]) - _HA_PER / 3.0)) / _HA_PER
		if x > 0.0 and x < 1.0:
			k += float(h[1]) * sin(PI * pow(x, 0.63))
	return k

## o mesmo, mas um "ha" para cada lado (o peito gira um pouco para um lado e para o outro)
static func _ha_lado(t: float) -> float:
	var k := 0.0
	var i := 0
	for h in _HAS:
		var x: float = (t - (float(h[0]) - _HA_PER / 3.0)) / _HA_PER
		if x > 0.0 and x < 1.0:
			k += float(h[1]) * sin(PI * pow(x, 0.63)) * (1.0 if i % 2 == 0 else -1.0)
		i += 1
	return k

## mão direita no tapa: 0 = armada em cima, 1 = encostada na coxa (desce acelerando, encosta, volta rápido)
static func _tapa(t: float) -> float:
	if t < 2.18:
		return 0.0
	if t < 2.3:
		return pow((t - 2.18) / 0.12, 2.0)
	if t < 2.35:
		return 1.0
	if t < 2.56:
		return pow(1.0 - (t - 2.35) / 0.21, 2.0)
	if t < 2.58:
		return 0.0
	if t < 2.7:
		return pow((t - 2.58) / 0.12, 2.0)
	if t < 2.76:
		return 1.0
	return 1.0 - 0.6 * smoothstep(2.76, 2.98, t)

# ---------------- mãos que encostam: IK de 2 ossos nos ossos de verdade ----------------
## giro e posição dos ossos de referência na pose parada (uma vez por esqueleto)
static func _refs(D: DZAnim.Rig) -> void:
	if _rD == D:
		return
	_rD = D
	var R := PO.idle_base()
	R["eyes"] = Vector2.ZERO
	PO._apply(R)
	for b in ["Spine", "Spine1", "RightUpLeg", "Head", "Bip01_LEye"]:
		_ref[b] = [D.wpos[b], D.wrot[b]]

## ponto preso no osso b (medido na pose parada, metros) levado para a pose atual
static func _pt(D: DZAnim.Rig, b: String, off: Vector3) -> Vector3:
	var r: Array = _ref[b]
	var q: Quaternion = (D.wrot[b] as Quaternion) * (r[1] as Quaternion).inverse()
	return (D.wpos[b] as Vector3) + q * (off / PO._unit)

## ponto da barriga: segue o Spine e o Spine1 juntos (w = quanto do Spine1), como a pele da barriga
static func _pt_b(D: DZAnim.Rig, off: Vector3, w: float) -> Vector3:
	var r1: Array = _ref["Spine"]
	var r2: Array = _ref["Spine1"]
	var off2: Vector3 = off + ((r1[0] as Vector3) - (r2[0] as Vector3)) * PO._unit
	return _pt(D, "Spine", off).lerp(_pt(D, "Spine1", off2), w)

static func _dir(D: DZAnim.Rig, b: String, d: Vector3) -> Vector3:
	var r: Array = _ref[b]
	var q: Quaternion = (D.wrot[b] as Quaternion) * (r[1] as Quaternion).inverse()
	return q * d.normalized()

## braço de 2 ossos: direções do braço e do antebraço para o punho chegar no alvo (cotovelo para o lado do polo)
static func _ik2(D: DZAnim.Rig, s: String, alvo: Vector3, polo: Vector3) -> Array:
	var S: Vector3 = D.wpos[s + "Arm"]
	var E0: Vector3 = D.wpos[s + "ForeArm"]
	var W0: Vector3 = D.wpos[s + "Hand"]
	var L1 := S.distance_to(E0)
	var L2 := E0.distance_to(W0)
	var v := alvo - S
	var d := clampf(v.length(), absf(L1 - L2) + 0.01, L1 + L2 - 0.01)
	var vn := v.normalized()
	var p := (polo - vn * polo.dot(vn)).normalized()
	var a := (L1 * L1 + d * d - L2 * L2) / (2.0 * d)
	var h := sqrt(maxf(0.0, L1 * L1 - a * a))
	var E := S + vn * a + p * h
	return [(E - S).normalized(), (S + vn * d - E).normalized()]

## o ponto da mão que tem que encostar: meio da palma (no eixo da mão) misturado com a ponta do indicador (k = 1)
static func _efetor(D: DZAnim.Rig, s: String, k: float) -> Vector3:
	var W: Vector3 = D.wpos[s + "Hand"]
	var palma := (W + (D.wpos[s + "HandMiddle1"] as Vector3)) * 0.5
	if k <= 0.0:
		return palma
	var i2: Vector3 = D.wpos[s + "HandIndex2"]
	var i3: Vector3 = D.wpos[s + "HandIndex3"]
	return palma.lerp(i3 + (i3 - i2).normalized() * (0.022 / PO._unit), k)

static func _maos(P: Dictionary) -> void:
	var D: DZAnim.Rig = PO._D
	if D == null:
		return
	var wR: float = float(P.rb) + float(P.rs)
	var wL: float = float(P.lb) + float(P.lo)
	if wR < 0.001 and wL < 0.001:
		return
	_refs(D)
	PO._apply(P)
	var un: float = PO._unit
	var fwd := _dir(D, "Spine", Vector3(0, 0, 1))
	# dobrado para a frente a barriga estufa: a mão fica um pouco mais para fora
	var fol: float = 0.016 + 0.028 * clampf((float(P.bend) + float(P.lay)) / 35.0, 0.0, 1.0)
	var aR := Vector3.ZERO
	var dR := Vector3.ZERO
	var pR := Vector3.ZERO
	if wR > 0.001:
		var fb: float = float(P.rb) / wR
		var fs: float = float(P.rs) / wR
		var s: float = P.tapa
		var tu := _pt(D, "RightUpLeg", _COXA_A).lerp(_pt(D, "RightUpLeg", _COXA_T), s)
		# a mão desce e sobe num arco, por fora da coxa e do quadril (não raspa no short)
		tu += _dir(D, "RightUpLeg", _COXA_FORA) * (0.06 / un) * 4.0 * s * (1.0 - s)
		var du := _dir(D, "RightUpLeg", _COXA_AD).lerp(_dir(D, "RightUpLeg", _COXA_TD), s)
		var pu := _dir(D, "RightUpLeg", _COXA_AP).lerp(_dir(D, "RightUpLeg", _COXA_TP), s)
		aR = _pt_b(D, _BAR_D + _BAR_N * (fol + 0.004), _W_S1) * fb + tu * fs + fwd * (0.07 / un) * sqrt(4.0 * fb * fs)
		dR = (_dir(D, "Spine", _BAR_DD) * fb + du.normalized() * fs).normalized()
		pR = (_dir(D, "Spine", _BAR_PD) * fb + pu.normalized() * fs).normalized()
	var aL := Vector3.ZERO
	var dL := Vector3.ZERO
	var pL := Vector3.ZERO
	var eL := 0.0
	if wL > 0.001:
		var fb2: float = float(P.lb) / wL
		var fo: float = float(P.lo) / wL
		var w: float = P.lw
		var to := _pt(D, "Bip01_LEye", _OLHO_A.lerp(_OLHO_B, w))
		aL = _pt_b(D, _BAR_E + _BAR_N * fol, _W_S1 * 0.6) * fb2 + to * fo + fwd * (0.1 / un) * sqrt(4.0 * fb2 * fo)
		dL = (_dir(D, "Spine", _BAR_ED) * fb2 + _dir(D, "Head", _OLHO_D) * fo).normalized()
		pL = (_dir(D, "Spine", _BAR_PE) * fb2 + _OLHO_P.normalized() * fo).normalized()
		eL = fo
	# resolve a pose de contato inteira (mão já na direção do contato) e só no fim mistura com a pose sem contato
	var raF: Vector3 = P.ra
	var rfF: Vector3 = P.rf
	var rhF: Vector3 = P.rh
	var laF: Vector3 = P.la
	var lfF: Vector3 = P.lf
	var lhF: Vector3 = P.lh
	if wR > 0.001:
		P.rh = dR
	if wL > 0.001:
		P.lh = dL
	var gR := aR - dR * (0.05 / un)
	var gL := aL - dL * ((0.05 + 0.12 * eL) / un)
	for it in 4:
		if wR > 0.001:
			var sr: Array = _ik2(D, "Right", gR, pR)
			P.ra = sr[0]
			P.rf = sr[1]
		if wL > 0.001:
			var sl: Array = _ik2(D, "Left", gL, pL)
			P.la = sl[0]
			P.lf = sl[1]
		if it == 3:
			break
		PO._apply(P)
		if wR > 0.001:
			gR += aR - _efetor(D, "Right", 0.0)
		if wL > 0.001:
			gL += aL - _efetor(D, "Left", eL)
	if wR > 0.001:
		P.ra = raF.lerp(P.ra, minf(wR, 1.0)).normalized()
		P.rf = rfF.lerp(P.rf, minf(wR, 1.0)).normalized()
		P.rh = rhF.lerp(P.rh, minf(wR, 1.0)).normalized()
	if wL > 0.001:
		P.la = laF.lerp(P.la, minf(wL, 1.0)).normalized()
		P.lf = lfF.lerp(P.lf, minf(wL, 1.0)).normalized()
		P.lh = lhF.lerp(P.lh, minf(wL, 1.0)).normalized()
