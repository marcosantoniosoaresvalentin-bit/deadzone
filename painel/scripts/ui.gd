## PEÇAS DA TELA do DZ Painel: cores, letras, caixas de canto cortado, botões, campos, ícones e números.
extends RefCounted

# ---------------- cores ----------------
const FUNDO := Color("0a0a0c")
const PAINEL := Color("121317")
const PAINEL2 := Color("17191e")
const CAMPO := Color("0d0e11")
const BORDA := Color("2a2d34")
const BORDA_CLARA := Color("3a3e47")
const VERMELHO := Color("e21a1f")
const VERMELHO_CLARO := Color("ff3b36")
const VERMELHO_ESC := Color("5a0a0d")
const TEXTO := Color("eceef1")
const TEXTO2 := Color("a3a9b3")
const TEXTO3 := Color("6c727c")
const VERDE := Color("35c46a")
const AMARELO := Color("f2b632")
const AZUL := Color("4f9dff")
const ROXO := Color("a77bff")

static var _fontes := {}
static var _icones := {}


# ---------------- letras ----------------
## "titulo" (Anton, condensada) ou o peso da Roboto: 400, 500, 700, 800
static func fonte(tipo = 500) -> Font:
	var k := str(tipo)
	if _fontes.has(k):
		return _fontes[k]
	var f: Font
	if tipo is String and tipo == "titulo":
		f = load("res://assets/fontes/Anton-Regular.ttf")
	else:
		var fv := FontVariation.new()
		fv.base_font = load("res://assets/fontes/Roboto.ttf")
		fv.variation_opentype = {"wght": int(tipo)}
		f = fv
	_fontes[k] = f
	return f


static func rotulo(pai: Node, txt: String, pos := Vector2.ZERO, tam := 18, cor := TEXTO, tipo = 500, largura := 0.0,
		alinhar := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	if largura > 0:
		# a quebra de linha vem antes do texto e da posição: fora da tela o Godot guarda a medida mínima
		# do texto (com a letra padrão) e, sem quebra, o rótulo cresceria até a frase inteira caber
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.clip_text = false
	l.text = txt
	l.position = pos
	l.add_theme_font_override("font", fonte(tipo))
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = alinhar
	if largura > 0:
		l.size.x = largura
	pai.add_child(l)
	return l


## encolhe a letra até o texto caber na largura
static func caber(l: Label, largura: float, minimo := 11) -> void:
	var f: Font = l.get_theme_font("font")
	var t := l.get_theme_font_size("font_size")
	while t > minimo and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > largura:
		t -= 1
	l.add_theme_font_size_override("font_size", t)


## selo (etiqueta colorida) do tamanho do texto; com "maximo", a letra encolhe até caber nessa largura
static func selo(pai: Node, txt: String, pos: Vector2, cor: Color, tam := 12, alt := 26.0, maximo := 0.0) -> Panel:
	var f := fonte(800)
	var folga := 20.0
	var t := tam
	var lw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x
	while maximo > 0.0 and t > 9 and lw + folga > maximo:
		t -= 1
		lw = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x
	var w := ceilf(lw + folga)
	if maximo > 0.0:
		w = minf(w, maximo)
	var p := Panel.new()
	p.position = pos
	p.size = Vector2(w, alt)
	p.add_theme_stylebox_override("panel", caixa(Color(cor, 0.13), Color(cor, 0.75), 6))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", t)
	l.add_theme_color_override("font_color", cor)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.add_child(l)
	pai.add_child(p)
	return p


# ---------------- caixas ----------------
## caixa de canto cortado (corner_detail 1 = corte reto a 45 graus)
static func caixa(cor := PAINEL, borda := BORDA, corte := 10, larg_borda := 1, brilho := Color(0, 0, 0, 0),
		brilho_tam := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.border_color = borda
	s.set_border_width_all(larg_borda)
	s.set_corner_radius_all(corte)
	s.corner_detail = 1
	s.anti_aliasing = true
	if brilho_tam > 0:
		s.shadow_color = brilho
		s.shadow_size = brilho_tam
	return s


## painel com canto cortado em cima à esquerda e embaixo à direita (o jeito do app)
static func caixa_dz(cor := PAINEL, borda := BORDA, corte := 14, larg_borda := 1) -> StyleBoxFlat:
	var s := caixa(cor, borda, 0, larg_borda)
	s.corner_radius_top_left = corte
	s.corner_radius_bottom_right = corte
	s.corner_radius_top_right = 3
	s.corner_radius_bottom_left = 3
	return s


static func painel(pai: Node, pos: Vector2, tam: Vector2, estilo: StyleBox = null) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = tam
	p.add_theme_stylebox_override("panel", estilo if estilo else caixa_dz())
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	pai.add_child(p)
	return p


static func retangulo(pai: Node, pos: Vector2, tam: Vector2, cor: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = tam
	r.color = cor
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(r)
	return r


## esconde o teclado do celular (no computador não há teclado na tela)
static func teclado_fora() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()


# ---------------- ícones e imagens ----------------
static func textura(nome: String) -> Texture2D:
	if _icones.has(nome):
		return _icones[nome]
	var p := "res://assets/icones/%s.svg" % nome
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_icones[nome] = t
	return t


static func icone(pai: Node, nome: String, pos: Vector2, tam: float, cor := TEXTO) -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE      # antes do tamanho (senão fica do tamanho da imagem)
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture = textura(nome)
	r.position = pos
	r.size = Vector2(tam, tam)
	r.modulate = cor
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(r)
	return r


static func imagem(pai: Node, caminho: String, pos: Vector2, tam: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE      # antes do tamanho (senão fica do tamanho da imagem)
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture = load(caminho) if ResourceLoader.exists(caminho) else null
	r.position = pos
	r.size = tam
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(r)
	return r


## luz vermelha redonda (atrás do emblema e dos destaques)
static func luz(forca := 0.42) -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(0.9, 0.06, 0.08, forca))
	g.set_color(1, Color(0.9, 0.06, 0.08, 0.0))
	g.add_point(0.45, Color(0.9, 0.06, 0.08, forca * 0.3))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 256
	t.height = 256
	return t


# ---------------- botões ----------------
## tipo: "vermelho" (ação principal), "escuro", "contorno", "verde", "perigo"
static func botao(pai: Node, txt: String, pos: Vector2, tam: Vector2, cb: Callable, tipo := "escuro", icone_nome := "",
		letra := 18) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = tam
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	var cores := {
		"vermelho": [Color("b5121a"), VERMELHO_CLARO, Color("d81b22"), TEXTO],
		"escuro": [PAINEL2, BORDA_CLARA, Color("1f2228"), TEXTO],
		"contorno": [Color(0, 0, 0, 0), VERMELHO, Color(0.88, 0.1, 0.12, 0.12), TEXTO],
		"verde": [Color("1b6b3c"), VERDE, Color("23834a"), TEXTO],
		"perigo": [Color("2a0d0f"), VERMELHO, Color("3a1113"), VERMELHO_CLARO],
	}
	var c: Array = cores.get(tipo, cores.escuro)
	var n := caixa(c[0], c[1], 8, 1)
	var h := caixa(c[2], c[1], 8, 1)
	var p := caixa(c[2].darkened(0.2), c[1], 8, 2)
	var d := caixa(Color(c[0], 0.35), Color(c[1], 0.3), 8, 1)
	if tipo == "vermelho":
		n.shadow_color = Color(0.9, 0.08, 0.1, 0.35)
		n.shadow_size = 6
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_override("font", fonte(700))
	b.add_theme_font_size_override("font_size", letra)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, c[3])
	b.add_theme_color_override("font_disabled_color", Color(c[3], 0.4))
	b.text = txt
	if icone_nome != "":
		b.icon = textura(icone_nome)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", int(min(tam.y * 0.5, 26)))
		b.add_theme_constant_override("h_separation", 10)
		for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			b.add_theme_color_override(k, c[3])
	if cb.is_valid():
		b.pressed.connect(cb)
	pai.add_child(b)
	return b


## botão só com ícone (redondo cortado)
static func botao_icone(pai: Node, nome: String, pos: Vector2, tam: float, cb: Callable, cor := TEXTO, fundo := true) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = Vector2(tam, tam)
	b.focus_mode = Control.FOCUS_NONE
	var n := caixa(PAINEL2 if fundo else Color(0, 0, 0, 0), BORDA_CLARA if fundo else Color(0, 0, 0, 0), 8)
	var h := caixa(Color("23262d"), BORDA_CLARA, 8)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.icon = textura(nome)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", int(tam * 0.56))
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(k, cor)
	if cb.is_valid():
		b.pressed.connect(cb)
	pai.add_child(b)
	return b


## área de toque invisível
static func toque(pai: Control, cb: Callable) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	var vazio := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, vazio)
	b.pressed.connect(cb)
	pai.add_child(b)
	return b


# ---------------- campos ----------------
static func campo(pai: Node, dica: String, pos: Vector2, tam: Vector2, segredo := false, icone_nome := "") -> LineEdit:
	var e := LineEdit.new()
	e.position = pos
	e.size = tam
	e.placeholder_text = dica
	e.secret = segredo
	e.add_theme_font_override("font", fonte(500))
	e.add_theme_font_size_override("font_size", 19)
	e.add_theme_color_override("font_color", TEXTO)
	e.add_theme_color_override("font_placeholder_color", TEXTO3)
	e.add_theme_color_override("caret_color", VERMELHO_CLARO)
	e.add_theme_color_override("selection_color", Color(0.88, 0.1, 0.12, 0.35))
	var n := caixa(CAMPO, BORDA_CLARA, 8)
	n.content_margin_left = 48 if icone_nome != "" else 16
	n.content_margin_right = 14
	var f := caixa(CAMPO, VERMELHO, 8)
	f.content_margin_left = n.content_margin_left
	f.content_margin_right = 14
	e.add_theme_stylebox_override("normal", n)
	e.add_theme_stylebox_override("focus", f)
	e.add_theme_stylebox_override("read_only", n)
	pai.add_child(e)
	if icone_nome != "":
		icone(e, icone_nome, Vector2(14, (tam.y - 22) / 2), 22, TEXTO3)
	return e


static func texto_longo(pai: Node, dica: String, pos: Vector2, tam: Vector2) -> TextEdit:
	var e := TextEdit.new()
	e.position = pos
	e.size = tam
	e.placeholder_text = dica
	e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	e.add_theme_font_override("font", fonte(400))
	e.add_theme_font_size_override("font_size", 18)
	e.add_theme_color_override("font_color", TEXTO)
	e.add_theme_color_override("font_placeholder_color", TEXTO3)
	e.add_theme_color_override("caret_color", VERMELHO_CLARO)
	var n := caixa(CAMPO, BORDA_CLARA, 8)
	n.set_content_margin_all(12)
	var f := caixa(CAMPO, VERMELHO, 8)
	f.set_content_margin_all(12)
	e.add_theme_stylebox_override("normal", n)
	e.add_theme_stylebox_override("focus", f)
	pai.add_child(e)
	return e


# ---------------- números e horas ----------------
## 48736 → "48.736"
static func num(n: int) -> String:
	var s := str(absi(n))
	var o := ""
	while s.length() > 3:
		o = "." + s.right(3) + o
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + o


## hora do Brasil (UTC-3): "19/12/2026 14:32"
static func data_hora(t: int) -> String:
	if t <= 0:
		return "—"
	var d := Time.get_datetime_dict_from_unix_time(t - 3 * 3600)
	return "%02d/%02d/%04d %02d:%02d" % [d.day, d.month, d.year, d.hour, d.minute]


static func data(t: int) -> String:
	if t <= 0:
		return "—"
	var d := Time.get_datetime_dict_from_unix_time(t - 3 * 3600)
	return "%02d/%02d/%04d" % [d.day, d.month, d.year]


## "agora", "há 5 min", "há 3 h", "há 2 dias"
static func ha(t: int, agora: int) -> String:
	if t <= 0:
		return "nunca"
	var s := maxi(0, agora - t)
	if s < 60:
		return "agora"
	if s < 3600:
		return "há %d min" % (s / 60)
	if s < 86400:
		return "há %d h" % (s / 3600)
	if s < 86400 * 2:
		return "ontem"
	return "há %d dias" % (s / 86400)


## "faltam 2 dias e 3 h"
static func falta(ate: int, agora: int) -> String:
	var s := maxi(0, ate - agora)
	if s >= 86400:
		return "%d dia%s e %d h" % [s / 86400, "s" if s / 86400 > 1 else "", (s % 86400) / 3600]
	if s >= 3600:
		return "%d h e %d min" % [s / 3600, (s % 3600) / 60]
	return "%d min" % maxi(1, s / 60)


## dia do Brasil em número (20261219)
static func dia_br(t: int) -> int:
	var d := Time.get_datetime_dict_from_unix_time(t - 3 * 3600)
	return int(d.year) * 10000 + int(d.month) * 100 + int(d.day)


## meia-noite do Brasil do dia de t (em segundos unix)
static func meia_noite(t: int) -> int:
	var d := Time.get_datetime_dict_from_unix_time(t - 3 * 3600)
	return int(Time.get_unix_time_from_datetime_dict({"year": d.year, "month": d.month, "day": d.day,
		"hour": 0, "minute": 0, "second": 0})) + 3 * 3600


# ---------------- rolagem por arrasto (celular) ----------------
static func rolagem(pai: Node, pos: Vector2, tam: Vector2) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.position = pos
	s.size = tam
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	s.scroll_deadzone = 8
	var barra := StyleBoxFlat.new()
	barra.bg_color = Color(1, 1, 1, 0.16)
	barra.set_corner_radius_all(3)
	var vazio := StyleBoxFlat.new()
	vazio.bg_color = Color(0, 0, 0, 0)
	var vb := s.get_v_scroll_bar()
	vb.add_theme_stylebox_override("grabber", barra)
	vb.add_theme_stylebox_override("grabber_highlight", barra)
	vb.add_theme_stylebox_override("grabber_pressed", barra)
	vb.add_theme_stylebox_override("scroll", vazio)
	vb.custom_minimum_size.x = 6
	pai.add_child(s)
	return s
