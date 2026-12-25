## "Robô" (dança, 6,0 s; 120 BPM, batida = 0,5 s a partir de 0,3 s): cada pose para e passa para a próxima num
## estalo (0,1–0,13 s, linear) que passa um pouco do ponto e treme ao parar, como motor freando. Nas batidas
## mexe o braço/perna; nos contratempos (caem no quadro de 1/30 s logo antes: 1,033 etc.) a cabeça, o tronco ou a
## próxima parte da onda.
##   0,3  liga: braços em 90° (antebraços à frente, palmas para baixo), tronco reto, queixo nivelado
##   0,8  braço direito sobe em 90° (antebraço para cima)      1,05 tronco e cabeça estalam para a direita
##   1,3  braço esquerdo desce em 90° (zigue-zague)            1,55 tronco e cabeça estalam para a esquerda
##   1,8  abre os braços retos (onda): 2,05 mão direita, 2,3 antebraço, 2,55 ombro direito, 2,8 ombro esquerdo,
##        3,05 antebraço, 3,3 mão esquerda, 3,55 solta (a cabeça acompanha a onda em degraus)
##   3,8  perna esquerda dura sobe (braço direito à frente, tronco gira)   4,05 pisa
##   4,3  perna direita sobe (braço esquerdo à frente, tronco gira para o outro lado)   4,55 pisa
##   4,8  desliga: engasga, a cabeça e o tronco caem (baque em 5,07) e os braços balançam soltos; 5,13 espasmo
##   5,3  religa num tranco (volta duro, tremendo)              5,7 estala de volta para a pose parada
extends RefCounted

const PO = preload("res://scripts/poses.gd")
const CLIP := "Emote_Robo"
const LEN := 6.0
const ICONE := 1.42

const _RETA := [0.35, -0.04, -0.06, -0.04, 0.0]      # mão de robô: dedos retos e juntos
const _SOLTA := [0.25, 0.32, 0.4, 0.48, 0.55]        # desligado: dedos soltos
## tremidinha depois de cada estalo (por quadro de 1/30 s; múltiplo do que o estalo andou)
const _TREME := [1.0, -0.55, 0.35, -0.2, 0.1, -0.04, 0.0]
const _TRANCO := [1.0, -0.65, 0.5, -0.38, 0.27, -0.18, 0.1, -0.05, 0.0]
const _ENGASGA := [0.0, 1.0, -0.7, 0.0]
const _PISA := [1.0, 0.55, 0.15, 0.0]
const _FIRMES := ["lfoot", "rfoot", "lheel", "rheel", "lt", "rt"]

static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

## lado: 1 = esquerdo, -1 = direito (o vetor é escrito para o esquerdo e espelhado em X)
static func _braco(P: Dictionary, lado: float, a: Vector3, f: Vector3, h: Vector3, tw: float, fg: Array) -> void:
	var k := "l" if lado > 0.0 else "r"
	var m := _v(lado, 1.0, 1.0)
	P[k + "a"] = a * m
	P[k + "f"] = f * m
	P[k + "h"] = h * m
	P[k + "tw"] = tw
	P[k + "fg"] = fg

## formas dos braços (90° no cotovelo, antebraço e mão retos; o cotovelo fica um pouco abaixo do ombro)
static func _frente(P: Dictionary, lado: float) -> void:     # braço para baixo, antebraço à frente
	_braco(P, lado, _v(0.13, -1, 0.03), _v(0.03, 0, 1), _v(0.03, 0, 1), -85.0, _RETA)

static func _alto(P: Dictionary, lado: float) -> void:       # braço para o lado, antebraço para cima
	_braco(P, lado, _v(1, -0.45, 0.06), _v(0.06, 1, 0.03), _v(0.06, 1, 0.03), 90.0, _RETA)

static func _baixo(P: Dictionary, lado: float) -> void:      # braço para o lado, antebraço para baixo
	_braco(P, lado, _v(1, -0.45, 0.06), _v(-0.06, -1, 0.06), _v(-0.06, -1, 0.06), 0.0, _RETA)

static func _reto(P: Dictionary, lado: float) -> void:       # braço reto para o lado, palma para baixo
	_braco(P, lado, _v(1, -0.45, 0.02), _v(1, -0.43, 0.04), _v(1, -0.43, 0.04), 0.0, _RETA)

## direção no plano do braço aberto (graus acima da horizontal), lado 1 = esquerdo, -1 = direito
static func _dir(lado: float, graus: float) -> Vector3:
	var a := deg_to_rad(graus)
	return _v(lado * cos(a), sin(a), 0.02)

## soma (B - A) * w em P (passada do ponto / tremidinha); treme: os pés não tremem (ficam firmes no chão) e o
## giro da palma e os dedos tremem só a metade
static func _soma(P: Dictionary, A: Dictionary, B: Dictionary, w0: float, treme := false) -> void:
	for k in P:
		var a = A[k]
		var b = B[k]
		var w := w0
		if treme:
			if _FIRMES.has(k):
				continue
			if k == "rtw" or k == "ltw" or k == "rfg" or k == "lfg":
				w = w0 * 0.5
		if a is Vector3:
			P[k] = (P[k] as Vector3) + ((b as Vector3) - (a as Vector3)) * w
		elif a is Vector2:
			P[k] = (P[k] as Vector2) + ((b as Vector2) - (a as Vector2)) * w
		elif a is Array:
			var arr := []
			for i in (a as Array).size():
				arr.append(float(P[k][i]) + (float(b[i]) - float(a[i])) * w)
			P[k] = arr
		elif a is float:
			P[k] = float(P[k]) + (float(b) - float(a)) * w

## tabela por quadro (1/30 s), interpolada
static func _tab(tb: Array, q: float) -> float:
	if q < 0.0 or q >= float(tb.size() - 1):
		return 0.0
	var i := int(floor(q))
	return lerpf(float(tb[i]), float(tb[i + 1]), q - float(i))

## sequência de estalos: cada chave = [chegada (s), pose, duração do estalo, passada do ponto, tipo]
## tipo 0 = estalo linear + tremidinha; 1 = queda (acelera e balança solto); 3 = tranco (treme mais)
static func _toca(K: Array, t: float) -> Dictionary:
	var i := 0
	while i + 1 < K.size() and t >= float(K[i + 1][0]) - float(K[i + 1][2]):
		i += 1
	var P: Dictionary
	var ki: Array = K[i]
	if i == 0 or t >= float(ki[0]):
		P = (ki[1] as Dictionary).duplicate()
	else:
		var s := clampf((t - (float(ki[0]) - float(ki[2]))) / float(ki[2]), 0.0, 1.0)
		if int(ki[4]) == 1:
			s = s * s
		P = PO._mix(K[i - 1][1], ki[1], s)
	# passada do ponto e tremidinha das chegadas recentes
	for j in range(1, K.size()):
		var kj: Array = K[j]
		var dt := t - float(kj[0])
		if dt < 0.0 or dt > 0.6:
			continue
		var amp: float = kj[3]
		var w := 0.0
		match int(kj[4]):
			0:
				w = amp * _tab(_TREME, dt * 30.0)
			1:
				w = amp * exp(-dt / 0.11) * cos(TAU * 3.6 * dt)
			3:
				w = amp * _tab(_TRANCO, dt * 30.0)
		if w != 0.0:
			_soma(P, K[j - 1][1], kj[1], w, int(kj[4]) != 1)
	return P

## chegada no quadro (a tremidinha precisa cair certinho nos quadros de 1/30 s)
static func _q(t: float) -> float:
	return floor(t * 30.0 + 0.01) / 30.0

static func pose(u: float) -> Dictionary:
	var t := u * LEN
	var B := PO.idle_base()
	B["eyes"] = Vector2.ZERO
	B["rtw"] = 0.0
	B["ltw"] = 0.0
	# ---- liga: postura de robô ----
	var R0 := B.duplicate()
	R0.bend = 0.0
	R0.neck = 0.0
	R0.head = 0.0
	R0.hip = float(B.hip) - 0.006
	_frente(R0, 1.0)
	_frente(R0, -1.0)
	var R1 := R0.duplicate()                      # braço direito sobe
	_alto(R1, -1.0)
	var R2 := R1.duplicate()                      # tronco e cabeça estalam para a direita
	R2.twist = -16.0
	R2.hyaw = -16.0
	var R3 := R2.duplicate()                      # braço esquerdo desce (zigue-zague)
	_baixo(R3, 1.0)
	var R4 := R3.duplicate()                      # tronco e cabeça estalam para a esquerda
	R4.twist = 16.0
	R4.hyaw = 16.0
	# ---- onda (ângulos no plano do braço aberto: reto = -24°) ----
	var W0 := R4.duplicate()                      # tronco de frente (a cabeça fica à esquerda até a onda começar)
	W0.twist = 0.0
	W0.hyaw = 32.0
	_reto(W0, 1.0)
	_reto(W0, -1.0)
	var W1 := W0.duplicate()                      # mão direita dobra para cima
	W1.rh = _dir(-1.0, 52.0)
	W1.hyaw = -24.0
	var W2 := W1.duplicate()                      # antebraço direito sobe, a mão fica para trás
	W2.rf = _dir(-1.0, 24.0)
	W2.rh = _dir(-1.0, -30.0)
	var W3 := W2.duplicate()                      # ombro direito sobe, antebraço desce
	W3.ra = _dir(-1.0, 1.0)
	W3.rf = _dir(-1.0, -44.0)
	W3.rh = _dir(-1.0, -60.0)
	W3.bend = -3.0
	W3.hyaw = 0.0
	var W4 := W3.duplicate()                      # passa para o ombro esquerdo (o direito volta)
	_reto(W4, -1.0)
	W4.la = _dir(1.0, 1.0)
	W4.lf = _dir(1.0, -44.0)
	W4.lh = _dir(1.0, -60.0)
	var W5 := W4.duplicate()                      # antebraço esquerdo
	W5.bend = 0.0
	W5.la = _dir(1.0, -24.0)
	W5.lf = _dir(1.0, 24.0)
	W5.lh = _dir(1.0, -30.0)
	W5.hyaw = 24.0
	var W6 := W5.duplicate()                      # mão esquerda
	W6.lf = _dir(1.0, -23.0)
	W6.lh = _dir(1.0, 52.0)
	var W7 := W6.duplicate()                      # solta
	_reto(W7, 1.0)
	W7.hyaw = 0.0
	# ---- marcha no lugar (o tronco gira em degraus; braços e cabeça vão travados nele) ----
	var M0 := R0.duplicate()                      # perna esquerda sobe, braço direito à frente
	M0.lfoot = (B.lfoot as Vector3) + _v(0.0, 0.075, 0.006)
	M0.hx = -0.018
	M0.roll = 3.0
	M0.twist = 24.0
	M0.hip = float(R0.hip) + 0.008
	_braco(M0, -1.0, _v(0.1, -0.85, 0.52), _v(0.03, 0.5, 0.86), _v(0.03, 0.5, 0.86), -40.0, _RETA)
	_braco(M0, 1.0, _v(0.12, -0.94, -0.33), _v(0.03, -0.32, 0.95), _v(0.03, -0.32, 0.95), -40.0, _RETA)
	var M1 := R0.duplicate()                      # desce
	var M2 := R0.duplicate()                      # perna direita sobe, braço esquerdo à frente
	M2.rfoot = (B.rfoot as Vector3) + _v(0.0, 0.075, 0.006)
	M2.hx = 0.018
	M2.roll = -3.0
	M2.twist = -24.0
	M2.hip = float(R0.hip) + 0.008
	_braco(M2, 1.0, _v(0.1, -0.85, 0.52), _v(0.03, 0.5, 0.86), _v(0.03, 0.5, 0.86), -40.0, _RETA)
	_braco(M2, -1.0, _v(0.12, -0.94, -0.33), _v(0.03, -0.32, 0.95), _v(0.03, -0.32, 0.95), -40.0, _RETA)
	var M3 := R0.duplicate()
	# ---- desliga / religa ----
	var D0 := R0.duplicate()                      # desligado: tronco e cabeça caídos, braços soltos
	D0.bend = 38.0
	D0.neck = -22.0
	D0.head = -26.0
	D0.hip = float(B.hip) - 0.04
	D0.eyes = Vector2(0, -10)
	_braco(D0, 1.0, _v(0.08, -1, 0.06), _v(0.05, -1, 0.1), _v(0.03, -1, 0.12), 0.0, _SOLTA)
	_braco(D0, -1.0, _v(0.08, -1, 0.06), _v(0.05, -1, 0.1), _v(0.03, -1, 0.12), 0.0, _SOLTA)
	var J0 := R0.duplicate()                      # religado (duro, peito estufado)
	J0.bend = -3.0
	J0.head = 4.0
	var K := [
		[0.0, B, 0.0, 0.0, 0],
		[0.18, B, 0.01, 0.0, 0],
		[_q(0.3), R0, 0.12, 0.1, 0],
		[_q(0.8), R1, 0.13, 0.1, 0],
		[_q(1.05), R2, 0.1, 0.16, 0],
		[_q(1.3), R3, 0.13, 0.1, 0],
		[_q(1.55), R4, 0.1, 0.14, 0],
		[_q(1.8), W0, 0.13, 0.09, 0],
		[_q(2.05), W1, 0.1, 0.14, 0],
		[_q(2.3), W2, 0.1, 0.14, 0],
		[_q(2.55), W3, 0.1, 0.14, 0],
		[_q(2.8), W4, 0.1, 0.14, 0],
		[_q(3.05), W5, 0.1, 0.14, 0],
		[_q(3.3), W6, 0.1, 0.14, 0],
		[_q(3.55), W7, 0.1, 0.14, 0],
		[_q(3.8), M0, 0.12, 0.12, 0],
		[_q(4.05), M1, 0.1, 0.12, 0],
		[_q(4.3), M2, 0.12, 0.12, 0],
		[_q(4.55), M3, 0.1, 0.12, 0],
		[_q(5.07), D0, 0.2, 0.12, 1],
		[_q(5.3), J0, 0.08, 0.14, 3],
		[_q(5.7), B, 0.12, 0.08, 0],
	]
	var P := _toca(K, t)
	# desligando: engasga (dá um tranquinho para a queda e volta) antes de cair
	var e := _tab(_ENGASGA, (t - 4.8) * 30.0)
	if e != 0.0:
		_soma(P, M3, D0, 0.07 * e)
	# religando: um espasmo antes do tranco
	var e2 := _tab(_ENGASGA, (t - 5.1333) * 30.0)
	if e2 != 0.0:
		_soma(P, D0, J0, 0.06 * e2)
	# pisadas da marcha: o corpo afunda um pouquinho e volta
	for tp in [_q(4.05), _q(4.55)]:
		P.hip = float(P.hip) - 0.006 * _tab(_PISA, (t - tp) * 30.0)
	# o tronco gira com os braços travados nele e a cabeça junto
	var tw: float = P.twist
	if tw != 0.0:
		var q := Quaternion(Vector3.UP, deg_to_rad(tw))
		for k in ["ra", "rf", "rh", "la", "lf", "lh"]:
			P[k] = q * (P[k] as Vector3)
		P.hyaw = float(P.hyaw) + 0.9 * tw
	return P
