## Peças visuais do Deadzone (mesmo estilo do jogo: painéis escuros translúcidos, títulos em itálico, amarelo #ffc933).
class_name DZUI
extends RefCounted

const YEL := Color("ffc933")
const CYAN := Color("2ee6e6")
const PANEL := Color(0.05, 0.09, 0.13, 0.78)

static func panel(parent: Control, pos: Vector2, size: Vector2, col := PANEL, radius := 8, border := Color(1, 1, 1, 0.12)) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p

static func label(parent: Control, text: String, pos: Vector2, size := 18, col := Color.WHITE, title := false, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	if title:
		l.add_theme_font_override("font", Game.font_title)
	elif bold:
		var fv := FontVariation.new()
		fv.base_font = Game.font_body
		fv.variation_opentype = {"wght": 800}
		l.add_theme_font_override("font", fv)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

## ícones desenhados do jogo (assets/icons/*.svg, brancos; a cor vem de "col")
static func icon(parent: Control, name: String, pos: Vector2, size: float, col := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/icons/" + name + ".svg")
	t.modulate = col
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	t.position = pos
	t.size = Vector2(size, size)
	t.custom_minimum_size = Vector2(size, size)
	return t

## botão invisível por cima de um painel (o painel é o visual)
static func hit(parent: Control, cb: Callable) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	var e := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, e)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

## janela simples (título + conteúdo + fechar), por cima de tudo
static func modal(host: Node, title: String) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 20
	host.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var vp := host.get_viewport().get_visible_rect().size
	var w := minf(760, vp.x - 60)
	var h := minf(520, vp.y - 60)
	var box := panel(dim, Vector2((vp.x - w) / 2, (vp.y - h) / 2), Vector2(w, h), Color(0.07, 0.1, 0.13, 0.97), 10, Color(1, 0.79, 0.2, 0.4))
	label(box, title, Vector2(22, 12), 30, Color.WHITE, true)
	var x := panel(box, Vector2(w - 56, 12), Vector2(42, 42), Color(1, 1, 1, 0.08), 21, Color(1, 1, 1, 0.2))
	icon(x, "close", Vector2(11, 11), 20)
	hit(x, func(): layer.queue_free())
	var sc := ScrollContainer.new()
	sc.position = Vector2(20, 64)
	sc.size = Vector2(w - 40, h - 80)
	box.add_child(sc)
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(w - 50, 0)
	list.add_theme_constant_override("separation", 8)
	sc.add_child(list)
	return {"layer": layer, "box": box, "list": list}

static func row(list: Control, left: String, right := "", done := false) -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06) if not done else Color(0.2, 0.5, 0.25, 0.35)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	p.add_child(hb)
	var a := Label.new()
	a.text = left
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(a)
	var b := Label.new()
	b.text = right
	b.add_theme_color_override("font_color", YEL)
	hb.add_child(b)
	list.add_child(p)
