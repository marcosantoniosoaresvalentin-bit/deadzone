## teste do modo de corrida (só no computador): Match.tscn -- --spawn=x,z --corridateste --actshot=prefixo
extends Node
var hud
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _w(t: float) -> void:
	await get_tree().create_timer(t).timeout
func _touch(pos: Vector2, on: bool, idx := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = on
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame
func _drag(pos: Vector2, idx := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame
func _ready() -> void:
	var main = get_parent()
	await _w(2.5)
	hud = main.hud
	var p = main.player
	var st := Vector2(300, 520)
	# MANUAL
	Game.settings.run_mode = 0
	await _w(0.4)
	print("RT manual: botão correr visível=%s botão no analógico visível=%s" % [hud.b_run.visible, hud.lock_btn.visible])
	var c: Vector2 = hud.b_run.get_global_rect().get_center()
	await _touch(c, true)
	await _touch(c, false)
	print("RT manual: tocou no botão -> correndo=%s" % p.sprint)
	await _touch(st, true)
	await _drag(st + Vector2(60, 0))
	await _w(0.5)
	var v: Vector3 = p.velocity
	print("RT manual: analógico para a direita, correndo=%s velocidade=%.1f" % [p.sprint, Vector2(v.x, v.z).length()])
	_shot("rm_manual")
	await _touch(st + Vector2(60, 0), false)
	print("RT manual: soltou o analógico -> correndo=%s" % p.sprint)
	await _touch(c, true)
	await _touch(c, false)
	print("RT manual: tocou de novo -> correndo=%s" % p.sprint)
	# AUTOMÁTICO
	Game.settings.run_mode = 1
	await _w(0.5)
	print("RT auto: parado, botão no analógico visível=%s botão separado=%s" % [hud.lock_btn.visible, hud.b_run.visible])
	await _touch(st, true)
	await _drag(st + Vector2(0, -80))
	await _w(0.3)
	print("RT auto: arrastando, botão aparece=%s correndo=%s" % [hud.lock_btn.visible, p.sprint])
	await _drag(st + Vector2(0, -150))
	print("RT auto: chegou na área -> correndo=%s" % p.sprint)
	await _touch(st + Vector2(0, -150), false)
	await _w(0.3)
	print("RT auto: soltou -> correndo=%s botão aceso visível=%s" % [p.sprint, hud.lock_btn.visible])
	_shot("rm_auto")
	await _touch(st, true)
	await _touch(st, false)
	print("RT auto: tocou no analógico -> correndo=%s" % p.sprint)
	# MISTO
	Game.settings.run_mode = 2
	await _w(0.6)
	print("RT misto: parado, botão visível=%s" % hud.lock_btn.visible)
	_shot("rm_misto")
	var lc: Vector2 = hud._lock_center()
	await _touch(lc, true)
	await _touch(lc, false)
	print("RT misto: tocou no botão -> correndo=%s" % p.sprint)
	await _touch(lc, true)
	await _touch(lc, false)
	print("RT misto: tocou de novo -> correndo=%s" % p.sprint)
	await _touch(st, true)
	await _drag(st + Vector2(0, -150))
	await _touch(st + Vector2(0, -150), false)
	print("RT misto: arrastou até a área -> correndo=%s" % p.sprint)
	Game.settings.run_mode = 1
	get_tree().quit()
