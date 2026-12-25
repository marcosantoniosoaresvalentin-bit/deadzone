## Colete e capacete no personagem (na partida) e os modelos deles no chão.
## Modelos feitos do zero em código (tools/make_equip.py e tools/make_capacetes.py, montados por tools/build_equip.gd),
## texturas também em código (tools/make_equip_tex.py e tools/make_capacetes_tex.py):
##  - colete: o mesmo nos três níveis (só muda a proteção); vértices no espaço da malha do corpo, com o Skin do próprio
##    corpo (como as camisetas);
##  - capacete: um modelo por nível, preso só no osso da cabeça (vira com ela e some junto na 1ª pessoa). O cabelo de
##    cima é apertado para dentro do casco no shader da cabeça (assets/equip/aperto_capacete.gdshaderinc): material da
##    cabeça próprio de cada nível e um SkeletonModifier3D (cabelo_capacete.gd) que passa a pose da cabeça a cada quadro;
##  - no chão: capacete<n>_chao (sem a jugular, apoiado na borda) e colete_chao (deitado e achatado).
## Com colete, a mochila vai por cima dele (mochila.gd: mais para trás e sem as alças próprias).
## Configurações > Controles > Avançado > "Visual de capacete e colete": com "Não mostrar", ninguém aparece de capacete
## nem de colete (nem eu, nem companheiros, nem inimigos); só muda a imagem, a proteção continua.
extends RefCounted

const DIR := "res://assets/equip/"

static var _mats := {}


## capacete e colete aparecem nos personagens (opção das configurações)
static func visivel() -> bool:
	return bool(Game.settings.get("ver_equip", true))


## material de peça ("colete" ou "capacete"): um só para todos
static func mat(peca: String) -> ShaderMaterial:
	if not _mats.has(peca):
		var m := ShaderMaterial.new()
		m.shader = load(DIR + "equip.gdshader")
		m.set_shader_parameter("tex_cor", load(DIR + peca + "_cor.png"))
		m.set_shader_parameter("tex_relevo", load(DIR + peca + "_relevo.png"))
		m.set_shader_parameter("tex_orm", load(DIR + peca + "_orm.png"))
		_mats[peca] = m
	return _mats[peca]


## viseira fumê do capacete 3 (transparente, dos dois lados)
static func mat_viseira() -> Material:
	if not _mats.has("viseira"):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.07, 0.08, 0.09, 0.62)
		m.roughness = 0.08
		m.metallic_specular = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["viseira"] = m
	return _mats["viseira"]


## material de cada superfície de uma malha de capacete ou colete
static func mat_de(nome: String) -> Material:
	if nome == "viseira":
		return mat_viseira()
	return mat("colete" if nome == "colete" else "capacete")


## modelo do chão (loot) de um item: "capacete1".."capacete3" ou "colete1".."colete3" (o colete é igual nos 3)
static func chao(key: String) -> ArrayMesh:
	var k := "colete" if key.begins_with("colete") else key
	var ck := "chao_" + k
	if not _mats.has(ck):
		var m: ArrayMesh = load(DIR + k + "_chao.res")
		for si in m.get_surface_count():
			m.surface_set_material(si, mat_de(String(m.surface_get_name(si))))
		_mats[ck] = m
	return _mats[ck]


## veste no personagem feito por DZChar.make: capacete e colete pelo nível (0 = sem). Só mexe no que mudou
static func wear(root: Node3D, helmet: int, vest: int) -> void:
	if root == null:
		return
	var O = load("res://scripts/outfit.gd")
	var body: MeshInstance3D = O._corpo(root)
	if body == null:
		return
	var sk: Skeleton3D = O.skel(body)
	if sk == null:
		return
	var k := "f" if String(root.get_meta("ch", "m")) == "f" else "m"
	helmet = clampi(helmet, 0, 3)
	vest = clampi(vest, 0, 3)
	if int(root.get_meta("colete", 0)) != vest:
		root.set_meta("colete", vest)
		_tira(sk, "Colete")
		if vest > 0:
			var mi := MeshInstance3D.new()
			mi.name = "Colete"
			mi.mesh = load(DIR + "colete_%s.res" % k)
			mi.skin = body.skin
			# sem sombra: o corpo já faz quase a mesma (o celular desenha menos)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.material_override = mat("colete")
			sk.add_child(mi)
			mi.skeleton = mi.get_path_to(sk)
	if int(root.get_meta("capacete", 0)) != helmet:
		root.set_meta("capacete", helmet)
		_tira(sk, "Capacete")
		_tira(sk, "ApertoCabelo")
		var si := _sup_cabeca(body)
		body.set_surface_override_material(si, null)
		body.set_instance_shader_parameter("sq_liga", 0.0)
		if helmet > 0:
			var mi := MeshInstance3D.new()
			mi.name = "Capacete"
			mi.mesh = load(DIR + "capacete%d_%s.res" % [helmet, k])
			mi.skin = O._skin_cabeca(body, Vector3.ZERO)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# peça pequena: só simplifica de longe quando o erro fica bem pequeno (como os acessórios do rosto)
			mi.lod_bias = 6.0
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, mat_de(String(mi.mesh.surface_get_name(s))))
			sk.add_child(mi)
			mi.skeleton = mi.get_path_to(sk)
			_aperta(body, sk, si, mi.mesh, helmet, k)
		# máscara de bicho: as orelhas saem com o capacete (atravessariam o casco) e voltam sem ele
		O.acc_capacete(root)


static func _tira(sk: Skeleton3D, nome: String) -> void:
	var old := sk.get_node_or_null(nome)
	if old:
		sk.remove_child(old)
		old.queue_free()


## superfície da malha do corpo onde fica o cabelo: a da cabeça no masculino ("Head"); a personagem tem uma só
static func _sup_cabeca(body: MeshInstance3D) -> int:
	for i in body.mesh.get_surface_count():
		if String(body.mesh.surface_get_name(i)).to_lower().contains("head"):
			return i
	return 0


## cabelo para dentro do casco: material da cabeça daquele nível (feito uma vez e usado por todos) e o modificador que
## passa a pose da cabeça para o shader
static func _aperta(body: MeshInstance3D, sk: Skeleton3D, si: int, hm: Mesh, lv: int, k: String) -> void:
	var sq: Dictionary = hm.get_meta("squash", {})
	if sq.is_empty():
		return
	var key := "cabeca_%s%d" % [k, lv]
	if not _mats.has(key):
		var src: Material = body.mesh.surface_get_material(si)
		var sm: ShaderMaterial
		if src is ShaderMaterial:
			sm = (src as ShaderMaterial).duplicate() as ShaderMaterial
		else:
			# personagem: o material dela é padrão; o shader de capacete faz a mesma coisa e aperta o cabelo
			sm = ShaderMaterial.new()
			sm.shader = load(DIR + "cabelo_capacete.gdshader")
			var std := src as StandardMaterial3D
			if std:
				sm.set_shader_parameter("texture_albedo", std.albedo_texture)
				sm.set_shader_parameter("texture_roughness", std.roughness_texture)
				sm.set_shader_parameter("texture_normal", std.normal_texture)
		sm.set_shader_parameter("sq_ativo", true)
		var c: Array = sq.c
		sm.set_shader_parameter("sq_c", Vector3(c[0], c[1], c[2]))
		var M: Array = sq.M
		sm.set_shader_parameter("sq_m", Basis(Vector3(M[0][0], M[1][0], M[2][0]), Vector3(M[0][1], M[1][1], M[2][1]),
			Vector3(M[0][2], M[1][2], M[2][2])))
		var ex: Array = sq.eixos
		sm.set_shader_parameter("sq_ax", Vector4(ex[0], ex[1], ex[2], ex[3]))
		sm.set_shader_parameter("sq_azb", float(ex[4]))
		var b: Array = sq.borda
		sm.set_shader_parameter("sq_b0", Vector4(b[0], b[1], b[2], b[3]))
		sm.set_shader_parameter("sq_b1", Vector2(b[4], b[5]))
		sm.set_shader_parameter("sq_fora", float(sq.get("fora", 1.12)))
		_mats[key] = sm
	body.set_surface_override_material(si, _mats[key])
	var hi := sk.find_bone("Head")
	if hi < 0:
		return
	var pose := Transform3D()
	var bs: Skin = body.skin
	if bs:
		for i in bs.get_bind_count():
			var bn := String(bs.get_bind_name(i))
			if (bn != "" and bn == "Head") or (bn == "" and bs.get_bind_bone(i) == hi):
				pose = bs.get_bind_pose(i)
				break
	var mod = load("res://scripts/cabelo_capacete.gd").new()
	mod.name = "ApertoCabelo"
	sk.add_child(mod)
	mod.liga(body, hi, pose)


## começo da partida: desenha uma vez, minúsculos, na frente da câmera, os shaders do colete, do capacete, da viseira e
## das cabeças apertadas (meio segundo). Assim o celular monta os shaders no carregamento, e não na hora em que
## alguém veste um capacete no meio da briga
static func warm(host: Node) -> void:
	if not host.is_inside_tree():
		return
	var cam := host.get_viewport().get_camera_3d()
	if cam == null:
		return
	var ms: Array = [mat("colete"), mat("capacete"), mat_viseira()]
	var sh := ShaderMaterial.new()
	sh.shader = load(DIR + "cabelo_capacete.gdshader")
	ms.append(sh)
	for m: Material in ms:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 0.0004
		var mi := MeshInstance3D.new()
		mi.name = "AquecerEquip"
		mi.mesh = q
		mi.material_override = m
		mi.position = Vector3(0, 0, -0.6)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(mi)
		cam.get_tree().create_timer(0.5).timeout.connect(mi.queue_free)
