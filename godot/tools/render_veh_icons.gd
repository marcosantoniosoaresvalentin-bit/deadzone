## Ícones dos cartões da aba VEÍCULOS do inventário (roda no computador, não vai no jogo):
## renderiza cada veículo com cada skin (e a pintura original, "padrao") em 3/4, fundo transparente, e salva
## em res://assets/vehicles/skins/icones/<tipo>_<skin>.png (384 x 384).
## uso: xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 768x768 -s tools/render_veh_icons.gd
## (ICON_ONLY=planador: só os ícones daquele veículo; ICON_SKINS=a,b: só essas skins)
extends SceneTree

const VS := preload("res://scripts/veh_skin.gd")
const OUT := "res://assets/vehicles/skins/icones/%s_%s.png"
var jobs := []
var n := 0
var k := -1
var cur: Node3D
var cam: Camera3D

func _initialize() -> void:
	root.transparent_bg = true
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.8)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	sun.light_energy = 1.3
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.5
	root.add_child(fill)
	cam = Camera3D.new()
	cam.fov = 30
	root.add_child(cam)
	var only := OS.get_environment("ICON_ONLY")
	# ICON_SKINS=a,b: só essas skins (sem a pintura original)
	var so := OS.get_environment("ICON_SKINS").split(",", false)
	for K in VS.KINDS:
		var k := String(K[0])
		if only != "" and k != only:
			continue
		if so.is_empty():
			jobs.append([k, ""])
		for S in VS.SKINS[k]:
			if so.is_empty() or so.has(String(S[0])):
				jobs.append([k, String(S[0])])

func _process(_d: float) -> bool:
	n += 1
	if n % 6 == 0:
		if cur:
			var J: Array = jobs[k]
			var img := root.get_viewport().get_texture().get_image()
			img.resize(384, 384, Image.INTERPOLATE_LANCZOS)
			img.save_png(ProjectSettings.globalize_path(OUT % [J[0], J[1] if J[1] != "" else "padrao"]))
			print("ok ", J)
			cur.queue_free()
			cur = null
		k += 1
		if k >= jobs.size():
			quit()
			return false
		var J: Array = jobs[k]
		cur = VS.showcase(J[0])
		root.add_child(cur)
		if J[1] != "":
			VS.apply(J[0], cur, J[1])
			_icone(cur)
		var bb: AABB = VS.bounds(cur)
		var c := bb.get_center()
		var dir := Vector3(-1.0, 0.5, 1.1)
		if J[0] == "aviao":
			dir = Vector3(-1.0, 0.55, -1.1)
		elif J[0] == "paraquedas":
			dir = Vector3(0.35, 1.0, 0.55)       # de cima: mostra o desenho do velame
		elif J[0] == "planador":
			dir = Vector3(-0.9, 1.25, -1.15)     # de trás e de cima: mostra o desenho da asa de pé
		if OS.get_environment("ICON_DIR") != "":
			var q := OS.get_environment("ICON_DIR").split_floats(",")
			dir = Vector3(q[0], q[1], q[2])
		var r := bb.size.length() * (0.36 if J[0] in ["aviao", "heli"] else 0.5)
		cam.position = c + dir.normalized() * r / sin(deg_to_rad(cam.fov * 0.5)) * 0.92
		cam.look_at(c, Vector3.UP)
	return false

## skins com efeito animado: o ícone mostra o efeito aceso (uniforme "icone" do shader, quando tem)
func _icone(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var sm = (mi as MeshInstance3D).material_override
		if sm is ShaderMaterial and (sm as ShaderMaterial).shader:
			for u in (sm as ShaderMaterial).shader.get_shader_uniform_list():
				if String(u.name) == "icone":
					(sm as ShaderMaterial).set_shader_parameter("icone", 1.0)
