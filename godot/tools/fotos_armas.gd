## Fotos grandes das armas para a tela ARMAS (scripts/armas_screen.gd): cada arma de lado, cano para a direita,
## luz de estúdio e fundo transparente, em res://assets/ui/armas/arma_<id>.png (384 x 168).
## As armas feitas aqui (pretas) saem um pouco mais claras, como nos ícones do chão (tools/icons_loot.gd),
## para ler bem no fundo escuro da tela.
## uso: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 -s res://tools/fotos_armas.gd
##      [-- --only=id1,id2]
extends SceneTree

const DZItems = preload("res://scripts/items.gd")
const DZModels = preload("res://scripts/models.gd")
# quanto clarear as armas próprias (pretas) na foto; a Saiga já é cinza-grafite e fica branca com o normal (a Kar98,
# de aço gasto claro, quase não clareia)
const CLAREAR := {"shotgun_auto_east": 2.0, "pistol_full_west": 2.2, "pistol_full_east": 2.2, "pistol_compact_west": 2.2,
	"pistol_compact_east": 2.2, "sniper_bolt_west": 1.7}
const SIZE := Vector2i(384, 168)

func _initialize() -> void:
	Game.init()
	var keys: Array = DZItems.WEAPONS.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			keys = Array(a.substr(7).split(","))
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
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
	var mi := MeshInstance3D.new()
	mi.rotation = Vector3(0, -PI * 0.5, 0)          # cano (-Z) para a direita
	vp.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	vp.add_child(cam)
	cam.make_current()
	_run(vp, mi, cam, keys)

func _run(vp: SubViewport, mi: MeshInstance3D, cam: Camera3D, keys: Array) -> void:
	var aspect := float(SIZE.x) / float(SIZE.y)
	for k in keys:
		var id := String(k)
		mi.mesh = DZModels.weapon(id)
		mi.material_override = null
		if DZModels.OWN_GUNS.has(id) and mi.mesh.surface_get_material(0) is ShaderMaterial:
			var sm: ShaderMaterial = mi.mesh.surface_get_material(0).duplicate()
			sm.set_shader_parameter("clarear", float(CLAREAR.get(id, 3.6)))
			mi.material_override = sm
		var a: AABB = mi.mesh.get_aabb()
		var c: Vector3 = mi.transform * a.get_center()
		cam.position = c + Vector3(0, 0, 5)
		# a arma ocupa a foto de ponta a ponta (com uma folga pequena), sem passar da altura
		cam.size = maxf(a.size.z / aspect, a.size.y) * 1.06
		for i in 4:
			await process_frame
		var img := vp.get_texture().get_image()
		img.save_png("res://assets/ui/armas/arma_%s.png" % id)
		print("FOTO ", id)
	quit()
