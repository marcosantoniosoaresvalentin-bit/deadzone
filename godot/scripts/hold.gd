## Braços segurando a arma: roda depois da animação (pernas e corpo continuam andando/correndo) e
## ajusta os braços para as mãos ficarem na arma — a direita na empunhadura e a esquerda no guarda-mão
## (pistola: as duas juntas) — e inclina o peito para cima/baixo junto com a mira.
## O cotovelo dobra para o lado certo (cálculo de 2 ossos), e a mão gira para os dedos envolverem a arma.
extends SkeletonModifier3D

var amount := 0.0                 # 0 = animação pura, 1 = braços na arma
var rh := Vector3.ZERO            # onde fica o punho direito (mundo)
var lh := Vector3.ZERO            # onde fica o punho esquerdo (mundo)
var rdir := Vector3.FORWARD       # para onde apontam os dedos da mão direita (mundo)
var ldir := Vector3.FORWARD
var rpole := Vector3.DOWN         # para onde o cotovelo aponta (mundo)
var lpole := Vector3.DOWN
var pitch := 0.0                  # o peito acompanha a mira (rad, + = para cima)
var side := Vector3.RIGHT         # eixo do peito para a inclinação (mundo)
var right_on := true              # braço direito na arma
var left_on := true               # braço esquerdo na arma
var racross := Vector3.DOWN       # do indicador ao mindinho da mão direita (mundo): gira a mão na empunhadura
var lacross := Vector3.BACK
var rcurl := 1.0                  # dedos fechados na arma (0 = soltos)
var lcurl := 1.0
var trigger_finger := true        # indicador direito esticado no gatilho
var hide_head := false            # 1ª pessoa com as mãos: a cabeça encolhe (a câmera fica no lugar dela)
var head_tilt := 0.0              # só pescoço e cabeça para trás (rad, + = queixo para cima): bebendo
## objeto cilíndrico na mão direita (lata): fica na palma, a partir dos ossos da mão já no lugar, e cada
## junta dos dedos fecha até encostar nele (não atravessa a lata nem a lata atravessa a mão)
var grip_node: Node3D = null      # null = nada na mão
var grip_r := 0.0394              # raio (m)
var grip_h := 0.167               # altura (m)
var grip_y := 0.072               # altura da lata (a partir do fundo) onde fica o meio da palma
var grip_turn := 0.0              # gira a lata no próprio eixo (rad): o rótulo para onde se quer
## mão esquerda "solta" (abrir a lata): segue o antebraço com o punho pouco dobrado, o giro da mão é dividido
## com o antebraço e cada dedo tem a sua curvatura; o braço inteiro se mistura com a animação por "lweight"
var lweight := 1.0                # 0 = braço esquerdo só da animação, 1 = no alvo
var lbend := -1.0                 # >= 0: a mão esquerda aponta para ldir, mas o punho dobra no máximo isso (rad)
var lpalm := Vector3.DOWN         # com lbend: para onde a palma da mão esquerda vira (mundo)
var lfingers: Array = []          # curvatura de cada dedo da esquerda [polegar, indicador, médio, anelar, mindinho]
const TWIST_SHARE := 0.55         # parte do giro da mão que vai para o antebraço (o punho não torce)
var ltip_local := Vector3.ZERO    # ponta do indicador esquerdo, no espaço da lata (puxar o lacre)
var ltip_on := 0.0                # 0 = mão esquerda livre, 1 = ponta do indicador exatamente em ltip_local
## palma esquerda presa no objeto da mão direita (tampa do remédio): alvo da palma no espaço do objeto
## (origem = meio da palma na pele, X = do mindinho para o indicador, Y = para onde a palma olha, Z = dedos)
var lgrip_local := Transform3D.IDENTITY
var lgrip_on := 0.0               # 0 = alvos de lh/ldir/lpalm, 1 = palma exatamente em lgrip_local
var lpalm_node: Node3D = null     # recebe onde ficou a palma esquerda (mesmos eixos): tampa e comprimidos na mão
var rweight := 1.0                # braço direito: 0 = só a animação, 1 = no alvo (mistura osso a osso)
var hand_len := 0.09              # do punho até a junta do dedo médio (m), medido nos ossos
## bots: "skip" = neste quadro nada mudou (a animação dele não avançou): não recalcula e o esqueleto fica com a
## última pose ajustada; "fingers" = dedos fechando na arma (longe ninguém vê os dedos)
var skip := false
var fingers := true
const GRIP_PALM := 0.016          # da linha dos ossos até a pele da palma (m)
const GRIP_AT := 0.6              # o meio da palma: fração do punho até a junta do dedo médio
const FINGER_R := 0.0085          # meia grossura do dedo (m)
var _ids := {}
const CURL := [0.0, 1.0, 1.3, 0.85]        # dobra de cada junta (rad), dedos
const CURL_T := [0.0, 0.35, 0.55, 0.45]    # polegar

func _bone(sk: Skeleton3D, n: String) -> int:
	if not _ids.has(n):
		_ids[n] = sk.find_bone(n)
	return _ids[n]

## ossos dos dedos de um lado, guardados: [[junta 1, 2, 3, 4] do polegar ao mindinho] (-1 = não tem)
var _fing := {}
func _fingers(sk: Skeleton3D, s: String) -> Array:
	if not _fing.has(s):
		var out := []
		for fg in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
			var row := []
			for j in [1, 2, 3, 4]:
				row.append(_bone(sk, "%sHand%s%d" % [s, fg, j]))
			out.append(row)
		_fing[s] = out
	return _fing[s]

func _process_modification() -> void:
	if skip:
		return
	var sk := get_skeleton()
	if sk == null:
		return
	if hide_head:
		var hi := _bone(sk, "Head")
		if hi >= 0:
			sk.set_bone_pose_scale(hi, Vector3.ONE * 0.001)
	if amount <= 0.001:
		return
	var inv := sk.global_transform.affine_inverse()
	var ib := inv.basis.orthonormalized()
	if absf(pitch) > 0.001:
		# o tronco inclina para trás mirando para cima (para a frente mirando para baixo) e o pescoço e a
		# cabeça completam: o olhar acompanha a mira e os braços não precisam torcer
		var ax := (ib * side).normalized()
		for bw in [["Spine", 0.16], ["Spine1", 0.2], ["Spine2", 0.22], ["Neck", 0.14], ["Head", 0.2]]:
			var i := _bone(sk, String(bw[0]))
			if i >= 0:
				_rot_global(sk, i, Quaternion(ax, pitch * float(bw[1])))
	if absf(head_tilt) > 0.001:
		var ax2 := (ib * side).normalized()
		for bw in [["Neck", 0.45], ["Head", 0.55]]:
			var i := _bone(sk, String(bw[0]))
			if i >= 0:
				_rot_global(sk, i, Quaternion(ax2, head_tilt * float(bw[1])))
	if right_on and rweight > 0.001:
		var rch := _chain(sk, "Right") if rweight < 0.999 else []
		var rkeep: Array = []
		for i in rch:
			rkeep.append(sk.get_bone_pose_rotation(i))
		_arm(sk, "Right", inv * rh, ib * rdir, ib * rpole, ib * racross)
		if grip_node != null:
			_grip(sk)
		else:
			_curl(sk, "Right", rcurl, trigger_finger)
		for n in rch.size():
			var i: int = rch[n]
			sk.set_bone_pose_rotation(i, (rkeep[n] as Quaternion).slerp(sk.get_bone_pose_rotation(i), rweight))
	if left_on and lbend >= 0.0:
		_left_soft(sk, inv, ib)
	elif left_on:
		_arm(sk, "Left", inv * lh, ib * ldir, ib * lpole, ib * lacross)
		_curl(sk, "Left", lcurl, false)

## braço esquerdo abrindo a lata: resolve tudo por inteiro (braço, punho, dedos, ponta do indicador no lacre)
## e no fim mistura cada osso com a pose da animação (lweight): a mão chega e sai sem girar de repente
func _left_soft(sk: Skeleton3D, inv: Transform3D, ib: Basis) -> void:
	var lw := clampf(lweight, 0.0, 1.0) * amount
	if lw <= 0.001:
		return
	var chain := _lchain(sk)
	var keep: Array = []
	for i in chain:
		keep.append(sk.get_bone_pose_rotation(i))
	var a0 := amount
	amount = 1.0
	var w := inv * lh
	var pole := ib * lpole
	var palm := ib * lpalm
	var hd := ib * ldir
	var gon := clampf(lgrip_on, 0.0, 1.0) if grip_node != null else 0.0
	var gt := Transform3D.IDENTITY
	if gon > 0.001:
		# alvo da palma no objeto já no lugar (a mão direita acabou de pôr o frasco na palma dela)
		gt = grip_node.global_transform * lgrip_local
		var gb := gt.basis.orthonormalized()
		var wr := gt.origin - gb.y * GRIP_PALM - gb.z * hand_len * GRIP_AT
		w = w.lerp(inv * wr, gon)
		hd = hd.lerp(ib * gb.z, gon).normalized()
		palm = palm.lerp(ib * gb.y, gon).normalized()
	_arm_soft(sk, "Left", w, pole, hd, lbend, palm)
	_curl(sk, "Left", lcurl, false, lfingers)
	if gon > 0.001:
		# o punho anda até o meio da palma ficar no alvo (a mão acompanha o antebraço: repete até assentar)
		for k in 4:
			var fix := (gt.origin - (_lpalm(sk) as Transform3D).origin) * gon
			if fix.length() < 0.0008:
				break
			w += inv.basis * fix
			_arm_soft(sk, "Left", w, pole, hd, lbend, palm)
	elif ltip_on > 0.001 and grip_node != null:
		# a mão já tem o formato: move o punho até a ponta do indicador chegar no lacre (a mão acompanha o
		# antebraço, então repete umas vezes até assentar)
		var tgt := inv * (grip_node.global_transform * ltip_local)
		for k in 4:
			var fix := (tgt - _tip(sk, "LeftHandIndex")) * ltip_on
			if fix.length() < 0.02:
				break
			w += fix
			_arm_soft(sk, "Left", w, pole, hd, lbend, palm)
	amount = a0
	if lw < 0.999:
		for n in chain.size():
			var i: int = chain[n]
			sk.set_bone_pose_rotation(i, (keep[n] as Quaternion).slerp(sk.get_bone_pose_rotation(i), lw))
	if lpalm_node != null:
		lpalm_node.global_transform = _lpalm(sk)

## palma esquerda (mundo): origem no meio da palma, na pele; X do mindinho para o indicador, Y para onde a palma
## olha, Z para os dedos
func _lpalm(sk: Skeleton3D) -> Transform3D:
	var H := _gpos(sk, "LeftHand")
	var M := _gpos(sk, "LeftHandMiddle1")
	var along := (M - H).normalized()
	var across := _gpos(sk, "LeftHandIndex1") - _gpos(sk, "LeftHandPinky1")
	across = (across - along * across.dot(along)).normalized()
	var palm := along.cross(across).normalized()
	return Transform3D(Basis(across, palm, along), H + along * H.distance_to(M) * GRIP_AT + palm * GRIP_PALM)

func _lchain(sk: Skeleton3D) -> Array:
	return _chain(sk, "Left")

## ossos de um braço (ombro, cotovelo, punho e dedos), para misturar com a animação
var _chains := {}
func _chain(sk: Skeleton3D, s: String) -> Array:
	if not _chains.has(s):
		var out: Array = []
		for n in ["Arm", "ForeArm", "Hand"]:
			var i := _bone(sk, s + n)
			if i >= 0:
				out.append(i)
		for fg in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
			for j in [1, 2, 3, 4]:
				var i := _bone(sk, "%sHand%s%d" % [s, fg, j])
				if i >= 0:
					out.append(i)
		_chains[s] = out
	return _chains[s]

## braço até "target" (cotovelo para "pole"); a mão aponta para "hdir" mas o punho dobra no máximo "maxb" (rad)
## em relação ao antebraço, e a palma vira para "palm"; parte do giro vai para o antebraço (TWIST_SHARE)
func _arm_soft(sk: Skeleton3D, s: String, target: Vector3, pole: Vector3, hdir: Vector3, maxb: float, palm: Vector3) -> void:
	if not _ik2(sk, s, target, pole):
		return
	var ie := _bone(sk, s + "ForeArm")
	var ih := _bone(sk, s + "Hand")
	var im := _bone(sk, s + "HandMiddle1")
	var ii := _bone(sk, s + "HandIndex1")
	var ip := _bone(sk, s + "HandPinky1")
	if im < 0 or ii < 0 or ip < 0:
		return
	for step in 2:
		var E := sk.get_bone_global_pose(ie).origin
		var W := sk.get_bone_global_pose(ih).origin
		var f := (W - E).normalized()
		var hd := hdir.normalized()
		var ang0 := f.angle_to(hd)
		if ang0 > maxb and ang0 > 1e-4:
			var axb := f.cross(hd)
			if axb.length() > 1e-5:
				hd = f.rotated(axb.normalized(), maxb)
		var pl := palm - hd * palm.dot(hd)
		if pl.length() < 1e-4:
			return
		pl = pl.normalized()
		var across := hd.cross(pl) if s == "Left" else pl.cross(hd)
		_aim_bone(sk, ih, sk.get_bone_global_pose(im).origin - W, hd)
		var ax := (sk.get_bone_global_pose(im).origin - W).normalized()
		var cur := sk.get_bone_global_pose(ip).origin - sk.get_bone_global_pose(ii).origin
		cur -= ax * cur.dot(ax)
		var want := across - ax * across.dot(ax)
		if cur.length() < 1e-4 or want.length() < 1e-4:
			return
		var ang := cur.normalized().signed_angle_to(want.normalized(), ax)
		if step == 0:
			_rot_global(sk, ie, Quaternion(f, ang * TWIST_SHARE))      # o antebraço gira junto (rádio e ulna)
		else:
			_rot_global(sk, ih, Quaternion(ax, ang))

## gira um osso no espaço do esqueleto (q aplicado por cima da rotação atual), misturando com "amount"
func _rot_global(sk: Skeleton3D, i: int, q: Quaternion) -> void:
	var g := sk.get_bone_global_pose(i)
	var ng := Basis(q) * g.basis.orthonormalized()
	var p := sk.get_bone_parent(i)
	var pb := sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis()
	var lq := (pb.inverse() * ng).get_rotation_quaternion()
	sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(lq, amount))

func _aim_bone(sk: Skeleton3D, i: int, cur: Vector3, want: Vector3) -> void:
	if cur.length() < 1e-5 or want.length() < 1e-5:
		return
	_rot_global(sk, i, Quaternion(cur.normalized(), want.normalized()))

## ombro e cotovelo: o punho vai para "target" e o cotovelo dobra para o lado de "pole" (cálculo de 2 ossos)
func _ik2(sk: Skeleton3D, s: String, target: Vector3, pole: Vector3) -> bool:
	var ia := _bone(sk, s + "Arm")
	var ie := _bone(sk, s + "ForeArm")
	var ih := _bone(sk, s + "Hand")
	if ia < 0 or ie < 0 or ih < 0:
		return false
	var A := sk.get_bone_global_pose(ia).origin
	var B := sk.get_bone_global_pose(ie).origin
	var C := sk.get_bone_global_pose(ih).origin
	var L1 := A.distance_to(B)
	var L2 := B.distance_to(C)
	var v := target - A
	var d := clampf(v.length(), absf(L1 - L2) + 0.01, (L1 + L2) * 0.998)
	var vn := v.normalized()
	var p := pole - vn * pole.dot(vn)
	if p.length() < 1e-4:
		p = Vector3.DOWN - vn * Vector3.DOWN.dot(vn)
	p = p.normalized()
	var a := (L1 * L1 + d * d - L2 * L2) / (2.0 * d)
	var h := sqrt(maxf(0.0, L1 * L1 - a * a))
	var elbow := A + vn * a + p * h
	_aim_bone(sk, ia, B - A, elbow - A)
	var B2 := sk.get_bone_global_pose(ie).origin
	var C2 := sk.get_bone_global_pose(ih).origin
	_aim_bone(sk, ie, C2 - B2, (A + vn * d) - B2)
	return true

func _arm(sk: Skeleton3D, s: String, target: Vector3, hdir: Vector3, pole: Vector3, across: Vector3) -> void:
	if not _ik2(sk, s, target, pole):
		return
	var ih := _bone(sk, s + "Hand")
	var im := _bone(sk, s + "HandMiddle1")
	if im >= 0:
		var H := sk.get_bone_global_pose(ih).origin
		var M := sk.get_bone_global_pose(im).origin
		_aim_bone(sk, ih, M - H, hdir)
		# gira a mão em volta do eixo dos dedos: indicador e mindinho do jeito que seguram a arma
		var ii := _bone(sk, s + "HandIndex1")
		var ip := _bone(sk, s + "HandPinky1")
		if ii >= 0 and ip >= 0 and across.length() > 0.01:
			var ax := (sk.get_bone_global_pose(im).origin - sk.get_bone_global_pose(ih).origin).normalized()
			var cur := sk.get_bone_global_pose(ip).origin - sk.get_bone_global_pose(ii).origin
			cur -= ax * cur.dot(ax)
			var want := across - ax * across.dot(ax)
			if cur.length() > 1e-4 and want.length() > 1e-4:
				_rot_global(sk, ih, Quaternion(ax, cur.normalized().signed_angle_to(want.normalized(), ax)))

## fecha os dedos em volta da arma (cada junta gira em direção à palma)
func _curl(sk: Skeleton3D, s: String, amt: float, trig: bool, per: Array = []) -> void:
	if amt <= 0.01 or not fingers:
		return
	var ih := _bone(sk, s + "Hand")
	var ii := _bone(sk, s + "HandIndex1")
	var ip := _bone(sk, s + "HandPinky1")
	var im := _bone(sk, s + "HandMiddle1")
	if ih < 0 or ii < 0 or ip < 0 or im < 0:
		return
	var across := sk.get_bone_global_pose(ii).origin - sk.get_bone_global_pose(ip).origin
	var along := sk.get_bone_global_pose(im).origin - sk.get_bone_global_pose(ih).origin
	var palm := across.cross(along).normalized() * (-1.0 if s == "Left" else 1.0)
	# com "per" (mão esquerda abrindo a lata) o eixo de dobra de cada dedo (a dobradiça) sai da 1ª junta e vale
	# para as outras: recalcular em cada junta vira o eixo ao contrário quando o dedo passa de 90° e a ponta
	# dobra para trás (mão em garra). Sem "per" (armas, soco) fica o cálculo de sempre, junta por junta.
	var fixed := per.size() == 5
	var F := _fingers(sk, s)
	for fi in 5:
		var row: Array = F[fi]
		var fm: float = float(per[fi]) if fixed else 1.0
		var hinge := Vector3.ZERO
		for j in [1, 2, 3]:
			var b: int = row[j - 1]
			if b < 0:
				continue
			if hinge == Vector3.ZERO or not fixed:
				var c: int = row[j]
				var b0 := sk.get_bone_global_pose(b).origin
				var dir: Vector3
				if c >= 0:
					dir = sk.get_bone_global_pose(c).origin - b0
				else:
					dir = b0 - sk.get_bone_global_pose(sk.get_bone_parent(b)).origin
				var ax := dir.cross(palm)
				if ax.length() < 1e-5:
					if fixed:
						break
					continue
				hinge = ax.normalized()
			var ang: float = (CURL_T[j] if fi == 0 else CURL[j]) * amt * fm
			if fi == 1 and trig:
				ang *= 0.3
			_rot_global(sk, b, Quaternion(hinge, ang))

## ponta do dedo (espaço do esqueleto): o osso 4 se existir, senão a 3ª falange esticada
func _tip(sk: Skeleton3D, f: String) -> Vector3:
	var i4 := _bone(sk, f + "4")
	if i4 >= 0:
		return sk.get_bone_global_pose(i4).origin
	var b3 := sk.get_bone_global_pose(_bone(sk, f + "3")).origin
	return b3 + (b3 - sk.get_bone_global_pose(_bone(sk, f + "2")).origin) * 0.8

# ---------------- objeto na mão (lata) ----------------
func _gpos(sk: Skeleton3D, n: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(_bone(sk, n)).origin

## põe a lata na palma (pela posição de verdade dos ossos) e fecha os dedos em volta dela
func _grip(sk: Skeleton3D) -> void:
	for n in ["RightHand", "RightHandMiddle1", "RightHandIndex1", "RightHandPinky1"]:
		if _bone(sk, n) < 0:
			return
	var H := _gpos(sk, "RightHand")
	var M := _gpos(sk, "RightHandMiddle1")
	var I := _gpos(sk, "RightHandIndex1")
	var P := _gpos(sk, "RightHandPinky1")
	hand_len = H.distance_to(M)
	var along := (M - H).normalized()
	var across := I - P
	across = (across - along * across.dot(along)).normalized()       # do mindinho para o indicador = eixo da lata
	var palm := across.cross(along).normalized()
	var pc := H + along * hand_len * GRIP_AT + palm * (GRIP_PALM + grip_r)
	var base := pc - across * grip_y
	var z := (-palm).rotated(across, grip_turn)
	grip_node.global_transform = Transform3D(Basis(across.cross(z).normalized(), across, z), base)
	var ib := sk.global_transform.basis.orthonormalized().inverse()
	for fg in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
		_wrap(sk, fg, base, across, palm, ib)

## distância de um ponto até a superfície da lata (negativo = dentro); fora da altura dela não encosta
func _can_gap(p: Vector3, base: Vector3, ax: Vector3) -> float:
	var v := p - base
	var h := v.dot(ax)
	if h < -0.01 or h > grip_h + 0.01:
		return 1.0
	return (v - ax * h).length() - grip_r

## dedo fecha junta por junta até a ponta da junta encostar na lata (com a grossura do dedo)
func _wrap(sk: Skeleton3D, fg: String, base: Vector3, ax: Vector3, palm: Vector3, ib: Basis) -> void:
	var thumb := fg == "Thumb"
	for j in [1, 2, 3]:
		var b := _bone(sk, "RightHand%s%d" % [fg, j])
		if b < 0:
			return
		var b0 := _gpos(sk, "RightHand%s%d" % [fg, j])
		var tip: Vector3
		if j < 3:
			tip = _gpos(sk, "RightHand%s%d" % [fg, j + 1])
		else:
			var prev := _gpos(sk, "RightHand%s%d" % [fg, j - 1])
			tip = b0 + (b0 - prev) * 0.8
		var seg := tip - b0
		if seg.length() < 1e-4:
			continue
		var rax := seg.cross(palm)
		if rax.length() < 1e-5:
			continue
		rax = rax.normalized()
		var amax := 1.0 if thumb else 1.65
		var step := 0.06
		var best := 0.0
		var a := step
		while a <= amax:
			var t2 := b0 + seg.rotated(rax, a)
			var mid := b0 + seg.rotated(rax, a) * 0.5
			if _can_gap(t2, base, ax) < FINGER_R or _can_gap(mid, base, ax) < FINGER_R:
				break
			best = a
			a += step
		if best > 0.0:
			_rot_global(sk, b, Quaternion((ib * rax).normalized(), best))
