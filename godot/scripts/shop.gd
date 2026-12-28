## LOJA DE ITENS (tela cheia, por cima do lobby): nome DEADZONE e o título LOJA em cima à esquerda, saldo das duas
## moedas em cima à direita, menu de seções na esquerda e os itens no meio. Moedas DZ, dinheiro, PACOTES e OFERTAS
## ficam na RECARGA, uma tela separada (recarga.gd, aberta pelo + do saldo); os pacotes de moedas são desenhados
## aqui (_packs). O PASSE DE BATALHA tem o botão dele no saguão (não fica na loja).
##  - SKINS: roupas (camisetas, shorts, calças e conjuntos) e acessórios: lendárias com Moedas DZ, o resto com dinheiro
##  - ARMAS: skins de arma (lendárias com Moedas DZ, pinturas comuns e raras com dinheiro)
##  - VEÍCULOS: skins de veículo e paraquedas (veh_skin.gd); tudo o que se compra vai para o inventário
##  - GESTOS: os emotes da roda (emotes.gd) com dinheiro; comprado, entra sozinho na roda (Inventário > GESTOS)
##  - ITENS: o CARTÃO DE TROCA DE NOME pelo preço normal (Moedas DZ, cartoes.gd); vai para Inventário > OUTROS >
##    CARTÕES. A promoção dele (DE 100 POR 50) fica só nas OFERTAS da RECARGA
## Cartões: palco com o brilho da cor da raridade, etiqueta da raridade, nome e o preço numa pílula (ADQUIRIDO
## quando já é do jogador). As listas rolam passando o dedo em cima dos cartões (arrastar.gd).
## Pacotes de moedas e de dinheiro ainda não são vendidos de verdade: tocar em comprar mostra "EM BREVE". Quantidade,
## bônus e preço de cada pacote vêm da equipe (app DZ Painel > engrenagem, guardados no celular por conta.gd
## recarga_ler); sem isso valem os de fábrica (DZ_PACKS / CASH_PACKS). Cada compra da loja vai para a estatística
## do app (conta.gd compra).
extends CanvasLayer

const RED := Color(0.86, 0.12, 0.12)
const RED2 := Color(0.55, 0.05, 0.06)
const YEL := Color(1.0, 0.79, 0.2)
const GREEN := Color(0.55, 1.0, 0.45)
const CARD_BG := Color(0.045, 0.045, 0.06, 0.96)
const DZ_PACKS := [[100, 0, "4,99"], [500, 10, "19,99"], [1000, 20, "34,99"], [5000, 35, "99,99"], [10000, 50, "199,99"]]
const CASH_PACKS := [[1000, 0, "2,99"], [5000, 10, "9,99"], [12000, 20, "19,99"], [30000, 35, "49,99"], [75000, 50, "99,99"]]
const TABS := [["skin", "SKINS", "shirt"], ["arma", "ARMAS", "gun"], ["veic", "VEÍCULOS", "car"], ["chav", "CHAVEIROS", "chaveiro"],
	["gest", "GESTOS", "gesture"], ["entr", "ENTRADAS", "entrada"], ["item", "ITENS", "bag"]]
const RECARGA_ARQ := "user://recarga.json"    # o mesmo de conta.gd RECARGA_ARQ
const PACOTES_MAX := 5                        # 3 em cima e 2 embaixo (há arte para 5)
static var _recarga = null                    # pacotes da equipe já conferidos ({"dz": [...], "din": [...]})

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
const VS := preload("res://scripts/veh_skin.gd")
const TS := preload("res://scripts/tempo_skin.gd")
const CT := preload("res://scripts/cartoes.gd")
const CH := preload("res://scripts/chaveiros.gd")
const EM := preload("res://scripts/emotes.gd")
const AGG := preload("res://scripts/aguia_gestos.gd")      # gestos da águia (LOJA > GESTOS, seção da águia)
const ENT := preload("res://scripts/entradas.gd")
const RAR := {
	"lendario": ["LENDÁRIO", Color(1.0, 0.6, 0.12)],
	"epico": ["ÉPICO", Color(0.66, 0.32, 1.0)],
	"raro": ["RARO", Color(0.22, 0.58, 1.0)],
	"comum": ["COMUM", Color(0.6, 0.65, 0.68)],
}

static var _brilho_tex: GradientTexture2D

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
	bg.modulate = Color(0.32, 0.27, 0.29)
	root.add_child(bg)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.04, 0.015, 0.025, 0.6)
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
	# título da tela, com um traço vermelho embaixo
	var tt := DZUI.label(root, _titulo(), Vector2(300, 26), 46, YEL, true)
	tt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	tt.add_theme_constant_override("outline_size", 8)
	var traco := ColorRect.new()
	traco.color = RED
	traco.position = Vector2(304, 86)
	traco.size = Vector2(tt.get_minimum_size().x - 8, 4)
	traco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(traco)
	_wallet(vs)
	_menu()
	content = Control.new()
	content.position = Vector2(300, 112)
	content.size = Vector2(vs.x - 330, vs.y - 130)
	root.add_child(content)
	# voltar
	var back := _btn(root, Vector2(22, vs.y - 74), Vector2(230, 56), Color(0.04, 0.04, 0.06, 0.88), Color(1.0, 0.79, 0.2, 0.75), 10)
	var bi := DZUI.icon(back, "back", Vector2(16, 12), 32)
	bi.modulate = Color.WHITE
	DZUI.label(back, "VOLTAR", Vector2(70, 8), 28, Color.WHITE, true)
	DZUI.hit(back, func(): queue_free(), "fechar")
	# aviso "EM BREVE" (no meio da tela, com fundo)
	_toast = Panel.new()
	_toast.add_theme_stylebox_override("panel", _caixa(Color(0.08, 0.02, 0.03, 0.96), RED, 12, 3))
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

func _titulo() -> String:
	return "LOJA"

func first_tab() -> String:
	return "skin"

## + do saldo: abre a RECARGA (tela separada)
func _plus(tb: String) -> void:
	open_recarga(get_parent(), tb)

static func open_recarga(parent: Node, tb := "dz") -> void:
	var r: CanvasLayer = load("res://scripts/recarga.gd").new()
	r.set("start", tb)
	parent.add_child(r)

## nome do jogo: o logo (imagem); sem ela, DEAD branco + ZONE vermelho com a coroa em cima
func _logo(at: Vector2) -> void:
	if ResourceLoader.exists(DZUI.LOGO):
		DZUI.logo(root, at + Vector2(-4, 6), 74, 262)
		return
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

## saldo (moedas DZ e dinheiro) em pílulas, com o botão de mais
func _wallet(vs: Vector2) -> void:
	for w in _wal:
		if is_instance_valid(w):
			w.queue_free()
	_wal.clear()
	var items := [["res://assets/ui/moeda_dz_loja.png", int(Game.profile.get("dz", 0)), "dz"], ["res://assets/ui/dinheiro.png", int(Game.profile.coins), "din"]]
	for i in items.size():
		var e: Array = items[i]
		var p := _btn(root, Vector2(vs.x - 560 + i * 272, 18), Vector2(252, 56), Color(0.03, 0.03, 0.045, 0.9), Color(1, 1, 1, 0.16), 28)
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
		var plus := DZUI.panel(p, Vector2(204, 10), Vector2(36, 36), YEL, 18, Color(0, 0, 0, 0))
		DZUI.icon(plus, "plus", Vector2(8, 8), 20, Color("1a1405"))
		var tb: String = e[2]
		DZUI.hit(p, func(): _plus(tb), "abrir")

func _menu() -> void:
	var y := 112.0
	for e in TABS:
		_aba(String(e[0]), String(e[1]), String(e[2]), "", y, 58.0)
		y += 66.0

## botão de uma seção no menu da esquerda: ícone desenhado (icone) ou imagem (img), nome e a barrinha amarela
## que aparece na seção escolhida
func _aba(k: String, nome: String, icone: String, img: String, y: float, h: float) -> Panel:
	var b := _btn(root, Vector2(18, y), Vector2(262, h), Color(0.04, 0.04, 0.06, 0.8), Color(1, 1, 1, 0.07), 8)
	var barra := ColorRect.new()
	barra.name = "barra"
	barra.color = YEL
	barra.position = Vector2(0, 10)
	barra.size = Vector2(5, h - 20)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.visible = false
	b.add_child(barra)
	if img == "":
		DZUI.icon(b, icone, Vector2(20, (h - 32) * 0.5), 32)
	else:
		var t := TextureRect.new()
		t.texture = load(img)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.position = Vector2(12, (h - 46) * 0.5)
		t.size = Vector2(46, 46)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(t)
	var lb := DZUI.label(b, nome, Vector2(70, 0), 24 if nome.length() < 12 else 20, Color.WHITE, true)
	lb.size = Vector2(184, h)
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(b, func(): show_tab(k), "aba")
	_tab_btns[k] = b
	return b

func _estilo_aba(b: Panel, sel: bool) -> void:
	var sb := _caixa(Color(0.04, 0.04, 0.06, 0.8), Color(1, 1, 1, 0.07), 8, 1)
	if sel:
		sb = _caixa(Color(0.76, 0.09, 0.09, 0.97), Color(1, 0.52, 0.46, 0.9), 8, 2)
		sb.shadow_color = Color(0.95, 0.1, 0.1, 0.4)
		sb.shadow_size = 10
	b.add_theme_stylebox_override("panel", sb)
	var barra := b.get_node_or_null("barra")
	if barra:
		barra.visible = sel

func show_tab(k: String) -> void:
	tab = k
	for kk in _tab_btns:
		_estilo_aba(_tab_btns[kk], kk == k)
	for c in content.get_children():
		c.queue_free()
	if (k == "dz" or k == "din") and not has_method("is_recarga"):
		open_recarga(get_parent(), k)      # moedas e dinheiro: na recarga
		show_tab(first_tab())
		return
	if k == "dz":
		_packs(pacotes("dz"), "dz", " DZ")
	elif k == "din":
		_packs(pacotes("din"), "din", "")
	elif k == "skin":
		_clothes()
	elif k == "arma":
		_guns()
	elif k == "veic":
		_vehicles()
	elif k == "of" and has_method("_offers"):
		call("_offers")
	elif k == "item":
		_itens()
	elif k == "chav":
		_chaveiros()
	elif k == "gest":
		_gestos()
	elif k == "entr":
		_entradas()
	elif k == "pac":
		_em_breve("box")
	else:
		_em_breve("bag")

## seção que ainda não tem nada à venda
func _em_breve(icone: String) -> void:
	var p := _btn(content, Vector2.ZERO, content.size - Vector2(0, 70), Color(0.035, 0.03, 0.04, 0.82), Color(1, 1, 1, 0.08), 14)
	DZUI.icon(p, icone, Vector2((p.size.x - 88) * 0.5, p.size.y * 0.5 - 130), 88, Color(1, 1, 1, 0.22))
	var l := DZUI.label(p, "EM BREVE", Vector2(0, p.size.y * 0.5 - 30), 72, Color.WHITE, true)
	l.size = Vector2(p.size.x, 100)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", RED2)
	l.add_theme_constant_override("outline_size", 12)

## pacotes: 3 em cima e 2 maiores embaixo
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
		_card(pos, sz, int(e[0]), int(e[1]), String(e[2]), "res://assets/ui/loja/%s_%d.png" % [img, mini(i, PACOTES_MAX - 1)], suffix, img == "din")

## pacotes da RECARGA ("dz" ou "din"): [quantidade, bônus %, "preço em reais"]; os da equipe quando chegaram e estão
## certos, senão os de fábrica
static func pacotes(tipo: String) -> Array:
	if _recarga == null:
		_recarga = {}
		var f := FileAccess.open(RECARGA_ARQ, FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			f.close()
			if d is Dictionary:
				for k in ["dz", "din"]:
					if pacotes_ok(d.get(k)):
						var L := []
						for e in d[k]:
							L.append([int(e[0]), int(e[1]), String(e[2])])
						_recarga[k] = L
	if (_recarga as Dictionary).has(tipo):
		return _recarga[tipo]
	return DZ_PACKS if tipo == "dz" else CASH_PACKS

## a lista de pacotes que veio da nuvem está certa (1 a 5 pacotes; quantidade 1 a 10 milhões; bônus 0 a 500%;
## preço "4,99")
static func pacotes_ok(L) -> bool:
	if not (L is Array) or L.is_empty() or L.size() > PACOTES_MAX:
		return false
	var re := RegEx.create_from_string("^\\d{1,5},\\d{2}$")
	for e in L:
		if not (e is Array) or e.size() != 3:
			return false
		if not (e[0] is float or e[0] is int) or not (e[1] is float or e[1] is int) or not (e[2] is String):
			return false
		if int(e[0]) < 1 or int(e[0]) > 10000000 or int(e[1]) < 0 or int(e[1]) > 500 or re.search(e[2]) == null:
			return false
	return true

## os preços da recarga mudaram (conta.gd recarga_ler): lê de novo na próxima vez
static func recarga_mudou() -> void:
	_recarga = null

func _card(pos: Vector2, sz: Vector2, amount: int, bonus: int, price: String, art: String, suffix: String, cash: bool) -> void:
	var acc := GREEN if cash else YEL
	var c := _btn(content, pos, sz, Color(0.05, 0.04, 0.05, 0.95), Color(acc.r, acc.g, acc.b, 0.45), 12)
	# brilho da cor da moeda atrás da arte
	_brilho_em(c, Rect2(sz.x * 0.1, 40, sz.x * 0.8, sz.y - 100), Color(acc.r, acc.g, acc.b, 0.3))
	# quantidade: número branco + "DZ" vermelho (dinheiro: cifrão verde na frente)
	var nm := DZUI.label(c, ("$ " if cash else "") + _fmt(amount), Vector2(0, 8), 40, Color.WHITE, true)
	if cash:
		nm.add_theme_color_override("font_color", GREEN)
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
		var rb := DZUI.panel(c, Vector2(sz.x - 104, 62), Vector2(96, 36), RED, 6, Color(1, 0.6, 0.55, 0.6))
		rb.rotation = deg_to_rad(-8)
		var rl := DZUI.label(rb, "+%d%%" % bonus, Vector2(0, 0), 26, Color.WHITE, true)
		rl.size = Vector2(96, 36)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# preço (pílula vermelha)
	var pb := _btn(c, Vector2(sz.x * 0.12, sz.y - 60), Vector2(sz.x * 0.76, 48), RED, Color(1, 0.6, 0.55, 0.85), 24)
	DZUI.icon(pb, "shop", Vector2(20, 8), 32)
	var pl := DZUI.label(pb, "R$ " + price, Vector2(58, 4), 32, Color.WHITE, true)
	pl.size = Vector2(pb.size.x - 70, 40)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(c, _soon)

# ---------------- peças das listas ----------------
## lista que rola e a coluna onde vão as seções
func _lista() -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.size = content.size
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(sc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(content.size.x - 10, 0)
	sc.add_child(vb)
	return vb

## espaço no fim da lista (o último cartão não fica colado embaixo)
func _fim(vb: VBoxContainer) -> void:
	var f := Control.new()
	f.custom_minimum_size = Vector2(0, 24)
	vb.add_child(f)

## título de seção: moeda, nome e uma linha fina até o fim
func _secao(vb: VBoxContainer, txt: String, dz: bool) -> void:
	var cor := YEL if dz else GREEN
	var hd := Control.new()
	hd.custom_minimum_size = Vector2(0, 50)
	vb.add_child(hd)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/ui/moeda_dz_loja.png" if dz else "res://assets/ui/dinheiro.png")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(0, 4)
	ic.size = Vector2(40, 40)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd.add_child(ic)
	var l := DZUI.label(hd, txt, Vector2(50, 6), 26, cor, true)
	var x := 50.0 + l.get_minimum_size().x + 16.0
	var ln := ColorRect.new()
	ln.color = Color(cor.r, cor.g, cor.b, 0.3)
	ln.position = Vector2(x, 26)
	ln.size = Vector2(maxf(0.0, vb.custom_minimum_size.x - x - 6.0), 2)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd.add_child(ln)

func _grade(vb: VBoxContainer, cols: int) -> GridContainer:
	var gr := GridContainer.new()
	gr.columns = cols
	gr.add_theme_constant_override("h_separation", 14)
	gr.add_theme_constant_override("v_separation", 14)
	vb.add_child(gr)
	return gr

## quantas colunas de cartões cabem (cartão com pelo menos "minw" de largura) e a largura de cada uma
func _cols(minw: float, lo: int, hi: int) -> int:
	return clampi(int((content.size.x - 10.0 + 14.0) / (minw + 14.0)), lo, hi)

func _cw(cols: int) -> float:
	return (content.size.x - 10.0 - (cols - 1) * 14.0) / cols

## altura dos cartões largos (lendárias de arma e de veículo)
func _alt_larga(w: float) -> float:
	return clampf(w * 0.5, 230.0, content.size.y - 70.0)

## cartão de item à venda: palco com o brilho da raridade e a imagem, etiqueta da raridade em cima e, na faixa de
## baixo, nome e preço (ou ADQUIRIDO). o: nome, rar, img, preco, dz, own, buy (Callable), nuvem (o que a skin precisa
## ter baixado), largo (cartão deitado, das lendárias), tempo (Callable que recebe o rótulo do tempo que falta) e mip
## (foto diminuída com mipmaps: o cartão de troca de nome)
func _item_card(parent: Control, sz: Vector2, o: Dictionary) -> Panel:
	var rar := String(o.get("rar", "comum"))
	var col: Color = RAR.get(rar, RAR.comum)[1]
	var own := bool(o.get("own", false))
	var largo := bool(o.get("largo", false))
	var dz := bool(o.get("dz", false))
	var c := Panel.new()
	c.custom_minimum_size = sz
	c.add_theme_stylebox_override("panel", _caixa(CARD_BG.lerp(Color(col.r, col.g, col.b, 0.96), 0.14), Color(col.r, col.g, col.b, 0.62), 10, 2))
	parent.add_child(c)
	var faixa := 72.0 if largo else 84.0
	var ih := sz.y - faixa
	_brilho_em(c, Rect2(sz.x * 0.08, 0, sz.x * 0.84, ih), Color(col.r, col.g, col.b, 0.5))
	var img := TextureRect.new()
	img.texture = load(String(o.img))
	if bool(o.get("mip", false)):
		img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(10, 30)
	img.size = Vector2(sz.x - 20, ih - 34)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(img)
	# etiqueta da raridade
	var et := DZUI.panel(c, Vector2(8, 8), Vector2(10, 22), col.darkened(0.28), 5, Color(0, 0, 0, 0))
	var etl := DZUI.label(et, String(RAR.get(rar, RAR.comum)[0]), Vector2(8, 2), 12, Color.WHITE, false, true)
	et.size.x = etl.get_minimum_size().x + 16
	if String(o.get("tipo", "")) != "":
		var ek := DZUI.panel(c, Vector2(et.position.x + et.size.x + 6, 8), Vector2(10, 22), Color(0, 0, 0, 0.55), 5, Color(1, 1, 1, 0.22))
		var ekl := DZUI.label(ek, String(o.tipo), Vector2(8, 2), 12, Color.WHITE, false, true)
		ek.size.x = ekl.get_minimum_size().x + 16
	# faixa de baixo, um pouco mais escura: nome e preço
	var fx := Panel.new()
	fx.position = Vector2(2, ih)
	fx.size = Vector2(sz.x - 4, faixa - 2)
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0, 0, 0, 0.34)
	fsb.corner_radius_bottom_left = 8
	fsb.corner_radius_bottom_right = 8
	fx.add_theme_stylebox_override("panel", fsb)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(fx)
	var nm: Label
	var pb: Panel
	var bg := Color(0.05, 0.13, 0.07, 0.92) if own else Color(0.02, 0.02, 0.03, 0.9)
	var bd := Color(0.45, 0.95, 0.5, 0.5) if own else (Color(YEL.r, YEL.g, YEL.b, 0.75) if dz else Color(GREEN.r, GREEN.g, GREEN.b, 0.65))
	if largo:
		nm = DZUI.label(c, String(o.nome), Vector2(16, ih + 6), 24, Color.WHITE, true)
		nm.size = Vector2(sz.x * 0.52 - 20, 32)
		pb = _btn(c, Vector2(sz.x * 0.54, ih + 13), Vector2(sz.x * 0.46 - 14, 44), bg, bd, 22)
		if o.has("tempo"):
			var tl := DZUI.label(c, "", Vector2(16, ih + 40), 15, YEL, true)
			tl.size = Vector2(sz.x * 0.52 - 20, 24)
			(o.tempo as Callable).call(tl)
	else:
		nm = DZUI.label(c, String(o.nome), Vector2(12, ih + 5), 19, Color.WHITE, true)
		nm.size = Vector2(sz.x - 24, 28)
		pb = _btn(c, Vector2(10, ih + 36), Vector2(sz.x - 20, 40), bg, bd, 20)
	nm.clip_text = true
	# nome numa linha só: letra menor se não couber (outras línguas) e "…" no fim (o corte liga antes da largura)
	var nw := (sz.x * 0.52 - 20) if largo else (sz.x - 24)
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size = Vector2(nw, nm.size.y)
	DZUI.cabe(nm, nw, 0.66)   # nomes longos (russo) cabem inteiros; "…" só se ainda passar
	if own:
		var ck := DZUI.icon(pb, "check", Vector2.ZERO, 20, Color(0.6, 1, 0.65))
		var l := DZUI.label(pb, "ADQUIRIDO", Vector2.ZERO, 20 if largo else 17, Color(0.75, 1, 0.8), false, true)
		var w := 26.0 + l.get_minimum_size().x
		ck.position = Vector2((pb.size.x - w) * 0.5, (pb.size.y - 20) * 0.5)
		l.position = Vector2(ck.position.x + 26, (pb.size.y - l.get_minimum_size().y) * 0.5)
	else:
		_price(pb, int(o.preco), 26 if largo else 22, dz)
		DZUI.hit(c, o.buy, "abrir")
	Nuvem.no_cartao(c, Rect2(img.position, img.size), o.get("nuvem", []))
	return c

## brilho redondo (mais forte no meio) atrás de um item
func _brilho_em(parent: Control, r: Rect2, cor: Color) -> void:
	if _brilho_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_brilho_tex = GradientTexture2D.new()
		_brilho_tex.gradient = g
		_brilho_tex.fill = GradientTexture2D.FILL_RADIAL
		_brilho_tex.fill_from = Vector2(0.5, 0.5)
		_brilho_tex.fill_to = Vector2(1.0, 0.5)
		_brilho_tex.width = 128
		_brilho_tex.height = 128
	var gl := TextureRect.new()
	gl.texture = _brilho_tex
	gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gl.position = r.position
	gl.size = r.size
	gl.modulate = cor
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gl)

# ---------------- SKINS: roupas à venda ----------------
func _clothes() -> void:
	var vb := _lista()
	var cols := _cols(205.0, 4, 6)
	var cw := _cw(cols)
	# seções separadas: as lendárias com Moedas DZ, as roupas com dinheiro e os acessórios (óculos e máscaras) com dinheiro
	for S in [[true, false, "LENDÁRIOS · MOEDAS DZ"], [false, false, "ROUPAS · DINHEIRO"], [false, true, "ACESSÓRIOS · DINHEIRO"]]:
		var dz: bool = S[0]
		var ac: bool = S[1]
		# lendários (Moedas DZ) ficam todos juntos, acessórios também; com dinheiro, roupas e acessórios separados.
		# Só o que veste no personagem escolhido (a roupa de um corpo não serve no outro; acessórios servem nos dois)
		var ids := Outfit.for_sale().filter(func(i): return Outfit.info(String(i)).has("dz") == dz and (dz or Outfit.ACESS.has(String(i)) == ac) and Outfit.serve(String(i)))
		if ids.is_empty():
			continue
		_secao(vb, String(S[2]), dz)
		var gr := _grade(vb, cols)
		for id in ids:
			_cloth_card(gr, String(id), Vector2(cw, cw * 1.3))
	_fim(vb)

func _cloth_card(parent: Control, id: String, sz: Vector2) -> void:
	var it: Dictionary = Outfit.info(id)
	var dzp: bool = it.has("dz")
	_item_card(parent, sz, {"nome": String(it.name), "rar": String(it.get("rar", "comum")), "img": "res://assets/outfit/%s_icone.png" % id,
		"preco": int(it.dz if dzp else it.price), "dz": dzp, "own": Outfit.permanente(id), "buy": func(): _ask_buy(id),
		"nuvem": Conteudo.de_roupa(id)})

## preço com o maço de notas (ou a moeda DZ), centralizado no botão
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
## ids: o que a skin precisa ter baixado (a nuvem fica em cima da imagem; comprar não depende disso).
## Promoção (it.de = o preço de antes): a etiqueta PROMOÇÃO -X% e o preço de antes riscado ao lado da raridade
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
	dim.color = Color(0, 0, 0, 0.7)
	_buy.add_child(dim)
	var W := 720.0 if not wide else 760.0
	var H := 480.0
	var box := _btn(_buy, Vector2((vs.x - W) * 0.5, (vs.y - H) * 0.5), Vector2(W, H), CARD_BG.lerp(Color(col.r, col.g, col.b, 0.98), 0.1), col, 14)
	var ir := Rect2(20, 20, 250, 320) if not wide else Rect2(20, 20, W - 40, 170)
	_brilho_em(box, ir, Color(col.r, col.g, col.b, 0.5))
	var img := TextureRect.new()
	img.texture = load(icon)
	if bool(it.get("mip", false)):
		img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = ir.position
	img.size = ir.size
	box.add_child(img)
	Nuvem.cobrir(img, ids, Callable(), true, 100.0)
	var tx := 290.0 if not wide else 24.0
	var ty := 28.0 if not wide else 196.0
	DZUI.label(box, String(it.name), Vector2(tx, ty), 30, Color.WHITE, true)
	var et := DZUI.panel(box, Vector2(tx, ty + 46), Vector2(10, 26), col.darkened(0.28), 6, Color(0, 0, 0, 0))
	var etl := DZUI.label(et, String(RAR.get(String(it.get("rar", "comum")), RAR.comum)[0]), Vector2(10, 3), 15, Color.WHITE, false, true)
	et.size.x = etl.get_minimum_size().x + 20
	if it.has("de") and it.has("dz") and int(it.de) > int(it.dz):
		var pct := roundi(100.0 * (1.0 - float(it.dz) / float(it.de)))
		var pp := DZUI.panel(box, Vector2(et.position.x + et.size.x + 8, ty + 46), Vector2(10, 26), RED, 6, Color(1, 0.75, 0.3, 0.9))
		var ppl := DZUI.label(pp, Game.t("PROMOÇÃO -%d%%") % pct, Vector2(10, 3), 15, Color.WHITE, false, true)
		pp.size.x = ppl.get_minimum_size().x + 20
		var de := DZUI.label(box, Game.t("DE %s DZ") % _fmt(int(it.de)), Vector2(pp.position.x + pp.size.x + 12, ty + 46), 19, Color(1, 1, 1, 0.55), false, true)
		var risco := ColorRect.new()
		risco.color = Color(1, 0.28, 0.25, 0.95)
		risco.position = de.position + Vector2(-3, 12)
		risco.size = Vector2(de.get_minimum_size().x + 6, 2.5)
		risco.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(risco)
	# descrição: no máximo 6 linhas (3 na caixa larga), para não passar por cima do preço
	var d := DZUI.label(box, String(it.desc), Vector2(tx, ty + 84), 17 if not wide else 16, Color(1, 1, 1, 0.75))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(W - tx - 24, 0)
	d.size = Vector2(W - tx - 24, 140 if not wide else 66)
	d.max_lines_visible = 6 if not wide else 3
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var pr := Control.new()
	pr.position = Vector2(tx, 292) if not wide else Vector2(W - 300, ty + 4)
	pr.size = Vector2(W - tx - 24, 50) if not wide else Vector2(280, 44)
	box.add_child(pr)
	_price(pr, int(it.dz if it.has("dz") else it.price), 34, it.has("dz"))
	var cancel := _btn(box, Vector2(20, H - 96), Vector2(280, 74), Color(0.1, 0.1, 0.12, 0.96), Color(1, 1, 1, 0.2), 12)
	var cl := DZUI.label(cancel, "CANCELAR", Vector2(0, 16), 30, Color.WHITE, true)
	cl.size = Vector2(280, 40)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(cancel, func():
		_buy.queue_free()
		_buy = null, "fechar")
	var ok := _btn(box, Vector2(W - 300, H - 96), Vector2(280, 74), RED, Color(1, 0.6, 0.55, 0.9), 12)
	var ol := DZUI.label(ok, "COMPRAR", Vector2(0, 16), 30, Color.WHITE, true)
	ol.size = Vector2(280, 40)
	ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(ok, func():
		if buy.call():
			DZUI.som("comprar")
			_anotar_compra(it, ids)
			_buy.queue_free()
			_buy = null
			_wallet(root.get_viewport_rect().size)
			show_tab(back_tab)
			_say("COMPRADO")
		else:
			DZUI.som("negado")
			_say("SEM MOEDAS DZ" if it.has("dz") else "SEM DINHEIRO"), "")

# ---------------- CHAVEIROS (chaveiros.gd): pendurados na mochila no Inventário (EDITAR MOCHILA) ----------------
## os top (épicos e lendários, com efeito animado) com Moedas DZ em cima; os comuns e raros com dinheiro embaixo.
## Nenhum é de graça
func _chaveiros() -> void:
	var vb := _lista()
	var cols := _cols(190.0, 4, 6)
	var cw := _cw(cols)
	for dz in [true, false]:
		_secao(vb, "CHAVEIROS TOP · MOEDAS DZ" if dz else "CHAVEIROS · DINHEIRO", dz)
		var gr := _grade(vb, cols)
		for id in CH.a_venda(dz):
			var it := CH.info(id)
			var cid := String(id)
			_item_card(gr, Vector2(cw, cw * 1.3), {"nome": String(it.name), "rar": String(it.rar), "img": CH.icone(cid),
				"preco": int(it.dz if dz else it.price), "dz": dz, "own": CH.permanente(cid), "tipo": "CHAVEIRO",
				"buy": func(): _ask_chav(cid)})
	_fim(vb)

## confirmar a compra do chaveiro (vai para o Inventário, ACESSÓRIOS > CHAVEIROS)
func _ask_chav(id: String) -> void:
	var it := CH.info(id).duplicate()
	it["desc"] = Game.t(String(it.desc)) + "\n\n" + Game.t("Fica no Inventário, em ACESSÓRIOS > CHAVEIROS: toque em EDITAR MOCHILA para pendurar.")
	it["chav"] = id
	_buy_box(it, CH.icone(id), func(): return CH.comprar(id), "chav")

# ---------------- GESTOS (emotes.gd): os emotes da roda, com dinheiro ----------------
func _gestos() -> void:
	var vb := _lista()
	var cols := _cols(230.0, 3, 5)
	var cw := _cw(cols)
	_secao(vb, "GESTOS · DINHEIRO", false)
	var gr := _grade(vb, cols)
	for id in EM.a_venda():
		var eid := String(id)
		var E: Dictionary = EM.LIST[eid]
		_item_card(gr, Vector2(cw, cw * 1.3), {"nome": String(E.name), "rar": String(E.get("rar", "comum")), "img": String(E.icon),
			"preco": int(E.price), "dz": false, "own": EM.tem(eid), "tipo": "GESTO", "buy": func(): _ask_gesto(eid)})
	# gestos da águia (aguia_gestos.gd): tocando na águia no saguão abre a roda dela
	_secao(vb, "GESTOS DA ÁGUIA · DINHEIRO", false)
	var ga := _grade(vb, cols)
	for id in AGG.a_venda():
		var gid := String(id)
		var G: Dictionary = AGG.LIST[gid]
		_item_card(ga, Vector2(cw, cw * 1.3), {"nome": String(G.name), "rar": String(G.get("rar", "epico")), "img": String(G.icon),
			"preco": int(G.price), "dz": false, "own": AGG.tem(gid), "tipo": "ÁGUIA", "buy": func(): _ask_gesto_aguia(gid)})
	_fim(vb)

## confirmar a compra do gesto da águia (entra sozinho na roda dela; Inventário > PET)
func _ask_gesto_aguia(id: String) -> void:
	var it: Dictionary = (AGG.LIST[id] as Dictionary).duplicate()
	var extra: String = Game.t("Fica no Inventário, em PET, e entra sozinho na roda da águia. No saguão, toque na sua águia para usar.")
	if not load("res://scripts/pets.gd").tem_aguia():
		extra += " " + Game.t("Precisa da Águia de Reconhecimento (LOJA > ITENS).")
	it["desc"] = Game.t(String(it.get("desc", ""))) + "\n\n" + extra
	it["emote"] = id
	_buy_box(it, String(it.icon), func(): return AGG.comprar(id), "gest")

## confirmar a compra do gesto (entra sozinho na roda; Inventário > GESTOS)
func _ask_gesto(id: String) -> void:
	var it: Dictionary = (EM.LIST[id] as Dictionary).duplicate()
	it["desc"] = Game.t(String(it.get("desc", ""))) + "\n\n" + Game.t("Fica no Inventário, em GESTOS, e entra sozinho na roda. Na partida, segure o botão de gestos; no saguão, toque no seu personagem.")
	it["emote"] = id
	_buy_box(it, String(it.icon), func(): return EM.comprar(id), "gest")

# ---------------- ENTRADAS (entradas.gd): a chegada na equipe, com Moedas DZ ----------------
func _entradas() -> void:
	var vb := _lista()
	var cols := _cols(300.0, 2, 4)
	var cw := _cw(cols)
	_secao(vb, "ENTRADAS · MOEDAS DZ", true)
	var gr := _grade(vb, cols)
	for id in ENT.a_venda():
		var eid := String(id)
		var E: Dictionary = ENT.LIST[eid]
		_item_card(gr, Vector2(cw, cw * 1.2), {"nome": String(E.name), "rar": String(E.get("rar", "lendario")), "img": String(E.icon),
			"preco": int(E.dz), "dz": true, "own": ENT.tem(eid), "tipo": "ENTRADA", "buy": func(): _ask_entrada(eid)})
	_fim(vb)

## confirmar a compra da entrada (fica equipada se nenhuma estiver; Inventário > ENTRADAS)
func _ask_entrada(id: String) -> void:
	var it: Dictionary = (ENT.LIST[id] as Dictionary).duplicate()
	it["desc"] = Game.t(String(it.get("desc", ""))) + "\n\n" + Game.t("Fica no Inventário, em ENTRADAS. Quando você entra numa equipe, todos no saguão veem a sua chegada.")
	it["entrada"] = id
	_buy_box(it, String(it.icon), func(): return ENT.comprar(id), "entr")

# ---------------- ARMAS: skins de arma à venda (gun_skin.gd) ----------------
func _guns() -> void:
	var vb := _lista()
	_secao(vb, "LENDÁRIAS · MOEDAS DZ", true)
	var gr := _grade(vb, 2)
	var ww := _cw(2)
	for id in GunSkin.SKINS:
		if GunSkin.SKINS[id].has("dz"):
			_gun_card(gr, String(id), Vector2(ww, _alt_larga(ww)))
	# pinturas (comuns e raras) com dinheiro, por tipo de arma: a rara de cada arma e depois a comum
	var cols := _cols(290.0, 3, 4)
	var cw := _cw(cols)
	for K in [["rifle", "FUZIS"], ["smg", "SUBMETRALHADORAS"], ["shotgun", "ESCOPETAS"], ["sniper", "SNIPERS"], ["pistol", "PISTOLAS"]]:
		var ids := []
		for w in DZItems.weapons_of(String(K[0])):
			for rr in ["raro", "comum"]:
				for id in GunSkin.for_weapon(String(w)):
					if GunSkin.SKINS[id].has("price") and String(GunSkin.SKINS[id].rar) == rr:
						ids.append(String(id))
		if ids.is_empty():
			continue
		_secao(vb, String(K[1]) + " · DINHEIRO", false)
		var g2 := _grade(vb, cols)
		for id in ids:
			_gun_card_din(g2, id, Vector2(cw, cw * 0.78))
	_fim(vb)

## cartão largo de lendária de arma (Moedas DZ); a temporária do passe mostra o tempo que falta contando ao vivo
func _gun_card(parent: Control, id: String, sz: Vector2) -> void:
	var it: Dictionary = GunSkin.info(id)
	var own := GunSkin.bought(id)
	var o := {"nome": String(it.name), "rar": String(it.get("rar", "comum")), "img": String(it.icon), "preco": int(it.dz), "dz": true,
		"own": own, "largo": true, "nuvem": ["arma:" + id],
		"buy": func(): _buy_box(it, String(it.icon), func(): return GunSkin.buy(id), "arma", true, ["arma:" + id])}
	if not own and GunSkin.owned(id):
		o["tempo"] = func(tl: Label) -> void:
			tl.text = "TEMPORÁRIA · " + GunSkin.left_text(id)
			TS.live(tl, func() -> int: return GunSkin.left(id), func(t: String) -> String: return "TEMPORÁRIA · " + t, func() -> void:
				if tab == "arma":
					show_tab("arma"))      # venceu: o cartão volta a ser só de compra
	_item_card(parent, sz, o)

## cartão de skin de pintura de arma (dinheiro): a foto da arma pintada, nome, raridade e preço
func _gun_card_din(parent: Control, id: String, sz: Vector2) -> void:
	var it: Dictionary = GunSkin.info(id)
	_item_card(parent, sz, {"nome": String(it.name), "rar": String(it.get("rar", "comum")), "img": String(it.icon), "preco": int(it.price),
		"dz": false, "own": GunSkin.bought(id), "nuvem": ["arma:" + id],
		"buy": func(): _buy_box(it, String(it.icon), func(): return GunSkin.buy(id), "arma", true, ["arma:" + id])})

# ---------------- VEÍCULOS: skins de veículo à venda (veh_skin.gd): lendárias em Moedas DZ, o resto em dinheiro ----------------
func _vehicles() -> void:
	var vb := _lista()
	var cols := _cols(205.0, 4, 6)
	var cw := _cw(cols)
	var ww := _cw(2)
	# lendárias (Moedas DZ) de todos os veículos juntas, duas por linha; o tipo do veículo vai numa etiqueta
	var lend := []
	for K in VS.KINDS:
		for id in VS.for_sale(String(K[0]), true):
			lend.append([String(K[0]), String(id), String(K[1])])
	if not lend.is_empty():
		_secao(vb, "LENDÁRIAS · MOEDAS DZ", true)
		var gl := _grade(vb, 2)
		for e in lend:
			_veh_card_dz(gl, e[0], e[1], Vector2(ww, _alt_larga(ww)), e[2])
	# o resto, com dinheiro, separado por veículo
	for K in VS.KINDS:
		var kind := String(K[0])
		var ids: Array = VS.for_sale(kind, false)
		if ids.is_empty():
			continue
		_secao(vb, String(K[1]) + " · DINHEIRO", false)
		var gr := _grade(vb, cols)
		for id in ids:
			_veh_card(gr, kind, String(id), Vector2(cw, cw * 1.3))
	_fim(vb)

## cartão largo de skin lendária de veículo (Moedas DZ): o mesmo desenho do cartão de arma; temporária do passe
## mostra o tempo que falta contando ao vivo
func _veh_card_dz(parent: Control, kind: String, id: String, sz: Vector2, tipo := "") -> void:
	var it: Dictionary = VS.info(kind, id)
	var icon: String = VS.ICONS % [kind, id]
	var o := {"nome": String(it.name), "rar": String(it.get("rar", "comum")), "img": icon, "preco": int(it.dz), "dz": true,
		"own": VS.bought(kind, id), "largo": true, "nuvem": ["veiculo:%s:%s" % [kind, id]], "tipo": tipo,
		"buy": func(): _buy_box(it, icon, func(): return VS.buy(kind, id), "veic", false, ["veiculo:%s:%s" % [kind, id]])}
	if VS.is_temp(kind, id):
		o["tempo"] = func(tl: Label) -> void:
			TS.live(tl, func() -> int: return VS.left(kind, id), func(t: String) -> String: return "TEMPORÁRIA · " + t, func() -> void:
				if tab == "veic":
					show_tab("veic"))      # venceu: o cartão volta a ser só de compra
	_item_card(parent, sz, o)

func _veh_card(parent: Control, kind: String, id: String, sz: Vector2) -> void:
	var it: Dictionary = VS.info(kind, id)
	var icon: String = VS.ICONS % [kind, id]
	_item_card(parent, sz, {"nome": String(it.name), "rar": String(it.get("rar", "comum")), "img": icon, "preco": int(it.price),
		"dz": false, "own": VS.bought(kind, id), "nuvem": ["veiculo:%s:%s" % [kind, id]],
		"buy": func(): _buy_box(it, icon, func(): return VS.buy(kind, id), "veic", false, ["veiculo:%s:%s" % [kind, id]])})

# ---------------- ITENS: os cartões (Moedas DZ, cartoes.gd) ----------------
## CARTÃO CRIAR SALA e CARTÃO DE TROCA DE NOME pelo preço normal, em cartões largos; quem já tem vê quantos tem
func _itens() -> void:
	var vb := _lista()
	_secao(vb, "CARTÕES · MOEDAS DZ", true)
	var gr := _grade(vb, 2)
	var ww := _cw(2)
	for tipo in ["sala", "nome"]:
		var tp := String(tipo)
		var o := {"nome": CT.nome(tp), "rar": CT.rar(tp), "img": CT.icone(tp), "preco": CT.preco(tp), "dz": true, "own": false,
			"largo": true, "mip": true, "tipo": "CARTÃO", "buy": func(): _comprar_cartao(false, tp)}
		var n := CT.qtd(tp)
		if n > 0:
			o["tempo"] = func(tl: Label) -> void: tl.text = Game.t("VOCÊ TEM %d") % n
		_item_card(gr, Vector2(ww, _alt_larga(ww)), o)
	# PET: as águias (pets.gd), a de Reconhecimento e a Águia de Fogo (lendária), só no Clássico e no Ranqueado
	_secao(vb, "PET · MOEDAS DZ", true)
	var gp := _grade(vb, 2)
	var PT = load("res://scripts/pets.gd")
	for pid in PT.AGUIAS:
		var id := String(pid)
		var o := {"nome": String(PT.NOME[id]), "rar": "lendario", "img": String(PT.ICONE[id]),
			"preco": int(PT.PRECO[id]), "dz": true, "own": PT.comprada(id), "largo": true, "tipo": "PET", "buy": func(): _comprar_aguia(id)}
		if PT.temporaria(id):
			# a do passe (temporária): o tempo que falta; comprando aqui ela fica para sempre
			o["tempo"] = func(tl: Label) -> void:
				TS.live(tl, func() -> int: return PT.resta(id), func(t: String) -> String: return "TEMPORÁRIA · " + t, func() -> void:
					if tab == "item":
						show_tab("item"))      # venceu: o cartão volta a ser só de compra
		_item_card(gp, Vector2(ww, _alt_larga(ww)), o)
	_fim(vb)

## uma águia com Moedas DZ (pets.gd grava e já deixa ela equipada; volta para ITENS)
func _comprar_aguia(id := "aguia") -> void:
	var PT = load("res://scripts/pets.gd")
	var it := {"name": String(PT.NOME[id]), "rar": "lendario", "dz": int(PT.PRECO[id]), "desc": String(PT.DESC_BR[id])}
	_buy_box(it, String(PT.ICONE[id]), func(): return PT.comprar(id), "item", false)

## o que a caixa de compra mostra do cartão (com "de": o preço de antes, na promoção da RECARGA)
func _info_cartao(preco: int, promo: bool, tipo := "nome") -> Dictionary:
	var it := {"name": CT.nome(tipo), "rar": CT.rar(tipo), "dz": preco, "mip": true, "ct": tipo,
		"desc": "Troque o nome da sua conta uma vez. O cartão fica no Inventário, em OUTROS > CARTÕES, e não vence."}
	if tipo == "sala":
		it["desc"] = "Crie salas personalizadas 1 x 1, 2 x 2 ou 4 x 4 para jogar com os amigos. O cartão fica no Inventário, em OUTROS > CARTÕES, e não vence; é gasto quando a partida da sala começa."
	if promo:
		it["de"] = CT.preco(tipo)
	return it

## compra um cartão com Moedas DZ (vai para o inventário e não vence); false se faltam moedas
func _compra_cartao(preco: int, tipo := "nome") -> bool:
	var P: Dictionary = Game.profile
	if int(P.get("dz", 0)) < preco:
		return false
	P["dz"] = int(P.get("dz", 0)) - preco
	CT.add(tipo, 0)
	Game.save()
	return true

## promo: a promoção das OFERTAS (RECARGA, volta para lá; só o de troca de nome); senão o preço normal da aba ITENS
func _comprar_cartao(promo: bool, tipo := "nome") -> void:
	var preco: int = CT.PRECO_PROMO if promo else CT.preco(tipo)
	_buy_box(_info_cartao(preco, promo, tipo), CT.icone(tipo), func(): return _compra_cartao(preco, tipo), "of" if promo else "item", true)

## a compra vai para a estatística do app da equipe (compras na nuvem)
func _anotar_compra(it: Dictionary, ids: Array) -> void:
	var C = get_tree().root.get_node_or_null("Conta") if is_inside_tree() else null
	if C == null or not C.has_method("compra"):
		return
	var item := String(ids[0]) if not ids.is_empty() else (("cartao:" + String(it.get("ct", "nome"))) if bool(it.get("mip", false)) else String(it.get("name", "")))
	if it.has("chav"):
		item = "chaveiro:" + String(it.chav)
	elif it.has("emote"):
		item = "gesto:" + String(it.emote)
	elif it.has("entrada"):
		item = "entrada:" + String(it.entrada)
	var dz := it.has("dz")
	C.compra(item, "dz" if dz else "din", int(it.dz if dz else it.get("price", 0)))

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

## fundo arredondado com borda
static func _caixa(bg: Color, border: Color, radius := 6, bw := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	return sb

func _btn(parent: Control, pos: Vector2, size: Vector2, bg: Color, border: Color, radius := 6) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	p.add_theme_stylebox_override("panel", _caixa(bg, border, radius, 2))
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
			out = Game.milhar() + out
	return out
