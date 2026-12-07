## RECARGA (tela cheia, separada da loja de itens): comprar Moedas DZ, dinheiro e OFERTAS (pacotes pagos em reais,
## com roupas e outros itens) para a conta do jogador.
## A conta é identificada pelo ID do jogo (DZ-XXXXXX), mostrado no cartão da esquerda junto com o nome.
## Usa o mesmo visual e os mesmos pacotes da loja (shop.gd): só o menu da esquerda muda.
## Por enquanto nada é vendido de verdade: tocar em comprar mostra "EM BREVE".
extends "res://scripts/shop.gd"

var start := "dz"

func _ready() -> void:
	super._ready()
	layer = 27          # por cima da loja de itens

func is_recarga() -> bool:
	return true

func first_tab() -> String:
	return start if start in ["of", "dz", "din"] else "dz"

## + do saldo aqui dentro: só troca a aba
func _plus(tb: String) -> void:
	show_tab(tb)

func _menu() -> void:
	DZUI.label(root, "RECARGA", Vector2(300, 30), 44, YEL, true)
	# cartão da conta: nome e ID do jogo (é para essa conta que vai a recarga)
	var acc := _btn(root, Vector2(18, 112), Vector2(262, 118), Color(0.04, 0.04, 0.06, 0.88), Color(1, 0.79, 0.2, 0.55))
	DZUI.icon(acc, "id", Vector2(14, 14), 30, YEL)
	DZUI.label(acc, "CONTA", Vector2(54, 14), 22, Color(1, 1, 1, 0.6), true)
	var nm := DZUI.label(acc, String(Game.profile.get("name", "")), Vector2(14, 48), 24, Color.WHITE, true)
	nm.size = Vector2(234, 30)
	nm.clip_text = true
	DZUI.label(acc, "ID " + String(Game.profile.get("id", "")), Vector2(14, 80), 22, YEL, true)
	var y := 250.0
	for e in [["of", "OFERTAS", ""], ["dz", "MOEDAS DZ", "res://assets/ui/moeda_dz_loja.png"], ["din", "DINHEIRO", "res://assets/ui/dinheiro.png"]]:
		var k: String = e[0]
		var b := _btn(root, Vector2(18, y), Vector2(262, 60), Color(0.05, 0.05, 0.07, 0.7), Color(1, 1, 1, 0.08))
		if e[2] == "":
			DZUI.icon(b, "star", Vector2(18, 13), 34)
		else:
			var t := TextureRect.new()
			t.texture = load(e[2])
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t.position = Vector2(10, 6)
			t.size = Vector2(48, 48)
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(t)
		if k == "of" and not OFFERS.is_empty():
			var nv := DZUI.panel(b, Vector2(198, 6), Vector2(56, 20), RED, 4, Color(0, 0, 0, 0))
			var nl := DZUI.label(nv, "NOVO", Vector2(8, -1), 15, Color.WHITE, true)
			nl.size = Vector2(44, 20)
		var lb := DZUI.label(b, e[1], Vector2(70, 13), 24, Color.WHITE, true)
		lb.size = Vector2(190, 34)
		DZUI.hit(b, func(): show_tab(k))
		_tab_btns[k] = b
		y += 70.0

# ---------------- OFERTAS: pacotes pagos em reais ----------------
## Para pôr uma oferta, acrescente aqui:
##  {"id": "of_xxx", "name": "Nome", "rar": "lendario"/"epico"/"raro"/"comum", "price": "19,99",
##   "items": ["id de roupa ou conjunto (outfit.gd)", ...], "dz": Moedas DZ de brinde (opcional)}
## O cartão mostra o ícone do primeiro item, o nome, o que vem dentro e o preço em reais.
const OFFERS := []

func _offers() -> void:
	if OFFERS.is_empty():
		var p := _btn(content, Vector2(0, 0), content.size - Vector2(0, 70), Color(0.05, 0.04, 0.05, 0.75), RED2)
		var l := DZUI.label(p, "EM BREVE", Vector2(0, p.size.y * 0.5 - 50), 72, Color.WHITE, true)
		l.size = Vector2(p.size.x, 100)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", RED2)
		l.add_theme_constant_override("outline_size", 12)
		return
	var sc := ScrollContainer.new()
	sc.size = content.size
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(sc)
	var gr := GridContainer.new()
	gr.columns = 3
	gr.add_theme_constant_override("h_separation", 16)
	gr.add_theme_constant_override("v_separation", 16)
	sc.add_child(gr)
	var cw := (content.size.x - 2 * 16.0 - 10.0) / 3.0
	for o in OFFERS:
		_offer_card(gr, o, Vector2(cw, cw * 1.15))

func _offer_card(parent: Control, o: Dictionary, sz: Vector2) -> void:
	var col: Color = RAR.get(String(o.get("rar", "epico")), RAR.epico)[1]
	var items: Array = o.get("items", [])
	var own := not items.is_empty() and items.all(func(i): return Outfit.has(String(i)))
	var c := _btn(parent, Vector2.ZERO, sz, Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.92), Color(col.r, col.g, col.b, 0.75))
	c.custom_minimum_size = sz
	var glow := DZUI.icon(c, "rarity", Vector2(sz.x * 0.15, sz.y * 0.04), sz.x * 0.7, Color(col.r, col.g, col.b, 0.14))
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	nm.size = Vector2(sz.x - 24, 30)
	nm.clip_text = true
	var inc := []
	for i in items:
		inc.append(String(Outfit.info(String(i)).get("name", "")))
	if int(o.get("dz", 0)) > 0:
		inc.append("%s Moedas DZ" % _fmt(int(o.dz)))
	var d := DZUI.label(c, " + ".join(inc), Vector2(12, sz.y - 94), 14, Color(1, 1, 1, 0.7))
	d.size = Vector2(sz.x - 24, 36)
	d.clip_text = true
	var pb := _btn(c, Vector2(sz.x * 0.1, sz.y - 56), Vector2(sz.x * 0.8, 46), RED2 if not own else Color(0.12, 0.12, 0.14, 0.9), Color(1, 0.4, 0.35, 0.8) if not own else Color(1, 1, 1, 0.15))
	var pl := DZUI.label(pb, "ADQUIRIDO" if own else "R$ " + String(o.get("price", "")), Vector2(0, 5), 28, Color.WHITE if not own else Color(1, 1, 1, 0.6), true)
	pl.size = Vector2(pb.size.x, 36)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not own:
		DZUI.hit(c, _soon)        # pagamento de verdade ainda não está ligado
