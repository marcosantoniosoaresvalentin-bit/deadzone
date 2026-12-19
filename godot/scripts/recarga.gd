## RECARGA (tela cheia, separada da loja de itens): comprar Moedas DZ, dinheiro, PACOTES e OFERTAS (pagos em reais,
## com roupas e outros itens) para a conta do jogador.
## OFERTAS também tem as promoções pagas com Moedas DZ: o CARTÃO DE TROCA DE NOME de 100 por 50 DZ (cada), num
## anúncio grande com o preço de antes riscado e o -50%. O preço normal (100 DZ) fica na LOJA, aba ITENS (shop.gd).
## A conta é identificada pelo ID do jogo (DZ-XXXXXX), mostrado no cartão da esquerda junto com o nome.
## Usa o mesmo visual e os mesmos pacotes da loja (shop.gd): só o título e o menu da esquerda mudam.
## Por enquanto nada pago em reais é vendido de verdade: tocar em comprar mostra "EM BREVE" (PACOTES ainda não tem
## nada). Os cartões (Moedas DZ) são vendidos de verdade e vão para Inventário > OUTROS > CARTÕES.
extends "res://scripts/shop.gd"

var start := "dz"

func _ready() -> void:
	super._ready()
	layer = 27          # por cima da loja de itens

func is_recarga() -> bool:
	return true

func _titulo() -> String:
	return "RECARGA"

func first_tab() -> String:
	return start if start in ["of", "pac", "dz", "din"] else "dz"

## + do saldo aqui dentro: só troca a aba
func _plus(tb: String) -> void:
	show_tab(tb)

func _menu() -> void:
	# cartão da conta: nome e ID do jogo (é para essa conta que vai a recarga)
	var acc := _btn(root, Vector2(18, 112), Vector2(262, 118), Color(0.03, 0.03, 0.045, 0.9), Color(1, 0.79, 0.2, 0.55), 10)
	DZUI.icon(acc, "id", Vector2(14, 14), 30, YEL)
	DZUI.label(acc, "CONTA", Vector2(54, 14), 22, Color(1, 1, 1, 0.6), true)
	var nm := DZUI.label(acc, String(Game.profile.get("name", "")), Vector2(14, 48), 24, Color.WHITE, true)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size = Vector2(234, 30)
	DZUI.label(acc, "ID " + String(Game.profile.get("id", "")), Vector2(14, 80), 22, YEL, true)
	var y := 246.0
	for e in [["of", "OFERTAS", "star", ""], ["pac", "PACOTES", "box", ""],
			["dz", "MOEDAS DZ", "", "res://assets/ui/moeda_dz_loja.png"], ["din", "DINHEIRO", "", "res://assets/ui/dinheiro.png"]]:
		var b := _aba(String(e[0]), String(e[1]), String(e[2]), String(e[3]), y, 58.0)
		if e[0] == "of":
			# a promoção do cartão está em OFERTAS: o desconto aparece no próprio botão
			var nv := DZUI.panel(b, Vector2(194, 6), Vector2(60, 22), YEL, 4, Color(0, 0, 0, 0))
			var nl := DZUI.label(nv, "-%d%%" % _promo_pct(), Vector2(0, -1), 17, INK_PROMO, true)
			nl.size = Vector2(60, 22)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		y += 66.0

# ---------------- OFERTAS: pacotes pagos em reais ----------------
## Para pôr uma oferta, acrescente aqui:
##  {"id": "of_xxx", "name": "Nome", "rar": "lendario"/"epico"/"raro"/"comum", "price": "19,99",
##   "items": ["id de roupa ou conjunto (outfit.gd)", ...], "dz": Moedas DZ de brinde (opcional)}
## O cartão mostra o ícone do primeiro item, o nome, o que vem dentro e o preço em reais.
const OFFERS := []

const INK_PROMO := Color("1a1405")

func _offers() -> void:
	var vb := _lista()
	_secao(vb, "PROMOÇÃO · MOEDAS DZ", true)
	_promo_cartao(vb)
	if not OFFERS.is_empty():
		var gr := GridContainer.new()
		gr.columns = 3
		gr.add_theme_constant_override("h_separation", 16)
		gr.add_theme_constant_override("v_separation", 16)
		vb.add_child(gr)
		var cw := (content.size.x - 2 * 16.0 - 10.0) / 3.0
		for o in OFFERS:
			_offer_card(gr, o, Vector2(cw, cw * 1.15))
	_fim(vb)

# ---------------- cartões (Moedas DZ) ----------------
static func _promo_pct() -> int:
	return roundi(100.0 * (1.0 - float(CT.PRECO_PROMO) / float(CT.PRECO)))

## (a compra do cartão, _comprar_cartao, fica na loja: shop.gd)

## OFERTAS: o anúncio grande da promoção do cartão: a foto do cartão balançando com a estrela -50%, a etiqueta
## PROMOÇÃO, o nome, DE 100 DZ riscado, POR 50 DZ CADA bem grande e o COMPRAR
func _promo_cartao(vb: VBoxContainer) -> void:
	var W := vb.custom_minimum_size.x
	var H := 340.0
	var b := Panel.new()
	b.custom_minimum_size = Vector2(W, H)
	var sb := _caixa(Color(0.13, 0.02, 0.03, 0.97), YEL, 14, 3)
	sb.shadow_color = Color(1.0, 0.35, 0.1, 0.35)
	sb.shadow_size = 14
	b.add_theme_stylebox_override("panel", sb)
	b.clip_contents = true
	vb.add_child(b)
	# fundo: brilho vermelho atrás do cartão e faixas diagonais
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(deco)
	deco.draw.connect(func():
		var x := -H
		while x < W:
			deco.draw_colored_polygon(PackedVector2Array([Vector2(x, H), Vector2(x + 30, H), Vector2(x + 30 + H, 0), Vector2(x + H, 0)]), Color(1, 0.8, 0.3, 0.035))
			x += 84.0
		deco.draw_rect(Rect2(W * 0.5 - 2, 24, 2, H - 48), Color(1, 1, 1, 0.08)))
	_brilho_em(b, Rect2(-W * 0.04, -H * 0.1, W * 0.6, H * 1.2), Color(1.0, 0.22, 0.16, 0.6))
	# o cartão, balançando de leve
	var iw := W * 0.5 - 60.0
	var img := TextureRect.new()
	img.texture = load(CT.icone())
	img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.size = Vector2(iw, H - 70)
	img.position = Vector2(30, 40)
	img.pivot_offset = img.size * 0.5
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(img)
	var fl := img.create_tween().set_loops()
	fl.tween_property(img, "position:y", 30.0, 1.6).set_trans(Tween.TRANS_SINE)
	fl.tween_property(img, "position:y", 44.0, 1.6).set_trans(Tween.TRANS_SINE)
	# estrela do desconto no canto do cartão
	var st := Control.new()
	st.size = Vector2(118, 118)
	st.position = Vector2(30 + iw - 104, 14)
	st.pivot_offset = st.size * 0.5
	st.rotation = deg_to_rad(-12)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(st)
	st.draw.connect(func():
		var c := st.size * 0.5
		var pts := PackedVector2Array()
		for k in 32:
			var r := 58.0 if k % 2 == 0 else 47.0
			var a := TAU * k / 32.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		st.draw_colored_polygon(pts, Color(1.0, 0.79, 0.2))
		var p2 := PackedVector2Array()
		for q in pts:
			p2.append(c + (q - c) * 0.86)
		st.draw_colored_polygon(p2, Color(0.86, 0.1, 0.1)))
	var sl := DZUI.label(st, "-%d%%" % _promo_pct(), Vector2(0, 26), 40, Color.WHITE, true)
	sl.size = Vector2(118, 60)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl.add_theme_color_override("font_outline_color", Color(0.35, 0.0, 0.0))
	sl.add_theme_constant_override("outline_size", 8)
	var pul := st.create_tween().set_loops()
	pul.tween_property(st, "scale", Vector2.ONE * 1.1, 0.55).set_trans(Tween.TRANS_SINE)
	pul.tween_property(st, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE)
	# coluna da direita
	var x0 := W * 0.5 + 26.0
	var cw := W - x0 - 28.0
	var tag := DZUI.panel(b, Vector2(x0, 26), Vector2(10, 34), RED, 6, Color(1, 0.75, 0.3, 0.95))
	DZUI.icon(tag, "fire", Vector2(10, 6), 22, YEL)
	var tgl := DZUI.label(tag, "PROMOÇÃO", Vector2(38, 1), 24, Color.WHITE, true)
	tag.size.x = 38 + tgl.get_minimum_size().x + 14
	var nm := DZUI.label(b, CT.nome(), Vector2(x0, 70), 34, Color.WHITE, true)
	DZUI.cabe(nm, cw, 0.6)
	var ds := DZUI.label(b, "Troque o nome da sua conta uma vez.", Vector2(x0, 116), 17, Color(1, 1, 1, 0.72), false, true)
	DZUI.cabe(ds, cw, 0.7)
	# DE 100 DZ (riscado) e POR 50 DZ CADA
	var de := DZUI.label(b, Game.t("DE %s DZ") % _fmt(CT.PRECO), Vector2(x0, 146), 30, Color(1, 1, 1, 0.5), true)
	var risco := ColorRect.new()
	risco.color = Color(1, 0.25, 0.22)
	risco.size = Vector2(de.get_minimum_size().x + 10, 4)
	risco.position = de.position + Vector2(-5, 21)
	risco.pivot_offset = risco.size * 0.5
	risco.rotation = deg_to_rad(-7)
	risco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(risco)
	var por := DZUI.label(b, "POR", Vector2(x0, 200), 28, YEL, true)
	var mx := x0 + por.get_minimum_size().x + 10
	var moeda := TextureRect.new()
	moeda.texture = load("res://assets/ui/moeda_dz_loja.png")
	moeda.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	moeda.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	moeda.position = Vector2(mx, 184)
	moeda.size = Vector2(62, 62)
	moeda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(moeda)
	var pv := DZUI.label(b, _fmt(CT.PRECO_PROMO) + " DZ", Vector2(mx + 68, 176), 58, YEL, true)
	pv.add_theme_color_override("font_outline_color", Color(0.3, 0.05, 0.0, 0.9))
	pv.add_theme_constant_override("outline_size", 8)
	DZUI.label(b, "CADA", Vector2(mx + 68 + pv.get_minimum_size().x + 10, 210), 20, Color(1, 1, 1, 0.7), true)
	# COMPRAR
	var bb := _btn(b, Vector2(x0, H - 84), Vector2(cw, 62), RED, Color(1, 0.6, 0.55, 0.9), 12)
	bb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DZUI.icon(bb, "shop", Vector2(18, 14), 34)
	var bl := DZUI.label(bb, "COMPRAR", Vector2(0, 8), 34, Color.WHITE, true)
	bl.size = Vector2(cw, 46)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var n := CT.qtd()
	if n > 0:
		var tem := DZUI.label(b, Game.t("VOCÊ TEM %d") % n, Vector2(30, H - 34), 16, Color(1, 1, 1, 0.75), false, true)
		tem.size = Vector2(iw, 24)
	DZUI.hit(b, func(): _comprar_cartao(true), "abrir")

func _offer_card(parent: Control, o: Dictionary, sz: Vector2) -> void:
	var col: Color = RAR.get(String(o.get("rar", "epico")), RAR.epico)[1]
	var items: Array = o.get("items", [])
	var own := not items.is_empty() and items.all(func(i): return Outfit.has(String(i)))
	var c := _btn(parent, Vector2.ZERO, sz, CARD_BG.lerp(Color(col.r, col.g, col.b, 0.96), 0.14), Color(col.r, col.g, col.b, 0.62), 10)
	c.custom_minimum_size = sz
	_brilho_em(c, Rect2(sz.x * 0.08, 0, sz.x * 0.84, sz.y - 130), Color(col.r, col.g, col.b, 0.5))
	if not items.is_empty():
		var img := TextureRect.new()
		img.texture = load("res://assets/outfit/%s_icone.png" % String(items[0]))
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.position = Vector2(10, 8)
		img.size = Vector2(sz.x - 20, sz.y - 136)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(img)
	var nm := DZUI.label(c, String(o.get("name", "")), Vector2(12, sz.y - 126), 22, Color.WHITE, true)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size = Vector2(sz.x - 24, 30)
	var inc := []
	for i in items:
		inc.append(String(Outfit.info(String(i)).get("name", "")))
	if int(o.get("dz", 0)) > 0:
		inc.append(Game.t("%s Moedas DZ") % _fmt(int(o.dz)))
	var d := DZUI.label(c, " + ".join(inc), Vector2(12, sz.y - 94), 14, Color(1, 1, 1, 0.7))
	d.clip_text = true
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	d.size = Vector2(sz.x - 24, 36)
	var pb := _btn(c, Vector2(sz.x * 0.1, sz.y - 56), Vector2(sz.x * 0.8, 46), RED if not own else Color(0.05, 0.13, 0.07, 0.92), Color(1, 0.6, 0.55, 0.85) if not own else Color(0.45, 0.95, 0.5, 0.5), 23)
	var pl := DZUI.label(pb, "ADQUIRIDO" if own else "R$ " + String(o.get("price", "")), Vector2(0, 5), 28, Color.WHITE if not own else Color(1, 1, 1, 0.6), true)
	pl.size = Vector2(pb.size.x, 36)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not own:
		DZUI.hit(c, _soon)        # pagamento de verdade ainda não está ligado
