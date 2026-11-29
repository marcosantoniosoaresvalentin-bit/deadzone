extends Node3D
## ferramenta: mostra um modelo e salva uma foto (godot tools/View.tscn -- --model=res://... --out=arquivo.png --dist=8)
func _ready():
	var model := "res://assets/vehicles/car.glb"
	var out := "/tmp/view.png"
	var dist := 8.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--model="): model = a.substr(8)
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--dist="): dist = float(a.substr(7))
	var n: Node3D = load(model).instantiate()
	add_child(n)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.5,0.6,0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var l := DirectionalLight3D.new(); add_child(l); l.look_at_from_position(Vector3(5,8,6), Vector3.ZERO)
	var c := Camera3D.new(); add_child(c); c.look_at_from_position(Vector3(dist*0.8, dist*0.45, dist), Vector3(0,1,0)); c.make_current()
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
