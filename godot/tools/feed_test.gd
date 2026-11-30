## teste do chat de abates (só no computador): godot res://scenes/Match.tscn -- --spawn=x,z --equipe=4 --chatteste --actshot=prefixo
extends Node
var main
var done := false
func _ready() -> void:
	main = get_parent()
	await get_tree().create_timer(3.0).timeout
	var B = main.bots
	var en := []
	for b in B.list:
		if not b.dead and int(b.team) != 0 and b.st != "air":
			en.append(b)
	main.player.immortal = true
	main.player.inv.slots[0] = {"id": "rifle_assault_west", "mag": 30, "att": {}}
	main.gun.equip(0)
	await get_tree().create_timer(0.3).timeout
	B.damage(en[0], 999.0, false)                          # jogador (fuzil)
	B.cause = "granada"
	B.damage(en[1], 999.0, false)                          # jogador (granada)
	B.cause = ""
	en[3].w = "sniper_rifle_west"
	main._feed_bot(en[3], en[2], false)                     # bot matou bot
	main._feed_bot(null, en[4], false)                      # zona
	var mate = null
	for b in B.list:
		if int(b.team) == 0:
			mate = b
	en[5].w = "shotgun_pump_east"
	main._feed_bot(en[5], mate, true)                       # derrubaram um parceiro
	main.player.killer = String(en[6].name) + "|smg_full_west"
	main._feed_me(true)                                     # derrubaram você
	await get_tree().create_timer(0.6).timeout
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + "chat.png")
	print("FT linhas=", main.feed.list.size())
	get_tree().quit()
