## PRESENTES (tela cheia, por cima do saguão; botão PRESENTE): o que o jogo deu para o jogador.
##  - esquerda: as cartinhas (foto do item, título, hora em que chegou, NOVO piscando, RESGATADO ou INDISPONÍVEL,
##    dias do item temporário); a escolhida fica com a borda amarela;
##  - direita: a cartinha aberta, com o envelope e o selo, quem mandou, a mensagem, a hora em que chegou e o item em
##    destaque (raios e brilho na cor da raridade, nome, raridade, tipo e por quanto tempo vale) com o RESGATAR e o
##    prazo para resgatar (24 horas) contando ao vivo; passou o prazo sem resgatar: INDISPONÍVEL, sem botão;
##    resgatado: a skin temporária mostra o tempo que falta, ao vivo, e o EQUIPAR; o cartão diz onde fica;
##  - em cima: voltar, título, quantos novos e RESGATAR TODOS (com 2 ou mais).
## Resgatar mostra o VOCÊ GANHOU (premio.gd): skin com EQUIPAR ou OK; caixa com ABRIR ou OK (caixa_tela.gd).
## Modo "cartas" (MENSAGENS): a mesma tela só com as cartinhas da EQUIPE (mensagem, advertência, resposta do suporte,
## ajuste de moedas), que não aparecem em PRESENTES. Abre direto pelo envelope do saguão (lobby_social.gd open_mail) e
## pela tela CONTA BANIDA (banimento.gd, sem saguão). Sem item para resgatar: o ícone do tipo no lugar da foto, NOVO até
## abrir, e a carta aberta mostra o texto da equipe (já na língua do jogador). Pelo saguão a lista também traz, em cima,
## a caixa do social (social.gd inbox): convites de equipe (ACEITAR entra na equipe e volta ao saguão; RECUSAR) e avisos
## do jogo (OK tira da caixa), com VER PERFIL de quem mandou; o saguão chama recarregar() quando a caixa muda.
## Os presentes e as cartinhas ficam em presentes.gd.
extends CanvasLayer

const PR = preload("res://scripts/presentes.gd")
const GS = preload("res://scripts/gun_skin.gd")
const TS = preload("res://scripts/tempo_skin.gd")
const Nuvem = preload("res://scripts/nuvem.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const YEL := Color(1.0, 0.79, 0.2)
const RED := Color(0.9, 0.16, 0.16)
const INK := Color("1a1405")
const GREY := Color(0.66, 0.69, 0.74)
const AMBAR := Color(1.0, 0.66, 0.2)
const VERDE := Color(0.35, 0.85, 0.5)
const CARD := Color(0.055, 0.06, 0.075, 0.94)
const ROW_H := 112.0
const COR_CONVITE := Color(0.3, 0.85, 0.45)       # convite de equipe (caixa do social)
const COR_AVISO := Color(0.35, 0.65, 1.0)         # aviso do jogo (caixa do social)

var lobby
var root: Control
var _vs := Vector2(1280, 720)
var _sel := ""
var _lw := 380.0
var _list: VBoxContainer
var _letter: Control              # área da cartinha aberta (refeita a cada troca)
var _head_extra: Control          # contador de novos e RESGATAR TODOS (refeitos)
var _busy := false
var _abertas := {}                # cartinhas da equipe lidas com a tela aberta (a lista não muda de ordem)
var modo := "presentes"           # "cartas": só as cartinhas da equipe (MENSAGENS)
var abrir := ""                   # cartinha que já abre escolhida
var camada := 0                   # camada da tela (0 = 19; por cima do aviso CONTA BANIDA)
var ao_fechar: Callable           # quem abriu atualiza (saguão, aviso CONTA BANIDA)
var _titulo: Label
var _sig := ""                    # o que a lista mostra (recarregar só refaz se mudou)
var _vista_aberta := ""           # o que a carta aberta mostra
var _ins := Vector4.ZERO          # área segura (entalhe da câmera): esq, cima, dir, baixo
var _lp: Panel                    # painel da lista (some quando não há nada: o aviso fica sozinho no meio)
var _head_tag: Control            # contador de novos (logo depois do título)

func _cartas() -> bool:
	return modo == "cartas"

## MENSAGENS: convites e avisos (caixa do social, só pelo saguão) em cima, depois as cartinhas da equipe
func _lista(fixas := {}) -> Array:
	if not _cartas():
		return PR.ordenada(fixas)
	var L := _caixa()
	L.append_array(PR.cartas_ordenadas(fixas))
	return L

func _achar(id: String) -> Dictionary:
	if not _cartas():
		return PR.achar(id)
	if id.begins_with("ib:"):
		for g in _caixa():
			if String(g.id) == id:
				return g
		return {}
	return PR.carta(id)

## a caixa do social (social.gd): só quando a tela abre pelo saguão (na tela CONTA BANIDA não há)
func _soc():
	if not _cartas() or lobby == null or not is_instance_valid(lobby):
		return null
	var ls = lobby.get("social")
	if not is_instance_valid(ls):
		return null
	var s = ls.get("soc")
	return s if is_instance_valid(s) else null

## convites de equipe (primeiro) e avisos do jogo, do mais novo para o mais velho, como itens da lista
## ({id: "ib:<tipo>:<quem>", ib: o item da caixa, quando}); a caixa guarda um de cada tipo por pessoa
func _caixa() -> Array:
	var s = _soc()
	if s == null:
		return []
	var ti := []
	var nt := []
	for e in s.inbox:
		if not (e is Dictionary):
			continue
		var k := String(e.get("k", ""))
		if k != "ti" and k != "nt":
			continue
		if not e.has("t"):          # aviso guardado por versão antiga, sem hora: fica com a hora em que apareceu aqui
			e["t"] = int(Time.get_unix_time_from_system())
		var g := {"id": "ib:%s:%s" % [k, String(e.get("from", ""))], "ib": e, "quando": int(e.get("t", 0))}
		if k == "ti":
			ti.append(g)
		else:
			nt.append(g)
	ti.append_array(nt)
	return ti

## a caixa mudou por fora (convite chegou ou foi respondido pelo aviso do canto, cartinha nova da equipe): refaz a
## lista se mudou o que ela mostra; a carta aberta só é refeita se ela saiu da lista ou mudou
func recarregar() -> void:
	if _busy or not is_instance_valid(_list):
		return
	var L := _lista(_abertas)
	if _assina(L) == _sig:
		return
	if _achar(_sel).is_empty():
		_sel = String(L[0].id) if not L.is_empty() else ""
	_head()
	_fill_list()
	if _vista(_achar(_sel)) != _vista_aberta:
		_show()

func _assina(L: Array) -> String:
	var p := PackedStringArray()
	for g in L:
		p.append(_vista(g) + ("L" if bool(g.get("lido", false)) else ""))
	return ",".join(p)

func _vista(g: Dictionary) -> String:
	return "%s@%d" % [String(g.get("id", "")), int(g.get("quando", 0))]

func _ready() -> void:
	layer = camada if camada > 0 else 19
	_vs = get_viewport().get_visible_rect().size
	_lw = clampf(_vs.x * 0.28, 340.0, 440.0)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = TEMA.tema()
	add_child(root)
	_ins = TEMA.recuos_seguros(root)
	if lobby:
		lobby.ui.visible = false
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = false
		if lobby.chat:
			lobby.chat.visible = false
	if not _cartas():
		PR.checar()
	_backdrop()
	_header()
	var top := TEMA.ALT_CABECALHO + 12.0
	var x0 := _ins.x + 16.0
	var lp := _box(root, Vector2(x0, top), Vector2(_lw, _vs.y - top - 14), TEMA.GRAFITE, 10)
	lp.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro"))
	_lp = lp
	var sc := ScrollContainer.new()
	sc.position = Vector2(8, 8)
	sc.size = lp.size - Vector2(16, 16)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lp.add_child(sc)
	# margem dentro da rolagem: as cantoneiras da linha escolhida (por fora da borda) não ficam cortadas
	var mg := MarginContainer.new()
	mg.mouse_filter = Control.MOUSE_FILTER_PASS
	for k in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		mg.add_theme_constant_override(k, 4)
	sc.add_child(mg)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(sc.size.x - 12, 0)
	_list.add_theme_constant_override("separation", 8)
	mg.add_child(_list)
	_letter = Control.new()
	_letter.position = Vector2(x0 + _lw + 16, top)
	_letter.size = Vector2(_vs.x - _letter.position.x - _ins.z - 16, _vs.y - top - 14)
	_letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_letter)
	var L := _lista()
	_sel = String(L[0].id) if not L.is_empty() else ""
	if abrir != "" and not _achar(abrir).is_empty():
		_sel = abrir
	_redo()
	TEMA.entrar(self)

func close() -> void:
	if lobby:
		lobby.ui.visible = true
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = true
		if lobby.chat:
			lobby.chat.visible = true
		lobby._refresh()
	if ao_fechar.is_valid():
		ao_fechar.call()
	queue_free()

# ---------------- peças ----------------
## painel chanfrado do visual novo (caixa própria deste painel: dá para mudar a sombra com _sombra). r: o raio de
## antes vira o chanfro; o que era redondo (selo, disco, etiqueta) vira octógono
func _box(parent: Control, pos: Vector2, sz: Vector2, col: Color, r := 10, border := Color(0, 0, 0, 0), bw := 0) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	var lim := minf(sz.x, sz.y) * 0.5
	var ch: Array = []
	if float(r) >= lim - 0.5:
		var c := roundf(lim * 0.58)
		ch = [c, c, c, c]
	else:
		var c2 := minf(float(r), lim)
		ch = [c2, 0, c2, 0]
	p.add_theme_stylebox_override("panel", TEMA.caixa({"cor_topo": col.lightened(0.04), "cor_base": col.darkened(0.08),
		"borda": float(bw), "cor_borda": border, "cor_borda_base": Color(border, border.a * 0.6), "filete": 0.0, "chanfros": ch}))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

## sombra na caixa própria de um painel feito com _box
func _sombra(p: Panel, cor: Color, tam: float) -> void:
	var sb := p.get_theme_stylebox("panel")
	if sb and "sombra" in sb:
		sb.set("sombra", tam)
		sb.set("cor_sombra", cor)

## fundo da linha da lista: a escolhida fica com a borda verde e as cantoneiras (o selecionado do jogo)
func _caixa_linha(sel: bool) -> StyleBox:
	if sel:
		return TEMA.caixa_painel("elevado", {"sombra": 0.0, "riscos": 0, "chanfros": [12, 0, 12, 0], "borda": 2.0,
			"cor_borda": TEMA.VERDE_CLARO, "cor_borda_base": Color(TEMA.VERDE_CLARO, 0.7), "faixa_lado": SIDE_LEFT, "faixa": 4.0,
			"cor_faixa": TEMA.VERDE_CLARO, "cantoneira": 12.0, "cantoneira_larg": 2.0, "cantoneira_dist": 3.0,
			"cor_cantoneira": TEMA.VERDE_CLARO, "cantoneiras": 10, "brilho_cor": Color(TEMA.OLIVA, 0.18), "brilho_alt": 0.7})
	return TEMA.caixa_painel("normal", {"sombra": 0.0, "riscos": 0, "chanfros": [12, 0, 12, 0]})

## papel da carta aberta: chumbo chanfrado (sem sombra: o papel corta o que passa da borda)
func _caixa_papel() -> StyleBox:
	return TEMA.caixa_painel("normal", {"sombra": 0.0, "riscos": 0})

## texto com as letras do visual novo: title = Anton reta; bold = Roboto forte
func _lbl(parent: Control, t: String, pos: Vector2, sz: int, col := TEMA.TEXTO, title := true, bold := false) -> Label:
	var l := TEMA.rotulo(parent, "", "titulo_secao" if title else ("corpo_forte" if bold else "corpo"), col)
	l.add_theme_font_size_override("font_size", sz)
	l.position = pos
	l.text = t
	return l

func _img(parent: Control, path: String, pos: Vector2, sz: Vector2) -> TextureRect:
	var t := TextureRect.new()
	if path != "" and ResourceLoader.exists(path):
		t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = pos
	t.size = sz
	t.pivot_offset = sz * 0.5
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

## etiqueta arredondada com texto (largura pelo texto); devolve o painel
## etiqueta chanfrada com texto (largura pelo texto); devolve o painel
func _pill(parent: Control, t: String, pos: Vector2, fs: int, bg: Color, fg: Color, border := Color(0, 0, 0, 0), h := 28.0) -> Panel:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", TEMA.fonte_corpo(700, 1))
	l.add_theme_font_size_override("font_size", maxi(fs, 13))
	l.add_theme_color_override("font_color", fg)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := l.get_minimum_size().x + 24
	var p := _box(parent, pos, Vector2(w, h), bg, 6, border, 1 if border.a > 0 else 0)
	p.add_child(l)
	l.size = Vector2(w, h)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.name = "L"
	return p

## texto numa linha só, cortado com "…" na largura w (o corte liga antes de mudar a largura)
func _corta(l: Label, w: float) -> void:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = Vector2(w, l.size.y)

## texto quebrando linhas na largura w (a quebra liga antes de mudar a largura: sem ela o rótulo não fica mais
## estreito que o texto numa linha só)
func _wrap(l: Label, w: float) -> void:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w, 0)
	l.size = Vector2(w, 0)
	l.size = Vector2(w, l.get_minimum_size().y)

## brilho redondo (textura de degradê)
func _glow(parent: Control, c: Vector2, sz: Vector2, col: Color, a := 0.5) -> TextureRect:
	var g := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(col.r, col.g, col.b, a))
	gr.set_color(1, Color(col.r, col.g, col.b, 0.0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	g.texture = gt
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.size = sz
	g.position = c - sz * 0.5
	g.pivot_offset = sz * 0.5
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(g)
	return g

## fundo: vinho escuro com brilho atrás da cartinha, faixas diagonais e fitas de presente nos cantos (MENSAGENS: azul
## escuro, sem o confete)
## fundo: grafite com um brilho verde-oliva fraco atrás da cartinha e riscos finos na diagonal (MENSAGENS: brilho
## metálico frio)
func _backdrop() -> void:
	var base := ColorRect.new()
	base.color = TEMA.GRAFITE
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(base)
	var bg := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	var cor := Color(TEMA.METAL, 0.12) if _cartas() else Color(TEMA.OLIVA, 0.2)
	gr.set_color(0, cor)
	gr.set_color(1, Color(cor, 0.0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.66, 0.5)
	gt.fill_to = Vector2(1.25, 1.0)
	gt.width = 256
	gt.height = 256
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(deco)
	deco.draw.connect(func():
		var W := _vs.x
		var H := _vs.y
		var k := H * 0.55
		var x := -k
		while x < W:
			deco.draw_colored_polygon(PackedVector2Array([Vector2(x, H), Vector2(x + 2, H), Vector2(x + 2 + k, 0), Vector2(x + k, 0)]),
				Color(TEMA.METAL, 0.03))
			x += 30.0
		var c0 := Color(0, 0, 0, 0.0)
		var c1 := Color(0, 0, 0, 0.4)
		deco.draw_polygon(PackedVector2Array([Vector2(0, H - 170), Vector2(W, H - 170), Vector2(W, H), Vector2(0, H)]),
			PackedColorArray([c0, c0, c1, c1])))

func _header() -> void:
	# o cabeçalho único do visual novo: voltar à esquerda, o ícone e o título
	var cab := TEMA.cabecalho(root, "MENSAGENS" if _cartas() else "PRESENTES", close)
	_titulo = cab.titulo
	var hb := _titulo.get_parent() as Control
	var ic := DZUI.icon(hb, "mail" if _cartas() else "gift", Vector2.ZERO, 32, TEMA.VERDE_CLARO)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.move_child(ic, _titulo.get_index())
	# contador de novos logo depois do título e RESGATAR TODOS à direita (refeitos em _head)
	_head_tag = HBoxContainer.new()
	_head_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_head_tag)
	_head_extra = HBoxContainer.new()
	_head_extra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head_extra.add_theme_constant_override("separation", TEMA.ESP_3)
	cab.direita.add_child(_head_extra)

func _head() -> void:
	for c in _head_extra.get_children():
		c.queue_free()
	for c in _head_tag.get_children():
		c.queue_free()
	# MENSAGENS: cartinhas não abertas + convites e avisos (o mesmo número do envelope do saguão)
	var n := PR.cartas_novas() + _caixa().size() if _cartas() else PR.novos()
	if n > 0:
		var t: String
		if _cartas():
			t = (Game.t("%d NOVA") % n) if n == 1 else (Game.t("%d NOVAS") % n)
		else:
			t = (Game.t("%d NOVO") % n) if n == 1 else (Game.t("%d NOVOS") % n)
		# logo depois do título (dentro do bloco do título: acompanha a largura dele em cada língua)
		var p := _pill(_head_tag, t, Vector2.ZERO, 15, TEMA.VERDE, TEMA.TEXTO, Color(TEMA.VERDE_CLARO, 0.75), 30.0)
		p.custom_minimum_size = p.size
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_head_tag.visible = n > 0                # vazio, não ocupa o espaço do bloco do título
	if not _cartas() and PR.resgataveis() >= 2:
		# resgatar tudo de uma vez: secundário (o âmbar fica só no RESGATAR da cartinha aberta)
		var w := 270.0
		var b := Panel.new()
		b.custom_minimum_size = Vector2(w, 52)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_head_extra.add_child(b)
		DZUI.icon(b, "gift", Vector2(20, 13), 26, TEMA.VERDE_CLARO)
		var l := _lbl(b, "RESGATAR TODOS", Vector2(56, 0), 24, TEMA.TEXTO)
		l.size = Vector2(w - 68, 52)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(l, w - 68, 0.75)
		var h := DZUI.hit(b, _all)
		TEMA.estados_hit(h, b, TEMA.caixa_botao("secundario", "normal"), TEMA.caixa_botao("secundario", "pressed"))

## pisca de leve (crescendo e voltando) para chamar a atenção
func _pulse(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween().set_loops()
	tw.tween_property(c, "scale", Vector2.ONE * 1.08, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)

# ---------------- lista de cartinhas ----------------
func _redo() -> void:
	_head()
	_fill_list()
	_show()

func _fill_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	var L := _lista(_abertas)
	_sig = _assina(L)
	if L.is_empty():
		return          # lista vazia: o aviso grande do lado (_vazio) já explica (sem repetir o texto duas vezes)
	for g in L:
		_row(g)

func _row(g: Dictionary) -> void:
	if g.has("ib"):
		_row_ib(g)
		return
	if PR.equipe(g):
		_row_eq(g)
		return
	var W := _list.custom_minimum_size.x
	var id := String(g.get("id", ""))
	var it: Dictionary = g.get("item", {})
	var pego := int(g.get("pego", 0)) > 0
	var venceu := PR.vencido(g)
	var sel := id == _sel
	var col := PR.cor(it)
	var r := Control.new()
	r.custom_minimum_size = Vector2(W, ROW_H)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_child(r)
	var bg := _box(r, Vector2.ZERO, Vector2(W, ROW_H), TEMA.CHUMBO, 12)
	bg.add_theme_stylebox_override("panel", _caixa_linha(sel))
	# foto do item num quadro com a cor da raridade
	var th := _box(r, Vector2(10, 10), Vector2(108, ROW_H - 20), TEMA.GRAFITE, 10)
	th.add_theme_stylebox_override("panel", TEMA.caixa_card("normal", col, {"sombra": 0.0, "hachura": 0.0}))
	_img(th, PR.icone(it), Vector2(6, 6), Vector2(96, ROW_H - 32))
	if pego:
		th.modulate = Color(0.75, 0.75, 0.78)
	elif venceu:
		th.modulate = Color(0.5, 0.5, 0.52)
	var d := PR.dias(it)
	if d > 0 and not pego and not venceu:
		var tp := _pill(th, Game.t("%d DIAS") % d, Vector2(0, 0), 13, Color(TEMA.GRAFITE, 0.92), TEMA.TEXTO, Color(TEMA.METAL_CLARO, 0.45), 22.0)
		tp.position = Vector2(roundf(54 - tp.size.x * 0.5), ROW_H - 20 - 27)
	# textos
	var tx := 130.0
	var tw := W - tx - 12
	var apagado := pego or venceu
	var t1 := _lbl(r, String(g.get("titulo", "PRESENTE")), Vector2(tx, 10), 20, TEMA.TEXTO if not apagado else TEMA.TEXTO_2)
	DZUI.cabe(t1, tw, 0.75)
	var t2 := _lbl(r, PR.nome(it), Vector2(tx, 42), 15, col.lightened(0.25) if not apagado else TEMA.TEXTO_3, false, true)
	DZUI.cabe(t2, tw, 0.8)
	DZUI.icon(r, "clock", Vector2(tx, 74), 16, TEMA.TEXTO_3)
	var lq := _lbl(r, PR.quando(int(g.get("quando", 0))), Vector2(tx + 22, 71), 14, TEMA.TEXTO_2, false)
	# NOVO, INDISPONÍVEL (o prazo acabou) ou o certinho de resgatado (embaixo, à direita, na linha da hora)
	var dir := W - 34.0
	if venceu:
		var iv := _pill(r, "INDISPONÍVEL", Vector2.ZERO, 13, Color(TEMA.GRAFITE, 0.95), TEMA.TEXTO_2, Color(TEMA.METAL, 0.4), 24.0)
		iv.position = Vector2(W - iv.size.x - 10, ROW_H - 36)
		dir = iv.position.x
	elif not pego:
		var nv := _pill(r, "NOVO", Vector2.ZERO, 13, TEMA.VERDE, TEMA.TEXTO, Color(TEMA.VERDE_CLARO, 0.75), 24.0)
		nv.position = Vector2(W - nv.size.x - 10, ROW_H - 36)
		dir = nv.position.x
	else:
		var ok := DZUI.icon(r, "check", Vector2(W - 34, ROW_H - 36), 22, TEMA.VERDE_CLARO)
		ok.name = "ok"
	# a hora não passa por baixo do NOVO (em outras línguas o texto fica maior): letra menor e, se nem assim, "…"
	var lw := dir - 8.0 - lq.position.x
	var fq := 14
	while fq > 13 and lq.get_minimum_size().x > lw:
		fq -= 1
		lq.add_theme_font_size_override("font_size", fq)
		lq.position.y = 71.0 + (14 - fq) * 0.5
	if lq.get_minimum_size().x > lw:
		lq.text = PR.quando_curto(int(g.get("quando", 0)))
	if lq.get_minimum_size().x > lw:
		_corta(lq, lw)
	DZUI.hit(r, func(): _pick(id))

func _pick(id: String) -> void:
	if _busy or id == _sel:
		return
	_sel = id
	_fill_list()
	_show()

# ---------------- cartinha aberta ----------------
func _show() -> void:
	for c in _letter.get_children():
		c.queue_free()
	if _lp:
		_lp.visible = true
	var W := _letter.size.x
	var H := _letter.size.y
	var g := _achar(_sel)
	_vista_aberta = _vista(g)
	if g.is_empty():
		_vazio(W, H)
		return
	if g.has("ib"):
		_show_ib(g, W, H)
		return
	if PR.equipe(g):
		_show_eq(g, W, H)
		if PR.ler(_sel):                  # abriu: sai o NOVO (a lista fica na mesma ordem até fechar a tela)
			_abertas[_sel] = true
			_head()
			_fill_list()
		return
	var it: Dictionary = g.get("item", {})
	var col := PR.cor(it)
	var pego := int(g.get("pego", 0)) > 0
	var venceu := PR.vencido(g)
	# papel da carta: chumbo chanfrado, com o filete na cor da raridade do item no alto
	var paper := _box(_letter, Vector2.ZERO, Vector2(W, H), TEMA.CHUMBO, 16)
	paper.add_theme_stylebox_override("panel", _caixa_papel())
	paper.clip_contents = true
	var stripe := TextureRect.new()
	var sg := GradientTexture2D.new()
	var sgr := Gradient.new()
	sgr.set_color(0, col)
	sgr.set_color(1, Color(col, 0.0))
	sg.gradient = sgr
	sg.width = 64
	sg.height = 4
	stripe.texture = sg
	stripe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stripe.position = Vector2.ZERO
	stripe.size = Vector2(W, 6)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(stripe)
	# aba do envelope (V) e o selo no meio
	var flap := Control.new()
	flap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(flap)
	var tw_ := W * 0.46                    # largura da coluna da mensagem
	flap.draw.connect(func():
		flap.draw_colored_polygon(PackedVector2Array([Vector2(0, 6), Vector2(W, 6), Vector2(W * 0.5, 74)]), Color(1, 1, 1, 0.025))
		flap.draw_polyline(PackedVector2Array([Vector2(0, 6), Vector2(W * 0.5, 74), Vector2(W, 6)]), Color(TEMA.METAL_CLARO, 0.14), 2.0, true)
		# linhas de papel de carta embaixo da mensagem
		var y := 150.0
		while y < H - 70:
			flap.draw_line(Vector2(28, y), Vector2(tw_ - 8, y), Color(1, 1, 1, 0.025), 1.0)
			y += 30.0)
	var seal := _box(paper, Vector2(W * 0.5 - 32, 44), Vector2(64, 64), TEMA.VERDE, 32, Color(TEMA.VERDE_CLARO, 0.9), 2)
	_sombra(seal, Color(0, 0, 0, 0.5), 6.0)
	DZUI.icon(seal, "gift", Vector2(14, 13), 36, TEMA.TEXTO)
	# ---- coluna da mensagem ----
	var x0 := 30.0
	var mw := tw_ - x0 - 10
	var y0 := 112.0
	var de := _lbl(paper, "DE: " + String(g.get("de", "EQUIPE DEADZONE")), Vector2(x0, y0), 14, TEMA.VERDE_CLARO, false, true)
	de.add_theme_constant_override("outline_size", 0)
	var tt := _lbl(paper, String(g.get("titulo", "PRESENTE")), Vector2(x0, y0 + 24), 38 if W > 900 else 32, TEMA.TEXTO)
	_wrap(tt, mw)
	var th := tt.size.y
	var msg := _lbl(paper, PR.texto(g), Vector2(x0, y0 + 30 + th + 8), 18 if W > 900 else 17, Color(TEMA.TEXTO, 0.88), false)
	msg.add_theme_constant_override("line_spacing", 4)
	_wrap(msg, mw)
	var mh := msg.size.y
	var ass := _lbl(paper, "— Equipe DEADZONE", Vector2(x0, msg.position.y + mh + 12), 20, TEMA.VERDE_CLARO)
	# hora em que chegou (embaixo, à esquerda)
	var rc := _box(paper, Vector2(x0, H - 60), Vector2(10, 40), TEMA.GRAFITE, 18)
	rc.add_theme_stylebox_override("panel", TEMA.caixa_chip())
	DZUI.icon(rc, "clock", Vector2(14, 10), 20, TEMA.TEXTO_2)
	var rl := _lbl(rc, "RECEBIDO " + PR.quando(int(g.get("quando", 0))), Vector2(42, 9), 15, TEMA.TEXTO_2, false, true)
	rc.size.x = 42 + rl.get_minimum_size().x + 16
	# ---- vitrine do item ----
	var sx := tw_ + 10
	var sw := W - sx - 22
	var cc := Vector2(sx + sw * 0.5, 236)
	_glow(paper, cc, Vector2(sw * 1.05, 330), col, 0.5)
	var rays := Control.new()
	rays.position = cc
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(rays)
	rays.draw.connect(func():
		for k in 16:
			var a := TAU * k / 16.0
			var w := 0.08 if k % 2 == 0 else 0.045
			rays.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(cos(a - w), sin(a - w)) * 300.0,
				Vector2(cos(a + w), sin(a + w)) * 300.0]), Color(col.r, col.g, col.b, 0.09 if k % 2 == 0 else 0.05)))
	var arma := String(it.get("tipo", "")) == "arma"
	var cartao := String(it.get("tipo", "")) == "cartao"
	var isz := Vector2(minf(sw - 30, 470), 200) if arma else (Vector2(minf(sw - 30, 360), 210) if cartao else Vector2(190, 190))
	var im := _img(paper, PR.icone(it), cc - isz * 0.5, isz)
	if cartao:
		im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if venceu:
		im.modulate = Color(0.55, 0.55, 0.58)
	var fl := im.create_tween().set_loops()
	fl.tween_property(im, "position:y", im.position.y - 7, 1.5).set_trans(Tween.TRANS_SINE)
	fl.tween_property(im, "position:y", im.position.y, 1.5).set_trans(Tween.TRANS_SINE)
	if arma:
		var sk := PR.skin(it)
		var hold := Control.new()
		hold.position = im.position
		hold.size = isz
		hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		paper.add_child(hold)
		Nuvem.cobrir(hold, ["arma:" + sk], Callable(), true, 84.0)
	var ny := cc.y + 118
	var nm := _lbl(paper, PR.nome(it), Vector2(sx, ny), 34, TEMA.TEXTO)
	nm.size.x = sw
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	nm.add_theme_constant_override("outline_size", 6)
	# chips: raridade, tipo e tempo
	var chips := []
	var cneutra := [Color(TEMA.GRAFITE, 0.92), TEMA.TEXTO, Color(TEMA.METAL_CLARO, 0.4)]
	var cverde := [TEMA.VERDE_ESC, TEMA.VERDE_CLARO, Color(TEMA.VERDE_CLARO, 0.7)]
	var ctempo := [Color(TEMA.GRAFITE, 0.92), TEMA.AMBAR_CLARO, Color(TEMA.AMBAR_CLARO, 0.55)]
	if arma or cartao or String(it.get("tipo", "")) == "caixa":
		chips.append([String(PR.RAR_NOME.get(PR.rar(it), "")), col.darkened(0.62), col.lightened(0.35), Color(col, 0.8)])
	var tn := PR.tipo_nome(it)
	if tn != "":
		chips.append([tn] + cneutra)
	var d := PR.dias(it)
	var perm := arma and (d <= 0 or GS.bought(PR.skin(it)))
	if pego:
		chips.append(["RESGATADO"] + cverde)
	elif venceu:
		chips.append(["INDISPONÍVEL", Color(TEMA.GRAFITE, 0.92), TEMA.TEXTO_3, Color(TEMA.METAL, 0.3)])
	elif cartao and d > 0:
		chips.append([Game.t("VALE POR %d DIAS") % d] + ctempo)
	elif arma:
		if perm:
			chips.append(["PARA SEMPRE"] + cverde)
		else:
			chips.append([Game.t("TEMPORÁRIA · %d DIAS") % d] + ctempo)
	var made := []
	var total := 0.0
	for ch in chips:
		var p := _pill(paper, String(ch[0]), Vector2.ZERO, 14, ch[1], ch[2], ch[3], 30.0)
		made.append(p)
		total += p.size.x + 8
	var px := sx + (sw - (total - 8)) * 0.5
	for p in made:
		p.position = Vector2(px, ny + 52)
		px += p.size.x + 8
	# botão (ou o que já foi resgatado)
	var by := H - 96.0
	if venceu:
		# o prazo de 24 horas passou: continua aqui, mas não dá mais para resgatar
		var ib := _box(paper, Vector2(sx + sw * 0.5 - 170, by), Vector2(340, 72), TEMA.GRAFITE, 4)
		ib.add_theme_stylebox_override("panel", TEMA.caixa_botao("secundario", "disabled"))
		var il := _lbl(ib, "INDISPONÍVEL", Vector2.ZERO, 34, TEMA.TEXTO_3)
		il.size = ib.size
		il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		il.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(il, ib.size.x - 24)
		var vl := _lbl(paper, "O prazo de 24 horas para resgatar acabou.", Vector2(sx, by - 36), 16, TEMA.TEXTO_2, false, true)
		vl.size.x = sw
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DZUI.cabe(vl, sw, 0.75)
	elif not pego:
		_big(paper, Vector2(sx + sw * 0.5 - 170, by), Vector2(340, 72), "RESGATAR", true, func(): _claim(_sel), true)
		# o prazo para resgatar, contando; acabou com a tela aberta: a cartinha vira INDISPONÍVEL
		var pl := _lbl(paper, "", Vector2(sx, by - 36), 16, TEMA.AMBAR_CLARO, false, true)
		pl.size.x = sw
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var gid := String(g.get("id", ""))
		TS.live(pl, func(): return PR.prazo_falta(PR.achar(gid)), func(t): return Game.t("RESGATE EM ATÉ %s") % t,
			func():
				if is_inside_tree() and not _busy:
					_redo())
	else:
		if cartao:
			var cl := _lbl(paper, "Use no Inventário: OUTROS > CARTÕES", Vector2(sx, ny + 92), 17, TEMA.TEXTO_2, false, true)
			cl.size.x = sw
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			DZUI.cabe(cl, sw, 0.75)
		if arma and not perm:
			var sk2 := PR.skin(it)
			var left := PR.falta(it)
			var tl := _lbl(paper, "", Vector2(sx, ny + 92), 18, TEMA.AMBAR_CLARO, false, true)
			tl.size.x = sw
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if left > 0:
				TS.live(tl, func(): return PR.falta(it), func(t): return "ACABA EM " + t)
			else:
				tl.text = "O TEMPO DA SKIN ACABOU"
				tl.add_theme_color_override("font_color", TEMA.TEXTO_2)
			if GS.owned(sk2):
				var w := String(GS.info(sk2).get("w", ""))
				var on := GS.equipped(w) == sk2
				_big(paper, Vector2(sx + sw * 0.5 - 150, by), Vector2(300, 64), "EQUIPADA" if on else "EQUIPAR", not on,
					func(): _equip(sk2), false, "toque" if on else "confirmar")
		elif arma and perm and GS.owned(PR.skin(it)):
			var sk3 := PR.skin(it)
			var w3 := String(GS.info(sk3).get("w", ""))
			var on3 := GS.equipped(w3) == sk3
			_big(paper, Vector2(sx + sw * 0.5 - 150, by), Vector2(300, 64), "EQUIPADA" if on3 else "EQUIPAR", not on3,
				func(): _equip(sk3), false, "toque" if on3 else "confirmar")
	paper.modulate.a = 0.0
	paper.create_tween().tween_property(paper, "modulate:a", 1.0, 0.16)

## nada na lista: um painel só, no meio da tela (a coluna vazia da lista some)
func _vazio(W: float, H: float) -> void:
	if _lp:
		_lp.visible = false
	var x0 := _ins.x + 16.0 - _letter.position.x       # a área toda (da borda da lista até a direita)
	var pw := minf(660.0, W - x0 - 40.0)
	var ph := 272.0
	var p := _box(_letter, Vector2(roundf((x0 + W - pw) * 0.5), roundf((H - ph) * 0.5) - 12), Vector2(pw, ph), TEMA.CHUMBO, 16)
	p.add_theme_stylebox_override("panel", TEMA.caixa_painel("normal"))
	var ic := DZUI.icon(p, "mail" if _cartas() else "gift", Vector2(roundf(pw * 0.5 - 48), 34), 96, Color(TEMA.METAL, 0.55))
	ic.name = "ic"
	var l := _lbl(p, "Nenhuma mensagem ainda" if _cartas() else "Nenhum presente por aqui ainda", Vector2(0, 146), 26, TEMA.TEXTO)
	l.size.x = pw
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(l, pw - 40, 0.75)
	var l2 := _lbl(p, "As mensagens da equipe do DEADZONE chegam aqui." if _cartas() else "Quando o jogo mandar um presente, ele chega aqui.",
		Vector2(20, 194), 17, TEMA.TEXTO_2, false)
	l2.size = Vector2(pw - 40, 50)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DZUI.cabe_bloco(l2, 50)
	TEMA.entrar(p, Vector2(0, 10))

## botão grande inclinado (amarelo = principal); glow: brilho pulsando em volta
## botão grande do visual novo (hot = principal, âmbar; senão secundário); glow: o brilho que passa de tempos em tempos
func _big(parent: Control, pos: Vector2, sz: Vector2, txt: String, hot: bool, cb: Callable, glow := false, som := "toque") -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = sz
	b.pivot_offset = sz * 0.5
	parent.add_child(b)
	var l := _lbl(b, "", Vector2.ZERO, 36 if sz.y >= 70 else 30, TEMA.TINTA if hot else TEMA.TEXTO)
	l.add_theme_font_override("font", TEMA.fonte_titulo(2))
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = txt
	DZUI.cabe(l, sz.x - 30, 0.7)
	var tipo := "principal" if hot else "secundario"
	var h := DZUI.hit(b, cb, som)
	TEMA.estados_hit(h, b, TEMA.caixa_botao(tipo, "normal"), TEMA.caixa_botao(tipo, "pressed"))
	if glow:
		TEMA.brilho_corrida(b)
	return b

# ---------------- cartinhas da equipe ----------------
## linha da lista: ícone do tipo (mensagem, advertência, suporte, moedas) no lugar da foto do item
func _row_eq(g: Dictionary) -> void:
	var W := _list.custom_minimum_size.x
	var id := String(g.get("id", ""))
	var lido := bool(g.get("lido", false))
	var sel := id == _sel
	var col := PR.eq_cor(g)
	var r := Control.new()
	r.custom_minimum_size = Vector2(W, ROW_H)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_child(r)
	var bg := _box(r, Vector2.ZERO, Vector2(W, ROW_H), TEMA.CHUMBO, 12)
	bg.add_theme_stylebox_override("panel", _caixa_linha(sel))
	var th := _box(r, Vector2(10, 10), Vector2(108, ROW_H - 20), TEMA.GRAFITE, 10)
	th.add_theme_stylebox_override("panel", TEMA.caixa_card("normal", col, {"sombra": 0.0, "hachura": 0.0}))
	DZUI.icon(th, PR.eq_icone(g), Vector2(54 - 27, (ROW_H - 20) * 0.5 - 27), 54, col.lightened(0.35))
	if lido:
		th.modulate = Color(0.8, 0.8, 0.82)
	var tx := 130.0
	var tw := W - tx - 12
	var t1 := _lbl(r, PR.eq_titulo(g), Vector2(tx, 10), 20, TEMA.TEXTO if not lido else TEMA.TEXTO_2)
	t1.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(t1, tw, 0.75)
	var sub := " · ".join(PR.eq_ajuste(g)) if String(g.get("equipe", "")) == "ajuste" else _linha1(PR.texto(g))
	var t2 := _lbl(r, sub, Vector2(tx, 42), 15, col.lightened(0.25) if not lido else TEMA.TEXTO_3, false, true)
	t2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_corta(t2, tw)
	DZUI.icon(r, "clock", Vector2(tx, 74), 16, TEMA.TEXTO_3)
	var lq := _lbl(r, PR.quando(int(g.get("quando", 0))), Vector2(tx + 22, 71), 14, TEMA.TEXTO_2, false)
	var dir := W - 34.0
	if not lido:
		var nv := _pill(r, "NOVO", Vector2.ZERO, 13, TEMA.VERDE, TEMA.TEXTO, Color(TEMA.VERDE_CLARO, 0.75), 24.0)
		nv.position = Vector2(W - nv.size.x - 10, ROW_H - 36)
		dir = nv.position.x
	else:
		var ok := DZUI.icon(r, "check", Vector2(W - 34, ROW_H - 36), 22, TEMA.VERDE_CLARO)
		ok.name = "ok"
	var lw := dir - 8.0 - lq.position.x
	if lq.get_minimum_size().x > lw:
		lq.text = PR.quando_curto(int(g.get("quando", 0)))
	if lq.get_minimum_size().x > lw:
		_corta(lq, lw)
	DZUI.hit(r, func(): _pick(id))

## primeira linha do texto (para a lista)
func _linha1(t: String) -> String:
	var l := t.strip_edges().split("\n", false)
	return String(l[0]) if not l.is_empty() else ""

## papel da carta da equipe e da caixa (convite, aviso): escuro e quente, faixa na cor do tipo, aba do envelope e o
## selo com o ícone
## papel da carta da equipe e da caixa (convite, aviso): chumbo chanfrado, filete na cor do tipo, aba do envelope e o
## selo (octógono) com o ícone
func _papel(W: float, H: float, col: Color, icone: String) -> Panel:
	var paper := _box(_letter, Vector2.ZERO, Vector2(W, H), TEMA.CHUMBO, 16)
	paper.add_theme_stylebox_override("panel", _caixa_papel())
	paper.clip_contents = true
	var stripe := TextureRect.new()
	var sg := GradientTexture2D.new()
	var sgr := Gradient.new()
	sgr.set_color(0, col)
	sgr.set_color(1, Color(col, 0.0))
	sg.gradient = sgr
	sg.width = 64
	sg.height = 4
	stripe.texture = sg
	stripe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stripe.size = Vector2(W, 6)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(stripe)
	var flap := Control.new()
	flap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(flap)
	flap.draw.connect(func():
		flap.draw_colored_polygon(PackedVector2Array([Vector2(0, 6), Vector2(W, 6), Vector2(W * 0.5, 74)]), Color(1, 1, 1, 0.025))
		flap.draw_polyline(PackedVector2Array([Vector2(0, 6), Vector2(W * 0.5, 74), Vector2(W, 6)]), Color(TEMA.METAL_CLARO, 0.14), 2.0, true))
	var seal := _box(paper, Vector2(W * 0.5 - 32, 44), Vector2(64, 64), col.darkened(0.5), 32, Color(col.lightened(0.3), 0.9), 2)
	_sombra(seal, Color(0, 0, 0, 0.5), 6.0)
	DZUI.icon(seal, icone, Vector2(14, 13), 36, TEMA.TEXTO)
	return paper

## vitrine da carta: brilho e raios girando em volta do centro cc (largura sw)
## vitrine da carta: brilho e raios (parados) em volta do centro cc (largura sw)
func _raios(paper: Control, cc: Vector2, sw: float, col: Color) -> void:
	_glow(paper, cc, Vector2(sw * 1.05, 320), col, 0.45)
	var rays := Control.new()
	rays.position = cc
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(rays)
	rays.draw.connect(func():
		for k in 16:
			var a := TAU * k / 16.0
			var w := 0.08 if k % 2 == 0 else 0.045
			rays.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(cos(a - w), sin(a - w)) * 280.0,
				Vector2(cos(a + w), sin(a + w)) * 280.0]), Color(col.r, col.g, col.b, 0.08 if k % 2 == 0 else 0.045)))

## disco com o ícone do tipo no centro cc
## disco (octógono) com o ícone do tipo no centro cc
func _disco(paper: Control, cc: Vector2, col: Color, icone: String) -> Panel:
	var disco := _box(paper, cc - Vector2(80, 80), Vector2(160, 160), Color(col.r * 0.2, col.g * 0.2, col.b * 0.2, 0.94), 80,
		Color(col.r, col.g, col.b, 0.85), 3)
	_sombra(disco, Color(col.r, col.g, col.b, 0.3), 16.0)
	DZUI.icon(disco, icone, Vector2(32, 32), 96, col.lightened(0.4))
	return disco

## sobe e desce devagar (o que está na vitrine)
func _flutua(c: Control) -> void:
	var fl: Tween = c.create_tween().set_loops()
	fl.tween_property(c, "position:y", c.position.y - 7, 1.5).set_trans(Tween.TRANS_SINE)
	fl.tween_property(c, "position:y", c.position.y, 1.5).set_trans(Tween.TRANS_SINE)

## a carta da equipe aberta: quem mandou, o título, o texto (rola se for comprido) e, à direita, o ícone do tipo com o
## que ela muda (advertência N de 3, Moedas DZ e dinheiro que entraram ou saíram)
func _show_eq(g: Dictionary, W: float, H: float) -> void:
	var col := PR.eq_cor(g)
	var tipo := String(g.get("equipe", "msg"))
	var paper := _papel(W, H, col, PR.eq_icone(g))
	var tw_ := W * 0.56                    # largura da coluna do texto
	# ---- coluna do texto ----
	var x0 := 30.0
	var mw := tw_ - x0 - 10
	var y0 := 112.0
	var de := _lbl(paper, "DE: EQUIPE DEADZONE", Vector2(x0, y0), 14, TEMA.VERDE_CLARO, false, true)
	de.add_theme_constant_override("outline_size", 0)
	var tt := _lbl(paper, PR.eq_titulo(g), Vector2(x0, y0 + 24), 36 if W > 900 else 30, TEMA.TEXTO)
	tt.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_wrap(tt, mw)
	var ty := tt.position.y + tt.size.y + 10
	# o texto da equipe pode ser comprido: rola dentro da carta
	var sc := ScrollContainer.new()
	sc.position = Vector2(x0, ty)
	sc.size = Vector2(mw + 6, maxf(80.0, H - 120 - ty))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(sc)
	var msg := Label.new()
	msg.text = PR.texto(g)
	msg.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	msg.add_theme_font_override("font", TEMA.fonte_corpo())
	msg.add_theme_font_size_override("font_size", 18 if W > 900 else 17)
	msg.add_theme_color_override("font_color", Color(TEMA.TEXTO, 0.9))
	msg.add_theme_constant_override("line_spacing", 4)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(mw - 8, 0)
	msg.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(msg)
	var ass := _lbl(paper, "— Equipe DEADZONE", Vector2(x0, H - 104), 20, TEMA.VERDE_CLARO)
	var rc := _box(paper, Vector2(x0, H - 60), Vector2(10, 40), TEMA.GRAFITE, 18)
	rc.add_theme_stylebox_override("panel", TEMA.caixa_chip())
	DZUI.icon(rc, "clock", Vector2(14, 10), 20, TEMA.TEXTO_2)
	var rl := _lbl(rc, "RECEBIDO " + PR.quando(int(g.get("quando", 0))), Vector2(42, 9), 15, TEMA.TEXTO_2, false, true)
	rc.size.x = 42 + rl.get_minimum_size().x + 16
	# ---- vitrine: o ícone do tipo ----
	var sx := tw_ + 10
	var sw := W - sx - 22
	var cc := Vector2(sx + sw * 0.5, 230)
	_raios(paper, cc, sw, col)
	var dz := int(g.get("dz", 0))
	var din := int(g.get("din", 0))
	var fotos := []
	if tipo == "ajuste":
		if dz != 0:
			fotos.append("res://assets/ui/moeda_dz_loja.png")
		if din != 0:
			fotos.append("res://assets/ui/dinheiro.png")
	var flutua: Array = []
	if fotos.is_empty():
		flutua.append(_disco(paper, cc, col, PR.eq_icone(g)))
	else:
		var isz := 170.0 if fotos.size() == 1 else 140.0
		var gap := 16.0
		var x := cc.x - (isz * fotos.size() + gap * (fotos.size() - 1)) * 0.5
		for f in fotos:
			flutua.append(_img(paper, f, Vector2(x, cc.y - isz * 0.5), Vector2(isz, isz)))
			x += isz + gap
	for c in flutua:
		_flutua(c)
	var ny := cc.y + 112
	match tipo:
		"aviso":
			var n := int(g.get("n", 1))
			var nm := _lbl(paper, PR.eq_titulo(g), Vector2(sx, ny), 30, TEMA.TEXTO)
			nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			nm.size.x = sw
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			DZUI.cabe(nm, sw, 0.7)
			# as 3 advertências: as que a conta já tem acesas
			var pw := 64.0
			var px := sx + sw * 0.5 - (pw * PR.AVISOS_MAX + 10 * (PR.AVISOS_MAX - 1)) * 0.5
			for i in PR.AVISOS_MAX:
				var on := i < n
				_box(paper, Vector2(px, ny + 50), Vector2(pw, 12), col if on else TEMA.GRAFITE, 4,
					col.lightened(0.3) if on else Color(TEMA.METAL, 0.35), 1)
				px += pw + 10
			var nt := _lbl(paper, "Na quarta advertência a conta é banida.", Vector2(sx, ny + 76), 16, TEMA.VERMELHO_CLARO, false, true)
			nt.size.x = sw
			nt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			DZUI.cabe(nt, sw, 0.7)
		"ajuste":
			var y := ny
			for ln in PR.eq_ajuste(g):
				var pos := String(ln).begins_with("+")
				var l := _lbl(paper, String(ln), Vector2(sx, y), 32, TEMA.VERDE_CLARO if pos else TEMA.VERMELHO_CLARO)
				l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				l.size.x = sw
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				DZUI.cabe(l, sw, 0.7)
				y += 40
			var so_mais := dz >= 0 and din >= 0 and dz + din > 0
			var p := _pill(paper, "JÁ ESTÁ NA SUA CONTA" if so_mais else "SALDO ATUALIZADO", Vector2.ZERO, 14,
				TEMA.VERDE_ESC, TEMA.VERDE_CLARO, Color(TEMA.VERDE_CLARO, 0.7), 30.0)
			p.position = Vector2(sx + sw * 0.5 - p.size.x * 0.5, y + 8)
		_:
			var nm2 := _lbl(paper, PR.eq_titulo(g), Vector2(sx, ny), 28, TEMA.TEXTO)
			nm2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			nm2.size.x = sw
			nm2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			DZUI.cabe(nm2, sw, 0.7)
			if tipo == "resp" and lobby:          # na tela CONTA BANIDA não há Configurações
				var nt2 := _lbl(paper, "Precisa de mais ajuda? Configurações > Suporte.", Vector2(sx, ny + 48), 16, TEMA.TEXTO_2, false, true)
				nt2.size.x = sw
				nt2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				DZUI.cabe(nt2, sw, 0.7)
	paper.modulate.a = 0.0
	paper.create_tween().tween_property(paper, "modulate:a", 1.0, 0.16)

# ---------------- convites e avisos (caixa do social) ----------------
func _ib_convite(e: Dictionary) -> bool:
	return String(e.get("k", "")) == "ti"

func _ib_cor(e: Dictionary) -> Color:
	return COR_CONVITE if _ib_convite(e) else COR_AVISO

func _ib_icone(e: Dictionary) -> String:
	return "team" if _ib_convite(e) else "user_add"

func _ib_titulo(e: Dictionary) -> String:
	return "CONVITE DE EQUIPE" if _ib_convite(e) else "AVISO"

## nome de quem mandou (fica como está em qualquer língua)
func _ib_nome(e: Dictionary) -> String:
	return String(e.get("n", e.get("from", "")))

## o texto já na língua do jogador: "Lobo te convidou para a equipe" / o aviso como chegou
func _ib_texto(e: Dictionary) -> String:
	if _ib_convite(e):
		return _ib_nome(e) + Game.t(" te convidou para a equipe")
	return Game.t(String(e.get("txt", "")))

## linha da lista: ícone do tipo, título, quem/o quê, hora e NOVO (fica na caixa até responder)
func _row_ib(g: Dictionary) -> void:
	var W := _list.custom_minimum_size.x
	var id := String(g.get("id", ""))
	var e: Dictionary = g.ib
	var sel := id == _sel
	var col := _ib_cor(e)
	var r := Control.new()
	r.custom_minimum_size = Vector2(W, ROW_H)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_child(r)
	var bg := _box(r, Vector2.ZERO, Vector2(W, ROW_H), TEMA.CHUMBO, 12)
	bg.add_theme_stylebox_override("panel", _caixa_linha(sel))
	var th := _box(r, Vector2(10, 10), Vector2(108, ROW_H - 20), TEMA.GRAFITE, 10)
	th.add_theme_stylebox_override("panel", TEMA.caixa_card("normal", col, {"sombra": 0.0, "hachura": 0.0}))
	DZUI.icon(th, _ib_icone(e), Vector2(54 - 27, (ROW_H - 20) * 0.5 - 27), 54, col.lightened(0.35))
	var tx := 130.0
	var tw := W - tx - 12
	var t1 := _lbl(r, _ib_titulo(e), Vector2(tx, 10), 20, TEMA.TEXTO)
	DZUI.cabe(t1, tw, 0.75)
	var t2 := _lbl(r, _ib_texto(e), Vector2(tx, 42), 15, col.lightened(0.25), false, true)
	t2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_corta(t2, tw)
	DZUI.icon(r, "clock", Vector2(tx, 74), 16, TEMA.TEXTO_3)
	var lq := _lbl(r, PR.quando(int(g.get("quando", 0))), Vector2(tx + 22, 71), 14, TEMA.TEXTO_2, false)
	var nv := _pill(r, "NOVO", Vector2.ZERO, 13, TEMA.VERDE, TEMA.TEXTO, Color(TEMA.VERDE_CLARO, 0.75), 24.0)
	nv.position = Vector2(W - nv.size.x - 10, ROW_H - 36)
	var lw := nv.position.x - 8.0 - lq.position.x
	if lq.get_minimum_size().x > lw:
		lq.text = PR.quando_curto(int(g.get("quando", 0)))
	if lq.get_minimum_size().x > lw:
		_corta(lq, lw)
	DZUI.hit(r, func(): _pick(id))

## convite ou aviso aberto: quem mandou, o que é e o texto; à direita o ícone, o nome com VER PERFIL e os botões
## (convite: ACEITAR e RECUSAR; aviso: OK, que tira da caixa)
func _show_ib(g: Dictionary, W: float, H: float) -> void:
	var e: Dictionary = g.ib
	var id := String(g.get("id", ""))
	var convite := _ib_convite(e)
	var col := _ib_cor(e)
	var paper := _papel(W, H, col, _ib_icone(e))
	var tw_ := W * 0.56                    # largura da coluna do texto
	# ---- coluna do texto ----
	var x0 := 30.0
	var mw := tw_ - x0 - 10
	var y0 := 112.0
	var de := _lbl(paper, Game.t("DE: ") + _ib_nome(e), Vector2(x0, y0), 14, TEMA.VERDE_CLARO, false, true)
	de.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	de.add_theme_constant_override("outline_size", 0)
	_corta(de, mw)
	var tt := _lbl(paper, _ib_titulo(e), Vector2(x0, y0 + 24), 36 if W > 900 else 30, TEMA.TEXTO)
	_wrap(tt, mw)
	var msg := Label.new()
	msg.text = _ib_texto(e) + "."
	if convite:
		msg.text += "\n\n" + Game.t("Aceite para entrar na equipe e jogar junto.")
	msg.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	msg.add_theme_font_override("font", TEMA.fonte_corpo())
	msg.add_theme_font_size_override("font_size", 18 if W > 900 else 17)
	msg.add_theme_color_override("font_color", Color(TEMA.TEXTO, 0.9))
	msg.add_theme_constant_override("line_spacing", 4)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	msg.position = Vector2(x0, tt.position.y + tt.size.y + 10)
	msg.custom_minimum_size = Vector2(mw - 8, 0)
	paper.add_child(msg)
	var rc := _box(paper, Vector2(x0, H - 60), Vector2(10, 40), TEMA.GRAFITE, 18)
	rc.add_theme_stylebox_override("panel", TEMA.caixa_chip())
	DZUI.icon(rc, "clock", Vector2(14, 10), 20, TEMA.TEXTO_2)
	var rl := _lbl(rc, "RECEBIDO " + PR.quando(int(g.get("quando", 0))), Vector2(42, 9), 15, TEMA.TEXTO_2, false, true)
	rc.size.x = 42 + rl.get_minimum_size().x + 16
	# ---- vitrine: o ícone, quem mandou e os botões ----
	var sx := tw_ + 10
	var sw := W - sx - 22
	var cc := Vector2(sx + sw * 0.5, 200)
	_raios(paper, cc, sw, col)
	_flutua(_disco(paper, cc, col, _ib_icone(e)))
	var ny := cc.y + 104
	var nm := _lbl(paper, _ib_nome(e), Vector2(sx, ny), 30, TEMA.TEXTO)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nm.size.x = sw
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(nm, sw, 0.6)
	var by := ny + 50
	var from := String(e.get("from", ""))
	if from != "":
		var pf := _pill(paper, "VER PERFIL", Vector2.ZERO, 15, TEMA.CHUMBO, TEMA.TEXTO, Color(TEMA.METAL, 0.4), 44.0)
		pf.size.x = maxf(pf.size.x + 16, 160.0)
		(pf.get_node("L") as Label).size = pf.size
		pf.position = Vector2(sx + sw * 0.5 - pf.size.x * 0.5, by)
		var hpf := DZUI.hit(pf, func(): _ib_perfil(from), "abrir")
		TEMA.estados_hit(hpf, pf, TEMA.caixa_botao("secundario", "normal"), TEMA.caixa_botao("secundario", "pressed"))
		by += 58
	var bw := minf(300.0, sw - 10)
	var bx := sx + sw * 0.5 - bw * 0.5
	if convite:
		_big(paper, Vector2(bx, by), Vector2(bw, 64), "ACEITAR", true, func(): _ib_aceitar(id), true, "confirmar")
		_big(paper, Vector2(bx, by + 78), Vector2(bw, 52), "RECUSAR", false, func(): _ib_recusar(id), false, "fechar")
	else:
		_big(paper, Vector2(bx, by), Vector2(bw, 64), "OK", true, func(): _ib_ok(id), false, "confirmar")
	paper.modulate.a = 0.0
	paper.create_tween().tween_property(paper, "modulate:a", 1.0, 0.16)

## o cartão do jogador (o mesmo do saguão; abre por cima desta tela)
func _ib_perfil(from: String) -> void:
	if lobby == null or not is_instance_valid(lobby):
		return
	var ls = lobby.get("social")
	if is_instance_valid(ls) and ls.has_method("open_card"):
		ls.open_card(from)

## aceitar o convite: entra na equipe e volta ao saguão para ver a equipe
func _ib_aceitar(id: String) -> void:
	var g := _achar(id)
	var s = _soc()
	if g.is_empty() or s == null:
		return
	s.accept(g.ib)
	close()

func _ib_recusar(id: String) -> void:
	var g := _achar(id)
	var s = _soc()
	if g.is_empty() or s == null:
		return
	s.refuse(g.ib)
	recarregar()

## aviso lido: sai da caixa
func _ib_ok(id: String) -> void:
	var g := _achar(id)
	var s = _soc()
	if g.is_empty() or s == null:
		return
	s.dismiss(g.ib)
	recarregar()

# ---------------- ações ----------------
func _claim(id: String) -> void:
	if _busy:
		return
	var it := PR.pegar(id)
	if it.is_empty():
		return
	_busy = true
	if lobby:
		lobby._refresh()
	_redo()
	load("res://scripts/caixa_tela.gd").mostrar_item(self, it, func(_a):
		_busy = false
		_redo())

func _all() -> void:
	if _busy:
		return
	var L := PR.pegar_todos()
	if L.is_empty():
		return
	_busy = true
	if lobby:
		lobby._refresh()
	_redo()
	_um_por_um(L, 0)

func _um_por_um(L: Array, i: int) -> void:
	if i >= L.size():
		_busy = false
		_redo()
		return
	load("res://scripts/caixa_tela.gd").mostrar_item(self, L[i], func(_a): _um_por_um(L, i + 1))

## coloca a skin na arma (tirar é na tela ARMAS, escolhendo o visual original, como as outras skins)
func _equip(sk: String) -> void:
	if not GS.owned(sk):
		return
	var w := String(GS.info(sk).get("w", ""))
	if GS.equipped(w) == sk:
		return
	GS.equip(w, sk)
	_show()
