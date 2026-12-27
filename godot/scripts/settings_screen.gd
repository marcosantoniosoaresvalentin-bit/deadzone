## CONFIGURAÇÕES (tela cheia, por cima do lobby), visual próprio do jogo: fundo grafite com faixas
## vermelhas na diagonal, título no alto, menu de seções na esquerda e as opções no meio.
## Seções: Controles (abas Básico e Avançado, as duas com o Editar HUD), Sensibilidade, Gráficos e Som, Idiomas,
## Suporte (uma mensagem por semana para a equipe; a resposta chega na cartinha MENSAGENS) e Conta e Avisos (com a conta
## Google, conta.gd).
## Cada opção vale na hora e fica salva no perfil (Game.settings / Game.sel). "Redefinir" volta a seção
## para o padrão.
extends CanvasLayer

const RED := Color(0.88, 0.1, 0.12)
const RED_D := Color(0.42, 0.04, 0.06)
const INK := Color(0.07, 0.075, 0.09, 0.92)
const LINE := Color(1, 1, 1, 0.08)
const CYAN := Color(0.25, 0.85, 0.95)
const SECTIONS := [["controles", "Controles", "gear"], ["sens", "Sensibilidade", "aim"],
	["grafico", "Gráficos e Som", "volume"], ["idioma", "Idiomas", "globe"], ["suporte", "Suporte", "chat"],
	["conta", "Conta e Avisos", "doc"]]
## padrão do jogo de cada parte (o Restaurar volta só a parte que está aberta)
const DEFAULTS := {
	"controles0": {"fire_aux": 1, "fire_mode": 0, "run_mode": 1, "crouch_mode": 0, "lean_mode": 0, "swap_btn": 1, "interact_mode": 0},
	"controles1": {"show_fps": true, "fps_max": 0, "btn_alpha": 0, "ver_equip": true, "auto_pick_on": true, "auto_gear": true,
		"auto_pick": {}},
	"sens": {"sens": 70, "sens_fire": 70},
	"grafico": {"quality": -1, "graf_auto": true, "music": 70, "master": 100},
}
## como cada valor padrão aparece na mensagem de confirmação
const NAMES := {
	"fire_aux": ["Botão de disparo auxiliar", ["Ativado", "Desativado", "Ativo ao mirar"]],
	"fire_mode": ["Modo de disparo", ["Apenas atirar", "Focar atirando", "Focar e atirar"]],
	"run_mode": ["Modo de corrida", ["Manual", "Automático", "Misto"]],
	"crouch_mode": ["Modo de agachamento", ["Tocar", "Segurar", "Misto"]],
	"lean_mode": ["Modo de inclinação", ["Tocar", "Segurar"]],
	"swap_btn": ["Botão de alternar arma", ["Ativado", "Desativado"]],
	"interact_mode": ["Modo de interação", ["Tocar", "Segurar"]],
	"auto_pick_on": ["Coleta automática", null], "auto_gear": ["Trocar por equipamento melhor", null], "auto_pick": ["Quantidade de cada item", null],
	"show_fps": ["Mostrar FPS", null], "fps60": ["Taxa de quadros", null], "fps_max": ["Taxa de quadros", null], "btn_alpha": ["Transparência dos botões", ["Nenhuma", "Média", "Alta"]],
	"ver_equip": ["Visual de capacete e colete", null],
	"sens": ["Sensibilidade", null], "sens_fire": ["Sensibilidade atirando", null],
	"quality": ["Qualidade gráfica", null], "graf_auto": ["Ajuste automático dos gráficos", null],
	"music": ["Música", null], "master": ["Volume geral", null],
}

var root: Control
var body: Control
var bscroll: ScrollContainer
var sec := "controles"
var sub := 0                 # Básico/Avançado (só na seção Controles)
var _menu_btns := {}
var _toast: Panel
var _tw: Tween
var font_b: FontVariation
var _login: Control = null   # tela de login aberta por cima (tela_login.gd)
var _sup_ed: TextEdit = null  # campo da mensagem do SUPORTE
var _sup_indo := false

var _lang0 := ""

## fechar: se trocou a língua no saguão, o saguão monta de novo na língua nova (textos montados no código)
func _fechar() -> void:
	queue_free()
	var sc := get_tree().current_scene
	if load("res://scripts/lang.gd").atual != _lang0 and sc and sc.scene_file_path.ends_with("Lobby.tscn"):
		Game.go_lobby()

func _ready() -> void:
	layer = 26
	_lang0 = load("res://scripts/lang.gd").atual
	font_b = FontVariation.new()
	font_b.base_font = Game.font_body
	font_b.variation_opentype = {"wght": 700}
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var vs := root.get_viewport_rect().size
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.085, 0.09, 0.105)
	root.add_child(bg)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco.draw.connect(func(): _draw_deco(deco))
	root.add_child(deco)
	# título
	var t := DZUI.label(root, "CONFIGURAÇÕES", Vector2(300, 18), 46, Color.WHITE, true)
	for i in 2:
		var bar := Polygon2D.new()
		var x := 300.0 + t.get_minimum_size().x + 18.0 + i * 16.0
		bar.polygon = PackedVector2Array([Vector2(x + 10, 28), Vector2(x + 18, 28), Vector2(x + 8, 62), Vector2(x, 62)])
		bar.color = RED
		root.add_child(bar)
	# fechar (voltar ao lobby)
	var close := _panel(root, Vector2(vs.x - 84, 18), Vector2(60, 52), Color(0, 0, 0, 0.35), Color(1, 1, 1, 0.2))
	DZUI.icon(close, "close", Vector2(16, 12), 28)
	DZUI.hit(close, _fechar, "fechar")
	_menu(vs)
	# as opções rolam quando a seção é maior que a tela
	bscroll = ScrollContainer.new()
	bscroll.position = Vector2(300, 96)
	bscroll.size = Vector2(vs.x - 316, vs.y - 104)
	bscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(bscroll)
	body = Control.new()
	body.size = Vector2(vs.x - 330, vs.y - 110)
	body.custom_minimum_size = body.size
	bscroll.add_child(body)
	_toast = _panel(root, Vector2((vs.x - 420) * 0.5, vs.y * 0.5 - 50), Vector2(420, 100), Color(0.08, 0.02, 0.03, 0.96), RED)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tl := DZUI.label(_toast, "EM BREVE", Vector2(0, 14), 60, Color.WHITE, true)
	tl.size = Vector2(420, 80)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0
	# conta Google: quando entra, sai ou salva, a parte da conta se redesenha
	var C := get_tree().root.get_node_or_null("Conta")
	if C:
		C.mudou.connect(_conta_mudou)
	show_section("controles")

## faixas vermelhas na diagonal (cantos) e a coluna escura do menu
func _draw_deco(c: Control) -> void:
	var vs := c.size
	c.draw_rect(Rect2(0, 0, 268, vs.y), Color(0.045, 0.048, 0.058))
	for i in 5:
		var o := float(i) * 26.0
		var a := 0.5 - i * 0.08
		c.draw_line(Vector2(vs.x - 260 + o, 0), Vector2(vs.x + o, 260), Color(RED.r, RED.g, RED.b, a), 3.0 - i * 0.4, true)
		c.draw_line(Vector2(-40 + o, vs.y - 120), Vector2(120 + o, vs.y + 40), Color(RED.r, RED.g, RED.b, a * 0.8), 3.0 - i * 0.4, true)
	for i in 7:
		var x := 420.0 + i * 170.0
		c.draw_line(Vector2(x, vs.y), Vector2(x + 240, 0), Color(1, 1, 1, 0.025), 30.0)

func _menu(vs: Vector2) -> void:
	var y := 96.0
	for e in SECTIONS:
		var k: String = e[0]
		var b := Panel.new()
		b.position = Vector2(0, y)
		b.size = Vector2(268, 70)
		root.add_child(b)
		DZUI.icon(b, e[2], Vector2(30, 19), 32)
		var l := Label.new()
		l.text = e[1]
		l.position = Vector2(84, 18)
		l.add_theme_font_override("font", font_b)
		l.add_theme_font_size_override("font_size", 23)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		DZUI.cabe(l, b.size.x - l.position.x - 14)
		DZUI.hit(b, func(): show_section(k), "aba")
		_menu_btns[k] = b
		y += 74.0

func show_section(k: String) -> void:
	if k != sec:
		sub = 0
	sec = k
	for kk in _menu_btns:
		var b: Panel = _menu_btns[kk]
		var sb := StyleBoxFlat.new()
		if kk == k:
			sb.bg_color = RED
			sb.border_color = Color(1, 0.55, 0.5)
			sb.border_width_right = 4
			sb.skew = Vector2(-0.18, 0)
			sb.shadow_color = Color(RED.r, RED.g, RED.b, 0.45)
			sb.shadow_size = 10
		else:
			sb.bg_color = Color(0, 0, 0, 0)
			sb.border_color = LINE
			sb.border_width_bottom = 1
		b.add_theme_stylebox_override("panel", sb)
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	_y = 0.0
	match k:
		"controles":
			_subtabs(["Básico", "Avançado"])
			var S: Dictionary = Game.settings
			# Editar HUD (nas duas abas): mudar de lugar os botões e o mapa da partida e a visibilidade de cada um
			_hud_row()
			if sub == 0:
				_head("Configurações Básicas")
				# botão de disparo auxiliar (o pequeno da esquerda): sempre, nunca ou só com a mira aberta
				_choice("fire", "Botão de disparo auxiliar", ["Ativado", "Desativado", "Ativo ao mirar"], clampi(int(S.get("fire_aux", 1)), 0, 2), func(i): _put("fire_aux", i))
				# modo de disparo do botão principal (o auxiliar sempre só atira)
				_choice("aim", "Modo de disparo", ["Apenas atirar", "Focar atirando", "Focar e atirar"], clampi(int(S.get("fire_mode", 0)), 0, 2), func(i): _put("fire_mode", i))
				# corrida: botão separado (Manual), no analógico só arrastando (Automático) ou os dois (Misto)
				_choice("run", "Modo de corrida", ["Manual", "Automático", "Misto"], clampi(int(S.get("run_mode", 1)), 0, 2), func(i): _put("run_mode", i))
				# agachar: tocar liga/desliga, segurar agacha só enquanto segura, misto faz os dois
				_choice("crouch", "Modo de agachamento", ["Tocar", "Segurar", "Misto"], clampi(int(S.get("crouch_mode", 0)), 0, 2), func(i): _put("crouch_mode", i))
				# inclinar (espiar da quina): tocar inclina e outro toque volta; segurar inclina só enquanto segura
				_choice("hud/lean_left", "Modo de inclinação", ["Tocar", "Segurar"], clampi(int(S.get("lean_mode", 0)), 0, 1), func(i): _put("lean_mode", i))
				# botão extra que passa para a próxima arma (tocar nos lugares das armas funciona sempre)
				_choice("swap", "Botão de alternar arma", ["Ativado", "Desativado"], clampi(int(S.get("swap_btn", 1)), 0, 1), func(i): _put("swap_btn", i))
			else:
				_head("Configurações Avançadas")
				_choice("fps", "Mostrar FPS", ["Ligado", "Desligado"], 0 if S.get("show_fps", true) else 1, func(i): _put("show_fps", i == 0))
				# Automática: 60, e na partida cai para 30 sozinha se o aparelho não segura 60 (visao.gd)
				var fo := [0, 30, 60, 90, 120]
				_choice("fps", "Taxa de quadros", ["Automática", "30 FPS", "60 FPS", "90 FPS", "120 FPS"], maxi(0, fo.find(Game.fps_escolha())), func(i):
					Game.settings.erase("fps_auto")
					Game.fps_auto_30 = false
					_put("fps60", i != 1)
					_put("fps_max", fo[i])
					Game.apply_fps())
				_choice("eye", "Transparência dos botões", ["Nenhuma", "Média", "Alta"], int(S.get("btn_alpha", 0)), func(i): _put("btn_alpha", i))
				# capacete e colete vestidos: some de todos os personagens (o meu, dos companheiros e dos inimigos) só na
				# imagem, para ver as roupas; a proteção continua igual (equip.gd)
				_choice("helmet", "Visual de capacete e colete", ["Mostrar", "Não mostrar"], 0 if S.get("ver_equip", true) else 1, func(i): _put("ver_equip", i == 0))
				_head("Coleta automática")
				_choice("bag", "Coleta automática", ["Ligado", "Desligado"], 0 if S.get("auto_pick_on", true) else 1, func(i): _put("auto_pick_on", i == 0))
				_choice("helmet", "Trocar por equipamento melhor", ["Ligado", "Desligado"], 0 if S.get("auto_gear", true) else 1, func(i): _put("auto_gear", i == 0))
				var ed := _info("bag", "Quantidade de cada item", "Configurar  ›")
				DZUI.hit(ed, _open_autopick, "abrir")
			_reset()
		"sens":
			_head("Sensibilidade")
			# da tela: quanto mais alta, mais rápido a câmera vira ao passar o dedo (com mira e luneta também, mais devagar
			# quanto maior o zoom). Atirando: arrastando o dedo que está no botão de atirar (ou com o gatilho apertado)
			_slider("aim", "Sensibilidade", "sens", Game.settings)
			_slider("fire", "Sensibilidade atirando", "sens_fire", Game.settings)
			_reset()
		"grafico":
			_head("Gráficos e Som")
			# 5 níveis (graficos.gd): a imagem muda na hora no saguão, na ilha e na partida (por trás desta tela)
			_choice("map", "Qualidade gráfica", GRAF.NOMES, GRAF.q(), _qualidade)
			_graf_desc = _nota(String(GRAF.de(GRAF.DESCRICAO)))
			# na partida, com o FPS abaixo da meta, diminui distâncias e detalhes aos poucos (e volta quando melhora)
			_choice("fps", "Ajuste automático dos gráficos", ["Ligado", "Desligado"],
				0 if GRAF.auto_ligado() else 1, func(i): _put("graf_auto", i == 0))
			_slider("volume", "Volume geral", "master", Game.settings, func(v):
				AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, v / 100.0))))
			_slider("music", "Música", "music", Game.settings, func(_v):
				if Game.music:
					Game.music.apply_volume())
			_reset()
		"idioma":
			_head("Idioma do jogo")
			var LG = load("res://scripts/lang.gd")
			for l in LG.LANGS:
				_lang_row(String(l[0]), String(l[1]), String(l[0]) == String(LG.atual))
		"suporte":
			_suporte()
		"conta":
			_conta_rows()
			_head("Conta")
			_info("user", "Nome", String(Game.profile.name))
			var idrow := _info("copy", "ID do jogador (tocar copia)", String(Game.profile.id))
			DZUI.hit(idrow, func(): DisplayServer.clipboard_set(String(Game.profile.id)), "confirmar")
			_info("medal", "Patente", load("res://scripts/ranks.gd").title(int(Game.profile.level)))
			_info("check", "Versão do jogo", "%s (%d)" % [str(Game.version.get("name", "?")), int(Game.version.get("build", 0))])
			_head("Avisos")
			# Termos de uso e Política de privacidade abrem dentro do jogo (tela_docs.gd), sem ir para o navegador
			for a in [["Termos de uso", "termos", "doc"], ["Política de privacidade", "privacidade", "lock"]]:
				var r := _info(a[2], a[0], "›")
				var doc: String = a[1]
				DZUI.hit(r, func(): _abrir_doc(doc), "abrir")
	_fit_body()
	if is_instance_valid(_sup_ed):
		_sup_ed.mouse_filter = Control.MOUSE_FILTER_STOP     # o campo de texto pega o toque (abre o teclado)
	bscroll.scroll_vertical = 0

# ---------------- peças ----------------
## abas de cima (Básico / Avançado), inclinadas; a escolhida fica vermelha
func _fit_body() -> void:
	body.custom_minimum_size = Vector2(body.size.x, maxf(bscroll.size.y, _y + 100.0))
	_pass_drag(body)

## arrastar o dedo começando em cima de um botão também rola a lista
static func _pass_drag(n: Node) -> void:
	for c in n.find_children("*", "Control", true, false):
		if (c as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_PASS

func _subtabs(names: Array) -> void:
	for i in names.size():
		var b := Panel.new()
		b.position = Vector2(i * 250.0 + 8.0, _y)
		b.size = Vector2(244, 54)
		var sb := StyleBoxFlat.new()
		sb.skew = Vector2(-0.22, 0)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(3)
		if i == sub:
			sb.bg_color = RED
			sb.border_color = Color(1, 0.6, 0.55)
			sb.shadow_color = Color(RED.r, RED.g, RED.b, 0.5)
			sb.shadow_size = 10
		else:
			sb.bg_color = Color(0.03, 0.035, 0.045, 0.95)
			sb.border_color = Color(1, 1, 1, 0.14)
		b.add_theme_stylebox_override("panel", sb)
		body.add_child(b)
		var l := Label.new()
		l.text = names[i]
		l.size = b.size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", font_b)
		l.add_theme_font_size_override("font_size", 24)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		var k := i
		DZUI.hit(b, func():
			sub = k
			show_section(sec), "aba")
	_y += 70.0

var _y := 0.0

func _head(txt: String) -> void:
	var bar := Polygon2D.new()
	bar.polygon = PackedVector2Array([Vector2(6, 0), Vector2(16, 0), Vector2(10, 36), Vector2(0, 36)])
	bar.color = RED
	bar.position = Vector2(0, _y + 4)
	body.add_child(bar)
	var l := DZUI.label(body, txt, Vector2(26, _y), 30, Color.WHITE, true)
	l.size = Vector2(600, 40)
	_y += 54.0

func _row(icon: String, txt: String) -> Panel:
	var p := _panel(body, Vector2(0, _y), Vector2(body.size.x, 66), INK, LINE)
	DZUI.icon(p, icon, Vector2(20, 17), 32, Color(0.92, 0.94, 0.96))
	var l := Label.new()
	l.text = txt
	l.position = Vector2(72, 18)
	l.add_theme_font_override("font", font_b)
	l.add_theme_font_size_override("font_size", 22)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.name = "txt"
	p.add_child(l)
	_y += 72.0
	return p

## uma língua por linha, escrita na própria língua (esse nome não se traduz); a escolhida fica em destaque
## com o visto, e tocar em outra troca a língua do jogo na hora
func _lang_row(code: String, nome: String, sel: bool) -> void:
	var p := _panel(body, Vector2(0, _y), Vector2(body.size.x, 66), INK, LINE)
	DZUI.icon(p, "globe", Vector2(20, 17), 32, Color(0.92, 0.94, 0.96))
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = nome
	l.position = Vector2(72, 18)
	l.add_theme_font_override("font", font_b)
	l.add_theme_font_size_override("font_size", 22)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	_y += 72.0
	if sel:
		_destaque(p)
		DZUI.icon(p, "check", Vector2(p.size.x - 58, 17), 32, Color.WHITE)
	else:
		DZUI.hit(p, func():
			load("res://scripts/lang.gd").trocar(code)
			show_section("idioma"), "confirmar")

## opções lado a lado (a escolhida fica vermelha e acesa)
func _choice(icon: String, txt: String, opts: Array, cur: int, cb: Callable) -> void:
	var p := _row(icon, txt)
	# 5 opções (taxa de quadros): botões mais estreitos para sobrar lugar para o nome da linha
	var w := 190.0 if opts.size() <= 3 else (150.0 if opts.size() == 4 else 118.0)
	if String(opts[0]).length() > 12:
		w = 230.0
	var x0 := p.size.x - 12.0 - w * opts.size() - 6.0 * (opts.size() - 1)
	var btns := []
	for i in opts.size():
		var b := Panel.new()
		b.position = Vector2(x0 + i * (w + 6.0), 9)
		b.size = Vector2(w, 48)
		p.add_child(b)
		var l := Label.new()
		l.text = opts[i]
		l.size = b.size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", font_b)
		l.add_theme_font_size_override("font_size", 20)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		DZUI.cabe(l, w - 12)
		btns.append(b)
	DZUI.cabe(p.get_node("txt"), x0 - 82.0)
	var paint := func(sel: int):
		for j in btns.size():
			var sb := StyleBoxFlat.new()
			sb.skew = Vector2(-0.2, 0)
			sb.set_corner_radius_all(3)
			sb.set_border_width_all(2)
			if j == sel:
				sb.bg_color = RED
				sb.border_color = Color(1, 0.6, 0.55)
				sb.shadow_color = Color(RED.r, RED.g, RED.b, 0.5)
				sb.shadow_size = 8
			else:
				sb.bg_color = Color(0.03, 0.035, 0.045, 0.9)
				sb.border_color = Color(1, 1, 1, 0.12)
			(btns[j] as Panel).add_theme_stylebox_override("panel", sb)
	paint.call(cur)
	for i in btns.size():
		var k := i
		DZUI.hit(btns[i], func():
			paint.call(k)
			cb.call(k))

## barra de 0 a 100 com o número ao lado
func _slider(icon: String, txt: String, key: String, store: Dictionary, extra := Callable()) -> void:
	var p := _row(icon, txt)
	var num := Label.new()
	num.add_theme_font_override("font", Game.font_title)
	num.add_theme_font_size_override("font_size", 26)
	num.add_theme_color_override("font_color", CYAN)
	num.position = Vector2(p.size.x - 70, 15)
	num.size = Vector2(56, 36)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	num.text = str(int(store.get(key, 50)))
	p.add_child(num)
	var sl := HSlider.new()
	sl.min_value = 0
	sl.max_value = 100
	sl.step = 1
	sl.value = float(store.get(key, 50))
	sl.position = Vector2(p.size.x - 500, 18)
	sl.size = Vector2(410, 30)
	DZUI.cabe(p.get_node("txt"), sl.position.x - 82.0)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.12)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	track.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = RED
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	fill.set_corner_radius_all(3)
	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	var gimg := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	for y in 28:
		for x in 28:
			var d := Vector2(x - 13.5, y - 13.5).length()
			gimg.set_pixel(x, y, Color(1, 1, 1, clampf(13.0 - d, 0.0, 1.0)) if d > 8.0 else Color(RED.r, RED.g, RED.b, 1.0))
	var gt := ImageTexture.create_from_image(gimg)
	sl.add_theme_icon_override("grabber", gt)
	sl.add_theme_icon_override("grabber_highlight", gt)
	sl.value_changed.connect(func(v):
		store[key] = int(v)
		num.text = str(int(v))
		if extra.is_valid():
			extra.call(v)
		Game.save())
	p.add_child(sl)

func _info(icon: String, txt: String, val: String) -> Panel:
	var p := _row(icon, txt)
	var l := Label.new()
	l.text = val
	l.add_theme_font_override("font", font_b)
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.8, 0.84, 0.88))
	l.position = Vector2(p.size.x - 420, 18)
	l.size = Vector2(400, 32)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p

## linha do Editar HUD, em destaque (borda vermelha): abre a tela com o HUD da partida (hud_editor.gd)
func _hud_row() -> void:
	var r := _info("edit", "Editar HUD", "Editar  ›")
	_destaque(r)
	DZUI.hit(r, _open_hud_editor, "abrir")
	_y += 6.0

## linha em destaque: fundo vinho e borda vermelha
func _destaque(r: Panel) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.035, 0.045, 0.92)
	sb.border_color = RED
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	r.add_theme_stylebox_override("panel", sb)

## Conta Google (conta.gd): entrar abre a janela de contas do Google (sem o plugin: o navegador); se não deu, mostra o
## motivo; depois mostra a conta, se o progresso está salvo na nuvem, e as opções de sair e excluir
func _conta_rows() -> void:
	var C := get_tree().root.get_node_or_null("Conta")
	if C == null:
		return
	_head("Conta Google")
	if C.estado != "" or is_instance_valid(_login):
		_info("globe", "Conta Google", "Aguarde…")
	elif not C.logado():
		# só no computador (no celular não se chega ao saguão sem conta)
		var r := _info("user", "Entrar ou cadastrar", "›")
		_destaque(r)
		DZUI.hit(r, _abrir_login, "abrir")
	else:
		_info("user", "Conta Google", C.nome())
		if C.nuvem == "expirou":
			var r := _info("alert", "Entre de novo para salvar na nuvem", "Entrar  ›")
			_destaque(r)
			DZUI.hit(r, _abrir_login, "abrir")
		else:
			_info("check", "Progresso na nuvem", {"salvo": "Salvo", "salvando": "Salvando…", "erro": "Sem conexão"}.get(C.nuvem, "…"))
		if String(C.erro) != "":
			var e := _info("alert", String(C.erro), "")
			for c in e.get_children():
				if c is Label:
					c.add_theme_color_override("font_color", Color(1, 0.5, 0.45))
		# sair e excluir levam para a tela de carregamento (só no saguão, nunca no meio de uma partida)
		if C._no_saguao():
			var s := _info("back", "Sair da conta", "›")
			DZUI.hit(s, _confirm_sair, "abrir")
			var x := _info("close", "Excluir conta", "›")
			DZUI.hit(x, _confirm_excluir, "abrir")
	_y += 10.0

# ---------------- SUPORTE ----------------
## uma mensagem por semana para a equipe do jogo (conta.gd suporte_enviar); a equipe lê no app dela e a resposta chega
## numa cartinha em MENSAGENS, na língua do jogador. Já mandou esta semana: mostra a mensagem e quanto falta
func _suporte() -> void:
	_sup_ed = null
	_head("Fale com a equipe")
	_texto_sup("Dúvida, problema ou sugestão? Escreva para a equipe do DEADZONE. A resposta chega na cartinha de MENSAGENS, no saguão, na sua língua. Você pode mandar uma mensagem por semana.")
	var C := get_tree().root.get_node_or_null("Conta")
	if C == null or not C.registrado():
		_info("alert", "Entre na sua conta para falar com a equipe.", "")
		return
	var falta: int = C.suporte_espera()
	if falta > 0:
		var r := _info("clock", "Próxima mensagem em", _dias_txt(falta))
		_destaque(r)
		var ult := String(C.dados.get("suporte_txt", ""))
		if ult != "":
			_y += 6.0
			var cx := _panel(body, Vector2(0, _y), Vector2(body.size.x, 10), Color(0, 0, 0, 0.35), LINE)
			var t0 := DZUI.label(cx, "SUA MENSAGEM", Vector2(18, 12), 15, Color(0.75, 0.78, 0.82), false, true)
			t0.size.x = cx.size.x - 36
			var m := Label.new()
			m.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			m.text = ult
			m.position = Vector2(18, 40)
			m.add_theme_font_override("font", Game.font_body)
			m.add_theme_font_size_override("font_size", 19)
			m.add_theme_color_override("font_color", Color(0.9, 0.91, 0.93))
			m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			m.custom_minimum_size = Vector2(cx.size.x - 36, 0)
			m.size = Vector2(cx.size.x - 36, 0)
			m.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cx.add_child(m)
			m.size = Vector2(cx.size.x - 36, m.get_minimum_size().y)
			cx.size.y = 40 + m.size.y + 16
			_y += cx.size.y + 8.0
		_texto_sup("A equipe vai ler e responder. A resposta aparece em MENSAGENS.")
		return
	# o campo e o ENVIAR
	var p := _panel(body, Vector2(0, _y), Vector2(body.size.x, 236), INK, LINE)
	var ed := TextEdit.new()
	ed.position = Vector2(14, 14)
	ed.size = Vector2(p.size.x - 28, 150)
	ed.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	ed.placeholder_text = "Escreva aqui a sua mensagem…"
	ed.add_theme_font_override("font", Game.font_body)
	ed.add_theme_font_size_override("font_size", 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.45)
	sb.border_color = Color(1, 1, 1, 0.18)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(12)
	var sf := sb.duplicate() as StyleBoxFlat
	sf.border_color = RED
	sf.set_border_width_all(2)
	ed.add_theme_stylebox_override("normal", sb)
	ed.add_theme_stylebox_override("focus", sf)
	p.add_child(ed)
	_sup_ed = ed
	var max_l: int = C.SUPORTE_MAX
	var cont := DZUI.label(p, "0/%d" % max_l, Vector2(18, 176), 17, Color(0.7, 0.73, 0.78), false, true)
	cont.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var aviso := DZUI.label(p, "", Vector2(110, 176), 17, Color(1, 0.55, 0.5), false, true)
	aviso.size = Vector2(p.size.x - 110 - 250, 26)
	ed.text_changed.connect(func():
		if ed.text.length() > max_l:
			var col := ed.get_caret_column()
			var lin := ed.get_caret_line()
			ed.text = ed.text.left(max_l)
			ed.set_caret_line(mini(lin, ed.get_line_count() - 1))
			ed.set_caret_column(col)
		cont.text = "%d/%d" % [ed.text.length(), max_l])
	var bt := _panel(p, Vector2(p.size.x - 236, 172), Vector2(222, 54), RED, Color(1, 0.6, 0.55))
	DZUI.icon(bt, "send", Vector2(22, 11), 32)
	var bl := DZUI.label(bt, "ENVIAR", Vector2(64, 8), 28, Color.WHITE, true)
	bl.size = Vector2(150, 38)
	DZUI.cabe(bl, 150)
	DZUI.hit(bt, func(): _enviar_sup(ed, aviso), "confirmar")
	_y += p.size.y + 8.0

func _enviar_sup(ed: TextEdit, aviso: Label) -> void:
	if _sup_indo:
		return
	var C := get_tree().root.get_node_or_null("Conta")
	if C == null:
		return
	if ed.text.strip_edges().length() < 5:
		aviso.text = Game.t("Escreva a sua mensagem.")
		return
	DisplayServer.virtual_keyboard_hide()
	_sup_indo = true
	ed.editable = false
	aviso.add_theme_color_override("font_color", Color(0.85, 0.86, 0.9))
	aviso.text = Game.t("Enviando…")
	var e: String = await C.suporte_enviar(ed.text, "pergunta")
	_sup_indo = false
	if not is_inside_tree():
		return
	if e == "":
		_toast_msg("MENSAGEM ENVIADA")
		if sec == "suporte":
			show_section("suporte")
		return
	if is_instance_valid(ed):
		ed.editable = true
	if is_instance_valid(aviso):
		aviso.add_theme_color_override("font_color", Color(1, 0.55, 0.5))
		aviso.text = Game.t(e)
	if e == "Você já mandou uma mensagem esta semana." and sec == "suporte":
		show_section("suporte")

## parágrafo de explicação (quebra linhas na largura da seção)
func _texto_sup(t: String) -> void:
	var l := DZUI.label(body, t, Vector2(4, _y), 19, Color(0.8, 0.83, 0.88))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(body.size.x - 8, 0)
	l.size = Vector2(body.size.x - 8, 0)
	l.size = Vector2(body.size.x - 8, l.get_minimum_size().y)
	_y += l.size.y + 14.0

## "6 dias", "1 dia", "5 h" (o que falta para poder mandar de novo)
func _dias_txt(s: int) -> String:
	var d := s / 86400
	if d >= 2:
		return Game.t("%d dias") % d
	if d == 1:
		return Game.t("1 dia")
	return Game.t("%d h") % maxi(1, ceili(s / 3600.0))

## aviso grande no meio da tela por um instante (o mesmo do EM BREVE)
func _toast_msg(t: String) -> void:
	var l: Label = null
	for c in _toast.get_children():
		if c is Label:
			l = c
	if l:
		l.text = t
		l.add_theme_font_size_override("font_size", 40)
		l.position.y = 24
		DZUI.cabe(l, 400)
	_toast.move_to_front()
	if _tw:
		_tw.kill()
	_toast.modulate.a = 1.0
	_tw = create_tween()
	_tw.tween_interval(1.3)
	_tw.tween_property(_toast, "modulate:a", 0.0, 0.4)

## tela de login por cima das Configurações (login vencido, ou computador sem conta); pronta: saguão de novo
func _abrir_login() -> void:
	var C := get_tree().root.get_node_or_null("Conta")
	if C == null or C.estado != "" or is_instance_valid(_login):
		return
	var cl := CanvasLayer.new()
	cl.layer = 30
	add_child(cl)
	_login = load("res://scripts/tela_login.gd").new()
	_login.pode_fechar = true
	cl.add_child(_login)
	_login.pronto.connect(func(): Game.go_lobby())
	_login.fechou.connect(func():
		cl.queue_free()
		_conta_mudou())

func _conta_mudou() -> void:
	if sec == "conta":
		show_section("conta")

func _confirm_sair() -> void:
	var C := get_tree().root.get_node_or_null("Conta")
	C.perguntar("SAIR DA CONTA?", "Seu progresso continua salvo na conta. O jogo volta para a tela de entrada: para ter tudo de volta, é só tocar em ENTRAR com a mesma conta Google.",
		"SAIR", "CANCELAR", func(ok: bool):
			if ok:
				C.sair())

func _confirm_excluir() -> void:
	var C := get_tree().root.get_node_or_null("Conta")
	C.perguntar("EXCLUIR CONTA?", "Apaga a conta, o seu nome e todo o progresso salvo na nuvem (nível, moedas, roupas e armas). Não dá para desfazer. O jogo volta para a tela de entrada.",
		"EXCLUIR", "CANCELAR", func(ok: bool):
			if ok:
				C.excluir())

func _open_hud_editor() -> void:
	add_child(load("res://scripts/hud_editor.gd").new())

## Termos de uso / Política de privacidade: a tela só é carregada agora (não ocupa a memória do jogo antes) e sai
## da memória quando fecha
func _abrir_doc(k: String) -> void:
	var t: CanvasLayer = load("res://scripts/tela_docs.gd").new()
	t.set("qual", k)
	add_child(t)

## Restaurar: a parte aberta volta ao padrão do jogo (pergunta antes)
func _reset() -> void:
	var b := _panel(body, Vector2(0, _y + 14), Vector2(280, 62), Color(0.04, 0.04, 0.05, 0.95), RED)
	DZUI.icon(b, "restore", Vector2(22, 15), 32)
	DZUI.label(b, "Restaurar", Vector2(78, 10), 30, Color.WHITE, true)
	DZUI.hit(b, _confirm_restore, "abrir")

func _part() -> String:
	return sec + str(sub) if sec == "controles" else sec

func _part_name() -> String:
	if sec == "controles":
		return "Controles · " + ("Básico" if sub == 0 else "Avançado")
	for e in SECTIONS:
		if e[0] == sec:
			return String(e[1])
	return sec

func _val_txt(k: String, v) -> String:
	var n = NAMES.get(k, [k, null])
	if n[1] is Array:
		return String(n[1][clampi(int(v), 0, (n[1] as Array).size() - 1)])
	if k == "fps60":
		return "60 FPS" if v else "30 FPS"
	if k == "fps_max":
		return "Automática" if int(v) <= 0 else Game.t("%d FPS") % int(v)
	if k in ["show_fps", "auto_pick_on", "auto_gear", "graf_auto"]:
		return "Ligado" if v else "Desligado"
	if k == "ver_equip":
		return "Mostrar" if v else "Não mostrar"
	if k == "auto_pick":
		return "Padrão do jogo"
	if k == "quality":
		return "Automática"
	return str(v)

## mensagem de confirmação: aviso, o que muda e os botões Cancelar / Continuar
func _confirm_restore() -> void:
	var D: Dictionary = DEFAULTS.get(_part(), {})
	if D.is_empty():
		return
	var vs := root.get_viewport_rect().size
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.0)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var rows: Array = []
	for k in D:
		if NAMES.has(k) and (k != "interact_mode"):
			rows.append(k)
	var W := 700.0
	var H := 300.0 + rows.size() * 34.0
	var box := Panel.new()
	box.size = Vector2(W, H)
	box.position = (vs - box.size) * 0.5
	box.pivot_offset = box.size * 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.065, 0.08, 0.98)
	sb.border_color = RED
	sb.set_border_width_all(2)
	sb.border_width_top = 6
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(RED.r, RED.g, RED.b, 0.35)
	sb.shadow_size = 24
	box.add_theme_stylebox_override("panel", sb)
	dim.add_child(box)
	# faixa diagonal decorativa no canto
	var stripe := Polygon2D.new()
	stripe.polygon = PackedVector2Array([Vector2(W - 150, 6), Vector2(W - 110, 6), Vector2(W - 170, 60), Vector2(W - 210, 60)])
	stripe.color = Color(RED.r, RED.g, RED.b, 0.25)
	box.add_child(stripe)
	var ic := Panel.new()
	ic.position = Vector2(26, 26)
	ic.size = Vector2(64, 64)
	var isb := StyleBoxFlat.new()
	isb.bg_color = Color(RED.r, RED.g, RED.b, 0.18)
	isb.border_color = RED
	isb.set_border_width_all(2)
	isb.set_corner_radius_all(32)
	ic.add_theme_stylebox_override("panel", isb)
	box.add_child(ic)
	DZUI.icon(ic, "alert", Vector2(14, 12), 36, Color(1, 0.82, 0.3))
	DZUI.label(box, "RESTAURAR PADRÃO?", Vector2(108, 22), 40, Color.WHITE, true)
	var sub_l := DZUI.label(box, "Configurações: " + _part_name(), Vector2(110, 76), 20, Color(1, 0.55, 0.5))
	sub_l.add_theme_font_override("font", font_b)
	var warn := Label.new()
	warn.text = "Tudo o que você ajustou nesta parte volta para o padrão do jogo. Suas escolhas atuais serão perdidas e não dá para desfazer."
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.position = Vector2(28, 118)
	warn.size = Vector2(W - 56, 70)
	warn.add_theme_font_size_override("font_size", 19)
	warn.add_theme_color_override("font_color", Color(0.86, 0.88, 0.9))
	box.add_child(warn)
	var head := DZUI.label(box, "VOLTA PARA:", Vector2(28, 186), 20, Color(1, 0.82, 0.3), true)
	head.size = Vector2(300, 28)
	var y := 216.0
	for k in rows:
		var rl := DZUI.label(box, String(NAMES[k][0]), Vector2(44, y), 19, Color(0.75, 0.78, 0.82))
		rl.add_theme_font_override("font", font_b)
		var vl := DZUI.label(box, "→  " + _val_txt(k, D[k]), Vector2(W - 290, y), 19, Color.WHITE)
		vl.add_theme_font_override("font", font_b)
		var dot := ColorRect.new()
		dot.color = RED
		dot.position = Vector2(30, y + 11)
		dot.size = Vector2(6, 6)
		box.add_child(dot)
		y += 34.0
	var close := func():
		var tw := create_tween()
		tw.tween_property(dim, "color:a", 0.0, 0.15)
		tw.parallel().tween_property(box, "scale", Vector2(0.92, 0.92), 0.15)
		tw.tween_callback(dim.queue_free)
	var bc := _panel(box, Vector2(W - 412, H - 78), Vector2(186, 56), Color(0.03, 0.035, 0.045, 0.95), Color(1, 1, 1, 0.25))
	var lc := DZUI.label(bc, "CANCELAR", Vector2(0, 8), 28, Color(0.85, 0.87, 0.9), true)
	lc.size = Vector2(186, 40)
	lc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(bc, close, "fechar")
	var bk := _panel(box, Vector2(W - 212, H - 78), Vector2(186, 56), RED, Color(1, 0.6, 0.55))
	var lk := DZUI.label(bk, "CONTINUAR", Vector2(0, 8), 28, Color.WHITE, true)
	lk.size = Vector2(186, 40)
	lk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(bk, func():
		_apply_defaults(D)
		close.call(), "confirmar")
	# entra suave
	box.scale = Vector2(0.9, 0.9)
	box.modulate.a = 0.0
	var tw2 := create_tween()
	tw2.tween_property(dim, "color:a", 0.62, 0.18)
	tw2.parallel().tween_property(box, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.parallel().tween_property(box, "modulate:a", 1.0, 0.18)

## editor da coleta automática: cada item real do jogo com − quantidade +, em grupos; SALVAR grava,
## CANCELAR descarta o que foi mexido
func _open_autopick() -> void:
	var A = load("res://scripts/autopick.gd")
	var work: Dictionary = A.limits()
	var vs := root.get_viewport_rect().size
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.66)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var W := minf(900.0, vs.x - 80.0)
	var H := vs.y - 60.0
	var box := Panel.new()
	box.size = Vector2(W, H)
	box.position = (vs - box.size) * 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.065, 0.08, 0.99)
	sb.border_color = RED
	sb.set_border_width_all(2)
	sb.border_width_top = 6
	sb.set_corner_radius_all(8)
	box.add_theme_stylebox_override("panel", sb)
	dim.add_child(box)
	DZUI.label(box, "COLETA AUTOMÁTICA", Vector2(28, 16), 38, Color.WHITE, true)
	var hint := DZUI.label(box, "Quanto de cada item pegar sozinho (0 = não pegar). Respeita o espaço da mochila.", Vector2(30, 70), 18, Color(0.78, 0.8, 0.84))
	hint.add_theme_font_override("font", font_b)
	var sc := ScrollContainer.new()
	sc.position = Vector2(20, 104)
	sc.size = Vector2(W - 40, H - 104 - 90)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sc)
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(W - 60, 0)
	list.add_theme_constant_override("separation", 6)
	sc.add_child(list)
	for g in A.GROUPS:
		var gh := Label.new()
		gh.text = String(g[0]).to_upper()
		gh.add_theme_font_override("font", Game.font_title)
		gh.add_theme_font_size_override("font_size", 24)
		gh.add_theme_color_override("font_color", Color(1, 0.55, 0.5))
		list.add_child(gh)
		for e in g[1]:
			var key: String = e[0]
			var step: int = e[1]
			var mx: int = e[2]
			var row := Panel.new()
			row.custom_minimum_size = Vector2(W - 60, 58)
			var rsb := StyleBoxFlat.new()
			rsb.bg_color = INK
			rsb.border_color = LINE
			rsb.set_border_width_all(1)
			rsb.set_corner_radius_all(4)
			row.add_theme_stylebox_override("panel", rsb)
			list.add_child(row)
			var ic := TextureRect.new()
			var ip := "res://assets/icons/loot/%s.png" % key.replace(":", "_")
			ic.texture = load(ip) if ResourceLoader.exists(ip) else null
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.position = Vector2(10, 5)
			ic.size = Vector2(60, 48)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(ic)
			var nl := Label.new()
			nl.text = A.name_of(key)
			nl.position = Vector2(82, 14)
			nl.add_theme_font_override("font", font_b)
			nl.add_theme_font_size_override("font_size", 21)
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(nl)
			var val := Label.new()
			val.add_theme_font_override("font", Game.font_title)
			val.add_theme_font_size_override("font_size", 28)
			val.add_theme_color_override("font_color", CYAN)
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			val.position = Vector2(W - 60 - 190, 10)
			val.size = Vector2(90, 38)
			val.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(val)
			var show := func():
				var v: int = int(work[key])
				val.text = "não" if v <= 0 else str(v)
			show.call()
			for d in [[-1, W - 60 - 250, "−"], [1, W - 60 - 96, "+"]]:
				var b := Panel.new()
				b.position = Vector2(d[1], 7)
				b.size = Vector2(56, 44)
				var bsb := StyleBoxFlat.new()
				bsb.bg_color = RED if d[0] > 0 else Color(0.03, 0.035, 0.045)
				bsb.border_color = Color(1, 1, 1, 0.2)
				bsb.set_border_width_all(1)
				bsb.set_corner_radius_all(4)
				b.add_theme_stylebox_override("panel", bsb)
				row.add_child(b)
				var bl := Label.new()
				bl.text = d[2]
				bl.size = b.size
				bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				bl.add_theme_font_size_override("font_size", 30)
				bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(bl)
				var sign: int = d[0]
				DZUI.hit(b, func():
					work[key] = clampi(int(work[key]) + sign * step, 0, mx)
					show.call())
	_pass_drag(list)
	var bc := _panel(box, Vector2(W - 432, H - 74), Vector2(196, 56), Color(0.03, 0.035, 0.045, 0.95), Color(1, 1, 1, 0.25))
	var lc := DZUI.label(bc, "CANCELAR", Vector2(0, 8), 28, Color(0.85, 0.87, 0.9), true)
	lc.size = Vector2(196, 40)
	lc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(bc, func(): dim.queue_free(), "fechar")
	var bk := _panel(box, Vector2(W - 222, H - 74), Vector2(196, 56), RED, Color(1, 0.6, 0.55))
	var lk := DZUI.label(bk, "SALVAR", Vector2(0, 8), 28, Color.WHITE, true)
	lk.size = Vector2(196, 40)
	lk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(bk, func():
		Game.settings["auto_pick"] = work.duplicate()
		Game.save()
		dim.queue_free(), "confirmar")
	set_meta("ap_work", work)        # (teste)

func _apply_defaults(D: Dictionary) -> void:
	for k in D:
		Game.settings[k] = D[k].duplicate() if D[k] is Dictionary else D[k]
	if D.has("fps_max"):
		Game.settings["fps60"] = true
		Game.settings.erase("fps_auto")      # Automática de novo: a próxima partida começa em 60
		Game.fps_auto_30 = false
	Game.apply_fps()
	if D.has("quality"):
		GRAF.mudou()                         # qualidade padrão: a imagem volta na hora
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(Game.settings.get("master", 100)) / 100.0)))
	if Game.music:
		Game.music.apply_volume()
	Game.save()
	show_section(sec)

func _put(k: String, v) -> void:
	Game.settings[k] = v
	Game.save()

const GRAF = preload("res://scripts/graficos.gd")
var _graf_desc: Label

## qualidade gráfica escolhida: guarda, muda a imagem na hora (graficos.gd) e troca a explicação embaixo
func _qualidade(i: int) -> void:
	_put("quality", i)
	GRAF.mudou()
	if is_instance_valid(_graf_desc):
		_graf_desc.remove_theme_font_size_override("font_size")
		_graf_desc.text = String(GRAF.de(GRAF.DESCRICAO, i))
		DZUI.cabe_bloco(_graf_desc, _graf_desc.size.y)

## texto pequeno de explicação embaixo de uma linha (até 2 linhas)
func _nota(txt: String) -> Label:
	var l := Label.new()
	l.text = ""
	l.add_theme_font_override("font", font_b)
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(0.72, 0.76, 0.8))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(22, _y - 4)
	l.size = Vector2(body.size.x - 44, 48)
	body.add_child(l)
	l.text = txt
	DZUI.cabe_bloco(l, l.size.y)
	_y += 50.0
	return l

func _soon() -> void:
	for c in _toast.get_children():
		if c is Label:                   # o aviso pode ter mostrado outra coisa (MENSAGEM ENVIADA)
			c.text = "EM BREVE"
			c.add_theme_font_size_override("font_size", 60)
			c.position.y = 14
	if _tw:
		_tw.kill()
	_toast.modulate.a = 1.0
	_tw = create_tween()
	_tw.tween_interval(1.0)
	_tw.tween_property(_toast, "modulate:a", 0.0, 0.4)

func _panel(parent: Control, pos: Vector2, size: Vector2, bg: Color, border: Color) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1 if border.a < 0.3 else 2)
	sb.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p
