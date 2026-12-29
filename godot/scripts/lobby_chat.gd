## BATE-PAPO DA EQUIPE no lobby (faixa embaixo, no meio).
##  - fechado: a faixa "Toque para conversar..." e, em cima dela, as últimas mensagens (somem sozinhas);
##  - aberto: a conversa inteira em cima, campo de texto e o botão de enviar (o teclado do celular abre).
## As mensagens vão para todos da equipe (social.gd); sozinho, fica só com você.
extends Control

const TEMA = preload("res://scripts/ui_tema.gd")
const YEL := Color("ffc933")
const INK := Color(0.03, 0.04, 0.055, 0.82)
const ALT := 48.0              # altura da faixa (alvo de toque)
const BAIXO := 20.0            # margem de baixo (a mesma do INICIAR e da doca)

var lobby
var soc
var _bar: Panel
var _hint: Label
var _float: VBoxContainer
var _open: Panel
var _hist: VBoxContainer
var _scroll: ScrollContainer
var _edit: LineEdit
var _x0 := 0.0
var _w := 0.0
var _hint_fs := 0               # letra da dica sem encolher: na faixa estreita a letra encolhe um pouco em vez de cortar

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	soc = lobby.social.soc if lobby and lobby.social else null
	if soc:
		soc.on_chat = func(_e): _changed()
	var vs := get_viewport_rect().size
	# o espaço livre entre o bloco da partida (INICIAR + SALAS) e a doca da direita (lobby.chat_x); na tela larga a
	# faixa fica no meio desse espaço
	var cx: Vector2 = Vector2(412.0, vs.x - 4 * 112 - 30 - 16)
	if lobby and lobby.get("chat_x") is Vector2:
		cx = lobby.get("chat_x")
	var livre := cx.y - cx.x
	_w = clampf(livre, 200.0, 620.0)     # tela 16:9 com o recorte da câmera: a faixa encolhe em vez de entrar na doca
	_x0 = roundf(cx.x + maxf(0.0, (livre - _w) * 0.5))
	# mensagens recentes (em cima da faixa)
	_float = VBoxContainer.new()
	_float.position = Vector2(_x0, vs.y - BAIXO - ALT - 6 - 104)
	_float.size = Vector2(_w, 104)
	_float.alignment = BoxContainer.ALIGNMENT_END
	_float.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float.add_theme_constant_override("separation", 2)
	add_child(_float)
	# faixa
	# faixa: parece um campo de texto (o ícone num poço e a dica); tocar abre a conversa
	_bar = Panel.new()
	_bar.position = Vector2(_x0, vs.y - BAIXO - ALT)
	_bar.size = Vector2(_w, ALT)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	var icb := Panel.new()
	icb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icb.position = Vector2(6, 6)
	icb.size = Vector2(36, 36)
	icb.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"chanfros": [5, 0, 5, 0], "margens": [0, 0],
		"cor_borda": Color(TEMA.METAL, 0.3)}))
	_bar.add_child(icb)
	DZUI.icon(icb, "chat", Vector2(7, 7), 22, TEMA.VERDE_CLARO)
	_hint = TEMA.rotulo(_bar, "", "corpo", TEMA.TEXTO_2)
	_hint.position = Vector2(54, 0)
	_hint.clip_text = true
	_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint.size = Vector2(_w - 66, ALT)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.text = "Toque para conversar..."
	_caber_dica()
	var hb := DZUI.hit(_bar, open, "abrir")
	TEMA.estados_hit(hb, _bar, TEMA.caixa_campo("normal", {"sombra": 6.0, "cor_sombra": Color(0, 0, 0, 0.3)}),
		TEMA.caixa_campo("focus", {"sombra": 2.0, "cor_sombra": Color(0, 0, 0, 0.3)}))
	_changed()

## a dica na largura atual da faixa: volta à letra normal e encolhe só o que precisar (a faixa pode ter crescido)
func _caber_dica() -> void:
	if _hint_fs <= 0:
		_hint_fs = _hint.get_theme_font_size("font_size")
	_hint.add_theme_font_size_override("font_size", _hint_fs)
	DZUI.cabe(_hint, _hint.size.x, 0.8)

## a faixa livre mudou (o celular virou e as margens trocaram de lado): a faixa, as mensagens e a conversa andam junto
func faixa() -> void:
	if _bar == null or not (lobby and lobby.get("chat_x") is Vector2):
		return
	var cx: Vector2 = lobby.get("chat_x")
	var livre := cx.y - cx.x
	var w := clampf(livre, 200.0, 620.0)
	_x0 = roundf(cx.x + maxf(0.0, (livre - w) * 0.5))
	if absf(w - _w) > 0.5:
		_w = w
		close()                              # a conversa aberta foi montada na largura antiga
		_bar.size.x = _w
		_float.size.x = _w
		_hint.size.x = _w - 66
		_caber_dica()
		_changed()
	_bar.position.x = _x0
	_float.position.x = _x0
	if _open and is_instance_valid(_open):
		_open.position.x = _x0

func _exit_tree() -> void:
	if soc:
		soc.on_chat = Callable()

func _changed() -> void:
	# mensagens flutuando: as 3 últimas dos últimos 12 s
	for c in _float.get_children():
		c.queue_free()
	if soc == null:
		return
	var now := int(Time.get_unix_time_from_system())
	var L: Array = soc.chat.filter(func(e): return now - int(e.t) < 12)
	for e in L.slice(maxi(0, L.size() - 3)):
		var l := _line(e, _float)
		var tw := l.create_tween()
		tw.tween_interval(maxf(0.0, 10.0 - float(now - int(e.t))))
		tw.tween_property(l, "modulate:a", 0.0, 1.5)
	if _open and is_instance_valid(_open):
		_fill_hist()

func _line(e: Dictionary, parent: Control) -> RichTextLabel:
	var mine: bool = soc != null and String(e.get("from", "")) == soc.me
	var r := RichTextLabel.new()
	r.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED               # nome e mensagem do jogador
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = Vector2(_w - 20, 0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", 18)
	r.add_theme_font_size_override("bold_font_size", 18)
	r.add_theme_constant_override("outline_size", 5)
	r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	var col := TEMA.VERDE_CLARO.to_html(false) if mine else TEMA.METAL_CLARO.to_html(false)
	r.text = "[b][color=#%s]%s:[/color][/b] %s" % [col, String(e.get("n", "?")).replace("[", "("), String(e.get("txt", "")).replace("[", "(")]
	parent.add_child(r)
	return r

func open() -> void:
	if _open and is_instance_valid(_open):
		return
	var vs := get_viewport_rect().size
	_float.visible = false
	_open = Panel.new()
	var h := 300.0
	_open.position = Vector2(_x0, vs.y - BAIXO - h)
	_open.size = Vector2(_w, h)
	_open.add_theme_stylebox_override("panel", TEMA.caixa_painel("elevado", {"faixa_lado": SIDE_TOP, "faixa": 2.0,
		"cor_faixa": TEMA.VERDE_CLARO, "margens": [0, 0], "sombra": 14.0, "cor_sombra": Color(0, 0, 0, 0.45)}))
	add_child(_open)
	DZUI.icon(_open, "chat", Vector2(14, 14), 22, TEMA.VERDE_CLARO)
	var tl := TEMA.rotulo(_open, "", "titulo_secao", TEMA.TEXTO)
	tl.position = Vector2(46, 8)
	tl.text = "EQUIPE" if soc and soc.in_team() else "BATE-PAPO"
	DZUI.cabe(tl, _w - 46 - 60)
	var x := Panel.new()
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	x.position = Vector2(_w - 54, 4)
	x.size = Vector2(48, 48)
	_open.add_child(x)
	DZUI.icon(x, "close", Vector2(14, 14), 20, TEMA.TEXTO)
	var xh := DZUI.hit(x, close, "fechar")
	TEMA.estados_hit(xh, x, TEMA.caixa_botao("icone", "normal", {"margens": [0, 0]}),
		TEMA.caixa_botao("icone", "pressed", {"margens": [0, 0]}))
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(10, 56)
	_scroll.size = Vector2(_w - 20, h - 56 - 60)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_open.add_child(_scroll)
	_hist = VBoxContainer.new()
	_hist.add_theme_constant_override("separation", 4)
	_scroll.add_child(_hist)
	_edit = LineEdit.new()
	_edit.position = Vector2(8, h - 52)
	_edit.size = Vector2(_w - 76, 48)
	_edit.placeholder_text = "Escreva para a equipe..."
	_edit.max_length = 120
	_edit.add_theme_font_size_override("font_size", 19)
	TEMA.estilizar_campo(_edit)
	_edit.text_submitted.connect(func(_t): _send())
	_open.add_child(_edit)
	var sd := Panel.new()
	sd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sd.position = Vector2(_w - 60, h - 52)
	sd.size = Vector2(52, 48)
	_open.add_child(sd)
	DZUI.icon(sd, "send", Vector2(14, 12), 24, TEMA.TEXTO)
	var sh := DZUI.hit(sd, _send, "confirmar")
	TEMA.estados_hit(sh, sd, TEMA.caixa_botao("verde", "normal", {"margens": [0, 0]}),
		TEMA.caixa_botao("verde", "pressed", {"margens": [0, 0]}))
	_bar.visible = false
	_fill_hist()
	_edit.grab_focus.call_deferred()

func _fill_hist() -> void:
	for c in _hist.get_children():
		c.queue_free()
	if soc == null or soc.chat.is_empty():
		var l := DZUI.label(_hist, "Nenhuma mensagem ainda", Vector2.ZERO, 17, TEMA.TEXTO_2)
		l.custom_minimum_size = Vector2(_w - 30, 40)
		return
	for e in soc.chat:
		_line(e, _hist)
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)

func _send() -> void:
	if soc and _edit and _edit.text.strip_edges() != "":
		soc.send_chat(_edit.text)
		_edit.text = ""
		_edit.grab_focus.call_deferred()

func close() -> void:
	if _open and is_instance_valid(_open):
		_open.queue_free()
	_open = null
	_bar.visible = true
	_float.visible = true
	DisplayServer.virtual_keyboard_hide()
	_changed()
