## Visualizador de animação (só para teste no computador):
## godot res://tools/Pose.tscn -- --anim=ProneCrawl --t=0.3 --view=side --shot=arquivo.png
extends Node3D

func _ready() -> void:
	Game.init()
	var anim := "ProneIdle"
	var t := 0.0
	var view := "side"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--anim="):
			anim = a.substr(7)
		if a.begins_with("--t="):
			t = float(a.substr(4))
		if a.begins_with("--view="):
			view = a.substr(7)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.82, 0.85)
	env.ambient_light_energy = 0.6
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	sun.look_at_from_position(Vector3(3, 6, 4), Vector3.ZERO)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.42, 0.45, 0.38)
	fl.material_override = fm
	add_child(fl)
	# grade de 25 cm para medir
	for i in range(-12, 13):
		for d in [0, 1]:
			var ln := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(6, 0.004, 0.006) if d == 0 else Vector3(0.006, 0.004, 6)
			ln.mesh = bm
			ln.position = Vector3(0, 0.002, i * 0.25) if d == 0 else Vector3(i * 0.25, 0.002, 0)
			add_child(ln)
	var ch := DZChar.make()
	add_child(ch)
	var ap: AnimationPlayer = ch.get_node("DZAnim")
	ap.play(anim)
	ap.seek(t * ap.get_animation(anim).length, true)
	ap.pause()
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	var P := {"side": Vector3(4.2, 0.8, 0.1), "front": Vector3(0.1, 1.0, 4.2), "top": Vector3(0.1, 4.5, 0.6), "back": Vector3(0.5, 1.2, -3.8), "q": Vector3(2.6, 1.6, 2.6)}
	cam.look_at_from_position(P.get(view, P.side), Vector3(0, 0.35, 0))
	cam.make_current()
