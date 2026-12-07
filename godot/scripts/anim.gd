## Animações do personagem (parado / andando / correndo), vindas de animations.glb (esqueleto Mixamo),
## passadas para o esqueleto do human.glb — o mesmo método do jogo antigo (realism.js):
## os dois esqueletos são "calibrados" numa pose de referência (frente em +Z, braços e pernas para baixo),
## e cada quadro da animação vira "rotação em relação à pose de referência", que serve para qualquer esqueleto.
class_name DZAnim
extends RefCounted

const BAKE := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
	"RightShoulder", "RightArm", "RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase",
	"RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]
const FRAMES := 30
const DZPoses = preload("res://scripts/poses.gd")

static var no_baked := false   # tools/bake_anims.gd liga para montar de novo
static var _libs := {}     # personagem -> biblioteca (cada esqueleto tem suas medidas)

## esqueleto genérico: rotação/posição local de cada osso, pai e giro da base
class Rig:
	var names: Array = []          # pais antes dos filhos
	var parent := {}               # osso -> pai ("" = raiz)
	var lrot := {}                 # osso -> Quaternion local
	var lpos := {}                 # osso -> Vector3 local
	var base_rot := Quaternion.IDENTITY
	var base_pos := Vector3.ZERO
	var wrot := {}
	var wpos := {}
	func update() -> void:
		for n in names:
			var p: String = parent[n]
			var pr: Quaternion = base_rot if p == "" else wrot[p]
			var pp: Vector3 = base_pos if p == "" else wpos[p]
			wrot[n] = pr * (lrot[n] as Quaternion)
			wpos[n] = pp + pr * (lpos[n] as Vector3)
	func set_world(n: String, q: Quaternion) -> void:
		var p: String = parent[n]
		var pr: Quaternion = base_rot if p == "" else wrot[p]
		lrot[n] = (pr.inverse() * q).normalized()
		update()
	func aim(b: String, c: String, dir: Vector3) -> void:
		if not wpos.has(b) or not wpos.has(c):
			return
		var v: Vector3 = ((wpos[c] as Vector3) - (wpos[b] as Vector3)).normalized()
		if v.length() < 0.5:
			return
		set_world(b, Quaternion(v, dir.normalized()) * (wrot[b] as Quaternion))
	## pose de referência: frente em +Z, braços levemente afastados para baixo, pernas retas
	func calibrate() -> Dictionary:
		update()
		if wpos.has("LeftFoot") and wpos.has("LeftToeBase") and ((wpos["LeftToeBase"] as Vector3) - (wpos["LeftFoot"] as Vector3)).z < 0:
			base_rot = Quaternion(Vector3.UP, PI) * base_rot
			update()
		var dn := Vector3(0, -1, 0)
		for s in ["Left", "Right"]:
			var out := Vector3((-1.0 if s == "Right" else 1.0) * 0.14, -1, 0)
			aim(s + "Arm", s + "ForeArm", out)
			aim(s + "ForeArm", s + "Hand", dn)
			aim(s + "Hand", s + "HandMiddle1", dn)
			aim(s + "UpLeg", s + "Leg", dn)
			aim(s + "Leg", s + "Foot", dn)
		var q0 := {}
		for n in names:
			q0[n] = wrot[n]
		return q0

static func _bone(n: String) -> String:
	return n.replace("mixamorig:", "").replace("mixamorig_", "").replace("mixamorig", "")

static func find_skeleton(root: Node) -> Skeleton3D:
	var l := root.find_children("*", "Skeleton3D", true, false)
	return l[0] as Skeleton3D if l.size() > 0 else null

static func attach(model_root: Node3D) -> AnimationPlayer:
	var skel := find_skeleton(model_root)
	if skel == null:
		return null
	# o repouso dos ossos veio vazio na importação: usa a pose real como repouso
	for i in skel.get_bone_count():
		skel.set_bone_rest(i, Transform3D(Basis(skel.get_bone_pose_rotation(i)).scaled(skel.get_bone_pose_scale(i)), skel.get_bone_pose_position(i)))
	var kind := String(model_root.get_meta("ch", "m"))
	if not _libs.has(kind):
		# prontas (tools/bake_anims.gd): montar aqui levava ~10 s no celular no começo da partida
		var bp := "res://assets/anim_lib_%s.res" % kind
		if not no_baked and ResourceLoader.exists(bp):
			_libs[kind] = load(bp)
		else:
			_libs[kind] = _build(model_root, skel)
	var _lib: AnimationLibrary = _libs[kind]
	var ap := AnimationPlayer.new()
	ap.name = "DZAnim"
	model_root.add_child(ap)
	ap.root_node = NodePath("..")
	if _lib != null:
		ap.add_animation_library("", _lib)
	return ap

static func _chain(n: Node, stop: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var x: Node = n
	while x != null and x != stop:
		if x is Node3D:
			var nx := x as Node3D
			t = Transform3D(Basis(nx.quaternion), nx.position) * t
		x = x.get_parent()
	return t

static func _build(model_root: Node3D, skel: Skeleton3D) -> AnimationLibrary:
	var src_scene: PackedScene = load("res://assets/animations.glb")
	if src_scene == null:
		return null
	var src := src_scene.instantiate()
	var players := src.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		src.free()
		return null
	var src_ap := players[0] as AnimationPlayer
	# ----- esqueleto de origem (nós Mixamo) -----
	var S := Rig.new()
	var snodes := {}
	var hips: Node3D = null
	for n in src.find_children("mixamorig*", "Node3D", true, false):
		snodes[_bone(String(n.name))] = n
		if _bone(String(n.name)) == "Hips":
			hips = n
	if hips == null:
		src.free()
		return null
	var top := _chain(hips.get_parent(), src)
	S.base_rot = top.basis.get_rotation_quaternion()
	var walk_src := func(self_ref: Callable, n: Node3D, p: String) -> void:
		var b := _bone(String(n.name))
		S.names.append(b)
		S.parent[b] = p
		S.lrot[b] = n.quaternion
		S.lpos[b] = n.position * top.basis.get_scale().x
		for c in n.get_children():
			if c is Node3D and String(c.name).begins_with("mixamorig"):
				self_ref.call(self_ref, c, b)
	walk_src.call(walk_src, hips, "")
	var src_l0 := S.lrot.duplicate()
	var q0s := S.calibrate()
	var src_base := S.base_rot
	# ----- esqueleto de destino (human.glb) -----
	var D := Rig.new()
	var ttop := _chain(skel, model_root)
	D.base_rot = ttop.basis.get_rotation_quaternion()
	var walk_tgt := func(self_ref: Callable, bi: int, p: String) -> void:
		var b := skel.get_bone_name(bi)
		D.names.append(b)
		D.parent[b] = p
		# neste personagem a pose real fica na "pose" do osso (o repouso veio vazio na importação)
		D.lrot[b] = skel.get_bone_pose_rotation(bi)
		D.lpos[b] = skel.get_bone_pose_position(bi)
		for c in skel.get_bone_children(bi):
			self_ref.call(self_ref, c, b)
	for bi in skel.get_bone_count():
		if skel.get_bone_parent(bi) < 0:
			walk_tgt.call(walk_tgt, bi, "")
	var q0t := D.calibrate()
	var l0t := D.lrot.duplicate()
	# posições (a partir da raiz do esqueleto) para medir a altura dos pés em cada quadro
	var chain := func(rots: Dictionary) -> Dictionary:
		var wp := {}
		for b in D.names:
			var p: String = D.parent[b]
			wp[b] = Vector3.ZERO if p == "" else (wp[p] as Vector3) + (rots[p] as Quaternion) * (D.lpos[b] as Vector3)
		return wp
	var ref_wp: Dictionary = chain.call(D.wrot)
	var hi := skel.find_bone("Hips")
	var tgt_base := D.base_rot
	var skel_rot := ttop.basis.get_rotation_quaternion()   # giro real do esqueleto (sem a virada de calibração)
	var lib := AnimationLibrary.new()
	for anim_name in src_ap.get_animation_list():
		var a := src_ap.get_animation(anim_name)
		var trk := {}
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				var path := a.track_get_path(t)
				trk[_bone(String(path.get_name(path.get_name_count() - 1)))] = t
		var out := Animation.new()
		out.length = a.length
		out.loop_mode = Animation.LOOP_LINEAR
		var tracks := {}
		var hip_t := -1
		if hi >= 0:
			hip_t = out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(hip_t, NodePath(str(model_root.get_path_to(skel)) + ":Hips"))
		for b in D.names:
			if b in BAKE or (l0t[b] as Quaternion).angle_to(skel.get_bone_pose_rotation(skel.find_bone(b))) > 0.01:
				var nt := out.add_track(Animation.TYPE_ROTATION_3D)
				out.track_set_path(nt, NodePath(str(model_root.get_path_to(skel)) + ":" + b))
				tracks[b] = nt
		for i in FRAMES + 1:
			var time := a.length * i / FRAMES
			# pose animada da origem
			S.base_rot = src_base
			for b in S.names:
				S.lrot[b] = a.rotation_track_interpolate(trk[b], time) if trk.has(b) else src_l0[b]
			S.update()
			# pose do destino: osso da lista = mesma rotação relativa à referência; os outros seguem o pai
			var aw := {}
			for b in D.names:
				var p: String = D.parent[b]
				var pa: Quaternion = tgt_base if p == "" else aw[p]
				if b in BAKE and S.wrot.has(b) and q0s.has(b):
					var f: Quaternion = (S.wrot[b] as Quaternion) * (q0s[b] as Quaternion).inverse()
					aw[b] = (f * (q0t[b] as Quaternion)).normalized()
				else:
					aw[b] = (pa * (l0t[b] as Quaternion)).normalized()
				if tracks.has(b):
					var pr: Quaternion = skel_rot if p == "" else aw[p]
					var local: Quaternion = (pr.inverse() * (aw[b] as Quaternion)).normalized()
					out.rotation_track_insert_key(tracks[b], time, local)
			# quadril na altura certa: o pé mais baixo encosta no chão (as animações vêm com o quadril parado
			# na altura da pose de referência; com os joelhos dobrados os pés ficavam alguns centímetros no ar)
			if hip_t >= 0:
				var wp: Dictionary = chain.call(aw)
				var lift := 0.0
				var found := false
				for sd in ["Left", "Right"]:
					if wp.has(sd + "Foot") and wp.has(sd + "ToeBase"):
						var l := minf((wp[sd + "ToeBase"] as Vector3).y - (ref_wp[sd + "ToeBase"] as Vector3).y,
							(wp[sd + "Foot"] as Vector3).y - (ref_wp[sd + "Foot"] as Vector3).y)
						lift = l if not found else minf(lift, l)
						found = true
				out.position_track_insert_key(hip_t, time, skel.get_bone_pose_position(hi) + skel_rot.inverse() * Vector3(0, -lift, 0))
		lib.add_animation(String(anim_name), out)
	src.free()
	DZPoses.build(lib, D, l0t, tgt_base, skel_rot, model_root, skel)
	return lib

