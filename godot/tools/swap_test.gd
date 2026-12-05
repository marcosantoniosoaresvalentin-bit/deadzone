## teste do modo de troca de arma (só no computador)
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
	var hc = main.hud.combat
	p.inv.slots[0] = {"id": "rifle_assault_west", "mag": 30, "att": {}}
	p.inv.slots[2] = {"id": "pistol_compact_west", "mag": 12, "att": {}}
	Game.settings.swap_mode = 0
	await _w(0.3)
	hc._slot_tap(2)
	await _w(0.6)
	print("SW manual: botão de trocar visível=%s, tocou no lugar 3 -> mão=%d" % [hc.b_swap.visible, p.inv.hand])
	Game.settings.swap_mode = 1
	await _w(0.3)
	hc._slot_tap(0)
	await _w(0.4)
	print("SW automático: botão visível=%s, tocou no ícone do lugar 1 -> mão=%d (não troca)" % [hc.b_swap.visible, p.inv.hand])
	var seq := []
	for i in 4:
		hc.next_weapon()
		await _w(0.6)
		seq.append(p.inv.hand)
	print("SW automático (lugares 1 e 3, lugar 2 vazio): toques -> mão %s" % [seq])
	p.inv.slots[1] = {"id": "shotgun_pump_west", "mag": 5, "att": {}}
	seq = []
	for i in 4:
		hc.next_weapon()
		await _w(0.6)
		seq.append(p.inv.hand)
	print("SW automático (3 armas): toques -> mão %s" % [seq])
	_shot("sw_auto")
	Game.settings.swap_mode = 0
	get_tree().quit()
