## teste do emote na partida (só no computador): godot res://scenes/Match.tscn -- --spawn=250,-400 --emoteteste --actshot=prefixo
extends Node
var main
var t := 0.0
var step := 0
var seq := [[1.0, "arma"], [4.0, "roda"], [4.6, "shot:x01_roda"], [4.8, "solta"], [5.0, "rel"], [7.3, "shot:x02_emote"], [7.3, "rel"],
	[9.6, "shot:x03_emote"], [11.6, "rel"], [12.0, "de_novo"], [13.0, "rel"], [13.5, "mexe"], [13.8, "rel"], [14.5, "fim"]]
func _ready() -> void:
	main = get_parent()
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _process(dt: float) -> void:
	var p = main.player
	if p == null:
		return
	t += dt
	p.immortal = true
	var hc = main.hud.combat
	while step < seq.size() and t >= seq[step][0]:
		var a: String = seq[step][1]
		step += 1
		if a.begins_with("shot:"):
			_shot(a.substr(5))
			continue
		match a:
			"arma":
				p.inv.slots[0] = {"id": "rifle_assault_west", "mag": 30, "att": {}}
				main.gun.equip(0)
				p.yaw = PI
			"roda":
				print("EM botão de emote visível=%s" % hc.b_emote.visible)
				var c: Vector2 = hc.b_emote.get_global_rect().get_center()
				var e := InputEventScreenTouch.new()
				e.index = 0
				e.position = c
				e.pressed = true
				Input.parse_input_event(e)
				await get_tree().process_frame
				await get_tree().process_frame
				var vs: Vector2 = get_viewport().get_visible_rect().size
				var d := InputEventScreenDrag.new()
				d.index = 0
				d.position = vs * 0.5 + Vector2(0, -165)
				Input.parse_input_event(d)
				print("EM roda aberta=%s" % hc.wheel.visible)
			"solta":
				var vs2: Vector2 = get_viewport().get_visible_rect().size
				var e2 := InputEventScreenTouch.new()
				e2.index = 0
				e2.position = vs2 * 0.5 + Vector2(0, -165)
				e2.pressed = false
				Input.parse_input_event(e2)
			"rel":
				print("EM %.1fs emote=%s anim=%s arma na mão=%s mão=%d" % [t, p.emote, p._cur_anim, main.gun.has_weapon(), int(p.inv.hand)])
			"de_novo":
				print("EM tocou de novo: %s" % p.play_emote("ultimo_acordo"))
			"mexe":
				p.move_in = Vector2(0, 1)
			"fim":
				get_tree().quit()
