## PERFIL DO JOGADOR (tela cheia, por cima do lobby) — abre tocando na sua foto, no canto de cima.
##  - esquerda: abas Perfil, Estatísticas, Histórico, Conquistas, Coleção e Configurações;
##  - meio: o seu personagem do lobby (a câmera desliza para ele ficar entre as abas e o painel; arrastar gira)
##    e a águia pousada do lado;
##  - direita: o conteúdo da aba. No Perfil: foto, nome (só ver), ID (copiar), clã, frase (editar), nível,
##    ranque do Battle Royale, ranque do Contra Squad, temporada, números principais, conquistas,
##    últimas partidas e Compartilhar Perfil (copia o seu nome e ID).
## O perfil dos outros jogadores é só a janela pequena (lobby_social.gd → open_card), com parte das informações.
extends CanvasLayer

const Outfit := preload("res://scripts/outfit.gd")
const EM := preload("res://scripts/emotes.gd")
const RANKS := preload("res://scripts/ranks.gd")
const RANKS_SCREEN := preload("res://scripts/ranks_screen.gd")
const YEL := Color("ffc933")
const INK := Color(0.035, 0.04, 0.05, 0.94)
const CARD := Color(0.06, 0.065, 0.075, 0.92)
const LINE := Color(1, 1, 1, 0.1)
const GREY := Color(0.68, 0.71, 0.75)
const LEFT_W := 236.0
const TABS := [["perfil", "Perfil", "user"], ["stats", "Estatísticas", "chart"], ["hist", "Histórico", "clock"],
	["conq", "Conquistas", "trophy"], ["colec", "Coleção", "hanger"], ["config", "Configurações", "gear"]]
const RTS := preload("res://scripts/rank_temporada.gd")
const LG := preload("res://scripts/lang.gd")
const CLA_EMB := preload("res://scripts/cla_emblema.gd")   # emblema do clã na linha do clã
## conquistas: [id, nome, descrição, ícone, campo do perfil, meta]
const ACH := [
	["sangue", "Primeiro Sangue", "Faça o primeiro abate", "skull", "kills", 1],
	["sobrev", "Sobrevivente", "Vença uma partida", "medal", "wins", 1],
	["cacador", "Caçador de Cabeças", "25 abates com tiro na cabeça", "aim", "hs", 25],
	["armas", "Mestre das Armas", "200 abates", "rifle", "kills", 200],
	["lenda", "Lenda da Ilha", "10 vitórias", "trophy", "wins", 10],
	["veterano", "Veterano", "Jogue 50 partidas", "target", "matches", 50],
	["top10", "Sempre no Fim", "Fique 20 vezes entre os 10 últimos", "star", "top10", 20],
	["massacre", "Massacre", "8 abates numa só partida", "fire", "best_kills", 8],
	["dano", "Destruidor", "Cause 25.000 de dano", "gun", "dmg_total", 25000],
	["andarilho", "Andarilho", "Percorra 50 km a pé", "run", "dist_total", 50000],
	["resist", "Resistente", "Sobreviva 10 horas somando as partidas", "clock", "time_total", 36000],
	["colec", "Colecionador", "Tenha 4 itens na coleção", "hanger", "_colec", 4],
]

var lobby
var root: Control
var body: Control
var tab := "perfil"
var _tabs := {}
var _vs := Vector2.ZERO
var _px := 0.0
var _rw := 0.0
var _cam_off := 0.0
var _closing := false
var _eagle: Node3D
var _toast: Control

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	_rw = clampf(_vs.x * 0.55, 640.0, 900.0)
	_px = _vs.x - _rw - 14.0
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_backdrop()
	_header()
	_build_tabs()
	body = Control.new()
	body.position = Vector2(_px, 78)
	body.size = Vector2(_rw, _vs.y - 78 - 12)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(body)
	if lobby:
		lobby.ui.visible = false
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = false
		if lobby.chat:
			lobby.chat.visible = false
		_slide_cam(true)
		_pet_show(load("res://scripts/pets.gd").equipada())     # a águia pousada só com ela equipada
		lobby.set("aguia_some", true)          # a do saguão (do outro lado) some enquanto o perfil está aberto
	show_tab("perfil")
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)

# ---------------- ranque ----------------
## patente do ranking da temporada pelos pontos (rank_temporada.gd: as patentes do jogo, Recruta I a Dead Lord V):
## {name, div ("I".."V"), col, i, lv, next (pontos da próxima; -1 na última)}
static func tier(pts: int) -> Dictionary:
	var lv := RTS.nivel(pts)
	return {"name": Game.t(String(RANKS.TIERS[RANKS.tier(lv)])), "div": String(RANKS.ROMAN[(lv - 1) % 5]), "col": RANKS.color(lv),
		"i": RANKS.tier(lv), "lv": lv, "next": RTS.pts_de(lv + 1) if lv < RTS.MAX else -1}

static func tier_text(pts: int) -> String:
	var t := tier(pts)
	return (String(t.name) + " " + String(t.div)).strip_edges()

## emblema do ranque (desenhado aqui): asas, escudo na cor da faixa e estrela; "season" faz o da temporada
static func emblem(parent: Control, pos: Vector2, s: float, col: Color, season := "") -> Control:
	var c := Control.new()
	c.position = pos
	c.size = Vector2(s, s)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	c.draw.connect(func():
		var cx := s * 0.5
		var cy := s * 0.52
		var metal := Color(0.82, 0.84, 0.88) if season == "" else Color(1.0, 0.82, 0.38)
		# asas: 4 penas de cada lado
		for side in [-1.0, 1.0]:
			for i in 4:
				var f := float(i)
				var b0 := Vector2(cx + side * s * 0.2, cy - s * 0.14 + f * s * 0.075)
				var tip := Vector2(cx + side * (s * 0.5 - f * s * 0.055), cy - s * 0.3 + f * s * 0.13)
				var b1 := Vector2(cx + side * s * 0.2, cy - s * 0.06 + f * s * 0.075)
				var mid := (b0 + tip) * 0.5 + Vector2(0, -s * 0.03)
				var shade := metal.darkened(0.12 * f)
				c.draw_colored_polygon(PackedVector2Array([b0, mid, tip, b1]), shade)
				c.draw_polyline(PackedVector2Array([b0, mid, tip, b1]), Color(0, 0, 0, 0.45), 1.0, true)
		# escudo
		var sh := PackedVector2Array()
		for p in [Vector2(0, -0.38), Vector2(0.27, -0.25), Vector2(0.25, 0.1), Vector2(0, 0.36), Vector2(-0.25, 0.1), Vector2(-0.27, -0.25)]:
			sh.append(Vector2(cx, cy) + p * s)
		c.draw_colored_polygon(sh, metal)
		c.draw_polyline(sh + PackedVector2Array([sh[0]]), Color(0, 0, 0, 0.55), 1.5, true)
		var inn := PackedVector2Array()
		var cols := PackedColorArray()
		for p in sh:
			inn.append(Vector2(cx, cy) + (p - Vector2(cx, cy)) * 0.78)
			cols.append(col.lightened(0.3) if p.y < cy else col.darkened(0.5))
		c.draw_polygon(inn, cols)
		c.draw_polyline(inn + PackedVector2Array([inn[0]]), col.lightened(0.5), 1.2, true)
		if season != "":
			var f: Font = Game.font_title
			var fs := int(s * 0.3)
			var w := f.get_string_size(season, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			c.draw_string_outline(f, Vector2(cx - w * 0.5, cy + fs * 0.36), season, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.7))
			c.draw_string(f, Vector2(cx - w * 0.5, cy + fs * 0.36), season, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		else:
			# estrela
			var st := PackedVector2Array()
			for k in 10:
				var r := s * (0.14 if k % 2 == 0 else 0.06)
				var a := -PI * 0.5 + k * PI / 5.0
				st.append(Vector2(cx, cy - s * 0.01) + Vector2(cos(a), sin(a)) * r)
			c.draw_colored_polygon(st, Color(1, 1, 1, 0.95))
			c.draw_polyline(st + PackedVector2Array([st[0]]), Color(0, 0, 0, 0.35), 1.0, true))
	return c

## medalha de conquista: octógono com o ícone (dourado quando conquistada)
static func medal(parent: Control, pos: Vector2, s: float, ic: String, done: bool) -> Control:
	var c := Control.new()
	c.position = pos
	c.size = Vector2(s, s)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	var rim := Color(1.0, 0.78, 0.25) if done else Color(0.42, 0.44, 0.48)
	c.draw.connect(func():
		var o := Vector2(s, s) * 0.5
		var oc := PackedVector2Array()
		var ic2 := PackedVector2Array()
		for k in 8:
			var a := PI / 8.0 + k * PI / 4.0
			oc.append(o + Vector2(cos(a), sin(a)) * s * 0.5)
			ic2.append(o + Vector2(cos(a), sin(a)) * s * 0.41)
		c.draw_colored_polygon(oc, rim.darkened(0.25))
		c.draw_polyline(oc + PackedVector2Array([oc[0]]), rim.lightened(0.3), 1.5, true)
		c.draw_polygon(ic2, PackedColorArray([Color(0.16, 0.14, 0.1), Color(0.16, 0.14, 0.1), Color(0.07, 0.07, 0.08),
			Color(0.05, 0.05, 0.06), Color(0.05, 0.05, 0.06), Color(0.07, 0.07, 0.08), Color(0.16, 0.14, 0.1), Color(0.18, 0.16, 0.12)]))
		c.draw_polyline(ic2 + PackedVector2Array([ic2[0]]), rim, 1.5, true))
	var t := DZUI.icon(c, ic, Vector2(s * 0.25, s * 0.25), s * 0.5, rim.lightened(0.25) if done else Color(1, 1, 1, 0.35))
	if not done:
		var lk := DZUI.icon(c, "lock", Vector2(s * 0.62, s * 0.62), s * 0.3, Color(1, 1, 1, 0.8))
		lk.name = "L"
	t.name = "I"
	return c

# ---------------- fundo, topo e abas ----------------
func _backdrop() -> void:
	for side in 2:
		var tr := TextureRect.new()
		var gt := GradientTexture2D.new()
		var g := Gradient.new()
		g.set_color(0, Color(0.02, 0.02, 0.03, 0.9))
		g.set_color(1, Color(0.02, 0.02, 0.03, 0.0))
		gt.gradient = g
		gt.fill_from = Vector2(0, 0) if side == 0 else Vector2(1, 0)
		gt.fill_to = Vector2(1, 0) if side == 0 else Vector2(0, 0)
		tr.texture = gt
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var w := LEFT_W + 160.0 if side == 0 else _rw + 200.0
		tr.size = Vector2(w, _vs.y)
		tr.position = Vector2(0 if side == 0 else _vs.x - w, 0)
		root.add_child(tr)
	# arrastar no meio gira o personagem (o toque passa para o lobby)
	var bar := Polygon2D.new()
	bar.polygon = PackedVector2Array([Vector2(0, _vs.y - 5), Vector2(_vs.x * 0.28, _vs.y - 5), Vector2(_vs.x * 0.28 + 5, _vs.y), Vector2(0, _vs.y)])
	bar.color = YEL
	root.add_child(bar)

func _header() -> void:
	var top := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.045, 0.9)
	sb.border_color = Color(1, 1, 1, 0.08)
	sb.border_width_bottom = 1
	top.add_theme_stylebox_override("panel", sb)
	top.position = Vector2.ZERO
	top.size = Vector2(_vs.x, 66)
	root.add_child(top)
	var back := DZUI.panel(top, Vector2(14, 9), Vector2(64, 48), Color(1, 1, 1, 0.06), 4, Color(1, 1, 1, 0.14))
	DZUI.icon(back, "back", Vector2(16, 8), 32)
	DZUI.hit(back, close, "fechar")
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.15)
	sep.position = Vector2(92, 14)
	sep.size = Vector2(2, 38)
	top.add_child(sep)
	DZUI.label(top, "PERFIL DO JOGADOR", Vector2(110, 9), 36, Color.WHITE, true)
	# dinheiro (direita)
	var cp := DZUI.panel(top, Vector2(_vs.x - 200, 13), Vector2(180, 40), Color(0, 0, 0, 0.35), 20, Color(1, 1, 1, 0.12))
	var cash := TextureRect.new()
	cash.texture = load("res://assets/ui/dinheiro.png")
	cash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cash.position = Vector2(4, 1)
	cash.size = Vector2(38, 38)
	cp.add_child(cash)
	DZUI.label(cp, str(int(Game.profile.coins)), Vector2(48, 7), 19, Color.WHITE, false, true)

func _build_tabs() -> void:
	for i in TABS.size():
		var t: Array = TABS[i]
		var b := Panel.new()
		b.position = Vector2(14, 84 + i * 66)
		b.size = Vector2(LEFT_W - 10, 58)
		root.add_child(b)
		var ic := DZUI.icon(b, t[2], Vector2(18, 13), 32)
		ic.name = "I"
		var l := DZUI.label(b, t[1], Vector2(66, 9), 26, Color.WHITE, true)
		l.name = "L"
		var id: String = t[0]
		DZUI.hit(b, func(): show_tab(id), "aba")
		_tabs[id] = b

func _paint_tabs() -> void:
	for id in _tabs:
		var b: Panel = _tabs[id]
		var on: bool = id == tab
		var sb := StyleBoxFlat.new()
		sb.skew = Vector2(0.12, 0)
		sb.set_corner_radius_all(3)
		if on:
			sb.bg_color = YEL
			sb.border_color = Color(1, 0.95, 0.72)
			sb.set_border_width_all(2)
			sb.shadow_color = Color(1, 0.75, 0.1, 0.35)
			sb.shadow_size = 10
		else:
			sb.bg_color = Color(0.05, 0.055, 0.065, 0.82)
			sb.border_color = Color(1, 1, 1, 0.1)
			sb.set_border_width_all(1)
		b.add_theme_stylebox_override("panel", sb)
		var dk := Color("15110a")
		(b.get_node("I") as TextureRect).modulate = dk if on else Color(1, 1, 1, 0.85)
		(b.get_node("L") as Label).add_theme_color_override("font_color", dk if on else Color(1, 1, 1, 0.85))

func show_tab(id: String) -> void:
	if id == "config":
		# configurações em tela cheia por cima (a aba aberta continua a mesma)
		add_child(load("res://scripts/settings_screen.gd").new())
		return
	tab = id
	_paint_tabs()
	for c in body.get_children():
		c.queue_free()
	match id:
		"perfil": _perfil()
		"stats": _stats()
		"hist": _hist()
		"conq": _conq()
		"colec": _colec()

# ---------------- peças ----------------
func _card(parent: Control, pos: Vector2, size: Vector2, col := CARD) -> Panel:
	var p := DZUI.panel(parent, pos, size, col, 4, Color(1, 1, 1, 0.09))
	return p

func _center(parent: Control, text: String, y: float, w: float, fs: int, col: Color, title := false, bold := false) -> Label:
	var l := DZUI.label(parent, text, Vector2(0, y), fs, col, title, bold)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = Vector2(w, fs + 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _section(parent: Control, pos: Vector2, text: String) -> Label:
	var bar := ColorRect.new()
	bar.color = YEL
	bar.position = pos + Vector2(0, 4)
	bar.size = Vector2(5, 26)
	parent.add_child(bar)
	return DZUI.label(parent, text, pos + Vector2(14, -2), 26, Color.WHITE, true)

func _icon_btn(parent: Control, pos: Vector2, ic: String, sz: float, cb: Callable) -> void:
	var h := Control.new()
	h.position = pos - Vector2(6, 6)
	h.size = Vector2(sz + 12, sz + 12)
	parent.add_child(h)
	DZUI.icon(h, ic, Vector2(6, 6), sz, Color(1, 1, 1, 0.75))
	DZUI.hit(h, cb, "confirmar")

func _say(text: String) -> void:
	if _toast and is_instance_valid(_toast):
		_toast.queue_free()
	_toast = DZUI.panel(root, Vector2(_px + _rw * 0.5 - 130, _vs.y - 120), Vector2(260, 46), Color(0.03, 0.04, 0.05, 0.95), 6, YEL)
	var l := _center(_toast, text, 9, 260, 19, Color.WHITE, false, true)
	l.size.y = 28
	var tw := _toast.create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.3)
	tw.tween_callback(_toast.queue_free)

static func ach_value(key: String) -> int:
	if key == "_colec":
		return Outfit.owned().size() + EM.owned().size() + 1
	return int(Game.profile.get(key, 0))

func _ach_done() -> int:
	var n := 0
	for a in ACH:
		if ach_value(String(a[4])) >= int(a[5]):
			n += 1
	return n

## temporada atual (a mesma do Passe e do Ranking) e os dias e horas até ela acabar
static func season() -> Dictionary:
	var left := RTS.falta()
	return {"n": RTS.temporada(), "d": left / 86400, "h": (left % 86400) / 3600}

# ---------------- aba Perfil ----------------
func _perfil() -> void:
	var P: Dictionary = Game.profile
	var W := _rw
	# cabeçalho: foto, nome, ID, clã, frase, nível
	var hd := _card(body, Vector2(0, 0), Vector2(W, 140), Color(0.05, 0.055, 0.065, 0.95))
	hd.clip_contents = true
	var deco := Control.new()                      # faixas amarelas na diagonal (marca do jogo)
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd.add_child(deco)
	deco.draw.connect(func():
		var x0 := W - 330.0
		for k in 7:
			var x := x0 + k * 52.0
			var a := 0.75 if k % 3 == 0 else 0.16
			deco.draw_colored_polygon(PackedVector2Array([Vector2(x + 60, 0), Vector2(x + 84, 0), Vector2(x + 24, 140), Vector2(x, 140)]), Color(YEL.r, YEL.g, YEL.b, a)))
	var av := DZUI.panel(hd, Vector2(14, 10), Vector2(120, 120), Color(0.12, 0.15, 0.19), 4, YEL)
	(av.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(3)
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = Vector2(4, 4)
	pic.size = Vector2(112, 112)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(P.get("pic", 0)), 0, 7))
	av.add_child(pic)
	var rk := TextureRect.new()                    # patente no canto da foto
	rk.texture = RANKS.icon(int(P.level))
	rk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rk.position = Vector2(-18, 60)
	rk.size = Vector2(70, 70)
	rk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.add_child(rk)
	DZUI.hit(av, func():
		if lobby:
			lobby._pick_pic(), "abrir")
	DZUI.label(hd, String(P.name), Vector2(154, 4), 36, Color.WHITE, true)   # o nome da conta não muda (só ver)
	var idl := DZUI.label(hd, "ID: " + String(P.id), Vector2(156, 50), 19, GREY, false, true)
	_icon_btn(hd, Vector2(166 + idl.get_minimum_size().x, 52), "copy", 20, func():
		DisplayServer.clipboard_set(String(P.id))
		_say("ID copiado"))
	# clã (scripts/cla.gd): emblema + nome + [TAG], tocar abre a tela do clã; sem clã fica o aviso
	var kc: Node = get_tree().root.get_node_or_null("Cla")
	if kc and kc.tem_cla():
		var cd: Dictionary = kc.cla
		var emb: Control = CLA_EMB.novo(int(cd.get("emb", 0)), int(cd.get("cor", 0)), 26.0)
		emb.position = Vector2(154, 78)
		emb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hd.add_child(emb)
		var cn := DZUI.label(hd, "", Vector2(186, 78), 18, YEL, false, true)
		cn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		cn.text = String(cd.get("nome", "")) + "  [" + String(cd.get("tag", "")) + "]"
		var cb := Control.new()
		cb.position = Vector2(150, 74)
		cb.size = Vector2(cn.get_minimum_size().x + 44, 34)
		hd.add_child(cb)
		DZUI.hit(cb, func():
			if lobby and lobby.has_method("_cla"):
				lobby._cla(), "abrir")
	else:
		DZUI.icon(hd, "team", Vector2(156, 80), 22, GREY)
		DZUI.label(hd, "Sem clã", Vector2(186, 78), 18, GREY)
	var bio := DZUI.panel(hd, Vector2(154, 104), Vector2(minf(400, W - 520), 30), Color(0, 0, 0, 0.35), 3, Color(1, 1, 1, 0.08))
	var bt := String(P.get("bio", ""))
	var bl := DZUI.label(bio, bt if bt != "" else "Sem frase", Vector2(10, 3), 17, Color.WHITE if bt != "" else Color(1, 1, 1, 0.4))
	bl.clip_text = true   # antes do size (senão o texto traduzido maior estica o Label)
	bl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bl.size = Vector2(bio.size.x - 44, 24)
	if bt == "":
		DZUI.cabe(bl, bio.size.x - 44, 0.75)   # aviso traduzido maior: letra menor antes de cortar
	DZUI.icon(bio, "edit", Vector2(bio.size.x - 28, 5), 20, Color(1, 1, 1, 0.6))
	DZUI.hit(bio, _edit_bio, "abrir")
	# nível e amigos (direita, por cima das faixas)
	# patente da conta: tocar abre a lista das 50 patentes
	var nb := DZUI.panel(hd, Vector2(W - 250, 12), Vector2(234, 58), Color(0.03, 0.035, 0.045, 0.88), 4, Color(1, 1, 1, 0.12))
	var plv := int(P.level)
	var pr := RANKS.progress(P)
	var ri := TextureRect.new()
	ri.texture = RANKS.icon(plv)
	ri.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ri.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ri.position = Vector2(2, 2)
	ri.size = Vector2(54, 54)
	ri.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nb.add_child(ri)
	var rn := DZUI.label(nb, RANKS.title(plv).to_upper(), Vector2(60, 2), 20, RANKS.color(plv), true)
	rn.clip_text = true
	rn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rn.size = Vector2(166, 28)
	var xl := DZUI.label(nb, "MÁXIMA" if plv >= RANKS.MAX else Game.t("%d/%d XP") % [int(pr[0]), int(pr[1])], Vector2(60, 28), 13, GREY, false, true)
	xl.size = Vector2(164, 16)   # 2 px mais baixo: letras de outras línguas (russo) descem mais que a do título
	xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var xb := DZUI.panel(nb, Vector2(60, 44), Vector2(164, 7), Color(1, 1, 1, 0.14), 4, Color(0, 0, 0, 0))
	DZUI.panel(xb, Vector2.ZERO, Vector2(164.0 * float(pr[2]), 7), RANKS.color(plv), 4, Color(0, 0, 0, 0))
	DZUI.hit(nb, func(): add_child(RANKS_SCREEN.new()), "abrir")
	var fb := DZUI.panel(hd, Vector2(W - 250, 78), Vector2(234, 42), Color(0.03, 0.035, 0.045, 0.88), 4, Color(1, 1, 1, 0.12))
	var nf := 0
	var soc: Node = get_tree().root.get_node_or_null("Social")
	if soc:
		nf = soc.friends().size()
	DZUI.icon(fb, "friends", Vector2(10, 7), 28, YEL)
	DZUI.label(fb, str(nf), Vector2(44, 7), 20, Color.WHITE, false, true)
	DZUI.icon(fb, "thumb", Vector2(120, 6), 28, YEL)
	DZUI.label(fb, str(int(P.get("likes", 0))), Vector2(154, 7), 20, Color.WHITE, false, true)
	# ranques e temporada
	var y := 148.0
	var cw := (W - 16) / 3.0
	var pts := RTS.pontos()
	var cs := int(P.get("rank_cs", 0))
	var ss := season()
	var cards := [["RANQUE BR", tier(pts), Game.t("Pts. %d") % pts, ""], ["RANQUE CONTRA SQUAD", tier(cs), Game.t("Pts. %d") % cs, ""],
		["TEMPORADA ATUAL", {"name": Game.t("Temporada %d") % int(ss.n), "div": "", "col": YEL}, Game.t("Termina em: %dd %dh") % [int(ss.d), int(ss.h)], Game.t("S%d") % int(ss.n)]]
	for i in 3:
		var a: Array = cards[i]
		var c := _card(body, Vector2(i * (cw + 8), y), Vector2(cw, 168))
		_center(c, a[0], 2, cw, 21, Color.WHITE, true)
		var t: Dictionary = a[1]
		var tex: Texture2D = RANKS.icon(int(t.lv)) if t.has("lv") else null
		if tex:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.position = Vector2(cw * 0.5 - 42, 30)
			tr.size = Vector2(84, 84)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.add_child(tr)
		else:
			emblem(c, Vector2(cw * 0.5 - 42, 30), 84, t.col, a[3])
		_center(c, (String(t.name) + " " + String(t.div)).strip_edges(), 108, cw, 22, Color.WHITE, true)
		_center(c, a[2], 142, cw, 15, YEL, false, true)
	# números principais
	y += 176.0
	var st := _card(body, Vector2(0, y), Vector2(W, 92))
	var m := int(P.matches)
	var k := int(P.kills)
	var deaths := maxi(1, m - int(P.wins))
	var nums := [["trophy", "Partidas", str(m)], ["medal", "Vitórias", str(int(P.wins))], ["target", "Abates", str(k)],
		["chart", "K/D", "%.2f" % (float(k) / deaths)], ["skull", "Headshots", "%.1f%%" % (100.0 * int(P.get("hs", 0)) / k if k > 0 else 0.0)]]
	var nw := W / 5.0
	for i in nums.size():
		var cell := Control.new()
		cell.position = Vector2(i * nw, 0)
		cell.size = Vector2(nw, 92)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st.add_child(cell)
		DZUI.icon(cell, nums[i][0], Vector2(nw * 0.5 - 14, 6), 28, YEL)
		_center(cell, nums[i][1], 36, nw, 16, GREY, false, true)
		_center(cell, nums[i][2], 52, nw, 28, Color.WHITE, true)
		if i > 0:
			var ln := ColorRect.new()
			ln.color = LINE
			ln.position = Vector2(0, 16)
			ln.size = Vector2(1, 60)
			cell.add_child(ln)
	# conquistas (as 5 primeiras: conquistadas primeiro)
	y += 100.0
	var cq := _card(body, Vector2(0, y), Vector2(W, 126))
	var tq := _section(cq, Vector2(12, 8), "Conquistas")
	# o número vai logo depois do título e "Ver todas" encosta na direita (textos de tamanhos diferentes em cada língua)
	var ad := DZUI.label(cq, "%d/%d" % [_ach_done(), ACH.size()], Vector2(maxf(176.0, tq.position.x + DZUI.largura(tq) + 14.0), 10), 18, YEL, false, true)
	ad.size = Vector2(80, 24)
	var more := Control.new()
	cq.add_child(more)
	var vt := DZUI.label(more, "Ver todas", Vector2(0, 7), 17, GREY, false, true)
	var vw := minf(DZUI.largura(vt), 200.0)
	DZUI.cabe(vt, vw)
	DZUI.icon(more, "next", Vector2(vw + 4, 9), 20, GREY)
	more.position = Vector2(W - vw - 34, 2)
	more.size = Vector2(vw + 28, 38)
	DZUI.hit(more, func(): show_tab("conq"), "aba")
	var L := ACH.duplicate()
	L.sort_custom(func(a, b): return int(ach_value(a[4]) >= int(a[5])) > int(ach_value(b[4]) >= int(b[5])))
	var aw := W / 5.0
	for i in 5:
		var a: Array = L[i]
		var done := ach_value(String(a[4])) >= int(a[5])
		medal(cq, Vector2(i * aw + aw * 0.5 - 28, 38), 56, a[3], done)
		# nome da conquista: letra menor se não couber (os nomes traduzidos se encostavam)
		var an := _center(cq, a[1], 97, aw - 8, 15, Color.WHITE if done else GREY, false, true)
		an.position.x = i * aw + 4
		DZUI.cabe(an, aw - 8, 0.75)
	# últimas partidas + compartilhar
	y += 134.0
	var H: Array = P.get("history", []) if P.get("history", []) is Array else []
	var rx := 0.0
	# um texto só em duas linhas (traduzido junto: a ordem das palavras muda em cada língua)
	DZUI.cabe(DZUI.label(body, "Últimas\npartidas", Vector2(0, y + 2), 15, GREY, false, true), 78)
	rx = 82.0
	if H.is_empty():
		DZUI.cabe(DZUI.label(body, "Nenhuma ainda", Vector2(rx, y + 10), 18, Color(1, 1, 1, 0.4)), W - 260 - rx)
	# só as partidas que cabem antes do botão de compartilhar (a 3ª ficava escondida embaixo dele)
	for i in mini(mini(3, H.size()), maxi(1, int((W - 258.0 - rx - 132.0) / 140.0) + 1)):
		var e: Dictionary = H[i]
		var win := bool(e.get("win", false))
		var ch := _card(body, Vector2(rx, y), Vector2(132, 44), Color(0.06, 0.065, 0.075, 0.92))
		var bar := ColorRect.new()
		bar.color = YEL if win else Color(1, 1, 1, 0.3)
		bar.size = Vector2(4, 44)
		ch.add_child(bar)
		DZUI.label(ch, ("#%d" % int(e.place)) if int(e.place) > 0 else "#\u2014", Vector2(12, 3), 26, YEL if win else Color.WHITE, true)
		DZUI.icon(ch, "skull", Vector2(74, 12), 18, GREY)
		DZUI.label(ch, str(int(e.kills)), Vector2(96, 9), 18, Color.WHITE, false, true)
		DZUI.hit(ch, func(): show_tab("hist"), "aba")
		rx += 140.0
	var sh := Panel.new()
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = YEL
	ssb.skew = Vector2(0.15, 0)
	ssb.set_corner_radius_all(3)
	ssb.border_color = Color(1, 0.95, 0.72)
	ssb.border_width_top = 2
	sh.add_theme_stylebox_override("panel", ssb)
	sh.position = Vector2(W - 250, y)
	sh.size = Vector2(240, 48)
	body.add_child(sh)
	DZUI.icon(sh, "send", Vector2(18, 10), 28, Color("15110a"))
	DZUI.cabe(DZUI.label(sh, "Compartilhar Perfil", Vector2(56, 8), 22, Color("15110a"), true), 174)
	DZUI.hit(sh, func():
		DisplayServer.clipboard_set(Game.t("Deadzone — %s (ID %s) · %s · Ranking da temporada: %s") % [String(P.name), String(P.id),
			RANKS.title(int(P.level)), tier_text(pts)])
		_say("Perfil copiado"), "abrir")

## janela pequena com um campo de texto (frase do perfil)
func _ask(title: String, cur: String, maxlen: int, done: Callable) -> void:
	var dim := Control.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var cr := ColorRect.new()
	cr.color = Color(0, 0, 0, 0.5)
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(cr)
	var w := 480.0
	var box := DZUI.panel(dim, Vector2((_vs.x - w) * 0.5, 90), Vector2(w, 136), Color(0.05, 0.06, 0.075, 0.98), 6, YEL)
	(box.get_theme_stylebox("panel") as StyleBoxFlat).border_width_top = 3
	DZUI.label(box, title, Vector2(20, 10), 28, Color.WHITE, true)
	var x := DZUI.panel(box, Vector2(w - 54, 10), Vector2(40, 40), Color(1, 1, 1, 0.08), 20, Color(1, 1, 1, 0.2))
	DZUI.icon(x, "close", Vector2(10, 10), 20)
	DZUI.hit(x, dim.queue_free, "fechar")
	var ed := LineEdit.new()
	ed.text = cur
	ed.max_length = maxlen
	ed.position = Vector2(20, 66)
	ed.size = Vector2(w - 110, 48)
	ed.add_theme_font_size_override("font_size", 22)
	box.add_child(ed)
	var ok := DZUI.panel(box, Vector2(w - 78, 66), Vector2(58, 48), YEL, 4, Color(1, 1, 1, 0.3))
	DZUI.icon(ok, "check", Vector2(15, 10), 28, Color("15110a"))
	var go := func():
		var t := ed.text.strip_edges()
		if done.call(t):
			DisplayServer.virtual_keyboard_hide()
			dim.queue_free()
	DZUI.hit(ok, go, "confirmar")
	ed.text_submitted.connect(func(_t): go.call())
	ed.grab_focus.call_deferred()

func _edit_bio() -> void:
	_ask("FRASE DO PERFIL", String(Game.profile.get("bio", "")), 40, func(t: String) -> bool:
		Game.profile["bio"] = t
		_saved()
		return true)

func _saved() -> void:
	Game.save()
	var soc: Node = get_tree().root.get_node_or_null("Social")
	if soc:
		soc.publish_card()
	if lobby:
		lobby._refresh()
	show_tab(tab)

# ---------------- aba Estatísticas ----------------
func _stats() -> void:
	var P: Dictionary = Game.profile
	var W := _rw
	_section(body, Vector2(0, 4), "ESTATÍSTICAS")
	DZUI.label(body, "Todas as partidas", Vector2(220, 10), 17, GREY, false, true)
	var m := int(P.matches)
	var w := int(P.wins)
	var k := int(P.kills)
	var deaths := maxi(0, m - w)
	var tt := int(P.get("time_total", 0))
	var dist := float(P.get("dist_total", 0))
	var dmg := int(P.get("dmg_total", 0))
	var L := [
		["trophy", "Partidas", str(m)], ["medal", "Vitórias", str(w)], ["star", "Taxa de vitória", "%d%%" % (int(100.0 * w / m) if m > 0 else 0)],
		["chart", "Top 10", str(int(P.get("top10", 0)))], ["target", "Abates", str(k)], ["skull", "Mortes", str(deaths)],
		["aim", "K/D", "%.2f" % (float(k) / maxi(1, deaths))], ["skull", "Headshots", "%.1f%%" % (100.0 * int(P.get("hs", 0)) / k if k > 0 else 0.0)],
		["fire", "Recorde de abates", str(int(P.get("best_kills", 0)))], ["gun", "Dano total", _num(dmg)],
		["gun", "Dano por partida", str(dmg / m if m > 0 else 0)], ["target", "Abates por partida", "%.1f" % (float(k) / m if m > 0 else 0.0)],
		["clock", "Tempo sobrevivido", "%dh %02dm" % [tt / 3600, (tt % 3600) / 60]], ["run", "Distância a pé", "%.1f km" % (dist / 1000.0)],
		["pass", "Pontos de ranque", str(RTS.pontos())], ["user", "Patente", RANKS.title(int(P.level))],
	]
	var cols := 4
	var cw := (W - (cols - 1) * 8) / cols
	var ch := minf(112.0, (body.size.y - 50 - 3 * 8) / 4.0)
	for i in L.size():
		var a: Array = L[i]
		var c := _card(body, Vector2((i % cols) * (cw + 8), 46 + (i / cols) * (ch + 8)), Vector2(cw, ch))
		DZUI.icon(c, a[0], Vector2(14, 14), 26, YEL)
		var v := DZUI.label(c, a[2], Vector2(14, ch * 0.38), 32, Color.WHITE, true)
		v.clip_text = true
		v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.size = Vector2(cw - 20, 40)
		var l := DZUI.label(c, a[1], Vector2(50, 15), 15, GREY, false, true)
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size = Vector2(cw - 58, 22)

func _short(n: int) -> String:
	return ("%d mil" % (n / 1000)) if n >= 10000 else str(n)

func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = Game.milhar() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

# ---------------- aba Histórico ----------------
func _hist() -> void:
	var W := _rw
	_section(body, Vector2(0, 4), "HISTÓRICO")
	DZUI.label(body, "Últimas 20 partidas", Vector2(190, 10), 17, GREY, false, true)
	var H: Array = Game.profile.get("history", []) if Game.profile.get("history", []) is Array else []
	if H.is_empty():
		var e := _card(body, Vector2(0, 50), Vector2(W, 160))
		DZUI.icon(e, "clock", Vector2(W * 0.5 - 28, 28), 56, Color(1, 1, 1, 0.3))
		_center(e, "Nenhuma partida ainda", 100, W, 20, Color(1, 1, 1, 0.5), false, true)
		return
	var sc := ScrollContainer.new()
	sc.position = Vector2(0, 46)
	sc.size = Vector2(W, body.size.y - 46)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(W - 10, 0)
	list.add_theme_constant_override("separation", 8)
	sc.add_child(list)
	var now := int(Time.get_unix_time_from_system())
	for e in H:
		var win := bool(e.get("win", false))
		var r := Panel.new()
		r.custom_minimum_size = Vector2(W - 10, 76)
		var sb := StyleBoxFlat.new()
		sb.bg_color = CARD if not win else Color(0.16, 0.13, 0.04, 0.92)
		sb.border_color = YEL if win else Color(1, 1, 1, 0.25)
		sb.border_width_left = 5
		sb.set_corner_radius_all(4)
		r.add_theme_stylebox_override("panel", sb)
		list.add_child(r)
		var pl := DZUI.label(r, ("#%d" % int(e.place)) if int(e.place) > 0 else "#\u2014", Vector2(20, 8), 44, YEL if win else Color.WHITE, true)
		var tl := DZUI.label(r, "/%d" % int(e.get("total", 0)), Vector2(24 + pl.get_minimum_size().x, 38), 15, GREY, false, true)
		# "#100/100" não pode encostar no texto ao lado (x = 130): a colocação diminui até caber, na mesma linha de base
		var pfs := 44
		while pfs > 30 and 24.0 + DZUI.largura(pl, pfs) + DZUI.largura(tl) > 124.0:
			pfs -= 2
		if pfs < 44:
			var pf: Font = pl.get_theme_font("font")
			pl.add_theme_font_size_override("font_size", pfs)
			if pf:
				pl.position.y = 8.0 + pf.get_ascent(44) - pf.get_ascent(pfs)
			tl.position.x = 24.0 + DZUI.largura(pl, pfs)
		var md: String = String(Game.TAB_N.get(String(e.get("tab", "br")), "Battle Royale")) + " · " + String(Game.TEAM_N.get(String(e.get("team", "")), ""))
		var ab := bool(e.get("ab", false))          # saiu da Ranqueada no meio (abandono)
		var t1 := DZUI.label(r, ("VITÓRIA  ·  " if win else (Game.t("ABANDONO") + "  ·  " if ab else "")) + md, Vector2(130, 10), 20,
			YEL if win else (Color(1.0, 0.36, 0.32) if ab else Color.WHITE), true)
		t1.clip_text = true
		t1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t1.size = Vector2(W * 0.4, 28)
		var t2 := DZUI.label(r, String(e.get("map", "")), Vector2(131, 42), 15, GREY, false, true)
		t2.clip_text = true
		t2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t2.size = Vector2(W * 0.4, 22)
		if bool(e.get("rk", false)):
			# Ranqueada: os pontos da temporada que a partida deu ou tirou, ao lado do mapa
			var rp := int(e.get("rp", 0))
			var mw := minf(DZUI.largura(t2, t2.get_theme_font_size("font_size")) if t2.text != "" else 0.0, W * 0.4 - 130.0)
			t2.size.x = maxf(mw, 1.0)
			var pt := DZUI.label(r, "", Vector2(131.0 + mw + (14.0 if mw > 1.0 else 0.0), 41), 16,
				Color(0.3, 0.85, 0.42) if rp > 0 else (Color(1.0, 0.36, 0.32) if rp < 0 else GREY), false, true)
			pt.text = Game.t("%s PONTOS") % (("+%d" % rp) if rp > 0 else str(rp))
		var tm := int(e.get("time", 0))
		var chips := [["skull", str(int(e.kills))], ["gun", str(int(e.get("dmg", 0)))], ["clock", ("%d:%02d" % [tm / 60, tm % 60]) if tm > 0 or not ab else "\u2014"]]
		var x := W * 0.52 + 10
		for c in chips:
			DZUI.icon(r, c[0], Vector2(x, 25), 24, YEL)
			DZUI.label(r, c[1], Vector2(x + 32, 23), 22, Color.WHITE, true)
			x += 104.0
		var ago := now - int(e.get("t", now))
		var when := "agora"
		if ago >= 86400:
			when = Game.t("há %d d") % (ago / 86400)
		elif ago >= 3600:
			when = Game.t("há %d h") % (ago / 3600)
		elif ago >= 60:
			when = Game.t("há %d min") % (ago / 60)
		var wl := DZUI.label(r, when, Vector2(W - 120, 27), 16, GREY, false, true)
		wl.size = Vector2(100, 22)
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

# ---------------- aba Conquistas ----------------
func _conq() -> void:
	var W := _rw
	_section(body, Vector2(0, 4), "CONQUISTAS")
	var n := _ach_done()
	DZUI.label(body, Game.t("%d de %d conquistadas") % [n, ACH.size()], Vector2(210, 10), 17, GREY, false, true)
	var pb := DZUI.panel(body, Vector2(W - 230, 16), Vector2(230, 10), Color(1, 1, 1, 0.12), 5, Color(0, 0, 0, 0))
	DZUI.panel(pb, Vector2.ZERO, Vector2(230.0 * n / ACH.size(), 10), YEL, 5, Color(0, 0, 0, 0))
	var sc := ScrollContainer.new()
	sc.position = Vector2(0, 46)
	sc.size = Vector2(W, body.size.y - 46)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	sc.add_child(g)
	var cw := (W - 18) / 2.0
	for a in ACH:
		var v := ach_value(String(a[4]))
		var goal := int(a[5])
		var done := v >= goal
		var r := Panel.new()
		r.custom_minimum_size = Vector2(cw, 96)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.15, 0.12, 0.04, 0.92) if done else CARD
		sb.border_color = Color(1, 0.79, 0.2, 0.6) if done else Color(1, 1, 1, 0.09)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		r.add_theme_stylebox_override("panel", sb)
		g.add_child(r)
		medal(r, Vector2(12, 12), 72, a[3], done)
		var nl := DZUI.label(r, a[1], Vector2(98, 8), 23, YEL if done else Color.WHITE, true)
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.size = Vector2(cw - 110, 30)
		var dl := DZUI.label(r, a[2], Vector2(99, 40), 15, GREY)
		dl.clip_text = true
		dl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		dl.size = Vector2(cw - 110, 22)
		var bw := cw - 210
		var bb := DZUI.panel(r, Vector2(99, 72), Vector2(bw, 8), Color(1, 1, 1, 0.12), 4, Color(0, 0, 0, 0))
		DZUI.panel(bb, Vector2.ZERO, Vector2(bw * clampf(float(v) / goal, 0, 1), 8), YEL if done else Color(1, 1, 1, 0.6), 4, Color(0, 0, 0, 0))
		var pl := DZUI.label(r, "%s/%s" % [_short(mini(v, goal)), _short(goal)], Vector2(99 + bw + 8, 63), 15, YEL if done else GREY, false, true)
		pl.size = Vector2(98, 22)

# ---------------- aba Coleção ----------------
func _colec() -> void:
	var W := _rw
	_section(body, Vector2(0, 4), "COLEÇÃO")
	var items := []
	for id in Outfit.owned(""):      # só as roupas do personagem escolhido (a conquista Colecionador conta todas)
		var it: Dictionary = Outfit.info(String(id))
		var grp: String = {"set": "Conjuntos", "shirt": "Camisas", "pants": "Calças", "shoes": "Calçados", "oculos": "Óculos", "mascara": "Máscaras", "bag": "Mochilas"}.get(Outfit.slot_of(String(id)), "Roupas")
		items.append([grp, it.name, String(it.get("rar", "comum")), "res://assets/outfit/%s_icone.png" % id])
	for id in EM.owned():
		items.append(["Gestos", EM.LIST[id].name, String(EM.LIST[id].get("rar", "comum")), EM.LIST[id].icon])
	var PTS = load("res://scripts/pets.gd")
	for pid in PTS.AGUIAS:                # as águias da conta (a comum e a de fogo)
		if PTS.tem(String(pid)):
			items.append(["Pet", String(PTS.NOME[pid]), "lendario", String(PTS.ICONE[pid])])
	DZUI.label(body, Game.t("%d itens") % items.size(), Vector2(170, 10), 17, GREY, false, true)
	# contagem por categoria
	var cats := [["Camisas", "shirt"], ["Calçados", "shoe"], ["Gestos", "gesture"], ["Pet", "paw"]]
	var kw := (W - 3 * 8) / 4.0
	for i in cats.size():
		var n := items.filter(func(e): return e[0] == cats[i][0]).size()
		var c := _card(body, Vector2(i * (kw + 8), 46), Vector2(kw, 62))
		DZUI.icon(c, cats[i][1], Vector2(14, 15), 32, YEL)
		DZUI.label(c, cats[i][0], Vector2(58, 8), 16, GREY, false, true)
		DZUI.label(c, str(n), Vector2(58, 26), 26, Color.WHITE, true)
	var RAR := {"lendario": Color(1.0, 0.6, 0.12), "epico": Color(0.66, 0.32, 1.0), "raro": Color(0.22, 0.58, 1.0), "comum": Color(0.6, 0.65, 0.68)}
	var RN := {"lendario": "LENDÁRIO", "epico": "ÉPICO", "raro": "RARO", "comum": "COMUM"}
	var order := ["lendario", "epico", "raro", "comum"]
	items.sort_custom(func(a, b): return order.find(a[2]) < order.find(b[2]))
	# os itens numa lista que rola com o dedo (arrastar.gd); os contadores de cima ficam parados.
	# Antes ficavam soltos no painel: o que passava da altura da tela não aparecia e não rolava
	var cols := 5
	var lw := W - 10                                    # a barrinha da lista fica do lado, sem cobrir a última coluna
	var cw := (lw - (cols - 1) * 8) / cols
	var sc := ScrollContainer.new()
	sc.position = Vector2(0, 120)
	sc.size = Vector2(W, body.size.y - 120)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var lista := Control.new()
	lista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var linhas := ceili(items.size() / float(cols))
	lista.custom_minimum_size = Vector2(lw, linhas * (cw * 1.2 + 8))
	sc.add_child(lista)
	for i in items.size():
		var e: Array = items[i]
		var col: Color = RAR.get(e[2], RAR.comum)
		var c := Panel.new()
		c.position = Vector2((i % cols) * (cw + 8), (i / cols) * (cw * 1.2 + 8))
		c.size = Vector2(cw, cw * 1.2)
		var sb := StyleBoxFlat.new()
		sb.bg_color = col.darkened(0.72)
		sb.border_color = col
		sb.border_width_bottom = 4
		sb.set_corner_radius_all(4)
		c.add_theme_stylebox_override("panel", sb)
		c.clip_contents = true
		lista.add_child(c)
		var gl := TextureRect.new()                     # brilho da raridade atrás do item
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.45)
		gt.fill_to = Vector2(1.0, 0.45)
		var g := Gradient.new()
		g.set_color(0, Color(col.r, col.g, col.b, 0.55))
		g.set_color(1, Color(col.r, col.g, col.b, 0.0))
		gt.gradient = g
		gl.texture = gt
		gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gl.size = c.size
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(gl)
		var tr := TextureRect.new()
		tr.texture = load(e[3]) if ResourceLoader.exists(e[3]) else null
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.position = Vector2(10, 22)
		tr.size = Vector2(cw - 20, cw * 0.72)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(tr)
		DZUI.label(c, RN.get(e[2], ""), Vector2(8, 4), 12, col.lightened(0.3), false, true)
		var nl := _center(c, e[1], cw * 1.2 - 34, cw - 8, 14, Color.WHITE, false, true)
		nl.position.x = 4
		DZUI.hit(c, func():
			# abre o inventário direto na seção do item (wardrobe.gd: ids das seções)
			var catk := {"Conjuntos": "conj", "Camisas": "cima", "Calças": "calca", "Calçados": "pe", "Óculos": "oculos",
				"Máscaras": "masc", "Mochilas": "mochila", "Gestos": "gest", "Pet": "pet"}
			var lb = lobby
			var cat := String(catk.get(e[0], "roupas"))
			close()
			if lb:
				lb.get_tree().create_timer(0.38).timeout.connect(func(): lb._inventory(cat)), "abrir")

# ---------------- câmera, águia e fechar ----------------
func _slide_cam(open: bool) -> void:
	var cam: Camera3D = lobby.get_viewport().get_camera_3d()
	if cam == null:
		return
	var target := (LEFT_W + _px) * 0.5
	var d := cam.global_position.distance_to(lobby.ch.global_position + Vector3(0, 0.9, 0))
	var ppm := (_vs.y * 0.5) / (d * tan(deg_to_rad(cam.fov * 0.5)))
	_cam_off = (_vs.x * 0.5 - target) / ppm
	# preso à câmera (a tela do perfil some antes do fim ao fechar: presa a ela a câmera ficava torta no saguão)
	cam.create_tween().tween_property(cam, "h_offset", _cam_off if open else 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _pet_show(on: bool) -> void:
	if not on:
		if _eagle and is_instance_valid(_eagle):
			_eagle.queue_free()
		_eagle = null
		return
	_eagle = load("res://scripts/eagle.gd").new()
	_eagle.set("skin", load("res://scripts/pets.gd").skin())    # a equipada: a comum ou a de fogo
	lobby.add_child(_eagle)
	# pousada parada no chão do lado do personagem, olhando em volta e fazendo os gestos (eagle.gd vitrine)
	var E = _eagle
	E.vitrine(Vector3(-0.62, 0.0, 0.3), -2.4, 0.8)   # do lado esquerdo (o painel fica à direita), sem encostar na borda

## (saiu da tela por outro caminho: a águia do saguão volta)
func _exit_tree() -> void:
	if lobby and is_instance_valid(lobby):
		lobby.set("aguia_some", false)

func close() -> void:
	if _closing:
		return
	_closing = true
	_pet_show(false)
	if lobby:
		lobby.set("aguia_some", false)
		_slide_cam(false)
		lobby.ui.visible = true
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = true
		if lobby.chat:
			lobby.chat.visible = true
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)
