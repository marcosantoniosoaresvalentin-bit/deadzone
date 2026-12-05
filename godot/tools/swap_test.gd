## teste do botão de alternar arma (só no computador): os lugares das armas funcionam sempre
## (tocar pega, tocar de novo na que está na mão guarda); o botão é só um recurso a mais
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
	for on in [1, 0]:
		Game.settings.swap_btn = on
		await _w(0.3)
		var nm := "ATIVADO" if on == 0 else "DESATIVADO"
		var seq := []
		for i in [2, 0, 0, 2, 2]:
			hc._slot_tap(i)
			await _w(0.5)
			seq.append(p.inv.hand)
		print("SW botão %s: visível=%s | toques nos lugares 3,1,1,3,3 -> mão %s (esperado [2, 0, -1, 2, -1])" % [nm, hc.b_swap.visible, seq])
	p.inv.slots[1] = {"id": "shotgun_pump_west", "mag": 5, "att": {}}
	var seq2 := []
	for i in 4:
		hc.next_weapon()
		await _w(0.5)
		seq2.append(p.inv.hand)
	print("SW botão de alternar (3 armas, começando sem arma): toques -> mão %s" % [seq2])
	hc._slot_tap(1)
	await _w(0.5)
	print("SW depois do botão (arma 1 na mão), tocar no lugar 2 -> mão %d (pega a 2 = 1)" % p.inv.hand)
	hc._slot_tap(2)
	await _w(0.6)
	_shot("sw_botao")
	Game.settings.swap_btn = 1
	get_tree().quit()
