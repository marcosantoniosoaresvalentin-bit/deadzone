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
const TEMA = preload("res://scripts/ui_tema.gd")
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
var _sec_w := 0.0             # o saldo do cabeçalho confere 4 vezes por segundo
var _key := ""
var _ov: CanvasLayer          # caixa de missões aberta
var _ov_sel := 0
var _ov_big: TextureRect
var _ov_rays: Control
var _toast: Panel
var _x0 := 20.0               # bordas úteis da tela (área segura do celular)
var _x1 := 1260.0
var _cx := 256.0              # onde começa o conteúdo (depois das abas)

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = TEMA.tema()
	add_child(root)
	var area := TEMA.area_util(root)
	_x0 = area.position.x
	_x1 = area.end.x
	_cx = _x0 + 236.0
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
	TEMA.entrar(self)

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
	_sec_w -= dt
	if _sec_w <= 0.0:
		_sec_w = 0.25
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

func _box(parent: Control, pos: Vector2, sz: Vector2, caixa: StyleBox) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	p.add_theme_stylebox_override("panel", caixa)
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

## texto com as letras do tema (título: Anton; o resto: Roboto média)
func _lbl(parent: Control, text: String, pos: Vector2, size: int, col: Color, title := false, w := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := TEMA.rotulo(parent, "", "titulo_secao" if title else "corpo_medio", col)
	l.add_theme_font_size_override("font_size", size)
	l.position = pos
	if w > 0.0:
		l.size.x = w
		l.horizontal_alignment = align
	l.text = text
	return l

## botão do tema já no lugar (o tamanho dele, sem a altura mínima padrão)
func _btn(parent: Control, pos: Vector2, sz: Vector2, text: String, tipo: String, cb: Callable, som: String, fs := 26, icone := "") -> Button:
	var b := TEMA.botao(parent, text, cb, tipo, icone, som)
	b.custom_minimum_size = Vector2.ZERO
	# o texto não aumenta o botão (em outras línguas ele encolhe a letra e, no limite, termina em "…"); o tamanho
	# vem depois, senão o Godot já o esticou para o texto inteiro e não encolhe de volta
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size", fs)
	TEMA.caber(b, sz.x - 4.0 + _folga_icone(b))
	b.position = pos
	b.size = sz
	return b

## DZUI.cabe mede o ícone pelo tamanho da textura; no botão ele aparece com icon_max_width
static func _folga_icone(b: Button) -> float:
	var m := b.get_theme_constant("icon_max_width")
	if b.icon == null or m <= 0:
		return 0.0
	return maxf(0.0, b.icon.get_width() - m)

## aviso no meio da tela (a janela do tema, pequena)
func _make_toast(parent: Control) -> Panel:
	var t := _box(parent, Vector2((_vs.x - 580) * 0.5, _vs.y * 0.5 - 46), Vector2(580, 92), TEMA.caixa_janela())
	t.modulate.a = 0.0
	var l := _lbl(t, "", Vector2(20, 4), 32, TEMA.TEXTO, true, 540, HORIZONTAL_ALIGNMENT_CENTER)
	l.size.y = 84
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.name = "L"
	return t

func _say(t: String) -> void:
	var tt: Panel = _toast
	if _ov and is_instance_valid(_ov):
		tt = _ov.get_meta("toast")
	var l := tt.get_node("L") as Label
	l.add_theme_font_size_override("font_size", 32)
	l.text = t
	TEMA.caber(l, l.size.x)
	var old = tt.get_meta("tw") if tt.has_meta("tw") else null
	if old and (old as Tween).is_valid():
		(old as Tween).kill()
	tt.modulate.a = 1.0
	tt.scale = Vector2.ONE * 0.86
	tt.pivot_offset = tt.size * 0.5
	var tw := tt.create_tween()
	tw.tween_property(tt, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.4)
	tw.tween_property(tt, "modulate:a", 0.0, 0.4)
	tt.set_meta("tw", tw)

## fundo neutro das telas de progressão: grafite com degradê e uma textura de chapa bem fraca
static func _caixa_fundo() -> StyleBox:
	return TEMA.caixa_painel("escuro", {"chanfros": [0, 0, 0, 0], "borda": 0.0, "cor_topo": Color("161b1e"),
		"cor_base": Color("0b0d0f"), "hachura": 11.0, "hachura_larg": 1.0, "cor_hachura": Color(1, 1, 1, 0.016),
		"brilho_cor": Color(0.43, 0.49, 0.25, 0.06), "brilho_alt": 0.55, "margens": [0, 0]})

## degradê que mostra que a lista continua embaixo (não segura o toque)
func _degrade(parent: Control, pos: Vector2, sz: Vector2) -> void:
	var f := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(TEMA.GRAFITE, 0.0))
	gr.set_color(1, Color(TEMA.GRAFITE, 0.9))
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 32
	f.texture = gt
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.stretch_mode = TextureRect.STRETCH_SCALE
	f.position = pos
	f.size = sz
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(f)

static func _rew_text(din: int) -> String:
	return "+ $ %s" % MS._num(din)

# ---------------- fundo e topo ----------------
## fundo neutro (sem foto por trás: o texto das missões fica limpo)
func _backdrop() -> void:
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel", _caixa_fundo())
	root.add_child(bg)

## cabeçalho do tema: voltar, título e o saldo (moedas DZ e dinheiro, com o "+" da loja)
func _header() -> void:
	var cab := TEMA.cabecalho(root, "MISSÕES", close)
	var items := [["res://assets/ui/moeda_dz_loja.png", "dz"], ["res://assets/ui/dinheiro.png", "din"]]
	for e in items:
		var tb: String = e[1]
		var ch := TEMA.chip_moeda(cab.direita, load(String(e[0])), "", func(): _open_shop(tb), 200.0)
		_wallet_lbl[e[1]] = ch.valor

func _open_shop(t: String) -> void:
	preload("res://scripts/shop.gd").open_recarga(self, t)

## abas da esquerda (categorias do tema, num painel colado na borda)
func _side() -> void:
	var top := TEMA.ALT_CABECALHO
	var lat := Panel.new()
	lat.position = Vector2(0, top)
	lat.size = Vector2(_cx - 14.0, _vs.y - top - 80.0)
	lat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lat.add_theme_stylebox_override("panel", TEMA.caixa_painel_lateral(SIDE_LEFT))
	root.add_child(lat)
	var vb := VBoxContainer.new()
	vb.position = Vector2(_x0 - 4.0, top + 16.0)
	vb.size = Vector2(_cx - 14.0 - (_x0 - 4.0) - 14.0, 0)
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vb)
	for t in MS.TABS:
		var tt: String = t
		var b := TEMA.aba(vb, TAB_INFO[t][0], func(): _select(tt), TAB_INFO[t][4], true)
		b.custom_minimum_size.y = 64
		b.add_theme_font_size_override("font_size", 24)
		b.add_theme_constant_override("icon_max_width", 30)
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		TEMA.caber(b, vb.size.x + _folga_icone(b))
		var bd := TEMA.badge(b)
		_tabs[t] = {"b": b, "badge": bd}
	# as três abas com a mesma letra (a menor que coube; muda só em outras línguas)
	var fs := 24
	for t in _tabs:
		fs = mini(fs, (_tabs[t].b as Button).get_theme_font_size("font_size"))
	for t in _tabs:
		(_tabs[t].b as Button).add_theme_font_size_override("font_size", fs)

func _select(t: String) -> void:
	if t == tab:
		return
	tab = t
	_build()

func _paint_tabs() -> void:
	for t in _tabs:
		var e: Dictionary = _tabs[t]
		TEMA.marcar_aba(e.b as Button, t == tab)
		TEMA.badge_valor(e.badge as Control, MS.claimable(t))

# ---------------- conteúdo da aba ----------------
func _build() -> void:
	_pulse.clear()
	for c in _content.get_children():
		c.queue_free()
	_paint_tabs()
	var X0 := _cx
	var W := _x1 - X0
	var top := TEMA.ALT_CABECALHO + 12.0
	_banner(Vector2(X0, top), Vector2(W, 128))
	var ly := top + 128.0 + 12.0
	_list(Vector2(X0, ly), Vector2(W, _vs.y - ly - 82.0))
	_footer(X0, W)

func _banner(pos: Vector2, sz: Vector2) -> void:
	var b := TEMA.painel(_content, pos, sz, "destaque")
	var I: Array = TAB_INFO[tab]
	# título em duas cores: a ordem das palavras vem da tradução ("*" marca a parte de destaque)
	var tls: Array[Label] = []
	var am := false
	for seg in Game.t("%s *%s*" % [I[1], I[2]]).split("*"):
		var s := String(seg).strip_edges()
		if s != "":
			var l := _lbl(b, "", Vector2(26, 6), 44, TEMA.VERDE_CLARO if am else TEMA.TEXTO, true)
			l.add_theme_font_override("font", TEMA.fonte_titulo(2))
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			l.text = s
			tls.append(l)
		am = not am
	var tw := -12.0
	for l in tls:
		tw += l.get_minimum_size().x + 12.0
	var bx := maxf(sz.x * 0.47, 430.0)
	var tmax := bx - 50.0
	var fs := 44 if tw <= tmax else maxi(26, int(44.0 * tmax / tw))
	var tx := 26.0
	for l in tls:
		if fs != 44:
			l.add_theme_font_size_override("font_size", fs)
			l.position.y = 6.0 + (44 - fs) * 0.6
		l.position.x = tx
		tx += l.get_minimum_size().x + 12.0
	TEMA.caber(_lbl(b, I[3], Vector2(26, 62), 17, TEMA.TEXTO_2), bx - 46.0)
	if tab != "c":
		DZUI.icon(b, "clock", Vector2(26, 94), 22, TEMA.TEXTO_2)
		var rl := _lbl(b, "Renova em:", Vector2(56, 92), 18, TEMA.TEXTO)
		_timer_lbl = _lbl(b, MS.left_text(tab), Vector2(62 + rl.get_minimum_size().x, 92), 18, TEMA.VERDE_CLARO)
		_timer_lbl.add_theme_font_override("font", TEMA.fonte_corpo(700))
	else:
		_timer_lbl = null
		DZUI.icon(b, "medal", Vector2(26, 94), 22, TEMA.VERDE_CLARO)
		_lbl(b, "Progresso permanente", Vector2(56, 92), 18, TEMA.VERDE_CLARO)
	# estrelas (medalha) + barra com as 5 caixas
	var st := MS.stars(tab)
	var medal := Control.new()
	medal.position = Vector2(bx, 6)
	medal.size = Vector2(88, 88)
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(medal)
	var acesa := st > 0
	medal.draw.connect(func():
		var c := Vector2(44, 44)
		var o1 := PackedVector2Array()
		var o2 := PackedVector2Array()
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			o1.append(c + Vector2(cos(a), sin(a)) * 43.0)
			o2.append(c + Vector2(cos(a), sin(a)) * 35.0)
		medal.draw_colored_polygon(o1, TEMA.METAL_ESC)
		medal.draw_colored_polygon(o2, TEMA.GRAFITE)
		o1.append(o1[0])
		medal.draw_polyline(o1, Color(TEMA.METAL_CLARO, 0.55), 1.5, true)
		o2.append(o2[0])
		medal.draw_polyline(o2, Color(TEMA.VERDE_CLARO, 0.75) if acesa else Color(TEMA.METAL, 0.5), 2.0, true))
	DZUI.icon(medal, "star", Vector2(22, 22), 44, TEMA.AMBAR_CLARO if acesa else TEMA.TEXTO_3)
	var sl := _lbl(b, "%d / 100" % st, Vector2(bx - 16, 96), 22, TEMA.VERDE_CLARO if acesa else TEMA.TEXTO, true, 120, HORIZONTAL_ALIGNMENT_CENTER)
	sl.add_theme_font_override("font", TEMA.fonte_corpo(800))
	var x0 := bx + 104.0
	var x1 := sz.x - 44.0
	var by := 72.0
	var trilho := _box(b, Vector2(x0, by), Vector2(x1 - x0, 10), TEMA.caixa_barra_fundo())
	if st > 0:
		_box(trilho, Vector2.ZERO, Vector2((x1 - x0) * st / 100.0, 10), TEMA.caixa_barra_cheia(TEMA.VERDE_CLARO))
	for i in 5:
		var cx: float = x0 + (x1 - x0) * MS.BOX_AT[i] / 100.0
		var s := MS.box_state(tab, i)
		var chegou: bool = st >= MS.BOX_AT[i]
		var mk := ColorRect.new()
		mk.color = TEMA.VERDE_CLARO if chegou else Color(TEMA.METAL, 0.45)
		mk.position = Vector2(cx - 1.5, by - 3)
		mk.size = Vector2(3, 16)
		mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(mk)
		_lbl(b, str(MS.BOX_AT[i]), Vector2(cx - 30, by + 16), 18, TEMA.TEXTO if chegou else TEMA.TEXTO_2, true, 60, HORIZONTAL_ALIGNMENT_CENTER)
		var holder := Control.new()
		holder.position = Vector2(cx - 38, 0)
		holder.size = Vector2(76, 68)
		holder.pivot_offset = Vector2(38, 36)
		holder.mouse_filter = Control.MOUSE_FILTER_STOP
		b.add_child(holder)
		if s == 1:
			holder.draw.connect(func():
				for k in 6:
					holder.draw_circle(Vector2(38, 36), 38.0 - k * 5.0, Color(TEMA.AMBAR, 0.05 + k * 0.02)))
			_pulse.append(holder)
		var im := _img(holder, "res://assets/ui/missoes/caixa_%d.png" % i, Vector2(5, 4), Vector2(66, 58))
		if s == 0:
			im.modulate = Color(0.42, 0.42, 0.45)
			DZUI.icon(holder, "lock", Vector2(54, 44), 18, Color(TEMA.TEXTO, 0.85))
		elif s == 2:
			im.modulate = Color(0.75, 0.75, 0.75)
			var ck := _box(holder, Vector2(52, 42), Vector2(22, 22), TEMA.caixa_tag(TEMA.VERDE, {"chanfros": [5, 0, 5, 0], "margens": [0, 0]}))
			DZUI.icon(ck, "check", Vector2(3, 3), 16, TEMA.TEXTO)
		var ii := i
		var h := DZUI.hit(holder, func(): open_box(ii))
		if s != 1:
			TEMA.animar_toque(h, holder)

func _list(pos: Vector2, sz: Vector2) -> void:
	var sc := ScrollContainer.new()
	sc.position = pos
	sc.size = sz
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.add_child(sc)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(sz.x - 12, 0)
	vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)
	var L := MS.missions(tab)
	for i in L.size():
		_row(vb, i, L[i], sz.x - 12)
	# a lista passa da altura (os desafios): o degradê embaixo mostra que ela rola
	if L.size() * 84.0 - 8.0 > sz.y + 1.0:
		_degrade(_content, Vector2(pos.x, pos.y + sz.y - 28.0), Vector2(sz.x - 12, 28))

## uma missão: o ícone do tipo, o texto, o progresso com a barra, as estrelas e IR / RECEBER (ou o selo CONCLUÍDA)
func _row(vb: Control, i: int, m: Dictionary, w: float) -> void:
	var h := 76.0
	var r := Control.new()
	r.custom_minimum_size = Vector2(w, h)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	vb.add_child(r)
	var ready_: bool = m.done and not m.got
	var fundo: StyleBox
	if ready_:
		fundo = TEMA.caixa_painel("destaque", {"cor_faixa": TEMA.AMBAR, "cor_borda": Color(TEMA.AMBAR, 0.6),
			"cor_borda_base": Color(TEMA.AMBAR, 0.2), "brilho_cor": Color(TEMA.AMBAR, 0.1), "cantoneira": 0.0, "sombra": 0.0})
	elif m.got:
		fundo = TEMA.caixa_painel("escuro", {"faixa_lado": SIDE_LEFT, "faixa": 3.0, "cor_faixa": TEMA.OLIVA})
	else:
		fundo = TEMA.caixa_painel("normal", {"sombra": 0.0})
	_box(r, Vector2.ZERO, Vector2(w, h), fundo)
	var it := _box(r, Vector2(8, 8), Vector2(62, h - 16), TEMA.caixa_painel("escuro", {"chanfros": [8, 0, 8, 0]}))
	var icol := TEMA.AMBAR_CLARO if ready_ else (TEMA.VERDE_CLARO if m.got else TEMA.TEXTO)
	DZUI.icon(it, String(m.ic), Vector2(13, (h - 16 - 36) * 0.5), 36, icol)
	var tx := 88.0
	var tw := w - tx - 336.0
	var tl := _lbl(r, String(m.txt), Vector2(tx, 9), 19, TEMA.TEXTO if not m.got else TEMA.TEXTO_3)
	tl.size.x = tw
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	TEMA.caber(tl, tw, 0.8)
	var pv := "%s / %s" % [MS._num(int(m.v)), MS._num(int(m.n))]
	var pl := _lbl(r, pv, Vector2(tx, 42), 16, TEMA.VERDE_CLARO if m.done else TEMA.TEXTO_2)
	pl.add_theme_font_override("font", TEMA.fonte_corpo(800))
	var px := tx + maxf(pl.get_minimum_size().x + 14, 92.0)
	var pw := maxf(tx + tw - px, 80.0)
	var bc := TEMA.OLIVA if m.got else TEMA.VERDE_CLARO
	var bar := TEMA.barra(r, float(m.v), float(m.n), bc, 10.0)
	bar.position = Vector2(px, 48)
	bar.size = Vector2(pw, 10)
	# estrelas (a recompensa), à direita do texto
	var sx := w - 318.0
	var sp := _box(r, Vector2(sx, 14), Vector2(104, 48), TEMA.caixa_chip({"content_margin_left": 0.0, "content_margin_right": 0.0}))
	DZUI.icon(sp, "star", Vector2(12, 9), 30, TEMA.AMBAR_CLARO)
	var sl := _lbl(sp, str(int(m.stars)), Vector2(48, 0), 22, TEMA.TEXTO)
	sl.add_theme_font_override("font", TEMA.fonte_corpo(800))
	sl.size = Vector2(50, 48)
	sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# botão (ou o selo de concluída)
	var bpos := Vector2(w - 200, 12)
	var bsz := Vector2(188, 52)
	if m.got:
		var d := _box(r, bpos, bsz, TEMA.caixa_tag(TEMA.VERDE, {"chanfros": [10, 0, 10, 0], "margens": [0, 0],
			"cor_topo": Color("3d4b26"), "cor_base": Color("2a3419")}))
		var dl := _lbl(d, "CONCLUÍDA", Vector2(40, 0), 24, TEMA.VERDE_CLARO.lightened(0.2), true)
		dl.size = Vector2(bsz.x - 48, bsz.y)
		dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		TEMA.caber(dl, bsz.x - 52)
		DZUI.icon(d, "check", Vector2(12, 14), 24, TEMA.VERDE_CLARO)
	elif ready_:
		var ii := i
		_btn(r, bpos, bsz, "RECEBER", "principal", func(): _claim_mission(ii), "premio", 28)
	else:
		_btn(r, bpos, bsz, "IR", "secundario", _go, "abrir", 28)

func _footer(X0: float, W: float) -> void:
	var y := _vs.y - 66.0
	var bw := 300.0
	var iw := _x1 - _x0 - bw - 14.0
	var info := _box(_content, Vector2(_x0, y), Vector2(iw, 54), TEMA.caixa_painel("normal", {"sombra": 0.0}))
	DZUI.icon(info, "alert", Vector2(16, 13), 28, TEMA.TEXTO_2)
	var msg := {"d": "Receba as 5 missões de hoje para liberar a Caixa Lendária.",
		"w": "Receba as 5 missões da semana para liberar a Caixa Lendária.",
		"c": "Cada desafio concluído dá 10 estrelas para as caixas dos desafios."}[tab] as String
	var ml := _lbl(info, msg, Vector2(56, 0), 18, TEMA.TEXTO)
	ml.size = Vector2(iw - 70, 54)
	ml.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	TEMA.caber(ml, iw - 70, 0.75)
	var any := MS.claimable(tab) > 0
	var b := _btn(_content, Vector2(_x1 - bw, y - 6), Vector2(bw, 62), "RECEBER TUDO", "principal", _claim_all, "", 30, "gift")
	b.disabled = not any
	if any:
		TEMA.brilho_corrida(b)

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
	_ov.layer = maxi(20, layer + 1)   # sempre por cima da tela de Missões (aberta pelo Passe ela fica na 21)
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
	var H := _vs.y
	var R := Control.new()
	R.set_anchors_preset(Control.PRESET_FULL_RECT)
	R.mouse_filter = Control.MOUSE_FILTER_STOP
	R.theme = TEMA.tema()
	_ov.add_child(R)
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel", _caixa_fundo())
	R.add_child(bg)
	var area := TEMA.area_util(R)
	var x0 := area.position.x
	var x1 := area.end.x
	var oy := maxf(0.0, (H - 720.0) * 0.5)          # telas mais altas: a parte de cima desce junto
	var sel := _ov_sel
	var col: Color = MS.BOX_COL[sel]
	var cc := Vector2(x0 + (x1 - x0) * 0.7, 222.0 + oy)
	# raios de luz girando atrás da caixa grande (na cor dela, fracos)
	_ov_rays = Control.new()
	_ov_rays.position = cc
	_ov_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	R.add_child(_ov_rays)
	_ov_rays.draw.connect(func():
		for k in 14:
			var a := TAU * k / 14.0
			_ov_rays.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(cos(a - 0.07), sin(a - 0.07)) * 560, Vector2(cos(a + 0.07), sin(a + 0.07)) * 560]),
				Color(col.r, col.g, col.b, 0.05))
		for k in 10:
			_ov_rays.draw_circle(Vector2.ZERO, 220.0 - k * 20.0, Color(col.r, col.g, col.b, 0.03)))
	# cabeçalho: voltar (o mesmo que o X fazia) e o título em duas cores
	var cab := TEMA.cabecalho(R, "CAIXA DE", _ov_close)
	var t2 := TEMA.rotulo(cab.titulo.get_parent(), "", "titulo_tela", TEMA.VERDE_CLARO)
	t2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t2.size_flags_vertical = Control.SIZE_FILL
	t2.text = "MISSÕES"
	# de onde vêm as caixas e o progresso das estrelas (coluna da esquerda)
	var lw := cc.x - 170.0 - x0
	var fi := ColorRect.new()
	fi.color = TEMA.VERDE_CLARO
	fi.position = Vector2(x0, 106 + oy)
	fi.size = Vector2(4, 26)
	fi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	R.add_child(fi)
	var sub := {"d": "Missões diárias", "w": "Missões semanais", "c": "Desafios da conta"}[tab] as String
	var sl := _lbl(R, "", Vector2(x0 + 16, 102 + oy), 22, TEMA.TEXTO)
	sl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED       # as duas partes já vêm traduzidas
	sl.text = Game.t(sub) + Game.t(": complete e ganhe recompensas!")
	TEMA.caber(sl, lw - 16)
	var st := MS.stars(tab)
	var pw := minf(580.0, lw)
	var pg := TEMA.painel(R, Vector2(x0, 152 + oy), Vector2(pw, 100), "normal")
	var sbx := _box(pg, Vector2(12, 12), Vector2(76, 76), TEMA.caixa_painel("escuro", {"chanfros": [10, 0, 10, 0]}))
	DZUI.icon(sbx, "star", Vector2(14, 14), 48, TEMA.AMBAR_CLARO if st > 0 else TEMA.TEXTO_3)
	var pl := _lbl(pg, "Progresso de Missões", Vector2(104, 16), 20, TEMA.TEXTO)
	TEMA.caber(pl, pw - 104 - 140)
	var nl := _lbl(pg, "%d / 100" % st, Vector2(pw - 150, 8), 32, TEMA.VERDE_CLARO if st > 0 else TEMA.TEXTO, true, 132, HORIZONTAL_ALIGNMENT_RIGHT)
	nl.add_theme_font_override("font", TEMA.fonte_corpo(800))
	var trilho := _box(pg, Vector2(104, 64), Vector2(pw - 104 - 20, 12), TEMA.caixa_barra_fundo())
	if st > 0:
		_box(trilho, Vector2.ZERO, Vector2((pw - 124) * st / 100.0, 12), TEMA.caixa_barra_cheia(TEMA.VERDE_CLARO))
	# caixa grande
	var bs := Vector2(300, 262)
	_ov_big = _img(R, "res://assets/ui/missoes/caixa_%d.png" % sel, cc - bs * 0.5, bs)
	_ov_big.set_meta("y0", _ov_big.position.y)
	var st0 := MS.box_state(tab, sel)
	if st0 == 0:
		_ov_big.modulate = Color(0.55, 0.55, 0.58)
	var nm := _lbl(R, MS.BOX_NAME[sel].to_upper(), Vector2(cc.x - 250, cc.y + bs.y * 0.5 - 22), 30, col.lightened(0.12), true, 500, HORIZONTAL_ALIGNMENT_CENTER)
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	nm.add_theme_constant_override("outline_size", 6)
	var rl := _lbl(R, "$ %s" % MS._num(int(MS.BOX_REW[tab][sel])), Vector2(cc.x - 250, cc.y + bs.y * 0.5 + 16), 24, TEMA.TEXTO, false, 500, HORIZONTAL_ALIGNMENT_CENTER)
	rl.add_theme_font_override("font", TEMA.fonte_corpo(800))
	# as 5 caixas (com as setas da ordem entre elas)
	var gap := 40.0
	var cw := minf(220.0, (x1 - x0 - gap * 4) / 5.0)
	var tot := cw * 5 + gap * 4
	var x := x0 + (x1 - x0 - tot) * 0.5
	var y := H - 302.0
	for i in 5:
		_ov_card(R, Vector2(x, y), Vector2(cw, 214), i)
		if i < 4:
			var ar := Control.new()
			ar.position = Vector2(x + cw + 12, y + 80)
			ar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			R.add_child(ar)
			var acesa := MS.box_state(tab, i) != 0
			ar.draw.connect(func():
				ar.draw_polyline(PackedVector2Array([Vector2(2, 0), Vector2(14, 14), Vector2(2, 28)]),
					Color(TEMA.VERDE_CLARO, 0.85) if acesa else Color(TEMA.METAL, 0.55), 4.0, true))
		x += cw + gap
	# barra de baixo
	var by := H - 20.0 - 58.0
	var bw := 330.0
	var iw := x1 - x0 - bw - 14.0
	var info := _box(R, Vector2(x0, by), Vector2(iw, 58), TEMA.caixa_painel("normal", {"sombra": 0.0}))
	var ic := Control.new()
	ic.position = Vector2(16, 13)
	ic.size = Vector2(32, 32)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(ic)
	ic.draw.connect(func(): ic.draw_arc(Vector2(16, 16), 14.5, 0.0, TAU, 32, TEMA.METAL_CLARO, 2.0, true))
	_lbl(ic, "i", Vector2(0, 0), 22, TEMA.METAL_CLARO, true, 32, HORIZONTAL_ALIGNMENT_CENTER)
	var il := _lbl(info, "Complete mais missões para liberar caixas ainda melhores.", Vector2(62, 0), 19, TEMA.TEXTO)
	il.size.y = 58
	il.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	TEMA.caber(il, iw - 76, 0.75)
	_btn(R, Vector2(x1 - bw, by - 2), Vector2(bw, 62), "VER MISSÕES  »", "secundario", _ov_close, "fechar", 28)
	# aviso por cima de tudo
	var toast := _make_toast(R)
	_ov.set_meta("toast", toast)

func _ov_card(R: Control, pos: Vector2, sz: Vector2, i: int) -> void:
	var s := MS.box_state(tab, i)
	var on := i == _ov_sel
	var col: Color = MS.BOX_COL[i]
	var est := "selecionado" if on else ("bloqueado" if s == 0 else "normal")
	var ex := {}
	if s == 1 and not on:
		ex = {"borda": 2.0, "cor_borda": TEMA.AMBAR, "cor_borda_base": Color(TEMA.AMBAR, 0.6)}
	var c := _box(R, pos, sz, TEMA.caixa_card(est, col, ex))
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	var ii := i
	# tocar no cartão mostra a caixa em cima (vem primeiro: o RESGATAR fica por cima dele)
	var hc := DZUI.hit(c, func():
		_ov_sel = ii
		_pulse.clear()
		_ov_draw())
	TEMA.animar_toque(hc, c)
	if s == 1:
		var gl := Control.new()
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(gl)
		gl.draw.connect(func():
			for k in 6:
				gl.draw_circle(Vector2(sz.x * 0.5, 66), 86.0 - k * 12.0, Color(TEMA.AMBAR, 0.04 + k * 0.012)))
	var im := _img(c, "res://assets/ui/missoes/caixa_%d.png" % i, Vector2((sz.x - 150) * 0.5, 8), Vector2(150, 116))
	if s == 0:
		im.modulate = Color(0.5, 0.5, 0.52)
	elif s == 2:
		im.modulate = Color(0.78, 0.78, 0.78)
	if s == 1:
		_pulse.append(im)
	var nl := _lbl(c, MS.BOX_NAME[i], Vector2(0, 122), 22, TEMA.TEXTO if s != 0 else TEMA.TEXTO_3, true, sz.x, HORIZONTAL_ALIGNMENT_CENTER)
	TEMA.caber(nl, sz.x - 12)
	var fy := sz.y - 58.0
	if s == 2:
		var f := _box(c, Vector2(10, fy + 4), Vector2(sz.x - 20, 44), TEMA.caixa_tag(TEMA.VERDE, {"chanfros": [8, 0, 8, 0], "margens": [0, 0],
			"cor_topo": Color("3d4b26"), "cor_base": Color("2a3419")}))
		var l := _lbl(f, "Coletada", Vector2(16, 0), 24, TEMA.VERDE_CLARO.lightened(0.2), true, sz.x - 20, HORIZONTAL_ALIGNMENT_CENTER)
		l.size.y = 44
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.icon(f, "check", Vector2((sz.x - 20) * 0.5 - l.get_minimum_size().x * 0.5 - 18, 10), 24, TEMA.VERDE_CLARO)
	elif s == 1:
		_btn(c, Vector2(8, fy - 2), Vector2(sz.x - 16, 52), "RESGATAR", "principal", func(): _ov_claim(ii), "toque", 30)
	else:
		var f := _box(c, Vector2(10, fy + 4), Vector2(sz.x - 20, 44), TEMA.caixa_painel("escuro", {"chanfros": [8, 0, 8, 0]}))
		var l := _lbl(f, Game.t("%d estrelas") % MS.BOX_AT[i], Vector2(16, 0), 22, TEMA.TEXTO_2, true, sz.x - 20, HORIZONTAL_ALIGNMENT_CENTER)
		l.size.y = 44
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.icon(f, "lock", Vector2((sz.x - 20) * 0.5 - l.get_minimum_size().x * 0.5 - 16, 11), 22, TEMA.TEXTO_2)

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
