## TERMOS DE USO e POLÍTICA DE PRIVACIDADE dentro do jogo (Configurações > Conta e Avisos), no lugar de abrir o
## navegador do celular: tela cheia deitada, como o navegador interno dos jogos de celular. Barra de cima com as duas
## abas e o X; índice das seções na esquerda (tocar pula para a seção e a seção que está na tela fica acesa); o
## documento numa folha clara que rola com o dedo, com barra de leitura no alto e botão de voltar ao topo.
## Leve: só é carregada quando o jogador toca na linha (settings_screen.gd faz load(...).new() na hora), não está em
## nenhuma lista de pré-carregamento e sai da memória ao fechar. O texto vem de res://docs/<língua>.json (o mesmo das
## páginas do site, tools/docs_site.py); língua sem arquivo usa o inglês e, sem ele, o português.
## Formato de cada parágrafo no arquivo: "- " = item de lista, "> " = aviso em destaque, **assim** = negrito.
extends CanvasLayer

const RED := Color(0.88, 0.1, 0.12)
const BAR := Color(0.067, 0.071, 0.086)        # barra de cima
const SIDE := Color(0.09, 0.098, 0.118)        # coluna do índice
const PAGE := Color(0.84, 0.855, 0.875)        # fundo atrás da folha
const PAPER := Color(0.99, 0.99, 0.993)        # folha
const INK := Color(0.105, 0.118, 0.145)        # texto da folha
const INK2 := Color(0.32, 0.35, 0.4)           # texto mais fraco da folha
const LINHA := Color(0.87, 0.88, 0.9)
const TOP_H := 80.0
const FS := 21                                 # letra do texto corrido

var qual := "termos"           # "termos" ou "privacidade" (quem abre escolhe antes do add_child)
var _d := {}                   # arquivo da língua
var _ui := {}
var root: Control
var _vs := Vector2.ZERO
var _iw := 300.0               # largura do índice
var _abas := {}
var _lsc: ScrollContainer      # índice
var _lista: VBoxContainer
var _sc: ScrollContainer       # folha
var _mc: MarginContainer
var _corpo: VBoxContainer
var _secs: Array = []          # [nó da seção na folha, item do índice]
var _atual := -1
var _topo: Panel
var _topo_on := false
var _prog: ColorRect
var _rola: Tween
var _fixo := -1                 # seção tocada no índice: fica acesa até o jogador rolar com o dedo
var _fixo_v := 0.0
var _fb: FontVariation
var _fm: FontVariation
var _lc := "pt"                # língua do texto que foi carregado (para as maiúsculas)
var _ov: CanvasLayer            # marcador de FPS (fica por cima de tudo, em cima das abas): escondido enquanto lê

func _ready() -> void:
	layer = 32
	_ov = get_tree().root.get_node_or_null("Overlay") as CanvasLayer     # igual ao editor do HUD
	if _ov:
		_ov.visible = false
		_ov.set_process_input(false)
	_carregar()
	_fb = _peso(700)
	_fm = _peso(500)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED    # o texto já vem na língua do jogador
	add_child(root)
	_vs = root.get_viewport_rect().size
	_iw = clampf(_vs.x * 0.235, 250.0, 330.0)
	var bg := ColorRect.new()
	bg.color = PAGE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	_folha()
	_lado()
	_barra()
	_botao_topo()
	_mostrar(qual)
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.16)

func _peso(w: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = Game.font_body
	f.variation_opentype = {0x77676874: w}     # eixo "wght" pelo código: com o nome em texto o Godot 4.7 ignora o peso
	return f

## arquivo da língua do jogo (res://docs/<código>.json); sem ele, inglês; sem ele, português
func _carregar() -> void:
	var L = load("res://scripts/lang.gd")
	for c in [String(L.atual), "en", "pt"]:
		var p := "res://docs/%s.json" % c
		if not FileAccess.file_exists(p):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(p))
		if d is Dictionary and d.get("termos") is Dictionary and d.get("privacidade") is Dictionary:
			_d = d
			_lc = c
			break
	var u = _d.get("ui", {})
	_ui = u if u is Dictionary else {}

func _u(k: String, padrao: String) -> String:
	return String(_ui.get(k, padrao))

## MAIÚSCULAS com a regra da língua do texto (String.to_upper ignora a língua: em turco "i" vira "I" em vez de "İ")
func _up(t: String) -> String:
	var ts := TextServerManager.get_primary_interface()
	return ts.string_to_upper(t, _lc) if ts != null else t.to_upper()

func _exit_tree() -> void:
	if is_instance_valid(_ov):
		_ov.visible = true
		_ov.set_process_input(true)

func _fechar() -> void:
	if _rola:
		_rola.kill()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.12)
	tw.tween_callback(queue_free)

# ---------------- barra de cima: logo, abas e fechar ----------------
func _barra() -> void:
	var b := ColorRect.new()
	b.color = BAR
	b.size = Vector2(_vs.x, TOP_H)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(b)
	DZUI.logo(root, Vector2(22, 18), 44, _iw - 44)
	var x := _iw + 16.0
	var livre := _vs.x - 100.0 - x            # espaço das duas abas (o X fica na direita)
	for e in [["termos", "doc", "Termos de uso"], ["privacidade", "lock", "Política de privacidade"]]:
		var k: String = e[0]
		var t := _up(_u(k, e[2]))
		var w := clampf(_fb.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 92.0, 220.0, livre * 0.5 - 8.0)
		var p := Panel.new()
		p.position = Vector2(x, 14)
		p.size = Vector2(w, TOP_H - 28)
		root.add_child(p)
		var ic := DZUI.icon(p, e[1], Vector2(22, (p.size.y - 24) * 0.5), 24)
		var l := Label.new()
		l.text = t
		l.add_theme_font_override("font", _fb)
		l.add_theme_font_size_override("font_size", 21)
		l.position = Vector2(58, (p.size.y - 30) * 0.5)
		l.size = Vector2(w - 70, 30)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(l)
		DZUI.cabe(l, w - 70)
		DZUI.hit(p, func(): _trocar(k), "aba")
		_abas[k] = [p, l, ic]
		x += w + 10.0
	var xb := Panel.new()
	xb.position = Vector2(_vs.x - 82, 14)
	xb.size = Vector2(62, 52)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.border_color = Color(1, 1, 1, 0.2)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	xb.add_theme_stylebox_override("panel", sb)
	root.add_child(xb)
	DZUI.icon(xb, "close", Vector2(17, 12), 28)
	DZUI.hit(xb, _fechar, "fechar")
	# linha de baixo e a barra de leitura (quanto do documento já passou)
	var ln := ColorRect.new()
	ln.color = Color(1, 1, 1, 0.07)
	ln.position = Vector2(0, TOP_H - 4)
	ln.size = Vector2(_vs.x, 4)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ln)
	_prog = ColorRect.new()
	_prog.color = RED
	_prog.position = Vector2(0, TOP_H - 4)
	_prog.size = Vector2(0, 4)
	_prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_prog)

func _estilo_aba(k: String, sel: bool) -> void:
	var a: Array = _abas.get(k, [])
	if a.is_empty():
		return
	var sb := StyleBoxFlat.new()
	sb.skew = Vector2(-0.2, 0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	if sel:
		sb.bg_color = RED
		sb.border_color = Color(1, 0.6, 0.55)
		sb.shadow_color = Color(RED.r, RED.g, RED.b, 0.45)
		sb.shadow_size = 8
	else:
		sb.bg_color = Color(1, 1, 1, 0.04)
		sb.border_color = Color(1, 1, 1, 0.14)
	(a[0] as Panel).add_theme_stylebox_override("panel", sb)
	(a[1] as Label).add_theme_color_override("font_color", Color.WHITE if sel else Color(0.7, 0.73, 0.77))
	(a[2] as TextureRect).modulate = Color.WHITE if sel else Color(0.7, 0.73, 0.77)

# ---------------- índice (esquerda) ----------------
func _lado() -> void:
	var s := ColorRect.new()
	s.color = SIDE
	s.position = Vector2(0, TOP_H)
	s.size = Vector2(_iw, _vs.y - TOP_H)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(s)
	var h := _rotulo(root, _up(_u("nesta", "Nesta página")), Vector2(24, TOP_H + 18), 16, Color(1, 1, 1, 0.45), _fb)
	h.size.x = _iw - 40
	_lsc = ScrollContainer.new()
	_lsc.position = Vector2(0, TOP_H + 52)
	_lsc.size = Vector2(_iw, _vs.y - TOP_H - 52 - 70)
	_lsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_lsc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	root.add_child(_lsc)
	_lista = VBoxContainer.new()
	_lista.custom_minimum_size = Vector2(_iw, 0)
	_lista.add_theme_constant_override("separation", 2)
	_lsc.add_child(_lista)
	# rodapé do índice: onde tirar dúvidas (o suporte do próprio jogo)
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.08)
	sep.position = Vector2(20, _vs.y - 66)
	sep.size = Vector2(_iw - 40, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sep)
	DZUI.icon(root, "chat", Vector2(22, _vs.y - 50), 24, Color(1, 1, 1, 0.55))
	var f := _rotulo(root, _u("duvidas", "Dúvidas? Configurações › Suporte"), Vector2(56, _vs.y - 60), 16, Color(1, 1, 1, 0.6), _fm)
	# quebra de linha ANTES do tamanho, e avisar o Label que o tamanho mínimo mudou: ele já está na tela com o
	# mínimo da frase numa linha só e, sem o aviso, o Godot não deixa ficar mais estreito (em russo passava do índice)
	f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	f.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	f.update_minimum_size()
	f.size = Vector2(_iw - 70, 46)
	DZUI.cabe_bloco(f, 44)

func _item_indice(i: int, titulo: String) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(_iw, 52)
	var n := Label.new()
	n.text = "%02d" % (i + 1)
	n.add_theme_font_override("font", Game.font_title)
	n.add_theme_font_size_override("font_size", 21)
	n.add_theme_color_override("font_color", RED)
	n.position = Vector2(22, 12)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(n)
	var l := Label.new()
	l.text = titulo
	l.name = "t"
	l.add_theme_font_override("font", _fm)
	l.add_theme_font_size_override("font_size", 18)
	l.position = Vector2(62, 14)
	l.size = Vector2(_iw - 76, 26)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	_estilo_item(p, false)
	DZUI.hit(p, func(): _ir(i), "toque")
	_lista.add_child(p)
	return p

func _estilo_item(p: Panel, sel: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.075) if sel else Color(0, 0, 0, 0)
	sb.border_color = RED
	sb.border_width_left = 4 if sel else 0
	p.add_theme_stylebox_override("panel", sb)
	var l := p.get_node_or_null("t") as Label
	if l:
		l.add_theme_color_override("font_color", Color.WHITE if sel else Color(0.66, 0.69, 0.74))

func _acender(i: int) -> void:
	if i == _atual or i < 0 or i >= _secs.size():
		return
	if _atual >= 0 and _atual < _secs.size():
		_estilo_item(_secs[_atual][1], false)
	_atual = i
	var it: Panel = _secs[i][1]
	_estilo_item(it, true)
	_lsc.ensure_control_visible(it)

# ---------------- folha (direita) ----------------
func _folha() -> void:
	_sc = ScrollContainer.new()
	_sc.position = Vector2(_iw, TOP_H)
	_sc.size = Vector2(_vs.x - _iw, _vs.y - TOP_H)
	_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_sc)
	var vb := _sc.get_v_scroll_bar()
	_estilo_rolagem(vb)
	vb.value_changed.connect(_rolou)
	var pw := minf(_sc.size.x - 60.0, 940.0)
	var lado := int(floorf((_sc.size.x - 12.0 - pw) * 0.5))
	_mc = MarginContainer.new()
	_mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mc.add_theme_constant_override("margin_left", lado)
	_mc.add_theme_constant_override("margin_right", lado)
	_mc.add_theme_constant_override("margin_top", 26)
	_mc.add_theme_constant_override("margin_bottom", 70)
	_sc.add_child(_mc)
	_corpo = VBoxContainer.new()
	_corpo.add_theme_constant_override("separation", 0)
	_mc.add_child(_corpo)

func _estilo_rolagem(b: VScrollBar) -> void:
	var tr := StyleBoxFlat.new()
	tr.bg_color = Color(0, 0, 0, 0.07)
	tr.set_corner_radius_all(5)
	tr.content_margin_left = 5
	tr.content_margin_right = 5
	b.add_theme_stylebox_override("scroll", tr)
	for k in [["grabber", 0.42], ["grabber_highlight", 0.55], ["grabber_pressed", 0.7]]:
		var g := StyleBoxFlat.new()
		g.bg_color = Color(RED.r, RED.g, RED.b, float(k[1]) + 0.25)
		g.set_corner_radius_all(5)
		b.add_theme_stylebox_override(String(k[0]), g)

func _trocar(k: String) -> void:
	if k != qual:
		_mostrar(k)

## monta o documento k ("termos" ou "privacidade") na folha e no índice
func _mostrar(k: String) -> void:
	if not (_d.get(k) is Dictionary):
		k = "termos" if _d.get("termos") is Dictionary else ""
	qual = k
	for a in _abas:
		_estilo_aba(a, a == k)
	if _rola:
		_rola.kill()
	for c in _corpo.get_children():
		_corpo.remove_child(c)
		c.queue_free()
	for c in _lista.get_children():
		_lista.remove_child(c)
		c.queue_free()
	_secs.clear()
	_atual = -1
	if k == "":
		var l := _rotulo(_corpo, "…", Vector2.ZERO, 26, INK2, _fb)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	var D: Dictionary = _d[k]
	var secoes: Array = D.get("secoes", []) if D.get("secoes") is Array else []
	_cabecalho(D, secoes)
	var folha := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 46
	sb.content_margin_right = 46
	sb.content_margin_top = 34
	sb.content_margin_bottom = 40
	sb.shadow_color = Color(0, 0, 0, 0.12)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	folha.add_theme_stylebox_override("panel", sb)
	folha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corpo.add_child(folha)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	folha.add_child(vb)
	var res = D.get("resumo", [])
	if res is Array and not res.is_empty():
		_resumo(vb, res)
		_espaco(vb, 34)
	for i in secoes.size():
		var s = secoes[i]
		if not (s is Dictionary):
			continue
		if i > 0:
			_espaco(vb, 30)
			var ln := ColorRect.new()
			ln.color = LINHA
			ln.custom_minimum_size = Vector2(0, 1)
			ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(ln)
			_espaco(vb, 30)
		var sv := _secao(vb, _secs.size(), s)
		var it := _item_indice(_secs.size(), String(s.get("c", s.get("t", ""))))
		_secs.append([sv, it])
	_fim(vb)
	_sc.scroll_vertical = 0
	_prog.size.x = 0.0
	_fixo = -1
	_acender(0)
	_mostrar_topo(false)

## faixa escura no alto da folha: título, data, tempo de leitura e a introdução
func _cabecalho(D: Dictionary, secoes: Array) -> void:
	var hp := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.085, 0.092, 0.11)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.content_margin_left = 46
	sb.content_margin_right = 46
	sb.content_margin_top = 30
	sb.content_margin_bottom = 32
	sb.border_color = RED
	sb.border_width_bottom = 4
	hp.add_theme_stylebox_override("panel", sb)
	hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corpo.add_child(hp)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	hp.add_child(vb)
	var k := Label.new()
	k.text = _up(_u("oficial", "DEADZONE · DOCUMENTO OFICIAL"))
	k.add_theme_font_override("font", _fb)
	k.add_theme_font_size_override("font_size", 16)
	k.add_theme_color_override("font_color", Color(1, 0.36, 0.33))
	vb.add_child(k)
	var t := Label.new()
	t.text = _up(String(D.get("titulo", "")))
	t.add_theme_font_override("font", Game.font_title)
	t.add_theme_font_size_override("font_size", 52)
	t.add_theme_color_override("font_color", Color.WHITE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(t)
	# palavras do documento / 200 por minuto
	var n := 0
	for s in secoes:
		if s is Dictionary and s.get("b") is Array:
			for p in s.b:
				n += String(p).split(" ", false).size()
	var meta := Label.new()
	meta.text = String(D.get("atualizado", "")) + "   •   " + _u("leitura", "%d min de leitura").replace("%d", str(maxi(1, ceili(n / 200.0))))
	meta.add_theme_font_override("font", _fm)
	meta.add_theme_font_size_override("font_size", 18)
	meta.add_theme_color_override("font_color", Color(0.66, 0.69, 0.74))
	meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(meta)
	var intro := String(D.get("intro", ""))
	if intro != "":
		_espaco(vb, 8)
		_txt(vb, intro, 20, Color(0.84, 0.86, 0.89))

## caixa "resumo rápido" com os pontos principais
func _resumo(parent: Control, itens: Array) -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 0.945, 0.94)
	sb.border_color = RED
	sb.border_width_left = 5
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 18
	sb.content_margin_bottom = 20
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	p.add_child(vb)
	var t := Label.new()
	t.text = _up(_u("resumo", "Resumo rápido"))
	t.add_theme_font_override("font", _fb)
	t.add_theme_font_size_override("font_size", 17)
	t.add_theme_color_override("font_color", Color(0.75, 0.07, 0.09))
	vb.add_child(t)
	for it in itens:
		_item_lista(vb, String(it))

## uma seção: número no quadrado vermelho, título e os parágrafos
func _secao(parent: Control, i: int, s: Dictionary) -> VBoxContainer:
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	parent.add_child(sv)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	sv.add_child(hb)
	var num := Panel.new()
	num.custom_minimum_size = Vector2(46, 46)
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var nb := StyleBoxFlat.new()
	nb.bg_color = RED
	nb.set_corner_radius_all(6)
	num.add_theme_stylebox_override("panel", nb)
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(num)
	var nl := Label.new()
	nl.text = "%02d" % (i + 1)
	nl.add_theme_font_override("font", Game.font_title)
	nl.add_theme_font_size_override("font_size", 24)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nl.size = Vector2(46, 46)
	num.add_child(nl)
	var tt := Label.new()
	tt.text = String(s.get("t", ""))
	tt.add_theme_font_override("font", _fb)
	tt.add_theme_font_size_override("font_size", 28)
	tt.add_theme_color_override("font_color", INK)
	tt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tt.custom_minimum_size = Vector2(0, 46)
	hb.add_child(tt)
	var blocos = s.get("b", [])
	if blocos is Array:
		for b in blocos:
			var p := String(b)
			if p.begins_with("- "):
				_item_lista(sv, p.substr(2))
			elif p.begins_with("> "):
				_aviso(sv, p.substr(2))
			else:
				_txt(sv, p, FS, INK)
	return sv

func _item_lista(parent: Control, txt: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	parent.add_child(hb)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(6, 0)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(pad)
	var dot := Control.new()
	dot.custom_minimum_size = Vector2(10, 28)
	dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.draw.connect(func(): dot.draw_circle(Vector2(5, 15), 4.0, RED, true, -1.0, true))
	hb.add_child(dot)
	var r := _txt(hb, txt, FS, INK)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _aviso(parent: Control, txt: String) -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.93, 0.945, 0.965)
	sb.border_color = Color(0.32, 0.45, 0.62)
	sb.border_width_left = 4
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 18
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	p.add_child(hb)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/icons/alert.svg")
	ic.modulate = Color(0.32, 0.45, 0.62)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(26, 26)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(ic)
	var r := _txt(hb, txt, FS - 1, Color(0.17, 0.22, 0.3))
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL

## fim da folha: "fim do documento" e o botão de voltar ao topo
func _fim(parent: Control) -> void:
	_espaco(parent, 44)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(hb)
	for i in 3:
		if i == 1:
			var l := Label.new()
			l.text = _up(_u("fim", "Fim do documento"))
			l.add_theme_font_override("font", _fb)
			l.add_theme_font_size_override("font_size", 16)
			l.add_theme_color_override("font_color", INK2)
			hb.add_child(l)
		else:
			var ln := ColorRect.new()
			ln.color = LINHA
			ln.custom_minimum_size = Vector2(120, 2)
			ln.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(ln)
	_espaco(parent, 22)
	var cc := CenterContainer.new()
	parent.add_child(cc)
	var b := Panel.new()
	var txt := _up(_u("topo", "Voltar ao topo"))
	b.custom_minimum_size = Vector2(maxf(260.0, _fb.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 90.0), 58)
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED
	sb.skew = Vector2(-0.2, 0)
	sb.set_corner_radius_all(3)
	sb.border_color = Color(1, 0.6, 0.55)
	sb.set_border_width_all(2)
	b.add_theme_stylebox_override("panel", sb)
	cc.add_child(b)
	var seta := _seta(b, Vector2(34, 29), 9.0, Color.WHITE)
	seta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l2 := Label.new()
	l2.text = txt
	l2.add_theme_font_override("font", _fb)
	l2.add_theme_font_size_override("font_size", 20)
	l2.position = Vector2(60, 14)
	l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l2)
	DZUI.hit(b, _subir, "toque")

func _espaco(parent: Control, h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)

func _rotulo(parent: Control, t: String, pos: Vector2, fs: int, col: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

## parágrafo com quebra de linha e **negrito**
func _txt(parent: Control, t: String, fs: int, col: Color) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", Game.font_body)
	r.add_theme_font_override("bold_font", _fb)
	r.add_theme_font_size_override("normal_font_size", fs)
	r.add_theme_font_size_override("bold_font_size", fs)
	r.add_theme_color_override("default_color", col)
	r.add_theme_constant_override("line_separation", 5)
	r.text = _bb(t)
	parent.add_child(r)
	return r

static func _bb(s: String) -> String:
	var parts := s.replace("[", "[lb]").split("**")
	var out := ""
	var neg := false
	for i in parts.size():
		if i > 0:
			out += "[/b]" if neg else "[b]"
			neg = not neg
		out += parts[i]
	if neg:
		out += "[/b]"
	return out

## seta para cima desenhada (botões de voltar ao topo)
func _seta(parent: Control, c: Vector2, r: float, col: Color) -> Control:
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(s)
	s.draw.connect(func():
		s.draw_polyline(PackedVector2Array([c + Vector2(-r, r * 0.5), c + Vector2(0, -r * 0.5), c + Vector2(r, r * 0.5)]), col, 3.5, true))
	return s

# ---------------- rolagem: barra de leitura, seção acesa no índice e botão de topo ----------------
func _y_secao(i: int) -> float:
	var n: Control = _secs[i][0]
	return n.global_position.y - _mc.global_position.y

func _rolou(v: float) -> void:
	var b := _sc.get_v_scroll_bar()
	var mx := maxf(1.0, b.max_value - b.page)
	_prog.size.x = _vs.x * clampf(v / mx, 0.0, 1.0)
	if _secs.is_empty():
		return
	if _fixo >= 0 and _fixo < _secs.size():
		# tocou numa seção do índice: ela fica acesa (mesmo curta ou no fim da página) até o dedo rolar a folha
		if (_rola and _rola.is_running()) or absf(v - _fixo_v) < 3.0:
			_acender(_fixo)
			_mostrar_topo(v > 600.0)
			return
		_fixo = -1
	var i := 0
	if v >= mx - 2.0:
		i = _secs.size() - 1             # chegou no fim: a última seção
	else:
		var linha := v + _sc.size.y * 0.4     # a seção que já passou de 40% da tela é a que está sendo lida
		for k in _secs.size():
			if _y_secao(k) <= linha:
				i = k
	_acender(i)
	_mostrar_topo(v > 600.0)

func _ir(i: int) -> void:
	if i < 0 or i >= _secs.size():
		return
	var b := _sc.get_v_scroll_bar()
	var alvo := clampf(_y_secao(i) - 18.0, 0.0, maxf(0.0, b.max_value - b.page))
	_fixo = i
	_fixo_v = alvo
	_rolar_para(alvo)
	_acender(i)

func _subir() -> void:
	_fixo = -1
	_rolar_para(0.0)

func _rolar_para(y: float) -> void:
	if _rola:
		_rola.kill()
	var b := _sc.get_v_scroll_bar()
	var d := absf(b.value - y)
	_rola = create_tween()
	_rola.tween_property(b, "value", y, clampf(d / 4000.0, 0.18, 0.45)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _botao_topo() -> void:
	_topo = Panel.new()
	_topo.size = Vector2(64, 64)
	_topo.position = Vector2(_vs.x - 100, _vs.y - 100)
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED
	sb.set_corner_radius_all(32)
	sb.border_color = Color(1, 0.6, 0.55)
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 8
	_topo.add_theme_stylebox_override("panel", sb)
	root.add_child(_topo)
	_seta(_topo, Vector2(32, 34), 11.0, Color.WHITE)
	DZUI.hit(_topo, _subir, "toque")
	_topo.visible = false
	_topo.modulate.a = 0.0

func _mostrar_topo(on: bool) -> void:
	if on == _topo_on:
		return
	_topo_on = on
	if on:
		_topo.visible = true
	var tw := _topo.create_tween()
	tw.tween_property(_topo, "modulate:a", 1.0 if on else 0.0, 0.15)
	if not on:
		tw.tween_callback(func(): _topo.visible = _topo_on)
