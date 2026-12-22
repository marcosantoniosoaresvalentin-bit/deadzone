## ASA DE PLANAR: o tecido entre os braços e o corpo (do pulso até a coxa) e entre as pernas (do meio das pernas até os
## tornozelos), preso nos ossos do personagem. A malha é refeita cada vez que o esqueleto anda (sinal skeleton_updated,
## já com a pose final), então acompanha qualquer animação: abrir, planar, curvas, mergulho e o pouso.
##  - abrir(): o tecido sai do sovaco / do meio das pernas e desenrola até as pontas (0,3 s);
##  - fechar(): enrola de volta (0,22 s) e some;
##  - o ar enche o tecido por baixo (empurra para o lado das costas) e a borda de trás tremula mais forte quanto maior
##    a velocidade ("vento" 0..1).
## Leve para o celular: ~200 vértices e só existe enquanto alguém está planando (fechada, não desenha nem calcula).
extends MeshInstance3D

const TEX := "res://assets/asa/tecido.png"
const T_ABRE := 0.3
const T_FECHA := 0.22
const NS_B := 9        # asa do braço: linhas do sovaco até a borda de trás
const NT_B := 6        #               colunas do braço até o corpo
const NS_P := 8        # asa das pernas: linhas do meio das pernas até os tornozelos
const NT_P := 7        #                 colunas da perna esquerda até a direita
const OSSOS := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "LeftArm", "LeftForeArm", "LeftHand", "LeftHandMiddle1",
	"RightArm", "RightForeArm", "RightHand", "RightHandMiddle1", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg",
	"RightLeg", "RightFoot"]

static var _mat: StandardMaterial3D

var skel: Skeleton3D
var o := 0.0             # 0 fechada .. 1 aberta
var alvo := 0.0
var vento := 1.0         # força da tremida da borda (0..1)
var _b := {}             # osso -> índice
var _am: ArrayMesh
var _idx := PackedInt32Array()
var _uv := PackedVector2Array()
var _pos := PackedVector3Array()
var _nor := PackedVector3Array()
var _lig := false
var _fase := 0.0
var _sinal := -9             # último quadro em que o esqueleto avisou que andou

## a asa do personagem (criada na primeira vez, presa no esqueleto dele)
static func de(model: Node) -> Node:
	if model == null or not is_instance_valid(model):
		return null
	var sk := DZAnim.find_skeleton(model)
	if sk == null:
		return null
	var a := sk.get_node_or_null("Asa")
	if a == null:
		a = (load("res://scripts/asa.gd") as Script).new()
		a.name = "Asa"
		sk.add_child(a)
		a.call("_prep", sk)
	return a

## material do tecido (pronto antes da partida, para não travar na primeira vez que alguém abre a asa)
static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_texture = load(TEX)
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.roughness = 0.72
		_mat.metallic_specular = 0.35
	return _mat

## jogador da rede (match_net, contra_net, net): a asa dele abre e fecha pela animação que ele manda ("Wing...");
## no pouso ("WingLand") ela fecha e levanta a poeira
static func rede(e: Dictionary, anim: String, host: Node) -> void:
	var on := anim.begins_with("Wing") and anim != "WingLand" and not bool(e.get("dead", false))
	var a = e.get("asa")
	if on and (a == null or not is_instance_valid(a)):
		a = de(e.get("model"))
		e["asa"] = a
		e["fx"] = true                 # malha nova no corpo: alcance de desenho nela também (match_net.gd)
	if a == null or not is_instance_valid(a):
		return
	if on and not a.aberta():
		a.abrir()
	elif not on and a.aberta():
		a.fechar()
		var p = e.get("pos")
		if anim == "WingLand" and p is Vector3:
			poeira(host, p, Vector3.ZERO)

## o que o aquecer.gd desenha atrás da capa de carregamento: o tecido e a poeira do pouso
static func aquecer_mats() -> Array:
	return [material(), [_po_quad().material, true]]

static var _pq: QuadMesh
static var _pramp: Gradient
static var _pcurva: Curve

## bolinha macia de poeira (a mesma ideia da poeira dos cactos: textura redonda, sem luz, virada para a câmera)
static func _po_quad() -> QuadMesh:
	if _pq == null:
		var gt := GradientTexture2D.new()
		gt.width = 64
		gt.height = 64
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		gt.gradient = gr
		var dm := StandardMaterial3D.new()
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		dm.vertex_color_use_as_albedo = true
		dm.albedo_texture = gt
		dm.disable_receive_shadows = true
		_pq = QuadMesh.new()
		_pq.size = Vector2(0.9, 0.9)
		_pq.material = dm
		_pramp = Gradient.new()
		_pramp.offsets = PackedFloat32Array([0.0, 0.1, 1.0])
		_pramp.colors = PackedColorArray([Color(0.74, 0.66, 0.56, 0.0), Color(0.74, 0.66, 0.56, 0.55), Color(0.78, 0.71, 0.62, 0.0)])
		_pcurva = Curve.new()
		_pcurva.add_point(Vector2(0.0, 0.45))
		_pcurva.add_point(Vector2(1.0, 1.0))
	return _pq

## poeira do pouso da asa: abre em roda no chão e escorrega para a frente (hd = para onde o corpo ia). Até 3 nuvens
## por dono (jogador ou a rede), reaproveitadas
static func poeira(host: Node, at: Vector3, hd: Vector3) -> void:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return
	var pool: Array = host.get_meta("asa_poeira", [])
	var d: CPUParticles3D = null
	for c in pool:
		if is_instance_valid(c) and not (c as CPUParticles3D).emitting:
			d = c
			break
	if d == null:
		if pool.size() >= 3:
			d = pool[0]
			pool.remove_at(0)
			pool.append(d)
		else:
			d = CPUParticles3D.new()
			d.name = "AsaPoeira"
			d.mesh = _po_quad()
			d.emitting = false
			d.one_shot = true
			d.explosiveness = 0.9
			d.amount = 22
			d.lifetime = 1.7
			d.local_coords = false
			d.top_level = true
			d.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			d.emission_box_extents = Vector3(0.45, 0.06, 0.45)
			d.spread = 70.0
			d.flatness = 0.55
			d.initial_velocity_min = 1.2
			d.initial_velocity_max = 3.6
			d.gravity = Vector3(0.0, -0.4, 0.0)
			d.damping_min = 1.6
			d.damping_max = 2.8
			d.scale_amount_min = 0.8
			d.scale_amount_max = 1.9
			d.scale_amount_curve = _pcurva
			d.color_ramp = _pramp
			d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			d.visibility_range_end = 120.0
			host.add_child(d)
			pool.append(d)
	host.set_meta("asa_poeira", pool)
	var dir := Vector3.UP * 0.35
	if hd.length() > 0.1:
		dir += Vector3(hd.x, 0, hd.z).normalized()
	d.direction = dir.normalized()
	d.global_position = at + Vector3(0, 0.12, 0)
	d.restart()
	d.emitting = true

func _prep(sk: Skeleton3D) -> void:
	skel = sk
	for n in OSSOS:
		_b[n] = sk.find_bone(n)
	_am = ArrayMesh.new()
	mesh = _am
	material_override = material()
	visible = false
	_fase = randf() * TAU
	var base := 0
	for g in [[NS_B, NT_B], [NS_B, NT_B], [NS_P, NT_P]]:
		var ns: int = g[0]
		var nt: int = g[1]
		for i in ns:
			for j in nt:
				_uv.append(Vector2(float(j) / float(nt - 1), float(i) / float(ns - 1)))
		for i in ns - 1:
			for j in nt - 1:
				var v00 := base + i * nt + j
				var v10 := v00 + nt
				_idx.append_array([v00, v10, v10 + 1, v00, v10 + 1, v00 + 1])
		base += ns * nt
	_pos.resize(base)
	_nor.resize(base)
	set_process(false)

func abrir() -> void:
	alvo = 1.0
	set_process(true)

func fechar() -> void:
	alvo = 0.0
	set_process(true)

func aberta() -> bool:
	return alvo > 0.0

func _process(dt: float) -> void:
	if alvo > o:
		o = minf(alvo, o + dt / T_ABRE)
	elif alvo < o:
		o = maxf(alvo, o - dt / T_FECHA)
	var ver := o > 0.0005
	if ver != visible:
		visible = ver
	if ver and not _lig and is_instance_valid(skel):
		skel.skeleton_updated.connect(_on_skel)
		_lig = true
	elif not ver and _lig:
		if is_instance_valid(skel) and skel.skeleton_updated.is_connected(_on_skel):
			skel.skeleton_updated.disconnect(_on_skel)
		_lig = false
	if not ver and alvo <= 0.0:
		set_process(false)
	elif ver and Engine.get_process_frames() - _sinal > 1:
		_montar()             # esqueleto parado (sem aviso): monta assim mesmo (abrindo, fechando, tremendo no vento)

## ponto na linha (pelo comprimento, s 0..1); "cum" = comprimentos acumulados da linha
static func _na_linha(pts: Array, cum: PackedFloat32Array, s: float) -> Vector3:
	var tot: float = cum[cum.size() - 1]
	var d := clampf(s, 0.0, 1.0) * tot
	for k in range(1, pts.size()):
		if d <= cum[k] or k == pts.size() - 1:
			var seg: float = cum[k] - cum[k - 1]
			return (pts[k - 1] as Vector3).lerp(pts[k], clampf((d - cum[k - 1]) / maxf(seg, 0.0001), 0.0, 1.0))
	return pts[pts.size() - 1]

static func _acum(pts: Array) -> PackedFloat32Array:
	var c := PackedFloat32Array([0.0])
	for k in range(1, pts.size()):
		c.append(c[k - 1] + ((pts[k] as Vector3) - (pts[k - 1] as Vector3)).length())
	return c

## uma asa: superfície entre as linhas A (t = 0) e B (t = 1), que saem do mesmo ponto (s = 0) e vão até a borda de trás
## (s = 1). A borda de trás é curva para dentro (como numa asa de verdade); "o" desenrola o tecido a partir da raiz.
func _grade(base: int, ns: int, nt: int, A: Array, B: Array, costas: Vector3, enche: float, curva: float, tm: float) -> void:
	var ca := _acum(A)
	var cb := _acum(B)
	var tr := enche * 0.3
	for i in ns:
		var s := float(i) / float(ns - 1)
		for j in nt:
			var t := float(j) / float(nt - 1)
			var st := sin(PI * t)
			var se := s * o * (1.0 - curva * st)
			var p := _na_linha(A, ca, se).lerp(_na_linha(B, cb, se), t)
			var bul := enche * st * smoothstep(0.0, 0.35, se) * o
			var fl := tr * vento * sin(tm * 27.0 + t * 7.0 + s * 3.0 + _fase) * se * se * se
			_pos[base + i * nt + j] = p + costas * (bul + fl)
	# normais pelas vizinhas, sempre para o lado das costas (o outro lado o material desenha virado)
	for i in ns:
		for j in nt:
			var k := base + i * nt + j
			var ds: Vector3 = _pos[base + mini(i + 1, ns - 1) * nt + j] - _pos[base + maxi(i - 1, 0) * nt + j]
			var dt_: Vector3 = _pos[base + i * nt + mini(j + 1, nt - 1)] - _pos[base + i * nt + maxi(j - 1, 0)]
			var n := ds.cross(dt_)
			if n.dot(costas) < 0.0:
				n = -n
			_nor[k] = n.normalized() if n.length_squared() > 1e-10 else costas

func _on_skel() -> void:
	_sinal = Engine.get_process_frames()
	_montar()

func _montar() -> void:
	if o <= 0.0005 or not is_instance_valid(skel):
		return
	var P := {}
	for n in OSSOS:
		var bi: int = _b[n]
		P[n] = skel.get_bone_global_pose(bi).origin if bi >= 0 else Vector3.ZERO
	var tl: float = ((P.Neck as Vector3) - (P.Hips as Vector3)).length()
	if tl < 0.0001:
		return
	var up: Vector3 = ((P.Neck as Vector3) - (P.Hips as Vector3)) / tl
	var side: Vector3 = (P.LeftArm as Vector3) - (P.RightArm as Vector3)
	side = (side - up * side.dot(up)).normalized()
	var costas := up.cross(side)
	var tm := Time.get_ticks_msec() * 0.001
	# braços: do sovaco pelo braço até a mão (A) e do sovaco pelo lado do corpo até a coxa (B)
	for lado in [1.0, -1.0]:
		var L := "Left" if lado > 0.0 else "Right"
		var sd: Vector3 = side * lado
		var arm: Vector3 = P[L + "Arm"]
		var sov: Vector3 = arm.lerp(P.Spine2, 0.25) - up * tl * 0.12
		var A := [sov, P[L + "ForeArm"], P[L + "Hand"], (P[L + "Hand"] as Vector3).lerp(P[L + "HandMiddle1"], 0.6)]
		var B := [sov, (P.Spine1 as Vector3) + sd * tl * 0.24, (P.Spine as Vector3) + sd * tl * 0.23,
			(P[L + "UpLeg"] as Vector3) + sd * tl * 0.12, (P[L + "UpLeg"] as Vector3).lerp(P[L + "Leg"], 0.42) + sd * tl * 0.09]
		_grade(0 if lado > 0.0 else NS_B * NT_B, NS_B, NT_B, A, B, costas, tl * 0.075, 0.16, tm)
	# pernas: do meio das pernas pela perna esquerda (A) e pela direita (B) até os tornozelos
	var meio: Vector3 = ((P.LeftUpLeg as Vector3) + (P.RightUpLeg as Vector3)) * 0.5 - up * tl * 0.16
	var LA := [meio, (P.LeftLeg as Vector3) - side * tl * 0.05, (P.LeftFoot as Vector3) - side * tl * 0.04]
	var LB := [meio, (P.RightLeg as Vector3) + side * tl * 0.05, (P.RightFoot as Vector3) + side * tl * 0.04]
	_grade(NS_B * NT_B * 2, NS_P, NT_P, LA, LB, costas, tl * 0.06, 0.2, tm)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _pos
	arr[Mesh.ARRAY_NORMAL] = _nor
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_INDEX] = _idx
	_am.clear_surfaces()
	_am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
