## Roda das mensagens táticas (segurando o botão de marcar): 8 mensagens em volta, arrastar até uma e
## soltar envia para a equipe; soltar no meio cancela.
extends Control

const PG := preload("res://scripts/pings.gd")
const YEL := Color(1.0, 0.79, 0.2)
const RAD := 170.0
var center := Vector2.ZERO
var pivot := Vector2.INF       # onde o dedo apertou o botão: a direção é contada a partir daqui (girar em volta do botão)
var hi := -1
var on_pick: Callable          # (tipo)
var _tex := {}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func open(at: Vector2, from := Vector2.INF) -> void:
	pivot = from
	var vs := get_viewport_rect().size
	center = Vector2(clampf(at.x, RAD + 80, vs.x - RAD - 80), clampf(at.y, RAD + 60, vs.y - RAD - 60))
	hi = -1
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)
	queue_redraw()

func close() -> void:
	visible = false
	hi = -1

func _slot_pos(i: int) -> Vector2:
	var a := -PI * 0.5 + TAU * float(i) / float(PG.WHEEL.size())
	return center + Vector2(cos(a), sin(a)) * RAD

func point(p: Vector2) -> void:
	var d := p - (center if pivot == Vector2.INF else pivot)
	var h := -1
	var n := PG.WHEEL.size()
	if d.length() > (60.0 if pivot == Vector2.INF else 26.0):
		var a := fposmod(atan2(d.y, d.x) + PI * 0.5 + PI / float(n), TAU)
		h = int(a / (TAU / float(n))) % n
	if h != hi:
		hi = h
		queue_redraw()

func pick(p: Vector2) -> String:
	point(p)
	var t := ""
	if hi >= 0:
		t = String(PG.WHEEL[hi])
	close()
	if t != "" and on_pick.is_valid():
		on_pick.call(t)
	return t

func _icon(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]

func _draw() -> void:
	if not visible:
		return
	var f: Font = Game.font_body
	draw_circle(center, RAD + 66.0, Color(0.03, 0.04, 0.06, 0.6))
	draw_arc(center, RAD + 66.0, 0, TAU, 72, Color(1, 1, 1, 0.12), 2.0, true)
	draw_circle(center, 54.0, Color(0.03, 0.04, 0.06, 0.85))
	for i in PG.WHEEL.size():
		var t: String = PG.WHEEL[i]
		var T: Array = PG.TYPES[t]
		var p := _slot_pos(i)
		var on := i == hi
		var enemy := t == "enemy"
		var base := Color(0.9, 0.2, 0.18) if enemy else YEL
		draw_circle(p, 44.0, Color(base.r, base.g, base.b, 0.92) if on else Color(1, 1, 1, 0.08))
		draw_arc(p, 44.0, 0, TAU, 40, Color(base.r, base.g, base.b, 0.9) if enemy else Color(1, 1, 1, 0.5), 2.0, true)
		var tex := _icon(String(T[1]))
		if tex:
			var tint := Color(0.08, 0.07, 0.05) if on and String(T[1]).ends_with(".svg") else (Color(1, 0.45, 0.4) if enemy else Color.WHITE)
			draw_texture_rect(tex, Rect2(p - Vector2(26, 26), Vector2(52, 52)), false, tint)
	var txt := Game.t("Cancelar") if hi < 0 else Game.t(String(PG.TYPES[PG.WHEEL[hi]][0]))
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string(f, center + Vector2(-w * 0.5, 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
