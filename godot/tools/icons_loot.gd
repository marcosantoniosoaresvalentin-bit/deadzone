## Fotos dos itens (só no computador): desenha cada arma/item com luz de estúdio e salva em
## res://assets/icons/loot/<chave>.png (fundo transparente). Usadas na lista do chão e na mochila.
## uso: godot res://tools/IconsLoot.tscn
extends Node3D

const DZItems = preload("res://scripts/items.gd")
const DZModels = preload("res://scripts/models.gd")
# quanto clarear as armas próprias (pretas) na foto; a Saiga já é cinza-grafite e fica branca com o normal (a Kar98,
# de aço gasto claro, quase não clareia)
const CLAREAR := {"shotgun_auto_east": 2.0, "pistol_full_west": 2.2, "pistol_full_east": 2.2, "pistol_compact_west": 2.2,
	"pistol_compact_east": 2.2, "sniper_bolt_west": 1.7}
var keys := []
var i := 0
var vp: SubViewport
var mi: MeshInstance3D
var cam: Camera3D
var wait := 0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/icons/loot")
	for k in DZItems.WEAPONS:
		keys.append(k)
	for c in DZItems.CAL:
		keys.append("ammo:" + c)
	for k in DZItems.ITEMS:
		keys.append(k)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			keys = Array(a.substr(7).split(","))
	vp = SubViewport.new()
	vp.size = Vector2i(160, 160)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.87, 0.9)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-45, 35, 0)
	key.light_energy = 1.5
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_energy = 0.6
	vp.add_child(rim)
	mi = MeshInstance3D.new()
	vp.add_child(mi)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	_show()

func _show() -> void:
	var k: String = keys[i]
	mi.mesh = DZModels.item(k)
	mi.material_override = null
	for si in mi.get_surface_override_material_count():
		mi.set_surface_override_material(si, null)
	var lun := k.begins_with("luneta")
	if (DZModels.OWN_GUNS.has(k) or k == "holo" or lun) and mi.mesh.surface_get_material(0) is ShaderMaterial:
		# arma própria (preta), a holográfica e as lunetas: mais claras no ícone para ler bem no fundo escuro do inventário
		var sm: ShaderMaterial = mi.mesh.surface_get_material(0).duplicate()
		sm.set_shader_parameter("clarear", float(CLAREAR.get(k, 3.6)))
		if k == "holo":
			mi.set_surface_override_material(0, sm)     # só o corpo: o vidro e o retículo ficam como são
		else:
			mi.material_override = sm
	var a := mi.mesh.get_aabb()
	# armas de lado (cano para a direita); o resto visto de cima em diagonal
	if DZItems.WEAPONS.has(k):
		mi.rotation = Vector3(0, -PI * 0.5, 0)
		cam.position = Vector3(0, 0, 5)
		cam.rotation = Vector3.ZERO
	elif lun:
		# lunetas de lado (objetiva para a direita), vistas um pouco de cima e de trás
		mi.rotation = Vector3(0, -PI * 0.5 + 0.42, 0)
		cam.position = Vector3(0, 1.7, 5)
		cam.rotation = Vector3(-0.33, 0, 0)
	elif k == "adrenalina":
		# caneta deitada na diagonal (agulha embaixo à esquerda, tampa em cima à direita), o rótulo para a foto
		mi.rotation = Vector3(0, 0.62, 0)
		cam.position = Vector3(0, 3.6, 2.4)
		cam.rotation = Vector3(-0.98, 0, 0)
	else:
		# granada de fumaça: o letreiro (lado -x do modelo) virado para a foto
		mi.rotation = Vector3(0, PI * 0.5 + 0.45 if k == "fumaca" else -0.6, 0)
		cam.position = Vector3(0, 3.2, 3.2)
		cam.rotation = Vector3(-PI * 0.25, 0, 0)
	var c: Vector3 = mi.transform * a.get_center()
	cam.position += c
	var r := a.size.length()
	# armas ocupam a foto de ponta a ponta; o resto um pouco mais solto
	cam.size = maxf(a.size.z, a.size.y * 1.5) * 1.08 if DZItems.WEAPONS.has(k) else (a.size.z * 0.98 if lun else r * (0.84 if k == "adrenalina" else 1.0))
	wait = 3

func _process(_dt: float) -> void:
	wait -= 1
	if wait > 0:
		return
	var img := vp.get_texture().get_image()
	var k: String = keys[i]
	img.save_png("res://assets/icons/loot/%s.png" % k.replace(":", "_"))
	print("FOTO ", k)
	i += 1
	if i >= keys.size():
		get_tree().quit()
		return
	_show()
