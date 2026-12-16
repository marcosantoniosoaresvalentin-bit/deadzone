## ARMAS (botão ARMAS embaixo no lobby): as skins das armas, numa tela só delas (fora do inventário).
##  - esquerda: a VITRINE (showroom.gd, o mesmo pátio do inventário) com a arma escolhida e a skin dela. Embaixo,
##    ARMA (a arma sozinha, girando) e PERSONAGEM (o personagem do jogador segurando a arma, com a mesma pegada da
##    partida). O botão redondo de mira olha pela mira da arma (a mira especial da skin acesa e alvos de tiro na
##    frente); no personagem, ele mira e a vista vai para o olho dele, com as mãos na arma. Arrastar gira (na mira,
##    olha um pouco em volta);
##  - direita: uma coluna comprida com as categorias (um quadrado com o nome de cada uma). Tocar numa categoria
##    mostra as armas dela; tocar numa arma abre a grade com as skins que o jogador tem dessa arma (a Original
##    sempre), cada arma separada das outras. Tocar numa skin mostra na vitrine (prova); EQUIPAR guarda
##    (gun_skin.gd); voltar ou fechar desfaz a prova.
##  - skin exclusiva de passe ("excl"): faixa vermelha EXCLUSIVO no cartão e em cima da vitrine; skin com "insp":
##    botão INSPECIONAR (a arma sozinha dá uma volta com o surto de energia dela, showroom.gd inspect).
extends CanvasLayer

const GunSkin := preload("res://scripts/gun_skin.gd")
const TS := preload("res://scripts/tempo_skin.gd")
const DZItems := preload("res://scripts/items.gd")
const Nuvem := preload("res://scripts/nuvem.gd")
const RED := Color(0.86, 0.12, 0.12)
const INK := Color(0.035, 0.04, 0.05, 0.94)
const LINE := Color(1, 1, 1, 0.1)
const YEL := Color("ffc933")
const GRAY := Color(0.6, 0.65, 0.68)
const RAR := {
	"lendario": ["LENDÁRIO", Color(1.0, 0.6, 0.12)],
	"epico": ["ÉPICO", Color(0.66, 0.32, 1.0)],
	"raro": ["RARO", Color(0.22, 0.58, 1.0)],
	"comum": ["COMUM", Color(0.6, 0.65, 0.68)],
}
const RAR_TABS := [["", "Todos"], ["lendario", "Lendário"], ["epico", "Épico"], ["raro", "Raro"], ["comum", "Comum"]]
## categorias: [tipo da arma (items.gd), nome, arma da foto do quadrado]
const CATS := [
	["rifle", "FUZIL", "rifle_assault_west"],
	["smg", "SUBMETRALHADORA", "smg_full_west"],
	["shotgun", "ESCOPETA", "shotgun_pump_east"],
	["sniper", "SNIPER", "sniper_rifle_west"],
	["pistol", "PISTOLA", "pistol_full_west"],
]
const FOTO := "res://assets/ui/armas/arma_%s.png"     # tools/fotos_armas.gd
const CAT_W := 156.0           # largura da coluna das categorias

var lobby                      # lobby.gd
var root: Control
var show                       # showroom.gd (vitrine)
var cat := "rifle"
var weapon := ""               # arma aberta na grade de skins ("" = lista das armas da categoria)
var shown := ""                # arma na vitrine
var sel := ""                  # skin escolhida na grade ("" = Original)
var rar := ""
var view := "arma"             # vitrine: "arma" (sozinha) ou "personagem" (na mão dele)
var aiming := false            # olhando pela mira
var _vs := Vector2.ZERO
var _px := 0.0                 # começo do painel das armas/skins
var _cx := 0.0                 # começo da coluna das categorias
var _cats: Panel
var _box: Panel
var _head: Control
var _tabs: Control
var _rtabs := {}
var _scroll: ScrollContainer
var _grid: GridContainer
var _empty: Control
var _foot: Control
var _btns: Control
var _shown_key := ""
var _drag := -1
var _closing := false
var _vit: Control = null       # nuvem grande na vitrine (a skin mostrada ainda não foi baixada)
var _vit_id := ""

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	_cx = _vs.x - 16.0 - CAT_W
	_px = _cx - 12.0 - clampf(_vs.x * 0.47, 540.0, 660.0)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	show = load("res://scripts/showroom.gd").new()
	root.add_child(show)
	show.setup(_vs, 16.0, _px)
	_backdrop()
	_header()
	_build_cats()
	_build_panel()
	_build_btns()
	if lobby:
		lobby.ui.visible = false
		lobby.set_process_input(false)          # o lobby não gira o personagem dele nem abre a roda
	get_viewport().disable_3d = true            # o cenário do lobby não é desenhado por trás
	# abre na primeira categoria que tem arma com skin equipada (senão nos fuzis)
	var first := String(CATS[0][0])
	for C in CATS:
		if DZItems.weapons_of(String(C[0])).any(func(w): return GunSkin.equipped(String(w)) != ""):
			first = String(C[0])
			break
	show_cat(first)
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)

# ---------------- fundo e topo ----------------
func _backdrop() -> void:
	# escurece a direita (painel e categorias) e um pouco a esquerda (botões); listras finas na diagonal
	for side in 2:
		var tr := TextureRect.new()
		var gt := GradientTexture2D.new()
		var g := Gradient.new()
		g.set_color(0, Color(0.02, 0.02, 0.03, 0.92 if side == 1 else 0.55))
		g.set_color(1, Color(0.02, 0.02, 0.03, 0.0))
		gt.gradient = g
		gt.fill_from = Vector2(0, 0) if side == 0 else Vector2(1, 0)
		gt.fill_to = Vector2(1, 0) if side == 0 else Vector2(0, 0)
		tr.texture = gt
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var w := 260.0 if side == 0 else _vs.x - _px + 160.0
		tr.size = Vector2(w, _vs.y)
		tr.position = Vector2(0 if side == 0 else _vs.x - w, 0)
		root.add_child(tr)
	var st := Control.new()
	st.set_anchors_preset(Control.PRESET_FULL_RECT)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.draw.connect(func():
		var c := Color(1, 1, 1, 0.025)
		var x := -_vs.y
		while x < _vs.x:
			st.draw_line(Vector2(x, _vs.y), Vector2(x + _vs.y, 0), c, 2.0)
			x += 22.0)
	root.add_child(st)
	var bar := Polygon2D.new()
	bar.polygon = PackedVector2Array([Vector2(0, _vs.y - 6), Vector2(_vs.x * 0.3, _vs.y - 6), Vector2(_vs.x * 0.3 + 6, _vs.y), Vector2(0, _vs.y)])
	bar.color = RED
	root.add_child(bar)

func _header() -> void:
	# nome do jogo (esquerda) e título com fechar (direita)
	var top := Polygon2D.new()
	top.polygon = PackedVector2Array([Vector2(0, 0), Vector2(356, 0), Vector2(316, 74), Vector2(0, 74)])
	top.color = INK
	root.add_child(top)
	var red := Polygon2D.new()
	red.polygon = PackedVector2Array([Vector2(356, 0), Vector2(368, 0), Vector2(328, 74), Vector2(316, 74)])
	red.color = RED
	root.add_child(red)
	var l1 := DZUI.label(root, "DEAD", Vector2(22, 6), 50, Color.WHITE, true)
	DZUI.label(root, "ZONE", Vector2(24 + l1.get_minimum_size().x, 6), 50, RED, true)
	var tw := 430.0
	var tp := Polygon2D.new()
	tp.polygon = PackedVector2Array([Vector2(_vs.x - tw, 0), Vector2(_vs.x, 0), Vector2(_vs.x, 74), Vector2(_vs.x - tw + 40, 74)])
	tp.color = INK
	root.add_child(tp)
	var t := DZUI.label(root, "ARMAS", Vector2(_vs.x - tw + 70, 8), 46, Color.WHITE, true)
	t.size = Vector2(260, 60)
	var x := Panel.new()
	x.position = Vector2(_vs.x - 86, 10)
	x.size = Vector2(64, 54)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.skew = Vector2(0.18, 0)
	sb.border_color = RED
	sb.border_width_bottom = 3
	x.add_theme_stylebox_override("panel", sb)
	root.add_child(x)
	DZUI.icon(x, "close", Vector2(18, 13), 28)
	DZUI.hit(x, close, "fechar")

# ---------------- direita: coluna das categorias ----------------
func _build_cats() -> void:
	_cats = Panel.new()
	_cats.position = Vector2(_cx, 92)
	_cats.size = Vector2(CAT_W, _vs.y - 92 - 16)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.045, 0.88)
	sb.border_color = LINE
	sb.set_border_width_all(1)
	sb.border_width_top = 0
	_cats.add_theme_stylebox_override("panel", sb)
	root.add_child(_cats)
	var rl := ColorRect.new()
	rl.color = RED
	rl.position = Vector2.ZERO
	rl.size = Vector2(CAT_W, 3)
	rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cats.add_child(rl)

func _paint_cats() -> void:
	for c in _cats.get_children():
		if c is Panel:
			c.queue_free()
	var pad := 8.0
	var gap := 8.0
	var n := CATS.size()
	var sq := Vector2(CAT_W - pad * 2.0, (_cats.size.y - pad * 2.0 - 3.0 - gap * (n - 1)) / n)
	for i in n:
		var C: Array = CATS[i]
		var id := String(C[0])
		var on := id == cat
		var p := Panel.new()
		p.position = Vector2(pad, 3.0 + pad + i * (sq.y + gap))
		p.size = sq
		var sb := StyleBoxFlat.new()
		sb.bg_color = RED if on else Color(1, 1, 1, 0.045)
		sb.border_color = Color(1, 0.5, 0.45) if on else LINE
		sb.set_border_width_all(1)
		sb.border_width_bottom = 3 if on else 1
		sb.shadow_color = Color(0.9, 0.1, 0.1, 0.35) if on else Color(0, 0, 0, 0)
		sb.shadow_size = 10 if on else 0
		p.add_theme_stylebox_override("panel", sb)
		_cats.add_child(p)
		# a foto de uma arma da categoria e o nome embaixo (diminui a letra se não couber)
		_pic(p, FOTO % String(C[2]), Vector2(8, 6), Vector2(sq.x - 16, sq.y - 42))
		var nm := DZUI.label(p, String(C[1]), Vector2(0, sq.y - 36), 18, Color.WHITE, true)
		var fs := 18
		while fs > 11 and nm.get_minimum_size().x > sq.x - 10:
			fs -= 1
			nm.add_theme_font_size_override("font_size", fs)
		nm.size = Vector2(sq.x, 32)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		# quantas skins o jogador tem nas armas dessa categoria
		var k := 0
		for w in DZItems.weapons_of(id):
			k += _owned(String(w)).size()
		if k > 0:
			var bd := Panel.new()
			var bs := StyleBoxFlat.new()
			bs.bg_color = YEL
			bs.set_corner_radius_all(11)
			bd.add_theme_stylebox_override("panel", bs)
			bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.add_child(bd)
			var bl := DZUI.label(bd, str(k), Vector2.ZERO, 14, Color(0.1, 0.08, 0.02), false, true)
			bd.size = Vector2(maxf(22.0, bl.get_minimum_size().x + 12.0), 22)
			bd.position = Vector2(sq.x - bd.size.x - 5, 5)
			bl.size = bd.size
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.hit(p, func(): show_cat(id), "aba")

func _cat_name(id: String) -> String:
	for C in CATS:
		if C[0] == id:
			return String(C[1])
	return ""

## categoria: mostra as armas dela (a vitrine fica com a primeira, ou com a que já estava se for dela)
func show_cat(id: String) -> void:
	cat = id
	weapon = ""
	sel = ""
	rar = ""
	_paint_rtabs()
	_paint_cats()
	var L := DZItems.weapons_of(id)
	var w := shown if L.has(shown) else (String(L[0]) if not L.is_empty() else "")
	_display(w, GunSkin.equipped(w))              # desfaz a prova
	_scroll.scroll_vertical = 0
	_fill()

# ---------------- direita: painel das armas e das skins ----------------
func _build_panel() -> void:
	var w := _cx - 12.0 - _px
	_box = Panel.new()
	_box.position = Vector2(_px, 92)
	_box.size = Vector2(w, _vs.y - 92 - 104)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.045, 0.82)
	sb.border_color = LINE
	sb.set_border_width_all(1)
	sb.border_width_top = 0
	_box.add_theme_stylebox_override("panel", sb)
	root.add_child(_box)
	_head = Control.new()
	_head.size = Vector2(w, 58)
	_box.add_child(_head)
	# abas de raridade (paralelogramos), só na grade de skins
	_tabs = Control.new()
	_tabs.position = Vector2(0, 60)
	_tabs.size = Vector2(w, 48)
	_box.add_child(_tabs)
	var tw := w / float(RAR_TABS.size())
	for i in RAR_TABS.size():
		var R: Array = RAR_TABS[i]
		var t := Panel.new()
		t.position = Vector2(i * tw + 4, 0)
		t.size = Vector2(tw - 8, 44)
		_tabs.add_child(t)
		var lb := DZUI.label(t, String(R[1]), Vector2.ZERO, 20, Color.WHITE, true)
		lb.size = t.size
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(lb, t.size.x - 6)
		var key: String = R[0]
		DZUI.hit(t, func():
			rar = key
			_paint_rtabs()
			_fill(), "aba")
		_rtabs[key] = t
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_scroll.add_child(_grid)
	_empty = Control.new()
	_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_empty)
	_foot = Control.new()
	_foot.position = Vector2(_px, _vs.y - 96)
	_foot.size = Vector2(w, 84)
	root.add_child(_foot)

func _paint_rtabs() -> void:
	for k in _rtabs:
		var t: Panel = _rtabs[k]
		var on: bool = k == rar
		var col: Color = RAR[k][1] if RAR.has(k) else RED
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col.r, col.g, col.b, 0.9) if on else Color(1, 1, 1, 0.04)
		sb.skew = Vector2(0.2, 0)
		sb.border_color = col if not on else Color(1, 1, 1, 0.6)
		sb.border_width_bottom = 3
		t.add_theme_stylebox_override("panel", sb)
		(t.get_child(0) as Label).add_theme_color_override("font_color", Color.WHITE if on else Color(1, 1, 1, 0.7))

## skins que o jogador tem da arma w (sem a Original)
func _owned(w: String) -> Array:
	var out := []
	for k in GunSkin.for_weapon(w):
		if GunSkin.owned(String(k)):
			out.append(String(k))
	return out

func _skins_text(n: int) -> String:
	return "SEM SKIN" if n == 0 else ("1 SKIN" if n == 1 else Game.t("%d SKINS") % n)

## cartões da grade da arma w: a Original primeiro e depois as skins dela (lendária primeiro)
func _skins(w: String) -> Array:
	var eq := GunSkin.equipped(w)
	var out := [{"id": "", "name": "Original", "desc": Game.t("O visual original da %s") % String(DZItems.WEAPONS[w].name),
		"rar": "comum", "icon": FOTO % w, "on": eq == ""}]
	var more := []
	for k in _owned(w):
		var it: Dictionary = GunSkin.info(k)
		var e := {"id": k, "name": String(it.name), "desc": String(it.desc), "rar": String(it.rar), "icon": String(it.icon), "on": eq == k,
			"excl": GunSkin.excl_tag(k)}
		if not GunSkin.bought(k):
			# temporária (passe): o tempo que falta, contando ao vivo no cartão e no rodapé
			e["tmp"] = GunSkin.left_text(k)
			e["left"] = func() -> int: return GunSkin.left(k)
		more.append(e)
	var order := ["lendario", "epico", "raro", "comum"]
	more.sort_custom(func(a, b): return order.find(a.rar) < order.find(b.rar))
	out.append_array(more)
	if rar != "":
		out = out.filter(func(e): return e.rar == rar)
	return out

func _fill() -> void:
	for c in _grid.get_children():
		c.queue_free()
	for c in _empty.get_children():
		c.queue_free()
	var w := _box.size.x
	var skins := weapon != ""
	_tabs.visible = skins
	var top := 114.0 if skins else 66.0
	_scroll.position = Vector2(10, top)
	_scroll.size = Vector2(w - 20, _box.size.y - top - 10)
	_empty.position = _scroll.position
	_empty.size = _scroll.size
	_draw_head()
	if skins:
		_grid.columns = 4
		var L := _skins(weapon)
		var cw := (_scroll.size.x - 3 * 10.0 - 8.0) / 4.0
		for e in L:
			_card(e, Vector2(cw, cw * 1.12))
		if L.is_empty():
			var s := 92.0
			DZUI.icon(_empty, "rifle", Vector2((_empty.size.x - s) * 0.5, _empty.size.y * 0.5 - s), s, Color(1, 1, 1, 0.14))
			var l := DZUI.label(_empty, "NENHUM ITEM", Vector2(0, _empty.size.y * 0.5 + 10), 30, Color(1, 1, 1, 0.3), true)
			l.size = Vector2(_empty.size.x, 40)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		_grid.columns = 2
		var cw := (_scroll.size.x - 10.0 - 8.0) / 2.0
		for wid in DZItems.weapons_of(cat):
			_wcard(String(wid), Vector2(cw, cw * 0.56))
	_foot_draw()

## topo do painel: o nome da categoria (lista) ou voltar + o nome da arma (grade de skins)
func _draw_head() -> void:
	for c in _head.get_children():
		c.queue_free()
	var w := _head.size.x
	var right := ""
	var rcol := Color(1, 1, 1, 0.55)
	if weapon == "":
		DZUI.label(_head, _cat_name(cat), Vector2(18, 4), 36, Color.WHITE, true)
		right = Game.t("%d ARMAS") % DZItems.weapons_of(cat).size()
	else:
		var b := Panel.new()
		b.position = Vector2(10, 8)
		b.size = Vector2(58, 44)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.07)
		sb.skew = Vector2(-0.12, 0)
		sb.border_color = RED
		sb.border_width_left = 3
		b.add_theme_stylebox_override("panel", sb)
		_head.add_child(b)
		DZUI.icon(b, "back", Vector2(15, 8), 28)
		DZUI.hit(b, _back, "fechar")
		var t := DZUI.label(_head, String(DZItems.WEAPONS[weapon].name), Vector2(82, 4), 36, Color.WHITE, true)
		DZUI.label(_head, _cat_name(cat), Vector2(94 + t.get_minimum_size().x, 22), 16, Color(1, 1, 1, 0.45), false, true)
		var n := _owned(weapon).size()
		right = _skins_text(n)
		if n > 0:
			rcol = YEL
	var r := DZUI.label(_head, right, Vector2(0, 20), 17, rcol, false, true)
	r.size = Vector2(w - 18, 26)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var ln := ColorRect.new()
	ln.color = LINE
	ln.position = Vector2(10, 57)
	ln.size = Vector2(w - 20, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.add_child(ln)

## foto (arma ou skin) encaixada no retângulo, sem esticar; reduzida com mipmaps (fica lisa pequena)
func _pic(parent: Control, path: String, pos: Vector2, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path) if ResourceLoader.exists(path) else null
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.position = pos
	t.size = size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

## fundo dos cartões: degradê de baixo para cima
func _grad(size: Vector2, top: Color, bottom: Color) -> TextureRect:
	var bg := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, top)
	g.set_color(1, bottom)
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg

## cartão de uma arma na lista da categoria: a foto (com a skin equipada), o nome e quantas skins o jogador tem
func _wcard(w: String, size: Vector2) -> void:
	var eq := GunSkin.equipped(w)
	var n := _owned(w).size()
	var it: Dictionary = GunSkin.info(eq)
	var col: Color = RAR[String(it.get("rar", "comum"))][1] if eq != "" else GRAY
	var c := Control.new()
	c.custom_minimum_size = size
	c.clip_contents = true
	_grid.add_child(c)
	c.add_child(_grad(size, Color(0.075, 0.08, 0.095), Color(col.r * 0.4, col.g * 0.4, col.b * 0.4) if eq != "" else Color(0.11, 0.12, 0.14)))
	var glow := DZUI.icon(c, "rarity", Vector2(size.x * 0.5 - size.y * 0.42, size.y * 0.0), size.y * 0.84, Color(col.r, col.g, col.b, 0.1))
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic(c, String(it.icon) if eq != "" else FOTO % w, Vector2(14, 10), Vector2(size.x - 28, size.y - 54))
	var band := ColorRect.new()
	band.color = Color(0, 0, 0, 0.55)
	band.position = Vector2(0, size.y - 40)
	band.size = Vector2(size.x, 40)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(band)
	var nm := DZUI.label(c, String(DZItems.WEAPONS[w].name), Vector2(12, size.y - 40), 23, Color.WHITE, true)
	nm.size = Vector2(size.x * 0.62, 40)
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var sk := DZUI.label(c, _skins_text(n), Vector2(0, size.y - 40), 14, YEL if n > 0 else Color(1, 1, 1, 0.45), false, true)
	sk.size = Vector2(size.x - 12, 40)
	sk.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var rb := ColorRect.new()
	rb.color = col
	rb.position = Vector2(0, size.y - 3)
	rb.size = Vector2(size.x, 3)
	rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(rb)
	# skin equipada: o nome dela no canto de cima, na cor da raridade
	if eq != "":
		var tg := DZUI.label(c, String(it.name), Vector2(10, 6), 13, col.lightened(0.25), false, true)
		tg.clip_text = true
		tg.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tg.size = Vector2(size.x - 20, 20)
	# a arma da vitrine fica com a borda amarela
	var fr := Panel.new()
	fr.size = size
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	var on := w == shown
	sb.border_color = YEL if on else Color(col.r, col.g, col.b, 0.35)
	sb.set_border_width_all(3 if on else 1)
	sb.shadow_color = Color(YEL.r, YEL.g, YEL.b, 0.3) if on else Color(0, 0, 0, 0)
	sb.shadow_size = 8 if on else 0
	fr.add_theme_stylebox_override("panel", sb)
	c.add_child(fr)
	DZUI.hit(c, func(): _open(w), "abrir")
	if eq != "":
		Nuvem.no_cartao(c, Rect2(Vector2(14, 10), Vector2(size.x - 28, size.y - 54)), ["arma:" + eq], Callable(), 48.0)

## cartão de uma skin (o mesmo do inventário): raridade, foto, nome, tempo que falta (temporária) e a marca de equipada
func _card(e: Dictionary, size: Vector2) -> void:
	var col: Color = RAR[e.rar][1]
	var c := Control.new()
	c.custom_minimum_size = size
	c.clip_contents = true
	_grid.add_child(c)
	c.add_child(_grad(size, Color(0.06, 0.065, 0.08), Color(col.r * 0.55, col.g * 0.55, col.b * 0.55)))
	var glow := DZUI.icon(c, "rarity", Vector2(size.x * 0.15, size.y * 0.1), size.x * 0.7, Color(col.r, col.g, col.b, 0.12))
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic(c, String(e.icon), Vector2(8, 10), Vector2(size.x - 16, size.y - 48))
	var band := ColorRect.new()
	band.color = Color(0, 0, 0, 0.55)
	band.position = Vector2(0, size.y - 34)
	band.size = Vector2(size.x, 34)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(band)
	var nm := DZUI.label(c, String(e.name), Vector2(8, size.y - 32), 14, Color.WHITE, false, true)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size = Vector2(size.x - 16, 28)
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var rb := ColorRect.new()
	rb.color = col
	rb.position = Vector2(0, size.y - 4)
	rb.size = Vector2(size.x, 4)
	rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(rb)
	if String(e.get("excl", "")) != "":
		# exclusiva de passe: faixa vermelha em cima do nome
		var xb := ColorRect.new()
		xb.color = Color(0.6, 0.04, 0.03, 0.92)
		xb.position = Vector2(0, size.y - 53)
		xb.size = Vector2(size.x, 19)
		xb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(xb)
		var xl := DZUI.label(xb, String(e.excl), Vector2.ZERO, 11, Color(1.0, 0.9, 0.86), false, true)
		xl.size = Vector2(size.x, 19)
		xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		xl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(xl, size.x - 8, 0.7)
	var fr := Panel.new()
	fr.size = size
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	var picked: bool = sel == String(e.id)
	sb.border_color = YEL if picked else Color(col.r, col.g, col.b, 0.55)
	sb.set_border_width_all(3 if picked else 1)
	sb.shadow_color = Color(YEL.r, YEL.g, YEL.b, 0.35) if picked else Color(0, 0, 0, 0)
	sb.shadow_size = 8 if picked else 0
	fr.add_theme_stylebox_override("panel", sb)
	c.add_child(fr)
	if e.has("tmp"):
		var tb := ColorRect.new()
		tb.color = Color(0, 0, 0, 0.6)
		tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(tb)
		DZUI.icon(tb, "clock", Vector2(4, 3), 16, YEL)
		var tl := DZUI.label(tb, String(e.tmp), Vector2(24, 0), 14, YEL, true)
		tb.size = Vector2(tl.get_minimum_size().x + 30, 22)
		tb.position = Vector2(size.x - tb.size.x - 4, 4)
		if e.has("left"):
			TS.live(tl, e.left, Callable(), _tmp_done, tb, 30.0)
	if e.on:
		var tri := Polygon2D.new()
		tri.polygon = PackedVector2Array([Vector2(0, 0), Vector2(42, 0), Vector2(0, 42)])
		tri.color = RED
		c.add_child(tri)
		DZUI.icon(c, "check", Vector2(3, 3), 18)
	DZUI.hit(c, func(): _pick(e))
	var sid := String(e.id)
	if sid != "":
		# skin ainda não baixada: a nuvem no meio da foto (tocar nela baixa; no resto do cartão, prova como sempre)
		Nuvem.no_cartao(c, Rect2(Vector2(8, 10), Vector2(size.x - 16, size.y - 48)), ["arma:" + sid], func(): _vit_redo(), 52.0)

## tocou numa arma da lista: ela vai para a vitrine e abre a grade com as skins dela
func _open(w: String) -> void:
	weapon = w
	sel = GunSkin.equipped(w)
	rar = ""
	_paint_rtabs()
	_display(w, sel)
	_scroll.scroll_vertical = 0
	_fill()

## volta para a lista das armas da categoria (desfaz a prova)
func _back() -> void:
	weapon = ""
	sel = ""
	rar = ""
	_paint_rtabs()
	_display(shown, GunSkin.equipped(shown))
	_scroll.scroll_vertical = 0
	_fill()

## tocou numa skin: escolhe e mostra na vitrine
func _pick(e: Dictionary) -> void:
	sel = String(e.id)
	_display(weapon, sel)
	_refresh_cards()
	_foot_draw()

## uma skin temporária venceu com a tela aberta: some da grade e a arma volta para o visual que ficou equipado
func _tmp_done() -> void:
	if weapon != "" and _cur().is_empty():
		sel = GunSkin.equipped(weapon)
		_display(weapon, sel)
	elif weapon == "" and shown != "":
		_display(shown, GunSkin.equipped(shown))
	_draw_head()
	_refresh_cards()
	_foot_draw()

func _refresh_cards() -> void:
	var y := _scroll.scroll_vertical
	for c in _grid.get_children():
		c.queue_free()
	if weapon == "":
		var cw := (_scroll.size.x - 10.0 - 8.0) / 2.0
		for wid in DZItems.weapons_of(cat):
			_wcard(String(wid), Vector2(cw, cw * 0.56))
	else:
		var cw := (_scroll.size.x - 3 * 10.0 - 8.0) / 4.0
		for e in _skins(weapon):
			_card(e, Vector2(cw, cw * 1.12))
	_scroll.set_deferred("scroll_vertical", y)

func _cur() -> Dictionary:
	for e in _skins(weapon):
		if String(e.id) == sel:
			return e
	return {}

# ---------------- rodapé: a skin escolhida + EQUIPAR (na lista: a arma da vitrine) ----------------
func _foot_draw() -> void:
	for c in _foot.get_children():
		c.queue_free()
	var w := _foot.size.x
	if weapon == "":
		if shown == "":
			return
		var eq := GunSkin.equipped(shown)
		var it: Dictionary = GunSkin.info(eq)
		var col: Color = RAR[String(it.get("rar", "comum"))][1] if eq != "" else GRAY
		var p := _info(Vector2(w, 76), col)
		DZUI.label(p, String(DZItems.WEAPONS[shown].name), Vector2(16, 6), 24, Color.WHITE, true)
		DZUI.icon(p, "rarity", Vector2(16, 46), 14, col)
		var d := DZUI.label(p, ("Skin equipada: " + String(it.name)) if eq != "" else "Visual original", Vector2(36, 42), 15, col if eq != "" else Color(1, 1, 1, 0.6), false, true)
		d.clip_text = true
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		d.size = Vector2(w - 60, 24)
		return
	var e := _cur()
	if e.is_empty():
		return
	var col: Color = RAR[e.rar][1]
	var info := _info(Vector2(w - 300, 76), col)
	DZUI.label(info, String(e.name), Vector2(16, 6), 24, Color.WHITE, true)
	DZUI.icon(info, "rarity", Vector2(16, 46), 14, col)
	var rl := DZUI.label(info, String(RAR[e.rar][0]), Vector2(36, 42), 15, col, false, true)
	var dx := maxf(130.0, 36.0 + DZUI.largura(rl) + 12.0)       # raridade comprida em outra língua empurra a descrição
	var d2 := DZUI.label(info, String(e.desc), Vector2(dx, 42), 14, Color(1, 1, 1, 0.6))
	d2.clip_text = true
	d2.size = Vector2(info.size.x - dx - 10, 24)
	d2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	DZUI.cabe(d2, d2.size.x, 0.75)
	if e.has("left"):
		var desc := String(e.desc)
		d2.add_theme_color_override("font_color", YEL)
		TS.live(d2, e.left, func(t: String) -> String: return Game.t("Temporária: some em %s. ") % t + Game.t(desc))
	if e.on:
		_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "EQUIPADO", false, func(): pass)
		return
	_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "EQUIPAR", true, func():
		GunSkin.equip(weapon, String(e.id))
		_draw_head()
		_refresh_cards()
		_foot_draw(), "confirmar")

func _info(size: Vector2, col: Color) -> Panel:
	var p := Panel.new()
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = INK
	sb.border_color = col
	sb.border_width_left = 5
	p.add_theme_stylebox_override("panel", sb)
	p.clip_contents = true
	_foot.add_child(p)
	return p

func _big_btn(pos: Vector2, size: Vector2, text: String, hot: bool, cb: Callable, som := "toque") -> void:
	var b := Panel.new()
	b.position = pos
	b.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED if hot else Color(0.12, 0.13, 0.15, 0.95)
	sb.skew = Vector2(0.22, 0)
	sb.border_color = Color(1, 0.55, 0.5) if hot else Color(1, 1, 1, 0.3)
	sb.border_width_top = 2
	sb.border_width_bottom = 4
	sb.shadow_color = Color(0.9, 0.1, 0.1, 0.4) if hot else Color(0, 0, 0, 0.3)
	sb.shadow_size = 10
	b.add_theme_stylebox_override("panel", sb)
	_foot.add_child(b)
	var l := DZUI.label(b, text, Vector2.ZERO, 34, Color.WHITE, true)
	l.size = size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(b, cb, som)

# ---------------- esquerda: a vitrine e os botões dela ----------------
## a arma w com a skin na vitrine (sozinha ou na mão do personagem)
func _display(w: String, skin: String) -> void:
	if w == "":
		return
	shown = w
	_vit_nuvem(skin)
	var key := view + ":" + w + ":" + skin
	if key == _shown_key:
		return
	_shown_key = key
	if _btns:
		_paint_btns()                  # faixa EXCLUSIVO e INSPECIONAR da skin mostrada
	if view == "personagem":
		show.show_armed(w, skin)
	else:
		show.show_weapon(w, skin)

## a vitrine escurecida, com a nuvem grande, enquanto a skin mostrada não foi baixada (por baixo dos botões)
func _vit_nuvem(skin: String) -> void:
	var id := ("arma:" + skin) if skin != "" else ""
	if id == _vit_id and is_instance_valid(_vit):
		return
	if is_instance_valid(_vit):
		_vit.queue_free()
	_vit = null
	_vit_id = id
	if id == "" or not Nuvem.falta([id]):
		return
	var h := Control.new()
	h.position = Vector2(16, 100)
	h.size = Vector2(_px - 28, _vs.y - 220)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(h)
	if _btns:
		root.move_child(h, _btns.get_index())
	_vit = h
	Nuvem.cobrir(h, [id], _vit_redo, true, 120.0)

## terminou de baixar uma skin: a vitrine mostra de novo (agora com a skin de verdade)
func _vit_redo() -> void:
	if _closing or shown == "":
		return
	_shown_key = ""
	_display(shown, _cur_skin())
	_refresh_cards()

## skin que está na vitrine agora (a da prova na grade, senão a equipada)
func _cur_skin() -> String:
	return sel if weapon != "" and weapon == shown else GunSkin.equipped(shown)

func _build_btns() -> void:
	_btns = Control.new()
	_btns.set_anchors_preset(Control.PRESET_FULL_RECT)
	_btns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_btns)
	_paint_btns()

func _paint_btns() -> void:
	for c in _btns.get_children():
		c.queue_free()
	var y := _vs.y - 92.0
	_vbtn(Vector2(22, y), Vector2(176, 66), "rifle", "ARMA", view == "arma", func(): _set_view("arma"))
	_vbtn(Vector2(210, y), Vector2(232, 66), "soldier", "PERSONAGEM", view == "personagem", func(): _set_view("personagem"))
	# mira: redondo, como o botão de mirar da partida (só a arma: olha pela mira; no personagem: ele mira)
	var s := 96.0
	var b := Panel.new()
	b.position = Vector2(_px - s - 30.0, y - s - 24.0)
	b.size = Vector2(s, s)
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED if aiming else Color(0.03, 0.035, 0.045, 0.7)
	sb.border_color = Color(1, 0.6, 0.55) if aiming else Color(1, 1, 1, 0.6)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(s * 0.5))
	sb.shadow_color = Color(0.9, 0.1, 0.1, 0.45) if aiming else Color(0, 0, 0, 0.35)
	sb.shadow_size = 10
	b.add_theme_stylebox_override("panel", sb)
	_btns.add_child(b)
	DZUI.icon(b, "aim", Vector2(s * 0.2, s * 0.2), s * 0.6)
	DZUI.hit(b, _aim)
	var sk := _cur_skin() if shown != "" else ""
	# skin exclusiva de passe: a faixa em cima da vitrine (fora da mira)
	var ex := GunSkin.excl_tag(sk)
	if ex != "" and not aiming:
		_tag(_btns, ex, Vector2(28, 100))
	# INSPECIONAR: em cima de ARMA / PERSONAGEM
	if GunSkin.inspecao(sk):
		_vbtn(Vector2(22, y - 80), Vector2(250, 62), "eye", "INSPECIONAR", false, _inspect)

## faixa da skin exclusiva (gun_skin.gd "excl"): vermelha, com o texto claro
func _tag(parent: Control, t: String, pos: Vector2, fs := 16) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.6, 0.05, 0.04, 0.94)
	sb.skew = Vector2(0.2, 0)
	sb.border_color = Color(1.0, 0.45, 0.38)
	sb.border_width_bottom = 3
	sb.shadow_color = Color(0.9, 0.08, 0.05, 0.35)
	sb.shadow_size = 8
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var l := DZUI.label(p, t, Vector2(14, 0), fs, Color(1.0, 0.9, 0.86), false, true)
	var lw := DZUI.largura(l)
	p.position = pos
	p.size = Vector2(lw + 28, fs + 16)
	l.size = Vector2(lw, fs + 16)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p

func _vbtn(pos: Vector2, size: Vector2, ic: String, text: String, on: bool, cb: Callable) -> void:
	var b := Panel.new()
	b.position = pos
	b.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED if on else Color(0.03, 0.035, 0.045, 0.85)
	sb.skew = Vector2(0.2, 0)
	sb.border_color = Color(1, 0.55, 0.5) if on else Color(1, 1, 1, 0.22)
	sb.border_width_top = 1
	sb.border_width_bottom = 4 if on else 2
	sb.shadow_color = Color(0.9, 0.1, 0.1, 0.35) if on else Color(0, 0, 0, 0.3)
	sb.shadow_size = 8
	b.add_theme_stylebox_override("panel", sb)
	_btns.add_child(b)
	var s := size.y * 0.5
	DZUI.icon(b, ic, Vector2(24, (size.y - s) * 0.5), s)
	var l := DZUI.label(b, text, Vector2(24 + s + 12, 0), 26, Color.WHITE, true)
	l.size = Vector2(size.x - s - 40, size.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, size.x - s - 52)                 # línguas de palavra comprida (ОРУЖИЕ)
	DZUI.hit(b, cb, "aba")

## ARMA / PERSONAGEM: troca o que a vitrine mostra (sai da mira junto)
func _set_view(v: String) -> void:
	if v == view or show.busy():
		return
	view = v
	aiming = false
	_paint_btns()
	show.fade(func():
		show.sight_off()
		_shown_key = ""
		_display(shown, _cur_skin()))

## INSPECIONAR: a arma sozinha na vitrine dá uma volta com o surto de energia da skin (showroom.gd inspect); no
## personagem ou na mira, volta primeiro para a arma sozinha
func _inspect() -> void:
	if show.busy() or shown == "":
		return
	if view == "arma" and not aiming:
		show.inspect()
		return
	view = "arma"
	aiming = false
	_paint_btns()
	show.fade(func():
		show.sight_off()
		_shown_key = ""
		_display(shown, _cur_skin())
		show.inspect())

## botão de mira: olhar pela mira (ou voltar)
func _aim() -> void:
	if show.busy() or shown == "":
		return
	aiming = not aiming
	show.set_sight(aiming)
	_paint_btns()

## arrastar no espaço da vitrine (fora dos painéis e botões) gira o que está nela; na mira, olha em volta
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
			return
		var on: bool = e.pressed and e.position.x < _px and e.position.y > 80.0
		var idx: int = e.index if e is InputEventScreenTouch else 0
		if on:
			_drag = idx
		elif idx == _drag:
			_drag = -1
	elif (e is InputEventScreenDrag or e is InputEventMouseMotion) and _drag >= 0:
		if e is InputEventScreenDrag and (e as InputEventScreenDrag).index != _drag:
			return
		show.drag(e.relative)

func close() -> void:
	if _closing:
		return
	_closing = true
	if lobby:
		lobby.ui.visible = true
		lobby.set_process_input(true)
	get_viewport().disable_3d = false
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)

## saiu da árvore sem fechar (a fila achou a partida com a tela aberta): o desenho 3D volta a ser ligado
func _exit_tree() -> void:
	var vp := get_viewport()
	if vp:
		vp.disable_3d = false
