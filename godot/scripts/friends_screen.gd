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
var _badge: Panel
var _content: Control
var _search: LineEdit
var _list: VBoxContainer
var _foot: Control
var _sent_inv := {}                  # id -> ms do convite de equipe (fica "Enviado" um tempo)
var _sig := ""
var _t := 0.0
var _dlg: Control

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	if soc == null:
		soc = load("res://scripts/social.gd").get_or_make()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	if lobby:
		lobby.ui.visible = false
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = false
		if lobby.chat:
			lobby.chat.visible = false
	_backdrop()
	_header()
	_sidebar()
	_content = Control.new()
	_content.position = Vector2(328, 96)
	_content.size = Vector2(_vs.x - 328 - 22, _vs.y - 96 - 14)
	root.add_child(_content)
	_open(tab)
	soc.atualizar()           # abriu a tela: pede de novo ao servidor o "online" e o cartão de todos
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.15)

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
	dim.color = Color(0.02, 0.025, 0.035, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	# faixas amarelas inclinadas nos cantos (estilo do lobby)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(deco)
	deco.draw.connect(func():
		var W := _vs.x
		var H := _vs.y
		deco.draw_colored_polygon(PackedVector2Array([Vector2(0, H - 150), Vector2(250, H), Vector2(190, H), Vector2(0, H - 118)]), Color(YEL, 0.85))
		deco.draw_colored_polygon(PackedVector2Array([Vector2(0, H - 96), Vector2(150, H), Vector2(126, H), Vector2(0, H - 84)]), Color(YEL, 0.5))
		deco.draw_colored_polygon(PackedVector2Array([Vector2(W - 210, 0), Vector2(W - 170, 0), Vector2(W - 250, 84), Vector2(W - 290, 84)]), Color(YEL, 0.8))
		deco.draw_colored_polygon(PackedVector2Array([Vector2(402, 0), Vector2(432, 0), Vector2(372, 84), Vector2(342, 84)]), Color(YEL, 0.9))
		var x := -H
		while x < W:
			deco.draw_colored_polygon(PackedVector2Array([Vector2(x, H), Vector2(x + 24, H), Vector2(x + 24 + H, 0), Vector2(x + H, 0)]), Color(1, 1, 1, 0.012))
			x += 72.0)

func _header() -> void:
	# título num bloco escuro inclinado
	var hd := _slant(root, Vector2(-30, 0), Vector2(420, 84), Color(0.02, 0.025, 0.03, 0.96), Color(0, 0, 0, 0), 0)
	DZUI.icon(hd, "friends", Vector2(62, 16), 52)
	DZUI.label(hd, "AMIGOS", Vector2(132, 6), 54, Color.WHITE, true)
	# meu ID (toque copia)
	var idp := _slant(root, Vector2(470, 20), Vector2(300, 46), Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.16), 1)
	var idl := DZUI.label(idp, "Seu ID:", Vector2(20, 9), 19, GRAY, false, true)
	var idv := DZUI.label(idp, String(soc.me), Vector2(96, 8), 21, YEL, false, true)
	idv.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# o texto traduzido empurra o ID (sem passar do ícone de copiar)
	DZUI.cabe(idl, 244.0 - DZUI.largura(idv) - 28.0, 0.7)
	idv.position.x = maxf(96.0, 20.0 + DZUI.largura(idl) + 8.0)
	DZUI.icon(idp, "copy", Vector2(258, 11), 24, Color(1, 1, 1, 0.75))
	DZUI.hit(idp, func():
		DisplayServer.clipboard_set(String(soc.me))
		_flash("ID copiado"), "confirmar")
	# fechar
	var x := _slant(root, Vector2(_vs.x - 118, 0), Vector2(150, 84), Color(0.02, 0.025, 0.03, 0.96), Color(0, 0, 0, 0), 0)
	DZUI.icon(x, "close", Vector2(34, 18), 46, YEL)
	DZUI.hit(x, close, "fechar")

func _sidebar() -> void:
	var y := 100.0
	var h := minf(66.0, (_vs.y - 100.0 - 20.0) / TABS.size() - 8.0)
	for t in TABS:
		var key: String = t[0]
		var p := Panel.new()
		p.position = Vector2(-20, y)
		p.size = Vector2(334, h)
		root.add_child(p)
		var ic := DZUI.icon(p, String(t[2]), Vector2(52, h * 0.5 - 19), 38)
		ic.name = "I"
		var l := DZUI.label(p, String(t[1]), Vector2(110, 0), 26, Color.WHITE, true)
		l.name = "L"
		l.size = Vector2(210, h)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if key == "pedidos":
			_badge = DZUI.panel(p, Vector2(282, h * 0.5 - 15), Vector2(32, 30), RED, 6, Color(0, 0, 0, 0))
			var bl := DZUI.label(_badge, "0", Vector2.ZERO, 17, Color.WHITE, false, true)
			bl.name = "N"
			bl.size = Vector2(32, 30)
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.hit(p, func(): _open(key), "aba")
		_tabs[key] = p
		y += h + 8.0
	_paint_tabs()

func _paint_tabs() -> void:
	for k in _tabs:
		var p: Panel = _tabs[k]
		var on: bool = k == tab
		var sb := StyleBoxFlat.new()
		sb.skew = Vector2(-SK * 0.6, 0)
		if on:
			sb.bg_color = YEL
			sb.border_color = Color(1, 0.96, 0.78)
			sb.border_width_bottom = 3
			sb.shadow_color = Color(YEL, 0.35)
			sb.shadow_size = 10
		else:
			sb.bg_color = Color(0.03, 0.035, 0.045, 0.92)
			sb.border_color = LINE
			sb.set_border_width_all(1)
		p.add_theme_stylebox_override("panel", sb)
		var c := INKC if on else Color(1, 1, 1, 0.82)
		(p.get_node("I") as TextureRect).modulate = c
		(p.get_node("L") as Label).add_theme_color_override("font_color", c)
	if _badge:
		var n: int = soc.requests.size()
		_badge.visible = n > 0
		(_badge.get_node("N") as Label).text = str(mini(n, 99))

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
		y = 68.0
	if k == "adicionar":
		soc.dir_open()
	else:
		soc.dir_close()           # fora da busca não precisa do cartão de todo mundo
	var panel := DZUI.panel(_content, Vector2(0, y), Vector2(W, H - y - 84), Color(0.025, 0.03, 0.04, 0.9), 2, Color(1, 1, 1, 0.08))
	var sc := ScrollContainer.new()
	sc.position = Vector2(0, 6)
	sc.size = Vector2(W, panel.size.y - 12)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(W - 8, 0)
	_list.add_theme_constant_override("separation", 0)
	sc.add_child(_list)
	_foot = Control.new()
	_foot.position = Vector2(0, H - 72)
	_foot.size = Vector2(W, 72)
	_content.add_child(_foot)
	_footer()
	_fill()

func _search_bar(W: float, k: String) -> void:
	var s := DZUI.panel(_content, Vector2(0, 0), Vector2(W, 58), Color(0, 0, 0, 0.7), 2, Color(1, 1, 1, 0.22))
	DZUI.icon(s, "search", Vector2(18, 12), 34, Color.WHITE)
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.15)
	sep.position = Vector2(66, 8)
	sep.size = Vector2(1, 42)
	s.add_child(sep)
	_search = LineEdit.new()
	_search.position = Vector2(78, 4)
	_search.size = Vector2(W - 78 - 64, 50)
	_search.flat = true
	_search.placeholder_text = "Digite o nome ou o ID do jogador..." if k == "adicionar" else "Digite o nome do jogador..."
	_search.add_theme_font_size_override("font_size", 22)
	_search.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.45))
	_search.max_length = 20
	_search.text_changed.connect(func(_t): _fill())
	s.add_child(_search)
	var clr := Control.new()
	clr.position = Vector2(W - 58, 4)
	clr.size = Vector2(50, 50)
	s.add_child(clr)
	DZUI.icon(clr, "close", Vector2(12, 12), 26, Color(1, 1, 1, 0.8))
	DZUI.hit(clr, func():
		_search.text = ""
		_fill())

func _q() -> String:
	return _search.text.strip_edges().to_lower() if _search else ""

func _footer() -> void:
	var W := _foot.size.x
	var bw := 300.0
	var msg := ""
	var ic := "friends"
	var btn := ""
	var cb := Callable()
	match tab:
		"convidar":
			msg = "Convide seus amigos para jogar com você!" if soc.is_leader() else "Só o dono da equipe pode convidar"
			btn = "CONVIDAR TODOS"
			cb = _invite_all
		"amigos":
			msg = "%d %s" % [soc.friends().size(), "amigo" if soc.friends().size() == 1 else "amigos"]
			btn = "ADICIONAR AMIGO"
			cb = func(): _open("adicionar")
		"pedidos":
			msg = "Os pedidos de amizade chegam aqui"
			ic = "user_add"
			btn = "ACEITAR TODOS"
			cb = func():
				for e in soc.requests.duplicate():
					soc.accept_req(String(e.from))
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
	var m := _slant(_foot, Vector2(0, 4), Vector2(mw, 64), Color(0.02, 0.025, 0.03, 0.92), Color(1, 1, 1, 0.12), 1)
	DZUI.icon(m, ic, Vector2(22, 14), 36, Color(1, 1, 1, 0.8))
	var l := DZUI.label(m, msg, Vector2(74, 0), 21, Color(1, 1, 1, 0.88), false, true)
	l.clip_text = true
	l.size = Vector2(mw - 90, 64)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, mw - 90, 0.75)
	if btn != "":
		var b := _slant(_foot, Vector2(W - bw, 4), Vector2(bw, 64), YEL, Color(1, 0.96, 0.78), 1)
		DZUI.icon(b, "team" if tab == "convidar" else ("check" if tab == "pedidos" else ("copy" if tab == "adicionar" else "user_add")), Vector2(28, 14), 36, INKC)
		var bl := DZUI.label(b, btn, Vector2(74, 0), 28, INKC, true)
		bl.size = Vector2(bw - 80, 64)
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(bl, bw - 84, 0.62)
		DZUI.hit(b, cb, "confirmar")

func _section(txt: String) -> void:
	var s := Control.new()
	s.custom_minimum_size = Vector2(_list.custom_minimum_size.x, 46)
	_list.add_child(s)
	for i in 3:
		var bar := Panel.new()
		bar.position = Vector2(14 + i * 9, 12)
		bar.size = Vector2(5, 24)
		var sb := StyleBoxFlat.new()
		sb.bg_color = YEL
		sb.skew = Vector2(SK * 1.4, 0)
		bar.add_theme_stylebox_override("panel", sb)
		s.add_child(bar)
	DZUI.label(s, txt, Vector2(52, 6), 24, Color.WHITE, true)
	var ln := ColorRect.new()
	ln.color = LINE
	ln.position = Vector2(8, 45)
	ln.size = Vector2(_list.custom_minimum_size.x - 16, 1)
	s.add_child(ln)

func _empty(txt: String) -> void:
	var l := DZUI.label(_list, txt, Vector2.ZERO, 20, Color(1, 1, 1, 0.5), false, true)
	l.custom_minimum_size = Vector2(_list.custom_minimum_size.x, 120)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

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
	DZUI.label(r, String(soc.me), Vector2(22, 0), 30, YEL, true).size = Vector2(300, 84)
	var b := _btn(r, Vector2(r.custom_minimum_size.x - 200, 18), Vector2(186, 48), "COPIAR", "copy", "hot")
	DZUI.hit(b, func():
		DisplayServer.clipboard_set(String(soc.me))
		_flash("ID copiado"), "confirmar")

func _toggle(title: String, sub: String, on: bool, cb: Callable) -> void:
	var r := _row_base(84)
	DZUI.label(r, title, Vector2(22, 12), 23, Color.WHITE, false, true)
	DZUI.label(r, sub, Vector2(22, 46), 16, GRAY)
	var W := r.custom_minimum_size.x
	var sw := DZUI.panel(r, Vector2(W - 112, 24), Vector2(88, 38), YEL if on else Color(1, 1, 1, 0.12), 19, Color(1, 1, 1, 0.25))
	DZUI.panel(sw, Vector2(54 if on else 4, 4), Vector2(30, 30), INKC if on else Color(0.85, 0.85, 0.85), 15, Color(0, 0, 0, 0))
	DZUI.hit(r, func():
		cb.call(not on)
		_fill())

# ---------------- linha de jogador ----------------
func _row_base(h: float) -> Panel:
	var W := _list.custom_minimum_size.x
	var r := Panel.new()
	r.custom_minimum_size = Vector2(W, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.025)
	sb.border_color = LINE
	sb.border_width_bottom = 1
	r.add_theme_stylebox_override("panel", sb)
	_list.add_child(r)
	return r

## btns: [[texto, ícone, estilo ("hot" amarelo, "dark", "red", "off" apagado), ação], ...] da direita para a esquerda
func _row(id: String, btns: Array, extra := "") -> void:
	var r := _row_base(96)
	var W := r.custom_minimum_size.x
	var st: int = soc.status(id)
	var c: Dictionary = soc.card(id)
	var dd: Dictionary = soc.dir.get(id, {})
	var col: Color = [GRAY, GREEN, YEL][st]
	# foto com moldura (cor da situação)
	var av := DZUI.panel(r, Vector2(18, 10), Vector2(76, 76), Color(0.1, 0.12, 0.15), 3, col if st != 0 else Color(1, 1, 1, 0.25))
	(av.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(2)
	var pic := TextureRect.new()
	pic.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(c.get("pic", dd.get("pic", 0))), 0, 7))
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = Vector2(3, 3)
	pic.size = Vector2(70, 70)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if st == 0:
		pic.modulate = Color(0.7, 0.7, 0.7)
	av.add_child(pic)
	# nome + patente
	var bw := 0.0
	for b in btns:
		bw += (158.0 if String(b[0]) != "" else 64.0) + 10.0
	var nw := W - 112 - bw - 20
	var nl := DZUI.label(r, _name(id), Vector2(112, 10), 30, Color.WHITE if st != 0 else Color(0.85, 0.85, 0.85), true)
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nl.size = Vector2(minf(nw, 300), 38)
	var lvl := int(c.get("lvl", dd.get("lvl", 0)))
	if lvl > 0:
		var tw := Game.font_title.get_string_size(nl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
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
			var rl := DZUI.label(r, RANKS.title(lvl), Vector2(nx, 17), 17, RANKS.color(lvl), false, true)
			rl.clip_text = true
			rl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rl.size = Vector2(112 + nw - nx, 24)
	# situação / último online
	DZUI.panel(r, Vector2(113, 61), Vector2(11, 11), col, 6, Color(0, 0, 0, 0))
	var sl := DZUI.label(r, soc.seen_text(id) + ("   ·   " + extra if extra != "" else ""), Vector2(132, 51), 18,
		col if st != 0 else Color(0.75, 0.77, 0.8))
	sl.clip_text = true
	sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sl.size = Vector2(nw - 20, 28)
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
			DZUI.hit(p, func():
				cb.call()
				_fill(), "confirmar" if String(b[2]) == "hot" else "toque")
		x -= 10.0

func _btn(parent: Control, pos: Vector2, size: Vector2, text: String, ic: String, style: String) -> Panel:
	var bg := Color(0, 0, 0, 0.5)
	var bd := Color(1, 1, 1, 0.25)
	var fg := Color.WHITE
	match style:
		"hot":
			bg = YEL
			bd = Color(1, 0.96, 0.78)
			fg = INKC
		"red":
			bg = Color(RED, 0.16)
			bd = RED
			fg = Color(1, 0.55, 0.5)
		"off":
			bg = Color(1, 1, 1, 0.04)
			bd = Color(1, 1, 1, 0.12)
			fg = Color(1, 1, 1, 0.42)
	var p := _slant(parent, pos, size, bg, bd, 1 if style != "hot" else 0)
	if text == "":
		DZUI.icon(p, ic, Vector2(size.x * 0.5 - 14, 12), 28, fg)
		return p
	DZUI.icon(p, ic, Vector2(16, 13), 26, fg)
	var l := DZUI.label(p, text, Vector2(46, 0), 23 if text.length() <= 9 else 19, fg, true)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = Vector2(size.x - 52, size.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, size.x - 60)
	return p

## painel inclinado (o jeito dos botões do jogo)
func _slant(parent: Control, pos: Vector2, size: Vector2, bg: Color, border: Color, bw: int) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	if bg == YEL:
		sb.border_width_bottom = 3
		sb.border_color = Color(0.75, 0.55, 0.05)
	sb.skew = Vector2(-SK, 0)
	p.add_theme_stylebox_override("panel", sb)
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

## pergunta antes de excluir/bloquear
func _confirm(txt: String, ok_txt: String, cb: Callable) -> void:
	if _dlg and is_instance_valid(_dlg):
		_dlg.queue_free()
	_dlg = ColorRect.new()
	(_dlg as ColorRect).color = Color(0, 0, 0, 0.6)
	_dlg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_dlg)
	var w := 560.0
	var box := DZUI.panel(_dlg, Vector2((_vs.x - w) * 0.5, _vs.y * 0.5 - 120), Vector2(w, 220), Color(0.04, 0.05, 0.065, 0.98), 4, Color(YEL, 0.7))
	(box.get_theme_stylebox("panel") as StyleBoxFlat).border_width_top = 3
	var l := DZUI.label(box, txt, Vector2(30, 24), 22, Color.WHITE, false, true)
	l.size = Vector2(w - 60, 90)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var no := _btn(box, Vector2(w * 0.5 - 200, 140), Vector2(180, 56), "CANCELAR", "close", "dark")
	DZUI.hit(no, func(): _dlg.queue_free(), "fechar")
	var ok := _btn(box, Vector2(w * 0.5 + 20, 140), Vector2(180, 56), ok_txt, "check", "hot")
	DZUI.hit(ok, func():
		cb.call()
		_dlg.queue_free()
		_fill(), "confirmar")

## aviso rápido embaixo
func _flash(txt: String) -> void:
	var p := DZUI.panel(root, Vector2(_vs.x * 0.5 - 220, _vs.y - 170), Vector2(440, 52), Color(0.03, 0.035, 0.045, 0.96), 4, YEL)
	var l := DZUI.label(p, txt, Vector2.ZERO, 20, Color.WHITE, false, true)
	l.size = p.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.12)
	tw.tween_callback(queue_free)
