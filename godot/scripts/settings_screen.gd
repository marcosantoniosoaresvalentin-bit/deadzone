## CONFIGURAÇÕES (tela cheia, por cima do lobby), visual próprio do jogo: fundo grafite com faixas
## vermelhas na diagonal, título no alto, menu de seções na esquerda e as opções no meio.
## Seções: Básico, Modo de Jogo, Controles, Gráficos e Som, Idiomas, Conta e Avisos.
## Cada opção vale na hora e fica salva no perfil (Game.settings / Game.sel). "Redefinir" volta a seção
## para o padrão.
extends CanvasLayer

const RED := Color(0.88, 0.1, 0.12)
const RED_D := Color(0.42, 0.04, 0.06)
const INK := Color(0.07, 0.075, 0.09, 0.92)
const LINE := Color(1, 1, 1, 0.08)
const CYAN := Color(0.25, 0.85, 0.95)
const SECTIONS := [["basico", "Básico", "gear"], ["modo", "Modo de Jogo", "target"], ["controles", "Controles", "aim"],
	["grafico", "Gráficos e Som", "volume"], ["idioma", "Idiomas", "globe"], ["conta", "Conta e Avisos", "doc"]]
const DEFAULTS := {
	"basico": {"fire_aux": 0, "fire_mode": 0, "run_mode": 1, "crouch_mode": 0, "swap_mode": 0, "show_fps": true, "fps60": true, "btn_alpha": 0},
	"controles": {"sens": 70, "sens_rd": 60, "sens_2x": 55, "sens_8x": 40, "sens_eye": 80},
	"grafico": {"quality": -1, "music": 70, "master": 100},
}

var root: Control
var body: Control
var sec := "basico"
var sub := 0                 # Básico/Avançado (só na seção Básico)
var _menu_btns := {}
var _toast: Panel
var _tw: Tween
var font_b: FontVariation

func _ready() -> void:
	layer = 26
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
	DZUI.hit(close, func(): queue_free())
	_menu(vs)
	body = Control.new()
	body.position = Vector2(300, 96)
	body.size = Vector2(vs.x - 330, vs.y - 110)
	root.add_child(body)
	_toast = _panel(root, Vector2((vs.x - 420) * 0.5, vs.y * 0.5 - 50), Vector2(420, 100), Color(0.08, 0.02, 0.03, 0.96), RED)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tl := DZUI.label(_toast, "EM BREVE", Vector2(0, 14), 60, Color.WHITE, true)
	tl.size = Vector2(420, 80)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0
	show_section("basico")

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
		DZUI.hit(b, func(): show_section(k))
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
		"basico":
			_subtabs(["Básico", "Avançado"])
			var S: Dictionary = Game.settings
			if sub == 0:
				_head("Configurações Básicas")
				# botão de disparo auxiliar (o pequeno da esquerda): sempre, nunca ou só com a mira aberta
				_choice("fire", "Botão de disparo auxiliar", ["Ativado", "Desativado", "Ativo ao mirar"], clampi(int(S.get("fire_aux", 0)), 0, 2), func(i): _put("fire_aux", i))
				# modo de disparo do botão principal (o auxiliar sempre só atira)
				_choice("aim", "Modo de disparo", ["Apenas atirar", "Focar atirando", "Focar e atirar"], clampi(int(S.get("fire_mode", 0)), 0, 2), func(i): _put("fire_mode", i))
				# corrida: botão separado (Manual), no analógico só arrastando (Automático) ou os dois (Misto)
				_choice("run", "Modo de corrida", ["Manual", "Automático", "Misto"], clampi(int(S.get("run_mode", 1)), 0, 2), func(i): _put("run_mode", i))
				# agachar: tocar liga/desliga, segurar agacha só enquanto segura, misto faz os dois
				_choice("crouch", "Modo de agachamento", ["Tocar", "Segurar", "Misto"], clampi(int(S.get("crouch_mode", 0)), 0, 2), func(i): _put("crouch_mode", i))
				# troca de arma: tocando no ícone (Manual) ou pelo botão que passa para a próxima (Automática)
				_choice("swap", "Modo de troca de arma", ["Manual", "Automática"], clampi(int(S.get("swap_mode", 0)), 0, 1), func(i): _put("swap_mode", i))
			else:
				_head("Configurações Avançadas")
				_choice("fps", "Mostrar FPS", ["Ligado", "Desligado"], 0 if S.get("show_fps", true) else 1, func(i): _put("show_fps", i == 0))
				_choice("fps", "Taxa de quadros", ["30 FPS", "60 FPS"], 1 if S.get("fps60", true) else 0, func(i):
					_put("fps60", i == 1)
					Engine.max_fps = 60 if i == 1 else 30)
				_choice("eye", "Transparência dos botões", ["Nenhuma", "Média", "Alta"], int(S.get("btn_alpha", 0)), func(i): _put("btn_alpha", i))
			_reset()
		"modo":
			_head("Modo de Jogo")
			var teams := ["solo", "duo", "trio", "squad"]
			_choice("team", "Equipe da partida", ["Solo", "Dupla", "Trio", "Squad"], maxi(0, teams.find(String(Game.sel.get("team", "squad")))), func(i): _sel("team", teams[i]))
			_choice("friends", "Completar a equipe com bots", ["Ligado", "Desligado"], 0 if Game.sel.get("fill", true) else 1, func(i): _sel("fill", i == 0))
			_choice("trophy", "Partida ranqueada", ["Ligado", "Desligado"], 0 if Game.sel.get("ranked", true) else 1, func(i): _sel("ranked", i == 0))
		"controles":
			_head("Sensibilidade da câmera")
			for s in [["sens", "Geral (sem mira)"], ["sens_rd", "Mira holográfica"], ["sens_2x", "Luneta 2x e 4x"], ["sens_8x", "Luneta 8x"], ["sens_eye", "Olhadinha"]]:
				_slider("aim", s[1], s[0], Game.settings)
			_reset()
		"grafico":
			_head("Gráficos e Som")
			_choice("map", "Qualidade gráfica", ["Baixa", "Média", "Alta"], Game.quality(), func(i): _put("quality", i))
			_slider("volume", "Volume geral", "master", Game.settings, func(v):
				AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, v / 100.0))))
			_slider("music", "Música", "music", Game.settings, func(_v):
				if Game.music:
					Game.music.apply_volume())
			_reset()
		"idioma":
			_head("Idioma do jogo")
			_choice("globe", "Idioma", ["Português (Brasil)", "English", "Español"], 0, func(i):
				if i != 0:
					_soon()
					show_section("idioma"))
		"conta":
			_head("Conta")
			_info("user", "Nome", String(Game.profile.name))
			var idrow := _info("copy", "ID do jogador (tocar copia)", String(Game.profile.id))
			DZUI.hit(idrow, func(): DisplayServer.clipboard_set(String(Game.profile.id)))
			_info("medal", "Nível", str(int(Game.profile.level)))
			_info("check", "Versão do jogo", "%s (%d)" % [str(Game.version.get("name", "?")), int(Game.version.get("build", 0))])
			_head("Avisos")
			for a in ["Termos de uso", "Política de privacidade", "Fale conosco"]:
				var r := _info("doc", a, "›")
				DZUI.hit(r, _soon)

# ---------------- peças ----------------
## abas de cima (Básico / Avançado), inclinadas; a escolhida fica vermelha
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
			show_section(sec))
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
	p.add_child(l)
	_y += 72.0
	return p

## opções lado a lado (a escolhida fica vermelha e acesa)
func _choice(icon: String, txt: String, opts: Array, cur: int, cb: Callable) -> void:
	var p := _row(icon, txt)
	var w := 190.0 if opts.size() <= 3 else 150.0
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
		btns.append(b)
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

## Redefinir: a seção volta ao padrão
func _reset() -> void:
	var b := _panel(body, Vector2(0, _y + 14), Vector2(280, 62), Color(0.04, 0.04, 0.05, 0.95), RED)
	DZUI.icon(b, "back", Vector2(22, 15), 32)
	DZUI.label(b, "Redefinir", Vector2(78, 10), 30, Color.WHITE, true)
	DZUI.hit(b, func():
		var D: Dictionary = DEFAULTS.get(sec, {})
		for k in D:
			Game.settings[k] = D[k]
		Engine.max_fps = 60 if Game.settings.fps60 else 30
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(Game.settings.get("master", 100)) / 100.0)))
		if Game.music:
			Game.music.apply_volume()
		Game.save()
		show_section(sec))

func _put(k: String, v) -> void:
	Game.settings[k] = v
	Game.save()

func _sel(k: String, v) -> void:
	Game.sel[k] = v
	Game.save()

func _soon() -> void:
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
