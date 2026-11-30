## teste do tecido da camiseta (só no computador): godot res://scenes/Match.tscn -- --treino --tecido --actshot=prefixo
## veste a camiseta, corre, para de repente e gira; câmera de lado tira fotos e o log mostra o balanço da barra (cm).
extends Node
var main
var p
var t := 0.0
var cam: Camera3D
var _next_log := 0.0
var seq := [[0.8, "veste"], [1.6, "shot:c01_parado"], [1.7, "corre"], [3.4, "shot:c02_correndo"], [3.5, "para"],
	[3.62, "shot:c03_parou"], [3.9, "shot:c04_volta"], [4.6, "gira"], [4.75, "shot:c05_girando"], [5.6, "fim"]]
var step := 0
func _ready() -> void:
	main = get_parent()
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _process(dt: float) -> void:
	if p == null:
		p = main.player
		return
	if t == 0.0 and not p.is_on_floor():
		return
	t += dt
	if cam:
		# câmera de lado, acompanhando
		var m: Node3D = p.model
		var side: Vector3 = m.global_basis.x.normalized()
		cam.look_at_from_position(p.global_position + side * 2.6 + Vector3(0, 1.25, 0), p.global_position + Vector3(0, 1.05, 0))
	var cl = p.model.get_node_or_null("Tecido")
	if cl and t >= _next_log:
		_next_log = t + 0.1
		var sw: Vector3 = cl.mat.get_shader_parameter("sway")
		print("TC %.1fs vel=%.1f balanço=%.2f cm  vento=%.2f" % [t, Vector2(p.velocity.x, p.velocity.z).length(), sw.length(), float(cl.mat.get_shader_parameter("flutter"))])
	while step < seq.size() and t >= seq[step][0]:
		var a: String = seq[step][1]
		step += 1
		if a.begins_with("shot:"):
			_shot(a.substr(5))
			continue
		match a:
			"veste":
				load("res://scripts/outfit.gd").apply(p.model, "camiseta_deadzone")
				load("res://scripts/outfit.gd").apply_shoes(p.model, "tenis_dz_strike")
				cam = Camera3D.new()
				cam.fov = 50.0
				get_tree().current_scene.add_child(cam)
				cam.make_current()
				main.hud.visible = false
			"corre":
				p.move_in = Vector2(0, 1)
				p.set_sprint(true)
			"para":
				p.set_sprint(false)
				p.move_in = Vector2.ZERO
			"gira":
				p.yaw += 2.4
			"fim":
				get_tree().quit()
