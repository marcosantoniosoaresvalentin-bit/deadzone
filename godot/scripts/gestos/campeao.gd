## "Campeão" (comemoração com troféu holográfico, 4,8 s):
## 0-0,45 junta as mãos na frente do peito, palmas uma para a outra, olhando para elas; 0,5-0,9 o troféu
## materializa entre as mãos, que fecham nas alças (0,64-0,77) e sentem o peso; 0,86-1,02 impulso (abaixa um pouco);
## 1,02-1,35 ergue num arco pela frente até bem alto, braços esticados, peito para cima, na ponta dos pés, a cabeça
## seguindo o troféu; 1,5-2,42 sacode duas vezes lá em cima (batidas em 1,76 e 2,16), o corpo vibrando; 2,42-2,82
## desce até o peito e 2,82-3,3 mostra para a frente, orgulhoso (inclina o troféu para quem olha, vira para um lado
## e para o outro); 3,3-3,5 a direita passa da alça para a haste, 3,55 a esquerda solta e fecha o punho; 3,56-3,84
## ergue só com a direita, a esquerda comemora em punho (3,74 e 3,98); 4,1-4,38 o troféu some lá em cima;
## 4,3-4,8 o braço desce pelo lado e volta à pose parada.
## As mãos seguram o troféu de verdade: a cada quadro os braços são calculados (IK de dois ossos) para o meio da
## pegada (a âncora "rh"/"lh" de scripts/gesto_obj.gd) cair na alça ou na haste, com o polegar ao longo dela.
extends RefCounted

const PO = preload("res://scripts/poses.gd")
const CLIP := "Emote_Campeao"
const LEN := 4.8
## mãos segurando objeto ([início, fim (s), "r"/"l"/"rl", "fixa"/"leva"]): no corpo feminino o ajuste dos braços
## (_clr_pega em scripts/poses.gd) mantém a pegada nessas horas
const PEGA := [[0.6, 3.56, "rl", "leva"], [3.56, 4.4, "r", "leva"]]
const ICONE := 1.42
const ALCA := 0.143          # meia distância entre as mãos nas alças (m)
const ALCA_Y := 0.012        # altura do meio da alça (espaço do troféu)
const HASTE := Vector3(0, -0.15, 0)    # onde a mão direita segura a haste
const OBJ = preload("res://scripts/gestos/obj_campeao.gd").OBJ   # dados do objeto em arquivo separado (a partida não carrega a animação)

const _ABERTA := [0.12, 0.1, 0.12, 0.16, 0.2]
const _CONCHA := [0.18, 0.22, 0.28, 0.33, 0.38]
const _PEGA := [0.55, 0.9, 0.93, 0.93, 0.9]
const _PUNHO := [0.6, 0.95, 0.95, 0.95, 0.95]

static func pose(u: float) -> Dictionary:
	var t := u * LEN
	var B := PO.idle_base()
	B["eyes"] = Vector2.ZERO
	B["rtw"] = 0.0
	B["ltw"] = 0.0
	# controle do troféu (sai do dicionário no fim): to = origem em relação ao meio dos ombros (m), tr = giro (graus:
	# x para a frente, y vira, z inclina de lado), er/el = para onde o cotovelo aponta, fr/ar e fl/al = dedos e
	# polegar de cada mão (no espaço do troféu), gr = a mão direita da alça (0) para a haste (1), aw = meia distância
	# entre as mãos, heel = na ponta dos pés (graus), olha = quanto a cabeça e os olhos seguem o troféu
	B["to"] = Vector3(0, -0.13, 0.3)
	B["tr"] = Vector3.ZERO
	B["er"] = Vector3(-1, -0.7, -0.3)
	B["el"] = Vector3(1, -0.7, -0.3)
	B["fr"] = Vector3(0.342, 0, 0.94)
	B["ar"] = Vector3(0, 1, 0)
	B["fl"] = Vector3(-0.342, 0, 0.94)
	B["al"] = Vector3(0, 1, 0)
	B["gr"] = 0.0
	B["aw"] = ALCA
	B["heel"] = 0.0
	B["olha"] = 0.0
	# mãos subindo para a frente do peito, inspira
	var A1 := B.duplicate()
	A1.bend = -4.0
	A1.head = -4.0
	A1.eyes = Vector2(0, -6)
	A1.ra = PO._v(-0.25, -0.75, 0.6); A1.rf = PO._v(0.2, -0.1, 1.0); A1.rh = PO._v(0.25, 0.0, 1.0)
	A1.la = PO._v(0.25, -0.75, 0.6); A1.lf = PO._v(-0.2, -0.1, 1.0); A1.lh = PO._v(-0.25, 0.0, 1.0)
	A1.rfg = _CONCHA
	A1.lfg = _CONCHA
	A1.aw = 0.09
	A1.fr = Vector3(0.45, 0.35, 0.82)     # dedos seguindo o antebraço, polegares para cima
	A1.fl = Vector3(-0.45, 0.35, 0.82)
	A1.ar = Vector3(-0.168, 0.938, -0.308)
	A1.al = Vector3(0.168, 0.938, -0.308)
	A1.to = Vector3(0, -0.16, 0.3)
	# as mãos juntas na frente do peito, palmas uma para a outra (o troféu vai aparecer entre elas)
	var A2 := A1.duplicate()
	A2.aw = 0.045
	A2.to = Vector3(0, -0.09, 0.28)
	A2.bend = -3.0
	A2.neck = -4.0
	A2.head = -14.0
	A2.eyes = Vector2(0, -10)
	A2.hip = float(B.hip) - 0.004
	# fecha as mãos nas alças
	var A3 := A2.duplicate()
	A3.aw = ALCA
	A3.fr = B.fr; A3.fl = B.fl; A3.ar = B.ar; A3.al = B.al
	A3.rfg = _PEGA
	A3.lfg = _PEGA
	A3.to = Vector3(0, -0.12, 0.3)
	A3.head = -12.0
	A3.olha = 0.45
	# sente o peso (já sólido)
	var A4 := A3.duplicate()
	A4.to = Vector3(0, -0.145, 0.3)
	A4.hip = float(B.hip) - 0.009
	A4.head = -9.0
	A4.eyes = Vector2(0, -6)
	A4.olha = 0.55
	# impulso: abaixa o troféu e o corpo
	var A5 := A4.duplicate()
	A5.to = Vector3(0, -0.2, 0.27)
	A5.hip = float(B.hip) - 0.03
	A5.bend = 5.0
	A5.neck = 0.0
	A5.head = -2.0
	A5.eyes = Vector2(0, 0)
	A5.olha = 0.65
	A5.er = Vector3(-1, -0.5, -0.5)
	A5.el = Vector3(1, -0.5, -0.5)
	# lá em cima: braços esticados, peito para cima, na ponta dos pés, olhando para o troféu
	var U := A5.duplicate()
	U.to = Vector3(0, 0.45, 0.235)
	U.hip = float(B.hip)
	U.heel = 22.0
	U.bend = -14.0
	U.neck = 10.0
	U.head = 20.0
	U.eyes = Vector2(0, 12)
	U.olha = 1.0
	U.er = Vector3(-1, -0.1, 0.4)
	U.el = Vector3(1, -0.1, 0.4)
	U.fr = Vector3(0.25, 0.75, 0.6)
	U.fl = Vector3(-0.25, 0.75, 0.6)
	U.ar = Vector3(0.7, 0.7, 0.0)
	U.al = Vector3(-0.7, 0.7, 0.0)
	var U2 := U.duplicate()
	U2.to = Vector3(0, 0.42, 0.23)
	U2.heel = 15.0
	U2.bend = -10.0
	# lá em cima, sacudindo (as sacudidas vão por cima, em _sacode)
	var S3 := U2.duplicate()
	S3.to = Vector3(0, 0.425, 0.225)
	# mostra para a frente na altura do peito, orgulhoso
	var M1 := A4.duplicate()
	M1.to = Vector3(0, -0.1, 0.44)
	M1.hip = float(B.hip)
	M1.bend = -1.0
	M1.neck = 0.0
	M1.head = 1.0
	M1.eyes = Vector2(0, 3)
	M1.er = Vector3(-1, -0.6, -0.2)
	M1.el = Vector3(1, -0.6, -0.2)
	M1.olha = 0.0
	var M2 := M1.duplicate()      # orgulhoso: peito para fora, queixo para cima, mostra para um lado
	M2.to = Vector3(0, -0.11, 0.4)
	M2.bend = -8.0
	M2.neck = -2.0
	M2.head = 8.0
	M2.twist = 6.0
	M2.tr = Vector3(0, 6, 0)
	M2.hyaw = 3.0
	M2.hx = -0.01
	var M3 := M2.duplicate()      # ...e para o outro
	M3.to = Vector3(0, -0.1, 0.37)
	M3.twist = -3.0
	M3.tr = Vector3(0, -3, 0)
	M3.hyaw = -2.0
	M3.head = 6.0
	# troca de mão: a direita vai da alça para a haste
	var T1 := M3.duplicate()
	T1.rfg = _ABERTA
	T1.head = -6.0
	T1.eyes = Vector2(0, -6)
	var T2 := T1.duplicate()
	T2.gr = 1.0
	T2.fr = Vector3(0.5, 0, 0.866)
	T2.ar = Vector3(0, 1, 0)
	T2.rfg = _PUNHO
	T2.er = Vector3(-1, 0.1, -0.4)
	var T3 := T2.duplicate()
	T3.lfg = _ABERTA
	# ergue só com a direita (a esquerda comemora por cima, em _punho_esq)
	var R1 := T3.duplicate()
	R1.to = Vector3(-0.17, 0.55, 0.2)
	R1.er = Vector3(-0.4, 0.4, -0.8)
	R1.tr = Vector3(-20, 0, -6)
	R1.heel = 14.0
	R1.bend = -8.0
	R1.twist = 4.0
	R1.neck = 6.0
	R1.head = 12.0
	R1.hyaw = -10.0
	R1.eyes = Vector2(-4, 8)
	R1.olha = 1.0
	R1.la = B.la; R1.lf = B.lf; R1.lh = B.lh
	R1.lfg = B.lfg
	var R2 := R1.duplicate()
	R2.olha = 0.0
	R2.head = 6.0
	R2.hyaw = -2.0
	R2.eyes = Vector2(0, 3)
	R2.neck = 2.0
	var R3 := R2.duplicate()     # segura lá em cima enquanto o troféu some
	R3.heel = 8.0
	R3.bend = -5.0
	R3.head = 4.0
	var E1 := R2.duplicate()
	E1.rfg = _ABERTA
	E1.heel = 0.0
	E1.bend = -4.0
	E1.to = Vector3(-0.34, 0.12, 0.2)
	E1.er = Vector3(-0.6, -0.6, -0.5)
	E1.ra = PO._v(-0.6, -0.55, 0.2); E1.rf = PO._v(-0.25, -0.75, 0.45); E1.rh = PO._v(-0.15, -0.85, 0.4)
	var keys := [[0.0, B], [0.2, A1], [0.45, A2], [0.52, A2], [0.74, A3], [0.86, A4], [1.02, A5], [1.35, U],
		[1.5, U2], [2.42, S3], [2.82, M1], [3.02, M2], [3.3, M3],
		[3.38, T1], [3.5, T2], [3.56, T3], [3.84, R1], [4.12, R2], [4.3, R3], [4.52, E1], [LEN, B]]
	var P := PO._seq_t(keys, t)
	# as mãos fecham nas alças quando elas aparecem (0,64-0,77)
	if t > 0.52 and t < 0.86:
		var kf := smoothstep(0.64, 0.77, t)
		P.rfg = PO._lerp_arr(_CONCHA, _PEGA, kf)
		P.lfg = PO._lerp_arr(_CONCHA, _PEGA, kf)
	# ergue com arranque forte (depois do impulso) e chegada suave lá em cima (1,02-1,35)
	if t > 1.02 and t < 1.35:
		var x := (t - 1.02) / 0.33
		var e := 0.5 * smoothstep(0.0, 1.0, x) + 0.5 * (1.0 - pow(1.0 - x, 3.0))
		P.to = (A5.to as Vector3).lerp(U.to, e) + Vector3(0, 0, 0.12 * sin(PI * e))    # num arco pela frente
		var eh := smoothstep(0.0, 0.5, x)     # as mãos viram antes (o punho acompanha o antebraço)
		P.fr = (A5.fr as Vector3).lerp(U.fr, eh)
		P.fl = (A5.fl as Vector3).lerp(U.fl, eh)
		P.ar = (A5.ar as Vector3).lerp(U.ar, eh)
		P.al = (A5.al as Vector3).lerp(U.al, eh)
	# a direita sobe o troféu num arco: primeiro para o lado e para a frente, depois para cima (3,56-3,84)
	if t > 3.56 and t < 3.84:
		var a0: Vector3 = T3.to
		var a1: Vector3 = R1.to
		P.to = Vector3(lerpf(a0.x, a1.x, smoothstep(3.56, 3.74, t)), lerpf(a0.y, a1.y, smoothstep(3.6, 3.84, t)),
			lerpf(a0.z, a1.z, smoothstep(3.56, 3.84, t)) + 0.1 * sin(PI * smoothstep(3.56, 3.84, t)))
	# a direita só abre depois que a haste sumiu (4,28-4,42)
	if t > 4.12 and t < 4.5:
		P.rfg = PO._lerp_arr(_PUNHO, _ABERTA, smoothstep(4.28, 4.42, t))
	_sacode(P, t, float(B.hip))
	_punho_esq(P, t, B)
	_ponta(P)
	P = PO._alive(P, t)
	var wr := smoothstep(0.08, 0.45, t) * (1.0 - smoothstep(4.34, 4.68, t))
	var wl := smoothstep(0.08, 0.45, t) * (1.0 - smoothstep(3.55, 3.66, t))
	_maos(P, t, wr, wl)
	for k in ["to", "tr", "er", "el", "fr", "ar", "fl", "al", "gr", "aw", "heel", "olha"]:
		P.erase(k)
	return P

## duas sacudidas lá em cima (batidas em SACODE): desce dobrando cotovelos e joelhos, sobe com força até um
## pouco acima e assenta; o troféu inclina para um lado em cada uma; o corpo treme de alegria entre 1,45 e 2,5
const SACODE := [1.76, 2.16]
static func _sacode(P: Dictionary, t: float, hip0: float) -> void:
	if t < 1.45 or t > 2.5:
		return
	var dy := 0.0
	var lado := 0.0
	var ag := 0.0
	for i in SACODE.size():
		var t0: float = SACODE[i]
		if t < t0 - 0.26 or t > t0 + 0.2:
			continue
		var y := 0.0
		if t < t0 - 0.12:
			y = -smoothstep(t0 - 0.26, t0 - 0.12, t)
		elif t < t0:
			var k := (t - (t0 - 0.12)) / 0.12
			y = lerpf(-1.0, 0.12, k * k)
		else:
			y = 0.12 * (1.0 - smoothstep(t0, t0 + 0.2, t))
		dy += y
		ag += maxf(0.0, -y)
		lado += (1.0 if i == 0 else -1.0) * sin(PI * clampf((t - (t0 - 0.2)) / 0.4, 0.0, 1.0))
	P.to = (P.to as Vector3) + Vector3(0.06 * lado, 0.1 * dy - 0.025 * absf(lado), -0.02 * dy)
	P.tr = (P.tr as Vector3) + Vector3(0, 0, -7.0 * lado)
	P.hip = float(P.hip) - 0.02 * ag
	P.heel = float(P.heel) * (1.0 - 0.75 * ag)
	P.bend = float(P.bend) + 5.0 * ag
	P.head = float(P.head) - 5.0 * ag
	P.neck = float(P.neck) + 3.0 * maxf(0.0, dy)
	var env := smoothstep(1.45, 1.6, t) * (1.0 - smoothstep(2.3, 2.5, t))
	var v := sin(TAU * 5.0 * (t - 1.45))
	P.twist = float(P.twist) + 2.5 * v * env
	P.to = (P.to as Vector3) + Vector3(0.012 * v, 0.006 * cos(TAU * 5.0 * (t - 1.45)), 0) * env
	P.roll = float(P.roll) + 1.2 * v * env
	P.hyaw = float(P.get("hyaw", 0.0)) - 3.0 * v * env

## a esquerda, depois de soltar o troféu: punho fechado puxando para baixo duas vezes (3,74 e 3,98) e volta
static func _punho_esq(P: Dictionary, t: float, B: Dictionary) -> void:
	if t < 3.5 or t > 4.6:
		return
	var C := {"la": PO._v(0.75, -0.55, 0.2), "lf": PO._v(0.0, 1.0, 0.12), "lh": PO._v(-0.05, 1.0, 0.1), "lfg": _PUNHO}
	var Y := {"la": PO._v(0.3, -0.85, -0.35), "lf": PO._v(0.08, 0.35, 0.95), "lh": PO._v(0.0, 0.6, 0.8), "lfg": _PUNHO}
	var R := {"la": B.la, "lf": B.lf, "lh": B.lh, "lfg": B.lfg}
	var Q := PO._seq_t([[3.5, C], [3.66, C], [3.74, Y], [3.86, C], [3.98, Y], [4.18, Y], [4.6, R]], t)
	for k in Q:
		P[k] = Q[k]
	if t < 3.7:
		P.lfg = PO._lerp_arr(PO._lerp_arr(_PEGA, _ABERTA, smoothstep(3.5, 3.56, t)), _PUNHO, smoothstep(3.58, 3.68, t))

## na ponta dos pés: os calcanhares sobem "heel" graus e o quadril sobe junto (a perna não dobra nem estica)
static func _ponta(P: Dictionary) -> void:
	var h: float = P.heel
	P.lheel = h
	P.rheel = h
	if h <= 0.0 or not PO._toe_dir.has("Left"):
		return
	var r: Vector3 = PO._toe_dir["Left"]
	var e0 := asin(clampf(-r.y, -1.0, 1.0))
	var fl: float = PO._foot_len["Left"]
	var sobe := fl * (sin(e0 + deg_to_rad(h)) - sin(e0))
	P.hip = float(P.hip) + sobe / PO._H

## giro do troféu nas chaves do OBJ (só nos trechos "maos": inclinar para a frente ao mostrar), como gesto_obj.gd
static func _giro_obj(t: float) -> float:
	var K: Array = OBJ.chaves
	var i := 0
	while i < K.size() - 1 and t > float(K[i + 1][0]):
		i += 1
	var a: Array = K[i]
	var b: Array = K[mini(i + 1, K.size() - 1)]
	if String(a[1]) != "maos" or String(b[1]) != "maos":
		return 0.0
	var k := 0.0
	if float(b[0]) > float(a[0]):
		k = smoothstep(0.0, 1.0, clampf((t - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0))
	return lerpf((a[3] as Vector3).x, (b[3] as Vector3).x, k)

## âncora da mão fechada (igual a _mao() de scripts/gesto_obj.gd), no espaço do esqueleto
static func _ancora(D, s: String, un: float) -> Transform3D:
	var w: Vector3 = D.wpos[s + "Hand"]
	var i: Vector3 = D.wpos[s + "HandIndex1"]
	var m: Vector3 = D.wpos[s + "HandMiddle1"]
	var p: Vector3 = D.wpos[s + "HandPinky1"]
	var f := (m - w).normalized()
	var a := i - p
	a = (a - f * a.dot(f)).normalized()
	var n := (i - w).cross(p - w).normalized()
	if s == "Left":
		n = -n
	return Transform3D(Basis(a.cross(f), a, f), w + (m - w) * 0.62 + n * (0.028 / un))

## braço de dois ossos: cotovelo pela lei dos cossenos, apontando para "pole"
static func _ik2(S: Vector3, W: Vector3, L1: float, L2: float, pole: Vector3) -> Array:
	var v := W - S
	var d := clampf(v.length(), absf(L1 - L2) + 0.001, L1 + L2 - 0.001)
	var vn := v.normalized()
	var p := (pole - vn * pole.dot(vn)).normalized()
	var a := (L1 * L1 + d * d - L2 * L2) / (2.0 * d)
	var h := sqrt(maxf(0.0, L1 * L1 - a * a))
	var E := S + vn * a + p * h
	return [(E - S).normalized(), (S + vn * d - E).normalized()]

## as mãos no troféu: calcula onde ele está (meio dos ombros + "to", giro "tr" e o do OBJ), onde cada mão pega
## (alças, haste) e os braços para chegar lá; o polegar é acertado girando o antebraço (rtw/ltw)
static func _maos(P: Dictionary, t: float, wr: float, wl: float) -> void:
	if (wr <= 0.001 and wl <= 0.001) or PO._D == null:
		return
	var D = PO._D
	var un: float = PO._unit
	var yb := Basis(Vector3.UP, deg_to_rad(float(P.sway)))
	var yi := yb.inverse()
	var tr: Vector3 = P.tr
	var X: Vector3 = Basis(Vector3.UP, deg_to_rad(tr.y)) * (Basis(Vector3.BACK, deg_to_rad(tr.z)) * Vector3.RIGHT)
	var Y := (Vector3.UP - X * Vector3.UP.dot(X)).normalized()
	var bt: Basis = yb * Basis(X, Y, X.cross(Y)) * Basis(Vector3.RIGHT, deg_to_rad(tr.x + _giro_obj(t)))
	PO._apply(P)
	var sm: Vector3 = ((D.wpos["RightArm"] as Vector3) + (D.wpos["LeftArm"] as Vector3)) * 0.5
	var o: Vector3 = sm + yb * ((P.to as Vector3) / un)
	# cabeça e olhos no troféu (neste esqueleto os ombros são filhos do pescoço: quem mais vira é a cabeça, e o
	# esqueleto é refeito antes do IK)
	var olha: float = P.olha
	if olha > 0.001:
		var ol: Vector3 = D.wpos["Head"]
		if D.wpos.has("Bip01_LEye") and D.wpos.has("Bip01_REye"):
			ol = ((D.wpos["Bip01_LEye"] as Vector3) + (D.wpos["Bip01_REye"] as Vector3)) * 0.5
		var dv: Vector3 = yi * (o + bt * (Vector3(0, 0.03, 0) / un) - ol)
		var el := rad_to_deg(atan2(dv.y, Vector2(dv.x, dv.z).length()))
		var gy := clampf(rad_to_deg(atan2(dv.x, dv.z)), -40.0, 40.0)
		var resto := el + float(P.bend)
		P.neck = lerpf(float(P.neck), 0.2 * resto, olha)
		P.head = lerpf(float(P.head), 0.65 * resto, olha)
		P.eyes = (P.eyes as Vector2).lerp(Vector2(clampf(0.25 * gy, -12.0, 12.0), clampf(0.15 * resto, -12.0, 14.0)), olha)
		P.hyaw = lerpf(float(P.get("hyaw", 0.0)), 0.75 * gy - 0.1 * float(P.twist), olha)
		PO._apply(P)
		sm = ((D.wpos["RightArm"] as Vector3) + (D.wpos["LeftArm"] as Vector3)) * 0.5
		o = sm + yb * ((P.to as Vector3) / un)
	var aw: float = P.aw
	var gr: float = P.gr
	var p0 := Vector3(-aw, ALCA_Y, 0)
	var c := Vector3(-0.13, -0.13, 0.05)
	var pr: Vector3 = p0 * (1.0 - gr) * (1.0 - gr) + c * 2.0 * gr * (1.0 - gr) + HASTE * gr * gr
	var al := []
	if wr > 0.001:
		al.append(["r", "Right", o + bt * (pr / un), bt * (P.fr as Vector3), bt * (P.ar as Vector3),
			yb * (P.er as Vector3), wr])
	if wl > 0.001:
		al.append(["l", "Left", o + bt * (Vector3(aw, ALCA_Y, 0) / un), bt * (P.fl as Vector3), bt * (P.al as Vector3),
			yb * (P.el as Vector3), wl])
	var chave := {}
	for x in al:
		var k: String = x[0]
		chave[k] = [P[k + "a"], P[k + "f"], P[k + "h"], P[k + "tw"]]
	# 0: braço pelo IK com a pegada estimada; 1, 2, 4: só gira o antebraço (o polegar vai para onde se pede);
	# 3, 5: corrige onde a pegada caiu e refaz o IK
	var W := {}
	for it in 6:
		if it > 0:
			PO._apply(P)
		for x in al:
			var k: String = x[0]
			var s: String = x[1]
			var G: Vector3 = x[2]
			var f: Vector3 = (x[3] as Vector3).normalized()
			var a: Vector3 = x[4]
			a = (a - f * a.dot(f)).normalized()
			if it == 0:
				var hl := ((D.wpos[s + "HandMiddle1"] as Vector3) - (D.wpos[s + "Hand"] as Vector3)).length()
				var n := a.cross(f) * (1.0 if s == "Right" else -1.0)
				W[k] = G - f * (hl * 0.62) - n * (0.028 / un)
			else:
				var A := _ancora(D, s, un)
				if it == 3 or it == 5:
					W[k] = (W[k] as Vector3) + (G - A.origin)
				else:
					var ac := A.basis.y
					var ph := atan2(f.dot(ac.cross(a)), ac.dot(a))
					P[k + "tw"] = float(P[k + "tw"]) + rad_to_deg(ph) * (1.0 if s == "Right" else -1.0)
					continue
			var S: Vector3 = D.wpos[s + "Arm"]
			var L1 := ((D.wpos[s + "ForeArm"] as Vector3) - S).length()
			var L2 := ((D.wpos[s + "Hand"] as Vector3) - (D.wpos[s + "ForeArm"] as Vector3)).length()
			var sol := _ik2(S, W[k], L1, L2, x[5])
			P[k + "a"] = yi * (sol[0] as Vector3)
			P[k + "f"] = yi * (sol[1] as Vector3)
			P[k + "h"] = yi * f
	for x in al:
		var k: String = x[0]
		var w: float = x[6]
		if w < 0.999:
			var ch: Array = chave[k]
			P[k + "a"] = (ch[0] as Vector3).lerp(P[k + "a"], w)
			P[k + "f"] = (ch[1] as Vector3).lerp(P[k + "f"], w)
			P[k + "h"] = (ch[2] as Vector3).lerp(P[k + "h"], w)
			P[k + "tw"] = lerpf(float(ch[3]), float(P[k + "tw"]), w)
