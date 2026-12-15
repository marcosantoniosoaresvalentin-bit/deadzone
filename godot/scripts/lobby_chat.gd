## BATE-PAPO DA EQUIPE no lobby (faixa embaixo, no meio).
##  - fechado: a faixa "Toque para conversar..." e, em cima dela, as últimas mensagens (somem sozinhas);
##  - aberto: a conversa inteira em cima, campo de texto e o botão de enviar (o teclado do celular abre).
## As mensagens vão para todos da equipe (social.gd); sozinho, fica só com você.
extends Control

const YEL := Color("ffc933")
const INK := Color(0.03, 0.04, 0.055, 0.82)

var lobby
var soc
var _bar: Panel
var _hint: Label
var _float: VBoxContainer
var _open: Panel
var _hist: VBoxContainer
var _scroll: ScrollContainer
var _edit: LineEdit
var _x0 := 0.0
var _w := 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	soc = lobby.social.soc if lobby and lobby.social else null
	if soc:
		soc.on_chat = func(_e): _changed()
	var vs := get_viewport_rect().size
	_x0 = 412.0
	_w = clampf(vs.x - 4 * 112 - 30 - _x0 - 16, 260.0, 620.0)
	# mensagens recentes (em cima da faixa)
	_float = VBoxContainer.new()
	_float.position = Vector2(_x0, vs.y - 64 - 110)
	_float.size = Vector2(_w, 104)
	_float.alignment = BoxContainer.ALIGNMENT_END
	_float.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float.add_theme_constant_override("separation", 2)
	add_child(_float)
	# faixa
	_bar = Panel.new()
	_bar.position = Vector2(_x0, vs.y - 62)
	_bar.size = Vector2(_w, 46)
	var sb := StyleBoxFlat.new()
	sb.bg_color = INK
	sb.border_color = Color(1, 1, 1, 0.16)
	sb.set_border_width_all(1)
	sb.border_width_left = 4
	sb.border_color = YEL
	sb.set_corner_radius_all(4)
	_bar.add_theme_stylebox_override("panel", sb)
	add_child(_bar)
	var icb := DZUI.panel(_bar, Vector2(8, 5), Vector2(44, 36), Color(1, 1, 1, 0.07), 4, Color(0, 0, 0, 0))
	DZUI.icon(icb, "chat", Vector2(9, 5), 26, YEL)
	_hint = DZUI.label(_bar, "Toque para conversar...", Vector2(64, 0), 19, Color(1, 1, 1, 0.55))
	_hint.clip_text = true
	_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint.size = Vector2(_w - 76, 46)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(_bar, open, "abrir")
	_changed()

func _exit_tree() -> void:
	if soc:
		soc.on_chat = Callable()

func _changed() -> void:
	# mensagens flutuando: as 3 últimas dos últimos 12 s
	for c in _float.get_children():
		c.queue_free()
	if soc == null:
		return
	var now := int(Time.get_unix_time_from_system())
	var L: Array = soc.chat.filter(func(e): return now - int(e.t) < 12)
	for e in L.slice(maxi(0, L.size() - 3)):
		var l := _line(e, _float)
		var tw := l.create_tween()
		tw.tween_interval(maxf(0.0, 10.0 - float(now - int(e.t))))
		tw.tween_property(l, "modulate:a", 0.0, 1.5)
	if _open and is_instance_valid(_open):
		_fill_hist()

func _line(e: Dictionary, parent: Control) -> RichTextLabel:
	var mine: bool = soc != null and String(e.get("from", "")) == soc.me
	var r := RichTextLabel.new()
	r.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED               # nome e mensagem do jogador
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = Vector2(_w - 20, 0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", 18)
	r.add_theme_font_size_override("bold_font_size", 18)
	r.add_theme_constant_override("outline_size", 5)
	r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	var col := "ffc933" if mine else "7fd8ff"
	r.text = "[b][color=#%s]%s:[/color][/b] %s" % [col, String(e.get("n", "?")).replace("[", "("), String(e.get("txt", "")).replace("[", "(")]
	parent.add_child(r)
	return r

func open() -> void:
	if _open and is_instance_valid(_open):
		return
	var vs := get_viewport_rect().size
	_float.visible = false
	_open = Panel.new()
	var h := 300.0
	_open.position = Vector2(_x0, vs.y - 62 - h + 46)
	_open.size = Vector2(_w, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.055, 0.94)
	sb.border_color = Color(1, 1, 1, 0.16)
	sb.set_border_width_all(1)
	sb.border_width_top = 3
	sb.border_color = YEL
	sb.set_corner_radius_all(4)
	_open.add_theme_stylebox_override("panel", sb)
	add_child(_open)
	DZUI.icon(_open, "chat", Vector2(12, 10), 24, YEL)
	DZUI.label(_open, "EQUIPE" if soc and soc.in_team() else "BATE-PAPO", Vector2(46, 4), 24, Color.WHITE, true)
	var x := DZUI.panel(_open, Vector2(_w - 44, 6), Vector2(36, 32), Color(1, 1, 1, 0.06), 4, Color(1, 1, 1, 0.15))
	DZUI.icon(x, "close", Vector2(9, 7), 18)
	DZUI.hit(x, close, "fechar")
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(10, 44)
	_scroll.size = Vector2(_w - 20, h - 44 - 58)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_open.add_child(_scroll)
	_hist = VBoxContainer.new()
	_hist.add_theme_constant_override("separation", 4)
	_scroll.add_child(_hist)
	_edit = LineEdit.new()
	_edit.position = Vector2(8, h - 52)
	_edit.size = Vector2(_w - 76, 44)
	_edit.placeholder_text = "Escreva para a equipe..."
	_edit.max_length = 120
	_edit.add_theme_font_size_override("font_size", 19)
	_edit.text_submitted.connect(func(_t): _send())
	_open.add_child(_edit)
	var sd := DZUI.panel(_open, Vector2(_w - 60, h - 52), Vector2(52, 44), YEL, 4, Color(1, 1, 1, 0.3))
	DZUI.icon(sd, "send", Vector2(13, 9), 26, Color("15110a"))
	DZUI.hit(sd, _send, "confirmar")
	_bar.visible = false
	_fill_hist()
	_edit.grab_focus.call_deferred()

func _fill_hist() -> void:
	for c in _hist.get_children():
		c.queue_free()
	if soc == null or soc.chat.is_empty():
		var l := DZUI.label(_hist, "Nenhuma mensagem ainda", Vector2.ZERO, 17, Color(1, 1, 1, 0.4))
		l.custom_minimum_size = Vector2(_w - 30, 40)
		return
	for e in soc.chat:
		_line(e, _hist)
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)

func _send() -> void:
	if soc and _edit and _edit.text.strip_edges() != "":
		soc.send_chat(_edit.text)
		_edit.text = ""
		_edit.grab_focus.call_deferred()

func close() -> void:
	if _open and is_instance_valid(_open):
		_open.queue_free()
	_open = null
	_bar.visible = true
	_float.visible = true
	DisplayServer.virtual_keyboard_hide()
	_changed()
