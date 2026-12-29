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
const TEMA = preload("res://scripts/ui_tema.gd")      # visual novo (grafite, verde militar, âmbar nas ações)
const IU = preload("res://scripts/inv_ui.gd")         # peças comuns do inventário, armas e mochila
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
var _ins := Vector4.ZERO       # recuos da área segura (entalhe da câmera): esquerda, cima, direita, baixo

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	_ins = TEMA.recuos_seguros(self)
	_cx = _vs.x - 16.0 - CAT_W - _ins.z
	_px = _cx - 12.0 - clampf(_vs.x * 0.47, 540.0, 660.0)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = TEMA.tema()                    # letra, botões e barras de rolagem do visual novo
	add_child(root)
	show = load("res://scripts/showroom.gd").new()
	root.add_child(show)
	show.setup(_vs, 16.0 + _ins.x, _px)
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
	TEMA.entrar(self)                           # entra deslizando de leve e aparecendo

# ---------------- fundo e topo ----------------
func _backdrop() -> void:
	# escurece a direita (painel e categorias) e um pouco a esquerda (botões)
	IU.degrade(root, Vector2.ZERO, Vector2(260.0 + _ins.x, _vs.y), true, 0.55)
	var w := _vs.x - _px + 160.0
	IU.degrade(root, Vector2(_vs.x - w, 0), Vector2(w, _vs.y), false, 0.92)

func _header() -> void:
	# o cabeçalho de todas as telas: voltar à esquerda (fecha a tela, como o X de antes) e o título
	TEMA.cabecalho(root, "ARMAS", close)

# ---------------- direita: coluna das categorias ----------------
func _build_cats() -> void:
	var top := TEMA.ALT_CABECALHO + 12.0
	_cats = Panel.new()
	_cats.position = Vector2(_cx, top)
	_cats.size = Vector2(CAT_W, _vs.y - top - 12.0)
	_cats.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"chanfros": [TEMA.CHANFRO, 0, TEMA.CHANFRO, 0]}))
	root.add_child(_cats)

## as categorias: abas em pé com a foto de uma arma e o nome; a escolhida fica verde (a do tema)
func _paint_cats() -> void:
	for c in _cats.get_children():
		if c is Panel:
			c.queue_free()
	var pad := 8.0
	var gap := 6.0
	var n := CATS.size()
	var sq := Vector2(CAT_W - pad * 2.0, (_cats.size.y - pad * 2.0 - gap * (n - 1)) / n)
	for i in n:
		var C: Array = CATS[i]
		var id := String(C[0])
		var on := id == cat
		var p := Panel.new()
		p.position = Vector2(pad, pad + i * (sq.y + gap))
		p.size = sq
		p.pivot_offset = sq * 0.5
		_cats.add_child(p)
		# a foto de uma arma da categoria e o nome embaixo (diminui a letra se não couber)
		var ph := _pic(p, FOTO % String(C[2]), Vector2(14, 8), Vector2(sq.x - 22, sq.y - 44))
		ph.modulate = Color.WHITE if on else Color(0.8, 0.83, 0.8, 0.85)
		var nm := IU.rot(p, String(C[1]), Vector2(4, sq.y - 38), "aba", 18, TEMA.TEXTO if on else TEMA.TEXTO_2)
		nm.size = Vector2(sq.x - 4, 32)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(nm, sq.x - 16, 0.73)
		# quantas skins o jogador tem nas armas dessa categoria
		var k := 0
		for w in DZItems.weapons_of(id):
			k += _owned(String(w)).size()
		if k > 0:
			var bd := TEMA.tag(p, str(k), TEMA.VERDE_CLARO, TEMA.TINTA)
			bd.size = bd.get_combined_minimum_size()
			bd.position = Vector2(sq.x - bd.size.x - 5, 5)
		var h := IU.hit(p, func(): show_cat(id), "aba")
		TEMA.estados_hit(h, p, TEMA.caixa_aba("selecionada" if on else "normal", true), TEMA.caixa_aba("pressionada", true))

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
	var top := TEMA.ALT_CABECALHO + 12.0
	_box = Panel.new()
	_box.position = Vector2(_px, top)
	_box.size = Vector2(w, _vs.y - top - IU.ALT_ACOES - 24.0)
	_box.add_theme_stylebox_override("panel", TEMA.caixa_painel("normal"))
	root.add_child(_box)
	_head = Control.new()
	_head.size = Vector2(w, 58)
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_head)
	# filtro de raridade (a mesma peça do VESTUÁRIO), só na grade de skins
	_tabs = Control.new()
	_tabs.position = Vector2(0, 62)
	_tabs.size = Vector2(w, 50)
	_tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_tabs)
	_rtabs = IU.abas_raridade(_tabs, Vector2(12, 0), Vector2(w - 24, 46), RAR_TABS, func(key: String):
		rar = key
		_paint_rtabs()
		_fill())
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
	_foot.position = Vector2(_px, _vs.y - IU.ALT_ACOES - 12.0)
	_foot.size = Vector2(w, IU.ALT_ACOES)
	root.add_child(_foot)

func _paint_rtabs() -> void:
	IU.pintar_raridade(_rtabs, rar)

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
	var top := 118.0 if skins else 66.0
	_scroll.position = Vector2(12, top)
	_scroll.size = Vector2(w - 24, _box.size.y - top - 12)
	_empty.position = _scroll.position
	_empty.size = _scroll.size
	_draw_head()
	if skins:
		_grid.columns = 4
		var L := _skins(weapon)
		var cw := (_scroll.size.x - 3 * 10.0 - 8.0) / 4.0
		var novos := []
		for e in L:
			novos.append(IU.na_grade(_card(e, Vector2(cw, cw * 1.12)), _grid))
		TEMA.entrar_lista(novos, 0.025, Vector2(0, 8), 0.25)      # os cartões aparecem em cascata
		if L.is_empty():
			IU.vazio(_empty, "rifle", "NENHUM ITEM")
	else:
		_grid.columns = 2
		var cw := (_scroll.size.x - 10.0 - 8.0) / 2.0
		var novos := []
		for wid in DZItems.weapons_of(cat):
			novos.append(IU.na_grade(_wcard(String(wid), Vector2(cw, cw * 0.56)), _grid))
		TEMA.entrar_lista(novos, 0.03, Vector2(0, 8), 0.2)
	_foot_draw()

## topo do painel: o nome da categoria (lista) ou voltar + o nome da arma (grade de skins)
func _draw_head() -> void:
	for c in _head.get_children():
		c.queue_free()
	var w := _head.size.x
	var right := ""
	var rcol := TEMA.TEXTO_3
	var r := IU.rot(_head, "", Vector2(0, 18), "corpo_forte", 15, rcol)
	if weapon == "":
		var t := IU.rot(_head, _cat_name(cat), Vector2(16, 8), "titulo_secao", 30)
		right = Game.t("%d ARMAS") % DZItems.weapons_of(cat).size()
		r.text = right
		DZUI.cabe(t, w - 48.0 - DZUI.largura(r), 0.7)
	else:
		# voltar para a lista das armas da categoria (o mesmo de antes)
		var b := TEMA.botao_icone(_head, "back", _back, "fechar", 48.0)
		b.position = Vector2(14, 6)
		var n := _owned(weapon).size()
		right = _skins_text(n)
		if n > 0:
			rcol = TEMA.VERDE_CLARO
		r.text = right
		var livre := w - 74.0 - 30.0 - DZUI.largura(r)
		var t := IU.rot(_head, String(DZItems.WEAPONS[weapon].name), Vector2(74, 8), "titulo_secao", 30)
		DZUI.cabe(t, livre * 0.72, 0.7)
		var tw := minf(DZUI.largura(t), livre * 0.72)
		var ct := IU.rot(_head, _cat_name(cat), Vector2(74 + tw + 12, 19), "legenda", -1, TEMA.TEXTO_3)
		DZUI.cabe(ct, livre - tw - 12.0, 0.87)
	r.add_theme_color_override("font_color", rcol)
	r.size = Vector2(w - 18, 24)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var ln := ColorRect.new()
	ln.color = Color(TEMA.METAL, 0.22)
	ln.position = Vector2(12, 57)
	ln.size = Vector2(w - 24, 1)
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
func _wcard(w: String, size: Vector2) -> Button:
	var eq := GunSkin.equipped(w)
	var n := _owned(w).size()
	var it: Dictionary = GunSkin.info(eq)
	var r := String(it.get("rar", "comum")) if eq != "" else "comum"
	var c := TEMA.card(_grid, String(DZItems.WEAPONS[w].name), r, _tex(String(it.icon) if eq != "" else FOTO % w), func(): _open(w), size, "abrir")
	var im := c.get_node("Img") as TextureRect
	im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	im.offset_left = 14
	im.offset_right = -14
	im.offset_bottom = -46
	# nome (letra de título) e, à direita dele, quantas skins tem
	var sk := IU.rot(c, _skins_text(n), Vector2.ZERO, "corpo_forte", 14, TEMA.VERDE_CLARO if n > 0 else TEMA.TEXTO_3)
	var skw := DZUI.largura(sk)
	sk.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sk.offset_left = -skw - 14
	sk.offset_right = -12
	sk.offset_top = -42
	sk.offset_bottom = -6
	sk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sk.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var nm := c.get_node("Nome") as Label
	TEMA.aplicar_nivel(nm, "titulo_secao", 22)
	nm.offset_left = 12
	nm.offset_top = -44
	nm.offset_right = -skw - 24
	DZUI.cabe(nm, size.x - skw - 36.0, 0.72)
	# skin equipada: o nome dela no canto de cima, na cor da raridade
	if eq != "":
		var tg := IU.etiqueta(c, "", String(it.name), IU.cor(r).lightened(0.25))
		DZUI.cabe(tg.rotulo, size.x - 40.0, 0.93)
	# a arma da vitrine fica escolhida (verde, com as cantoneiras)
	TEMA.estado_card(c, "selecionado" if w == shown else "normal")
	if eq != "":
		IU.nuvem_card(c, Rect2(Vector2(14, 10), Vector2(size.x - 28, size.y - 56)), ["arma:" + eq], Callable(), 48.0)
	return c

## foto de arma ou skin (nula se o arquivo não existe)
func _tex(path: String) -> Texture2D:
	return load(path) if path != "" and ResourceLoader.exists(path) else null

## cartão de uma skin (o mesmo do inventário): raridade, foto, nome, tempo que falta (temporária) e a marca de equipada
func _card(e: Dictionary, size: Vector2) -> Button:
	var c := TEMA.card(_grid, String(e.name), String(e.rar), _tex(String(e.icon)), func(): _pick(e), size)
	(c.get_node("Img") as TextureRect).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	IU.nome_card(c)
	var picked: bool = sel == String(e.id)
	TEMA.estado_card(c, "selecionado" if picked else ("equipado" if e.on else "normal"))
	if picked and e.on:
		IU.selo_equipado(c)
	if String(e.get("excl", "")) != "":
		_faixa_excl(c, String(e.excl), size)
	if e.has("tmp"):
		var tg := IU.etiqueta(c, "clock", String(e.tmp), TEMA.AMBAR_CLARO)
		if e.has("left"):
			TS.live(tg.rotulo, e.left, Callable(), _tmp_done)
	var sid := String(e.id)
	if sid != "":
		# skin ainda não baixada: a nuvem no meio da foto (tocar nela baixa; no resto do cartão, prova como sempre)
		IU.nuvem_card(c, Rect2(Vector2(10, 10), Vector2(size.x - 20, size.y - 54)), ["arma:" + sid], func(): _vit_redo(), 52.0)
	return c

## exclusiva de passe: faixa vermelha em cima do nome (em 2 linhas se não couber numa)
func _faixa_excl(c: Control, t: String, size: Vector2) -> void:
	var nm := c.get_node_or_null("Nome") as Label
	var base := -50.0 if (nm and nm.max_lines_visible == 2) else -42.0
	var xb := Panel.new()
	xb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xb.add_theme_stylebox_override("panel", TEMA.caixa({"cor_topo": Color(TEMA.VERMELHO_ESC, 0.94), "cor_base": Color(TEMA.VERMELHO_ESC.darkened(0.25), 0.94),
		"borda": 0.0, "filete": 0.0, "faixa_lado": SIDE_TOP, "faixa": 1.0, "cor_faixa": Color(TEMA.VERMELHO_CLARO, 0.8)}))
	c.add_child(xb)
	var xl := IU.rot(xb, t, Vector2(6, 1), "corpo_forte", 13, TEMA.TEXTO)
	xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lw := size.x - 12.0
	var duas := DZUI.largura(xl) > lw
	if duas:
		xl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		xl.max_lines_visible = 2
		xl.add_theme_constant_override("line_spacing", -4)
	xl.size = Vector2(lw, 30.0 if duas else 17.0)
	var bh := 32.0 if duas else 19.0
	xb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	xb.offset_left = 1
	xb.offset_right = -1
	xb.offset_top = base - bh
	xb.offset_bottom = base
	var im := c.get_node_or_null("Img") as Control
	if im:
		im.offset_bottom = base - bh - 2.0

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
		var col: Color = IU.cor(String(it.get("rar", "comum"))) if eq != "" else TEMA.METAL
		var p := _info(Vector2(w, IU.ALT_ACOES), col)
		var nm := IU.rot(p, String(DZItems.WEAPONS[shown].name), Vector2(16, 8), "titulo_secao", 25)
		DZUI.cabe(nm, w - 32.0, 0.72)
		DZUI.icon(p, "rarity", Vector2(16, 51), 14, col if eq != "" else TEMA.TEXTO_3)
		var d := IU.rot(p, ("Skin equipada: " + String(it.name)) if eq != "" else "Visual original", Vector2(36, 46),
			"corpo_forte", 15, col.lightened(0.2) if eq != "" else TEMA.TEXTO_2)
		d.clip_text = true
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		d.size = Vector2(w - 60, 22)
		return
	var e := _cur()
	if e.is_empty():
		return
	var col: Color = IU.cor(String(e.rar))
	var info := _info(Vector2(w - IU.LARG_ACAO - 16.0, IU.ALT_ACOES), col)
	IU.nome_raridade(info, String(e.name), String(e.rar), String(RAR[e.rar][0]))
	var d2 := IU.desc(info, String(e.desc))
	if e.has("left"):
		var desc := String(e.desc)
		d2.add_theme_color_override("font_color", TEMA.AMBAR_CLARO)
		TS.live(d2, e.left, func(t: String) -> String: return Game.t("Temporária: some em %s. ") % t + Game.t(desc))
	if e.on:
		_big_btn(Vector2(w - IU.LARG_ACAO, 0), Vector2(IU.LARG_ACAO, IU.ALT_ACOES), "EQUIPADO", false, func(): pass)
		return
	_big_btn(Vector2(w - IU.LARG_ACAO, 0), Vector2(IU.LARG_ACAO, IU.ALT_ACOES), "EQUIPAR", true, func():
		GunSkin.equip(weapon, String(e.id))
		_draw_head()
		_refresh_cards()
		_foot_draw(), "confirmar")

func _info(size: Vector2, col: Color) -> Panel:
	return IU.caixa_info(_foot, Vector2.ZERO, size, col)

func _big_btn(pos: Vector2, size: Vector2, text: String, hot: bool, cb: Callable, som := "toque") -> void:
	# o botão grande da barra de ações: âmbar no EQUIPAR; no EQUIPADO, o estado (verde, com o visto). O texto é o
	# 1º filho do painel (o --equipar do lobby lê ele)
	IU.botao_acao(_foot, pos, size, text, "principal" if hot else ("estado" if text == "EQUIPADO" else "secundario"), cb, som)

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
	h.position = Vector2(16 + _ins.x, TEMA.ALT_CABECALHO + 16.0)
	h.size = Vector2(_px - 28 - _ins.x, _vs.y - TEMA.ALT_CABECALHO - 16.0 - 104.0)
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
	var x0 := 16.0 + _ins.x
	var y := _vs.y - 12.0 - 64.0
	# ARMA / PERSONAGEM: as duas abas juntas (a escolhida verde)
	_vbtn(Vector2(x0, y), Vector2(176, 64), "rifle", "ARMA", view == "arma", func(): _set_view("arma"))
	_vbtn(Vector2(x0 + 180, y), Vector2(232, 64), "soldier", "PERSONAGEM", view == "personagem", func(): _set_view("personagem"))
	# mira: o botão quadrado da mira (só a arma: olha pela mira; no personagem: ele mira); aceso enquanto mira
	var s := 84.0
	var b := Panel.new()
	b.position = Vector2(_px - s - 26.0, y - s - 20.0)
	b.size = Vector2(s, s)
	b.pivot_offset = b.size * 0.5
	_btns.add_child(b)
	DZUI.icon(b, "aim", Vector2((s - 40.0) * 0.5, 9), 40, TEMA.VERDE_CLARO.lightened(0.25) if aiming else TEMA.TEXTO)
	var ml := IU.rot(b, "Mira", Vector2(2, s - 30.0), "mini", 13, TEMA.TEXTO if aiming else TEMA.TEXTO_2)
	ml.uppercase = true
	ml.size = Vector2(s - 4, 20)
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(ml, s - 8.0, 1.0)
	var h := IU.hit(b, _aim)
	TEMA.estados_hit(h, b, IU.caixa_quadro("sel" if aiming else "cheio"), IU.caixa_quadro(("sel" if aiming else "cheio") + "_ap"))
	var sk := _cur_skin() if shown != "" else ""
	# skin exclusiva de passe: a faixa em cima da vitrine (fora da mira)
	var ex := GunSkin.excl_tag(sk)
	if ex != "" and not aiming:
		_tag(_btns, ex, Vector2(x0 + 8.0, TEMA.ALT_CABECALHO + 14.0))
	# INSPECIONAR: em cima de ARMA / PERSONAGEM
	if GunSkin.inspecao(sk):
		_vbtn(Vector2(x0, y - 74.0), Vector2(250, 62), "eye", "INSPECIONAR", false, _inspect, "botao")

## faixa da skin exclusiva (gun_skin.gd "excl"): vermelha escura, com o texto claro
func _tag(parent: Control, t: String, pos: Vector2, fs := 16) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", TEMA.caixa({"cor_topo": Color(TEMA.VERMELHO_ESC, 0.95), "cor_base": Color(TEMA.VERMELHO_ESC.darkened(0.25), 0.95),
		"borda": 1.0, "cor_borda": Color(TEMA.VERMELHO_CLARO, 0.55), "cor_borda_base": Color(TEMA.VERMELHO_CLARO, 0.2), "filete": 0.0,
		"chanfros": [0, 0, 8, 0], "faixa_lado": SIDE_LEFT, "faixa": 3.0, "cor_faixa": TEMA.VERMELHO_CLARO,
		"sombra": 8.0, "cor_sombra": Color(0, 0, 0, 0.35)}))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var l := IU.rot(p, t, Vector2(16, 0), "corpo_forte", fs, TEMA.TEXTO)
	var lw := DZUI.largura(l)
	p.position = pos
	p.size = Vector2(lw + 30, fs + 16)
	l.size = Vector2(lw, fs + 16)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p

## botão da vitrine: tipo "aba" (ARMA / PERSONAGEM, a escolhida verde) ou "botao" (INSPECIONAR, grafite)
func _vbtn(pos: Vector2, size: Vector2, ic: String, text: String, on: bool, cb: Callable, tipo := "aba") -> void:
	var b := Panel.new()
	b.position = pos
	b.size = size
	b.pivot_offset = size * 0.5
	_btns.add_child(b)
	var s := minf(30.0, size.y * 0.46)
	DZUI.icon(b, ic, Vector2(22, (size.y - s) * 0.5), s, TEMA.VERDE_CLARO.lightened(0.2) if on else TEMA.TEXTO_2)
	var l := IU.rot(b, text, Vector2(22 + s + 12, 0), "aba" if tipo == "aba" else "botao", 24, TEMA.TEXTO if (on or tipo != "aba") else TEMA.TEXTO_2)
	l.size = Vector2(size.x - s - 40, size.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, size.x - s - 52)                 # línguas de palavra comprida (ОРУЖИЕ)
	var h := IU.hit(b, cb, "aba")
	if tipo == "aba":
		TEMA.estados_hit(h, b, TEMA.caixa_aba("selecionada" if on else "normal", false, {"chanfros": [0, TEMA.CHANFRO, 0, TEMA.CHANFRO]}),
			TEMA.caixa_aba("pressionada", false, {"chanfros": [0, TEMA.CHANFRO, 0, TEMA.CHANFRO]}))
	else:
		TEMA.estados_hit(h, b, TEMA.caixa_botao("secundario", "normal"), TEMA.caixa_botao("secundario", "pressed"))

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
		var on: bool = e.pressed and e.position.x < _px and e.position.y > TEMA.ALT_CABECALHO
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
