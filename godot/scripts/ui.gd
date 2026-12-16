## Peças visuais do Deadzone (mesmo estilo do jogo: painéis escuros translúcidos, títulos em itálico, amarelo #ffc933).
class_name DZUI
extends RefCounted

const SOM = preload("res://scripts/som_ui.gd")    # sons dos botões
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

const LOGO := "res://assets/ui/logo.png"     # logo do jogo (imagem recortada na parte visível)

## logo do jogo com "alto" de altura e o canto de cima à esquerda em pos (nos cabeçalhos das telas); larg_max > 0
## diminui o logo até caber nessa largura. Sem a imagem: DEAD branco + ZONE vermelho escrito, do mesmo tamanho.
static func logo(parent: Control, pos: Vector2, alto: float, larg_max := 0.0) -> Control:
	if ResourceLoader.exists(LOGO):
		var tex: Texture2D = load(LOGO)
		var asp := tex.get_width() / maxf(1.0, tex.get_height())
		if larg_max > 0.0 and alto * asp > larg_max:
			alto = larg_max / asp
		var t := TextureRect.new()
		t.texture = tex
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS    # pequeno na tela sem serrilhar
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.position = pos
		t.size = Vector2(roundf(alto * asp), roundf(alto))
		parent.add_child(t)
		return t
	var fs := int(alto * 0.86)
	var l1 := label(parent, "DEAD", pos, fs, Color.WHITE, true)
	label(parent, "ZONE", pos + Vector2(l1.get_minimum_size().x + 2.0, 0.0), fs, Color(0.86, 0.12, 0.12), true)
	return l1

## texto mais largo que w (em outras línguas os textos ficam maiores): diminui a letra até caber, sem passar de
## "minimo" do tamanho de antes; se nem assim couber, o rótulo corta com "…" na largura w. A letra menor desce um
## pouco para continuar na mesma linha (rótulos soltos, fora de contêiner).
static func cabe(c: Control, w: float, minimo := 0.62, cortar := true) -> void:
	if c == null or w <= 0.0:
		return
	var fs0 := c.get_theme_font_size("font_size")
	var fs := fs0
	var lim := maxi(9, int(round(fs0 * minimo)))
	while fs > lim and largura(c, fs) > w:
		fs -= 1
	if fs != fs0:
		c.add_theme_font_size_override("font_size", fs)
		if c is Label and not (c.get_parent() is Container) and (c as Label).vertical_alignment == VERTICAL_ALIGNMENT_TOP:
			c.position.y += (fs0 - fs) * 0.55
	if cortar and c is Label and largura(c, fs) > w:
		var l := c as Label
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size = Vector2(w, l.size.y)

## largura do texto (já traduzido) de um Label/Button com a letra fs, sem contar corte nem quebra de linha
## texto com quebra de linha (autowrap) numa caixa de altura h: diminui a letra até todas as linhas caberem
static func cabe_bloco(l: Label, h: float, minimo := 0.7) -> void:
	if l == null or l.size.x <= 0.0:
		return
	var t := l.atr(l.text) if l.can_auto_translate() else l.text
	var f: Font = l.get_theme_font("font")
	var fs0 := l.get_theme_font_size("font_size")
	var fs := fs0
	var lim := maxi(9, int(round(fs0 * minimo)))
	while fs > lim and f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, l.size.x, fs, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND).y > h:
		fs -= 1
	if fs != fs0:
		l.add_theme_font_size_override("font_size", fs)

static func largura(c: Control, fs := -1) -> float:
	var t := String(c.get("text"))
	if c.can_auto_translate():
		t = c.atr(t)
	if c is Label and (c as Label).uppercase:
		t = t.to_upper()
	var f: Font = c.get_theme_font("font")
	if fs < 0:
		fs = c.get_theme_font_size("font_size")
	var w := 0.0
	for ln in t.split("\n"):
		w = maxf(w, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	if c is Button:
		var sb := c.get_theme_stylebox("normal")
		w += (sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT)) if sb else 0.0
		if (c as Button).icon:
			w += (c as Button).icon.get_width() + c.get_theme_constant("h_separation")
	return w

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

## botão invisível por cima de um painel (o painel é o visual). som: o tipo do som do botão (som_ui.gd: toque, aba,
## abrir, fechar, confirmar...; "" = sem som, quando quem decide é a própria ação, como comprar e iniciar)
static func hit(parent: Control, cb: Callable, som := "toque") -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	var e := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, e)
	com_som(b, som)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

## som do botão quando ele é apertado; ligar ANTES da ação (o som sai na hora, mesmo que a ação demore)
static func com_som(b: BaseButton, som := "toque") -> void:
	b.set_meta("som", som)
	b.pressed.connect(func(): SOM.tocar(String(b.get_meta("som", ""))))

## troca o som de um botão já feito
static func som_de(b: BaseButton, som: String) -> BaseButton:
	if b:
		b.set_meta("som", som)
	return b

## toca um som da interface (o resultado de uma ação: comprar, negado, premio...)
static func som(tipo: String) -> void:
	SOM.tocar(tipo)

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
	hit(x, func(): layer.queue_free(), "fechar")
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
