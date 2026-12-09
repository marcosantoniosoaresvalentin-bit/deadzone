## VESTUÁRIO / INVENTÁRIO DA CONTA (aba INVENTÁRIO do lobby): tudo o que o jogador tem.
##  - esquerda: categorias — ARMAS (skins de arma: gun_skin.gd; a arma aparece grande no meio, com as chamas),
##    ROUPAS (abre: Conjuntos, Camisas, Calças, Calçados), ACESSÓRIOS, ÓCULOS,
##    MÁSCARAS, VEÍCULOS (skins de Avião, Helicóptero, Moto, Carro e Planador: o veículo aparece no meio,
##    girando, no lugar do personagem), GESTOS (emotes da roda) e OUTROS (Caixas, Cartões);
##  - meio: a VITRINE (showroom.gd), um cenário separado do lobby (pátio de aeroporto com hangar): só o
##    personagem com a roupa, ou só o veículo inteiro com a skin; arrastar gira. O lobby por trás não é
##    desenhado enquanto o inventário está aberto;
##  - direita: filtro por raridade (Todos, Lendário, Épico, Raro, Comum) e os cartões dos itens.
##    Tocar num cartão mostra o item no personagem (prova); EQUIPAR guarda; fechar desfaz a prova.
##  - gestos: tocar num gesto faz o personagem dançar; embaixo ficam os 8 lugares da roda: escolha o gesto
##    e toque num lugar para pôr ali (tocar num lugar ocupado sem gesto escolhido esvazia).
extends CanvasLayer

const Outfit := preload("res://scripts/outfit.gd")
const EM := preload("res://scripts/emotes.gd")
const VS := preload("res://scripts/veh_skin.gd")
const GunSkin := preload("res://scripts/gun_skin.gd")
const DZItems := preload("res://scripts/items.gd")
const RED := Color(0.86, 0.12, 0.12)
const INK := Color(0.035, 0.04, 0.05, 0.94)
const LINE := Color(1, 1, 1, 0.1)
const YEL := Color("ffc933")
const LEFT_W := 236.0
const RAR := {
	"lendario": ["LENDÁRIO", Color(1.0, 0.6, 0.12)],
	"epico": ["ÉPICO", Color(0.66, 0.32, 1.0)],
	"raro": ["RARO", Color(0.22, 0.58, 1.0)],
	"comum": ["COMUM", Color(0.6, 0.65, 0.68)],
}
const RAR_TABS := [["", "Todos"], ["lendario", "Lendário"], ["epico", "Épico"], ["raro", "Raro"], ["comum", "Comum"]]
## [id, nome, ícone, subcategorias]
const CATS := [
	["armas", "ARMAS", "rifle", []],
	["roupas", "ROUPAS", "shirt", [["conj", "CONJUNTOS", "hanger"], ["cima", "CAMISAS", "shirt"], ["calca", "CALÇAS", "pants"], ["pe", "CALÇADOS", "shoe"]]],
	["acess", "ACESSÓRIOS", "hat", [["mochila", "MOCHILAS", "bag"]]],
	["oculos", "ÓCULOS", "glasses", []],
	["masc", "MÁSCARAS", "mask", []],
	["veic", "VEÍCULOS", "car", [["aviao", "AVIÃO", "plane"], ["heli", "HELICÓPTERO", "heli"], ["moto", "MOTO", "moto"],
		["carro", "CARRO", "car"], ["planador", "PLANADOR", "ultralight"], ["paraquedas", "PARAQUEDAS", "glider"]]],
	["gest", "GESTOS", "gesture", []],
	["pet", "PET", "paw", []],
	["outros", "OUTROS", "box", [["caixa", "CAIXAS", "box"], ["cartao", "CARTÕES", "card"]]],
]

var lobby                      # lobby.gd (personagem, câmera, emotes)
var cat0 := "roupas"           # categoria que abre primeiro
var root: Control
var cat := "roupas"
var sub := ""
var rar := ""
var sel := ""                  # item escolhido (prova)
var _left: Control
var _grid: GridContainer
var _scroll: ScrollContainer
var _empty: Control
var _foot: Control
var _rtabs := {}
var _vs := Vector2.ZERO
var _px := 0.0                 # começo do painel da direita
var _closing := false
var show                       # showroom.gd (vitrine)
var _drag := -1

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	_px = maxf(_vs.x * 0.5, _vs.x - 760.0)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	show = load("res://scripts/showroom.gd").new()
	root.add_child(show)
	show.setup(_vs, LEFT_W, _px)
	_backdrop()
	_header()
	_build_left()
	_build_right()
	if lobby:
		lobby.ui.visible = false
		lobby.set_process_input(false)          # o lobby não gira o personagem dele nem abre a roda
	get_viewport().disable_3d = true            # o cenário do lobby não é desenhado por trás
	show_cat(cat0)
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)

# ---------------- fundo e topo ----------------
func _backdrop() -> void:
	# escurece os lados (o personagem fica no claro do meio) e listras finas na diagonal (marca do jogo)
	for side in 2:
		var tr := TextureRect.new()
		var gt := GradientTexture2D.new()
		var g := Gradient.new()
		g.set_color(0, Color(0.02, 0.02, 0.03, 0.92))
		g.set_color(1, Color(0.02, 0.02, 0.03, 0.0))
		gt.gradient = g
		gt.fill_from = Vector2(0, 0) if side == 0 else Vector2(1, 0)
		gt.fill_to = Vector2(1, 0) if side == 0 else Vector2(0, 0)
		tr.texture = gt
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var w := LEFT_W + 140.0 if side == 0 else _vs.x - _px + 160.0
		tr.size = Vector2(w, _vs.y)
		tr.position = Vector2(0 if side == 0 else _vs.x - w, 0)
		root.add_child(tr)
	var st := Control.new()
	st.set_anchors_preset(Control.PRESET_FULL_RECT)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.draw.connect(func():
		var c := Color(1, 1, 1, 0.025)
		var x := -_vs.y
		while x < _vs.x:
			st.draw_line(Vector2(x, _vs.y), Vector2(x + _vs.y, 0), c, 2.0)
			x += 22.0)
	root.add_child(st)
	# faixa de baixo (detalhe vermelho)
	var bar := Polygon2D.new()
	bar.polygon = PackedVector2Array([Vector2(0, _vs.y - 6), Vector2(_vs.x * 0.3, _vs.y - 6), Vector2(_vs.x * 0.3 + 6, _vs.y), Vector2(0, _vs.y)])
	bar.color = RED
	root.add_child(bar)

func _header() -> void:
	# nome do jogo (esquerda) e título com fechar (direita)
	var top := Polygon2D.new()
	top.polygon = PackedVector2Array([Vector2(0, 0), Vector2(LEFT_W + 120, 0), Vector2(LEFT_W + 80, 74), Vector2(0, 74)])
	top.color = INK
	root.add_child(top)
	var red := Polygon2D.new()
	red.polygon = PackedVector2Array([Vector2(LEFT_W + 120, 0), Vector2(LEFT_W + 132, 0), Vector2(LEFT_W + 92, 74), Vector2(LEFT_W + 80, 74)])
	red.color = RED
	root.add_child(red)
	var l1 := DZUI.label(root, "DEAD", Vector2(22, 6), 50, Color.WHITE, true)
	DZUI.label(root, "ZONE", Vector2(24 + l1.get_minimum_size().x, 6), 50, RED, true)
	var tw := 430.0
	var tp := Polygon2D.new()
	tp.polygon = PackedVector2Array([Vector2(_vs.x - tw, 0), Vector2(_vs.x, 0), Vector2(_vs.x, 74), Vector2(_vs.x - tw + 40, 74)])
	tp.color = INK
	root.add_child(tp)
	var t := DZUI.label(root, "VESTUÁRIO", Vector2(_vs.x - tw + 70, 8), 46, Color.WHITE, true)
	t.size = Vector2(260, 60)
	var x := Panel.new()
	x.position = Vector2(_vs.x - 86, 10)
	x.size = Vector2(64, 54)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.skew = Vector2(0.18, 0)
	sb.border_color = RED
	sb.border_width_bottom = 3
	x.add_theme_stylebox_override("panel", sb)
	root.add_child(x)
	DZUI.icon(x, "close", Vector2(18, 13), 28)
	DZUI.hit(x, close)

# ---------------- esquerda: categorias ----------------
func _build_left() -> void:
	_left = Control.new()
	_left.position = Vector2(0, 96)
	_left.size = Vector2(LEFT_W, _vs.y - 110)
	root.add_child(_left)

func _draw_left() -> void:
	for c in _left.get_children():
		c.queue_free()
	var y := 0.0
	var big := 60.0
	var small := 46.0
	var room := _left.size.y
	var n_subs := 0
	var cats := CATS.filter(func(C): return C[0] != "gest" or not EM.LIST.is_empty())   # sem emote: sem a aba
	for C in cats:
		if C[0] == cat:
			n_subs = (C[3] as Array).size()
	var need := cats.size() * (big + 6) + n_subs * (small + 4)
	if need > room:
		var k := room / need
		big *= k
		small *= k
	for C in cats:
		var on: bool = C[0] == cat
		_cat_row(Vector2(0, y), Vector2(LEFT_W - (0 if on else 14), big), String(C[1]), String(C[2]), on and sub == "", on, func(): show_cat(String(C[0])))
		y += big + 6
		if on:
			for S in C[3]:
				_sub_row(Vector2(14, y), Vector2(LEFT_W - 28, small), String(S[1]), String(S[2]), sub == S[0], func():
					sub = String(S[0]) if sub != String(S[0]) else ""
					_draw_left()
					_fill())
				y += small + 4

func _cat_row(pos: Vector2, size: Vector2, text: String, ic: String, lit: bool, open: bool, cb: Callable) -> void:
	var p := Panel.new()
	p.position = pos
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED if lit else (Color(0.3, 0.05, 0.06, 0.9) if open else INK)
	sb.skew = Vector2(-0.12, 0)
	sb.border_color = Color(1, 0.4, 0.35, 0.8) if lit else LINE
	sb.border_width_right = 4 if lit else 1
	sb.border_width_bottom = 1
	sb.shadow_color = Color(0.9, 0.1, 0.1, 0.35) if lit else Color(0, 0, 0, 0)
	sb.shadow_size = 10 if lit else 0
	p.add_theme_stylebox_override("panel", sb)
	_left.add_child(p)
	var s := size.y * 0.55
	DZUI.icon(p, ic, Vector2(22, (size.y - s) * 0.5), s)
	var l := DZUI.label(p, text, Vector2(22 + s + 16, 0), int(clampf(size.y * 0.38, 15, 24)), Color.WHITE, true)
	l.size = Vector2(size.x - s - 50, size.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(p, cb)

func _sub_row(pos: Vector2, size: Vector2, text: String, ic: String, lit: bool, cb: Callable) -> void:
	var p := Panel.new()
	p.position = pos
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.1) if lit else Color(0.03, 0.035, 0.045, 0.85)
	sb.border_color = RED if lit else LINE
	sb.border_width_left = 4
	sb.border_width_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	_left.add_child(p)
	var s := size.y * 0.5
	DZUI.icon(p, ic, Vector2(18, (size.y - s) * 0.5), s, YEL if lit else Color(1, 1, 1, 0.85))
	var l := DZUI.label(p, text, Vector2(18 + s + 12, 0), int(clampf(size.y * 0.36, 13, 19)), Color.WHITE if lit else Color(1, 1, 1, 0.8), false, true)
	l.size = Vector2(size.x - s - 36, size.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(p, cb)

func show_cat(id: String) -> void:
	if id == cat and _grid and _grid.get_child_count() > 0 and sub == "":
		return
	cat = id
	_pet_show(id == "pet")
	_veh_show("", "")
	sub = ""
	sel = ""
	_revert_preview()
	_draw_left()
	_fill()

# ---------------- direita: raridade, cartões e o botão ----------------
func _build_right() -> void:
	var w := _vs.x - _px - 22.0
	var frame := Panel.new()
	frame.position = Vector2(_px, 92)
	frame.size = Vector2(w, _vs.y - 92 - 104)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.045, 0.82)
	sb.border_color = LINE
	sb.set_border_width_all(1)
	sb.border_width_top = 0
	frame.add_theme_stylebox_override("panel", sb)
	root.add_child(frame)
	# abas de raridade (paralelogramos)
	var tw := w / float(RAR_TABS.size())
	for i in RAR_TABS.size():
		var R: Array = RAR_TABS[i]
		var t := Panel.new()
		t.position = Vector2(i * tw + 4, 4)
		t.size = Vector2(tw - 8, 46)
		frame.add_child(t)
		var lb := DZUI.label(t, String(R[1]), Vector2.ZERO, 21, Color.WHITE, true)
		lb.size = t.size
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var key: String = R[0]
		DZUI.hit(t, func():
			rar = key
			_paint_rtabs()
			_fill())
		_rtabs[key] = t
	_paint_rtabs()
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(10, 60)
	_scroll.size = Vector2(w - 20, frame.size.y - 70)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_scroll.add_child(_grid)
	_empty = Control.new()
	_empty.position = _scroll.position
	_empty.size = _scroll.size
	_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_empty)
	_foot = Control.new()
	_foot.position = Vector2(_px, _vs.y - 96)
	_foot.size = Vector2(w, 84)
	root.add_child(_foot)

func _paint_rtabs() -> void:
	for k in _rtabs:
		var t: Panel = _rtabs[k]
		var on: bool = k == rar
		var col: Color = RAR[k][1] if RAR.has(k) else RED
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col.r, col.g, col.b, 0.9) if on else Color(1, 1, 1, 0.04)
		sb.skew = Vector2(0.2, 0)
		sb.border_color = col if not on else Color(1, 1, 1, 0.6)
		sb.border_width_bottom = 3
		t.add_theme_stylebox_override("panel", sb)
		(t.get_child(0) as Label).add_theme_color_override("font_color", Color.WHITE if on else Color(1, 1, 1, 0.7))

## itens da categoria aberta: [{id, kind, name, desc, rar, icon, on}]
func items() -> Array:
	var out := []
	if cat == "roupas":
		if sub == "" or sub == "conj":
			for id in Outfit.SETS:
				if Outfit.has(id):
					out.append(_cloth(id, "set"))
		if sub == "" or sub == "cima":
			for id in Outfit.SHIRTS:
				if Outfit.has(id) and not Outfit.SHIRTS[id].has("set"):
					out.append(_cloth(id, "shirt"))
		if sub == "" or sub == "calca":
			for id in Outfit.PANTS:
				if Outfit.has(id) and not Outfit.PANTS[id].has("set"):
					out.append(_cloth(id, "pants"))
		if sub == "" or sub == "pe":
			for id in Outfit.SHOES:
				if Outfit.has(id):
					out.append(_cloth(id, "shoes"))
	elif cat == "acess":
		if sub == "" or sub == "mochila":
			for id in Outfit.BAGS:
				if Outfit.has(id):
					out.append(_cloth(id, Outfit.slot_of(id)))
	elif cat == "veic":
		for K in VS.KINDS:
			var k := String(K[0])
			if sub != "" and sub != k:
				continue
			var eq := VS.equipped(k)
			out.append({"id": k + ":", "kind": "veh", "vk": k, "skin": "", "name": "Original · " + String(K[1]).capitalize(),
				"desc": "Pintura original", "rar": "comum", "icon": VS.ICONS % [k, "padrao"], "on": eq == ""})
			for S in VS.owned(k):
				out.append({"id": k + ":" + String(S[0]), "kind": "veh", "vk": k, "skin": String(S[0]), "name": String(S[1]),
					"desc": String(S[3]), "rar": String(S[2]), "icon": VS.ICONS % [k, String(S[0])], "on": eq == String(S[0])})
	elif cat == "armas":
		var ws := []
		for k in GunSkin.SKINS:
			if not ws.has(String(GunSkin.SKINS[k].w)):
				ws.append(String(GunSkin.SKINS[k].w))
		for w in ws:
			var eq := GunSkin.equipped(w)
			out.append({"id": w + ":", "kind": "gun", "gw": w, "skin": "", "name": "Original · " + String(DZItems.WEAPONS[w].name),
				"desc": "Visual original", "rar": "comum", "icon": "res://assets/icons/loot/%s.png" % w, "on": eq == ""})
			for k in GunSkin.for_weapon(w):
				if not GunSkin.owned(k):
					continue
				var it: Dictionary = GunSkin.info(k)
				var e := {"id": w + ":" + k, "kind": "gun", "gw": w, "skin": k, "name": String(it.name), "desc": String(it.desc),
					"rar": String(it.rar), "icon": String(it.icon), "on": eq == k}
				if not GunSkin.bought(k):
					e["tmp"] = GunSkin.left_text(k)
					e["desc"] = "Temporária: some em %s. %s" % [GunSkin.left_text(k), String(it.desc)]
				out.append(e)
	elif cat == "pet":
		out.append({"id": "aguia", "kind": "pet", "name": "Águia de Reconhecimento",
			"desc": "Voa com você; no reconhecimento marca inimigos a até 100 m por 10 s (recarga de 120 s)",
			"rar": "lendario", "icon": "res://assets/pet/aguia_icone.png", "on": true})
	elif cat == "gest":
		var wh := EM.wheel()
		for id in EM.owned():
			var E: Dictionary = EM.LIST[id]
			out.append({"id": id, "kind": "emote", "name": E.name, "desc": "Gesto", "rar": String(E.get("rar", "comum")), "icon": E.icon, "on": wh.has(id)})
	if rar != "":
		out = out.filter(func(e): return e.rar == rar)
	var order := ["lendario", "epico", "raro", "comum"]
	out.sort_custom(func(a, b): return order.find(a.rar) < order.find(b.rar))
	return out

func _cloth(id: String, slot: String) -> Dictionary:
	var it: Dictionary = Outfit.info(id)
	return {"id": id, "kind": slot, "name": it.name, "desc": it.desc, "rar": String(it.get("rar", "comum")),
		"icon": "res://assets/outfit/%s_icone.png" % id, "on": Outfit.equipped(slot) == id}

func _fill() -> void:
	for c in _grid.get_children():
		c.queue_free()
	for c in _empty.get_children():
		c.queue_free()
	var L := items()
	var cw := (_scroll.size.x - 3 * 10.0 - 8.0) / 4.0
	for e in L:
		_card(e, Vector2(cw, cw * 1.12))
	if L.is_empty():
		var ic := "box"
		for C in CATS:
			if C[0] == cat:
				ic = String(C[2])
				for S in C[3]:
					if S[0] == sub:
						ic = String(S[2])
		var s := 92.0
		DZUI.icon(_empty, ic, Vector2((_empty.size.x - s) * 0.5, _empty.size.y * 0.5 - s), s, Color(1, 1, 1, 0.14))
		var l := DZUI.label(_empty, "NENHUM ITEM", Vector2(0, _empty.size.y * 0.5 + 10), 30, Color(1, 1, 1, 0.3), true)
		l.size = Vector2(_empty.size.x, 40)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if sel == "" and not L.is_empty():
		for e in L:
			if e.on:
				sel = e.id
				break
	if cat == "veic" or cat == "armas":
		var e := _cur()
		if e.is_empty() and not L.is_empty():
			sel = L[0].id
			e = L[0]
		if not e.is_empty():
			if cat == "armas":
				_gun_show(String(e.gw), String(e.skin))
			else:
				_veh_show(String(e.vk), String(e.skin))
	_foot_draw()

func _card(e: Dictionary, size: Vector2) -> void:
	var col: Color = RAR[e.rar][1]
	var c := Control.new()
	c.custom_minimum_size = size
	c.clip_contents = true
	_grid.add_child(c)
	# fundo: degradê da cor da raridade de baixo para cima
	var bg := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.06, 0.065, 0.08))
	g.set_color(1, Color(col.r * 0.55, col.g * 0.55, col.b * 0.55))
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	# brilho em losango atrás do item
	var glow := DZUI.icon(c, "rarity", Vector2(size.x * 0.15, size.y * 0.1), size.x * 0.7, Color(col.r, col.g, col.b, 0.12))
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := TextureRect.new()
	img.texture = load(String(e.icon))
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(10, 10)
	img.size = Vector2(size.x - 20, size.y - 48)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(img)
	# faixa de baixo: nome + barra da raridade
	var band := ColorRect.new()
	band.color = Color(0, 0, 0, 0.55)
	band.position = Vector2(0, size.y - 34)
	band.size = Vector2(size.x, 34)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(band)
	var nm := DZUI.label(c, String(e.name), Vector2(8, size.y - 32), 14, Color.WHITE, false, true)
	nm.size = Vector2(size.x - 16, 28)
	nm.clip_text = true
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var rb := ColorRect.new()
	rb.color = col
	rb.position = Vector2(0, size.y - 4)
	rb.size = Vector2(size.x, 4)
	rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(rb)
	# borda: escolhido (amarelo grosso) ou a cor da raridade
	var fr := Panel.new()
	fr.size = size
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	var picked: bool = sel == e.id
	sb.border_color = YEL if picked else Color(col.r, col.g, col.b, 0.55)
	sb.set_border_width_all(3 if picked else 1)
	sb.shadow_color = Color(YEL.r, YEL.g, YEL.b, 0.35) if picked else Color(0, 0, 0, 0)
	sb.shadow_size = 8 if picked else 0
	fr.add_theme_stylebox_override("panel", sb)
	c.add_child(fr)
	# temporária: quanto tempo falta, no canto de cima
	if e.has("tmp"):
		var tb := ColorRect.new()
		tb.color = Color(0, 0, 0, 0.6)
		tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(tb)
		DZUI.icon(tb, "clock", Vector2(4, 3), 16, YEL)
		var tl := DZUI.label(tb, String(e.tmp), Vector2(24, 0), 14, YEL, true)
		tb.size = Vector2(tl.get_minimum_size().x + 30, 22)
		tb.position = Vector2(size.x - tb.size.x - 4, 4)
	# equipado: canto com a marca
	if e.on:
		var tri := Polygon2D.new()
		tri.polygon = PackedVector2Array([Vector2(0, 0), Vector2(42, 0), Vector2(0, 42)])
		tri.color = RED if cat != "gest" else YEL
		c.add_child(tri)
		DZUI.icon(c, "check", Vector2(3, 3), 18, Color.WHITE if cat != "gest" else Color(0.1, 0.08, 0.02))
	DZUI.hit(c, func(): _pick(e))

## tocou num cartão: escolhe e mostra no personagem
func _pick(e: Dictionary) -> void:
	sel = e.id
	if lobby:
		if e.kind == "emote":
			show.play_emote(String(e.id))
		elif e.kind == "shirt":
			Outfit.apply(show.ch, String(e.id))
		elif e.kind == "shoes":
			Outfit.apply_shoes(show.ch, String(e.id))
		elif e.kind == "pants":
			Outfit.apply_pants(show.ch, String(e.id))
		elif String(e.kind).begins_with("bag"):
			var B: Dictionary = Outfit.BAGS[String(e.id)]
			preload("res://scripts/mochila.gd").wear(show.ch, int(B.lv), String(B.skin))
		elif e.kind == "set":
			var st: Dictionary = Outfit.SETS[String(e.id)]
			Outfit.apply(show.ch, String(st.top))
			Outfit.apply_pants(show.ch, String(st.bottom))
		elif e.kind == "veh":
			_veh_show(String(e.vk), String(e.skin))
		elif e.kind == "gun":
			_gun_show(String(e.gw), String(e.skin))
	_refresh_cards()
	_foot_draw()

func _refresh_cards() -> void:
	var y := _scroll.scroll_vertical
	for c in _grid.get_children():
		c.queue_free()
	var cw := (_scroll.size.x - 3 * 10.0 - 8.0) / 4.0
	for e in items():
		_card(e, Vector2(cw, cw * 1.12))
	_scroll.set_deferred("scroll_vertical", y)

func _cur() -> Dictionary:
	for e in items():
		if e.id == sel:
			return e
	return {}

# ---------------- rodapé: item escolhido + EQUIPAR (ou a roda dos gestos) ----------------
func _foot_draw() -> void:
	for c in _foot.get_children():
		c.queue_free()
	var e := _cur()
	var w := _foot.size.x
	if cat == "gest":
		_wheel_slots(e)
		return
	if e.is_empty():
		return
	var col: Color = RAR[e.rar][1]
	var info := Panel.new()
	info.size = Vector2(w - 300, 76)
	var sb := StyleBoxFlat.new()
	sb.bg_color = INK
	sb.border_color = col
	sb.border_width_left = 5
	info.add_theme_stylebox_override("panel", sb)
	_foot.add_child(info)
	DZUI.label(info, String(e.name), Vector2(16, 6), 24, Color.WHITE, true)
	DZUI.icon(info, "rarity", Vector2(16, 46), 14, col)
	DZUI.label(info, String(RAR[e.rar][0]), Vector2(36, 42), 15, col, false, true)
	var d := DZUI.label(info, String(e.desc), Vector2(130, 42), 14, Color(1, 1, 1, 0.6))
	d.size = Vector2(info.size.x - 140, 24)
	d.clip_text = true
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.clip_contents = true
	var on: bool = e.on
	if e.kind == "pet" or (e.kind == "veh" and on):
		_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "EQUIPADO", false, func(): pass)
		return
	if e.kind == "gun":
		if on:
			_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "EQUIPADO", false, func(): pass)
			return
		_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "EQUIPAR", true, func():
			GunSkin.equip(String(e.gw), String(e.skin))
			_refresh_cards()
			_foot_draw())
		return
	if e.kind == "veh":
		_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "EQUIPAR", true, func():
			VS.set_equipped(String(e.vk), String(e.skin))
			if lobby and lobby.has_method("veh_skins_changed"):
				lobby.veh_skins_changed()
			_refresh_cards()
			_foot_draw())
		return
	_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "REMOVER" if on else "EQUIPAR", not on, func():
		var slot: String = e.kind
		Outfit.set_equipped("" if on else String(e.id), slot)
		Outfit.apply_all(show.ch)
		if lobby:
			Outfit.apply_all(lobby.ch)
		_refresh_cards()
		_foot_draw())

func _big_btn(pos: Vector2, size: Vector2, text: String, hot: bool, cb: Callable) -> void:
	var b := Panel.new()
	b.position = pos
	b.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED if hot else Color(0.12, 0.13, 0.15, 0.95)
	sb.skew = Vector2(0.22, 0)
	sb.border_color = Color(1, 0.55, 0.5) if hot else Color(1, 1, 1, 0.3)
	sb.border_width_top = 2
	sb.border_width_bottom = 4
	sb.shadow_color = Color(0.9, 0.1, 0.1, 0.4) if hot else Color(0, 0, 0, 0.3)
	sb.shadow_size = 10
	b.add_theme_stylebox_override("panel", sb)
	_foot.add_child(b)
	var l := DZUI.label(b, text, Vector2.ZERO, 34, Color.WHITE, true)
	l.size = size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(b, cb)

## os 8 lugares da roda de gestos: com um gesto escolhido, tocar num lugar põe ele ali
func _wheel_slots(e: Dictionary) -> void:
	var wh := EM.wheel()
	var w := _foot.size.x
	var s := minf(76.0, (w - 7 * 8.0) / 8.0)
	for i in EM.SLOTS:
		var p := Panel.new()
		p.position = Vector2(i * (s + 8), 0)
		p.size = Vector2(s, s)
		var id := String(wh[i])
		var sb := StyleBoxFlat.new()
		sb.bg_color = INK
		sb.border_color = YEL if (id != "" and id == sel) else (Color(1, 1, 1, 0.35) if id != "" else LINE)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(int(s * 0.5))
		p.add_theme_stylebox_override("panel", sb)
		_foot.add_child(p)
		if id != "":
			var t := TextureRect.new()
			t.texture = load(String(EM.LIST[id].icon))
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t.position = Vector2(8, 8)
			t.size = Vector2(s - 16, s - 16)
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.add_child(t)
		else:
			var n := DZUI.label(p, str(i + 1), Vector2.ZERO, 20, Color(1, 1, 1, 0.25), true)
			n.size = p.size
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var k := i
		DZUI.hit(p, func(): _set_slot(k))

func _set_slot(i: int) -> void:
	var wh := EM.wheel()
	if sel != "" and EM.LIST.has(sel):
		var old := wh.find(sel)
		if old >= 0:
			wh[old] = wh[i]                    # troca de lugar
		wh[i] = sel
	else:
		wh[i] = ""
	Game.profile["emote_wheel"] = wh
	Game.save()
	_refresh_cards()
	_foot_draw()

# ---------------- câmera, prova e fechar ----------------
## volta a roupa que está guardada (desfaz a prova)
func _revert_preview() -> void:
	if show:
		Outfit.apply_all(show.ch)

## no PET a águia aparece pousada do lado do personagem (olhando em volta)
var _eagle: Node3D
func _pet_show(on: bool) -> void:
	if show == null:
		return
	if not on:
		if _eagle and is_instance_valid(_eagle):
			_eagle.queue_free()
		_eagle = null
		return
	if _eagle:
		return
	_eagle = load("res://scripts/eagle.gd").new()
	show.stage.add_child(_eagle)
	_eagle.visible = true
	_eagle.set_process(false)
	var E = _eagle
	E.mat.set_shader_parameter("fold", 1.0)
	E.mat.set_shader_parameter("leg", E.LEG_UP)
	E.body.rotation.x = E.STAND
	_eagle.position = Vector3(0.75, -E._feet_y(E.STAND, E.LEG_UP) * 0.8, 0.35)
	_eagle.rotation.y = 2.4
	_eagle.scale = Vector3.ONE * 0.8
	var tw := _eagle.create_tween().set_loops()
	var prev := 0.0
	for a in [0.7, -0.4, 0.2, -0.9, 0.0]:
		tw.tween_method(func(v): E.mat.set_shader_parameter("head", v), prev, a, 0.25)
		tw.tween_interval(randf_range(1.0, 2.2))
		prev = a

## VEÍCULOS: o veículo escolhido aparece sozinho na vitrine (kind "" = volta o personagem)
var _veh_key := ""
func _veh_show(kind: String, skin: String) -> void:
	if show == null:
		return
	var key := kind + ":" + skin
	if key == _veh_key:
		return
	_veh_key = key
	if kind == "":
		show.show_char()
	else:
		show.show_vehicle(kind, skin)

## ARMAS: a arma com a skin escolhida na vitrine
func _gun_show(w: String, skin: String) -> void:
	if show == null:
		return
	var key := "arma:" + w + ":" + skin
	if key == _veh_key:
		return
	_veh_key = key
	show.show_weapon(w, skin)

## arrastar no meio da tela (fora dos painéis) gira o que está na vitrine
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
			return
		var on: bool = e.pressed and e.position.x > LEFT_W and e.position.x < _px and e.position.y > 80.0
		var idx: int = e.index if e is InputEventScreenTouch else 0
		if on:
			_drag = idx
		elif idx == _drag:
			_drag = -1
	elif (e is InputEventScreenDrag or e is InputEventMouseMotion) and _drag >= 0:
		if e is InputEventScreenDrag and (e as InputEventScreenDrag).index != _drag:
			return
		show.turn(e.relative.x)

func close() -> void:
	if _closing:
		return
	_closing = true
	_pet_show(false)
	_veh_show("", "")
	if lobby:
		lobby.ui.visible = true
		lobby.set_process_input(true)
	get_viewport().disable_3d = false
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)

## saiu da árvore sem fechar (a fila achou a partida com o vestuário aberto e o lobby trocou de tela):
## o desenho 3D volta a ser ligado, senão a próxima tela (partida, ilha) ficava toda cinza, só com o HUD
func _exit_tree() -> void:
	var vp := get_viewport()
	if vp:
		vp.disable_3d = false
