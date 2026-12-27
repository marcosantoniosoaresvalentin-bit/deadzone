## "Pistoleiro" (provocação com pistola holográfica, 5,2 s):
## 0-0,12 estufa o peito e ergue o queixo, a mão direita abre do lado do coldre; 0,12-0,4 a mão desce até o quadril
## direito (ombro desce, joelhos dobram de leve) e a esquerda engancha o polegar no cinto; 0,4-0,5 pega o cabo;
## 0,5-0,9 saca: a pistola materializa (0,5-0,78) enquanto sobe rente ao corpo e aponta para a frente na altura do
## peito (passa do ponto em 0,76 e assenta em 0,88); 0,92-1,0 solta o cabo e engancha o indicador no guarda-mato;
## 1,0-2,0 duas voltas para a frente em volta do indicador, do lado direito, palma para a frente (1ª volta 1,0-1,5,
## 2ª 1,5-2,0, olhando para quem vê); 2,0-2,07 pega o cabo; 2,07-2,3 aponta para cima e atira em 2,45 (o coice joga
## antebraço e mão para cima e volta em 0,3 s); 2,8-3,05 traz o cano até a boca, a cabeça inclina para ele;
## 3,22-3,6 sopra a fumaça (pausa) e 3,62 olha para quem vê; 3,87-4,2 giro rápido (uma volta) descendo, 4,27 pega
## o cabo e 4,42 encaixa no coldre (a pistola some 4,42-4,62); 4,6-5,2 confiança (peito aberto, queixo erguido)
## e volta à pose parada.
extends RefCounted

const PO = preload("res://scripts/poses.gd")
const CLIP := "Emote_Pistoleiro"
const LEN := 5.2
## mãos segurando objeto ([início, fim (s), "r"/"l"/"rl", "fixa"/"leva"]): no corpo feminino o ajuste dos braços
## (_clr_pega em scripts/poses.gd) mantém a pegada nessas horas
const PEGA := [[0.45, 3.0, "r", "leva"], [3.0, 3.65, "r", "fixa"], [3.65, 4.62, "r", "leva"]]
const ICONE := 2.38
const OBJ = preload("res://scripts/gestos/obj_pistoleiro.gd").OBJ   # dados do objeto em arquivo separado (a partida não carrega a animação)

const _ABRE := [0.1, 0.08, 0.1, 0.12, 0.15]         # dedos abertos (prontos para sacar / soltando)
const _COLDRE := [0.45, 0.5, 0.8, 0.85, 0.88]       # mão pegando o cabo no coldre
const _SEGURA := [0.15, 0.6, 0.97, 0.95, 0.88]     # segurando a pistola, indicador no guarda-mato
const _GIRO := [-0.8, 0.6, -0.15, -0.12, -0.25]     # girando: só o indicador no guarda-mato, o resto aberto
const _GATILHO := [0.15, 0.78, 0.97, 0.95, 0.88]    # indicador puxa o gatilho
const _CINTO := [0.05, 0.35, 0.45, 0.52, 0.58]      # polegar enganchado no cinto
const T_TIRO := 2.45
## dedos da mão direita: [tempo, dedos] (passagem suave)
const _DEDOS := [[0.0, [0.2, 0.25, 0.32, 0.38, 0.45]], [0.14, _ABRE], [0.34, _ABRE], [0.42, _COLDRE], [0.5, _COLDRE],
	[0.56, _SEGURA], [0.92, _SEGURA], [1.0, _GIRO], [2.0, _GIRO], [2.07, _SEGURA], [3.79, _SEGURA], [3.87, _GIRO],
	[4.2, _GIRO], [4.27, _SEGURA], [4.53, _SEGURA], [4.66, _ABRE], [4.98, [0.2, 0.25, 0.32, 0.38, 0.45]]]

## ângulo do giro (graus) entre t0 e t1, igual às chaves do OBJ: sai já rodando (o peteleco), acelera até o meio
## e desacelera sem parar de vez (a mão pega o cabo ainda girando)
static func _giro(t: float, t0: float, t1: float, voltas: float) -> float:
	var k := clampf((t - t0) / (t1 - t0), 0.0, 1.0)
	return 360.0 * voltas * (0.6 * k + 0.4 * (3.0 * k * k - 2.0 * k * k * k))

static func _dedos(t: float) -> Array:
	for i in _DEDOS.size() - 1:
		var b: Array = _DEDOS[i + 1]
		if t <= float(b[0]):
			var a: Array = _DEDOS[i]
			var k := smoothstep(0.0, 1.0, (t - float(a[0])) / (float(b[0]) - float(a[0])))
			return PO._lerp_arr(a[1], b[1], k)
	return _DEDOS[_DEDOS.size() - 1][1]

static func pose(u: float) -> Dictionary:
	var t := u * LEN
	var B := PO.idle_base()
	B["eyes"] = Vector2.ZERO
	B["rtw"] = 0.0
	B["ltw"] = 0.0
	# antecipa: peito sobe, queixo levanta, a mão direita abre do lado do coldre
	var A := B.duplicate()
	A.bend = -4.0
	A.head = 3.0
	A.hx = 0.008
	A.ra = Vector3(-0.24, -0.97, 0.0); A.rf = Vector3(-0.1, -1.0, 0.18); A.rh = Vector3(-0.05, -1.0, 0.2)
	# mão no coldre (quadril direito), esquerda no cinto; joelhos dobram, ombro direito desce
	var C := B.duplicate()
	C.hip = float(B.hip) - 0.02
	C.bend = 4.0
	C.twist = -6.0
	C.roll = 2.5
	C.hx = -0.01
	C.neck = -2.0
	C.head = -2.0
	C.eyes = Vector2(0, 4)
	C.ra = Vector3(-0.43, -0.77, -0.51); C.rf = Vector3(0.23, -0.78, 0.59); C.rh = Vector3(0.0, -0.97, 0.25)
	C.la = Vector3(0.45, -0.88, -0.12); C.lf = Vector3(-0.65, -0.46, 0.61); C.lh = Vector3(-0.3, -0.9, 0.3)
	C.lfg = _CINTO
	var C2 := C.duplicate()
	C2.hip = float(B.hip) - 0.024
	# saca: a mão sobe rente ao corpo e o cano já vira para a frente
	var D1 := C.duplicate()
	D1.hip = float(B.hip) - 0.014
	D1.roll = 1.0
	D1.twist = 0.0
	D1.ra = Vector3(-0.35, -0.55, -0.76); D1.rf = Vector3(0.13, -0.64, 0.76); D1.rh = Vector3(0.05, -0.6, 0.8)
	# aponta para a frente na altura do peito (passa um pouco do ponto e assenta)
	var D2 := D1.duplicate()
	D2.hip = float(B.hip) - 0.01
	D2.twist = 12.0
	D2.bend = 1.0
	D2.roll = 0.0
	D2.head = 0.0
	D2.eyes = Vector2(0, 1)
	D2.ra = Vector3(-0.12, -0.18, 0.97); D2.rf = Vector3(0.0, -0.03, 1.0); D2.rh = Vector3(0.0, 0.03, 1.0)
	var D3 := D2.duplicate()
	D3.twist = 10.0
	D3.ra = Vector3(-0.12, -0.25, 0.96); D3.rf = Vector3(0.0, -0.12, 0.99); D3.rh = Vector3(0.0, -0.05, 1.0)
	# gira do lado direito, palma para a frente (o giro aparece de frente)
	var S := D3.duplicate()
	S.twist = -5.0
	S.bend = -2.0
	S.hyaw = -14.0
	S.head = -4.0
	S.eyes = Vector2(-12, -10)
	S.ra = Vector3(-0.55, -0.8, 0.2); S.rf = Vector3(-0.95, -0.05, 0.3); S.rh = Vector3(-0.95, 0.0, 0.3)
	S.rtw = 85.0
	var S1 := S.duplicate()
	var S2 := S.duplicate()                      # segunda volta: olha para quem está vendo, queixo erguido
	S2.hyaw = 0.0
	S2.head = 4.0
	S2.neck = 1.0
	S2.eyes = Vector2(0, -2)
	var S3 := S2.duplicate()                     # pega o cabo
	S3.ra = Vector3(-0.55, -0.82, 0.17); S3.rf = Vector3(-0.95, -0.12, 0.3); S3.rh = Vector3(-0.95, -0.07, 0.3)
	# aponta para cima (pistola de perfil para a frente)
	var U := S3.duplicate()
	U.bend = -4.0
	U.twist = -3.0
	U.head = 5.0
	U.eyes = Vector2(0, -2)
	U.ra = Vector3(-0.85, -0.15, 0.45); U.rf = Vector3(-0.1, 1.0, 0.1); U.rh = Vector3(0.05, 1.0, 0.0)
	U.rtw = 0.0
	var U2 := U.duplicate()
	# leva o cano até a boca e sopra
	var M := U.duplicate()
	M.bend = 5.0
	M.twist = 0.0
	M.neck = -2.0
	M.head = -8.0
	M.hyaw = -12.0
	M.eyes = Vector2(-6, -10)
	M.ra = Vector3(-0.15, -0.93, 0.34); M.rf = Vector3(0.71, 0.45, 0.56); M.rh = Vector3(0.05, 0.96, 0.25)
	M.rtw = -68.0
	var M2 := M.duplicate()
	var M3 := M.duplicate()                      # fim da pausa: olha para quem está vendo
	M3.eyes = Vector2(4, 2)
	M3.head = -4.0
	# giro final descendo para o coldre
	var F0 := S2.duplicate()
	F0.ra = Vector3(-0.5, -0.84, 0.2); F0.rf = Vector3(-0.92, -0.25, 0.3); F0.rh = Vector3(-0.92, -0.2, 0.3)
	var F1 := F0.duplicate()
	F1.ra = Vector3(-0.38, -0.92, 0.1); F1.rf = Vector3(-0.6, -0.65, 0.45); F1.rh = Vector3(-0.55, -0.65, 0.5)
	F1.rtw = 60.0
	var F2 := C.duplicate()
	F2.head = 3.0
	F2.eyes = Vector2(0, -2)
	F2.ra = Vector3(-0.4, -0.85, -0.25); F2.rf = Vector3(0.0, -0.9, 0.45); F2.rh = Vector3(0.0, -0.95, 0.3)
	var C3 := C.duplicate()
	C3.head = 4.0
	C3.eyes = Vector2(0, -3)
	var C4 := C3.duplicate()
	C4.hip = float(B.hip) - 0.01
	# confiança: peito aberto, queixo erguido, olhando por cima
	var E := B.duplicate()
	E.bend = -5.0
	E.head = 8.0
	E.neck = 3.0
	E.twist = 4.0
	E.eyes = Vector2(0, -5)
	E.la = Vector3(0.3, -0.92, -0.05); E.lf = Vector3(-0.3, -0.8, 0.45); E.lh = Vector3(-0.2, -0.95, 0.3)
	var keys := [[0.0, B], [0.12, A], [0.4, C], [0.5, C2], [0.6, D1], [0.76, D2], [0.88, D3], [1.04, S], [1.42, S1],
		[1.62, S2], [1.98, S2], [2.06, S3], [2.3, U], [2.8, U2], [3.05, M], [3.2, M2], [3.62, M3], [3.85, F0],
		[4.05, F1], [4.24, F2], [4.42, C3], [4.56, C4], [4.85, E], [LEN, B]]
	var P := PO._seq_t(keys, t)
	P.rfg = _dedos(t)
	# giro: a mão acompanha cada volta (sobe e desce de leve, o punho dá o impulso)
	var ph := -1.0
	if t > 1.0 and t < 2.0:
		ph = deg_to_rad(_giro(t, 1.0, 2.0, 2.0))
	elif t > 3.87 and t < 4.2:
		ph = deg_to_rad(_giro(t, 3.87, 4.2, 1.0))
	if ph >= 0.0:
		P.rf = (P.rf as Vector3) + Vector3(0, 0.05 * sin(ph + 0.6), 0)
		P.rh = (P.rh as Vector3) + Vector3(0, 0.1 * sin(ph + 1.2), 0)
	# tiro: o coice joga antebraço e mão para cima e o cano para trás, e volta
	if t > T_TIRO and t < T_TIRO + 0.45:
		var d := t - T_TIRO
		var r := (1.0 - exp(-d / 0.012)) * exp(-d / 0.07) * 1.6 - 0.12 * sin(PI * clampf((d - 0.12) / 0.3, 0.0, 1.0))
		P.ra = (P.ra as Vector3) + Vector3(0, 0.3 * r, 0)
		P.rf = (P.rf as Vector3) + Vector3(0, 0, -0.25 * r)
		P.rh = (P.rh as Vector3) + Vector3(0, 0, -0.55 * r)
		P.bend = float(P.bend) - 1.5 * r
		P.head = float(P.head) + 2.0 * r
	# o indicador puxa o gatilho logo antes do tiro e solta depois do coice
	if t > T_TIRO - 0.08 and t < T_TIRO + 0.2:
		var g := smoothstep(T_TIRO - 0.08, T_TIRO, t) * (1.0 - smoothstep(T_TIRO + 0.04, T_TIRO + 0.2, t))
		P.rfg = PO._lerp_arr(_SEGURA, _GATILHO, g)
	# sopra: solta o ar, o peito encolhe e a cabeça vai um pouco à frente
	if t > 3.22 and t < 3.6:
		var b := sin(PI * (t - 3.22) / 0.38)
		P.bend = float(P.bend) + 2.0 * b
		P.neck = float(P.neck) - 3.0 * b
		P.head = float(P.head) - 2.0 * b
	# respiração e peso (PO._alive), entrando e saindo devagar: começa e termina na pose parada exata
	var dedos: Array = P.rfg
	var vivo := PO._alive(P.duplicate(), t)
	P = PO._mix(P, vivo, smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(LEN - 0.4, LEN, t)))
	if t > 0.45 and t < 4.62:
		P.rfg = dedos                            # segurando / girando: os dedos não mexem sozinhos
	return P
