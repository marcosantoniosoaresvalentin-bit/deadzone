## Fica por cima de todas as telas: o MARCADOR DE FPS (pílula escura no alto, à direita do meio,
## número grande e bolinha verde/amarela/vermelha) e as ferramentas de teste no computador.
extends CanvasLayer

var pill: Panel
var dot: Panel
var num: Label
var _acc := 0.0
var _frames := 0

func _ready() -> void:
	layer = 100
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	pill = Panel.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.62)
	sb.border_color = Color(1, 1, 1, 0.18)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(16)
	pill.add_theme_stylebox_override("panel", sb)
	pill.anchor_left = 0.5
	pill.anchor_right = 0.5
	pill.offset_left = 150      # um pouco à direita do meio (no lobby não cobre a cabeça do personagem)
	pill.offset_right = 274
	pill.offset_top = 6 + _safe_top()
	pill.offset_bottom = pill.offset_top + 34
	root.add_child(pill)
	dot = Panel.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ds := StyleBoxFlat.new()
	ds.bg_color = Color("3ddc84")
	ds.set_corner_radius_all(6)
	dot.add_theme_stylebox_override("panel", ds)
	dot.position = Vector2(14, 11)
	dot.size = Vector2(12, 12)
	pill.add_child(dot)
	num = Label.new()
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	num.position = Vector2(32, 1)
	num.size = Vector2(84, 32)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var fv := FontVariation.new()
	fv.base_font = Game.font_body
	fv.variation_opentype = {"wght": 800}
	num.add_theme_font_override("font", fv)
	num.add_theme_font_size_override("font_size", 21)
	num.add_theme_color_override("font_color", Color.WHITE)
	num.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	num.add_theme_constant_override("outline_size", 4)
	num.text = "-- FPS"
	pill.add_child(num)

## distância do topo que o recorte da câmera/arredondado da tela ocupa
func _safe_top() -> float:
	var safe := DisplayServer.get_display_safe_area()
	var scr := DisplayServer.screen_get_size()
	if safe.size.y <= 0 or scr.y <= 0:
		return 0.0
	var vp := get_viewport().get_visible_rect().size
	return float(safe.position.y) * vp.y / float(scr.y)

func _process(dt: float) -> void:
	pill.visible = bool(Game.settings.get("show_fps", true))
	_acc += dt
	_frames += 1
	if _acc >= 0.5:
		var fps := roundi(_frames / _acc)
		_acc = 0.0
		_frames = 0
		num.text = "%d FPS" % fps
		var c := Color("3ddc84") if fps >= 50 else (Color("ffc933") if fps >= 30 else Color("ff4d4d"))
		(dot.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = c
	_test_tools()

# teste automático no computador: godot -- --shot=arquivo.png [--at=150] [--click=x,y]
func _test_tools() -> void:
	var f := Engine.get_process_frames()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			var at := 150
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--at="):
					at = int(b.substr(5))
				if b.begins_with("--click=") and f == at - 40:
					var xy := b.substr(8).split(",")
					for pressed in [true, false]:
						var ev := InputEventMouseButton.new()
						ev.button_index = MOUSE_BUTTON_LEFT
						ev.pressed = pressed
						ev.position = Vector2(float(xy[0]), float(xy[1]))
						Input.parse_input_event(ev)
			if f == at:
				get_viewport().get_texture().get_image().save_png(a.substr(7))
				print("FPS ", Engine.get_frames_per_second())
				get_tree().quit()
