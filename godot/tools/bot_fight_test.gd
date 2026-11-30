## bots lutando de perto (só no computador): godot res://scenes/Match.tscn -- --spawn=250,-400 --botluta --actshot=prefixo
## põe 6 bots armados perto, o jogador imortal assiste de uma câmera de fora e tira fotos.
extends Node
var main
var t := 0.0
var cam: Camera3D
var seq := [[1.5, "arma"], [4.0, "shot:f01"], [5.5, "shot:f02"], [7.0, "shot:f03"], [9.0, "relata"], [9.2, "fim"]]
var step := 0
func _ready() -> void:
	main = get_parent()
func _process(dt: float) -> void:
	var p = main.player
	if p == null or main.bots == null:
		return
	t += dt
	p.immortal = true
	if cam:
		for b in main.bots.list:
			if not b.dead:
				var bn: Node3D = b.n
				var c: Vector3 = bn.global_position
				var fw := Vector3(sin(bn.rotation.y), 0, cos(bn.rotation.y))
				var rt := Vector3(fw.z, 0, -fw.x)
				cam.look_at_from_position(c + fw * 2.2 + rt * 1.6 + Vector3(0, 1.7, 0), c + Vector3(0, 1.2, 0))
				break
	while step < seq.size() and t >= seq[step][0]:
		var a: String = seq[step][1]
		step += 1
		if a.begins_with("shot:"):
			for x in OS.get_cmdline_user_args():
				if x.begins_with("--actshot="):
					get_viewport().get_texture().get_image().save_png(x.substr(10) + a.substr(5) + ".png")
			continue
		match a:
			"arma":
				var k := 0
				for b in main.bots.list:
					if k < 6:
						var ang := k * TAU / 6.0
						var q: Vector3 = p.global_position + Vector3(cos(ang), 0, sin(ang)) * (8.0 + k * 2.0)
						(b.n as Node3D).global_position = Vector3(q.x, main.world.ground(q.x, q.z), q.z)
						b.arm_t = 0.0
						b.skill = 0.4
					else:
						b.dead = true
						(b.n as Node3D).visible = false
						main.bots.alive -= 1
					k += 1
				p.global_position += Vector3(0, 0, 40)
				cam = Camera3D.new()
				cam.fov = 55.0
				get_tree().current_scene.add_child(cam)
				cam.make_current()
				main.hud.visible = false
			"relata":
				var v := 0
				for b in main.bots.list:
					if not b.dead:
						v += 1
				print("LUTA vivos=%d de 6  bots=%.2fms" % [v, main.bots.prof_us / 1000.0])
			"fim":
				get_tree().quit()
