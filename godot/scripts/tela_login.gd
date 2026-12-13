## TELA DE LOGIN: por cima da arte do carregamento (start.gd) para quem ainda não tem conta com nome registrado
## (Conta.precisa_tela), e nas Configurações quando o login venceu. Sem conta não se joga: só ENTRAR e CADASTRAR.
## Os dois abrem a janela de contas do Google; depois a tela segue o que a Conta descobrir (Conta.estado):
##   ENTRAR com conta sem cadastro: avisa e oferece CADASTRAR (com a mesma conta) ou VOLTAR.
##   CADASTRAR com conta já cadastrada: mostra o nome dela e oferece ENTRAR ou VOLTAR.
##   Cadastro novo (ou conta antiga sem nome): pede o nome, que não pode repetir o de outro jogador; o dado no canto
##   do campo sorteia um nome livre. CONFIRMAR só cria a conta se o nome estiver livre.
## Quando a conta fica pronta, avisa com o sinal "pronto" e o carregamento segue para o saguão.
extends Control

signal pronto
signal fechou      # X das Configurações

const RED := Color(0.88, 0.1, 0.12)
const W := 520.0

var C: Node
var pode_fechar := false     # nas Configurações: X no canto fecha sem entrar
var box: Panel
var msg: Label
var campo: Control           # campo do nome com o dado (campo_nome.gd)
var b1: Panel                # botão principal da etapa
var b2: Panel                # botão de baixo
var _etapa := ""
var _fim := false
var _y0 := 0.0               # altura normal do quadro (o teclado do celular empurra para cima)
var _vp := Vector2.ZERO
var _teclado_teste := 0.0    # testes no computador: altura do teclado do celular (pixels da tela)
var _tem_teclado := DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	C = get_tree().root.get_node_or_null("Conta")
	_vp = get_viewport().get_visible_rect().size
	# a arte continua à esquerda; escurece a direita, onde fica o quadro
	var gr := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.05))
	g.set_color(1, Color(0, 0, 0, 0.82))
	gt.gradient = g
	gt.fill_from = Vector2(0.2, 0)
	gt.fill_to = Vector2(0.8, 0)
	gr.texture = gt
	gr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gr.set_anchors_preset(Control.PRESET_FULL_RECT)
	gr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gr)
	box = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.07, 0.95)
	sb.border_color = RED
	sb.set_border_width_all(2)
	sb.border_width_top = 6
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(RED.r, RED.g, RED.b, 0.3)
	sb.shadow_size = 26
	box.add_theme_stylebox_override("panel", sb)
	add_child(box)
	if C:
		C.mudou.connect(_atualiza)
		C.pedir_nome()        # conta antiga, já ligada a este celular, ainda sem nome: escolhe antes de entrar
	_atualiza()
	modulate.a = 0.0
	box.position.x += 40.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0, 0.35)
	tw.tween_property(box, "position:x", box.position.x - 40.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _etapa_de() -> String:
	var est := String(C.estado) if C else ""
	match est:
		"sem_cadastro":
			return "sem_cadastro"
		"ja_cadastrada":
			return "ja_cadastrada"
		"nome", "registrando":
			return "nome"
	return "inicio"

func _atualiza() -> void:
	if _fim or C == null:
		return
	# pronta (o login vencido das Configurações só termina quando entrar de novo)
	if C.registrado() and String(C.estado) == "" and String(C.nuvem) != "expirou":
		_bemvindo()
		return
	if String(C.estado) == "" and C.logado() and not C.registrado():
		C.pedir_nome()         # conta sem nome (sair dela não deu certo, sem internet): continua no nome
		if String(C.estado) != "":
			return
	var e := _etapa_de()
	if e != _etapa:
		_montar(e)
	_dinamico()

## monta o quadro da etapa (o conteúdo muda; o quadro fica no mesmo lugar)
func _montar(e: String) -> void:
	_etapa = e
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	campo = null
	b1 = null
	b2 = null
	var H := 430.0 if e == "nome" else 404.0
	box.size = Vector2(W, H)
	# na etapa do nome o quadro fica mais alto: sobra lugar para o teclado do celular
	_y0 = maxf(16.0, _vp.y * 0.04) if e == "nome" else (_vp.y - H) * 0.5 - 18.0
	box.position = Vector2(_vp.x - W - maxf(48.0, _vp.x * 0.06), _y0)
	match e:
		"inicio":
			_titulo("ENTRE PARA JOGAR")
			_texto("Use a sua conta Google. Primeira vez no Deadzone? Toque em CADASTRAR para criar a sua conta.")
			b1 = _botao(Vector2(32, 176), Vector2(W - 64, 74), "ENTRAR", 0, func(): _tocar("entrar"))
			b2 = _botao(Vector2(32, 264), Vector2(W - 64, 74), "CADASTRAR", 1, func(): _tocar("cadastrar"))
			msg = _aviso(Vector2(24, 348))
		"sem_cadastro":
			_titulo("CONTA SEM CADASTRO")
			_texto("A conta %s ainda não tem cadastro no Deadzone. Toque em CADASTRAR para criar a sua conta com ela." % _conta())
			b1 = _botao(Vector2(32, 176), Vector2(W - 64, 74), "CADASTRAR", 1, func(): _se_livre(C.aceitar_cadastro))
			b2 = _botao(Vector2(32, 264), Vector2(W - 64, 64), "VOLTAR", 2, func(): _se_livre(C.voltar))
			msg = _aviso(Vector2(24, 340))
		"ja_cadastrada":
			var nm := String(C._pend.get("nome_conta", ""))
			_titulo("CONTA JÁ CADASTRADA")
			_texto(("Essa conta já está cadastrada com o nome %s. Toque em ENTRAR para jogar." % nm) if nm != ""
				else "Essa conta já está cadastrada. Toque em ENTRAR para jogar.")
			b1 = _botao(Vector2(32, 176), Vector2(W - 64, 74), "ENTRAR", 0, func(): _se_livre(C.entrar_existente))
			b2 = _botao(Vector2(32, 264), Vector2(W - 64, 64), "VOLTAR", 2, func(): _se_livre(C.voltar))
			msg = _aviso(Vector2(24, 340))
		"nome":
			_titulo("ESCOLHA SEU NOME")
			_texto("É o nome que todos vão ver no jogo. Não pode ser igual ao de outro jogador.")
			campo = load("res://scripts/campo_nome.gd").new()
			campo.position = Vector2(32, 140)
			campo.size = Vector2(W - 64, 92)
			box.add_child(campo)
			campo.mudou.connect(_dinamico)
			campo.enviar.connect(_confirmar)
			b1 = _botao(Vector2(32, 246), Vector2(W - 64, 70), "CONFIRMAR", 1, _confirmar)
			b2 = _botao(Vector2(32, 328), Vector2(W - 64, 54), "VOLTAR", 2, _voltar_nome)
			msg = _aviso(Vector2(24, 388), 34.0)
			var s := String(C.nome_sugerido())
			if s != "":
				campo.definir(s)
	if pode_fechar:
		var x := DZUI.panel(box, Vector2(W - 58, 16), Vector2(42, 42), Color(1, 1, 1, 0.08), 21, Color(1, 1, 1, 0.2))
		DZUI.icon(x, "close", Vector2(11, 11), 20)
		DZUI.hit(x, _fechar)

func _titulo(t: String) -> void:
	var l := DZUI.label(box, t, Vector2(32, 24), 38, Color.WHITE, true)
	l.size = Vector2(W - (110.0 if pode_fechar else 64.0), 52)
	l.clip_text = true

func _texto(t: String) -> void:
	var tx := Label.new()
	tx.text = t
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.position = Vector2(32, 86)
	tx.size = Vector2(W - 64, 80)
	tx.add_theme_font_size_override("font_size", 19)
	tx.add_theme_color_override("font_color", Color(0.8, 0.83, 0.86))
	tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tx)

func _aviso(pos: Vector2, alt := 44.0) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = Vector2(W - 48, alt)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 17)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)
	return l

## estilo 0: branco (entrar), 1: vermelho (cadastrar / confirmar), 2: escuro (voltar)
func _botao(pos: Vector2, sz: Vector2, texto: String, estilo: int, cb: Callable) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	var s := StyleBoxFlat.new()
	match estilo:
		0:
			s.bg_color = Color(0.97, 0.97, 0.98)
			s.border_color = Color(1, 1, 1)
			s.shadow_color = Color(0, 0, 0, 0.35)
			s.shadow_size = 8
		1:
			s.bg_color = RED
			s.border_color = Color(1, 0.6, 0.55)
			s.shadow_color = Color(RED.r, RED.g, RED.b, 0.35)
			s.shadow_size = 8
		_:
			s.bg_color = Color(0.02, 0.025, 0.035, 0.9)
			s.border_color = Color(1, 1, 1, 0.3)
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	p.add_theme_stylebox_override("panel", s)
	box.add_child(p)
	var l := DZUI.label(p, texto, Vector2.ZERO, 23 if estilo == 2 else 28, Color(0.07, 0.08, 0.1) if estilo == 0 else Color.WHITE, estilo != 2, estilo == 2)
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(p, cb)
	return p

## nome da conta Google escolhida (para os avisos)
func _conta() -> String:
	var n := String(C._pend.get("nome_g", ""))
	return n if n != "" else "do Google"

func _ocupado() -> bool:
	return C == null or String(C.estado) in ["conta", "entrando", "registrando", "saindo", "confirmando"]

func _se_livre(cb: Callable) -> void:
	if not _fim and not _ocupado():
		cb.call()

func _tocar(m: String) -> void:
	if _fim or C == null:
		return
	if String(C.estado) == "" or String(C.estado) == "esperando":
		C.entrar(m)

func _confirmar() -> void:
	if _fim or campo == null or String(C.estado) != "nome":
		return
	if not campo.pode():
		return
	DisplayServer.virtual_keyboard_hide()
	var nome := String(campo.texto())
	var aviso := String(await C.registrar_nome(nome))
	if aviso != "" and is_instance_valid(campo):
		campo.avisar(aviso)

func _voltar_nome() -> void:
	if _fim or _ocupado():
		return
	DisplayServer.virtual_keyboard_hide()
	C.voltar()

func _fechar() -> void:
	if _ocupado():
		return
	DisplayServer.virtual_keyboard_hide()
	if String(C.estado) != "":
		C.voltar()
	_fim = true
	fechou.emit()
	queue_free()

## textos e botões que mudam sem trocar de etapa
func _dinamico() -> void:
	if _fim or msg == null or C == null:
		return
	var est := String(C.estado)
	var cor := Color(0.75, 0.78, 0.82)
	match est:
		"conta":
			msg.text = "Escolha a sua conta do Google"
		"esperando":
			msg.text = "Entre pelo navegador e depois volte para o jogo"
		"entrando":
			msg.text = "Entrando…"
		"registrando":
			msg.text = "Criando a sua conta…"
		"saindo":
			msg.text = "Saindo da conta…"
		_:
			msg.text = String(C.erro)
			cor = Color(1, 0.45, 0.4)
	msg.add_theme_color_override("font_color", cor)
	var ocupado := _ocupado()
	if b1:
		b1.modulate.a = 0.45 if ocupado or (campo != null and not campo.pode()) else 1.0
	if b2:
		b2.modulate.a = 0.45 if ocupado else 1.0

func _bemvindo() -> void:
	_fim = true
	DisplayServer.virtual_keyboard_hide()
	if _etapa == "":
		_montar("inicio")
	if msg:
		msg.text = "Bem-vindo, %s!" % String(Game.profile.get("name", ""))
		msg.add_theme_color_override("font_color", Color(0.55, 0.95, 0.6))
	for b in [b1, b2]:
		if b:
			b.modulate.a = 0.45
	await get_tree().create_timer(0.9).timeout
	pronto.emit()

## teclado do celular aberto (digitando o nome): o quadro sobe para o campo ficar à vista
func _process(dt: float) -> void:
	if box == null:
		return
	var alvo := _y0
	if _etapa == "nome":
		var kh := 0.0
		if _tem_teclado:
			kh = float(DisplayServer.virtual_keyboard_get_height())
		if _teclado_teste > 0.0:
			kh = _teclado_teste
		if kh > 0.0:
			var ws := Vector2(DisplayServer.window_get_size())
			var khv := kh * _vp.y / maxf(1.0, ws.y)
			alvo = minf(_y0, _vp.y - khv - (140.0 + 92.0 + 8.0))
	box.position.y = lerpf(box.position.y, alvo, minf(1.0, dt * 12.0))
