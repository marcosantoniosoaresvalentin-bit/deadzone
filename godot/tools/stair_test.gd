## teste das escadas (só no computador): godot res://scenes/Match.tscn -- --spawn=261.4,-409.55 --escada --actshot=prefixo
## sobe um lance de escada pela frente e depois tenta entrar por trás/por baixo dele.
extends Node
var main
var t := 0.0
var step := 0
var seq := [[1.0, "frente"], [1.2, "anda"], [2.5, "shot:e01_subindo"], [5.5, "rel_sobe"], [5.6, "atras"], [5.8, "anda_tras"], [8.5, "rel_atras"],
	[8.6, "shot:e02_atras"], [8.7, "torre"], [10.5, "shot:e03_torre"], [10.6, "torre2"], [12.4, "shot:e04_torre2"], [12.5, "portas"], [12.6, "fim"]]
func _ready() -> void:
	main = get_parent()
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _process(dt: float) -> void:
	var p = main.player
	if p == null:
		return
	t += dt
	p.immortal = true
	while step < seq.size() and t >= seq[step][0]:
		var a: String = seq[step][1]
		step += 1
		if a.begins_with("shot:"):
			_shot(a.substr(5))
			continue
		match a:
			"frente":
				p.global_position = Vector3(260.9, 42.4, -409.55)
				p.velocity = Vector3.ZERO
				p.yaw = -PI * 0.5            # olhando para +x
				p.pitch = -0.15
				print("ES começo: %s" % str(p.global_position.snapped(Vector3.ONE * 0.01)))
			"anda":
				p.move_in = Vector2(0, 1)
			"rel_sobe":
				p.move_in = Vector2.ZERO
				print("ES depois de subir: %s (degrau de cima = 45.27)" % str(p.global_position.snapped(Vector3.ONE * 0.01)))
			"atras":
				p.global_position = Vector3(268.3, 42.4, -409.55)
				p.velocity = Vector3.ZERO
				p.yaw = PI * 0.5              # olhando para -x (para baixo da escada)
				p.pitch = -0.1
			"anda_tras":
				p.move_in = Vector2(0, 1)
			"rel_atras":
				p.move_in = Vector2.ZERO
				print("ES por trás/baixo: %s (não pode passar de x=267.1 no térreo)" % str(p.global_position.snapped(Vector3.ONE * 0.01)))
			"torre":
				# torre de vigia da base militar que estava com a escada para fora
				var L = JSON.parse_string(FileAccess.get_file_as_string("res://map/ramps.json"))
				var best = null
				var bd := 1e9
				for r in L:
					var c := Vector2((r[0] + r[1]) * 0.5, (r[2] + r[3]) * 0.5)
					var d := c.distance_to(Vector2(-90, 70))
					if absf(float(r[8]) - float(r[7])) > 5.0 and d < bd:
						bd = d
						best = r
				print("ES escada de torre mais perto da base: %s" % str(best))
				var low: float = minf(best[7], best[8])
				var lowx: float = best[5] if best[7] < best[8] else best[6]
				var zc: float = (best[2] + best[3]) * 0.5
				p.global_position = Vector3(lowx + (-0.8 if best[5] < best[6] else 0.8) if best[4] == 0 else (best[0] + best[1]) * 0.5, low + 0.5, zc)
				p.yaw = -PI * 0.5 if best[6] > best[5] else PI * 0.5
				p.velocity = Vector3.ZERO
				p.move_in = Vector2(0, 1)
			"torre2":
				p.move_in = Vector2.ZERO
				print("ES na torre: %s" % str(p.global_position.snapped(Vector3.ONE * 0.01)))
				p.yaw += PI
				p.pitch = -0.35
			"portas":
				print("ES portas registradas: %d" % int(main.doors.registered) if main.doors else 0)
			"fim":
				get_tree().quit()
