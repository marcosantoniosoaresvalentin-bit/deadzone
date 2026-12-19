## ENTRADA do DZ Painel: e-mail e senha da conta da equipe (não existe cadastro). A senha nunca fica guardada; quem
## manda é a nuvem: só entra o celular que ligou o painel primeiro.
extends Control

const UI = preload("res://scripts/ui.gd")
const MOLD = preload("res://scripts/moldura.gd")

const ERROS_MAX := 5              # erros seguidos antes de esperar
const ESPERA := 30.0              # s de espera depois de errar muito

var main: Node
var N: Node
var engr: TextureRect
var email: LineEdit
var senha: LineEdit
var olho: Button
var entrar_b: Button
var erro_l: Label
var _ocupado := false
var _erros := 0
var _espera_ate := 0.0


func iniciar(m: Node, _d: Dictionary) -> void:
	main = m
	N = m.nuvem
	var vp := get_viewport_rect().size
	var W := vp.x
	# ---- lado esquerdo: emblema, nome do jogo e título ----
	var cx := W * 0.285
	var luz := TextureRect.new()
	luz.texture = UI.luz()
	luz.size = Vector2(520, 520)
	luz.position = Vector2(cx - 260, 190 - 260)
	luz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	luz.modulate.a = 0.8
	add_child(luz)
	var g := Control.new()
	g.size = Vector2(250, 250)
	g.position = Vector2(cx - 125, 64)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(g)
	for n in ["engrenagem", "disco", "z", "coroa"]:
		var r := TextureRect.new()
		r.texture = load("res://assets/arte/emblema_%s.png" % n)
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.size = g.size
		r.pivot_offset = g.size * 0.5
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(r)
		if n == "engrenagem":
			engr = r
	UI.imagem(self, "res://assets/arte/marca.png", Vector2(cx - 190, 326), Vector2(380, 113))
	var tl := UI.rotulo(self, "PAINEL ADMINISTRATIVO", Vector2(cx - 250, 452), 24, Color("d9dce1"), "titulo", 500,
		HORIZONTAL_ALIGNMENT_CENTER)
	var fv := FontVariation.new()
	fv.base_font = UI.fonte("titulo")
	fv.spacing_glyph = 4
	tl.add_theme_font_override("font", fv)
	UI.retangulo(self, Vector2(cx - 236, 470), Vector2(44, 2), UI.VERMELHO)
	UI.retangulo(self, Vector2(cx + 192, 470), Vector2(44, 2), UI.VERMELHO)
	UI.rotulo(self, "Uso exclusivo da equipe do DEADZONE", Vector2(cx - 250, 500), 15, UI.TEXTO3, 500, 500,
		HORIZONTAL_ALIGNMENT_CENTER)
	# ---- lado direito: o quadro da entrada ----
	var cw := minf(480.0, W * 0.4)
	var card := MOLD.nova(self, Vector2(W * 0.545, 96), Vector2(cw, 528), {"corte": 22.0, "brilho": 1.0,
		"listras": true, "cor_cima": Color("16181d"), "cor_baixo": Color("0d0e11")})
	var ib := MOLD.nova(card, Vector2(32, 32), Vector2(54, 54), {"corte": 10.0, "cor_cima": Color("2a0d0f"),
		"cor_baixo": Color("1a0809"), "cor_borda": UI.VERMELHO})
	UI.icone(ib, "cadeado", Vector2(14, 14), 26, UI.VERMELHO_CLARO)
	UI.rotulo(card, "ACESSO RESTRITO", Vector2(104, 26), 31, UI.TEXTO, "titulo")
	UI.rotulo(card, "Entre com a conta da equipe.", Vector2(104, 68), 15, UI.TEXTO2, 500)
	UI.retangulo(card, Vector2(32, 112), Vector2(cw - 64, 1), UI.BORDA)
	UI.rotulo(card, "E-MAIL", Vector2(32, 130), 13, UI.TEXTO3, 700)
	email = UI.campo(card, "email@exemplo.com", Vector2(32, 152), Vector2(cw - 64, 56), false, "mail")
	email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	email.text = N.email_lembrado()
	email.max_length = 120
	email.text_submitted.connect(func(_t): senha.grab_focus())
	UI.rotulo(card, "SENHA", Vector2(32, 224), 13, UI.TEXTO3, 700)
	senha = UI.campo(card, "Sua senha", Vector2(32, 246), Vector2(cw - 64, 56), true, "lock")
	senha.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	senha.secret_character = "•"
	senha.max_length = 128
	senha.context_menu_enabled = false
	(senha.get_theme_stylebox("normal") as StyleBoxFlat).content_margin_right = 54
	(senha.get_theme_stylebox("focus") as StyleBoxFlat).content_margin_right = 54
	senha.text_submitted.connect(func(_t): _entrar())
	olho = UI.botao_icone(card, "eye", Vector2(cw - 32 - 50, 252), 44, _olho, UI.TEXTO3, false)
	erro_l = UI.rotulo(card, "", Vector2(32, 310), 15, UI.VERMELHO_CLARO, 500, cw - 64)
	entrar_b = UI.botao(card, "ENTRAR", Vector2(32, 362), Vector2(cw - 64, 60), _entrar, "vermelho", "", 21)
	UI.retangulo(card, Vector2(32, 446), Vector2(cw - 64, 1), UI.BORDA)
	UI.icone(card, "celular", Vector2(32, 466), 22, UI.TEXTO3)
	UI.rotulo(card, "Só o celular autorizado entra no painel.", Vector2(64, 467), 14, UI.TEXTO3, 500, cw - 96)
	UI.rotulo(self, "DZ Painel " + String(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		Vector2(W - 220, 690), 12, UI.TEXTO3, 500, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	if String(main.aviso_entrada) != "":
		erro_l.text = main.aviso_entrada
		erro_l.add_theme_color_override("font_color", UI.AMARELO)
		main.aviso_entrada = ""
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func _process(dt: float) -> void:
	if engr:
		engr.rotation += dt * 0.25
	if _espera_ate > 0.0:
		var falta := _espera_ate - Time.get_ticks_msec() / 1000.0
		if falta <= 0.0:
			_espera_ate = 0.0
			entrar_b.disabled = false
			entrar_b.text = "ENTRAR"
		else:
			entrar_b.text = "ESPERE %d s" % ceili(falta)


func _olho() -> void:
	senha.secret = not senha.secret
	olho.add_theme_color_override("icon_normal_color", UI.VERMELHO_CLARO if not senha.secret else UI.TEXTO3)


func _entrar() -> void:
	if _ocupado or _espera_ate > 0.0:
		return
	UI.teclado_fora()
	var em := email.text.strip_edges()
	if em == "" or not em.contains("@"):
		_erro("Digite o e-mail da conta da equipe.")
		return
	if senha.text == "":
		_erro("Digite a senha.")
		return
	_ocupado = true
	entrar_b.disabled = true
	entrar_b.text = "ENTRANDO..."
	erro_l.text = ""
	var r: Dictionary = await N.entrar(em, senha.text)
	_ocupado = false
	if not is_inside_tree():
		return
	if bool(r.get("ok", false)):
		senha.text = ""
		main.mostrar("painel", {"ligou": bool(r.get("ligou", false))})
		return
	entrar_b.disabled = false
	entrar_b.text = "ENTRAR"
	if bool(r.get("confirmar", false)):
		# falta confirmar o e-mail: aviso (não é senha errada) e a senha fica no campo para entrar depois do link
		erro_l.text = String(r.get("erro", ""))
		erro_l.add_theme_color_override("font_color", UI.AMARELO)
		return
	senha.text = ""
	_erro(String(r.get("erro", "Não deu para entrar.")))
	if String(r.get("erro", "")).begins_with("E-mail ou senha"):
		_erros += 1
		if _erros >= ERROS_MAX:
			_erros = 0
			_espera_ate = Time.get_ticks_msec() / 1000.0 + ESPERA
			entrar_b.disabled = true


func _erro(t: String) -> void:
	erro_l.text = t
	erro_l.add_theme_color_override("font_color", UI.VERMELHO_CLARO)
	var tw := create_tween()
	var x := erro_l.position.x
	for d in [8.0, -6.0, 4.0, 0.0]:
		tw.tween_property(erro_l, "position:x", x + d, 0.05)
