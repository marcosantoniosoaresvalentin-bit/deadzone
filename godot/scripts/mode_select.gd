## Tela de escolha de MODO (igual à do jogo): abas Battle Royale · Contra Squad · Duelo · Treinamento,
## mapas com foto, tamanho da equipe, Ranqueada/Normal (só no Battle Royale), completar equipe e CONFIRMAR.
## O Treinamento tem dois mapas: o Campo de Treino e a Ilha de Passeio (passeio livre com quem estiver nela, chat).
extends CanvasLayer

const Baixar = preload("res://scripts/baixar.gd")
const Nuvem = preload("res://scripts/nuvem.gd")
const RTS = preload("res://scripts/rank_temporada.gd")
const BP = preload("res://scripts/battle_pass.gd")

var done: Callable
var tab := "br"
var team := "squad"
var ranked := true
var fill := true
var map_i := 0               # mapa escolhido dentro da aba
var root: Control
var body: Control

const TABS := [
	["br", "Battle Royale", [["Ilha Zona Morta", "4 km × 4 km", "100 jogadores · cidades, vilas, porto, presídio, hospital e a Ilha Zênite", "map_br"],
		["Deserto Rubro", "2 km × 2 km", "50 jogadores · vila, posto, mina, estação, base militar, cânion e oásis", "map_deserto"]], [["solo", "Solo"], ["duo", "Dupla"], ["trio", "Trio"], ["squad", "Squad"]]],
	["sq", "Contra Squad", [["Arenas da Ilha", "5 cidades", "Vermelho contra amarelo · arena sorteada a cada rodada · loja · quem vencer 5 rodadas leva", "map_sq"]], [["trio", "Trio"], ["squad", "Squad"]]],
	["du", "Duelo", [["Pátio de Containers", "30 m × 70 m", "Mano a mano entre os contêineres", "map_du"]], [["1v1", "1 x 1"], ["2v2", "2 x 2"]]],
	["tr", "Treinamento", [["Campo de Treino", "80 m × 244 m", "Mesas com todas as armas e itens · alvos de 10 a 200 m", "map_tr"],
		["Ilha de Passeio", "160 m × 160 m", "Passeio livre com quem estiver na ilha · chat, bancos, luneta, farol, cachoeira e praia", "map_ilha"]], []],
]

func _ready() -> void:
	layer = 15
	tab = Game.sel.tab
	team = Game.sel.team
	ranked = bool(Game.sel.ranked) and RTS.pode_ranqueada()     # Ranqueada fechada: começa no Normal
	fill = Game.sel.fill
	map_i = _map_index(String(Game.sel.get("map", "")))
	root = ColorRect.new()
	(root as ColorRect).color = Color(0.03, 0.05, 0.07, 0.96)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_paint()

func _paint() -> void:
	for c in root.get_children():
		c.queue_free()
	var vp := get_viewport().get_visible_rect().size
	# topo
	var back := DZUI.panel(root, Vector2(16, 12), Vector2(54, 48), Color(1, 1, 1, 0.08), 6)
	DZUI.icon(back, "back", Vector2(13, 10), 28)
	DZUI.hit(back, func(): queue_free(), "fechar")
	var t1 := DZUI.label(root, "MODO DE", Vector2(84, 12), 34, Color.WHITE, true)
	DZUI.label(root, "JOGO", Vector2(84 + maxf(132.0, DZUI.largura(t1) + 10.0), 12), 34, DZUI.YEL, true)
	# abas
	var x := 320.0
	for t in TABS:
		var b := Button.new()
		b.text = t[1]
		b.position = Vector2(x, 16)
		b.size = Vector2(186, 44)
		b.toggle_mode = true
		b.button_pressed = t[0] == tab
		b.focus_mode = Control.FOCUS_NONE
		var key: String = t[0]
		DZUI.com_som(b, "aba")
		b.pressed.connect(func(): _set_tab(key))
		root.add_child(b)
		DZUI.cabe(b, b.size.x - 8)
		if key in Game.MODOS_EM_BREVE:
			_selo(b, Vector2((b.size.x - 92.0) * 0.5, b.size.y - 8.0), Vector2(92, 18), 11)   # embaixo da aba (em cima fica o FPS)
		x += 194
	var T := _tab()
	# cartão do mapa
	var m: Array = T[2][clampi(map_i, 0, T[2].size() - 1)]
	var card := DZUI.panel(root, Vector2(24, 80), Vector2(vp.x - 330, vp.y - 190), Color(0, 0, 0, 0.4), 10, DZUI.YEL)
	var im := TextureRect.new()
	im.texture = load("res://assets/ui/" + m[3] + ".jpg")
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	im.set_anchors_preset(Control.PRESET_FULL_RECT)
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(im)
	# mapa que não vem no APK e ainda não foi baixado: escurecido com a nuvem no meio (tocar baixa; um mapa por vez)
	var breve := tab in Game.MODOS_EM_BREVE       # modo ainda não lançado: só o cartão, com o selo EM BREVE
	var mid := Baixar.mapa_de(tab, String(m[0])) if tab != "tr" and not breve else ""
	if mid != "":
		Nuvem.cobrir(im, [mid], Callable(), true, 130.0)
	if breve:
		var veu := ColorRect.new()
		veu.color = Color(0, 0, 0, 0.5)
		veu.set_anchors_preset(Control.PRESET_FULL_RECT)
		veu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(veu)
		_selo(card, Vector2(card.size.x * 0.5 - 180, (card.size.y - 92) * 0.5 - 44), Vector2(360, 88), 54)
	# Battle Royale: os mapas em cima da foto (Ilha Zona Morta · Deserto Rubro); tocar troca a foto e o mapa
	if tab == "br" and T[2].size() > 1 and not breve:
		var mx := 14.0
		for i in T[2].size():
			var mb := Button.new()
			mb.text = T[2][i][0]
			mb.toggle_mode = true
			mb.button_pressed = i == map_i
			mb.position = Vector2(mx, 14)
			mb.size = Vector2(236, 46)
			mb.focus_mode = Control.FOCUS_NONE
			var v: int = i
			DZUI.com_som(mb, "aba")
			mb.pressed.connect(func(): map_i = v; _paint())
			card.add_child(mb)
			DZUI.cabe(mb, mb.size.x - 10)
			mx += 244
	var cap := DZUI.panel(card, Vector2(0, card.size.y - 92), Vector2(card.size.x, 92), Color(0, 0, 0, 0.62), 0, Color(0, 0, 0, 0))
	DZUI.label(cap, m[0], Vector2(18, 6), 32, Color.WHITE, true)
	DZUI.label(cap, m[1] + " · " + m[2], Vector2(20, 56), 16, Color(0.85, 0.9, 0.95))
	# lateral: Ranqueada / Normal (só Battle Royale)
	var side := DZUI.panel(root, Vector2(vp.x - 290, 80), Vector2(266, vp.y - 190), Color(0.06, 0.09, 0.12, 0.9), 10)
	if tab == "br":
		# Ranqueada: na 1ª temporada do jogador só abre no nível do Passe (rank_temporada.gd); fechada fica com cadeado
		var pode := RTS.pode_ranqueada()
		if not pode:
			ranked = false
		DZUI.label(side, "TIPO DE PARTIDA", Vector2(18, 14), 18, Color(0.8, 0.85, 0.9), false, true)
		for i in 2:
			var rb := Button.new()
			rb.text = ["Ranqueada", "Normal"][i]
			rb.toggle_mode = true
			rb.button_pressed = ranked == (i == 0)
			rb.position = Vector2(16, 48 + i * 58)
			rb.size = Vector2(234, 50)
			rb.focus_mode = Control.FOCUS_NONE
			var v := i == 0
			DZUI.com_som(rb, "toque")
			rb.pressed.connect(func(): ranked = v; _paint())
			side.add_child(rb)
			if i == 0 and not pode:
				rb.disabled = true
				DZUI.icon(rb, "lock", Vector2(14, 12), 26, Color(1, 1, 1, 0.75))
		if pode:
			DZUI.cabe(DZUI.label(side, "Ranqueada vale pontos de patente.\nNormal não mexe na patente.", Vector2(18, 170), 14, Color(0.7, 0.75, 0.8)), 236)
		else:
			_cadeado(side)
	elif T[2].size() > 1:
		# mais de um mapa na aba (Treinamento): escolhe aqui
		DZUI.label(side, "MAPA", Vector2(18, 14), 18, Color(0.8, 0.85, 0.9), false, true)
		for i in T[2].size():
			var mb := Button.new()
			mb.text = T[2][i][0]
			mb.toggle_mode = true
			mb.button_pressed = i == map_i
			mb.position = Vector2(16, 48 + i * 58)
			mb.size = Vector2(234, 50)
			mb.focus_mode = Control.FOCUS_NONE
			var v: int = i
			DZUI.com_som(mb, "toque")
			mb.pressed.connect(func(): map_i = v; _paint())
			side.add_child(mb)
	else:
		DZUI.label(side, T[1], Vector2(18, 14), 22, Color.WHITE, true)
	# barra de baixo: equipe, completar, confirmar
	var bar := DZUI.panel(root, Vector2(24, vp.y - 96), Vector2(vp.x - 48, 80), Color(0.06, 0.09, 0.12, 0.92), 10)
	var bx := 16.0
	for o in ([] if breve else T[3]):
		var tb := Button.new()
		tb.text = o[1]
		tb.toggle_mode = true
		tb.button_pressed = team == o[0]
		tb.position = Vector2(bx, 15)
		tb.size = Vector2(112, 50)
		tb.focus_mode = Control.FOCUS_NONE
		var k: String = o[0]
		DZUI.com_som(tb, "toque")
		tb.pressed.connect(func(): team = k; _paint())
		bar.add_child(tb)
		bx += 120
	# Contra Squad sempre completa as duas equipes (3 x 3 no Trio, 4 x 4 no Squad): sem a opção de completar
	if tab != "tr" and tab != "sq" and not breve:
		var fb := CheckButton.new()
		fb.text = "Completar equipe"
		fb.button_pressed = fill
		fb.position = Vector2(bx + 10, 18)
		DZUI.com_som(fb, "toque")
		fb.toggled.connect(func(v): fill = v)
		bar.add_child(fb)
		DZUI.cabe(fb, bar.size.x - 240 - fb.position.x)
	var ok := Button.new()
	ok.text = "CONFIRMAR"
	ok.position = Vector2(bar.size.x - 230, 12)
	ok.size = Vector2(214, 56)
	ok.add_theme_font_override("font", Game.font_title)
	ok.add_theme_font_size_override("font_size", 28)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ffc21a")
	sb.set_corner_radius_all(6)
	ok.add_theme_stylebox_override("normal", sb)
	ok.add_theme_stylebox_override("hover", sb)
	ok.add_theme_stylebox_override("pressed", sb)
	ok.add_theme_color_override("font_color", Color("1a1405"))
	ok.add_theme_color_override("font_hover_color", Color("1a1405"))
	if breve:
		ok.text = "EM BREVE"
		ok.disabled = true
		sb.bg_color = Color(0.3, 0.32, 0.35)
		ok.add_theme_stylebox_override("disabled", sb)
		ok.add_theme_color_override("font_disabled_color", Color(0.86, 0.88, 0.9))
		bar.add_child(ok)
		DZUI.cabe(ok, ok.size.x - 12)
		return
	DZUI.com_som(ok, "confirmar")
	ok.pressed.connect(_confirm)
	bar.add_child(ok)

## Ranqueada fechada: quanto falta (nível do Passe que abre, barra e de onde vem o XP)
func _cadeado(side: Control) -> void:
	var f: Array = RTS.falta_ranq()
	var lv := int(f[0])
	var need := int(f[1])
	var li: Array = BP.level_info()
	var fr := clampf((float(lv - 1) + float(li[1]) / maxf(1.0, float(li[2]))) / float(maxi(1, need - 1)), 0.0, 1.0)
	var c := DZUI.panel(side, Vector2(16, 170), Vector2(234, 214), Color(0, 0, 0, 0.35), 8, Color(DZUI.YEL.r, DZUI.YEL.g, DZUI.YEL.b, 0.55))
	DZUI.icon(c, "lock", Vector2(12, 12), 26, DZUI.YEL)
	DZUI.label(c, "BLOQUEADA", Vector2(46, 13), 18, DZUI.YEL, false, true)
	var t := DZUI.label(c, "", Vector2(12, 48), 14, Color(0.85, 0.88, 0.92))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # (texto depois do tamanho, senão a largura não quebra)
	t.size = Vector2(210, 100)
	t.text = Game.t("Na sua primeira temporada, a Ranqueada abre no nível %d do Passe. O XP do Passe vem das partidas do Clássico.") % need
	DZUI.cabe_bloco(t, 106)
	var bg := DZUI.panel(c, Vector2(12, 160), Vector2(210, 10), Color(1, 1, 1, 0.12), 5, Color(0, 0, 0, 0))
	if fr > 0.0:
		DZUI.panel(bg, Vector2.ZERO, Vector2(maxf(10.0, 210.0 * fr), 10), DZUI.YEL, 5, Color(0, 0, 0, 0))
	DZUI.label(c, Game.t("NÍVEL %d / %d") % [mini(lv, need), need], Vector2(12, 178), 16, Color.WHITE, false, true)

func _tab() -> Array:
	for t in TABS:
		if t[0] == tab:
			return t
	return TABS[0]

## posição do mapa salvo na aba atual (outro mapa ou outra aba: o primeiro)
func _map_index(name: String) -> int:
	var ms: Array = _tab()[2]
	for i in ms.size():
		if String(ms[i][0]) == name:
			return i
	return 0

func _set_tab(k: String) -> void:
	tab = k
	map_i = _map_index(String(Game.sel.get("map", "")))
	var T := _tab()
	var ok := false
	for o in T[3]:
		if o[0] == team:
			ok = true
	if not ok and T[3].size() > 0:
		team = T[3][T[3].size() - 1][0]
	_paint()

## selo amarelo "EM BREVE" (na aba e no meio da foto do modo que ainda não abre)
func _selo(pai: Control, pos: Vector2, tam: Vector2, fs: int) -> void:
	var p := DZUI.panel(pai, pos, tam, DZUI.YEL, 6, Color(0, 0, 0, 0))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := DZUI.label(p, "EM BREVE", Vector2.ZERO, fs, Color("1a1405"), true)
	l.size = tam
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, tam.x - 12)

func _confirm() -> void:
	if tab in Game.MODOS_EM_BREVE:
		return
	Game.sel.tab = tab
	Game.sel.team = team
	Game.sel.ranked = ranked
	if tab != "sq":
		Game.sel.fill = fill                   # no Contra Squad não muda a escolha dos outros modos
	var ms: Array = _tab()[2]
	Game.sel.map = ms[clampi(map_i, 0, ms.size() - 1)][0]
	Game.save()
	if done.is_valid():
		done.call()
	queue_free()
