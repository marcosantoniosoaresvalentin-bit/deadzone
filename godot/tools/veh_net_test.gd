## teste: veículo na partida online (só no computador): A dirige, B entra de passageiro; depois A desce
## e B passa para o banco do motorista e dirige
extends Node
var who := ""
var main
var _log := 0.0
var _t := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vnt="):
			who = a.substr(6)
	main = get_parent()
	var V = main.vehicles
	var p = main.player
	await _wait(8.0)
	var v = V.list[0]
	p.immortal = true
	p.air = DZPlayer.Air.NONE
	p.global_position = v.global_transform * (Vector3(2.4, 0.3, -0.6) if who == "a" else Vector3(-2.4, 0.3, -0.6))
	p.yaw = v.rotation.y + PI * 0.5
	await _wait(2.5 if who == "b" else 1.0)
	p.global_position = v.global_transform * (Vector3(2.4, 0.3, -0.6) if who == "a" else Vector3(-2.4, 0.3, -0.6))
	p.velocity = Vector3.ZERO
	p.air = DZPlayer.Air.NONE
	_near()
	print("VN %s perto: motorista livre=%s passageiro livre=%d" % [who, V.near_drv, V.near_pas])
	V.act()
	print("VN %s entrou: veh=%s banco=%d" % [who, p.veh != null, p.veh_seat])
	if who == "a":
		await _wait(3.0)
		p.veh.gas = 1.0
		main.hud.drive._r = 0.4
		await _wait(4.0)
		_shot("vn_a_dirigindo")
		p.veh.gas = 0.0
		main.hud.drive._r = 0.0
		p.veh.brk = 1.0
		await _wait(3.0)
		p.veh.brk = 0.0
		print("VN a carro=%s" % v.global_position)
		V.get_out()
		print("VN a saiu, pos=%s" % p.global_position)
		await _wait(7.0)
		print("VN a vê carro=%s motorista remoto=%s" % [v.global_position, v.rdrv])
		_shot("vn_a_ve_b")
		await _wait(2.0)
	else:
		await _wait(5.5)
		print("VN b carro seguindo A=%s rdrv=%s pos=%s anim=%s" % [v.rdrv != "", v.rdrv, v.global_position, p._cur_anim])
		_shot("vn_b_passageiro")
		await _wait(4.0)
		print("VN b carro=%s rdrv='%s' pode trocar=%s" % [v.global_position, v.rdrv, V.can_swap()])
		V.swap_seat()
		print("VN b trocou: banco=%d motorista=%s" % [p.veh_seat, v.driver != null])
		if p.veh == null:
			get_tree().quit()
			return
		p.veh.gas = 1.0
		for i in 6:
			await _wait(0.5)
			print("VN b dirigindo: v=%.1f eng=%s st=%.2f ef=%.0f br=%.1f rdrv='%s' sleep=%s gas=%.1f drv=%s pos=%s" % [v.speed(), v.engine_on, v._start_t, v.engine_force, v.brake, v.rdrv, v.sleeping, v.gas, v.driver != null, v.global_position])
		p.veh.gas = 0.0
		p.veh.brk = 1.0
		await _wait(1.5)
		print("VN b carro=%s" % v.global_position)
		await _wait(1.0)
	get_tree().quit()

func _near() -> void:
	main.vehicles._t = 0.0
	main.vehicles._physics_process(0.016)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
