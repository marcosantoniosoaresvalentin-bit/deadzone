## VESTUÁRIO / INVENTÁRIO DA CONTA (aba INVENTÁRIO do lobby): tudo o que o jogador tem, menos as skins das armas
## (essas ficam na tela própria do botão ARMAS, armas_screen.gd).
##  - esquerda: categorias em sanfona — ROUPAS (Conjuntos, Camisas, Calças, Calçados), ACESSÓRIOS (Óculos,
##    Máscaras, Mochilas), VEÍCULOS (skins de Avião, Helicóptero, Moto, Carro, Planador e Paraquedas: o veículo
##    aparece no meio, girando, no lugar do personagem) e OUTROS (Caixas: as do passe ficam guardadas aqui, com a
##    quantidade, e ABRIR dá o dinheiro; Cartões: o cartão de troca de nome aparece em 3D no meio, e USAR abre a
##    janelinha do nome novo, troca_nome.gd; o do presente mostra quanto tempo falta para sumir). Tocar numa delas só abre embaixo
##    a lista das seções (uma aberta por vez: abrir outra fecha a que estava; tocar de novo fecha). Os itens só
##    aparecem à direita depois de escolher a seção, e só os dela. GESTOS (emotes da roda) e PET não têm seções:
##    abrem direto;
##  - meio: a VITRINE (showroom.gd), um cenário separado do lobby (pátio de aeroporto com hangar): só o
##    personagem com a roupa, ou só o veículo inteiro com a skin; arrastar gira. O lobby por trás não é
##    desenhado enquanto o inventário está aberto;
##  - direita (só com uma seção escolhida): filtro por raridade (Todos, Lendário, Épico, Raro, Comum) e os cartões.
##    Tocar num cartão mostra o item no personagem (prova); EQUIPAR guarda; fechar desfaz a prova.
##  - gestos: tocar num gesto faz o personagem dançar; embaixo ficam os 8 lugares da roda: escolha o gesto
##    e toque num lugar para pôr ali (tocar num lugar ocupado sem gesto escolhido esvazia).
extends CanvasLayer

const Outfit := preload("res://scripts/outfit.gd")
const EM := preload("res://scripts/emotes.gd")
const ENT := preload("res://scripts/entradas.gd")
const VS := preload("res://scripts/veh_skin.gd")
const TS := preload("res://scripts/tempo_skin.gd")
const BP := preload("res://scripts/battle_pass.gd")
const CX := preload("res://scripts/caixas.gd")
const CT := preload("res://scripts/cartoes.gd")
const Nuvem := preload("res://scripts/nuvem.gd")
const Conteudo := preload("res://scripts/conteudo.gd")
const CH := preload("res://scripts/chaveiros.gd")
const MO := preload("res://scripts/mochila.gd")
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
## [id, nome, ícone, seções]; os ids das seções não se repetem (abrir direto numa seção: show_cat, lobby._inventory)
const CATS := [
	["roupas", "ROUPAS", "shirt", [["conj", "CONJUNTOS", "hanger"], ["cima", "CAMISAS", "shirt"], ["calca", "CALÇAS", "pants"], ["pe", "CALÇADOS", "shoe"]]],
	["acess", "ACESSÓRIOS", "hat", [["oculos", "ÓCULOS", "glasses"], ["masc", "MÁSCARAS", "mask"], ["mochila", "MOCHILAS", "bag"],
		["chav", "CHAVEIROS", "chaveiro"]]],
	["veic", "VEÍCULOS", "car", [["aviao", "AVIÃO", "plane"], ["heli", "HELICÓPTERO", "heli"], ["moto", "MOTO", "moto"],
		["carro", "CARRO", "car"], ["planador", "PLANADOR", "ultralight"], ["paraquedas", "PARAQUEDAS", "glider"]]],
	["gest", "GESTOS", "gesture", []],
	["entr", "ENTRADAS", "entrada", []],
	["pet", "PET", "paw", []],
	["outros", "OUTROS", "box", [["caixa", "CAIXAS", "box"], ["cartao", "CARTÕES", "card"]]],
]

var lobby                      # lobby.gd (personagem, câmera, emotes)
var cat0 := "roupas"           # o que abre primeiro: categoria (só abre a lista) ou seção (já escolhida)
var root: Control
var open_cat := ""             # categoria com a lista de seções aberta embaixo (uma por vez)
var cat := ""                  # seção escolhida: a categoria dela ("" = nenhuma, a direita fica fechada)
var sub := ""                  # ... e a seção ("" nas categorias sem seções: GESTOS e PET)
var rar := ""
var sel := ""                  # item escolhido (prova)
var _left: Control
var _frame: Panel               # painel da direita (abas de raridade e cartões)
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
var _prev: Control = null      # nuvem grande no meio (o item escolhido ainda não foi baixado)
var _prev_ids: Array = []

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
	show.ch.set_meta("chav", CH.equipados())   # provando mochila: os chaveiros pendurados aparecem nela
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
	# escurece os lados (o personagem fica no claro do meio)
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
	# (sem as listras finas na diagonal por cima da tela: passavam em cima do personagem e das roupas)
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
	DZUI.logo(root, Vector2(18, 9), 56, 270)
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
	DZUI.hit(x, close, "fechar")

# ---------------- esquerda: categorias ----------------
func _build_left() -> void:
	_left = Control.new()
	_left.position = Vector2(0, 96)
	_left.size = Vector2(LEFT_W, _vs.y - 110)
	root.add_child(_left)

## anim: a lista que acabou de abrir desce (cada linha aparece um pouco depois da de cima)
func _draw_left(anim := false) -> void:
	for c in _left.get_children():
		c.queue_free()
	var y := 0.0
	var big := 60.0
	var small := 46.0
	var room := _left.size.y
	var cats := CATS.filter(func(C): return C[0] != "gest" or not EM.LIST.is_empty())   # sem emote: sem a aba
	var need := cats.size() * (big + 6) + _subs(open_cat).size() * (small + 4)
	if need > room:
		var k := room / need
		big *= k
		small *= k
	for C in cats:
		var c := String(C[0])
		var subs: Array = C[3]
		var aberta := c == open_cat and not subs.is_empty()
		var tem := c == cat                    # a seção escolhida é desta categoria (ou é ela: GESTOS, PET)
		# vermelho forte: lista aberta sem seção escolhida, ou GESTOS/PET escolhidos; vermelho escuro: tem a seção
		_cat_row(Vector2(0, y), Vector2(LEFT_W - (0 if aberta or tem else 14), big), String(C[1]), String(C[2]),
			(aberta and not tem) or (tem and subs.is_empty()), tem and not subs.is_empty(), func(): show_cat(c))
		y += big + 6
		if not aberta:
			continue
		for i in subs.size():
			var S: Array = subs[i]
			var s := String(S[0])
			var nome := "BLUSAS" if s == "cima" and DZChar.mine() == "f" else String(S[1])   # as peças de cima dela são blusas
			var p := _sub_row(Vector2(14, y), Vector2(LEFT_W - 28, small), nome, String(S[2]), tem and sub == s, func(): show_cat(s))
			if anim:
				p.modulate.a = 0.0
				p.position.y = y - 10.0
				var tw := p.create_tween().set_parallel()
				tw.tween_property(p, "modulate:a", 1.0, 0.14).set_delay(i * 0.03)
				tw.tween_property(p, "position:y", y, 0.16).set_delay(i * 0.03).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			y += small + 4

func _cat_row(pos: Vector2, size: Vector2, text: String, ic: String, lit: bool, dim: bool, cb: Callable) -> void:
	var p := Panel.new()
	p.position = pos
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED if lit else (Color(0.3, 0.05, 0.06, 0.9) if dim else INK)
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
	DZUI.hit(p, cb, "aba")

func _sub_row(pos: Vector2, size: Vector2, text: String, ic: String, lit: bool, cb: Callable) -> Panel:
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
	DZUI.hit(p, cb, "aba")
	return p

## toque no menu da esquerda (ou abrir direto: lobby._inventory): id de uma categoria ou de uma seção.
## Categoria com seções só abre/fecha a lista embaixo; abrir outra fecha a que estava e, se a seção escolhida era de
## outra categoria, a direita fecha até escolher uma seção desta. GESTOS, PET e as seções mostram os itens à direita
func show_cat(id: String) -> void:
	var W := _where(id)
	var c: String = W[0]
	var s: String = W[1]
	if s != "" or _subs(c).is_empty():
		var anim := s != "" and open_cat != c
		open_cat = c if s != "" else ""
		_section(c, s, anim)
		return
	if open_cat == c:
		open_cat = ""                  # tocou na que já estava aberta: fecha a lista (a seção continua à direita)
		_draw_left()
		return
	open_cat = c
	if cat != c:
		_section("", "", true)
	else:
		_draw_left(true)

## escolhe a seção (c = "": nenhuma, a direita fecha). Trocar de categoria desfaz a prova; óculos e máscaras: a
## câmera chega no rosto; veículos: o escolhido aparece no lugar do personagem (_fill)
func _section(c: String, s: String, anim := false) -> void:
	if c == cat and s == sub and _frame.visible == (c != ""):
		_draw_left(anim)
		return
	var outra := c != cat
	var era_chav := sub == "chav"
	cat = c
	sub = s
	sel = ""
	_pet_show(c == "pet")
	if c != "veic":
		_veh_show("", "")
	if show:
		show.show_face(s == "oculos" or s == "masc")
		if s == "chav":
			_mochila_vitrine()
			show.show_back(true)
		elif era_chav:
			show.show_back(false)
			if s != "mochila":
				MO.wear(show.ch, 0)
	if outra:
		_revert_preview()
	_draw_left(anim)
	_fill()
	if c == "entr" and sel != "":
		_ver_entrada(sel)               # abriu ENTRADAS: a equipada já toca na vitrine

## [categoria, seção] de um id do menu (seção "" = a própria categoria)
func _where(id: String) -> Array:
	for C in CATS:
		if C[0] == id:
			return [id, ""]
		for S in C[3]:
			if S[0] == id:
				return [String(C[0]), id]
	return ["roupas", ""]

func _subs(c: String) -> Array:
	for C in CATS:
		if C[0] == c:
			return C[3]
	return []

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
	_frame = frame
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
			_fill(), "aba")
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

## personagem da vitrine: as roupas são de um corpo só (a feminina não veste as do masculino e vice-versa)
func _quem() -> String:
	if show != null and show.ch != null and is_instance_valid(show.ch):
		return "f" if String(show.ch.get_meta("ch", "m")) == "f" else "m"
	return DZChar.mine()

## itens da categoria aberta: [{id, kind, name, desc, rar, icon, on}]
func items() -> Array:
	var out := []
	if cat == "roupas":
		var q := _quem()
		if sub == "conj":
			for id in Outfit.SETS:
				if Outfit.has(id) and Outfit.serve(id, q):
					out.append(_cloth(id, "set"))
		elif sub == "cima":
			for id in Outfit.SHIRTS:
				if Outfit.has(id) and not Outfit.SHIRTS[id].has("set") and Outfit.serve(id, q):
					out.append(_cloth(id, "shirt"))
		elif sub == "calca":
			for id in Outfit.PANTS:
				if Outfit.has(id) and not Outfit.PANTS[id].has("set") and Outfit.serve(id, q):
					out.append(_cloth(id, "pants"))
		elif sub == "pe":
			for id in Outfit.SHOES:
				if Outfit.has(id) and Outfit.serve(id, q):
					out.append(_cloth(id, "shoes"))
	elif cat == "acess":
		if sub == "oculos" or sub == "masc":
			var sl := "oculos" if sub == "oculos" else "mascara"
			for id in Outfit.ACESS:
				if String(Outfit.ACESS[id].slot) == sl and Outfit.has(id):
					out.append(_cloth(id, sl))
		elif sub == "mochila":
			for id in Outfit.BAGS:
				if Outfit.has(id):
					out.append(_cloth(id, Outfit.slot_of(id)))
		elif sub == "chav":
			# chaveiros comprados (chaveiros.gd); "on" = pendurado na mochila (EDITAR MOCHILA)
			var eq := CH.equipados()
			for id in CH.meus():
				var cid := String(id)
				var it := CH.info(cid)
				var ec := {"id": cid, "kind": "chav", "name": String(it.name), "desc": String(it.desc),
					"rar": String(it.rar), "icon": CH.icone(cid), "on": eq.has(cid)}
				if not CH.permanente(cid):
					ec["tmp"] = TS.fmt(CH.temp_ate(cid) - TS.now())
					ec["left"] = func() -> int: return maxi(0, CH.temp_ate(cid) - TS.now())
					ec["tmp_txt"] = "Temporário: some em %s. "
				out.append(ec)
	elif cat == "veic":
		for K in VS.KINDS:
			var k := String(K[0])
			if sub != k:
				continue
			var eq := VS.equipped(k)
			out.append({"id": k + ":", "kind": "veh", "vk": k, "skin": "", "name": "Original · " + String(K[1]).capitalize(),
				"desc": "Pintura original", "rar": "comum", "icon": VS.ICONS % [k, "padrao"], "on": eq == ""})
			for S in VS.owned(k):
				var sid := String(S[0])
				var e := {"id": k + ":" + sid, "kind": "veh", "vk": k, "skin": sid, "name": String(S[1]),
					"desc": String(S[3]), "rar": String(S[2]), "icon": VS.ICONS % [k, sid], "on": eq == sid}
				if VS.is_temp(k, sid):
					# temporária (passe): o tempo que falta, contando ao vivo no cartão e no rodapé
					e["tmp"] = TS.fmt(VS.left(k, sid))
					e["left"] = func() -> int: return VS.left(k, sid)
				out.append(e)
	elif cat == "pet":
		# as águias (pets.gd): a comum e a Águia de Fogo, compradas na LOJA > ITENS ou aqui (a de fogo também vem no
		# Dead Pass da Temporada 1); só funcionam no Clássico e no Ranqueado. Só uma vai equipada
		var PT = load("res://scripts/pets.gd")
		for pid in PT.AGUIAS:
			var tem_ag: bool = PT.tem(String(pid))
			# on = equipada (pode tirar para jogar sem o poder dela); tem = comprada
			var ea := {"id": String(pid), "kind": "pet", "name": String(PT.NOME[pid]), "desc": String(PT.DESC_BR[pid]),
				"rar": "lendario", "icon": String(PT.ICONE[pid]), "on": PT.equipada(String(pid)), "tem": tem_ag}
			if not tem_ag:
				ea["venda"] = int(PT.PRECO[pid])
			elif PT.temporaria(String(pid)):
				# a do passe: o tempo que falta, contando ao vivo no cartão e no rodapé (vence e volta a ficar à venda)
				var tid := String(pid)
				ea["tmp"] = TS.fmt(PT.resta(tid))
				ea["left"] = func() -> int: return PT.resta(tid)
			out.append(ea)
		# gestos da águia (aguia_gestos.gd): comprados na LOJA > GESTOS ou aqui (dinheiro); on = na roda da águia
		var AGG = load("res://scripts/aguia_gestos.gd")
		for gid in AGG.LIST:
			var G: Dictionary = AGG.LIST[gid]
			var g_tem: bool = AGG.tem(String(gid))
			var eg := {"id": String(gid), "kind": "pet_gesto", "name": String(G.name), "desc": String(G.desc),
				"rar": String(G.rar), "icon": String(G.icon), "on": AGG.equipado(String(gid)), "tem": g_tem}
			if not g_tem:
				eg["venda"] = int(G.price)
				eg["din"] = true
			out.append(eg)
	elif cat == "outros":
		if sub == "caixa":
			# caixas guardadas (caixas.gd: ranking, passe e missões): uma carta por tipo, com quantas tem
			for b in CX.lista():
				out.append({"id": "cx:" + String(b.k), "kind": "caixa", "box": String(b.k), "name": String(b.nome), "qty": int(b.n),
					"desc": String(b.desc), "rar": String(b.rar), "icon": String(b.img), "on": false})
		elif sub == "cartao":
			# cartões (cartoes.gd): o que vence numa carta própria com o tempo contando; os que não vencem juntos, com
			# quantos tem
			var i := 0
			for g in CT.grupos():
				var t := String(g.t)
				var ate := int(g.ate)
				var e := {"id": "ct:%s:%d:%d" % [t, ate, i], "kind": "cartao", "ct": t, "ate": ate, "name": CT.nome(t),
					"desc": CT.desc(t), "rar": CT.rar(t), "icon": CT.icone(t), "on": false}
				if ate > 0:
					e["tmp"] = TS.fmt(ate - TS.now())
					e["left"] = func() -> int: return ate - TS.now()
					e["tmp_txt"] = "Some em %s se não for usado. "
				else:
					e["qty"] = int(g.n)
				out.append(e)
				i += 1
	elif cat == "entr":
		var eq := ENT.equipada()
		for id in ENT.owned():
			var N: Dictionary = ENT.LIST[id]
			out.append({"id": id, "kind": "entrada", "name": String(N.name), "desc": String(N.desc), "rar": String(N.get("rar", "lendario")),
				"icon": String(N.icon), "on": eq == id})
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
	var e := {"id": id, "kind": slot, "name": it.name, "desc": it.desc, "rar": String(it.get("rar", "comum")),
		"icon": "res://assets/outfit/%s_icone.png" % id, "on": Outfit.equipped(slot, _quem()) == id}
	if not Outfit.permanente(id) and Outfit.temp_ate(id) > TS.now():
		# ganha por tempo no DZ ROYALE: o tempo que falta, contando ao vivo no cartão e no rodapé
		e["tmp"] = TS.fmt(Outfit.temp_ate(id) - TS.now())
		e["left"] = func() -> int: return maxi(0, Outfit.temp_ate(id) - TS.now())
	return e

func _fill() -> void:
	for c in _grid.get_children():
		c.queue_free()
	for c in _empty.get_children():
		c.queue_free()
	_right_show(cat != "")
	if cat == "":
		_foot_draw()
		return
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
		if (cat == "outros" or cat == "pet") and sel == "":
			sel = L[0].id            # caixas, cartões e a águia tirada: já fica um escolhido (o ABRIR / USAR / EQUIPAR aparece direto)
	_card_show()
	if cat == "veic":
		var e := _cur()
		if e.is_empty() and not L.is_empty():
			sel = L[0].id
			e = L[0]
		if not e.is_empty():
			_veh_show(String(e.vk), String(e.skin))
	_foot_draw()

## painel da direita (abas de raridade, cartões e o rodapé): só com uma seção escolhida; aparece com um esmaecer curto
func _right_show(on: bool) -> void:
	if _frame.visible == on:
		return
	_frame.visible = on
	_foot.visible = on
	if on:
		for n: Control in [_frame, _foot]:
			n.modulate.a = 0.0
			n.create_tween().tween_property(n, "modulate:a", 1.0, 0.14)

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
	if e.kind == "cartao":
		img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS    # a foto do cartão diminuída fica lisa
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
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size = Vector2(size.x - 16, 28)
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if e.kind == "pet" or e.kind == "pet_gesto":
		DZUI.cabe(nm, nm.size.x, 0.75)                 # nome inteiro (Águia de Reconhecimento)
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
		if e.has("left"):
			TS.live(tl, e.left, Callable(), _tmp_done, tb, 30.0)
	# à venda (pet que você não tem): cadeado e o preço em Moedas DZ, no canto de cima
	if e.has("venda"):
		var vb := ColorRect.new()
		vb.color = Color(0, 0, 0, 0.62)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(vb)
		DZUI.icon(vb, "lock", Vector2(4, 3), 16, YEL)
		var vl := DZUI.label(vb, ("$ " + _mil(int(e.venda))) if bool(e.get("din", false)) else (_mil(int(e.venda)) + " DZ"), Vector2(24, 0), 14,
			Color(0.45, 0.95, 0.45) if bool(e.get("din", false)) else YEL, true)
		vb.size = Vector2(vl.get_minimum_size().x + 30, 22)
		vb.position = Vector2(size.x - vb.size.x - 4, 4)
	var eid := String(e.id)
	# caixas: quantas tem, no canto de cima
	if e.has("qty"):
		var qb := ColorRect.new()
		qb.color = Color(0, 0, 0, 0.62)
		qb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(qb)
		var ql := DZUI.label(qb, Game.t("x%d") % int(e.qty), Vector2(8, 1), 18, YEL, true)
		qb.size = Vector2(ql.get_minimum_size().x + 16, 26)
		qb.position = Vector2(size.x - qb.size.x - 4, 4)
	# equipado: canto com a marca
	if e.on:
		var tri := Polygon2D.new()
		tri.polygon = PackedVector2Array([Vector2(0, 0), Vector2(42, 0), Vector2(0, 42)])
		tri.color = RED if cat != "gest" else YEL
		c.add_child(tri)
		DZUI.icon(c, "check", Vector2(3, 3), 18, Color.WHITE if cat != "gest" else Color(0.1, 0.08, 0.02))
	DZUI.hit(c, func(): _pick(e))
	# skin ainda não baixada: a nuvem no meio da foto (tocar nela baixa; no resto do cartão, prova como sempre)
	Nuvem.no_cartao(c, Rect2(img.position, img.size), _baixa_ids(e), func(): _baixou_sel(eid), 52.0)

## o que um item do vestuário precisa ter baixado ([] = nada)
func _baixa_ids(e: Dictionary) -> Array:
	if e.is_empty():
		return []
	var k := String(e.get("kind", ""))
	if k == "veh":
		return ["veiculo:%s:%s" % [String(e.vk), String(e.skin)]] if String(e.skin) != "" else []
	if k in ["shirt", "pants", "shoes", "oculos", "mascara", "set"] or k.begins_with("bag"):
		return Conteudo.de_roupa(String(e.id))
	return []

## terminou de baixar a skin que está escolhida: prova de novo (agora com a skin de verdade)
func _baixou_sel(id: String) -> void:
	if _closing or sel != id:
		return
	var e := _cur()
	if e.is_empty():
		return
	if e.kind == "veh":
		_veh_key = ""
	_pick(e)

## a vitrine do meio escurecida, com a nuvem grande, enquanto o item escolhido não foi baixado
func _prev_nuvem(ids: Array) -> void:
	if ids == _prev_ids and is_instance_valid(_prev):
		return
	if is_instance_valid(_prev):
		_prev.queue_free()
	_prev = null
	_prev_ids = ids
	if ids.is_empty() or not Nuvem.falta(ids):
		return
	var h := Control.new()
	h.position = Vector2(LEFT_W + 12, 96)
	h.size = Vector2(_px - LEFT_W - 24, _vs.y - 120)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(h)
	_prev = h
	var id := sel
	Nuvem.cobrir(h, ids, func(): _baixou_sel(id), true, 120.0)

## tocou num cartão: escolhe e mostra no personagem
func _pick(e: Dictionary) -> void:
	sel = e.id
	if lobby:
		if e.kind == "entrada":
			_ver_entrada(String(e.id))
		elif e.kind == "emote":
			show.play_emote(String(e.id))
		elif e.kind == "shirt":
			Outfit.apply(show.ch, String(e.id))
		elif e.kind == "shoes":
			Outfit.apply_shoes(show.ch, String(e.id))
		elif e.kind == "pants":
			Outfit.apply_pants(show.ch, String(e.id))
		elif e.kind == "oculos" or e.kind == "mascara":
			Outfit.apply_acc(show.ch, String(e.kind), String(e.id))
		elif String(e.kind).begins_with("bag"):
			var B: Dictionary = Outfit.BAGS[String(e.id)]
			preload("res://scripts/mochila.gd").wear(show.ch, int(B.lv), String(B.skin))
		elif e.kind == "set":
			var st: Dictionary = Outfit.SETS[String(e.id)]
			Outfit.apply(show.ch, String(st.top))
			Outfit.apply_pants(show.ch, String(st.bottom))
		elif e.kind == "veh":
			_veh_show(String(e.vk), String(e.skin))
		elif e.kind == "cartao":
			_veh_show("cartao", String(e.ct))
		elif e.kind == "pet_gesto":
			_eagle_gesto(String(e.id))
		elif e.kind == "pet":
			_pet_skin(String(e.id))          # a vitrine mostra a águia escolhida (a comum ou a de fogo)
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
	_prev_nuvem(_baixa_ids(e) if cat != "gest" and cat != "" else [])
	var w := _foot.size.x
	if cat == "gest":
		_wheel_slots(e)
		return
	if cat == "acess" and sub == "chav":
		_foot_chav(e)
		return
	if cat == "entr" and ENT.owned().is_empty():
		_foot_entr_vazio()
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
	d.clip_text = true
	d.size = Vector2(info.size.x - 140, 24)
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if e.kind == "pet_gesto" or e.kind == "pet":
		# descrição inteira: até 3 linhas ao lado da raridade (letra um pouco menor só se precisar)
		d.clip_text = false
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.max_lines_visible = 3
		d.add_theme_constant_override("line_spacing", -2)
		d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		d.position = Vector2(130, 34)
		d.size = Vector2(info.size.x - 140, 40)
		# número e unidade na mesma linha ("100 m", "10 s"): espaço que não quebra, depois da tradução
		var rx_un := RegEx.create_from_string("(\\d) (m|s|km|м|с)(?=[\\s,.;:)]|$)")
		d.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var txt_pet := Game.t(String(e.desc))
		if e.has("left"):
			# temporária: o tempo que falta vem antes da descrição (conta ao vivo, lá embaixo); a letra é medida com ele junto
			txt_pet = Game.t(String(e.get("tmp_txt", "Temporária: some em %s. "))) % TS.fmt(int((e.left as Callable).call())) + txt_pet
		d.text = rx_un.sub(txt_pet, "$1\u00a0$2", true)
		DZUI.cabe_bloco(d, 40, 0.72)
		# a caixa cresceu com a letra grande (3 linhas de 14): volta para 40 de altura com a letra já menor,
		# senão o bloco centraliza mais para baixo e a 3ª linha sai cortada pela borda do painel
		d.size = Vector2(info.size.x - 140, 40)
		if d.get_line_count() >= 3:
			# 3 linhas (letra já no mínimo): entrelinha mais justa e o bloco no meio do espaço livre entre o nome
			# e a borda de baixo do painel (centrado na raridade ele encostava no nome comprido)
			d.add_theme_constant_override("line_spacing", -3)
			d.position.y = 37
			d.size = Vector2(info.size.x - 140, 37)
	info.clip_contents = true
	if e.has("left"):
		var desc := String(e.desc)
		var tt := String(e.get("tmp_txt", "Temporária: some em %s. "))
		# PET: número e unidade na mesma linha também no texto que conta ao vivo
		var un: RegEx = RegEx.create_from_string("(\\d) (m|s|km|м|с)(?=[\\s,.;:)]|$)") if (e.kind == "pet_gesto" or e.kind == "pet") else null
		d.add_theme_color_override("font_color", YEL)
		TS.live(d, e.left, func(t: String) -> String:
			var s: String = Game.t(tt) % t + Game.t(desc)
			return un.sub(s, "$1\u00a0$2", true) if un != null else s)
	if e.kind == "caixa":
		var bk := String(e.box)
		_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "ABRIR", true, func(): _open_box(bk))
		return
	if e.kind == "cartao":
		_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "USAR CARTÃO", true, func(): _usar_cartao(e), "confirmar")
		return
	var on: bool = e.on
	if e.kind == "pet_gesto":
		_foot_pet_gesto(e, w)
		return
	if e.kind == "pet":
		if not bool(e.get("tem", false)):
			_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "COMPRAR", true, func(): _comprar_pet(e), "confirmar")
			return
		# comprada: EQUIPAR / REMOVER (tirada ela não vai para a partida e some do saguão; equipar uma tira a outra)
		var pid := String(e.id)
		_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "REMOVER" if on else "EQUIPAR", not on, func():
			var PT = load("res://scripts/pets.gd")
			PT.equipar(not on, pid)                # grava e manda o cartão novo para a equipe
			if lobby and lobby.has_method("pet_changed"):
				lobby.pet_changed()
			_pet_skin()
			_refresh_cards()
			_foot_draw()
			Nuvem.aviso(self, Game.t("Águia removida: você joga sem ela e sem o reconhecimento.") if on
				else Game.t("Águia equipada: ela fica do seu lado e vai com você no Clássico e no Ranqueado.")),
			"fechar" if on else "confirmar")
		return
	# roupa de iniciante vestida: não tem como tirar (sem outra peça ela fica no corpo; troca vestindo outra)
	if (e.kind == "veh" and on) or (on and Outfit.is_base(String(e.id))):
		_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "EQUIPADO", false, func(): pass)
		return
	if e.kind == "entrada":
		var eid := String(e.id)
		_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "REMOVER" if on else "EQUIPAR", not on, func():
			ENT.equipar("" if on else eid)          # grava e manda o cartão novo para a equipe
			_refresh_cards()
			_foot_draw(), "fechar" if on else "confirmar")
		return
	if e.kind == "veh":
		_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "EQUIPAR", true, func():
			VS.set_equipped(String(e.vk), String(e.skin))
			if lobby and lobby.has_method("veh_skins_changed"):
				lobby.veh_skins_changed()
			_refresh_cards()
			_foot_draw(), "confirmar")
		return
	_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "REMOVER" if on else "EQUIPAR", not on, func():
		var slot: String = e.kind
		# máscara de rosto inteiro e óculos não vão juntos (Outfit.set_equipped tira o outro): avisa o que saiu
		var tirou := ""
		if not on and slot == "mascara" and Outfit.cobre_rosto(String(e.id)) and Outfit.equipped("oculos") != "":
			tirou = "Óculos removidos: essa máscara cobre o rosto todo."
		elif not on and slot == "oculos" and Outfit.cobre_rosto(Outfit.equipped("mascara")):
			tirou = "Máscara removida: ela cobre o rosto todo e não dá para usar óculos junto."
		Outfit.set_equipped("" if on else String(e.id), slot, _quem())
		Outfit.apply_all(show.ch)
		if lobby:
			Outfit.apply_all(lobby.ch)
		_refresh_cards()
		_foot_draw()
		if tirou != "":
			Nuvem.aviso(self, Game.t(tirou)), "fechar" if on else "confirmar")

## ENTRADAS sem nenhuma: a dica e COMPRAR, que leva à LOJA > ENTRADAS
func _foot_entr_vazio() -> void:
	var w := _foot.size.x
	var info := Panel.new()
	info.size = Vector2(w - 300, 76)
	var sb := StyleBoxFlat.new()
	sb.bg_color = INK
	sb.border_color = YEL
	sb.border_width_left = 5
	info.add_theme_stylebox_override("panel", sb)
	info.clip_contents = true
	_foot.add_child(info)
	var t := DZUI.label(info, "NENHUMA ENTRADA", Vector2(16, 6), 22, Color.WHITE, true)
	t.size = Vector2(info.size.x - 24, 32)
	var d := DZUI.label(info, "Compre entradas na LOJA > ENTRADAS.", Vector2(16, 42), 14, Color(1, 1, 1, 0.65))
	d.size = Vector2(info.size.x - 24, 24)
	DZUI.cabe(d, info.size.x - 30, 0.7)
	_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "COMPRAR", true, func():
		if lobby and lobby.has_method("_shop"):
			lobby._shop("entr"), "abrir")

## a entrada tocando na vitrine (uma por vez; tocar no cartão de novo repete quando a anterior acabar)
var _ent_prev: Node = null
func _ver_entrada(id: String) -> void:
	if show == null or show.ch == null or not is_instance_valid(show.ch):
		return
	if _ent_prev != null and is_instance_valid(_ent_prev):
		return
	show._spin = roundf(show._spin / TAU) * TAU   # de frente para a câmera (ele some no começo; o Portal abre atrás)
	show.stage.rotation.y = show._spin
	_ent_prev = ENT.tocar(id, show.stage, show.ch, true)

## CHAVEIROS: o chaveiro escolhido (ou a dica) e EDITAR MOCHILA, que abre a tela de pendurar (mochila_editor.gd);
## sem nenhum chaveiro, COMPRAR leva à LOJA > CHAVEIROS
func _foot_chav(e: Dictionary) -> void:
	var w := _foot.size.x
	var tem := not CH.meus().is_empty()
	var col: Color = RAR[e.rar][1] if not e.is_empty() else YEL
	var info := Panel.new()
	info.size = Vector2(w - 300, 76)
	var sb := StyleBoxFlat.new()
	sb.bg_color = INK
	sb.border_color = col
	sb.border_width_left = 5
	info.add_theme_stylebox_override("panel", sb)
	info.clip_contents = true
	_foot.add_child(info)
	if e.is_empty():
		var t := DZUI.label(info, "CHAVEIROS DA MOCHILA" if tem else "NENHUM CHAVEIRO", Vector2(16, 6), 22, Color.WHITE, true)
		t.size = Vector2(info.size.x - 24, 32)
		var d := DZUI.label(info, "Até 6 chaveiros: 2 em cada lateral e 2 no zíper da frente." if tem else "Compre chaveiros na LOJA > CHAVEIROS.", Vector2(16, 42), 14, Color(1, 1, 1, 0.65))
		d.size = Vector2(info.size.x - 24, 24)
		DZUI.cabe(d, info.size.x - 30, 0.7)
	else:
		DZUI.label(info, String(e.name), Vector2(16, 6), 24, Color.WHITE, true)
		DZUI.icon(info, "rarity", Vector2(16, 46), 14, col)
		var rl := DZUI.label(info, String(RAR[e.rar][0]), Vector2(36, 42), 15, col, false, true)
		var x := 36.0 + rl.get_minimum_size().x + 18.0
		var k := CH.equipados().find(String(e.id))
		var txt := Game.t(String(e.desc))
		if k >= 0:
			txt = Game.t("NA MOCHILA") + " · " + Game.t(String(CH.LOCAIS[int(k / 2)][1])).to_upper() + " %d" % (k % 2 + 1)
		var d := DZUI.label(info, txt, Vector2(x, 42), 14, YEL if k >= 0 else Color(1, 1, 1, 0.6), k >= 0)
		d.clip_text = true
		d.size = Vector2(info.size.x - x - 10, 24)
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if tem:
		var pre := String(e.get("id", ""))
		_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "EDITAR MOCHILA", true, func(): _editar(pre), "abrir")
	else:
		_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "COMPRAR", true, func():
			if lobby and lobby.has_method("_shop"):
				lobby._shop("chav"), "abrir")
	var bl: Label = (_foot.get_child(_foot.get_child_count() - 1) as Control).get_child(0)
	DZUI.cabe(bl, 260.0)

## abre o EDITAR MOCHILA por cima do vestuário (pre: o chaveiro já escolhido)
func _editar(pre := "") -> void:
	if _closing or has_meta("editando"):
		return
	set_meta("editando", true)
	var ed: CanvasLayer = preload("res://scripts/mochila_editor.gd").new()
	ed.set("wd", self)
	ed.set("lobby", lobby)
	ed.set("pre", pre)
	ed.connect("fechou", func(): remove_meta("editando"))
	add_child(ed)

## o editor fechou (ou comprou/pendurou): pendura de novo na vitrine e no personagem do saguão
func chav_mudou() -> void:
	var ids := CH.equipados()
	if show and show.ch:
		MO.chaveiros(show.ch, ids)
	if lobby and lobby.get("ch"):
		MO.chaveiros(lobby.ch, ids)
	if cat == "acess" and sub == "chav":
		_refresh_cards()
		_foot_draw()

## a mochila nas costas do personagem da vitrine (a skin vestida), com os chaveiros
func _mochila_vitrine() -> void:
	if show == null or show.ch == null:
		return
	var id := Outfit.equipped("bag")
	var n := int(Outfit.BAGS[id].get("lv", 2)) if Outfit.BAGS.has(id) else 2
	show.ch.set_meta("chav", CH.equipados())
	MO.wear(show.ch, clampi(n, 1, 3), Outfit.bag_skin())

## gesto da águia escolhido no PET: COMPRAR (dinheiro) ou EQUIPAR/REMOVER da roda da águia
func _foot_pet_gesto(e: Dictionary, w: float) -> void:
	var AGG = load("res://scripts/aguia_gestos.gd")
	var gid := String(e.id)
	if not bool(e.get("tem", false)):
		_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "COMPRAR", true, func(): _comprar_pet_gesto(e), "confirmar")
		return
	var on: bool = e.on
	_big_btn(Vector2(w - 284, 0), Vector2(284, 76), "REMOVER" if on else "EQUIPAR", not on, func():
		if not on and AGG.roda().filter(func(x): return String(x) != "").size() >= AGG.SLOTS:
			DZUI.som("negado")
			Nuvem.aviso(self, Game.t("A roda da águia está cheia: remova um gesto antes."))
			return
		AGG.equipar(gid, not on)
		_refresh_cards()
		_foot_draw()
		Nuvem.aviso(self, Game.t("Gesto tirado da roda da águia.") if on
			else Game.t("Na roda da águia: no saguão, toque na sua águia para usar.")),
		"fechar" if on else "confirmar")

## gesto da águia à venda: confirma e compra com dinheiro aqui mesmo
func _comprar_pet_gesto(e: Dictionary) -> void:
	var AGG = load("res://scripts/aguia_gestos.gd")
	var gid := String(e.id)
	var preco := int(AGG.LIST[gid].price)
	var nome: String = Game.t(String(AGG.LIST[gid].name))
	if int(Game.profile.get("coins", 0)) < preco:
		DZUI.som("negado")
		Nuvem.aviso(self, Game.t("Dinheiro insuficiente: %s custa %s.") % [nome, _mil(preco)])
		return
	Nuvem.pergunta(self, "COMPRAR GESTO?", Game.t("Comprar %s por %s de dinheiro?") % [nome, _mil(preco)], [
		["CANCELAR", "close", "dark", Callable()],
		["COMPRAR", "check", "hot", func():
			if not AGG.comprar(gid):
				DZUI.som("negado")
				Nuvem.aviso(self, Game.t("Não deu para comprar agora. Tente de novo."))
				return
			var C = get_tree().root.get_node_or_null("Conta") if is_inside_tree() else null
			if C and C.has_method("compra"):
				C.compra("gesto:" + gid, "din", preco)       # estatística de compras (app da equipe)
			DZUI.som("confirmar")
			if lobby and lobby.has_method("_refresh"):
				lobby._refresh()                       # saldo do lobby
			Nuvem.aviso(self, Game.t("%s liberado! Já está na roda da águia.") % nome)
			_refresh_cards()
			_foot_draw()],
	])

## 7.500 (número com ponto nos milhares)
static func _mil(n: int) -> String:
	var t := str(absi(n))
	var out := ""
	while t.length() > 3:
		out = "." + t.substr(t.length() - 3) + out
		t = t.substr(0, t.length() - 3)
	return ("-" if n < 0 else "") + t + out

## prévia do gesto da águia na vitrine do PET (a águia do lado do personagem faz o gesto)
func _eagle_gesto(gid: String) -> void:
	if _eagle == null or not is_instance_valid(_eagle):
		return
	var ok := false
	if _eagle.has_method("emote_vitrine"):
		ok = bool(_eagle.call("emote_vitrine", gid))
	if not ok and gid == "ag_voo":
		Nuvem.aviso(self, Game.t("O Voo Real dá uma volta ao seu redor: veja no saguão, tocando na sua águia."))
	elif not ok and gid == "ag_grito":
		Nuvem.aviso(self, Game.t("O Mortal no Ar é feito voando: veja no saguão, tocando na sua águia."))

## pet à venda (a águia, pets.gd): confirma e compra com Moedas DZ aqui mesmo; sem moedas oferece a RECARGA
func _comprar_pet(e: Dictionary) -> void:
	var PT = load("res://scripts/pets.gd")
	var pid := String(e.id)
	var fogo: bool = pid == PT.AGUIA_FOGO
	var preco := int(e.get("venda", PT.PRECO.get(pid, PT.PRECO_AGUIA)))
	if int(Game.profile.get("dz", 0)) < preco:
		DZUI.som("negado")
		Nuvem.pergunta(self, "MOEDAS DZ INSUFICIENTES", (Game.t("A Águia de Fogo custa %d Moedas DZ.") if fogo
			else Game.t("A Águia de Reconhecimento custa %d Moedas DZ.")) % preco, [
			["AGORA NÃO", "close", "dark", Callable()],
			["RECARGA", "shop", "hot", func():
				if lobby and lobby.has_method("_shop"):
					lobby._shop("dz")],
		])
		return
	Nuvem.pergunta(self, "COMPRAR ÁGUIA?", (Game.t("Comprar a Águia de Fogo por %d Moedas DZ?\nEla só funciona no Clássico e no Ranqueado.") if fogo
		else Game.t("Comprar a Águia de Reconhecimento por %d Moedas DZ?\nEla só funciona no Clássico e no Ranqueado.")) % preco, [
		["CANCELAR", "close", "dark", Callable()],
		["COMPRAR", "check", "hot", func():
			if not PT.comprar(pid):                  # já fica equipada (e o cartão novo vai para a equipe)
				DZUI.som("negado")
				Nuvem.aviso(self, Game.t("Não deu para comprar agora. Tente de novo."))
				return
			var C = get_tree().root.get_node_or_null("Conta") if is_inside_tree() else null
			if C and C.has_method("compra"):
				C.compra("pet:" + pid, "dz", preco)          # estatística de compras (app da equipe)
			DZUI.som("confirmar")
			if lobby and lobby.has_method("pet_changed"):
				lobby.pet_changed()
			_pet_skin(pid)
			Nuvem.aviso(self, Game.t("Águia de Fogo liberada!") if fogo else Game.t("Águia de Reconhecimento liberada!"))
			_refresh_cards()
			_foot_draw()],
	])

## abre uma caixa guardada: a caixa treme, a tampa salta e cada item aparece no VOCÊ GANHOU (caixa_tela.gd)
func _open_box(r: String) -> void:
	if _closing or CX.qtd(r) <= 0 or has_meta("abrindo"):
		return
	set_meta("abrindo", true)
	load("res://scripts/caixa_tela.gd").abrir(self, r, func(_a):
		remove_meta("abrindo")
		if lobby and lobby.has_method("_refresh"):
			lobby._refresh()                       # saldo do lobby
		if CX.qtd(r) <= 0:
			sel = ""
		_fill())

## CARTÃO DE TROCA DE NOME: USAR abre a janelinha do nome novo por cima do inventário (troca_nome.gd); trocou, o
## cartão já foi gasto: a lista e o nome do saguão se atualizam.
## CARTÃO CRIAR SALA: USAR abre a tela cheia CRIAR SALA (lobby._criar_sala, sala_criar.gd); o cartão só é gasto
## quando a partida da sala começa
func _usar_cartao(e: Dictionary) -> void:
	if _closing:
		return
	if String(e.get("ct", "")) == "sala":
		if lobby and is_instance_valid(lobby) and lobby.has_method("_criar_sala"):
			lobby._criar_sala(int(e.get("ate", 0)))
		return
	if has_meta("trocando") or String(e.get("ct", "")) != "nome":
		return
	set_meta("trocando", true)
	var tn: Control = load("res://scripts/troca_nome.gd").new()
	tn.tipo = String(e.ct)
	tn.ate = int(e.ate)
	tn.fechou.connect(func(trocou: bool):
		remove_meta("trocando")
		if trocou:
			if lobby and lobby.has_method("_refresh"):
				lobby._refresh()                       # nome no saguão
			sel = ""
			_fill())
	root.add_child(tn)

## CARTÕES: o cartão escolhido aparece em 3D no meio (sem nenhum, volta o personagem)
func _card_show() -> void:
	if cat != "outros" or sub != "cartao":
		return
	var e := _cur()
	if e.is_empty():
		_veh_show("", "")
	else:
		_veh_show("cartao", String(e.ct))

func _big_btn(pos: Vector2, size: Vector2, text: String, hot: bool, cb: Callable, som := "toque") -> void:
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
	DZUI.hit(b, cb, som)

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
		DZUI.hit(p, func(): _set_slot(k), "aba")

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
	_eagle.set("skin", load("res://scripts/pets.gd").skin())   # a equipada (ao escolher um cartão, _pet_skin mostra a dele)
	show.stage.add_child(_eagle)
	# pousada parada no chão do lado do personagem, olhando em volta e fazendo os gestos (eagle.gd vitrine)
	var E = _eagle
	var chao := 0.06
	if show and show.get_script():
		chao = float(show.get_script().get_script_constant_map().get("PLAT_TOP", 0.06))   # em cima da plataforma giratória
	E.vitrine(Vector3(0.75, chao, 0.35), 2.4, 0.8)
	_eagle_sombra(Vector3(0.75, chao, 0.35), 2.4)

## a vitrine mostra a águia do cartão escolhido (id "" = a equipada; sem nenhuma equipada, a comum)
func _pet_skin(id := "") -> void:
	if _eagle == null or not is_instance_valid(_eagle):
		return
	var PT = load("res://scripts/pets.gd")
	var sk: String = PT.skin() if id == "" else String(PT.SKIN.get(id, ""))
	_eagle.call("set_skin", sk)

## sombra macia no chão da plataforma embaixo da águia da vitrine (a mesma do saguão, parada)
func _eagle_sombra(p: Vector3, yaw: float) -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 1.0), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	m.albedo_texture = gt
	m.albedo_color = Color(1, 1, 1, 0.85)
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	var sm := MeshInstance3D.new()
	sm.name = "SombraAguia"
	sm.mesh = pm
	sm.material_override = m
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sm.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(0.5, 1.0, 0.62)), p + Vector3(0, 0.015, 0))
	_eagle.add_sibling(sm)
	_eagle.tree_exiting.connect(sm.queue_free)       # some junto com a águia

## uma skin temporária venceu com a tela aberta: some da lista e o veículo volta para a pintura original
## (na vitrine e no cenário do lobby)
func _tmp_done() -> void:
	if lobby and lobby.has_method("veh_skins_changed"):
		lobby.veh_skins_changed()
	if _cur().is_empty():
		sel = ""
		for e in items():
			if e.on:
				sel = e.id
				break
		var c := _cur()
		if cat == "veic" and not c.is_empty():
			_veh_show(String(c.vk), String(c.skin))
		if cat == "outros":
			var L := items()
			if _cur().is_empty() and not L.is_empty():
				sel = L[0].id
			_card_show()                      # cartão que venceu: some da vitrine também
	_refresh_cards()
	_foot_draw()

## VEÍCULOS: o veículo escolhido aparece sozinho na vitrine (kind "" = volta o personagem; "cartao" = o cartão 3D)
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
	elif kind == "cartao":
		show.show_card(skin)
	else:
		show.show_vehicle(kind, skin)

## arrastar no meio da tela (fora dos painéis) gira o que está na vitrine
func _unhandled_input(e: InputEvent) -> void:
	if has_meta("editando"):
		return
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
			return
		var on: bool = e.pressed and e.position.x > LEFT_W and e.position.x < (_px if _frame.visible else _vs.x) and e.position.y > 80.0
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
