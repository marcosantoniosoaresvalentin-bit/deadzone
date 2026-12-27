## OBJETO DO GESTO: o que aparece com o personagem durante um gesto (pistola, katana, troféu e guitarra
## holográficos, a bandeira). Fica embaixo do personagem e se cuida sozinho: acompanha o tempo do clipe que está
## tocando no AnimationPlayer "DZAnim", segue a mão / as duas mãos / o peito / o chão pelas chaves do gesto
## (scripts/gestos/obj_<id>.gd, constantes CLIP e OBJ), materializa e some nos tempos de lá, e se apaga quando o clipe
## acaba ou é trocado (andou, caiu, levou tiro). Quem cria é scripts/emotes.gd (objeto, chamado junto com o som):
## serve para o saguão, a equipe no saguão, a vitrine, a partida e os outros jogadores pela rede, que já mandam o nome
## do clipe. O OBJ fica num arquivo só dele para o jogo não ler a animação inteira (scripts/poses.gd) na hora do gesto.
##
## OBJ = {
##   "tipo": "pistola" | "katana" | "trofeu" | "bandeira" | "guitarra"   (malha em scripts/gesto_malhas.gd)
##   "mostra": [t_aparece, t_some]        segundos do clipe (materializa a partir de t_aparece, some em t_some)
##   "entra": s, "sai": s                 (opcional) quanto leva para materializar / sumir
##   "chaves": [[t, âncora, posição, giro], ...]   em segundos; posição em metros e giro em graus (X, Y, Z) no espaço
##        da âncora; a passagem é suave, ou linear se a chave de chegada tiver um 5º campo "lin" (giros longos)
##   "f": [posição, giro]                 (opcional) ajuste no espaço do próprio objeto só na personagem feminina
##        (o corpo dela é outro: ex. a guitarra presa no peito afasta um pouco da blusa)
## }
## Âncoras (todas com X = esquerda do personagem ou "polegar x dedos", Y = para cima, Z = para a frente):
##   "rh"/"lh"  mão direita/esquerda fechada segurando: Y = para o lado do polegar (topo do punho), Z = para os dedos,
##              origem no meio da mão, na frente da palma (onde fica o cabo)
##   "maos"     meio das duas mãos: X = da direita para a esquerda, Y = para cima
##   "peito"    meio do peito; "quadril" quadril; "cabeca" cabeça; "raiz" o chão embaixo do personagem
extends Node3D

const MAL := preload("res://scripts/gesto_malhas.gd")
const ENTRA := 0.3
const SAI := 0.28
const SAI_CORTE := 0.22   # gesto interrompido (ou o clipe trocou): o objeto para de seguir a mão e some neste tempo
const OSSOS := ["RightHand", "RightHandIndex1", "RightHandMiddle1", "RightHandPinky1", "LeftHand", "LeftHandIndex1",
	"LeftHandMiddle1", "LeftHandPinky1", "Hips", "Spine", "Spine2", "Neck", "Head", "LeftArm", "RightArm",
	"LeftUpLeg", "RightUpLeg", "Bip01_LEye", "Bip01_REye"]

var ap: AnimationPlayer
var clip := ""
var O: Dictionary
var skel: Skeleton3D
var raiz: Node3D
var _b := {}
var _mats: Array = []
var _rev := 0.0
var _fim := false
var _t := 0.0
var _rastro: MeshInstance3D
var _im: ImmediateMesh
var _rp: Array = []              # rastro: [tempo, base, ponta] em coordenadas do mundo
var _rl: Array = []              # pontos do rastro no objeto
var _agora := 0.0
var _visto := false              # o clipe do gesto já está tocando
var _aj := Transform3D.IDENTITY  # ajuste da personagem feminina (OBJ "f")

## cria o objeto do gesto (script do gesto) no personagem "who"; tira o que já estava lá
static func criar(gesto: String, who: Node3D) -> Node3D:
	if gesto == "" or who == null or not is_instance_valid(who) or not who.is_inside_tree():
		return null
	var G = load(gesto)
	if G == null:
		return null
	var cm: Dictionary = (G as GDScript).get_script_constant_map()
	if not cm.has("OBJ") or not cm.has("CLIP"):
		return null
	tirar(who)
	var ap: AnimationPlayer = who.find_child("DZAnim", true, false) as AnimationPlayer
	if ap == null:
		return null
	var n = load("res://scripts/gesto_obj.gd").new()
	n.name = "GestoObj"
	n.ap = ap
	n.clip = String(cm.CLIP)
	n.O = cm.OBJ
	who.add_child(n)
	return n

## tira na hora (sem sumir devagar) o objeto do gesto desse personagem
static func tirar(who: Node3D) -> void:
	if who == null or not is_instance_valid(who):
		return
	var velho := who.get_node_or_null("GestoObj")
	if velho:
		velho.name = "GestoObjVelho"
		velho.queue_free()

## some devagar (o gesto foi interrompido)
static func sumir(who: Node3D) -> void:
	if who == null or not is_instance_valid(who):
		return
	var n := who.get_node_or_null("GestoObj")
	if n:
		n.set("_fim", true)

func _ready() -> void:
	top_level = true
	process_priority = 100
	raiz = ap.get_node_or_null(ap.root_node) as Node3D
	if raiz == null:
		raiz = ap.get_parent() as Node3D
	skel = DZAnim.find_skeleton(raiz)
	if skel == null:
		queue_free()
		return
	for nm in OSSOS:
		_b[nm] = skel.find_bone(nm)
	if O.has("f"):
		var n: Node = skel
		while n != null and not n.has_meta("ch"):
			n = n.get_parent()
		if n != null and String(n.get_meta("ch")) == "f":
			var af: Array = O.f
			_aj = Transform3D(Basis.from_euler((af[1] as Vector3) * (PI / 180.0)), af[0])
	var P: Dictionary = MAL.pecas(String(O.get("tipo", "")))
	if P.is_empty():
		queue_free()
		return
	var cor: Color = MAL.CORES.get(String(O.tipo), Color.WHITE)
	for pc in P.pecas:
		var mi := MeshInstance3D.new()
		mi.mesh = pc[0]
		var m := MAL.material(String(pc[1]), cor, P.eixo, float(P.a0), float(P.a1))
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(mi)
		_mats.append(m)
	if P.has("rastro"):
		_rl = P.rastro
		_im = ImmediateMesh.new()
		_rastro = MeshInstance3D.new()
		_rastro.mesh = _im
		_rastro.material_override = MAL.material_rastro()
		_rastro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rastro.top_level = true
		add_child(_rastro)
		_rastro.global_transform = Transform3D.IDENTITY
	visible = false
	_atualiza(0.0)
	if skel.has_signal("skeleton_updated"):
		skel.skeleton_updated.connect(_seguir)

func _exit_tree() -> void:
	if skel and is_instance_valid(skel) and skel.has_signal("skeleton_updated") and skel.skeleton_updated.is_connected(_seguir):
		skel.skeleton_updated.disconnect(_seguir)

func _process(dt: float) -> void:
	_atualiza(dt)

func _atualiza(dt: float) -> void:
	_agora += dt
	if not is_instance_valid(ap) or not is_instance_valid(skel):
		queue_free()
		return
	# na rede o objeto nasce um instante antes do clipe começar (match_net, contra_net, net): espera ele aparecer
	if not _fim:
		if ap.current_animation == clip:
			_visto = true
		elif _visto or _agora > 0.5:
			_fim = true
	if _fim:
		_rev = maxf(0.0, _rev - dt / minf(float(O.get("sai", SAI)), SAI_CORTE))   # interrompido: some rápido onde estava
		if _rev <= 0.0:
			queue_free()
			return
	elif not _visto:
		_rev = 0.0
	else:
		_t = ap.current_animation_position
		var mo: Array = O.get("mostra", [0.0, 999.0])
		var e := maxf(0.01, float(O.get("entra", ENTRA)))
		var s := maxf(0.01, float(O.get("sai", SAI)))
		_rev = clampf((_t - float(mo[0])) / e, 0.0, 1.0) * (1.0 - clampf((_t - float(mo[1])) / s, 0.0, 1.0))
	visible = _rev > 0.001
	for m in _mats:
		(m as ShaderMaterial).set_shader_parameter("revela", _rev)
	_seguir()

func _seguir() -> void:
	if _fim or not visible or not is_instance_valid(skel):
		return
	var xf := _pose(_t) * _aj
	global_transform = xf
	if _rastro:
		_rastro_passo(xf)

## onde o objeto fica no tempo t do clipe (chaves do gesto)
func _pose(t: float) -> Transform3D:
	var K: Array = O.get("chaves", [])
	if K.is_empty():
		return _ancora("rh")
	var i := 0
	while i < K.size() - 1 and t > float(K[i + 1][0]):
		i += 1
	var a: Array = K[i]
	var b: Array = K[mini(i + 1, K.size() - 1)]
	var k := 0.0
	if float(b[0]) > float(a[0]):
		k = clampf((t - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
		if b.size() < 5 or String(b[4]) != "lin":
			k = smoothstep(0.0, 1.0, k)
	if String(a[1]) == String(b[1]):
		var p: Vector3 = (a[2] as Vector3).lerp(b[2], k)
		var r: Vector3 = (a[3] as Vector3).lerp(b[3], k)
		return _ancora(String(a[1])) * Transform3D(Basis.from_euler(r * (PI / 180.0)), p)
	var A := _ancora(String(a[1])) * Transform3D(Basis.from_euler((a[3] as Vector3) * (PI / 180.0)), a[2])
	var B := _ancora(String(b[1])) * Transform3D(Basis.from_euler((b[3] as Vector3) * (PI / 180.0)), b[2])
	return A.interpolate_with(B, k)

func _p(nm: String) -> Vector3:
	var i: int = _b.get(nm, -1)
	if i < 0:
		return raiz.global_position
	return skel.global_transform * skel.get_bone_global_pose(i).origin

func _base(x: Vector3, up: Vector3, o: Vector3) -> Transform3D:
	x = x.normalized()
	var y := (up - x * up.dot(x)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), o)

## mão fechada segurando (esq = mão esquerda)
func _mao(esq: bool) -> Transform3D:
	var s := "Left" if esq else "Right"
	var w := _p(s + "Hand")
	var i := _p(s + "HandIndex1")
	var m := _p(s + "HandMiddle1")
	var p := _p(s + "HandPinky1")
	var f := (m - w).normalized()
	var a := i - p
	a = (a - f * a.dot(f)).normalized()
	var n := (i - w).cross(p - w).normalized()
	if esq:
		n = -n
	return Transform3D(Basis(a.cross(f), a, f), w + (m - w) * 0.62 + n * 0.028)

func _ancora(nome: String) -> Transform3D:
	match nome:
		"rh":
			return _mao(false)
		"lh":
			return _mao(true)
		"maos":
			var R := _mao(false)
			var L := _mao(true)
			return _base(L.origin - R.origin, raiz.global_transform.basis.y, (R.origin + L.origin) * 0.5)
		"peito":
			return _base(_p("LeftArm") - _p("RightArm"), _p("Neck") - _p("Spine"), _p("Spine2"))
		"quadril":
			return _base(_p("LeftUpLeg") - _p("RightUpLeg"), _p("Spine") - _p("Hips"), _p("Hips"))
		"cabeca":
			return _base(_p("Bip01_LEye") - _p("Bip01_REye"), _p("Head") - _p("Neck"), _p("Head"))
	var g := raiz.global_transform
	return Transform3D(g.basis.orthonormalized(), g.origin)

## rastro da lâmina: fita que some em 0,16 s atrás da ponta (só quando ela anda rápido)
func _rastro_passo(xf: Transform3D) -> void:
	var base: Vector3 = xf * (_rl[0] as Vector3)
	var ponta: Vector3 = xf * (_rl[1] as Vector3)
	if _rp.is_empty() or (ponta - (_rp[_rp.size() - 1][2] as Vector3)).length() > 0.004:
		_rp.append([_agora, base, ponta])
	while not _rp.is_empty() and _agora - float(_rp[0][0]) > 0.16:
		_rp.pop_front()
	_im.clear_surfaces()
	if _rp.size() < 2 or _rev < 0.9:
		return
	var cor: Color = MAL.CORES.get(String(O.tipo), Color.WHITE)
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for q in _rp:
		var idade := clampf((_agora - float(q[0])) / 0.16, 0.0, 1.0)
		var vel := 1.0
		var al := (1.0 - idade) * 0.7 * vel
		_im.surface_set_color(Color(cor.r, cor.g, cor.b, al * 0.25))
		_im.surface_add_vertex(q[1])
		_im.surface_set_color(Color(lerpf(cor.r, 1.0, 0.4), lerpf(cor.g, 1.0, 0.4), lerpf(cor.b, 1.0, 0.4), al))
		_im.surface_add_vertex(q[2])
	_im.surface_end()
