## teste do botão de disparo auxiliar (só no computador): Match.tscn -- --spawn=x,z --auxteste --actshot=prefixo
extends Node
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _ready() -> void:
	var main = get_parent()
	await get_tree().create_timer(2.5).timeout
	var p = main.player
	p.inv.slots[0] = {"id": "rifle_assault_west", "mag": 30, "att": {}}
	main.gun.equip(0)
	var hc = main.hud.combat
	for aux in [0, 1, 2]:
		Game.settings.fire_aux = aux
		for ads in [false, true]:
			main.gun.ads = ads
			await get_tree().create_timer(0.4).timeout
			print("AUX modo=%d mirando=%s botão auxiliar visível=%s" % [aux, ads, hc.b_fire2.visible])
			if aux == 2:
				_shot("aux2_" + ("mira" if ads else "sem"))
	Game.settings.fire_aux = 0
	get_tree().quit()
