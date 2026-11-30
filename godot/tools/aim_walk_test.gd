## teste do andar mirando (só no computador): godot res://scenes/Match.tscn -- --treino --andarmirando --actshot=prefixo
## pega um fuzil, mira e anda para trás, esquerda, direita e frente; fotos de lado e pela câmera do jogo.
extends Node
var main
var p
var t := 0.0
var cam: Camera3D
var side := false
var _log := 0.0
var seq := [[0.6, "arma"], [1.2, "mira"], [1.6, "tras"], [2.5, "shot:a01_tras_jogo"], [2.6, "lado"], [3.0, "shot:a02_tras_lado"],
	[3.3, "shot:a03_tras_lado2"], [3.4, "jogo"], [3.5, "esq"], [4.5, "shot:a04_esq_jogo"], [4.6, "frente_cam"], [5.0, "shot:a05_esq_frente"],
	[5.1, "jogo"], [5.2, "dir"], [6.2, "shot:a06_dir_jogo"], [6.3, "frente"], [7.2, "lado"], [7.6, "shot:a07_frente_lado"],
	[7.7, "jogo"], [7.8, "solta"], [8.0, "corre_arma"], [8.9, "relata_corrida"], [9.0, "guarda"], [9.8, "relata_corrida"], [10.7, "fim"]]
var step := 0
var _cam_mode := ""
func _ready() -> void:
	main = get_parent()
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _process(dt: float) -> void:
	if p == null:
		p = main.player
		return
	if t == 0.0 and not p.is_on_floor():
		return
	t += dt
	if main.gun.ads == false and t > 1.2 and t < 7.8:
		main.gun.ads = true
	if cam and _cam_mode != "":
		var m: Node3D = p.model
		var fw: Vector3 = m.global_basis.z.normalized()
		var rt: Vector3 = m.global_basis.x.normalized()
		var off: Vector3 = (rt * 3.0 if _cam_mode == "lado" else fw * 3.2) + Vector3(0, 1.1, 0)
		cam.look_at_from_position(p.global_position + off, p.global_position + Vector3(0, 0.85, 0))
	if t >= _log and t > 1.5:
		_log = t + 0.25
		print("AW %.1fs anim=%s vel=%.2f esc=%.2f" % [t, p._cur_anim, Vector2(p.velocity.x, p.velocity.z).length(), p.ap.speed_scale])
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
				cam = Camera3D.new()
				cam.fov = 50.0
				get_tree().current_scene.add_child(cam)
			"mira":
				main.gun.ads = true
			"tras":
				p.move_in = Vector2(0, -1)
			"esq":
				p.move_in = Vector2(-1, 0)
			"dir":
				p.move_in = Vector2(1, 0)
			"frente":
				p.move_in = Vector2(0, 1)
			"lado":
				_cam_mode = "lado"
				cam.make_current()
				main.hud.visible = false
			"frente_cam":
				_cam_mode = "frente"
				cam.make_current()
				main.hud.visible = false
			"jogo":
				_cam_mode = ""
				p.cam.make_current()
				main.hud.visible = true
			"solta":
				main.gun.ads = false
				p.move_in = Vector2.ZERO
			"corre_arma":
				p.yaw += PI
				p.move_in = Vector2(0, 1)
				p.set_sprint(true)
			"relata_corrida":
				print("AW corrida %s vel=%.2f" % ["com arma" if main.gun.has_weapon() else "sem arma", Vector2(p.velocity.x, p.velocity.z).length()])
			"guarda":
				p.inv.slots[0] = null
				main.gun.equip(-1) if main.gun.has_method("equip") else null
				main.gun.refresh()
			"fim":
				get_tree().quit()
