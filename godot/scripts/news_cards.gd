## NOVIDADES: cards que aparecem quando o jogador entra no jogo (dados em scripts/news.gd).
##  - setas embaixo: anterior/próximo (da primeira volta para a última e vice-versa);
##  - botão dourado: abre o lugar da novidade (passe, personagens, amigos...);
##  - X: fecha sem abrir nada.
extends CanvasLayer

const NEWS := preload("res://scripts/news.gd")
const GOLD_SH := preload("res://assets/ui/gold_text.gdshader")
const CYAN := Color(0.25, 0.9, 1.0)
const GOLD := Color(0.95, 0.74, 0.28)
const GOLD_D := Color(0.55, 0.38, 0.12)
const INK := Color(0.035, 0.04, 0.045)

static var seen := false     # já mostrou nesta abertura do jogo

var lobby                       # lobby.gd
var cards: Array = []
var idx := 0
var root: Control
var frame: Control
var body: Control               # conteúdo do card atual (troca ao passar)
var dots: Control
var _vs := Vector2.ZERO
var _r := Rect2()               # retângulo do card
var _busy := false
var _closing := false

func _ready() -> void:
	layer = 24
	cards = NEWS.cards()
	_vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	# fundo escurecido (toque fora não fecha: só o X)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var w := minf(_vs.x - 120.0, 1320.0)
	var h := minf(_vs.y - 70.0, w * 0.56)
	_r = Rect2((_vs - Vector2(w, h)) * 0.5 + Vector2(0, -8), Vector2(w, h))
	frame = Control.new()
	frame.position = _r.position
	frame.size = _r.size
	frame.pivot_offset = _r.size * 0.5
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.draw.connect(_draw_frame)
	root.add_child(frame)
	body = Control.new()
	body.size = _r.size
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(body)
	_overlay()
	_nav()
	_show(0, 0)
	root.modulate.a = 0.0
	frame.scale = Vector2(0.94, 0.94)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(root, "modulate:a", 1.0, 0.2)
	tw.tween_property(frame, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------- moldura ----------
func _cut(r: Rect2, c: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
		Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)])

func _glow_line(ci: CanvasItem, pts: PackedVector2Array, col: Color, w := 3.0) -> void:
	for k in [[10.0, 0.06], [6.0, 0.12], [3.0, 0.35]]:
		ci.draw_polyline(pts, Color(col, float(k[1])), w + float(k[0]), true)
	ci.draw_polyline(pts, Color(col.lerp(Color.WHITE, 0.35), 1.0), w * 0.6, true)

func _draw_frame() -> void:
	var s := _r.size
	var R := Rect2(Vector2.ZERO, s)
	var c := 38.0
	# casco de metal escuro
	frame.draw_colored_polygon(_cut(R, c), Color(0.1, 0.11, 0.12))
	var inner := R.grow(-10.0)
	frame.draw_colored_polygon(_cut(inner, c - 8.0), INK)
	# risquinhos de textura no fundo
	var y := inner.position.y + 6.0
	while y < inner.end.y - 6.0:
		frame.draw_line(Vector2(inner.position.x + 20.0, y), Vector2(inner.end.x - 20.0, y), Color(1, 1, 1, 0.012), 1.0)
		y += 5.0
	var o := _cut(R, c)
	o.append(o[0])
	frame.draw_polyline(o, Color(0.22, 0.24, 0.26), 3.0, true)
	var gi := _cut(R.grow(-18.0), c - 12.0)
	gi.append(gi[0])
	frame.draw_polyline(gi, Color(GOLD_D, 0.75), 1.5, true)
	# linhas ciano acesas (esquerda, base e topo, como neon na borda)
	var L := 4.0
	_glow_line(frame, PackedVector2Array([Vector2(L, c + 40), Vector2(L, s.y - c - 30), Vector2(c + 10, s.y - L), Vector2(s.x * 0.36, s.y - L)]), CYAN)
	_glow_line(frame, PackedVector2Array([Vector2(c + 60, L), Vector2(s.x * 0.3, L)]), CYAN)
	_glow_line(frame, PackedVector2Array([Vector2(s.x * 0.62, L), Vector2(s.x - c - 90, L)]), CYAN)
	_glow_line(frame, PackedVector2Array([Vector2(s.x - L, c + 70), Vector2(s.x - L, s.y * 0.55)]), CYAN)
	_glow_line(frame, PackedVector2Array([Vector2(s.x * 0.66, s.y - L), Vector2(s.x - c - 10, s.y - L), Vector2(s.x - L, s.y - c - 10)]), CYAN)
	# cantoneiras douradas
	for p in [Vector2(0, 0), Vector2(s.x, 0), Vector2(0, s.y), Vector2(s.x, s.y)]:
		var sx := 1.0 if p.x == 0 else -1.0
		var sy := 1.0 if p.y == 0 else -1.0
		var q: Vector2 = p + Vector2(sx * 16.0, sy * 16.0)
		frame.draw_polyline(PackedVector2Array([q + Vector2(0, sy * 46.0), q + Vector2(0, sy * 22.0), q + Vector2(sx * 22.0, 0), q + Vector2(sx * 46.0, 0)]), GOLD, 2.5, true)

# ---------- partes fixas: X e navegação ----------
func _overlay() -> void:
	var x := Control.new()
	x.size = Vector2(70, 62)
	x.position = Vector2(_r.size.x - 92, 14)
	x.draw.connect(func():
		var r := Rect2(Vector2.ZERO, x.size)
		x.draw_colored_polygon(_cut(r, 10.0), Color(0.06, 0.06, 0.07))
		var p := _cut(r.grow(-3.0), 8.0)
		p.append(p[0])
		x.draw_polyline(p, GOLD, 2.0, true)
		var q := _cut(r.grow(-8.0), 6.0)
		q.append(q[0])
		x.draw_polyline(q, Color(GOLD_D, 0.8), 1.0, true))
	frame.add_child(x)
	DZUI.icon(x, "close", Vector2(19, 15), 32, GOLD)
	DZUI.hit(x, close, "fechar")

func _nav() -> void:
	var n := cards.size()
	var cy := _r.size.y - 4.0
	var cx := _r.size.x * 0.5
	if n > 1:
		for d in [-1, 1]:
			var b := Control.new()
			b.size = Vector2(86, 70)
			b.position = Vector2(cx + d * 150.0 - 43.0, cy - 35.0)
			var dir := float(d)
			b.draw.connect(func():
				var c0 := b.size * 0.5
				var tri := PackedVector2Array([c0 + Vector2(dir * 30, 0), c0 + Vector2(-dir * 22, -30), c0 + Vector2(-dir * 22, 30)])
				b.draw_colored_polygon(tri, Color(0.04, 0.05, 0.06))
				var t2 := tri.duplicate()
				t2.append(tri[0])
				b.draw_polyline(t2, GOLD, 3.0, true)
				var inn := PackedVector2Array([c0 + Vector2(dir * 14, 0), c0 + Vector2(-dir * 10, -15), c0 + Vector2(-dir * 10, 15)])
				for k in [[8.0, 0.15], [4.0, 0.3]]:
					var t3 := inn.duplicate()
					t3.append(inn[0])
					b.draw_polyline(t3, Color(CYAN, float(k[1])), float(k[0]), true)
				b.draw_colored_polygon(inn, CYAN))
			frame.add_child(b)
			var step: int = d
			DZUI.hit(b, func(): go(step))
	# losango do meio com a página atual
	dots = Control.new()
	dots.size = Vector2(170, 90)
	dots.position = Vector2(cx - 85.0, cy - 45.0)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.draw.connect(func():
		var c0 := dots.size * 0.5
		var dm := PackedVector2Array([c0 + Vector2(0, -40), c0 + Vector2(52, 0), c0 + Vector2(0, 40), c0 + Vector2(-52, 0)])
		dots.draw_colored_polygon(dm, Color(0.05, 0.055, 0.06))
		var d2 := dm.duplicate()
		d2.append(dm[0])
		dots.draw_polyline(d2, GOLD, 2.5, true)
		var d3 := PackedVector2Array([c0 + Vector2(0, -30), c0 + Vector2(40, 0), c0 + Vector2(0, 30), c0 + Vector2(-40, 0), c0 + Vector2(0, -30)])
		dots.draw_polyline(d3, Color(GOLD_D, 0.8), 1.0, true)
		# um losango pequeno por card; o atual aceso
		var gap := 13.0
		var x0 := c0.x - gap * (cards.size() - 1) * 0.5
		for i in cards.size():
			var p := Vector2(x0 + gap * i, c0.y)
			var r := 5.5 if i == idx else 3.5
			var q := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
			dots.draw_colored_polygon(q, GOLD if i == idx else Color(1, 1, 1, 0.3)))
	frame.add_child(dots)

# ---------- conteúdo do card ----------
func _show(i: int, dir: int) -> void:
	idx = i
	var C: Dictionary = cards[i]
	var nb := Control.new()
	nb.size = _r.size
	nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(nb)
	frame.move_child(nb, 0)
	_build(nb, C)
	if dots:
		dots.queue_redraw()
	if dir == 0:
		if body:
			body.queue_free()
		body = nb
		return
	_busy = true
	var old := body
	body = nb
	nb.modulate.a = 0.0
	nb.position.x = 60.0 * dir
	var tw := create_tween().set_parallel(true)
	tw.tween_property(nb, "modulate:a", 1.0, 0.22)
	tw.tween_property(nb, "position:x", 0.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(old, "modulate:a", 0.0, 0.15)
	tw.tween_property(old, "position:x", -60.0 * dir, 0.2)
	tw.chain().tween_callback(func():
		old.queue_free()
		_busy = false)

func _build(nb: Control, C: Dictionary) -> void:
	var s := _r.size
	# ilustração à esquerda: painel com brilho ciano atrás e a arte por cima
	var iw := s.x * 0.4
	var ir := Rect2(30, 30, iw, s.y - 60)
	var bg := Control.new()
	bg.position = ir.position
	bg.size = ir.size
	bg.clip_contents = true
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nb.add_child(bg)
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.05, 0.32, 0.36))
	g.set_color(1, Color(0.015, 0.03, 0.035))
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.42)
	gt.fill_to = Vector2(1.05, 1.0)
	var gr := TextureRect.new()
	gr.texture = gt
	gr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gr.size = ir.size
	gr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(gr)
	var tex: Texture2D = load(String(C.img)) if ResourceLoader.exists(String(C.img)) else null
	if tex:
		var art := TextureRect.new()
		art.texture = tex
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.size = ir.size
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(art)
	# borda da ilustração (cantos cortados em ouro escuro e ciano)
	var bd := Control.new()
	bd.position = ir.position
	bd.size = ir.size
	bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bd.draw.connect(func():
		var r := Rect2(Vector2.ZERO, bd.size)
		var c := 26.0
		# tampa os cantos (fora do recorte) com a cor do fundo do card
		for tri in [[Vector2(0, 0), Vector2(c, 0), Vector2(0, c)], [Vector2(r.end.x, 0), Vector2(r.end.x - c, 0), Vector2(r.end.x, c)],
				[Vector2(0, r.end.y), Vector2(c, r.end.y), Vector2(0, r.end.y - c)], [r.end, r.end - Vector2(c, 0), r.end - Vector2(0, c)]]:
			bd.draw_colored_polygon(PackedVector2Array(tri), INK)
		var p := _cut(r, c)
		p.append(p[0])
		bd.draw_polyline(p, Color(GOLD_D, 0.9), 2.0, true)
		_glow_line(bd, PackedVector2Array([Vector2(0, c + 30), Vector2(0, r.end.y * 0.6)]), CYAN, 2.0))
	nb.add_child(bd)
	# texto à direita
	var tx0 := ir.end.x + 30.0
	var tw := s.x - tx0 - 60.0
	var y := s.y * 0.1
	# faixa ciano pequena
	var tag := DZUI.label(nb, _spaced(Game.t(String(C.tag))), Vector2(tx0, y), 24, CYAN, false, true)
	tag.size = Vector2(tw, 34)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tagw := tag.get_theme_font("font").get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var tl := Control.new()
	tl.position = Vector2(tx0, y + 17)
	tl.size = Vector2(tw, 2)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.draw.connect(func():
		var m := tw * 0.5
		var hw := tagw * 0.5 + 18.0
		for sd in [-1.0, 1.0]:
			var a := Vector2(m + sd * hw, 0)
			var b := Vector2(m + sd * (hw + 90.0), 0)
			tl.draw_line(a, b, Color(CYAN, 0.7), 1.5, true)
			tl.draw_line(a + Vector2(sd * 4, -5), a + Vector2(sd * 12, 0), Color(CYAN, 0.9), 1.5, true)
			tl.draw_line(a + Vector2(sd * 4, 5), a + Vector2(sd * 12, 0), Color(CYAN, 0.9), 1.5, true))
	nb.add_child(tl)
	y += 46.0
	# título grande em ouro
	var tsize := int(clampf(s.y * 0.2, 60.0, 132.0))
	var f: Font = Game.font_title
	var twid := f.get_string_size(Game.t(String(C.title)), HORIZONTAL_ALIGNMENT_LEFT, -1, tsize).x + 16.0
	if twid > tw * 0.92:
		tsize = int(tsize * tw * 0.92 / twid)
	var ttl := DZUI.label(nb, String(C.title), Vector2(tx0, y), tsize, Color.WHITE, true)
	ttl.size = Vector2(tw, tsize * 1.25)
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02))
	ttl.add_theme_constant_override("outline_size", 8)
	ttl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	ttl.add_theme_constant_override("shadow_offset_y", 5)
	var sm := ShaderMaterial.new()
	sm.shader = GOLD_SH
	sm.set_shader_parameter("height", tsize * 1.2)
	sm.set_shader_parameter("y0", tsize * 0.05)
	ttl.material = sm
	y += tsize * 1.3
	if String(C.get("sub", "")) != "":
		var sb := DZUI.label(nb, _spaced(String(C.sub)), Vector2(tx0, y + 2), 20, Color(GOLD, 0.85), false, true)
		sb.size = Vector2(tw, 28)
		sb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		y += 30.0
	# divisória com caveira
	var dv := Control.new()
	dv.position = Vector2(tx0, y + 18)
	dv.size = Vector2(tw, 2)
	dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.draw.connect(func():
		var m := tw * 0.5
		for sd in [-1.0, 1.0]:
			dv.draw_line(Vector2(m + sd * 30, 0), Vector2(m + sd * 200, 0), Color(GOLD, 0.8), 1.5, true)
			var p := Vector2(m + sd * 44, 0)
			dv.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -4), p + Vector2(sd * 9, 0), p + Vector2(0, 4)]), GOLD))
	nb.add_child(dv)
	DZUI.icon(nb, "skull", Vector2(tx0 + tw * 0.5 - 17, y + 1), 34, GOLD)
	y += 52.0
	# descrição
	var bh := clampf(s.y * 0.14, 64.0, 92.0)
	var fs := int(clampf(s.y * 0.036, 17.0, 25.0))
	var ds := DZUI.label(nb, Game.tu(String(C.text)), Vector2(tx0 + 20, y), fs, Color(0.86, 0.9, 0.92), false, true)
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ds.custom_minimum_size = Vector2(tw - 40, 0)
	ds.size = Vector2(tw - 40, s.y * 0.22)
	ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ds.add_theme_constant_override("line_spacing", 4)
	# texto comprido: a letra diminui até caber em cima do botão
	var avail := (s.y - bh - 92.0) - 16.0 - y
	var fnt := ds.get_theme_font("font")
	while fs > 14 and fnt:
		var lh := fnt.get_height(fs)
		var th := fnt.get_multiline_string_size(Game.t(ds.text), HORIZONTAL_ALIGNMENT_CENTER, tw - 40, fs).y
		var nl := maxi(1, roundi(th / lh))
		if th + float(nl - 1) * 4.0 <= avail:
			break
		fs -= 1
	ds.add_theme_font_size_override("font_size", fs)
	# botão dourado
	var bw := minf(tw * 0.78, 480.0)
	var bt := Control.new()
	bt.size = Vector2(bw, bh)
	bt.position = Vector2(tx0 + (tw - bw) * 0.5, s.y - bh - 92.0)
	bt.pivot_offset = bt.size * 0.5
	bt.draw.connect(func():
		var r := Rect2(Vector2.ZERO, bt.size)
		for k in [[14.0, 0.05], [8.0, 0.1], [4.0, 0.18]]:
			var gp := _cut(r.grow(float(k[0])), 16.0 + float(k[0]))
			gp.append(gp[0])
			bt.draw_polyline(gp, Color(1.0, 0.75, 0.2, float(k[1])), 6.0, true)
		bt.draw_colored_polygon(_cut(r, 16.0), Color(0.09, 0.07, 0.03))
		bt.draw_colored_polygon(_cut(r.grow(-6.0), 12.0), Color(0.16, 0.12, 0.05))
		var p := _cut(r, 16.0)
		p.append(p[0])
		bt.draw_polyline(p, GOLD, 3.0, true)
		var q := _cut(r.grow(-7.0), 11.0)
		q.append(q[0])
		bt.draw_polyline(q, Color(GOLD_D, 0.9), 1.5, true)
		bt.draw_line(Vector2(r.size.x * 0.3, r.end.y + 6), Vector2(r.size.x * 0.7, r.end.y + 6), Color(1, 0.8, 0.3, 0.6), 2.0, true))
	nb.add_child(bt)
	var bl := DZUI.label(bt, String(C.cta), Vector2.ZERO, int(bh * 0.46), Color.WHITE, true)
	bl.size = bt.size
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var sm2 := ShaderMaterial.new()
	sm2.shader = GOLD_SH
	sm2.set_shader_parameter("height", bh * 0.7)
	sm2.set_shader_parameter("y0", bh * 0.15)
	bl.material = sm2
	var go_fn := String(C.go)
	DZUI.hit(bt, func(): _open(go_fn), "abrir")
	# brilho pulsando no botão
	var tw2 := bt.create_tween().set_loops()
	tw2.tween_property(bt, "modulate", Color(1.12, 1.08, 1.0), 0.9).set_trans(Tween.TRANS_SINE)
	tw2.tween_property(bt, "modulate", Color.WHITE, 0.9).set_trans(Tween.TRANS_SINE)

func _spaced(t: String) -> String:
	var out := ""
	for i in t.length():
		out += t[i] + (" " if i < t.length() - 1 else "")
	return out

# ---------- ações ----------
func go(step: int) -> void:
	if _busy or cards.size() < 2:
		return
	_show(posmod(idx + step, cards.size()), step)

func _open(fn: String) -> void:
	close()
	if lobby and fn != "" and lobby.has_method(fn):
		lobby.call(fn)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		if e.keycode == KEY_ESCAPE:
			close()
		elif e.keycode == KEY_RIGHT:
			go(1)
		elif e.keycode == KEY_LEFT:
			go(-1)

func close() -> void:
	if _closing:
		return
	_closing = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(root, "modulate:a", 0.0, 0.16)
	tw.tween_property(frame, "scale", Vector2(0.96, 0.96), 0.16)
	tw.chain().tween_callback(queue_free)
