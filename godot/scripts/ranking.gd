## RANKING MUNDIAL (tela cheia, por cima do lobby): um só ranking, de todos os jogadores do Deadzone.
##  - em cima: voltar, título, ajuda (regras) e o saldo das duas moedas (moedas DZ e dinheiro) com o "+" da loja;
##  - esquerda: a sua patente (emblema, faixa, pontos até a próxima) e as recompensas da temporada por patente:
##    chegou na patente, resgata (dinheiro e moedas DZ), uma vez por temporada;
##  - direita: a tabela mundial (posição, jogador, patente, pontos) e embaixo a sua linha ("MEU RANKING");
##  - embaixo: Regras, Histórico (as suas últimas partidas e os pontos de cada uma) e Recompensas.
## A tabela vem do servidor online do jogo: cada jogador publica os próprios pontos (social.gd, publish_rank)
## e aqui a tela recebe os de todos. Sem dado pessoal: nome no jogo, foto do jogo, ID do jogo e pontos.
extends CanvasLayer

const MQTT := preload("res://scripts/mqtt.gd")
const PS = preload("res://scripts/profile_screen.gd")
const RT := "dz3d/g1/rank/u/"
const YEL := Color(1.0, 0.79, 0.2)
const RED := Color(0.86, 0.12, 0.12)
const BG0 := Color(0.035, 0.04, 0.05)
const BG1 := Color(0.11, 0.035, 0.045)
const CARD := Color(0.06, 0.065, 0.08, 0.92)
const LINE := Color(1, 1, 1, 0.08)
const GREY := Color(0.66, 0.69, 0.74)
## recompensa de cada patente (dinheiro, moedas DZ) — resgata uma vez por temporada
const REWARDS := [[500, 0], [1500, 10], [4000, 25], [8000, 50], [15000, 100], [30000, 250]]
const MEDAL := [Color(1.0, 0.8, 0.25), Color(0.8, 0.84, 0.9), Color(0.86, 0.52, 0.28)]
const MAX_ROWS := 100

var lobby
var root: Control
var mq
var players := {}            # id -> {n, p, pic}
var _vs := Vector2.ZERO
var _list: VBoxContainer
var _me_bar: Panel
var _rew_box: Control
var _wallet_lbl := {}
var _dirty := true
var _redraw_t := 0.0
var _toast: Panel
var _toast_tw: Tween

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	if lobby:
		lobby.ui.visible = false
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = false
		if lobby.chat:
			lobby.chat.visible = false
	_backdrop()
	_header()
	_left()
	_table()
	_bottom()
	_toast_make()
	# a minha linha vale mesmo sem internet; os outros chegam do servidor
	var me := String(Game.profile.id)
	players[me] = {"n": String(Game.profile.name), "p": int(Game.profile.get("rank_pts", 0)), "pic": int(Game.profile.get("pic", 0))}
	var soc: Node = Game.tree().root.get_node_or_null("Social")
	if soc and soc.has_method("publish_rank"):
		soc.publish_rank()
	mq = MQTT.new()
	mq.on_message = _rx
	mq.on_connected = func(): mq.subscribe(RT + "+")
	add_child(mq)
	mq.start("dzr_" + me + "_" + str(randi() % 100000))
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)

func close() -> void:
	if mq:
		mq.on_connected = Callable()
		mq.on_message = Callable()
		mq.close()
	if lobby:
		lobby.ui.visible = true
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = true
		if lobby.chat:
			lobby.chat.visible = true
		lobby._refresh()
	queue_free()

func _rx(topic: String, d: Dictionary) -> void:
	var id := topic.substr(RT.length())
	if id == String(Game.profile.id) or d.is_empty():
		return
	players[id] = {"n": String(d.get("n", "Jogador")).substr(0, 18), "p": int(d.get("p", 0)), "pic": int(d.get("pic", 0))}
	_dirty = true

func _process(dt: float) -> void:
	_wallet_lbl.dz.text = _fmt(int(Game.profile.get("dz", 0))) + " DZ"
	_wallet_lbl.din.text = _fmt(int(Game.profile.coins))
	_redraw_t -= dt
	if _dirty and _redraw_t <= 0.0:
		_redraw_t = 0.5                      # chegam muitos de uma vez: redesenha no máximo 2x por segundo
		_dirty = false
		_fill()

# ---------------- peças ----------------
static func _fmt(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out

func _box(parent: Control, pos: Vector2, sz: Vector2, col: Color, r := 10, border := Color(0, 0, 0, 0), bw := 0) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(r)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

func _pic(parent: Control, pos: Vector2, s: float, k: int, border: Color) -> void:
	var fr := _box(parent, pos, Vector2(s, s), Color(0, 0, 0, 0.5), 6, border, 2)
	var t := TextureRect.new()
	t.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(k, 0, 7))
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.position = Vector2(3, 3)
	t.size = Vector2(s - 6, s - 6)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.add_child(t)

## fundo só de cores: escuro com vermelho do Deadzone vindo do canto, faixas diagonais e brilho amarelo
func _backdrop() -> void:
	var bg := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, BG1)
	gr.set_color(1, BG0)
	gr.add_point(0.55, Color(0.06, 0.05, 0.06))
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 1)
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(deco)
	deco.draw.connect(func():
		var W := _vs.x
		var H := _vs.y
		# faixas diagonais bem leves
		var x := -H
		while x < W:
			deco.draw_colored_polygon(PackedVector2Array([Vector2(x, H), Vector2(x + 26, H), Vector2(x + 26 + H, 0), Vector2(x + H, 0)]), Color(1, 1, 1, 0.018))
			x += 70.0
		# brilho amarelo atrás da patente e vermelho no canto de baixo
		for i in 8:
			var r := 260.0 - i * 28.0
			deco.draw_circle(Vector2(220, 260), r, Color(1.0, 0.75, 0.2, 0.012 + i * 0.004))
		for i in 6:
			deco.draw_circle(Vector2(W, H), 420.0 - i * 60.0, Color(0.8, 0.08, 0.08, 0.025))
		# linha amarela embaixo do cabeçalho
		deco.draw_rect(Rect2(0, 74, W, 2), Color(1.0, 0.79, 0.2, 0.55))
		deco.draw_rect(Rect2(0, 0, W, 74), Color(0, 0, 0, 0.35)))

func _header() -> void:
	var back := _box(root, Vector2(16, 12), Vector2(54, 50), Color(1, 1, 1, 0.07), 8, Color(1, 1, 1, 0.15), 1)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	DZUI.icon(back, "back", Vector2(12, 9), 30)
	DZUI.hit(back, close)
	_box(root, Vector2(84, 16), Vector2(5, 42), YEL, 2)
	var t := DZUI.label(root, "RANKING", Vector2(100, 6), 44, Color.WHITE, true)
	var tw := t.get_minimum_size().x
	var mund := DZUI.label(root, "MUNDIAL", Vector2(100 + tw + 12, 6), 44, YEL, true)
	var help := _box(root, Vector2(100 + tw + 24 + mund.get_minimum_size().x, 20), Vector2(36, 36), Color(1, 1, 1, 0.1), 18, Color(1, 1, 1, 0.25), 1)
	help.mouse_filter = Control.MOUSE_FILTER_STOP
	var q := DZUI.label(help, "?", Vector2(0, 1), 24, Color.WHITE, true)
	q.size = Vector2(36, 34)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(help, _rules)
	# saldo: moedas DZ e dinheiro (o "+" abre a loja)
	var items := [["res://assets/ui/moeda_dz_loja.png", "dz"], ["res://assets/ui/dinheiro.png", "din"]]
	for i in items.size():
		var e: Array = items[i]
		var p := _box(root, Vector2(_vs.x - 470 + i * 232, 14), Vector2(216, 46), Color(0.03, 0.03, 0.04, 0.8), 23, Color(1, 1, 1, 0.16), 1)
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		var ic := TextureRect.new()
		ic.texture = load(e[0])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(2, 1)
		ic.size = Vector2(44, 44)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(ic)
		_wallet_lbl[e[1]] = DZUI.label(p, "", Vector2(52, 7), 22, Color.WHITE, true)
		var plus := _box(p, Vector2(174, 7), Vector2(32, 32), YEL, 16)
		DZUI.icon(plus, "plus", Vector2(7, 7), 18, Color("1a1405"))
		var tb: String = e[1]
		DZUI.hit(p, func(): _open_shop(tb))

func _open_shop(tab: String) -> void:
	var sh: CanvasLayer = load("res://scripts/shop.gd").new()
	add_child(sh)
	if tab != "dz":
		sh.call_deferred("show_tab", tab)

# ---------------- temporada ----------------
## temporada = mês do calendário (a 1ª é dezembro de 2026)
static func season() -> int:
	var d := Time.get_date_dict_from_system()
	return maxi(1, (int(d.year) - 2026) * 12 + int(d.month) - 11)

static func season_left() -> String:
	var d := Time.get_date_dict_from_system()
	var y := int(d.year)
	var m := int(d.month) + 1
	if m > 12:
		m = 1
		y += 1
	var end := Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": 1, "hour": 0, "minute": 0, "second": 0})
	var s := maxi(0, int(end - Time.get_unix_time_from_system()))
	return "%dd %dh" % [s / 86400, (s % 86400) / 3600]

static func _claimed() -> Array:
	var c = Game.profile.get("rank_claim", {})
	if not (c is Dictionary):
		return []
	var L = c.get(str(season()), [])
	return L if L is Array else []

# ---------------- esquerda: patente e recompensas ----------------
func _left() -> void:
	var W := clampf(_vs.x * 0.3, 330.0, 420.0)
	var pts := int(Game.profile.get("rank_pts", 0))
	var tr: Dictionary = PS.tier(pts)
	var col: Color = tr.col
	var card := _box(root, Vector2(16, 90), Vector2(W, 218), CARD, 12, Color(col.r, col.g, col.b, 0.5), 2)
	PS.emblem(card, Vector2(14, 22), 150, col)
	var nm := DZUI.label(card, PS.tier_text(pts), Vector2(170, 34), 36, col.lightened(0.15), true)
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	nm.add_theme_constant_override("outline_size", 6)
	DZUI.label(card, "PONTOS", Vector2(172, 92), 15, GREY, false, true)
	var nx := int(tr.next)
	var pl := DZUI.label(card, _fmt(pts) + ("" if nx < 0 else "  /  " + _fmt(nx)), Vector2(172, 110), 24, Color.WHITE, true)
	pl.add_theme_color_override("font_color", YEL)
	var bar := _box(card, Vector2(172, 150), Vector2(W - 190, 12), Color(1, 1, 1, 0.1), 6)
	var lo := int(PS.TIERS[int(tr.i)][1])
	var k := 1.0 if nx < 0 else clampf(float(pts - lo) / float(nx - lo), 0.0, 1.0)
	_box(bar, Vector2.ZERO, Vector2(maxf(12.0, (W - 190) * k), 12), YEL, 6)
	if nx >= 0:
		var nt: String = PS.TIERS[int(tr.i) + 1][0]
		DZUI.label(card, "Próxima: %s" % nt, Vector2(172, 170), 15, GREY)
	# temporada
	var se := DZUI.label(card, "TEMPORADA %d" % season(), Vector2(14, 184), 16, YEL, true)
	se.position = Vector2(W - 14 - se.get_minimum_size().x, 186)
	var cl := DZUI.icon(card, "clock", Vector2(14, 188), 18, GREY)
	DZUI.label(card, "Termina em " + season_left(), Vector2(38, 186), 15, GREY)
	cl.position = Vector2(14, 189)
	# recompensas por patente
	_rew_box = _box(root, Vector2(16, 320), Vector2(W, _vs.y - 320 - 74), CARD, 12, LINE, 1)
	_rewards()

func _rewards() -> void:
	for c in _rew_box.get_children():
		c.queue_free()
	var W := _rew_box.size.x
	var H := _rew_box.size.y
	var ttl := DZUI.label(_rew_box, "RECOMPENSAS DA TEMPORADA", Vector2(0, 8), 20, YEL, true)
	ttl.size = Vector2(W, 28)
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pts := int(Game.profile.get("rank_pts", 0))
	var got := _claimed()
	var tw := (W - 16 * 2 - 8 * 2) / 3.0
	var th := (H - 46 - 16 - 8) / 2.0
	for i in PS.TIERS.size():
		var T: Array = PS.TIERS[i]
		var col: Color = T[2]
		var reached := pts >= int(T[1])
		var done := got.has(i)
		var x := 16.0 + float(i % 3) * (tw + 8)
		var y := 42.0 + float(i / 3) * (th + 8)
		var can := reached and not done
		var tile := _box(_rew_box, Vector2(x, y), Vector2(tw, th), Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.85) if reached else Color(1, 1, 1, 0.04), 8,
			YEL if can else Color(col.r, col.g, col.b, 0.35 if reached else 0.12), 2 if can else 1)
		var es := minf(tw * 0.5, th * 0.42)
		var em := PS.emblem(tile, Vector2((tw - es) * 0.5, 2), es, col)
		em.modulate.a = 1.0 if reached else 0.35
		var nl := DZUI.label(tile, String(T[0]).to_upper(), Vector2(0, es), 14, col.lightened(0.2) if reached else Color(1, 1, 1, 0.4), true)
		nl.size = Vector2(tw, 18)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var R: Array = REWARDS[i]
		var rl := DZUI.label(tile, "$ " + _fmt(int(R[0])) + ("  +%d DZ" % int(R[1]) if int(R[1]) > 0 else ""), Vector2(0, es + 18), 13, Color.WHITE if reached else Color(1, 1, 1, 0.45), false, true)
		rl.size = Vector2(tw, 18)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if done:
			var ck := _box(tile, Vector2(tw - 26, 4), Vector2(22, 22), Color(0.2, 0.7, 0.35), 11)
			DZUI.icon(ck, "check", Vector2(3, 3), 16)
		elif not reached:
			DZUI.icon(tile, "lock", Vector2(tw - 24, 5), 18, Color(1, 1, 1, 0.5))
		if can:
			var bt := _box(tile, Vector2(8, th - 30), Vector2(tw - 16, 24), YEL, 5)
			var bl := DZUI.label(bt, "RESGATAR", Vector2(0, 1), 15, Color("1a1405"), true)
			bl.size = Vector2(tw - 16, 22)
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tile.mouse_filter = Control.MOUSE_FILTER_STOP
			var ii := i
			DZUI.hit(tile, func(): claim(ii))

## resgata a recompensa da patente (uma vez por temporada)
func claim(i: int) -> bool:
	var pts := int(Game.profile.get("rank_pts", 0))
	if i < 0 or i >= PS.TIERS.size() or pts < int(PS.TIERS[i][1]) or _claimed().has(i):
		return false
	var c = Game.profile.get("rank_claim", {})
	if not (c is Dictionary):
		c = {}
	var L: Array = _claimed().duplicate()
	L.append(i)
	c = {str(season()): L}                  # só guarda a temporada atual
	Game.profile["rank_claim"] = c
	var R: Array = REWARDS[i]
	Game.profile.coins = int(Game.profile.coins) + int(R[0])
	Game.profile["dz"] = int(Game.profile.get("dz", 0)) + int(R[1])
	Game.save()
	_say("+ $ %s%s" % [_fmt(int(R[0])), ("   + %d DZ" % int(R[1])) if int(R[1]) > 0 else ""])
	_rewards()
	return true

# ---------------- direita: a tabela mundial ----------------
var _tx := 0.0
var _tw := 0.0
func _table() -> void:
	_tx = clampf(_vs.x * 0.3, 330.0, 420.0) + 32.0
	_tw = _vs.x - _tx - 16.0
	var top := 90.0
	var panel := _box(root, Vector2(_tx, top), Vector2(_tw, _vs.y - top - 74), CARD, 12, LINE, 1)
	# cabeçalho
	var cols := _cols()
	for c in [["POSIÇÃO", cols.pos, cols.pos_w], ["JOGADOR", cols.pic, 200.0], ["PATENTE", cols.tier, cols.tier_w], ["PONTOS", cols.pts, cols.pts_w]]:
		var l := DZUI.label(panel, c[0], Vector2(c[1], 10), 17, GREY, true)
		l.size = Vector2(c[2], 24)
		if c[0] != "JOGADOR":
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box(panel, Vector2(10, 40), Vector2(_tw - 20, 1), LINE, 0)
	var sc := ScrollContainer.new()
	sc.position = Vector2(4, 44)
	sc.size = Vector2(_tw - 8, panel.size.y - 44 - 86)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(_tw - 20, 0)
	_list.add_theme_constant_override("separation", 4)
	sc.add_child(_list)
	# MEU RANKING (fixo embaixo)
	_me_bar = _box(panel, Vector2(8, panel.size.y - 80), Vector2(_tw - 16, 72), Color(0.2, 0.15, 0.04, 0.92), 10, YEL, 2)

func _cols() -> Dictionary:
	var W := _tw - 20
	return {"pos": 6.0, "pos_w": 92.0, "pic": 108.0, "name": 166.0, "tier": W - 330.0, "tier_w": 170.0, "pts": W - 150.0, "pts_w": 140.0}

## todos ordenados pelos pontos (só quem já tem pontos)
func ordered() -> Array:
	var L := []
	for id in players:
		var e: Dictionary = players[id]
		if int(e.p) > 0:
			L.append({"id": id, "n": e.n, "p": int(e.p), "pic": int(e.pic)})
	L.sort_custom(func(a, b): return a.p > b.p if a.p != b.p else String(a.id) < String(b.id))
	return L

func my_pos() -> int:
	var L := ordered()
	for i in L.size():
		if String(L[i].id) == String(Game.profile.id):
			return i + 1
	return 0

func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	var L := ordered()
	var me := String(Game.profile.id)
	for i in mini(L.size(), MAX_ROWS):
		_row(_list, i + 1, L[i], String(L[i].id) == me)
	if L.is_empty():
		var e := Control.new()
		e.custom_minimum_size = Vector2(_tw - 20, 120)
		_list.add_child(e)
		var l := DZUI.label(e, "Nenhum jogador ranqueado ainda", Vector2(0, 44), 20, GREY)
		l.size = Vector2(_tw - 20, 30)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# minha linha
	for c in _me_bar.get_children():
		c.queue_free()
	var mp := my_pos()
	var tag := _box(_me_bar, Vector2(0, -2), Vector2(150, 24), YEL, 4)
	var tl := DZUI.label(tag, "MEU RANKING", Vector2(0, 0), 16, Color("1a1405"), true)
	tl.size = Vector2(150, 24)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cols := _cols()
	var pl := DZUI.label(_me_bar, ("#%d" % mp) if mp > 0 else "Não ranqueado", Vector2(cols.pos - 4, 30 if mp > 0 else 34), 26 if mp > 0 else 15, YEL if mp > 0 else GREY, mp > 0)
	pl.size = Vector2(cols.pos_w + 6, 32)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pts := int(Game.profile.get("rank_pts", 0))
	_pic(_me_bar, Vector2(cols.pic, 14), 50, int(Game.profile.get("pic", 0)), YEL)
	DZUI.label(_me_bar, String(Game.profile.name), Vector2(cols.name, 24), 22, Color.WHITE, true)
	_tier_cell(_me_bar, cols, 6, pts)
	var ptl := DZUI.label(_me_bar, _fmt(pts) if pts > 0 else "--", Vector2(cols.pts, 22), 26, Color.WHITE, true)
	ptl.size = Vector2(cols.pts_w, 32)
	ptl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _tier_cell(parent: Control, cols: Dictionary, y: float, pts: int) -> void:
	var tr: Dictionary = PS.tier(pts)
	PS.emblem(parent, Vector2(cols.tier + 4, y), 56, tr.col if pts > 0 else Color(0.4, 0.42, 0.45))
	DZUI.label(parent, PS.tier_text(pts) if pts > 0 else "—", Vector2(cols.tier + 64, y + 17), 17, (tr.col as Color).lightened(0.2) if pts > 0 else GREY, true)

func _row(list: Control, pos: int, e: Dictionary, mine: bool) -> void:
	var cols := _cols()
	var top3 := pos <= 3
	var h := 66.0 if top3 else 56.0
	var r := Panel.new()
	r.custom_minimum_size = Vector2(_tw - 20, h)
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	sb.anti_aliasing = true
	if mine:
		sb.bg_color = Color(0.32, 0.24, 0.05, 0.75)
		sb.border_color = YEL
		sb.set_border_width_all(2)
	elif top3:
		var mc: Color = MEDAL[pos - 1]
		sb.bg_color = Color(mc.r * 0.22, mc.g * 0.22, mc.b * 0.22, 0.9)
		sb.border_color = Color(mc.r, mc.g, mc.b, 0.45)
		sb.set_border_width_all(1)
	else:
		sb.bg_color = Color(1, 1, 1, 0.035 if pos % 2 == 0 else 0.065)
	r.add_theme_stylebox_override("panel", sb)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(r)
	var cy := h * 0.5
	if top3:
		_medal(r, Vector2(cols.pos + cols.pos_w * 0.5, cy), pos)
	else:
		var pl := DZUI.label(r, str(pos), Vector2(cols.pos, cy - 16), 24, Color.WHITE, true)
		pl.size = Vector2(cols.pos_w, 32)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ps := h - 14.0
	_pic(r, Vector2(cols.pic, 7), ps, int(e.pic), MEDAL[pos - 1] if top3 else Color(1, 1, 1, 0.25))
	var nl := DZUI.label(r, String(e.n), Vector2(cols.name, cy - 15), 22, YEL if mine else Color.WHITE, true)
	nl.size = Vector2(cols.tier - cols.name - 8, 30)
	nl.clip_text = true
	_tier_cell(r, cols, cy - 28, int(e.p))
	var pt := DZUI.label(r, _fmt(int(e.p)), Vector2(cols.pts, cy - 17), 26 if top3 else 23, Color.WHITE, true)
	pt.size = Vector2(cols.pts_w, 34)
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## medalha do 1º, 2º e 3º: círculo de metal com louros e o número
func _medal(parent: Control, c: Vector2, n: int) -> void:
	var d := Control.new()
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.position = c - Vector2(30, 30)
	d.size = Vector2(60, 60)
	parent.add_child(d)
	var col: Color = MEDAL[n - 1]
	d.draw.connect(func():
		var o := Vector2(30, 30)
		# louros
		for side in [-1.0, 1.0]:
			for k in 5:
				var a := deg_to_rad(110.0 + k * 26.0)
				var p := o + Vector2(cos(a) * side * -1.0, sin(a)) * 24.0
				var leaf := PackedVector2Array()
				for j in 8:
					var aa := TAU * j / 8.0
					leaf.append(p + Vector2(cos(aa) * 3.2, sin(aa) * 6.0).rotated(a * side))
				d.draw_colored_polygon(leaf, col.darkened(0.15))
		d.draw_circle(o, 19.0, col.darkened(0.45))
		d.draw_circle(o, 17.0, col)
		d.draw_circle(o + Vector2(-4, -5), 9.0, col.lightened(0.25))
		d.draw_arc(o, 17.0, 0, TAU, 32, col.darkened(0.5), 2.0, true)
		var f: Font = Game.font_title
		var s := str(n)
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		d.draw_string_outline(f, o + Vector2(-w * 0.5, 9), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 4, col.darkened(0.6))
		d.draw_string(f, o + Vector2(-w * 0.5, 9), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE))

# ---------------- embaixo: regras, histórico, recompensas ----------------
func _bottom() -> void:
	var items := [["doc", "Regras", _rules], ["clock", "Histórico", _history], ["gift", "Recompensas", _rewards_info]]
	var x := 16.0
	for e in items:
		var b := _box(root, Vector2(x, _vs.y - 62), Vector2(200, 50), Color(1, 1, 1, 0.05), 8, Color(1, 1, 1, 0.1), 1)
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		DZUI.icon(b, e[0], Vector2(14, 10), 30)
		DZUI.label(b, e[1], Vector2(56, 10), 22, Color.WHITE, true)
		DZUI.hit(b, e[2])
		x += 214.0

func _rules() -> void:
	var m := DZUI.modal(self, "REGRAS DO RANKING")
	for a in [["Ranking", "Um só ranking: todos os jogadores do mundo"], ["Pontos por partida", "Colocação + 5 por abate + 50 na vitória"],
		["Patentes", "Bronze 0 · Prata 100 · Ouro 300 · Platina 700 · Diamante 1.500 · Mestre 3.000"],
		["Divisões", "Cada patente tem 5 divisões (V até I)"], ["Recompensas", "Cada patente alcançada dá dinheiro e moedas DZ"],
		["Temporada", "Um mês; as recompensas podem ser resgatadas de novo na temporada seguinte"]]:
		var p := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.06)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		p.add_theme_stylebox_override("panel", sb)
		var vb := VBoxContainer.new()
		p.add_child(vb)
		var t := Label.new()
		t.text = a[0]
		vb.add_child(t)
		var v := Label.new()
		v.text = a[1]
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_theme_color_override("font_color", YEL)
		vb.add_child(v)
		m.list.add_child(p)

func _history() -> void:
	var m := DZUI.modal(self, "HISTÓRICO")
	var H = Game.profile.get("history", [])
	if not (H is Array) or (H as Array).is_empty():
		DZUI.row(m.list, "Nenhuma partida ainda", "")
		return
	for h in H:
		var d := Time.get_datetime_dict_from_unix_time(int(h.get("t", 0)))
		var tab := String(Game.TAB_N.get(String(h.get("tab", "br")), ""))
		var pl := int(h.get("place", 0))
		var left := "%02d/%02d  %s  ·  %s" % [int(d.day), int(d.month), tab, ("Vitória" if bool(h.get("win", false)) else ("#%d" % pl if pl > 0 else "Eliminado"))]
		var rp = h.get("rp", null)
		DZUI.row(m.list, left, ("+%d pts" % int(rp)) if rp != null else "%d abates" % int(h.get("kills", 0)), bool(h.get("win", false)))

func _rewards_info() -> void:
	var m := DZUI.modal(self, "RECOMPENSAS POR PATENTE")
	var got := _claimed()
	var pts := int(Game.profile.get("rank_pts", 0))
	for i in PS.TIERS.size():
		var R: Array = REWARDS[i]
		var st := "Resgatado" if got.has(i) else ("Disponível" if pts >= int(PS.TIERS[i][1]) else "%s pts" % _fmt(int(PS.TIERS[i][1])))
		DZUI.row(m.list, "%s  ·  $ %s%s" % [PS.TIERS[i][0], _fmt(int(R[0])), ("  + %d DZ" % int(R[1])) if int(R[1]) > 0 else ""], st, got.has(i))

# ---------------- aviso ----------------
func _toast_make() -> void:
	_toast = _box(root, Vector2((_vs.x - 460) * 0.5, _vs.y * 0.5 - 45), Vector2(460, 90), Color(0.08, 0.06, 0.02, 0.96), 12, YEL, 3)
	_toast.modulate.a = 0.0
	var l := DZUI.label(_toast, "", Vector2(0, 18), 40, YEL, true)
	l.name = "L"
	l.size = Vector2(460, 54)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _say(t: String) -> void:
	(_toast.get_node("L") as Label).text = t
	if _toast_tw:
		_toast_tw.kill()
	_toast.modulate.a = 1.0
	_toast_tw = create_tween()
	_toast_tw.tween_interval(1.4)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.4)
