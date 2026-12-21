## teste da marcação de itens (só no computador)
extends Node
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _w(t: float) -> void:
	await get_tree().create_timer(t).timeout
func _tap(pos: Vector2) -> void:
	for on in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = pos
		e.pressed = on
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame
func _ready() -> void:
	var main = get_parent()
	await _w(2.5)
	Game.settings.auto_pick_on = false
	var p = main.player
	var L = main.loot
	var at: Vector3 = p.global_position + Vector3(0.6, 0, 0.6)
	at.y = main.world.ground(at.x, at.z, at.y + 2.0)
	var ids := [L.add("rifle_assault_west", 1, at), L.add("ammo:a556", 60, at + Vector3(0.3, 0, 0)), L.add("socorros", 1, at + Vector3(0, 0, 0.3)), L.add("colete2", 1, at + Vector3(-0.3, 0, 0))]
	p.yaw = atan2(-0.6, -0.6) + PI
	await _w(1.2)
	var hc = main.hud.combat
	# acha a linha do kit médico na lista do chão e toca no botãozinho de marcação dela
	var target = null
	for row in hc.pick_box.get_children():
		for c in row.get_children():
			if c is Label and String(c.text).begins_with("Primeiro Socorros"):
				for b in row.get_children():
					if b is Button and b.has_meta("tap"):
						target = b
	print("PT linhas no chão=%d, botão de marcação do kit achado=%s" % [hc.pick_box.get_child_count(), target != null])
	await _tap(target.get_global_rect().get_center())
	await _w(0.6)
	var P = main.pings
	print("PT marcações=%d  item=%s  id certo=%s  quem=%s" % [P.list.size(), P.list[0].key if P.list.size() else "-", (P.list[0].id == ids[2]) if P.list.size() else false, P.list[0].by if P.list.size() else "-"])
	p.pitch = -0.3
	await _w(0.6)
	_shot("ping_1")
	# tocar de novo desmarca
	var t2 = null
	for row in hc.pick_box.get_children():
		for c in row.get_children():
			if c is Label and String(c.text).begins_with("Primeiro Socorros"):
				for b in row.get_children():
					if b is Button and b.has_meta("tap"):
						t2 = b
	await _tap(t2.get_global_rect().get_center())
	await _w(0.3)
	print("PT tocou de novo: marcações=%d" % P.list.size())
	# marcar de novo e pegar o item: a marcação some
	P.toggle(ids[2])
	p.pick(ids[2])
	await _w(0.3)
	print("PT pegou o item marcado: marcações=%d" % P.list.size())
	Game.settings.auto_pick_on = true
	get_tree().quit()
