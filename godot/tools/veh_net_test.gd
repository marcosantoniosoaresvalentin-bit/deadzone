## teste: veículo na partida online (só no computador): A dirige, B entra de passageiro e o carro tem que andar
## na tela de B; depois A desce e B passa para o banco do motorista e dirige.
## Os dois jogos se esperam (cada um leva um tempo diferente para abrir o mapa).
extends Node
var who := ""
var main
var other := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vnt="):
			who = a.substr(6)
	main = get_parent()
	for id in main.minfo.get("m", []):
		if String(id) != String(Game.profile.id):
			other = String(id)
	var V = main.vehicles
	var p = main.player
	await _wait(6.0)
	p.immortal = true
	var v = V.list[0]
	_ao_lado(v)
	print("VN %s esperando o outro (%s)" % [who, other])
	if not await _ate(_par_vivo, 200.0):
		print("VN %s o outro não apareceu" % who)
		get_tree().quit()
		return
	print("VN %s o outro chegou" % who)
	if who == "a":
		_ao_lado(v)
		await _wait(1.0)
		_ao_lado(v)
		_near()
		print("VN a perto: motorista livre=%s passageiro livre=%d" % [V.near_drv, V.near_pas])
		V.act()
		print("VN a entrou: veh=%s banco=%d" % [p.veh != null, p.veh_seat])
		await _wait(2.0)
		_dbg()
		# espera B sentar de passageiro
		var ok: bool = await _ate(_b_passageiro, 60.0)
		print("VN a passageiro sentou=%s" % ok)
		await _wait(1.5)
		p.veh.gas = 1.0
		main.hud.drive._r = 0.4
		for i in 8:
			await _wait(0.5)
			print("VN a dirigindo t=%.1f carro=%s v=%.1f" % [0.5 * (i + 1), v.global_position, v.speed()])
		_shot("vn_a_dirigindo")
		p.veh.gas = 0.0
		main.hud.drive._r = 0.0
		p.veh.brk = 1.0
		await _wait(3.0)
		p.veh.brk = 0.0
		print("VN a carro=%s" % v.global_position)
		V.get_out()
		print("VN a saiu, pos=%s" % p.global_position)
		# agora quem dirige é o B: o carro tem que andar na tela de A (que está de fora, olhando)
		var c0: Vector3 = v.global_position
		var andou := 0.0
		var foto := false
		for i in 60:
			await _wait(0.5)
			andou = maxf(andou, v.global_position.distance_to(c0))
			if i % 4 == 0:
				print("VN a vê t=%.1f carro=%s motorista remoto='%s'" % [0.5 * (i + 1), v.global_position, v.rdrv])
			if not foto and andou > 8.0:
				foto = true
				_shot("vn_a_ve_b")
			if andou > 20.0 and String(v.rdrv) == "":
				break
		print("VN a RESULTADO carro andou %.1f m na tela de quem desceu" % andou)
		await _wait(1.0)
	else:
		# espera A sentar ao volante
		var ok: bool = await _ate(_a_motorista, 60.0)
		print("VN b motorista sentou=%s" % ok)
		await _wait(0.5)
		_ao_lado(v)
		await _wait(1.0)
		_ao_lado(v)
		_dbg()
		_near()
		V.near = v                               # o carro do A (pode ter uma moto do lado, mais perto)
		V.near_drv = V.seat_free(v, 0)
		V.near_pas = V.pas_free(v)
		print("VN b perto: motorista livre=%s passageiro livre=%d" % [V.near_drv, V.near_pas])
		V.act()
		print("VN b entrou: veh=%s banco=%d" % [p.veh != null, p.veh_seat])
		var p0: Vector3 = v.global_position
		var andou := 0.0
		for i in 16:
			await _wait(0.5)
			andou = maxf(andou, v.global_position.distance_to(p0))
			print("VN b passageiro t=%.1f rdrv=%s carro=%s eu=%s anim=%s minha=%d nt=%s frz=%s fis=%s dorme=%s lv=%s" % [0.5 * (i + 1), v.rdrv, v.global_position, p.global_position, p._cur_anim,
				V.list.find(p.veh), v._nt.get("p", "-"), v.freeze, v.is_physics_processing(), v.sleeping, v.linear_velocity])
			if i == 3:
				_shot("vn_b_passageiro")
		print("VN b RESULTADO carro andou %.1f m na tela do passageiro" % andou)
		# A desce: B troca para o volante
		await _ate(_a_desceu, 30.0)
		await _wait(1.0)
		print("VN b carro=%s rdrv='%s' pode trocar=%s" % [v.global_position, v.rdrv, V.can_swap()])
		V.swap_seat()
		print("VN b trocou: banco=%d motorista=%s" % [p.veh_seat, v.driver != null])
		if p.veh == null:
			get_tree().quit()
			return
		p.veh.gas = 1.0
		for i in 6:
			await _wait(0.5)
			print("VN b dirigindo: v=%.1f eng=%s rdrv='%s' drv=%s pos=%s" % [v.speed(), v.engine_on, v.rdrv, v.driver != null, v.global_position])
		p.veh.gas = 0.0
		p.veh.brk = 1.0
		await _wait(1.5)
		print("VN b carro=%s" % v.global_position)
		await _wait(4.0)
	print("VN %s fim" % who)
	get_tree().quit()

func _dbg() -> void:
	var e = _par()
	var now := Time.get_ticks_msec()
	if e == null:
		print("VN %s dbg: sem par" % who)
		return
	print("VN %s dbg: occ=%s par vh=%s vs=%s dead=%s idade=%d ms rdrv0='%s'" % [who, main.vehicles.occ, e.vh, e.vs, e.dead, now - int(e.last), main.vehicles.list[0].rdrv])

## o outro jogador (estado que chegou pela rede) ou null
func _par():
	var n = main.get("mnet")
	if n == null or other == "":
		return null
	return n.peers.get(other, null)

func _par_vivo() -> bool:
	var e = _par()
	return e != null and Time.get_ticks_msec() - int(e.last) < 1500

func _b_passageiro() -> bool:
	var e = _par()
	return e != null and int(e.vh) == 0 and int(e.vs) >= 1

func _a_motorista() -> bool:
	var e = _par()
	return e != null and int(e.vh) == 0 and int(e.vs) == 0

func _a_desceu() -> bool:
	var e = _par()
	return e != null and int(e.vh) < 0

func _ao_lado(v) -> void:
	var p = main.player
	p.air = DZPlayer.Air.NONE
	p.velocity = Vector3.ZERO
	p.global_position = v.global_transform * (Vector3(2.4, 0.3, -0.6) if who == "a" else Vector3(-2.4, 0.3, -0.6))
	p.yaw = v.rotation.y + PI * 0.5

## espera até a condição dar certo (ou o tempo acabar)
func _ate(f: Callable, tmax: float) -> bool:
	var t := 0.0
	while t < tmax:
		if f.call():
			return true
		await _wait(0.25)
		t += 0.25
	return false

func _near() -> void:
	main.vehicles._t = 0.0
	main.vehicles._physics_process(0.016)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
