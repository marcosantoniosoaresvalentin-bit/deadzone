## teste do modo de agachamento (só no computador)
extends Node
func _w(t: float) -> void:
	await get_tree().create_timer(t).timeout
func _ready() -> void:
	var main = get_parent()
	await _w(2.5)
	var p = main.player
	var h = main.hud
	var st := func(): return "agachado" if p.stance == DZPlayer.Stance.CROUCH else "em pé"
	for m in [0, 1, 2]:
		Game.settings.crouch_mode = m
		# toque rápido
		h._crouch_down(); h._crouch_up(); await _w(1.0)
		var a: String = st.call()
		h._crouch_down(); h._crouch_up(); await _w(1.0)
		var b: String = st.call()
		# segurar 1 s
		h._crouch_down(); await _w(1.0)
		var c: String = st.call()
		h._crouch_up(); await _w(1.0)
		var d: String = st.call()
		print("CT modo=%d  toque=%s  segundo toque=%s  segurando=%s  soltou=%s" % [m, a, b, c, d])
		if p.stance == DZPlayer.Stance.CROUCH:
			p.toggle_crouch()
			await _w(1.0)
	Game.settings.crouch_mode = 0
	get_tree().quit()
