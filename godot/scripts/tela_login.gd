## TELA DE LOGIN: por cima da arte do carregamento (start.gd) para quem ainda não tem conta com nome registrado
## (Conta.precisa_tela), e nas Configurações quando o login venceu. Sem conta não se joga: só ENTRAR e CADASTRAR.
## Os dois abrem a janela de contas do Google; depois a tela segue o que a Conta descobrir (Conta.estado):
##   ENTRAR com conta sem cadastro: avisa e oferece CADASTRAR (com a mesma conta) ou VOLTAR.
##   CADASTRAR com conta já cadastrada: mostra o nome dela e oferece ENTRAR ou VOLTAR.
##   Senha: o cadastro (e a conta antiga, sem senha) cria a senha duas vezes; quem já tem digita a senha (com
##   ESQUECI A SENHA, se o jogo tiver o código por e-mail). O olho no campo mostra o que foi digitado.
##   Código: 6 caixas para o código que chegou no e-mail (teclado de números; COLAR pega o código copiado; REENVIAR
##   depois de um tempo). O 6º número já confere.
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
var senha1: LineEdit         # campos da senha (criar: os dois; entrar: só o primeiro)
var senha2: LineEdit
var dica: Label              # embaixo dos campos da senha: o que falta para a senha servir
var caixas: Caixas           # as 6 caixas do código
var reenviar: Label          # REENVIAR (com o tempo que falta)
var b1: Panel                # botão principal da etapa
var b2: Panel                # botão de baixo
var _etapa := ""
var _fim := false
var _y0 := 0.0               # altura normal do quadro (o teclado do celular empurra para cima)
var _vp := Vector2.ZERO
var _teclado_teste := 0.0    # testes no computador: altura do teclado do celular (pixels da tela)
var _tem_teclado := DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)

## as 6 caixas do código: um campo invisível por cima recebe os números (teclado de números do celular) e as caixas
## desenham cada número; a caixa da vez fica amarela
class Caixas extends Control:
	signal completo(c: String)
	const N := 6
	var ed: LineEdit
	var _t := 0.0
	func _ready() -> void:
		ed = LineEdit.new()
		ed.size = size
		ed.max_length = N
		ed.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
		ed.context_menu_enabled = false
		ed.caret_blink = false
		ed.modulate.a = 0.0
		ed.add_theme_font_size_override("font_size", 8)
		for st in ["normal", "focus", "read_only"]:
			ed.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		ed.text_changed.connect(_mudou)
		ed.text_submitted.connect(func(_t2: String): completo.emit(texto()))
		ed.focus_entered.connect(queue_redraw)
		ed.focus_exited.connect(queue_redraw)
		add_child(ed)
	func texto() -> String:
		return ed.text
	func definir(t: String) -> void:
		ed.text = t
		_mudou(t)
	func limpar() -> void:
		ed.text = ""
		queue_redraw()
	func focar() -> void:
		ed.grab_focus.call_deferred()
	func _mudou(t: String) -> void:
		var d := ""
		for c in t:
			if c >= "0" and c <= "9":
				d += c
		d = d.left(N)
		if d != ed.text:
			ed.text = d
		ed.caret_column = d.length()
		queue_redraw()
		if d.length() == N:
			completo.emit(d)
	func _process(dt: float) -> void:
		if ed and ed.has_focus():
			_t += dt
			queue_redraw()
	func _draw() -> void:
		var gap := 12.0
		var w := (size.x - gap * (N - 1)) / N
		var t := ed.text if ed else ""
		var foco := ed != null and ed.has_focus()
		var fonte := get_theme_default_font()
		for i in N:
			var r := Rect2(Vector2(i * (w + gap), 0), Vector2(w, size.y))
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.015, 0.02, 0.03, 0.96)
			var vez := foco and i == mini(t.length(), N - 1)
			sb.border_color = Color("ffc933") if vez else (Color(1, 1, 1, 0.42) if i < t.length() else Color(1, 1, 1, 0.2))
			sb.set_border_width_all(3 if vez else 2)
			sb.set_corner_radius_all(8)
			draw_style_box(sb, r)
			if i < t.length():
				var tam := 42
				var ts := fonte.get_string_size(t[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam)
				draw_string(fonte, Vector2(r.position.x + (w - ts.x) * 0.5, r.position.y + (size.y + ts.y * 0.62) * 0.5),
					t[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color.WHITE)
			elif vez and fmod(_t, 1.0) < 0.55:
				draw_rect(Rect2(r.get_center() + Vector2(-1.5, -19), Vector2(3, 38)), Color("ffc933"))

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
		C.continuar()         # conta já ligada a este celular sem sessão (jogo antigo) ou sem nome: senha / nome antes de entrar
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
		"criar_senha", "senha", "codigo":
			return est
		"conferindo", "entrando":
			# conferindo a senha / o código, ou entrando depois deles: a tela fica onde está
			if _etapa in ["criar_senha", "senha", "codigo"]:
				return _etapa
			return "senha" if est == "conferindo" else "inicio"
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
	if String(C.estado) == "" and C.logado() and not C.registrado() and String(C.erro) == "":
		C.continuar()          # conta sem sessão ou sem nome (sair dela não deu certo, sem internet): continua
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
	senha1 = null
	senha2 = null
	dica = null
	caixas = null
	reenviar = null
	b1 = null
	b2 = null
	var H: float = {"nome": 430.0, "criar_senha": 524.0, "senha": 456.0, "codigo": 490.0}.get(e, 404.0)
	box.size = Vector2(W, H)
	# na etapa do nome o quadro fica mais alto: sobra lugar para o teclado do celular
	_y0 = maxf(16.0, _vp.y * 0.04) if e == "nome" else maxf(16.0, (_vp.y - H) * 0.5 - 18.0)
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
			_texto(Game.t("A conta %s ainda não tem cadastro no Deadzone. Toque em CADASTRAR para criar a sua conta com ela.") % _conta())
			b1 = _botao(Vector2(32, 176), Vector2(W - 64, 74), "CADASTRAR", 1, func(): _se_livre(C.aceitar_cadastro))
			b2 = _botao(Vector2(32, 264), Vector2(W - 64, 64), "VOLTAR", 2, func(): _se_livre(C.voltar))
			msg = _aviso(Vector2(24, 340))
		"ja_cadastrada":
			var nm := String(C._pend.get("nome_conta", ""))
			_titulo("CONTA JÁ CADASTRADA")
			_texto((Game.t("Essa conta já está cadastrada com o nome %s. Toque em ENTRAR para jogar.") % nm) if nm != ""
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
		"criar_senha":
			var troca := bool(C._pend.get("trocar", false))
			_titulo("CRIE UMA SENHA NOVA" if troca else "CRIE UMA SENHA")
			_texto(Game.t("O jogo pede essa senha sempre que você entrar. Use letras e números (%d ou mais).") % int(C.SENHA_MIN))
			senha1 = _campo_senha(Vector2(32, 150), "Senha")
			senha2 = _campo_senha(Vector2(32, 222), "Repita a senha")
			senha1.text_submitted.connect(func(_t: String): senha2.grab_focus())
			senha2.text_submitted.connect(func(_t: String): _criar())
			for ed in [senha1, senha2]:
				ed.text_changed.connect(func(_t: String): _dica())
			dica = _aviso(Vector2(24, 286), 30.0)
			b1 = _botao(Vector2(32, 322), Vector2(W - 64, 70), "CONTINUAR", 1, _criar)
			b2 = _botao(Vector2(32, 404), Vector2(W - 64, 54), "VOLTAR", 2, _voltar_nome)
			msg = _aviso(Vector2(24, 466), 44.0)
			_dica()
		"senha":
			_titulo("DIGITE SUA SENHA")
			_texto(Game.t("Entrando com a conta %s. É a senha que você criou no cadastro.") % _conta())
			senha1 = _campo_senha(Vector2(32, 150), "Senha")
			senha1.text_submitted.connect(func(_t: String): _entrar_senha())
			if C.tem_codigo():
				var esq := DZUI.label(box, "Esqueci a senha", Vector2(W - 232, 214), 18, Color("ffc933"), false, true)
				esq.size = Vector2(200, 30)
				esq.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				DZUI.cabe(esq, 200, 0.75)
				DZUI.hit(esq, _esqueci, "abrir")
			b1 = _botao(Vector2(32, 252), Vector2(W - 64, 70), "ENTRAR", 1, _entrar_senha)
			b2 = _botao(Vector2(32, 334), Vector2(W - 64, 54), "VOLTAR", 2, _voltar_nome)
			msg = _aviso(Vector2(24, 396), 44.0)
		"codigo":
			_titulo("CÓDIGO DO E-MAIL")
			var para := String(C.cod_email)
			_texto((Game.t("Digite o código de 6 números que enviamos para %s.") % para) if para != ""
				else "Digite o código de 6 números que enviamos para o e-mail da sua conta Google.")
			caixas = Caixas.new()
			caixas.position = Vector2(32, 152)
			caixas.size = Vector2(W - 64, 76)
			box.add_child(caixas)
			caixas.completo.connect(func(_c: String): _confirmar_codigo())
			var colar := DZUI.label(box, "COLAR", Vector2(36, 240), 18, Color("ffc933"), false, true)
			colar.size = Vector2(110, 30)
			DZUI.hit(colar, _colar)
			reenviar = DZUI.label(box, "", Vector2(W - 282, 240), 18, Color("ffc933"), false, true)
			reenviar.size = Vector2(250, 30)
			reenviar.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			DZUI.hit(reenviar, _reenviar, "confirmar")
			b1 = _botao(Vector2(32, 282), Vector2(W - 64, 70), "CONFIRMAR", 1, _confirmar_codigo)
			b2 = _botao(Vector2(32, 364), Vector2(W - 64, 54), "VOLTAR", 2, _voltar_nome)
			msg = _aviso(Vector2(24, 428), 50.0)
			caixas.focar()
	if pode_fechar:
		var x := DZUI.panel(box, Vector2(W - 58, 16), Vector2(42, 42), Color(1, 1, 1, 0.08), 21, Color(1, 1, 1, 0.2))
		DZUI.icon(x, "close", Vector2(11, 11), 20)
		DZUI.hit(x, _fechar, "fechar")

func _titulo(t: String) -> void:
	var l := DZUI.label(box, t, Vector2(32, 24), 38, Color.WHITE, true)
	l.clip_text = true
	l.size = Vector2(W - (110.0 if pode_fechar else 64.0), 52)
	DZUI.cabe(l, l.size.x, 0.7)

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
	DZUI.cabe_bloco(tx, 84, 0.75)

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
	DZUI.hit(p, cb, "fechar" if estilo == 2 else "confirmar")
	return p

## campo de senha no estilo do campo do nome: pontinhos no lugar das letras e o olho à direita (mostra/esconde)
func _campo_senha(pos: Vector2, texto_vazio: String) -> LineEdit:
	var ed := LineEdit.new()
	ed.position = pos
	ed.size = Vector2(W - 64, 60)
	ed.secret = true
	ed.secret_character = "•"
	ed.max_length = int(C.SENHA_MAX)
	ed.placeholder_text = texto_vazio
	ed.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	ed.context_menu_enabled = false
	ed.caret_blink = true
	ed.add_theme_font_size_override("font_size", 27)
	ed.add_theme_color_override("font_color", Color.WHITE)
	ed.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.32))
	ed.add_theme_color_override("caret_color", Color("ffc933"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.015, 0.02, 0.03, 0.96)
	sb.border_color = Color(1, 1, 1, 0.28)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 18
	sb.content_margin_right = 64
	ed.add_theme_stylebox_override("normal", sb)
	var sf := StyleBoxFlat.new()
	sf.draw_center = false
	sf.border_color = Color("ffc933")
	sf.set_border_width_all(2)
	sf.set_corner_radius_all(6)
	ed.add_theme_stylebox_override("focus", sf)
	box.add_child(ed)
	var olho := DZUI.icon(ed, "eye", Vector2(ed.size.x - 52, 14), 32, Color(1, 1, 1, 0.45))
	var bt := DZUI.hit(olho, func():
		ed.secret = not ed.secret
		olho.modulate = Color(1, 1, 1, 0.45) if ed.secret else Color("ffc933"))
	bt.mouse_filter = Control.MOUSE_FILTER_STOP
	return ed

## embaixo dos campos da senha nova: o que falta para servir (ou que as duas não batem)
func _dica() -> void:
	if dica == null or senha1 == null:
		return
	var s1 := senha1.text
	var s2 := senha2.text if senha2 else s1
	var t := ""
	var cor := Color(0.75, 0.78, 0.82)
	if s1 == "":
		t = Game.t("Letras e números, %d a %d caracteres") % [int(C.SENHA_MIN), int(C.SENHA_MAX)]
	else:
		t = String(C.senha_invalida(s1))
		if t != "":
			cor = Color(1, 0.75, 0.3)
		elif s2 != "" and s2 != s1:
			t = "As duas senhas ainda não são iguais"
			cor = Color(1, 0.75, 0.3)
		elif s2 == s1:
			t = "Senha boa"
			cor = Color(0.45, 0.95, 0.55)
		else:
			t = "Agora repita a senha no campo de baixo"
	dica.text = t
	dica.add_theme_color_override("font_color", cor)
	_dinamico()

func _criar() -> void:
	if _fim or senha1 == null or senha2 == null or String(C.estado) != "criar_senha":
		return
	DisplayServer.virtual_keyboard_hide()
	var aviso := String(await C.criar_senha(senha1.text, senha2.text))
	if aviso != "":
		_mostrar_erro(aviso)

func _entrar_senha() -> void:
	if _fim or senha1 == null or String(C.estado) != "senha":
		return
	DisplayServer.virtual_keyboard_hide()
	var aviso := String(await C.conferir_senha(senha1.text))
	if aviso != "":
		if is_instance_valid(senha1):
			senha1.text = ""
		_mostrar_erro(aviso)

func _esqueci() -> void:
	if _fim or _ocupado() or String(C.estado) != "senha":
		return
	DisplayServer.virtual_keyboard_hide()
	C.esqueci_senha()

func _confirmar_codigo() -> void:
	if _fim or caixas == null or String(C.estado) != "codigo":
		return
	if caixas.texto().length() < 6:
		_mostrar_erro("Digite os 6 números do código.")
		return
	DisplayServer.virtual_keyboard_hide()
	var aviso := String(await C.conferir_codigo(caixas.texto()))
	if aviso != "":
		if is_instance_valid(caixas):
			caixas.limpar()
		_mostrar_erro(aviso)

## COLAR: o primeiro grupo de 6 números do que estiver copiado (o código do e-mail)
func _colar() -> void:
	if caixas == null or String(C.estado) != "codigo":
		return
	var m := RegEx.create_from_string("(?<!\\d)\\d{6}(?!\\d)").search(DisplayServer.clipboard_get())
	if m == null:
		_mostrar_erro("Copie o código do e-mail e toque em COLAR.")
		return
	caixas.definir(m.get_string())

func _reenviar() -> void:
	if _fim or String(C.estado) != "codigo" or C._agora() < float(C.cod_reenviar):
		return
	if caixas:
		caixas.limpar()
	C.reenviar_codigo()

## aviso vermelho embaixo dos botões (o próximo toque ou mudança apaga)
func _mostrar_erro(t: String) -> void:
	if msg == null or _fim:
		return
	C.erro = t
	_dinamico()

## nome da conta Google escolhida (para os avisos)
func _conta() -> String:
	var n := String(C._pend.get("nome_g", ""))
	return n if n != "" else "do Google"

func _ocupado() -> bool:
	return C == null or String(C.estado) in ["conta", "entrando", "registrando", "saindo", "confirmando", "conferindo"]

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
		"conferindo":
			msg.text = String(C.ocupado_msg)
		_:
			msg.text = String(C.erro)
			cor = Color(1, 0.45, 0.4)
			if est == "codigo" and msg.text == "":
				# o Gmail às vezes põe o e-mail do código no Spam (o serviço manda de uma conta Gmail comum)
				msg.text = "Não chegou? Confira a pasta Spam do seu e-mail. Se estiver lá, marque que não é spam."
				cor = Color(1, 0.84, 0.45)
	msg.add_theme_color_override("font_color", cor)
	msg.add_theme_font_size_override("font_size", 17)          # (texto maior em outras línguas: letra menor)
	DZUI.cabe_bloco(msg, msg.size.y + 8, 0.75)
	var ocupado := _ocupado()
	var falta: bool = (campo != null and not campo.pode()) or (caixas != null and caixas.texto().length() < 6)
	if senha1 != null:
		falta = falta or senha1.text == "" or (senha2 != null and (senha2.text != senha1.text or String(C.senha_invalida(senha1.text)) != ""))
	if b1:
		b1.modulate.a = 0.45 if ocupado or falta else 1.0
	if b2:
		b2.modulate.a = 0.45 if ocupado else 1.0

func _bemvindo() -> void:
	_fim = true
	DisplayServer.virtual_keyboard_hide()
	if _etapa == "":
		_montar("inicio")
	if msg:
		msg.text = Game.t("Bem-vindo, %s!") % String(Game.profile.get("name", ""))
		msg.add_theme_color_override("font_color", Color(0.55, 0.95, 0.6))
	for b in [b1, b2]:
		if b:
			b.modulate.a = 0.45
	await get_tree().create_timer(0.9).timeout
	pronto.emit()

## teclado do celular aberto (digitando o nome, a senha ou o código): o quadro sobe para o campo ficar à vista
func _process(dt: float) -> void:
	if box == null:
		return
	var alvo := _y0
	var kh := 0.0
	if _tem_teclado:
		kh = float(DisplayServer.virtual_keyboard_get_height())
	if _teclado_teste > 0.0:
		kh = _teclado_teste
	if kh > 0.0:
		var fundo := -1.0              # onde termina (no quadro) o campo que está digitando
		if _etapa == "nome":
			fundo = 140.0 + 92.0
		else:
			var f := get_viewport().gui_get_focus_owner()
			if f != null and box.is_ancestor_of(f):
				fundo = f.get_global_rect().end.y - box.global_position.y + (34.0 if f == senha1 or f == senha2 else 0.0)
		if fundo > 0.0:
			var ws := Vector2(DisplayServer.window_get_size())
			var khv := kh * _vp.y / maxf(1.0, ws.y)
			alvo = minf(_y0, _vp.y - khv - fundo - 8.0)
	box.position.y = lerpf(box.position.y, alvo, minf(1.0, dt * 12.0))
	if reenviar != null:
		var falta := float(C.cod_reenviar) - float(C._agora())
		var t := Game.t("REENVIAR EM %d s") % maxi(1, ceili(falta - 0.05)) if falta > 0.0 else "REENVIAR CÓDIGO"
		if reenviar.text != t:
			reenviar.text = t
			reenviar.modulate.a = 0.5 if falta > 0.0 else 1.0
			reenviar.add_theme_font_size_override("font_size", 18)       # (outras línguas: letra menor se não couber)
			reenviar.position.y = 240.0
			DZUI.cabe(reenviar, 250.0, 0.75)
