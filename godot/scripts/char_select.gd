## PERSONAGENS (botão PERSONAGEM embaixo no lobby): escolher com qual personagem jogar.
##  - meio/esquerda: o personagem do lobby (a câmera desliza para ele ficar no espaço livre; arrastar gira);
##  - direita: um cartão por personagem (foto, nome). Tocar mostra no lobby (prova);
##    USAR guarda no perfil (vale para partidas, online, cartão do jogador); fechar sem usar desfaz a prova.
extends CanvasLayer

const RED := Color(0.86, 0.12, 0.12)
const INK := Color(0.035, 0.04, 0.05, 0.94)
const LINE := Color(1, 1, 1, 0.1)
const YEL := Color("ffc933")
const LEFT_W := 236.0
## [id, nome, foto]
const CHARS := [
	["m", "MASCULINO", "res://assets/ui/personagens/m.png"],
	["f", "FEMININA", "res://assets/ui/personagens/f.png"],
]

var lobby                      # lobby.gd
var root: Control
var sel := "m"                 # personagem na prova
var _cards := {}
var _foot: Control
var _vs := Vector2.ZERO
var _px := 0.0
var _closing := false

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	_px = maxf(_vs.x * 0.5, _vs.x - 700.0)
	sel = DZChar.mine()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_backdrop()
	_header()
	_build_right()
	if lobby:
		lobby.ui.visible = false
		_slide_cam(true)
	_paint()
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)

func _backdrop() -> void:
	var tr := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.02, 0.03, 0.0))
	g.set_color(1, Color(0.02, 0.02, 0.03, 0.92))
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	tr.texture = gt
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := _vs.x - _px + 200.0
	tr.size = Vector2(w, _vs.y)
	tr.position = Vector2(_vs.x - w, 0)
	root.add_child(tr)
	var st := Control.new()
	st.set_anchors_preset(Control.PRESET_FULL_RECT)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.draw.connect(func():
		var c := Color(1, 1, 1, 0.025)
		var x := -_vs.y
		while x < _vs.x:
			st.draw_line(Vector2(x, _vs.y), Vector2(x + _vs.y, 0), c, 2.0)
			x += 22.0)
	root.add_child(st)
	var bar := Polygon2D.new()
	bar.polygon = PackedVector2Array([Vector2(0, _vs.y - 6), Vector2(_vs.x * 0.3, _vs.y - 6), Vector2(_vs.x * 0.3 + 6, _vs.y), Vector2(0, _vs.y)])
	bar.color = RED
	root.add_child(bar)

func _header() -> void:
	var top := Polygon2D.new()
	top.polygon = PackedVector2Array([Vector2(0, 0), Vector2(LEFT_W + 120, 0), Vector2(LEFT_W + 80, 74), Vector2(0, 74)])
	top.color = INK
	root.add_child(top)
	var red := Polygon2D.new()
	red.polygon = PackedVector2Array([Vector2(LEFT_W + 120, 0), Vector2(LEFT_W + 132, 0), Vector2(LEFT_W + 92, 74), Vector2(LEFT_W + 80, 74)])
	red.color = RED
	root.add_child(red)
	var l1 := DZUI.label(root, "DEAD", Vector2(22, 6), 50, Color.WHITE, true)
	DZUI.label(root, "ZONE", Vector2(24 + l1.get_minimum_size().x, 6), 50, RED, true)
	var tw := 470.0
	var tp := Polygon2D.new()
	tp.polygon = PackedVector2Array([Vector2(_vs.x - tw, 0), Vector2(_vs.x, 0), Vector2(_vs.x, 74), Vector2(_vs.x - tw + 40, 74)])
	tp.color = INK
	root.add_child(tp)
	var t := DZUI.label(root, "PERSONAGENS", Vector2(_vs.x - tw + 66, 8), 46, Color.WHITE, true)
	t.size = Vector2(300, 60)
	var x := Panel.new()
	x.position = Vector2(_vs.x - 86, 10)
	x.size = Vector2(64, 54)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.skew = Vector2(0.18, 0)
	sb.border_color = RED
	sb.border_width_bottom = 3
	x.add_theme_stylebox_override("panel", sb)
	root.add_child(x)
	DZUI.icon(x, "close", Vector2(18, 13), 28)
	DZUI.hit(x, close, "fechar")

func _build_right() -> void:
	var w := _vs.x - _px - 22.0
	var top := 96.0
	var h := _vs.y - top - 112.0
	var gap := 16.0
	var cw := minf((w - gap) * 0.5, h * 0.78)
	var lst := CHARS.filter(func(c): return String(c[0]) in DZChar.KINDS)
	var x0 := _px + (w - (cw * lst.size() + gap * (lst.size() - 1))) * 0.5
	for i in lst.size():
		var C: Array = lst[i]
		var card := Panel.new()
		card.position = Vector2(x0 + i * (cw + gap), top)
		card.size = Vector2(cw, h)
		card.clip_contents = true
		root.add_child(card)
		var ph := TextureRect.new()
		ph.texture = load(String(C[2]))
		ph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		ph.position = Vector2(4, 4)
		ph.size = Vector2(cw - 8, h - 70)
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(ph)
		# faixa do nome embaixo
		var band := Panel.new()
		band.position = Vector2(0, h - 66)
		band.size = Vector2(cw, 66)
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0.02, 0.02, 0.03, 0.92)
		band.add_theme_stylebox_override("panel", bs)
		card.add_child(band)
		var nm := DZUI.label(band, String(C[1]), Vector2(0, 4), 26, Color.WHITE, true)
		nm.size = Vector2(cw, 34)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var st := DZUI.label(band, "", Vector2(0, 38), 15, Color(1, 1, 1, 0.6), false, true)
		st.size = Vector2(cw, 22)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var id: String = C[0]
		DZUI.hit(card, func(): _pick(id))
		_cards[id] = [card, st]
	_foot = Control.new()
	_foot.position = Vector2(_px, _vs.y - 100)
	_foot.size = Vector2(w, 88)
	root.add_child(_foot)

func _pick(id: String) -> void:
	if id == sel:
		return
	sel = id
	if lobby:
		lobby.set_char(id)
	_paint()

func _paint() -> void:
	var mine := DZChar.mine()
	for id in _cards:
		var card: Panel = _cards[id][0]
		var st: Label = _cards[id][1]
		var on: bool = id == sel
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.065, 0.08, 0.95)
		sb.border_color = YEL if on else LINE
		sb.set_border_width_all(4 if on else 1)
		sb.shadow_color = Color(1, 0.8, 0.2, 0.3) if on else Color(0, 0, 0, 0)
		sb.shadow_size = 14 if on else 0
		card.add_theme_stylebox_override("panel", sb)
		st.text = "EM USO" if id == mine else ""
		st.add_theme_color_override("font_color", YEL if id == mine else Color(1, 1, 1, 0.6))
	for c in _foot.get_children():
		c.queue_free()
	var using := sel == mine
	var bw := 300.0
	var b := Panel.new()
	b.position = Vector2(_foot.size.x - bw - 10, 8)
	b.size = Vector2(bw, 70)
	var sb2 := StyleBoxFlat.new()
	sb2.bg_color = Color(1, 1, 1, 0.08) if using else YEL
	sb2.skew = Vector2(-0.2, 0)
	sb2.border_color = Color(1, 1, 1, 0.15) if using else Color(1, 0.95, 0.7)
	sb2.border_width_bottom = 4
	b.add_theme_stylebox_override("panel", sb2)
	_foot.add_child(b)
	var l := DZUI.label(b, "EM USO" if using else "USAR", Vector2.ZERO, 34, Color(1, 1, 1, 0.55) if using else Color(0.08, 0.06, 0.02), true)
	l.size = b.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if not using:
		DZUI.hit(b, _use, "confirmar")

func _use() -> void:
	Game.profile["char"] = sel
	Game.save()
	# os amigos e a equipe veem o personagem novo no cartão e no lobby
	if lobby and lobby.get("social") and lobby.social.get("soc"):
		var soc = lobby.social.soc
		if soc.has_method("publish_card"):
			soc.publish_card()
	_paint()

func _slide_cam(open: bool) -> void:
	var cam: Camera3D = lobby.get_viewport().get_camera_3d()
	if cam == null:
		return
	var target := _px * 0.5
	var d := cam.global_position.distance_to(lobby.ch.global_position + Vector3(0, 0.9, 0))
	var ppm := (_vs.y * 0.5) / (d * tan(deg_to_rad(cam.fov * 0.5)))
	var off := (_vs.x * 0.5 - target) / ppm
	create_tween().tween_property(cam, "h_offset", off if open else 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		close()

func close() -> void:
	if _closing:
		return
	_closing = true
	if lobby:
		lobby.set_char(DZChar.mine())      # desfaz a prova
		_slide_cam(false)
		lobby.ui.visible = true
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)
