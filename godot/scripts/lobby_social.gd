## Lobby — parte social: a equipe aparece no cenário (o personagem de cada um, com a roupa dele), com uma
## etiqueta embaixo de cada personagem (nome + nível) que abre o cartão do jogador: dados da conta, botão de
## adicionar amigo (se ainda não é), expulsar (só o dono) e sair da equipe. Caixa de mensagens (cartinha MENSAGENS):
## em cima as cartinhas da EQUIPE do jogo (mensagem, advertência, resposta do suporte, ajuste de moedas; presentes.gd),
## que abrem a carta inteira (presentes_screen.gd no modo "cartas"); depois os avisos do jogo e os convites com
## aceitar/recusar. Lista de amigos (online primeiro) para convidar, adicionar amigo pelo ID e aviso no canto quando
## chega convite.
extends Node

const Outfit := preload("res://scripts/outfit.gd")
const RANKS := preload("res://scripts/ranks.gd")
const PR := preload("res://scripts/presentes.gd")
## parceiros atrás de mim (eu sempre na frente, no meio): 1 à esquerda, 2 à direita, 3 mais atrás à direita
const SPOTS := [Vector3(-1.2, 0, -1.7), Vector3(1.4, 0, -1.7), Vector3(2.6, 0, -2.5)]
const YEL := Color("ffc933")
const GREEN := Color(0.3, 0.85, 0.4)
const RED := Color(0.9, 0.3, 0.27)

var lobby
var soc
var mates := {}          # id -> personagem 3D
var tags := {}           # id -> etiqueta (Control)
var layer: CanvasLayer
var card_layer: CanvasLayer
var toast: Control
var _mail_list: VBoxContainer
var _fr_list: VBoxContainer
var _sig := ""

func _exit_tree() -> void:
	if soc:
		soc.on_change = Callable()
		soc.on_toast = Callable()
		soc.go_cb = Callable()

func setup(l) -> void:
	lobby = l
	soc = load("res://scripts/social.gd").get_or_make()
	soc.on_change = func(): _refresh()
	soc.on_toast = func(e): _toast(e)
	soc.call_deferred("set_playing", false)
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_refresh.call_deferred()

## status da equipe, dos amigos e da caixa mudou
func _refresh() -> void:
	if not is_instance_valid(lobby):
		return
	_sync_mates()
	# o aviso some se o convite já foi respondido (pela caixa de mensagens)
	var te: Dictionary = toast.get_meta("e", {}) if toast and is_instance_valid(toast) else {}
	if toast and is_instance_valid(toast) and not (soc.inbox.has(te) or (String(te.get("k", "")) == "fr" and soc.has_request(String(te.get("from", ""))))):
		toast.queue_free()
		toast = null
	if lobby.has_method("social_changed"):
		lobby.social_changed()
	if _mail_list and is_instance_valid(_mail_list):
		_fill_mail()
	if _fr_list and is_instance_valid(_fr_list):
		_fill_friends()

# ---------------- equipe no cenário ----------------
func _sync_mates() -> void:
	var others: Array = soc.members().filter(func(x): return x != soc.me)
	for id in mates.keys():
		if not others.has(id):
			(mates[id] as Node).queue_free()
			mates.erase(id)
	for i in others.size():
		var id: String = others[i]
		if i >= SPOTS.size():
			break
		var c: Dictionary = soc.card(id)
		var kind := String(c.get("ch", "m"))
		if mates.has(id) and String((mates[id] as Node).get_meta("ch", "m")) != kind:
			(mates[id] as Node).queue_free()       # trocou de personagem: monta de novo
			mates.erase(id)
		if not mates.has(id):
			var ch: Node3D = DZChar.make(kind)
			lobby.add_child(ch)
			ch.position = SPOTS[i]
			ch.rotation.y = -0.22 * signf(SPOTS[i].x)
			var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
			if ap and ap.has_animation("IdleLobby"):
				ap.play("IdleLobby")
				ap.seek(randf() * 2.0, true)
			mates[id] = ch
			ch.set_meta("look", "")
		var chn: Node3D = mates[id]
		chn.position = SPOTS[i]
		var look := String(c.get("shirt", "")) + "|" + String(c.get("shoes", "")) + "|" + String(c.get("pants", "")) + "|" + String(c.get("ac", ""))
		if String(chn.get_meta("look")) != look:
			chn.set_meta("look", look)
			Outfit.apply(chn, String(c.get("shirt", "")))
			Outfit.apply_pants(chn, String(c.get("pants", "")))
			Outfit.apply_shoes(chn, String(c.get("shoes", "")))
			Outfit.apply_acc_code(chn, String(c.get("ac", "")))
	_sync_tags()

## placa embaixo dos pés de cada parceiro (a minha não aparece): foto do perfil, nome, situação na equipe
## e o + de adicionar amigo. Tocar na foto ou no nome abre a janelinha do perfil dele.
func _sync_tags() -> void:
	var ids: Array = soc.members().filter(func(x): return x != soc.me)
	for id in tags.keys():
		if not ids.has(id):
			(tags[id] as Node).queue_free()
			tags.erase(id)
	for id in ids:
		var c: Dictionary = soc.card(id)
		if not tags.has(id):
			tags[id] = _plate(String(id))
		var tg: Panel = tags[id]
		(tg.find_child("N", true, false) as Label).text = String(c.get("n", id))
		(tg.find_child("P", true, false) as TextureRect).texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(c.get("pic", 0)), 0, 7))
		var rdl := tg.find_child("R", true, false) as Label
		if id == soc.leader():
			rdl.text = Game.t("DONO  ·  %s") % RANKS.title(int(c.get("lvl", 1)))
			rdl.add_theme_color_override("font_color", YEL)
		elif soc.is_ready(id):
			rdl.text = Game.t("PRONTO  ·  %s") % RANKS.title(int(c.get("lvl", 1)))
			rdl.add_theme_color_override("font_color", GREEN)
		else:
			rdl.text = Game.t("AGUARDANDO  ·  %s") % RANKS.title(int(c.get("lvl", 1)))
			rdl.add_theme_color_override("font_color", Color(0.78, 0.8, 0.82))
		var sb2: StyleBoxFlat = tg.get_theme_stylebox("panel")
		sb2.border_color = YEL if id == soc.leader() else Color(1, 1, 1, 0.5)
		var add: Control = tg.find_child("A", true, false)
		var fr: bool = soc.is_friend(id)
		(add.find_child("I", true, false) as TextureRect).texture = load("res://assets/icons/%s.svg" % ("check" if fr or add.has_meta("sent") else "plus"))
		add.modulate = Color(1, 1, 1, 0.45) if fr or add.has_meta("sent") else Color.WHITE

func _plate(id: String) -> Panel:
	var p := Panel.new()
	p.size = Vector2(250, 60)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.055, 0.82)
	sb.border_color = Color(1, 1, 1, 0.5)
	sb.border_width_left = 4
	sb.border_width_bottom = 1
	sb.skew = Vector2(-0.12, 0)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 8
	p.add_theme_stylebox_override("panel", sb)
	layer.add_child(p)
	var fr := DZUI.panel(p, Vector2(8, 5), Vector2(50, 50), Color(0.12, 0.15, 0.19), 3, Color(1, 1, 1, 0.35))
	var pic := TextureRect.new()
	pic.name = "P"
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = Vector2(2, 2)
	pic.size = Vector2(46, 46)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.add_child(pic)
	var nl := DZUI.label(p, "", Vector2(68, 4), 22, Color.WHITE, true)
	nl.name = "N"
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nl.size = Vector2(124, 30)
	var rl := DZUI.label(p, "", Vector2(69, 34), 12, GREEN, false, true)
	rl.name = "R"
	rl.clip_text = true
	rl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rl.size = Vector2(134, 18)
	var hit := Control.new()
	hit.size = Vector2(194, 60)
	p.add_child(hit)
	DZUI.hit(hit, func(): open_card(id, p), "abrir")
	# + adicionar amigo
	var a := Panel.new()
	a.name = "A"
	a.position = Vector2(200, 11)
	a.size = Vector2(40, 38)
	var asb := StyleBoxFlat.new()
	asb.bg_color = Color(1, 1, 1, 0.08)
	asb.border_color = Color(1, 1, 1, 0.3)
	asb.set_border_width_all(1)
	asb.set_corner_radius_all(4)
	a.add_theme_stylebox_override("panel", asb)
	p.add_child(a)
	var ai := DZUI.icon(a, "plus", Vector2(9, 8), 22)
	ai.name = "I"
	DZUI.hit(a, func():
		if not soc.is_friend(id) and not a.has_meta("sent"):
			soc.add_friend(id)
			a.set_meta("sent", true)
			_sync_tags(), "confirmar")
	return p

func _process(_dt: float) -> void:
	var cam: Camera3D = lobby.get_viewport().get_camera_3d() if is_instance_valid(lobby) else null
	if cam == null:
		return
	for id in tags:
		var n: Node3D = lobby.ch if id == soc.me else mates.get(id)
		if n == null or not is_instance_valid(n):
			continue
		var sp: Vector2 = cam.unproject_position(n.global_position + Vector3(0, -0.02, 0.25))
		var tg: Control = tags[id]
		tg.position = sp - Vector2(tg.size.x * 0.5, 0)
		tg.visible = not cam.is_position_behind(n.global_position)

# ---------------- cartão do jogador ----------------
static func rank_name(pts: int) -> String:
	if pts < 100:
		return "Bronze"
	if pts < 300:
		return "Prata"
	if pts < 700:
		return "Ouro"
	if pts < 1500:
		return "Platina"
	if pts < 3000:
		return "Diamante"
	return "Mestre"

func open_card(id: String, near: Control = null) -> void:
	close_card()
	var c: Dictionary = soc.card(id)
	card_layer = CanvasLayer.new()
	card_layer.layer = 22
	add_child(card_layer)
	var dim := Control.new()                         # tocar fora fecha (sem escurecer a tela)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_layer.add_child(dim)
	DZUI.hit(dim, close_card, "fechar")
	var vp: Vector2 = lobby.get_viewport().get_visible_rect().size
	var w := 460.0
	var h := 400.0
	var at := Vector2((vp.x - w) * 0.5, (vp.y - h) * 0.5)
	if near and is_instance_valid(near):
		# em cima da placa do parceiro
		at = Vector2(clampf(near.position.x + near.size.x * 0.5 - w * 0.5, 12, vp.x - w - 12), clampf(near.position.y - h - 12, 70, vp.y - h - 12))
	var box := DZUI.panel(dim, at, Vector2(w, h), Color(0.05, 0.07, 0.09, 0.97), 6, Color(1, 0.79, 0.2, 0.7))
	var bsb: StyleBoxFlat = box.get_theme_stylebox("panel")
	bsb.border_width_top = 3
	bsb.shadow_color = Color(0, 0, 0, 0.55)
	bsb.shadow_size = 18
	box.scale = Vector2(0.92, 0.92)
	box.pivot_offset = Vector2(w * 0.5, h)
	box.create_tween().tween_property(box, "scale", Vector2.ONE, 0.12)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var av := DZUI.panel(box, Vector2(20, 20), Vector2(76, 76), Color(0.13, 0.17, 0.22), 8, YEL)
	var pic := TextureRect.new()                      # foto de perfil escolhida pelo jogador
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = Vector2(3, 3)
	pic.size = Vector2(70, 70)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(c.get("pic", 0)), 0, 7))
	av.add_child(pic)
	var rk := TextureRect.new()                    # patente
	rk.texture = RANKS.icon(int(c.get("lvl", 1)))
	rk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rk.position = Vector2(-14, 40)
	rk.size = Vector2(46, 46)
	rk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.add_child(rk)
	DZUI.label(box, String(c.get("n", id)), Vector2(112, 18), 28, Color.WHITE, true)
	DZUI.label(box, "ID " + id, Vector2(114, 58), 14, Color(0.7, 0.75, 0.8))
	var on: bool = id == soc.me or bool(soc.online.get(id, false))
	var st := DZUI.label(box, ("Dono da equipe  ·  " if id == soc.leader() and soc.in_team() else "") + ("Online" if on else "Offline"), Vector2(114, 78), 14, GREEN if on else Color(0.6, 0.6, 0.6))
	st.size = Vector2(320, 20)
	var bio := String(c.get("bio", ""))
	if bio != "":
		var bl := DZUI.label(box, "\"" + bio + "\"", Vector2(114, 96), 14, Color(1, 1, 1, 0.75))
		bl.clip_text = true
		bl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bl.size = Vector2(w - 134, 18)
	var x := DZUI.panel(box, Vector2(w - 54, 12), Vector2(42, 42), Color(1, 1, 1, 0.08), 21, Color(1, 1, 1, 0.2))
	DZUI.icon(x, "close", Vector2(11, 11), 20)
	DZUI.hit(x, close_card, "fechar")
	# números da conta
	var kills := int(c.get("kills", 0))
	var m := int(c.get("matches", 0))
	var wins := int(c.get("wins", 0))
	var deaths := maxi(1, m - wins)
	var stats := [["Patente", load("res://scripts/ranks.gd").title(int(c.get("lvl", 1)))], ["Partidas", str(m)], ["Vitórias", str(wins)],
		["Abates", str(kills)], ["Abates/Morte", "%.2f" % (float(kills) / float(deaths))], ["Taxa de vitória", "%d%%" % (int(100.0 * wins / m) if m > 0 else 0)]]
	for i in stats.size():
		var cell := DZUI.panel(box, Vector2(20 + (i % 3) * 142, 116 + (i / 3) * 86), Vector2(134, 76), Color(1, 1, 1, 0.06), 8, Color(1, 1, 1, 0.1))
		var v := DZUI.label(cell, stats[i][1], Vector2(10, 6 if i > 0 else 10), 26 if i > 0 else 21, Color.WHITE, true)
		v.clip_text = true
		v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.size = Vector2(118, 36)
		if i == 0:                                   # nome da patente: diminui a letra até caber
			var fs := 21
			while fs > 12 and Game.font_title.get_string_size(String(stats[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 116.0:
				fs -= 1
			v.add_theme_font_size_override("font_size", fs)
		DZUI.label(cell, stats[i][0], Vector2(11, 46), 13, Color(0.72, 0.76, 0.8))
	# botões (só ícones)
	var bx := 20.0
	if id != soc.me and not soc.is_friend(id):
		_cbtn(box, Vector2(bx, h - 82), "user_add", YEL, func():
			soc.add_friend(id)
			close_card(), "confirmar")
		bx += 76.0
	if soc.is_leader() and id != soc.me and soc.members().has(id):
		_cbtn(box, Vector2(bx, h - 82), "kick", RED, func():
			soc.kick(id)
			close_card(), "fechar")
		bx += 76.0
	if id == soc.me:
		# meu cartão: trocar a foto e copiar o ID
		_cbtn(box, Vector2(bx, h - 82), "swap", YEL, func():
			close_card()
			lobby._pick_pic(), "abrir")
		bx += 76.0
		_cbtn(box, Vector2(bx, h - 82), "copy", Color(1, 1, 1, 0.14), func(): DisplayServer.clipboard_set(id), "confirmar")
		bx += 76.0
	if id == soc.me and soc.in_team():
		_cbtn(box, Vector2(bx, h - 82), "back", RED, func():
			soc.leave_team()
			close_card(), "fechar")

func _cbtn(parent: Control, pos: Vector2, icon: String, col: Color, cb: Callable, som := "toque") -> void:
	var b := DZUI.panel(parent, pos, Vector2(62, 62), col, 31, Color(1, 1, 1, 0.4))
	DZUI.icon(b, icon, Vector2(13, 13), 36, Color("14110a") if col == YEL else Color.WHITE)
	DZUI.hit(b, cb, som)

func close_card() -> void:
	if card_layer and is_instance_valid(card_layer):
		card_layer.queue_free()
	card_layer = null

# ---------------- caixa de mensagens ----------------
func open_mail() -> void:
	var m := DZUI.modal(lobby, "MENSAGENS")
	_mail_list = m.list
	_fill_mail()

func _fill_mail() -> void:
	for c in _mail_list.get_children():
		c.queue_free()
	var cartas := PR.cartas_ordenadas()
	if soc.inbox.is_empty() and cartas.is_empty():
		DZUI.row(_mail_list, "Nenhuma mensagem", "")
		return
	for g in cartas:
		_carta_row(_mail_list, g)
	for e in soc.inbox:
		var ev: Dictionary = e
		if ev.k == "nt":                          # aviso do jogo: só dispensar
			_action_row(_mail_list, ev.from, String(ev.get("txt", "")), Callable(), func(): soc.dismiss(ev))
			continue
		var txt := String(ev.n) + " te convidou para a equipe"
		_action_row(_mail_list, ev.from, txt, func(): soc.accept(ev), func(): soc.refuse(ev))

## cartinha da equipe na lista: ícone do tipo na cor dele, título, primeira linha do texto, hora e NOVO até abrir;
## o toque abre a carta inteira
func _carta_row(list: Control, g: Dictionary) -> void:
	var id := String(g.get("id", ""))
	var lido := bool(g.get("lido", false))
	var col := PR.eq_cor(g)
	var W: float = list.custom_minimum_size.x
	var p := Panel.new()
	p.custom_minimum_size = Vector2(0, 70)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r, col.g, col.b, 0.13) if not lido else Color(1, 1, 1, 0.05)
	sb.set_corner_radius_all(8)
	sb.border_color = Color(col.r, col.g, col.b, 0.85) if not lido else Color(1, 1, 1, 0.12)
	sb.border_width_left = 4
	p.add_theme_stylebox_override("panel", sb)
	list.add_child(p)
	var av := DZUI.panel(p, Vector2(12, 11), Vector2(48, 48), Color(col.r * 0.22, col.g * 0.22, col.b * 0.22), 24, col)
	DZUI.icon(av, PR.eq_icone(g), Vector2(10, 10), 28, col.lightened(0.35))
	var dir := 110.0                                   # coluna da direita (hora e NOVO)
	var t1 := DZUI.label(p, PR.eq_titulo(g), Vector2(74, 8), 18, Color.WHITE if not lido else Color(0.82, 0.84, 0.87), false, true)
	t1.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	t1.clip_text = true
	t1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t1.size = Vector2(W - 74 - dir, 26)
	var t2 := DZUI.label(p, PR.eq_resumo(g), Vector2(74, 38), 15, col.lightened(0.3) if not lido else Color(0.62, 0.65, 0.7))
	t2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	t2.clip_text = true
	t2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t2.size = Vector2(W - 74 - dir, 22)
	var hl := DZUI.label(p, PR.quando_curto(int(g.get("quando", 0))), Vector2(W - dir, 9), 14, Color(0.66, 0.69, 0.74))
	hl.size = Vector2(dir - 14, 20)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if not lido:
		var nv := DZUI.panel(p, Vector2(W - 84, 36), Vector2(70, 24), RED, 12, Color(1, 0.6, 0.6, 0.8))
		var nl := DZUI.label(nv, "NOVO", Vector2.ZERO, 13, Color.WHITE, false, true)
		nl.size = nv.size
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(nl, 62)
	DZUI.hit(p, func(): abrir_carta(id), "abrir")

## a carta inteira da equipe (tela de PRESENTES no modo MENSAGENS, por cima da janela de mensagens)
func abrir_carta(id: String) -> void:
	if not is_instance_valid(lobby):
		return
	var ps: CanvasLayer = load("res://scripts/presentes_screen.gd").new()
	ps.modo = "cartas"
	ps.abrir = id
	ps.camada = 21
	ps.lobby = lobby
	ps.ao_fechar = func():
		if _mail_list and is_instance_valid(_mail_list):
			_fill_mail()
	lobby.add_child(ps)

## chegou cartinha da equipe (conta.gd correio_novo): a janela de mensagens aberta mostra na hora
func cartas_mudaram() -> void:
	if _mail_list and is_instance_valid(_mail_list):
		_fill_mail()

func _action_row(list: Control, id: String, txt: String, ok: Callable, no: Callable) -> void:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(0, 66)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.set_corner_radius_all(8)
	p.add_theme_stylebox_override("panel", sb)
	list.add_child(p)
	var av := DZUI.panel(p, Vector2(10, 9), Vector2(48, 48), Color(0.13, 0.17, 0.22), 24, YEL)
	DZUI.icon(av, "user", Vector2(9, 9), 30, Color(0.85, 0.9, 0.95))
	DZUI.hit(av, func(): open_card(id), "abrir")
	var l := DZUI.label(p, txt, Vector2(70, 20), 17, Color.WHITE)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = Vector2(420, 26)
	if ok.is_valid():
		var a := DZUI.panel(p, Vector2(0, 9), Vector2(48, 48), GREEN, 24, Color(1, 1, 1, 0.3))
		a.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		a.position = Vector2(-118, 9)
		DZUI.icon(a, "check", Vector2(10, 10), 28)
		DZUI.hit(a, ok, "confirmar")
	var r := DZUI.panel(p, Vector2(0, 9), Vector2(48, 48), RED, 24, Color(1, 1, 1, 0.3))
	r.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	r.position = Vector2(-62, 9)
	DZUI.icon(r, "close", Vector2(12, 12), 24)
	DZUI.hit(r, no, "fechar")

# ---------------- amigos ----------------
func open_friends() -> void:
	var m := DZUI.modal(lobby, "AMIGOS")
	var list: VBoxContainer = m.list
	# adicionar pelo ID
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	list.add_child(top)
	var me := Label.new()
	me.text = "Seu ID: " + soc.me
	me.add_theme_color_override("font_color", YEL)
	me.custom_minimum_size = Vector2(190, 0)
	top.add_child(me)
	var le := LineEdit.new()
	le.placeholder_text = "ID do amigo (DZ-...)"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.max_length = 12
	top.add_child(le)
	var add := Button.new()
	add.icon = load("res://assets/icons/user_add.svg")
	add.expand_icon = true
	add.custom_minimum_size = Vector2(52, 44)
	add.focus_mode = Control.FOCUS_NONE
	DZUI.com_som(add, "confirmar")
	add.pressed.connect(func():
		soc.add_friend(le.text)
		le.text = "")
	top.add_child(add)
	_fr_list = VBoxContainer.new()
	_fr_list.add_theme_constant_override("separation", 8)
	list.add_child(_fr_list)
	_fill_friends()

func _fill_friends() -> void:
	for c in _fr_list.get_children():
		c.queue_free()
	var ids: Array = soc.friends().keys()
	if ids.is_empty():
		DZUI.row(_fr_list, "Você ainda não tem amigos. Mande seu ID ou adicione pelo ID deles.", "")
		return
	# online primeiro, depois por nome
	ids.sort_custom(func(a, b):
		var oa: bool = soc.online.get(a, false)
		var ob: bool = soc.online.get(b, false)
		if oa != ob:
			return oa
		return String(soc.card(a).get("n", a)).naturalnocasecmp_to(String(soc.card(b).get("n", b))) < 0)
	for id in ids:
		var fid: String = id
		var c: Dictionary = soc.card(fid)
		var on: bool = soc.online.get(fid, false)
		var p := Panel.new()
		p.custom_minimum_size = Vector2(0, 62)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.07 if on else 0.03)
		sb.set_corner_radius_all(8)
		p.add_theme_stylebox_override("panel", sb)
		_fr_list.add_child(p)
		var av := DZUI.panel(p, Vector2(10, 7), Vector2(48, 48), Color(0.13, 0.17, 0.22), 24, YEL if on else Color(0.4, 0.4, 0.4))
		DZUI.icon(av, "user", Vector2(9, 9), 30, Color(0.85, 0.9, 0.95) if on else Color(0.5, 0.5, 0.5))
		DZUI.panel(av, Vector2(36, 36), Vector2(14, 14), GREEN if on else Color(0.45, 0.45, 0.45), 7, Color(0.06, 0.09, 0.12))
		var nl := DZUI.label(p, String(c.get("n", fid)), Vector2(70, 8), 18, Color.WHITE if on else Color(0.65, 0.65, 0.65), false, true)
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.size = Vector2(300, 24)
		DZUI.label(p, (RANKS.title(int(c.get("lvl", 1))) + "  ·  ") + ("Online" if on else "Offline"), Vector2(70, 34), 13, GREEN if on else Color(0.55, 0.55, 0.55))
		var hit := Control.new()
		hit.position = Vector2(0, 0)
		hit.size = Vector2(360, 62)
		p.add_child(hit)
		DZUI.hit(hit, func(): open_card(fid), "abrir")
		var in_my: bool = soc.members().has(fid)
		if on and soc.is_leader() and not in_my and soc.members().size() < soc.MAX_TEAM:
			var b := DZUI.panel(p, Vector2(0, 8), Vector2(46, 46), YEL, 23, Color(1, 1, 1, 0.3))
			b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			b.position = Vector2(-60, 8)
			DZUI.icon(b, "team", Vector2(8, 8), 30, Color("14110a"))
			DZUI.hit(b, func():
				soc.invite(fid)
				b.modulate.a = 0.35, "confirmar")
		elif in_my:
			var l2 := DZUI.label(p, "NA EQUIPE", Vector2(0, 20), 14, YEL, true)
			l2.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			l2.position = Vector2(-110, 20)

# ---------------- aviso de convite (canto de cima à direita) ----------------
func _toast(e: Dictionary) -> void:
	if toast and is_instance_valid(toast):
		toast.queue_free()
	var vp: Vector2 = lobby.get_viewport().get_visible_rect().size
	toast = DZUI.panel(_toast_parent(), Vector2(vp.x - 470, 74), Vector2(450, 76), Color(0.06, 0.09, 0.12, 0.96), 10, YEL)
	toast.set_meta("e", e)
	var av := DZUI.panel(toast, Vector2(10, 12), Vector2(52, 52), Color(0.13, 0.17, 0.22), 26, YEL)
	DZUI.icon(av, "team" if e.k == "ti" else "user_add", Vector2(10, 10), 32, Color(0.9, 0.92, 0.95))
	var l := DZUI.label(toast, String(e.n), Vector2(74, 10), 19, Color.WHITE, false, true)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = Vector2(250, 24)
	DZUI.label(toast, "convite para a equipe" if e.k == "ti" else "pedido de amizade", Vector2(74, 40), 14, Color(0.75, 0.8, 0.85))
	# aceitar/recusar redesenha a parte social (_refresh), que já tira o aviso e zera o toast: os botões fecham
	# este aviso pela referência dele e só se ainda existir. Chamar toast.queue_free() com o toast já zerado
	# fechava o jogo no celular (APK de lançamento não confere objeto nulo antes de chamar)
	var tt := toast
	var a := DZUI.panel(toast, Vector2(332, 14), Vector2(48, 48), GREEN, 24, Color(1, 1, 1, 0.3))
	DZUI.icon(a, "check", Vector2(10, 10), 28)
	DZUI.hit(a, func():
		soc.accept(e)
		_fecha_aviso(tt), "confirmar")
	var r := DZUI.panel(toast, Vector2(390, 14), Vector2(48, 48), RED, 24, Color(1, 1, 1, 0.3))
	DZUI.icon(r, "close", Vector2(12, 12), 24)
	DZUI.hit(r, func():
		soc.refuse(e)
		_fecha_aviso(tt), "fechar")
	var tw := toast.create_tween()
	toast.modulate.a = 0.0
	tw.tween_property(toast, "modulate:a", 1.0, 0.25)
	tw.tween_interval(12.0)
	tw.tween_property(toast, "modulate:a", 0.0, 0.5)
	tw.tween_callback(toast.queue_free)

## tira um aviso do canto (sem tipo: o aviso pode já ter sido apagado)
func _fecha_aviso(tt) -> void:
	if is_instance_valid(tt):
		tt.queue_free()
	if toast == tt:
		toast = null

func _toast_parent() -> Control:
	var c: Control = layer.get_node_or_null("T")
	if c == null:
		c = Control.new()
		c.name = "T"
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(c)
	return c
