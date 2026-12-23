## Física do pano das roupas (camiseta, mangas, calça e bermuda do personagem masculino).
## A malha pronta da peça (tools/build_roupas.gd + tools/pano_rig.gd) traz correntes de "ossos de pano" penduradas no
## corpo onde o tecido fica solto; aqui elas viram ossos do esqueleto e um SpringBoneSimulator3D (inércia, mola que volta,
## colisão com planos e cápsulas presos no corpo: o pano balança mas não entra na pele nem a pele entra nele; e esferas
## "por dentro" que não deixam a ponta se afastar demais).
## Este nó (um por personagem) liga e desliga a simulação pela distância da câmera e empurra o pano com a gravidade,
## o vento, o ar contra o movimento (correndo, caindo) e a inércia de quem acelera.
## Espaço da simulação: o do esqueleto (cm), por isso as forças vão giradas para ele e em cm/s.
extends Node

const PERTO := 22.0          # metros até a câmera para simular
const GRAV := 90.0           # puxa o pano para o chão de verdade (deitado ele cai para baixo)
const AR := 6.0              # vento contra o movimento (por m/s)
const AR_MAX := 22.0         # m/s
const INERCIA := 2.4         # por m/s²
const VENTO := 12.0

var root: Node3D
var sk: Skeleton3D
var sims := {}               # peça -> SpringBoneSimulator3D
var mats := {}               # peça -> ShaderMaterial (ondinhas do vento no shader)
var emp := {}                # peça -> [[osso, ponta a, ponta b (no espaço do osso), raio a, raio b]] (membros que empurram;
                             # o raio vale até a distância de descanso de cada vértice, que a malha traz em CUSTOM0/CUSTOM1)
var _on := true
var _first := true
var _lp := Vector3.ZERO
var _lv := Vector3.ZERO
var _flut := 0.0
var _ph := randf() * TAU

static var _wt := 0.0
static var _wframe := -1
# câmera do quadro (uma leitura por viewport e quadro para todos os personagens; antes cada um buscava a sua)
static var _cvp: Viewport
static var _cf := -1
static var _ccam: Camera3D
static var _cpos := Vector3.ZERO
var _ncap0 := false          # o shader já está com ncap 0 (pano longe): não reenvia a cada passo da animação
var _jog := -1               # 1 = boneco do jogador local (filho do CharacterBody3D), 0 = bot / outro jogador
var externo := false         # bots.gd (DZBots._panos) chama o _process: o nó não roda sozinho todo quadro
var dorme := false           # _dormir rodou e o boneco ainda não apareceu de novo
# modificadores que não fazem nada sem a pose da animação mudar (o braço na arma pula os quadros sem passo de
# animação; o capacete só relê a pose da cabeça): com o pano parado o esqueleto pode rodar só quando a pose muda
const _MOD_SO_POSE := ["res://scripts/hold.gd", "res://scripts/cabelo_capacete.gd"]

## veste a física de uma peça (tag "cam" ou "cal") já posta em mi; sem dados de pano só tira a antiga
static func vestir(root: Node3D, mi: MeshInstance3D, tag: String, mat: ShaderMaterial = null) -> void:
	tirar(root, tag)
	var mesh: Mesh = mi.mesh
	if mesh == null or not mesh.has_meta("pano"):
		return
	var sk3: Skeleton3D = DZAnim.find_skeleton(root)
	if sk3 == null:
		return
	var P: Dictionary = mesh.get_meta("pano")
	for o in P.ossos:
		var nm: String = o[0]
		var bi := sk3.find_bone(nm)
		if bi < 0:
			bi = sk3.add_bone(nm)
		var pi := sk3.find_bone(String(o[1]))
		if sk3.get_bone_parent(bi) != pi:
			sk3.set_bone_parent(bi, pi)          # a bermuda pendura na coxa, a calça comprida na canela
		var G: Transform3D = o[2]
		sk3.set_bone_rest(bi, sk3.get_bone_global_rest(pi).affine_inverse() * G)
		sk3.reset_bone_pose(bi)
	mi.skin = mesh.get_meta("pano_skin")
	var sim := SpringBoneSimulator3D.new()
	sim.name = "Pano_" + tag
	sk3.add_child(sim)
	var esc: float = sk3.global_transform.basis.get_scale().x if sk3.is_inside_tree() else root.scale.x
	for c in P.colisores:
		var cn: Node
		if c.tipo == "capsula":
			var cap := SpringBoneCollisionCapsule3D.new()
			cap.radius = c.raio
			cap.height = c.altura
			cap.inside = c.get("dentro", false)
			cn = cap
		elif c.tipo == "esfera":
			var es := SpringBoneCollisionSphere3D.new()
			es.radius = c.raio
			es.inside = c.get("dentro", false)          # prende a ponta do pano dentro dela
			cn = es
		else:
			cn = SpringBoneCollisionPlane3D.new()
		cn.name = String(c.nome)
		sim.add_child(cn)
		cn.bone_name = String(c.osso)
		cn.position_offset = (c.pos as Vector3) * esc       # o simulador soma o deslocamento sem a escala do esqueleto
		cn.rotation_offset = c.rot
	var cads: Array = P.cadeias
	sim.setting_count = cads.size()
	# O simulador junta todas as mudanças numa única atualização adiada e quem pede primeiro decide se ela recomeça
	# o pano. Por isso o primeiro pedido de cada corrente é um que recomeça (set_extend_end_bone); se fosse o raio ou
	# a rigidez, as correntes nunca ganhariam estado e o pano ficaria duro.
	for i in cads.size():
		sim.set_extend_end_bone(i, float(cads[i].fim) > 0.0)
	for i in cads.size():
		var c: Dictionary = cads[i]
		var ob: Array = c.ossos
		sim.set_root_bone_name(i, String(ob[0]))
		sim.set_end_bone_name(i, String(ob[ob.size() - 1]))
		if float(c.fim) > 0.0:          # o último osso da corrente continua além da junta (a ponta do pano)
			sim.set_end_bone_direction(i, SpringBoneSimulator3D.BONE_DIRECTION_PLUS_Y)
			sim.set_end_bone_length(i, float(c.fim))
		sim.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_NODE)
		sim.set_center_node(i, NodePath(".."))
		sim.set_radius(i, float(c.raio))
		sim.set_stiffness(i, float(c.rigidez))
		sim.set_drag(i, float(c.arrasto))
		sim.set_gravity(i, 0.0)
		sim.set_enable_all_child_collisions(i, false)
		var cl: Array = c.col
		sim.set_collision_count(i, cl.size())
		for j in cl.size():
			sim.set_collision_path(i, j, NodePath(String(cl[j])))
	var ctl = root.get_node_or_null("Pano")
	if ctl == null:
		ctl = load("res://scripts/pano.gd").new()
		ctl.name = "Pano"
		ctl.root = root
		ctl.sk = sk3
		root.add_child(ctl)
		sk3.child_entered_tree.connect(ctl._ordem.unbind(1))
		sk3.skeleton_updated.connect(ctl._caps)
	ctl.sims[tag] = sim
	if mat:
		ctl.mats[tag] = mat
		var l := []
		for e in P.get("empurra", []).slice(0, 8):      # o shader tem lugar para 8
			# a ordem conta (cada vértice traz um canal por cápsula): osso que falta vira cápsula de raio 0
			var bi := sk3.find_bone(String(e.osso))
			var ok := 1.0 if bi >= 0 else 0.0
			# raio negativo em a: meia esfera nessa ponta (no shader)
			var sa := -1.0 if e.get("esf", false) else 1.0
			l.append([maxi(bi, 0), e.a, e.b, float(e.ra) * ok * sa, float(e.rb) * ok])
		ctl.emp[tag] = l
		mat.set_shader_parameter("ncap", 0)
	sim.active = ctl._on
	ctl._ordem()

static func tirar(root: Node3D, tag: String) -> void:
	var ctl = root.get_node_or_null("Pano")
	if ctl == null:
		return
	var s = ctl.sims.get(tag)
	if s != null and is_instance_valid(s):
		s.get_parent().remove_child(s)
		s.queue_free()
	ctl.sims.erase(tag)
	ctl.mats.erase(tag)
	ctl.emp.erase(tag)

## o pano simula depois dos outros (braços na arma, mochila): fica sempre por último no esqueleto
func _ordem() -> void:
	if sk == null or not is_instance_valid(sk):
		return
	var n := sk.get_child_count()
	var k := 0
	for t in sims:
		var s = sims[t]
		if s != null and is_instance_valid(s) and s.get_parent() == sk:
			k += 1
			if s.get_index() < n - k:
				_por_ultimo.call_deferred(s)
	_modo()

func _e_jogador() -> int:
	if _jog < 0 and root != null and root.get_parent() != null:
		_jog = 1 if root.get_parent() is CharacterBody3D else 0
	return _jog

## Pano parado (longe ou escondido) e só modificadores que nada fazem sem a pose mudar: o esqueleto deixa de rodar a
## fila de modificadores todo quadro (cópia de todos os ossos + chamada ao braço na arma, que logo desistia) e roda
## só quando a animação mexe na pose (o motor ainda passa por todos os modificadores nessa hora). Bot longe, no avião
## ou morto escondido: mesmo resultado na tela. O jogador local nunca muda.
func _modo() -> void:
	if sk == null or not is_instance_valid(sk):
		return
	var manual := not _on and _e_jogador() == 0
	if manual:
		for c in sk.get_children():
			if c is SpringBoneSimulator3D:
				if (c as SpringBoneSimulator3D).active:
					manual = false
					break
			elif c is SkeletonModifier3D:
				var scr = c.get_script()
				if scr == null or not (String(scr.resource_path) in _MOD_SO_POSE):
					manual = false          # ex.: mochila_fis.gd integra com o tempo de cada quadro
					break
	var m := Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL if manual else Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE
	if sk.modifier_callback_mode_process != m:
		sk.modifier_callback_mode_process = m

## no fim do quadro a peça pode já ter saído do esqueleto (troca de roupa no inventário): só move se ainda estiver nele
func _por_ultimo(s) -> void:
	if is_instance_valid(sk) and is_instance_valid(s) and s.get_parent() == sk:
		sk.move_child(s, -1)

## depois da pose final do quadro (animação, mãos na arma): as cápsulas dos membros vão para o shader da peça, que empurra
## para fora delas o que ficaria dentro (a coxa que sobe levanta a barra, o braço que vai para trás não passa pela camiseta)
func _caps() -> void:
	if not _on:
		if _ncap0:
			return          # já está 0: reenviar refazia o bloco de parâmetros do material (e o envio à placa)
		_ncap0 = true
		for t in emp:
			var m0 = mats.get(t)
			if m0 != null:
				m0.set_shader_parameter("ncap", 0)
		return
	_ncap0 = false
	for t in emp:
		var m = mats.get(t)
		if m == null:
			continue
		var l: Array = emp[t]
		if l.is_empty():
			m.set_shader_parameter("ncap", 0)
			continue
		var A := PackedVector4Array()
		var B := PackedVector4Array()
		for e in l:
			var g := sk.get_bone_global_pose(e[0])
			var a: Vector3 = g * (e[1] as Vector3)
			var b: Vector3 = g * (e[2] as Vector3)
			A.append(Vector4(a.x, a.y, a.z, e[3]))
			B.append(Vector4(b.x, b.y, b.z, e[4]))
		m.set_shader_parameter("cap_a", A)
		m.set_shader_parameter("cap_b", B)
		m.set_shader_parameter("ncap", l.size())

static func _wind(dt: float) -> Vector3:
	var f := Engine.get_process_frames()
	if f != _wframe:
		_wframe = f
		_wt += dt
	var t := _wt
	var d := Vector3(sin(t * 0.13), 0.0, cos(t * 0.11)).normalized()
	var g := 0.55 + 0.45 * sin(t * 0.9) + 0.25 * sin(t * 2.3 + 1.0) + 0.15 * sin(t * 5.1)
	return d * maxf(g, 0.0)

func _process(dt: float) -> void:
	if root == null or sk == null or dt <= 0.0 or sims.is_empty():
		return
	if _e_jogador() == 0 and not root.is_visible_in_tree():
		_dormir()
		return
	dt = minf(dt, 0.05)
	var p: Vector3 = root.global_position
	var vp := get_viewport()
	var f := Engine.get_process_frames()
	if f != _cf or vp != _cvp:
		_cf = f
		_cvp = vp
		_ccam = vp.get_camera_3d()
		_cpos = _ccam.global_position if _ccam else Vector3.ZERO
	var on := _ccam == null or _cpos.distance_squared_to(p) < PERTO * PERTO
	if on != _on:
		_on = on
		for t in sims:
			if is_instance_valid(sims[t]):
				sims[t].active = on          # ligar de novo começa do pano parado (reset)
		_first = true
		_modo()
	if not on:
		return
	if _first:
		_first = false
		_lp = p
		_lv = Vector3.ZERO
	var v := (p - _lp) / dt
	if (p - _lp).length() > 3.0:            # teleporte (renasceu, entrou no avião): pano parado de novo
		v = Vector3.ZERO
		_lv = Vector3.ZERO
		for t in sims:
			if is_instance_valid(sims[t]):
				sims[t].reset()
	var acc := ((v - _lv) / dt).limit_length(25.0)
	_lp = p
	_lv = v
	var w := _wind(dt)
	var gust := 0.75 + 0.25 * sin(_wt * 3.7 + _ph)
	var F := Vector3(0.0, -GRAV, 0.0) - v.limit_length(AR_MAX) * AR - acc * INERCIA + w * VENTO * gust
	var R: Basis = sk.global_transform.basis.orthonormalized().inverse()
	var fs: Vector3 = R * F
	for t in sims:
		if is_instance_valid(sims[t]):
			sims[t].external_force = fs
	_flut = lerpf(_flut, clampf(v.length() / 7.0, 0.0, 1.6), minf(1.0, dt * 3.0))
	for t in mats:
		var m = mats[t]
		if m != null:
			m.set_shader_parameter("flutter", _flut)

## escondido (bot morto que sumiu, bots no avião, jogador da rede fora de vista): pano parado e este nó dorme até o
## boneco aparecer de novo (aí volta a regra da distância, com o pano começando parado como ao chegar perto)
func _dormir() -> void:
	if _on:
		_on = false
		for t in sims:
			if is_instance_valid(sims[t]):
				sims[t].active = false
		_first = true
		_modo()
	set_process(false)
	dorme = true
	if not root.visibility_changed.is_connected(_acordar):
		root.visibility_changed.connect(_acordar)
	if not root.tree_entered.is_connected(_acordar):
		root.tree_entered.connect(_acordar)      # fora da árvore o visible muda sem avisar: ao voltar, confere de novo

func _acordar() -> void:
	if not (is_instance_valid(root) and root.is_inside_tree() and root.is_visible_in_tree()):
		return
	if not (dorme if externo else not is_processing()):
		return
	if externo:
		set_deferred("dorme", false)      # como o set_process(true): DZBots._panos volta a chamar no próximo passe
	else:
		dorme = false
		set_process(true)
	# esqueleto em MANUAL (_modo): no IDLE os modificadores (mão na arma, capacete) rodavam já no primeiro quadro
	# visível; aqui uma passada igual, uma vez, sem esperar a próxima pose da animação
	if is_instance_valid(sk) and sk.modifier_callback_mode_process == Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL:
		sk.advance(0.0)
