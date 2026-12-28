## NOVIDADES NA TELA DE CARREGAMENTO (scripts/start.gd; dados em scripts/news.gd): carrossel de banners no meio da
## tela enquanto o jogo carrega. Passa sozinho a cada TROCA s; dá para passar pelas setas dos lados ou arrastando o
## dedo no card. As marcas embaixo mostram a página (a atual vai enchendo até passar). Sem botão e sem X: perto do
## fim do carregamento a tela chama sumir() e o carrossel some, mostrando a arte de fundo nítida.
## Banner (news.gd "banner"): arte 2:1 que ocupa o card inteiro; o texto fica do lado direito, sobre um degradê
## escuro. Sem banner, usa a ilustração antiga ("img") à esquerda sobre um fundo ciano escuro.
extends Control

const NEWS := preload("res://scripts/news.gd")
const CARGA_UI := preload("res://scripts/carga_ui.gd")
const GOLD_SH := preload("res://assets/ui/gold_text.gdshader")
const CYAN := Color(0.25, 0.9, 1.0)
const GOLD := Color(0.95, 0.74, 0.28)
const GOLD_D := Color(0.55, 0.38, 0.12)
const INK := Color(0.025, 0.03, 0.04)
const TROCA := 4.0            # s em cada card antes de passar sozinho
const CORTE := 22.0           # canto cortado do card

var cards: Array = []
var idx := 0
var _r := Rect2()             # card (coordenadas deste Control)
var card: Control             # área do card (toque e arrasto); filhos: sombra, conteúdo, moldura
var body: Control             # conteúdo do card atual (troca ao passar)
var marks: Control            # marcas de página embaixo
var _ms := 0                  # relógio (ms) em que o card atual entrou
var _busy := false
var _x0 := -1.0               # onde o dedo encostou no card (arrastar)
var _foi := false             # sumir() já chamado
var _grad: GradientTexture2D  # degradê escuro do lado do texto
var _bans := {}                # imagens já lidas (caminho -> textura; voltar num card não lê de novo)
var _pedidos := PackedStringArray()   # banners pedidos em segundo plano

## há novidade para mostrar?
static func tem() -> bool:
	return not NEWS.cards().is_empty()

func _ready() -> void:
	cards = NEWS.cards()
	# os banners dos próximos cards vão sendo lidos em segundo plano (a troca de card não engasga)
	for i in range(1, cards.size()):
		var bp := String(cards[i].get("banner", ""))
		if bp != "" and ResourceLoader.exists(bp) and ResourceLoader.load_threaded_request(bp) == OK:
			_pedidos.append(bp)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vs := get_viewport().get_visible_rect().size
	# card 2:1 no meio, acima do logo (embaixo à esquerda) e da barra; as marcas dos cards ficam entre o card e o logo
	var baixo := CARGA_UI.topo_logo(vs) - 30.0
	var h := roundf(minf(minf(vs.x * 0.66, (baixo - 56.0) * 2.0), 1200.0) * 0.5)
	_r = Rect2(Vector2(roundf((vs.x - h * 2.0) * 0.5), maxf(20.0, roundf((baixo - h) * 0.5))), Vector2(h * 2.0, h))
	_grad = GradientTexture2D.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.42, 0.6, 1.0])
	g.colors = PackedColorArray([Color(INK, 0.0), Color(INK, 0.0), Color(INK, 0.78), Color(INK, 0.9)])
	_grad.gradient = g
	_grad.width = 256
	_grad.height = 4
	card = Control.new()
	card.position = _r.position
	card.size = _r.size
	card.pivot_offset = _r.size * 0.5
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(_toque)
	add_child(card)
	# sombra em volta (descola o card do fundo desfocado)
	var sh := Control.new()
	sh.size = _r.size
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sh.draw.connect(func():
		for k in [[30.0, 0.035], [24.0, 0.045], [18.0, 0.06], [12.0, 0.08], [7.0, 0.1], [3.0, 0.14]]:
			sh.draw_colored_polygon(_cut(Rect2(Vector2.ZERO, _r.size).grow(float(k[0])), CORTE + float(k[0]) * 0.6), Color(0, 0, 0, float(k[1]))))
	card.add_child(sh)
	var fr := Control.new()
	fr.size = _r.size
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.draw.connect(_draw_frame.bind(fr))
	card.add_child(fr)
	_setas()
	_marcas()
	_show(0, 0)
	# entrada: aparece crescendo um pouco
	modulate.a = 0.0
	card.scale = Vector2(0.95, 0.95)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.35)
	tw.tween_property(card, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ms = Time.get_ticks_msec()

## o carrossel some (a tela de carregamento chama perto do fim)
func sumir(tempo := 0.45) -> void:
	if _foi:
		return
	_foi = true
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, tempo)
	tw.tween_property(card, "scale", Vector2(0.96, 0.96), tempo).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(queue_free)

func _process(_dt: float) -> void:
	if _foi:
		return
	if cards.size() > 1 and _x0 < 0.0 and float(Time.get_ticks_msec() - _ms) / 1000.0 >= TROCA:
		go(1)
	marks.queue_redraw()

# ---------- desenho ----------
func _cut(r: Rect2, c: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
		Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)])

func _glow_line(ci: CanvasItem, pts: PackedVector2Array, col: Color, w := 2.0) -> void:
	for k in [[8.0, 0.07], [4.0, 0.16], [2.0, 0.4]]:
		ci.draw_polyline(pts, Color(col, float(k[1])), w + float(k[0]), true)
	ci.draw_polyline(pts, Color(col.lerp(Color.WHITE, 0.35), 1.0), w * 0.6, true)

## coordenadas de textura de cada ponto para a imagem cobrir o retângulo r (corta as sobras; foco no meio)
func _uv_cobre(pts: PackedVector2Array, r: Rect2, img: Vector2, foco := Vector2(0.5, 0.5)) -> PackedVector2Array:
	var k := maxf(r.size.x / img.x, r.size.y / img.y)
	var vis := r.size / (img * k)
	var o := (Vector2.ONE - vis) * foco
	var out := PackedVector2Array()
	for p in pts:
		out.append(o + (p - r.position) / r.size * vis)
	return out

func _draw_frame(fr: Control) -> void:
	var s := _r.size
	var o := _cut(Rect2(Vector2.ZERO, s), CORTE)
	o.append(o[0])
	fr.draw_polyline(o, Color(0, 0, 0, 0.55), 5.0, true)
	fr.draw_polyline(o, GOLD, 2.0, true)
	var gi := _cut(Rect2(Vector2.ZERO, s).grow(-6.0), CORTE - 3.0)
	gi.append(gi[0])
	fr.draw_polyline(gi, Color(GOLD_D, 0.5), 1.0, true)
	# neon ciano em dois cantos
	_glow_line(fr, PackedVector2Array([Vector2(0, CORTE + 54), Vector2(0, CORTE), Vector2(CORTE, 0), Vector2(CORTE + 130, 0)]), CYAN)
	_glow_line(fr, PackedVector2Array([Vector2(s.x - CORTE - 130, s.y), Vector2(s.x - CORTE, s.y), Vector2(s.x, s.y - CORTE), Vector2(s.x, s.y - CORTE - 54)]), CYAN)
	# cantoneiras douradas nos outros dois
	for p in [Vector2(s.x, 0), Vector2(0, s.y)]:
		var sx := 1.0 if p.x == 0 else -1.0
		var sy := 1.0 if p.y == 0 else -1.0
		var q: Vector2 = p + Vector2(sx * 9.0, sy * 9.0)
		fr.draw_polyline(PackedVector2Array([q + Vector2(0, sy * (CORTE + 30.0)), q + Vector2(0, sy * CORTE), q + Vector2(sx * CORTE, 0), q + Vector2(sx * (CORTE + 30.0), 0)]), GOLD, 2.0, true)

# ---------- setas e marcas ----------
func _setas() -> void:
	if cards.size() < 2:
		return
	for d in [-1, 1]:
		var b := Control.new()
		b.size = Vector2(70, 100)
		var cx: float = _r.position.x - 38.0 if d < 0 else _r.end.x + 38.0
		b.position = Vector2(cx - 35.0, _r.get_center().y - 50.0)
		var dir := float(d)
		b.draw.connect(func():
			var c0 := b.size * 0.5
			var dm := PackedVector2Array([c0 + Vector2(0, -27), c0 + Vector2(23, 0), c0 + Vector2(0, 27), c0 + Vector2(-23, 0)])
			b.draw_colored_polygon(dm, Color(0.03, 0.035, 0.04, 0.82))
			var d2 := dm.duplicate()
			d2.append(dm[0])
			b.draw_polyline(d2, GOLD, 2.0, true)
			var ch := PackedVector2Array([c0 + Vector2(-dir * 5.0, -9), c0 + Vector2(dir * 5.0, 0), c0 + Vector2(-dir * 5.0, 9)])
			b.draw_polyline(ch, Color(CYAN, 0.3), 7.0, true)
			b.draw_polyline(ch, CYAN, 3.0, true))
		add_child(b)
		var step: int = d
		DZUI.hit(b, func(): go(step))

func _marcas() -> void:
	marks = Control.new()
	marks.position = Vector2(_r.position.x, _r.end.y + 16.0)
	marks.size = Vector2(_r.size.x, 8)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(func():
		var n := cards.size()
		if n < 2:
			return
		var wl := 46.0
		var ws := 20.0
		var gap := 9.0
		var x := (marks.size.x - (wl + ws * (n - 1) + gap * (n - 1))) * 0.5
		var fr := clampf(float(Time.get_ticks_msec() - _ms) / 1000.0 / TROCA, 0.0, 1.0)
		for i in n:
			var ww := wl if i == idx else ws
			marks.draw_rect(Rect2(x - 1, 1, ww + 2, 7), Color(0, 0, 0, 0.35))
			marks.draw_rect(Rect2(x, 2, ww, 5), Color(1, 1, 1, 0.35))
			if i == idx:
				marks.draw_rect(Rect2(x, 2, ww * fr, 5), GOLD)
			x += ww + gap)
	add_child(marks)

# ---------- conteúdo do card ----------
func _show(i: int, dir: int) -> void:
	idx = i
	_ms = Time.get_ticks_msec()
	var nb := Control.new()
	nb.size = _r.size
	nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(nb)
	card.move_child(nb, 1)                 # entre a sombra e a moldura
	_build(nb, cards[i])
	if dir == 0:
		if body:
			body.queue_free()
		body = nb
		return
	_busy = true
	var old := body
	body = nb
	nb.modulate.a = 0.0
	nb.position.x = 50.0 * dir
	var tw := create_tween().set_parallel(true)
	tw.tween_property(nb, "modulate:a", 1.0, 0.25)
	tw.tween_property(nb, "position:x", 0.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(old, "modulate:a", 0.0, 0.18)
	tw.tween_property(old, "position:x", -50.0 * dir, 0.22)
	tw.chain().tween_callback(func():
		old.queue_free()
		_busy = false)

func _tex(p: String) -> Texture2D:
	if p == "" or not ResourceLoader.exists(p):
		return null
	if not _bans.has(p):
		var t: Texture2D = null
		if p in _pedidos:
			_pedidos.remove_at(_pedidos.find(p))
			t = ResourceLoader.load_threaded_get(p) as Texture2D
		_bans[p] = t if t else load(p)
	return _bans[p]

## pedido em segundo plano que não chegou a aparecer: busca e solta (senão fica preso no carregador)
func _exit_tree() -> void:
	for p in _pedidos:
		ResourceLoader.load_threaded_get(p)
	_pedidos.clear()

func _build(nb: Control, C: Dictionary) -> void:
	var s := _r.size
	var R := Rect2(Vector2.ZERO, s)
	var ban := _tex(String(C.get("banner", "")))
	var img: Texture2D = null if ban else _tex(String(C.get("img", "")))
	var arte := Control.new()
	arte.size = s
	arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arte.draw.connect(func():
		var poly := _cut(R, CORTE)
		if ban:
			arte.draw_colored_polygon(poly, Color.WHITE, _uv_cobre(poly, R, ban.get_size()), ban)
		else:
			# sem banner: fundo escuro com brilho ciano e a ilustração antiga do lado esquerdo
			arte.draw_colored_polygon(poly, Color(0.02, 0.07, 0.08))
			var L := Rect2(0, 0, s.x * 0.48, s.y)
			var pl := PackedVector2Array([Vector2(CORTE, 0), Vector2(L.end.x, 0), Vector2(L.end.x, s.y), Vector2(CORTE, s.y),
				Vector2(0, s.y - CORTE), Vector2(0, CORTE)])
			for k in [[0.5, 0.10], [0.34, 0.12], [0.2, 0.14]]:
				arte.draw_circle(Vector2(L.size.x * 0.5, s.y * 0.45), s.y * float(k[0]), Color(0.15, 0.75, 0.85, float(k[1])))
			if img:
				arte.draw_colored_polygon(pl, Color.WHITE, _uv_cobre(pl, L, img.get_size(), Vector2(0.5, 0.2)), img)
		# degradê escuro do lado do texto
		var uv := PackedVector2Array()
		for p in poly:
			uv.append(p / s)
		arte.draw_colored_polygon(poly, Color.WHITE, uv, _grad))
	nb.add_child(arte)
	# texto à direita: tag, título em ouro, subtítulo, divisória e descrição (bloco centrado na altura)
	var tx0 := s.x * 0.555
	var tw := s.x - tx0 - 30.0
	var col := Control.new()
	col.position = Vector2(tx0, 0)
	col.size = Vector2(tw, s.y)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nb.add_child(col)
	var y := 0.0
	var fs_tag := int(clampf(s.y * 0.046, 14.0, 24.0))
	var tag := DZUI.label(col, _spaced(Game.tu(String(C.tag))), Vector2(0, y), fs_tag, CYAN, false, true)
	tag.size = Vector2(tw, fs_tag * 1.4)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tagw := tag.get_theme_font("font").get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_tag).x
	var tl := Control.new()
	tl.position = Vector2(0, y + fs_tag * 0.72)
	tl.size = Vector2(tw, 2)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.draw.connect(func():
		var m := tw * 0.5
		var hw := tagw * 0.5 + 14.0
		var lw := minf(70.0, m - hw - 4.0)
		if lw < 12.0:
			return
		for sd in [-1.0, 1.0]:
			var a := Vector2(m + sd * hw, 0)
			tl.draw_line(a, a + Vector2(sd * lw, 0), Color(CYAN, 0.7), 1.5, true)
			tl.draw_line(a + Vector2(sd * 3, -4), a + Vector2(sd * 9, 0), Color(CYAN, 0.9), 1.5, true)
			tl.draw_line(a + Vector2(sd * 3, 4), a + Vector2(sd * 9, 0), Color(CYAN, 0.9), 1.5, true))
	col.add_child(tl)
	y += fs_tag * 1.4 + 4.0
	# título grande em ouro (diminui até caber)
	var tsize := int(clampf(s.y * 0.17, 40.0, 104.0))
	var f: Font = Game.font_title
	var twid := f.get_string_size(Game.t(String(C.title)), HORIZONTAL_ALIGNMENT_LEFT, -1, tsize).x + 16.0
	if twid > tw * 0.96:
		tsize = int(tsize * tw * 0.96 / twid)
	var ttl := DZUI.label(col, String(C.title), Vector2(0, y), tsize, Color.WHITE, true)
	ttl.size = Vector2(tw, tsize * 1.22)
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02))
	ttl.add_theme_constant_override("outline_size", maxi(4, tsize / 11))
	ttl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	ttl.add_theme_constant_override("shadow_offset_y", maxi(3, tsize / 16))
	var sm := ShaderMaterial.new()
	sm.shader = GOLD_SH
	sm.set_shader_parameter("height", tsize * 1.2)
	sm.set_shader_parameter("y0", tsize * 0.05)
	ttl.material = sm
	y += tsize * 1.22
	if String(C.get("sub", "")) != "":
		var fs_sub := int(clampf(s.y * 0.042, 13.0, 21.0))
		var sb := DZUI.label(col, _spaced(Game.tu(String(C.sub))), Vector2(0, y), fs_sub, Color(GOLD, 0.9), false, true)
		sb.size = Vector2(tw, fs_sub * 1.4)
		sb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		y += fs_sub * 1.4
	# divisória com caveira
	var ic := clampf(s.y * 0.062, 20.0, 34.0)
	var dv := Control.new()
	dv.position = Vector2(0, y + 6.0 + ic * 0.5)
	dv.size = Vector2(tw, 2)
	dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.draw.connect(func():
		var m := tw * 0.5
		var lw := minf(170.0, m - ic)
		for sd in [-1.0, 1.0]:
			dv.draw_line(Vector2(m + sd * ic * 0.9, 0), Vector2(m + sd * lw, 0), Color(GOLD, 0.8), 1.5, true)
			var p := Vector2(m + sd * (ic * 0.9 + 10.0), 0)
			dv.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -3.5), p + Vector2(sd * 8, 0), p + Vector2(0, 3.5)]), GOLD))
	col.add_child(dv)
	DZUI.icon(col, "skull", Vector2(tw * 0.5 - ic * 0.5, y + 6.0), ic, GOLD)
	y += ic + 18.0
	# descrição (letra diminui até caber no que sobra)
	var fs := int(clampf(s.y * 0.041, 13.0, 21.0))
	var ds := DZUI.label(col, _cola(Game.t(String(C.text))), Vector2(6, y), fs, Color(0.88, 0.92, 0.94), false, true)
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ds.custom_minimum_size = Vector2(tw - 12, 0)
	ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ds.add_theme_constant_override("line_spacing", 3)
	ds.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	ds.add_theme_constant_override("shadow_offset_y", 2)
	var avail := s.y - 34.0 - y
	var fnt := ds.get_theme_font("font")
	var th := 0.0
	while fnt:
		var lh := fnt.get_height(fs)
		th = fnt.get_multiline_string_size(ds.text, HORIZONTAL_ALIGNMENT_CENTER, tw - 12, fs).y
		var nl := maxi(1, roundi(th / lh))
		th += float(nl - 1) * 3.0
		if th <= avail or fs <= 12:
			break
		fs -= 1
	ds.add_theme_font_size_override("font_size", fs)
	ds.size = Vector2(tw - 12, th)
	# centra o bloco todo na altura do card
	col.position.y = roundf(maxf(18.0, (s.y - (y + th)) * 0.5))

func _spaced(t: String) -> String:
	var out := ""
	for i in t.length():
		out += t[i] + (" " if i < t.length() - 1 else "")
	return out

# ---------- ações ----------
func go(step: int) -> void:
	if _busy or _foi or cards.size() < 2:
		return
	_show(posmod(idx + step, cards.size()), step)

## arrastar o dedo no card: para a esquerda passa para o próximo, para a direita volta
func _toque(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_x0 = e.position.x
		elif _x0 >= 0.0:
			var dx: float = e.position.x - _x0
			_x0 = -1.0
			if absf(dx) > 40.0:
				go(-1 if dx > 0.0 else 1)


## a linha não termina com um número, uma letra solta ou uma palavrinha com maiúscula ("em 1 Cartão", "As chances"):
## o espaço depois deles vira espaço que não quebra
static var _re_cola: RegEx = null

static func _cola(t: String) -> String:
	if _re_cola == null:
		_re_cola = RegEx.create_from_string("(?<=^|\\s)(\\d+|[A-ZÀ-ÖØ-Þ]\\S?|\\S) ")
	if not _re_cola.is_valid():
		return t
	var r := _re_cola.sub(t, "$1\u00a0", true)
	# a última palavra não fica sozinha na linha de baixo
	var i := r.strip_edges().rfind(" ")
	return r if i <= 0 else r.substr(0, i) + "\u00a0" + r.substr(i + 1)
