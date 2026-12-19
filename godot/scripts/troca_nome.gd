## TROCAR NOME (Inventário > OUTROS > CARTÕES > USAR): janelinha por cima do inventário, sem sair dele.
##  - o cartão pequeno e o título, o nome de agora e o campo do nome novo (campo_nome.gd, o mesmo do cadastro: confere
##    sozinho se o nome está livre e o dado sorteia um nome livre);
##  - CANCELAR e TROCAR: os dois pedem confirmação (SIM/NÃO, Conta.perguntar). TROCAR confirmado: a conta reserva o
##    nome novo e solta o antigo (Conta.trocar_nome); deu certo, o cartão é gasto (cartoes.gd), a janelinha fecha e
##    aparece o aviso de nome trocado. Não deu (nome de outro jogador, sem conexão): o aviso fica embaixo do campo.
##  - fica no alto da tela e sobe mais quando o teclado do celular abre, para o campo ficar à vista.
extends Control

signal fechou(trocou: bool)

const CT := preload("res://scripts/cartoes.gd")
const CN := preload("res://scripts/cartao_nome.gd")
const Nuvem := preload("res://scripts/nuvem.gd")
const RED := Color(0.86, 0.12, 0.12)
const YEL := Color("ffc933")
const W := 620.0
const H := 352.0
const CAMPO_Y := 112.0

var tipo := "nome"
var ate := 0                   # o cartão que será gasto (cartoes.gd usar)
var teclado_teste := 0.0       # testes no computador: altura do teclado do celular (pixels da janela)
var C: Node
var campo: Control
var box: Panel
var _bts: Array = []           # [CANCELAR, TROCAR]
var _st: Label                 # "Trocando o nome…"
var _vp := Vector2.ZERO
var _y0 := 0.0
var _ocupado := false
var _fechando := false
var _tem_teclado := DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)

func _ready() -> void:
	C = get_tree().root.get_node_or_null("Conta")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP       # o inventário por trás não recebe os toques
	_vp = get_viewport_rect().size
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	box = Panel.new()
	box.size = Vector2(W, H)
	_y0 = clampf(_vp.y * 0.12, 16.0, 96.0)
	box.position = Vector2(roundf((_vp.x - W) * 0.5), _y0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.07, 0.98)
	sb.border_color = RED
	sb.set_border_width_all(2)
	sb.border_width_top = 6
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(RED.r, RED.g, RED.b, 0.35)
	sb.shadow_size = 24
	box.add_theme_stylebox_override("panel", sb)
	add_child(box)
	# o cartão e o título; embaixo, o nome de agora
	var ic := TextureRect.new()
	ic.texture = load(CN.icone())
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(16, 14)
	ic.size = Vector2(140, 82)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(ic)
	var t := DZUI.label(box, "TROCAR NOME", Vector2(170, 12), 40, Color.WHITE, true)
	DZUI.cabe(t, W - 170 - 24)
	var at := DZUI.label(box, "NOME ATUAL:", Vector2(172, 66), 17, Color(0.72, 0.75, 0.8), false, true)
	DZUI.cabe(at, 190)
	var aw := minf(190.0, DZUI.largura(at))
	var nm := DZUI.label(box, nome_atual(), Vector2(172 + aw + 10, 62), 22, YEL, false, true)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # nome de jogador não se traduz
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size = Vector2(W - (172 + aw + 10) - 20, 30)
	# o nome novo: disponível / já existe, com o dado
	campo = load("res://scripts/campo_nome.gd").new()
	campo.position = Vector2(28, CAMPO_Y)
	campo.size = Vector2(W - 56, 92)
	campo.online = C != null and C.has_method("logado") and bool(C.logado())
	box.add_child(campo)
	campo.ed.placeholder_text = "Nome novo"
	campo.mudou.connect(_dinamico)
	campo.enviar.connect(_tocar_trocar)
	_st = DZUI.label(box, "", Vector2(28, CAMPO_Y + 96), 17, Color(0.8, 0.82, 0.86))
	_st.size = Vector2(W - 56, 24)
	_st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bw := (W - 56.0 - 16.0) * 0.5
	_bts = [_botao(Vector2(28, H - 92), Vector2(bw, 68), "CANCELAR", false, _tocar_cancelar),
		_botao(Vector2(28 + bw + 16, H - 92), Vector2(bw, 68), "TROCAR", true, _tocar_trocar)]
	_dinamico()
	box.pivot_offset = box.size * 0.5
	box.scale = Vector2.ONE * 0.9
	modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0, 0.14)
	tw.tween_property(box, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

static func nome_atual() -> String:
	return String(Game.profile.get("name", ""))

func _botao(pos: Vector2, size: Vector2, text: String, hot: bool, cb: Callable) -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED if hot else Color(0.12, 0.13, 0.15, 0.95)
	sb.skew = Vector2(0.22, 0)
	sb.border_color = Color(1, 0.55, 0.5) if hot else Color(1, 1, 1, 0.3)
	sb.border_width_top = 2
	sb.border_width_bottom = 4
	sb.shadow_color = Color(0.9, 0.1, 0.1, 0.4) if hot else Color(0, 0, 0, 0.3)
	sb.shadow_size = 10
	b.add_theme_stylebox_override("panel", sb)
	box.add_child(b)
	var l := DZUI.label(b, text, Vector2.ZERO, 32, Color.WHITE, true)
	l.size = size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, size.x - 24.0)
	DZUI.hit(b, cb, "toque")
	return b

## TROCAR acende quando o nome novo serve (livre, regras ok) e não é o de agora
func _pode() -> bool:
	return not _ocupado and campo.pode() and campo.texto() != nome_atual()

func _dinamico() -> void:
	if _bts.size() < 2:
		return
	(_bts[1] as Control).modulate.a = 1.0 if _pode() else 0.45
	(_bts[0] as Control).modulate.a = 0.45 if _ocupado else 1.0

func _tocar_trocar() -> void:
	if _ocupado or _fechando:
		return
	var nm: String = campo.texto()
	if nm == "":
		campo.avisar("Digite o nome novo.")
		DZUI.som("negado")
		return
	if nm == nome_atual():
		campo.avisar("Esse já é o seu nome.")
		DZUI.som("negado")
		return
	if not campo.pode():
		DZUI.som("negado")
		return                                  # o aviso embaixo do campo já diz o porquê
	DisplayServer.virtual_keyboard_hide()
	_perguntar("TROCAR NOME", Game.t("Trocar seu nome para %s? O cartão será usado.") % nm, func(ok: bool):
		if ok:
			_trocar(nm))

func _tocar_cancelar() -> void:
	if _ocupado or _fechando:
		return
	DisplayServer.virtual_keyboard_hide()
	_perguntar("CANCELAR", "Cancelar a troca de nome?", func(ok: bool):
		if ok:
			_fechar(false))

func _perguntar(titulo: String, texto: String, cb: Callable) -> void:
	if C and C.has_method("perguntar"):
		C.perguntar(titulo, texto, "SIM", "NÃO", cb)
	else:
		cb.call(true)

## reserva o nome novo e gasta o cartão; o aviso de erro fica embaixo do campo
func _trocar(nm: String) -> void:
	if _ocupado or _fechando:
		return
	if not CT.tem(tipo, ate):
		# o cartão de 10 dias venceu com a janelinha aberta: não troca
		DZUI.som("negado")
		Nuvem.aviso(self, Game.t("Esse cartão venceu."))
		_fechar(true)
		return
	_ocupado = true
	_st.text = "Trocando o nome…"
	_dinamico()
	var r := ""
	if C and C.has_method("trocar_nome"):
		r = String(await C.trocar_nome(nm))
	else:
		Game.profile["name"] = nm
	if not is_inside_tree():
		return
	_ocupado = false
	_st.text = ""
	if r != "":
		campo.avisar(r)
		DZUI.som("negado")
		_dinamico()
		return
	CT.usar(tipo, ate)
	DZUI.som("premio")
	Nuvem.aviso(self, Game.t("Nome trocado! Agora você é %s.") % nm)
	_fechar(true)

func _fechar(trocou: bool) -> void:
	if _fechando:
		return
	_fechando = true
	DisplayServer.virtual_keyboard_hide()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.14)
	tw.tween_callback(func():
		fechou.emit(trocou)
		queue_free())

## teclado do celular aberto: a janelinha sobe para o campo ficar à vista
func _process(dt: float) -> void:
	if box == null or campo == null:
		return
	var alvo := _y0
	var kh := teclado_teste
	if _tem_teclado:
		kh = maxf(kh, float(DisplayServer.virtual_keyboard_get_height()))
	if kh > 0.0 and (campo.ed as LineEdit).has_focus():
		var ws := Vector2(DisplayServer.window_get_size())
		var khv := kh * _vp.y / maxf(1.0, ws.y)
		alvo = minf(_y0, _vp.y - khv - (CAMPO_Y + 92.0) - 8.0)
	box.position.y = lerpf(box.position.y, alvo, minf(1.0, dt * 12.0))
