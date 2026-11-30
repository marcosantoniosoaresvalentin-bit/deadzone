## teste do caído e reanimar (só no computador): godot res://scenes/Match.tscn -- --spawn=250,-400 --equipe=4 --caido --actshot=prefixo
extends Node
var main
var t := 0.0
var step := 0
var cam: Camera3D
var follow: Node3D
var enemy := {}
var seq := [[1.5, "prepara"], [2.5, "derruba"], [3.6, "shot:k01_caido_fora"], [3.7, "jogo"], [3.9, "shot:k02_caido_jogo"],
	[4.0, "arrasta"], [5.5, "shot:k03_arrastando"], [5.6, "para"], [9.0, "fora"], [9.3, "shot:k04_parceiro_reanima"], [9.4, "jogo"],
	[9.6, "shot:k05_barra"], [14.0, "relata"], [14.5, "derruba_parceiro"], [15.0, "vai"], [15.4, "segura"], [17.0, "shot:k06_reanimando_jogo"],
	[17.2, "fora2"], [17.5, "shot:k07_reanimando_fora"], [17.6, "jogo"], [19.0, "meio"], [21.8, "solta"], [22.0, "relata"], [22.5, "todos"], [23.5, "relata"], [24.0, "fim"]]
func _ready() -> void:
	main = get_parent()
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _mates() -> Array:
	return main.bots.list.filter(func(b): return b.team == 0)
func _process(dt: float) -> void:
	var p = main.player
	if p == null or main.bots == null:
		return
	t += dt
	if cam and follow:
		var c: Vector3 = follow.global_position
		cam.look_at_from_position(c + Vector3(3.2, 2.2, 3.2), c + Vector3(0, 0.5, 0))
	while step < seq.size() and t >= seq[step][0]:
		var a: String = seq[step][1]
		step += 1
		if a.begins_with("shot:"):
			_shot(a.substr(5))
			continue
		match a:
			"prepara":
				var keep := true
				for b in main.bots.list:
					if b.team != 0:
						enemy = b
						if keep:
							keep = false           # um inimigo vivo bem longe (a partida não termina)
							var fq: Vector3 = p.global_position + Vector3(1200, 0, 0)
							(b.n as Node3D).global_position = Vector3(fq.x, main.world.ground(fq.x, fq.z), fq.z)
							b.wait = 999.0
							b.arm_t = 999.0
							continue
						b.dead = true
						(b.n as Node3D).visible = false
						main.bots.alive -= 1
				var k := 0
				for b in _mates():
					var q: Vector3 = p.global_position + Vector3(8 + k * 3, 0, 6)
					(b.n as Node3D).global_position = Vector3(q.x, main.world.ground(q.x, q.z), q.z)
					b.arm_t = 0.0
					k += 1
				cam = Camera3D.new()
				cam.fov = 55.0
				get_tree().current_scene.add_child(cam)
				print("KT parceiros=%d de pé=%d" % [_mates().size(), main.bots.standing_mates()])
			"derruba":
				p.killer = "Teste|rifle_assault_west"
				p.hurt(250.0)
				print("KT jogador caído=%s morto=%s vida_caido=%.0f" % [p.downed, p.dead, p.down_hp])
				follow = p
				cam.make_current()
				main.hud.visible = false
			"jogo":
				p.cam.make_current()
				main.hud.visible = true
			"fora", "fora2":
				cam.make_current()
				main.hud.visible = false
			"arrasta":
				p.move_in = Vector2(0, 1)
			"para":
				p.move_in = Vector2.ZERO
				print("KT arrastou, vida_caido=%.0f" % p.down_hp)
			"relata":
				var ms := []
				for b in _mates():
					ms.append("%s:%s hp=%d dhp=%d" % [b.name, b.st, int(b.hp), int(b.dhp)])
				print("KT %.1fs jogador caído=%s morto=%s vida=%.0f | %s" % [t, p.downed, p.dead, p.hp, str(ms)])
			"derruba_parceiro":
				var m: Dictionary = _mates()[0]
				main.bots.damage(m, 500.0, false, enemy)
				print("KT parceiro %s caiu: %s" % [m.name, m.st])
				follow = m.n
			"vai":
				var m2: Dictionary = _mates()[0]
				var mp: Vector3 = (m2.n as Node3D).global_position
				# os outros parceiros longe (para o jogador reanimar)
				for b in _mates().slice(1):
					var q2: Vector3 = mp + Vector3(60, 0, 60)
					(b.n as Node3D).global_position = Vector3(q2.x, main.world.ground(q2.x, q2.z), q2.z)
					b.wait = 30.0
				p.global_position = mp + Vector3(1.0, 0.3, 0.3)
				p.velocity = Vector3.ZERO
			"segura":
				print("KT botão reanimar visível=%s" % main.hud.combat.b_revive.visible)
				main.start_revive()
				print("KT segurando: alvo=%s reanimando=%s" % [main._rev_b != null, p.reviving])
			"meio":
				print("KT meio: alvo=%s t=%.1f rev_p=%.2f reanimando=%s" % [main._rev_b != null, main._rev_t, float(_mates()[0].rev_p), p.reviving])
			"solta":
				main.stop_revive()
			"todos":
				for b in _mates():
					if b.st != "down" and not b.dead:
						main.bots.damage(b, 500.0, false, enemy)
				p.hurt(500.0)
			"fim":
				get_tree().quit()
