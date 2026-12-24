extends Control
## Botões da voz na partida: MICROFONE e SOM (redondos, como os do HUD), com a escolha escrita embaixo.
## MICROFONE abre TODOS / EQUIPE / DESLIGADO (no Contra Squad só EQUIPE / DESLIGADO).
## SOM abre TODOS / EQUIPE / DESLIGADO e embaixo os PARCEIROS (até 3): botão de mudo no começo, o nome e a barra de
## volume (arrastar até o fim também deixa mudo; subir de novo desmuta). O anel dourado acende com a voz (o meu
## microfone / os outros tocando) e o nome do parceiro que está falando fica dourado. Sem microfone no aplicativo o
## microfone fica apagado e, tocado, mostra o aviso. Dentro do HUD da partida os toques passam pelo hud.tb (vários
## dedos ao mesmo tempo, sem mexer o analógico nem a câmera); fora dele são botões comuns.
## Uso: var vh = preload("res://scripts/voz_hud.gd").new(); raiz_do_hud.add_child(vh); vh.position = ...;
## vh.setup(voz). Tamanho: 122 x 72 (o menu abre embaixo ou em cima e nunca sai da tela).

signal mudou(mic_alvo: String, som_de: String)   # a pessoa escolheu outra opção (main.gd guarda para a próxima)

const D := 52.0                      # diâmetro dos botões (o mesmo dos de cima do HUD)
const VAO := 18.0
const MENU_W := 372.0
const SEG_H := 46.0
const LINHA := 50.0
const MAX_PARC := 3
const OURO := Color(1.0, 0.79, 0.2)
const VERMELHO := Color(1.0, 0.38, 0.32)
const OPCOES := [["todos", "TODOS", "globe"], ["equipe", "EQUIPE", "team"], ["ninguem", "DESLIGADO", ""]]

var voz: Node = null
var b_mic: Button
var b_som: Button
var _hud: Node = null
var _tbs: Array[Control] = []
var _l_mic: Label
var _l_som: Label
var _anel_mic: Panel
var _anel_som: Panel
var _alerta: TextureRect
var _menu: Panel
var _menu_tit: Label
var _menu_de := ""                   # "mic" | "som" | "" (fechado)
var _menu_ate := 0
var _ops: Array[Button] = []
var _st_op: StyleBoxFlat
var _st_sel: StyleBoxFlat
var _st_aperto: StyleBoxFlat
var _parc_tit: Label
var _vazio: Label
var _linhas: Array[Control] = []     # uma por parceiro
var _mudos_b: Array[Button] = []
var _nomes: Array[Label] = []
var _barras: Array[Control] = []
var _pcts: Array[Label] = []
var _pids: Array[String] = ["", "", ""]
var _vals: Array[float] = [1.0, 1.0, 1.0]
var _fala: Array[float] = [0.0, 0.0, 0.0]
var _arrasta := -1                   # barra sendo arrastada (fora do HUD)
var _aviso: Panel
var _aviso_l: Label
var _aviso_ate := 0
var _estado := ""
var _nv_mic := 0.0
var _nv_som := 0.0
var _prox_ver := 0
var _alfa := 1.0                     # visibilidade da peça no Editar HUD (só nos botões)
static var _texs := {}

func _init() -> void:
	size = Vector2(D * 2.0 + VAO, D + 20.0)
	custom_minimum_size = size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anel_mic = _anel(0.0)
	_anel_som = _anel(D + VAO)
	b_mic = _botao("mic_off", 0.0)
	b_som = _botao("volume", D + VAO)
	_l_mic = _rotulo(0.0)
	_l_som = _rotulo(D + VAO)
	_alerta = TextureRect.new()
	_alerta.texture = _tex("alert")
	_alerta.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_alerta.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_alerta.size = Vector2(20, 20)
	_alerta.position = Vector2(D - 16.0, -4.0)
	_alerta.modulate = OURO
	_alerta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alerta.visible = false
	add_child(_alerta)
	_montar_menu()
	_montar_aviso()
	b_mic.pressed.connect(_toque_mic)
	b_som.pressed.connect(_toque_som)

## liga os botões num voz.gd
func setup(v) -> void:
	_soltar_voz()
	voz = v if (is_instance_valid(v) and v is Node) else null
	if voz != null:
		if voz.has_signal("falando") and not voz.is_connected("falando", _falando):
			voz.connect("falando", _falando)
		if voz.has_signal("mic_negado") and not voz.is_connected("mic_negado", _negado):
			voz.connect("mic_negado", _negado)
	_atualizar(true)

func _soltar_voz() -> void:
	if is_instance_valid(voz):
		if voz.has_signal("falando") and voz.is_connected("falando", _falando):
			voz.disconnect("falando", _falando)
		if voz.has_signal("mic_negado") and voz.is_connected("mic_negado", _negado):
			voz.disconnect("mic_negado", _negado)
	voz = null

func _enter_tree() -> void:
	# dentro do HUD da partida (tem tb/untb): os toques passam por ele
	_hud = null
	var p := get_parent()
	while p != null:
		if p.has_method("tb") and p.has_method("untb"):
			_hud = p
			break
		p = p.get_parent()
	if _hud == null:
		return
	_reg(b_mic, {"tap": _toque_mic})
	_reg(b_som, {"tap": _toque_som})
	# o menu aberto fica por cima de tudo ("prio": nem a lista dos itens do chão nem a câmera pegam o toque)
	_reg(_menu, {"prio": true, "tap": func() -> void: _menu_ate = Time.get_ticks_msec() + 8000})
	for i in _ops.size():
		_reg(_ops[i], {"prio": true, "tap": _escolher.bind(i)})
	for i in MAX_PARC:
		_reg(_mudos_b[i], {"prio": true, "tap": _toque_mudo.bind(i)})
		_reg(_barras[i], {"prio": true, "down_at": _barra_em.bind(i), "drag": _barra_em.bind(i), "up": _barra_fim.bind(i)})

func _reg(c: Control, opts: Dictionary) -> void:
	_hud.call("tb", c, opts)
	_tbs.append(c)

func _exit_tree() -> void:
	if is_instance_valid(_hud):
		for c in _tbs:
			_hud.call("untb", c)
	for c in _tbs:
		if is_instance_valid(c):
			c.mouse_filter = Control.MOUSE_FILTER_STOP
	_tbs.clear()
	_hud = null

# ---------------------------------------------------------------- montagem

static func _tex(nome: String) -> Texture2D:
	if _texs.has(nome):
		return _texs[nome]
	var p := "res://assets/icons/%s.svg" % nome
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_texs[nome] = t
	return t

func _caixa(bg: Color, borda: Color, largura: int, raio: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = borda
	sb.set_border_width_all(largura)
	sb.set_corner_radius_all(raio)
	sb.anti_aliasing = true
	return sb

func _fonte(peso: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = Game.font_body
	fv.variation_opentype = {"wght": peso}
	return fv

## botão redondo no estilo do HUD (apertado: amarelo com o desenho escuro)
func _botao(icone: String, x: float) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.position = Vector2(x, 0.0)
	b.size = Vector2(D, D)
	b.icon = _tex(icone)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	var sb := _caixa(Color(0.07, 0.09, 0.11, 0.5), Color(1, 1, 1, 0.42), 2, int(D))
	sb.set_content_margin_all(D * 0.22)
	var sp: StyleBoxFlat = sb.duplicate()
	sp.bg_color = Color(OURO, 0.9)
	sp.border_color = Color(1, 1, 1, 0.9)
	for k in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, sb)
	b.add_theme_stylebox_override("pressed", sp)
	b.add_theme_stylebox_override("hover_pressed", sp)
	b.add_theme_color_override("icon_normal_color", Color(1, 1, 1, 0.95))
	b.add_theme_color_override("icon_hover_color", Color(1, 1, 1, 0.95))
	b.add_theme_color_override("icon_pressed_color", Color(0.1, 0.09, 0.06))
	b.add_theme_color_override("icon_hover_pressed_color", Color(0.1, 0.09, 0.06))
	b.set_meta("sb", sb)
	b.set_meta("sp", sp)
	b.set_meta("round", true)
	add_child(b)
	return b

## anel dourado em volta do botão: acende com a voz
func _anel(x: float) -> Panel:
	var p := Panel.new()
	p.position = Vector2(x - 5.0, -5.0)
	p.size = Vector2(D + 10.0, D + 10.0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := _caixa(Color(OURO, 0.18), OURO, 3, int(D))
	p.add_theme_stylebox_override("panel", sb)
	p.modulate.a = 0.0
	add_child(p)
	return p

func _rotulo(x: float) -> Label:
	var l := DZUI.label(self, "", Vector2(x - VAO * 0.5, D + 3.0), 12, Color.WHITE, false, true)
	l.size = Vector2(D + VAO, 17.0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	l.clip_text = true
	return l

func _montar_menu() -> void:
	_menu = Panel.new()
	_menu.visible = false
	_menu.z_index = 50                   # por cima dos outros botões do HUD
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu.size = Vector2(MENU_W, 100.0)
	_menu.add_theme_stylebox_override("panel", _caixa(Color(0.05, 0.055, 0.07, 0.95), Color(1, 1, 1, 0.16), 1, 12))
	add_child(_menu)
	_menu_tit = DZUI.label(_menu, "", Vector2(14, 8), 13, Color(1, 1, 1, 0.55), false, true)
	_menu_tit.size = Vector2(MENU_W - 28.0, 20.0)
	_st_op = _caixa(Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.1), 1, 9)
	_st_sel = _caixa(Color(OURO, 0.16), OURO, 2, 9)
	_st_aperto = _caixa(Color(OURO, 0.34), OURO, 2, 9)
	for sb in [_st_op, _st_sel, _st_aperto]:
		(sb as StyleBoxFlat).content_margin_left = 6.0
		(sb as StyleBoxFlat).content_margin_right = 6.0
	var fo := _fonte(800)
	for i in OPCOES.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size = Vector2(100.0, SEG_H)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 20)
		b.add_theme_constant_override("h_separation", 6)
		b.add_theme_font_override("font", fo)
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_stylebox_override("pressed", _st_aperto)
		b.add_theme_stylebox_override("hover_pressed", _st_aperto)
		b.add_theme_stylebox_override("focus", _st_op)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.add_theme_color_override("icon_pressed_color", Color.WHITE)
		b.set_meta("sp", _st_aperto)
		b.clip_text = true
		b.pressed.connect(_escolher.bind(i))
		_menu.add_child(b)
		_ops.append(b)
	# parceiros (só no menu do som)
	_parc_tit = DZUI.label(_menu, "", Vector2(14, 0), 12, Color(1, 1, 1, 0.5), false, true)
	_parc_tit.size = Vector2(MENU_W - 28.0, 18.0)
	_vazio = DZUI.label(_menu, "", Vector2(14, 0), 13, Color(1, 1, 1, 0.45), false, false)
	_vazio.size = Vector2(MENU_W - 28.0, 22.0)
	var fn := _fonte(700)
	for i in MAX_PARC:
		var ln := Control.new()
		ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ln.size = Vector2(MENU_W - 16.0, LINHA - 4.0)
		_menu.add_child(ln)
		_linhas.append(ln)
		var fundo := Panel.new()
		fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fundo.size = ln.size
		fundo.add_theme_stylebox_override("panel", _caixa(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.0), 0, 9))
		ln.add_child(fundo)
		# botão de mudo (no começo da linha)
		var mb := Button.new()
		mb.focus_mode = Control.FOCUS_NONE
		mb.position = Vector2(4.0, (ln.size.y - 38.0) * 0.5)
		mb.size = Vector2(38, 38)
		mb.expand_icon = true
		mb.icon = _tex("volume")
		var sb := _caixa(Color(0.07, 0.09, 0.11, 0.7), Color(1, 1, 1, 0.35), 2, 19)
		sb.set_content_margin_all(8.0)
		var sp: StyleBoxFlat = sb.duplicate()
		sp.bg_color = Color(OURO, 0.9)
		for k in ["normal", "hover", "focus", "disabled"]:
			mb.add_theme_stylebox_override(k, sb)
		mb.add_theme_stylebox_override("pressed", sp)
		mb.add_theme_stylebox_override("hover_pressed", sp)
		mb.set_meta("sb", sb)
		mb.set_meta("sp", sp)
		mb.set_meta("round", true)
		mb.pressed.connect(_toque_mudo.bind(i))
		ln.add_child(mb)
		_mudos_b.append(mb)
		var nm := DZUI.label(ln, "", Vector2(50.0, (ln.size.y - 20.0) * 0.5), 14, Color.WHITE, false, false)
		nm.add_theme_font_override("font", fn)
		nm.size = Vector2(104.0, 20.0)
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_nomes.append(nm)
		# barra de volume (área de toque da altura da linha; o desenho é a trilha fina com a bolinha)
		var br := Control.new()
		br.position = Vector2(158.0, 0.0)
		br.size = Vector2(MENU_W - 220.0, ln.size.y)
		br.mouse_filter = Control.MOUSE_FILTER_STOP
		br.draw.connect(_desenhar_barra.bind(i))
		br.gui_input.connect(_barra_mouse.bind(i))
		ln.add_child(br)
		_barras.append(br)
		var pc := DZUI.label(ln, "", Vector2(MENU_W - 58.0, (ln.size.y - 18.0) * 0.5), 12, Color(1, 1, 1, 0.8), false, true)
		pc.size = Vector2(40.0, 18.0)
		pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_pcts.append(pc)

func _montar_aviso() -> void:
	_aviso = Panel.new()
	_aviso.visible = false
	_aviso.z_index = 50
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso.add_theme_stylebox_override("panel", _caixa(Color(0.08, 0.06, 0.02, 0.95), OURO, 2, 10))
	add_child(_aviso)
	_aviso_l = DZUI.label(_aviso, "", Vector2(14, 8), 15, OURO, false, true)
	_aviso_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aviso_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## trilha (cinza), a parte cheia (dourada; vermelha apagada quando mudo) e a bolinha
func _desenhar_barra(i: int) -> void:
	var br := _barras[i]
	var h := br.size.y
	var x0 := 10.0
	var x1 := br.size.x - 10.0
	var y := h * 0.5
	var v := _vals[i]
	var mudo := v <= 0.0
	var trilha := _caixa(Color(1, 1, 1, 0.18), Color(1, 1, 1, 0.0), 0, 3)
	br.draw_style_box(trilha, Rect2(x0, y - 3.0, x1 - x0, 6.0))
	if v > 0.0:
		var cheia := _caixa(OURO, Color(1, 1, 1, 0.0), 0, 3)
		br.draw_style_box(cheia, Rect2(x0, y - 3.0, maxf((x1 - x0) * v, 6.0), 6.0))
	var kx := x0 + (x1 - x0) * v
	br.draw_circle(Vector2(kx, y), 10.0, Color(0, 0, 0, 0.35), true, -1.0, true)
	br.draw_circle(Vector2(kx, y), 9.0, Color(1, 1, 1) if not mudo else Color(0.75, 0.75, 0.75), true, -1.0, true)
	br.draw_circle(Vector2(kx, y), 9.0, OURO if not mudo else VERMELHO, false, 2.0, true)

# ---------------------------------------------------------------- estado

func _pode_mic() -> bool:
	if voz == null or not is_instance_valid(voz) or not voz.has_method("pode_mic"):
		return false
	var r: Variant = voz.call("pode_mic")
	return r is bool and r

func _pode_todos() -> bool:
	if voz == null or not is_instance_valid(voz) or not voz.has_method("pode_todos"):
		return true
	return voz.call("pode_todos") == true

## lê um campo do voz sem confiar no tipo
func _campo(nome: String) -> Variant:
	return voz.get(nome) if voz != null and is_instance_valid(voz) else null

func _sim(nome: String) -> bool:
	var v: Variant = _campo(nome)
	return v is bool and v

## escolha atual do microfone: desligado (ou sem microfone) é DESLIGADO
func _sel_mic() -> String:
	if not _pode_mic() or not _sim("mic"):
		return "ninguem"
	var a := str(_campo("mic_alvo"))
	if a == "todos" and not _pode_todos():
		return "equipe"
	return a if a == "todos" or a == "equipe" else "ninguem"

func _sel_som() -> String:
	if not _sim("som"):
		return "ninguem"
	var s := str(_campo("som_de"))
	if s == "todos" and not _pode_todos():
		return "equipe"
	return s if s == "todos" or s == "ninguem" else "equipe"

static func _nome(k: String) -> String:
	for o in OPCOES:
		if o[0] == k:
			return o[1]
	return "EQUIPE"

func _atualizar(forca: bool) -> void:
	var pm := _pode_mic()
	var sm := _sel_mic()
	var ss := _sel_som()
	var e := "%s|%s|%s|%s" % [voz != null, pm, sm, ss]
	if _menu.visible:
		_ler_parceiros()
	if e == _estado and not forca:
		return
	_estado = e
	b_mic.icon = _tex("mic" if sm != "ninguem" else "mic_off")
	b_mic.modulate = Color.WHITE if pm else Color(0.62, 0.62, 0.62, 0.6)
	_alerta.visible = voz != null and not pm
	_l_mic.text = Game.t(_nome(sm))
	_caber(_l_mic, 12, _l_mic.size.x - 2.0)
	_l_mic.modulate = Color.WHITE if sm != "ninguem" else Color(1, 1, 1, 0.6)
	b_som.icon = _tex("volume" if ss != "ninguem" else "volume_off")
	_l_som.text = Game.t(_nome(ss))
	_caber(_l_som, 12, _l_som.size.x - 2.0)
	_l_som.modulate = Color.WHITE if ss != "ninguem" else Color(1, 1, 1, 0.6)
	if _menu.visible:
		_pintar_opcoes()

## as opções que valem agora (no Contra Squad não tem TODOS)
func _opcoes_vis() -> Array[int]:
	var r: Array[int] = []
	for i in OPCOES.size():
		if OPCOES[i][0] == "todos" and not _pode_todos():
			continue
		r.append(i)
	return r

func _pintar_opcoes() -> void:
	var sel := _sel_mic() if _menu_de == "mic" else _sel_som()
	var vis := _opcoes_vis()
	var gap := 6.0
	var w := (MENU_W - 16.0 - gap * (vis.size() - 1)) / maxf(vis.size(), 1)
	for i in _ops.size():
		var b := _ops[i]
		var k := vis.find(i)
		b.visible = k >= 0
		if k < 0:
			continue
		b.position = Vector2(8.0 + (w + gap) * k, 32.0)
		b.size = Vector2(w, SEG_H)
		var o: Array = OPCOES[i]
		var ic: String = o[2]
		if ic == "":
			ic = "mic_off" if _menu_de == "mic" else "volume_off"
		b.icon = _tex(ic)
		b.text = Game.t(o[1])
		_caber(b, 14, w - 12.0 - 26.0)          # sem cortar a palavra (DESLIGADO e as traduções compridas)
		var on: bool = o[0] == sel
		var st: StyleBoxFlat = _st_sel if on else _st_op
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", st)
		b.set_meta("sb", st)
		b.remove_meta("shown")
		var cor := OURO if on else Color(1, 1, 1, 0.92)
		for kk in ["font_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(kk, cor)
		for kk in ["icon_normal_color", "icon_hover_color", "icon_focus_color"]:
			b.add_theme_color_override(kk, cor)

## letra menor só quando a palavra não cabe (até 8)
func _caber(c: Control, tam: int, livre: float) -> void:
	var f: Font = c.get_theme_font("font")
	var txt: String = c.get("text")
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x if f else 0.0
	c.add_theme_font_size_override("font_size", tam if w <= livre else maxi(8, floori(tam * livre / w)))

## lista de parceiros do menu do som (nome, mudo, volume) e o tamanho do menu
func _ler_parceiros() -> void:
	var y := 32.0 + SEG_H + 12.0
	if _menu_de != "som":
		_parc_tit.visible = false
		_vazio.visible = false
		for ln in _linhas:
			ln.visible = false
		_menu.size = Vector2(MENU_W, y)
		return
	var lista: Array = []
	if voz != null and is_instance_valid(voz) and voz.has_method("equipe"):
		var r: Variant = voz.call("equipe")
		if r is Array:
			lista = r
	_parc_tit.visible = true
	_parc_tit.text = Game.t("PARCEIROS")
	_parc_tit.position = Vector2(14.0, y)
	y += 22.0
	var n := 0
	for e in lista:
		if n >= MAX_PARC:
			break
		if not (e is Array) or (e as Array).size() < 2:
			continue
		var pid := str(e[0])
		if pid == "":
			continue
		var ln := _linhas[n]
		ln.visible = true
		ln.position = Vector2(8.0, y)
		_pids[n] = pid
		_nomes[n].text = str(e[1])
		var mudo: bool = voz.call("esta_mudo", pid) == true
		var v := 0.0 if mudo else clampf(float(voz.call("volume", pid)), 0.0, 1.0)
		if n != _arrasta:
			_vals[n] = v
		_pintar_linha(n)
		y += LINHA
		n += 1
	for i in range(n, MAX_PARC):
		_linhas[i].visible = false
		_pids[i] = ""
	_vazio.visible = n == 0
	if n == 0:
		_vazio.text = Game.t("Sem parceiros nesta partida")
		_vazio.position = Vector2(14.0, y)
		y += 28.0
	_menu.size = Vector2(MENU_W, y + 6.0)

func _pintar_linha(i: int) -> void:
	var v := _vals[i]
	var mudo := v <= 0.0
	var mb := _mudos_b[i]
	mb.icon = _tex("volume_off" if mudo else "volume")
	var cor := VERMELHO if mudo else Color(1, 1, 1, 0.95)
	mb.add_theme_color_override("icon_normal_color", cor)
	mb.add_theme_color_override("icon_hover_color", cor)
	_pcts[i].text = Game.t("MUDO") if mudo else "%d%%" % roundi(v * 100.0)
	_caber(_pcts[i], 12, 40.0)          # palavra comprida em outra língua: letra menor, sem sair da linha
	_pcts[i].modulate = VERMELHO if mudo else Color.WHITE
	var f := clampf(_fala[i], 0.0, 1.0)
	_nomes[i].modulate = Color.WHITE.lerp(OURO, f) if not mudo else Color(1, 1, 1, 0.5)
	_barras[i].queue_redraw()

# ---------------------------------------------------------------- toques

func _toque_mic() -> void:
	if voz == null or not is_instance_valid(voz):
		return
	if not _pode_mic():
		_fechar_menu()
		_avisar(_motivo_sem_mic())
		return
	if _menu_de == "mic":
		_fechar_menu()
	else:
		_abrir_menu("mic")

func _toque_som() -> void:
	if voz == null or not is_instance_valid(voz):
		return
	if _menu_de == "som":
		_fechar_menu()
	else:
		_abrir_menu("som")

func _escolher(i: int) -> void:
	if voz == null or not is_instance_valid(voz) or i < 0 or i >= OPCOES.size() or _menu_de == "":
		return
	var k: String = OPCOES[i][0]
	if k == "todos" and not _pode_todos():
		return
	if _menu_de == "mic":
		voz.set("mic_alvo", k)
		voz.call("ligar_mic", k != "ninguem")
		if k != "ninguem" and not _sim("mic") and not _pode_mic():
			_avisar(_motivo_sem_mic())
	else:
		voz.set("som_de", k)
		voz.set("som", k != "ninguem")
	DZUI.som("confirmar" if k != "ninguem" else "fechar")
	_fechar_menu()
	_atualizar(true)
	mudou.emit(_sel_mic(), _sel_som())

func _toque_mudo(i: int) -> void:
	if voz == null or not is_instance_valid(voz) or i < 0 or i >= MAX_PARC or _pids[i] == "":
		return
	var pid := _pids[i]
	var mudo: bool = voz.call("esta_mudo", pid) == true
	voz.call("mutar", pid, not mudo)
	DZUI.som("fechar" if not mudo else "confirmar")
	_menu_ate = Time.get_ticks_msec() + 8000
	_ler_parceiros()

## dedo na barra (lugar na tela): volume do jogador; no fim da barra fica mudo
func _barra_em(p: Vector2, i: int) -> void:
	if voz == null or not is_instance_valid(voz) or i < 0 or i >= MAX_PARC or _pids[i] == "":
		return
	var br := _barras[i]
	var r := br.get_global_rect()
	var esc := br.get_global_transform().get_scale().x
	var x0 := r.position.x + 10.0 * esc
	var x1 := r.end.x - 10.0 * esc
	var v := clampf((p.x - x0) / maxf(x1 - x0, 1.0), 0.0, 1.0)
	if v < 0.03:
		v = 0.0
	_arrasta = i
	_vals[i] = v
	voz.call("definir_volume", _pids[i], v)
	_menu_ate = Time.get_ticks_msec() + 8000
	_pintar_linha(i)

func _barra_fim(i: int) -> void:
	if _arrasta == i:
		_arrasta = -1
	_ler_parceiros()

## fora do HUD da partida: a barra com o mouse ou o toque comum
func _barra_mouse(e: InputEvent, i: int) -> void:
	var br := _barras[i]
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if (e as InputEventMouseButton).pressed:
			_barra_em(br.get_global_transform() * (e as InputEventMouseButton).position, i)
		else:
			_barra_fim(i)
	elif e is InputEventMouseMotion and _arrasta == i and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT):
		_barra_em(br.get_global_transform() * (e as InputEventMouseMotion).position, i)

static func _motivo_sem_mic() -> String:
	if not bool(ProjectSettings.get_setting("audio/driver/enable_input", false)) and not Engine.has_singleton("DzVoz"):
		return Game.t("Atualize o aplicativo para usar o microfone")
	return Game.t("Microfone indisponível neste aparelho")

func _abrir_menu(qual: String) -> void:
	_menu_de = qual
	_menu_tit.text = Game.t("MICROFONE" if qual == "mic" else "SOM")
	_pintar_opcoes()
	_ler_parceiros()
	_aviso.visible = false
	var b := b_mic if qual == "mic" else b_som
	_menu.visible = true
	_inteiro()
	_menu.global_position = _lugar(_menu.size, b.get_global_rect().get_center().x)
	_menu_ate = Time.get_ticks_msec() + 8000

func _fechar_menu() -> void:
	_menu_de = ""
	_menu.visible = false
	_arrasta = -1

## onde cabe uma caixa (embaixo dos botões; sem espaço embaixo, em cima), centrada em cx e dentro da tela
## (o menu e o aviso ficam sempre no tamanho normal: _inteiro)
func _lugar(t: Vector2, cx: float) -> Vector2:
	var vs := get_viewport_rect().size
	var r := get_global_rect()
	var gx := cx - t.x * 0.5
	var gy := r.end.y + 6.0
	if gy + t.y > vs.y - 8.0:
		gy = r.position.y - t.y - 6.0
	return Vector2(clampf(gx, 8.0, maxf(8.0, vs.x - t.x - 8.0)), clampf(gy, 8.0, maxf(8.0, vs.y - t.y - 8.0)))

## Editar HUD: a visibilidade e o tamanho da peça valem só para os botões; o menu e o aviso ficam sempre inteiros
## (sem transparência e no tamanho normal), senão com a peça apagada o menu abriria invisível
func _inteiro() -> void:
	if not is_equal_approx(modulate.a, 1.0):
		_alfa = clampf(modulate.a, 0.0, 1.0)
		modulate.a = 1.0
		for c in [b_mic, b_som, _l_mic, _l_som, _anel_mic, _anel_som, _alerta]:
			(c as CanvasItem).self_modulate.a = _alfa
	var e := scale
	var inv := Vector2(1.0 / maxf(e.x, 0.01), 1.0 / maxf(e.y, 0.01))
	_menu.scale = inv
	_aviso.scale = inv

func _avisar(txt: String) -> void:
	var w := 300.0
	_aviso_l.size = Vector2(w - 28.0, 0.0)
	_aviso_l.text = txt
	var h := maxf(_aviso_l.get_minimum_size().y, 20.0) + 16.0
	_aviso_l.size.y = h - 16.0
	_aviso.size = Vector2(w, h)
	_aviso.visible = true
	_aviso.modulate.a = 1.0
	_inteiro()
	_aviso.global_position = _lugar(_aviso.size, get_global_rect().get_center().x)
	_aviso_ate = Time.get_ticks_msec() + 2600

func _falando(pid: String, nivel: float) -> void:
	if voz == null or not is_instance_valid(voz):
		return
	var n := 0.35 + clampf(nivel, 0.0, 1.0) * 0.65
	var eu := str(voz.call("meu_pid")) if voz.has_method("meu_pid") else ""
	if pid == eu:
		_nv_mic = maxf(_nv_mic, n)
		return
	_nv_som = maxf(_nv_som, n)
	var i := _pids.find(pid)
	if i >= 0:
		_fala[i] = 1.0

func _negado() -> void:
	_atualizar(true)
	_avisar(Game.t("Permita o microfone nas configurações do celular"))

func _input(e: InputEvent) -> void:
	# tocou fora do menu: fecha (o toque continua valendo para o resto da tela)
	if not _menu.visible:
		return
	var p := Vector2.ZERO
	if e is InputEventScreenTouch and (e as InputEventScreenTouch).pressed:
		p = (e as InputEventScreenTouch).position
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		p = (e as InputEventMouseButton).position
	else:
		return
	for c in [_menu, b_mic, b_som]:
		if (c as Control).get_global_rect().grow(6.0).has_point(p):
			return
	_fechar_menu()

## o HUD está coberto (mapa grande ou mochila abertos): os botões somem até fechar
func _coberto() -> bool:
	if not is_instance_valid(_hud):
		return false
	var md: Variant = _hud.get("modal")
	if md is Control and is_instance_valid(md) and (md as Control).visible:
		return true
	var cb: Variant = _hud.get("combat")
	if cb is Object and is_instance_valid(cb):
		var bp: Variant = (cb as Object).get("bag_panel")
		if bp is Object and is_instance_valid(bp) and (bp as Object).has_method("is_open") and bool((bp as Object).call("is_open")):
			return true
	return false

func _process(dt: float) -> void:
	if voz != null and not is_instance_valid(voz):
		voz = null
	var agora := Time.get_ticks_msec()
	if agora >= _prox_ver:
		_prox_ver = agora + 150          # o voz pode mudar por fora (permissão do Android, outra tela)
		_inteiro()
		var cob := _coberto()
		if cob == visible:
			visible = not cob
			if cob:
				_fechar_menu()
				_aviso.visible = false
		_atualizar(false)
	if _menu.visible and agora > _menu_ate and _arrasta < 0:
		_fechar_menu()
	if _aviso.visible:
		var falta := float(_aviso_ate - agora)
		_aviso.modulate.a = clampf(falta / 350.0, 0.0, 1.0)
		if falta <= 0.0:
			_aviso.visible = false
	_nv_mic = maxf(_nv_mic - dt * 2.2, 0.0)
	_nv_som = maxf(_nv_som - dt * 2.2, 0.0)
	_anel_mic.modulate.a = _nv_mic
	_anel_som.modulate.a = _nv_som
	if _menu.visible and _menu_de == "som":
		for i in MAX_PARC:
			if _fala[i] > 0.0:
				_fala[i] = maxf(_fala[i] - dt * 2.0, 0.0)
				_pintar_linha(i)
