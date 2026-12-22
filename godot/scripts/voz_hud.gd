extends Control
## Botões da voz na partida da sala: MICROFONE e SOM (redondos, como os do HUD). Tocar abre as 3 opções
## TODOS / EQUIPE / NINGUÉM; embaixo de cada botão fica escrita a escolha. O anel dourado acende com a voz
## (o meu microfone / os outros tocando). Sem microfone no aplicativo (voz.pode_mic() falso) o microfone fica
## apagado e, tocado, mostra o aviso. Dentro do HUD da partida os toques passam pelo hud.tb (vários dedos ao
## mesmo tempo, sem mexer o analógico nem a câmera); fora dele são botões comuns.
## Uso: var vh = preload("res://scripts/voz_hud.gd").new(); raiz_do_hud.add_child(vh); vh.position = ...;
## vh.setup(voz). Tamanho: 122 x 72 (o menu abre embaixo ou em cima e nunca sai da tela).

const D := 52.0                      # diâmetro dos botões (o mesmo dos de cima do HUD)
const VAO := 18.0
const MENU_W := 204.0
const LINHA := 50.0
const OURO := Color(1.0, 0.79, 0.2)
const OPCOES := [["todos", "TODOS", "globe"], ["equipe", "EQUIPE", "team"], ["ninguem", "NINGUÉM", ""]]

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
var _aviso: Panel
var _aviso_l: Label
var _aviso_ate := 0
var _estado := ""
var _nv_mic := 0.0
var _nv_som := 0.0
var _prox_ver := 0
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
	_reg(b_mic, _toque_mic)
	_reg(b_som, _toque_som)
	_reg(_menu, func() -> void: _menu_ate = Time.get_ticks_msec() + 6000)   # toque no menu não mexe a câmera
	for i in _ops.size():
		_reg(_ops[i], _escolher.bind(i))

func _reg(c: Control, cb: Callable) -> void:
	_hud.call("tb", c, {"tap": cb})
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
	_menu.size = Vector2(MENU_W, 38.0 + LINHA * 3.0)
	_menu.add_theme_stylebox_override("panel", _caixa(Color(0.05, 0.055, 0.07, 0.95), Color(1, 1, 1, 0.16), 1, 12))
	add_child(_menu)
	_menu_tit = DZUI.label(_menu, "", Vector2(14, 8), 13, Color(1, 1, 1, 0.55), false, true)
	_menu_tit.size = Vector2(MENU_W - 28.0, 20.0)
	_st_op = _caixa(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.0), 2, 9)
	_st_sel = _caixa(Color(OURO, 0.16), OURO, 2, 9)
	_st_aperto = _caixa(Color(OURO, 0.92), OURO, 2, 9)
	for sb in [_st_op, _st_sel, _st_aperto]:
		(sb as StyleBoxFlat).content_margin_left = 12.0
		(sb as StyleBoxFlat).content_margin_right = 10.0
	for i in OPCOES.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(8.0, 32.0 + LINHA * i)
		b.size = Vector2(MENU_W - 16.0, LINHA - 6.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 26)
		b.add_theme_constant_override("h_separation", 12)
		var fv := FontVariation.new()
		fv.base_font = Game.font_body
		fv.variation_opentype = {"wght": 800}
		b.add_theme_font_override("font", fv)
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_stylebox_override("pressed", _st_aperto)
		b.add_theme_stylebox_override("hover_pressed", _st_aperto)
		b.add_theme_stylebox_override("focus", _st_op)
		b.add_theme_color_override("font_pressed_color", Color(0.1, 0.09, 0.06))
		b.add_theme_color_override("icon_pressed_color", Color(0.1, 0.09, 0.06))
		b.set_meta("sp", _st_aperto)
		b.pressed.connect(_escolher.bind(i))
		_menu.add_child(b)
		_ops.append(b)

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

# ---------------------------------------------------------------- estado

func _pode_mic() -> bool:
	if voz == null or not is_instance_valid(voz) or not voz.has_method("pode_mic"):
		return false
	var r: Variant = voz.call("pode_mic")
	return r is bool and r

## lê um campo do voz sem confiar no tipo
func _campo(nome: String) -> Variant:
	return voz.get(nome) if voz != null and is_instance_valid(voz) else null

func _sim(nome: String) -> bool:
	var v: Variant = _campo(nome)
	return v is bool and v

## escolha atual do microfone: desligado (ou sem microfone) é NINGUÉM
func _sel_mic() -> String:
	if not _pode_mic() or not _sim("mic"):
		return "ninguem"
	var a := str(_campo("mic_alvo"))
	return a if a == "todos" or a == "equipe" else "ninguem"

func _sel_som() -> String:
	if not _sim("som"):
		return "ninguem"
	var s := str(_campo("som_de"))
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
	if e == _estado and not forca:
		return
	_estado = e
	b_mic.icon = _tex("mic" if sm != "ninguem" else "mic_off")
	b_mic.modulate = Color.WHITE if pm else Color(0.62, 0.62, 0.62, 0.6)
	_alerta.visible = voz != null and not pm
	_l_mic.text = Game.t(_nome(sm))
	_l_mic.modulate = Color.WHITE if sm != "ninguem" else Color(1, 1, 1, 0.6)
	b_som.icon = _tex("volume" if ss != "ninguem" else "volume_off")
	_l_som.text = Game.t(_nome(ss))
	_l_som.modulate = Color.WHITE if ss != "ninguem" else Color(1, 1, 1, 0.6)
	if _menu.visible:
		_pintar_opcoes()

func _pintar_opcoes() -> void:
	var sel := _sel_mic() if _menu_de == "mic" else _sel_som()
	for i in _ops.size():
		var b := _ops[i]
		var o: Array = OPCOES[i]
		var ic: String = o[2]
		if ic == "":
			ic = "mic_off" if _menu_de == "mic" else "volume_off"
		b.icon = _tex(ic)
		b.text = Game.t(o[1])
		var on: bool = o[0] == sel
		var st: StyleBoxFlat = _st_sel if on else _st_op
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", st)
		b.set_meta("sb", st)
		b.remove_meta("shown")
		var cor := OURO if on else Color(1, 1, 1, 0.92)
		for k in ["font_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(k, cor)
		for k in ["icon_normal_color", "icon_hover_color", "icon_focus_color"]:
			b.add_theme_color_override(k, cor)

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
	if _menu_de == "mic":
		voz.set("mic_alvo", k)
		voz.call("ligar_mic", k != "ninguem")
		if k != "ninguem" and not _sim("mic") and not _pode_mic():
			_avisar(_motivo_sem_mic())
	else:
		voz.set("som_de", k)
		if k != "ninguem":
			voz.set("som", true)
	_fechar_menu()
	_atualizar(true)

static func _motivo_sem_mic() -> String:
	if not bool(ProjectSettings.get_setting("audio/driver/enable_input", false)):
		return Game.t("Atualize o aplicativo para usar o microfone")
	return Game.t("Microfone indisponível neste aparelho")

func _abrir_menu(qual: String) -> void:
	_menu_de = qual
	_menu_tit.text = Game.t("MICROFONE" if qual == "mic" else "SOM")
	_pintar_opcoes()
	_aviso.visible = false
	var b := b_mic if qual == "mic" else b_som
	_menu.visible = true
	_menu.global_position = _lugar(_menu.size, b.global_position.x + D * 0.5)
	_menu_ate = Time.get_ticks_msec() + 6000

func _fechar_menu() -> void:
	_menu_de = ""
	_menu.visible = false

## onde cabe uma caixa (embaixo dos botões; sem espaço embaixo, em cima), centrada em cx e dentro da tela
func _lugar(tam: Vector2, cx: float) -> Vector2:
	var vs := get_viewport_rect().size
	var esc := get_global_transform().get_scale()
	var t := tam * esc
	var gx := cx - t.x * 0.5
	var gy := global_position.y + (D + 24.0) * esc.y
	if gy + t.y > vs.y - 8.0:
		gy = global_position.y - t.y - 8.0 * esc.y
	return Vector2(clampf(gx, 8.0, maxf(8.0, vs.x - t.x - 8.0)), clampf(gy, 8.0, maxf(8.0, vs.y - t.y - 8.0)))

func _avisar(txt: String) -> void:
	var w := 300.0
	_aviso_l.size = Vector2(w - 28.0, 0.0)
	_aviso_l.text = txt
	var h := maxf(_aviso_l.get_minimum_size().y, 20.0) + 16.0
	_aviso_l.size.y = h - 16.0
	_aviso.size = Vector2(w, h)
	_aviso.visible = true
	_aviso.modulate.a = 1.0
	_aviso.global_position = _lugar(_aviso.size, global_position.x + size.x * 0.5 * get_global_transform().get_scale().x)
	_aviso_ate = Time.get_ticks_msec() + 2600

func _falando(pid: String, nivel: float) -> void:
	if voz == null or not is_instance_valid(voz):
		return
	var n := 0.35 + clampf(nivel, 0.0, 1.0) * 0.65
	var eu := str(voz.call("meu_pid")) if voz.has_method("meu_pid") else ""
	if pid == eu:
		_nv_mic = maxf(_nv_mic, n)
	else:
		_nv_som = maxf(_nv_som, n)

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

func _process(dt: float) -> void:
	if voz != null and not is_instance_valid(voz):
		voz = null
	var agora := Time.get_ticks_msec()
	if agora >= _prox_ver:
		_prox_ver = agora + 150          # o voz pode mudar por fora (permissão do Android, outra tela)
		_atualizar(false)
	if _menu.visible and agora > _menu_ate:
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
