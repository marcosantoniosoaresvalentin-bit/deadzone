## "Tô Esperando" (provocação, 5,0 s): impaciência debochada, feita para ser lida de frente.
## 0,00-0,50 joga o peso na perna esquerda (o quadril sai para a esquerda), cruza os braços no peito (o direito
##           por baixo, rente à barriga, e o antebraço esquerdo por cima) e ergue o queixo; os braços assentam
## 0,50-2,20 bate a ponta do pé direito no chão 3 vezes (0,84 / 1,14 / 1,44 no alto; calcanhar no chão, a ponta
##           gira um pouco para fora), os dedos da mão esquerda tamborilam no braço; a cabeça tomba para o lado e
##           os olhos vão para cima (tédio); 1,52-2,12 suspira: o peito enche, os braços cruzados sobem e caem
## 2,20-3,60 descruza: o pulso esquerdo sobe na frente do peito, na altura dos ombros, e a cabeça desce até o
##           "relógio" (2,84); o indicador direito bate duas vezes no pulso (3,03 / 3,25) já olhando para a frente
## 3,60-4,50 as mãos abrem num estalo, palmas para cima na cintura, cotovelos colados, cabeça tombada para o outro
##           lado ("e aí, vai demorar?"), e sacodem mais uma vez
## 4,50-5,00 volta para a pose parada (a ponta do pé ainda dá uma última batidinha)
extends RefCounted

const PO = preload("res://scripts/poses.gd")
const CLIP := "Emote_Esperando"
const LEN := 5.0
const ICONE := 1.44  # braços cruzados, ponta do pé no alto, cabeça tombada

const _SOLTA := [0.2, 0.25, 0.32, 0.38, 0.45]          # dedos da pose parada
const _AGARRA := [0.15, 0.3, 0.35, 0.4, 0.45]         # mão esquerda caída por cima do antebraço direito
const _ENFIA := [0.3, 0.35, 0.4, 0.4, 0.38]           # mão direita segurando o antebraço esquerdo por baixo
const _APONTA := [0.55, 0.0, 0.95, 0.95, 0.95]         # indicador esticado
const _ABERTA := [0.1, 0.03, 0.05, 0.08, 0.12]         # mão aberta, palma para cima
const _RELOGIO := [0.3, 0.4, 0.45, 0.5, 0.55]          # mão do relógio, solta

static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

## braços cruzados (antebraço esquerdo por cima), sobre a pose P
static func _cruza(P: Dictionary) -> void:
	P.ra = _v(0.045, -0.742, 0.67); P.rf = _v(0.951, 0.0, 0.309); P.rh = _v(0.96, -0.04, -0.12)
	P.la = _v(0.054, -0.697, 0.716); P.lf = _v(-0.9, 0.22, 0.42); P.lh = _v(-0.93, -0.15, 0.12)
	P.rtw = -30.0
	P.ltw = -118.0
	P.rfg = _ENFIA
	P.lfg = _AGARRA

static func pose(u: float) -> Dictionary:
	var t := u * LEN
	var B := PO.idle_base()
	B["eyes"] = Vector2.ZERO
	B["rtw"] = 0.0
	B["ltw"] = 0.0
	var hip0: float = B.hip
	# antecipação: puxa o ar e o quadril vai um tiquinho para a direita antes de sair para a esquerda
	var A0 := B.duplicate()
	A0.bend = -4.0
	A0.head = 3.0
	A0.hx = -0.007
	A0.roll = -0.8
	A0.hip = hip0 - 0.004
	A0.la = _v(0.2, -0.95, 0.22); A0.lf = _v(0.12, -0.6, 0.78); A0.lh = _v(0.05, -0.5, 0.85)
	A0.ra = _v(-0.18, -0.95, 0.2); A0.rf = _v(0.1, -0.65, 0.75); A0.rh = _v(0.12, -0.5, 0.85)
	# cruzando: o direito chega primeiro, rente à barriga; o esquerdo sobe por cima e mais à frente
	var A1 := B.duplicate()
	A1.bend = -4.5
	A1.neck = 1.0
	A1.head = 5.0
	A1.hx = 0.03
	A1.roll = 3.0
	A1.hyaw = -3.0
	A1.ra = _v(0.04, -0.78, 0.62); A1.rf = _v(0.9, -0.05, 0.42); A1.rh = _v(0.9, -0.12, -0.1)
	A1.la = _v(0.02, -0.55, 0.83); A1.lf = _v(-0.75, 0.4, 0.55); A1.lh = _v(-0.8, 0.2, 0.4)
	A1.ltw = -60.0
	A1.rtw = -20.0
	A1.rfg = _ENFIA
	A1.lfg = _SOLTA
	# cruzado: queixo erguido, quadril bem para a esquerda (passa um pouco e assenta)
	var C := B.duplicate()
	_cruza(C)
	C.bend = -4.0
	C.neck = 2.0
	C.head = 7.0
	C.hx = 0.047
	C.roll = 5.5
	C.hyaw = -4.0
	C.eyes = Vector2(2, -4)
	C.hip = hip0 - 0.004
	var C2 := C.duplicate()
	C2.hx = 0.043
	C2.roll = 5.0
	C2.hip = hip0 - 0.003
	# tédio: a cabeça tomba mais e vira para o lado, os olhos vão para cima e para o lado
	var T := C2.duplicate()
	T.roll = 6.5
	T.hyaw = -14.0
	T.head = 9.0
	T.eyes = Vector2(-13, 18)
	# suspiro: enche o peito (os braços cruzados sobem com os ombros) e solta tudo
	var S1 := T.duplicate()
	S1.bend = -7.5
	S1.neck = 4.0
	S1.head = 11.0
	S1.eyes = Vector2(-6, 23)
	S1.hip = hip0 - 0.001
	S1.ra = _v(0.045, -0.64, 0.77); S1.la = _v(0.054, -0.59, 0.81)
	var S2 := T.duplicate()
	S2.bend = -1.0
	S2.neck = -3.0
	S2.head = 1.0
	S2.roll = 5.5
	S2.hip = hip0 - 0.011
	S2.hyaw = -6.0
	S2.eyes = Vector2(0, -2)
	S2.ra = _v(0.045, -0.76, 0.65); S2.la = _v(0.054, -0.71, 0.7)
	# descruza: o antebraço esquerdo (que estava por cima) sobe direto para a frente do peito; a mão direita
	# solta e sai por fora
	var D1 := B.duplicate()
	D1.hx = 0.022
	D1.roll = 2.5
	D1.bend = 2.0
	D1.neck = -2.0
	D1.head = -4.0
	D1.hyaw = 2.0
	D1.eyes = Vector2(2, -8)
	D1.la = _v(0.11, -0.42, 0.9); D1.lf = _v(-0.9, 0.16, 0.4); D1.lh = _v(-0.9, -0.05, 0.4)
	D1.ltw = -105.0
	D1.lfg = _RELOGIO
	D1.ra = _v(-0.25, -0.88, 0.4); D1.rf = _v(-0.05, -0.3, 0.95); D1.rh = _v(0.1, -0.3, 0.95)
	D1.rtw = -20.0
	D1.rfg = _SOLTA
	# olha o relógio: o pulso na frente do peito, a cabeça desce até ele; a mão direita sobe por fora
	var R1 := D1.duplicate()
	R1.hx = 0.012
	R1.roll = 1.0
	R1.bend = 6.0
	R1.neck = -8.0
	R1.head = -18.0
	R1.hyaw = 4.0
	R1.eyes = Vector2(4, -14)
	R1.la = _v(0.13, -0.2, 0.97); R1.lf = _v(-0.9, 0.2, 0.38); R1.lh = _v(-0.9, 0.0, 0.4)
	R1.ltw = -100.0
	R1.lfg = [0.4, 0.55, 0.6, 0.65, 0.7]
	R1.ra = _v(-0.35, -0.6, 0.72); R1.rf = _v(0.25, 0.75, 0.6); R1.rh = _v(0.5, 0.4, 0.7)
	R1.rtw = 0.0
	R1.rfg = [0.4, 0.2, 0.7, 0.75, 0.8]
	# a mão direita chega por cima do relógio, indicador esticado apontando para baixo
	var R1b := R1.duplicate()
	R1b.bend = 6.5
	R1b.head = -19.0
	R1b.ra = _v(-0.2, -0.15, 0.97); R1b.rf = _v(0.68, 0.67, 0.29); R1b.rh = _v(0.85, -0.26, 0.2)
	R1b.rfg = _APONTA
	# bate no relógio olhando para quem está na frente ("olha a hora!")
	var R2 := R1b.duplicate()
	R2.bend = 2.0
	R2.neck = 1.0
	R2.head = 4.0
	R2.hyaw = -3.0
	R2.eyes = Vector2(0, -3)
	# solta: as mãos descem e os dedos já vão abrindo
	var R3 := R2.duplicate()
	R3.bend = 2.5
	R3.hyaw = 2.0
	R3.la = _v(0.15, -0.82, 0.55); R3.lf = _v(0.3, -0.05, 0.95); R3.lh = _v(0.3, 0.05, 0.95)
	R3.ra = _v(-0.15, -0.82, 0.55); R3.rf = _v(-0.3, -0.05, 0.95); R3.rh = _v(-0.3, 0.05, 0.95)
	R3.ltw = 30.0
	R3.rtw = 30.0
	R3.rfg = PO._lerp_arr(_APONTA, _ABERTA, 0.7)
	R3.lfg = PO._lerp_arr(_RELOGIO, _ABERTA, 0.7)
	# e aí? cotovelos colados, palmas para cima na cintura, cabeça tombada para o outro lado
	var E1 := B.duplicate()
	E1.hx = -0.012
	E1.roll = -4.5
	E1.bend = 3.0
	E1.neck = -3.0
	E1.head = 3.0
	E1.hyaw = 8.0
	E1.eyes = Vector2(-6, 2)
	E1.ra = _v(-0.14, -0.97, 0.12); E1.rf = _v(-0.5, 0.3, 0.81); E1.rh = _v(-0.45, 0.4, 0.8)
	E1.la = _v(0.14, -0.97, 0.12); E1.lf = _v(0.5, 0.3, 0.81); E1.lh = _v(0.45, 0.4, 0.8)
	E1.rtw = 100.0
	E1.ltw = 100.0
	E1.rfg = _ABERTA
	E1.lfg = _ABERTA
	var E2 := E1.duplicate()
	E2.roll = -5.5
	E2.head = 1.0
	E2.rf = _v(-0.5, 0.2, 0.84); E2.lf = _v(0.5, 0.2, 0.84)
	var keys := [[0.0, B], [0.1, A0], [0.26, A1], [0.48, C], [0.62, C2], [1.45, T], [1.52, T], [1.8, S1], [2.12, S2],
		[2.4, D1], [2.62, R1], [2.84, R1b], [3.08, R2], [3.38, R2], [3.58, R3], [3.76, E1], [4.36, E2], [LEN, B]]
	var P := PO._seq_t(keys, t)
	# os antebraços assentam um no outro quando cruzam (o peso cai e volta)
	if t > 0.44 and t < 0.8:
		var q := (t - 0.44) / 0.36
		var k := sin(PI * q) * (1.0 - q)
		P.ra = (P.ra as Vector3) + _v(0.0, -0.05 * k, 0.0)
		P.la = (P.la as Vector3) + _v(0.0, -0.05 * k, 0.0)
		P.head = float(P.head) - 2.5 * k
		P.hip = float(P.hip) - 0.003 * k
	# pé direito batendo 3 vezes: a ponta sobe rápido e bate no chão (calcanhar apoiado); na primeira a ponta
	# gira um pouco para fora e fica assim até o fim
	for i in 3:
		var t0 := 0.7 + 0.3 * i
		var p := (t - t0) / 0.3
		if p > 0.0 and p < 1.0:
			var up := 0.0
			if p < 0.45:
				up = sin(PI * 0.5 * p / 0.45)
			elif p < 0.7:
				up = cos(PI * 0.5 * (p - 0.45) / 0.25)
			P.rheel = -24.0 * up
			P.head = float(P.head) + 1.5 * up
	# os dedos da mão esquerda tamborilam no braço junto com o pé (do mínimo para o indicador)
	if t > 0.62 and t < 1.62:
		var env := smoothstep(0.62, 0.72, t) * (1.0 - smoothstep(1.5, 1.62, t))
		var fg: Array = (P.lfg as Array).duplicate()
		for f in range(1, 5):
			var c := fposmod(t - 0.64 - 0.05 * float(4 - f), 0.3)
			if c < 0.12:
				fg[f] = float(fg[f]) - 0.32 * sin(PI * c / 0.12) * env
		P.lfg = fg
	var rt1 := _v(-0.42, 0.0, 0.8)
	var gira := smoothstep(0.775, 0.86, t) * (1.0 - smoothstep(4.55, 4.7, t))
	P.rt = (P.rt as Vector3).lerp(rt1, gira)
	if t > 4.5 and t < 4.75:
		P.rheel = -10.0 * sin(PI * (t - 4.5) / 0.25)
	# bate no relógio duas vezes com a ponta do indicador
	for i in 2:
		var t0 := 2.92 + 0.22 * i
		var p := (t - t0) / 0.22
		if p > 0.0 and p < 1.0:
			var d := sin(PI * p)
			P.rh = (P.rh as Vector3) + _v(0.0, -0.085 * d, 0.0)
			P.rf = (P.rf as Vector3) + _v(0.0, -0.022 * d, 0.0)
	# e aí?: as mãos abrem num estalo (passam um pouco e voltam) e depois dão uma segunda sacudida
	if t > 3.62 and t < 3.95:
		var q := (t - 3.62) / 0.33
		var d := sin(PI * q) * (1.0 - 0.5 * q)
		P.rf = (P.rf as Vector3) + _v(0.0, 0.14 * d, 0.0)
		P.lf = (P.lf as Vector3) + _v(0.0, 0.14 * d, 0.0)
		P.rh = (P.rh as Vector3) + _v(-0.1 * d, 0.12 * d, 0.0)
		P.lh = (P.lh as Vector3) + _v(0.1 * d, 0.12 * d, 0.0)
	if t > 3.95 and t < 4.3:
		var d := sin(PI * (t - 3.95) / 0.35)
		P.rf = (P.rf as Vector3) + _v(0.0, 0.12 * d, 0.0)
		P.lf = (P.lf as Vector3) + _v(0.0, 0.12 * d, 0.0)
		P.head = float(P.head) - 2.0 * d
	# vivo: respiração e o resto da pose parada, inteiro no começo e no fim
	var w := 1.0 - 0.65 * smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(4.5, 5.0, t))
	var Al := PO._alive(P.duplicate(), t)
	return PO._mix(P, Al, w)
