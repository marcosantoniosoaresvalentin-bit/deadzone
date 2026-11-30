## foto do avião (só no computador): godot -s tools/plane_view.gd -- --cam=x,y,z --spin=s --out=arquivo.png
extends SceneTree
var drop
var cam: Camera3D
var t := 0.0
var spin := 0.0
var out := ""
var _ok := false
func _setup():
	var root := Node3D.new()
	get_root().add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.68, 0.82)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.82, 0.86)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.look_at_from_position(Vector3(3, 6, 4), Vector3.ZERO)
	drop = load("res://scripts/drop.gd").new()
	root.add_child(drop)
	drop._build()
	drop.set_process(false)
	drop.model.position = Vector3.ZERO
	drop.model.rotation = Vector3.ZERO
	var c := Vector3(0, 1, -40)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam="):
			var v := a.substr(6).split(",")
			c = Vector3(float(v[0]), float(v[1]), float(v[2]))
		elif a.begins_with("--spin="):
			spin = float(a.substr(7))
		elif a.begins_with("--out="):
			out = a.substr(6)
	cam = Camera3D.new()
	cam.fov = 45.0
	root.add_child(cam)
	cam.look_at_from_position(c, Vector3(0, 0.5, -3))
	cam.current = true
func _process(dt: float) -> bool:
	if not _ok:
		_ok = true
		_setup()
		return false
	t += dt
	for pv in drop.props:
		(pv as Node3D).rotate_object_local(Vector3(0, 0, 1), dt * spin)
	if t > 1.5:
		get_root().get_texture().get_image().save_png(out)
		return true
	return false
