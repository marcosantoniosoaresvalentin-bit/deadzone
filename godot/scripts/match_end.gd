## Fim de partida (estilo battle royale): colocação grande (#7/100), VITÓRIA! ou ELIMINADO (e por quem, com
## qual arma), 4 cartões (abates, dano, tempo vivo, distância), barra de nível subindo com o XP ganho e as
## dinheiro. Salva tudo no perfil (partidas, vitórias, abates, XP, nível, dinheiro). Botão volta ao lobby.
extends CanvasLayer

const DZItems = preload("res://scripts/items.gd")
const YEL := Color(1.0, 0.79, 0.2)
var _bar: Panel
var _bar_w := 0.0
var _lvl_lbl: Label
var _xp_lbl: Label
var _anim := {}

func show_result(st: Dictionary) -> void:
	layer = 30
	var main := get_parent()
	if main.get("hud"):
		main.hud.visible = false
		main.hud.set_process_input(false)
	var p = main.get("player")
	if p:
		p.move_in = Vector2.ZERO
		p.set_sprint(false)
		if p.gun:
			p.gun.trigger = false
	# prêmios
	var win: bool = st.win
	var place: int = st.place
	var total: int = st.total
	var kills: int = st.kills
	var xp := 50 + kills * 30 + int(float(total - place) * 1.5) + (150 if win else 0)
	var coins := 5 + kills * 4 + (40 if win else maxi(0, 12 - place))
	var P: Dictionary = Game.profile
	var lvl0 := int(P.level)
	var xp0 := int(P.xp)
	P.matches = int(P.matches) + 1
	P.kills = int(P.kills) + kills
	if win:
		P.wins = int(P.wins) + 1
	P.coins = int(P.coins) + coins
	var lv := lvl0
	var x := xp0 + xp
	while x >= _need(lv):
		x -= _need(lv)
		lv += 1
	P.level = lv
	P.xp = x
	P.rank_pts = int(P.get("rank_pts", 0)) + maxi(0, 30 - place) + kills * 5 + (50 if win else 0)
	# números do perfil (Estatísticas e Histórico)
	if place <= 10:
		P["top10"] = int(P.get("top10", 0)) + 1
	P["best_kills"] = maxi(int(P.get("best_kills", 0)), kills)
	P["hs"] = int(P.get("hs", 0)) + int(st.get("hs", 0))
	P["dmg_total"] = int(P.get("dmg_total", 0)) + int(st.get("dmg", 0))
	P["time_total"] = int(P.get("time_total", 0)) + int(st.get("time", 0))
	P["dist_total"] = int(P.get("dist_total", 0)) + int(st.get("dist", 0))
	var H: Array = P.get("history", []) if P.get("history", []) is Array else []
	H.push_front({"t": int(Time.get_unix_time_from_system()), "tab": String(Game.sel.get("tab", "br")), "team": String(Game.sel.get("team", "squad")),
		"map": String(Game.sel.get("map", "")), "place": place, "total": total, "kills": kills, "dmg": int(st.get("dmg", 0)),
		"time": int(st.get("time", 0)), "win": win})
	P["history"] = H.slice(0, 20)
	Game.save()
	var soc: Node = Game.tree().root.get_node_or_null("Social")
	if soc:
		soc.publish_card()                 # amigos veem os números novos da conta
	_ui(st, xp, coins, lvl0, xp0, lv, x)

static func _need(lv: int) -> int:
	return 100 + 50 * lv

func _ui(st: Dictionary, xp: int, coins: int, lvl0: int, xp0: int, lv: int, x: int) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.035, 0.88)
	root.add_child(bg)
	var vs := root.get_viewport_rect().size
	var win: bool = st.win
	# esquerda: colocação e título
	var L := Control.new()
	L.position = Vector2(vs.x * 0.06, vs.y * 0.2)
	root.add_child(L)
	var rk := _label(L, "#%d" % int(st.place), 150, YEL if win else Color.WHITE, true)
	rk.position = Vector2(0, 0)
	var tot := _label(L, "/%d" % int(st.total), 40, Color(0.67, 0.69, 0.65), true)
	tot.position = Vector2(rk.get_minimum_size().x + 8, 92)
	var tt := _label(L, "VITÓRIA!" if win else "ELIMINADO", 54, YEL if win else Color(1, 0.42, 0.36), true)
	tt.position = Vector2(4, 172)
	var sub := ""
	var k := String(st.killer)
	if win:
		sub = "Último de pé"
	elif k == "zona":
		sub = "Pela zona"
	elif k != "":
		var parts := k.split("|")
		var wn := String(DZItems.WEAPONS.get(parts[1], {}).get("name", "")) if parts.size() > 1 else ""
		sub = "Por " + parts[0] + ("  ·  " + wn if wn != "" else "")
	var sb := _label(L, sub, 24, Color(0.85, 0.87, 0.83), false)
	sb.position = Vector2(6, 240)
	# direita: cartões
	var R := Control.new()
	R.position = Vector2(vs.x * 0.48, vs.y * 0.16)
	root.add_child(R)
	var t := int(st.time)
	var cards := [["abates", str(int(st.kills)), "Abates"], ["dano", str(int(st.dmg)), "Dano causado"],
		["tempo", "%d:%02d" % [t / 60, t % 60], "Tempo vivo"], ["dist", ("%.1f km" % (float(st.dist) / 1000.0)) if st.dist >= 1000.0 else "%d m" % int(st.dist), "Distância"]]
	for i in cards.size():
		var c := Panel.new()
		c.size = Vector2(250, 112)
		c.position = Vector2((i % 2) * 266, (i / 2) * 126)
		c.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.14)))
		R.add_child(c)
		var v := _label(c, cards[i][1], 44, Color.WHITE, true)
		v.position = Vector2(18, 10)
		var l := _label(c, cards[i][2], 18, Color(0.75, 0.77, 0.73), false)
		l.position = Vector2(20, 72)
		_anim[v] = cards[i][1]
	# nível: barra subindo com o XP ganho
	var lvp := Control.new()
	lvp.position = Vector2(0, 270)
	R.add_child(lvp)
	_lvl_lbl = _label(lvp, "Nível %d" % lvl0, 26, Color.WHITE, true)
	_xp_lbl = _label(lvp, "+%d XP" % xp, 22, YEL, true)
	_xp_lbl.position = Vector2(150, 4)
	var cl := _label(lvp, "+%d" % coins, 22, YEL, true)
	cl.position = Vector2(300, 4)
	var coin := TextureRect.new()                      # o dinheiro ganho (maço de notas)
	coin.texture = load("res://assets/ui/dinheiro.png")
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.size = Vector2(34, 34)
	coin.position = Vector2(cl.position.x + cl.get_minimum_size().x + 6, 0)
	lvp.add_child(coin)
	var track := Panel.new()
	track.size = Vector2(516, 14)
	track.position = Vector2(0, 44)
	track.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.0), 7))
	lvp.add_child(track)
	_bar = Panel.new()
	_bar.size = Vector2(516.0 * float(xp0) / float(_need(lvl0)), 14)
	_bar.add_theme_stylebox_override("panel", _box(YEL, Color(1, 1, 1, 0.0), 7))
	track.add_child(_bar)
	_bar_w = 516.0
	# anima a barra: enche até o fim de cada nível que subiu, depois até o XP de agora
	var tw := create_tween()
	tw.tween_interval(0.6)
	var cur := lvl0
	while cur < lv:
		tw.tween_property(_bar, "size:x", _bar_w, 0.7)
		var nl := cur + 1
		tw.tween_callback(func():
			_lvl_lbl.text = "Nível %d" % nl
			_bar.size.x = 0.0)
		cur += 1
	tw.tween_property(_bar, "size:x", _bar_w * float(x) / float(_need(lv)), 0.8)
	# voltar ao lobby (ícone)
	var bt := Button.new()
	bt.focus_mode = Control.FOCUS_NONE
	bt.icon = load("res://assets/icons/hud/exit.svg")
	bt.expand_icon = true
	bt.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bt.custom_minimum_size = Vector2(96, 96)
	bt.size = Vector2(96, 96)
	bt.position = Vector2(vs.x - 140, vs.y - 136)
	var bsb := _box(YEL, Color(1, 1, 1, 0.5), 48)
	for s in ["normal", "hover", "pressed", "focus"]:
		bt.add_theme_stylebox_override(s, bsb)
	bt.add_theme_color_override("icon_normal_color", Color(0.08, 0.08, 0.06))
	bt.add_theme_color_override("icon_hover_color", Color(0.08, 0.08, 0.06))
	bt.add_theme_color_override("icon_pressed_color", Color(0.08, 0.08, 0.06))
	bt.pressed.connect(func(): Game.go_lobby())
	root.add_child(bt)
	# entra suave
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.5)

func _label(parent: Control, text: String, sz: int, col: Color, title: bool) -> Label:
	var l := Label.new()
	l.text = text
	if title:
		l.add_theme_font_override("font", Game.font_title)
	else:
		l.add_theme_font_override("font", Game.font_body)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _box(bg: Color, border: Color, r := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(r)
	return s
