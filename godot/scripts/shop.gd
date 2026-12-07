## LOJA (tela cheia, por cima do lobby): nome DEADZONE no canto de cima à esquerda, saldo das duas moedas
## no canto de cima à direita, menu de seções na esquerda e os pacotes no meio.
##  - MOEDAS DZ: pacotes de moedas DZ (100 a 10.000, com bônus nos maiores)
##  - DINHEIRO: pacotes de dinheiro (o maço de notas), mesma lógica
##  - as outras seções ainda não têm itens
## Por enquanto nada é vendido de verdade: tocar em comprar mostra "EM BREVE".
extends CanvasLayer

const RED := Color(0.86, 0.12, 0.12)
const RED2 := Color(0.55, 0.05, 0.06)
const YEL := Color(1.0, 0.79, 0.2)
const DZ_PACKS := [[100, 0, "4,99"], [500, 10, "19,99"], [1000, 20, "34,99"], [5000, 35, "99,99"], [10000, 50, "199,99"]]
const CASH_PACKS := [[1000, 0, "2,99"], [5000, 10, "9,99"], [12000, 20, "19,99"], [30000, 35, "49,99"], [75000, 50, "99,99"]]
const TABS := [["dz", "MOEDAS DZ", ""], ["din", "DINHEIRO", ""], ["of", "OFERTAS", "star"], ["pass", "PASSE DE BATALHA", "pass"],
	["pac", "PACOTES", "box"], ["skin", "SKINS", "shirt"], ["arma", "ARMAS", "gun"], ["veic", "VEÍCULOS", "car"], ["item", "ITENS", "bag"]]

var root: Control
var content: Control
var tab := "dz"
var _tab_btns := {}
var _toast: Panel
var _toast_tw: Tween

func _ready() -> void:
	layer = 25
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var vs := root.get_viewport_rect().size
	# fundo: a imagem do lobby escurecida + vermelho nas bordas
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/lobby_bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.35, 0.3, 0.32)
	root.add_child(bg)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.05, 0.02, 0.03, 0.55)
	root.add_child(shade)
	var side := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0.5, 0.03, 0.04, 0.7))
	gr.set_color(1, Color(0.5, 0.03, 0.04, 0.0))
	gt.gradient = gr
	side.texture = gt
	side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	side.size = Vector2(vs.x * 0.35, vs.y)
	root.add_child(side)
	_logo(Vector2(26, 10))
	_wallet(vs)
	_menu()
	content = Control.new()
	content.position = Vector2(300, 112)
	content.size = Vector2(vs.x - 330, vs.y - 130)
	root.add_child(content)
	# voltar
	var back := _btn(root, Vector2(22, vs.y - 74), Vector2(230, 56), Color(0.06, 0.06, 0.08, 0.85), YEL)
	var bi := DZUI.icon(back, "back", Vector2(16, 12), 32)
	bi.modulate = Color.WHITE
	DZUI.label(back, "VOLTAR", Vector2(70, 8), 28, Color.WHITE, true)
	DZUI.hit(back, func(): queue_free())
	# aviso "EM BREVE" (no meio da tela, com fundo)
	_toast = Panel.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.08, 0.02, 0.03, 0.95)
	tsb.border_color = RED
	tsb.set_border_width_all(3)
	tsb.set_corner_radius_all(10)
	_toast.add_theme_stylebox_override("panel", tsb)
	_toast.size = Vector2(560, 130)
	_toast.position = Vector2((vs.x - 560) * 0.5, vs.y * 0.5 - 65)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	root.add_child(_toast)
	var tl := DZUI.label(_toast, "EM BREVE", Vector2(0, 14), 76, Color.WHITE, true)
	tl.size = Vector2(560, 100)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	show_tab("dz")

## nome do jogo: DEAD branco + ZONE vermelho, com a coroa em cima
func _logo(at: Vector2) -> void:
	var l1 := DZUI.label(root, "DEAD", at + Vector2(0, 14), 62, Color.WHITE, true)
	l1.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l1.add_theme_constant_override("outline_size", 10)
	var l2 := DZUI.label(root, "ZONE", at + Vector2(l1.get_minimum_size().x + 2, 14), 62, RED, true)
	l2.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l2.add_theme_constant_override("outline_size", 10)
	var crown := Polygon2D.new()
	crown.polygon = PackedVector2Array([Vector2(0, 22), Vector2(4, 4), Vector2(12, 14), Vector2(20, 0), Vector2(28, 14), Vector2(36, 4), Vector2(40, 22)])
	crown.color = YEL
	crown.position = at + Vector2(6, 0)
	root.add_child(crown)

## saldo (moedas DZ e dinheiro) com o botão de mais
func _wallet(vs: Vector2) -> void:
	var items := [["res://assets/ui/moeda_dz_loja.png", int(Game.profile.get("dz", 0)), "dz"], ["res://assets/ui/dinheiro.png", int(Game.profile.coins), "din"]]
	for i in items.size():
		var e: Array = items[i]
		var p := _btn(root, Vector2(vs.x - 560 + i * 272, 18), Vector2(252, 56), Color(0.04, 0.04, 0.06, 0.85), Color(1, 1, 1, 0.18))
		var t := TextureRect.new()
		t.texture = load(e[0])
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.position = Vector2(4, 2)
		t.size = Vector2(52, 52)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(t)
		DZUI.label(p, _fmt(int(e[1])) + (" DZ" if e[2] == "dz" else ""), Vector2(64, 9), 28, Color.WHITE, true)
		var plus := DZUI.panel(p, Vector2(206, 10), Vector2(36, 36), YEL, 8, Color(0, 0, 0, 0))
		DZUI.icon(plus, "plus", Vector2(8, 8), 20, Color("1a1405"))
		var tb: String = e[2]
		DZUI.hit(p, func(): show_tab(tb))

func _menu() -> void:
	var y := 112.0
	for e in TABS:
		var k: String = e[0]
		var b := _btn(root, Vector2(18, y), Vector2(262, 52), Color(0.05, 0.05, 0.07, 0.7), Color(1, 1, 1, 0.08))
		if e[2] != "":
			DZUI.icon(b, e[2], Vector2(16, 10), 32)
		else:
			var t := TextureRect.new()
			t.texture = load("res://assets/ui/moeda_dz_loja.png" if k == "dz" else "res://assets/ui/dinheiro.png")
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t.position = Vector2(10, 4)
			t.size = Vector2(44, 44)
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(t)
		var lb := DZUI.label(b, e[1], Vector2(66, 10), 22 if String(e[1]).length() < 12 else 18, Color.WHITE, true)
		lb.size = Vector2(190, 32)
		if k == "of":
			var nv := DZUI.panel(b, Vector2(200, -6), Vector2(56, 20), RED, 4, Color(0, 0, 0, 0))
			var nl := DZUI.label(nv, "NOVO", Vector2(8, -1), 15, Color.WHITE, true)
			nl.size = Vector2(44, 20)
		DZUI.hit(b, func(): show_tab(k))
		_tab_btns[k] = b
		y += 56.0

func show_tab(k: String) -> void:
	tab = k
	for kk in _tab_btns:
		var b: Panel = _tab_btns[kk]
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(6)
		sb.set_border_width_all(2 if kk == k else 1)
		if kk == k:
			sb.bg_color = RED
			sb.border_color = Color(1, 0.55, 0.5, 0.9)
		else:
			sb.bg_color = Color(0.05, 0.05, 0.07, 0.7)
			sb.border_color = Color(1, 1, 1, 0.08)
		b.add_theme_stylebox_override("panel", sb)
	for c in content.get_children():
		c.queue_free()
	if k == "pass":
		# passe de batalha: abre a tela dele por cima da loja (battle_pass_screen.gd)
		var bp: CanvasLayer = load("res://scripts/battle_pass_screen.gd").new()
		bp.set("layer_at", layer + 1)
		add_child(bp)
		show_tab("dz")
		return
	if k == "dz":
		_packs(DZ_PACKS, "dz", " DZ")
	elif k == "din":
		_packs(CASH_PACKS, "din", "")
	else:
		var p := _btn(content, Vector2(0, 0), content.size - Vector2(0, 70), Color(0.05, 0.04, 0.05, 0.75), RED2)
		var l := DZUI.label(p, "EM BREVE", Vector2(0, p.size.y * 0.5 - 50), 72, Color.WHITE, true)
		l.size = Vector2(p.size.x, 100)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", RED2)
		l.add_theme_constant_override("outline_size", 12)

## pacotes: 3 em cima e 2 maiores embaixo (como no exemplo)
func _packs(L: Array, img: String, suffix: String) -> void:
	var W := content.size.x
	var gap := 18.0
	var w3 := (W - gap * 2) / 3.0
	var h := (content.size.y - gap - 10) / 2.0
	for i in L.size():
		var e: Array = L[i]
		var pos: Vector2
		var sz: Vector2
		if i < 3:
			pos = Vector2(i * (w3 + gap), 0)
			sz = Vector2(w3, h)
		else:
			var w2 := (W - gap) / 2.0 * 0.9
			var x0 := (W - (w2 * 2.0 + gap)) * 0.5
			pos = Vector2(x0 + (i - 3) * (w2 + gap), h + gap)
			sz = Vector2(w2, h)
		_card(pos, sz, int(e[0]), int(e[1]), String(e[2]), "res://assets/ui/loja/%s_%d.png" % [img, i], suffix, img == "din")

func _card(pos: Vector2, sz: Vector2, amount: int, bonus: int, price: String, art: String, suffix: String, cash: bool) -> void:
	var c := _btn(content, pos, sz, Color(0.07, 0.05, 0.06, 0.92), Color(0.95, 0.3, 0.28, 0.75))
	# quantidade: número branco + "DZ" vermelho (dinheiro: cifrão verde na frente)
	var nm := DZUI.label(c, ("$ " if cash else "") + _fmt(amount), Vector2(0, 8), 40, Color.WHITE, true)
	if cash:
		nm.add_theme_color_override("font_color", Color(0.55, 1.0, 0.45))
	var sx := DZUI.label(c, suffix, Vector2(0, 8), 40, RED, true)
	var tw := nm.get_minimum_size().x + sx.get_minimum_size().x
	nm.position.x = (sz.x - tw) * 0.5
	sx.position.x = nm.position.x + nm.get_minimum_size().x
	# arte
	var t := TextureRect.new()
	t.texture = load(art)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = Vector2(10, 58)
	t.size = Vector2(sz.x - 20, sz.y - 58 - 66)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(t)
	# bônus (fita vermelha no canto)
	if bonus > 0:
		var rb := DZUI.panel(c, Vector2(sz.x - 104, 62), Vector2(96, 36), RED, 4, Color(1, 0.6, 0.55, 0.6))
		rb.rotation = deg_to_rad(-8)
		var rl := DZUI.label(rb, "+%d%%" % bonus, Vector2(0, 0), 26, Color.WHITE, true)
		rl.size = Vector2(96, 36)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# preço
	var pb := _btn(c, Vector2(sz.x * 0.12, sz.y - 60), Vector2(sz.x * 0.76, 48), RED2, Color(1, 0.4, 0.35, 0.8))
	DZUI.icon(pb, "shop", Vector2(18, 8), 32)
	var pl := DZUI.label(pb, "R$ " + price, Vector2(58, 4), 32, Color.WHITE, true)
	pl.size = Vector2(pb.size.x - 66, 40)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(c, _soon)

## comprar: por enquanto só "EM BREVE"
func _soon() -> void:
	if _toast_tw:
		_toast_tw.kill()
	_toast.modulate.a = 1.0
	_toast_tw = create_tween()
	_toast_tw.tween_interval(1.1)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.4)

func _btn(parent: Control, pos: Vector2, size: Vector2, bg: Color, border: Color) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p

static func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	var k := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		k += 1
		if k % 3 == 0 and i > 0:
			out = "." + out
	return out
