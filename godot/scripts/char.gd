## Fábrica do personagem (human.glb) já no tamanho certo (1,8 m) e com animações.
class_name DZChar
extends RefCounted

static var S := 1.0
static var _scene: PackedScene = null
static var _fem: PackedScene = null
static var _scale_ok := false
static var _pele_ok := false
static var _pele_f_ok := false

## personagens disponíveis: "m" (masculino) e "f" (feminina). A feminina nova tem malha leve (≈18 mil triângulos,
## como o masculino), o mesmo esqueleto do jogo e mais 3 correntes de ossos no cabelo (DZH0 rabo de cavalo, DZH1/DZH2
## mechas da frente) que balançam com scripts/softbones.gd
const KINDS := ["m", "f"]

## personagem escolhido no perfil
static func mine() -> String:
	var k := String(Game.profile.get("char", "m"))
	return k if k in KINDS else "m"

static func make(kind := "m") -> Node3D:
	if not kind in KINDS:
		kind = "m"       # quem escolheu a feminina (perfil antigo, jogador online de versão antiga) aparece masculino
	if kind == "f" and not _scale_ok:
		make("m").free()      # a escala vem sempre do masculino (os dois estão em centímetros)
	if _scene == null:
		_scene = load("res://assets/human.glb")
	var root := Node3D.new()
	var m: Node3D
	if kind == "f":
		if _fem == null:
			_fem = load("res://assets/female.glb")
		m = _fem.instantiate()
		root.set_meta("ch", "f")
		if not _pele_f_ok:
			_pele_f_ok = true
			_pele(m, true)
	else:
		m = _scene.instantiate()
		if not _pele_ok:
			_pele_ok = true
			_pele(m)
	root.add_child(m)
	if not _scale_ok:
		_scale_ok = true
		var box := AABB()
		var first := true
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (mi as MeshInstance3D).mesh
			if mesh == null:
				continue
			var tr := Transform3D()
			var n: Node = mi
			while n != null and n != m:
				if n is Node3D:
					tr = (n as Node3D).transform * tr
				n = n.get_parent()
			var bb: AABB = tr * mesh.get_aabb()
			if first:
				box = bb
				first = false
			else:
				box = box.merge(bb)
		var tall := box.size.y
		print("DZChar aabb ", box)
		S = 1.8 / tall if tall > 0.01 else 1.0
	root.scale = Vector3.ONE * S
	if not Game.args().has("--noanim"):
		DZAnim.attach(root)
		if kind == "f":     # cabelo e tiras da calça com física
			var sk := DZAnim.find_skeleton(m)
			if sk:
				sk.add_child(load("res://scripts/softbones.gd").new())
	# roupa de iniciante já no corpo (scripts/outfit.gd): ninguém aparece só de cueca, nem por um quadro (bots, outro
	# jogador antes do primeiro aviso da rede); quem escolheu outra roupa troca logo depois (apply_all / rede)
	if kind in KINDS:
		load("res://scripts/outfit.gd").vestir_base(root)
	return root


## pele (masculino e feminina) com o shader próprio (assets/pele.gdshader): a tangente do relevo acompanha a animação.
## Troca o material das superfícies da malha compartilhada uma vez só (vale para todos os bonecos). olhos: liga na
## cabeça da feminina a máscara dos olhos que a textura de aspereza dela traz (canal B de female_2.jpg; pele.gdshader)
static func _pele(m: Node, olhos := false) -> void:
	var sh: Shader = load("res://assets/pele.gdshader")
	for n in m.find_children("*", "MeshInstance3D", true, false):
		if n.name != "RB_Body":
			continue
		var mesh: Mesh = (n as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var sm := mesh.surface_get_material(i) as StandardMaterial3D
			if sm == null:
				continue
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("tex_cor", sm.albedo_texture)
			mat.set_shader_parameter("tex_relevo", sm.normal_texture)
			mat.set_shader_parameter("tex_aspereza", sm.roughness_texture)
			if olhos and mesh.surface_get_name(i) == "Head":
				mat.set_shader_parameter("olhos_frente", 1.0)
			mesh.surface_set_material(i, mat)
