## LOJA (tela cheia), a mesma nos dois modos:
##  - Contra Squad (setup): abre pelo carrinho no quadrado antes da luta e nos primeiros segundos dela
##    (contra.gd, can_buy); vende tudo, pago com o dinheiro da rodada (cs.cash);
##  - Battle Royale (setup_br): as lojinhas do mapa (map_shops.gd), cada uma com o estoque sorteado na
##    partida, pago com Moedas DZ da mochila.
## Topo: LOJA, dinheiro e X. Abas ARMAS / EQUIPAMENTOS / CONSUMÍVEIS / ESPECIAIS. Os cartões rolam
## arrastando o dedo; tocar num cartão põe no carrinho (de novo: mais um, até o limite; o "-" tira).
## Embaixo: o carrinho com o total e FINALIZAR, que compra tudo de uma vez pagando o total.
extends CanvasLayer

const DZItems = preload("res://scripts/items.gd")
const YEL := Color(1.0, 0.79, 0.2)
const BG := Color(0.045, 0.055, 0.07, 1.0)
const CARD := Color(0.09, 0.105, 0.13, 1.0)
const RED := Color(0.95, 0.3, 0.25)
const TABS := [["arm", "ARMAS"], ["eq", "EQUIPAMENTOS"], ["con", "CONSUMÍVEIS"], ["esp", "ESPECIAIS"]]
## Contra Squad: preço de cada coisa (dinheiro da rodada)
const PRICE := {
	"rifle_assault_west": 1500, "rifle_assault_east": 1600, "rifle_battle_west": 1900, "rifle_battle_east": 1550,
	"smg_full_west": 1100, "smg_full_east": 1150, "smg_compact_east": 900, "smg_compact_west": 950,
	"shotgun_pump_east": 1000, "shotgun_pump_west": 800, "shotgun_auto_east": 1400, "shotgun_auto_west": 1800,
	"sniper_rifle_west": 2000, "sniper_rifle_east": 2100, "sniper_material_west": 3200, "sniper_material_east": 3000,
	"sniper_bolt_west": 2500,
	"pistol_compact_east": 200, "pistol_compact_west": 300, "pistol_full_east": 400, "pistol_full_west": 350,
	"colete1": 300, "colete2": 650, "colete3": 1100, "capacete1": 250, "capacete2": 550, "capacete3": 950,
	"bandagem": 150, "socorros": 450, "adrenalina": 900, "energetico": 300, "analgesico": 450, "granada": 350,
	"fumaca": 200, "atordoante": 250, "molotov": 300, "holo": 300, "luneta2": 400, "luneta3": 550, "silenciador": 350,
	"escudo": 1200,
}
const CS_EQUIP := ["colete1", "colete2", "colete3", "capacete1", "capacete2", "capacete3"]
const CS_CONS := ["bandagem", "socorros", "adrenalina", "energetico", "analgesico"]
## (sem a luneta tática: ela é só do Clássico/Ranqueada — chão, airdrop do pager e lojinha do mapa)
const CS_SPEC := ["granada", "fumaca", "atordoante", "molotov", "holo", "luneta2", "luneta3", "silenciador"]
const PACK := {"bandagem": 5}          # quantos vêm de uma vez
const AMMO_PRICE := 120                # Contra Squad: uma caixa de munição
const KIND_ORDER := ["rifle", "smg", "shotgun", "sniper", "pistol"]
const BADGE := {
	"rifle": ["FUZIL", Color(0.95, 0.55, 0.2)], "smg": ["SUBMETRALHADORA", Color(0.95, 0.55, 0.2)],
	"shotgun": ["ESCOPETA", Color(0.95, 0.55, 0.2)], "sniper": ["SNIPER", Color(0.85, 0.35, 1.0)],
	"pistol": ["PISTOLA", Color(0.95, 0.55, 0.2)], "vest": ["COLETE", Color(0.3, 0.62, 1.0)],
	"helmet": ["CAPACETE", Color(0.3, 0.62, 1.0)], "bag": ["MOCHILA", Color(0.3, 0.62, 1.0)],
	"heal": ["CURA", Color(0.4, 0.85, 0.4)], "boost": ["BEBIDA", Color(0.4, 0.85, 0.4)],
	"ammo": ["MUNIÇÃO", Color(0.85, 0.8, 0.5)], "throw": ["GRANADA", Color(0.95, 0.35, 0.3)], "shield": ["ESCUDO", Color(0.6, 0.66, 0.72)],
	"att": ["ACESSÓRIO", Color(0.85, 0.35, 1.0)], "tire": ["PNEU", Color(0.55, 0.58, 0.62)],
	"adren": ["ADRENALINA", Color(1.0, 0.45, 0.12)],
}

var mode := "cs"
var cs                    # contra.gd (Contra Squad)
var ms                    # map_shops.gd (Battle Royale)
var root: Control
var tab := "arm"
var cart := {}            # chave -> quantidade
var _coin: Texture2D
var _vs := Vector2(1280, 720)
var _tab_btns := {}
var _tab_cnt := {}
var cash_lb: Label
var time_lb: Label
var time_box: Control
var view: Control         # área dos cartões (corta o que passa)
var content: Control      # cartões (rola)
var _cards: Array = []    # [{"c": Panel, "key", "price", "max", "sel": Panel, "qty": Label, "minus": Control, "pill": Panel, "pl": Label}]
var cnt_lb: Label
var tot_lb: Label
var b_fin: Button
var b_clear: Button
var _scroll := 0.0
var _vel := 0.0
var _press := false
var _drag := false
var _p0 := Vector2.ZERO
var _s0 := 0.0
var _last_y := 0.0
var _max_scroll := 0.0

func setup(c) -> void:
	cs = c
	mode = "cs"
	_init_common()

func setup_br(m) -> void:
	ms = m
	mode = "br"
	_init_common()

func _init_common() -> void:
	layer = 11
	_coin = load("res://assets/ui/moeda_dz.png")
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	root.gui_input.connect(_on_input)
	add_child(root)

func _main():
	return cs.main if mode == "cs" else ms.main

func _player():
	return cs.player if mode == "cs" else ms.main.player

func is_open() -> bool:
	return root != null and root.visible

func toggle() -> void:
	if root.visible:
		close()
	elif _can():
		open()

func _can() -> bool:
	if mode == "cs":
		return cs.can_buy()
	return ms.near() >= 0

## aberta, os toques são só dela (não anda, não atira, não gira a câmera)
func open() -> void:
	cart.clear()
	tab = "arm"
	root.visible = true
	var hud = _main().hud
	if hud:
		hud.modal = root
	var P = _player()
	P.move_in = Vector2.ZERO
	P.set_sprint(false)
	if _main().gun:
		_main().gun.trigger = false
	_build()

func close() -> void:
	root.visible = false
	var hud = _main().hud
	if hud and hud.modal == root:
		hud.modal = null

# ---------------- dinheiro ----------------
func money() -> int:
	if mode == "cs":
		return int(cs.cash)
	return int(_player().inv.count("moedas"))

func _pay(v: int) -> void:
	if mode == "cs":
		cs.cash = int(cs.cash) - v
	else:
		_player().inv.take("moedas", v)

static func _money(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = Game.milhar() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out

# ---------------- o que está à venda ----------------
## [{key, price, max}] da aba (max = quantos dá para pôr no carrinho)
func _list(t: String) -> Array:
	var out := []
	if mode == "br":
		var st: Array = ms.shops[ms.current].stock
		for e in st:
			if _tab_of(String(e.key)) == t:
				out.append({"key": String(e.key), "price": int(e.price), "max": _cap(String(e.key), int(e.n))})
		out.sort_custom(func(a, b): return _order(a.key) < _order(b.key))
		return out
	var keys := []
	match t:
		"arm":
			for kd in KIND_ORDER:
				keys.append_array(DZItems.weapons_of(kd))
		"eq":
			keys = CS_EQUIP
		"con":
			keys = CS_CONS.duplicate()
			for cal in ["a556", "a545", "a762", "a9", "a45", "a12", "a50"]:
				keys.append("ammo:" + cal)
		"esp":
			keys = CS_SPEC
			if cs and cs.main and cs.main.has_method("sala") and cs.main.sala():
				keys = ["escudo"] + CS_SPEC          # sala personalizada: escudo de campo (um por jogador)
	for k in keys:
		var mx := 1
		if _type(k) in ["heal", "boost", "ammo", "throw"]:
			mx = 9
		out.append({"key": String(k), "price": _cs_price(String(k)), "max": _cap(String(k), mx)})
	return out

## item com limite por jogador (escudo, adrenalina: "max" em items.gd): só o que falta para o limite
func _cap(k: String, mx: int) -> int:
	var lim := int((DZItems.ITEMS.get(k, {}) as Dictionary).get("max", 0))
	if lim > 0 and _player():
		mx = mini(mx, maxi(0, lim - int(_player().inv.count(k))))
	return mx

func _cs_price(k: String) -> int:
	if k.begins_with("ammo:"):
		return AMMO_PRICE
	return int(PRICE.get(k, 500))

static func _type(k: String) -> String:
	if k.begins_with("ammo:"):
		return "ammo"
	if DZItems.WEAPONS.has(k):
		return String(DZItems.WEAPONS[k].kind)
	return String(DZItems.ITEMS[k].type)

static func _tab_of(k: String) -> String:
	var t := _type(k)
	if t in KIND_ORDER:
		return "arm"
	if t in ["vest", "helmet", "bag"]:
		return "eq"
	if t in ["heal", "boost", "ammo", "adren"]:
		return "con"
	return "esp"

static func _order(k: String) -> String:
	var t := _type(k)
	var i := KIND_ORDER.find(t)
	return "%02d%s" % [i if i >= 0 else 20 + ["vest", "helmet", "bag", "heal", "adren", "boost", "ammo", "throw", "shield", "tire", "att"].find(t), k]

func _name(k: String) -> String:
	if k.begins_with("ammo:"):
		return "Munição " + String(DZItems.CAL[k.substr(5)].name)
	if DZItems.WEAPONS.has(k):
		return String(DZItems.WEAPONS[k].name)
	return String(DZItems.ITEMS[k].name)

func _sub(k: String) -> String:
	if k.begins_with("ammo:"):
		return Game.t("Caixa com %d balas") % _ammo_n(k)
	if DZItems.WEAPONS.has(k):
		var W: Dictionary = DZItems.WEAPONS[k]
		return Game.t("%s  ·  pente de %d") % [String(DZItems.CAL[W.cal].name), int(W.mag)]
	var it: Dictionary = DZItems.ITEMS[k]
	match String(it.type):
		"vest", "helmet":
			return Game.t("Proteção nível %d  ·  %d de resistência") % [int(it.lv), int(it.hp)]
		"bag":
			return Game.t("Mais espaço  ·  nível %d") % int(it.lv)
		"heal":
			if k == "bandagem":
				return Game.t("%d unidades  ·  +%d de vida cada") % [int(PACK.get(k, 1)), int(it.hp)]
			return Game.t("Recupera %d de vida") % int(it.hp)
		"boost":
			return Game.t("Energia +%d") % int(it.boost)
		"throw":
			return "Arremessável"
		"shield":
			return "Monta no chão  ·  um por jogador"
		"tire":
			return "Troca o pneu furado do carro"
		"adren":
			return "Levanta sozinho quando cair  ·  uma por jogador"
		"att":
			if it.has("zmin"):
				return Game.t("Aproximação %dx a %dx") % [int(it.zmin), int(it.zoom)]   # luneta tática
			if it.has("zoom") and float(it.zoom) >= 2.0:
				return Game.t("Aproximação %dx") % int(it.zoom)
			return "Encaixa na arma"
	return ""

func _ammo_n(k: String) -> int:
	return int(DZItems.CAL[k.substr(5)].box)

func _icon_path(k: String) -> String:
	if k.begins_with("ammo:"):
		return "res://assets/icons/loot/ammo_%s.png" % k.substr(5)
	return "res://assets/icons/loot/%s.png" % k

func _total() -> int:
	var t := 0
	for tb in TABS:
		for e in _list(String(tb[0])):
			t += int(e.price) * int(cart.get(e.key, 0))
	return t

func _count() -> int:
	var n := 0
	for k in cart:
		n += int(cart[k])
	return n

# ---------------- montagem ----------------
func _sb(col: Color, r := 10, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(r)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.anti_aliasing = true
	return sb

func _label(parent: Control, t: String, pos: Vector2, sz: int, col := Color.WHITE, title := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", Game.font_title if title else Game.font_body)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = pos
	parent.add_child(l)
	return l

func _panel(parent: Control, pos: Vector2, sz: Vector2, sb: StyleBox) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p

func _tex(parent: Control, tex: Texture2D, pos: Vector2, sz: Vector2, col := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = pos
	t.size = sz
	t.modulate = col
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

func _button(parent: Control, pos: Vector2, sz: Vector2, col: Color, border: Color, cb: Callable, som := "toque") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.position = pos
	b.size = sz
	var n := _sb(col, 10, border, 2)
	var p := _sb(col.lightened(0.15), 10, border, 2)
	for s in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, n)
	b.add_theme_stylebox_override("pressed", p)
	DZUI.com_som(b, som)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _build() -> void:
	for c in root.get_children():
		c.queue_free()
	_tab_btns.clear()
	_tab_cnt.clear()
	_vs = root.get_viewport().get_visible_rect().size
	var W := _vs.x
	var H := _vs.y
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	# luz suave em cima
	var gl := _panel(root, Vector2(0, 0), Vector2(W, 150), _sb(Color(1.0, 0.79, 0.2, 0.05), 0))
	gl.size = Vector2(W, 76)
	# ---- topo: carrinho + LOJA, dinheiro (+), tempo (Contra Squad), X ----
	_tex(root, load("res://assets/icons/hud/cart.svg"), Vector2(26, 16), Vector2(42, 42), YEL)
	_label(root, "LOJA", Vector2(78, 8), 40, Color.WHITE, true)
	var xb := _button(root, Vector2(W - 70, 12), Vector2(52, 52), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.25), close, "fechar")
	_tex(xb, load("res://assets/icons/hud/close.svg"), Vector2(14, 14), Vector2(24, 24))
	var mw := 230.0
	var mb := _panel(root, Vector2(W - 90 - mw, 14), Vector2(mw, 48), _sb(Color(0, 0, 0, 0.45), 24, Color(1.0, 0.79, 0.2, 0.55), 2))
	_tex(mb, _coin, Vector2(8, 6), Vector2(36, 36))
	cash_lb = _label(mb, "0", Vector2(52, 6), 26, YEL, true)
	var plus := _panel(mb, Vector2(mw - 42, 6), Vector2(36, 36), _sb(YEL, 8))
	_panel(plus, Vector2(8, 16), Vector2(20, 4), _sb(Color(0.1, 0.09, 0.06), 2))
	_panel(plus, Vector2(16, 8), Vector2(4, 20), _sb(Color(0.1, 0.09, 0.06), 2))
	time_box = _panel(root, Vector2(W - 90 - mw - 130, 14), Vector2(116, 48), _sb(Color(0, 0, 0, 0.45), 24, Color(1, 1, 1, 0.2), 2))
	_tex(time_box, load("res://assets/icons/clock.svg"), Vector2(10, 10), Vector2(28, 28))
	time_lb = _label(time_box, "0:00", Vector2(44, 8), 24, Color.WHITE, true)
	time_box.visible = mode == "cs"
	# ---- abas ----
	var ty := 76.0
	_panel(root, Vector2(0, ty + 58), Vector2(W, 2), _sb(Color(1, 1, 1, 0.1), 0))
	var tw := minf(270.0, (W - 40.0) / TABS.size())
	for i in TABS.size():
		var key := String(TABS[i][0])
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.flat = true
		b.position = Vector2(20 + i * tw, ty)
		b.size = Vector2(tw, 60)
		var e := StyleBoxEmpty.new()
		for s in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(s, e)
		DZUI.com_som(b, "aba")
		b.pressed.connect(func(): _set_tab(key))
		root.add_child(b)
		var l := _label(b, String(TABS[i][1]), Vector2(0, 14), 22, Color.WHITE, true)
		l.size = Vector2(tw, 30)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var line := _panel(b, Vector2(tw * 0.15, 54), Vector2(tw * 0.7, 5), _sb(YEL, 3))
		var cn := _panel(b, Vector2(tw - 40, 6), Vector2(30, 24), _sb(YEL, 12))
		var cl := _label(cn, "0", Vector2(0, 0), 16, Color(0.1, 0.09, 0.06), true)
		cl.size = Vector2(30, 24)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tab_btns[key] = [b, l, line]
		_tab_cnt[key] = [cn, cl]
	# ---- cartões (rolam arrastando) ----
	view = Control.new()
	view.position = Vector2(0, ty + 66)
	view.size = Vector2(W, H - (ty + 66) - 92)
	view.clip_contents = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(view)
	content = Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(content)
	# ---- carrinho embaixo ----
	var fb := _panel(root, Vector2(0, H - 92), Vector2(W, 92), _sb(Color(0.03, 0.035, 0.045, 1.0), 0))
	_panel(fb, Vector2(0, 0), Vector2(W, 2), _sb(Color(1.0, 0.79, 0.2, 0.35), 0))
	var ci := _panel(fb, Vector2(24, 16), Vector2(60, 60), _sb(Color(1, 1, 1, 0.06), 30, Color(1, 1, 1, 0.2), 2))
	_tex(ci, load("res://assets/icons/hud/cart.svg"), Vector2(12, 12), Vector2(36, 36))
	var cb := _panel(ci, Vector2(38, -6), Vector2(30, 26), _sb(RED, 13))
	cnt_lb = _label(cb, "0", Vector2(0, 0), 17, Color.WHITE, true)
	cnt_lb.size = Vector2(30, 26)
	cnt_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(fb, "TOTAL", Vector2(104, 14), 17, Color(1, 1, 1, 0.6), true)
	_tex(fb, _coin, Vector2(104, 42), Vector2(32, 32))
	tot_lb = _label(fb, "0", Vector2(142, 38), 30, YEL, true)
	b_fin = _button(fb, Vector2(W - 290, 14), Vector2(266, 64), YEL, Color(1, 0.9, 0.55), _finish, "")
	var fl := _label(b_fin, "FINALIZAR", Vector2(0, 14), 28, Color(0.1, 0.09, 0.06), true)
	fl.size = Vector2(266, 36)
	fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_clear = _button(fb, Vector2(W - 470, 14), Vector2(166, 64), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.3), func():
		cart.clear()
		_refresh())
	var cl2 := _label(b_clear, "LIMPAR", Vector2(0, 16), 24, Color(1, 1, 1, 0.85), true)
	cl2.size = Vector2(166, 32)
	cl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fill()

func _set_tab(k: String) -> void:
	tab = k
	_fill()

## cartões da aba
func _fill() -> void:
	for c in content.get_children():
		c.queue_free()
	_cards.clear()
	_scroll = 0.0
	_vel = 0.0
	var W := _vs.x
	var cols := maxi(2, int((W - 32.0) / 240.0))
	var gap := 14.0
	var cw := (W - 40.0 - gap * (cols - 1)) / cols
	var ch := 262.0
	var L := _list(tab)
	for i in L.size():
		var pos := Vector2(20 + (i % cols) * (cw + gap), 8 + (i / cols) * (ch + gap))
		_card(L[i], pos, Vector2(cw, ch))
	var rows := int(ceil(L.size() / float(cols)))
	content.size = Vector2(W, 16 + rows * (ch + gap))
	_max_scroll = maxf(0.0, content.size.y - view.size.y)
	if L.is_empty():
		var e := _label(content, "ESGOTADO", Vector2(0, 80), 26, Color(1, 1, 1, 0.35), true)
		e.size = Vector2(W, 40)
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refresh()

func _card(e: Dictionary, pos: Vector2, sz: Vector2) -> void:
	var k := String(e.key)
	var t := _type(k)
	var bd: Array = BADGE.get(t, ["ITEM", YEL])
	var c := _panel(content, pos, sz, _sb(CARD, 12, Color(1, 1, 1, 0.08), 2))
	# imagem com luz atrás
	var lite := _panel(c, Vector2(10, 10), Vector2(sz.x - 20, 118), _sb(Color(bd[1].r, bd[1].g, bd[1].b, 0.1), 10))
	lite.self_modulate = Color(1, 1, 1, 1)
	if ResourceLoader.exists(_icon_path(k)):
		_tex(c, load(_icon_path(k)), Vector2(18, 22), Vector2(sz.x - 36, 100))
	# selo da categoria
	var bl := Label.new()
	bl.text = String(bd[0])
	bl.add_theme_font_override("font", Game.font_title)
	bl.add_theme_font_size_override("font_size", 13)
	bl.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
	var bw := bl.get_theme_font("font").get_string_size(Game.t(bl.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16
	var bp := _panel(c, Vector2(10, 10), Vector2(bw, 22), _sb(bd[1], 6))
	bl.position = Vector2(8, 1)
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bp.add_child(bl)
	# quantos restam (loja do mapa)
	if mode == "br" and int(e.max) > 1:
		var rl := _label(c, Game.t("x%d") % int(e.max), Vector2(sz.x - 52, 100), 16, Color(1, 1, 1, 0.6), true)
		rl.size = Vector2(40, 22)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var nl := _label(c, _name(k), Vector2(14, 134), 21, Color.WHITE, true)
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nl.size = Vector2(sz.x - 28, 28)
	var sl := _label(c, _sub(k), Vector2(14, 164), 15, Color(1, 1, 1, 0.55))
	sl.clip_text = true
	sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sl.size = Vector2(sz.x - 28, 22)
	_tex(c, _coin, Vector2(14, 200), Vector2(26, 26))
	var prl := _label(c, _money(int(e.price)), Vector2(46, 196), 24, YEL, true)
	# botão de pôr no carrinho (o cartão inteiro responde ao toque)
	var pill := _panel(c, Vector2(sz.x - 112, 196), Vector2(100, 40), _sb(Color(1, 1, 1, 0.08), 8, Color(1, 1, 1, 0.25), 2))
	var pll := _label(pill, "", Vector2(0, 7), 17, Color.WHITE, true)
	pll.size = Vector2(100, 22)
	pll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# selecionado: borda amarela, quantidade e "-" para tirar
	var sel := _panel(c, Vector2.ZERO, sz, _sb(Color(1.0, 0.79, 0.2, 0.08), 12, YEL, 3))
	var qb := _panel(sel, Vector2(sz.x - 50, 8), Vector2(42, 42), _sb(YEL, 21))
	var ql := _label(qb, "1", Vector2(0, 6), 22, Color(0.1, 0.09, 0.06), true)
	ql.size = Vector2(42, 30)
	ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var mn := _panel(sel, Vector2(sz.x - 100, 8), Vector2(42, 42), _sb(Color(0, 0, 0, 0.7), 21, Color(1, 1, 1, 0.6), 2))
	_panel(mn, Vector2(11, 19), Vector2(20, 4), _sb(Color.WHITE, 2))
	_cards.append({"c": c, "key": k, "price": int(e.price), "max": int(e.max), "sel": sel, "qty": ql, "minus": mn,
		"pill": pill, "pl": pll, "prl": prl})

func _refresh() -> void:
	if content == null:
		return
	var m := money()
	for c in _cards:
		var q := int(cart.get(c.key, 0))
		(c.sel as Panel).visible = q > 0
		(c.qty as Label).text = str(q)
		(c.minus as Panel).visible = q > 0 and int(c.max) > 1
		var full: bool = q >= int(c.max)
		(c.pl as Label).text = "NO CARRINHO" if q > 0 and full else ("ADICIONAR" if q == 0 else "MAIS 1")
		var psb: StyleBoxFlat = (c.pill as Panel).get_theme_stylebox("panel")
		psb.bg_color = YEL if q > 0 else Color(1, 1, 1, 0.08)
		(c.pl as Label).add_theme_color_override("font_color", Color(0.1, 0.09, 0.06) if q > 0 else Color.WHITE)
		(c.prl as Label).add_theme_color_override("font_color", YEL if int(c.price) <= m else RED)
	for tb in TABS:
		var k := String(tb[0])
		var on: bool = k == tab
		var B: Array = _tab_btns[k]
		(B[1] as Label).add_theme_color_override("font_color", YEL if on else Color(1, 1, 1, 0.55))
		(B[2] as Panel).visible = on
		var n := 0
		for e in _list(k):
			n += int(cart.get(e.key, 0))
		(_tab_cnt[k][0] as Panel).visible = n > 0
		(_tab_cnt[k][1] as Label).text = str(n)
	var tot := _total()
	cnt_lb.text = str(_count())
	tot_lb.text = _money(tot)
	tot_lb.add_theme_color_override("font_color", YEL if tot <= m else RED)
	var ok := tot > 0 and tot <= m
	b_fin.disabled = not ok
	b_fin.modulate = Color(1, 1, 1, 1.0 if ok else 0.4)
	b_clear.modulate = Color(1, 1, 1, 1.0 if tot > 0 else 0.4)
	cash_lb.text = _money(m)

func _process_dz(dt: float) -> void:
	if root == null or not root.visible:
		return
	if mode == "cs":
		if not cs.can_buy():
			close()
			return
		var s := int(ceil(cs.buy_left()))
		time_lb.text = "%d:%02d" % [s / 60, s % 60]
	cash_lb.text = _money(money())
	# rolagem com embalo depois de soltar
	if not _press and absf(_vel) > 1.0:
		_scroll = clampf(_scroll + _vel * dt, 0.0, _max_scroll)
		_vel *= pow(0.04, dt)
		if _scroll <= 0.0 or _scroll >= _max_scroll:
			_vel = 0.0
	if content:
		content.position.y = -_scroll

# ---------------- toque: arrastar rola, tocar põe no carrinho ----------------
func _on_input(ev: InputEvent) -> void:
	if view == null:
		return
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		if mb.pressed:
			if not Rect2(view.position, view.size).has_point(mb.position):
				return
			_press = true
			_drag = false
			_p0 = mb.position
			_s0 = _scroll
			_last_y = mb.position.y
			_vel = 0.0
		elif _press:
			_press = false
			if not _drag:
				_tap(mb.position)
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		var bi := (ev as InputEventMouseButton).button_index
		if bi == MOUSE_BUTTON_WHEEL_DOWN or bi == MOUSE_BUTTON_WHEEL_UP:
			_scroll = clampf(_scroll + (80.0 if bi == MOUSE_BUTTON_WHEEL_DOWN else -80.0), 0.0, _max_scroll)
	elif ev is InputEventMouseMotion and _press:
		var mm := ev as InputEventMouseMotion
		if not _drag and absf(mm.position.y - _p0.y) > 14.0:
			_drag = true
		if _drag:
			_scroll = clampf(_s0 - (mm.position.y - _p0.y), 0.0, _max_scroll)
			var dt := maxf(get_process_delta_time(), 0.008)
			_vel = lerpf(_vel, -(mm.position.y - _last_y) / dt, 0.5)
		_last_y = mm.position.y

func _tap(p: Vector2) -> void:
	var q := p - view.position + Vector2(0, _scroll)
	for c in _cards:
		var cp: Panel = c.c
		if not Rect2(cp.position, cp.size).has_point(q):
			continue
		var k := String(c.key)
		var n := int(cart.get(k, 0))
		var mn: Panel = c.minus
		if mn.visible and Rect2(cp.position + mn.position, mn.size).grow(6).has_point(q):
			n -= 1
		elif n < int(c.max):
			n += 1
		elif int(c.max) == 1:
			n = 0                     # item único: tocar de novo tira do carrinho
		if n <= 0:
			cart.erase(k)
		else:
			cart[k] = n
		_click()
		_refresh()
		return

func _click() -> void:
	var P = _player()
	if P and P.has_method("_play_sfx"):
		P._play_sfx(load("res://assets/sfx/armas/pegar.ogg"), 0.4, -14.0)

# ---------------- comprar ----------------
## compra tudo o que está no carrinho pagando o total
func _finish() -> void:
	var tot := _total()
	if tot <= 0 or tot > money() or not _can():
		DZUI.som("negado" if tot > 0 else "toque")
		return
	DZUI.som("comprar")
	var all := []
	for tb in TABS:
		for e in _list(String(tb[0])):
			var q := int(cart.get(e.key, 0))
			if q > 0:
				all.append([String(e.key), q])
	_pay(tot)
	for a in all:
		for i in int(a[1]):
			_give(String(a[0]))
		if mode == "br":
			for e in ms.shops[ms.current].stock:
				if String(e.key) == String(a[0]):
					e.n = int(e.n) - int(a[1])
			var st: Array = ms.shops[ms.current].stock
			for j in range(st.size() - 1, -1, -1):
				if int(st[j].n) <= 0:
					st.remove_at(j)
	cart.clear()
	var P = _player()
	if P and P.has_method("_play_sfx"):
		P._play_sfx(load("res://assets/sfx/armas/pegar.ogg"), 0.0, -2.0)
	_fill()

func _give(k: String) -> void:
	if mode == "br":
		_give_br(k)
	else:
		_give_cs(k)

## loja do mapa: segue as regras da mochila; o que não cabe cai no chão aos pés
func _give_br(k: String) -> void:
	var P = _player()
	var it := {"key": k, "n": 1}
	if DZItems.WEAPONS.has(k):
		it["mag"] = int(DZItems.WEAPONS[k].mag)
	elif k.begins_with("ammo:"):
		it["n"] = _ammo_n(k)
	else:
		it["n"] = int(PACK.get(k, 1))
	var got: int = P.receive(it)
	var left := int(it.n) - got
	if left > 0 and P.loot:
		var x := {}
		if it.has("mag"):
			x["mag"] = it.mag
		P.loot.add(k, left, P.drop_pos(), randf() * TAU, x)

## Contra Squad: armas com o pente cheio e mais 3 pentes; colete e capacete vestem na hora
func _give_cs(k: String) -> void:
	var P = cs.player
	var inv = P.inv
	var gun = cs.main.gun
	if DZItems.WEAPONS.has(k):
		var W: Dictionary = DZItems.WEAPONS[k]
		var slot: int = inv.free_slot(k)
		if slot < 0:
			if W.kind == "pistol":
				slot = 2
			else:
				slot = inv.hand if inv.hand == 0 or inv.hand == 1 else 0
		inv.slots[slot] = {"id": k, "mag": int(W.mag), "att": {}}
		inv.add("ammo:" + String(W.cal), int(W.mag) * 3)
		if gun:
			if inv.hand == slot:
				gun.refresh()
			else:
				gun.equip(slot)
	elif k.begins_with("ammo:"):
		var cal := k.substr(5)
		var n := _ammo_n(k)
		for s in inv.slots:
			if s != null and String(DZItems.WEAPONS[s.id].cal) == cal:
				n = maxi(n, int(DZItems.WEAPONS[s.id].mag))
		inv.add(k, n)
	else:
		var it: Dictionary = DZItems.ITEMS[k]
		match String(it.type):
			"helmet":
				inv.helmet = k
				inv.helmet_hp = float(it.hp)
			"vest":
				inv.vest = k
				inv.vest_hp = float(it.hp)
			"att":
				# encaixa na arma da mão se couber; senão vai para a mochila
				var w = inv.slots[inv.hand] if inv.hand >= 0 else null
				var sl := String(it.slot)
				if w != null and DZItems.att_fits(String(w.id), k) and not (w.att as Dictionary).has(sl):
					w.att[sl] = k
					if gun:
						gun.refresh()
				else:
					inv.add(k, 1)
			_:
				inv.add(k, int(PACK.get(k, 1)))

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("lojas", t0)
