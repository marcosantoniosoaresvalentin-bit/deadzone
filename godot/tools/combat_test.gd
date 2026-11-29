## teste automático do combate (só no computador):
##   godot res://scenes/Match.tscn -- --spawn=x,z,giro --loot=1 --combate [--actshot=prefixo]
## pega armas/itens do chão, saca, mira, atira num bot parado, recarrega, joga granada (fragmentação,
## fumaça e atordoante), cura (bandagem, kit, energético), abre a mochila, mira com luneta e confere os
## botões com dois dedos (andar e atirar ao mesmo tempo). "lado:" tira a foto de lado (pose dos braços).
extends Node

var main
var p
var gun
var loot
var bots
var hud
var t := 0.0
var step := 0
var _bot: Dictionary = {}
var _seq: Array = []
var _side_cam: Camera3D

func _ready() -> void:
	main = get_parent()
	_seq = [
		[1.0, "spawn_items"], [1.6, "shot:01_chao"], [2.0, "pick_all"], [3.0, "shot:02_arma"], [3.1, "lado:02b_arma_lado"],
		[3.4, "bot"], [3.6, "look_bot"], [4.0, "ads"], [4.8, "shot:03_mira"], [4.9, "lado:03b_mira_lado"],
		[5.2, "fire_on"], [5.3, "shot:04_tiro"], [5.7, "shot:05_tiro2"], [6.6, "fire_off"], [6.7, "report"],
		[7.0, "ads_off"], [7.2, "reload"], [7.9, "lado:06_recarga_lado"], [8.6, "lado:06b_recarga_lado"], [10.0, "report"],
		[10.2, "nade:granada"], [10.8, "lado:07_granada_lado"], [11.0, "trigger_on"], [11.6, "shot:08_arco"],
		[11.7, "lado:08b_arco_lado"], [12.0, "trigger_off"],
		[16.05, "shot:09_explosao"], [16.2, "shot:10_explosao2"], [16.4, "shot:10b_explosao3"], [16.9, "report"],
		[17.0, "nade:fumaca"], [17.6, "trigger_on"], [17.9, "trigger_off"], [21.0, "shot:11_fumaca"], [24.0, "shot:11b_fumaca"],
		[24.2, "nade:atordoante"], [24.8, "trigger_on"], [25.1, "trigger_off"], [27.75, "shot:12_atordoante"], [28.3, "shot:12b_atordoante"],
		[29.0, "weapon0"], [29.3, "heal:bandagem"], [30.6, "shot:13_cura"], [30.7, "lado:13b_cura_lado"],
		[34.0, "heal:socorros"], [36.9, "lado:13c_kit_lado"], [40.5, "heal:energetico"], [42.0, "lado:13d_bebe_lado"],
		[45.0, "report"], [45.2, "bag_open"], [45.8, "shot:14_mochila"], [46.0, "bag_close"],
		[46.3, "pistol"], [47.0, "shot:15_pistola"], [47.1, "lado:15b_pistola_lado"],
		[47.5, "scope4"], [48.0, "ads"], [48.9, "shot:16_luneta"], [49.0, "ads_off"],
		[49.4, "prone"], [51.0, "fire_on"], [51.3, "shot:17_deitado"], [51.4, "lado:17b_deitado_lado"], [51.6, "fire_off"], [51.8, "prone"],
		[53.2, "touch_test"], [57.0, "fim"],
	]

func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
			print("CT foto ", nm)

## foto de lado (câmera à direita do personagem, olhando para ele)
func _side(nm: String) -> void:
	if _side_cam == null:
		_side_cam = Camera3D.new()
		_side_cam.fov = 40.0
		main.add_child(_side_cam)
	var m: Node3D = p.model
	var fwd := Vector3(sin(m.rotation.y), 0, cos(m.rotation.y))
	var rt := fwd.cross(Vector3.UP).normalized()
	var c: Vector3 = p.global_position + Vector3(0, 1.1 if p.stance != 2 else 0.4, 0)
	_side_cam.global_position = c + rt * 3.2 + fwd * 0.8 + Vector3(0, 0.25, 0)
	_side_cam.look_at(c + fwd * 0.3, Vector3.UP)
	var hud_vis: bool = hud.visible
	hud.visible = false
	_side_cam.make_current()
	await get_tree().process_frame
	await get_tree().process_frame
	_shot(nm)
	p.cam.make_current()
	hud.visible = hud_vis

func _touch(i: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = pos
	e.pressed = down
	Input.parse_input_event(e)

func _drag(i: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = pos
	Input.parse_input_event(e)

func _inv() -> String:
	var inv = p.inv
	var ws := []
	for s in inv.slots:
		ws.append("-" if s == null else "%s(%d)%s" % [s.id, int(s.mag), str(s.att)])
	return "armas=%s mão=%d munição=%s itens=%s capacete=%s colete=%s mochila=%d espaço=%.0f/%.0f vida=%.0f energia=%.0f" % [
		str(ws), inv.hand, str(inv.ammo), str(inv.items), inv.helmet, inv.vest, inv.bag, inv.used(), inv.cap(), p.hp, p.boost]

func _look_at(target: Vector3) -> void:
	var o: Vector3 = p.cam.global_position
	var d := (target - o).normalized()
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = asin(clampf(d.y, -1.0, 1.0))

func _process(dt: float) -> void:
	if p == null:
		p = main.player
		gun = main.gun
		loot = main.loot
		bots = main.bots
		return
	if hud == null:
		hud = main.hud
	if t == 0.0 and not p.is_on_floor():
		return          # espera chegar no chão
	if t == 0.0:
		p.model.rotation.y = PI      # de costas para a câmera
		var cb = hud.combat
		print("CT HUD mochila=%s arma1=%s atirar=%s" % [cb.b_bag.get_global_rect(), cb.slots[0].get_global_rect(), cb.b_fire.get_global_rect()])
	t += dt
	if not _bot.is_empty() and not _bot.dead:
		_bot.wait = 99.0             # o bot fica parado na frente (para testar o tiro)
	while step < _seq.size() and t >= _seq[step][0]:
		var a: String = _seq[step][1]
		step += 1
		_do(a)

func _do(a: String) -> void:
	if a.begins_with("shot:"):
		_shot(a.substr(5))
		return
	if a.begins_with("lado:"):
		_side(a.substr(5))
		return
	print("CT %5.2fs >>> %s" % [t, a])
	var pos: Vector3 = p.global_position
	var f := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var r := Vector3(cos(p.yaw), 0, -sin(p.yaw))
	match a:
		"spawn_items":
			var base := pos + f * 1.2
			var y := pos.y + 0.02
			var put := func(k: String, n: int, off: Vector3, extra := {}):
				loot.add(k, n, Vector3(base.x + off.x, y, base.z + off.z), randf() * TAU, extra)
			put.call("rifle_assault_west", 1, r * -0.5, {"mag": 30})
			put.call("ammo:a556", 90, r * 0.4)
			put.call("pistol_full_west", 1, r * 0.9 + f * 0.3, {"mag": 15})
			put.call("ammo:a9", 30, r * 1.1)
			put.call("holo", 1, f * 0.5)
			put.call("bandagem", 5, -r * 0.9)
			put.call("granada", 2, -r * 1.2 + f * 0.4)
			put.call("fumaca", 1, -r * 0.6 + f * 0.6)
			put.call("atordoante", 1, -r * 0.2 + f * 0.7)
			put.call("capacete2", 1, f * 0.9 + r * 0.3)
			put.call("colete2", 1, f * 0.9 - r * 0.5)
			put.call("mochila2", 1, f * 1.1)
			put.call("socorros", 1, -r * 1.4)
			put.call("energetico", 1, -r * 1.6 + f * 0.2)
			var near: Array = loot.nearby(pos, 3.0)
			print("CT itens perto: ", near.size(), "  no mapa: ", loot.items.size())
		"pick_all":
			for id in loot.nearby(pos, 3.0):
				var k: String = loot.items[id].key
				var ok: bool = p.pick(id)
				print("CT pegou %s: %s" % [k, ok])
			print("CT ", _inv())
		"bot":
			_bot = bots.list[0]
			var n: Node3D = _bot.n
			_bot.st = "ground"
			_bot.wait = 99.0
			var bp := pos + f * 14.0
			n.visible = true
			n.global_position = Vector3(bp.x, main.world.ground(bp.x, bp.z, pos.y + 2.0), bp.z)
			n.rotation.y = atan2(-f.x, -f.z)
			print("CT bot em ", n.global_position, " vida ", _bot.hp)
		"look_bot":
			_look_at((_bot.n as Node3D).global_position + Vector3(0, 1.25, 0))
		"ads":
			gun.ads = true
		"ads_off":
			gun.ads = false
		"fire_on":
			if not _bot.is_empty() and not _bot.dead:
				_look_at((_bot.n as Node3D).global_position + Vector3(0, 1.2, 0))
			gun.trigger = true
		"fire_off":
			gun.trigger = false
		"report":
			print("CT som do tiro a %.1f m do jogador (tocando=%s)" % [gun.snd.global_position.distance_to(p.global_position), gun.snd.playing])
			print("CT bot vida=%.0f morto=%s abates=%d vivos=%d | %s" % [float(_bot.get("hp", 0)), str(_bot.get("dead", false)), bots.kills, bots.alive, _inv()])
		"reload":
			gun.cd = 0.0
			var w: Dictionary = p.inv.weapon()
			print("CT antes de recarregar: pente=%d" % int(w.get("mag", -1)))
			gun.reload()
			print("CT recarregando=%s" % gun.reloading)
		"weapon0":
			if p.inv.hand != 0:
				gun.equip(0)
		"nade:granada", "nade:fumaca", "nade:atordoante":
			gun.equip_throw(a.substr(5))
			p.pitch = -0.28 if a == "nade:atordoante" else -0.22
			print("CT granada na mão: ", gun.throw_key)
		"trigger_on":
			gun.trigger = true
		"trigger_off":
			gun.trigger = false
			# acompanha onde a granada foi parar
			await get_tree().create_timer(0.3).timeout
			for n in get_tree().current_scene.get_children():
				if n is RigidBody3D:
					print("CT granada voando em ", (n as Node3D).global_position, " dist ", (n as Node3D).global_position.distance_to(p.global_position))
		"heal:bandagem", "heal:socorros", "heal:energetico":
			p.hp = 42.0
			p.use_item(a.substr(5))
			print("CT usando ", p.using, " vida ", p.hp)
		"bag_open":
			hud.combat._open_bag(true)
		"bag_close":
			hud.combat._open_bag(false)
		"pistol":
			gun.equip(2)
		"scope4":
			gun.equip(0)
			var w2: Dictionary = p.inv.slots[0]
			w2.att["scope"] = "luneta4"
			gun.refresh()
			p.pitch = -0.02
		"prone":
			p.toggle_prone()
		"touch_test":
			# dedo 0 no analógico, dedo 1 no botão de atirar: tem que atirar andando
			if p.inv.hand != 0:
				gun.equip(0)
			await get_tree().create_timer(0.5).timeout
			gun.cd = 0.0
			var c: Vector2 = hud.combat.b_fire.get_global_rect().get_center()
			_touch(0, Vector2(230, 560), true)
			_drag(0, Vector2(230, 520))
			var mag0 := int(p.inv.weapon().get("mag", -1))
			_touch(1, c, true)
			await get_tree().create_timer(0.4).timeout
			print("CT dois dedos: andando=%s gatilho=%s balas %d -> %d" % [p.move_in, gun.trigger, mag0, int(p.inv.weapon().get("mag", -1))])
			_touch(1, c, false)
			_touch(0, Vector2(230, 520), false)
			await get_tree().process_frame
			print("CT soltou: gatilho=%s andando=%s" % [gun.trigger, p.move_in])
			# toque no lugar da pistola troca de arma
			var s2: Vector2 = (hud.combat.slots[2] as Control).get_global_rect().get_center()
			_touch(2, s2, true)
			_touch(2, s2, false)
			await get_tree().process_frame
			print("CT toque no lugar 3: mão=%d" % p.inv.hand)
			# toque no botão da mochila abre; no X fecha
			var bb: Vector2 = hud.combat.b_bag.get_global_rect().get_center()
			_touch(0, bb, true)
			_touch(0, bb, false)
			await get_tree().process_frame
			var open1: bool = hud.combat.bag_panel.visible
			var xb: Vector2 = hud.combat.bag_close.get_global_rect().get_center()
			_touch(0, xb, true)
			_touch(0, xb, false)
			await get_tree().process_frame
			print("CT mochila abriu=%s fechou=%s" % [open1, not hud.combat.bag_panel.visible])
			# soltar pela mochila: abre, toca na bandagem (seleciona) e no botão de soltar
			hud.combat._open_bag(true)
			await get_tree().process_frame
			await get_tree().process_frame
			var b0: int = p.inv.count("bandagem")
			var row: Control = null
			for rw in hud.combat.bag_list.get_children():
				if (rw.get_child(1) as Label).text.begins_with("Bandagem"):
					row = rw
			if row:
				var rc: Vector2 = row.get_global_rect().get_center()
				_touch(0, rc, true)
				_touch(0, rc, false)
				await get_tree().process_frame
				await get_tree().process_frame
				var db: Control = null
				for rw in hud.combat.bag_list.get_children():
					for sub in rw.get_children():
						if sub is Button:
							db = sub
				if db:
					var dc: Vector2 = db.get_global_rect().get_center()
					_touch(0, dc, true)
					_touch(0, dc, false)
					await get_tree().process_frame
					await get_tree().process_frame
			_shot("18_mochila_chao")
			print("CT soltar bandagem pela mochila: %d -> %d (chão perto: %d)" % [b0, p.inv.count("bandagem"), loot.nearby(p.global_position, 3.0).size()])
			hud.combat._open_bag(false)
		"fim":
			print("CT fim ", _inv())
			get_tree().quit()
