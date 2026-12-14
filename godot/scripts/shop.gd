## LOJA DE ITENS (tela cheia, por cima do lobby): nome DEADZONE no canto de cima à esquerda, saldo das duas moedas
## no canto de cima à direita, menu de seções na esquerda e os itens no meio. Comprar moedas e dinheiro fica na
## RECARGA, uma tela separada (recarga.gd, aberta pelo + do saldo); os pacotes são desenhados aqui (_packs).
##  - SKINS: roupas (camisetas, shorts, calças e conjuntos) compradas com o dinheiro (as notas); vão para o inventário
##  - ARMAS: skins de arma (lendárias com Moedas DZ, pinturas comuns e raras com dinheiro); VEÍCULOS: paraquedas com dinheiro (veh_skin.gd); vão para o inventário
##  - a seção ITENS ainda não tem itens
## Pacotes de moedas e de dinheiro ainda não são vendidos de verdade: tocar em comprar mostra "EM BREVE".
extends CanvasLayer

const RED := Color(0.86, 0.12, 0.12)
const RED2 := Color(0.55, 0.05, 0.06)
const YEL := Color(1.0, 0.79, 0.2)
const DZ_PACKS := [[100, 0, "4,99"], [500, 10, "19,99"], [1000, 20, "34,99"], [5000, 35, "99,99"], [10000, 50, "199,99"]]
const CASH_PACKS := [[1000, 0, "2,99"], [5000, 10, "9,99"], [12000, 20, "19,99"], [30000, 35, "49,99"], [75000, 50, "99,99"]]
const TABS := [["pass", "PASSE DE BATALHA", "pass"],
	["pac", "PACOTES", "box"], ["skin", "SKINS", "shirt"], ["arma", "ARMAS", "gun"], ["veic", "VEÍCULOS", "car"], ["item", "ITENS", "bag"]]

var root: Control
var content: Control
var tab := "dz"
var _tab_btns := {}
var _toast: Panel
var _toast_l: Label
var _toast_tw: Tween
var _wal: Array = []
var _buy: Control = null
const Outfit := preload("res://scripts/outfit.gd")
const GunSkin := preload("res://scripts/gun_skin.gd")
const DZItems := preload("res://scripts/items.gd")
const Nuvem := preload("res://scripts/nuvem.gd")
const Conteudo := preload("res://scripts/conteudo.gd")
const RAR := {
	"lendario": ["LENDÁRIO", Color(1.0, 0.6, 0.12)],
	"epico": ["ÉPICO", Color(0.66, 0.32, 1.0)],
	"raro": ["RARO", Color(0.22, 0.58, 1.0)],
	"comum": ["COMUM", Color(0.6, 0.65, 0.68)],
}
const GREEN := Color(0.55, 1.0, 0.45)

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
	_toast_l = tl
	show_tab(first_tab())

func first_tab() -> String:
	return "skin"

## + do saldo: abre a RECARGA (tela separada)
func _plus(tb: String) -> void:
	open_recarga(get_parent(), tb)

static func open_recarga(parent: Node, tb := "dz") -> void:
	var r: CanvasLayer = load("res://scripts/recarga.gd").new()
	r.set("start", tb)
	parent.add_child(r)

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
	for w in _wal:
		if is_instance_valid(w):
			w.queue_free()
	_wal.clear()
	var items := [["res://assets/ui/moeda_dz_loja.png", int(Game.profile.get("dz", 0)), "dz"], ["res://assets/ui/dinheiro.png", int(Game.profile.coins), "din"]]
	for i in items.size():
		var e: Array = items[i]
		var p := _btn(root, Vector2(vs.x - 560 + i * 272, 18), Vector2(252, 56), Color(0.04, 0.04, 0.06, 0.85), Color(1, 1, 1, 0.18))
		_wal.append(p)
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
		DZUI.hit(p, func(): _plus(tb))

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
			var nv := DZUI.panel(b, Vector2(198, 4), Vector2(56, 20), RED, 4, Color(0, 0, 0, 0))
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
		show_tab(first_tab())
		return
	if (k == "dz" or k == "din") and not has_method("is_recarga"):
		open_recarga(get_parent(), k)      # moedas e dinheiro: na recarga
		show_tab(first_tab())
		return
	if k == "dz":
		_packs(DZ_PACKS, "dz", " DZ")
	elif k == "din":
		_packs(CASH_PACKS, "din", "")
	elif k == "skin":
		_clothes()
	elif k == "arma":
		_guns()
	elif k == "veic":
		_vehicles()
	elif k == "of" and has_method("_offers"):
		call("_offers")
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

# ---------------- SKINS: roupas à venda ----------------
func _clothes() -> void:
	var sc := ScrollContainer.new()
	sc.size = content.size - Vector2(0, 0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(sc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(content.size.x - 10, 0)
	sc.add_child(vb)
	var cw := (content.size.x - 3 * 14.0 - 10.0) / 4.0
	# seções separadas: as lendárias com Moedas DZ, as roupas com dinheiro e os acessórios (óculos e máscaras) com dinheiro
	for S in [[true, false, "LENDÁRIOS · MOEDAS DZ"], [false, false, "ROUPAS · DINHEIRO"], [false, true, "ACESSÓRIOS · DINHEIRO"]]:
		var dz: bool = S[0]
		var ac: bool = S[1]
		# lendários (Moedas DZ) ficam todos juntos, acessórios também; com dinheiro, roupas e acessórios separados
		var ids := Outfit.for_sale().filter(func(i): return Outfit.info(String(i)).has("dz") == dz and (dz or Outfit.ACESS.has(String(i)) == ac))
		if ids.is_empty():
			continue
		var hd := Control.new()
		hd.custom_minimum_size = Vector2(0, 46)
		vb.add_child(hd)
		var ic := TextureRect.new()
		ic.texture = load("res://assets/ui/moeda_dz_loja.png" if dz else "res://assets/ui/dinheiro.png")
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size = Vector2(42, 42)
		hd.add_child(ic)
		DZUI.label(hd, String(S[2]), Vector2(52, 4), 28, YEL if dz else GREEN, true)
		var gr := GridContainer.new()
		gr.columns = 4
		gr.add_theme_constant_override("h_separation", 14)
		gr.add_theme_constant_override("v_separation", 14)
		vb.add_child(gr)
		for id in ids:
			_cloth_card(gr, String(id), Vector2(cw, cw * 1.25))

func _cloth_card(parent: Control, id: String, sz: Vector2) -> void:
	var it: Dictionary = Outfit.info(id)
	var col: Color = RAR.get(String(it.get("rar", "comum")), RAR.comum)[1]
	var own := Outfit.has(id)
	var c := Panel.new()
	c.custom_minimum_size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.92)
	sb.border_color = Color(col.r, col.g, col.b, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	c.add_theme_stylebox_override("panel", sb)
	parent.add_child(c)
	var glow := DZUI.icon(c, "rarity", Vector2(sz.x * 0.15, sz.y * 0.06), sz.x * 0.7, Color(col.r, col.g, col.b, 0.14))
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := TextureRect.new()
	img.texture = load("res://assets/outfit/%s_icone.png" % id)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(10, 8)
	img.size = Vector2(sz.x - 20, sz.y - 112)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(img)
	var nm := DZUI.label(c, String(it.name), Vector2(10, sz.y - 102), 17, Color.WHITE, true)
	nm.size = Vector2(sz.x - 20, 26)
	nm.clip_text = true
	DZUI.label(c, String(RAR.get(String(it.get("rar", "comum")), RAR.comum)[0]), Vector2(10, sz.y - 76), 13, col, false, true)
	var dzp: bool = it.has("dz")
	var pb := _btn(c, Vector2(10, sz.y - 52), Vector2(sz.x - 20, 42),
		(Color(0.28, 0.2, 0.04, 0.95) if dzp else Color(0.1, 0.25, 0.08, 0.95)) if not own else Color(0.12, 0.12, 0.14, 0.9),
		(Color(1.0, 0.8, 0.3, 0.7) if dzp else Color(0.55, 1.0, 0.45, 0.6)) if not own else Color(1, 1, 1, 0.15))
	if own:
		var l := DZUI.label(pb, "ADQUIRIDO", Vector2(0, 6), 22, Color(1, 1, 1, 0.6), true)
		l.size = Vector2(pb.size.x, 30)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		_price(pb, int(it.dz if dzp else it.price), 24, dzp)
		DZUI.hit(c, func(): _ask_buy(id))
	Nuvem.no_cartao(c, Rect2(img.position, img.size), Conteudo.de_roupa(id))

## preço com o maço de notas, centralizado no botão
func _price(pb: Control, n: int, fs: int, dz := false) -> void:
	var t := TextureRect.new()
	t.texture = load("res://assets/ui/moeda_dz_loja.png" if dz else "res://assets/ui/dinheiro.png")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size = Vector2(fs + 12, fs + 12)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb.add_child(t)
	var l := DZUI.label(pb, _fmt(n) + (" DZ" if dz else ""), Vector2.ZERO, fs, YEL if dz else GREEN, true)
	var w := t.size.x + 6 + l.get_minimum_size().x
	t.position = Vector2((pb.size.x - w) * 0.5, (pb.size.y - t.size.y) * 0.5)
	l.position = Vector2(t.position.x + t.size.x + 6, (pb.size.y - l.get_minimum_size().y) * 0.5)

## confirmar a compra: a roupa grande, o preço e COMPRAR / CANCELAR
func _ask_buy(id: String) -> void:
	_buy_box(Outfit.info(id), "res://assets/outfit/%s_icone.png" % id, func(): return Outfit.buy(id), "skin", false, Conteudo.de_roupa(id))

## caixa de compra: imagem, nome, raridade, descrição, preço e COMPRAR / CANCELAR (buy devolve se comprou);
## ids: o que a skin precisa ter baixado (a nuvem fica em cima da imagem; comprar não depende disso)
func _buy_box(it: Dictionary, icon: String, buy: Callable, back_tab: String, wide := false, ids := []) -> void:
	if _buy:
		_buy.queue_free()
	var vs := root.get_viewport_rect().size
	var col: Color = RAR.get(String(it.get("rar", "comum")), RAR.comum)[1]
	_buy = Control.new()
	_buy.set_anchors_preset(Control.PRESET_FULL_RECT)
	_buy.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_buy)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.65)
	_buy.add_child(dim)
	var W := 620.0 if not wide else 760.0
	var H := 470.0
	var IW := 240.0 if not wide else 0.0
	var box := _btn(_buy, Vector2((vs.x - W) * 0.5, (vs.y - H) * 0.5), Vector2(W, H), Color(0.06, 0.05, 0.06, 0.98), col)
	var img := TextureRect.new()
	img.texture = load(icon)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(20, 20)
	img.size = Vector2(240, 300) if not wide else Vector2(W - 40, 170)
	box.add_child(img)
	Nuvem.cobrir(img, ids, Callable(), true, 100.0)
	var tx := 280.0 if not wide else 24.0
	var ty := 30.0 if not wide else 196.0
	DZUI.label(box, String(it.name), Vector2(tx, ty), 30, Color.WHITE, true)
	DZUI.label(box, String(RAR.get(String(it.get("rar", "comum")), RAR.comum)[0]), Vector2(tx, ty + 46), 18, col, false, true)
	var d := DZUI.label(box, String(it.desc), Vector2(tx, ty + 80), 18 if not wide else 16, Color(1, 1, 1, 0.75))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(W - tx - 20, 0)
	d.size = Vector2(W - tx - 20, 150 if not wide else 70)
	var pr := Control.new()
	pr.position = Vector2(280, 270) if not wide else Vector2(W - 300, ty + 4)
	pr.size = Vector2(W - 300, 50) if not wide else Vector2(280, 44)
	box.add_child(pr)
	_price(pr, int(it.dz if it.has("dz") else it.price), 34, it.has("dz"))
	var cancel := _btn(box, Vector2(20, H - 96), Vector2(280, 74), Color(0.12, 0.12, 0.14, 0.95), Color(1, 1, 1, 0.2))
	var cl := DZUI.label(cancel, "CANCELAR", Vector2(0, 16), 30, Color.WHITE, true)
	cl.size = Vector2(280, 40)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(cancel, func():
		_buy.queue_free()
		_buy = null)
	var ok := _btn(box, Vector2(W - 300, H - 96), Vector2(280, 74), RED, Color(1, 0.6, 0.55, 0.9))
	var ol := DZUI.label(ok, "COMPRAR", Vector2(0, 16), 30, Color.WHITE, true)
	ol.size = Vector2(280, 40)
	ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(ok, func():
		if buy.call():
			_buy.queue_free()
			_buy = null
			_wallet(root.get_viewport_rect().size)
			show_tab(back_tab)
			_say("COMPRADO")
		else:
			_say("SEM MOEDAS DZ" if it.has("dz") else "SEM DINHEIRO"))

# ---------------- ARMAS: skins de arma à venda (gun_skin.gd) ----------------
func _guns() -> void:
	var sc := ScrollContainer.new()
	sc.size = content.size
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(sc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(content.size.x - 10, 0)
	sc.add_child(vb)
	var hd := Control.new()
	hd.custom_minimum_size = Vector2(0, 46)
	vb.add_child(hd)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/ui/moeda_dz_loja.png")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size = Vector2(42, 42)
	hd.add_child(ic)
	DZUI.label(hd, "LENDÁRIAS · MOEDAS DZ", Vector2(52, 4), 28, YEL, true)
	var gr := GridContainer.new()
	gr.columns = 2
	gr.add_theme_constant_override("h_separation", 14)
	gr.add_theme_constant_override("v_separation", 14)
	vb.add_child(gr)
	var cw := (content.size.x - 14.0 - 10.0) / 2.0
	for id in GunSkin.SKINS:
		if GunSkin.SKINS[id].has("dz"):
			_gun_card(gr, String(id), Vector2(cw, minf(cw * 0.62, content.size.y - 70.0)))
	# pinturas (comuns e raras) com dinheiro, por tipo de arma: a rara de cada arma e depois a comum
	var cw3 := (content.size.x - 2 * 14.0 - 10.0) / 3.0
	for K in [["rifle", "FUZIS"], ["smg", "SUBMETRALHADORAS"], ["shotgun", "ESCOPETAS"], ["sniper", "SNIPERS"], ["pistol", "PISTOLAS"]]:
		var ids := []
		for w in DZItems.weapons_of(String(K[0])):
			for rr in ["raro", "comum"]:
				for id in GunSkin.for_weapon(String(w)):
					if GunSkin.SKINS[id].has("price") and String(GunSkin.SKINS[id].rar) == rr:
						ids.append(String(id))
		if ids.is_empty():
			continue
		var h2 := Control.new()
		h2.custom_minimum_size = Vector2(0, 46)
		vb.add_child(h2)
		var i2 := TextureRect.new()
		i2.texture = load("res://assets/ui/dinheiro.png")
		i2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		i2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		i2.size = Vector2(42, 42)
		h2.add_child(i2)
		DZUI.label(h2, String(K[1]) + " · DINHEIRO", Vector2(52, 4), 28, GREEN, true)
		var g2 := GridContainer.new()
		g2.columns = 3
		g2.add_theme_constant_override("h_separation", 14)
		g2.add_theme_constant_override("v_separation", 14)
		vb.add_child(g2)
		for id in ids:
			_gun_card_din(g2, id, Vector2(cw3, cw3 * 0.72))

func _gun_card(parent: Control, id: String, sz: Vector2) -> void:
	var it: Dictionary = GunSkin.info(id)
	var col: Color = RAR.get(String(it.rar), RAR.comum)[1]
	var own := GunSkin.bought(id)
	var c := Panel.new()
	c.custom_minimum_size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.92)
	sb.border_color = Color(col.r, col.g, col.b, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	c.add_theme_stylebox_override("panel", sb)
	parent.add_child(c)
	var glow := DZUI.icon(c, "rarity", Vector2(sz.x * 0.3, 0), sz.y * 0.8, Color(col.r, col.g, col.b, 0.14))
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := TextureRect.new()
	img.texture = load(String(it.icon))
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(10, 6)
	img.size = Vector2(sz.x - 20, sz.y - 104)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(img)
	var nm := DZUI.label(c, String(it.name), Vector2(14, sz.y - 94), 24, Color.WHITE, true)
	nm.size = Vector2(sz.x * 0.5, 32)
	DZUI.label(c, String(RAR.get(String(it.rar), RAR.comum)[0]), Vector2(14, sz.y - 60), 15, col, false, true)
	if not own and GunSkin.owned(id):
		var tl := DZUI.label(c, "TEMPORÁRIA · " + GunSkin.left_text(id), Vector2(14, sz.y - 36), 15, YEL, true)
		tl.size = Vector2(sz.x * 0.5, 24)
		TS.live(tl, func() -> int: return GunSkin.left(id), func(t: String) -> String: return "TEMPORÁRIA · " + t, func() -> void:
			if tab == "arma":
				show_tab("arma"))      # venceu: o cartão volta a ser só de compra
	var pb := _btn(c, Vector2(sz.x * 0.52, sz.y - 62), Vector2(sz.x * 0.48 - 12, 50),
		Color(0.28, 0.2, 0.04, 0.95) if not own else Color(0.12, 0.12, 0.14, 0.9), Color(1.0, 0.8, 0.3, 0.7) if not own else Color(1, 1, 1, 0.15))
	if own:
		var l := DZUI.label(pb, "ADQUIRIDO", Vector2(0, 8), 24, Color(1, 1, 1, 0.6), true)
		l.size = Vector2(pb.size.x, 32)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		_price(pb, int(it.dz), 26, true)
		DZUI.hit(c, func(): _buy_box(it, String(it.icon), func(): return GunSkin.buy(id), "arma", true, ["arma:" + id]))
	Nuvem.no_cartao(c, Rect2(img.position, img.size), ["arma:" + id])

## cartão de skin de pintura de arma (dinheiro): a foto da arma pintada, nome, raridade e preço
func _gun_card_din(parent: Control, id: String, sz: Vector2) -> void:
	var it: Dictionary = GunSkin.info(id)
	var col: Color = RAR.get(String(it.rar), RAR.comum)[1]
	var own := GunSkin.bought(id)
	var c := Panel.new()
	c.custom_minimum_size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.92)
	sb.border_color = Color(col.r, col.g, col.b, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	c.add_theme_stylebox_override("panel", sb)
	parent.add_child(c)
	var glow := DZUI.icon(c, "rarity", Vector2(sz.x * 0.5 - sz.y * 0.34, 0), sz.y * 0.68, Color(col.r, col.g, col.b, 0.14))
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := TextureRect.new()
	img.texture = load(String(it.icon))
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(10, 6)
	img.size = Vector2(sz.x - 20, sz.y - 104)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(img)
	var nm := DZUI.label(c, String(it.name), Vector2(12, sz.y - 96), 20, Color.WHITE, true)
	nm.size = Vector2(sz.x - 24, 28)
	nm.clip_text = true
	DZUI.label(c, String(RAR.get(String(it.rar), RAR.comum)[0]), Vector2(12, sz.y - 66), 14, col, false, true)
	var pb := _btn(c, Vector2(sz.x * 0.46, sz.y - 58), Vector2(sz.x * 0.54 - 10, 48),
		Color(0.1, 0.25, 0.08, 0.95) if not own else Color(0.12, 0.12, 0.14, 0.9),
		Color(0.55, 1.0, 0.45, 0.6) if not own else Color(1, 1, 1, 0.15))
	if own:
		var l := DZUI.label(pb, "ADQUIRIDO", Vector2(0, 8), 22, Color(1, 1, 1, 0.6), true)
		l.size = Vector2(pb.size.x, 30)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		_price(pb, int(it.price), 24)
		DZUI.hit(c, func(): _buy_box(it, String(it.icon), func(): return GunSkin.buy(id), "arma", true, ["arma:" + id]))
	Nuvem.no_cartao(c, Rect2(img.position, img.size), ["arma:" + id])

# ---------------- VEÍCULOS: skins de veículo à venda (veh_skin.gd): lendárias em Moedas DZ, o resto em dinheiro ----------------
const VS := preload("res://scripts/veh_skin.gd")
const TS := preload("res://scripts/tempo_skin.gd")

func _vehicles() -> void:
	var sc := ScrollContainer.new()
	sc.size = content.size
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(sc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(content.size.x - 10, 0)
	sc.add_child(vb)
	var cw := (content.size.x - 3 * 14.0 - 10.0) / 4.0
	var ww := (content.size.x - 14.0 - 10.0) / 2.0
	for dz in [true, false]:
		for K in VS.KINDS:
			var kind := String(K[0])
			var ids: Array = VS.for_sale(kind, dz)
			if ids.is_empty():
				continue
			var hd := Control.new()
			hd.custom_minimum_size = Vector2(0, 46)
			vb.add_child(hd)
			var ic := TextureRect.new()
			ic.texture = load("res://assets/ui/moeda_dz_loja.png" if dz else "res://assets/ui/dinheiro.png")
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.size = Vector2(42, 42)
			hd.add_child(ic)
			DZUI.label(hd, String(K[1]) + (" · MOEDAS DZ" if dz else " · DINHEIRO"), Vector2(52, 4), 28, YEL if dz else GREEN, true)
			var gr := GridContainer.new()
			gr.columns = 2 if dz else 4
			gr.add_theme_constant_override("h_separation", 14)
			gr.add_theme_constant_override("v_separation", 14)
			vb.add_child(gr)
			for id in ids:
				if dz:
					_veh_card_dz(gr, kind, String(id), Vector2(ww, minf(ww * 0.62, content.size.y - 70.0)))
				else:
					_veh_card(gr, kind, String(id), Vector2(cw, cw * 1.25))

## cartão largo de skin lendária de veículo (Moedas DZ): o mesmo desenho do cartão de arma; temporária do passe
## mostra o tempo que falta contando ao vivo
func _veh_card_dz(parent: Control, kind: String, id: String, sz: Vector2) -> void:
	var it: Dictionary = VS.info(kind, id)
	var col: Color = RAR.get(String(it.rar), RAR.comum)[1]
	var own := VS.bought(kind, id)
	var c := Panel.new()
	c.custom_minimum_size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.92)
	sb.border_color = Color(col.r, col.g, col.b, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	c.add_theme_stylebox_override("panel", sb)
	parent.add_child(c)
	var glow := DZUI.icon(c, "rarity", Vector2(sz.x * 0.3, 0), sz.y * 0.8, Color(col.r, col.g, col.b, 0.14))
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon: String = VS.ICONS % [kind, id]
	var img := TextureRect.new()
	img.texture = load(icon)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(10, 6)
	img.size = Vector2(sz.x - 20, sz.y - 104)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(img)
	var nm := DZUI.label(c, String(it.name), Vector2(14, sz.y - 94), 24, Color.WHITE, true)
	nm.size = Vector2(sz.x * 0.5, 32)
	DZUI.label(c, String(RAR.get(String(it.rar), RAR.comum)[0]), Vector2(14, sz.y - 60), 15, col, false, true)
	if VS.is_temp(kind, id):
		var tl := DZUI.label(c, "", Vector2(14, sz.y - 36), 15, YEL, true)
		tl.size = Vector2(sz.x * 0.5, 24)
		TS.live(tl, func() -> int: return VS.left(kind, id), func(t: String) -> String: return "TEMPORÁRIA · " + t, func() -> void:
			if tab == "veic":
				show_tab("veic"))      # venceu: o cartão volta a ser só de compra
	var pb := _btn(c, Vector2(sz.x * 0.52, sz.y - 62), Vector2(sz.x * 0.48 - 12, 50),
		Color(0.28, 0.2, 0.04, 0.95) if not own else Color(0.12, 0.12, 0.14, 0.9), Color(1.0, 0.8, 0.3, 0.7) if not own else Color(1, 1, 1, 0.15))
	if own:
		var l := DZUI.label(pb, "ADQUIRIDO", Vector2(0, 8), 24, Color(1, 1, 1, 0.6), true)
		l.size = Vector2(pb.size.x, 32)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		_price(pb, int(it.dz), 26, true)
		DZUI.hit(c, func(): _buy_box(it, icon, func(): return VS.buy(kind, id), "veic", false, ["veiculo:%s:%s" % [kind, id]]))
	Nuvem.no_cartao(c, Rect2(img.position, img.size), ["veiculo:%s:%s" % [kind, id]])

func _veh_card(parent: Control, kind: String, id: String, sz: Vector2) -> void:
	var it: Dictionary = VS.info(kind, id)
	var col: Color = RAR.get(String(it.rar), RAR.comum)[1]
	var own := VS.bought(kind, id)
	var c := Panel.new()
	c.custom_minimum_size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.92)
	sb.border_color = Color(col.r, col.g, col.b, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	c.add_theme_stylebox_override("panel", sb)
	parent.add_child(c)
	var glow := DZUI.icon(c, "rarity", Vector2(sz.x * 0.15, sz.y * 0.06), sz.x * 0.7, Color(col.r, col.g, col.b, 0.14))
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon: String = VS.ICONS % [kind, id]
	var img := TextureRect.new()
	img.texture = load(icon)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(10, 8)
	img.size = Vector2(sz.x - 20, sz.y - 112)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(img)
	var nm := DZUI.label(c, String(it.name), Vector2(10, sz.y - 102), 17, Color.WHITE, true)
	nm.size = Vector2(sz.x - 20, 26)
	nm.clip_text = true
	DZUI.label(c, String(RAR.get(String(it.rar), RAR.comum)[0]), Vector2(10, sz.y - 76), 13, col, false, true)
	var pb := _btn(c, Vector2(10, sz.y - 52), Vector2(sz.x - 20, 42),
		Color(0.1, 0.25, 0.08, 0.95) if not own else Color(0.12, 0.12, 0.14, 0.9),
		Color(0.55, 1.0, 0.45, 0.6) if not own else Color(1, 1, 1, 0.15))
	if own:
		var l := DZUI.label(pb, "ADQUIRIDO", Vector2(0, 6), 22, Color(1, 1, 1, 0.6), true)
		l.size = Vector2(pb.size.x, 30)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		_price(pb, int(it.price), 24)
		DZUI.hit(c, func(): _buy_box(it, icon, func(): return VS.buy(kind, id), "veic", false, ["veiculo:%s:%s" % [kind, id]]))
	Nuvem.no_cartao(c, Rect2(img.position, img.size), ["veiculo:%s:%s" % [kind, id]])

func _say(t: String) -> void:
	_toast_l.text = t
	_soon_show()

## comprar: por enquanto só "EM BREVE"
func _soon() -> void:
	_toast_l.text = "EM BREVE"
	_soon_show()

func _soon_show() -> void:
	_toast.move_to_front()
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
