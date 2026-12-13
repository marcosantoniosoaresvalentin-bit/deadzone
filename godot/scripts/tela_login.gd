## TELA DE LOGIN DA ABERTURA: aparece por cima da arte do carregamento (start.gd) para quem ainda não tem conta e
## não escolheu "Jogar sem conta" (Conta.precisa_tela). "Entrar com Google" abre a janela de contas do Google no
## próprio jogo (APK novo) ou o navegador (APK antigo / se a janela falhar). Quando a pessoa entra, ou escolhe jogar
## sem conta, avisa com o sinal "pronto" e o carregamento segue para o saguão.
extends Control

signal pronto

const RED := Color(0.88, 0.1, 0.12)

var C: Node
var box: Panel
var b_google: Panel
var b_sem: Panel
var msg: Label
var _fim := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	C = get_tree().root.get_node_or_null("Conta")
	var vp := get_viewport().get_visible_rect().size
	# a arte continua à esquerda; escurece a direita, onde fica o quadro
	var gr := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.05))
	g.set_color(1, Color(0, 0, 0, 0.8))
	gt.gradient = g
	gt.fill_from = Vector2(0.2, 0)
	gt.fill_to = Vector2(0.8, 0)
	gr.texture = gt
	gr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gr.set_anchors_preset(Control.PRESET_FULL_RECT)
	gr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gr)

	var W := 500.0
	var H := 400.0
	box = Panel.new()
	box.size = Vector2(W, H)
	box.position = Vector2(vp.x - W - maxf(48.0, vp.x * 0.06), (vp.y - H) * 0.5 - 18.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.07, 0.94)
	sb.border_color = RED
	sb.set_border_width_all(2)
	sb.border_width_top = 6
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(RED.r, RED.g, RED.b, 0.3)
	sb.shadow_size = 26
	box.add_theme_stylebox_override("panel", sb)
	add_child(box)
	DZUI.label(box, "SALVE SEU PROGRESSO", Vector2(32, 26), 38, Color.WHITE, true)
	var tx := Label.new()
	tx.text = "Entre com a sua conta Google: nível, armas e roupas ficam guardados e voltam em qualquer celular."
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.position = Vector2(32, 90)
	tx.size = Vector2(W - 64, 80)
	tx.add_theme_font_size_override("font_size", 19)
	tx.add_theme_color_override("font_color", Color(0.8, 0.83, 0.86))
	tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tx)
	b_google = _botao(Vector2(32, 186), Vector2(W - 64, 74), "ENTRAR COM GOOGLE", true, _entrar)
	b_sem = _botao(Vector2(32, 276), Vector2(W - 64, 60), "JOGAR SEM CONTA", false, _sem_conta)
	msg = Label.new()
	msg.position = Vector2(24, 348)
	msg.size = Vector2(W - 48, 40)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	msg.add_theme_font_size_override("font_size", 17)
	msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(msg)
	if C:
		C.mudou.connect(_atualiza)
	_atualiza()
	modulate.a = 0.0
	box.position.x += 40.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0, 0.35)
	tw.tween_property(box, "position:x", box.position.x - 40.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _botao(pos: Vector2, sz: Vector2, texto: String, principal: bool, cb: Callable) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	var s := StyleBoxFlat.new()
	if principal:
		s.bg_color = Color(0.97, 0.97, 0.98)
		s.border_color = Color(1, 1, 1)
		s.shadow_color = Color(0, 0, 0, 0.35)
		s.shadow_size = 8
	else:
		s.bg_color = Color(0.02, 0.025, 0.035, 0.9)
		s.border_color = Color(1, 1, 1, 0.3)
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	p.add_theme_stylebox_override("panel", s)
	box.add_child(p)
	var l := DZUI.label(p, texto, Vector2.ZERO, 27 if principal else 23, Color(0.07, 0.08, 0.1) if principal else Color(0.9, 0.92, 0.94), false, true)
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(p, cb)
	return p

func _entrar() -> void:
	if _fim or C == null:
		return
	if C.estado == "" or C.estado == "esperando":
		C.entrar()

func _sem_conta() -> void:
	if _fim or C == null or C.estado in ["conta", "entrando", "saindo"]:
		return
	C.pular()
	_terminar()

func _atualiza() -> void:
	if _fim or C == null:
		return
	if C.logado() and C.estado == "":
		msg.text = "Conta conectada: %s" % C.nome()
		msg.add_theme_color_override("font_color", Color(0.55, 0.95, 0.6))
		_terminar(0.6)
		return
	var ocupado: bool = C.estado != "" and C.estado != "esperando"
	b_google.modulate.a = 0.5 if ocupado else 1.0
	b_sem.modulate.a = 0.5 if ocupado else 1.0
	var cor := Color(0.75, 0.78, 0.82)
	match String(C.estado):
		"conta":
			msg.text = "Escolha a sua conta do Google"
		"esperando":
			msg.text = "Entre pelo navegador e depois volte para o jogo"
		"entrando":
			msg.text = "Entrando…"
		_:
			msg.text = String(C.erro)
			cor = Color(1, 0.45, 0.4)
	msg.add_theme_color_override("font_color", cor)

func _terminar(espera := 0.0) -> void:
	if _fim:
		return
	_fim = true
	if espera > 0.0:
		await get_tree().create_timer(espera).timeout
	pronto.emit()
