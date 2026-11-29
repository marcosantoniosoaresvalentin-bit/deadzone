## teste automático das posturas (só no computador): godot res://scenes/Match.tscn -- --actest
extends Node
var p
var t := 0.0
var step := 0
var last := ""
const SEQ := [[2.0, "prone"], [5.0, "prone"], [7.5, "crouch"], [9.0, "move"], [11.0, "stop"], [11.5, "crouch"], [13.0, "jump"], [16.0, "fim"]]
var shots := []      # [hora, nome]
func _ready() -> void:
	p = get_parent().player
	var old: Callable = p._play_sfx
func _process(dt: float) -> void:
	if p == null:
		return
	t += dt
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot=") and not shots.is_empty() and t >= shots[0][0]:
			get_viewport().get_texture().get_image().save_png(a.substr(10) + shots[0][1] + ".png")
			print("ACT foto ", shots[0][1])
			shots.pop_front()
	var s := "%s anim=%s chão=%s" % [["EM PÉ", "AGACHADO", "DEITADO"][p.stance], p._cur_anim, p.is_on_floor()]
	if s != last:
		last = s
		print("ACT %5.2fs  %s" % [t, s])
	if step < SEQ.size() and t >= SEQ[step][0]:
		var a: String = SEQ[step][1]
		print("ACT %5.2fs  >>> %s" % [t, a])
		var sh := {"crouch": [1.2], "move": [1.0], "jump": [0.2, 0.4, 0.62]}
		if sh.has(a):
			for i in (sh[a] as Array).size():
				shots.append([t + float(sh[a][i]), "%d_%s%d" % [step, a, i]])
		match a:
			"prone": p.toggle_prone()
			"crouch": p.toggle_crouch()
			"move": p.move_in = Vector2(0, 1)
			"stop": p.move_in = Vector2.ZERO
			"jump": p.jump()
			"fim": get_tree().quit()
		step += 1
