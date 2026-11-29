## teste do campo de treino (só no computador): godot res://scenes/Match.tscn -- --treino --treinoteste --actshot=prefixo
## vai ao Arsenal, abre a lojinha, pega um fuzil e itens, esvazia o pente (bolsa infinita) e recarrega,
## atira no alvo de 25 m (cai e levanta), joga granada perto de um alvo e tira fotos.
extends Node
var main
var p
var t := 0.0
var step := 0
var seq := [[1.0, "shot:t01_inicio"], [1.3, "mesa"], [1.7, "shot:t02_balcao"], [1.8, "abre"], [2.1, "shot:t02b_loja"],
	[2.2, "pega"], [2.5, "aba"], [2.8, "shot:t02c_itens"], [2.9, "pegaitem"], [7.4, "pente"],
	[7.5, "shot:t02d_infinito"], [7.6, "recarrega"], [10.0, "pente"], [10.2, "volta"], [10.6, "mira25"],
	[11.2, "shot:t03_mira"], [11.4, "tiro"], [12.2, "relata"], [12.25, "shot:t04_caiu"], [15.2, "relata"], [15.3, "repos"],
	[15.6, "granada"], [20.0, "relata"], [20.1, "longe"], [20.9, "shot:t05_campo"], [21.1, "porta"], [22.0, "shot:t06_porta"], [22.1, "entra"], [40.0, "fim"]]
func _touch(c: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = c
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
var _taken := ""
func _ready() -> void:
	main = get_parent()
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _process(dt: float) -> void:
	if p == null:
		if main.world != null and main.world.get("zone") != "campo":
			set_process(false)       # depois do portal o teste não roda de novo na Vila
			return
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
			print("TT no balcão armas=%s" % str(p.inv.slots))
			p.global_position = W.KIOSK + Vector3(0.6, 0.1, -2.4)
			p.yaw = PI
			p.pitch = -0.12
			p.model.rotation.y = 0.0
		"abre":
			var hc = main.hud.combat
			print("TT botão do Arsenal visível=%s" % hc.b_arsenal.visible)
			await _touch(hc.b_arsenal.get_global_rect().get_center())
			print("TT lojinha aberta=%s cartas=%d" % [hc.ars_panel.visible, hc.ars_grid.get_child_count()])
		"pega":
			var hc = main.hud.combat
			await _touch((hc.ars_grid.get_child(0) as Control).get_global_rect().get_center())
			print("TT armas=%s" % str(p.inv.slots))
		"aba":
			var hc = main.hud.combat
			print("TT antes da aba armas=%s" % str(p.inv.slots))
			await _touch((hc.ars_tabs.get_child(5) as Control).get_global_rect().get_center())
		"pegaitem":
			var hc = main.hud.combat
			await get_tree().process_frame
			var n0: int = hc.ars_grid.get_child_count()
			for i in range(n0):
				var c: Control = hc.ars_grid.get_child(i)
				await _touch(c.get_global_rect().get_center())
			print("TT itens: %d cartas; capacete=%s colete=%s mochila=%d" % [n0, p.inv.helmet, p.inv.vest, p.inv.bag])
			await _touch(hc.ars_close.get_global_rect().get_center())
			print("TT lojinha aberta=%s" % hc.ars_panel.visible)
			p.global_position = main.world.start
			p.yaw = 0.0
			p.model.rotation.y = PI
			main.gun.trigger = true
		"pente":
			main.gun.trigger = false
			var w = p.inv.slots[p.inv.hand]
			print("TT %s pente=%d  bolsa=%d  recarregando=%s" % [str(p.inv.slots), int(w.mag) if w != null else -1, p.inv.count("ammo:" + String(p.inv.weapon_data().cal)) if w != null else -1, main.gun.reloading])
		"recarrega":
			main.gun.reload()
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
			p.global_position = pp + Vector3(-1.6, 0.1, 1.2)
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
