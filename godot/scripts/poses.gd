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
##       quadril baixo — usado no agachar, andar agachado e aterrissagem
## As direções são do mundo do personagem (o chão está em -Y, a frente em +Z).
##
## Clipes: GoProne (deita: ajoelha, apoia as mãos e desce), ProneIdle (deitado respirando),
## ProneCrawl (rastejar: cotovelo e joelho opostos puxam o corpo), GetUp (levanta),
## CrouchIdle / CrouchWalk (agachado parado / andando), JumpUp (impulso), JumpAir (no ar), Land (aterrissagem).
extends RefCounted

const FPS := 30.0

static var _D
static var _l0t: Dictionary
static var _base: Quaternion
static var _skel_rot: Quaternion
static var _hips0 := Vector3.ZERO
static var _ground := 0.0
static var _H := 1.0
static var _hipref := 0.0
static var _footref := {}     # lado -> posição do tornozelo em pé
static var _len1 := {}        # lado -> comprimento da coxa
static var _len2 := {}        # lado -> comprimento da canela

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
	P.lt = _v(0.06, -0.25, 1)
	P.rt = _v(-0.06, -0.25, 1)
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
	P.la = _v(0.24, -0.78, 0.55)
	P.lf = _v(-0.04, -0.5, 0.86)
	P.lh = _v(-0.04, -0.55, 0.83)
	P.ra = _v(-0.24, -0.78, 0.55)
	P.rf = _v(0.04, -0.5, 0.86)
	P.rh = _v(0.04, -0.55, 0.83)
	P.lfoot = _v(0.02, 0.0, 0.07)
	P.rfoot = _v(-0.02, 0.012, -0.07)
	P.lt = _v(0.08, -0.22, 1)
	P.rt = _v(-0.06, -0.62, 0.78)
	return P

## andando agachado (ph 0..1): passos curtos, pé sobe ao avançar, quadril balança, braços em contrapeso
static func crouch_walk(ph: float) -> Dictionary:
	var P := crouch()
	var a := TAU * ph
	var s := sin(a)
	var c := cos(a)
	var A := 0.16
	P.lfoot = _v(0.025, 0.055 * maxf(0.0, c), A * s)
	P.rfoot = _v(-0.025, 0.055 * maxf(0.0, -c), -A * s)
	P.lt = _v(0.08, -0.22 - 0.3 * maxf(0.0, -s), 1)
	P.rt = _v(-0.08, -0.22 - 0.3 * maxf(0.0, s), 1)
	P.hip = 0.345 - 0.012 * cos(2.0 * a)
	P.lay = 20.0
	P.twist = 7.0 * s
	P.sway = -3.0 * s
	P.roll = 2.5 * s
	P.la = _v(0.24, -0.78, 0.55 - 0.25 * s)
	P.ra = _v(-0.24, -0.78, 0.55 + 0.25 * s)
	return P

## impulso do pulo: pernas esticadas, pontas dos pés para baixo, braços subindo à frente
static func jump_push() -> Dictionary:
	var P := stand()
	P.lay = 5.0
	P.bend = -3.0
	P.head = 4.0
	P.la = _v(0.22, 0.15, 0.96)
	P.lf = _v(0.1, 0.45, 0.88)
	P.lh = _v(0.06, 0.35, 0.93)
	P.ra = _v(-0.22, 0.15, 0.96)
	P.rf = _v(-0.1, 0.45, 0.88)
	P.rh = _v(-0.06, 0.35, 0.93)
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
	P.la = _v(0.78, -0.32 + 0.06 * s, 0.42)
	P.lf = _v(0.55, 0.12, 0.75)
	P.lh = _v(0.45, 0.0, 0.85)
	P.ra = _v(-0.78, -0.3 - 0.06 * s, 0.4)
	P.rf = _v(-0.55, 0.1, 0.75)
	P.rh = _v(-0.45, 0.0, 0.85)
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
	P.la = _v(0.35, -0.72, 0.6)
	P.lf = _v(0.15, -0.45, 0.88)
	P.ra = _v(-0.35, -0.72, 0.6)
	P.rf = _v(-0.15, -0.45, 0.88)
	P.lfoot = _v(0.01, 0.0, 0.025)
	P.rfoot = _v(-0.01, 0.0, -0.025)
	P.rt = _v(-0.06, -0.25, 1)
	return P

static func _mix(A: Dictionary, B: Dictionary, t: float) -> Dictionary:
	var o := {}
	for k in A:
		if A[k] is Vector3:
			o[k] = (A[k] as Vector3).lerp(B[k], t)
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
		if P.has(k + "foot") and _footref.has(s):
			# perna calculada: o pé vai para o lugar pedido, apoiado no chão mesmo com o quadril baixo
			var drop: float = 0.0 if P.hip < 0.0 else _hipref - (_ground + P.hip * _H)
			var off: Vector3 = P[k + "foot"]
			var fr: Vector3 = _footref[s]
			var hc: Vector3 = D.wpos["Hips"]
			var tgt := Vector3(fr.x + off.x * _H, fr.y + drop + off.y * _H, fr.z + off.z * _H)
			tgt = hc + yq * (tgt - hc)
			_leg_ik(s, tgt, yq * Vector3(0.22 if s == "Left" else -0.22, 0, 1))
		else:
			D.aim(s + "UpLeg", s + "Leg", yq * (P[k + "u"] as Vector3))
			D.aim(s + "Leg", s + "Foot", yq * (P[k + "l"] as Vector3))
		D.aim(s + "Foot", s + "ToeBase", yq * (P[k + "t"] as Vector3))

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
	for sd in ["Left", "Right"]:
		if D.wpos.has(sd + "Foot") and D.wpos.has(sd + "Leg") and D.wpos.has(sd + "UpLeg"):
			_footref[sd] = D.wpos[sd + "Foot"]
			_len1[sd] = ((D.wpos[sd + "Leg"] as Vector3) - (D.wpos[sd + "UpLeg"] as Vector3)).length()
			_len2[sd] = ((D.wpos[sd + "Foot"] as Vector3) - (D.wpos[sd + "Leg"] as Vector3)).length()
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
