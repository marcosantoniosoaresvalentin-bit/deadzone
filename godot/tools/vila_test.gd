## teste da Vila de Treino online com dois jogos (só no computador):
##   servidor local: node broker.js (ws://127.0.0.1:8885)
##   godot res://scenes/Match.tscn -- --treino --vila --broker=ws://127.0.0.1:8885 --vilateste=a --actshot=prefixo
##   godot res://scenes/Match.tscn -- --treino --vila --broker=ws://127.0.0.1:8885 --vilateste=b
## "a" fica parado vendo "b" andar, tira fotos e atira nele até derrubar; "b" anda e conta a vida.
extends Node
var main
var p
var role := "a"
var t := 0.0
var _shot_done := {}
func _ready() -> void:
	main = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vilateste="):
			role = a.substr(12)
	Game.profile.name = "Teste " + role.to_upper()
func _shot(nm: String) -> void:
	if _shot_done.has(nm):
		return
	_shot_done[nm] = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _process(dt: float) -> void:
	if p == null:
		p = main.player
		return
	if t == 0.0:
		p.global_position = Vector3(0, 0.1, -36) if role == "a" else Vector3(-3, 0.1, -26)
		p.yaw = PI if role == "a" else 0.0
		p.model.rotation.y = 0.0 if role == "a" else PI
	t += dt
	var net = main.net
	if int(t * 2) != int((t - dt) * 2):
		var L := []
		for k in net.peers:
			L.append("%s em %s vida=%d morto=%s anim=%s" % [net.peers[k].n, str(net.peers[k].pos), int(net.peers[k].hp), net.peers[k].dead, net.peers[k].anim])
		print("VT %s %.1fs conectado=%s online=%d abates=%d minha vida=%d morto=%s | %s" % [role, t, net.connected, net.count(), net.kills, int(p.hp), p.dead, ", ".join(L)])
	if role == "b":
		# anda de um lado para o outro
		p.move_in = Vector2(1, 0) if int(t / 3.0) % 2 == 0 else Vector2(-1, 0)
		if t > 45.0:
			get_tree().quit()
		return
	if t > 6.0:
		_shot("v01_vendo")
	if t > 8.0 and t < 30.0 and not net.peers.is_empty():
		var e: Dictionary = net.peers.values()[0]
		if not e.dead:
			var q: Vector3 = (e.pos as Vector3) + Vector3(0, 1.2, 0)
			var d: Vector3 = (q - p.cam.global_position).normalized()
			p.yaw = atan2(-d.x, -d.z)
			p.pitch = asin(clampf(d.y, -1.0, 1.0))
			main.gun.trigger = true
		else:
			main.gun.trigger = false
			_shot("v02_derrubou")
	if t > 30.0:
		main.gun.trigger = false
	if t > 31.0 and not _shot_done.has("granada") and not main.net.peers.is_empty():
		_shot_done["granada"] = true
		var e2: Dictionary = main.net.peers.values()[0]
		var nd = load("res://scripts/nade.gd").new()
		nd.kind = "granada"
		nd.player = p
		nd.net = main.net
		get_tree().current_scene.add_child(nd)
		nd.global_position = (e2.pos as Vector3) + Vector3(0.8, 0.4, 0)
		print("VT a granada perto de ", e2.n, " abates antes=", main.net.kills)
	if t > 34.0:
		_shot("v03_voltou")
	if t > 40.0:
		print("VT a fim abates=", main.net.kills)
		get_tree().quit()
