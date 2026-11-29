## teste automático (só no computador): godot res://scenes/Match.tscn -- --actest
##   --actest            posturas (deitar, levantar, agachar, andar agachado, pulo)
##   --actest=corrida    andar, arrastar o analógico até o botão de correr (trava), soltar e continuar
##                       correndo, pular correndo, tocar no analógico de novo (destrava)
##   --actshot=prefixo   salva fotos da tela em alguns momentos
extends Node
var p
var hud
var t := 0.0
var step := 0
var last := ""
const SEQ := [[2.0, "prone"], [5.0, "prone"], [7.5, "crouch"], [9.0, "move"], [11.0, "stop"], [11.5, "crouch"], [13.0, "jump"], [16.0, "fim"]]
const SEQ_RUN := [[1.0, "walk"], [3.0, "touch"], [3.15, "drag_mid"], [3.3, "drag_lock"], [3.6, "release"], [6.5, "jump"],
	[8.5, "touch"], [8.65, "release"], [9.0, "walkhalf"], [10.5, "stop"], [11.5, "fim"]]
var seq: Array = SEQ
var shots := []      # [hora, nome]
const P0 := Vector2(230, 560)
func _ready() -> void:
	p = get_parent().player
	hud = get_parent().hud
	p.debug_steps = true
	if "--actest=corrida" in OS.get_cmdline_user_args():
		seq = SEQ_RUN
func _touch(pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = down
	Input.parse_input_event(e)
func _drag(pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = pos
	Input.parse_input_event(e)
## --actest=chao: em pontos do mapa com cada tipo de chão, mostra o som que o passo usaria em cada andar
const PTS := [["asfalto", 575, -585], ["calcada", 1047, 319], ["piso", -1551, 407], ["madeira", 827, 723], ["metal", -113, 165],
	["grama", -57, 637], ["terra", 65, -755], ["cascalho", 1145, -445], ["areia", 927, 1043], ["agua", -1291, 1265],
	["madeira_cima", -657, -585], ["metal_cima", -183, -997], ["duro_cima", -1389, 403]]
var _chao_done := false
func _chao() -> void:
	var DZSteps = load("res://scripts/steps.gd")
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for pt in PTS:
		var x: float = pt[1] + 0.0
		var z: float = pt[2] + 0.0
		var ex: Array = [p.get_rid()]
		var from := Vector3(x, 400, z)
		var levels := []
		for i in 6:
			var q := PhysicsRayQueryParameters3D.create(from, Vector3(x, -40, z))
			q.exclude = ex
			var h := space.intersect_ray(q)
			if h.is_empty():
				break
			var hp: Vector3 = h.position
			levels.append("%s@%.1f(%s)" % [DZSteps.kind_at(space, hp + Vector3(0, 0.05, 0), [p.get_rid()]), hp.y, (h.collider as Node).name])
			from = hp - Vector3(0, 0.3, 0)
		print("CHAO %-13s cod=%3d  %s" % [pt[0], DZSteps.code_at(x, z), " | ".join(levels)])
	get_tree().quit()

func _process(dt: float) -> void:
	if p == null:
		return
	if "--actest=chao" in OS.get_cmdline_user_args():
		t += dt
		if t > 2.0 and not _chao_done:
			_chao_done = true
			_chao()
		return
	if hud == null:
		hud = get_parent().hud
	t += dt
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot=") and not shots.is_empty() and t >= shots[0][0]:
			get_viewport().get_texture().get_image().save_png(a.substr(10) + shots[0][1] + ".png")
			print("ACT foto ", shots[0][1])
			shots.pop_front()
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	var s := "%s anim=%s chão=%s corrida=%s" % [["EM PÉ", "AGACHADO", "DEITADO"][p.stance], p._cur_anim, p.is_on_floor(), p.sprint]
	if s != last:
		last = s
		print("ACT %5.2fs  %s  v=%.2f" % [t, s, v])
	if step < seq.size() and t >= seq[step][0]:
		var a: String = seq[step][1]
		print("ACT %5.2fs  >>> %s" % [t, a])
		var sh := {"crouch": [1.2], "move": [1.0], "jump": [0.2, 0.4, 0.62], "walk": [1.2], "release": [0.8, 2.0], "walkhalf": [1.0]}
		if sh.has(a):
			for i in (sh[a] as Array).size():
				shots.append([t + float(sh[a][i]), "%d_%s%d" % [step, a, i]])
		match a:
			"prone": p.toggle_prone()
			"crouch": p.toggle_crouch()
			"move": p.move_in = Vector2(0, 1)
			"walk": p.move_in = Vector2(0, 1)
			"walkhalf": p.move_in = Vector2(0, 0.35)
			"stop": p.move_in = Vector2.ZERO
			"jump": p.jump()
			"touch": _touch(P0, true)
			"drag_mid": _drag(P0 + Vector2(0, -60))
			"drag_lock": _drag(P0 + Vector2(0, -150))
			"release": _touch(P0 + Vector2(0, -150), false)
			"fim": get_tree().quit()
		step += 1
