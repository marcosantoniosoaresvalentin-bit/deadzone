## LOBBY — igual ao jogo atual: cenário noturno 3D (exportado do jogo), seu personagem no palco,
## logo DEADZONE, cartão do jogador, menu (Conquistas, Ranking, Missões, Loja, Treino), cartão do mapa/modo,
## botões do canto (mochila, presente, amigos, mensagens, configurações), banner, Passe de Batalha e INICIAR.
extends Node3D

var ui: Control
var map_name: Label
var map_mode: Label
var map_img: TextureRect
var promo_t: Label
var promo_dots: Array = []
var promo_i := 0
const PROMOS := [["PASSE DE", "BATALHA"], ["NOVAS", "SKINS!"], ["JOGUE", "AGORA!"]]

func _ready() -> void:
	_scene3d()
	_ui()
	_refresh()
	var t := Timer.new()
	t.wait_time = 4.0
	t.autostart = true
	t.timeout.connect(_next_promo)
	add_child(t)

# ---------------- cenário 3D ----------------
## O fundo (cidade à noite, buggy, helicóptero e o palco) é a imagem do lobby do jogo, com a mesma câmera;
## o personagem é 3D de verdade, animado, em cima do palco.
func _scene3d() -> void:
	var bgl := CanvasLayer.new()
	bgl.layer = -1
	add_child(bgl)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/lobby_bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bgl.add_child(bg)
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -1
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.7, 0.85)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.93, 0.82)
	key.light_energy = 1.0
	add_child(key)
	key.look_at_from_position(Vector3(9, 6, 10), Vector3(6, 1, 6))
	var rim := OmniLight3D.new()
	rim.light_color = Color(0.18, 0.9, 0.85)
	rim.light_energy = 1.2
	rim.omni_range = 6.0
	rim.position = Vector3(6, 0.4, 7.2)
	add_child(rim)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.position = Vector3(6, 1.25, 9.5)
	cam.quaternion = Quaternion(-0.03564617910285057, 0, 0, 0.9993644730104065)
	cam.fov = 65.0
	add_child(cam)
	cam.make_current()
	var ch := DZChar.make()
	add_child(ch)
	ch.position = Vector3(6, 0.02, 6)
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	if ap and ap.has_animation("Idle"):
		ap.play("Idle")

# ---------------- interface ----------------
func _place(c: Control, corner: int, pos: Vector2, size: Vector2) -> void:
	# corner: 0 topo-esq · 1 topo-dir · 2 baixo-esq · 3 baixo-dir
	var right := corner == 1 or corner == 3
	var bottom := corner == 2 or corner == 3
	c.anchor_left = 1.0 if right else 0.0
	c.anchor_right = c.anchor_left
	c.anchor_top = 1.0 if bottom else 0.0
	c.anchor_bottom = c.anchor_top
	c.offset_left = pos.x
	c.offset_top = pos.y
	c.offset_right = pos.x + size.x
	c.offset_bottom = pos.y + size.y

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	# logo
	DZUI.icon(ui, "crown", Vector2(54, 4), 44)
	var lgb := HBoxContainer.new()
	lgb.position = Vector2(34, 24)
	lgb.add_theme_constant_override("separation", 2)
	lgb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(lgb)
	for part in [["DEAD", Color.WHITE], ["ZONE", Color("1fd6e6")]]:
		var lg := DZUI.label(lgb, part[0], Vector2.ZERO, 86, part[1], true)
		lg.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		lg.add_theme_constant_override("shadow_offset_y", 4)
	# cartão do jogador
	var prof := DZUI.panel(ui, Vector2(46, 150), Vector2(252, 62))
	var hx := DZUI.panel(prof, Vector2(14, 13), Vector2(36, 36), Color("8a5a2b"), 18, Color("c58a4a"))
	DZUI.label(hx, "B", Vector2(11, 4), 20, Color.WHITE, false, true)
	var pn := DZUI.label(prof, "", Vector2(62, 8), 19, Color.WHITE, false, true)
	pn.name = "pn"
	var pid := DZUI.label(prof, "", Vector2(62, 34), 15, Color(0.75, 0.8, 0.85))
	pid.name = "pid"
	DZUI.hit(prof, func(): DisplayServer.clipboard_set(Game.profile.id))
	# menu da esquerda
	var items := [["trophy", "CONQUISTAS", _achievements], ["chart", "RANKING", _ranking], ["check", "MISSÕES", _missions], ["shop", "LOJA", _shop], ["target", "TREINO", _training]]
	for i in items.size():
		var it: Array = items[i]
		var b := DZUI.panel(ui, Vector2(20, 236 + i * 52), Vector2(162, 44), Color(0.05, 0.09, 0.13, 0.7), 22)
		DZUI.icon(b, it[0], Vector2(12, 8), 28)
		DZUI.label(b, it[1], Vector2(50, 6), 22, Color.WHITE, true)
		DZUI.hit(b, it[2])
	# cartão do mapa / modo (canto de baixo à esquerda)
	var mc := DZUI.panel(ui, Vector2.ZERO, Vector2.ZERO)
	_place(mc, 2, Vector2(22, -150), Vector2(378, 112))
	map_img = TextureRect.new()
	map_img.position = Vector2(4, 4)
	map_img.size = Vector2(104, 104)
	map_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	map_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_child(map_img)
	map_name = DZUI.label(mc, "", Vector2(122, 22), 26, Color.WHITE, false, true)
	map_mode = DZUI.label(mc, "", Vector2(122, 62), 16, Color(0.8, 0.85, 0.9))
	DZUI.label(mc, "›", Vector2(350, 30), 40, Color.WHITE)
	DZUI.hit(mc, _mode_select)
	# INICIAR (canto de baixo à direita)
	var go := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ffc21a")
	sb.skew = Vector2(0.18, 0)
	sb.set_corner_radius_all(4)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 10
	go.add_theme_stylebox_override("panel", sb)
	ui.add_child(go)
	_place(go, 3, Vector2(-320, -132), Vector2(290, 96))
	DZUI.label(go, "Iniciar ▶", Vector2(48, 4), 60, Color("1a1405"), true)
	DZUI.hit(go, _start)
	# botões do canto de cima
	var tops := [["bag", _inventory], ["gift", _gift], ["friends", _friends], ["mail", _mail], ["gear", _settings]]
	for i in tops.size():
		var tb := DZUI.panel(ui, Vector2.ZERO, Vector2.ZERO, Color(0.05, 0.09, 0.13, 0.72), 8)
		_place(tb, 1, Vector2(-362 + i * 70, 14), Vector2(60, 50))
		DZUI.icon(tb, tops[i][0], Vector2(15, 10), 30)
		DZUI.hit(tb, tops[i][1])
		if tops[i][0] == "gift":
			var bd := DZUI.panel(tb, Vector2(44, -8), Vector2(22, 22), Color("e53935"), 11, Color(0, 0, 0, 0))
			bd.name = "badge"
			DZUI.label(bd, "1", Vector2(7, 0), 14, Color.WHITE, false, true)
	# banner
	var pr := DZUI.panel(ui, Vector2.ZERO, Vector2.ZERO, Color(0.08, 0.12, 0.16, 0.85), 8)
	_place(pr, 1, Vector2(-272, 80), Vector2(250, 142))
	DZUI.icon(pr, "helmet", Vector2(8, 34), 84)
	promo_t = DZUI.label(pr, "", Vector2(70, 18), 36, Color.WHITE, true)
	promo_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	promo_t.size = Vector2(166, 90)
	for i in 3:
		var dt := DZUI.panel(pr, Vector2(104 + i * 20, 120), Vector2(10, 10), Color(1, 1, 1, 0.35), 5, Color(0, 0, 0, 0))
		promo_dots.append(dt)
	DZUI.hit(pr, _pass)
	# passe de batalha
	var bp := DZUI.panel(ui, Vector2.ZERO, Vector2.ZERO)
	_place(bp, 1, Vector2(-296, 290), Vector2(274, 94))
	DZUI.panel(bp, Vector2(14, 28), Vector2(38, 38), Color("f0a91c"), 8, Color(0, 0, 0, 0))
	DZUI.label(bp, "PASSE DE BATALHA", Vector2(66, 18), 15, Color.WHITE, false, true)
	var bl := DZUI.label(bp, "", Vector2(66, 40), 18, DZUI.YEL, false, true)
	bl.name = "bl"
	var bar := DZUI.panel(bp, Vector2(66, 68), Vector2(146, 8), Color(1, 1, 1, 0.15), 4, Color(0, 0, 0, 0))
	var bfill := DZUI.panel(bar, Vector2.ZERO, Vector2(0, 8), DZUI.YEL, 4, Color(0, 0, 0, 0))
	set_meta("bfill", bfill)
	var bx := DZUI.label(bp, "", Vector2(214, 38), 17, Color.WHITE)
	bx.name = "bx"
	DZUI.panel(bp, Vector2(252, 8), Vector2(12, 12), Color("e53935"), 6, Color(0, 0, 0, 0))
	DZUI.hit(bp, _pass)
	set_meta("bp", bp)
	set_meta("prof", prof)
	_next_promo()

func _refresh() -> void:
	var prof: Panel = get_meta("prof")
	(prof.get_node("pn") as Label).text = "%s - Nv. %d" % [Game.profile.name, Game.profile.level]
	(prof.get_node("pid") as Label).text = "ID: %s ⧉" % Game.profile.id
	map_name.text = Game.sel.map
	map_mode.text = Game.mode_line()
	var img := {"br": "load2", "sq": "tdm", "du": "duel", "tr": "train2"}
	map_img.texture = load("res://assets/ui/" + str(img.get(Game.sel.tab, "load2")) + ".jpg")
	var bp: Panel = get_meta("bp")
	(bp.get_node("bl") as Label).text = "Nível %d" % Game.profile.pass_level
	(bp.get_node("bx") as Label).text = "%d/120" % Game.profile.pass_xp
	(get_meta("bfill") as Panel).size.x = 146.0 * clampf(float(Game.profile.pass_xp) / 120.0, 0, 1)

func _next_promo() -> void:
	promo_i = (promo_i + 1) % PROMOS.size()
	promo_t.text = PROMOS[promo_i][0] + "\n" + PROMOS[promo_i][1]
	for i in promo_dots.size():
		var sb: StyleBoxFlat = (promo_dots[i] as Panel).get_theme_stylebox("panel")
		sb.bg_color = DZUI.YEL if i == promo_i else Color(1, 1, 1, 0.35)

# ---------------- ações ----------------
func _start() -> void:
	Game.save()
	Game.go_match()

func _training() -> void:
	Game.sel.tab = "tr"
	Game.sel.map = "Sala de Treino"
	_refresh()
	_start()

func _mode_select() -> void:
	var ms: Node = load("res://scripts/mode_select.gd").new()
	ms.done = func(): _refresh()
	add_child(ms)

func _achievements() -> void:
	var m := DZUI.modal(self, "CONQUISTAS")
	var p: Dictionary = Game.profile
	for a in [["Chegar ao nível 2", p.level, 2], ["Chegar ao nível 5", p.level, 5], ["Chegar ao nível 10", p.level, 10], ["Juntar 500 moedas", p.coins, 500], ["Vencer 1 partida", p.wins, 1], ["Fazer 10 abates", p.kills, 10], ["Jogar 10 partidas", p.matches, 10]]:
		DZUI.row(m.list, a[0], "%d/%d" % [mini(int(a[1]), int(a[2])), int(a[2])], int(a[1]) >= int(a[2]))

func _missions() -> void:
	var m := DZUI.modal(self, "MISSÕES")
	var p: Dictionary = Game.profile
	for a in [["Jogue 1 partida", p.matches, 1], ["Faça 3 abates", p.kills, 3], ["Fique entre os 10 últimos", 0, 1]]:
		DZUI.row(m.list, a[0], "%d/%d" % [mini(int(a[1]), int(a[2])), int(a[2])], int(a[1]) >= int(a[2]))

func _ranking() -> void:
	var m := DZUI.modal(self, "RANKING")
	DZUI.row(m.list, "Sua patente: Bronze", "%d pts" % int(Game.profile.rank_pts))
	DZUI.row(m.list, "Vitórias", str(Game.profile.wins))
	DZUI.row(m.list, "Abates", str(Game.profile.kills))

func _shop() -> void:
	var m := DZUI.modal(self, "LOJA")
	DZUI.row(m.list, "Suas moedas", str(Game.profile.coins))

func _inventory() -> void:
	DZUI.modal(self, "INVENTÁRIO")

func _friends() -> void:
	var m := DZUI.modal(self, "AMIGOS")
	DZUI.row(m.list, "Seu ID", Game.profile.id)

func _mail() -> void:
	DZUI.modal(self, "MENSAGENS")

func _pass() -> void:
	var m := DZUI.modal(self, "PASSE DE BATALHA")
	for i in range(1, 11):
		DZUI.row(m.list, "Nível %d" % i, "Recompensa", Game.profile.pass_level >= i)

func _gift() -> void:
	var today := Time.get_date_string_from_system()
	var m := DZUI.modal(self, "PRESENTE DIÁRIO")
	if Game.profile.gift_day == today:
		DZUI.row(m.list, "Você já resgatou o presente de hoje.", "")
	else:
		Game.profile.gift_day = today
		Game.profile.coins += 20
		Game.save()
		DZUI.row(m.list, "Você ganhou", "+20 moedas", true)
		var b: Node = ui.find_child("badge", true, false)
		if b:
			b.visible = false

func _settings() -> void:
	var m := DZUI.modal(self, "CONFIGURAÇÕES")
	var list: VBoxContainer = m.list
	var q := OptionButton.new()
	for n in ["Gráficos: Baixa", "Gráficos: Média", "Gráficos: Alta"]:
		q.add_item(n)
	q.selected = Game.quality()
	q.item_selected.connect(func(i): Game.settings.quality = i; Game.save())
	list.add_child(q)
	for s in [["sens", "Sensibilidade geral"], ["sens_rd", "Ponto vermelho"], ["sens_2x", "Mira 2x"], ["sens_8x", "Mira AWM (8x)"], ["sens_eye", "Olhadinha"]]:
		var hb := HBoxContainer.new()
		var l := Label.new()
		l.text = s[1]
		l.custom_minimum_size = Vector2(230, 0)
		hb.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0
		sl.max_value = 100
		sl.value = float(Game.settings[s[0]])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key: String = s[0]
		sl.value_changed.connect(func(v): Game.settings[key] = int(v); Game.save())
		hb.add_child(sl)
		list.add_child(hb)
	var fps := CheckButton.new()
	fps.text = "Mostrar FPS"
	fps.button_pressed = Game.settings.show_fps
	fps.toggled.connect(func(v): Game.settings.show_fps = v; Game.save())
	list.add_child(fps)
	var f60 := CheckButton.new()
	f60.text = "60 FPS"
	f60.button_pressed = Game.settings.fps60
	f60.toggled.connect(func(v): Game.settings.fps60 = v; Engine.max_fps = 60 if v else 30; Game.save())
	list.add_child(f60)
