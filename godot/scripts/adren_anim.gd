## Adrenalina (caneta auto-injetora) aplicada por quem está caído, em 3ª pessoa. A mesma conta serve para o jogador
## (gun.gd, com o hold dele) e para os outros jogadores pela rede (match_net.gd, com o hold do boneco). u = 0..1 do
## uso (6 s), ajoelhado (poses.gd adren_kneel: joelho esquerdo no chão, a coxa direita na frente):
##  primeiro sai do chão para o joelho (T_REACH); a mão direita vai ao bolso da calça, tira a caneta (T_POCKET) e
##  sobe com ela em pé na frente da barriga (T_UP); a esquerda vem por cima, fecha na tampa laranja (T_GRAB), puxa
##  (estala em T_POP), leva a tampa para o lado e solta (T_DROP) e volta a ficar solta do lado do corpo (nunca cruza
##  o corpo); a direita leva a caneta para cima da coxa direita, toma impulso (T_WIND) e crava (T_HIT, clique da
##  mola) e segura, tremendo (o coração dispara); tira (T_OUT: o protetor da agulha sai), joga a caneta usada para
##  o lado (T_REL) e o braço volta para a animação. No fim ele levanta
##  sozinho (AdrenUp). A tampa e a caneta usada caem no chão com física (lata_chao.gd, "tampa_caneta" e "caneta")
extends RefCounted

const HOLD = preload("res://scripts/hold.gd")
const CORPO = preload("res://assets/items/adrenalina_corpo.res")
const TAMPA = preload("res://assets/items/adrenalina_tampa.res")
const PROT = preload("res://assets/items/adrenalina_protetor.res")

## caneta (tools/build_adrenalina.gd): eixo +Y da ponta da agulha (y = 0) até a tampa, a frente do rótulo em +Z
const LEN := 0.16967           # com a tampa
const BODY_LEN := 0.15483      # sem a tampa
const CAP_MID := 0.1615        # meio da tampa (o "meio do desenho" do lata_chao.gd)
const PEN_MID := 0.0698        # meio da caneta usada
const R := 0.0122              # raio do corpo
const PROT_OUT := 0.01378      # quanto o protetor laranja sai depois de aplicar (cobre a agulha)
const GRIP_Y := 0.095          # da ponta até o meio da palma direita (a mão fecha no meio da caneta)
const THIGH_R := 0.075         # da linha do osso da coxa até a calça (onde a ponta encosta)
const THIGH_R_F := 0.070       # feminina: a calça dela fica ~5 mm mais perto do osso ali (medido na malha)
const TURN := -PI * 0.5        # giro da caneta na mão: o rótulo para o lado do punho

## tempos (fração do uso)
const T_REACH := 0.075         # o corpo acabou de sair do chão para o joelho: só agora a mão vai ao bolso
const T_POCKET := 0.13         # a caneta sai do bolso
const T_OUTP := 0.17           # fora do bolso
const T_UP := 0.22             # em pé na frente da barriga
const T_GRAB := 0.265          # a esquerda fechou na tampa
const T_POP := 0.29            # a tampa sai (estalo)
const T_DROP := 0.325          # a tampa cai da mão esquerda
const T_WIND := 0.37           # impulso em cima da coxa
const T_HIT := 0.4             # crava (clique da mola)
const T_BEAT := 0.42           # o coração começa a disparar (som adren_coracao e as bordas da tela pulsando)
const T_OUT := 0.86            # tira (o protetor desce)
const T_REL := 0.93            # joga a caneta usada

## dedos da esquerda [polegar, indicador, médio, anelar, mindinho]
const F_OPEN := [0.3, 0.2, 0.2, 0.25, 0.3]
const F_GRIP := [0.85, 0.7, 0.75, 0.8, 0.85]
const F_PRESS := [0.55, 0.5, 0.55, 0.6, 0.65]
const F_REST := [0.4, 0.35, 0.4, 0.45, 0.5]
const NO_F: Array = []

## caneta (corpo + protetor + tampa) e a palma esquerda (a tampa vai nela). Filhos do boneco (somem com ele), mas
## soltos no mundo (top_level). u = onde a animação estava (-1 = sem caneta)
static func make(parent: Node) -> Dictionary:
	var pen := MeshInstance3D.new()
	pen.mesh = CORPO
	pen.top_level = true
	pen.visible = false
	pen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pen)
	var prot := MeshInstance3D.new()
	prot.mesh = PROT
	prot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pen.add_child(prot)
	var cap := MeshInstance3D.new()
	cap.mesh = TAMPA
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pen.add_child(cap)
	var palm := Node3D.new()
	palm.top_level = true
	parent.add_child(palm)
	var snd := AudioStreamPlayer3D.new()
	snd.unit_size = 3.0
	snd.max_distance = 30.0
	snd.max_polyphony = 2
	palm.add_child(snd)
	return {"pen": pen, "prot": prot, "cap": cap, "palm": palm, "snd": snd, "u": -1.0}

## começa de novo: tampa no lugar, protetor recolhido
static func _reset(N: Dictionary) -> void:
	var cap: MeshInstance3D = N.cap
	if cap.get_parent() != N.pen:
		cap.reparent(N.pen, false)
	cap.transform = Transform3D.IDENTITY
	(N.prot as Node3D).position = Vector3.ZERO

## sem adrenalina na mão: esconde a caneta e a tampa
static func stow(N: Dictionary) -> void:
	if N.is_empty():
		return
	(N.pen as Node3D).visible = false
	(N.cap as Node3D).visible = false
	N["u"] = -1.0
	N["amt"] = 0.0

## jogador da rede: terminou (ou sumiu de perto) e os braços voltam para o remote_arms.gd, que não mexe nesses campos
static func release(h) -> void:
	if h == null or not is_instance_valid(h):
		return
	_neutral(h)
	h.grip_node = null
	h.lbend = -1.0
	h.lfingers = NO_F
	h.rfingers = NO_F
	h.lgrip_on = 0.0
	h.lpalm_node = null
	h.rweight = 1.0
	h.lweight = 1.0
	h.grip_r = 0.0394
	h.grip_h = 0.167
	h.grip_y = 0.072
	h.grip_turn = 0.0
	h.amount = 0.0

## onde a tampa e a caneta usada estão agora (o meio do desenho, para o lata_chao.gd)
static func cap_at(N: Dictionary) -> Transform3D:
	var t: Transform3D = (N.cap as Node3D).global_transform
	t.origin = t * Vector3(0, CAP_MID, 0)
	return Transform3D(t.basis.orthonormalized(), t.origin)

static func pen_at(N: Dictionary) -> Transform3D:
	var t: Transform3D = (N.pen as Node3D).global_transform
	t.origin = t * Vector3(0, PEN_MID, 0)
	return Transform3D(t.basis.orthonormalized(), t.origin)

static func _bw(sk: Skeleton3D, nm: String) -> Vector3:
	var i := sk.find_bone(nm)
	return sk.global_transform * sk.get_bone_global_pose(i).origin if i >= 0 else sk.global_position

static func _bump(u: float, at: float, w: float) -> float:
	var x := (u - at) / w
	return exp(-x * x)

## mistura de duas chaves: a 1ª coisa é posição, as outras são direções
static func _mix(A: Array, B: Array, t: float) -> Array:
	var o: Array = [(A[0] as Vector3).lerp(B[0], t)]
	for i in range(1, A.size()):
		o.append((A[i] as Vector3).lerp(B[i], t).normalized())
	return o

## chaves [u, chave, jeito]: jeito 1 = acelerando (o golpe), senão suave
static func _seq(keys: Array, u: float) -> Array:
	if u <= float(keys[0][0]):
		return keys[0][1]
	for i in keys.size() - 1:
		if u <= float(keys[i + 1][0]):
			var a: Array = keys[i]
			var b: Array = keys[i + 1]
			var t := clampf((u - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0])), 0.0, 1.0)
			t = t * t if b.size() > 2 and int(b[2]) == 1 else smoothstep(0.0, 1.0, t)
			return _mix(a[1], b[1], t)
	return keys[-1][1]

static func _mixf(a: Array, b: Array, t: float) -> Array:
	var o: Array = []
	for i in a.size():
		o.append(lerpf(float(a[i]), float(b[i]), clampf(t, 0.0, 1.0)))
	return o

## base da caneta como hold.gd põe na mão (eixo "a" da ponta para a tampa, palma "pm" da mão para a caneta)
static func _basis(a: Vector3, pm: Vector3, turn: float) -> Basis:
	a = a.normalized()
	var z := (-pm - a * (-pm).dot(a)).normalized().rotated(a, turn)
	return Basis(a.cross(z).normalized(), a, z)

## palma esquerda por cima da ponta de trás (espaço da caneta): a palma para baixo (para a agulha), os dedos para
## "fz" (mundo) e o meio da palma na altura "y", um pouco para trás dos dedos
static func _lgrip(PB: Basis, fz: Vector3, y: float, back: float) -> Transform3D:
	var Y := Vector3(0, -1, 0)
	var z := PB.transposed() * fz
	z.y = 0.0
	z = z.normalized()
	return Transform3D(Basis(Y.cross(z), Y, z), Vector3(0, y, 0) - z * back)

## os campos do hold que outras poses mexem (arma, remédio, pager...) voltam ao neutro
static func _neutral(h) -> void:
	h.band = false
	h.rtwist = 0.0
	h.cheek = 0.0
	h.twist = 0.0
	h.pitch = 0.0
	h.head_tilt = 0.0
	h.lslide = 0.0
	h.ltip_on = 0.0
	h.wrist_line = 0.0
	h.lpinch_on = 0.0
	h.rpinch_on = 0.0
	h.rpinch_thumb = false
	h.rbox_on = false
	h.lobj_across = Vector3.ZERO
	h.lpalm_on = 0.0
	h.lmag = null
	h.trigger_finger = false
	h.right_on = true
	h.left_on = true

## v sem a parte na direção de "ax" (unitário)
static func _perp(v: Vector3, ax: Vector3) -> Vector3:
	return (v - ax * v.dot(ax)).normalized()

## braços e caneta neste quadro. h = hold.gd do boneco, md = o boneco (a frente é +Z), dc = distância da câmera.
## A mão direita fecha na caneta com a agulha saindo do lado do mindinho; em cada momento a mão aponta para onde o
## antebraço naturalmente vem (o punho não dobra nem torce demais) e parte do giro vai para o antebraço. A mão
## esquerda só tira a tampa (na frente da barriga) e volta para o lado: nunca cruza o corpo
static func pose(h, sk: Skeleton3D, md: Node3D, N: Dictionary, u: float, dt: float, dc: float) -> void:
	u = clampf(u, 0.0, 1.0)
	if float(N.u) < 0.0 or u < float(N.u) - 0.2:
		_reset(N)
	N["u"] = u
	_neutral(h)
	var up := Vector3.UP
	var fb: Vector3 = md.global_transform.basis.z
	var fw := Vector3(fb.x, 0.0, fb.z).normalized()
	var sd := fw.cross(up).normalized()                     # direita dele
	var chest := (_bw(sk, "RightArm") + _bw(sk, "LeftArm")) * 0.5
	var hip := _bw(sk, "RightUpLeg")
	var knee := _bw(sk, "RightLeg")
	var ta := (knee - hip).normalized()                     # coxa direita (do quadril para o joelho)
	var n := _perp(up * 0.96 + sd * 0.28, ta)               # meio da coxa, por cima puxando um pouco para fora
	var fem := String(md.get_meta("ch", "m")) == "f"
	var skin := hip.lerp(knee, 0.55) + n * (THIGH_R_F if fem else THIGH_R)   # onde a ponta encosta (na calça)
	# ---- caneta na mão direita: [ponta da agulha, eixo (ponta -> tampa), mão (punho -> dedos), cotovelo]
	var pole_f := (sd * 0.9 - up * 0.5 - fw * 0.1).normalized()
	var pole_t := (sd * 0.8 - fw * 0.35 - up * 0.3).normalized()
	var pole_d := (sd * 0.55 - up * 0.8 - fw * 0.15).normalized()   # jogando fora: o cotovelo fica baixo
	# bolso da frente (por fora da coxa); a articulação da coxa dela fica 8 mm mais para fora (o quadril, igual)
	var pocket := hip + ta * 0.14 + sd * (0.107 if fem else 0.115) + up * 0.06
	var al_in := (ta * 0.5 - up * 0.85 + sd * 0.05).normalized()
	var al_out := (ta * 0.7 - up * 0.45 - sd * 0.2).normalized()
	var al_up := (fw * 0.6 - sd * 0.8).normalized()         # na frente da barriga a mão aponta para dentro
	var al_t := _perp(ta * 0.85 - up * 0.3 - sd * 0.12, n)  # na coxa a mão segue a coxa (o antebraço vem de trás)
	var a_toss := (n + sd * 0.45).normalized()
	var k_in := [pocket - up * 0.03, _perp(up, al_in), al_in, pole_f]
	var k_out := [pocket + up * 0.08, _perp(up, al_out), al_out, pole_f]
	var k_up := [chest + fw * 0.27 + sd * 0.04 - up * 0.37, up, al_up, pole_f]
	var k_wind := [skin + n * 0.14 + sd * 0.02 - ta * 0.02, n, al_t, pole_t]
	var k_hit := [skin - n * 0.006, n, al_t, pole_t]
	var k_lift := [skin + n * 0.08, n, al_t, pole_t]
	var k_toss := [skin + n * 0.12 + sd * 0.17 + ta * 0.05, a_toss, _perp(al_t, a_toss), pole_d]
	var C: Array = _seq([[0.0, k_in], [T_POCKET, k_in], [T_OUTP, k_out], [T_UP, k_up], [T_DROP, k_up],
		[T_WIND, k_wind], [T_HIT, k_hit, 1], [T_OUT, k_hit], [T_OUT + 0.03, k_lift], [T_REL, k_toss], [1.0, k_toss]], u)
	var a: Vector3 = (C[1] as Vector3).normalized()
	var b: Vector3 = C[0]
	# as duas mãos fazem força ao puxar a tampa (a direita desce um pouco e volta)
	var jerk := smoothstep(T_GRAB, T_POP, u) * (1.0 - smoothstep(T_POP, T_POP + 0.04, u))
	b -= a * 0.012 * jerk
	# o golpe afunda a ponta um tiquinho e volta; segurando, a mão treme
	b -= n * 0.007 * _bump(u, T_HIT + 0.008, 0.012)
	if u > T_HIT and u < T_OUT:
		var s := u * 6.0
		var tr := smoothstep(T_HIT, T_HIT + 0.04, u) * (1.0 - smoothstep(T_OUT - 0.03, T_OUT, u))
		b += (sd * sin(TAU * 4.3 * s) * 0.0011 + fw * sin(TAU * 5.1 * s + 1.7) * 0.0009 + n * sin(TAU * 3.7 * s + 0.6) * 0.0006) * tr
	var along := _perp(C[2], a)
	var pm := a.cross(along)                                    # palma -> caneta
	var pc := b + a * GRIP_Y
	h.rh = pc - pm * (HOLD.GRIP_PALM + R) - along * float(h.hand_len) * HOLD.GRIP_AT
	h.rdir = along
	h.racross = -a
	h.rpole = C[3]
	h.rtwist = 0.6                                              # o antebraço leva boa parte do giro (o punho não afina)
	h.wrist_line = 0.5 * (1.0 - smoothstep(T_OUT, T_OUT + 0.05, u))   # o cotovelo vai para trás da mão (o punho não quebra)
	h.grip_r = R
	h.grip_h = BODY_LEN
	h.grip_y = GRIP_Y
	h.grip_turn = TURN
	h.rweight = smoothstep(T_REACH, T_REACH + 0.045, u) * (1.0 - smoothstep(T_REL + 0.01, 0.99, u))
	var PB := _basis(a, pm, TURN)
	var PT := Transform3D(PB, b)                                # onde a caneta vai ficar (hold.gd acerta na mão)
	var pen: MeshInstance3D = N.pen
	var holding := u >= T_POCKET and u < T_REL
	pen.visible = holding
	if holding:
		h.grip_node = pen
		h.rcurl = 0.85
		h.rfingers = NO_F
		pen.global_transform = PT
	else:
		h.grip_node = null
		h.rfingers = NO_F
		h.rcurl = 0.55 if u < T_POCKET else lerpf(float(h.rcurl), 0.3, minf(1.0, dt * 12.0))
	# protetor da agulha: desce depois de aplicar (a mola empurra quando tira da perna)
	(N.prot as Node3D).position = Vector3(0, -PROT_OUT * smoothstep(T_OUT, T_OUT + 0.02, u), 0)
	# ---- mão esquerda: vem da esquerda, pega a tampa por cima, puxa, leva para o lado, solta e volta a ficar solta
	var pull := 0.03 * smoothstep(T_GRAB, T_POP, u)
	var fz := (sd * 0.85 + fw * 0.5).normalized()
	var LG := _lgrip(PB, fz, LEN + 0.0015 + pull, 0.006)
	var gon := smoothstep(T_UP + 0.01, T_GRAB, u) * (1.0 - smoothstep(T_POP, T_POP + 0.015, u))
	var gw: Transform3D = PT * LG
	var capw: Vector3 = PT * Vector3(0, CAP_MID + pull, 0)
	var l_pre := [gw.origin + up * 0.06 - sd * 0.05 - fw * 0.01, gw.basis.z, gw.basis.y]
	var l_on := [gw.origin, gw.basis.z, gw.basis.y]
	var l_aside := [capw - sd * 0.15 + up * 0.03 + fw * 0.03, (fw * 0.75 + sd * 0.35 - up * 0.1).normalized(), (-up * 0.6 - sd * 0.3 + fw * 0.1).normalized()]
	var L: Array
	if u < T_POP:
		L = l_pre
	else:
		L = _seq([[T_POP, l_on], [T_POP + 0.03, l_aside]], u)
	var Ld: Vector3 = (L[1] as Vector3).normalized()
	var Lm: Vector3 = L[2]
	Lm = (Lm - Ld * Lm.dot(Ld)).normalized()
	h.lh = (L[0] as Vector3) - Ld * float(h.hand_len) * HOLD.GRIP_AT - Lm * HOLD.GRIP_PALM
	h.ldir = Ld
	h.lpalm = Lm
	h.lbend = 0.65
	h.lcurl = 1.0
	h.lpole = (-up * 0.6 - sd * 0.75 + fw * 0.1).normalized()    # cotovelo para fora (não entra na barriga)
	h.lweight = smoothstep(T_OUTP, T_OUTP + 0.06, u) * (1.0 - smoothstep(T_DROP + 0.004, T_WIND + 0.02, u))
	h.lgrip_local = LG
	h.lgrip_on = gon if holding else 0.0
	h.lpalm_node = N.palm
	var fg: Array
	if u < T_POP:
		fg = _mixf(F_OPEN, F_GRIP, smoothstep(T_GRAB - 0.025, T_GRAB, u))
	else:
		fg = _mixf(F_GRIP, F_REST, smoothstep(T_DROP - 0.006, T_DROP + 0.02, u))
	h.lfingers = fg
	h.side = sd
	# apertando na coxa o tronco inclina um pouco e ele olha para a perna; o susto da picada: a cabeça vai para trás
	var press := smoothstep(T_DROP, T_WIND + 0.02, u) * (1.0 - smoothstep(T_OUT, T_OUT + 0.06, u))
	var fl := _bump(u, T_HIT + 0.015, 0.025)
	h.head_tilt = 0.22 * fl - 0.2 * press
	h.pitch = -0.1 * press - 0.05 * fl
	h.contact = dc < 9.0
	h.fingers = dc < 30.0
	N["amt"] = move_toward(float(N.get("amt", 0.0)), 1.0, dt * 6.0)       # (remote_arms.gd zera o hold.amount)
	h.amount = N.amt
	# ---- tampa: no lugar (sobe com a puxada) e depois na palma, até cair
	var cap: MeshInstance3D = N.cap
	if u < T_POP:
		if cap.get_parent() != pen:
			cap.reparent(pen, false)
		cap.transform = Transform3D(Basis.IDENTITY, Vector3(0, pull, 0))
		cap.visible = holding
	elif u < T_DROP:
		if cap.get_parent() != N.palm:
			cap.reparent(N.palm, true)              # fica onde estava em relação à palma
		cap.visible = true
	else:
		cap.visible = false
