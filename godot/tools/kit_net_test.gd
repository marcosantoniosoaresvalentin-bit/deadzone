## teste (só no computador): PRIMEIRO SOCORROS visto pelo parceiro (Contra Squad online, 2 jogos na mesma equipe).
##   godot res://scenes/Match.tscn -- --perfil=a --contra --csmi=IDA,IDB,semente,0 --knt=a --kntdir=pasta/ --broker=ws://127.0.0.1:8885
## "a" perde vida e usa o kit 2 vezes (em pé e deitado); "b" (com tela) fica perto e fotografa o boneco de "a"
## (frente, frente-esquerda e lado) e grava o que chega: o progresso ("sk"), a bolsa, a gaze e a mão da arma.
extends Node
var who := ""
var dir := ""
var main
var other := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--knt="):
			who = a.substr(6)
		if a.begins_with("--kntdir="):
			dir = a.substr(9)
	main = get_parent()
	for id in main.minfo.get("m", []):
		if String(id) != String(Game.profile.id):
			other = String(id)
	if who == "a":
		_a()
	else:
		_b()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ate(f: Callable, lim: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < lim * 1000.0:
		if f.call():
			return true
		await get_tree().process_frame
	return false

func _tp(p, at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.tp_n += 1                  # mudança de lugar de propósito (a vigia dos outros não conta como trapaça)

## ninguém luta: todos os bots parados ("cegos")
func _calma() -> void:
	var B = main.bots
	if B == null:
		return
	for b in B.list:
		if not b.dead:
			b.blind = 1.0

# ---------------- a: usa o kit ----------------
func _a() -> void:
	var p = main.player
	await _ate(func(): return main.get("contra") != null and main.mnet != null and main.mnet.peers.has(other), 90.0)
	p.immortal = true
	await _wait(6.0)
	for i in 2:
		await _ate(func(): return int(p.air) == 0 and p.is_on_floor() and p.using == "", 30.0)
		_calma()
		if i == 1:
			p.stance = DZPlayer.Stance.PRONE          # o 2º uso deitado (a bolsa no chão)
			await _wait(2.0)
		p.hurt(60.0, false, false, true)
		p.inv.add("socorros", 1)
		p.use_item("socorros")
		print("KNT a USOU %d using=%s hp=%.0f" % [i, p.using, p.hp])
		await _ate(func(): return p.using == "", 12.0)
		print("KNT a FIM %d hp=%.0f" % [i, p.hp])
		await _wait(4.0)
	print("KNT a SAI")
	await _wait(10.0)
	get_tree().quit()

# ---------------- b: olha o boneco de a ----------------
func _shot(path: String) -> void:
	var hud = main.get("hud")
	if hud:
		hud.visible = false
	for k in 2:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)
	if hud:
		hud.visible = true

func _b() -> void:
	var p = main.player
	await _ate(func(): return main.get("contra") != null and main.mnet != null and main.mnet.peers.has(other), 90.0)
	p.immortal = true
	var cam := Camera3D.new()
	main.add_child(cam)
	var mn = main.mnet
	var marcas := [0.06, 0.13, 0.22, 0.3, 0.37, 0.41, 0.46, 0.55, 0.68, 0.8, 0.88, 0.96]
	var usos := 0
	var feitas := {}
	var era := false
	var quadros_on := 0
	var quadros_bolsa := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 150000 and usos < 2:
		await get_tree().process_frame
		_calma()
		var e: Dictionary = mn.peers.get(other, {})
		if e.is_empty() or not e.has("model"):
			continue
		var md: Node3D = e.model
		if not is_instance_valid(md):
			continue
		var fwd := Vector3(sin(md.global_rotation.y), 0, cos(md.global_rotation.y))
		var rt := fwd.cross(Vector3.UP).normalized()
		# fica perto de a (4 m atrás dele): o boneco dele com tudo
		if p.global_position.distance_to(md.global_position) > 6.0:
			_tp(p, md.global_position - fwd * 4.0 + Vector3.UP * 0.3)
		var sk := int(e.get("sk", -1))
		var on := sk >= 0
		if on and not era:
			print("KNT b COMECOU uso %d sk=%d" % [usos, sk])
			feitas = {}
		if era and not on:
			var N0: Dictionary = e.get("kit", {})
			print("KNT b ACABOU uso %d quadros_on=%d com_bolsa=%d bolsa_depois=%s" % [usos, quadros_on, quadros_bolsa,
				str((N0.bag as Node3D).visible) if not N0.is_empty() else "sem kit"])
			usos += 1
			quadros_on = 0
			quadros_bolsa = 0
		era = on
		# a câmera só aponta para o boneco durante o uso (antes: a do jogo)
		if not on:
			if cam.current:
				p.cam.make_current()
			continue
		var N: Dictionary = e.get("kit", {})
		quadros_on += 1
		if not N.is_empty() and (N.bag as Node3D).visible:
			quadros_bolsa += 1
		var u := clampf(sk / 1000.0 + float(Time.get_ticks_msec() - int(e.get("sk_t", 0))) / 6000.0, 0.0, 1.0)
		var c := md.global_position + Vector3.UP * 1.12 + fwd * 0.25
		if usos == 1:
			c = md.global_position + Vector3.UP * 0.2 + fwd * 0.75      # deitado: a bolsa no chão na frente do rosto
		if not cam.current:
			cam.global_position = c + fwd * 1.3 + rt * 0.25 + Vector3.UP * 0.35
			cam.look_at(c, Vector3.UP)
			cam.make_current()
		for m in marcas:
			if u >= float(m) and not feitas.has(m):
				feitas[m] = true
				var h = e.get("hold")
				var gz_on := false
				var bag_on := false
				if not N.is_empty():
					gz_on = (N.gauze as Node3D).visible
					bag_on = (N.bag as Node3D).visible
				print("KNT b FOTO uso=%d u=%.2f sk=%d bolsa=%s gaze=%s mao_arma=%s amount=%.2f band=%s" % [usos, u, sk, str(bag_on), str(gz_on),
					str((e.hand as Node3D).visible) if e.get("hand") is Node3D else "-", float(h.amount) if h else -1.0, str(h.band) if h else "-"])
				var tag := "%d_%03d" % [usos, int(round(float(m) * 100))]
				var views := ["f", "e"] if usos == 0 else ["f", "l"]
				for v in views:
					if v == "f":
						cam.fov = 40.0
						cam.global_position = c + fwd * 1.3 + rt * 0.25 + Vector3.UP * 0.35
					elif v == "e":
						cam.fov = 32.0
						cam.global_position = c + fwd * 0.8 - rt * 0.35 + Vector3.UP * 0.35
					else:
						cam.fov = 40.0
						cam.global_position = c - rt * 1.2 + fwd * 0.35 + Vector3.UP * 0.3
					cam.look_at(c, Vector3.UP)
					await _shot("%skit_%s_%s.png" % [dir, tag, v])
				break
	print("KNT b SAI usos=%d" % usos)
	get_tree().quit()
