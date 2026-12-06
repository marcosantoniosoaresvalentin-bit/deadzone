## CONVIDAR AMIGOS (painel que entra pela direita do lobby)
##  - abas: Amigos (todos os amigos) e Recentes (quem jogou na sua equipe nos últimos 7 dias);
##  - busca pelo nome ou pelo ID (filtra a lista da aba aberta);
##  - cada linha: foto, nome, situação (Online verde, Em jogo amarelo, Offline cinza) e o botão Convidar
##    (só dá para convidar quem está online e fora de partida; já convidado fica "Enviado", da equipe "Na equipe");
##  - embaixo: Convidar por ID e Convidar Todos (todos os amigos online que cabem na equipe).
## No alto, o botão de pessoa com + abre a lista de amigos (adicionar amigo pelo ID).
extends CanvasLayer

const YEL := Color("ffc933")
const GREEN := Color(0.35, 0.9, 0.42)
const GRAY := Color(0.55, 0.58, 0.62)
const INK := Color(0.04, 0.05, 0.065, 0.95)
const LINE := Color(1, 1, 1, 0.09)

var lobby
var soc
var root: Control
var box: Panel
var tab := "amigos"
var _search: LineEdit
var _list: VBoxContainer
var _tabs := {}
var _sent := {}                # id -> ms do convite (fica "Enviado" um tempo)
var _sig := ""
var _t := 0.0
var _vs := Vector2.ZERO
var _id_box: Control

func _ready() -> void:
	layer = 16
	_vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var w := minf(520.0, _vs.x * 0.36)
	var h := _vs.y - 96.0
	box = Panel.new()
	box.position = Vector2(_vs.x - w - 14, 82)
	box.size = Vector2(w, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = INK
	sb.border_color = Color(1, 1, 1, 0.14)
	sb.set_border_width_all(1)
	sb.border_width_top = 3
	sb.border_color = Color(YEL.r, YEL.g, YEL.b, 0.85)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 16
	box.add_theme_stylebox_override("panel", sb)
	root.add_child(box)
	_header(w)
	_tab_row(w)
	_search_row(w)
	var sc := ScrollContainer.new()
	sc.position = Vector2(12, 184)
	sc.size = Vector2(w - 24, h - 184 - 80)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sc)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(w - 30, 0)
	_list.add_theme_constant_override("separation", 6)
	sc.add_child(_list)
	_footer(w, h)
	_fill()
	# entra deslizando da direita
	box.position.x += w + 40
	create_tween().tween_property(box, "position:x", _vs.x - w - 14, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _header(w: float) -> void:
	var hd := Panel.new()
	hd.size = Vector2(w, 64)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.03)
	sb.border_color = LINE
	sb.border_width_bottom = 1
	hd.add_theme_stylebox_override("panel", sb)
	box.add_child(hd)
	# selo da equipe (losango amarelo) e o título
	var badge := Panel.new()
	badge.position = Vector2(14, 10)
	badge.size = Vector2(52, 44)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(YEL.r, YEL.g, YEL.b, 0.16)
	bs.border_color = YEL
	bs.set_border_width_all(1)
	bs.skew = Vector2(0.2, 0)
	badge.add_theme_stylebox_override("panel", bs)
	hd.add_child(badge)
	DZUI.icon(badge, "team", Vector2(10, 6), 32, YEL)
	DZUI.label(hd, "CONVIDAR AMIGOS", Vector2(80, 8), 34, Color.WHITE, true)
	_round_btn(hd, Vector2(w - 112, 10), "user_add", func():
		if lobby and lobby.social:
			lobby.social.open_friends())
	_round_btn(hd, Vector2(w - 58, 10), "close", close)

func _round_btn(parent: Control, pos: Vector2, ic: String, cb: Callable) -> void:
	var b := Panel.new()
	b.position = pos
	b.size = Vector2(44, 44)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.border_color = Color(1, 1, 1, 0.18)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(22)
	b.add_theme_stylebox_override("panel", sb)
	parent.add_child(b)
	DZUI.icon(b, ic, Vector2(11, 11), 22)
	DZUI.hit(b, cb)

func _tab_row(w: float) -> void:
	var T := [["amigos", "Amigos", "friends"], ["recentes", "Recentes", "clock"]]
	var tw := (w - 24) / float(T.size())
	for i in T.size():
		var t := Panel.new()
		t.position = Vector2(12 + i * tw, 74)
		t.size = Vector2(tw - 6, 46)
		box.add_child(t)
		var ic := DZUI.icon(t, String(T[i][2]), Vector2(tw * 0.5 - 70, 9), 28)
		ic.name = "I"
		var l := DZUI.label(t, String(T[i][1]), Vector2(tw * 0.5 - 32, 6), 24, Color.WHITE, true)
		l.name = "L"
		var key: String = T[i][0]
		DZUI.hit(t, func():
			tab = key
			_paint_tabs()
			_fill())
		_tabs[key] = t
	_paint_tabs()

func _paint_tabs() -> void:
	for k in _tabs:
		var t: Panel = _tabs[k]
		var on: bool = k == tab
		var sb := StyleBoxFlat.new()
		if on:
			sb.bg_color = YEL
			sb.border_color = Color(1, 0.95, 0.75)
			sb.border_width_top = 2
		else:
			sb.bg_color = Color(1, 1, 1, 0.05)
			sb.border_color = LINE
			sb.set_border_width_all(1)
		sb.skew = Vector2(0.12, 0)
		t.add_theme_stylebox_override("panel", sb)
		var c := Color("15110a") if on else Color(1, 1, 1, 0.8)
		(t.get_node("I") as TextureRect).modulate = c
		(t.get_node("L") as Label).add_theme_color_override("font_color", c)

func _search_row(w: float) -> void:
	var s := Panel.new()
	s.position = Vector2(12, 128)
	s.size = Vector2(w - 24, 46)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.45)
	sb.border_color = Color(1, 1, 1, 0.14)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	s.add_theme_stylebox_override("panel", sb)
	box.add_child(s)
	DZUI.icon(s, "search", Vector2(12, 10), 26, Color(1, 1, 1, 0.75))
	_search = LineEdit.new()
	_search.position = Vector2(48, 2)
	_search.size = Vector2(w - 24 - 56, 42)
	_search.placeholder_text = "Pesquisar amigos..."
	_search.flat = true
	_search.add_theme_font_size_override("font_size", 20)
	_search.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.4))
	_search.max_length = 24
	_search.text_changed.connect(func(_t): _fill())
	s.add_child(_search)

func _footer(w: float, h: float) -> void:
	var y := h - 68.0
	var bw := (w - 36) * 0.5
	var a := _foot_btn(Vector2(12, y), Vector2(bw, 56), "Convidar por ID", "id", false)
	DZUI.hit(a, _ask_id)
	var b := _foot_btn(Vector2(24 + bw, y), Vector2(bw, 56), "Convidar Todos", "team", true)
	DZUI.hit(b, _invite_all)

func _foot_btn(pos: Vector2, size: Vector2, text: String, ic: String, hot: bool) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = YEL if hot else Color(1, 1, 1, 0.05)
	sb.border_color = Color(1, 0.95, 0.75) if hot else Color(1, 1, 1, 0.22)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel", sb)
	box.add_child(p)
	var c := Color("15110a") if hot else Color.WHITE
	DZUI.icon(p, ic, Vector2(16, 13), 30, c)
	var l := DZUI.label(p, text, Vector2(54, 0), 22, c, true)
	l.size = Vector2(size.x - 60, size.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p

# ---------------- lista ----------------
func _ids() -> Array:
	var ids: Array = soc.friends().keys() if tab == "amigos" else soc.recents()
	var q := _search.text.strip_edges().to_lower() if _search else ""
	if q != "":
		ids = ids.filter(func(id): return String(id).to_lower().contains(q) or _name(String(id)).to_lower().contains(q))
	if tab == "amigos":
		# online, depois em jogo, depois offline; por nome
		var rank := {1: 0, 2: 1, 0: 2}
		ids.sort_custom(func(a, b):
			var ra: int = rank[soc.status(a)]
			var rb: int = rank[soc.status(b)]
			if ra != rb:
				return ra < rb
			return _name(a).naturalnocasecmp_to(_name(b)) < 0)
	return ids

func _name(id: String) -> String:
	var c: Dictionary = soc.card(id)
	var n := String(c.get("n", ""))
	if n == "" or n == id:
		var R = Game.profile.get("recent", {})
		if R is Dictionary and R.has(id):
			n = String(R[id].get("n", id))
	return n if n != "" else id

func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	var ids := _ids()
	_sig = _signature()
	if ids.is_empty():
		var msg := "Nenhum amigo ainda" if tab == "amigos" else "Ninguém jogou com você nos últimos 7 dias"
		if _search.text.strip_edges() != "":
			msg = "Ninguém encontrado"
		var l := DZUI.label(_list, msg, Vector2.ZERO, 18, Color(1, 1, 1, 0.45), false, true)
		l.custom_minimum_size = Vector2(_list.custom_minimum_size.x, 80)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return
	for id in ids:
		_row(String(id))

func _row(id: String) -> void:
	var w := _list.custom_minimum_size.x
	var st: int = soc.status(id)
	var c: Dictionary = soc.card(id)
	var r := Panel.new()
	r.custom_minimum_size = Vector2(w, 78)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.045 if st != 0 else 0.02)
	sb.border_color = LINE
	sb.border_width_bottom = 1
	r.add_theme_stylebox_override("panel", sb)
	_list.add_child(r)
	# foto com moldura da cor da situação
	var col: Color = [GRAY, GREEN, YEL][st]
	var av := DZUI.panel(r, Vector2(8, 7), Vector2(64, 64), Color(0.12, 0.15, 0.19), 4, col)
	var pic := TextureRect.new()
	pic.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(c.get("pic", 0)), 0, 7))
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = Vector2(2, 2)
	pic.size = Vector2(60, 60)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if st == 0:
		pic.modulate = Color(0.55, 0.55, 0.55)
	av.add_child(pic)
	var nl := DZUI.label(r, _name(id), Vector2(86, 8), 24, Color.WHITE if st != 0 else Color(0.75, 0.75, 0.75), true)
	nl.size = Vector2(w - 86 - 150, 32)
	nl.clip_text = true
	var stxt: String = ["Offline", "Online", "Em jogo"][st]
	DZUI.panel(r, Vector2(87, 50), Vector2(10, 10), col, 5, Color(0, 0, 0, 0))
	DZUI.label(r, stxt, Vector2(104, 40), 18, col, false, true)
	if int(c.get("lvl", 0)) > 0:
		DZUI.label(r, load("res://scripts/ranks.gd").title(int(c.lvl)), Vector2(104 + (78 if st != 1 else 66), 41), 15, Color(1, 1, 1, 0.45))
	# toque na foto/nome: cartão do jogador
	var hit := Control.new()
	hit.size = Vector2(w - 150, 78)
	r.add_child(hit)
	DZUI.hit(hit, func():
		if lobby and lobby.social:
			lobby.social.open_card(id))
	# botão
	var in_team: bool = soc.members().has(id)
	var sent: bool = Time.get_ticks_msec() - int(_sent.get(id, -100000)) < 30000
	var can: bool = st == 1 and soc.is_leader() and not in_team and not sent and soc.members().size() < soc.MAX_TEAM
	var b := Panel.new()
	b.position = Vector2(w - 142, 17)
	b.size = Vector2(132, 44)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(YEL.r, YEL.g, YEL.b, 0.12) if can else Color(1, 1, 1, 0.03)
	bs.border_color = YEL if can else Color(1, 1, 1, 0.15)
	bs.set_border_width_all(2)
	bs.set_corner_radius_all(4)
	b.add_theme_stylebox_override("panel", bs)
	r.add_child(b)
	var txt := "Convidar"
	if in_team:
		txt = "Na equipe"
	elif sent:
		txt = "Enviado"
	var tc := YEL if can else Color(1, 1, 1, 0.35)
	if in_team:
		tc = GREEN
	DZUI.icon(b, "check" if (in_team or sent) else "user_add", Vector2(10, 10), 24, tc)
	var bl := DZUI.label(b, txt, Vector2(40, 0), 19, tc, true)
	bl.size = Vector2(88, 44)
	bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if can:
		DZUI.hit(b, func(): _invite(id))

func _invite(id: String) -> void:
	soc.invite(id)
	_sent[id] = Time.get_ticks_msec()
	_fill()

func _invite_all() -> void:
	if not soc.is_leader():
		return
	var room: int = soc.MAX_TEAM - soc.members().size()
	for id in _ids():
		if room <= 0:
			break
		if soc.status(id) == 1 and not soc.members().has(id) and Time.get_ticks_msec() - int(_sent.get(id, -100000)) >= 30000:
			_invite(String(id))
			room -= 1
	_fill()

## convidar alguém pelo ID do jogo (não precisa ser amigo)
func _ask_id() -> void:
	if _id_box and is_instance_valid(_id_box):
		_id_box.queue_free()
		return
	var w := box.size.x - 24
	_id_box = DZUI.panel(box, Vector2(12, box.size.y - 140), Vector2(w, 64), Color(0.07, 0.08, 0.1, 0.98), 4, YEL)
	var le := LineEdit.new()
	le.position = Vector2(10, 9)
	le.size = Vector2(w - 160, 46)
	le.placeholder_text = "ID do jogador (DZ-...)"
	le.max_length = 12
	le.add_theme_font_size_override("font_size", 20)
	_id_box.add_child(le)
	var go := DZUI.panel(_id_box, Vector2(w - 142, 9), Vector2(132, 46), YEL, 4, Color(1, 1, 1, 0.3))
	var gl := DZUI.label(go, "Convidar", Vector2.ZERO, 21, Color("15110a"), true)
	gl.size = go.size
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(go, func():
		var id := le.text.strip_edges().to_upper()
		if id != "" and id != soc.me:
			_invite(id)
		_id_box.queue_free())
	le.grab_focus.call_deferred()

func _signature() -> String:
	var s := tab + "|" + str(soc.members().size())
	for id in (soc.friends().keys() if tab == "amigos" else soc.recents()):
		s += String(id) + str(soc.status(String(id))) + _name(String(id))
	return s

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 1.0
	if soc and _signature() != _sig:
		_fill()

func close() -> void:
	var tw := create_tween()
	tw.tween_property(box, "position:x", _vs.x + 20, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
