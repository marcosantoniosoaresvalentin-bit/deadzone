## TELA DAS PATENTES: as 50 patentes (10 linhas com I a V), a atual em destaque, XP que falta e o XP de cada uma.
## Abre por cima de tudo (perfil ou lobby): add_child(load("res://scripts/ranks_screen.gd").new()).
extends CanvasLayer

const RANKS := preload("res://scripts/ranks.gd")
const YEL := Color("ffc933")
const GREY := Color(0.68, 0.71, 0.75)

var root: Control
var _list: Control
var _clip: Control
var _y := 0.0
var _vel := 0.0
var _drag := false
var _moved := 0.0

func _ready() -> void:
	layer = 21
	var vs := get_viewport().get_visible_rect().size
	var P: Dictionary = Game.profile
	var lv := RANKS.clamp_lv(int(P.get("level", 1)))
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.018, 0.024, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	# ---- topo: patente atual ----
	var hd := DZUI.panel(root, Vector2(14, 12), Vector2(vs.x - 28, 122), Color(0.05, 0.055, 0.07, 0.96), 4, Color(1, 1, 1, 0.1))
	(hd.get_theme_stylebox("panel") as StyleBoxFlat).border_width_top = 3
	(hd.get_theme_stylebox("panel") as StyleBoxFlat).border_color = RANKS.color(lv)
	var big := _img(hd, lv, Vector2(14, 6), 110)
	big.pivot_offset = Vector2(55, 55)
	big.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(big, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	DZUI.label(hd, "PATENTE", Vector2(136, 6), 15, GREY, false, true)
	DZUI.label(hd, RANKS.title(lv).to_upper(), Vector2(136, 22), 38, RANKS.color(lv), true)
	var pr := RANKS.progress(P)
	var bw := minf(460.0, vs.x - 28 - 136 - 90)
	var bar := DZUI.panel(hd, Vector2(136, 100), Vector2(bw, 10), Color(1, 1, 1, 0.12), 5, Color(0, 0, 0, 0))
	DZUI.panel(bar, Vector2.ZERO, Vector2(maxf(10.0, bw * float(pr[2])), 10), RANKS.color(lv), 5, Color(0, 0, 0, 0))
	var info := "PATENTE MÁXIMA" if lv >= RANKS.MAX else Game.t("%s / %s XP  ·  faltam %s para %s") % [_num(pr[0]), _num(pr[1]),
		_num(int(pr[1]) - int(pr[0])), RANKS.title(lv + 1)]
	var il := DZUI.label(hd, info, Vector2(136, 74), 16, Color.WHITE, false, true)
	il.size = Vector2(bw + 200, 22)
	var x := DZUI.panel(hd, Vector2(hd.size.x - 56, 12), Vector2(44, 44), Color(1, 1, 1, 0.08), 22, Color(1, 1, 1, 0.2))
	DZUI.icon(x, "close", Vector2(11, 11), 22)
	DZUI.hit(x, close, "fechar")
	# ---- lista: uma linha por patente ----
	_clip = Control.new()
	_clip.position = Vector2(14, 144)
	_clip.size = Vector2(vs.x - 28, vs.y - 156)
	_clip.clip_contents = true
	root.add_child(_clip)
	_list = Control.new()
	_clip.add_child(_list)
	var rw := _clip.size.x
	var cw := (rw - 170.0) / 5.0
	var rh := 150.0
	for t in RANKS.TIERS.size():
		var y := t * (rh + 8.0)
		var col: Color = RANKS.COLS[t]
		var reached: bool = lv > t * 5
		var row := DZUI.panel(_list, Vector2(0, y), Vector2(rw, rh), Color(0.05, 0.055, 0.07, 0.92), 4, Color(1, 1, 1, 0.07))
		var side := ColorRect.new()
		side.color = col if reached else Color(col, 0.35)
		side.position = Vector2(0, 0)
		side.size = Vector2(5, rh)
		row.add_child(side)
		var tn := DZUI.label(row, String(RANKS.TIERS[t]).to_upper(), Vector2(18, 40), 26, col if reached else GREY, true)
		tn.size = Vector2(150, 34)
		tn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		DZUI.label(row, "%d - %d" % [t * 5 + 1, t * 5 + 5], Vector2(18, 92), 14, GREY, false, true)
		for k in 5:
			var n := t * 5 + k + 1
			var cx := 160.0 + k * cw
			if n == lv:
				var hl := DZUI.panel(row, Vector2(cx + 2, 4), Vector2(cw - 4, rh - 8), Color(col, 0.14), 6, col)
				(hl.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(2)
			var s := minf(cw - 20, 104.0)
			var im := _img(row, n, Vector2(cx + (cw - s) * 0.5, 6), s)
			if n > lv:
				im.modulate = Color(0.45, 0.45, 0.5, 0.8)
			var nl := DZUI.label(row, String(RANKS.ROMAN[k]), Vector2(cx, rh - 40), 17, Color.WHITE if n <= lv else GREY, false, true)
			nl.size = Vector2(cw, 20)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var tot := 0
			for j in range(1, n):
				tot += RANKS.need(j)
			var xl := DZUI.label(row, (Game.t("%s XP") % _num(tot)) if n > 1 else "INÍCIO", Vector2(cx, rh - 22), 13,
				YEL if n == lv else GREY, false, true)
			xl.size = Vector2(cw, 18)
			xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_list.size = Vector2(rw, RANKS.TIERS.size() * (rh + 8.0))
	# começa mostrando a linha da patente atual
	_y = -clampf(RANKS.tier(lv) * (rh + 8.0) - 20.0, 0.0, maxf(0.0, _list.size.y - _clip.size.y))
	_list.position.y = _y
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.15)

func _img(parent: Control, n: int, pos: Vector2, s: float) -> TextureRect:
	var im := TextureRect.new()
	im.texture = RANKS.icon(n)
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.position = pos
	im.size = Vector2(s, s)
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(im)
	return im

static func _num(v) -> String:
	var s := str(int(v))
	var out := ""
	while s.length() > 3:
		out = Game.milhar() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

# rolagem com o dedo (com inércia)
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed and _clip.get_global_rect().has_point(e.position)
		_moved = 0.0
	elif e is InputEventMouseMotion and _drag:
		_y += e.relative.y
		_moved += absf(e.relative.y)
		_vel = e.relative.y / maxf(get_process_delta_time(), 0.001)
		_fix()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_y += 80.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -80.0
		_fix()

func _process(dt: float) -> void:
	if not _drag and absf(_vel) > 5.0:
		_y += _vel * dt
		_vel = lerpf(_vel, 0.0, minf(1.0, dt * 4.0))
		_fix()

func _fix() -> void:
	var lo := minf(0.0, _clip.size.y - _list.size.y)
	_y = clampf(_y, lo, 0.0)
	if _y == lo or _y == 0.0:
		_vel = 0.0
	_list.position.y = _y

func close() -> void:
	set_process_input(false)
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.12)
	tw.tween_callback(queue_free)
