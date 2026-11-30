## fotos de câmeras paradas (só no computador): godot res://scenes/Match.tscn -- --spawn=x,z --camvista="x,y,z,tx,ty,tz;..." --actshot=prefixo
extends Node
var main
var t := 0.0
var cams: Array = []
var i := 0
var cam: Camera3D
func _ready() -> void:
	main = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--camvista="):
			for c in a.substr(11).split(";"):
				var v := c.split(",")
				cams.append([Vector3(float(v[0]), float(v[1]), float(v[2])), Vector3(float(v[3]), float(v[4]), float(v[5]))])
func _process(dt: float) -> void:
	if main.player == null:
		return
	t += dt
	main.player.immortal = true
	if cam == null:
		cam = Camera3D.new()
		cam.fov = 55.0
		cam.far = 1500.0
		get_tree().current_scene.add_child(cam)
		cam.make_current()
		main.hud.visible = false
	if i < cams.size():
		cam.look_at_from_position(cams[i][0], cams[i][1])
		if t > 2.0 + i * 1.5:
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--actshot="):
					get_viewport().get_texture().get_image().save_png(a.substr(10) + "v%d.png" % i)
			i += 1
	else:
		get_tree().quit()
