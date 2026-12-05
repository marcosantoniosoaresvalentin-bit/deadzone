## teste do modo de disparo (só no computador): Match.tscn -- --spawn=x,z --disparoteste --actshot=prefixo
extends Node
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _w(t: float) -> void:
	await get_tree().create_timer(t).timeout
func _ready() -> void:
	var main = get_parent()
	await _w(2.5)
	var p = main.player
	var g = main.gun
	var hc = main.hud.combat
	p.inv.slots[0] = {"id": "rifle_assault_west", "mag": 30, "att": {}}
	p.inv.slots[1] = {"id": "sniper_rifle_west", "mag": 10, "att": {"scope": "luneta8"}}
	g.equip(0)
	await _w(1.0)
	for mode in [0, 1, 2]:
		Game.settings.fire_mode = mode
		var m0: int = p.inv.slots[0].mag
		hc._fire_on()
		await _w(0.05)
		var a1: bool = g.ads; var t1: bool = g.trigger
		await _w(0.5)
		var t2: bool = g.trigger
		hc._fire_off()
		await _w(0.1)
		print("FM fuzil modo=%d  mira logo=%s atira logo=%s  atira depois=%s  balas gastas=%d  mira depois de soltar=%s" % [mode, a1, t1, t2, m0 - int(p.inv.slots[0].mag), g.ads])
		await _w(0.6)
	g.equip(1)
	await _w(1.2)
	for mode in [1, 2]:
		Game.settings.fire_mode = mode
		var s0: int = p.inv.slots[1].mag
		hc._fire_on()
		await _w(0.6)
		print("FM sniper modo=%d segurando: mira=%s atirou=%s X visível=%s" % [mode, g.ads, s0 - int(p.inv.slots[1].mag), hc.b_cancel.visible])
		if mode == 1:
			_shot("fm_sniper_x")
		main.hud.last_up = Vector2(10, 10)
		hc._fire_off()
		await _w(0.2)
		print("FM sniper modo=%d soltou: atirou=%d" % [mode, s0 - int(p.inv.slots[1].mag)])
		await _w(1.8)
	# cancelar com o X
	var s1: int = p.inv.slots[1].mag
	hc._fire_on()
	await _w(0.4)
	hc._cancel_snipe()
	hc._fire_off()
	await _w(0.3)
	print("FM sniper cancelado: atirou=%d X visível=%s" % [s1 - int(p.inv.slots[1].mag), hc.b_cancel.visible])
	Game.settings.fire_mode = 0
	get_tree().quit()
