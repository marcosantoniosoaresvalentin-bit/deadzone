## mede a suavidade do avião na tela (só no computador): godot res://scenes/Match.tscn -- --plane=3 --aviaoteste [--actshot=prefixo]
## a cada quadro guarda onde o avião aparece na tela; "tranco" = quanto o movimento muda de um quadro para o outro
extends Node
var main
var t := 0.0
var pts := []
var shot_done := false
func _ready() -> void:
	main = get_parent()
func _process(dt: float) -> void:
	t += dt
	var d = main.get("drop")
	if d == null or not is_instance_valid(d) or d.model == null:
		return
	if OS.get_cmdline_user_args().has("--chao") and t > 1.0 and d.player_in:
		# põe o jogador no chão, embaixo do caminho do avião, olhando para ele
		var p = main.player
		d.left()
		p.leap()
		p.air = 0
		p.model.visible = true
		var g: Vector3 = d.pos_at(d.t + 14.0)
		var gy: float = main.world.ground(g.x, g.z)
		p.global_position = Vector3(g.x + 300.0, gy + 2.0, g.z)
		p.velocity = Vector3.ZERO
	var cam := get_viewport().get_camera_3d()
	if OS.get_cmdline_user_args().has("--chao") and t > 1.2:
		cam.look_at(d.engine.global_position, Vector3.UP)
	if t > 2.0 and t < 8.0:
		pts.append(cam.unproject_position(d.model.global_position))
	if t > 5.0 and not shot_done:
		shot_done = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--actshot="):
				get_viewport().get_texture().get_image().save_png(a.substr(10) + "aviao.png")
	if t >= 8.0:
		var jer := []
		for i in range(2, pts.size()):
			jer.append(((pts[i] - pts[i - 1]) - (pts[i - 1] - pts[i - 2])).length())
		jer.sort()
		var mean := 0.0
		for j in jer:
			mean += j
		mean /= maxf(1.0, jer.size())
		print("AV quadros=%d tranco médio=%.2f px  pior 5%%=%.2f px  máx=%.2f px" % [pts.size(), mean, jer[int(jer.size() * 0.95)], jer[jer.size() - 1]])
		get_tree().quit()
