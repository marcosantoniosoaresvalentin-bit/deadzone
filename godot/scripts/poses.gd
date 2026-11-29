## POSES do Deadzone — animações feitas aqui, osso por osso (nada copiado de outro jogo):
## deitar/rastejar/levantar, agachar/andar agachado e pulo (impulso, no ar, aterrissagem).
##
## Cada pose é descrita no espaço do personagem em pé, de frente para +Z (esquerda = +X, cima = +Y):
##   lay   = quanto o corpo gira para a frente até ficar deitado (0 = em pé, 90 = deitado de bruços)
##   hip   = altura do quadril (fração da altura do corpo)
##   bend  = o tronco arqueia para trás (apoiado nos cotovelos), neck/head = cabeça levantada olhando à frente
##   sway/roll = o quadril balança e gira durante o rastejar; twist = o peito compensa
##   la/lf/lh, ra/rf/rh = direção do braço, antebraço e mão (esquerda/direita)
##   lu/ll/lt, ru/rl/rt = direção da coxa, canela e pé
##   lfoot/rfoot (opcional) = onde o pé fica (lado, altura, frente; em fração da altura do corpo, a partir
##       do lugar do pé em pé): a perna é calculada (IK) para o pé ficar ali, apoiado no chão mesmo com o
##       quadril baixo — usado no agachar, andar agachado e aterrissagem; aí lt/rt dizem só para onde o pé
##       aponta e lheel/rheel (graus) quanto o calcanhar sobe (0 = sola inteira no chão)
## As direções são do mundo do personagem (o chão está em -Y, a frente em +Z).
##
## Clipes: GoProne (deita: ajoelha, apoia as mãos e desce), ProneIdle (deitado respirando),
## ProneCrawl (rastejar: cotovelo e joelho opostos puxam o corpo), GetUp (levanta),
## CrouchIdle / CrouchWalk (agachado parado / andando), JumpUp (impulso), JumpAir (no ar), Land (aterrissagem).
extends RefCounted

const FPS := 30.0
const ANKLE_MIN := 1.501     # 86 graus: o máximo que o tornozelo dobra (canela x pé) agachado
const HEEL_MAX := 0.96       # 55 graus: o máximo que o calcanhar sobe (na ponta do pé)

static var _D
static var _l0t: Dictionary
static var _base: Quaternion
static var _skel_rot: Quaternion
static var _hips0 := Vector3.ZERO
static var _ground := 0.0
static var _H := 1.0
static var _hipref := 0.0
static var _stand_hip := 0.54   # altura do quadril em pé (fração de _H), medida no build
static var _footref := {}     # lado -> posição do tornozelo em pé
static var _len1 := {}        # lado -> comprimento da coxa
static var _len2 := {}        # lado -> comprimento da canela
static var _foot_rot := {}    # lado -> giro do pé em pé (sola reta no chão)
static var _toe_rot := {}     # lado -> giro dos dedos em pé
static var _toe_dir := {}     # lado -> direção tornozelo -> dedos em pé
static var _foot_len := {}    # lado -> distância tornozelo -> dedos

# ---------------- poses ----------------
static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

## de pé (parecida com a referência: braços para baixo, pés para a frente)
static func stand() -> Dictionary:
	return {"lay": 0.0, "hip": -1.0, "bend": 0.0, "neck": 0.0, "head": 0.0, "sway": 0.0, "roll": 0.0, "twist": 0.0,
		"la": _v(0.16, -1, 0.02), "lf": _v(0.08, -1, 0.12), "lh": _v(0.05, -1, 0.1),
		"ra": _v(-0.16, -1, 0.02), "rf": _v(-0.08, -1, 0.12), "rh": _v(-0.05, -1, 0.1),
		"lu": _v(0.06, -1, 0.0), "ll": _v(0.04, -1, -0.03), "lt": _v(0.05, -0.35, 1),
		"ru": _v(-0.06, -1, 0.0), "rl": _v(-0.04, -1, -0.03), "rt": _v(-0.05, -0.35, 1)}

## ajoelhando: joelho direito no chão, esquerdo dobrado à frente, tronco inclinado, mãos descendo
static func kneel() -> Dictionary:
	return {"lay": 28.0, "hip": 0.30, "bend": -6.0, "neck": 6.0, "head": 8.0, "sway": 4.0, "roll": 0.0, "twist": 0.0,
		"la": _v(0.25, -0.9, 0.35), "lf": _v(0.15, -0.95, 0.3), "lh": _v(0.1, -0.9, 0.4),
		"ra": _v(-0.25, -0.9, 0.35), "rf": _v(-0.15, -0.95, 0.3), "rh": _v(-0.1, -0.9, 0.4),
		"lu": _v(0.18, -0.25, 0.95), "ll": _v(0.12, -1, 0.05), "lt": _v(0.05, -0.2, 1),
		"ru": _v(-0.14, -0.95, -0.25), "rl": _v(-0.1, -0.12, -1), "rt": _v(-0.05, -0.6, -0.8)}

## de quatro: mãos e joelhos no chão, corpo indo para a frente
static func hands() -> Dictionary:
	return {"lay": 62.0, "hip": 0.24, "bend": -4.0, "neck": 18.0, "head": 16.0, "sway": 0.0, "roll": 0.0, "twist": 0.0,
		"la": _v(0.2, -0.95, 0.25), "lf": _v(0.12, -0.97, 0.2), "lh": _v(0.05, -0.2, 1),
		"ra": _v(-0.2, -0.95, 0.25), "rf": _v(-0.12, -0.97, 0.2), "rh": _v(-0.05, -0.2, 1),
		"lu": _v(0.12, -0.75, -0.65), "ll": _v(0.1, -0.08, -1), "lt": _v(0.0, -0.6, -0.8),
		"ru": _v(-0.12, -0.75, -0.65), "rl": _v(-0.1, -0.08, -1), "rt": _v(0.0, -0.6, -0.8)}

## deitado de bruços, apoiado nos cotovelos, cabeça erguida olhando à frente
static func prone() -> Dictionary:
	return {"lay": 80.0, "hip": 0.115, "bend": -14.0, "neck": 30.0, "head": 26.0, "sway": 0.0, "roll": 0.0, "twist": 0.0,
		"la": _v(0.38, -0.84, 0.38), "lf": _v(-0.32, -0.08, 0.94), "lh": _v(-0.25, -0.3, 0.92),
		"ra": _v(-0.38, -0.84, 0.38), "rf": _v(0.32, -0.08, 0.94), "rh": _v(0.25, -0.3, 0.92),
		"lu": _v(0.11, -0.27, -0.95), "ll": _v(0.13, -0.03, -1), "lt": _v(0.05, -0.55, -0.83),
		"ru": _v(-0.11, -0.27, -0.95), "rl": _v(-0.13, -0.03, -1), "rt": _v(-0.05, -0.55, -0.83)}

## um quadro do rastejar (ph 0..1): braço esquerdo + perna direita avançam juntos, depois o outro lado
static func crawl(ph: float) -> Dictionary:
	var P := prone()
	var a := TAU * ph
	var s := sin(a)
	var L := 0.5 + 0.5 * s          # esquerda avançando
	var R := 1.0 - L
	var liftL := maxf(0.0, cos(a)) * 0.35          # braço sobe do chão enquanto vai à frente
	var liftR := maxf(0.0, -cos(a)) * 0.35
	P.sway = 7.0 * s
	P.roll = 6.0 * s
	P.twist = -5.0 * s
	P.hip = 0.115 + 0.012 * absf(s)
	P.bend = -14.0 - 3.0 * absf(s)
	P.head = 26.0 + 2.0 * absf(s)
	# braços: o cotovelo vai à frente, apoia e puxa o corpo
	P.la = _v(0.36, -0.84, 0.38).lerp(_v(0.26, -0.42 + liftL, 0.88), L)
	P.lf = _v(-0.32, -0.08, 0.94).lerp(_v(-0.18, -0.12 + liftL * 0.5, 0.98), L)
	P.lh = _v(-0.25, -0.3, 0.92).lerp(_v(-0.15, -0.35, 0.92), L)
	P.ra = _v(-0.36, -0.84, 0.38).lerp(_v(-0.26, -0.42 + liftR, 0.88), R)
	P.rf = _v(0.32, -0.08, 0.94).lerp(_v(0.18, -0.12 + liftR * 0.5, 0.98), R)
	P.rh = _v(0.25, -0.3, 0.92).lerp(_v(0.15, -0.35, 0.92), R)
	# pernas: o joelho do lado oposto sobe pela lateral e o pé empurra o chão
	P.ru = _v(-0.11, -0.27, -0.95).lerp(_v(-0.86, -0.16, -0.32), L)
	P.rl = _v(-0.13, -0.03, -1).lerp(_v(0.32, -0.06, -0.95), L)
	P.rt = _v(-0.05, -0.55, -0.83).lerp(_v(0.55, -0.45, -0.7), L)
	P.lu = _v(0.11, -0.27, -0.95).lerp(_v(0.86, -0.16, -0.32), R)
	P.ll = _v(0.13, -0.03, -1).lerp(_v(-0.32, -0.06, -0.95), R)
	P.lt = _v(0.05, -0.55, -0.83).lerp(_v(-0.55, -0.45, -0.7), R)
	return P

## de pé com as pernas calculadas (para misturar com as poses de agachar/aterrissar)
static func stand_ik() -> Dictionary:
	var P := stand()
	P.lfoot = _v(0, 0, 0)
	P.rfoot = _v(0, 0, 0)
	P.lheel = 0.0
	P.rheel = 0.0
	P.lt = _v(0.19, 0, 0.83)
	P.rt = _v(-0.19, 0, 0.83)
	return P

## agachado: quadril baixo, joelhos à frente, pé esquerdo à frente e calcanhar direito levantado,
## tronco inclinado, cabeça olhando à frente, braços prontos
static func crouch() -> Dictionary:
	var P := stand()
	P.lay = 18.0
	P.hip = 0.34
	P.bend = 9.0
	P.neck = 10.0
	P.head = 16.0
	# braços soltos ao lado do corpo, cotovelo um pouco dobrado (nada esticado para a frente)
	P.la = _v(0.2, -0.97, 0.1)
	P.lf = _v(0.1, -0.9, 0.42)
	P.lh = _v(0.06, -0.92, 0.4)
	P.ra = _v(-0.2, -0.97, 0.1)
	P.rf = _v(-0.1, -0.9, 0.42)
	P.rh = _v(-0.06, -0.92, 0.4)
	# pé esquerdo à frente com a sola inteira no chão; o direito atrás, na ponta do pé
	P.lfoot = _v(0.02, 0.0, 0.09)
	P.rfoot = _v(-0.02, 0.0, -0.06)
	P.lheel = 0.0
	P.rheel = 30.0
	P.lt = _v(0.12, 0, 1)
	P.rt = _v(-0.1, 0, 1)
	return P

## andando agachado (ph 0..1): passos curtos, pé sobe ao avançar, quadril balança, braços em contrapeso
static func crouch_walk(ph: float) -> Dictionary:
	var P := crouch()
	var a := TAU * ph
	var s := sin(a)
	var c := cos(a)
	var A := 0.16
	# o pé de apoio vai de trás para a frente; quando fica para trás o calcanhar sobe (impulso na ponta
	# do pé), depois ele sai do chão, passa à frente e pousa com a sola reta
	P.lfoot = _v(0.025, 0.05 * maxf(0.0, c), 0.02 + A * s)
	P.rfoot = _v(-0.025, 0.05 * maxf(0.0, -c), 0.02 - A * s)
	P.lheel = 32.0 * pow(maxf(0.0, -s), 1.5)
	P.rheel = 32.0 * pow(maxf(0.0, s), 1.5)
	P.lt = _v(0.1, 0, 1)
	P.rt = _v(-0.1, 0, 1)
	P.hip = 0.355 - 0.012 * cos(2.0 * a)
	P.lay = 20.0
	P.twist = 7.0 * s
	P.sway = -3.0 * s
	P.roll = 2.5 * s
	P.la = _v(0.2, -0.97, 0.1 - 0.28 * s)       # braços balançam de leve, ao contrário das pernas
	P.ra = _v(-0.2, -0.97, 0.1 + 0.28 * s)
	return P

## impulso do pulo: pernas esticadas, pontas dos pés para baixo, braços subindo à frente
static func jump_push() -> Dictionary:
	var P := stand()
	P.lay = 5.0
	P.bend = -3.0
	P.head = 4.0
	# braços vão um pouco para trás e para fora no impulso (cotovelos dobrados)
	P.la = _v(0.3, -0.92, -0.18)
	P.lf = _v(0.18, -0.85, 0.3)
	P.lh = _v(0.12, -0.85, 0.35)
	P.ra = _v(-0.3, -0.92, -0.18)
	P.rf = _v(-0.18, -0.85, 0.3)
	P.rh = _v(-0.12, -0.85, 0.35)
	P.lu = _v(0.05, -1, 0.04)
	P.ll = _v(0.04, -1, -0.12)
	P.lt = _v(0.03, -0.9, 0.42)
	P.ru = _v(-0.05, -1, -0.12)
	P.rl = _v(-0.04, -1, -0.2)
	P.rt = _v(-0.03, -0.92, 0.38)
	return P

## no ar: pernas encolhidas (uma mais à frente), braços abertos equilibrando
static func jump_air(ph := 0.0) -> Dictionary:
	var P := stand()
	var s := sin(TAU * ph)
	P.lay = 8.0
	P.bend = 6.0
	P.head = 8.0
	# braços um pouco abertos para equilibrar, cotovelos dobrados, mãos na altura da cintura
	P.la = _v(0.42, -0.9 + 0.04 * s, 0.02)
	P.lf = _v(0.28, -0.78, 0.32)
	P.lh = _v(0.2, -0.78, 0.38)
	P.ra = _v(-0.42, -0.9 - 0.04 * s, 0.02)
	P.rf = _v(-0.28, -0.78, 0.32)
	P.rh = _v(-0.2, -0.78, 0.38)
	P.lu = _v(0.08, -0.62, 0.78)
	P.ll = _v(0.06, -0.88, -0.45)
	P.lt = _v(0.05, -0.55, 0.82)
	P.ru = _v(-0.08, -0.85, 0.48)
	P.rl = _v(-0.06, -0.78, -0.62)
	P.rt = _v(-0.05, -0.65, 0.75)
	return P

## aterrissagem: o corpo amortece (quadril desce, joelhos dobram, braços à frente) com os pés no chão
static func land_impact() -> Dictionary:
	var P := crouch()
	P.hip = 0.40
	P.lay = 13.0
	P.bend = 6.0
	P.head = 10.0
	P.la = _v(0.32, -0.93, 0.12)
	P.lf = _v(0.18, -0.82, 0.45)
	P.ra = _v(-0.32, -0.93, 0.12)
	P.rf = _v(-0.18, -0.82, 0.45)
	P.lfoot = _v(0.01, 0.0, 0.03)
	P.rfoot = _v(-0.01, 0.0, -0.02)
	P.lheel = 0.0
	P.rheel = 0.0
	P.lt = _v(0.12, 0, 1)
	P.rt = _v(-0.12, 0, 1)
	return P

static func _mix(A: Dictionary, B: Dictionary, t: float) -> Dictionary:
	var o := {}
	for k in A:
		if A[k] is Vector3:
			o[k] = (A[k] as Vector3).lerp(B[k], t)
		elif k == "hip":
			# "em pé" (-1) vira a altura de verdade do quadril: a passagem nunca afunda o corpo no chão
			var ha: float = A[k] if A[k] >= 0.0 else _stand_hip
			var hb: float = B[k] if B[k] >= 0.0 else _stand_hip
			o[k] = lerpf(ha, hb, t)
		else:
			o[k] = lerpf(A[k], B[k], t)
	return o

# ---------------- aplicação no esqueleto ----------------
static func _apply(P: Dictionary) -> void:
	var D = _D
	D.base_rot = _base
	for b in D.names:
		D.lrot[b] = _l0t[b]
	D.update()
	var lay := deg_to_rad(P.lay)
	var body := Quaternion(Vector3.UP, deg_to_rad(P.sway)) * Quaternion(Vector3.BACK, deg_to_rad(P.roll)) * Quaternion(Vector3.RIGHT, lay)
	D.set_world("Hips", (body * D.wrot["Hips"]).normalized())
	var side: Vector3 = body * Vector3.RIGHT
	var up: Vector3 = body * Vector3.UP
	# tronco arqueado e girando para compensar o quadril
	for b in ["Spine", "Spine1", "Spine2"]:
		if D.wrot.has(b):
			var q := Quaternion(side, deg_to_rad(P.bend) / 3.0) * Quaternion(up, deg_to_rad(P.twist) / 3.0)
			D.set_world(b, (q * D.wrot[b]).normalized())
	# cabeça erguida, olhando para a frente (gira contra o balanço do quadril)
	var yaw_fix := Quaternion(Vector3.UP, -deg_to_rad(P.sway) * 0.8)
	if D.wrot.has("Neck"):
		D.set_world("Neck", (Quaternion(side, -deg_to_rad(P.neck)) * D.wrot["Neck"]).normalized())
	if D.wrot.has("Head"):
		D.set_world("Head", (yaw_fix * Quaternion(side, -deg_to_rad(P.head)) * D.wrot["Head"]).normalized())
	var yq := Quaternion(Vector3.UP, deg_to_rad(P.sway))
	for s in ["Left", "Right"]:
		var k := "l" if s == "Left" else "r"
		D.aim(s + "Arm", s + "ForeArm", yq * (P[k + "a"] as Vector3))
		D.aim(s + "ForeArm", s + "Hand", yq * (P[k + "f"] as Vector3))
		D.aim(s + "Hand", s + "HandMiddle1", yq * (P[k + "h"] as Vector3))
		if P.has(k + "foot") and _footref.has(s) and _toe_dir.has(s):
			# perna calculada: o pé vai para o lugar pedido, apoiado no chão mesmo com o quadril baixo
			var drop: float = 0.0 if P.hip < 0.0 else _hipref - (_ground + P.hip * _H)
			var off: Vector3 = P[k + "foot"]
			var fr: Vector3 = _footref[s]
			var hc: Vector3 = D.wpos["Hips"]
			var ank := Vector3(fr.x + off.x * _H, fr.y + drop + off.y * _H, fr.z + off.z * _H)
			ank = hc + yq * (ank - hc)
			var head: Vector3 = yq * (P[k + "t"] as Vector3)
			_plant_leg(s, ank, head, deg_to_rad(P.get(k + "heel", 0.0)), yq * Vector3(0.12 if s == "Left" else -0.12, 0, 1))
		else:
			D.aim(s + "UpLeg", s + "Leg", yq * (P[k + "u"] as Vector3))
			D.aim(s + "Leg", s + "Foot", yq * (P[k + "l"] as Vector3))
			D.aim(s + "Foot", s + "ToeBase", yq * (P[k + "t"] as Vector3))   # deitado / no ar: segue a perna

## perna apoiada: "ank" é onde fica o tornozelo com a sola reta no chão; "heel" levanta o calcanhar
## (o pé gira na ponta, que continua no chão). O tornozelo não dobra além do que um tornozelo de
## verdade dobra: se a canela deitar demais, o calcanhar sobe sozinho (como quem fica na ponta do pé).
static func _plant_leg(s: String, ank: Vector3, head: Vector3, heel: float, pole: Vector3) -> void:
	var D = _D
	var r: Vector3 = _toe_dir[s]
	var e0 := asin(clampf(-r.y, -1.0, 1.0))      # inclinação do pé reto (pose de referência)
	var fl: float = _foot_len[s]
	var hd := Vector3(head.x, 0, head.z).normalized()
	var e := e0 + clampf(heel, 0.0, HEEL_MAX)
	for it in 6:
		var tgt := ank + Vector3(0, fl * (sin(e) - sin(e0)), 0) + hd * fl * (cos(e0) - cos(e))
		_leg_ik(s, tgt, pole)
		var shin: Vector3 = (D.wpos[s + "Leg"] as Vector3) - (D.wpos[s + "Foot"] as Vector3)
		var ang := shin.angle_to(hd * cos(e) + Vector3(0, -sin(e), 0))
		if ang >= ANKLE_MIN - 0.005 or e >= e0 + HEEL_MAX:
			break
		e = minf(e + (ANKLE_MIN - ang) * 0.75 + 0.004, e0 + HEEL_MAX)
	_orient_foot(s, hd * cos(e) + Vector3(0, -sin(e), 0))

## pé com a sola reta: gira só para os lados (rumo) e para cima/baixo (calcanhar), nunca "torce" de lado;
## com o calcanhar levantado os dedos ficam retos no chão
static func _orient_foot(s: String, d: Vector3) -> void:
	var D = _D
	if not _foot_rot.has(s):
		D.aim(s + "Foot", s + "ToeBase", d)
		return
	d = d.normalized()
	var r: Vector3 = _toe_dir[s]
	var yaw := atan2(d.x, d.z) - atan2(r.x, r.z)
	var qy := Quaternion(Vector3.UP, yaw)
	var de := asin(clampf(-d.y, -1.0, 1.0)) - asin(clampf(-r.y, -1.0, 1.0))
	var fwd := qy * Vector3(r.x, 0, r.z).normalized()
	var axis := fwd.cross(Vector3.DOWN).normalized()
	var qp := Quaternion(axis, de) if axis.length() > 0.5 else Quaternion.IDENTITY
	D.set_world(s + "Foot", (qp * qy * (_foot_rot[s] as Quaternion)).normalized())
	if D.wrot.has(s + "ToeBase"):
		if de > -0.01:
			D.set_world(s + "ToeBase", (qy * (_toe_rot[s] as Quaternion)).normalized())   # dedos retos no chão
		else:
			D.set_world(s + "ToeBase", (qp * qy * (_toe_rot[s] as Quaternion)).normalized())

## perna de 2 ossos: acha o joelho (lei dos cossenos) para o tornozelo chegar no alvo; o joelho aponta para "pole"
static func _leg_ik(s: String, target: Vector3, pole: Vector3) -> void:
	var D = _D
	var hj: Vector3 = D.wpos[s + "UpLeg"]
	var v := target - hj
	var L1: float = _len1[s]
	var L2: float = _len2[s]
	var d := clampf(v.length(), absf(L1 - L2) + 0.001, L1 + L2 - 0.001)
	var vn := v.normalized()
	var p := (pole - vn * pole.dot(vn)).normalized()
	var a := (L1 * L1 + d * d - L2 * L2) / (2.0 * d)
	var h := sqrt(maxf(0.0, L1 * L1 - a * a))
	var knee := hj + vn * a + p * h
	D.aim(s + "UpLeg", s + "Leg", knee - hj)
	D.aim(s + "Leg", s + "Foot", (hj + vn * d) - (D.wpos[s + "Leg"] as Vector3))

static func _key(out: Animation, tr: Dictionary, hp: int, t: float, P: Dictionary) -> void:
	_apply(P)
	var D = _D
	for b in tr:
		var p: String = D.parent[b]
		var pr: Quaternion = _skel_rot if p == "" else D.wrot[p]
		out.rotation_track_insert_key(tr[b], t, (pr.inverse() * (D.wrot[b] as Quaternion)).normalized())
	# altura do quadril (o corpo desce até o chão)
	var hy: float = _hipref if P.hip < 0.0 else _ground + P.hip * _H
	out.position_track_insert_key(hp, t, _hips0 + _skel_rot.inverse() * Vector3(0, hy - _hipref, 0))

static func _clip(lib: AnimationLibrary, name: String, length: float, loop: bool, pose_at: Callable, root: Node3D, skel: Skeleton3D) -> void:
	var out := Animation.new()
	out.length = length
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var base := str(root.get_path_to(skel)) + ":"
	var tr := {}
	for b in DZAnim.BAKE:
		if _D.parent.has(b):
			var t := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(t, NodePath(base + b))
			tr[b] = t
	var hp := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(hp, NodePath(base + "Hips"))
	var n := int(ceil(length * FPS))
	for i in n + 1:
		var t := length * i / n
		_key(out, tr, hp, t, pose_at.call(t / length))
	lib.add_animation(name, out)

## sequência de poses com tempos (0..1), passagem suave entre elas
static func _seq(keys: Array, u: float) -> Dictionary:
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if u <= b[0]:
			var t: float = (u - a[0]) / maxf(0.0001, b[0] - a[0])
			return _mix(a[1], b[1], smoothstep(0.0, 1.0, t))
	return keys[keys.size() - 1][1]

static func build(lib: AnimationLibrary, D, l0t: Dictionary, tgt_base: Quaternion, skel_rot: Quaternion, root: Node3D, skel: Skeleton3D) -> void:
	_D = D
	_l0t = l0t
	_base = tgt_base
	_skel_rot = skel_rot
	var hi := skel.find_bone("Hips")
	if hi < 0 or not D.parent.has("Hips"):
		return
	_hips0 = skel.get_bone_pose_position(hi)
	# medidas na pose de referência: chão (pés), altura do corpo e do quadril
	D.base_rot = tgt_base
	for b in D.names:
		D.lrot[b] = l0t[b]
	D.update()
	_ground = 1e9
	for b in ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
		if D.wpos.has(b):
			_ground = minf(_ground, (D.wpos[b] as Vector3).y)
	_hipref = (D.wpos["Hips"] as Vector3).y
	_H = ((D.wpos["Head"] as Vector3).y - _ground) * 1.1 if D.wpos.has("Head") else 1.0
	_ground -= _H * 0.03     # o tornozelo fica um pouco acima do chão
	_stand_hip = (_hipref - _ground) / _H
	for sd in ["Left", "Right"]:
		if D.wpos.has(sd + "Foot") and D.wpos.has(sd + "Leg") and D.wpos.has(sd + "UpLeg"):
			_footref[sd] = D.wpos[sd + "Foot"]
			_len1[sd] = ((D.wpos[sd + "Leg"] as Vector3) - (D.wpos[sd + "UpLeg"] as Vector3)).length()
			_len2[sd] = ((D.wpos[sd + "Foot"] as Vector3) - (D.wpos[sd + "Leg"] as Vector3)).length()
			if D.wpos.has(sd + "ToeBase"):
				_foot_rot[sd] = D.wrot[sd + "Foot"]
				_toe_rot[sd] = D.wrot[sd + "ToeBase"]
				var td: Vector3 = (D.wpos[sd + "ToeBase"] as Vector3) - (D.wpos[sd + "Foot"] as Vector3)
				_toe_dir[sd] = td.normalized()
				_foot_len[sd] = td.length()
	var go := [[0.0, stand()], [0.3, kneel()], [0.62, hands()], [1.0, prone()]]
	var up := [[0.0, prone()], [0.35, hands()], [0.68, kneel()], [1.0, stand()]]
	_clip(lib, "GoProne", 1.0, false, func(u): return _seq(go, u), root, skel)
	_clip(lib, "GetUp", 0.85, false, func(u): return _seq(up, u), root, skel)
	_clip(lib, "ProneIdle", 2.6, true, func(u):
		var P := prone()
		P.bend = -14.0 - 1.5 * sin(TAU * u)    # respiração
		P.hip = 0.115 + 0.004 * sin(TAU * u)
		return P, root, skel)
	_clip(lib, "ProneCrawl", 1.4, true, func(u): return crawl(u), root, skel)
	# agachar
	_clip(lib, "CrouchIdle", 2.4, true, func(u):
		var P := crouch()
		P.hip += 0.004 * sin(TAU * u)       # respiração
		P.bend += 1.2 * sin(TAU * u)
		return P, root, skel)
	_clip(lib, "CrouchWalk", 0.61, true, func(u): return crouch_walk(u), root, skel)
	# pulo
	var jp := [[0.0, jump_push()], [0.4, jump_push()], [1.0, jump_air()]]
	_clip(lib, "JumpUp", 0.32, false, func(u): return _seq(jp, u), root, skel)
	_clip(lib, "JumpAir", 1.2, true, func(u): return jump_air(u), root, skel)
	var ld := [[0.0, land_impact()], [0.22, land_impact()], [1.0, stand_ik()]]
	_clip(lib, "Land", 0.45, false, func(u): return _seq(ld, u), root, skel)
