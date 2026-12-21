## teste (só no computador): VOLTAR PARA A PARTIDA. Dois jogos na mesma partida online (broker local):
##  - "a" roda os bots e fica na partida o tempo todo;
##  - "b" anda até o lugar combinado, fica com armas, itens e vida 63, espera a partida ser guardada no disco e o
##    jogo fecha (--vttsai=bye: fecha normal, manda o "bye"; senão morre na hora, como o celular que perdeu a rede);
##  - enquanto "b" está fora, "a" pega 3 itens do chão, larga uma bandagem, cria uma caixa e muda um carro de lugar;
##  - "b2" (o mesmo jogador abrindo o jogo de novo com --volta) tem que voltar no mesmo lugar, com o que tinha, e
##    receber de "a" o loot, a caixa e o carro como estão agora; "a" tem que ver "b" de novo.
## O que "a" fez vai num arquivo (--vttdir=) para "b2" conferir.
extends Node
const PV = preload("res://scripts/partida_viva.gd")
var who := ""
var dir := ""
var sai := ""
var main
var other := ""
var spot := Vector3.ZERO

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vtt="):
			who = a.substr(6)
		if a.begins_with("--vttdir="):
			dir = a.substr(9)
		if a.begins_with("--vttsai="):
			sai = a.substr(9)
	main = get_parent()
	for id in main.minfo.get("m", []):
		if String(id) != String(Game.profile.id):
			other = String(id)
	await _wait(0.5)
	var v0 = main.vehicles.list[0]
	spot = v0.global_transform * Vector3(0.0, 0.0, 7.0)      # perto do primeiro carro (os dois jogos sabem onde fica)
	spot.y = main.world.ground(spot.x, spot.z) + 0.1
	if who == "b2":
		await _b2()
	elif who == "a":
		await _a()
	else:
		await _b()
	get_tree().quit()

# ---------------- quem fica na partida ----------------
func _a() -> void:
	await _wait(6.0)
	var p = main.player
	p.immortal = true
	_no_chao(spot + Vector3(3.0, 0.0, 0.0))
	print("VT a esperando b (%s)" % other)
	if not await _ate(_par_vivo, 200.0):
		print("VT a b não apareceu")
		return
	print("VT a b chegou")
	# espera o b estar no chão com vida 63 (pronto) e depois sumir por 3 s (o jogo dele fechou)
	if not await _ate(_b_pronto, 200.0):
		print("VT a b não ficou pronto")
		return
	print("VT a b pronto no chão")
	if not await _ate(func(): return _par() != null and Time.get_ticks_msec() - int(_par().last) > 3000, 200.0):
		print("VT a b não saiu")
		return
	var t_sumiu := Time.get_ticks_msec()
	print("VT a b sumiu: gone=%s" % main.mnet._gone.has(other))
	await _wait(1.0)
	# mexe na partida enquanto b está fora
	var L = main.loot
	var perto := []
	for id in L.items:
		var it: Dictionary = L.items[id]
		if int(id) < int(main.mnet.seed_n) and not it.has("box") and (it.pos as Vector3).distance_to(spot) < 60.0:
			perto.append([(it.pos as Vector3).distance_to(spot), int(id)])
	perto.sort()
	var levados := []
	for i in mini(3, perto.size()):
		levados.append(perto[i][1])
		L.remove(perto[i][1])
	var solto: int = L.add("bandagem", 3, spot + Vector3(-6.0, 0.05, 7.0))   # longe dos dois (a coleta automática pega a 2,2 m)
	var bid: int = main.boxes.spawn("Caixa do Teste", spot + Vector3(-3.0, 0.0, -2.0), [{"key": "bandagem", "n": 2}, {"key": "energetico", "n": 1}])
	var V = main.vehicles
	var vi := 1 if V.list.size() > 1 else 0
	var car = V.list[vi]
	var cp := spot + Vector3(9.0, 0.0, 5.0)
	cp.y = main.world.ground(cp.x, cp.z) + 1.0
	car.global_position = cp
	if car is RigidBody3D:
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
	await _wait(3.0)
	var cf: Vector3 = car.global_position
	var fez := {"lt": levados, "solto": solto, "caixa": bid, "veic": vi, "vpos": [cf.x, cf.y, cf.z]}
	var f := FileAccess.open(dir + "a_fez.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(fez))
	f.close()
	print("VT a fez: %s" % JSON.stringify(fez))
	# espera b voltar (no chão, onde estava)
	if not await _ate(_b_pronto, 240.0):
		print("VT a RESULTADO b NÃO voltou")
		return
	print("VT a b voltou depois de %.1f s: gone=%s" % [(Time.get_ticks_msec() - t_sumiu) / 1000.0, main.mnet._gone.has(other)])
	for i in 20:
		await _wait(2.0)
		var e = _par()
		if e == null:
			print("VT a vê b: sem par")
			continue
		var md = e.get("model")
		print("VT a vê b t=%d: pos=%s morto=%s caido=%s hp=%.0f ar=%d visivel=%s gone=%s" % [i * 2 + 2, e.tpos, e.dead, e.downed, float(e.hp), int(e.air),
			md != null and is_instance_valid(md) and md.visible, main.mnet._gone.has(other)])
	print("VT a RESULTADO b voltou e aparece=%s" % _par_vivo())

# ---------------- quem fecha o jogo ----------------
func _b() -> void:
	await _wait(6.0)
	var p = main.player
	if main.drop:
		main.drop.left()
	p.drop = null
	_no_chao(spot + Vector3(-1.5, 0.0, 0.0))
	p.yaw = 0.7
	var inv = p.inv
	inv.slots[0] = {"id": "rifle_assault_west", "mag": 17, "att": {"scope": "holo"}}
	inv.slots[2] = {"id": "pistol_full_west", "mag": 9, "att": {}}
	inv.add("ammo:a556", 90)
	inv.add("ammo:a9", 30)
	inv.add("bandagem", 4)
	inv.add("energetico", 1)
	inv.helmet = "capacete2"
	inv.helmet_hp = 111.0
	inv.vest = "colete1"
	inv.vest_hp = 150.0
	inv.bag = 2
	main.gun.equip(0)
	p.hp = 63.0
	print("VT b esperando a (%s)" % other)
	if not await _ate(_par_vivo, 200.0):
		print("VT b a não apareceu")
		return
	await _wait(5.0)
	_no_chao(spot + Vector3(-1.5, 0.0, 0.0))
	p.hp = 63.0
	await _wait(2.5)                          # a partida é guardada a cada 2 s
	var d := PV.ler()
	print("VT b salvo: tem=%s aviao=%s p=%s hp=%s kit=%s" % [not d.is_empty(), d.get("aviao"), d.get("p"), d.get("hp"), JSON.stringify(d.get("kit", {}))])
	print("VT b antes: pos=%s yaw=%.2f" % [p.global_position, p.yaw])
	_shot("vt_b_antes")
	await _wait(0.3)
	if sai == "bye":
		print("VT b fechando normal (bye)")
		return
	print("VT b morrendo na hora (sem bye)")
	OS.kill(OS.get_process_id())

# ---------------- o mesmo jogador abrindo de novo ----------------
func _b2() -> void:
	var p = main.player
	var vt: Dictionary = main.volta
	print("VT b2 começou: volta=%s pos=%s air=%d hp=%.0f mao=%d armas=%s" % [not vt.is_empty(), p.global_position, int(p.air), float(p.hp), int(p.inv.hand), str(p.inv.slots)])
	var t0 := Time.get_ticks_msec()
	var ok: bool = await _ate(func(): return main.mnet._vb_ok and not main.mnet._vq, 60.0)
	print("VT b2 sincronizou=%s em %.1f s (vb_ok=%s vq=%s em_volta=%s host=%s)" % [ok, (Time.get_ticks_msec() - t0) / 1000.0,
		main.mnet._vb_ok, main.mnet._vq, main.mnet.em_volta, main.mnet.is_host])
	await _wait(1.0)
	var fez = JSON.parse_string(FileAccess.get_file_as_string(dir + "a_fez.json")) if FileAccess.file_exists(dir + "a_fez.json") else null
	var res := []
	if fez is Dictionary:
		var L = main.loot
		var lt_ok := true
		for id in fez.lt:
			if L.items.has(int(id)):
				lt_ok = false
		res.append("loot pego por a sumiu=%s" % lt_ok)
		var s: int = int(fez.solto)
		res.append("bandagem largada por a aparece=%s" % (L.items.has(s) and String(L.items[s].key) == "bandagem" and int(L.items[s].n) == 3))
		var bid := int(fez.caixa)
		var bx = main.boxes.boxes.get(bid)
		res.append("caixa de a aparece=%s itens=%d" % [bx != null, (bx.ids as Array).size() if bx is Dictionary else -1])
		var car = main.vehicles.list[int(fez.veic)]
		var vp := Vector3(float(fez.vpos[0]), float(fez.vpos[1]), float(fez.vpos[2]))
		res.append("carro no lugar novo=%s (dist %.1f m)" % [car.global_position.distance_to(vp) < 3.0, car.global_position.distance_to(vp)])
	else:
		res.append("sem a_fez.json")
	var w0 = p.inv.slots[0]
	res.append("vida=%.0f capacete=%s(%.0f) colete=%s(%.0f) mochila=%d bandagens=%d municao556=%d arma0=%s pente=%d mira=%s mao=%d" % [float(p.hp),
		p.inv.helmet, float(p.inv.helmet_hp), p.inv.vest, float(p.inv.vest_hp), int(p.inv.bag), p.inv.count("bandagem"), p.inv.count("ammo:a556"),
		String(w0.id) if w0 is Dictionary else "-", int(w0.mag) if w0 is Dictionary else -1, str((w0.att as Dictionary).get("scope", "")) if w0 is Dictionary else "-",
		int(p.inv.hand)])
	res.append("pos=%s air=%d no_aviao=%s" % [p.global_position, int(p.air), main.drop.player_in if main.drop else false])
	res.append("vê a=%s" % _par_vivo())
	for r in res:
		print("VT b2 RESULTADO " + r)
	_shot("vt_b2_voltou")
	await _wait(10.0)
	print("VT b2 fim: pos=%s hp=%.0f" % [p.global_position, float(p.hp)])

# ---------------- ajudas ----------------
func _no_chao(q: Vector3) -> void:
	var p = main.player
	p.air = DZPlayer.Air.NONE
	p.col.disabled = false
	p.model.visible = true
	p.velocity = Vector3.ZERO
	p.arm.spring_length = 3.4
	p.cam_h = 1.65
	p.global_position = Vector3(q.x, main.world.ground(q.x, q.z) + 0.1, q.z)

func _par():
	var n = main.get("mnet")
	if n == null or other == "":
		return null
	return n.peers.get(other, null)

func _b_pronto() -> bool:
	var e = _par()
	return _par_vivo() and int(e.air) == 0 and absf(float(e.hp) - 63.0) < 0.6

func _par_vivo() -> bool:
	var e = _par()
	return e != null and Time.get_ticks_msec() - int(e.last) < 1500 and not main.mnet._gone.has(other)

func _ate(f: Callable, tmax: float) -> bool:
	var t := 0.0
	while t < tmax:
		if f.call():
			return true
		await _wait(0.25)
		t += 0.25
	return false

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
