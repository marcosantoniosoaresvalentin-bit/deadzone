## teste dos veículos (só no computador):
## godot res://scenes/Match.tscn -- --spawn=x,z --vehteste=buggy|heli|corda|boom --actshot=prefixo
extends Node
var main
var t := 0.0
var step := 0
var mode := "buggy"
var seq := []
var v = null
var _log := 0.0

func _ready() -> void:
	main = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vehteste="):
			mode = a.substr(11)
	match mode:
		"buggy":
			seq = [[1.5, "perto_buggy"], [2.0, "shot:b0_perto"], [2.2, "act"], [3.0, "perto_cam"], [3.2, "shot:b1a_motorista"], [3.25, "perto_cam2"], [3.4, "shot:b1b_motorista"], [3.45, "cam_volta"], [3.5, "gas"], [6.0, "shot:b2_andando"],
				[6.0, "dir"], [7.5, "shot:b3_virando"], [8.5, "solta_dir"], [9.0, "nada"], [9.2, "freio"], [11.0, "solta"], [11.2, "re"], [13.0, "shot:b4_re"], [13.2, "solta"],
				[14.0, "sair"], [15.0, "shot:b5_fora"], [15.5, "fim"]]
		"heli":
			seq = [[1.5, "perto_heli"], [2.0, "shot:h0_perto"], [2.2, "act"], [3.0, "perto_cam"], [3.2, "shot:h1a_piloto"], [3.3, "cam_volta"], [4.0, "shot:h1_ligando"], [9.5, "shot:h2_rotor"], [9.6, "sobe"], [13.0, "shot:h3_subindo"],
				[13.5, "frente"], [18.0, "shot:h4_voando"], [18.1, "solta_tudo"], [19.0, "sair"], [21.0, "shot:h5_salto"], [21.1, "olha_heli"], [23.5, "log_heli"], [24.5, "shot:h6_queda"], [25.5, "log_heli"], [26.5, "shot:h7_queda"], [27.5, "log_heli"], [28.5, "shot:h8_queda"], [29.0, "fim"]]
		"corda":
			seq = [[1.5, "perto_corda"], [2.0, "shot:c0_saguao"], [2.2, "act"], [5.0, "shot:c1_subindo"], [12.0, "shot:c2_subindo"], [33.0, "shot:c3_topo"],
				[33.5, "perto_heli2"], [34.0, "shot:c4_heliponto"], [34.5, "fim"]]
		"lista":
			seq = [[6.0, "lista"], [6.1, "fim"]]
		"roda":
			seq = [[1.5, "perto_buggy"], [2.2, "act"], [3.5, "gas"], [4.0, "cam_roda"], [5.0, "shot:w0"], [5.05, "shot:w1"], [5.1, "shot:w2"], [5.6, "dir"], [6.2, "shot:w3"], [6.25, "shot:w4"], [6.5, "fim"]]
		"boom":
			seq = [[1.5, "perto_buggy"], [2.5, "shot:x0_antes"], [2.6, "explode"], [2.75, "shot:x1_explosao"], [3.2, "shot:x2_fogo"], [7.0, "shot:x3_carcaca"], [7.5, "fim"]]

func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")

func _process(dt: float) -> void:
	var p = main.player
	var V = main.vehicles
	if p == null or V == null:
		return
	t += dt
	p.immortal = true
	_log -= dt
	if _log <= 0.0:
		_log = 0.5
		var pv = p.veh
		if pv != null:
			if pv.KIND == "buggy":
				print("VT %.1fs v=%.1f km/h fwd=%.1f marcha=%d rpm=%.2f giro_roda=%.2f esterco=%.2f anim=%s" % [t, pv.speed() * 3.6, pv.fwd_speed(), pv._gear, pv._rpm, (pv._wheels[0] as VehicleWheel3D).get_rpm(), pv.steering, p._cur_anim])
			else:
				print("VT %.1fs rotor=%.2f h=%.1f y=%.1f v=%.1f km/h anim=%s" % [t, pv.rpm, pv.height(), pv.global_position.y, pv.speed() * 3.6, p._cur_anim])
		elif not p.rope.is_empty():
			print("VT %.1fs corda y=%.1f anim=%s" % [t, p.global_position.y, p._cur_anim])
		else:
			print("VT %.1fs a pé pos=%s ar=%d anim=%s botao=%s" % [t, p.global_position, int(p.air), p._cur_anim, V.near != null or not V.near_rope.is_empty()])
	if has_meta("camroda") and p.veh:
		var crr: Camera3D = get_meta("camroda")
		var vt: Transform3D = p.veh.global_transform
		crr.global_transform = Transform3D(Basis(), vt * Vector3(3.2, 0.9, 2.6)).looking_at(vt * Vector3(1.1, 0.4, 1.3))
	if has_meta("cam"):
		var hc: Camera3D = get_meta("cam")
		var hp3: Vector3 = V.heli.global_position
		hc.global_transform = Transform3D(Basis(), hp3 + Vector3(30, 14, 30)).looking_at(hp3 + Vector3(0, 2, 0))
	while step < seq.size() and t >= seq[step][0]:
		var a: String = seq[step][1]
		step += 1
		if a.begins_with("shot:"):
			_shot(a.substr(5))
			continue
		match a:
			"perto_buggy":
				v = V.list[0]
				var e: Vector3 = v.global_transform * Vector3(2.4, 0.3, -0.6)
				p.global_position = e
				p.yaw = v.rotation.y + PI * 0.5 + 0.6
			"perto_heli":
				v = V.heli
				p.global_position = v.global_transform * Vector3(-3.5, 0.2, 2.5)
				p.yaw = v.rotation.y - PI * 0.5 + 0.5
				p.pitch = -0.15
			"perto_heli2":
				print("VT perto do heli? ", V.near)
			"perto_corda":
				var r: Dictionary = V.ropes[0]
				p.global_position = (r.a as Vector3) + Vector3(0, 0.1, float(r.sg) * 1.2)
				p.yaw = 0.0
			"act":
				V.act()
				print("VT entrou: veh=%s corda=%s" % [p.veh, not p.rope.is_empty()])
			"gas":
				p.veh.gas = 1.0
			"dir":
				main.hud.drive._r = 1.0
			"solta_dir":
				main.hud.drive._r = 0.0
			"nada":
				p.veh.gas = 0.0
			"freio":
				p.veh.brk = 1.0
			"re":
				p.veh.rev = 1.0
			"solta":
				p.veh.brk = 0.0
				p.veh.rev = 0.0
				p.veh.gas = 0.0
			"sobe":
				p.veh.up_in = 1.0
			"frente":
				p.veh.up_in = 0.0
				p.move_in = Vector2(0.2, 1.0)
			"solta_tudo":
				p.move_in = Vector2.ZERO
				p.veh.up_in = 0.0
			"sair":
				print("VT pode sair: ", p.veh.can_exit() if p.veh else "-")
				V.get_out()
				print("VT saiu: veh=%s ar=%d pos=%s" % [p.veh, int(p.air), p.global_position])
			"explode":
				v.damage(9999.0)
			"perto_cam":
				var c := Camera3D.new()
				c.fov = 50.0
				main.add_child(c)
				var vv = p.veh if p.veh else v
				if vv.KIND == "heli":
					c.global_transform = Transform3D(Basis(), vv.global_transform * Vector3(-3.4, 2.4, 6.2)).looking_at(vv.global_transform * Vector3(-0.4, 1.5, 3.6))
				else:
					c.global_transform = Transform3D(Basis(), vv.global_transform * Vector3(2.6, 1.9, 1.6)).looking_at(vv.global_transform * Vector3(0.3, 0.8, -0.5))
				c.make_current()
			"perto_cam2":
				var c2 := get_viewport().get_camera_3d()
				var vv2 = p.veh if p.veh else v
				c2.global_transform = Transform3D(Basis(), vv2.global_transform * Vector3(-1.6, 2.2, 2.6)).looking_at(vv2.global_transform * Vector3(0.4, 0.8, -0.4))
			"cam_volta":
				p.cam.make_current()
			"cam_roda":
				var cr := Camera3D.new()
				cr.fov = 45.0
				main.add_child(cr)
				cr.make_current()
				set_meta("camroda", cr)
			"olha_heli":
				var c3 := Camera3D.new()
				c3.fov = 55.0
				main.add_child(c3)
				c3.make_current()
				set_meta("cam", c3)
			"log_heli":
				print("VT heli caindo: y=%.1f h=%.1f morto=%s hp=%.0f" % [V.heli.global_position.y, V.heli.height(), V.heli.dead, V.heli.hp])
			"lista":
				for i in V.list.size():
					var b = V.list[i]
					var sp: Array = V.BUGGY[i] if i < V.BUGGY.size() else [0, 0, 0]
					print("VT veiculo %d %s pos=%s em_pe=%.2f vel=%.2f deslocou=%.1f m" % [i, b.KIND, (b.global_position as Vector3).snapped(Vector3.ONE * 0.1), b.global_transform.basis.y.y, b.speed(), Vector2(b.global_position.x - float(sp[0]), b.global_position.z - float(sp[1])).length() if b.KIND == "buggy" else 0.0])
			"fim":
				get_tree().quit()
