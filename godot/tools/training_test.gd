## teste do campo de treino (só no computador): godot res://scenes/Match.tscn -- --treino --treinoteste --actshot=prefixo
## pega um fuzil e munição da mesa, atira no alvo de 25 m (cai e levanta), confere que o item volta para a
## mesa, joga granada perto de um alvo e tira fotos.
extends Node
var main
var p
var t := 0.0
var step := 0
var seq := [[1.0, "shot:t01_inicio"], [1.3, "mesa"], [1.6, "shot:t02_mesa"], [1.8, "pega"], [2.6, "volta"], [3.0, "mira25"],
	[3.6, "shot:t03_mira"], [3.8, "tiro"], [4.6, "relata"], [4.65, "shot:t04_caiu"], [7.6, "relata"], [7.7, "repos"],
	[8.0, "granada"], [12.4, "relata"], [12.5, "longe"], [13.3, "shot:t05_campo"], [13.5, "porta"], [14.4, "shot:t06_porta"], [14.5, "entra"], [30.0, "fim"]]
var _taken := ""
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
	while step < seq.size() and t >= seq[step][0]:
		var a: String = seq[step][1]
		step += 1
		if a.begins_with("shot:"):
			_shot(a.substr(5))
			continue
		_do(a)
func _look(q: Vector3) -> void:
	var d: Vector3 = (q - p.cam.global_position).normalized()
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = asin(clampf(d.y, -1.0, 1.0))
func _do(a: String) -> void:
	var W = main.world
	match a:
		"mesa":
			p.global_position = Vector3(-21.0, 0.1, W.FL + 7.6)
			p.yaw = PI
			p.pitch = -0.35
			p.model.rotation.y = 0.0
		"pega":
			var n := 0
			for id in main.loot.nearby(p.global_position, 3.0):
				var k: String = main.loot.items[id].key
				if k.begins_with("rifle") or k.begins_with("ammo:a5") or k.begins_with("ammo:a7"):
					if _taken == "":
						_taken = k
					p.pick(id)
					n += 1
			print("TT pegou %d itens da mesa; armas=%s munição=%s" % [n, str(p.inv.slots), str(p.inv.ammo)])
		"volta":
			p.global_position = W.start
			p.yaw = 0.0
			p.model.rotation.y = PI
		"mira25":
			main.gun.ads = true
			_look((W.targets[1].g as Node3D).global_position + Vector3(0, 1.0, 0))
		"tiro":
			var o: Vector3 = p.cam.global_position
			var q2: Vector3 = (W.targets[1].g as Node3D).global_position + Vector3(0, 1.0, 0)
			var qr := PhysicsRayQueryParameters3D.create(o, o + (q2 - o).normalized() * 60.0)
			qr.exclude = [p.get_rid()]
			var h: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(qr)
			print("TT raio: ", h.get("collider"), " ", h.get("position"), " meta=", (h.get("collider") as Object).has_meta("on_shot") if h.has("collider") else false, " alvo em ", q2, " mira ", main.gun.aim_point)
			_look(q2)
			await get_tree().process_frame
			await get_tree().process_frame
			_look(q2)
			await get_tree().process_frame
			main.gun.press(true)
			await get_tree().create_timer(0.1).timeout
			main.gun.press(false)
		"relata":
			var st := []
			for T in W.targets:
				st.append("de pé" if T.up else "caído")
			print("TT %.1fs alvos: %s  vida=%.0f" % [t, str(st), p.hp])
		"repos":
			var back := 0
			for s in W.spots:
				if s.key == _taken and main.loot.items.has(s.id):
					back += 1
			print("TT itens de volta na mesa (%s): %d" % [_taken, back])
		"granada":
			main.gun.ads = false
			var nd = load("res://scripts/nade.gd").new()
			nd.kind = "granada"
			nd.player = p
			nd.bots = main.bots
			get_tree().current_scene.add_child(nd)
			nd.global_position = (W.targets[0].g as Node3D).global_position + Vector3(1.5, 0.3, 1.0)
		"longe":
			p.global_position = Vector3(0, 0.1, W.FL + 3)
			p.yaw = 0.0
			p.pitch = -0.02
		"porta":
			var pp: Vector3 = W.portal_pos
			p.global_position = pp + Vector3(-3.0, 0.1, 1.2)
			var dd: Vector3 = pp - p.global_position
			p.yaw = atan2(-dd.x, -dd.z) - 0.35
			p.pitch = 0.05
			p.model.rotation.y = atan2(dd.x, dd.z)
		"entra":
			var hc = main.hud.combat
			print("TT botão da porta para a Vila visível=%s" % hc.b_portal.visible)
			var c: Vector2 = hc.b_portal.get_global_rect().get_center()
			var e := InputEventScreenTouch.new()
			e.index = 0
			e.position = c
			e.pressed = true
			Input.parse_input_event(e)
			await get_tree().process_frame
			print("TT lugar escolhido=%s mapa=%s levando armas=%s" % [Game.sel.get("train_zone", ""), Game.sel.map, str(Game.carry.get("slots", []))])
			await get_tree().create_timer(3.0).timeout
			get_tree().quit()
		"fim":
			get_tree().quit()
