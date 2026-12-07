## Roupas do personagem. A camiseta é feita a partir da própria pele do tronco e dos braços do boneco (mesmos ossos e pesos),
## afastada do corpo e um pouco mais solta na barriga e na barra, então dobra junto em qualquer animação sem atravessar.
## O balanço do tecido é uma mola por personagem (scripts/outfit_cloth.gd) que o shader aplica mais na barra e nas mangas.
extends RefCounted

const SHIRTS := {
	"camiseta_deadzone": {"name": "Camiseta Deadzone", "desc": "Preta, caveira na frente e DEADZONE nas costas", "print": "res://assets/outfit/camiseta_estampa.png", "rar": "epico"},
}
const SHOES := {
	"tenis_dz_low": {"name": "Tênis DZ Low", "desc": "Cano baixo de couro preto, branco e vermelho, raio vermelho na lateral", "rar": "raro"},
}
const HEM := 88.0          # altura da barra (cm, pose de descanso)
const SLEEVE := 19.0       # comprimento da manga a partir do ombro (cm)

static var _mesh: ArrayMesh = null
static var _shader: Shader = null

static var _shoe_shader: Shader = null

static func owned() -> Array:
	return SHIRTS.keys() + SHOES.keys()

static func slot_of(id: String) -> String:
	return "shoes" if SHOES.has(id) else "shirt"

static func info(id: String) -> Dictionary:
	return SHOES[id] if SHOES.has(id) else SHIRTS.get(id, {})

## o que está vestido em cada parte ("shirt", "shoes")
static func equipped(slot := "shirt") -> String:
	var o = Game.profile.get("outfit", {})
	if not (o is Dictionary):
		o = {}
	# perfis antigos não têm a parte do pé (ou têm o modelo que saiu do jogo): o tênis novo já vem calçado
	if slot == "shoes" and (not o.has("shoes") or String(o.shoes) == "tenis_dz_strike"):
		return "tenis_dz_low"
	return String(o.get(slot, ""))

static func set_equipped(id: String, slot := "") -> void:
	var o = Game.profile.get("outfit", {})
	if not (o is Dictionary):
		o = {}
	o[slot if slot != "" else slot_of(id)] = id
	Game.profile["outfit"] = o
	Game.save()

## veste tudo o que está no perfil
static func apply_all(root: Node3D) -> void:
	apply(root, equipped("shirt"))
	apply_shoes(root, equipped("shoes"))

## tênis (id "" tira)
static func apply_shoes(root: Node3D, id: String) -> void:
	var body: MeshInstance3D = _body(root)
	if body == null:
		return
	var old: Node = body.get_parent().get_node_or_null("Tenis")
	if old:
		old.get_parent().remove_child(old)
		old.queue_free()
	if id == "" or not SHOES.has(id):
		return
	var mi := MeshInstance3D.new()
	mi.name = "Tenis"
	mi.mesh = load("res://scripts/outfit_shoe.gd").mesh(body)
	mi.skin = body.skin
	body.get_parent().add_child(mi)
	mi.skeleton = mi.get_path_to(skel(body))
	var mat := ShaderMaterial.new()
	if _shoe_shader == null:
		_shoe_shader = load("res://assets/outfit/tenis.gdshader")
	mat.shader = _shoe_shader
	mat.set_shader_parameter("malha", load("res://assets/outfit/malha.png"))
	mi.material_override = mat

## veste (id "" tira) — root é o nó que DZChar.make() devolve
static func apply(root: Node3D, id: String) -> void:
	var body: MeshInstance3D = _body(root)
	if body == null:
		return
	var old: Node = body.get_parent().get_node_or_null("Camiseta")
	if old:
		old.get_parent().remove_child(old)
		old.queue_free()
	var oc: Node = root.get_node_or_null("Tecido")
	if oc:
		root.remove_child(oc)
		oc.queue_free()
	if id == "" or not SHIRTS.has(id):
		return
	var mi := MeshInstance3D.new()
	mi.name = "Camiseta"
	mi.mesh = shirt_mesh(body)
	mi.skin = body.skin
	body.get_parent().add_child(mi)
	mi.skeleton = mi.get_path_to(skel(body))
	var mat := ShaderMaterial.new()
	if _shader == null:
		_shader = load("res://assets/outfit/camiseta.gdshader")
	mat.shader = _shader
	mat.set_shader_parameter("estampa", load(String(SHIRTS[id].print)))
	mat.set_shader_parameter("malha", load("res://assets/outfit/malha.png"))
	mi.material_override = mat
	var cl: Node = load("res://scripts/outfit_cloth.gd").new()
	cl.name = "Tecido"
	cl.root = root
	cl.mi = mi
	cl.mat = mat
	root.add_child(cl)

static func _body(root: Node) -> MeshInstance3D:
	if root.get_meta("ch", "m") == "f":
		return null      # a personagem feminina já vem vestida (roupa faz parte do modelo)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if n.name == "RB_Body":
			return n
	return null

## malha da camiseta (feita uma vez e reaproveitada por todos)
static func shirt_mesh(body: MeshInstance3D) -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var torso := {}
	for nm in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "LeftShoulder", "RightShoulder", "LeftArm", "RightArm"]:
		torso[nm] = true
	var o := {"V": PackedVector3Array(), "N": PackedVector3Array(), "B": PackedInt32Array(), "W": PackedFloat32Array(),
		"UV": PackedVector2Array(), "UV2": PackedVector2Array(), "C": PackedColorArray(), "I": PackedInt32Array()}
	var nb := 4
	# o peito de cima e o pescoço estão na malha da cabeça (superfície 1): as duas entram no corte
	for si in body.mesh.get_surface_count():
		var a: Array = body.mesh.surface_get_arrays(si)
		nb = _part(a, body, torso, o)
	var oV: PackedVector3Array = o.V
	var oN: PackedVector3Array = o.N
	var oB: PackedInt32Array = o.B
	var oW: PackedFloat32Array = o.W
	var oUV: PackedVector2Array = o.UV
	var oUV2: PackedVector2Array = o.UV2
	var oC: PackedColorArray = o.C
	var oI: PackedInt32Array = o.I
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = oV
	arr[Mesh.ARRAY_NORMAL] = oN
	arr[Mesh.ARRAY_BONES] = oB
	arr[Mesh.ARRAY_WEIGHTS] = oW
	arr[Mesh.ARRAY_TEX_UV] = oUV
	arr[Mesh.ARRAY_TEX_UV2] = oUV2
	arr[Mesh.ARRAY_COLOR] = oC
	arr[Mesh.ARRAY_INDEX] = oI
	_mesh = ArrayMesh.new()
	var fl := 0
	if nb == 8:
		fl = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fl)
	print("camiseta: %d vértices, %d triângulos" % [oV.size(), oI.size() / 3])
	return _mesh

static func _part(a: Array, body: MeshInstance3D, torso: Dictionary, o: Dictionary) -> int:
	var oV: PackedVector3Array = o.V
	var oN: PackedVector3Array = o.N
	var oB: PackedInt32Array = o.B
	var oW: PackedFloat32Array = o.W
	var oUV: PackedVector2Array = o.UV
	var oUV2: PackedVector2Array = o.UV2
	var oC: PackedColorArray = o.C
	var oI: PackedInt32Array = o.I
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var B = a[Mesh.ARRAY_BONES]
	var W = a[Mesh.ARRAY_WEIGHTS]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var nb: int = B.size() / V.size()
	var sk: Skin = body.skin
	var sk3: Skeleton3D = skel(body)
	# normal média por posição (vértices repetidos nas costuras da textura recebem o mesmo deslocamento: sem rasgos)
	var nsum := {}
	for i in V.size():
		var k: Vector3i = Vector3i((V[i] * 20.0).round())
		nsum[k] = nsum.get(k, Vector3.ZERO) + N[i]
	# campo "dentro da camiseta" (> 0 dentro): barra, gola e ponta da manga. Os triângulos que cruzam a costura são cortados
	# exatamente em f = 0, então as bordas saem lisas mesmo com a malha do corpo sendo grossa.
	var F := PackedFloat32Array()
	F.resize(V.size())
	var P := PackedVector3Array()        # posição já afastada do corpo
	P.resize(V.size())
	var NN := PackedVector3Array()
	NN.resize(V.size())
	var U1 := PackedVector2Array()
	U1.resize(V.size())
	var U2 := PackedVector2Array()
	U2.resize(V.size())
	var CC := PackedColorArray()
	CC.resize(V.size())
	for i in V.size():
		var bi := 0
		var bw := -1.0
		for k in nb:
			if float(W[i * nb + k]) > bw:
				bw = W[i * nb + k]
				bi = B[i * nb + k]
		var bname: String = sk.get_bind_name(bi)
		if bname == "":
			bname = sk3.get_bone_name(sk.get_bind_bone(bi))
		var p: Vector3 = V[i]
		var is_arm := bname.ends_with("Arm") and not bname.ends_with("ForeArm")
		if not is_arm and not torso.has(bname):
			F[i] = -4.0
			continue
		var sgn := signf(p.x) if p.x != 0.0 else 1.0
		# manga: distância ao longo do braço a partir do ombro
		var t := (p - Vector3(19.0 * sgn, 1.0, 141.0)).dot(Vector3(21.0 * sgn, -1.0, -20.0).normalized())
		var sleeve := is_arm or (absf(p.x) > 17.0 and p.z > 128.0)
		# gola careca: mais baixa na frente, sobe rápido para os ombros
		var collar := 150.2 + 0.085 * p.x * p.x - 2.6 * smoothstep(-2.0, -9.0, p.y)
		var f := minf(p.z - HEM, collar - p.z)
		var t2 := 0.0
		if sleeve:
			f = minf(f, SLEEVE - t)
			t2 = clampf(t / SLEEVE, 0.0, 1.0)
		F[i] = f
		var n: Vector3 = (nsum[Vector3i((p * 20.0).round())] as Vector3).normalized()
		var off: float
		var sway: float
		if sleeve and t > 0.0:
			off = 0.9 + 1.0 * smoothstep(0.3, 1.0, t2)                  # manga abre na ponta
			sway = 0.45 * smoothstep(0.35, 1.0, t2)
		else:
			off = 0.85 + 1.5 * smoothstep(128.0, 100.0, p.z) + 0.9 * smoothstep(97.0, HEM, p.z)
			sway = smoothstep(126.0, HEM, p.z)
			sway *= sway
		P[i] = p + n * off
		NN[i] = n
		U1[i] = Vector2(p.y, t2)
		U2[i] = Vector2(p.x, p.z)
		CC[i] = Color(sway, n.y * 0.5 + 0.5, absf(n.x), 1.0)
	var vid := {}         # vértice de origem -> índice novo
	var eid := {}         # aresta cortada -> índice novo
	var put := func(i: int) -> int:
		if vid.has(i):
			return vid[i]
		var ni := oV.size()
		vid[i] = ni
		oV.append(P[i]); oN.append(NN[i]); oUV.append(U1[i]); oUV2.append(U2[i]); oC.append(CC[i])
		for k in nb:
			oB.append(B[i * nb + k]); oW.append(W[i * nb + k])
		return ni
	var cut := func(i: int, j: int) -> int:      # i dentro, j fora
		var key := Vector2i(i, j)
		if eid.has(key):
			return eid[key]
		var s := F[i] / (F[i] - F[j])
		var ni := oV.size()
		eid[key] = ni
		# o vértice de fora pode não ter atributos (osso fora da camiseta): usa a posição do corpo afastada como a do de dentro
		var pj: Vector3 = P[j] if F[j] > -4.0 else V[j] + NN[i] * (P[i] - V[i]).length()
		var nj: Vector3 = NN[j] if F[j] > -4.0 else NN[i]
		var vj := V[j]
		oV.append(P[i].lerp(pj, s)); oN.append(NN[i].lerp(nj, s).normalized())
		oUV.append(Vector2(lerpf(U1[i].x, vj.y, s), U1[i].y if F[j] <= -4.0 else lerpf(U1[i].y, U1[j].y, s)))
		oUV2.append(U2[i].lerp(Vector2(vj.x, vj.z), s))
		oC.append(CC[i] if F[j] <= -4.0 else CC[i].lerp(CC[j], s))
		for k in nb:
			oB.append(B[i * nb + k]); oW.append(W[i * nb + k])
		return ni
	for f in range(0, I.size(), 3):
		var tri := [I[f], I[f + 1], I[f + 2]]
		var ins := 0
		for i in tri:
			if F[i] > 0.0:
				ins += 1
		if ins == 0:
			continue
		if ins == 3:
			for i in tri:
				oI.append(put.call(i))
			continue
		# gira o triângulo (mantendo o sentido) para o caso ficar sempre no mesmo lugar
		for r in 3:
			var a0: int = tri[0]
			var a1: int = tri[1]
			var a2: int = tri[2]
			if ins == 1 and F[a0] > 0.0:
				var x0: int = put.call(a0)
				oI.append(x0); oI.append(cut.call(a0, a1)); oI.append(cut.call(a0, a2))
				break
			if ins == 2 and F[a2] <= 0.0:
				var y0: int = put.call(a0)
				var y1: int = put.call(a1)
				var e12: int = cut.call(a1, a2)
				var e02: int = cut.call(a0, a2)
				oI.append(y0); oI.append(y1); oI.append(e12)
				oI.append(y0); oI.append(e12); oI.append(e02)
				break
			tri = [a1, a2, a0]
	o.V = oV; o.N = oN; o.B = oB; o.W = oW; o.UV = oUV; o.UV2 = oUV2; o.C = oC; o.I = oI
	return nb

## esqueleto de uma malha com ossos. No Godot 4.7 o caminho "skeleton" dos modelos importados vem vazio
## (vale o Skeleton3D pai); no 4.3 vinha preenchido. Funciona nos dois casos.
static func skel(mi: MeshInstance3D) -> Skeleton3D:
	if not mi.skeleton.is_empty() and mi.has_node(mi.skeleton):
		var s = mi.get_node(mi.skeleton)
		if s is Skeleton3D:
			return s
	var n: Node = mi.get_parent()
	while n != null and not (n is Skeleton3D):
		n = n.get_parent()
	return n as Skeleton3D
