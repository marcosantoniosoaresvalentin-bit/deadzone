## teste do mapa (só no computador): godot res://scenes/Match.tscn -- --spawn=x,z --equipe=4 --mapateste --actshot=prefixo
extends Node
var main
var t := 0.0
var step := 0
var seq := [[2.5, "shot:m0_hud"], [2.6, "abre"], [3.2, "shot:m1_mapa"], [3.3, "marca1"], [3.6, "shot:m2_marca1"], [3.7, "marca2"],
	[4.0, "shot:m3_marca2"], [4.1, "fecha"], [4.6, "shot:m4_pino"], [4.7, "abre"], [4.9, "lixo"], [5.2, "shot:m5_apagou"], [5.3, "fecha"], [5.6, "fim"]]
func _ready() -> void:
	main = get_parent()
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _process(dt: float) -> void:
	if main.hud == null or main.hud.minimap == null:
		return
	var mm = main.hud.minimap
	t += dt
	main.player.immortal = true
	while step < seq.size() and t >= seq[step][0]:
		var a: String = seq[step][1]
		step += 1
		if a.begins_with("shot:"):
			_shot(a.substr(5))
			continue
		match a:
			"abre":
				# toque no minimapa (como o dedo faria)
				var c: Vector2 = mm.mini_hit.get_global_rect().get_center()
				for pr in [true, false]:
					var e := InputEventScreenTouch.new()
					e.index = 0
					e.position = c
					e.pressed = pr
					Input.parse_input_event(e)
					await get_tree().process_frame
				print("MT mapa aberto=%s" % mm.big.visible)
			"marca1":
				var r: Rect2 = mm._big_rect()
				mm.tap_big(r.position + r.size * Vector2(0.62, 0.42))
				print("MT marca1=%s" % mm.mark)
			"marca2":
				var r2: Rect2 = mm._big_rect()
				mm.tap_big(r2.position + r2.size * Vector2(0.575, 0.37))
				print("MT marca2=%s (só uma)" % mm.mark)
			"fecha":
				mm.tap_big(mm.b_close.get_global_rect().get_center())
				print("MT mapa aberto=%s" % mm.big.visible)
			"lixo":
				mm.tap_big(mm.b_trash.get_global_rect().get_center())
				print("MT marca depois da lixeira=%s" % mm.mark)
			"fim":
				get_tree().quit()
