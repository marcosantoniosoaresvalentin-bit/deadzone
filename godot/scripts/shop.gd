## LOJA DE ITENS (tela cheia, por cima do lobby): o cabeçalho do jogo (voltar e o título LOJA à esquerda, o saldo das
## duas moedas à direita), o menu de seções na coluna da esquerda (com o logo DEADZONE embaixo) e os itens no meio.
## Visual do jogo (scripts/ui_tema.gd): fundo grafite, cards na cor da raridade, COMPRAR em âmbar. Moedas DZ, dinheiro, PACOTES e OFERTAS
## ficam na RECARGA, uma tela separada (recarga.gd, aberta pelo + do saldo); os pacotes de moedas são desenhados
## aqui (_packs). O PASSE DE BATALHA tem o botão dele no saguão (não fica na loja).
##  - SKINS: roupas (camisetas, shorts, calças e conjuntos) e acessórios: lendárias com Moedas DZ, o resto com dinheiro
##  - ARMAS: skins de arma (lendárias com Moedas DZ, pinturas comuns e raras com dinheiro)
##  - VEÍCULOS: skins de veículo e paraquedas (veh_skin.gd); tudo o que se compra vai para o inventário
##  - GESTOS: os emotes da roda (emotes.gd) com dinheiro; comprado, entra sozinho na roda (Inventário > GESTOS)
##  - ITENS: o CARTÃO DE TROCA DE NOME pelo preço normal (Moedas DZ, cartoes.gd); vai para Inventário > OUTROS >
##    CARTÕES. A promoção dele (DE 100 POR 50) fica só nas OFERTAS da RECARGA
## Cartões: palco com o brilho da cor da raridade, etiqueta da raridade, nome e o preço numa caixa com a moeda
## (ADQUIRIDO e o selo verde quando já é do jogador). As listas rolam passando o dedo em cima dos cartões (arrastar.gd).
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
const TEMA = preload("res://scripts/ui_tema.gd")
const TOPO := 70.0                            # altura do cabeçalho (TEMA.ALT_CABECALHO)
const MENU_X := 18.0                          # coluna das seções (depois da área segura)
const MENU_W := 262.0
const RAR := {
	"lendario": ["LENDÁRIO", Color(1.0, 0.6, 0.12)],
	"epico": ["ÉPICO", Color(0.66, 0.32, 1.0)],
	"raro": ["RARO", Color(0.22, 0.58, 1.0)],
	"comum": ["COMUM", Color(0.6, 0.65, 0.68)],
}

static var _brilho_tex: GradientTexture2D
static var _cx_fundo: StyleBox
static var _cx_faixa: StyleBox
static var _tex_sombra: GradientTexture2D
var _ix := 0.0                                # recuo da área segura à esquerda
var _cab_dir: HBoxContainer                   # lado direito do cabeçalho (moedas)
var _saindo := false

func _ready() -> void:
	layer = 25
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = TEMA.tema()
	add_child(root)
	var vs := root.get_viewport_rect().size
	var ins := TEMA.recuos_seguros(root)
	_ix = ins.x
	_fundo()
	# coluna das seções: painel colado na esquerda, embaixo do cabeçalho, com o logo do jogo no pé
	var lat := Panel.new()
	lat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lat.position = Vector2(0, TOPO)
	lat.size = Vector2(_ix + MENU_X + MENU_W + 18.0, vs.y - TOPO)
	lat.add_theme_stylebox_override("panel", TEMA.caixa_painel_lateral(SIDE_LEFT))
	root.add_child(lat)
	_logo(Vector2(_ix + MENU_X, vs.y - 60.0))
	# cabeçalho: voltar (fecha a loja, como o VOLTAR de antes), o título e o saldo das duas moedas à direita
	var cab := TEMA.cabecalho(root, _titulo(), _fechar)
	_cab_dir = cab.direita
	_wallet(vs)
	_menu()
	content = Control.new()
	content.position = Vector2(lat.size.x + 18.0, TOPO + 14.0)
	content.size = Vector2(vs.x - content.position.x - ins.z - 20.0, vs.y - content.position.y - 8.0)
	root.add_child(content)
	# aviso "EM BREVE" (no meio da área dos itens, numa janela do jogo)
	_toast = Panel.new()
	_toast.add_theme_stylebox_override("panel", TEMA.caixa_janela(false))
	_toast.size = Vector2(560, 120)
	_toast.position = Vector2(content.position.x + (content.size.x - 560) * 0.5, content.position.y + content.size.y * 0.5 - 60)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	root.add_child(_toast)
	var tl := TEMA.rotulo(_toast, "", "titulo_tela", TEMA.TEXTO)
	tl.size = Vector2(560, 120)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tl.text = "EM BREVE"
	_toast_l = tl
	show_tab(first_tab())
	TEMA.entrar(self, Vector2(0, 12))

## fecha a tela (o voltar do cabeçalho): some deslizando e sai
func _fechar() -> void:
	if _saindo:
		return
	_saindo = true
	TEMA.sair(self, queue_free)

## fundo neutro: grafite, o cenário do saguão bem apagado por trás e uma hachura fina (textura do tema)
func _fundo() -> void:
	var base := ColorRect.new()
	base.color = TEMA.GRAFITE
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(base)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/lobby_bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.42, 0.45, 0.46, 0.2)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	if _cx_fundo == null:
		_cx_fundo = TEMA.caixa({"cor_topo": Color(TEMA.GRAFITE_2, 0.1), "cor_base": Color(TEMA.GRAFITE, 0.6), "borda": 0.0,
			"filete": 0.0, "hachura": 10.0, "hachura_larg": 1.0, "cor_hachura": Color(TEMA.METAL, 0.03), "margens": [0, 0]})
	var tx := Panel.new()
	tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tx.set_anchors_preset(Control.PRESET_FULL_RECT)
	tx.add_theme_stylebox_override("panel", _cx_fundo)
	root.add_child(tx)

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

## nome do jogo: o logo (imagem), pequeno e apagado no pé da coluna das seções
func _logo(at: Vector2) -> void:
	var lg := DZUI.logo(root, at, 40, MENU_W - 40.0)
	lg.position.x = at.x + (MENU_W - lg.size.x) * 0.5
	lg.modulate = Color(1, 1, 1, 0.5)

## saldo (moedas DZ e dinheiro) nas pílulas do cabeçalho, com o + (abre a RECARGA)
func _wallet(_vs: Vector2) -> void:
	for w in _wal:
		if is_instance_valid(w):
			if w.get_parent():
				w.get_parent().remove_child(w)
			w.queue_free()
	_wal.clear()
	if _cab_dir == null:
		return
	var items := [["res://assets/ui/moeda_dz_loja.png", int(Game.profile.get("dz", 0)), "dz"], ["res://assets/ui/dinheiro.png", int(Game.profile.coins), "din"]]
	var f: Font = TEMA.fonte_corpo(800)
	for e in items:
		var tb: String = e[2]
		var txt := _fmt(int(e[1])) + (" DZ" if tb == "dz" else "")
		var w := maxf(184.0, f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, TEMA.FS_NUMERO).x + 104.0)
		var ch := TEMA.chip_moeda(_cab_dir, load(String(e[0])), txt, func(): _plus(tb), w)
		(ch.valor as Label).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_wal.append(ch.raiz)

func _menu() -> void:
	var y := TOPO + 16.0
	for e in TABS:
		_aba(String(e[0]), String(e[1]), String(e[2]), "", y, TEMA.ALT_ABA_V)
		y += TEMA.ALT_ABA_V + 8.0

## botão de uma seção no menu da esquerda (aba vertical do tema): ícone desenhado (icone) ou imagem (img) e o nome;
## a seção escolhida fica verde, com a faixa na esquerda
func _aba(k: String, nome: String, icone: String, img: String, y: float, h: float) -> Panel:
	var b := Panel.new()
	b.position = Vector2(_ix + MENU_X, y)
	b.size = Vector2(MENU_W, h)
	root.add_child(b)
	var ic: Control
	if img == "":
		ic = DZUI.icon(b, icone, Vector2(20, (h - 28) * 0.5), 28)
	else:
		var t := TextureRect.new()
		t.texture = load(img)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.position = Vector2(12, (h - 40) * 0.5)
		t.size = Vector2(40, 40)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.set_meta("imagem", true)
		b.add_child(t)
		ic = t
	ic.name = "I"
	var lb := TEMA.rotulo(b, "", "aba", TEMA.TEXTO_2)
	lb.name = "L"
	lb.position = Vector2(62, 0)
	lb.size = Vector2(MENU_W - 74.0, h)
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.text = nome
	DZUI.cabe(lb, MENU_W - 74.0, 0.7)
	var hb := DZUI.hit(b, func(): show_tab(k), "aba")
	TEMA.animar_toque(hb, b)
	hb.button_down.connect(func(): b.add_theme_stylebox_override("panel", TEMA.caixa_aba("pressionada", true)))
	hb.button_up.connect(func(): _estilo_aba(b, k == tab))
	_tab_btns[k] = b
	_estilo_aba(b, false)
	return b

func _estilo_aba(b: Panel, sel: bool) -> void:
	b.add_theme_stylebox_override("panel", TEMA.caixa_aba("selecionada" if sel else "normal", true))
	var ic := b.get_node_or_null("I") as CanvasItem
	if ic and not ic.has_meta("imagem"):
		ic.modulate = TEMA.VERDE_CLARO.lightened(0.2) if sel else TEMA.TEXTO_2
	var lb := b.get_node_or_null("L") as Label
	if lb:
		lb.add_theme_color_override("font_color", TEMA.TEXTO if sel else TEMA.TEXTO_2)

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
	var p := Panel.new()
	p.size = content.size - Vector2(0, 40)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro"))
	content.add_child(p)
	DZUI.icon(p, icone, Vector2((p.size.x - 88) * 0.5, p.size.y * 0.5 - 130), 88, Color(TEMA.TEXTO_3, 0.5))
	var l := TEMA.rotulo(p, "", "titulo_tela", TEMA.TEXTO_2)
	l.add_theme_font_size_override("font_size", 64)
	l.position = Vector2(0, p.size.y * 0.5 - 30)
	l.size = Vector2(p.size.x, 100)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.text = "EM BREVE"

## pacotes: 3 em cima e 2 embaixo (centralizados), todos do mesmo tamanho
func _packs(L: Array, img: String, suffix: String) -> void:
	var W := content.size.x
	var gap := 18.0
	var w3 := (W - gap * 2) / 3.0
	var h := (content.size.y - gap - 24.0) / 2.0
	var x2 := (W - (w3 * 2.0 + gap)) * 0.5
	for i in L.size():
		var e: Array = L[i]
		var pos := Vector2(i * (w3 + gap), 0) if i < 3 else Vector2(x2 + (i - 3) * (w3 + gap), h + gap)
		_card(pos, Vector2(w3, h), int(e[0]), int(e[1]), String(e[2]), "res://assets/ui/loja/%s_%d.png" % [img, mini(i, PACOTES_MAX - 1)], suffix, img == "din")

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
	var acc: Color = TEMA.OLIVA if cash else TEMA.AMBAR
	var c := Panel.new()
	c.position = pos
	c.size = sz
	c.add_theme_stylebox_override("panel", TEMA.caixa_card("normal", acc))
	content.add_child(c)
	# brilho da cor da moeda atrás da arte
	_brilho_em(c, Rect2(sz.x * 0.1, 40, sz.x * 0.8, sz.y - 100), Color(acc, 0.24))
	# quantidade: número branco + "DZ" âmbar (dinheiro: o cifrão na frente)
	var nm := TEMA.rotulo(c, "", "titulo_tela", TEMA.TEXTO)
	nm.add_theme_font_size_override("font_size", 38)
	nm.position = Vector2(0, 8)
	nm.text = ("$ " if cash else "") + _fmt(amount)
	var sx := TEMA.rotulo(c, "", "titulo_tela", TEMA.AMBAR_CLARO)
	sx.add_theme_font_size_override("font_size", 38)
	sx.position = Vector2(0, 8)
	sx.text = suffix
	var tw := nm.get_minimum_size().x + sx.get_minimum_size().x
	nm.position.x = (sz.x - tw) * 0.5
	sx.position.x = nm.position.x + nm.get_minimum_size().x
	# arte
	var t := TextureRect.new()
	t.texture = load(art)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = Vector2(10, 62)
	t.size = Vector2(sz.x - 20, sz.y - 62 - 72)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(t)
	# bônus: etiqueta âmbar no canto
	if bonus > 0:
		var rb := TEMA.tag(c, "+%d%%" % bonus, TEMA.AMBAR, TEMA.TINTA)
		var rl := rb.get_child(0) as Label
		rl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		rl.add_theme_font_override("font", TEMA.fonte_corpo(800))
		rl.add_theme_font_size_override("font_size", 18)
		rb.position = Vector2(sz.x - rb.get_combined_minimum_size().x - 12, 60)
	# preço: o botão âmbar de comprar (o cartão inteiro é o toque)
	var pb := Panel.new()
	pb.position = Vector2(sz.x * 0.1, sz.y - 64)
	pb.size = Vector2(sz.x * 0.8, 52)
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb.add_theme_stylebox_override("panel", TEMA.caixa_botao("principal", "normal"))
	c.add_child(pb)
	DZUI.icon(pb, "shop", Vector2(18, 12), 28, TEMA.TINTA)
	var pl := TEMA.rotulo(pb, "", "botao_principal", TEMA.TINTA)
	pl.add_theme_font_size_override("font_size", 28)
	pl.position = Vector2(50, 0)
	pl.size = Vector2(pb.size.x - 62, 52)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pl.text = "R$ " + price
	DZUI.cabe(pl, pb.size.x - 62, 0.6)
	var h := DZUI.hit(c, _soon)
	_toque_cta(h, c, pb)

# ---------------- peças das listas ----------------
## lista que rola e a coluna onde vão as seções (com a sombra no pé enquanto tem mais para baixo)
func _lista() -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.size = content.size
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(sc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(content.size.x - 10, 0)
	sc.add_child(vb)
	_sombra_pe(sc)
	return vb

## degradê escuro no pé da lista enquanto ainda tem coisa para rolar (o último cartão não parece cortado por erro)
func _sombra_pe(sc: ScrollContainer) -> void:
	if _tex_sombra == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(TEMA.GRAFITE, 0.0))
		gr.set_color(1, Color(TEMA.GRAFITE, 0.92))
		_tex_sombra = GradientTexture2D.new()
		_tex_sombra.gradient = gr
		_tex_sombra.fill_to = Vector2(0, 1)
		_tex_sombra.width = 4
		_tex_sombra.height = 32
	var f := TextureRect.new()
	f.texture = _tex_sombra
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.position = Vector2(0, content.size.y - 40.0)
	f.size = Vector2(content.size.x - 12.0, 40)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.visible = false
	content.add_child(f)
	var vb := sc.get_v_scroll_bar()
	var upd := func():
		if is_instance_valid(f) and is_instance_valid(vb):
			f.visible = vb.max_value - vb.page > 2.0 and vb.value < vb.max_value - vb.page - 2.0
	vb.changed.connect(upd)
	vb.value_changed.connect(func(_v): upd.call())

## espaço no fim da lista (o último cartão não fica colado embaixo)
func _fim(vb: VBoxContainer) -> void:
	var f := Control.new()
	f.custom_minimum_size = Vector2(0, 24)
	vb.add_child(f)

## título de seção: moeda, nome (letra de título do tema) e uma linha metálica fina até o fim
func _secao(vb: VBoxContainer, txt: String, dz: bool) -> void:
	var hd := Control.new()
	hd.custom_minimum_size = Vector2(0, 46)
	vb.add_child(hd)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/ui/moeda_dz_loja.png" if dz else "res://assets/ui/dinheiro.png")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(0, 5)
	ic.size = Vector2(36, 36)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd.add_child(ic)
	var l := TEMA.rotulo(hd, "", "titulo_secao", TEMA.TEXTO)
	l.position = Vector2(46, 7)
	l.text = txt
	var x := 46.0 + l.get_minimum_size().x + 16.0
	var ln := ColorRect.new()
	ln.color = Color(TEMA.METAL, 0.3)
	ln.position = Vector2(x, 23)
	ln.size = Vector2(maxf(0.0, vb.custom_minimum_size.x - x - 6.0), 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd.add_child(ln)
	var mk := ColorRect.new()
	mk.color = Color(TEMA.AMBAR if dz else TEMA.OLIVA, 0.85)
	mk.position = Vector2(x, 21)
	mk.size = Vector2(26, 5)
	mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd.add_child(mk)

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

## cartão de item à venda (card do tema na cor da raridade): palco com o brilho da raridade e a imagem, etiqueta da
## raridade em cima e, na faixa de baixo, nome e preço (ou ADQUIRIDO, com o selo verde no canto). o: nome, rar, img, preco, dz, own, buy (Callable), nuvem (o que a skin precisa
## ter baixado), largo (cartão deitado, das lendárias), tempo (Callable que recebe o rótulo do tempo que falta) e mip
## (foto diminuída com mipmaps: o cartão de troca de nome)
func _item_card(parent: Control, sz: Vector2, o: Dictionary) -> Panel:
	var rar := String(o.get("rar", "comum"))
	if not RAR.has(rar):
		rar = "comum"
	var col: Color = TEMA.cor_raridade(rar)
	var own := bool(o.get("own", false))
	var largo := bool(o.get("largo", false))
	var dz := bool(o.get("dz", false))
	var c := Panel.new()
	c.custom_minimum_size = sz
	c.add_theme_stylebox_override("panel", TEMA.caixa_card("equipado" if own else "normal", rar))
	parent.add_child(c)
	var faixa := 72.0 if largo else 84.0
	var ih := sz.y - faixa
	_brilho_em(c, Rect2(sz.x * 0.1, 10, sz.x * 0.8, ih - 10), Color(col, 0.34))
	var img := TextureRect.new()
	img.texture = load(String(o.img))
	if bool(o.get("mip", false)):
		img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(10, 34)
	img.size = Vector2(sz.x - 20, ih - 38)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(img)
	# etiquetas: a raridade e o tipo
	var et := TEMA.tag(c, String(RAR.get(rar, RAR.comum)[0]), col, TEMA.TINTA if rar == "lendario" else TEMA.TEXTO)
	et.position = Vector2(10, 10)
	if String(o.get("tipo", "")) != "":
		var ek := TEMA.tag(c, String(o.tipo), TEMA.CHUMBO_3, TEMA.TEXTO_2)
		ek.position = Vector2(10 + et.get_combined_minimum_size().x + 6, 10)
	if own:
		_selo_possui(c, sz)
	# faixa de baixo, mais escura: nome e preço
	var fx := Panel.new()
	fx.position = Vector2(1, ih)
	fx.size = Vector2(sz.x - 2, faixa - 4)
	fx.add_theme_stylebox_override("panel", _caixa_faixa())
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(fx)
	var nm := TEMA.rotulo(c, "", "corpo_forte", TEMA.TEXTO)
	var pb: Panel
	if largo:
		nm.add_theme_font_size_override("font_size", 21)
		nm.position = Vector2(16, ih + 6)
		nm.size = Vector2(sz.x * 0.52 - 20, 30)
		pb = _caixa_preco(c, Vector2(sz.x * 0.54, ih + 12), Vector2(sz.x * 0.46 - 14, 46), own)
		if o.has("tempo"):
			var tl := TEMA.rotulo(c, "", "legenda", TEMA.AMBAR_CLARO)
			tl.add_theme_font_override("font", TEMA.fonte_corpo(700))
			tl.position = Vector2(16, ih + 38)
			tl.size = Vector2(sz.x * 0.52 - 20, 24)
			(o.tempo as Callable).call(tl)
	else:
		nm.add_theme_font_size_override("font_size", 17)
		nm.position = Vector2(12, ih + 6)
		nm.size = Vector2(sz.x - 24, 28)
		pb = _caixa_preco(c, Vector2(10, ih + 37), Vector2(sz.x - 20, 40), own)
	nm.text = String(o.nome)
	nm.clip_text = true
	# nome numa linha só: letra menor se não couber (outras línguas) e "…" no fim (o corte liga antes da largura)
	var nw := (sz.x * 0.52 - 20) if largo else (sz.x - 24)
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size = Vector2(nw, nm.size.y)
	# nomes longos (russo) encolhem até 13 px; "…" só se ainda passar
	DZUI.cabe(nm, nw, maxf(0.66, 13.0 / float(nm.get_theme_font_size("font_size"))))
	if own:
		var ck := DZUI.icon(pb, "check", Vector2.ZERO, 20, TEMA.VERDE_CLARO.lightened(0.2))
		var l := TEMA.rotulo(pb, "", "corpo_forte", TEMA.VERDE_CLARO.lightened(0.3))
		l.add_theme_font_size_override("font_size", 18 if largo else 16)
		l.text = "ADQUIRIDO"
		DZUI.cabe(l, pb.size.x - 40.0, 0.7)
		var w := 26.0 + minf(l.get_minimum_size().x, pb.size.x - 40.0)
		ck.position = Vector2((pb.size.x - w) * 0.5, (pb.size.y - 20) * 0.5)
		l.position = Vector2(ck.position.x + 26, (pb.size.y - l.get_minimum_size().y) * 0.5)
	else:
		_price(pb, int(o.preco), 22 if largo else 19, dz)
		var h := DZUI.hit(c, o.buy, "abrir")
		_toque_card(h, c, pb)
	Nuvem.no_cartao(c, Rect2(img.position, img.size), o.get("nuvem", []))
	return c

## selo verde com o "check" no canto de cima à direita (o jogador já tem o item): o mesmo do "equipado" do tema
func _selo_possui(c: Control, sz: Vector2) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", TEMA.caixa_tag(TEMA.VERDE, {"margens": [5, 3], "chanfros": [0, 0, 7, 0],
		"cor_topo": Color("61763c"), "cor_base": Color("3b4a22")}))
	c.add_child(p)
	var ic := TextureRect.new()
	ic.texture = TEMA.icone_tex("check")
	ic.custom_minimum_size = Vector2(18, 18)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.modulate = TEMA.TEXTO
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ic)
	p.position = Vector2(sz.x - p.get_combined_minimum_size().x - 8, 8)

## caixa do preço (escura, com a linha metálica embaixo) ou do ADQUIRIDO (verde)
func _caixa_preco(parent: Control, pos: Vector2, sz: Vector2, own: bool) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _cx_preco(own, false))
	parent.add_child(p)
	return p

static func _cx_preco(own: bool, apertado: bool) -> StyleBox:
	if own:
		return TEMA.caixa_tag(TEMA.VERDE, {"chanfros": [8, 0, 8, 0], "cor_topo": Color("3a4824", 0.95),
			"cor_base": Color("242e17", 0.95), "borda": 1.0, "cor_borda": Color(TEMA.VERDE_CLARO, 0.5),
			"cor_borda_base": Color(TEMA.VERDE_CLARO, 0.15), "margens": [0, 0]})
	return TEMA.caixa_campo("focus" if apertado else "normal", {"chanfros": [8, 0, 8, 0], "margens": [0, 0]})

## faixa de baixo dos cartões (nome e preço): um pouco mais escura, com o filete metálico em cima
static func _caixa_faixa() -> StyleBox:
	if _cx_faixa == null:
		_cx_faixa = TEMA.caixa({"cor_topo": Color(TEMA.GRAFITE, 0.3), "cor_base": Color(TEMA.GRAFITE, 0.62), "borda": 0.0,
			"filete": 0.0, "chanfros": [0, 0, 10, 0], "faixa_lado": SIDE_TOP, "faixa": 1.0, "cor_faixa": Color(TEMA.METAL, 0.22),
			"margens": [0, 0]})
	return _cx_faixa

## retorno do toque nos cartões da lista: o cartão encolhe um pouco e a caixa do preço acende (sem gui_input: a lista
## continua rolando com o dedo)
func _toque_card(h: Button, c: Control, pb: Panel) -> void:
	TEMA.animar_toque(h, c)
	h.button_down.connect(func(): if is_instance_valid(pb): pb.add_theme_stylebox_override("panel", _cx_preco(false, true)))
	h.button_up.connect(func(): if is_instance_valid(pb): pb.add_theme_stylebox_override("panel", _cx_preco(false, false)))

## o mesmo para os cartões com o botão âmbar (pacotes e ofertas da RECARGA)
func _toque_cta(h: Button, c: Control, pb: Panel) -> void:
	TEMA.animar_toque(h, c)
	h.button_down.connect(func(): if is_instance_valid(pb): pb.add_theme_stylebox_override("panel", TEMA.caixa_botao("principal", "pressed")))
	h.button_up.connect(func(): if is_instance_valid(pb): pb.add_theme_stylebox_override("panel", TEMA.caixa_botao("principal", "normal")))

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

## preço com o maço de notas (ou a moeda DZ), centralizado na caixa (esquerda = encostado à esquerda)
func _price(pb: Control, n: int, fs: int, dz := false, esquerda := false) -> void:
	var t := TextureRect.new()
	t.texture = load("res://assets/ui/moeda_dz_loja.png" if dz else "res://assets/ui/dinheiro.png")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size = Vector2(fs + 12, fs + 12)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb.add_child(t)
	var l := TEMA.rotulo(pb, "", "numero", TEMA.AMBAR_CLARO if dz else TEMA.TEXTO)
	if fs >= 30:
		l.add_theme_font_override("font", TEMA.fonte_titulo(1))
	l.add_theme_font_size_override("font_size", fs)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = _fmt(n) + (" DZ" if dz else "")
	DZUI.cabe(l, pb.size.x - t.size.x - 18.0, 0.7)
	var w := t.size.x + 6 + l.get_minimum_size().x
	var x0 := 0.0 if esquerda else (pb.size.x - w) * 0.5
	t.position = Vector2(x0, (pb.size.y - t.size.y) * 0.5)
	l.position = Vector2(x0 + t.size.x + 6, (pb.size.y - l.get_minimum_size().y) * 0.5)

## confirmar a compra: a roupa grande, o preço e COMPRAR / CANCELAR
func _ask_buy(id: String) -> void:
	_buy_box(Outfit.info(id), "res://assets/outfit/%s_icone.png" % id, func(): return Outfit.buy(id), "skin", false, Conteudo.de_roupa(id))

## caixa de compra (janela do tema): imagem no palco da raridade, nome, raridade, descrição, preço e CANCELAR /
## COMPRAR (âmbar) (buy devolve se comprou);
## ids: o que a skin precisa ter baixado (a nuvem fica em cima da imagem; comprar não depende disso).
## Promoção (it.de = o preço de antes): a etiqueta PROMOÇÃO -X% e o preço de antes riscado ao lado da raridade
func _buy_box(it: Dictionary, icon: String, buy: Callable, back_tab: String, wide := false, ids := []) -> void:
	if _buy:
		_buy.queue_free()
	var vs := root.get_viewport_rect().size
	var rar := String(it.get("rar", "comum"))
	if not RAR.has(rar):
		rar = "comum"
	var col: Color = TEMA.cor_raridade(rar)
	_buy = Control.new()
	_buy.set_anchors_preset(Control.PRESET_FULL_RECT)
	_buy.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_buy)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = TEMA.VEU
	_buy.add_child(dim)
	dim.modulate.a = 0.0
	dim.create_tween().tween_property(dim, "modulate:a", 1.0, TEMA.T_ENTRA)
	var W := 720.0 if not wide else 760.0
	var H := 480.0
	var box := Panel.new()
	box.position = Vector2((vs.x - W) * 0.5, (vs.y - H) * 0.5)
	box.size = Vector2(W, H)
	box.add_theme_stylebox_override("panel", TEMA.caixa_janela())
	_buy.add_child(box)
	# palco do item: o card da raridade com o brilho atrás da imagem
	var ir := Rect2(24, 24, 250, H - 24 - 104) if not wide else Rect2(24, 24, W - 48, 170)
	var palco := Panel.new()
	palco.position = ir.position
	palco.size = ir.size
	palco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	palco.add_theme_stylebox_override("panel", TEMA.caixa_card("normal", rar, {"sombra": 0.0}))
	box.add_child(palco)
	_brilho_em(palco, Rect2(ir.size.x * 0.06, 4, ir.size.x * 0.88, ir.size.y - 8), Color(col, 0.42))
	var img := TextureRect.new()
	img.texture = load(icon)
	if bool(it.get("mip", false)):
		img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(10, 10)
	img.size = ir.size - Vector2(20, 20)
	palco.add_child(img)
	Nuvem.cobrir(img, ids, Callable(), true, 100.0)
	var tx := 298.0 if not wide else 28.0
	var ty := 30.0 if not wide else 206.0
	var tw := W - tx - 28.0
	var nm := TEMA.rotulo(box, "", "titulo_secao", TEMA.TEXTO)
	nm.add_theme_font_size_override("font_size", 30)
	nm.position = Vector2(tx, ty)
	nm.text = String(it.name)
	DZUI.cabe(nm, tw if not wide else W - tx - 330.0, 0.6)
	var et := TEMA.tag(box, String(RAR.get(rar, RAR.comum)[0]), col, TEMA.TINTA if rar == "lendario" else TEMA.TEXTO)
	(et.get_child(0) as Label).add_theme_font_size_override("font_size", 15)
	et.position = Vector2(tx, ty + 46)
	if it.has("de") and it.has("dz") and int(it.de) > int(it.dz):
		var pct := roundi(100.0 * (1.0 - float(it.dz) / float(it.de)))
		var pp := TEMA.tag(box, Game.t("PROMOÇÃO -%d%%") % pct, TEMA.AMBAR, TEMA.TINTA)
		var ppl := pp.get_child(0) as Label
		ppl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		ppl.add_theme_font_size_override("font_size", 15)
		pp.position = Vector2(tx + et.get_combined_minimum_size().x + 8, ty + 46)
		var de := TEMA.rotulo(box, "", "corpo_forte", TEMA.TEXTO_3)
		de.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		de.add_theme_font_size_override("font_size", 19)
		de.text = Game.t("DE %s DZ") % _fmt(int(it.de))
		de.position = Vector2(pp.position.x + pp.get_combined_minimum_size().x + 12, ty + 44)
		var risco := ColorRect.new()
		risco.color = Color(TEMA.VERMELHO_CLARO, 0.95)
		risco.position = de.position + Vector2(-3, 13)
		risco.size = Vector2(de.get_minimum_size().x + 6, 2.5)
		risco.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(risco)
	# descrição: no máximo 6 linhas (3 na caixa larga), para não passar por cima do preço
	var d := TEMA.rotulo(box, "", "corpo", TEMA.TEXTO_2)
	d.add_theme_font_size_override("font_size", 17 if not wide else 16)
	d.position = Vector2(tx, ty + 86)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(tw, 0)
	d.size = Vector2(tw, 150 if not wide else 66)
	d.max_lines_visible = 6 if not wide else 3
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	d.text = String(it.desc)
	# preço: alinhado com o texto, logo acima da linha dos botões (na caixa larga, à direita do nome)
	var pr := Control.new()
	pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pr.position = Vector2(tx, H - 104 - 62) if not wide else Vector2(W - 300, ty)
	pr.size = Vector2(tw, 54) if not wide else Vector2(272, 44)
	box.add_child(pr)
	_price(pr, int(it.dz if it.has("dz") else it.price), 34, it.has("dz"), not wide)
	var sep := ColorRect.new()
	sep.color = Color(TEMA.METAL, 0.2)
	sep.position = Vector2(24, H - 100)
	sep.size = Vector2(W - 48, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(sep)
	var cancel := _botao_tema(box, Vector2(24, H - 84), Vector2(250, 64), "CANCELAR", "secundario")
	_hit_tema(cancel, "secundario", func():
		_buy.queue_free()
		_buy = null, "fechar")
	var ok := _botao_tema(box, Vector2(W - 24 - 300, H - 84), Vector2(300, 64), "COMPRAR", "principal", "shop")
	_hit_tema(ok, "principal", func():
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
	TEMA.brilho_corrida(ok)
	TEMA.entrar(box, Vector2(0, 14))

## botão do tema feito de Panel (o visual) + texto (e ícone) no meio: tipo "principal" (âmbar) ou "secundario"
func _botao_tema(parent: Control, pos: Vector2, sz: Vector2, texto: String, tipo: String, icone := "") -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = sz
	b.add_theme_stylebox_override("panel", TEMA.caixa_botao(tipo, "normal"))
	parent.add_child(b)
	var cor := TEMA.TINTA if tipo == "principal" else TEMA.TEXTO
	var l := TEMA.rotulo(b, "", "botao_principal" if tipo == "principal" else "botao", cor)
	l.add_theme_font_size_override("font_size", 30 if tipo == "principal" else 26)
	l.text = texto
	var iw := 0.0
	var ic: TextureRect = null
	if icone != "":
		ic = DZUI.icon(b, icone, Vector2.ZERO, 30, cor)
		iw = 40.0
	DZUI.cabe(l, sz.x - 36.0 - iw, 0.6)
	var lw := minf(DZUI.largura(l), sz.x - 36.0 - iw)
	var x0 := (sz.x - lw - iw) * 0.5
	if ic:
		ic.position = Vector2(x0, (sz.y - 30) * 0.5)
	l.position = Vector2(x0 + iw, 0)
	l.size = Vector2(lw + 4.0, sz.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return b

## o toque do botão (DZUI.hit, com o som de sempre) e o retorno visual: a caixa apertada e o encolher do tema
func _hit_tema(b: Panel, tipo: String, cb: Callable, som := "toque") -> Button:
	var h := DZUI.hit(b, cb, som)
	TEMA.estados_hit(h, b, TEMA.caixa_botao(tipo, "normal"), TEMA.caixa_botao(tipo, "pressed"))
	return h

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
	_toast.add_theme_stylebox_override("panel", TEMA.caixa_janela(t.begins_with("SEM ")))
	_soon_show()

## comprar: por enquanto só "EM BREVE"
func _soon() -> void:
	_toast_l.text = "EM BREVE"
	_toast.add_theme_stylebox_override("panel", TEMA.caixa_janela(false))
	_soon_show()

func _soon_show() -> void:
	_toast_l.add_theme_font_size_override("font_size", TEMA.FS_TITULO_TELA + 12)
	DZUI.cabe(_toast_l, _toast.size.x - 40.0, 0.5)
	_toast.move_to_front()
	if _toast_tw:
		_toast_tw.kill()
	_toast.modulate.a = 1.0
	_toast.pivot_offset = _toast.size * 0.5
	_toast.scale = Vector2.ONE * 0.94
	_toast_tw = create_tween()
	_toast_tw.tween_property(_toast, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tw.tween_interval(1.0)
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
