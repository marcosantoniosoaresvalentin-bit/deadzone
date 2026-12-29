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
const TEMA = preload("res://scripts/ui_tema.gd")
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
var _ins := Vector4.ZERO             # área segura (entalhe da câmera): esq, cima, dir, baixo
static var _caixas := {}             # caixas do visual novo feitas aqui (uma por chave, compartilhadas)

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	_rw = clampf(_vs.x * 0.55, 640.0, 900.0)
	_px = _vs.x - _rw - 14.0
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = TEMA.tema()
	add_child(root)
	_ins = TEMA.recuos_seguros(root)
	_px = _vs.x - _rw - 14.0 - _ins.z
	_backdrop()
	_header()
	_build_tabs()
	body = Control.new()
	body.position = Vector2(_px, TEMA.ALT_CABECALHO + 16.0)
	body.size = Vector2(_rw, _vs.y - body.position.y - 18)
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
	TEMA.entrar(self)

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
	# escurece os lados (abas e painel) e deixa o personagem no meio
	for side in 2:
		var tr := TextureRect.new()
		var gt := GradientTexture2D.new()
		var g := Gradient.new()
		g.set_color(0, Color(TEMA.GRAFITE, 0.92))
		g.set_color(1, Color(TEMA.GRAFITE, 0.0))
		gt.gradient = g
		gt.fill_from = Vector2(0, 0) if side == 0 else Vector2(1, 0)
		gt.fill_to = Vector2(1, 0) if side == 0 else Vector2(0, 0)
		tr.texture = gt
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var w := _ins.x + LEFT_W + 170.0 if side == 0 else _rw + 220.0 + _ins.z
		tr.size = Vector2(w, _vs.y)
		tr.position = Vector2(0 if side == 0 else _vs.x - w, 0)
		root.add_child(tr)
	# arrastar no meio gira o personagem (o toque passa para o lobby); embaixo, o chão escurece um pouco
	var bot := TextureRect.new()
	var gb := GradientTexture2D.new()
	var g2 := Gradient.new()
	g2.set_color(0, Color(TEMA.GRAFITE, 0.0))
	g2.set_color(1, Color(TEMA.GRAFITE, 0.55))
	gb.gradient = g2
	gb.fill_from = Vector2(0, 0)
	gb.fill_to = Vector2(0, 1)
	bot.texture = gb
	bot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot.position = Vector2(0, _vs.y - 150)
	bot.size = Vector2(_vs.x, 150)
	root.add_child(bot)
	# o conteúdo das abas fica num painel colado na borda direita (o das abas, espelhado): o cenário não aparece
	# atrás dos textos e o personagem fica emoldurado no meio
	var top := TEMA.ALT_CABECALHO + 10.0
	var pd := Panel.new()
	pd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pd.position = Vector2(_px - 14.0, top)
	pd.size = Vector2(_vs.x - _px + 14.0, _vs.y - top - 12.0)
	pd.add_theme_stylebox_override("panel", TEMA.caixa_painel_lateral(SIDE_RIGHT))
	root.add_child(pd)

func _header() -> void:
	# o cabeçalho único do visual novo: voltar à esquerda e o título; o dinheiro à direita (só mostra)
	var cab := TEMA.cabecalho(root, "PERFIL DO JOGADOR", close)
	TEMA.caber(cab.titulo, maxf(240.0, _vs.x - 520.0))
	TEMA.chip_moeda(cab.direita, load("res://assets/ui/dinheiro.png"), str(int(Game.profile.coins)), Callable(), 180.0)

func _build_tabs() -> void:
	# coluna das abas: painel colado na borda esquerda; Configurações abre outra tela por cima (não é aba):
	# fica separada, embaixo, com cara de botão
	var top := TEMA.ALT_CABECALHO + 10.0
	var lat := Panel.new()
	lat.position = Vector2(0, top)
	lat.size = Vector2(_ins.x + LEFT_W + 4.0, _vs.y - top - 12.0)
	lat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lat.add_theme_stylebox_override("panel", TEMA.caixa_painel_lateral(SIDE_LEFT))
	root.add_child(lat)
	var x0 := _ins.x + 12.0
	var w := LEFT_W - 20.0
	var y := top + 14.0
	for i in TABS.size():
		var t: Array = TABS[i]
		var id: String = t[0]
		var cfg := id == "config"
		var b := Panel.new()
		b.size = Vector2(w, 52.0 if cfg else 58.0)
		if cfg:
			b.position = Vector2(x0, top + lat.size.y - 14.0 - b.size.y)
			var ln := ColorRect.new()
			ln.color = Color(TEMA.METAL, 0.25)
			ln.position = Vector2(x0 + 6, b.position.y - 12)
			ln.size = Vector2(w - 12, 1)
			ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(ln)
		else:
			b.position = Vector2(x0, y)
			y += 66.0
		root.add_child(b)
		var ic := DZUI.icon(b, t[2], Vector2(16, roundf(b.size.y * 0.5 - 14)), 28)
		ic.name = "I"
		var l := TEMA.rotulo(b, "", "aba", TEMA.TEXTO_2)
		l.name = "L"
		l.add_theme_font_size_override("font_size", 20 if cfg else 22)
		l.position = Vector2(56, 0)
		l.size = Vector2(w - 64, b.size.y)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.text = t[1]
		DZUI.cabe(l, w - 64, 0.72)
		var h := DZUI.hit(b, func(): show_tab(id), "aba")
		if cfg:
			TEMA.estados_hit(h, b, TEMA.caixa_botao("secundario", "normal"), TEMA.caixa_botao("secundario", "pressed"))
		else:
			h.button_down.connect(func(): b.add_theme_stylebox_override("panel", TEMA.caixa_aba("pressionada", true)))
			h.button_up.connect(func(): _pinta_aba(id))
			TEMA.animar_toque(h, b)
		_tabs[id] = b

func _paint_tabs() -> void:
	for id in _tabs:
		_pinta_aba(String(id))

## aba marcada: verde militar com a faixa clara; as outras grafite. Configurações fica com cara de botão
func _pinta_aba(id: String) -> void:
	var b: Panel = _tabs.get(id)
	if b == null:
		return
	if id == "config":
		(b.get_node("I") as TextureRect).modulate = TEMA.TEXTO_2
		(b.get_node("L") as Label).add_theme_color_override("font_color", TEMA.TEXTO)
		return
	var on: bool = id == tab
	b.add_theme_stylebox_override("panel", TEMA.caixa_aba("selecionada" if on else "normal", true))
	(b.get_node("I") as TextureRect).modulate = TEMA.VERDE_CLARO.lightened(0.2) if on else TEMA.TEXTO_2
	(b.get_node("L") as Label).add_theme_color_override("font_color", TEMA.TEXTO if on else TEMA.TEXTO_2)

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
	# as peças da aba entram em cascata (rápido)
	var novos: Array = body.get_children().filter(func(c): return not c.is_queued_for_deletion())
	TEMA.entrar_lista(novos, 0.03, Vector2(0, 8), 0.2)

# ---------------- peças ----------------
## card do visual novo (chumbo chanfrado, opaco: o cenário não aparece atrás dos números); col fica pela assinatura
func _card(parent: Control, pos: Vector2, size: Vector2, col := CARD) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	p.add_theme_stylebox_override("panel", TEMA.caixa_painel("normal", {"sombra": 6.0, "riscos": 0}))
	parent.add_child(p)
	return p

## caixa feita uma vez por chave e compartilhada (não mudar a caixa devolvida)
static func _cx(chave: String, op: Dictionary) -> StyleBox:
	if not _caixas.has(chave):
		_caixas[chave] = TEMA.caixa(op)
	return _caixas[chave]

## caixa de chip apertado (o mesmo chip com a borda verde acesa)
static func _chip_apertado() -> StyleBox:
	return TEMA.caixa_chip({"cor_borda": Color(TEMA.VERDE_CLARO, 0.8), "brilho_cor": Color(TEMA.VERDE_CLARO, 0.14), "brilho_alt": 0.6})

func _center(parent: Control, text: String, y: float, w: float, fs: int, col: Color, title := false, bold := false) -> Label:
	var l := TEMA.rotulo(parent, "", "titulo_secao" if title else ("corpo_forte" if bold else "corpo"), col)
	l.add_theme_font_size_override("font_size", fs)
	l.position = Vector2(0, y)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = Vector2(w, fs + 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.text = text
	return l

## título de seção do jogo: marcador verde e o título (Anton reta)
func _section(parent: Control, pos: Vector2, text: String) -> Label:
	var mk := Panel.new()
	mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mk.position = pos + Vector2(0, 7)
	mk.size = Vector2(4, 20)
	mk.add_theme_stylebox_override("panel", _cx("marcador", {"cor_topo": TEMA.VERDE_CLARO, "cor_base": TEMA.OLIVA, "borda": 0.0, "filete": 0.0}))
	parent.add_child(mk)
	var l := TEMA.rotulo(parent, "", "titulo_secao", TEMA.TEXTO)
	l.position = pos + Vector2(14, -1)
	l.text = text
	return l

## texto ao lado de um título de seção (depois dele, na mesma linha)
func _sub(parent: Control, tq: Label, text: String, col := TEMA.TEXTO_2) -> Label:
	var l := TEMA.rotulo(parent, "", "corpo_medio", col)
	l.add_theme_font_size_override("font_size", 17)
	l.position = Vector2(tq.position.x + DZUI.largura(tq) + 16.0, tq.position.y + 8.0)
	l.text = text
	return l

func _icon_btn(parent: Control, pos: Vector2, ic: String, sz: float, cb: Callable) -> void:
	var h := Control.new()
	h.position = pos - Vector2(14, 14)
	h.size = Vector2(sz + 28, sz + 28)          # toque de 48 px (o ícone continua pequeno)
	parent.add_child(h)
	var i := DZUI.icon(h, ic, Vector2(14, 14), sz, TEMA.VERDE_CLARO)
	TEMA.animar_toque(DZUI.hit(h, cb, "confirmar"), i)

func _say(text: String) -> void:
	if _toast and is_instance_valid(_toast):
		_toast.queue_free()
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", TEMA.caixa_painel("elevado", {"faixa_lado": SIDE_LEFT, "faixa": 3.0,
		"cor_faixa": TEMA.VERDE_CLARO, "cor_borda": Color(TEMA.VERDE_CLARO, 0.5), "riscos": 0}))
	var l := TEMA.rotulo(p, "", "corpo_forte", TEMA.TEXTO)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = text
	var w := clampf(DZUI.largura(l) + 64.0, 260.0, _rw)
	p.size = Vector2(w, 52)
	p.position = Vector2(roundf(_px + _rw * 0.5 - w * 0.5), _vs.y - 124)
	l.size = p.size
	root.add_child(p)
	_toast = p
	TEMA.entrar(p, Vector2(0, 10))
	var tw := p.create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)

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
	# sobra de altura (telas mais altas): os espaços entre os blocos crescem um pouco
	var gap := 8.0 + clampf((body.size.y - 612.0) / 4.0, 0.0, 18.0)
	# placa de identidade: foto, nome, ID e clã, frase; à direita a patente e os amigos/curtidas
	var HP := 160.0
	var hd := _card(body, Vector2(0, 0), Vector2(W, HP))
	hd.add_theme_stylebox_override("panel", TEMA.caixa_painel("destaque", {"hachura": 7.0, "cor_hachura": Color(TEMA.METAL, 0.05),
		"hachura_area": Rect2(0.6, 0.0, 0.4, 1.0), "sombra": 8.0}))
	var av := Panel.new()
	av.position = Vector2(20, 18)
	av.size = Vector2(124, 124)
	av.add_theme_stylebox_override("panel", _cx("foto", {"cor_topo": TEMA.CHUMBO_2, "cor_base": TEMA.GRAFITE, "borda": 2.0,
		"cor_borda": Color(TEMA.VERDE_CLARO, 0.85), "cor_borda_base": Color(TEMA.OLIVA, 0.6), "filete": 0.0,
		"chanfros": [12, 0, 12, 0], "cantoneira": 12.0, "cantoneira_larg": 2.0, "cantoneira_dist": 4.0,
		"cor_cantoneira": Color(TEMA.METAL_CLARO, 0.45), "cantoneiras": 15}))
	hd.add_child(av)
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = Vector2(5, 5)
	pic.size = Vector2(114, 114)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(P.get("pic", 0)), 0, 7))
	av.add_child(pic)
	var rk := TextureRect.new()                    # patente no canto da foto
	rk.texture = RANKS.icon(int(P.level))
	rk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rk.position = Vector2(-16, 64)
	rk.size = Vector2(64, 64)
	rk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.add_child(rk)
	# lápis no canto: a foto troca no toque
	var pe := Panel.new()
	pe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pe.position = Vector2(94, 94)
	pe.size = Vector2(28, 28)
	pe.add_theme_stylebox_override("panel", _cx("lapis", {"cor_topo": TEMA.CHUMBO_3, "cor_base": TEMA.CHUMBO, "borda": 1.0,
		"cor_borda": Color(TEMA.METAL_CLARO, 0.5), "filete": 0.0, "chanfros": [6, 0, 6, 0]}))
	av.add_child(pe)
	DZUI.icon(pe, "edit", Vector2(5, 5), 18, TEMA.TEXTO)
	var hav := DZUI.hit(av, func():
		if lobby:
			lobby._pick_pic(), "abrir")
	TEMA.animar_toque(hav, av)
	var tx := 162.0
	var rcw := 220.0
	var tw := W - tx - rcw - 26.0                  # coluna do nome (antes da patente)
	var nm := TEMA.rotulo(hd, "", "titulo_tela", TEMA.TEXTO)   # o nome da conta não muda (só ver)
	nm.add_theme_font_size_override("font_size", 36)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nm.position = Vector2(tx, 6)
	nm.size = Vector2(tw, 48)
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.text = String(P.name)
	DZUI.cabe(nm, tw, 0.7)
	# ID (toque copia) e o clã ao lado
	var idc := Panel.new()
	idc.position = Vector2(tx, 58)
	hd.add_child(idc)
	var il := TEMA.rotulo(idc, "", "corpo_medio", TEMA.TEXTO_2)
	il.add_theme_font_size_override("font_size", 16)
	il.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	il.text = "ID: " + String(P.id)
	var iw := DZUI.largura(il)
	il.position = Vector2(14, 0)
	il.size = Vector2(iw + 2, 44)
	DZUI.icon(idc, "copy", Vector2(24 + iw, 11), 22, TEMA.VERDE_CLARO)
	idc.size = Vector2(iw + 60, 44)
	var hid := DZUI.hit(idc, func():
		DisplayServer.clipboard_set(String(P.id))
		_say("ID copiado"), "confirmar")
	TEMA.estados_hit(hid, idc, TEMA.caixa_chip(), _chip_apertado())
	# clã (scripts/cla.gd): emblema + nome + [TAG], tocar abre a tela do clã; sem clã fica o aviso
	var cx0 := tx + idc.size.x + 8.0
	var cwd := maxf(110.0, tx + tw - cx0)
	var kc: Node = get_tree().root.get_node_or_null("Cla")
	if kc and kc.tem_cla():
		var cd: Dictionary = kc.cla
		var cc := Panel.new()
		cc.position = Vector2(cx0, 58)
		cc.size = Vector2(cwd, 44)
		hd.add_child(cc)
		var emb: Control = CLA_EMB.novo(int(cd.get("emb", 0)), int(cd.get("cor", 0)), 26.0)
		emb.position = Vector2(10, 9)
		emb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cc.add_child(emb)
		var cn := TEMA.rotulo(cc, "", "corpo_forte", TEMA.VERDE_CLARO)
		cn.add_theme_font_size_override("font_size", 16)
		cn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		cn.clip_text = true
		cn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cn.position = Vector2(44, 0)
		cn.size = Vector2(cwd - 54, 44)
		cn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cn.text = String(cd.get("nome", "")) + "  [" + String(cd.get("tag", "")) + "]"
		var hcl := DZUI.hit(cc, func():
			if lobby and lobby.has_method("_cla"):
				lobby._cla(), "abrir")
		TEMA.estados_hit(hcl, cc, TEMA.caixa_chip(), _chip_apertado())
	else:
		var nc := Control.new()
		nc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nc.position = Vector2(cx0, 58)
		nc.size = Vector2(cwd, 44)
		hd.add_child(nc)
		DZUI.icon(nc, "team", Vector2(8, 11), 22, TEMA.TEXTO_3)
		var sc := TEMA.rotulo(nc, "", "corpo_medio", TEMA.TEXTO_3)
		sc.add_theme_font_size_override("font_size", 16)
		sc.position = Vector2(38, 0)
		sc.size = Vector2(cwd - 40, 44)
		sc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sc.text = "Sem clã"
		DZUI.cabe(sc, cwd - 40, 0.8)
	# frase do perfil (toque edita): um campo de texto da largura da placa
	var bio := Panel.new()
	bio.position = Vector2(tx, 108)
	bio.size = Vector2(W - 16 - tx, 44)
	hd.add_child(bio)
	var bt := String(P.get("bio", ""))
	var bl := TEMA.rotulo(bio, "", "corpo", TEMA.TEXTO if bt != "" else TEMA.TEXTO_3)
	bl.clip_text = true   # antes do size (senão o texto traduzido maior estica o Label)
	bl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bl.position = Vector2(14, 0)
	bl.size = Vector2(bio.size.x - 56, 44)
	bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bl.text = bt if bt != "" else "Sem frase"
	if bt == "":
		DZUI.cabe(bl, bio.size.x - 56, 0.75)   # aviso traduzido maior: letra menor antes de cortar
	DZUI.icon(bio, "edit", Vector2(bio.size.x - 36, 11), 22, TEMA.VERDE_CLARO)
	var hbi := DZUI.hit(bio, _edit_bio, "abrir")
	TEMA.estados_hit(hbi, bio, TEMA.caixa_campo("normal"), TEMA.caixa_campo("focus"))
	# patente da conta: tocar abre a lista das 50 patentes
	var nb := Panel.new()
	nb.position = Vector2(W - rcw - 14, 10)
	nb.size = Vector2(rcw, 60)
	hd.add_child(nb)
	var plv := int(P.level)
	var pr := RANKS.progress(P)
	var ri := TextureRect.new()
	ri.texture = RANKS.icon(plv)
	ri.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ri.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ri.position = Vector2(4, 4)
	ri.size = Vector2(54, 54)
	ri.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nb.add_child(ri)
	var rn := TEMA.rotulo(nb, "", "titulo_secao", RANKS.color(plv))
	rn.add_theme_font_size_override("font_size", 20)
	rn.clip_text = true
	rn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rn.position = Vector2(62, 4)
	rn.size = Vector2(rcw - 92, 28)
	rn.text = RANKS.title(plv).to_upper()
	DZUI.icon(nb, "next", Vector2(rcw - 26, 8), 18, TEMA.TEXTO_2)
	var xl := TEMA.rotulo(nb, "", "legenda", TEMA.TEXTO_2)
	xl.add_theme_font_size_override("font_size", 14)
	xl.position = Vector2(62, 30)
	xl.size = Vector2(rcw - 72, 18)   # letras de outras línguas (russo) descem mais que a do título
	xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	xl.text = "MÁXIMA" if plv >= RANKS.MAX else Game.t("%d/%d XP") % [int(pr[0]), int(pr[1])]
	var xb := Panel.new()
	xb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xb.position = Vector2(62, 48)
	xb.size = Vector2(rcw - 72, 7)
	xb.add_theme_stylebox_override("panel", TEMA.caixa_barra_fundo())
	nb.add_child(xb)
	var xf := Panel.new()
	xf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xf.size = Vector2(maxf(0.0, (rcw - 72) * float(pr[2])), 7)
	xf.add_theme_stylebox_override("panel", TEMA.caixa_barra_cheia(RANKS.color(plv)))
	xf.visible = xf.size.x >= 2.0
	xb.add_child(xf)
	var hnb := DZUI.hit(nb, func(): add_child(RANKS_SCREEN.new()), "abrir")
	TEMA.estados_hit(hnb, nb, TEMA.caixa_botao("secundario", "normal"), TEMA.caixa_botao("secundario", "pressed"))
	# amigos e curtidas (só mostra)
	var fb := Panel.new()
	fb.position = Vector2(W - rcw - 14, 74)
	fb.size = Vector2(rcw, 28)
	fb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd.add_child(fb)
	var nf := 0
	var soc: Node = get_tree().root.get_node_or_null("Social")
	if soc:
		nf = soc.friends().size()
	DZUI.icon(fb, "friends", Vector2(10, 3), 22, TEMA.VERDE_CLARO)
	var fl := TEMA.rotulo(fb, "", "numero", TEMA.TEXTO)
	fl.add_theme_font_size_override("font_size", 17)
	fl.position = Vector2(40, 0)
	fl.size = Vector2(70, 28)
	fl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fl.text = str(nf)
	DZUI.icon(fb, "thumb", Vector2(rcw * 0.5 + 10, 3), 22, TEMA.VERDE_CLARO)
	var lk := TEMA.rotulo(fb, "", "numero", TEMA.TEXTO)
	lk.add_theme_font_size_override("font_size", 17)
	lk.position = Vector2(rcw * 0.5 + 40, 0)
	lk.size = Vector2(70, 28)
	lk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lk.text = str(int(P.get("likes", 0)))
	# ranques e temporada
	var y := HP + gap
	var cw := (W - 16) / 3.0
	var pts := RTS.pontos()
	var cs := int(P.get("rank_cs", 0))
	var ss := season()
	var cards := [["RANQUE BR", tier(pts), Game.t("Pts. %d") % pts, ""], ["RANQUE CONTRA SQUAD", tier(cs), Game.t("Pts. %d") % cs, ""],
		["TEMPORADA ATUAL", {"name": Game.t("Temporada %d") % int(ss.n), "div": "", "col": TEMA.OLIVA}, Game.t("Termina em: %dd %dh") % [int(ss.d), int(ss.h)], Game.t("S%d") % int(ss.n)]]
	for i in 3:
		var a: Array = cards[i]
		var c := _card(body, Vector2(i * (cw + 8), y), Vector2(cw, 150))
		var ct := _center(c, a[0], 6, cw, 15, TEMA.TEXTO_2, false, true)
		DZUI.cabe(ct, cw - 16, 0.8)
		var t: Dictionary = a[1]
		var tex: Texture2D = RANKS.icon(int(t.lv)) if t.has("lv") else null
		if tex:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.position = Vector2(roundf(cw * 0.5 - 33), 28)
			tr.size = Vector2(66, 66)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.add_child(tr)
		else:
			emblem(c, Vector2(roundf(cw * 0.5 - 33), 28), 66, t.col, a[3])
		var tn := _center(c, (String(t.name) + " " + String(t.div)).strip_edges(), 94, cw, 21, TEMA.TEXTO, true)
		DZUI.cabe(tn, cw - 12, 0.75)
		_center(c, a[2], 123, cw, 15, TEMA.VERDE_CLARO, false, true)
	# números principais
	y += 150.0 + gap
	var st := _card(body, Vector2(0, y), Vector2(W, 88))
	var m := int(P.matches)
	var k := int(P.kills)
	var deaths := maxi(1, m - int(P.wins))
	var nums := [["trophy", "Partidas", str(m)], ["medal", "Vitórias", str(int(P.wins))], ["target", "Abates", str(k)],
		["chart", "K/D", "%.2f" % (float(k) / deaths)], ["skull", "Headshots", "%.1f%%" % (100.0 * int(P.get("hs", 0)) / k if k > 0 else 0.0)]]
	var nw := W / 5.0
	for i in nums.size():
		var cell := Control.new()
		cell.position = Vector2(i * nw, 0)
		cell.size = Vector2(nw, 88)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st.add_child(cell)
		DZUI.icon(cell, nums[i][0], Vector2(roundf(nw * 0.5 - 12), 8), 24, TEMA.VERDE_CLARO)
		var nl := _center(cell, nums[i][1], 33, nw, 15, TEMA.TEXTO_2, false, true)
		DZUI.cabe(nl, nw - 8, 0.8)
		_center(cell, nums[i][2], 50, nw, 26, TEMA.TEXTO, true)
		if i > 0:
			var ln := ColorRect.new()
			ln.color = Color(TEMA.METAL, 0.2)
			ln.position = Vector2(0, 16)
			ln.size = Vector2(1, 56)
			ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(ln)
	# conquistas (as 5 primeiras: conquistadas primeiro)
	y += 88.0 + gap
	var cq := _card(body, Vector2(0, y), Vector2(W, 130))
	var tq := _section(cq, Vector2(14, 10), "Conquistas")
	# o número vai logo depois do título e "Ver todas" encosta na direita (textos de tamanhos diferentes em cada língua)
	var ad := TEMA.rotulo(cq, "", "numero", TEMA.VERDE_CLARO)
	ad.position = Vector2(tq.position.x + DZUI.largura(tq) + 14.0, 13)
	ad.size = Vector2(80, 24)
	ad.text = "%d/%d" % [_ach_done(), ACH.size()]
	var more := Panel.new()
	cq.add_child(more)
	var vt := TEMA.rotulo(more, "", "corpo_forte", TEMA.TEXTO)
	vt.add_theme_font_size_override("font_size", 16)
	vt.text = "Ver todas"
	var vw := minf(DZUI.largura(vt), 200.0)
	DZUI.cabe(vt, vw)
	vt.position = Vector2(16, 0)
	vt.size = Vector2(vw + 2, 44)
	vt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.icon(more, "next", Vector2(vw + 22, 13), 18, TEMA.VERDE_CLARO)
	more.size = Vector2(vw + 52, 44)
	more.position = Vector2(W - more.size.x - 10, 6)
	var hm := DZUI.hit(more, func(): show_tab("conq"), "aba")
	TEMA.estados_hit(hm, more, TEMA.caixa_botao("secundario", "normal"), TEMA.caixa_botao("secundario", "pressed"))
	var L := ACH.duplicate()
	L.sort_custom(func(a, b): return int(ach_value(a[4]) >= int(a[5])) > int(ach_value(b[4]) >= int(b[5])))
	var aw := W / 5.0
	for i in 5:
		var a: Array = L[i]
		var done := ach_value(String(a[4])) >= int(a[5])
		medal(cq, Vector2(roundf(i * aw + aw * 0.5 - 25), 52), 50, a[3], done)
		# nome da conquista: letra menor se não couber (os nomes traduzidos se encostavam)
		var an := _center(cq, a[1], 103, aw - 8, 15, TEMA.TEXTO if done else TEMA.TEXTO_2, false, true)
		an.position.x = i * aw + 4
		DZUI.cabe(an, aw - 8, 0.87)
	# últimas partidas + compartilhar
	y += 130.0 + gap
	var H: Array = P.get("history", []) if P.get("history", []) is Array else []
	var rx := 0.0
	# um texto só em duas linhas (traduzido junto: a ordem das palavras muda em cada língua)
	var up := TEMA.rotulo(body, "", "corpo_forte", TEMA.TEXTO_2)
	up.add_theme_font_size_override("font_size", 15)
	up.position = Vector2(0, y + 6)
	up.text = "Últimas\npartidas"
	DZUI.cabe(up, 78)
	rx = 86.0
	if H.is_empty():
		var na := TEMA.rotulo(body, "", "corpo_medio", TEMA.TEXTO_3)
		na.position = Vector2(rx, y + 14)
		na.text = "Nenhuma ainda"
		DZUI.cabe(na, W - 260 - rx)
	# só as partidas que cabem antes do botão de compartilhar (a 3ª ficava escondida embaixo dele)
	for i in mini(mini(3, H.size()), maxi(1, int((W - 258.0 - rx - 132.0) / 140.0) + 1)):
		var e: Dictionary = H[i]
		var win := bool(e.get("win", false))
		var ch := Panel.new()
		ch.position = Vector2(rx, y)
		ch.size = Vector2(132, 52)
		body.add_child(ch)
		var pl := TEMA.rotulo(ch, "", "titulo_secao", TEMA.VERDE_CLARO if win else TEMA.TEXTO)
		pl.add_theme_font_size_override("font_size", 26)
		pl.position = Vector2(14, 0)
		pl.size = Vector2(64, 52)
		pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pl.text = ("#%d" % int(e.place)) if int(e.place) > 0 else "#\u2014"
		DZUI.icon(ch, "skull", Vector2(78, 16), 18, TEMA.TEXTO_2)
		var kl := TEMA.rotulo(ch, "", "numero", TEMA.TEXTO)
		kl.add_theme_font_size_override("font_size", 18)
		kl.position = Vector2(100, 0)
		kl.size = Vector2(30, 52)
		kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		kl.text = str(int(e.kills))
		var hp := DZUI.hit(ch, func(): show_tab("hist"), "aba")
		var bx := _caixa_partida(win, false)
		TEMA.estados_hit(hp, ch, bx, TEMA.caixa_botao("secundario", "pressed"))
		rx += 140.0
	var sh := Panel.new()
	sh.position = Vector2(W - 250, y)
	sh.size = Vector2(240, 52)
	body.add_child(sh)
	DZUI.icon(sh, "send", Vector2(18, 13), 26, TEMA.TEXTO)
	var sl := TEMA.rotulo(sh, "", "botao", TEMA.TEXTO)
	sl.position = Vector2(54, 0)
	sl.size = Vector2(176, 52)
	sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sl.text = "Compartilhar Perfil"
	DZUI.cabe(sl, 174)
	var hs := DZUI.hit(sh, func():
		DisplayServer.clipboard_set(Game.t("Deadzone — %s (ID %s) · %s · Ranking da temporada: %s") % [String(P.name), String(P.id),
			RANKS.title(int(P.level)), tier_text(pts)])
		_say("Perfil copiado"), "abrir")
	TEMA.estados_hit(hs, sh, TEMA.caixa_botao("secundario", "normal"), TEMA.caixa_botao("secundario", "pressed"))

## fundo de uma partida (a última partida do perfil e a linha do histórico): vitória com a faixa verde,
## abandono com a vermelha, as outras com a metálica
func _caixa_partida(win: bool, ab: bool) -> StyleBox:
	var ex := {"sombra": 0.0, "riscos": 0, "chanfros": [10, 0, 10, 0], "faixa_lado": SIDE_LEFT, "faixa": 4.0,
		"cor_faixa": Color(TEMA.METAL, 0.6)}
	if win:
		ex.merge({"cor_faixa": TEMA.VERDE_CLARO, "brilho_cor": Color(TEMA.OLIVA, 0.2), "brilho_alt": 0.7,
			"cor_borda": Color(TEMA.VERDE_CLARO, 0.45)}, true)
	elif ab:
		ex.merge({"cor_faixa": TEMA.VERMELHO_CLARO}, true)
	return TEMA.caixa_painel("elevado", ex)

## janela pequena com um campo de texto (frase do perfil)
## janela pequena com um campo de texto (frase do perfil). Fica no alto da tela: o teclado do celular cobre a metade de baixo
func _ask(title: String, cur: String, maxlen: int, done: Callable) -> void:
	var dim := ColorRect.new()
	dim.color = TEMA.VEU
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var w := 520.0
	var box := Panel.new()
	box.position = Vector2(roundf((_vs.x - w) * 0.5), 84)
	box.size = Vector2(w, 152)
	box.add_theme_stylebox_override("panel", TEMA.caixa_janela())
	dim.add_child(box)
	var tl := TEMA.rotulo(box, "", "titulo_secao", TEMA.TEXTO)
	tl.add_theme_font_size_override("font_size", 28)
	tl.position = Vector2(24, 14)
	tl.text = title
	DZUI.cabe(tl, w - 110)
	var x := TEMA.botao_icone(box, "close", dim.queue_free, "fechar", 48.0)
	x.position = Vector2(w - 66, 12)
	var ed := LineEdit.new()
	ed.text = cur
	ed.max_length = maxlen
	ed.position = Vector2(24, 76)
	ed.size = Vector2(w - 24 - 24 - 66, 54)
	TEMA.estilizar_campo(ed)
	ed.add_theme_font_size_override("font_size", 22)
	box.add_child(ed)
	var go := func():
		var t := ed.text.strip_edges()
		if done.call(t):
			DisplayServer.virtual_keyboard_hide()
			dim.queue_free()
	var ok := TEMA.botao_icone(box, "check", go, "confirmar", 54.0)
	ok.position = Vector2(w - 24 - 54, 76)
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var est := "pressed" if k.contains("pressed") else ("disabled" if k == "disabled" else "normal")
		ok.add_theme_stylebox_override(k, TEMA.caixa_botao("principal", est, {"margens": [12, 12]}))
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		ok.add_theme_color_override(k, TEMA.TINTA)
	ed.text_submitted.connect(func(_t): go.call())
	ed.grab_focus.call_deferred()
	TEMA.entrar(box, Vector2(0, -10))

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
	var tq := _section(body, Vector2(0, 4), "ESTATÍSTICAS")
	_sub(body, tq, "Todas as partidas")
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
		DZUI.icon(c, a[0], Vector2(14, 14), 24, TEMA.VERDE_CLARO)
		var v := TEMA.rotulo(c, "", "titulo_secao", TEMA.TEXTO)
		v.add_theme_font_size_override("font_size", 30)
		v.clip_text = true
		v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.position = Vector2(14, roundf(ch * 0.4))
		v.size = Vector2(cw - 24, 40)
		v.text = a[2]
		var l := TEMA.rotulo(c, "", "legenda", TEMA.TEXTO_2)
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.position = Vector2(46, 15)
		l.size = Vector2(cw - 56, 22)
		l.text = a[1]
		DZUI.cabe(l, l.size.x, 0.8)          # nomes compridos ("Recorde de abates") encolhem um pouco antes de cortar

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
	var tq := _section(body, Vector2(0, 4), "HISTÓRICO")
	_sub(body, tq, "Últimas 20 partidas")
	var H: Array = Game.profile.get("history", []) if Game.profile.get("history", []) is Array else []
	if H.is_empty():
		var e := _card(body, Vector2(0, 50), Vector2(W, 170))
		DZUI.icon(e, "clock", Vector2(roundf(W * 0.5 - 28), 30), 56, Color(TEMA.METAL, 0.55))
		_center(e, "Nenhuma partida ainda", 104, W, 20, TEMA.TEXTO_2, false, true)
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
		var ab0 := bool(e.get("ab", false))
		var r := Panel.new()
		r.custom_minimum_size = Vector2(W - 10, 76)
		r.add_theme_stylebox_override("panel", _caixa_partida(win, ab0))
		list.add_child(r)
		var pl := TEMA.rotulo(r, "", "titulo_tela", TEMA.VERDE_CLARO if win else TEMA.TEXTO)
		pl.add_theme_font_size_override("font_size", 44)
		pl.position = Vector2(20, 6)
		pl.text = ("#%d" % int(e.place)) if int(e.place) > 0 else "#\u2014"
		var tl := TEMA.rotulo(r, "", "corpo_medio", TEMA.TEXTO_2)
		tl.add_theme_font_size_override("font_size", 15)
		tl.position = Vector2(24 + pl.get_minimum_size().x, 38)
		tl.text = "/%d" % int(e.get("total", 0))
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
		var t1 := TEMA.rotulo(r, "", "titulo_secao", TEMA.VERDE_CLARO if win else (TEMA.VERMELHO_CLARO if ab else TEMA.TEXTO))
		t1.add_theme_font_size_override("font_size", 20)
		t1.position = Vector2(130, 10)
		t1.clip_text = true
		t1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t1.size = Vector2(W * 0.4, 28)
		t1.text = ("VITÓRIA  ·  " if win else (Game.t("ABANDONO") + "  ·  " if ab else "")) + md
		var t2 := TEMA.rotulo(r, "", "corpo_medio", TEMA.TEXTO_2)
		t2.add_theme_font_size_override("font_size", 15)
		t2.position = Vector2(131, 42)
		t2.clip_text = true
		t2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t2.size = Vector2(W * 0.4, 22)
		t2.text = String(e.get("map", ""))
		if bool(e.get("rk", false)):
			# Ranqueada: os pontos da temporada que a partida deu ou tirou, ao lado do mapa
			var rp := int(e.get("rp", 0))
			var mw := minf(DZUI.largura(t2, t2.get_theme_font_size("font_size")) if t2.text != "" else 0.0, W * 0.4 - 130.0)
			t2.size.x = maxf(mw, 1.0)
			var pt := TEMA.rotulo(r, "", "corpo_forte", TEMA.VERDE_CLARO if rp > 0 else (TEMA.VERMELHO_CLARO if rp < 0 else TEMA.TEXTO_2))
			pt.add_theme_font_size_override("font_size", 16)
			pt.position = Vector2(131.0 + mw + (14.0 if mw > 1.0 else 0.0), 41)
			pt.text = Game.t("%s PONTOS") % (("+%d" % rp) if rp > 0 else str(rp))
		var tm := int(e.get("time", 0))
		var chips := [["skull", str(int(e.kills))], ["gun", str(int(e.get("dmg", 0)))], ["clock", ("%d:%02d" % [tm / 60, tm % 60]) if tm > 0 or not ab else "\u2014"]]
		var x := W * 0.52 + 10
		for c in chips:
			DZUI.icon(r, c[0], Vector2(x, 26), 22, TEMA.TEXTO_2)
			var cl := TEMA.rotulo(r, "", "titulo_secao", TEMA.TEXTO)
			cl.add_theme_font_size_override("font_size", 22)
			cl.position = Vector2(x + 30, 22)
			cl.text = c[1]
			x += 104.0
		var ago := now - int(e.get("t", now))
		var when := "agora"
		if ago >= 86400:
			when = Game.t("há %d d") % (ago / 86400)
		elif ago >= 3600:
			when = Game.t("há %d h") % (ago / 3600)
		elif ago >= 60:
			when = Game.t("há %d min") % (ago / 60)
		var wl := TEMA.rotulo(r, "", "corpo_medio", TEMA.TEXTO_2)
		wl.add_theme_font_size_override("font_size", 16)
		wl.position = Vector2(W - 120, 27)
		wl.size = Vector2(100, 22)
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		wl.text = when

# ---------------- aba Conquistas ----------------
func _conq() -> void:
	var W := _rw
	var tq := _section(body, Vector2(0, 4), "CONQUISTAS")
	var n := _ach_done()
	_sub(body, tq, Game.t("%d de %d conquistadas") % [n, ACH.size()])
	var pb := Panel.new()
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb.position = Vector2(W - 230, 16)
	pb.size = Vector2(230, 10)
	pb.add_theme_stylebox_override("panel", TEMA.caixa_barra_fundo())
	body.add_child(pb)
	var pf := Panel.new()
	pf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pf.size = Vector2(230.0 * n / ACH.size(), 10)
	pf.visible = n > 0
	pf.add_theme_stylebox_override("panel", TEMA.caixa_barra_cheia(TEMA.VERDE_CLARO))
	pb.add_child(pf)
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
		r.add_theme_stylebox_override("panel", _caixa_partida(done, false) if done else TEMA.caixa_painel("normal",
			{"sombra": 0.0, "riscos": 0, "chanfros": [10, 0, 10, 0]}))
		g.add_child(r)
		medal(r, Vector2(14, 12), 72, a[3], done)
		var nl := TEMA.rotulo(r, "", "titulo_secao", TEMA.TEXTO if done else TEMA.TEXTO_2)
		nl.add_theme_font_size_override("font_size", 22)
		nl.position = Vector2(100, 8)
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.size = Vector2(cw - 112, 30)
		nl.text = a[1]
		var dl := TEMA.rotulo(r, "", "corpo", TEMA.TEXTO_2)
		dl.add_theme_font_size_override("font_size", 15)
		dl.position = Vector2(101, 40)
		dl.clip_text = true
		dl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		dl.size = Vector2(cw - 112, 22)
		dl.text = a[2]
		var bw := cw - 212
		var bb := Panel.new()
		bb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bb.position = Vector2(101, 72)
		bb.size = Vector2(bw, 8)
		bb.add_theme_stylebox_override("panel", TEMA.caixa_barra_fundo())
		r.add_child(bb)
		var bf := Panel.new()
		bf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bf.size = Vector2(bw * clampf(float(v) / goal, 0, 1), 8)
		bf.visible = bf.size.x >= 2.0
		bf.add_theme_stylebox_override("panel", TEMA.caixa_barra_cheia(TEMA.VERDE_CLARO if done else TEMA.METAL_CLARO))
		bb.add_child(bf)
		var pl := TEMA.rotulo(r, "", "corpo_forte", TEMA.VERDE_CLARO if done else TEMA.TEXTO_2)
		pl.add_theme_font_size_override("font_size", 15)
		pl.position = Vector2(101 + bw + 8, 63)
		pl.size = Vector2(98, 22)
		pl.text = "%s/%s" % [_short(mini(v, goal)), _short(goal)]

# ---------------- aba Coleção ----------------
func _colec() -> void:
	var W := _rw
	var tq := _section(body, Vector2(0, 4), "COLEÇÃO")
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
	_sub(body, tq, Game.t("%d itens") % items.size(), TEMA.VERDE_CLARO)
	# contagem por categoria
	var cats := [["Camisas", "shirt"], ["Calçados", "shoe"], ["Gestos", "gesture"], ["Pet", "paw"]]
	var kw := (W - 3 * 8) / 4.0
	for i in cats.size():
		var n := items.filter(func(e): return e[0] == cats[i][0]).size()
		var c := _card(body, Vector2(i * (kw + 8), 46), Vector2(kw, 62))
		DZUI.icon(c, cats[i][1], Vector2(14, 15), 32, TEMA.VERDE_CLARO)
		var cl := TEMA.rotulo(c, "", "legenda", TEMA.TEXTO_2)
		cl.position = Vector2(58, 8)
		cl.text = cats[i][0]
		DZUI.cabe(cl, kw - 66, 0.8)
		var cv := TEMA.rotulo(c, "", "titulo_secao", TEMA.TEXTO)
		cv.add_theme_font_size_override("font_size", 26)
		cv.position = Vector2(58, 24)
		cv.text = str(n)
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
		var rar := String(e[2]) if RAR.has(String(e[2])) else "comum"
		var col: Color = TEMA.cor_raridade(rar)
		var c := Panel.new()
		c.position = Vector2((i % cols) * (cw + 8), (i / cols) * (cw * 1.2 + 8))
		c.size = Vector2(cw, cw * 1.2)
		lista.add_child(c)
		var tr := TextureRect.new()
		tr.texture = load(e[3]) if ResourceLoader.exists(e[3]) else null
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.position = Vector2(10, 24)
		tr.size = Vector2(cw - 20, cw * 0.7)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(tr)
		var rl := TEMA.rotulo(c, "", "mini", col.lightened(0.35))
		rl.position = Vector2(10, 5)
		rl.text = RN.get(e[2], "")
		DZUI.cabe(rl, cw - 20, 1.0)
		var nl := _center(c, e[1], cw * 1.2 - 34, cw - 8, 15, TEMA.TEXTO, false, true)
		nl.position.x = 4
		DZUI.cabe(nl, cw - 8, 0.87)
		var hc := DZUI.hit(c, func():
			# abre o inventário direto na seção do item (wardrobe.gd: ids das seções)
			var catk := {"Conjuntos": "conj", "Camisas": "cima", "Calças": "calca", "Calçados": "pe", "Óculos": "oculos",
				"Máscaras": "masc", "Mochilas": "mochila", "Gestos": "gest", "Pet": "pet"}
			var lb = lobby
			var cat := String(catk.get(e[0], "roupas"))
			close()
			if lb:
				lb.get_tree().create_timer(0.38).timeout.connect(func(): lb._inventory(cat)), "abrir")
		TEMA.estados_hit(hc, c, TEMA.caixa_card("normal", rar), TEMA.caixa_card("pressionado", rar))

# ---------------- câmera, águia e fechar ----------------
func _slide_cam(open: bool) -> void:
	var cam: Camera3D = lobby.get_viewport().get_camera_3d()
	if cam == null:
		return
	var target := (LEFT_W + _px) * 0.5
	# o boneco um pouco menor e mais baixo: a cabeça fica abaixo da placa do título (cabeçalho de 70 px)
	if not cam.has_meta("fov_base"):
		cam.set_meta("fov_base", cam.fov)          # a câmera do saguão só muda de fov aqui: guarda o original uma vez
	var fov0: float = cam.get_meta("fov_base")
	var fov := fov0 + 6.0 if open else fov0
	var d := cam.global_position.distance_to(lobby.ch.global_position + Vector3(0, 0.9, 0))
	var ppm := (_vs.y * 0.5) / (d * tan(deg_to_rad(fov * 0.5)))
	_cam_off = (_vs.x * 0.5 - target) / ppm
	# preso à câmera (a tela do perfil some antes do fim ao fechar: presa a ela a câmera ficava torta no saguão)
	var tw := cam.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(cam, "h_offset", _cam_off if open else 0.0, 0.35)
	tw.tween_property(cam, "v_offset", 40.0 / ppm if open else 0.0, 0.35)
	tw.tween_property(cam, "fov", fov, 0.35)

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
	# some deslizando; até sumir, a tela ainda segura o toque (o 2º toque de um toque duplo não cai no saguão)
	TEMA.sair(self)
