## teste automático das portas (só no computador):
##   godot res://scenes/Match.tscn -- --spawn=x,z,giro --portas [--actshot=prefixo]
## abre pelo botão (toque), atravessa, fecha, confere que a porta fechada bloqueia, abre sozinha andando
## contra ela, quebra uma com tiro, outra com granada e outra com soco. "lado:" = foto de outro ângulo.
extends Node

var main
var p
var gun
var doors
var hud
var t := 0.0
var step := 0
var seq: Array = []
var A := -1          # porta do teste de abrir/fechar
var B := -1          # porta do tiro
var C := -1          # porta da granada
var D := -1          # porta do soco
var _cam: Camera3D

func _ready() -> void:
	main = get_parent()
	seq = [
		[0.5, "info"], [0.8, "frente_A"], [1.6, "shot:01_fechada"], [1.7, "botao"], [2.5, "shot:02_aberta"],
		[2.6, "lado:02b_aberta_lado"], [2.8, "anda"], [4.6, "para"], [4.7, "passou"], [4.9, "virar"], [5.2, "botao"],
		[6.0, "shot:03_fechou"], [6.2, "sem_auto"], [6.3, "anda"], [7.6, "para"], [7.7, "bloqueou"],
		[7.8, "com_auto"], [7.9, "anda"], [9.2, "para"], [9.3, "abriu_sozinha"],
		[9.6, "frente_B"], [10.4, "fuzil"], [11.4, "atira"], [11.7, "shot:04_tiros"], [12.6, "para_tiro"], [12.7, "relata_B"],
		[13.0, "atira"], [14.6, "para_tiro"], [14.7, "relata_B"], [14.75, "shot:05_quebrou"], [15.3, "shot:05b_tabuas"],
		[15.6, "frente_C"], [16.4, "granada"], [20.62, "shot:06_granada"], [20.9, "shot:06b_granada"], [21.6, "relata_C"], [22.2, "shot:06c_granada"],
		[22.5, "frente_D"], [23.3, "guarda"], [23.5, "soco"], [24.1, "soco"], [24.25, "lado:07_soco_lado"], [24.7, "soco"], [25.3, "soco"],
		[26.1, "relata_D"], [26.2, "shot:08_soco_quebrou"], [26.5, "longe"], [27.6, "shot:09_longe"], [27.8, "perto"], [28.8, "shot:09b_perto"], [29.2, "fim"],
	]

func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
			print("PT foto ", nm)

func _side(nm: String) -> void:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 50.0
		main.add_child(_cam)
	var m: Node3D = p.model
	var fwd := Vector3(sin(m.rotation.y), 0, cos(m.rotation.y))
	var rt := fwd.cross(Vector3.UP).normalized()
	var c: Vector3 = p.global_position + Vector3(0, 1.1, 0)
	_cam.global_position = c - fwd * 1.2 + rt * 2.6 + Vector3(0, 0.5, 0)
	_cam.look_at(c + fwd * 1.0, Vector3.UP)
	var hv: bool = hud.visible
	hud.visible = false
	_cam.make_current()
	await get_tree().process_frame
	await get_tree().process_frame
	_shot(nm)
	p.cam.make_current()
	hud.visible = hv

func _touch(i: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = pos
	e.pressed = down
	Input.parse_input_event(e)

## fica de frente para a porta, a "dist" metros do lado "side" da parede
func _stand(id: int, side: float, dist: float) -> void:
	var q: Vector3 = doors.cen[id]
	var nrm := Vector3(0, 0, 1) if doors.ax[id] == 0 else Vector3(1, 0, 0)
	var pos := q + nrm * side * dist
	p.global_position = pos + Vector3(0, 0.05, 0)
	p.velocity = Vector3.ZERO
	var d := q - pos
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = -0.08
	p.model.rotation.y = atan2(d.x, d.z)

## lado da parede onde dá para ficar (o mais livre: raio até 2 m)
func _free_side(id: int) -> float:
	var q: Vector3 = doors.cen[id] + Vector3(0, 1.0, 0)
	var nrm := Vector3(0, 0, 1) if doors.ax[id] == 0 else Vector3(1, 0, 0)
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var best := 1.0
	var bd := -1.0
	for s in [1.0, -1.0]:
		var qr := PhysicsRayQueryParameters3D.create(q + nrm * s * 0.25, q + nrm * s * 2.2)
		qr.exclude = [p.get_rid()]
		var h := space.intersect_ray(qr)
		var d: float = 2.2 if h.is_empty() else (h.position as Vector3).distance_to(q)
		if d > bd:
			bd = d
			best = s
	return best

func _pick_doors() -> void:
	# portas do térreo perto de onde nasceu, de largura 1,2 (entrada) e 1,0
	var pos: Vector3 = p.global_position
	var L := []
	for id in doors.n:
		var q: Vector3 = doors.cen[id]
		if absf(q.y - pos.y) < 1.0 and Vector2(q.x - pos.x, q.z - pos.z).length() < 60.0:
			L.append([Vector2(q.x - pos.x, q.z - pos.z).length(), id])
	L.sort_custom(func(a, b): return a[0] < b[0])
	var ids := []
	for e in L:
		ids.append(e[1])
	A = ids[0]
	B = ids[1] if ids.size() > 1 else A
	C = ids[2] if ids.size() > 2 else A
	D = ids[3] if ids.size() > 3 else A

func _process(dt: float) -> void:
	if p == null:
		p = main.player
		gun = main.gun
		doors = main.doors
		return
	if hud == null:
		hud = main.hud
	if t == 0.0 and not p.is_on_floor():
		return
	t += dt
	while step < seq.size() and t >= seq[step][0]:
		var a: String = seq[step][1]
		step += 1
		_do(a)

func _state(id: int) -> String:
	return "porta %d aberta=%s ang=%.2f vida=%.0f quebrada=%d colisao=%s" % [id, doors.is_open(id), doors.ang[id], doors.hp[id], doors.broken[id],
		("desligada" if (doors.shapes[id] == null or doors.shapes[id].disabled) else "ligada")]

func _do(a: String) -> void:
	if a.begins_with("shot:"):
		_shot(a.substr(5))
		return
	if a.begins_with("lado:"):
		_side(a.substr(5))
		return
	print("PT %5.2fs >>> %s" % [t, a])
	match a:
		"info":
			print("PT portas=%d com colisão achada=%d de dentro desenhadas=%d preparo=%d ms" % [doors.n, doors.registered, doors.shown.size(), doors.setup_ms])
			_pick_doors()
			print("PT A=%d B=%d C=%d D=%d" % [A, B, C, D])
		"frente_A":
			_stand(A, _free_side(A), 1.7)
		"botao":
			var c: Vector2 = hud.combat.b_door.get_global_rect().get_center()
			print("PT botão da porta visível=%s perto=%d" % [hud.combat.b_door.visible, doors.near_id])
			_touch(1, c, true)
			_touch(1, c, false)
			await get_tree().process_frame
			print("PT ", _state(A))
		"anda":
			p.move_in = Vector2(0, 0.7)
		"para":
			p.move_in = Vector2.ZERO
		"passou":
			var q: Vector3 = doors.cen[A]
			var nrm := Vector3(0, 0, 1) if doors.ax[A] == 0 else Vector3(1, 0, 0)
			print("PT lado da parede: antes=%.0f agora=%.2f  %s" % [_free_side(A), (p.global_position - q).dot(nrm), _state(A)])
		"virar":
			var q2: Vector3 = doors.cen[A]
			var d: Vector3 = q2 - p.global_position
			p.yaw = atan2(-d.x, -d.z)
			p.model.rotation.y = atan2(d.x, d.z)
		"sem_auto":
			doors.auto = false
			print("PT ", _state(A))
		"bloqueou":
			var q3: Vector3 = doors.cen[A]
			var nrm3 := Vector3(0, 0, 1) if doors.ax[A] == 0 else Vector3(1, 0, 0)
			print("PT porta fechada segurou? distância da parede=%.2f  %s" % [absf((p.global_position - q3).dot(nrm3)), _state(A)])
		"com_auto":
			doors.auto = true
		"abriu_sozinha":
			print("PT abriu sozinha andando contra ela: ", _state(A))
		"frente_B":
			_stand(B, _free_side(B), 4.0)
		"fuzil":
			p.inv.slots[0] = {"id": "rifle_assault_west", "mag": 30, "att": {}}
			p.inv.ammo["a556"] = 120
			p.inv.cofre_recifra()      # mexeu no dicionário direto: a cópia do cofre anti-trapaça acompanha
			gun.equip(0)
		"atira":
			var q4: Vector3 = doors.cen[B] + Vector3(0, 1.2, 0)
			var o: Vector3 = p.cam.global_position
			var d4 := (q4 - o).normalized()
			p.yaw = atan2(-d4.x, -d4.z)
			p.pitch = asin(clampf(d4.y, -1.0, 1.0))
			gun.trigger = true
		"para_tiro":
			gun.trigger = false
		"relata_B":
			print("PT tiros: ", _state(B), " balas=", p.inv.weapon().get("mag", -1))
		"frente_C":
			# granada na porta da frente (fechada), vista de fora
			C = A
			doors.close(C)
			_stand(C, _free_side(C), 8.0)
			if p.inv.hand >= 0:
				gun.equip(-1)
		"granada":
			# granada de fragmentação rolando até a porta
			var nade = load("res://scripts/nade.gd").new()
			nade.kind = "granada"
			nade.player = p
			nade.bots = main.bots
			nade.doors = doors
			get_tree().current_scene.add_child(nade)
			var nrm5 := Vector3(0, 0, 1) if doors.ax[C] == 0 else Vector3(1, 0, 0)
			nade.global_position = doors.cen[C] + nrm5 * _free_side(C) * 1.2 + Vector3(0, 0.3, 0)
			print("PT granada a 1,2 m da porta C (4 s)")
		"relata_C":
			print("PT granada: ", _state(C), " vida do jogador=", p.hp)
		"frente_D":
			_stand(D, _free_side(D), 1.05)
		"guarda":
			gun.equip(-1)
			print("PT sem arma: mão=%d" % p.inv.hand)
		"soco":
			gun.press(true)
			await get_tree().create_timer(0.08).timeout
			gun.press(false)
			await get_tree().create_timer(0.2).timeout
			print("PT soco: ", _state(D))
		"relata_D":
			print("PT socos: ", _state(D))
		"longe", "perto":
			# porta de entrada inteira vista de longe (desenho único) e de perto (a de verdade)
			var E := -1
			var bd := 1e9
			for id in doors.n:
				if doors.outd[id] and not doors.broken[id] and id != A:
					var dd: float = (doors.cen[id] as Vector3).distance_to(doors.cen[A])
					if dd > 8.0 and dd < bd:
						bd = dd
						E = id
			var sd := _free_side(E)
			_stand(E, sd, 70.0 if a == "longe" else 25.0)
			p.pitch = 0.0
			print("PT porta %d de %s: no desenho das entradas=%s" % [E, a, doors.far_idx[E] >= 0])
		"fim":
			get_tree().quit()
