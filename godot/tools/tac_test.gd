## teste da comunicação tática (só no computador)
extends Node
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _w(t: float) -> void:
	await get_tree().create_timer(t).timeout
func _ev(e: InputEvent) -> void:
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame
func _ready() -> void:
	var main = get_parent()
	await _w(2.5)
	var p = main.player
	var P = main.pings
	var hc = main.hud.combat
	p.pitch = -0.12
	await _w(0.3)
	# 1) toque rápido no chão: "Aqui"
	P.quick()
	print("TT toque rápido no chão: %s" % [P.list.map(func(e): return e.type)])
	# 2) inimigo na mira
	var en = null
	for b in main.bots.list:
		if not b.dead and int(b.team) != 0:
			en = b
			break
	var f: Vector3 = -p.cam.global_transform.basis.z
	f.y = 0
	var at: Vector3 = p.global_position + f.normalized() * 14.0
	at.y = main.world.ground(at.x, at.z, at.y + 3.0)
	(en.n as Node3D).global_position = at
	en.st = "ground"
	await _w(0.2)
	var A: Dictionary = P.aim_target()
	print("TT mira no inimigo: achou inimigo=%s" % (A.enemy != null))
	P.quick()
	# 3) segurar o botão: roda; arrastar até "Preciso de cura" e soltar
	var c: Vector2 = hc.b_ping.get_global_rect().get_center()
	var t := InputEventScreenTouch.new(); t.index = 0; t.position = c; t.pressed = true
	await _ev(t)
	await _w(0.5)
	print("TT segurando: roda aberta=%s" % hc.pwheel.visible)
	var slot: Vector2 = hc.pwheel._slot_pos(6)
	var d := InputEventScreenDrag.new(); d.index = 0; d.position = slot
	await _ev(d)
	_shot("tac_roda")
	var u := InputEventScreenTouch.new(); u.index = 0; u.position = slot; u.pressed = false
	await _ev(u)
	await _w(0.4)
	print("TT marcações: %s  recados: %s" % [P.list.map(func(e): return e.type), P.msgs.map(func(m): return m.text)])
	p.pitch = -0.05
	await _w(0.5)
	_shot("tac_mundo")
	get_tree().quit()
