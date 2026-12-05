## teste: X da sniper arrastando o dedo e mira bloqueada recarregando (só no computador)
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
	var g = main.gun
	var hc = main.hud.combat
	p.inv.slots[1] = {"id": "sniper_rifle_west", "mag": 10, "att": {"scope": "luneta8"}}
	p.inv.add("ammo:a762", 30)
	g.equip(1)
	await _w(1.2)
	Game.settings.fire_mode = 1
	var fc: Vector2 = hc.b_fire.get_global_rect().get_center()
	var m0: int = p.inv.slots[1].mag
	var t := InputEventScreenTouch.new(); t.index = 0; t.position = fc; t.pressed = true
	await _ev(t)
	await _w(0.5)
	var xc: Vector2 = hc.b_cancel.get_global_rect().get_center()
	for k in 5:
		var d := InputEventScreenDrag.new(); d.index = 0; d.position = fc.lerp(xc, (k + 1) / 5.0)
		await _ev(d)
	print("ST segurando e arrastou até o X: mira=%s X aceso=%s" % [g.ads, hc.hud._lit.get(hc.b_cancel, false)])
	_shot("st_x")
	var u := InputEventScreenTouch.new(); u.index = 0; u.position = xc; u.pressed = false
	await _ev(u)
	await _w(0.2)
	print("ST soltou no X: atirou=%d mira aberta=%s X visível=%s" % [m0 - int(p.inv.slots[1].mag), g.ads, hc.b_cancel.visible])
	# soltar fora do X: atira
	t.position = fc
	await _ev(t)
	await _w(0.5)
	u.position = fc
	await _ev(u)
	await _w(0.2)
	print("ST soltou no botão: atirou=%d" % (m0 - int(p.inv.slots[1].mag)))
	await _w(1.5)
	# recarregando não abre a mira
	g.reload()
	await _w(0.1)
	hc._toggle_ads()
	print("ST recarregando=%s, tocou na mira -> mira=%s" % [g.reloading, g.ads])
	await _w(4.0)
	hc._toggle_ads()
	print("ST recarregou=%s, tocou na mira -> mira=%s" % [not g.reloading, g.ads])
	g.press(true)
	g.press(false)
	await _w(1.2)
	var ab: bool = g.ads
	g.reload()
	await _w(0.2)
	print("ST mira aberta=%s, começou a recarregar (%s) -> mira=%s" % [ab, g.reloading, g.ads])
	Game.settings.fire_mode = 0
	get_tree().quit()
