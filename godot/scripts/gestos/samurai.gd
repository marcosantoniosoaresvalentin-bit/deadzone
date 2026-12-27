## "Samurai" (estilo, katana de energia vermelha, 5,0 s):
## 0–0,6 postura: respira (0,14), o pé direito vai um pouco à frente (0,05–0,32), os joelhos dobram, a mão esquerda
##   segura a bainha no quadril esquerdo e a direita cruza o corpo até o cabo (0,42), que materializa na mão (0,5–0,58);
## 0,6–1,1 saque: puxa o cabo e a lâmina sai do quadril (0,6–0,84) enquanto a esquerda puxa a bainha para trás; corte
##   horizontal para a direita (0,82–1,0, mais rápido aos 0,9) e para com o braço direito esticado (1,08);
## 1,1–1,6 a katana gira subindo pelo lado direito (1,3) e a mão esquerda chega no cabo logo abaixo da direita: postura
##   alta (1,46–1,6), as mãos acima da testa e a lâmina para trás;
## 1,6–2,3 arma atrás do ombro direito (1,7) e corta forte na diagonal, da direita alta para a esquerda baixa
##   (1,72–1,98, mais rápido aos 1,8): os joelhos dobram e o peso vai à frente; passa um pouco (2,06) e firma (2,28);
## 2,3–2,9 levanta por cima do ombro esquerdo (2,5) e corta da esquerda alta para a direita baixa (2,52–2,79, mais
##   rápido aos 2,6), fechando o X;
## 2,9–3,9 pose final: o pé direito abre para o lado (2,86–3,12), a lâmina varre para trás e para baixo só na mão
##   direita (3,02), a esquerda volta para a bainha; base baixa e larga, cabeça erguida olhando à frente, respirando
##   fundo (pausa 3,18–3,9);
## 3,9–4,5 embainha: a katana sobe pela direita (4,06), cruza pela frente (4,2) até o quadril esquerdo e desliza para
##   dentro da bainha (4,3–4,48, encaixa aos 4,48); a lâmina some da ponta para o cabo junto com a entrada na bainha
##   (3,98–4,48) e o cabo some na mão até 4,65;
## 4,5–5,0 o pé direito volta (4,46–4,78), as mãos soltam e o corpo volta à pose parada.
## As mãos são calculadas (IK) para a katana: ela segue a mão direita e a esquerda fica presa no cabo logo abaixo.
extends RefCounted

const PO = preload("res://scripts/poses.gd")
const CLIP := "Emote_Samurai"
const LEN := 5.0
## mãos segurando objeto ([início, fim (s), "r"/"l"/"rl", "fixa"/"leva"]): no corpo feminino o ajuste dos braços
## (_clr_pega em scripts/poses.gd) mantém a pegada nessas horas
const PEGA := [[0.5, 1.15, "r", "leva"], [1.15, 2.95, "rl", "leva"], [2.95, 4.65, "r", "leva"]]
const ICONE := 3.4
## pegada de espada: o cabo cruza a palma na diagonal (gira ALFA graus em X na mão) e a guarda fica perto do punho
const DADOS = preload("res://scripts/gestos/obj_samurai.gd")
const ALFA = DADOS.ALFA
const KY = DADOS.KY
const OBJ = DADOS.OBJ   # dados do objeto em arquivo separado (a partida não carrega a animação)
const MAO2 := -0.095        # a mão esquerda no cabo: quanto abaixo da direita (m, no eixo da lâmina)
const BAINHA := 0.125       # a mão esquerda na bainha: logo depois da guarda
const SAYA := 0.16          # no saque a mão esquerda puxa a bainha para trás (m)
const GIRO_D := 30.0        # quanto a mão direita pode girar em volta do cabo para o punho ficar natural (graus)

const _SOLTA := [0.2, 0.25, 0.32, 0.38, 0.45]
const _ABRE := [0.1, 0.08, 0.1, 0.12, 0.15]
const _CABO := [0.62, 0.82, 0.88, 0.92, 0.95]        # segurando o cabo (o indicador mais solto)
const _BAI := [0.55, 0.7, 0.78, 0.84, 0.9]           # segurando a bainha

## katana: [t, pega da mão direita (m, a partir do quadril), lâmina, fio, viés do cotovelo direito, viés do cotovelo
## esquerdo, giro preferido da mão esquerda no cabo (x, graus), para]
const KAT := [
	[0.0, Vector3(0.05, 0.1, 0.24), Vector3(0.75, -0.2, -0.63), Vector3(0.78, -0.6, 0.1), Vector3(-0.3, -0.3, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), true],
	[0.56, Vector3(0.05, 0.1, 0.24), Vector3(0.75, -0.2, -0.63), Vector3(0.78, -0.6, 0.1), Vector3(-0.3, -0.3, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), true],
	[0.6, Vector3(0.035, 0.104, 0.253), Vector3(0.75, -0.2, -0.63), Vector3(0.78, -0.6, 0.1), Vector3(-0.3, -0.3, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), true],
	[0.7, Vector3(-0.085, 0.142, 0.35), Vector3(0.75, -0.2, -0.63), Vector3(0.75, -0.55, 0.3), Vector3(-0.3, -0.3, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), false],
	[0.82, Vector3(-0.27, 0.28, 0.42), Vector3(0.905, -0.05, 0.422), Vector3(-0.423, 0.0, 0.906), Vector3(-0.2, -0.4, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), false],
	[0.95, Vector3(-0.6, 0.42, 0.04), Vector3(-0.764, -0.08, 0.641), Vector3(-0.643, 0.0, -0.766), Vector3(0.0, -0.4, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), false],
	[1.08, Vector3(-0.61, 0.4, 0.02), Vector3(-0.813, -0.119, 0.569), Vector3(-0.574, 0.0, -0.819), Vector3(0.0, -0.4, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), true],
	[1.3, Vector3(-0.38, 0.72, 0.15), Vector3(-0.151, 0.977, 0.151), Vector3(-0.4, 0.05, 0.9), Vector3(-0.3, -0.2, 0.0), Vector3(0.3, -0.2, 0.0), Vector3(0.0, 0, 0), false],
	[1.46, Vector3(-0.025, 0.99, -0.015), Vector3(0.0, 0.837, -0.548), Vector3(0.0, 0.548, 0.837), Vector3(-0.6, 0.0, -0.2), Vector3(0.6, 0.0, -0.2), Vector3(0.0, 0, 0), true],
	[1.6, Vector3(-0.045, 1.0, -0.025), Vector3(0.0, 0.837, -0.548), Vector3(0.0, 0.548, 0.837), Vector3(-0.6, 0.0, -0.2), Vector3(0.6, 0.0, -0.2), Vector3(0.0, 0, 0), true],
	[1.7, Vector3(-0.14, 0.97, 0.0), Vector3(-0.455, 0.455, -0.766), Vector3(-0.542, 0.542, 0.643), Vector3(-0.4, -0.2, 0.1), Vector3(0.4, -0.2, 0.1), Vector3(0.0, 0, 0), true],
	[1.86, Vector3(-0.06, 0.6, 0.4), Vector3(-0.242, 0.242, 0.94), Vector3(0.664, -0.664, 0.342), Vector3(-0.4, -0.3, 0.0), Vector3(0.4, -0.3, 0.0), Vector3(0.0, 0, 0), false],
	[1.98, Vector3(0.14, 0.16, 0.36), Vector3(0.332, -0.332, 0.883), Vector3(0.624, -0.624, -0.469), Vector3(-0.4, -0.3, 0.0), Vector3(0.4, -0.3, 0.0), Vector3(0.0, 0, 0), false],
	[2.06, Vector3(0.15, 0.14, 0.355), Vector3(0.364, -0.364, 0.857), Vector3(0.606, -0.606, -0.515), Vector3(-0.4, -0.3, 0.0), Vector3(0.4, -0.3, 0.0), Vector3(0.0, 0, 0), true],
	[2.28, Vector3(0.13, 0.18, 0.35), Vector3(0.288, -0.288, 0.914), Vector3(0.646, -0.646, -0.407), Vector3(-0.4, -0.3, 0.0), Vector3(0.4, -0.3, 0.0), Vector3(0.0, 0, 0), true],
	[2.4, Vector3(0.12, 0.62, 0.32), Vector3(0.153, 0.967, 0.204), Vector3(0.4, -0.2, 0.9), Vector3(-0.4, -0.3, 0.0), Vector3(0.4, -0.3, 0.0), Vector3(0.0, 0, 0), false],
	[2.5, Vector3(0.09, 0.92, 0.04), Vector3(0.455, 0.455, -0.766), Vector3(0.542, 0.542, 0.643), Vector3(-0.4, -0.2, 0.1), Vector3(0.4, -0.2, 0.1), Vector3(0.0, 0, 0), true],
	[2.655, Vector3(0.06, 0.6, 0.4), Vector3(0.242, 0.242, 0.94), Vector3(-0.664, -0.664, 0.342), Vector3(-0.4, -0.3, 0.0), Vector3(0.4, -0.3, 0.0), Vector3(0.0, 0, 0), false],
	[2.785, Vector3(-0.16, 0.16, 0.36), Vector3(-0.332, -0.332, 0.883), Vector3(-0.345, -0.829, -0.441), Vector3(-0.4, -0.3, 0.0), Vector3(0.4, -0.3, 0.0), Vector3(0.0, 0, 0), false],
	[2.86, Vector3(-0.17, 0.14, 0.355), Vector3(-0.364, -0.364, 0.857), Vector3(-0.328, -0.811, -0.484), Vector3(-0.4, -0.3, 0.0), Vector3(0.4, -0.3, 0.0), Vector3(0.0, 0, 0), true],
	[3.02, Vector3(-0.42, 0.18, 0.2), Vector3(-0.91, -0.398, 0.114), Vector3(0.258, -0.76, -0.597), Vector3(-0.3, -0.3, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), false],
	[3.18, Vector3(-0.48, 0.06, -0.04), Vector3(-0.682, -0.481, -0.551), Vector3(-0.45, -0.88, -0.1), Vector3(-0.3, -0.3, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), true],
	[3.9, Vector3(-0.48, 0.07, -0.04), Vector3(-0.684, -0.463, -0.564), Vector3(-0.45, -0.88, -0.1), Vector3(-0.3, -0.3, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), true],
	[4.06, Vector3(-0.45, 0.33, 0.25), Vector3(-0.668, -0.05, 0.742), Vector3(-0.743, 0.0, -0.669), Vector3(0.0, -0.4, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), false],
	[4.2, Vector3(-0.25, 0.3, 0.45), Vector3(0.498, -0.1, 0.862), Vector3(-0.866, 0.0, 0.5), Vector3(-0.2, -0.4, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), false],
	[4.3, Vector3(-0.116, 0.144, 0.379), Vector3(0.75, -0.2, -0.63), Vector3(0.78, -0.6, 0.1), Vector3(-0.3, -0.3, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), false],
	[4.48, Vector3(0.05, 0.1, 0.24), Vector3(0.75, -0.2, -0.63), Vector3(0.78, -0.6, 0.1), Vector3(-0.3, -0.3, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), true],
	[5.0, Vector3(0.05, 0.1, 0.24), Vector3(0.75, -0.2, -0.63), Vector3(0.78, -0.6, 0.1), Vector3(-0.3, -0.3, 0.0), Vector3(0.4, -0.2, -0.3), Vector3(0.0, 0, 0), true],
]

static func pose(u: float) -> Dictionary:
	var t := u * LEN
	var P := _corpo(t)
	if PO._D != null:
		_maos(P, t)
	P.erase("_wr")
	P.erase("_wb")
	P.erase("_wc")
	P.erase("_sb")
	return P

# ---------------- corpo ----------------
static func _base() -> Dictionary:
	var B := PO.idle_base()
	B["rtw"] = 0.0
	B["ltw"] = 0.0
	B["eyes"] = Vector2.ZERO
	B["pyaw"] = 0.0
	B["_wr"] = 0.0
	B["_wb"] = 0.0
	B["_wc"] = 0.0
	B["_sb"] = 0.0
	return B

static func _corpo(t: float) -> Dictionary:
	var B := _base()
	# respira fundo antes (o peito sobe, o queixo também)
	var A0 := B.duplicate()
	A0.hip = 0.542; A0.bend = -4.5; A0.neck = 0.0; A0.head = 3.0
	# postura: joelhos dobram, tronco à frente e girado para a esquerda (a mão direita alcança o cabo)
	var PR := B.duplicate()
	PR.hip = 0.505; PR.bend = 10.0; PR.twist = 22.0; PR.head = 2.0; PR.neck = 1.0; PR.roll = 1.5; PR.hx = -0.012
	PR._wr = 1.0; PR._wb = 1.0
	PR.rfg = _CABO; PR.lfg = _BAI
	var ST := PR.duplicate()
	ST.hip = 0.498; ST.bend = 12.0; ST.twist = 24.0
	# saque: o quadril e o tronco desenrolam para a direita junto com o corte; a esquerda puxa a bainha
	var D1 := ST.duplicate()
	D1.hip = 0.5; D1.bend = 8.0; D1.twist = 12.0; D1.pyaw = -4.0
	D1._sb = 1.0
	var D2 := D1.duplicate()
	D2.hip = 0.505; D2.bend = 2.0; D2.twist = -22.0; D2.pyaw = -10.0; D2.hx = -0.03; D2.roll = -3.0; D2.hyaw = -6.0
	var D3 := D2.duplicate()
	D3.hip = 0.51; D3.bend = 1.0; D3.twist = -20.0; D3.pyaw = -9.0; D3.hx = -0.028; D3.roll = -2.5
	D3._wb = 0.3
	D3.la = Vector3(0.45, -0.88, -0.15); D3.lf = Vector3(0.35, -0.7, 0.3); D3.lh = Vector3(0.25, -0.6, 0.4)
	D3.lfg = _ABRE
	# a katana gira subindo e as duas mãos se juntam no alto
	var J1 := D3.duplicate()
	J1.hip = 0.53; J1.bend = -3.0; J1.twist = -8.0; J1.pyaw = -3.0; J1.hx = -0.01; J1.roll = 0.0; J1.hyaw = 0.0
	J1._wb = 0.0; J1._wc = 0.6
	J1.la = Vector3(-0.05, -0.55, 0.83); J1.lf = Vector3(-0.45, 0.35, 0.82); J1.lh = Vector3(-0.5, 0.45, 0.74)
	J1.lfg = _SOLTA
	var JO := J1.duplicate()
	JO.hip = 0.537; JO.bend = -7.0; JO.twist = 0.0; JO.pyaw = 0.0; JO.hx = 0.0; JO.head = 4.0; JO.neck = 2.0
	JO._wc = 1.0
	JO.lfg = _CABO
	var JO2 := JO.duplicate()
	JO2.hip = 0.539; JO2.bend = -8.0
	var AN := JO2.duplicate()
	AN.hip = 0.542; AN.bend = -9.0; AN.twist = -12.0; AN.hx = -0.008; AN.head = 3.0
	# corte 1: afunda, tronco à frente, gira para a esquerda; passa um pouco e volta
	var C1 := AN.duplicate()
	C1.hip = 0.475; C1.bend = 18.0; C1.twist = 20.0; C1.hx = 0.012; C1.roll = 2.0; C1.head = -4.0; C1.neck = -2.0
	var C1o := C1.duplicate()
	C1o.hip = 0.47; C1o.bend = 19.0; C1o.twist = 21.0
	var C1b := C1.duplicate()
	C1b.hip = 0.478; C1b.bend = 16.0; C1b.twist = 18.0
	# levanta por cima do ombro esquerdo
	var R1 := C1b.duplicate()
	R1.hip = 0.5; R1.bend = 4.0; R1.twist = 16.0; R1.head = 0.0; R1.neck = 0.0
	var RC := R1.duplicate()
	RC.hip = 0.515; RC.bend = -4.0; RC.twist = 16.0; RC.hx = 0.01; RC.roll = 0.0; RC.head = 3.0; RC.neck = 1.0
	# corte 2: da esquerda alta para a direita baixa
	var C2 := RC.duplicate()
	C2.hip = 0.47; C2.bend = 18.0; C2.twist = -22.0; C2.hx = -0.015; C2.roll = -2.0; C2.head = -4.0; C2.neck = -2.0
	var C2o := C2.duplicate()
	C2o.hip = 0.465; C2o.bend = 19.0; C2o.twist = -23.0
	# pose final: solta a esquerda, a lâmina varre para trás e para baixo, base baixa e larga, queixo erguido
	var F1 := C2o.duplicate()
	F1.hip = 0.455; F1.bend = 10.0; F1.twist = -20.0; F1.hx = -0.03
	F1._wc = 0.0; F1._wb = 0.6
	F1.la = Vector3(0.35, -0.85, 0.2); F1.lf = Vector3(0.1, -0.5, 0.75); F1.lh = Vector3(0.05, -0.4, 0.8)
	F1.lfg = _ABRE
	var FI := F1.duplicate()
	FI.hip = 0.44; FI.bend = 5.0; FI.twist = -12.0; FI.pyaw = -4.0; FI.hx = -0.04; FI.roll = -1.0
	FI.head = 8.0; FI.neck = 3.0; FI.eyes = Vector2(0.0, -3.0)
	FI._wb = 1.0; FI._sb = 0.0
	FI.lfg = _BAI
	var FI2 := FI.duplicate()
	FI2.hip = 0.443; FI2.bend = 4.0; FI2.twist = -11.0
	# embainha: a lâmina volta pela frente (varrendo para a esquerda) e entra na bainha
	var E0 := FI2.duplicate()
	E0.hip = 0.47; E0.bend = 4.0; E0.twist = -16.0; E0.pyaw = -6.0; E0.hx = -0.03; E0.head = 4.0; E0.neck = 1.0
	E0.eyes = Vector2.ZERO
	var E1 := E0.duplicate()
	E1.hip = 0.5; E1.bend = 6.0; E1.twist = 20.0; E1.pyaw = 2.0; E1.hx = -0.01; E1.roll = 0.0; E1.head = 2.0
	E1._sb = 0.4
	var E2 := E1.duplicate()
	E2.hip = 0.512; E2.bend = 6.0; E2.twist = 18.0; E2.pyaw = 0.0; E2.hx = 0.0
	E2._sb = 0.0
	var E3 := E2.duplicate()
	E3.hip = 0.522; E3.bend = 4.0; E3.twist = 12.0
	var keys := [[0.0, B], [0.14, A0], [0.42, PR], [0.58, ST], [0.72, D1], [0.95, D2], [1.1, D3], [1.3, J1],
		[1.46, JO], [1.6, JO2], [1.7, AN], [1.98, C1], [2.06, C1o], [2.28, C1b], [2.4, R1], [2.5, RC], [2.785, C2],
		[2.86, C2o], [3.02, F1], [3.2, FI], [3.9, FI2], [4.06, E0], [4.3, E1], [4.48, E2], [4.62, E3], [LEN, B]]
	var P := PO._seq_t(keys, t)
	# pés: passos (o pé sai do chão, vai e pousa)
	var r0: Vector3 = B.rfoot
	var rA := Vector3(-0.04, 0.0, 0.065)
	var rB := Vector3(-0.14, 0.0, 0.055)
	P.rfoot = _passo(t, [[0.05, 0.32, r0, rA], [2.86, 3.12, rA, rB], [4.46, 4.78, rB, r0]])
	P.rheel = _calc(t, [[0.05, 0.32], [2.86, 3.12], [4.46, 4.78]])
	# mão direita: abre um pouco antes de pegar o cabo
	if t < 0.42:
		var k := smoothstep(0.1, 0.3, t) * (1.0 - smoothstep(0.32, 0.45, t))
		P.rfg = PO._lerp_arr(P.rfg, _ABRE, k)
	# respiração por cima (some no começo e no fim); na pose final, mais funda
	var env := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(4.7, LEN, t))
	var fu := smoothstep(3.1, 3.3, t) * (1.0 - smoothstep(3.8, 3.95, t))
	var b := sin(TAU * (t - 3.2) / 1.6)
	P.bend = float(P.bend) - (0.6 + 0.8 * fu) * b * env
	P.neck = float(P.neck) + (0.3 + 0.5 * fu) * b * env
	P.hip = float(P.hip) + 0.002 * fu * b
	return P

## pé que dá um passo: [t0, t1, de, para]; sobe 6 cm no meio e só anda com ele no ar
static func _passo(t: float, S: Array) -> Vector3:
	var p: Vector3 = S[0][2]
	for s in S:
		if t <= float(s[0]):
			return p
		if t < float(s[1]):
			var k := (t - float(s[0])) / (float(s[1]) - float(s[0]))
			var q: Vector3 = (s[2] as Vector3).lerp(s[3], smoothstep(0.2, 0.8, k))
			return q + Vector3(0.0, 0.06 * sin(PI * k), 0.0)
		p = s[3]
	return p

## calcanhar sobe um pouco durante o passo
static func _calc(t: float, S: Array) -> float:
	for s in S:
		if t > float(s[0]) and t < float(s[1]):
			var k := (t - float(s[0])) / (float(s[1]) - float(s[0]))
			return 14.0 * sin(PI * k)
	return 0.0

# ---------------- katana e mãos (IK) ----------------
## tangente da chave i (Catmull-Rom com os tempos; zero nas chaves de parada)
static func _tan(i: int, c: int) -> Vector3:
	if i == 0 or i == KAT.size() - 1 or KAT[i][7]:
		return Vector3.ZERO
	var a: Array = KAT[i - 1]
	var b: Array = KAT[i + 1]
	return ((b[c] as Vector3) - (a[c] as Vector3)) / (float(b[0]) - float(a[0]))

## valor (coluna c) das chaves da katana no tempo t (Hermite)
static func _kv(t: float, c: int) -> Vector3:
	if t <= float(KAT[0][0]):
		return KAT[0][c]
	for i in KAT.size() - 1:
		var a: Array = KAT[i]
		var b: Array = KAT[i + 1]
		if t <= float(b[0]):
			var h: float = float(b[0]) - float(a[0])
			var s: float = (t - float(a[0])) / h
			var s2 := s * s
			var s3 := s2 * s
			return (a[c] as Vector3) * (2.0 * s3 - 3.0 * s2 + 1.0) + _tan(i, c) * h * (s3 - 2.0 * s2 + s) \
				+ (b[c] as Vector3) * (3.0 * s2 - 2.0 * s3) + _tan(i + 1, c) * h * (s3 - s2)
	return KAT[KAT.size() - 1][c]

## âncora da mão como em gesto_obj.gd (_mao), no espaço do esqueleto
static func _ancora(esq: bool) -> Transform3D:
	var D = PO._D
	var s := "Left" if esq else "Right"
	var w: Vector3 = D.wpos[s + "Hand"]
	var i: Vector3 = D.wpos[s + "HandIndex1"]
	var m: Vector3 = D.wpos[s + "HandMiddle1"]
	var p: Vector3 = D.wpos[s + "HandPinky1"]
	var f := (m - w).normalized()
	var a := i - p
	a = (a - f * a.dot(f)).normalized()
	var n := (i - w).cross(p - w).normalized()
	if esq:
		n = -n
	return Transform3D(Basis(a.cross(f), a, f), w + (m - w) * 0.62 + n * (0.028 / PO._unit))

## braço de 2 ossos: direções do braço e do antebraço para o punho chegar em W (o cotovelo vai para o lado de pole)
static func _ik(S: Vector3, W: Vector3, L1: float, L2: float, pole: Vector3) -> Array:
	var v := W - S
	var dl := v.length()
	var d := clampf(dl, absf(L1 - L2) + 0.001, L1 + L2 - 0.001)
	var vn := v / maxf(dl, 0.0001)
	var pp := pole - vn * pole.dot(vn)
	if pp.length() < 0.0001:
		pp = Vector3.DOWN - vn * vn.y
	pp = pp.normalized()
	var a := (L1 * L1 + d * d - L2 * L2) / (2.0 * d)
	var h := sqrt(maxf(0.0, L1 * L1 - a * a))
	var E := S + vn * a + pp * h
	return [(E - S).normalized(), (S + vn * d - E).normalized(), E]

## lado natural do cotovelo: onde o antebraço fica na direção da mão (punho reto), mais um empurrão "vies"
static func _polo(S: Vector3, W: Vector3, zh: Vector3, L2: float, vies: Vector3) -> Vector3:
	var vn := (W - S).normalized()
	var e := (W - zh * L2) - S
	e = e - vn * e.dot(vn)
	return (e.normalized() if e.length() > 0.0001 else Vector3.ZERO) + vies

## quanto o punho está torto: desvio para o lado do mínimo (+) ou do polegar e dobra para a palma/costas
static func _custo(B: Basis, f: Vector3, esq: bool) -> float:
	var fl := B.transposed() * f
	var dev := rad_to_deg(atan2(fl.y, fl.z))
	var flex := rad_to_deg(atan2(-fl.x * (-1.0 if esq else 1.0), fl.z))
	return pow((dev - 8.0) / 22.0, 2.0) + pow(flex / 45.0, 2.0)

## mão num cabo/bainha (eixo A passando pela origem do quadro B0): a mão pode girar em volta do eixo; escolhe o
## giro com o punho mais natural, perto de b0 graus (larg = quanto pode fugir de b0), e devolve
## [braço, antebraço, base da mão]
static func _busca(S: Vector3, O: Vector3, B0: Basis, A: Vector3, off: Vector3, L1: float, L2: float, vies: Vector3,
		b0: float, larg: float, tronco: Array, esq: bool) -> Array:
	var melhor: Array = []
	var cs := []
	for i in 9:
		cs.append(b0 + larg * (-1.0 + 0.25 * i))
	var passo := larg * 0.125
	for r in 4:
		for be in cs:
			var Bq := Basis(Quaternion(A, deg_to_rad(be))) * B0
			var W := O - Bq * off
			var ik := _ik(S, W, L1, L2, _polo(S, W, Bq.z, L2, vies))
			var c := _custo(Bq, ik[1], esq) + pow((be - b0) / larg, 2.0) + _dentro(ik[2], tronco)
			if melhor.is_empty() or c < float(melhor[0]):
				melhor = [c, be, ik[0], ik[1], Bq]
		cs = [float(melhor[1]) - passo, float(melhor[1]) + passo]
		passo *= 0.5
	return [melhor[2], melhor[3], melhor[4]]

## castigo para o cotovelo entrando no tronco (eixo do quadril ao pescoço)
static func _dentro(E: Vector3, tronco: Array) -> float:
	var a: Vector3 = tronco[0]
	var b: Vector3 = tronco[1]
	var ab := b - a
	var k := clampf((E - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var d := (E - (a + ab * k)).length() * PO._unit
	return pow(maxf(0.0, 0.2 - d) / 0.03, 2.0)

## ângulo (com sinal, em volta de z) de ya para yt
static func _giro(ya: Vector3, yt: Vector3, z: Vector3) -> float:
	var a := (ya - z * ya.dot(z)).normalized()
	var b := (yt - z * yt.dot(z)).normalized()
	return atan2(z.dot(a.cross(b)), a.dot(b))

## quadro da mão (âncora) a partir da lâmina e do fio: a pegada gira ALFA em X
static func _quadro(Yk: Vector3, Zk: Vector3, o: Vector3) -> Transform3D:
	Yk = Yk.normalized()
	Zk = (Zk - Yk * Yk.dot(Zk)).normalized()
	var ca := cos(deg_to_rad(ALFA))
	var sa := sin(deg_to_rad(ALFA))
	var Yh := Yk * ca - Zk * sa
	var Zh := Yk * sa + Zk * ca
	return Transform3D(Basis(Yh.cross(Zh), Yh, Zh), o)

## eixo da lâmina (para onde ela aponta) a partir do quadro da mão
static func _eixo(B: Basis) -> Vector3:
	return (B.y * cos(deg_to_rad(ALFA)) + B.z * sin(deg_to_rad(ALFA))).normalized()

static func _maos(P: Dictionary, t: float) -> void:
	var wr: float = P._wr
	var wb: float = P._wb
	var wc: float = P._wc
	var wl := clampf(wb + wc, 0.0, 1.0)
	if wr <= 0.001 and wl <= 0.001:
		return
	var D = PO._D
	var un: float = PO._unit
	# os braços são escritos no espaço do balanço ("sway"); a katana e a bainha giram com o quadril (sway + pyaw)
	var yi := Quaternion(Vector3.UP, deg_to_rad(float(P.sway))).inverse()
	var yq := Quaternion(Vector3.UP, deg_to_rad(float(P.sway) + float(P.pyaw)))
	PO._apply(P)
	var hip: Vector3 = D.wpos["Hips"]
	var tronco := [D.wpos["Hips"], D.wpos["Neck"]]
	var Ar := _ancora(false)
	var Al := _ancora(true)
	var offr: Vector3 = Ar.basis.transposed() * (Ar.origin - (D.wpos["RightHand"] as Vector3))
	var offl: Vector3 = Al.basis.transposed() * (Al.origin - (D.wpos["LeftHand"] as Vector3))
	var L1r: float = ((D.wpos["RightForeArm"] as Vector3) - (D.wpos["RightArm"] as Vector3)).length()
	var L2r: float = ((D.wpos["RightHand"] as Vector3) - (D.wpos["RightForeArm"] as Vector3)).length()
	var L1l: float = ((D.wpos["LeftForeArm"] as Vector3) - (D.wpos["LeftArm"] as Vector3)).length()
	var L2l: float = ((D.wpos["LeftHand"] as Vector3) - (D.wpos["LeftForeArm"] as Vector3)).length()
	var Q := P.duplicate()
	# mão direita: segue a katana (o quadro sai das chaves)
	var R0 := _quadro(yq * _kv(t, 2), yq * _kv(t, 3), hip + yq * (_kv(t, 1) / un))
	var ir := _busca(D.wpos["RightArm"], R0.origin, R0.basis, _eixo(R0.basis), offr, L1r, L2r, yq * _kv(t, 4), 0.0,
		GIRO_D, tronco, false)
	var R := Transform3D(ir[2] as Basis, R0.origin)
	Q.ra = yi * (ir[0] as Vector3); Q.rf = yi * (ir[1] as Vector3); Q.rh = yi * R.basis.z
	Q.rtw = 0.0
	if wr > 0.001:
		for it in 3:
			PO._apply(Q)
			var a1 := _ancora(false)
			Q.rtw = float(Q.rtw) + rad_to_deg(_giro(a1.basis.y, R.basis.y, a1.basis.z))
	# mão esquerda: na bainha (quadril) e/ou no cabo, logo abaixo da mão direita de verdade
	if wl > 0.001:
		var y0: Vector3 = yq * (KAT[0][2] as Vector3).normalized()
		var Lb := _quadro(-y0, yq * Vector3(0.2, -0.85, 0.45), hip + yq * ((KAT[0][1] as Vector3) / un) + y0 * ((BAINHA + SAYA * float(P._sb)) / un))
		var L := Lb
		var A := y0
		if wc > 0.001:
			PO._apply(Q)
			var Ra := _ancora(false)
			var ax := _eixo(Ra.basis)
			var Lc := Transform3D(Ra.basis, Ra.origin + ax * (MAO2 / un))
			var k := wc / maxf(0.0001, wb + wc)
			L = Lb.interpolate_with(Lc, k)
			A = y0.slerp(ax, k)
		var il := _busca(D.wpos["LeftArm"], L.origin, L.basis, A.normalized(), offl, L1l, L2l, yq * _kv(t, 5),
			float(_kv(t, 6).x), 90.0, tronco, true)
		var LB: Basis = il[2]
		Q.la = yi * (il[0] as Vector3); Q.lf = yi * (il[1] as Vector3); Q.lh = yi * LB.z
		Q.ltw = 0.0
		for it in 3:
			PO._apply(Q)
			var a2 := _ancora(true)
			Q.ltw = float(Q.ltw) - rad_to_deg(_giro(a2.basis.y, LB.y, a2.basis.z))
	P.ra = (P.ra as Vector3).lerp(Q.ra, wr)
	P.rf = (P.rf as Vector3).lerp(Q.rf, wr)
	P.rh = (P.rh as Vector3).lerp(Q.rh, wr)
	P.rtw = lerpf(float(P.rtw), float(Q.rtw), wr)
	P.la = (P.la as Vector3).lerp(Q.la, wl)
	P.lf = (P.lf as Vector3).lerp(Q.lf, wl)
	P.lh = (P.lh as Vector3).lerp(Q.lh, wl)
	P.ltw = lerpf(float(P.ltw), float(Q.ltw), wl)
