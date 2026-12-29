## RECARGA (tela cheia, separada da loja de itens): comprar Moedas DZ, dinheiro, PACOTES e OFERTAS (pagos em reais,
## com roupas e outros itens) para a conta do jogador.
## OFERTAS também tem as promoções pagas com Moedas DZ: o CARTÃO DE TROCA DE NOME de 100 por 50 DZ (cada), num
## anúncio grande com o preço de antes riscado e o -50%. O preço normal (100 DZ) fica na LOJA, aba ITENS (shop.gd).
## A conta é identificada pelo ID do jogo (DZ-XXXXXX), mostrado no cartão da esquerda junto com o nome.
## Usa o mesmo visual (o tema do jogo) e os mesmos pacotes da loja (shop.gd): só o título e o menu da esquerda mudam.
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
	var acc := Panel.new()
	acc.position = Vector2(_ix + MENU_X, TOPO + 16.0)
	acc.size = Vector2(MENU_W, 112)
	acc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	acc.add_theme_stylebox_override("panel", TEMA.caixa_painel("elevado", {"riscos": 0, "sombra": 0.0}))
	root.add_child(acc)
	DZUI.icon(acc, "id", Vector2(14, 12), 26, TEMA.METAL_CLARO)
	var ct := TEMA.rotulo(acc, "", "legenda", TEMA.TEXTO_3)
	ct.add_theme_font_override("font", TEMA.fonte_corpo(800, 1))
	ct.position = Vector2(48, 14)
	ct.text = "CONTA"
	var nm := TEMA.rotulo(acc, "", "corpo_forte", TEMA.TEXTO)
	nm.add_theme_font_size_override("font_size", 22)
	nm.position = Vector2(14, 42)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size = Vector2(MENU_W - 28.0, 30)
	nm.text = String(Game.profile.get("name", ""))
	var idl := TEMA.rotulo(acc, "", "numero", TEMA.AMBAR_CLARO)
	idl.add_theme_font_size_override("font_size", 18)
	idl.position = Vector2(14, 76)
	idl.text = "ID " + String(Game.profile.get("id", ""))
	var y := acc.position.y + acc.size.y + 14.0
	for e in [["of", "OFERTAS", "star", ""], ["pac", "PACOTES", "box", ""],
			["dz", "MOEDAS DZ", "", "res://assets/ui/moeda_dz_loja.png"], ["din", "DINHEIRO", "", "res://assets/ui/dinheiro.png"]]:
		var b := _aba(String(e[0]), String(e[1]), String(e[2]), String(e[3]), y, TEMA.ALT_ABA_V)
		if e[0] == "of":
			# a promoção do cartão está em OFERTAS: o desconto aparece no próprio botão
			var nv := TEMA.tag(b, "-%d%%" % _promo_pct(), TEMA.AMBAR, TEMA.TINTA)
			var nl := nv.get_child(0) as Label
			nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			nl.add_theme_font_override("font", TEMA.fonte_corpo(800))
			nl.add_theme_font_size_override("font_size", 15)
			var tw := nv.get_combined_minimum_size()
			nv.position = Vector2(MENU_W - tw.x - 10.0, (TEMA.ALT_ABA_V - tw.y) * 0.5)
			var lb := b.get_node("L") as Label
			DZUI.cabe(lb, MENU_W - 74.0 - tw.x - 12.0, 0.66)
		y += TEMA.ALT_ABA_V + 8.0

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

## OFERTAS: o anúncio grande da promoção do cartão (painel do tema com o brilho âmbar): a foto do cartão balançando
## com a estrela -50%, a etiqueta PROMOÇÃO, o nome, DE 100 DZ riscado, POR 50 DZ CADA bem grande e o COMPRAR âmbar
func _promo_cartao(vb: VBoxContainer) -> void:
	var W := vb.custom_minimum_size.x
	var H := 340.0
	var b := Panel.new()
	b.custom_minimum_size = Vector2(W, H)
	b.add_theme_stylebox_override("panel", TEMA.caixa_card("normal", TEMA.AMBAR, {"chanfros": [TEMA.CHANFRO_G, 0, TEMA.CHANFRO_G, 0],
		"cantoneira": 14.0, "cantoneira_larg": 2.0, "cantoneira_dist": 5.0, "cantoneiras": 5, "cor_cantoneira": Color(TEMA.AMBAR_CLARO, 0.75)}))
	b.clip_contents = true
	vb.add_child(b)
	# fundo: brilho âmbar atrás do cartão e faixas diagonais bem leves
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(deco)
	deco.draw.connect(func():
		var x := -H
		while x < W * 0.5:
			deco.draw_colored_polygon(PackedVector2Array([Vector2(x, H), Vector2(x + 30, H), Vector2(x + 30 + H, 0), Vector2(x + H, 0)]), Color(TEMA.AMBAR_CLARO, 0.03))
			x += 84.0
		deco.draw_rect(Rect2(W * 0.5 - 1, 28, 1, H - 56), Color(TEMA.METAL, 0.22)))
	_brilho_em(b, Rect2(-W * 0.04, -H * 0.1, W * 0.6, H * 1.2), Color(TEMA.AMBAR, 0.36))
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
	# estrela do desconto no canto do cartão (âmbar, com a letra escura)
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
		st.draw_colored_polygon(pts, TEMA.AMBAR_CLARO)
		var p2 := PackedVector2Array()
		for q in pts:
			p2.append(c + (q - c) * 0.86)
		st.draw_colored_polygon(p2, TEMA.AMBAR))
	var sl := TEMA.rotulo(st, "", "titulo_tela", TEMA.TINTA)
	sl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	sl.position = Vector2(0, 29)
	sl.size = Vector2(118, 60)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl.text = "-%d%%" % _promo_pct()
	var pul := st.create_tween().set_loops()
	pul.tween_property(st, "scale", Vector2.ONE * 1.08, 0.6).set_trans(Tween.TRANS_SINE)
	pul.tween_property(st, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE)
	# coluna da direita
	var x0 := W * 0.5 + 26.0
	var cw := W - x0 - 28.0
	var tag := Panel.new()
	tag.position = Vector2(x0, 26)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_stylebox_override("panel", TEMA.caixa_tag(TEMA.VERMELHO, {"margens": [0, 0]}))
	b.add_child(tag)
	DZUI.icon(tag, "fire", Vector2(10, 7), 20, TEMA.AMBAR_CLARO)
	var tgl := TEMA.rotulo(tag, "", "corpo_forte", TEMA.TEXTO)
	tgl.add_theme_font_override("font", TEMA.fonte_titulo(1))
	tgl.add_theme_font_size_override("font_size", 20)
	tgl.position = Vector2(36, 2)
	tgl.text = "PROMOÇÃO"
	tag.size = Vector2(36 + tgl.get_minimum_size().x + 12, 34)
	var nm := TEMA.rotulo(b, "", "titulo_secao", TEMA.TEXTO)
	nm.add_theme_font_size_override("font_size", 34)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nm.position = Vector2(x0, 70)
	nm.text = CT.nome()
	DZUI.cabe(nm, cw, 0.6)
	var ds := TEMA.rotulo(b, "", "corpo", TEMA.TEXTO_2)
	ds.add_theme_font_size_override("font_size", 17)
	ds.position = Vector2(x0, 118)
	ds.text = "Troque o nome da sua conta uma vez."
	DZUI.cabe(ds, cw, 0.7)
	# DE 100 DZ (riscado) e POR 50 DZ CADA
	var de := TEMA.rotulo(b, "", "titulo_secao", TEMA.TEXTO_3)
	de.add_theme_font_size_override("font_size", 28)
	de.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	de.position = Vector2(x0, 146)
	de.text = Game.t("DE %s DZ") % _fmt(CT.PRECO)
	var risco := ColorRect.new()
	risco.color = TEMA.VERMELHO_CLARO
	risco.size = Vector2(de.get_minimum_size().x + 10, 3)
	risco.position = de.position + Vector2(-5, de.get_minimum_size().y * 0.5 - 1)
	risco.pivot_offset = risco.size * 0.5
	risco.rotation = deg_to_rad(-7)
	risco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(risco)
	var por := TEMA.rotulo(b, "", "titulo_secao", TEMA.AMBAR_CLARO)
	por.add_theme_font_size_override("font_size", 26)
	por.position = Vector2(x0, 204)
	por.text = "POR"
	var mx := x0 + por.get_minimum_size().x + 10
	var moeda := TextureRect.new()
	moeda.texture = load("res://assets/ui/moeda_dz_loja.png")
	moeda.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	moeda.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	moeda.position = Vector2(mx, 188)
	moeda.size = Vector2(58, 58)
	moeda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(moeda)
	var pv := TEMA.rotulo(b, "", "titulo_tela", TEMA.AMBAR_CLARO)
	pv.add_theme_font_size_override("font_size", 56)
	pv.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pv.position = Vector2(mx + 64, 180)
	pv.text = _fmt(CT.PRECO_PROMO) + " DZ"
	var cada := TEMA.rotulo(b, "", "corpo_forte", TEMA.TEXTO_2)
	cada.position = Vector2(mx + 64 + pv.get_minimum_size().x + 10, 214)
	cada.text = "CADA"
	# COMPRAR (o anúncio inteiro é o toque)
	var bb := Panel.new()
	bb.position = Vector2(x0, H - 86)
	bb.size = Vector2(cw, 64)
	bb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bb.add_theme_stylebox_override("panel", TEMA.caixa_botao("principal", "normal"))
	b.add_child(bb)
	var bl := TEMA.rotulo(bb, "", "botao_principal", TEMA.TINTA)
	bl.add_theme_font_size_override("font_size", 32)
	bl.text = "COMPRAR"
	DZUI.cabe(bl, cw - 90.0, 0.6)
	var lw := minf(DZUI.largura(bl), cw - 90.0)
	var ix := (cw - lw - 42.0) * 0.5
	DZUI.icon(bb, "shop", Vector2(ix, 15), 32, TEMA.TINTA)
	bl.position = Vector2(ix + 42.0, 0)
	bl.size = Vector2(lw + 4.0, 64)
	bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var n := CT.qtd()
	if n > 0:
		var tem := TEMA.rotulo(b, "", "legenda", TEMA.TEXTO_2)
		tem.add_theme_font_override("font", TEMA.fonte_corpo(700))
		tem.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		tem.position = Vector2(30, H - 34)
		tem.size = Vector2(iw, 24)
		tem.text = Game.t("VOCÊ TEM %d") % n
	var h := DZUI.hit(b, func(): _comprar_cartao(true), "abrir")
	_toque_cta(h, bb, bb)

func _offer_card(parent: Control, o: Dictionary, sz: Vector2) -> void:
	var rar := String(o.get("rar", "epico"))
	if not RAR.has(rar):
		rar = "epico"
	var col: Color = TEMA.cor_raridade(rar)
	var items: Array = o.get("items", [])
	var own := not items.is_empty() and items.all(func(i): return Outfit.has(String(i)))
	var c := Panel.new()
	c.custom_minimum_size = sz
	c.add_theme_stylebox_override("panel", TEMA.caixa_card("equipado" if own else "normal", rar))
	parent.add_child(c)
	_brilho_em(c, Rect2(sz.x * 0.08, 0, sz.x * 0.84, sz.y - 130), Color(col, 0.4))
	if not items.is_empty():
		var img := TextureRect.new()
		img.texture = load("res://assets/outfit/%s_icone.png" % String(items[0]))
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.position = Vector2(10, 8)
		img.size = Vector2(sz.x - 20, sz.y - 136)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(img)
	var nm := TEMA.rotulo(c, "", "corpo_forte", TEMA.TEXTO)
	nm.add_theme_font_size_override("font_size", 21)
	nm.position = Vector2(12, sz.y - 126)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size = Vector2(sz.x - 24, 30)
	nm.text = String(o.get("name", ""))
	var inc := []
	for i in items:
		inc.append(String(Outfit.info(String(i)).get("name", "")))
	if int(o.get("dz", 0)) > 0:
		inc.append(Game.t("%s Moedas DZ") % _fmt(int(o.dz)))
	var d := TEMA.rotulo(c, "", "legenda", TEMA.TEXTO_2)
	d.position = Vector2(12, sz.y - 94)
	d.clip_text = true
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	d.size = Vector2(sz.x - 24, 36)
	d.text = " + ".join(inc)
	var pb := Panel.new()
	pb.position = Vector2(sz.x * 0.1, sz.y - 60)
	pb.size = Vector2(sz.x * 0.8, 50)
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb.add_theme_stylebox_override("panel", _cx_preco(true, false) if own else TEMA.caixa_botao("principal", "normal"))
	c.add_child(pb)
	var pl := TEMA.rotulo(pb, "", "botao_principal" if not own else "corpo_forte", TEMA.TINTA if not own else TEMA.VERDE_CLARO.lightened(0.3))
	pl.add_theme_font_size_override("font_size", 26 if not own else 18)
	pl.position = Vector2(0, 0)
	pl.size = Vector2(pb.size.x, 50)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pl.text = "ADQUIRIDO" if own else "R$ " + String(o.get("price", ""))
	if not own:
		var h := DZUI.hit(c, _soon)        # pagamento de verdade ainda não está ligado
		_toque_cta(h, c, pb)
