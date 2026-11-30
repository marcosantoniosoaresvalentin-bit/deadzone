## teste das moedas (só no computador): godot res://scenes/Match.tscn -- --spawn=x,z --moedasteste --actshot=prefixo
extends Node
var main
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _ready() -> void:
	main = get_parent()
	await get_tree().create_timer(2.5).timeout
	var p = main.player
	p.immortal = true
	var L = main.loot
	var f := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var base: Vector3 = p.global_position + f * 2.6
	var rng := RandomNumberGenerator.new()
	var ids := []
	for i in 3:
		var at: Vector3 = base + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 1.3
		at.y = main.world.ground(at.x, at.z, at.y + 2.0)
		ids.append(L.add("moedas", L.money_amount(rng), at, randf() * TAU))
	print("MT sacos: ", ids.map(func(i): return L.items[i].n))
	p.pitch = -0.35
	await get_tree().create_timer(1.2).timeout
	_shot("m0_chao")
	# câmera perto do saco
	var c := Camera3D.new()
	c.fov = 45
	main.add_child(c)
	var b0: Vector3 = L.items[ids[0]].pos
	c.global_transform = Transform3D(Basis(), b0 + Vector3(1.3, 0.9, 1.3)).looking_at(b0 + Vector3(0, 0.3, 0))
	c.make_current()
	await get_tree().create_timer(0.8).timeout
	_shot("m1_perto")
	p.cam.make_current()
	for i in ids:
		p.pick(i)
	print("MT moedas na mochila: ", p.inv.count("moedas"))
	await get_tree().create_timer(0.3).timeout
	main.hud.combat._open_bag(true)
	await get_tree().create_timer(0.6).timeout
	_shot("m2_mochila")
	get_tree().quit()
