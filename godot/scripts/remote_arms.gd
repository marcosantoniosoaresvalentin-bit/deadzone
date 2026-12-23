## Jogador de verdade visto pela rede (Vila de Treino, Battle Royale, Contra Squad): a arma nas duas mãos (pistola só
## na direita) com a mesma pegada dos bots e do jogador (hold.gd), com a boca para a frente dele. Andando ela fica baixa, cruzando
## o corpo; mirando, atirando ou recarregando ela sobe para onde ele está mirando (para cima ou para baixo).
## Granada na mão: na mão direita perto do peito, a esquerda junto (igual o jogador se vê em 3ª pessoa, gun.gd).
## "e" é o jogador remoto (net.gd / match_net.gd): model, hand (malha da arma com a skin, gun_skin.gd), wpn,
## rot (giro do corpo), aim (arma levantada) e pt (ângulo da mira em rad, + = para cima).
extends RefCounted

const HOLD = preload("res://scripts/hold.gd")
const DZItems = preload("res://scripts/items.gd")
const DZModels = preload("res://scripts/models.gd")
const GunSkin = preload("res://scripts/gun_skin.gd")
const INCL = preload("res://scripts/inclinar.gd")
const NEAR := 120.0          # mais longe da câmera: arma e braços somem (como os bots)
const FINGERS_D := 30.0      # até essa distância os dedos fecham na arma

## o que ele tem na mão: arma (com a skin) ou granada (só quando está sem arma na mão)
static func set_gun(e: Dictionary, w: String, ws: String, nade: String) -> void:
	if not DZItems.WEAPONS.has(w):
		w = ""
	var key := "%s|%s|%s" % [w, ws, nade]
	if key == String(e.get("gk", "")):
		return
	e["gk"] = key
	e["wpn"] = w
	e["ws"] = ws
	e["nade"] = nade
	var hand: MeshInstance3D = e.hand
	GunSkin.apply_remote(hand, w, ws)
	if w == "" and nade != "":
		hand.mesh = DZModels.item(nade)

## todo quadro, depois de o corpo ir para o lugar (show: a arma pode aparecer agora)
static func place(e: Dictionary, dt: float, show: bool) -> void:
	var hand: MeshInstance3D = e.hand
	var md: Node3D = e.model
	var h = e.get("hold")
	if h != null and not is_instance_valid(h):
		h = null
	# inclinado para o lado (inclinar.gd, "ln" do estado): vai até o valor que chegou aos poucos, como ele faz lá
	var lns := move_toward(float(e.get("lns", 0.0)), clampf(float(e.get("ln", 0.0)), -1.0, 1.0), dt * INCL.VEL)
	if bool(e.get("dead", false)) or bool(e.get("downed", false)) or int(e.get("air", 0)) != 0 or int(e.get("stance", e.get("st", 0))) > 1:
		lns = 0.0
	e["lns"] = lns
	if not show or hand.mesh == null or not md.is_inside_tree():
		e["hrel_f"] = 0
		if h == null and absf(lns) > 0.001 and md.is_inside_tree():
			h = _hold_de(e, md)            # sem nada na mão e inclinado: o tronco inclina do mesmo jeito
		if h != null:
			h.amount = 0.0
			h.lean = lns * INCL.ANG
			h.lean_ax = INCL.frente(float(e.get("rot", 0.0)))
		return
	var sk = e.get("skel")
	if sk == null or not is_instance_valid(sk) or not (sk as Node).is_inside_tree():
		sk = DZAnim.find_skeleton(md)
		e["skel"] = sk
	if sk == null:
		return
	var cam := md.get_viewport().get_camera_3d()
	var dc := cam.global_position.distance_to(md.global_position) if cam else 0.0
	if dc > NEAR:
		e["hrel_f"] = 0
		hand.visible = false
		if h != null:
			h.amount = 0.0
		return
	if h == null:
		h = _hold_de(e, md)
		if h == null:
			return
	h.lean = lns * INCL.ANG
	h.lean_ax = INCL.frente(float(e.get("rot", 0.0)))
	# quadro em que o hold.gd não refaz os braços (match_net.gd liga skip quando a animação dele não andou): as mãos
	# ficam paradas no corpo e a arma vai junto com o corpo, presa nelas como no último quadro com conta. Os valores que
	# andam com o tempo continuam andando, então o próximo quadro com conta sai igual
	if h.skip and int(e.get("hrel_f", 0)) == 1 and String(e.get("hrel_k", "")) == String(e.get("gk", "")):
		if DZItems.WEAPONS.has(String(e.get("wpn", ""))):
			var ai := bool(e.get("aim", false))
			e["aw"] = move_toward(float(e.get("aw", 0.0)), 1.0 if ai else 0.0, dt * (12.0 if ai else 5.0))
			var pt0 := clampf(float(e.get("pt", 0.0)), -1.0, 1.45)
			e["pts"] = lerpf(float(e.get("pts", pt0)), pt0, 1.0 - exp(-15.0 * dt))
			h.amount = move_toward(float(h.amount), 1.0, dt * 6.0)
		else:
			h.amount = move_toward(float(h.amount), 1.0, dt * 8.0)
		hand.global_transform = md.global_transform * (e.hrel as Transform3D)
		return
	var w := String(e.get("wpn", ""))
	var up := Vector3.UP
	var yaw := float(e.rot)
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var sh := _bw(sk, "RightArm")
	var shl := _bw(sk, "LeftArm")
	# inclinado: ombros, braços e arma saem para o lado com o tronco (as contas de hold.gd partem do ombro da animação)
	var LX: Transform3D = HOLD.lean_xf(sk, fwd, float(h.lean))
	var leaned := absf(float(h.lean)) > 0.0005
	var sh0 := sh
	if leaned:
		sh = LX * sh
		shl = LX * shl
	if not DZItems.WEAPONS.has(w):
		_nade(h, hand, String(e.get("nade", "")), sh, shl, fwd, dc, dt)
		_guarda(e, md, hand)
		return
	h.grip_node = null
	var W: Dictionary = DZItems.WEAPONS[w]
	var pistol := String(W.kind) == "pistol"
	# levanta e baixa a arma devagar, como o jogador faz (gun.gd). O "ai" só vira na metade do caminho dele (net_aim:
	# aim_w > 0,5): aqui o caminho todo leva o tempo da metade (antes subia ~0,08 s e descia ~0,2 s depois dele)
	var aiming := bool(e.get("aim", false))
	var aw := move_toward(float(e.get("aw", 0.0)), 1.0 if aiming else 0.0, dt * (12.0 if aiming else 5.0))
	e["aw"] = aw
	# ângulo da mira: chega 10x por segundo; vai até ele aos poucos (antes pulava a cada estado)
	var pt := clampf(float(e.get("pt", 0.0)), -1.0, 1.45)
	pt = lerpf(float(e.get("pts", pt)), pt, 1.0 - exp(-15.0 * dt))
	e["pts"] = pt
	var aim_dir := (fwd * cos(pt) + up * sin(pt)).normalized()
	var low: Vector3
	if pistol:
		low = (fwd * cos(0.42) - up * sin(0.42)).normalized()
	else:
		low = (fwd.rotated(up, HOLD.LOW_YAW) * cos(0.65) - up * sin(0.65)).normalized()
	var dir := low.slerp(aim_dir, aw).normalized()
	if not dir.is_finite() or absf(dir.y) > 0.98:
		dir = low
	var right := dir.cross(up).normalized()
	var wup := right.cross(dir).normalized()
	var Bm := Basis(right, wup, -dir)
	var G := _pt(W.G)
	var grip: Vector3
	var p1_pole := Vector3.ZERO
	if pistol:
		# pistola como o jogador se vê (hold.gd, pistol_one): baixa, numa mão só, na mão que balança com o passo;
		# mirando, com as duas mãos (a esquerda abraça a direita)
		var P := HOLD.pistol_one(sk, fwd, aim_dir, aw)
		Bm = P.b
		grip = LX * P.o if leaned else P.o
		dir = P.dir
		right = Bm.x
		wup = Bm.y
		p1_pole = P.pole
	else:
		var stock: float = clampf(DZModels.weapon(w).get_aabb().end.z - G.z, 0.12, 0.45)
		var pocket := HOLD.twisted(sk, sh0, HOLD.TWIST * float(h.amount)) - right * 0.06 - wup * 0.04
		grip = pocket + dir * (stock + HOLD.BUTT_FWD) - up * HOLD.LOW_DROP * (1.0 - aw)
		# corpo largo: mão e pulso na frente da roupa
		var cl: Array = HOLD.body_clear(sk, String(md.get_meta("ch", "m")), HOLD.TWIST * float(h.amount),
			[grip, Transform3D(Bm, grip) * HOLD.RH_AT], [3.5, 3.0])
		grip += (cl[1] as Vector3) * float(cl[0])
		if leaned:
			grip = LX * grip
	if leaned:
		Bm = Basis(dir, float(h.lean) * 0.7) * Bm     # a arma tomba um pouco com o corpo
	var T := Transform3D(Bm, grip)
	hand.global_transform = T * Transform3D(Basis.IDENTITY, -G)
	h.rh = T * HOLD.RH_AT
	h.rdir = Bm * Vector3(-0.15, -0.45, -0.88).normalized()
	h.racross = Bm * Vector3(0.0, -0.95, 0.3).normalized()
	h.rpole = p1_pole if pistol else right * 0.7 - up
	h.lslide = 0.0
	if W.F != null:
		h.lh = T * (_pt(W.F) - G + Vector3(-0.025, -0.05, 0.045))
		h.ldir = Bm * Vector3(0.55, 0.55, -0.6).normalized()
		h.lacross = Bm * Vector3(0.0, 0.0, 1.0)
		if not W.has("GA"):
			h.lslide_ax = Bm * Vector3(0.0, 0.0, -1.0)
			h.lslide = maxf(0.0, (float(W.F[0]) - float(W.G[0])) / 100.0 - 0.16)
	else:
		h.lh = T * Vector3(-0.05, -0.015, 0.06)
		h.ldir = Bm * Vector3(0.45, -0.6, -0.65).normalized()
		h.lacross = Bm * Vector3(0.0, -0.9, 0.4).normalized()
	h.lpole = -right * 0.5 - up
	if leaned:
		h.rpole = LX.basis * (h.rpole as Vector3)
		h.lpole = LX.basis * (h.lpole as Vector3)
	h.contact = dc < 9.0
	var pl: float = HOLD.pistol_left(aw) if pistol else 1.0
	if W.has("GA"):
		h.weapon_grip(T, W, pl > 0.001)
	h.trigger_finger = true
	h.rcurl = 1.0
	h.lcurl = 1.0
	h.right_on = true
	h.left_on = pl > 0.001
	h.lweight = pl
	h.wrist_line = pl if pistol else 0.0     # pistola levantada: pulso reto (hold.gd)
	h.pitch = HOLD.aim_pitch(dir.y, aw)
	h.side = right
	h.twist = 0.0 if pistol else HOLD.TWIST
	h.fingers = dc < FINGERS_D
	h.amount = move_toward(float(h.amount), 1.0, dt * 6.0)
	_guarda(e, md, hand)

## o hold.gd do boneco (criado na primeira vez), antes da mochila: ela lê o tronco já virado para a mira
static func _hold_de(e: Dictionary, md: Node3D):
	var sk = e.get("skel")
	if sk == null or not is_instance_valid(sk) or not (sk as Node).is_inside_tree():
		sk = DZAnim.find_skeleton(md)
		e["skel"] = sk
	if sk == null:
		return null
	var h = HOLD.new()
	(sk as Node).add_child(h)
	var mo := (sk as Node).get_node_or_null("Mochila")
	if mo:
		(sk as Node).move_child(h, mo.get_index())
	e["hold"] = h
	return h

## onde a arma ficou em relação ao corpo neste quadro com conta (os quadros sem conta a levam junto com o corpo)
static func _guarda(e: Dictionary, md: Node3D, hand: Node3D) -> void:
	e["hrel"] = md.global_transform.affine_inverse() * hand.global_transform
	e["hrel_k"] = String(e.get("gk", ""))
	e["hrel_f"] = 1

## granada na mão (a mesma pose de gun.gd _place, parado): a mão direita fechada em volta dela na frente da barriga
## (hold.gd põe o objeto na palma pelos ossos e fecha cada dedo nele) e o braço esquerdo solto, com a animação
static func _nade(h, hand: MeshInstance3D, kind: String, sh: Vector3, shl: Vector3, fwd: Vector3, dc: float, dt: float) -> void:
	var up := Vector3.UP
	var chest := (sh + shl) * 0.5
	var rt := fwd.cross(up).normalized()
	var GR: Array = HOLD.NADE_GRIP.get(kind, HOLD.NADE_GRIP.granada)
	h.grip_r = GR[0]
	h.grip_h = GR[1]
	h.grip_y = GR[2]
	h.grip_turn = GR[3]
	var grip := chest + fwd * 0.25 + rt * 0.1 - up * 0.32
	var ax := (up + fwd * 0.12).normalized()
	var pm := -rt                                   # palma virada para o meio do corpo
	# como gun.gd _can_hand / _can_basis: o pulso atrás da palma e o objeto em pé com o fundo no nó
	var pn := (pm - ax * pm.dot(ax)).normalized()
	var along := pn.cross(ax)
	h.rh = grip + ax * float(GR[2]) - pn * (HOLD.GRIP_PALM + float(GR[0])) - along * float(h.hand_len) * HOLD.GRIP_AT
	h.rdir = along
	h.racross = -ax
	var bx := (-pm - ax * (-pm).dot(ax)).normalized()
	hand.global_transform = Transform3D(Basis(bx, ax, bx.cross(ax).normalized()), grip)
	h.grip_node = hand
	h.rpole = rt * 0.6 - up
	h.lh = chest + fwd * 0.55 + up * 0.18 - rt * 0.14
	h.ldir = fwd
	h.lpole = -rt - up
	h.lacross = (-up - rt).normalized()
	h.lslide = 0.0
	h.trigger_finger = false
	h.rcurl = 0.9
	h.lcurl = 0.45
	h.right_on = true
	h.left_on = true
	h.lweight = 0.0
	h.wrist_line = 0.0
	h.pitch = 0.0
	h.side = rt
	h.twist = 0.0
	h.contact = dc < 9.0
	h.fingers = dc < FINGERS_D
	h.amount = move_toward(float(h.amount), 1.0, dt * 8.0)

static func _pt(v) -> Vector3:
	if v == null:
		return Vector3.ZERO
	return Vector3(0, float(v[1]) / 100.0, -float(v[0]) / 100.0)

static func _bw(sk: Skeleton3D, nm: String) -> Vector3:
	var i := sk.find_bone(nm)
	return sk.global_transform * sk.get_bone_global_pose(i).origin if i >= 0 else sk.global_position + Vector3(0, 1.4, 0)
