## Loja do Contra Squad: abre pelo botão do carrinho. Só funciona no quadrado antes da luta começar e
## nos primeiros segundos da luta (contra.gd, can_buy). Compra armas (com o pente cheio e mais 3 pentes),
## colete, capacete, kits, granadas, mira holográfica e munição das armas que você tem.
extends CanvasLayer

const DZItems = preload("res://scripts/items.gd")
const YEL := Color(1.0, 0.79, 0.2)
const BG := Color(0.06, 0.07, 0.09, 0.94)
const CATS := [["rifle", "FUZIS"], ["smg", "SUBMETRALHADORAS"], ["shotgun", "ESCOPETAS"], ["sniper", "SNIPERS"],
	["pistol", "PISTOLAS"], ["equip", "EQUIPAMENTO"], ["item", "ITENS"]]
## preço de cada coisa (dinheiro da partida)
const PRICE := {
	"rifle_assault_west": 1500, "rifle_assault_east": 1600, "rifle_battle_west": 1900, "rifle_battle_east": 1550,
	"smg_full_west": 1100, "smg_full_east": 1150, "smg_compact_east": 900, "smg_compact_west": 950,
	"shotgun_pump_east": 1000, "shotgun_pump_west": 800, "shotgun_auto_east": 1400, "shotgun_auto_west": 1800,
	"sniper_rifle_west": 2000, "sniper_rifle_east": 2100, "sniper_material_west": 3200, "sniper_material_east": 3000,
	"pistol_compact_east": 200, "pistol_compact_west": 300, "pistol_full_east": 400, "pistol_full_west": 350,
	"colete1": 300, "colete2": 650, "colete3": 1100, "capacete1": 250, "capacete2": 550, "capacete3": 950,
	"bandagem": 150, "socorros": 450, "kit_medico": 800, "energetico": 300, "granada": 350, "fumaca": 200,
	"atordoante": 250, "holo": 300, "luneta2": 400, "silenciador": 350,
}
const EQUIP := ["colete1", "colete2", "colete3", "capacete1", "capacete2", "capacete3"]
const ITEMS := ["bandagem", "socorros", "kit_medico", "energetico", "granada", "fumaca", "atordoante", "holo", "luneta2", "silenciador"]
const PACK := {"bandagem": 5}          # quantos vêm de uma vez
const AMMO_PRICE := 120                # um pente de munição a mais

var cs                    # contra.gd
var root: Control
var panel: Panel
var grid: GridContainer
var cash_lb: Label
var time_lb: Label
var cat := "rifle"
var _cat_btns := {}
var _cards: Array = []    # [{"b": Button, "key": String, "price": int}]
var _coin: Texture2D

func setup(c) -> void:
	cs = c
	layer = 11
	_coin = load("res://assets/ui/moeda_dz.png")
	_build()
	root.visible = false

func is_open() -> bool:
	return root.visible

func toggle() -> void:
	if root.visible:
		close()
	elif cs.can_buy():
		open()

## aberta, os toques são só dela (não anda, não atira, não gira a câmera)
func open() -> void:
	root.visible = true
	var hud = cs.main.hud
	if hud:
		hud.modal = root
	cs.player.move_in = Vector2.ZERO
	cs.player.set_sprint(false)
	if cs.main.gun:
		cs.main.gun.trigger = false
	_fill()

func close() -> void:
	root.visible = false
	var hud = cs.main.hud
	if hud and hud.modal == root:
		hud.modal = null

func _process(_dt: float) -> void:
	if not root.visible:
		return
	if not cs.can_buy():
		close()
		return
	cash_lb.text = _money(int(cs.cash))
	var s := int(ceil(cs.buy_left()))
	time_lb.text = "%d:%02d" % [s / 60, s % 60]
	for c in _cards:
		(c.b as Button).modulate = Color(1, 1, 1, 1.0 if int(cs.cash) >= int(c.price) else 0.4)

static func _money(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

# ---------------- montagem ----------------
func _sb(col: Color, r := 10, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(r)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.anti_aliasing = true
	return sb

func _label(t: String, sz: int, col := Color.WHITE, title := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", Game.font_title if title else Game.font_body)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	panel = Panel.new()
	panel.add_theme_stylebox_override("panel", _sb(BG, 16, Color(1, 1, 1, 0.12), 2))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.size = Vector2(1060, 600)
	panel.position = -panel.size * 0.5
	root.add_child(panel)
	# topo: carrinho + LOJA, tempo para comprar, dinheiro, fechar
	var cart := TextureRect.new()
	cart.texture = load("res://assets/icons/hud/cart.svg")
	cart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cart.position = Vector2(24, 18)
	cart.size = Vector2(40, 40)
	cart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(cart)
	var tl := _label("LOJA", 34, YEL, true)
	tl.position = Vector2(74, 14)
	panel.add_child(tl)
	time_lb = _label("0:00", 26, Color.WHITE)
	time_lb.position = Vector2(470, 20)
	panel.add_child(time_lb)
	var coin := TextureRect.new()
	coin.texture = _coin
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.position = Vector2(760, 20)
	coin.size = Vector2(34, 34)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(coin)
	cash_lb = _label("0", 28, YEL)
	cash_lb.position = Vector2(802, 18)
	panel.add_child(cash_lb)
	var x := Button.new()
	x.focus_mode = Control.FOCUS_NONE
	x.icon = load("res://assets/icons/hud/close.svg")
	x.expand_icon = true
	x.position = Vector2(panel.size.x - 66, 14)
	x.size = Vector2(48, 48)
	x.add_theme_stylebox_override("normal", _sb(Color(1, 1, 1, 0.08), 24))
	x.add_theme_stylebox_override("hover", _sb(Color(1, 1, 1, 0.08), 24))
	x.add_theme_stylebox_override("pressed", _sb(Color(1, 1, 1, 0.2), 24))
	x.pressed.connect(close)
	panel.add_child(x)
	# esquerda: categorias
	var y := 84.0
	for c in CATS:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = String(c[1])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", Game.font_title)
		b.add_theme_font_size_override("font_size", 19)
		b.position = Vector2(18, y)
		b.size = Vector2(236, 62)
		var key := String(c[0])
		b.pressed.connect(func(): _set_cat(key))
		panel.add_child(b)
		_cat_btns[key] = b
		y += 70.0
	# direita: cartões com rolagem
	var sc := ScrollContainer.new()
	sc.position = Vector2(272, 84)
	sc.size = Vector2(panel.size.x - 290, panel.size.y - 100)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	sc.add_child(grid)
	_style_cats()

func _style_cats() -> void:
	for k in _cat_btns:
		var b: Button = _cat_btns[k]
		var on: bool = k == cat
		var sb := _sb(Color(1.0, 0.79, 0.2, 0.95) if on else Color(1, 1, 1, 0.06), 10)
		sb.content_margin_left = 16
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		var fc := Color(0.1, 0.09, 0.06) if on else Color(1, 1, 1, 0.9)
		b.add_theme_color_override("font_color", fc)
		b.add_theme_color_override("font_hover_color", fc)
		b.add_theme_color_override("font_pressed_color", fc)

func _set_cat(k: String) -> void:
	cat = k
	_style_cats()
	_fill()

## cartões da categoria
func _fill() -> void:
	for c in grid.get_children():
		c.queue_free()
	_cards.clear()
	var keys := []
	if cat == "equip":
		keys = EQUIP
	elif cat == "item":
		keys = ITEMS.duplicate()
		# munição das armas que você tem
		var cals := {}
		for s in cs.player.inv.slots:
			if s != null:
				cals[String(DZItems.WEAPONS[s.id].cal)] = true
		for cal in cals:
			keys.append("ammo:" + String(cal))
	else:
		keys = DZItems.weapons_of(cat)
	for k in keys:
		_card(String(k))

func _price(k: String) -> int:
	if k.begins_with("ammo:"):
		return AMMO_PRICE
	return int(PRICE.get(k, 500))

func _name(k: String) -> String:
	if k.begins_with("ammo:"):
		var cal := k.substr(5)
		return "Munição " + String(DZItems.CAL[cal].name)
	if DZItems.WEAPONS.has(k):
		return String(DZItems.WEAPONS[k].name)
	return String(DZItems.ITEMS[k].name)

func _icon_path(k: String) -> String:
	if k.begins_with("ammo:"):
		return "res://assets/icons/loot/ammo_%s.png" % k.substr(5)
	return "res://assets/icons/loot/%s.png" % k

func _card(k: String) -> void:
	var price := _price(k)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(240, 150)
	var sn := _sb(Color(1, 1, 1, 0.06), 12, Color(1, 1, 1, 0.1), 1)
	var sp := _sb(Color(1.0, 0.79, 0.2, 0.25), 12, YEL, 2)
	b.add_theme_stylebox_override("normal", sn)
	b.add_theme_stylebox_override("hover", sn)
	b.add_theme_stylebox_override("focus", sn)
	b.add_theme_stylebox_override("pressed", sp)
	var ic := TextureRect.new()
	if ResourceLoader.exists(_icon_path(k)):
		ic.texture = load(_icon_path(k))
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(16, 8)
	ic.size = Vector2(208, 84)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	var nl := _label(_name(k), 18)
	nl.position = Vector2(14, 94)
	nl.size = Vector2(212, 24)
	nl.clip_text = true
	b.add_child(nl)
	var co := TextureRect.new()
	co.texture = _coin
	co.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	co.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	co.position = Vector2(14, 120)
	co.size = Vector2(22, 22)
	co.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(co)
	var pl := _label(_money(price), 19, YEL)
	pl.position = Vector2(42, 118)
	b.add_child(pl)
	b.pressed.connect(func(): buy(k))
	grid.add_child(b)
	_cards.append({"b": b, "key": k, "price": price})

# ---------------- comprar ----------------
## compra (devolve true se comprou)
func buy(k: String) -> bool:
	var price := _price(k)
	if not cs.can_buy() or int(cs.cash) < price:
		return false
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
		var n := int(DZItems.CAL[cal].box)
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
	cs.cash = int(cs.cash) - price
	if P.has_method("_play_sfx"):
		P._play_sfx(load("res://assets/sfx/armas/pegar.ogg"), 0.0, -4.0)
	if cat == "item":
		_fill()
	return true
