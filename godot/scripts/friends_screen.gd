## AMIGOS (tela cheia, abre no botão das duas pessoas do lobby e nas vagas "+" da equipe).
## Esquerda, as abas:
##  - CONVIDAR: amigos para chamar para a equipe (online primeiro), com "último online" e CONVIDAR TODOS;
##  - MEUS AMIGOS: a lista, com excluir e bloquear (toque na linha abre o cartão do jogador);
##  - PEDIDOS: pedidos de amizade recebidos (aceitar, recusar, bloquear) e os que eu mandei (cancelar);
##  - ADICIONAR: procurar jogador pelo nome ou pelo ID (lista pública do jogo) e mandar pedido;
##  - RECENTES: quem jogou na minha equipe nos últimos 7 dias;
##  - BLOQUEADOS: quem eu bloqueei (desbloquear);
##  - CONFIGURAÇÕES: receber pedidos de amizade, de quem aceitar convite para equipe, meu ID.
## Os pedidos de amizade chegam aqui (não na caixa de mensagens, que fica só com os avisos do jogo).
extends CanvasLayer

const RANKS := preload("res://scripts/ranks.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const SIDE_W := 292.0                # coluna das abas (fora a área segura do celular)
const YEL := Color("ffc933")
const INKC := Color("15110a")
const GREEN := Color(0.35, 0.9, 0.42)
const RED := Color(0.92, 0.3, 0.26)
const GRAY := Color(0.6, 0.63, 0.67)
const LINE := Color(1, 1, 1, 0.09)
const SK := 0.2                      # inclinação dos botões e das abas
const TABS := [["convidar", "CONVIDAR", "team"], ["amigos", "MEUS AMIGOS", "friends"], ["pedidos", "PEDIDOS", "user_add"],
	["adicionar", "ADICIONAR", "search"], ["recentes", "RECENTES", "clock"], ["bloqueados", "BLOQUEADOS", "lock"],
	["config", "CONFIGURAÇÕES", "gear"]]

var lobby
var soc
var tab := "convidar"
var root: Control
var _vs := Vector2.ZERO
var _tabs := {}
var _badge: Control
var _content: Control
var _search: LineEdit
var _list: VBoxContainer
var _foot: Control
var _sent_inv := {}                  # id -> ms do convite de equipe (fica "Enviado" um tempo)
var _sig := ""
var _t := 0.0
var _dlg: Node
var _ins := Vector4.ZERO             # área segura (entalhe da câmera): esq, cima, dir, baixo
var _animar := false                 # a lista entra em cascata só quando a aba abre
var _saindo := false                 # fechando (a saída é animada: um segundo toque no voltar não fecha de novo)
static var _caixas := {}             # caixas do visual novo feitas aqui (uma por chave, compartilhadas)

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	if soc == null:
		soc = load("res://scripts/social.gd").get_or_make()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = TEMA.tema()
	add_child(root)
	_ins = TEMA.recuos_seguros(root)
	if lobby:
		lobby.ui.visible = false
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = false
		if lobby.chat:
			lobby.chat.visible = false
	_backdrop()
	_header()
	_sidebar()
	var cx := _ins.x + SIDE_W + 18.0
	var cy := TEMA.ALT_CABECALHO + 12.0
	_content = Control.new()
	_content.position = Vector2(cx, cy)
	_content.size = Vector2(_vs.x - cx - _ins.z - TEMA.MARGEM_TELA, _vs.y - cy - 14.0)
	root.add_child(_content)
	_open(tab)
	soc.atualizar()           # abriu a tela: pede de novo ao servidor o "online" e o cartão de todos
	TEMA.entrar(self)

## abre já numa aba (ex.: "pedidos")
func show_tab(k: String) -> void:
	tab = k
	if _content:
		_open(k)

# ---------------- fundo, topo e abas ----------------
func _backdrop() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/load2.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(TEMA.GRAFITE, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	# textura discreta: faixas largas bem fracas na diagonal (grafite, sem as listras amarelas de antes)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(deco)
	deco.draw.connect(func():
		var W := _vs.x
		var H := _vs.y
		var x := -H
		while x < W:
			deco.draw_colored_polygon(PackedVector2Array([Vector2(x, H), Vector2(x + 24, H), Vector2(x + 24 + H, 0), Vector2(x + H, 0)]), Color(1, 1, 1, 0.012))
			x += 72.0
		# sombra embaixo (atrás do rodapé)
		var c0 := Color(0, 0, 0, 0)
		var c1 := Color(0, 0, 0, 0.35)
		deco.draw_polygon(PackedVector2Array([Vector2(0, H - 160), Vector2(W, H - 160), Vector2(W, H), Vector2(0, H)]),
			PackedColorArray([c0, c0, c1, c1])))

func _header() -> void:
	# o cabeçalho único do visual novo: voltar à esquerda (fecha a tela, como o X de antes) e o título
	var cab := TEMA.cabecalho(root, "AMIGOS", close)
	# meu ID à direita (toque copia)
	var idp := Panel.new()
	idp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cab.direita.add_child(idp)
	var idl := TEMA.rotulo(idp, "", "legenda", TEMA.TEXTO_2)
	idl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	idl.text = "Seu ID:"
	DZUI.cabe(idl, 170.0, 0.8)
	var idv := TEMA.rotulo(idp, "", "numero", TEMA.TEXTO)
	idv.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	idv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	idv.text = String(soc.me)
	var lw := minf(DZUI.largura(idl), 170.0)
	var vw := DZUI.largura(idv)
	idl.position = Vector2(18, 0)
	idl.size = Vector2(lw + 2.0, TEMA.TOQUE_MIN)
	idv.position = Vector2(26.0 + lw, 0)
	idv.size = Vector2(vw + 2.0, TEMA.TOQUE_MIN)
	DZUI.icon(idp, "copy", Vector2(40.0 + lw + vw, 12), 24, TEMA.VERDE_CLARO)
	idp.custom_minimum_size = Vector2(80.0 + lw + vw, TEMA.TOQUE_MIN)
	var h := DZUI.hit(idp, func():
		DisplayServer.clipboard_set(String(soc.me))
		_flash("ID copiado"), "confirmar")
	TEMA.estados_hit(h, idp, TEMA.caixa_chip(), TEMA.caixa_chip({"cor_borda": Color(TEMA.VERDE_CLARO, 0.8),
		"brilho_cor": Color(TEMA.VERDE_CLARO, 0.14), "brilho_alt": 0.6}))

func _sidebar() -> void:
	# coluna das abas: painel colado na borda esquerda (o visual das categorias do jogo)
	var top := TEMA.ALT_CABECALHO + 10.0
	var lat := Panel.new()
	lat.position = Vector2(0, top)
	lat.size = Vector2(_ins.x + SIDE_W, _vs.y - top - 12.0)
	lat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lat.add_theme_stylebox_override("panel", TEMA.caixa_painel_lateral(SIDE_LEFT))
	root.add_child(lat)
	var x0 := _ins.x + 14.0
	var w := SIDE_W - 28.0
	var gap := 8.0
	var h := clampf((lat.size.y - 28.0 - gap * (TABS.size() - 1)) / TABS.size(), 48.0, 62.0)
	var y := top + 14.0
	for t in TABS:
		var key: String = t[0]
		var p := Panel.new()
		p.position = Vector2(x0, y)
		p.size = Vector2(w, h)
		root.add_child(p)
		var ic := DZUI.icon(p, String(t[2]), Vector2(18, roundf(h * 0.5 - 13)), 26)
		ic.name = "I"
		var l := TEMA.rotulo(p, "", "aba", TEMA.TEXTO_2)
		l.name = "L"
		l.position = Vector2(58, 0)
		l.size = Vector2(w - 58 - 46, h)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.text = String(t[1])
		DZUI.cabe(l, w - 58 - 46, 0.75)
		if key == "pedidos":
			# bolinha de aviso (octógono vermelho) com o número de pedidos, no meio da aba, à direita
			_badge = TEMA.badge(p, "0")
			_badge.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
			_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			_badge.grow_vertical = Control.GROW_DIRECTION_BOTH
			_badge.offset_left = -16
			_badge.offset_right = -16
			_badge.offset_top = -12
			_badge.offset_bottom = 12
		var hb := DZUI.hit(p, func(): _open(key), "aba")
		# apertando: a aba fica no tom de apertada; soltou: volta ao estado (marcada ou não)
		hb.button_down.connect(func(): p.add_theme_stylebox_override("panel", TEMA.caixa_aba("pressionada", true)))
		hb.button_up.connect(func(): _pinta_aba(key))
		TEMA.animar_toque(hb, p)
		_tabs[key] = p
		y += h + gap
	_paint_tabs()

func _paint_tabs() -> void:
	for k in _tabs:
		_pinta_aba(String(k))
	if _badge:
		var n: int = soc.requests.size()
		_badge.visible = n > 0
		(_badge.get_node("N") as Label).text = str(mini(n, 99))

## aba marcada: verde militar com a faixa clara (o selecionado do jogo); as outras ficam grafite
func _pinta_aba(k: String) -> void:
	var p: Panel = _tabs.get(k)
	if p == null:
		return
	var on: bool = k == tab
	p.add_theme_stylebox_override("panel", TEMA.caixa_aba("selecionada" if on else "normal", true))
	(p.get_node("I") as TextureRect).modulate = TEMA.VERDE_CLARO.lightened(0.2) if on else TEMA.TEXTO_2
	(p.get_node("L") as Label).add_theme_color_override("font_color", TEMA.TEXTO if on else TEMA.TEXTO_2)

# ---------------- conteúdo de cada aba ----------------
func _open(k: String) -> void:
	tab = k
	_paint_tabs()
	if _dlg and is_instance_valid(_dlg):
		_dlg.queue_free()
	for c in _content.get_children():
		c.queue_free()
	_search = null
	var W := _content.size.x
	var H := _content.size.y
	var y := 0.0
	if k in ["convidar", "amigos", "adicionar", "recentes", "bloqueados"]:
		_search_bar(W, k)
		y = 66.0
	if k == "adicionar":
		soc.dir_open()
	else:
		soc.dir_close()           # fora da busca não precisa do cartão de todo mundo
	var fh := 76.0
	var panel := DZUI.panel(_content, Vector2(0, y), Vector2(W, H - y - fh - 8.0))
	panel.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro"))
	var sc := ScrollContainer.new()
	sc.position = Vector2(8, 8)
	sc.size = Vector2(W - 14, panel.size.y - 16)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(W - 30, 0)
	_list.add_theme_constant_override("separation", 6)
	sc.add_child(_list)
	_foot = Control.new()
	_foot.position = Vector2(0, H - fh)
	_foot.size = Vector2(W, fh)
	_content.add_child(_foot)
	_animar = true
	_fill()               # a lista e o rodapé

func _search_bar(W: float, k: String) -> void:
	# campo de busca do visual novo (o contorno acende em verde com o foco)
	var s := DZUI.panel(_content, Vector2(0, 0), Vector2(W, 56))
	s.add_theme_stylebox_override("panel", TEMA.caixa_campo("normal"))
	DZUI.icon(s, "search", Vector2(16, 14), 28, TEMA.TEXTO_2)
	var sep := ColorRect.new()
	sep.color = Color(TEMA.METAL, 0.3)
	sep.position = Vector2(58, 10)
	sep.size = Vector2(1, 36)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(sep)
	_search = LineEdit.new()
	_search.position = Vector2(66, 3)
	_search.size = Vector2(W - 66 - 60, 50)
	_search.flat = true
	_search.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_search.placeholder_text = "Digite o nome ou o ID do jogador..." if k == "adicionar" else "Digite o nome do jogador..."
	TEMA.aplicar_nivel(_search, "corpo_medio", 20)
	_search.add_theme_color_override("font_color", TEMA.TEXTO)
	_search.add_theme_color_override("font_placeholder_color", TEMA.TEXTO_3)
	_search.add_theme_color_override("caret_color", TEMA.VERDE_CLARO)
	_search.add_theme_color_override("selection_color", Color(TEMA.VERDE_CLARO, 0.32))
	_search.max_length = 20
	_search.text_changed.connect(func(_t): _fill())
	_search.focus_entered.connect(func(): s.add_theme_stylebox_override("panel", TEMA.caixa_campo("focus")))
	_search.focus_exited.connect(func(): s.add_theme_stylebox_override("panel", TEMA.caixa_campo("normal")))
	s.add_child(_search)
	var clr := Control.new()
	clr.position = Vector2(W - 54, 2)
	clr.size = Vector2(52, 52)
	s.add_child(clr)
	var xi := DZUI.icon(clr, "close", Vector2(15, 15), 22, TEMA.TEXTO_2)
	var hc := DZUI.hit(clr, func():
		_search.text = ""
		_fill())
	TEMA.animar_toque(hc, xi)

func _q() -> String:
	return _search.text.strip_edges().to_lower() if _search else ""

func _footer() -> void:
	for c in _foot.get_children():
		c.queue_free()
	var W := _foot.size.x
	var bw := 300.0
	var msg := ""
	var ic := "friends"
	var btn := ""
	var cb := Callable()
	var tipo := "secundario"          # visual do botão (a ação é a mesma de antes)
	var aceso := true                 # sem ninguém para convidar/aceitar o botão fica apagado (o toque ainda avisa)
	match tab:
		"convidar":
			msg = "Convide seus amigos para jogar com você!" if soc.is_leader() else "Só o dono da equipe pode convidar"
			btn = "CONVIDAR TODOS"
			cb = _invite_all
			tipo = "verde"
			aceso = _pode_convidar()
		"amigos":
			msg = "%d %s" % [soc.friends().size(), "amigo" if soc.friends().size() == 1 else "amigos"]
			btn = "ADICIONAR AMIGO"
			cb = func(): _open("adicionar")
			tipo = "verde"
		"pedidos":
			msg = "Os pedidos de amizade chegam aqui"
			ic = "user_add"
			btn = "ACEITAR TODOS"
			cb = func():
				for e in soc.requests.duplicate():
					soc.accept_req(String(e.from))
			tipo = "verde"
			aceso = soc.requests.size() > 0
		"adicionar":
			msg = "Procure pelo nome ou peça o ID do jogador"
			ic = "search"
			btn = "COPIAR MEU ID"
			cb = func():
				DisplayServer.clipboard_set(String(soc.me))
				_flash("ID copiado")
		"recentes":
			msg = "Quem jogou na sua equipe nos últimos 7 dias"
			ic = "clock"
		"bloqueados":
			msg = "Bloqueados não mandam pedidos, convites nem mensagens"
			ic = "lock"
		"config":
			msg = "Seu ID: " + String(soc.me)
			ic = "id"
	var mw := W - (bw + 12.0 if btn != "" else 0.0)
	var m := _slant(_foot, Vector2(0, 6), Vector2(mw, 64), Color(), Color(), 0)
	DZUI.icon(m, ic, Vector2(20, 17), 30, TEMA.VERDE_CLARO)
	var l := TEMA.rotulo(m, "", "corpo_medio", TEMA.TEXTO_2)
	l.clip_text = true
	l.position = Vector2(66, 0)
	l.size = Vector2(mw - 84, 64)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = msg
	DZUI.cabe(l, mw - 84, 0.75)
	if btn != "":
		var b := Panel.new()
		b.position = Vector2(W - bw, 2)
		b.size = Vector2(bw, 72)
		_foot.add_child(b)
		var fg := TEMA.TEXTO if aceso else TEMA.TEXTO_3
		DZUI.icon(b, "team" if tab == "convidar" else ("check" if tab == "pedidos" else ("copy" if tab == "adicionar" else "user_add")), Vector2(26, 22), 28, fg)
		var bl := TEMA.rotulo(b, "", "botao", fg)
		bl.add_theme_font_size_override("font_size", 26)
		bl.position = Vector2(66, 0)
		bl.size = Vector2(bw - 80, 72)
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bl.text = btn
		DZUI.cabe(bl, bw - 84, 0.7)
		var hb := DZUI.hit(b, cb, "confirmar")
		if aceso:
			TEMA.estados_hit(hb, b, TEMA.caixa_botao(tipo, "normal"), TEMA.caixa_botao(tipo, "pressed"))
		else:
			var dis := TEMA.caixa_botao(tipo, "disabled")
			TEMA.estados_hit(hb, b, dis, dis)
		if tab in ["convidar", "pedidos"] and aceso:
			TEMA.brilho_corrida(b, 4.5, [10.0, 0.0, 10.0, 0.0], 0.3)     # tem quem chamar/aceitar agora

## tem amigo online para chamar agora (o mesmo critério do CONVIDAR TODOS): só para o botão ficar aceso ou apagado
func _pode_convidar() -> bool:
	if not soc.is_leader() or soc.members().size() >= soc.MAX_TEAM:
		return false
	for id in soc.friends():
		var sid := String(id)
		if soc.status(sid) == 1 and not soc.members().has(sid) and Time.get_ticks_msec() - int(_sent_inv.get(sid, -100000)) >= 30000:
			return true
	return false

func _section(txt: String) -> void:
	var s := Control.new()
	s.custom_minimum_size = Vector2(_list.custom_minimum_size.x, 46)
	_list.add_child(s)
	# marcador verde, título e o fio metálico até a borda (o título de seção do jogo)
	var mk := Panel.new()
	mk.position = Vector2(8, 14)
	mk.size = Vector2(4, 18)
	mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mk.add_theme_stylebox_override("panel", _cx("marcador", {"cor_topo": TEMA.VERDE_CLARO, "cor_base": TEMA.OLIVA, "borda": 0.0, "filete": 0.0}))
	s.add_child(mk)
	var l := TEMA.rotulo(s, "", "titulo_secao", TEMA.TEXTO)
	l.add_theme_font_size_override("font_size", 22)
	l.position = Vector2(22, 0)
	l.size = Vector2(_list.custom_minimum_size.x - 40, 46)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = txt
	DZUI.cabe(l, _list.custom_minimum_size.x - 40, 0.8)
	var lx := 34.0 + minf(DZUI.largura(l), _list.custom_minimum_size.x - 80)
	var ln := ColorRect.new()
	ln.color = Color(TEMA.METAL, 0.22)
	ln.position = Vector2(lx, 23)
	ln.size = Vector2(maxf(0.0, _list.custom_minimum_size.x - lx - 8), 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(ln)

func _empty(txt: String) -> void:
	# aviso de lista vazia: o ícone da aba grande e apagado, e o texto embaixo
	var W := _list.custom_minimum_size.x
	var b := Control.new()
	b.custom_minimum_size = Vector2(W, 150)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(b)
	var ic := "friends"
	for t in TABS:
		if t[0] == tab:
			ic = String(t[2])
	if txt == "Sem conexão com o servidor":
		ic = "globe"
	DZUI.icon(b, ic, Vector2(roundf(W * 0.5 - 26), 18), 52, Color(TEMA.METAL, 0.5))
	var l := TEMA.rotulo(b, "", "corpo_medio", TEMA.TEXTO_2)
	l.position = Vector2(40, 82)
	l.size = Vector2(W - 80, 56)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = txt
	DZUI.cabe_bloco(l, 56)

func _name(id: String) -> String:
	var c: Dictionary = soc.card(id)
	var n := String(c.get("n", ""))
	if n == "" or n == id:
		for src in [soc.friends(), soc.sent(), soc.blocked(), Game.profile.get("recent", {}), soc.dir]:
			if src is Dictionary and (src as Dictionary).has(id):
				n = String(src[id].get("n", ""))
				if n != "" and n != id:
					break
		for e in soc.requests:
			if String(e.from) == id:
				n = String(e.n)
	return n if n != "" else id

func _match(id: String) -> bool:
	var q := _q()
	return q == "" or id.to_lower().contains(q) or _name(id).to_lower().contains(q)

func _sorted_friends() -> Array:
	var ids: Array = soc.friends().keys().filter(func(x): return _match(String(x)))
	var order := {1: 0, 2: 1, 0: 2}
	ids.sort_custom(func(a, b):
		var ra: int = order[soc.status(a)]
		var rb: int = order[soc.status(b)]
		if ra != rb:
			return ra < rb
		if ra == 2:
			return soc.last_seen(a) > soc.last_seen(b)          # offline: quem saiu há menos tempo primeiro
		return _name(a).naturalnocasecmp_to(_name(b)) < 0)
	return ids

func _fill() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		c.queue_free()
	_sig = _signature()
	_paint_tabs()
	match tab:
		"convidar":
			var ids := _sorted_friends()
			_section(Game.t("Seus amigos  (%d online)") % soc.friends().keys().filter(func(x): return soc.status(x) != 0).size())
			if ids.is_empty():
				_empty("Ninguém encontrado" if _q() != "" else "Você ainda não tem amigos. Toque em ADICIONAR para procurar jogadores.")
			for id in ids:
				_row(String(id), _btns_invite(String(id)))
		"amigos":
			var ids := _sorted_friends()
			_section(Game.t("Meus amigos  (%d)") % soc.friends().size())
			if ids.is_empty():
				_empty("Ninguém encontrado" if _q() != "" else "Você ainda não tem amigos")
			for id in ids:
				var fid := String(id)
				_row(fid, [["EXCLUIR", "close", "dark", func(): _confirm(Game.t("Excluir %s dos seus amigos?") % _name(fid), "EXCLUIR", func(): soc.remove_friend(fid))],
					["BLOQUEAR", "lock", "red", func(): _confirm(Game.t("Bloquear %s? Ele sai dos amigos e não consegue mais falar com você.") % _name(fid), "BLOQUEAR", func(): soc.block(fid, _name(fid)))]])
		"pedidos":
			_section(Game.t("Recebidos  (%d)") % soc.requests.size())
			if soc.requests.is_empty():
				_empty("Nenhum pedido de amizade")
			for e in soc.requests:
				var rid := String(e.from)
				_row(rid, [["ACEITAR", "check", "hot", func(): soc.accept_req(rid)],
					["RECUSAR", "close", "dark", func(): soc.refuse_req(rid)],
					["", "lock", "red", func(): _confirm(Game.t("Bloquear %s?") % _name(rid), "BLOQUEAR", func(): soc.block(rid, _name(rid)))]],
					"Pediu " + _ago(int(e.get("t", 0))))
			_section(Game.t("Enviados  (%d)") % soc.sent().size())
			if soc.sent().is_empty():
				_empty("Nenhum pedido enviado")
			for id in soc.sent():
				var sid := String(id)
				_row(sid, [["AGUARDANDO", "clock", "off", Callable()], ["CANCELAR", "close", "dark", func(): soc.cancel_req(sid)]],
					"Enviado " + _ago(int(soc.sent()[sid].get("t", 0))))
		"adicionar":
			_fill_add()
		"recentes":
			var ids: Array = soc.recents().filter(func(x): return _match(String(x)) and not soc.is_blocked(String(x)))
			_section(Game.t("Jogaram com você  (%d)") % ids.size())
			if ids.is_empty():
				_empty("Ninguém jogou com você nos últimos 7 dias")
			for id in ids:
				var b := _btns_add(String(id))
				b.append_array(_btns_invite(String(id)))
				_row(String(id), b)
		"bloqueados":
			var ids: Array = soc.blocked().keys().filter(func(x): return _match(String(x)))
			_section(Game.t("Bloqueados  (%d)") % soc.blocked().size())
			if ids.is_empty():
				_empty("Ninguém bloqueado")
			for id in ids:
				var bid := String(id)
				_row(bid, [["DESBLOQUEAR", "lock", "hot", func(): soc.unblock(bid)]], "Bloqueado " + _ago(int(soc.blocked()[bid].get("t", 0))))
		"config":
			_fill_config()
	# o rodapé acompanha a lista (o CONVIDAR TODOS acende quando um amigo fica online)
	if _foot:
		_footer()
	if _animar:
		_animar = false
		var novos: Array = _list.get_children().filter(func(c): return not c.is_queued_for_deletion())
		TEMA.entrar_lista(novos, 0.025, Vector2(0, 8), 0.25)

func _fill_add() -> void:
	var q := _q()
	var ids: Array = []
	var up := q.to_upper()
	if q.length() >= 2:
		for id in soc.dir:
			var sid := String(id)
			if sid == soc.me:
				continue
			if sid.to_lower() == q or String(soc.dir[id].get("n", "")).to_lower().contains(q):
				ids.append(sid)
		# ID digitado que ainda não está na lista pública
		if up.begins_with("DZ-") and up.length() >= 8 and not ids.has(up) and up != soc.me:
			ids.push_front(up)
		ids.sort_custom(func(a, b): return soc.last_seen(a) > soc.last_seen(b))
		_section(Game.t("Resultados da busca  (%d)") % ids.size())
		if ids.is_empty():
			_empty("Ninguém encontrado com esse nome")
	else:
		# sem busca: quem esteve online por último (sugestões)
		for id in soc.dir:
			var sid := String(id)
			if sid != soc.me and not soc.is_friend(sid) and not soc.is_blocked(sid):
				ids.append(sid)
		ids.sort_custom(func(a, b): return soc.last_seen(a) > soc.last_seen(b))
		ids = ids.slice(0, 30)
		_section("Jogadores vistos recentemente")
		if ids.is_empty():
			_empty("Carregando jogadores..." if soc.mq and soc.mq.connected else "Sem conexão com o servidor")
	for id in ids.slice(0, 60):
		_row(String(id), _btns_add(String(id)))

## botões "adicionar" conforme a situação com esse jogador
func _btns_add(id: String) -> Array:
	if soc.is_friend(id):
		return [["AMIGO", "check", "off", Callable()]]
	if soc.has_request(id):
		return [["ACEITAR", "check", "hot", func(): soc.accept_req(id)]]
	if soc.sent().has(id):
		return [["ENVIADO", "clock", "off", Callable()]]
	if soc.is_blocked(id):
		return [["BLOQUEADO", "lock", "off", Callable()]]
	return [["ADICIONAR", "user_add", "hot", _add.bind(id)]]

func _add(id: String) -> void:
	soc.add_friend(id, _name(id))
	_flash("Pedido de amizade enviado")

## botão de convidar para a equipe
func _btns_invite(id: String) -> Array:
	var st: int = soc.status(id)
	if soc.members().has(id):
		return [["NA EQUIPE", "check", "off", Callable()]]
	if Time.get_ticks_msec() - int(_sent_inv.get(id, -100000)) < 30000:
		# RECEBIDO: o convite chegou no celular dele (ele avisa); ENVIADO: saiu daqui
		return [["RECEBIDO" if soc.convite_estado(id) == 2 else "ENVIADO", "check", "off", Callable()]]
	var can: bool = st == 1 and soc.is_leader() and soc.members().size() < soc.MAX_TEAM
	if not can:
		return [["CONVIDAR", "user_add", "off", Callable()]]
	return [["CONVIDAR", "user_add", "hot", func(): _invite(id)]]

func _fill_config() -> void:
	_section("Amizade")
	_toggle("Receber pedidos de amizade", "Desligado: ninguém consegue te mandar pedido", bool(soc.cfg("req", true)),
		func(v): soc.set_cfg("req", v))
	_section("Equipe")
	_toggle("Convites para equipe só de amigos", "Ligado: quem não é seu amigo não consegue te convidar", int(soc.cfg("inv", 0)) == 1,
		func(v): soc.set_cfg("inv", 1 if v else 0))
	_section("Seu ID")
	var r := _row_base(84)
	var idl := TEMA.rotulo(r, "", "titulo_secao", TEMA.TEXTO)
	idl.add_theme_font_size_override("font_size", 30)
	idl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	idl.position = Vector2(22, 0)
	idl.size = Vector2(300, 84)
	idl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	idl.text = String(soc.me)
	var b := _btn(r, Vector2(r.custom_minimum_size.x - 200, 16), Vector2(186, 52), "COPIAR", "copy", "dark")
	_liga(b, func():
		DisplayServer.clipboard_set(String(soc.me))
		_flash("ID copiado"), "confirmar")

func _toggle(title: String, sub: String, on: bool, cb: Callable) -> void:
	var r := _row_base(84)
	var W := r.custom_minimum_size.x
	var tl := TEMA.rotulo(r, "", "corpo_forte", TEMA.TEXTO)
	tl.add_theme_font_size_override("font_size", 21)
	tl.position = Vector2(22, 12)
	tl.text = title
	DZUI.cabe(tl, W - 160)
	var sl := TEMA.rotulo(r, "", "legenda", TEMA.TEXTO_2)
	sl.add_theme_font_size_override("font_size", 16)
	sl.position = Vector2(22, 46)
	sl.text = sub
	DZUI.cabe(sl, W - 160, 0.82)
	# chave liga/desliga: ligada fica verde militar com o pino claro à direita
	var sw := Panel.new()
	sw.position = Vector2(W - 112, 23)
	sw.size = Vector2(88, 38)
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on:
		sw.add_theme_stylebox_override("panel", _cx("chave_on", {"cor_topo": Color("5b6e3b"), "cor_base": Color("323f1e"), "borda": 1.0,
			"cor_borda": Color(TEMA.VERDE_CLARO, 0.75), "cor_borda_base": Color(TEMA.VERDE_CLARO, 0.25), "filete": 1.0,
			"cor_filete": Color(0.95, 1, 0.85, 0.25), "chanfros": [8, 8, 8, 8]}))
	else:
		sw.add_theme_stylebox_override("panel", _cx("chave_off", {"cor_topo": TEMA.GRAFITE, "cor_base": TEMA.GRAFITE_2, "borda": 1.0,
			"cor_borda": Color(TEMA.METAL, 0.45), "cor_borda_base": Color(TEMA.METAL, 0.15), "filete": 0.0, "chanfros": [8, 8, 8, 8]}))
	r.add_child(sw)
	var kn := Panel.new()
	kn.position = Vector2(52 if on else 6, 5)
	kn.size = Vector2(30, 28)
	kn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on:
		kn.add_theme_stylebox_override("panel", _cx("pino_on", {"cor_topo": TEMA.TEXTO, "cor_base": TEMA.METAL_CLARO, "borda": 0.0,
			"filete": 0.0, "chanfros": [6, 6, 6, 6], "sombra": 3.0, "cor_sombra": Color(0, 0, 0, 0.4)}))
	else:
		kn.add_theme_stylebox_override("panel", _cx("pino_off", {"cor_topo": TEMA.METAL, "cor_base": TEMA.METAL_ESC, "borda": 0.0,
			"filete": 0.0, "chanfros": [6, 6, 6, 6]}))
	sw.add_child(kn)
	var h := DZUI.hit(r, func():
		cb.call(not on)
		_fill())
	TEMA.animar_toque(h, sw)

# ---------------- linha de jogador ----------------
func _row_base(h: float) -> Panel:
	var W := _list.custom_minimum_size.x
	var r := Panel.new()
	r.custom_minimum_size = Vector2(W, h)
	r.add_theme_stylebox_override("panel", _caixa_linha(0))
	_list.add_child(r)
	return r

## fundo da linha: chumbo com o filete metálico; online ganha a faixa verde à esquerda, em jogo a âmbar
func _caixa_linha(st: int) -> StyleBox:
	var ex := {"sombra": 0.0, "riscos": 0, "chanfros": [10, 0, 10, 0]}
	if st == 1:
		ex.merge({"faixa_lado": SIDE_LEFT, "faixa": 3.0, "cor_faixa": TEMA.VERDE_CLARO, "brilho_cor": Color(TEMA.OLIVA, 0.14),
			"brilho_alt": 0.7}, true)
	elif st == 2:
		ex.merge({"faixa_lado": SIDE_LEFT, "faixa": 3.0, "cor_faixa": TEMA.AMBAR_CLARO}, true)
	return TEMA.caixa_painel("elevado", ex)

## caixa do visual novo feita uma vez por chave e compartilhada (não mudar a caixa devolvida)
static func _cx(chave: String, op: Dictionary) -> StyleBox:
	if not _caixas.has(chave):
		_caixas[chave] = TEMA.caixa(op)
	return _caixas[chave]

## btns: [[texto, ícone, estilo ("hot" amarelo, "dark", "red", "off" apagado), ação], ...] da direita para a esquerda
func _row(id: String, btns: Array, extra := "") -> void:
	var r := _row_base(96)
	var W := r.custom_minimum_size.x
	var st: int = soc.status(id)
	var c: Dictionary = soc.card(id)
	var dd: Dictionary = soc.dir.get(id, {})
	var col: Color = [TEMA.TEXTO_3, TEMA.VERDE_CLARO, TEMA.AMBAR_CLARO][st]
	r.add_theme_stylebox_override("panel", _caixa_linha(st))
	# foto num quadro chanfrado (a borda acende na cor da situação)
	var av := DZUI.panel(r, Vector2(18, 10), Vector2(76, 76))
	av.add_theme_stylebox_override("panel", _cx("foto_%d" % st, {"cor_topo": TEMA.CHUMBO_2, "cor_base": TEMA.GRAFITE,
		"borda": 2.0, "cor_borda": col if st != 0 else Color(TEMA.METAL, 0.45),
		"cor_borda_base": (col if st != 0 else TEMA.METAL).darkened(0.35), "filete": 0.0, "chanfros": [8, 0, 8, 0]}))
	var pic := TextureRect.new()
	pic.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(c.get("pic", dd.get("pic", 0))), 0, 7))
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = Vector2(5, 5)
	pic.size = Vector2(66, 66)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if st == 0:
		pic.modulate = Color(0.7, 0.7, 0.7)
	av.add_child(pic)
	# nome + patente
	var bw := 0.0
	for b in btns:
		bw += (158.0 if String(b[0]) != "" else 64.0) + 10.0
	var nw := W - 112 - bw - 20
	var nl := TEMA.rotulo(r, "", "titulo_secao", TEMA.TEXTO if st != 0 else TEMA.TEXTO_2)
	nl.add_theme_font_size_override("font_size", 26)
	nl.position = Vector2(112, 12)
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nl.size = Vector2(minf(nw, 300), 36)
	nl.text = _name(id)
	var lvl := int(c.get("lvl", dd.get("lvl", 0)))
	if lvl > 0:
		var tw := nl.get_theme_font("font").get_string_size(nl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		var nx := 112.0 + minf(tw, minf(nw, 300)) + 14.0
		var tx: Texture2D = RANKS.icon(lvl)
		if tx and nx + 30 < 112 + nw:
			var ri := TextureRect.new()
			ri.texture = tx
			ri.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ri.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ri.position = Vector2(nx, 12)
			ri.size = Vector2(32, 32)
			ri.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.add_child(ri)
			nx += 36.0
		if nx + 60 < 112 + nw:
			var rl := TEMA.rotulo(r, "", "corpo_forte", RANKS.color(lvl))
			rl.add_theme_font_size_override("font_size", 16)
			rl.position = Vector2(nx, 17)
			rl.clip_text = true
			rl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rl.size = Vector2(112 + nw - nx, 24)
			rl.text = RANKS.title(lvl)
	# situação / último online: bolinha (octógono) na cor da situação
	var dot := Panel.new()
	dot.position = Vector2(113, 62)
	dot.size = Vector2(12, 12)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", _cx("dot_%d" % st, {"cor_topo": col.lightened(0.12), "cor_base": col.darkened(0.2),
		"borda": 0.0, "filete": 0.0, "chanfros": [3, 3, 3, 3]}))
	r.add_child(dot)
	var sl := TEMA.rotulo(r, "", "corpo_medio", col if st != 0 else TEMA.TEXTO_2)
	sl.add_theme_font_size_override("font_size", 17)
	sl.position = Vector2(133, 54)
	sl.clip_text = true
	sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sl.size = Vector2(nw - 21, 28)
	sl.text = soc.seen_text(id) + ("   ·   " + extra if extra != "" else "")
	# toque na foto/nome: cartão do jogador
	var hit := Control.new()
	hit.size = Vector2(112 + nw, 96)
	r.add_child(hit)
	DZUI.hit(hit, func():
		if lobby and lobby.social:
			lobby.social.open_card(id), "abrir")
	# botões (da direita para a esquerda)
	var x := W - 14.0
	for b in btns:
		var w := 158.0 if String(b[0]) != "" else 64.0
		x -= w
		var p := _btn(r, Vector2(x, 22), Vector2(w, 52), String(b[0]), String(b[1]), String(b[2]))
		var cb: Callable = b[3]
		if cb.is_valid():
			_liga(p, func():
				cb.call()
				_fill(), "confirmar" if String(b[2]) == "hot" else "toque")
		x -= 10.0

## botão da linha: estilo "hot" (a ação: verde militar), "dark" (secundário), "red" (perigo) ou "off" (apagado, sem toque)
func _btn(parent: Control, pos: Vector2, size: Vector2, text: String, ic: String, style: String) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	p.set_meta("estilo", style)
	p.add_theme_stylebox_override("panel", _caixa_btn(style, false))
	parent.add_child(p)
	var fg := TEMA.TEXTO_3 if style == "off" else TEMA.TEXTO
	if text == "":
		DZUI.icon(p, ic, Vector2(roundf(size.x * 0.5 - 13), roundf(size.y * 0.5 - 13)), 26, fg)
		return p
	var ico := DZUI.icon(p, ic, Vector2(14, roundf(size.y * 0.5 - 12)), 24, fg)
	var l := TEMA.rotulo(p, "", "botao", fg)
	if text.length() > 9:
		l.add_theme_font_size_override("font_size", 19)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.position = Vector2(46, 0)
	l.size = Vector2(size.x - 54, size.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = text
	# texto comprido (russo, francês...): sem o ícone, o texto ganha a largura toda e a letra não fica menor que 13
	var fs := float(l.get_theme_font_size("font_size"))
	if DZUI.largura(l) * 13.0 / fs > size.x - 58:
		ico.visible = false
		l.position.x = 10
		l.size.x = size.x - 20
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DZUI.cabe(l, size.x - 24, 13.0 / fs)
	else:
		DZUI.cabe(l, size.x - 58)
	return p

func _caixa_btn(style: String, apertado: bool) -> StyleBox:
	if style == "off":
		return TEMA.caixa_botao("secundario", "disabled")
	var t: String = {"hot": "verde", "red": "perigo"}.get(style, "secundario")
	return TEMA.caixa_botao(t, "pressed" if apertado else "normal")

## liga a ação num botão do _btn: o mesmo DZUI.hit de antes e o visual de apertado (com o toque animado)
func _liga(p: Panel, cb: Callable, som := "toque") -> Button:
	var h := DZUI.hit(p, cb, som)
	var st := String(p.get_meta("estilo", "dark"))
	TEMA.estados_hit(h, p, _caixa_btn(st, false), _caixa_btn(st, true))
	return h

## painel inclinado (o jeito dos botões do jogo)
## painel do visual novo (chumbo chanfrado); bg, border e bw ficam só pela assinatura antiga
func _slant(parent: Control, pos: Vector2, size: Vector2, bg: Color, border: Color, bw: int) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	p.add_theme_stylebox_override("panel", TEMA.caixa_painel("normal"))
	parent.add_child(p)
	return p

static func _ago(t: int) -> String:
	if t <= 0:
		return ""
	var d := maxi(0, int(Time.get_unix_time_from_system()) - t)
	if d < 120:
		return "agora"
	if d < 3600:
		return Game.t("há %d min") % (d / 60)
	if d < 86400:
		return Game.t("há %dh") % (d / 3600)
	return (Game.t("há %d dia") if d / 86400 == 1 else Game.t("há %d dias")) % (d / 86400)

# ---------------- ações ----------------
func _invite(id: String) -> void:
	soc.invite(id)
	_sent_inv[id] = Time.get_ticks_msec()

func _invite_all() -> void:
	if not soc.is_leader():
		_flash("Só o dono da equipe pode convidar")
		return
	var room: int = soc.MAX_TEAM - soc.members().size()
	var n := 0
	for id in _sorted_friends():
		if room <= 0:
			break
		if soc.status(id) == 1 and not soc.members().has(id) and Time.get_ticks_msec() - int(_sent_inv.get(id, -100000)) >= 30000:
			_invite(String(id))
			room -= 1
			n += 1
	_flash((Game.t("Convite enviado para %d amigo") if n == 1 else Game.t("Convite enviado para %d amigos")) % n if n > 0 else "Nenhum amigo online para convidar")
	_fill()

## pergunta antes de excluir/bloquear (janela do visual novo; o OK fica vermelho, de alerta)
func _confirm(txt: String, ok_txt: String, cb: Callable) -> void:
	if _dlg and is_instance_valid(_dlg):
		_dlg.queue_free()
	var j := TEMA.confirmar(self, ok_txt, txt, ok_txt, func():
		cb.call()
		_fill(), "CANCELAR", Callable(), true)
	_dlg = j.layer

## aviso rápido embaixo
## aviso rápido embaixo
func _flash(txt: String) -> void:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", TEMA.caixa_painel("elevado", {"faixa_lado": SIDE_LEFT, "faixa": 3.0,
		"cor_faixa": TEMA.VERDE_CLARO, "cor_borda": Color(TEMA.VERDE_CLARO, 0.5), "riscos": 0}))
	var l := TEMA.rotulo(p, "", "corpo_forte", TEMA.TEXTO)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = txt
	var w := clampf(DZUI.largura(l) + 64.0, 320.0, _vs.x - 80.0)
	p.size = Vector2(w, 56)
	p.position = Vector2(roundf(_vs.x * 0.5 - w * 0.5), _vs.y - 170)
	l.size = p.size
	root.add_child(p)
	TEMA.entrar(p, Vector2(0, 10))
	var tw := p.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)

# ---------------- atualização ----------------
func _signature() -> String:
	var s := tab + "|" + str(soc.members().size()) + "|" + str(soc.requests.size()) + "|" + str(soc.sent().size()) + "|" + \
		str(soc.blocked().size()) + "|" + str(soc.friends().size()) + "|" + str(soc.is_leader())
	for id in soc.friends():
		s += String(id) + str(soc.status(String(id))) + str(soc.last_seen(String(id)) / 60)
	if tab == "adicionar":
		s += "|" + str(soc.dir.size())
	if tab == "convidar":
		s += "|" + str(_pode_convidar())     # o CONVIDAR TODOS volta a acender quando o convite de 30 s vence
	return s

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 1.0
	if soc and _signature() != _sig:
		var sc: ScrollContainer = _list.get_parent() if _list else null
		var sv := sc.scroll_vertical if sc else 0
		_fill()
		if sc:
			sc.set_deferred("scroll_vertical", sv)

func close() -> void:
	if _saindo:
		return
	_saindo = true
	set_process(false)
	if soc:
		soc.dir_close()
	if lobby and is_instance_valid(lobby):
		lobby.ui.visible = true
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = true
		if lobby.chat:
			lobby.chat.visible = true
		if lobby.has_method("_refresh"):
			lobby._refresh()
	# some deslizando; até sumir, a tela ainda segura o toque (o 2º toque de um toque duplo não cai no saguão)
	TEMA.sair(self)
