## CAMPO DO NOME (cadastro na tela de login e troca de nome no perfil): caixa de texto com um dado no canto direito
## (toque: sorteia um nome livre) e a linha de aviso embaixo (nome disponível, já existe, inválido...). O nome
## digitado é conferido sozinho, logo depois da última letra (Conta.checar_nome); sem conta (online = false) só
## valem as regras do nome. pode(): o nome está bom para confirmar.
extends Control

signal mudou            # o aviso mudou (pode() pode ter mudado)
signal enviar           # Enter no teclado do celular

const ALTURA := 92.0
const CAIXA := 60.0
const YEL := Color("ffc933")
const VERDE := Color(0.45, 0.95, 0.55)
const VERMELHO := Color(1, 0.45, 0.4)
const CINZA := Color(0.75, 0.78, 0.82)
const LARANJA := Color(1, 0.75, 0.3)

var C: Node
var online := true      # confere no servidor se o nome está livre
var meu := ""           # nome atual (troca de nome: continuar com ele não precisa conferir)
var estado := ""        # "" | "invalido" | "olhando" | "livre" | "meu" | "existe" | "erro"
var ed: LineEdit
var dado: Dado
var aviso: Label
var _espera := -1.0     # pausa depois da última letra antes de conferir
var _pedido := 0        # cada mudança no texto invalida a conferência anterior
var _rolando := false

## o dado desenhado em código: quadrado branco de cantos redondos com as bolinhas da face
class Dado extends Control:
	var face := 5
	const PONTOS := {1: [Vector2(0, 0)], 2: [Vector2(-1, -1), Vector2(1, 1)], 3: [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)],
		4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
		5: [Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, 1)],
		6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]}
	func _draw() -> void:
		var r := Rect2(Vector2(5, 5), size - Vector2(10, 10))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.97, 0.97, 0.98)
		sb.border_color = Color(1, 0.79, 0.2)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(int(r.size.x * 0.22))
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_size = 4
		draw_style_box(sb, r)
		var c := r.get_center()
		var d := r.size.x * 0.26
		for p in PONTOS[face]:
			draw_circle(c + (p as Vector2) * d, r.size.x * 0.09, Color(0.88, 0.1, 0.12) if face == 1 else Color(0.08, 0.09, 0.11))

func _ready() -> void:
	C = get_tree().root.get_node_or_null("Conta")
	if size.x < 100.0:
		size.x = 420.0
	size.y = ALTURA
	ed = LineEdit.new()
	ed.size = Vector2(size.x, CAIXA)
	ed.max_length = 14
	ed.placeholder_text = "Seu nome"
	ed.caret_blink = true
	ed.context_menu_enabled = false
	ed.add_theme_font_size_override("font_size", 27)
	ed.add_theme_color_override("font_color", Color.WHITE)
	ed.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.32))
	ed.add_theme_color_override("caret_color", YEL)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.015, 0.02, 0.03, 0.96)
	sb.border_color = Color(1, 1, 1, 0.28)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 18
	sb.content_margin_right = CAIXA + 8
	ed.add_theme_stylebox_override("normal", sb)
	var sf := StyleBoxFlat.new()
	sf.draw_center = false
	sf.border_color = YEL
	sf.set_border_width_all(2)
	sf.set_corner_radius_all(6)
	ed.add_theme_stylebox_override("focus", sf)
	ed.text_changed.connect(func(_t: String): _digitou())
	ed.text_submitted.connect(func(_t: String): enviar.emit())
	add_child(ed)
	dado = Dado.new()
	dado.size = Vector2(CAIXA - 6, CAIXA - 6)
	dado.position = Vector2(size.x - CAIXA + 1, 3)
	dado.pivot_offset = dado.size * 0.5
	add_child(dado)
	var b := DZUI.hit(dado, _sortear)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	aviso = Label.new()
	aviso.position = Vector2(4, CAIXA + 5)
	aviso.size = Vector2(size.x - 8, 26)
	aviso.clip_text = true
	aviso.add_theme_font_size_override("font_size", 17)
	aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(aviso)

func texto() -> String:
	return ed.text.strip_edges()

## escreve no campo e confere
func definir(t: String) -> void:
	ed.text = t
	ed.caret_column = t.length()
	_digitou()

func focar() -> void:
	ed.grab_focus.call_deferred()

func pode() -> bool:
	return estado in ["livre", "meu", "erro"] and not _rolando

## aviso de fora (a reserva do nome falhou: já existe, sem conexão...)
func avisar(msg: String) -> void:
	_pedido += 1
	_espera = -1.0
	var e := "erro"               # sem conexão / erro do servidor: dá para tentar de novo
	if msg.contains("já existe"):
		e = "existe"
	elif C and String(C.nome_invalido(texto())) != "":
		e = "invalido"
	_mostra(e, msg)

func _digitou() -> void:
	_pedido += 1
	_espera = -1.0
	var nm := ed.text.strip_edges()
	if nm == "":
		_mostra("", "")
		return
	var inv := String(C.nome_invalido(nm)) if C else ""
	if inv != "":
		_mostra("invalido", inv)
		return
	if meu != "" and C and C.chave_de(nm) == C.chave_de(meu):
		_mostra("meu", "É o seu nome agora")
		return
	if not online or C == null:
		_mostra("livre", "")
		return
	_mostra("olhando", "Conferindo o nome…")
	_espera = 0.45

func _process(dt: float) -> void:
	if _espera >= 0.0:
		_espera -= dt
		if _espera < 0.0:
			_olhar()
	if _rolando:
		dado.rotation += dt * 13.0
		if Engine.get_process_frames() % 4 == 0:
			dado.face = 1 + (dado.face + randi() % 5) % 6
			dado.queue_redraw()

func _olhar() -> void:
	var nm := ed.text.strip_edges()
	var id := _pedido
	var r := String(await C.checar_nome(nm))
	if id != _pedido or not is_inside_tree():
		return
	_resultado(r)

func _resultado(r: String) -> void:
	match r:
		"livre":
			_mostra("livre", "Nome disponível")
		"meu":
			_mostra("meu", "Esse nome já é seu")
		"existe":
			_mostra("existe", "Esse nome já existe. Escolha outro.")
		_:
			_mostra("erro", "Não deu para conferir agora (sem internet?)")

## o dado: gira enquanto sorteia um nome livre e escreve no campo
func _sortear() -> void:
	if _rolando or C == null:
		return
	_rolando = true
	_pedido += 1
	_espera = -1.0
	var id := _pedido
	_mostra("olhando", "Sorteando um nome livre…")
	var t0 := Time.get_ticks_msec()
	var res := {}
	if online:
		res = await C.sortear_nome()
	else:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		res = {"nome": C.nome_aleatorio(rng), "r": "livre"}
	var falta := 0.55 - (Time.get_ticks_msec() - t0) / 1000.0
	if falta > 0.0:
		await get_tree().create_timer(falta).timeout
	_rolando = false
	if not is_inside_tree():
		return
	dado.rotation = fposmod(dado.rotation, TAU)
	var tw := create_tween()
	tw.tween_property(dado, "rotation", TAU, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): dado.rotation = 0.0)
	if id != _pedido:
		return                    # a pessoa digitou enquanto o dado girava: fica o que ela escreveu
	if res.is_empty():
		_mostra("erro", "Não deu para sortear agora (sem internet?)")
		return
	ed.text = String(res.nome)
	ed.caret_column = ed.text.length()
	if not online:
		_mostra("livre", "")
	else:
		_resultado(String(res.r))

func _mostra(e: String, msg: String) -> void:
	estado = e
	aviso.text = msg
	var cor := CINZA
	match e:
		"livre", "meu":
			cor = VERDE
		"existe", "invalido":
			cor = VERMELHO
		"erro":
			cor = LARANJA
	aviso.add_theme_color_override("font_color", cor)
	var sb := ed.get_theme_stylebox("normal") as StyleBoxFlat
	if sb:
		sb.border_color = VERMELHO if e in ["existe", "invalido"] else (Color(0.45, 0.95, 0.55, 0.7) if e in ["livre", "meu"] else Color(1, 1, 1, 0.28))
	mudou.emit()
