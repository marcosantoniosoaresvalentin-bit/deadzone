## MISSÕES (tela cheia, por cima do lobby).
##  - em cima: voltar, título e o saldo (moedas DZ e dinheiro, com o "+" da loja);
##  - esquerda: abas Diárias, Semanais e Desafios (com aviso do que dá para receber);
##  - faixa: nome da aba, tempo real até renovar, estrelas (0 a 100) e as 5 caixas na barra;
##  - lista: cada missão com o progresso, as estrelas e IR / RECEBER / concluída;
##  - embaixo: aviso e RECEBER TUDO.
## Tocar numa caixa abre a CAIXA DE MISSÕES (caixa grande, as 5 caixas embaixo com Coletada / Resgatar / Bloqueada).
## As regras e o progresso ficam em missions.gd.
extends CanvasLayer

const MS := preload("res://scripts/missions.gd")
const YEL := Color(1.0, 0.79, 0.2)
const DARK := Color("1a1405")
const CARD := Color(0.05, 0.055, 0.065, 0.86)
const GREY := Color(0.68, 0.7, 0.75)
const TAB_INFO := {
	"d": ["Diárias", "MISSÕES", "DIÁRIAS", "Complete as missões de hoje e ganhe dinheiro e XP do passe.", "missions"],
	"w": ["Semanais", "MISSÕES", "SEMANAIS", "Missões maiores da semana, com caixas mais valiosas.", "trophy"],
	"c": ["Desafios", "DESAFIOS", "DA CONTA", "Metas de toda a sua carreira. Não renovam.", "star"],
}

var lobby
var tab := "d"
var root: Control
var _vs := Vector2.ZERO
var _content: Control
var _tabs := {}
var _wallet_lbl := {}
var _timer_lbl: Label
var _pulse: Array = []
var _t := 0.0
var _sec := 0.0
var _key := ""
var _ov: CanvasLayer          # caixa de missões aberta
var _ov_sel := 0
var _ov_big: TextureRect
var _ov_rays: Control
var _toast: Panel

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	if lobby:
		lobby.ui.visible = false
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = false
		if lobby.chat:
			lobby.chat.visible = false
	_backdrop()
	_header()
	_side()
	_content = Control.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_content)
	_toast = _make_toast(root)
	_key = _period_key()
	_build()
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)

func close() -> void:
	if lobby:
		lobby.ui.visible = true
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = true
		if lobby.chat:
			lobby.chat.visible = true
		lobby._refresh()
	queue_free()

func _period_key() -> String:
	return "%d_%d" % [MS.day_key(), MS.week_key()]

func _process(dt: float) -> void:
	_t += dt
	_wallet_lbl.dz.text = _fmt(int(Game.profile.get("dz", 0))) + " DZ"
	_wallet_lbl.din.text = _fmt(int(Game.profile.coins))
	for c in _pulse:
		if is_instance_valid(c):
			(c as Control).scale = Vector2.ONE * (1.0 + 0.06 * sin(_t * 5.0))
	_sec -= dt
	if _sec <= 0.0:
		_sec = 1.0
		if _timer_lbl and is_instance_valid(_timer_lbl):
			_timer_lbl.text = MS.left_text(tab)
		# virou o dia (ou a semana) com a tela aberta: missões novas
		if _period_key() != _key:
			_key = _period_key()
			_build()
	if _ov and is_instance_valid(_ov):
		if _ov_rays:
			_ov_rays.rotation = _t * 0.12
		if _ov_big:
			_ov_big.position.y = _ov_big.get_meta("y0", 0.0) + sin(_t * 1.6) * 6.0

# ---------------- peças ----------------
static func _fmt(v: int) -> String:
	return MS._num(v)

func _box(parent: Control, pos: Vector2, sz: Vector2, col: Color, r := 10, border := Color(0, 0, 0, 0), bw := 0) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(r)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

func _img(parent: Control, path: String, pos: Vector2, sz: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = pos
	t.size = sz
	t.pivot_offset = sz * 0.5
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

func _lbl(parent: Control, text: String, pos: Vector2, size: int, col: Color, title := false, w := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := DZUI.label(parent, text, pos, size, col, title, not title)
	if w > 0.0:
		l.size.x = w
		l.horizontal_alignment = align
	return l

## botão inclinado (paralelogramo), o estilo dos botões grandes
func _skew(parent: Control, pos: Vector2, sz: Vector2, col: Color, text: String, tcol: Color, cb: Callable, icon := "", som := "toque") -> Control:
	var c := Control.new()
	c.position = pos
	c.size = sz
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	var k := sz.y * 0.28
	c.draw.connect(func():
		c.draw_colored_polygon(PackedVector2Array([Vector2(k, 0), Vector2(sz.x, 0), Vector2(sz.x - k, sz.y), Vector2(0, sz.y)]), col)
		c.draw_polyline(PackedVector2Array([Vector2(k, 0), Vector2(sz.x, 0), Vector2(sz.x - k, sz.y), Vector2(0, sz.y), Vector2(k, 0)]), Color(1, 1, 1, 0.25), 1.5, true))
	var tx := 0.0
	var tw := sz.x
	if icon != "":
		DZUI.icon(c, icon, Vector2(k + 16, (sz.y - 28) * 0.5), 28, tcol)
		tx = k + 48
		tw = sz.x - tx - k
	var l := _lbl(c, text, Vector2(tx, 0), int(sz.y * 0.5), tcol, true, tw, HORIZONTAL_ALIGNMENT_CENTER)
	l.size.y = sz.y
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if cb.is_valid():
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		DZUI.hit(c, cb, som)
	return c

func _make_toast(parent: Control) -> Panel:
	var t := _box(parent, Vector2((_vs.x - 520) * 0.5, _vs.y * 0.5 - 45), Vector2(520, 90), Color(0.08, 0.06, 0.02, 0.97), 12, YEL, 3)
	t.modulate.a = 0.0
	var l := _lbl(t, "", Vector2(0, 18), 40, YEL, true, 520, HORIZONTAL_ALIGNMENT_CENTER)
	l.name = "L"
	return t

func _say(t: String) -> void:
	var tt: Panel = _toast
	if _ov and is_instance_valid(_ov):
		tt = _ov.get_meta("toast")
	(tt.get_node("L") as Label).text = t
	var old = tt.get_meta("tw") if tt.has_meta("tw") else null
	if old and (old as Tween).is_valid():
		(old as Tween).kill()
	tt.modulate.a = 1.0
	tt.scale = Vector2.ONE * 0.8
	tt.pivot_offset = tt.size * 0.5
	var tw := tt.create_tween()
	tw.tween_property(tt, "scale", Vector2.ONE, 0.15)
	tw.tween_interval(1.4)
	tw.tween_property(tt, "modulate:a", 0.0, 0.4)
	tt.set_meta("tw", tw)

static func _rew_text(din: int) -> String:
	return "+ $ %s" % MS._num(din)

# ---------------- fundo e topo ----------------
## a nossa imagem do jogo (pôr do sol, avião, paraquedas) bem escura por baixo de tudo
func _backdrop() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/load1.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.42, 0.4, 0.4)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(deco)
	deco.draw.connect(func():
		var W := _vs.x
		var H := _vs.y
		# escurece da esquerda para a direita e embaixo (o texto fica legível)
		for i in 24:
			var a := 0.55 * (1.0 - i / 24.0)
			deco.draw_rect(Rect2(i * W / 48.0, 0, W / 48.0 + 1, H), Color(0, 0, 0, a))
		for i in 12:
			deco.draw_rect(Rect2(0, H - (i + 1) * 14.0, W, 14), Color(0, 0, 0, 0.05))
		deco.draw_rect(Rect2(0, 0, W, 74), Color(0, 0, 0, 0.55))
		deco.draw_rect(Rect2(0, 74, W, 2), Color(1.0, 0.79, 0.2, 0.55)))

func _header() -> void:
	var back := _box(root, Vector2(16, 12), Vector2(54, 50), Color(1, 1, 1, 0.07), 8, Color(1, 1, 1, 0.15), 1)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	DZUI.icon(back, "back", Vector2(12, 9), 30)
	DZUI.hit(back, close, "fechar")
	_box(root, Vector2(84, 16), Vector2(5, 42), YEL, 2)
	DZUI.label(root, "MISSÕES", Vector2(100, 6), 44, Color.WHITE, true)
	var items := [["res://assets/ui/moeda_dz_loja.png", "dz"], ["res://assets/ui/dinheiro.png", "din"]]
	for i in items.size():
		var e: Array = items[i]
		var p := _box(root, Vector2(_vs.x - 470 + i * 232, 14), Vector2(216, 46), Color(0.03, 0.03, 0.04, 0.8), 23, Color(1, 1, 1, 0.16), 1)
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		_img(p, e[0], Vector2(2, 1), Vector2(44, 44))
		_wallet_lbl[e[1]] = DZUI.label(p, "", Vector2(52, 7), 22, Color.WHITE, true)
		var plus := _box(p, Vector2(174, 7), Vector2(32, 32), YEL, 16)
		DZUI.icon(plus, "plus", Vector2(7, 7), 18, DARK)
		var tb: String = e[1]
		DZUI.hit(p, func(): _open_shop(tb), "abrir")

func _open_shop(t: String) -> void:
	preload("res://scripts/shop.gd").open_recarga(self, t)

## abas da esquerda
func _side() -> void:
	var y := 92.0
	for t in MS.TABS:
		var b := _box(root, Vector2(16, y), Vector2(214, 84), CARD, 6, Color(1, 1, 1, 0.08), 1)
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		var ic := DZUI.icon(b, TAB_INFO[t][4], Vector2(22, 21), 42)
		var l := _lbl(b, TAB_INFO[t][0], Vector2(80, 22), 30, Color.WHITE, true)
		DZUI.cabe(l, b.size.x - 88, 0.5)
		var badge := _box(b, Vector2(186, -8), Vector2(30, 30), Color(0.86, 0.12, 0.12), 15, Color(1, 1, 1, 0.9), 2)
		var bl := _lbl(badge, "", Vector2(0, 2), 17, Color.WHITE, true, 30, HORIZONTAL_ALIGNMENT_CENTER)
		var tt: String = t
		DZUI.hit(b, func(): _select(tt), "aba")
		_tabs[t] = {"b": b, "ic": ic, "l": l, "badge": badge, "bl": bl}
		y += 94.0

func _select(t: String) -> void:
	if t == tab:
		return
	tab = t
	_build()

func _paint_tabs() -> void:
	for t in _tabs:
		var e: Dictionary = _tabs[t]
		var on: bool = t == tab
		var sb: StyleBoxFlat = (e.b as Panel).get_theme_stylebox("panel")
		sb.bg_color = YEL if on else CARD
		sb.border_color = Color(1, 0.92, 0.6) if on else Color(1, 1, 1, 0.08)
		(e.ic as TextureRect).modulate = DARK if on else Color(1, 1, 1, 0.8)
		(e.l as Label).add_theme_color_override("font_color", DARK if on else Color(1, 1, 1, 0.85))
		var n := MS.claimable(t)
		(e.badge as Panel).visible = n > 0
		(e.bl as Label).text = str(n)

# ---------------- conteúdo da aba ----------------
func _build() -> void:
	_pulse.clear()
	for c in _content.get_children():
		c.queue_free()
	_paint_tabs()
	var X0 := 250.0
	var W := _vs.x - X0 - 16.0
	_banner(Vector2(X0, 92), Vector2(W, 150))
	_list(Vector2(X0, 254), Vector2(W, _vs.y - 254 - 76))
	_footer(X0, W)

func _banner(pos: Vector2, sz: Vector2) -> void:
	var b := _box(_content, pos, sz, Color(0.03, 0.035, 0.045, 0.82), 6, Color(1, 1, 1, 0.1), 1)
	_box(b, Vector2(0, 0), Vector2(6, sz.y), YEL, 2)
	var I: Array = TAB_INFO[tab]
	# título em duas cores: a ordem das palavras vem da tradução ("*" marca a parte amarela)
	var tls: Array[Label] = []
	var am := false
	for seg in Game.t("%s *%s*" % [I[1], I[2]]).split("*"):
		var s := String(seg).strip_edges()
		if s != "":
			var l := _lbl(b, s, Vector2(26, 8), 50, YEL if am else Color.WHITE, true)
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			tls.append(l)
		am = not am
	var tw := -12.0
	for l in tls:
		tw += l.get_minimum_size().x + 12.0
	var tmax := maxf(sz.x * 0.47, 430.0) - 40.0
	var fs := 50 if tw <= tmax else maxi(28, int(50.0 * tmax / tw))
	var tx := 26.0
	for l in tls:
		if fs != 50:
			l.add_theme_font_size_override("font_size", fs)
			l.position.y = 8.0 + (50 - fs) * 0.6
		l.position.x = tx
		tx += l.get_minimum_size().x + 12.0
	DZUI.cabe(_lbl(b, I[3], Vector2(26, 74), 16, Color(1, 1, 1, 0.85)), maxf(sz.x * 0.47, 430.0) - 36.0)
	if tab != "c":
		DZUI.icon(b, "clock", Vector2(26, 106), 24, Color.WHITE)
		var rl := _lbl(b, "Renova em:", Vector2(58, 104), 19, Color.WHITE)
		_timer_lbl = _lbl(b, MS.left_text(tab), Vector2(64 + rl.get_minimum_size().x, 104), 19, YEL)
	else:
		_timer_lbl = null
		DZUI.icon(b, "medal", Vector2(26, 106), 24, YEL)
		_lbl(b, "Progresso permanente", Vector2(58, 104), 19, YEL)
	# estrelas + barra com as 5 caixas
	var st := MS.stars(tab)
	var bx := maxf(sz.x * 0.47, 430.0)
	var medal := Control.new()
	medal.position = Vector2(bx, 12)
	medal.size = Vector2(96, 96)
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(medal)
	medal.draw.connect(func():
		var c := Vector2(48, 48)
		for i in 10:
			var a := TAU * i / 10.0
			medal.draw_colored_polygon(PackedVector2Array([c + Vector2(cos(a), sin(a)) * 47, c + Vector2(cos(a + 0.2), sin(a + 0.2)) * 36, c + Vector2(cos(a - 0.2), sin(a - 0.2)) * 36]), Color(0.55, 0.36, 0.12))
		medal.draw_circle(c, 38, Color(0.32, 0.2, 0.08))
		medal.draw_circle(c, 33, Color(0.12, 0.09, 0.05))
		medal.draw_arc(c, 36, 0, TAU, 48, YEL, 2.0, true))
	DZUI.icon(medal, "star", Vector2(22, 22), 52, YEL)
	var sl := _lbl(b, "%d / 100" % st, Vector2(bx - 12, 110), 24, Color.WHITE, true, 120, HORIZONTAL_ALIGNMENT_CENTER)
	sl.add_theme_color_override("font_color", YEL if st > 0 else Color.WHITE)
	var x0 := bx + 96.0
	var x1 := sz.x - 50.0
	var by := 80.0
	_box(b, Vector2(x0, by), Vector2(x1 - x0, 10), Color(0, 0, 0, 0.6), 5, Color(1, 1, 1, 0.12), 1)
	if st > 0:
		_box(b, Vector2(x0, by), Vector2((x1 - x0) * st / 100.0, 10), YEL, 5)
	for i in 5:
		var cx: float = x0 + (x1 - x0) * MS.BOX_AT[i] / 100.0
		var s := MS.box_state(tab, i)
		var holder := Control.new()
		holder.position = Vector2(cx - 40, 2)
		holder.size = Vector2(80, 72)
		holder.pivot_offset = Vector2(40, 40)
		holder.mouse_filter = Control.MOUSE_FILTER_STOP
		b.add_child(holder)
		if s == 1:
			holder.draw.connect(func():
				for k in 6:
					holder.draw_circle(Vector2(40, 40), 40.0 - k * 5.0, Color(1, 0.8, 0.25, 0.05 + k * 0.02)))
			_pulse.append(holder)
		var im := _img(holder, "res://assets/ui/missoes/caixa_%d.png" % i, Vector2(4, 6), Vector2(72, 64))
		if s == 0:
			im.modulate = Color(0.42, 0.42, 0.45)
			DZUI.icon(holder, "lock", Vector2(56, 46), 18, Color(1, 1, 1, 0.85))
		elif s == 2:
			im.modulate = Color(0.75, 0.75, 0.75)
			var ck := _box(holder, Vector2(54, 44), Vector2(22, 22), Color(0.2, 0.65, 0.3), 11, Color.WHITE, 1)
			DZUI.icon(ck, "check", Vector2(3, 3), 16)
		_box(b, Vector2(cx - 2, by - 3), Vector2(4, 16), YEL if st >= MS.BOX_AT[i] else Color(1, 1, 1, 0.3), 2)
		_lbl(b, str(MS.BOX_AT[i]), Vector2(cx - 30, by + 16), 20, YEL if st >= MS.BOX_AT[i] else Color(1, 1, 1, 0.8), true, 60, HORIZONTAL_ALIGNMENT_CENTER)
		var ii := i
		DZUI.hit(holder, func(): open_box(ii))

func _list(pos: Vector2, sz: Vector2) -> void:
	var sc := ScrollContainer.new()
	sc.position = pos
	sc.size = sz
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.add_child(sc)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(sz.x - 10, 0)
	vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)
	var L := MS.missions(tab)
	for i in L.size():
		_row(vb, i, L[i], sz.x - 10)

func _row(vb: Control, i: int, m: Dictionary, w: float) -> void:
	var h := 76.0
	var r := Control.new()
	r.custom_minimum_size = Vector2(w, h)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	vb.add_child(r)
	var ready_: bool = m.done and not m.got
	_box(r, Vector2.ZERO, Vector2(w, h), Color(0.04, 0.045, 0.055, 0.86) if not ready_ else Color(0.16, 0.12, 0.03, 0.9), 6,
		YEL if ready_ else Color(1, 1, 1, 0.07), 2 if ready_ else 1)
	if ready_ or m.got:
		_box(r, Vector2(0, 0), Vector2(5, h), YEL if ready_ else Color(0.3, 0.75, 0.4), 2)
	var it := _box(r, Vector2(5, 0), Vector2(84, h), Color(1, 1, 1, 0.045), 4)
	DZUI.icon(it, String(m.ic), Vector2(20, 16), 44, YEL if ready_ else Color(1, 1, 1, 0.9))
	var tw := w - 520.0
	var tl := _lbl(r, String(m.txt), Vector2(108, 9), 20, Color.WHITE if not m.got else Color(1, 1, 1, 0.55))
	tl.size.x = tw + 120
	tl.clip_text = true
	var pv := "%s / %s" % [MS._num(int(m.v)), MS._num(int(m.n))]
	var pl := _lbl(r, pv, Vector2(108, 42), 17, YEL if m.done else GREY, true)
	var px := 108.0 + maxf(pl.get_minimum_size().x + 16, 90.0)
	var pw := maxf(tw - (px - 108.0) + 60, 80.0)
	_box(r, Vector2(px, 52), Vector2(pw, 7), Color(0, 0, 0, 0.6), 3, Color(1, 1, 1, 0.1), 1)
	var f := float(m.v) / maxf(1.0, float(m.n))
	if f > 0.0:
		_box(r, Vector2(px, 52), Vector2(pw * f, 7), YEL if not m.got else Color(0.3, 0.75, 0.4), 3)
	# estrelas
	var sx := w - 330.0
	var sp := _box(r, Vector2(sx, 16), Vector2(96, 44), Color(0, 0, 0, 0.35), 6)
	DZUI.icon(sp, "star", Vector2(6, 4), 36, YEL)
	_lbl(sp, str(int(m.stars)), Vector2(48, 6), 26, Color.WHITE, true)
	# botão
	var bpos := Vector2(w - 206, 12)
	var bsz := Vector2(190, 52)
	if m.got:
		var d := _box(r, bpos, bsz, Color(0.2, 0.55, 0.3, 0.35), 6, Color(0.35, 0.8, 0.45, 0.7), 1)
		DZUI.icon(d, "check", Vector2(28, 13), 26, Color(0.6, 1, 0.65))
		_lbl(d, "CONCLUÍDA", Vector2(58, 9), 26, Color(0.75, 1, 0.8), true)
	elif ready_:
		var g := _box(r, bpos, bsz, YEL, 6, Color(1, 0.95, 0.7), 2)
		g.mouse_filter = Control.MOUSE_FILTER_STOP
		_lbl(g, "RECEBER", Vector2(0, 8), 30, DARK, true, bsz.x, HORIZONTAL_ALIGNMENT_CENTER)
		var ii := i
		DZUI.hit(g, func(): _claim_mission(ii), "premio")
	else:
		var g := _box(r, bpos, bsz, Color(1, 1, 1, 0.06), 6, Color(1, 1, 1, 0.6), 2)
		g.mouse_filter = Control.MOUSE_FILTER_STOP
		_lbl(g, "IR", Vector2(0, 8), 30, Color.WHITE, true, bsz.x, HORIZONTAL_ALIGNMENT_CENTER)
		DZUI.hit(g, _go, "abrir")

func _footer(X0: float, W: float) -> void:
	var y := _vs.y - 64.0
	var iw := X0 + W - 16.0 - 300.0
	var info := _box(_content, Vector2(16, y), Vector2(iw, 52), Color(0.03, 0.035, 0.045, 0.85), 6, Color(1, 1, 1, 0.08), 1)
	var ex := _box(info, Vector2(12, 9), Vector2(34, 34), YEL, 17)
	_lbl(ex, "!", Vector2(0, 0), 26, DARK, true, 34, HORIZONTAL_ALIGNMENT_CENTER)
	var msg := {"d": "Receba as 5 missões de hoje para liberar a Caixa Lendária.",
		"w": "Receba as 5 missões da semana para liberar a Caixa Lendária.",
		"c": "Cada desafio concluído dá 10 estrelas para as caixas dos desafios."}[tab] as String
	_lbl(info, msg, Vector2(58, 13), 18, Color.WHITE)
	var any := MS.claimable(tab) > 0
	_skew(_content, Vector2(X0 + W - 290, y - 2), Vector2(290, 56), YEL if any else Color(0.25, 0.26, 0.28, 0.9), "RECEBER TUDO",
		DARK if any else Color(1, 1, 1, 0.5), _claim_all if any else Callable(), "gift", "")

# ---------------- ações ----------------
## IR: volta ao lobby para jogar
func _go() -> void:
	close()

func _claim_mission(i: int) -> void:
	if MS.claim_mission(tab, i):
		var st := MS.stars(tab)
		_say(Game.t("+ %d ESTRELAS  ·  + %d XP DO PASSE") % [int(MS.missions(tab)[i].stars), int(load("res://scripts/battle_pass.gd").XP_MISSION.get(tab, 0))])
		_build()
		for k in 5:
			if MS.box_state(tab, k) == 1 and st >= MS.BOX_AT[k] and st - int(MS.missions(tab)[i].stars) < MS.BOX_AT[k]:
				_say(Game.t("%s LIBERADA") % Game.tu(MS.BOX_NAME[k]))

func _claim_all() -> void:
	var L := MS.missions(tab)
	var stars := 0
	for i in L.size():
		if L[i].done and not L[i].got and MS.claim_mission(tab, i):
			stars += int(L[i].stars)
	var cx := []
	for k in 5:
		if MS.claim_box(tab, k) >= 0:
			cx.append([MS.box_kind(tab, k), 1])
	_build()
	if stars > 0 or not cx.is_empty():
		DZUI.som("premio" if stars > 0 else "toque")   # as caixas têm os sons da tela delas
	if stars > 0:
		_say(Game.t("+ %d ESTRELAS") % stars)
	# caixas ganhas: cada uma com ABRIR ou OK (OK deixa no inventário)
	if not cx.is_empty():
		load("res://scripts/caixa_tela.gd").fila(self, cx, func(_a): _build())

# ---------------- CAIXA DE MISSÕES ----------------
func open_box(i: int) -> void:
	if _ov and is_instance_valid(_ov):
		_ov.queue_free()
	_ov_sel = i
	_ov = CanvasLayer.new()
	_ov.layer = 20
	add_child(_ov)
	_ov_draw()

func _ov_close() -> void:
	if _ov and is_instance_valid(_ov):
		_ov.queue_free()
	_ov = null
	_ov_big = null
	_ov_rays = null
	_build()

func _ov_draw() -> void:
	for c in _ov.get_children():
		c.queue_free()
	var W := _vs.x
	var H := _vs.y
	var R := Control.new()
	R.set_anchors_preset(Control.PRESET_FULL_RECT)
	R.mouse_filter = Control.MOUSE_FILTER_STOP
	_ov.add_child(R)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/load0.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.3, 0.28, 0.28)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	R.add_child(bg)
	var sel := _ov_sel
	var col: Color = MS.BOX_COL[sel]
	var cc := Vector2(W * 0.67, 196.0)
	# raios de luz girando atrás da caixa grande
	_ov_rays = Control.new()
	_ov_rays.position = cc
	_ov_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	R.add_child(_ov_rays)
	_ov_rays.draw.connect(func():
		for k in 14:
			var a := TAU * k / 14.0
			_ov_rays.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(cos(a - 0.07), sin(a - 0.07)) * 620, Vector2(cos(a + 0.07), sin(a + 0.07)) * 620]),
				Color(col.r, col.g, col.b, 0.07))
		for k in 10:
			_ov_rays.draw_circle(Vector2.ZERO, 230.0 - k * 20.0, Color(col.r, col.g, col.b, 0.035)))
	var shade := Control.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	R.add_child(shade)
	shade.draw.connect(func():
		for i in 16:
			shade.draw_rect(Rect2(i * W / 40.0, 0, W / 40.0 + 1, H), Color(0, 0, 0, 0.45 * (1.0 - i / 16.0)))
		for i in 10:
			shade.draw_rect(Rect2(0, H - (i + 1) * 26.0, W, 26), Color(0, 0, 0, 0.07)))
	# título
	var tt := Control.new()
	tt.position = Vector2(56, 34)
	tt.rotation = deg_to_rad(-4)
	tt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	R.add_child(tt)
	_lbl(tt, "CAIXA DE", Vector2(0, 0), 76, Color.WHITE, true)
	_lbl(tt, "MISSÕES", Vector2(0, 72), 96, YEL, true)
	var sub := {"d": "Missões diárias", "w": "Missões semanais", "c": "Desafios da conta"}[tab] as String
	var stripe := _box(tt, Vector2(0, 186), Vector2(470, 4), YEL, 2)
	stripe.modulate.a = 0.8
	_lbl(tt, sub + ": complete e ganhe recompensas!", Vector2(0, 196), 22, Color.WHITE)
	# caixa grande
	var bs := Vector2(330, 290)
	_ov_big = _img(R, "res://assets/ui/missoes/caixa_%d.png" % sel, cc - bs * 0.5, bs)
	_ov_big.set_meta("y0", _ov_big.position.y)
	var st0 := MS.box_state(tab, sel)
	if st0 == 0:
		_ov_big.modulate = Color(0.55, 0.55, 0.58)
	var nm := _lbl(R, MS.BOX_NAME[sel].to_upper(), Vector2(cc.x - 250, cc.y + bs.y * 0.5 - 16), 28, col, true, 500, HORIZONTAL_ALIGNMENT_CENTER)
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	nm.add_theme_constant_override("outline_size", 6)
	_lbl(R, "$ %s" % MS._num(int(MS.BOX_REW[tab][sel])), Vector2(cc.x - 250, cc.y + bs.y * 0.5 + 16), 21, Color.WHITE, true, 500, HORIZONTAL_ALIGNMENT_CENTER)
	# progresso
	var st := MS.stars(tab)
	var pg := _box(R, Vector2(50, 296), Vector2(520, 84), Color(0.03, 0.035, 0.045, 0.9), 6, Color(1, 1, 1, 0.12), 1)
	var sbx := _box(pg, Vector2(0, 0), Vector2(84, 84), Color(1, 1, 1, 0.05), 6)
	DZUI.icon(sbx, "star", Vector2(14, 14), 56, YEL)
	_lbl(pg, "Progresso de Missões", Vector2(102, 10), 21, Color.WHITE)
	_box(pg, Vector2(102, 48), Vector2(300, 16), Color(0, 0, 0, 0.6), 4, Color(1, 1, 1, 0.15), 1)
	if st > 0:
		_box(pg, Vector2(102, 48), Vector2(300 * st / 100.0, 16), YEL, 4)
	_lbl(pg, "%d / 100" % st, Vector2(410, 30), 34, Color.WHITE, true, 100, HORIZONTAL_ALIGNMENT_RIGHT)
	# as 5 caixas
	var gap := 40.0
	var cw := minf(220.0, (W - 100.0 - gap * 4) / 5.0)
	var tot := cw * 5 + gap * 4
	var x := (W - tot) * 0.5
	var y := H - 300.0
	for i in 5:
		_ov_card(R, Vector2(x, y), Vector2(cw, 206), i)
		if i < 4:
			var ar := Control.new()
			ar.position = Vector2(x + cw + 8, y + 84)
			ar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			R.add_child(ar)
			ar.draw.connect(func():
				ar.draw_polyline(PackedVector2Array([Vector2(6, 0), Vector2(20, 16), Vector2(6, 32)]), YEL, 5.0, true))
		x += cw + gap
	# barra de baixo
	var by := H - 76.0
	var info := _box(R, Vector2(40, by), Vector2(W - 80, 60), Color(0.02, 0.025, 0.03, 0.9), 6, Color(1, 0.79, 0.2, 0.35), 1)
	var ic := _box(info, Vector2(16, 14), Vector2(32, 32), Color(0, 0, 0, 0), 16, Color.WHITE, 2)
	_lbl(ic, "i", Vector2(0, 1), 22, Color.WHITE, true, 32, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl(info, "Complete mais missões para liberar caixas ainda melhores.", Vector2(64, 17), 19, Color.WHITE)
	_skew(R, Vector2(W - 380, by - 4), Vector2(330, 66), YEL, "VER MISSÕES  »", DARK, _ov_close, "", "fechar")
	# fechar
	var xb := _box(R, Vector2(W - 84, 0), Vector2(84, 74), Color(0.12, 0.13, 0.15, 0.92), 0, Color(1, 1, 1, 0.12), 1)
	xb.mouse_filter = Control.MOUSE_FILTER_STOP
	DZUI.icon(xb, "close", Vector2(20, 15), 44)
	DZUI.hit(xb, _ov_close, "fechar")
	# aviso por cima de tudo
	var toast := _make_toast(R)
	_ov.set_meta("toast", toast)

func _ov_card(R: Control, pos: Vector2, sz: Vector2, i: int) -> void:
	var s := MS.box_state(tab, i)
	var on := i == _ov_sel
	var col: Color = MS.BOX_COL[i]
	var c := _box(R, pos, sz, Color(0.05, 0.055, 0.065, 0.94), 6, YEL if (on or s == 1) else Color(1, 1, 1, 0.12), 3 if on else (2 if s == 1 else 1))
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	if s == 1:
		var gl := Control.new()
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(gl)
		gl.draw.connect(func():
			for k in 6:
				gl.draw_circle(Vector2(sz.x * 0.5, 70), 90.0 - k * 12.0, Color(1, 0.8, 0.25, 0.04 + k * 0.012)))
	var im := _img(c, "res://assets/ui/missoes/caixa_%d.png" % i, Vector2((sz.x - 150) * 0.5, 10), Vector2(150, 124))
	if s == 0:
		im.modulate = Color(0.5, 0.5, 0.52)
	if s == 1:
		_pulse.append(im)
	_lbl(c, MS.BOX_NAME[i], Vector2(0, 134), 22, Color.WHITE if s != 0 else Color(1, 1, 1, 0.75), true, sz.x, HORIZONTAL_ALIGNMENT_CENTER)
	var ii := i
	var fy := sz.y - 46.0
	if s == 2:
		var f := _box(c, Vector2(0, fy), Vector2(sz.x, 46), YEL, 4)
		var l := _lbl(f, "Coletada", Vector2(18, 6), 26, DARK, true, sz.x, HORIZONTAL_ALIGNMENT_CENTER)
		DZUI.icon(f, "check", Vector2(sz.x * 0.5 - l.get_minimum_size().x * 0.5 - 16, 11), 24, DARK)
	elif s == 1:
		var f := _box(c, Vector2(-6, fy - 6), Vector2(sz.x + 12, 58), YEL, 6, Color(1, 0.95, 0.7), 2)
		f.mouse_filter = Control.MOUSE_FILTER_STOP
		_lbl(f, "RESGATAR", Vector2(0, 8), 34, DARK, true, sz.x + 12, HORIZONTAL_ALIGNMENT_CENTER)
		DZUI.hit(f, func(): _ov_claim(ii))
	else:
		var f := _box(c, Vector2(0, fy), Vector2(sz.x, 46), Color(1, 1, 1, 0.07), 4)
		DZUI.icon(f, "lock", Vector2(sz.x * 0.5 - 70, 11), 24, Color(1, 1, 1, 0.75))
		_lbl(f, Game.t("%d estrelas") % MS.BOX_AT[i], Vector2(14, 8), 22, Color(1, 1, 1, 0.75), true, sz.x, HORIZONTAL_ALIGNMENT_CENTER)
	DZUI.hit(c, func():
		_ov_sel = ii
		_pulse.clear()
		_ov_draw())
	if on:
		_box(c, Vector2(sz.x * 0.5 - 30, -6), Vector2(60, 6), col, 3)

func _ov_claim(i: int) -> void:
	var din := MS.claim_box(tab, i)
	if din < 0:
		return
	# a caixa vai para o inventário e aparece com ABRIR ou OK
	load("res://scripts/caixa_tela.gd").ganhou(self, MS.box_kind(tab, i), 1, func(_a):
		if _ov and is_instance_valid(_ov):
			_ov_draw())
	_ov_sel = i
	_pulse.clear()
	_ov_draw()
	if _ov_big:
		_ov_big.scale = Vector2.ONE * 0.7
		var tw := create_tween()
		tw.tween_property(_ov_big, "scale", Vector2.ONE * 1.12, 0.18).set_trans(Tween.TRANS_BACK)
		tw.tween_property(_ov_big, "scale", Vector2.ONE, 0.2)
	var fl := ColorRect.new()
	fl.color = Color(1, 0.9, 0.6, 0.55)
	fl.set_anchors_preset(Control.PRESET_FULL_RECT)
	fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ov.add_child(fl)
	create_tween().tween_property(fl, "color:a", 0.0, 0.45)
