## Primeiro Socorros (a bolsa vermelha do dono do jogo) usado em pé, em 3ª pessoa. u = 0..1 do uso (6 s):
##  a mão esquerda pega a bolsa pela alça e leva do lado do corpo para a frente da barriga (T_UP), com a frente (o
##  zíper) virada para ele; a direita pinça o puxador e abre o zíper (T_Z0..T_Z1, som), solta, entra com os dedos na
##  abertura (T_IN), pega uma gaze (T_GRAB) e tira (T_OUT); põe a gaze em cima do antebraço esquerdo e aperta com a
##  palma (T_PL..T_LF: duas apertadas e uma alisada); a gaze fica lá; a direita volta ao puxador e fecha o zíper
##  (T_C0..T_C1, som) e a bolsa desce de volta para o lado.
## A bolsa fica pendurada na alça, na palma esquerda de verdade deste quadro (hold.gd: lpalm_node). Com hold.band o
## braço esquerdo é resolvido primeiro e cb(sk, 0) põe a bolsa no lugar e tira dela (e do antebraço esquerdo) os alvos
## da mão direita; depois do braço direito, cb(sk, 1) põe a gaze nos dedos (ou no antebraço) e o puxador no zíper.
## Deitado (o peito quase na altura do quadril) a bolsa fica no chão na frente do rosto: a esquerda puxa ela do lado
## esquerdo, segura pela alça enquanto a direita faz o mesmo uso e devolve no fim (_pose_prone).
## Peças: tools/build_kit_parts.gd (bolsa sem o puxador da direita, o puxador e a superfície do zíper)
extends RefCounted

const HOLD = preload("res://scripts/hold.gd")
const ANTEBRACO = preload("res://scripts/antebraco.gd")
const ZIP = preload("res://scripts/kit_ziper.gd")
const BAG_MESH = preload("res://assets/items/socorros_aberta.res")
const PULL_MESH = preload("res://assets/items/socorros_puxador.res")

## bolsa (espaço do modelo, models.gd): X = comprimento (para a direita de quem segura), Y = cima, Z = frente
const HANDLE := Vector3(0.0, 0.150, -0.02)     # meio da barra da alça (raio 8 mm)
## palma esquerda na alça (espaço da bolsa; eixos de hold._lpalm: X do mindinho para o indicador, Y para onde a palma
## olha, Z para os dedos): por cima da barra, a palma para baixo e os dedos fechando por trás dela
const GRIP := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, -1)), Vector3(0.0, 0.161, -0.008))
const ZIP_C := Vector3(0.0, 0.1205, 0.0305)    # linha do zíper (x = 0), na quina de cima da frente
const ZN := Vector3(0.0, 0.70710678, 0.70710678)   # para fora do zíper
const ZD := Vector3(0.0, -0.70710678, 0.70710678)  # do zíper descendo pela frente
const TAB := Vector3(0.0085, 0.1115, 0.0475)   # onde os dedos pinçam a aba do puxador (fechado)
const PULL_X0 := 0.0085                        # puxador fechado (onde ele fica no modelo)
const PULL_X1 := 0.064                         # aberto (antes da fita preta da direita)
const OPEN_X0 := 0.0005                        # a abertura começa no cursor que fica no meio
const GAUZE := Vector3(0.05, 0.006, 0.045)     # gaze dobrada (largura, grossura, comprimento)

## tempos (fração do uso)
const T_UP := 0.11            # bolsa na frente da barriga
const T_PRE := 0.12           # mão direita em cima do puxador
const T_Z0 := 0.15            # pinçou: abre (som do zíper)
const T_Z1 := 0.255           # aberto
const T_REL := 0.275          # soltou o puxador
const T_IN := 0.335           # dedos dentro da bolsa
const T_GRAB := 0.36          # pegou a gaze
const T_OUT := 0.415          # gaze fora da bolsa
const T_PL := 0.48            # gaze no antebraço (a palma aperta)
const T_LF := 0.72            # a mão sai (a gaze fica)
const T_PRE2 := 0.775         # em cima do puxador de novo
const T_C0 := 0.8             # pinçou: fecha (som do zíper)
const T_C1 := 0.895           # fechado
const T_DN := 0.915           # soltou: a bolsa desce para o lado

## deitado: o meio da bolsa (x = direita dele, z = frente, a partir da cabeça) e para onde a frente vira (psi > 0:
## para a direita). Na frente ela vira um pouco para a esquerda: a mão esquerda segura a alça com o punho reto
const PR_FRONT := Vector2(-0.07, 0.28)
const PR_SIDE := Vector2(-0.43, 0.26)
const PR_PSI := -0.3
const PR_PSI_SIDE := 0.55

## dedos [polegar, indicador, médio, anelar, mindinho]
const F_FIST := [0.75, 1.05, 1.1, 1.15, 1.2]      # esquerda na alça
const F_OPEN := [0.35, 0.3, 0.55, 0.7, 0.8]       # chegando no puxador
const F_PINCH := [0.85, 0.7, 1.0, 1.15, 1.25]     # pinça (polegar e indicador), os outros fechados
const F_FLAT := [0.2, 0.12, 0.12, 0.14, 0.18]     # palma apertando a gaze
const F_REST := [0.3, 0.3, 0.35, 0.42, 0.5]
const NO_F: Array = []

## bolsa, puxador, abertura, gaze, a palma esquerda (hold.gd põe a palma de verdade nela) e o som. Filhos do boneco
## (somem com ele), soltos no mundo (top_level)
static func make(parent: Node) -> Dictionary:
	var bag := MeshInstance3D.new()
	bag.mesh = BAG_MESH
	bag.top_level = true
	bag.visible = false
	parent.add_child(bag)
	var pull := MeshInstance3D.new()
	pull.mesh = PULL_MESH
	bag.add_child(pull)
	var gap := MeshInstance3D.new()
	gap.mesh = ArrayMesh.new()
	gap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.vertex_color_use_as_albedo = true
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gap.material_override = gm
	bag.add_child(gap)
	var gz := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = GAUZE
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.96, 0.95, 0.92)
	wm.roughness = 1.0
	bm.material = wm
	gz.mesh = bm
	gz.top_level = true
	gz.visible = false
	gz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(gz)
	var palm := Node3D.new()
	palm.top_level = true
	parent.add_child(palm)
	var snd := AudioStreamPlayer3D.new()
	snd.unit_size = 3.0
	snd.max_distance = 30.0
	snd.max_polyphony = 2
	bag.add_child(snd)
	return {"bag": bag, "pull": pull, "gap": gap, "gauze": gz, "palm": palm, "snd": snd, "u": -1.0, "open": -1.0}

## jogador da rede: terminou (ou sumiu de perto) e os braços voltam para o remote_arms.gd, que não mexe nesses campos
static func release(h) -> void:
	if h == null or not is_instance_valid(h):
		return
	h.band = false
	h.head_tilt = 0.0
	h.pitch = 0.0
	h.rtwist = 0.0
	h.wrist_line = 0.0
	h.lbend = -1.0
	h.lcurl = 0.5
	h.rcurl = 0.7
	h.lfingers = NO_F
	h.rfingers = NO_F
	h.rpinch_on = 0.0
	h.rpinch_thumb = false
	h.lgrip_on = 0.0
	h.lpalm_node = null
	h.rweight = 1.0
	h.lweight = 1.0
	h.grip_node = null

## sem o kit na mão: some tudo
static func stow(N: Dictionary) -> void:
	if N.is_empty():
		return
	(N.bag as Node3D).visible = false
	(N.gauze as Node3D).visible = false
	N["u"] = -1.0
	N["amt"] = 0.0

static func _bw(sk: Skeleton3D, nm: String) -> Vector3:
	var i := sk.find_bone(nm)
	return sk.global_transform * sk.get_bone_global_pose(i).origin if i >= 0 else sk.global_position

## mistura de duas chaves: [ponto, pinça (0/1), mão (punho -> dedos), palma, cotovelo]
static func _mix(A: Array, B: Array, t: float) -> Array:
	return [(A[0] as Vector3).lerp(B[0], t), lerpf(float(A[1]), float(B[1]), t),
		(A[2] as Vector3).lerp(B[2], t).normalized(), (A[3] as Vector3).lerp(B[3], t).normalized(),
		(A[4] as Vector3).lerp(B[4], t).normalized()]

## chaves [u, chave]: suave entre uma e outra
static func _seq(keys: Array, u: float) -> Array:
	if u <= float(keys[0][0]):
		return keys[0][1]
	for i in keys.size() - 1:
		if u <= float(keys[i + 1][0]):
			var a: Array = keys[i]
			var b: Array = keys[i + 1]
			var t := clampf((u - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0])), 0.0, 1.0)
			return _mix(a[1], b[1], smoothstep(0.0, 1.0, t))
	return keys[-1][1]

static func _mixf(a: Array, b: Array, t: float) -> Array:
	var o: Array = []
	for i in a.size():
		o.append(lerpf(float(a[i]), float(b[i]), clampf(t, 0.0, 1.0)))
	return o

static func _bump(u: float, at: float, w: float) -> float:
	var x := (u - at) / w
	return exp(-x * x)

## v sem a parte na direção de "ax" (unitário)
static func _perp(v: Vector3, ax: Vector3) -> Vector3:
	return (v - ax * v.dot(ax)).normalized()

## palma esquerda da animação (sem o hold): o mesmo jeito do hold._lpalm
static func _anim_lpalm(sk: Skeleton3D) -> Transform3D:
	var H := _bw(sk, "LeftHand")
	var M := _bw(sk, "LeftHandMiddle1")
	var along := (M - H).normalized()
	var across := _bw(sk, "LeftHandIndex1") - _bw(sk, "LeftHandPinky1")
	across = (across - along * across.dot(along)).normalized()
	var palm := along.cross(across).normalized()
	return Transform3D(Basis(across, palm, along), H + along * H.distance_to(M) * HOLD.GRIP_AT + palm * HOLD.GRIP_PALM)

## onde a bolsa fica para estar na frente da barriga: a alça na mão esquerda, a frente virada para ele e para a mão
## direita e um pouco para cima (ele olha o zíper)
static func _front_bag(chest: Vector3, fw: Vector3, sd: Vector3, up: Vector3) -> Transform3D:
	var psi := 0.28                 # a frente vira para a direita (para a mão que trabalha)
	var tau := -0.35                # a frente vira para cima
	var bx := (sd * cos(psi) + fw * sin(psi)).normalized()
	var by := up
	var bz := bx.cross(by)
	by = by.rotated(bx, tau)
	bz = bz.rotated(bx, tau)
	var B := Basis(bx, by, bz)
	var hp := chest + fw * 0.40 - up * 0.245 - sd * 0.075
	return Transform3D(B, hp - B * HANDLE)

## braço esquerdo (a bolsa) e o resto da pose deste quadro. h = hold.gd do boneco, md = o boneco (a frente é +Z).
## sleeve = manga comprida (m); ch = personagem (medidas do antebraço)
static func pose(h, sk: Skeleton3D, md: Node3D, N: Dictionary, u: float, dt: float, sleeve: float, ch: String) -> void:
	u = clampf(u, 0.0, 1.0)
	var fresh := float(N.u) < 0.0 or u < float(N.u) - 0.2
	if fresh:
		N["open"] = -1.0
		N["D"] = ANTEBRACO.DATA.get(ch, ANTEBRACO.DATA["m"])
		N["sleeve"] = sleeve
	N["u"] = u
	var up := Vector3.UP
	var fb: Vector3 = md.global_transform.basis.z
	var fw := Vector3(fb.x, 0.0, fb.z).normalized()
	var sd := fw.cross(up).normalized()                     # direita dele
	N["fw"] = fw
	N["sd"] = sd
	var chest := (_bw(sk, "RightArm") + _bw(sk, "LeftArm")) * 0.5
	# deitado: os ombros quase na altura do quadril (em pé e agachado ~0,5 m acima)
	var dh := chest.y - _bw(sk, "Hips").y
	var pr := bool(N.get("prone", false))
	if fresh:
		pr = dh < 0.3
	elif pr and dh > 0.36:
		pr = false
	elif not pr and dh < 0.24:
		pr = true
	N["prone"] = pr
	if pr:
		_pose_prone(h, sk, md, N, u, dt, fw, sd)
		return
	# ---- mão esquerda: da animação (do lado do corpo, um pouco para fora) para a frente da barriga e de volta
	var LA := _anim_lpalm(sk)
	var L_side := Transform3D(LA.basis, LA.origin - sd * 0.07 + fw * 0.05 + up * 0.04)
	var L_front: Transform3D = _front_bag(chest, fw, sd, up) * GRIP
	var w := smoothstep(0.015, T_UP, u) * (1.0 - smoothstep(T_DN, 0.985, u))
	var LT: Transform3D = L_side.interpolate_with(L_front, w)
	# a esquerda segura firme: cede um pouco quando a direita puxa o zíper e quando aperta a gaze
	var tug := smoothstep(T_Z0, T_Z0 + 0.03, u) * (1.0 - smoothstep(T_Z1 - 0.02, T_Z1 + 0.01, u))
	tug += smoothstep(T_C0, T_C0 + 0.03, u) * (1.0 - smoothstep(T_C1 - 0.02, T_C1 + 0.01, u))
	var press := _press_amt(u)
	var lo := LT.origin + sd * 0.006 * tug - up * 0.004 * press
	var Lb := LT.basis.orthonormalized()
	var Lz: Vector3 = Lb.z
	var Ly: Vector3 = Lb.y
	h.lh = lo - Lz * float(h.hand_len) * HOLD.GRIP_AT - Ly * HOLD.GRIP_PALM
	h.ldir = Lz
	h.lpalm = Ly
	h.lbend = 1.1
	h.lcurl = 1.0
	h.lfingers = F_FIST
	h.lpole = (-sd * 0.75 - up * 0.6 - fw * 0.1).normalized()      # cotovelo para fora (não entra na barriga)
	h.lweight = smoothstep(0.0, 0.04, u) * (1.0 - smoothstep(0.965, 1.0, u))
	h.lgrip_on = 0.0
	h.lpalm_node = N.palm
	N["rig"] = w                    # a bolsa segue a mão (na frente) ou fica pendurada (do lado)
	# ---- mão direita: os alvos saem em cb(sk, 0); aqui só o que não depende da bolsa
	h.rtwist = 0.6
	h.wrist_line = 0.4
	h.rweight = smoothstep(0.03, T_PRE, u) * (1.0 - smoothstep(T_DN, 0.975, u))
	h.grip_node = null
	h.trigger_finger = false
	h.right_on = true
	h.left_on = true
	h.side = sd
	# ele olha a bolsa (a cabeça desce e o tronco inclina um pouco)
	var work := smoothstep(0.03, 0.13, u) * (1.0 - smoothstep(0.9, 0.98, u))
	h.head_tilt = -0.3 * work - 0.06 * press
	h.pitch = -0.05 * work
	N["amt"] = move_toward(float(N.get("amt", 0.0)), 1.0, dt * 6.0)       # (remote_arms.gd zera o hold.amount)
	h.amount = N.amt
	(N.bag as Node3D).visible = u >= 0.025 and u < 0.995

## deitado: a bolsa no chão (não segue a mão); a esquerda segura a alça com o cotovelo no chão
static func _pose_prone(h, sk: Skeleton3D, md: Node3D, N: Dictionary, u: float, dt: float, fw: Vector3, sd: Vector3) -> void:
	var up := Vector3.UP
	var head := _bw(sk, "Head")
	var hy := _bw(sk, "Hips").y
	# do lado esquerdo para a frente do rosto no começo (levanta um pouco no caminho) e de volta no fim
	var w := smoothstep(0.03, T_UP, u) * (1.0 - smoothstep(T_DN, 0.975, u))
	var at := head + sd * lerpf(PR_SIDE.x, PR_FRONT.x, w) + fw * lerpf(PR_SIDE.y, PR_FRONT.y, w)
	var psi := lerpf(PR_PSI_SIDE, PR_PSI, w)
	var bx := (sd * cos(psi) + fw * sin(psi)).normalized()
	var B := Basis(bx, up, bx.cross(up))
	at.y = _ground_y(md, at, hy) + 0.002 + 0.03 * sin(w * PI)
	var BT := Transform3D(B, at)
	N["gT"] = BT
	var L: Transform3D = BT * GRIP
	var Lb := L.basis.orthonormalized()
	h.lh = L.origin - Lb.z * float(h.hand_len) * HOLD.GRIP_AT - Lb.y * HOLD.GRIP_PALM
	h.ldir = Lb.z
	h.lpalm = Lb.y
	h.lbend = 1.1
	h.lcurl = 1.0
	h.lfingers = F_FIST
	h.lpole = (-sd * 0.45 - up * 0.85 - fw * 0.1).normalized()      # cotovelo no chão, um pouco para fora
	h.lweight = smoothstep(0.0, 0.04, u) * (1.0 - smoothstep(0.965, 1.0, u))
	h.lgrip_on = 0.0
	h.lpalm_node = N.palm
	N["rig"] = 1.0
	h.rtwist = 0.6
	h.wrist_line = 0.4
	h.rweight = smoothstep(0.03, T_PRE, u) * (1.0 - smoothstep(T_DN, 0.975, u))
	h.grip_node = null
	h.trigger_finger = false
	h.right_on = true
	h.left_on = true
	h.side = sd
	var work := smoothstep(0.03, 0.13, u) * (1.0 - smoothstep(0.9, 0.98, u))
	h.head_tilt = -0.35 * work - 0.05 * _press_amt(u)
	h.pitch = 0.0
	N["amt"] = move_toward(float(N.get("amt", 0.0)), 1.0, dt * 6.0)
	h.amount = N.amt
	(N.bag as Node3D).visible = u >= 0.025 and u < 0.995

## altura do chão embaixo do ponto (deitado: um pouco abaixo do quadril; o próprio corpo não conta)
static func _ground_y(md: Node3D, at: Vector3, hy: float) -> float:
	var fb := hy - 0.16
	var wd := md.get_world_3d()
	if wd == null:
		return fb
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, hy + 0.3, at.z), Vector3(at.x, hy - 0.7, at.z), 1)
	var b := md.get_parent()
	if b is CollisionObject3D:
		var ex: Array[RID] = [(b as CollisionObject3D).get_rid()]
		q.exclude = ex
	var r := wd.direct_space_state.intersect_ray(q)
	if r.is_empty():
		return fb
	return clampf((r.position as Vector3).y, hy - 0.45, hy - 0.04)

## quanto a palma está apertando a gaze (0..1)
static func _press_amt(u: float) -> float:
	return smoothstep(T_PL - 0.02, T_PL + 0.01, u) * (1.0 - smoothstep(T_LF - 0.02, T_LF + 0.01, u))

## ponto do puxador (espaço da bolsa) com ele em x
static func _tab(x: float) -> Vector3:
	return TAB + Vector3(x - PULL_X0, 0.0, 0.0)

## onde o puxador está no uso
static func _slider(u: float) -> float:
	if u < T_Z0:
		return PULL_X0
	if u < T_C0:
		return lerpf(PULL_X0, PULL_X1, smoothstep(T_Z0, T_Z1, u))
	return lerpf(PULL_X1, PULL_X0, smoothstep(T_C0, T_C1, u))

## chamado por hold.gd no meio do cálculo dos braços
static func cb(h, sk: Skeleton3D, N: Dictionary, stage: int) -> void:
	if N.is_empty() or float(N.u) < 0.0:
		return
	if stage == 0:
		_bag_place(N)
		_right(h, sk, N)
	else:
		_after(h, sk, N)

## a bolsa na alça: da palma esquerda de verdade (pendurada do lado; firme na mão na frente da barriga)
static func _bag_place(N: Dictionary) -> void:
	if bool(N.get("prone", false)) and N.has("gT"):
		(N.bag as Node3D).global_transform = N.gT        # deitado: no chão
		return
	var P: Transform3D = (N.palm as Node3D).global_transform
	var Pb := P.basis.orthonormalized()
	var bar: Vector3 = P * (GRIP.affine_inverse() * HANDLE)
	var Brig := (P * GRIP.affine_inverse()).basis.orthonormalized()
	var bx: Vector3 = Pb.x
	bx.y = 0.0
	if bx.length() < 0.2:
		bx = N.sd
	bx = bx.normalized()
	var Bhang := Basis(bx, Vector3.UP, bx.cross(Vector3.UP))
	var k := float(N.get("rig", 1.0))
	var B := Basis(Quaternion(Bhang).slerp(Quaternion(Brig), k))
	(N.bag as Node3D).global_transform = Transform3D(B, bar - B * HANDLE)

## alvos da mão direita (mundo), com a bolsa e o antebraço esquerdo já no lugar deste quadro
static func _right(h, sk: Skeleton3D, N: Dictionary) -> void:
	var u := float(N.u)
	var BT: Transform3D = (N.bag as Node3D).global_transform
	var Bb := BT.basis
	var fw: Vector3 = N.fw
	var sd: Vector3 = N.sd
	var up := Vector3.UP
	# ---- antebraço esquerdo: o meio de cima dele (a gaze fica ali)
	var E := _bw(sk, "LeftForeArm")
	var W := _bw(sk, "LeftHand")
	var Xf := (W - E).normalized()
	var Lf := E.distance_to(W)
	var Uf := _perp(up - sd * 0.15, Xf)                           # o lado de cima (um pouco para a direita dele)
	var D: Dictionary = N.D
	var fa := sk.find_bone("LeftForeArm")
	var FB: Basis = (sk.global_transform * sk.get_bone_global_pose(fa)).basis
	var axl: Vector3 = D.ax
	var sc := (FB * axl).length() / axl.length()
	var E1: Vector3 = (FB * (D.e1 as Vector3)).normalized()
	var E2: Vector3 = (FB * (D.e2 as Vector3)).normalized()
	var tt := 0.56
	var rr := _fr(D, tt, Uf, E1, E2) * sc + float(N.sleeve) + 0.002
	var Pf := E + Xf * Lf * tt + Uf * rr                           # pele (roupa) em cima do antebraço
	N["Pf"] = Pf
	N["Xf"] = Xf
	N["Uf"] = Uf
	# ---- chaves: [ponto, pinça, mão (punho -> dedos), palma, cotovelo]
	var pole_z := (sd * 0.8 - up * 0.5 - fw * 0.15).normalized()
	var pole_p := (sd * 0.75 - up * 0.6 - fw * 0.1).normalized()
	var a_z: Vector3 = (Bb * Vector3(-0.42, -0.55, -0.6)).normalized()     # dedos para dentro e para baixo da frente
	var p_z: Vector3 = _perp(Bb * Vector3(-0.3, -0.75, -0.4), a_z)
	var a_in: Vector3 = (Bb * (-ZN * 0.85 + Vector3(-0.3, 0.0, 0.0) + Vector3(0, 0, -0.15))).normalized()
	var p_in: Vector3 = _perp(Bb * Vector3(-0.75, -0.2, 0.35), a_in)
	var a_p := (Uf.cross(Xf) * 0.75 + Xf * 0.6).normalized()     # por cima do antebraço, os dedos para a esquerda
	var p_p := -Uf
	var x1 := PULL_X1
	var k_pre := [BT * (_tab(PULL_X0) + ZN * 0.03 + Vector3(0.015, 0, 0.02)), 0.0, a_z, p_z, pole_z]
	var k_z0 := [BT * _tab(PULL_X0), 1.0, a_z, p_z, pole_z]
	var k_z1 := [BT * _tab(x1), 1.0, a_z, p_z, pole_z]
	var k_rel := [BT * (_tab(x1) + ZN * 0.025 + Vector3(0, 0, 0.012)), 0.0, a_z, p_z, pole_z]
	var k_in0 := [BT * (ZIP_C + Vector3(0.033, 0, 0) + ZN * 0.035), 1.0, a_in, p_in, pole_z]
	var k_in := [BT * (ZIP_C + Vector3(0.033, 0, 0) - ZN * 0.016), 1.0, a_in, p_in, pole_z]
	var k_out := [BT * (ZIP_C + Vector3(0.036, 0, 0) + ZN * 0.085 + Vector3(0, 0, 0.03)), 1.0, a_in.lerp(a_p, 0.4).normalized(), p_in.lerp(p_p, 0.4).normalized(), pole_z.lerp(pole_p, 0.5).normalized()]
	# palma: o meio da palma (na pele) em cima da gaze
	var pc := Pf + Uf * (GAUZE.y + 0.001)
	var k_hov := [pc + Uf * 0.05 - a_p * 0.015, 0.0, a_p, p_p, pole_p]
	var k_pl := [pc, 0.0, a_p, p_p, pole_p]
	var k_lf := [pc + Uf * 0.06 + sd * 0.02, 0.0, a_p, p_p, pole_p]
	var k_pre2 := [BT * (_tab(x1) + ZN * 0.03 + Vector3(0.015, 0, 0.02)), 0.0, a_z, p_z, pole_z]
	var k_c0 := [BT * _tab(x1), 1.0, a_z, p_z, pole_z]
	var k_c1 := [BT * _tab(PULL_X0), 1.0, a_z, p_z, pole_z]
	var k_end := [BT * (_tab(PULL_X0) + ZN * 0.04 + Vector3(0.02, 0, 0.03)), 0.0, a_z, p_z, pole_z]
	var C: Array = _seq([[0.0, k_pre], [T_PRE, k_pre], [T_Z0, k_z0], [T_Z1, k_z1], [T_REL, k_rel], [T_IN - 0.035, k_in0],
		[T_IN, k_in], [T_GRAB, k_in], [T_OUT, k_out], [T_PL - 0.035, k_hov], [T_PL, k_pl], [T_LF, k_pl], [T_LF + 0.03, k_lf],
		[T_PRE2, k_pre2], [T_C0, k_c0], [T_C1, k_c1], [T_DN + 0.02, k_end], [1.0, k_end]], u)
	var pt: Vector3 = C[0]
	var pin := float(C[1])
	var a: Vector3 = C[2]
	var pm: Vector3 = _perp(C[3], a)
	# apertando: duas apertadas e uma alisada para o punho
	var pr := _press_amt(u)
	if pr > 0.0:
		pt -= Uf * (0.002 + 0.004 * (_bump(u, 0.55, 0.02) + _bump(u, 0.62, 0.02))) * pr
		pt += Xf * 0.012 * sin(clampf((u - 0.64) / 0.07, 0.0, 1.0) * PI) * pr
	# o punho: pinça = as pontas do polegar e do indicador no ponto (hold.gd acerta); palma = o meio dela no ponto
	var wr_p := pt - a * 0.118 - pm * 0.028
	var wr_m := pt - a * float(h.hand_len) * HOLD.GRIP_AT - pm * HOLD.GRIP_PALM
	h.rh = wr_m.lerp(wr_p, pin)
	h.rdir = a
	h.racross = pm.cross(a).normalized()
	h.rpole = C[4]
	h.rpinch = pt
	h.rpinch_on = pin
	h.rpinch_thumb = false
	# dedos
	var fg: Array
	if u < T_Z0:
		fg = _mixf(F_REST, _mixf(F_OPEN, F_PINCH, smoothstep(T_Z0 - 0.02, T_Z0, u)), smoothstep(0.03, T_PRE, u))
	elif u < T_REL:
		fg = _mixf(F_PINCH, F_OPEN, smoothstep(T_Z1, T_REL, u))
	elif u < T_GRAB:
		fg = _mixf(F_OPEN, F_PINCH, smoothstep(T_GRAB - 0.03, T_GRAB, u))
	elif u < T_PL:
		fg = _mixf(F_PINCH, F_FLAT, smoothstep(T_PL - 0.03, T_PL, u))
	elif u < T_LF:
		fg = F_FLAT
	elif u < T_C0:
		fg = _mixf(_mixf(F_FLAT, F_OPEN, smoothstep(T_LF, T_LF + 0.04, u)), F_PINCH, smoothstep(T_C0 - 0.02, T_C0, u))
	else:
		fg = _mixf(F_PINCH, F_REST, smoothstep(T_C1, T_DN + 0.02, u))
	h.rfingers = fg
	h.rcurl = 1.0

## grossura do antebraço (unidades do esqueleto) na fatia t (0 = cotovelo, 1 = punho), na direção n (mundo)
static func _fr(D: Dictionary, t: float, n: Vector3, E1: Vector3, E2: Vector3) -> float:
	var R: Array = D.r
	var nt: int = ANTEBRACO.NT
	var na: int = ANTEBRACO.NA
	var ft := clampf(t, 0.0, 1.0) * float(nt - 1)
	var i0 := mini(int(ft), nt - 2)
	var kt := ft - float(i0)
	var fa := fposmod(atan2(n.dot(E2), n.dot(E1)), TAU) / TAU * float(na)
	var j0 := int(fa) % na
	var j1 := (j0 + 1) % na
	var ka := fa - floorf(fa)
	var r0: Array = R[i0]
	var r1: Array = R[i0 + 1]
	return lerpf(lerpf(float(r0[j0]), float(r0[j1]), ka), lerpf(float(r1[j0]), float(r1[j1]), ka), kt)

## depois dos dois braços: puxador no zíper, a abertura e a gaze (nos dedos ou no antebraço)
static func _after(h, sk: Skeleton3D, N: Dictionary) -> void:
	var u := float(N.u)
	var sx := _slider(u)
	(N.pull as Node3D).position = Vector3(sx - PULL_X0, 0.0, 0.0)
	# abertura: do cursor do meio até o que anda; abre mais com a mão dentro
	var inside := smoothstep(T_IN - 0.04, T_IN - 0.01, u) * (1.0 - smoothstep(T_OUT - 0.02, T_OUT + 0.01, u))
	var len := sx - PULL_X0 - 0.002
	var wd := clampf(len * 0.32, 0.0, 0.017) + 0.014 * inside
	var key := snappedf(len, 0.0005) * 1000.0 + snappedf(wd, 0.0005)
	if absf(key - float(N.open)) > 0.00001:
		N["open"] = key
		_gap_mesh(N.gap.mesh as ArrayMesh, OPEN_X0, OPEN_X0 + len, wd)
	(N.gap as Node3D).visible = len > 0.003
	# gaze
	var gz: MeshInstance3D = N.gauze
	if u < T_GRAB - 0.005 or u >= 0.995 or not N.has("Pf"):
		gz.visible = false
		return
	gz.visible = true
	var Pf: Vector3 = N.Pf
	var Xf: Vector3 = N.Xf
	var Uf: Vector3 = N.Uf
	var Zf := Xf.cross(Uf).normalized()
	var on_arm := Transform3D(Basis(Xf, Uf, Zf), Pf + Uf * (GAUZE.y * 0.5) + Xf * 0.004)
	if u >= T_PL:
		gz.global_transform = on_arm
		return
	# nos dedos: presa entre o polegar e o indicador, saindo para a frente deles
	var tip: Vector3 = sk.global_transform * ((h._tip(sk, "RightHandThumb") + h._tip(sk, "RightHandIndex")) * 0.5)   # (_tip é no espaço do esqueleto)
	var H := _bw(sk, "RightHand")
	var M := _bw(sk, "RightHandMiddle1")
	var al := (M - H).normalized()
	var ac := _bw(sk, "RightHandPinky1") - _bw(sk, "RightHandIndex1")
	ac = (ac - al * ac.dot(al)).normalized()
	var pmv := al.cross(ac).normalized()
	var in_hand := Transform3D(Basis(ac, pmv, ac.cross(pmv).normalized()), tip + al * (GAUZE.z * 0.5 - 0.007))
	gz.global_transform = in_hand.interpolate_with(on_arm, smoothstep(T_PL - 0.035, T_PL, u))

## a abertura do zíper (espaço da bolsa): de x0 a x1 na linha do zíper, mais larga no meio, encostada na superfície
## (kit_ziper.gd) um pouco para fora; as bordas escuras como a fita do zíper e o fundo quase preto
static func _gap_mesh(m: ArrayMesh, x0: float, x1: float, wd: float) -> void:
	m.clear_surfaces()
	if x1 - x0 < 0.003 or wd < 0.0005:
		return
	const NS := 12
	const ROWS := [-1.0, -0.55, 0.0, 0.55, 1.0]
	var V := PackedVector3Array()
	var Cc := PackedColorArray()
	for i in NS + 1:
		var s := float(i) / float(NS)
		var x := lerpf(x0, x1, s)
		var half := wd * 0.5 * pow(sin(PI * s), 0.55)
		for r in ROWS:
			var d := float(r) * half
			V.append(ZIP_C + Vector3(x, 0, 0) + ZD * d + ZN * (_zh(x, d) + 0.0011))
			var e := absf(float(r))
			Cc.append(Color(0.13, 0.12, 0.12).lerp(Color(0.03, 0.012, 0.012), 1.0 - e) if e > 0.9 else Color(0.03, 0.012, 0.012).lerp(Color(0.012, 0.004, 0.004), 1.0 - e))
	var I := PackedInt32Array()
	var nr := ROWS.size()
	for i in NS:
		for r in nr - 1:
			var a := i * nr + r
			var b := a + nr
			I.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_COLOR] = Cc
	arr[Mesh.ARRAY_INDEX] = I
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

## superfície do zíper: quanto ela fica para fora do plano no ponto (x, d) (kit_ziper.gd, bilinear)
static func _zh(x: float, d: float) -> float:
	var fx := clampf((x - ZIP.X0) / ZIP.DX, 0.0, float(ZIP.NX - 1) - 0.001)
	var fd := clampf((d - ZIP.D0) / ZIP.DD, 0.0, float(ZIP.ND - 1) - 0.001)
	var ix := int(fx)
	var id := int(fd)
	var kx := fx - float(ix)
	var kd := fd - float(id)
	var r0: Array = ZIP.H[ix]
	var r1: Array = ZIP.H[ix + 1]
	return lerpf(lerpf(float(r0[id]), float(r0[id + 1]), kd), lerpf(float(r1[id]), float(r1[id + 1]), kd), kx)
