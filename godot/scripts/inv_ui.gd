## INV_UI — peças comuns (visual novo, ui_tema.gd) das telas do inventário: VESTUÁRIO (wardrobe.gd), ARMAS
## (armas_screen.gd), EDITAR MOCHILA (mochila_editor.gd), PERSONAGENS (char_select.gd) e TROCAR NOME (troca_nome.gd).
## Assim o filtro de raridade, a barra de ações (caixa de informação + botão grande), as etiquetas dos cards e o
## estado vazio são a mesma peça em todas elas. Sem class_name: const IU = preload("res://scripts/inv_ui.gd").
## Os textos chegam como chave em português (os Labels e Buttons traduzem sozinhos, como no resto do jogo).
extends RefCounted

const TEMA = preload("res://scripts/ui_tema.gd")
const Nuvem = preload("res://scripts/nuvem.gd")

const ALT_ACOES := 84.0          # altura da barra de ações (caixa de informação e botão grande)
const LARG_ACAO := 284.0         # largura do botão grande

static var _vazia: StyleBoxEmpty = null
static var _quadros := {}

## DZUI.hit (botão invisível por cima do painel, o mesmo de antes) sem o "apertado com o ponteiro em cima" do tema
## novo: o Theme da tela define esse estado para os Buttons e ele apareceria por cima do painel
static func hit(parent: Control, cb: Callable, som := "toque") -> Button:
	var h := DZUI.hit(parent, cb, som)
	if _vazia == null:
		_vazia = StyleBoxEmpty.new()
	for k in ["hover_pressed", "normal_mirrored", "hover_mirrored", "pressed_mirrored", "hover_pressed_mirrored", "disabled_mirrored"]:
		h.add_theme_stylebox_override(k, _vazia)
	return h

## texto no lugar (como o DZUI.label, mas com a letra do tema): nivel = titulo_tela, titulo_secao, botao, aba, corpo,
## corpo_medio, corpo_forte, legenda, mini, numero; tam > 0 troca o tamanho da letra
static func rot(parent: Control, texto: String, pos: Vector2, nivel := "corpo", tam := -1, cor := TEMA.TEXTO) -> Label:
	var l := TEMA.rotulo(parent, "", nivel, cor)
	if tam > 0:
		l.add_theme_font_size_override("font_size", tam)
	l.position = pos
	l.text = texto
	return l

## cor de cada raridade ("" = todas: a luz verde do selecionado)
static func cor(r: String) -> Color:
	if r == "":
		return TEMA.VERDE_CLARO
	return TEMA.cor_raridade(r)

## escurecido nas bordas da tela (o 3D do meio fica claro): degradê grafite
static func degrade(parent: Control, pos: Vector2, tam: Vector2, da_esquerda: bool, alfa := 0.9) -> TextureRect:
	var tr := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(TEMA.GRAFITE, alfa))
	g.set_color(1, Color(TEMA.GRAFITE, 0.0))
	gt.gradient = g
	gt.width = 128
	gt.height = 4
	gt.fill_from = Vector2(0, 0) if da_esquerda else Vector2(1, 0)
	gt.fill_to = Vector2(1, 0) if da_esquerda else Vector2(0, 0)
	tr.texture = gt
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.position = pos
	tr.size = tam
	parent.add_child(tr)
	return tr

# ---------------- filtro de raridade ----------------
## abas de raridade numa fileira (pos/tam dentro de parent): abas = [[chave, texto]...] ("" = Todos). Cada aba tem o
## losango e o filete de baixo na cor da raridade; a escolhida fica verde, como toda aba escolhida. cb(chave).
## Devolve {chave: Button}
static func abas_raridade(parent: Control, pos: Vector2, tam: Vector2, abas: Array, cb: Callable) -> Dictionary:
	var hb := HBoxContainer.new()
	hb.position = pos
	hb.size = tam
	hb.add_theme_constant_override("separation", 4)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(hb)
	var out := {}
	var n := maxi(1, abas.size())
	var lw := (tam.x - 4.0 * (n - 1)) / float(n)
	for R in abas:
		var key := String(R[0])
		var b := TEMA.aba(hb, String(R[1]), func(): cb.call(key), "rarity" if key != "" else "")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, tam.y)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_constant_override("icon_max_width", 13)
		b.add_theme_constant_override("h_separation", 6)
		out[key] = b
	pintar_raridade(out, "")
	for key in out:
		_cabe_botao(out[key], lw, 19.0 if String(key) != "" else 0.0)
	return out

static func pintar_raridade(abas: Dictionary, sel: String) -> void:
	var cel := OS.has_feature("mobile")
	for key in abas:
		var b: Button = abas[key]
		var on := String(key) == sel
		TEMA.marcar_aba(b, on)
		var rc := cor(String(key))
		var ex := {"cor_faixa": Color(rc, 1.0 if on else 0.8), "faixa": 3.0 if on else 2.0, "margens": [8, 4]}
		var nrm := TEMA.caixa_aba("selecionada" if on else "normal", false, ex)
		b.add_theme_stylebox_override("normal", nrm)
		b.add_theme_stylebox_override("hover", nrm if (on or cel) else TEMA.caixa_aba("hover", false, ex))
		var pr := TEMA.caixa_aba("pressionada", false, ex)
		b.add_theme_stylebox_override("pressed", pr)
		b.add_theme_stylebox_override("hover_pressed", pr)
		b.add_theme_stylebox_override("disabled", nrm)
		if String(key) != "":
			for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
				b.add_theme_color_override(k, rc.lightened(0.15) if on else rc)

## letra do botão menor até o texto (já traduzido) caber em w (tirando as margens da caixa e o ícone)
static func _cabe_botao(b: Button, w: float, icone := 0.0) -> void:
	var f: Font = b.get_theme_font("font")
	var fs := b.get_theme_font_size("font_size")
	var t := b.atr(b.text) if b.can_auto_translate() else b.text
	var sb := b.get_theme_stylebox("normal")
	var m := (sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT)) if sb else 0.0
	var lim := maxi(14, int(round(fs * 0.7)))
	while fs > lim and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + m + icone > w:
		fs -= 1
	b.add_theme_font_size_override("font_size", fs)

# ---------------- barra de ações (embaixo à direita) ----------------
## caixa de informação do item escolhido: painel elevado com a faixa da cor da raridade à esquerda
static func caixa_info(parent: Control, pos: Vector2, tam: Vector2, cor_faixa: Color) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = tam
	p.clip_contents = true
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", TEMA.caixa_painel("elevado", {"faixa_lado": SIDE_LEFT, "faixa": 4.0,
		"cor_faixa": cor_faixa, "sombra": 0.0, "chanfros": [TEMA.CHANFRO, 0, TEMA.CHANFRO, 0]}))
	parent.add_child(p)
	return p

## etiqueta da raridade (cheia, na cor dela) em pos; devolve a etiqueta (a largura vem do tamanho mínimo dela)
static func tag_raridade(parent: Control, pos: Vector2, r: String, nome: String) -> Control:
	var tg := TEMA.tag(parent, nome, cor(r), TEMA.TINTA if r == "lendario" else TEMA.TEXTO)
	var l := tg.get_child(0) as Label
	if l:
		l.add_theme_font_size_override("font_size", 14)
	tg.position = pos
	tg.size = tg.get_combined_minimum_size()
	return tg

## 1ª linha da caixa de informação: o nome (letra de título) e, logo depois dele, a etiqueta da raridade; o nome
## diminui (ou ganha "…") para os dois caberem. Devolve {nome, tag}
static func nome_raridade(info: Control, nome: String, r: String, rar_nome: String, y := 8.0, tam := 25) -> Dictionary:
	var nm := rot(info, nome, Vector2(16, y), "titulo_secao", tam)
	var tg := tag_raridade(info, Vector2.ZERO, r, rar_nome)
	var tw := tg.size.x
	var livre := info.size.x - 32.0 - tw - 12.0
	DZUI.cabe(nm, livre, 0.72)
	var lw := minf(DZUI.largura(nm), livre)
	var h := nm.get_combined_minimum_size().y
	tg.position = Vector2(16.0 + lw + 12.0, nm.position.y + (h - tg.size.y) * 0.5 + 1.0)
	return {"nome": nm, "tag": tg}

## 2ª linha da caixa de informação: a descrição, em até 2 linhas (letra menor só se precisar, nunca menos de 13)
static func desc(info: Control, texto: String, cor := TEMA.TEXTO_2, y := 44.0) -> Label:
	var d := rot(info, "", Vector2(16, y), "legenda", -1, cor)
	d.size = Vector2(info.size.x - 30.0, info.size.y - y - 2.0)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_theme_constant_override("line_spacing", -3)
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	d.text = texto
	bloco(d, 2, info.size.y - y - 2.0)
	return d

## texto em até n linhas na largura do Label, com a maior letra (do tamanho dele até fs_min) em que as linhas cabem na
## altura h; se nem assim, fica a menor e a última linha ganha "…". A altura do Label vira a das linhas
static func bloco(d: Label, n: int, h: float, fs_min := 13) -> int:
	var f: Font = d.get_theme_font("font")
	var fs := d.get_theme_font_size("font_size")
	var ls := d.get_theme_constant("line_spacing")
	var t := d.atr(d.text) if d.can_auto_translate() else d.text
	var w := d.size.x
	var k := 1
	while true:
		k = maxi(1, int(round(f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, w, fs, -1,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y / f.get_height(fs))))
		var m := mini(k, n)
		if (k <= n and m * f.get_height(fs) + (m - 1) * ls <= h) or fs <= fs_min:
			break
		fs -= 1
	d.add_theme_font_size_override("font_size", fs)
	d.max_lines_visible = n
	var u := mini(k, n)
	d.size = Vector2(w, u * f.get_height(fs) + (u - 1) * ls + 1.0)
	return u

## quadrado de escolha (lugares da roda de gestos, botão da mira): "sel" (verde, com as cantoneiras), "cheio" (metal),
## "vazio" (apagado); com "_ap" no fim, apertado. Guardadas: as mesmas caixas sempre
static func caixa_quadro(est: String) -> StyleBox:
	if _quadros.has(est):
		return _quadros[est]
	var ap := est.ends_with("_ap")
	var b := est.trim_suffix("_ap")
	var op := {"chanfros": [10, 10, 10, 10], "borda": 1.0, "filete": 0.0,
		"cor_topo": Color(TEMA.CHUMBO, 0.9), "cor_base": Color(TEMA.GRAFITE_2, 0.92),
		"cor_borda": Color(TEMA.METAL, 0.42), "cor_borda_base": Color(TEMA.METAL, 0.16)}
	match b:
		"sel":
			op.merge({"cor_topo": Color("4f6033"), "cor_base": Color("2f3a1f"), "borda": 2.0,
				"cor_borda": TEMA.VERDE_CLARO, "cor_borda_base": Color(TEMA.VERDE_CLARO, 0.6),
				"cantoneira": 9.0, "cantoneira_dist": 3.0, "cor_cantoneira": TEMA.VERDE_CLARO}, true)
		"vazio":
			op.merge({"cor_topo": Color(TEMA.GRAFITE_2, 0.82), "cor_base": Color(TEMA.GRAFITE, 0.82),
				"cor_borda": Color(TEMA.METAL, 0.2), "cor_borda_base": Color(TEMA.METAL, 0.08),
				"hachura": 6.0, "cor_hachura": Color(1, 1, 1, 0.025)}, true)
	if ap:
		op["cor_topo"] = Color(op["cor_topo"]).lightened(0.12)
		op["cor_base"] = Color(op["cor_base"]).lightened(0.08)
		op["recuo"] = Vector2(1, 1)
	_quadros[est] = TEMA.caixa(op)
	return _quadros[est]

## botão grande da barra de ações (Panel + DZUI.hit, como antes: o Label do texto é o 1º filho do painel).
## tipo: "principal" (âmbar: EQUIPAR, COMPRAR, ABRIR, USAR...), "secundario" (REMOVER, CANCELAR) ou "estado"
## (EQUIPADO, EM USO: mostra o estado, com o visto, sem cara de botão). som: o do som_ui.gd
static func botao_acao(parent: Control, pos: Vector2, tam: Vector2, texto: String, tipo: String, cb: Callable, som := "toque",
		brilho := true) -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = tam
	parent.add_child(b)
	var principal := tipo == "principal"
	var estado := tipo == "estado"
	var l := TEMA.rotulo(b, "", "botao_principal" if principal else "botao",
		TEMA.TINTA if principal else (TEMA.VERDE_CLARO if estado else TEMA.TEXTO))
	l.add_theme_font_size_override("font_size", 32 if principal else 28)
	l.position = Vector2.ZERO
	l.size = tam
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = texto
	var ic := 34.0 if estado else 0.0
	DZUI.cabe(l, tam.x - 40.0 - ic, 0.7)
	if l.size.x < tam.x - 1.0:
		l.position.x = (tam.x - l.size.x) * 0.5
	var h: Button = hit(b, cb, som) if cb.is_valid() else null     # sem ação (EM USO): só mostra o estado
	if estado:
		b.add_theme_stylebox_override("panel", TEMA.caixa_botao("verde", "disabled", {"cor_borda": Color(TEMA.VERDE_CLARO, 0.36),
			"cor_borda_base": Color(TEMA.VERDE_CLARO, 0.14), "hachura": 7.0, "hachura_area": Rect2(0, 0, 1, 1),
			"cor_hachura": Color(TEMA.VERDE_CLARO, 0.045), "chanfros": [14, 0, 14, 0]}))
		var tw := minf(DZUI.largura(l), l.size.x)
		var x0 := (tam.x - (26.0 + 8.0 + tw)) * 0.5
		var ck := DZUI.icon(b, "check", Vector2(x0, (tam.y - 26.0) * 0.5), 26, TEMA.VERDE_CLARO)
		ck.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.position.x += 17.0
	else:
		var t := "principal" if principal else "secundario"
		if h:
			TEMA.estados_hit(h, b, TEMA.caixa_botao(t, "normal"), TEMA.caixa_botao(t, "pressed"))
		else:
			b.add_theme_stylebox_override("panel", TEMA.caixa_botao(t, "normal"))
		if principal and brilho:
			TEMA.brilho_corrida(b, 5.0)
	return b

# ---------------- cards ----------------
## etiqueta no canto de cima à esquerda do card (tempo que falta, preço, quantidade, exclusivo): grafite (ou a cor
## pedida), ícone e texto; a segunda fica embaixo da primeira. Cresce sozinha quando o texto muda (tempo ao vivo).
## Devolve {painel, rotulo}
static func etiqueta(card: Control, icone: String, texto: String, cor_txt: Color, fundo := Color(0, 0, 0, 0)) -> Dictionary:
	var n := int(card.get_meta("inv_etiq", 0))
	card.set_meta("inv_etiq", n + 1)
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBox
	if fundo.a > 0.0:
		sb = TEMA.caixa_tag(fundo, {"margens": [6, 2]})
	else:
		sb = TEMA.caixa_tag(TEMA.GRAFITE, {"cor_topo": Color(TEMA.GRAFITE, 0.88), "cor_base": Color(TEMA.GRAFITE_2, 0.88),
			"borda": 1.0, "cor_borda": Color(TEMA.METAL, 0.32), "cor_borda_base": Color(TEMA.METAL, 0.14), "margens": [6, 2]})
	p.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(hb)
	if icone != "":
		var ic := TextureRect.new()
		ic.texture = TEMA.icone_tex(icone)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(16, 16)
		ic.modulate = cor_txt
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ic)
	var l := TEMA.rotulo(hb, "", "corpo_forte", cor_txt)
	l.add_theme_font_size_override("font_size", 14)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = texto
	card.add_child(p)
	p.position = Vector2(8, 8 + n * 27)
	return {"painel": p, "rotulo": l}

## selo de equipado (o visto no canto de cima à direita), para o card que está escolhido E equipado (o estado
## "selecionado" do tema não põe o selo)
static func selo_equipado(c: Control) -> void:
	var selo := c.get_node_or_null("Selo") as Control
	if selo == null:
		return
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", TEMA.caixa_tag(TEMA.VERDE, {"margens": [5, 3], "chanfros": [0, 0, 7, 0],
		"cor_topo": Color("61763c"), "cor_base": Color("3b4a22")}))
	selo.add_child(p)
	p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_left = -6
	p.offset_right = -6
	p.offset_top = 6
	var ic := TextureRect.new()
	ic.texture = TEMA.icone_tex("check")
	ic.custom_minimum_size = Vector2(18, 18)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.modulate = TEMA.TEXTO
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ic)

## tira o cadeado que o estado "bloqueado" põe no canto (a etiqueta do preço já tem o cadeado)
static func sem_cadeado(c: Control) -> void:
	var selo := c.get_node_or_null("Selo") as Control
	if selo:
		for k in selo.get_children():
			k.queue_free()

## nome do card inteiro: se não cabe numa linha, vai em duas (letra um pouco menor) e a foto sobe um pouco
static func nome_card(c: Control) -> void:
	var nl := c.get_node_or_null("Nome") as Label
	if nl == null:
		return
	var w := c.custom_minimum_size.x - 20.0
	if DZUI.largura(nl) <= w:
		return
	nl.clip_text = false
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.max_lines_visible = 2
	nl.add_theme_font_size_override("font_size", 14)
	nl.add_theme_constant_override("line_spacing", -3)
	nl.offset_top = -50
	var im := c.get_node_or_null("Img") as Control
	if im:
		im.offset_bottom = -52

## lista vazia: o ícone grande apagado e a frase (chave) no meio de parent
static func vazio(parent: Control, icone: String, texto: String) -> void:
	var s := 84.0
	DZUI.icon(parent, icone, Vector2((parent.size.x - s) * 0.5, parent.size.y * 0.5 - s - 6.0), s, Color(TEMA.METAL, 0.34))
	var l := TEMA.rotulo(parent, "", "titulo_secao", TEMA.TEXTO_3)
	l.add_theme_font_size_override("font_size", 28)
	l.position = Vector2(0, parent.size.y * 0.5 + 6.0)
	l.size = Vector2(parent.size.x, 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.text = texto
	DZUI.cabe(l, parent.size.x - 24.0)

## nuvem de baixar (skin ainda não baixada) num cartão que é botão (TEMA.card): o cartão vai para dentro de um
## Control simples do mesmo tamanho, na mesma vaga da grade, e a nuvem fica ao lado dele (irmã, não filha). Dentro
## de um botão o arrastar.gd não solta o toque, e a lista não rolaria com o dedo começando em cima da nuvem.
static func nuvem_card(c: Button, area: Rect2, lista: Array, done := Callable(), maximo := 64.0) -> Control:
	if lista.is_empty() or not Nuvem.falta(lista):
		return null
	var pai := c.get_parent()
	if pai == null:
		return Nuvem.no_cartao(c, area, lista, done, maximo)
	var w := Control.new()
	w.custom_minimum_size = c.custom_minimum_size
	w.size = c.custom_minimum_size
	pai.add_child(w)
	pai.move_child(w, c.get_index())
	c.reparent(w, false)
	c.position = Vector2.ZERO
	return Nuvem.no_cartao(w, area, lista, done, maximo)

## o nó que fica na grade (o embrulho da nuvem_card, se houver; senão o próprio cartão)
static func na_grade(c: Control, grade: Node) -> Control:
	return c if c.get_parent() == grade or not (c.get_parent() is Control) else c.get_parent() as Control
