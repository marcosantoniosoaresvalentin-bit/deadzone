## Roda de emotes (8 lugares em volta): na partida abre segurando o botão e escolhe soltando em cima do emote
## (soltar no meio cancela); no lobby abre tocando no próprio personagem e escolhe tocando. Só ícones e o nome.
extends Control

const EM := preload("res://scripts/emotes.gd")
const YEL := Color(1.0, 0.79, 0.2)
const RAD := 165.0
var center := Vector2.ZERO
var pivot := Vector2.INF       # onde o dedo apertou o botão: a direção é contada a partir daqui (girar em volta do botão)
var slots: Array = []
var hi := -1
var on_pick: Callable          # (id)
var _tex := {}
var _font: Font
var _vazia := false            # a conta não tem nenhum gesto: aviso no meio de onde comprar
var _sb_aviso: StyleBoxFlat

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_font = Game.font_title

func open(at: Vector2, from := Vector2.INF) -> void:
	pivot = from
	slots = EM.wheel()
	_vazia = EM.owned().is_empty()
	var vs := get_viewport_rect().size
	center = Vector2(clampf(at.x, RAD + 70, vs.x - RAD - 70), clampf(at.y, RAD + 70, vs.y - RAD - 70))
	hi = -1
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)
	queue_redraw()

func close() -> void:
	visible = false
	hi = -1

func _slot_pos(i: int) -> Vector2:
	var a := -PI * 0.5 + TAU * float(i) / float(EM.SLOTS)
	return center + Vector2(cos(a), sin(a)) * RAD

## dedo/ponteiro em "p": acende o lugar apontado
func point(p: Vector2) -> void:
	var d := p - (center if pivot == Vector2.INF else pivot)
	var h := -1
	if d.length() > (55.0 if pivot == Vector2.INF else 26.0):
		var a := fposmod(atan2(d.y, d.x) + PI * 0.5 + PI / float(EM.SLOTS), TAU)
		h = int(a / (TAU / float(EM.SLOTS))) % EM.SLOTS
	if h != hi:
		hi = h
		queue_redraw()

## soltou/tocou em "p": escolhe (ou cancela no meio / lugar vazio)
func pick(p: Vector2) -> String:
	point(p)
	var id := ""
	if hi >= 0 and hi < slots.size():
		id = String(slots[hi])
	close()
	if id != "" and on_pick.is_valid():
		on_pick.call(id)
	return id

func _icon(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path)
	return _tex[path]

func _draw() -> void:
	if not visible:
		return
	draw_circle(center, RAD + 62.0, Color(0.03, 0.04, 0.06, 0.55))
	draw_arc(center, RAD + 62.0, 0, TAU, 72, Color(1, 1, 1, 0.12), 2.0, true)
	draw_circle(center, 50.0, Color(0.03, 0.04, 0.06, 0.8))
	for i in EM.SLOTS:
		var p := _slot_pos(i)
		var on := i == hi
		var id := String(slots[i]) if i < slots.size() else ""
		draw_circle(p, 46.0, Color(YEL.r, YEL.g, YEL.b, 0.9) if on else Color(1, 1, 1, 0.08))
		draw_arc(p, 46.0, 0, TAU, 40, Color(1, 1, 1, 0.5 if id != "" else 0.18), 2.0, true)
		if id != "":
			var t := _icon(String(EM.LIST[id].icon))
			if t:
				draw_texture_rect(t, Rect2(p - Vector2(34, 34), Vector2(68, 68)), false)
	if _vazia:
		_aviso_vazia()
		return
	# nome do emote apontado, no meio
	if hi >= 0 and hi < slots.size() and String(slots[hi]) != "":
		var nm: String = Game.t(EM.LIST[String(slots[hi])].name)
		var w := _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(_font, center + Vector2(-w * 0.5, 8), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	else:
		draw_arc(center, 14.0, 0, TAU, 24, Color(1, 1, 1, 0.5), 2.0, true)
		draw_line(center - Vector2(9, 9), center + Vector2(9, 9), Color(1, 1, 1, 0.5), 2.0)

## sem nenhum gesto: no meio da roda, onde comprar
func _aviso_vazia() -> void:
	if _sb_aviso == null:
		_sb_aviso = StyleBoxFlat.new()
		_sb_aviso.bg_color = Color(0.03, 0.04, 0.06, 0.92)
		_sb_aviso.border_color = Color(YEL.r, YEL.g, YEL.b, 0.7)
		_sb_aviso.set_border_width_all(2)
		_sb_aviso.set_corner_radius_all(14)
	var r := Rect2(center - Vector2(112, 40), Vector2(224, 80))
	_sb_aviso.draw(get_canvas_item(), r)
	var l1: String = Game.t("SEM GESTOS")
	var l2: String = Game.t("Compre na LOJA > GESTOS")
	var w1 := _font.get_string_size(l1, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(_font, center + Vector2(-w1 * 0.5, -6), l1, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, YEL)
	var fs := 16
	while fs > 11 and _font.get_string_size(l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 206.0:
		fs -= 1
	var w2 := _font.get_string_size(l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, center + Vector2(-w2 * 0.5, 22), l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.85))
