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
	if anim == "REF":
		# pose de referência (descanso dos ossos)
		ap.stop()
		for sk in ch.find_children("*", "Skeleton3D", true, false):
			(sk as Skeleton3D).reset_bone_poses()
	else:
		ap.play(anim)
		ap.seek(t * ap.get_animation(anim).length, true)
		ap.pause()
	if "--nofloor" in OS.get_cmdline_user_args():
		fl.visible = false
	if "--chute" in OS.get_cmdline_user_args():
		# paraquedas aberto em cima do ombro (para ver o velame com a pose)
		var c: Node3D = load("res://scripts/chute.gd").new()
		add_child(c)
		c.open(0.0)
		c.opening = 3.0
		c.update(0.016, Vector3(0, 1.55, 0), 0.0, 0.0, 0.0)
		c.pitch = 0.0
		c.update(0.016, Vector3(0, 1.55, 0), 0.0, 0.0, 0.0)
		ch.position.y = 0.0
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	var P := {"side": Vector3(4.2, 0.8, 0.1), "front": Vector3(0.1, 1.0, 4.2), "top": Vector3(0.1, 4.5, 0.6), "back": Vector3(0.5, 1.2, -3.8), "q": Vector3(2.6, 1.6, 2.6),
		"pes": Vector3(1.6, 0.35, 0.3), "pesf": Vector3(0.2, 0.45, 1.6), "pesq": Vector3(1.1, 0.6, 1.1), "pesb": Vector3(0.45, 0.7, -1.5), "chao": Vector3(1.3, 0.025, 0.05), "chaof": Vector3(0.05, 0.025, 1.3),
		"longe": Vector3(9.0, 4.5, 9.0), "longet": Vector3(-6.0, 3.0, -11.0), "longef": Vector3(0.5, 5.0, 14.0)}
	var look := Vector3(0, 0.12, 0.05) if view.begins_with("pes") else Vector3(0, 0.35, 0)
	if view.begins_with("chao"):
		look = Vector3(0, 0.025, 0.05)
	if view.begins_with("longe"):
		look = Vector3(0, 4.0, 0)
	cam.look_at_from_position(P.get(view, P.side), look)
	cam.make_current()
