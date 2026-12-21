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
	add_child(root)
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
	var lp := _box(root, Vector2(16, 86), Vector2(_lw, _vs.y - 102), Color(0.03, 0.035, 0.045, 0.72), 14, Color(1, 1, 1, 0.07), 1)
	var sc := ScrollContainer.new()
	sc.position = Vector2(8, 8)
	sc.size = lp.size - Vector2(16, 16)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lp.add_child(sc)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(sc.size.x - 4, 0)
	_list.add_theme_constant_override("separation", 10)
	sc.add_child(_list)
	_letter = Control.new()
	_letter.position = Vector2(_lw + 32, 86)
	_letter.size = Vector2(_vs.x - _lw - 48, _vs.y - 102)
	_letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_letter)
	var L := _lista()
	_sel = String(L[0].id) if not L.is_empty() else ""
	if abrir != "" and not _achar(abrir).is_empty():
		_sel = abrir
	_redo()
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
	if ao_fechar.is_valid():
		ao_fechar.call()
	queue_free()

# ---------------- peças ----------------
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

func _lbl(parent: Control, t: String, pos: Vector2, sz: int, col := Color.WHITE, title := true, bold := false) -> Label:
	return DZUI.label(parent, t, pos, sz, col, title, bold)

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
func _pill(parent: Control, t: String, pos: Vector2, fs: int, bg: Color, fg: Color, border := Color(0, 0, 0, 0), h := 28.0) -> Panel:
	var l := Label.new()
	l.text = t
	var fv := FontVariation.new()
	fv.base_font = Game.font_body
	fv.variation_opentype = {"wght": 800}
	l.add_theme_font_override("font", fv)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", fg)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := l.get_minimum_size().x + 22
	var p := _box(parent, pos, Vector2(w, h), bg, int(h * 0.5), border, 1 if border.a > 0 else 0)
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
func _backdrop() -> void:
	var bg := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	if _cartas():
		gr.set_color(0, Color(0.05, 0.1, 0.2))
		gr.set_color(1, Color(0.02, 0.025, 0.04))
		gr.add_point(0.5, Color(0.035, 0.055, 0.1))
	else:
		gr.set_color(0, Color(0.2, 0.035, 0.05))
		gr.set_color(1, Color(0.025, 0.025, 0.035))
		gr.add_point(0.5, Color(0.08, 0.03, 0.04))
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
		var x := -H
		while x < W:
			deco.draw_colored_polygon(PackedVector2Array([Vector2(x, H), Vector2(x + 26, H), Vector2(x + 26 + H, 0), Vector2(x + H, 0)]), Color(1, 1, 1, 0.016))
			x += 70.0
		deco.draw_rect(Rect2(0, 0, W, 74), Color(0, 0, 0, 0.38))
		deco.draw_rect(Rect2(0, 74, W, 2), Color(1.0, 0.79, 0.2, 0.55)))
	if _cartas():
		return
	# confete parado bem leve espalhado pelo fundo
	var conf := Control.new()
	conf.set_anchors_preset(Control.PRESET_FULL_RECT)
	conf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(conf)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var bits := []
	var cols := [Color(1.0, 0.79, 0.2), Color(0.9, 0.16, 0.16), Color(1, 1, 1), Color(0.25, 0.6, 1.0)]
	for i in 46:
		bits.append([Vector2(rng.randf() * _vs.x, 90 + rng.randf() * (_vs.y - 90)), rng.randf() * TAU, rng.randf_range(3, 7), cols[i % 4]])
	conf.draw.connect(func():
		for b in bits:
			var c: Color = b[3]
			conf.draw_set_transform(b[0], b[1], Vector2.ONE)
			conf.draw_rect(Rect2(-b[2], -b[2] * 0.45, b[2] * 2, b[2] * 0.9), Color(c.r, c.g, c.b, 0.09))
		conf.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE))

func _header() -> void:
	var back := _box(root, Vector2(16, 12), Vector2(54, 50), Color(1, 1, 1, 0.07), 8, Color(1, 1, 1, 0.15), 1)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	DZUI.icon(back, "back", Vector2(12, 9), 30)
	DZUI.hit(back, close, "fechar")
	_box(root, Vector2(84, 16), Vector2(5, 42), YEL, 2)
	DZUI.icon(root, "mail" if _cartas() else "gift", Vector2(100, 15), 40, YEL)
	_titulo = _lbl(root, "MENSAGENS" if _cartas() else "PRESENTES", Vector2(150, 6), 44, Color.WHITE)
	_head_extra = Control.new()
	_head_extra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_head_extra)

func _head() -> void:
	for c in _head_extra.get_children():
		c.queue_free()
	# MENSAGENS: cartinhas não abertas + convites e avisos (o mesmo número do envelope do saguão)
	var n := PR.cartas_novas() + _caixa().size() if _cartas() else PR.novos()
	if n > 0:
		var t: String
		if _cartas():
			t = (Game.t("%d NOVA") % n) if n == 1 else (Game.t("%d NOVAS") % n)
		else:
			t = (Game.t("%d NOVO") % n) if n == 1 else (Game.t("%d NOVOS") % n)
		# logo depois do título (em outras línguas ele muda de largura)
		var px := maxf(372.0, _titulo.position.x + _titulo.get_minimum_size().x + 22.0) if _titulo else 372.0
		var p := _pill(_head_extra, t, Vector2(px, 24), 16, RED, Color.WHITE, Color(1, 0.6, 0.6, 0.8), 30.0)
		_pulse(p)
	if not _cartas() and PR.resgataveis() >= 2:
		var w := 270.0
		var b := Panel.new()
		b.position = Vector2(_vs.x - w - 20, 14)
		b.size = Vector2(w, 48)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("ffc21a")
		sb.skew = Vector2(0.15, 0)
		sb.set_corner_radius_all(3)
		sb.border_color = Color("fff0a8")
		sb.border_width_top = 2
		sb.shadow_color = Color(1, 0.75, 0.1, 0.3)
		sb.shadow_size = 8
		b.add_theme_stylebox_override("panel", sb)
		_head_extra.add_child(b)
		var l := _lbl(b, "RESGATAR TODOS", Vector2.ZERO, 26, INK)
		l.size = b.size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.hit(b, _all)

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
		var e := Control.new()
		e.custom_minimum_size = Vector2(_list.custom_minimum_size.x, 140)
		_list.add_child(e)
		var l := _lbl(e, "Nenhuma mensagem ainda" if _cartas() else "Nenhum presente ainda", Vector2(0, 54), 18, GREY, false)
		l.size = Vector2(_list.custom_minimum_size.x, 30)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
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
	var bg := _box(r, Vector2.ZERO, Vector2(W, ROW_H), Color(0.09, 0.075, 0.07, 0.97) if sel else CARD, 12,
		YEL if sel else Color(1, 1, 1, 0.08), 2 if sel else 1)
	if sel:
		(bg.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(1.0, 0.75, 0.2, 0.25)
		(bg.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 10
	# foto do item num quadro com a cor da raridade
	var th := _box(r, Vector2(10, 10), Vector2(108, ROW_H - 20), Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.95), 10,
		Color(col.r, col.g, col.b, 0.7), 1)
	th.clip_contents = true
	_glow(th, Vector2(54, (ROW_H - 20) * 0.5), Vector2(140, 120), col, 0.55)
	_img(th, PR.icone(it), Vector2(6, 6), Vector2(96, ROW_H - 32))
	if pego:
		th.modulate = Color(0.75, 0.75, 0.78)
	elif venceu:
		th.modulate = Color(0.5, 0.5, 0.52)
	var d := PR.dias(it)
	if d > 0 and not pego and not venceu:
		var tp := _pill(th, Game.t("%d DIAS") % d, Vector2(0, 0), 12, Color(0.05, 0.04, 0.02, 0.85), AMBAR, Color(AMBAR.r, AMBAR.g, AMBAR.b, 0.7), 20.0)
		tp.position = Vector2(54 - tp.size.x * 0.5, ROW_H - 20 - 24)
	# textos
	var tx := 130.0
	var tw := W - tx - 12
	var apagado := pego or venceu
	var t1 := _lbl(r, String(g.get("titulo", "PRESENTE")), Vector2(tx, 10), 20, Color.WHITE if not apagado else Color(0.8, 0.82, 0.85))
	DZUI.cabe(t1, tw, 0.75)
	var t2 := _lbl(r, PR.nome(it), Vector2(tx, 42), 15, col.lightened(0.25) if not apagado else GREY, false, true)
	DZUI.cabe(t2, tw, 0.8)
	DZUI.icon(r, "clock", Vector2(tx, 74), 16, GREY)
	var lq := _lbl(r, PR.quando(int(g.get("quando", 0))), Vector2(tx + 22, 71), 14, GREY, false)
	# NOVO piscando, INDISPONÍVEL (o prazo acabou) ou o certinho de resgatado (embaixo, à direita, na linha da hora)
	var dir := W - 34.0
	if venceu:
		var iv := _pill(r, "INDISPONÍVEL", Vector2.ZERO, 12, Color(0.2, 0.21, 0.24, 0.95), Color(0.72, 0.74, 0.78), Color(1, 1, 1, 0.2), 24.0)
		iv.position = Vector2(W - iv.size.x - 10, ROW_H - 36)
		dir = iv.position.x
	elif not pego:
		var nv := _pill(r, "NOVO", Vector2.ZERO, 13, RED, Color.WHITE, Color(1, 0.6, 0.6, 0.8), 24.0)
		nv.position = Vector2(W - nv.size.x - 10, ROW_H - 36)
		_pulse(nv)
		dir = nv.position.x
	else:
		var ok := DZUI.icon(r, "check", Vector2(W - 34, ROW_H - 36), 22, VERDE)
		ok.name = "ok"
	# a hora não passa por baixo do NOVO (em outras línguas o texto fica maior): letra menor e, se nem assim, "…"
	var lw := dir - 8.0 - lq.position.x
	var fq := 14
	while fq > 11 and lq.get_minimum_size().x > lw:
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
	# papel da carta: escuro e quente, com a faixa vermelha e amarela no alto
	var paper := _box(_letter, Vector2.ZERO, Vector2(W, H), Color(0.075, 0.058, 0.058, 0.97), 16, Color(1, 0.8, 0.5, 0.16), 1)
	(paper.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.5)
	(paper.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 14
	paper.clip_contents = true
	var stripe := TextureRect.new()
	var sg := GradientTexture2D.new()
	var sgr := Gradient.new()
	sgr.set_color(0, Color(0.9, 0.12, 0.12))
	sgr.set_color(1, YEL)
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
		flap.draw_polyline(PackedVector2Array([Vector2(0, 6), Vector2(W * 0.5, 74), Vector2(W, 6)]), Color(1, 0.85, 0.6, 0.12), 2.0, true)
		# linhas de papel de carta embaixo da mensagem
		var y := 150.0
		while y < H - 70:
			flap.draw_line(Vector2(28, y), Vector2(tw_ - 8, y), Color(1, 1, 1, 0.025), 1.0)
			y += 30.0)
	var seal := _box(paper, Vector2(W * 0.5 - 32, 44), Vector2(64, 64), Color(0.72, 0.08, 0.1), 32, Color(1, 0.8, 0.35, 0.9), 2)
	(seal.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.5)
	(seal.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 6
	DZUI.icon(seal, "gift", Vector2(14, 13), 36, Color(1, 0.93, 0.75))
	# ---- coluna da mensagem ----
	var x0 := 30.0
	var mw := tw_ - x0 - 10
	var y0 := 112.0
	var de := _lbl(paper, "DE: " + String(g.get("de", "EQUIPE DEADZONE")), Vector2(x0, y0), 14, Color(YEL.r, YEL.g, YEL.b, 0.9), false, true)
	de.add_theme_constant_override("outline_size", 0)
	var tt := _lbl(paper, String(g.get("titulo", "PRESENTE")), Vector2(x0, y0 + 24), 38 if W > 900 else 32, Color.WHITE)
	_wrap(tt, mw)
	var th := tt.size.y
	var msg := _lbl(paper, PR.texto(g), Vector2(x0, y0 + 30 + th + 8), 18 if W > 900 else 17, Color(0.88, 0.88, 0.9), false)
	msg.add_theme_constant_override("line_spacing", 4)
	_wrap(msg, mw)
	var mh := msg.size.y
	var ass := _lbl(paper, "— Equipe DEADZONE", Vector2(x0, msg.position.y + mh + 12), 20, YEL)
	ass.modulate.a = 0.95
	# hora em que chegou (embaixo, à esquerda)
	var rc := _box(paper, Vector2(x0, H - 58), Vector2(10, 36), Color(1, 1, 1, 0.06), 18, Color(1, 1, 1, 0.12), 1)
	DZUI.icon(rc, "clock", Vector2(12, 8), 20, GREY)
	var rl := _lbl(rc, "RECEBIDO " + PR.quando(int(g.get("quando", 0))), Vector2(40, 7), 15, Color(0.85, 0.86, 0.9), false, true)
	rc.size.x = 40 + rl.get_minimum_size().x + 14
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
	rays.create_tween().set_loops().tween_property(rays, "rotation", TAU, 36.0).from(0.0)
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
	var nm := _lbl(paper, PR.nome(it), Vector2(sx, ny), 34, Color.WHITE)
	nm.size.x = sw
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	nm.add_theme_constant_override("outline_size", 6)
	# chips: raridade, tipo e tempo
	var chips := []
	if arma or cartao or String(it.get("tipo", "")) == "caixa":
		chips.append([String(PR.RAR_NOME.get(PR.rar(it), "")), Color(col.r, col.g, col.b, 0.2), col.lightened(0.3), col])
	var tn := PR.tipo_nome(it)
	if tn != "":
		chips.append([tn, Color(1, 1, 1, 0.08), Color(0.9, 0.91, 0.93), Color(1, 1, 1, 0.22)])
	var d := PR.dias(it)
	var perm := arma and (d <= 0 or GS.bought(PR.skin(it)))
	if pego:
		chips.append(["RESGATADO", Color(VERDE.r, VERDE.g, VERDE.b, 0.18), VERDE.lightened(0.3), VERDE])
	elif venceu:
		chips.append(["INDISPONÍVEL", Color(1, 1, 1, 0.06), Color(0.72, 0.74, 0.78), Color(1, 1, 1, 0.22)])
	elif cartao and d > 0:
		chips.append([Game.t("VALE POR %d DIAS") % d, Color(AMBAR.r, AMBAR.g, AMBAR.b, 0.18), AMBAR.lightened(0.25), AMBAR])
	elif arma:
		if perm:
			chips.append(["PARA SEMPRE", Color(VERDE.r, VERDE.g, VERDE.b, 0.18), VERDE.lightened(0.3), VERDE])
		else:
			chips.append([Game.t("TEMPORÁRIA · %d DIAS") % d, Color(AMBAR.r, AMBAR.g, AMBAR.b, 0.18), AMBAR.lightened(0.25), AMBAR])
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
		var ib := _box(paper, Vector2(sx + sw * 0.5 - 170, by), Vector2(340, 72), Color(0.16, 0.17, 0.19, 0.95), 4, Color(1, 1, 1, 0.16), 1)
		var il := _lbl(ib, "INDISPONÍVEL", Vector2.ZERO, 34, Color(0.62, 0.64, 0.68))
		il.size = ib.size
		il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		il.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(il, ib.size.x - 24)
		var vl := _lbl(paper, "O prazo de 24 horas para resgatar acabou.", Vector2(sx, by - 36), 16, GREY, false, true)
		vl.size.x = sw
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DZUI.cabe(vl, sw, 0.75)
	elif not pego:
		_big(paper, Vector2(sx + sw * 0.5 - 170, by), Vector2(340, 72), "RESGATAR", true, func(): _claim(_sel), true)
		# o prazo para resgatar, contando; acabou com a tela aberta: a cartinha vira INDISPONÍVEL
		var pl := _lbl(paper, "", Vector2(sx, by - 36), 16, AMBAR, false, true)
		pl.size.x = sw
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var gid := String(g.get("id", ""))
		TS.live(pl, func(): return PR.prazo_falta(PR.achar(gid)), func(t): return Game.t("RESGATE EM ATÉ %s") % t,
			func():
				if is_inside_tree() and not _busy:
					_redo())
	else:
		if cartao:
			var cl := _lbl(paper, "Use no Inventário: OUTROS > CARTÕES", Vector2(sx, ny + 92), 17, Color(0.85, 0.87, 0.9), false, true)
			cl.size.x = sw
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			DZUI.cabe(cl, sw, 0.75)
		if arma and not perm:
			var sk2 := PR.skin(it)
			var left := PR.falta(it)
			var tl := _lbl(paper, "", Vector2(sx, ny + 92), 18, AMBAR, false, true)
			tl.size.x = sw
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if left > 0:
				TS.live(tl, func(): return PR.falta(it), func(t): return "ACABA EM " + t)
			else:
				tl.text = "O TEMPO DA SKIN ACABOU"
				tl.add_theme_color_override("font_color", GREY)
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

func _vazio(W: float, H: float) -> void:
	var p := _box(_letter, Vector2.ZERO, Vector2(W, H), Color(0.06, 0.055, 0.06, 0.9), 16, Color(1, 1, 1, 0.08), 1)
	var ic := DZUI.icon(p, "mail" if _cartas() else "gift", Vector2(W * 0.5 - 60, H * 0.5 - 120), 120, Color(1, 1, 1, 0.12))
	ic.name = "ic"
	var l := _lbl(p, "Nenhuma mensagem ainda" if _cartas() else "Nenhum presente por aqui ainda", Vector2(0, H * 0.5 + 16), 24, Color(0.85, 0.86, 0.9))
	l.size.x = W
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var l2 := _lbl(p, "As mensagens da equipe do DEADZONE chegam aqui." if _cartas() else "Quando o jogo mandar um presente, ele chega aqui.",
		Vector2(0, H * 0.5 + 56), 17, GREY, false)
	l2.size.x = W
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## botão grande inclinado (amarelo = principal); glow: brilho pulsando em volta
func _big(parent: Control, pos: Vector2, sz: Vector2, txt: String, hot: bool, cb: Callable, glow := false, som := "toque") -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = sz
	b.pivot_offset = sz * 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ffc21a") if hot else Color(0.12, 0.13, 0.15, 0.95)
	sb.skew = Vector2(0.15, 0)
	sb.set_corner_radius_all(3)
	sb.border_color = Color("fff0a8") if hot else Color(1, 1, 1, 0.3)
	sb.border_width_top = 3 if hot else 1
	sb.border_width_bottom = 1
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.shadow_color = Color(1.0, 0.72, 0.1, 0.45) if hot else Color(0, 0, 0, 0.35)
	sb.shadow_size = 14 if hot else 6
	b.add_theme_stylebox_override("panel", sb)
	parent.add_child(b)
	var l := _lbl(b, txt, Vector2.ZERO, 36 if sz.y >= 70 else 30, INK if hot else Color.WHITE)
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if glow:
		var tw := b.create_tween().set_loops()
		tw.tween_method(func(v: float): sb.shadow_size = int(v), 10.0, 26.0, 0.8).set_trans(Tween.TRANS_SINE)
		tw.tween_method(func(v: float): sb.shadow_size = int(v), 26.0, 10.0, 0.8).set_trans(Tween.TRANS_SINE)
	DZUI.hit(b, cb, som)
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
	var bg := _box(r, Vector2.ZERO, Vector2(W, ROW_H), Color(0.09, 0.075, 0.07, 0.97) if sel else CARD, 12,
		YEL if sel else Color(1, 1, 1, 0.08), 2 if sel else 1)
	if sel:
		(bg.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(1.0, 0.75, 0.2, 0.25)
		(bg.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 10
	var th := _box(r, Vector2(10, 10), Vector2(108, ROW_H - 20), Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.95), 10,
		Color(col.r, col.g, col.b, 0.7), 1)
	th.clip_contents = true
	_glow(th, Vector2(54, (ROW_H - 20) * 0.5), Vector2(140, 120), col, 0.5)
	DZUI.icon(th, PR.eq_icone(g), Vector2(54 - 27, (ROW_H - 20) * 0.5 - 27), 54, col.lightened(0.35))
	if lido:
		th.modulate = Color(0.8, 0.8, 0.82)
	var tx := 130.0
	var tw := W - tx - 12
	var t1 := _lbl(r, PR.eq_titulo(g), Vector2(tx, 10), 20, Color.WHITE if not lido else Color(0.8, 0.82, 0.85))
	t1.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(t1, tw, 0.75)
	var sub := " · ".join(PR.eq_ajuste(g)) if String(g.get("equipe", "")) == "ajuste" else _linha1(PR.texto(g))
	var t2 := _lbl(r, sub, Vector2(tx, 42), 15, col.lightened(0.25) if not lido else GREY, false, true)
	t2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_corta(t2, tw)
	DZUI.icon(r, "clock", Vector2(tx, 74), 16, GREY)
	var lq := _lbl(r, PR.quando(int(g.get("quando", 0))), Vector2(tx + 22, 71), 14, GREY, false)
	var dir := W - 34.0
	if not lido:
		var nv := _pill(r, "NOVO", Vector2.ZERO, 13, RED, Color.WHITE, Color(1, 0.6, 0.6, 0.8), 24.0)
		nv.position = Vector2(W - nv.size.x - 10, ROW_H - 36)
		_pulse(nv)
		dir = nv.position.x
	else:
		var ok := DZUI.icon(r, "check", Vector2(W - 34, ROW_H - 36), 22, VERDE)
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
func _papel(W: float, H: float, col: Color, icone: String) -> Panel:
	var paper := _box(_letter, Vector2.ZERO, Vector2(W, H), Color(0.075, 0.058, 0.058, 0.97), 16, Color(1, 0.8, 0.5, 0.16), 1)
	(paper.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.5)
	(paper.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 14
	paper.clip_contents = true
	var stripe := TextureRect.new()
	var sg := GradientTexture2D.new()
	var sgr := Gradient.new()
	sgr.set_color(0, col.darkened(0.2))
	sgr.set_color(1, YEL)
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
		flap.draw_polyline(PackedVector2Array([Vector2(0, 6), Vector2(W * 0.5, 74), Vector2(W, 6)]), Color(1, 0.85, 0.6, 0.12), 2.0, true))
	var seal := _box(paper, Vector2(W * 0.5 - 32, 44), Vector2(64, 64), col.darkened(0.45), 32, Color(1, 0.8, 0.35, 0.9), 2)
	(seal.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.5)
	(seal.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 6
	DZUI.icon(seal, icone, Vector2(14, 13), 36, Color(1, 0.93, 0.75))
	return paper

## vitrine da carta: brilho e raios girando em volta do centro cc (largura sw)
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
	rays.create_tween().set_loops().tween_property(rays, "rotation", TAU, 40.0).from(0.0)

## disco com o ícone do tipo no centro cc
func _disco(paper: Control, cc: Vector2, col: Color, icone: String) -> Panel:
	var disco := _box(paper, cc - Vector2(80, 80), Vector2(160, 160), Color(col.r * 0.2, col.g * 0.2, col.b * 0.2, 0.92), 80,
		Color(col.r, col.g, col.b, 0.85), 3)
	(disco.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(col.r, col.g, col.b, 0.35)
	(disco.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 18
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
	var de := _lbl(paper, "DE: EQUIPE DEADZONE", Vector2(x0, y0), 14, Color(YEL.r, YEL.g, YEL.b, 0.9), false, true)
	de.add_theme_constant_override("outline_size", 0)
	var tt := _lbl(paper, PR.eq_titulo(g), Vector2(x0, y0 + 24), 36 if W > 900 else 30, Color.WHITE)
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
	msg.add_theme_font_override("font", Game.font_body)
	msg.add_theme_font_size_override("font_size", 18 if W > 900 else 17)
	msg.add_theme_color_override("font_color", Color(0.9, 0.9, 0.92))
	msg.add_theme_constant_override("line_spacing", 4)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(mw - 8, 0)
	msg.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(msg)
	var ass := _lbl(paper, "— Equipe DEADZONE", Vector2(x0, H - 104), 20, YEL)
	ass.modulate.a = 0.95
	var rc := _box(paper, Vector2(x0, H - 58), Vector2(10, 36), Color(1, 1, 1, 0.06), 18, Color(1, 1, 1, 0.12), 1)
	DZUI.icon(rc, "clock", Vector2(12, 8), 20, GREY)
	var rl := _lbl(rc, "RECEBIDO " + PR.quando(int(g.get("quando", 0))), Vector2(40, 7), 15, Color(0.85, 0.86, 0.9), false, true)
	rc.size.x = 40 + rl.get_minimum_size().x + 14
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
			var nm := _lbl(paper, PR.eq_titulo(g), Vector2(sx, ny), 30, Color.WHITE)
			nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			nm.size.x = sw
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			DZUI.cabe(nm, sw, 0.7)
			# as 3 advertências: as que a conta já tem acesas
			var pw := 64.0
			var px := sx + sw * 0.5 - (pw * PR.AVISOS_MAX + 10 * (PR.AVISOS_MAX - 1)) * 0.5
			for i in PR.AVISOS_MAX:
				var on := i < n
				_box(paper, Vector2(px, ny + 50), Vector2(pw, 12), col if on else Color(1, 1, 1, 0.1), 6,
					col.lightened(0.3) if on else Color(1, 1, 1, 0.18), 1)
				px += pw + 10
			var nt := _lbl(paper, "Na quarta advertência a conta é banida.", Vector2(sx, ny + 76), 16, Color(1.0, 0.72, 0.6), false, true)
			nt.size.x = sw
			nt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			DZUI.cabe(nt, sw, 0.7)
		"ajuste":
			var y := ny
			for ln in PR.eq_ajuste(g):
				var pos := String(ln).begins_with("+")
				var l := _lbl(paper, String(ln), Vector2(sx, y), 32, VERDE.lightened(0.2) if pos else Color(1.0, 0.45, 0.4))
				l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				l.size.x = sw
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				DZUI.cabe(l, sw, 0.7)
				y += 40
			var so_mais := dz >= 0 and din >= 0 and dz + din > 0
			var p := _pill(paper, "JÁ ESTÁ NA SUA CONTA" if so_mais else "SALDO ATUALIZADO", Vector2.ZERO, 14,
				Color(VERDE.r, VERDE.g, VERDE.b, 0.18), VERDE.lightened(0.3), VERDE, 30.0)
			p.position = Vector2(sx + sw * 0.5 - p.size.x * 0.5, y + 8)
		_:
			var nm2 := _lbl(paper, PR.eq_titulo(g), Vector2(sx, ny), 28, Color.WHITE)
			nm2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			nm2.size.x = sw
			nm2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			DZUI.cabe(nm2, sw, 0.7)
			if tipo == "resp" and lobby:          # na tela CONTA BANIDA não há Configurações
				var nt2 := _lbl(paper, "Precisa de mais ajuda? Configurações > Suporte.", Vector2(sx, ny + 48), 16, GREY, false, true)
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
	var bg := _box(r, Vector2.ZERO, Vector2(W, ROW_H), Color(0.09, 0.075, 0.07, 0.97) if sel else CARD, 12,
		YEL if sel else Color(1, 1, 1, 0.08), 2 if sel else 1)
	if sel:
		(bg.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(1.0, 0.75, 0.2, 0.25)
		(bg.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 10
	var th := _box(r, Vector2(10, 10), Vector2(108, ROW_H - 20), Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.95), 10,
		Color(col.r, col.g, col.b, 0.7), 1)
	th.clip_contents = true
	_glow(th, Vector2(54, (ROW_H - 20) * 0.5), Vector2(140, 120), col, 0.5)
	DZUI.icon(th, _ib_icone(e), Vector2(54 - 27, (ROW_H - 20) * 0.5 - 27), 54, col.lightened(0.35))
	var tx := 130.0
	var tw := W - tx - 12
	var t1 := _lbl(r, _ib_titulo(e), Vector2(tx, 10), 20, Color.WHITE)
	DZUI.cabe(t1, tw, 0.75)
	var t2 := _lbl(r, _ib_texto(e), Vector2(tx, 42), 15, col.lightened(0.25), false, true)
	t2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_corta(t2, tw)
	DZUI.icon(r, "clock", Vector2(tx, 74), 16, GREY)
	var lq := _lbl(r, PR.quando(int(g.get("quando", 0))), Vector2(tx + 22, 71), 14, GREY, false)
	var nv := _pill(r, "NOVO", Vector2.ZERO, 13, RED, Color.WHITE, Color(1, 0.6, 0.6, 0.8), 24.0)
	nv.position = Vector2(W - nv.size.x - 10, ROW_H - 36)
	_pulse(nv)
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
	var de := _lbl(paper, Game.t("DE: ") + _ib_nome(e), Vector2(x0, y0), 14, Color(YEL.r, YEL.g, YEL.b, 0.9), false, true)
	de.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	de.add_theme_constant_override("outline_size", 0)
	_corta(de, mw)
	var tt := _lbl(paper, _ib_titulo(e), Vector2(x0, y0 + 24), 36 if W > 900 else 30, Color.WHITE)
	_wrap(tt, mw)
	var msg := Label.new()
	msg.text = _ib_texto(e) + "."
	if convite:
		msg.text += "\n\n" + Game.t("Aceite para entrar na equipe e jogar junto.")
	msg.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	msg.add_theme_font_override("font", Game.font_body)
	msg.add_theme_font_size_override("font_size", 18 if W > 900 else 17)
	msg.add_theme_color_override("font_color", Color(0.9, 0.9, 0.92))
	msg.add_theme_constant_override("line_spacing", 4)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	msg.position = Vector2(x0, tt.position.y + tt.size.y + 10)
	msg.custom_minimum_size = Vector2(mw - 8, 0)
	paper.add_child(msg)
	var rc := _box(paper, Vector2(x0, H - 58), Vector2(10, 36), Color(1, 1, 1, 0.06), 18, Color(1, 1, 1, 0.12), 1)
	DZUI.icon(rc, "clock", Vector2(12, 8), 20, GREY)
	var rl := _lbl(rc, "RECEBIDO " + PR.quando(int(g.get("quando", 0))), Vector2(40, 7), 15, Color(0.85, 0.86, 0.9), false, true)
	rc.size.x = 40 + rl.get_minimum_size().x + 14
	# ---- vitrine: o ícone, quem mandou e os botões ----
	var sx := tw_ + 10
	var sw := W - sx - 22
	var cc := Vector2(sx + sw * 0.5, 200)
	_raios(paper, cc, sw, col)
	_flutua(_disco(paper, cc, col, _ib_icone(e)))
	var ny := cc.y + 104
	var nm := _lbl(paper, _ib_nome(e), Vector2(sx, ny), 30, Color.WHITE)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nm.size.x = sw
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(nm, sw, 0.6)
	var by := ny + 50
	var from := String(e.get("from", ""))
	if from != "":
		var pf := _pill(paper, "VER PERFIL", Vector2.ZERO, 14, Color(1, 1, 1, 0.07), Color(0.88, 0.9, 0.95), Color(1, 1, 1, 0.3), 32.0)
		pf.position = Vector2(sx + sw * 0.5 - pf.size.x * 0.5, by)
		DZUI.hit(pf, func(): _ib_perfil(from), "abrir")
		by += 50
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
