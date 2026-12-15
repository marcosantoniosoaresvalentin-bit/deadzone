## RANKING MUNDIAL (tela cheia, por cima do lobby): a classificação da TEMPORADA, com todos os jogadores do Deadzone.
## As regras ficam em rank_temporada.gd (pontos, patentes da temporada, vagas fixas e prêmios); as caixas em caixas.gd.
##  - em cima: voltar, título e o "?" (o que cada colocação ganha e como funcionam as vagas fixas);
##  - esquerda: a temporada (número e nome, quando acaba, quanto falta, quantos jogadores estão nela), a minha patente
##    da temporada (pontos e quanto falta para Dead Lord V) e os prêmios por colocação: uma caixa diferente para cada
##    lugar, do 1º ao 10º. Quem pegou uma vaga fixa coleta a caixa ali mesmo, na hora. Quando a temporada vira, a
##    colocação final da que acabou aparece em cima dos prêmios (COLETAR se ficou entre os 10);
##  - direita: a tabela ao vivo (posição, caixa do lugar, jogador, patente e pontos): quando alguém passa outro, as
##    linhas trocam de lugar deslizando. Embaixo, a minha linha (MEU RANKING).
## Rede: cada jogador publica o próprio aviso (social.gd publish_rank); aqui chegam os de todos (MQTT: rank/u e o
## rank/f da temporada que acabou). Sem dado pessoal: nome no jogo, foto do jogo, ID do jogo e pontos.
extends CanvasLayer

const MQTT := preload("res://scripts/mqtt.gd")
const RTS = preload("res://scripts/rank_temporada.gd")
const RANKS = preload("res://scripts/ranks.gd")
const CX = preload("res://scripts/caixas.gd")
const BP = preload("res://scripts/battle_pass.gd")
const TS = preload("res://scripts/tempo_skin.gd")
const YEL := Color(1.0, 0.79, 0.2)
const INK := Color("1a1405")
const BG0 := Color(0.035, 0.04, 0.05)
const BG1 := Color(0.11, 0.035, 0.045)
const CARD := Color(0.06, 0.065, 0.08, 0.92)
const LINE := Color(1, 1, 1, 0.08)
const GREY := Color(0.66, 0.69, 0.74)
const MEDAL := [Color(1.0, 0.8, 0.25), Color(0.8, 0.84, 0.9), Color(0.86, 0.52, 0.28)]
const MAX_ROWS := 100
const ROW_H := 58.0
const ROW_GAP := 4.0
const AVISO_DIAS := 7          # a colocação final da temporada que acabou fica à mostra nos primeiros dias da nova
# coluna da esquerda (altura de cada cartão)
const Y_TEMP := 88.0
const H_TEMP := 96.0
const Y_PAT := 194.0
const H_PAT := 170.0
const Y_PRE := 374.0

var lobby
var root: Control
var mq
var atual := {}               # id -> entrada da temporada atual (rank/u)
var antes_u := {}             # id -> último aviso de quem ainda não voltou depois que a temporada virou (rank/u)
var antes_f := {}             # id -> resultado final publicado da temporada que acabou (rank/f)
var _s := 1                   # temporada atual
var _me := ""
var _vs := Vector2.ZERO
var _lw := 380.0              # largura da coluna da esquerda
var _esq: Control             # cartões da patente e dos prêmios (refeitos quando muda algo)
var _esq_sig := ""
var _ativos_lbl: Label
var _ord: Array = []          # temporada atual em ordem (RTS.ordenar)
var _ord_antes: Array = []    # temporada que acabou, em ordem (só se eu joguei nela)
var _list: Control
var _rows := {}               # id -> linha da tabela
var _row_sig := {}            # id -> o que a linha mostra (refaz só quando muda)
var _row_pos := {}            # id -> colocação mostrada
var _me_bar: Panel
var _me_sig := ""
var _tx := 0.0
var _tw := 0.0
var _dirty := false
var _online := false          # já chegou a lista do servidor (sem ela não dá para coletar prêmio)
var _t_online := 0.0          # conectou: espera os avisos guardados chegarem
var _redraw_t := 0.6          # os avisos guardados chegam todos juntos ao conectar: espera um pouco antes de desenhar
var _tick := 1.0

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	_me = String(Game.profile.id)
	RTS.checar()
	_s = RTS.temporada()
	_lw = clampf(_vs.x * 0.3, 340.0, 420.0)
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
	_card_temporada()
	_esq = Control.new()
	_esq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_esq)
	_table()
	# o meu aviso sai antes (marca a chegada na última patente); a minha linha vale mesmo sem internet
	var soc: Node = get_tree().root.get_node_or_null("Social")
	if soc and soc.has_method("publish_rank"):
		soc.publish_rank()
	_ordenar()
	_fill(false)
	_monta_esq()
	mq = MQTT.new()
	mq.on_message = _rx
	mq.on_connected = func():
		mq.subscribe(RTS.RT + "+")
		if _s > 1:
			mq.subscribe(RTS.RF + str(_s - 1) + "/+")
		# prêmio só depois de receber a lista de todos (sem internet a lista só teria eu, em 1º)
		if not _online:
			_t_online = 2.5
	add_child(mq)
	mq.start("dzr_" + _me + "_" + str(randi() % 100000))
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)

func close() -> void:
	if mq:
		mq.on_connected = Callable()
		mq.on_message = Callable()
		mq.close()
	if lobby:
		lobby.ui.visible = true
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = true
		if lobby.chat:
			lobby.chat.visible = true
		lobby._refresh()
	queue_free()

# ---------------- dados ----------------
func _rx(topic: String, d: Dictionary) -> void:
	if topic.begins_with(RTS.RT):
		var id := topic.substr(RTS.RT.length())
		if id == "" or id == _me:
			return
		atual.erase(id)
		antes_u.erase(id)
		if not d.is_empty():
			var e := RTS.entrada(id, d)
			if int(e.s) == _s:
				atual[id] = e
			elif _s > 1 and int(e.s) == _s - 1:
				antes_u[id] = e
		_dirty = true
	elif topic.begins_with(RTS.RF):
		var parts := topic.substr(RTS.RF.length()).split("/")        # <temporada>/<id>
		if parts.size() != 2 or int(parts[0]) != _s - 1 or parts[1] == _me or parts[1] == "":
			return
		if d.is_empty():
			antes_f.erase(parts[1])
		else:
			var dd := d.duplicate()
			dd["s"] = _s - 1
			antes_f[parts[1]] = RTS.entrada(parts[1], dd)
		_dirty = true

## a minha entrada (daqui do aparelho, não do servidor)
func _eu() -> Dictionary:
	var P: Dictionary = Game.profile
	return RTS.entrada(_me, {"n": String(P.name), "p": RTS.pontos(), "top": int(P.get("rank_top", 0)), "pic": int(P.get("pic", 0)),
		"s": _s, "lvl": int(P.get("level", 1))})

## o meu resultado na temporada que acabou ({} se não joguei nela)
func _eu_antes() -> Dictionary:
	if _s <= 1:
		return {}
	var h = RTS.hist().get(str(_s - 1))
	if not (h is Dictionary) or int((h as Dictionary).get("p", 0)) <= 0:
		return {}
	var P: Dictionary = Game.profile
	return RTS.entrada(_me, {"n": String(P.name), "p": int(h.get("p", 0)), "top": int(h.get("top", 0)), "pic": int(P.get("pic", 0)),
		"s": _s - 1})

func _ordenar() -> void:
	var L: Array = atual.values()
	L.append(_eu())
	_ord = RTS.ordenar(L)
	_ord_antes = []
	var ea := _eu_antes()
	if not ea.is_empty():
		var M: Dictionary = antes_u.duplicate()
		M.merge(antes_f, true)
		var L2: Array = M.values()
		L2.append(ea)
		_ord_antes = RTS.ordenar(L2)

func _process(dt: float) -> void:
	if _t_online > 0.0:
		_t_online -= dt
		if _t_online <= 0.0:
			_online = true
			_dirty = true
	_redraw_t -= dt
	if _dirty and _redraw_t <= 0.0:
		_redraw_t = 0.5                      # chegam muitos de uma vez: redesenha no máximo 2x por segundo
		_dirty = false
		_ordenar()
		_fill(true)
		_monta_esq()
	_tick -= dt
	if _tick <= 0.0:
		_tick = 1.0
		_monta_esq()                         # a vaga fixa libera a coleta uns segundos depois de chegar

# ---------------- peças ----------------
static func _fmt(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = Game.milhar() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out

func _box(parent: Control, pos: Vector2, sz: Vector2, col: Color, r := 10, border := Color(0, 0, 0, 0), bw := 0) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(r)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

## texto que não passa da largura (corta com reticências)
## (encolhe < 1: antes de cortar, a letra diminui até esse tanto do tamanho — textos maiores em outras línguas)
func _txt(parent: Control, t: String, pos: Vector2, w: float, sz: int, col: Color, title := true, bold := false, encolhe := 1.0) -> Label:
	var l := DZUI.label(parent, t, pos, sz, col, title, bold)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size.x = w
	if encolhe < 1.0:
		DZUI.cabe(l, w, encolhe)
	return l

func _pic(parent: Control, pos: Vector2, s: float, k: int, border: Color) -> void:
	var fr := _box(parent, pos, Vector2(s, s), Color(0, 0, 0, 0.5), 6, border, 2)
	var t := TextureRect.new()
	t.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(k, 0, 7))
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.position = Vector2(3, 3)
	t.size = Vector2(s - 6, s - 6)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.add_child(t)

func _img(parent: Control, path: String, pos: Vector2, sz: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = pos
	t.size = sz
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

## emblema da patente (a imagem dela; a que ainda não tem imagem vira um escudo na cor dela com o número romano)
func _patente(parent: Control, pos: Vector2, s: float, lv: int) -> Control:
	var tex := RANKS.icon(lv)
	if tex:
		var t := TextureRect.new()
		t.texture = tex
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.position = pos
		t.size = Vector2(s, s)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(t)
		return t
	var c := Control.new()
	c.position = pos
	c.size = Vector2(s, s)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	var col := RANKS.color(lv)
	var rom := String(RANKS.ROMAN[(RANKS.clamp_lv(lv) - 1) % 5])
	c.draw.connect(func():
		var o := Vector2(s, s) * 0.5
		var pts := PackedVector2Array()
		for i in 6:
			var a := TAU * i / 6.0 - PI * 0.5
			pts.append(o + Vector2(cos(a), sin(a)) * s * 0.44)
		c.draw_colored_polygon(pts, col.darkened(0.6))
		pts.append(pts[0])
		c.draw_polyline(pts, col, maxf(2.0, s * 0.05), true)
		var f: Font = Game.font_title
		var fs := int(s * 0.38)
		var w := f.get_string_size(rom, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(f, o + Vector2(-w * 0.5, fs * 0.36), rom, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.3)))
	return c

func _btn(parent: Control, pos: Vector2, sz: Vector2, t: String, fs := 18) -> Panel:
	var b := _box(parent, pos, sz, Color("ffc21a"), 6, Color("fff0a8"), 1)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	var l := DZUI.label(b, t, Vector2.ZERO, fs, INK, true)
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return b

## fundo só de cores: escuro com vermelho do Deadzone vindo do canto, faixas diagonais e brilho amarelo
func _backdrop() -> void:
	var bg := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, BG1)
	gr.set_color(1, BG0)
	gr.add_point(0.55, Color(0.06, 0.05, 0.06))
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 1)
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(deco)
	var lw := _lw
	deco.draw.connect(func():
		var W := _vs.x
		var H := _vs.y
		var x := -H
		while x < W:
			deco.draw_colored_polygon(PackedVector2Array([Vector2(x, H), Vector2(x + 26, H), Vector2(x + 26 + H, 0), Vector2(x + H, 0)]), Color(1, 1, 1, 0.018))
			x += 70.0
		for i in 8:
			deco.draw_circle(Vector2(16 + lw * 0.5, 280), 260.0 - i * 28.0, Color(1.0, 0.75, 0.2, 0.012 + i * 0.004))
		for i in 6:
			deco.draw_circle(Vector2(W, H), 420.0 - i * 60.0, Color(0.8, 0.08, 0.08, 0.025))
		deco.draw_rect(Rect2(0, 74, W, 2), Color(1.0, 0.79, 0.2, 0.55))
		deco.draw_rect(Rect2(0, 0, W, 74), Color(0, 0, 0, 0.35)))

func _header() -> void:
	var back := _box(root, Vector2(16, 12), Vector2(54, 50), Color(1, 1, 1, 0.07), 8, Color(1, 1, 1, 0.15), 1)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	DZUI.icon(back, "back", Vector2(12, 9), 30)
	DZUI.hit(back, close, "fechar")
	_box(root, Vector2(84, 16), Vector2(5, 42), YEL, 2)
	var t := DZUI.label(root, "RANKING", Vector2(100, 6), 44, Color.WHITE, true)
	var tw := t.get_minimum_size().x
	var mund := DZUI.label(root, "MUNDIAL", Vector2(100 + tw + 12, 6), 44, YEL, true)
	# "?": o que cada colocação ganha
	var help := _box(root, Vector2(100 + tw + 24 + mund.get_minimum_size().x, 20), Vector2(36, 36), Color(1, 1, 1, 0.1), 18, Color(1, 1, 1, 0.25), 1)
	help.mouse_filter = Control.MOUSE_FILTER_STOP
	var q := DZUI.label(help, "?", Vector2(0, 1), 24, Color.WHITE, true)
	q.size = Vector2(36, 34)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(help, _ajuda, "abrir")

# ---------------- esquerda ----------------
## temporada: número e nome, quando acaba (com o tempo que falta, ao vivo) e quantos jogadores estão nela
func _card_temporada() -> void:
	var card := _box(root, Vector2(16, Y_TEMP), Vector2(_lw, H_TEMP), CARD, 12, Color(YEL.r, YEL.g, YEL.b, 0.35), 1)
	var t := DZUI.label(card, Game.t("TEMPORADA %d") % _s, Vector2(14, 8), 26, YEL, true)
	var x := 14.0 + t.get_minimum_size().x + 10.0
	_txt(card, RTS.nome_temporada(_s).to_upper(), Vector2(x, 8), _lw - x - 12, 26, Color.WHITE, true, false, 0.75)
	DZUI.icon(card, "clock", Vector2(14, 45), 18, GREY)
	var d := Time.get_date_dict_from_unix_time(BP.EPOCH + _s * BP.SEASON_DAYS * 86400 - 1)
	var cd := DZUI.label(card, "", Vector2(40, 42), 16, Color.WHITE, false, true)
	TS.live(cd, func(): return RTS.falta(), func(tm: String): return Game.t("Termina dia %02d/%02d · faltam %s") % [int(d.day), int(d.month), tm])
	DZUI.cabe(cd, _lw - 52, 0.75)
	DZUI.icon(card, "friends", Vector2(14, 69), 18, GREY)
	_ativos_lbl = DZUI.label(card, "", Vector2(40, 66), 16, Color.WHITE, false, true)

## o que os cartões da esquerda mostram agora (para refazer só quando muda)
func _estado() -> Dictionary:
	var pts := RTS.pontos()
	var pos := 0
	var fixo := false
	var top := 0
	for e in _ord:
		if String(e.id) == _me:
			pos = int(e.pos)
			fixo = bool(e.fixo)
			top = int(e.top)
			break
	var pode := 0                     # vaga fixa: colocação que já dá para coletar
	var espera := false               # chegou agora: a vaga confirma em instantes (avisos quase juntos)
	if fixo and RTS.pegou(_s) == 0 and _online:
		if TS.now() - top >= RTS.ESPERA:
			pode = pos
		else:
			espera = true
	var ant := {}
	if _online and not _ord_antes.is_empty():
		var pa := RTS.pos_de(_ord_antes, _me)
		var got := RTS.pegou(_s - 1)
		var dias := (TS.now() - (BP.EPOCH + (_s - 1) * BP.SEASON_DAYS * 86400)) / 86400
		if pa > 0 and ((pa <= RTS.FIXAS and got == 0) or dias < AVISO_DIAS):
			ant = {"pos": pa, "got": got}
	return {"p": pts, "pos": pos, "fixo": fixo, "pode": pode, "espera": espera, "ant": ant, "got": RTS.pegou(_s)}

func _monta_esq() -> void:
	var n := _ord.size()
	if _ativos_lbl:
		_ativos_lbl.text = (Game.t("%s jogador nesta temporada") if n == 1 else Game.t("%s jogadores nesta temporada")) % _fmt(n)
	var st := _estado()
	var sig := JSON.stringify(st)
	if sig == _esq_sig:
		return
	_esq_sig = sig
	for c in _esq.get_children():
		c.queue_free()
	_card_patente(st)
	_card_premios(st)

## a minha patente da temporada: emblema, pontos, barra até a próxima e quanto falta para a última
func _card_patente(st: Dictionary) -> void:
	var p := int(st.p)
	var lv := RTS.nivel(p)
	var col := RANKS.color(lv)
	var card := _box(_esq, Vector2(16, Y_PAT), Vector2(_lw, H_PAT), CARD, 12, Color(col.r, col.g, col.b, 0.45), 2)
	var ic := 104.0
	_patente(card, Vector2(12, 14), ic, lv)
	var x := ic + 24.0
	var w := _lw - x - 14.0
	DZUI.label(card, "MINHA PATENTE", Vector2(x, 10), 14, GREY, false, true)
	# colocação (canto de cima)
	var pos := int(st.pos)
	var ch := DZUI.label(card, ("#%d" % pos) if pos > 0 else "—", Vector2.ZERO, 20, INK, true)
	var cw := ch.get_minimum_size().x + 20.0
	var chip := _box(card, Vector2(_lw - 12 - cw, 10), Vector2(cw, 28), YEL, 14)
	ch.reparent(chip, false)
	ch.position = Vector2.ZERO
	ch.size = Vector2(cw, 28)
	ch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ch.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var nm := _txt(card, RANKS.title(lv).to_upper(), Vector2(x, 28), _lw - x - cw - 20, 30, col.lightened(0.15), true, false, 0.62)
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	nm.add_theme_constant_override("outline_size", 6)
	DZUI.label(card, Game.t("%s PONTOS") % _fmt(p), Vector2(x, 68), 20, YEL, true)
	var pr := RTS.progresso(p)
	var bar := _box(card, Vector2(x, 100), Vector2(w, 10), Color(1, 1, 1, 0.1), 5)
	_box(bar, Vector2.ZERO, Vector2(maxf(10.0, w * float(pr[2])), 10), col, 5)
	if lv < RTS.MAX:
		_txt(card, Game.t("%s / %s até %s") % [_fmt(int(pr[0])), _fmt(int(pr[1])), RANKS.title(lv + 1)], Vector2(x, 113), w, 13, GREY, false, false, 0.8)
	# embaixo: quanto falta para a última patente (ou a vaga fixa)
	var ft := RTS.falta_topo(p)
	var txt := ""
	var hot := false
	if ft > 0:
		txt = Game.t("Faltam %s pontos para %s") % [_fmt(ft), RANKS.title(RTS.MAX)]
	elif bool(st.fixo):
		txt = Game.t("VAGA FIXA · %dº LUGAR") % pos
		hot = true
	else:
		txt = Game.t("%s ALCANÇADO") % RANKS.title(RTS.MAX).to_upper()
		hot = true
	var strip := _box(card, Vector2(10, H_PAT - 36), Vector2(_lw - 20, 28), Color(0.28, 0.2, 0.03, 0.9) if hot else Color(1, 1, 1, 0.06), 6,
		YEL if hot else LINE, 1)
	var sl := DZUI.label(strip, txt, Vector2.ZERO, 16, YEL if hot else Color.WHITE, hot, not hot)
	sl.size = Vector2(_lw - 20, 28)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(sl, _lw - 24, 0.75)

## os prêmios por colocação (uma caixa para cada lugar); a minha vaga fixa tem o COLETAR
func _card_premios(st: Dictionary) -> void:
	var H := _vs.y - 16.0 - Y_PRE
	var card := _box(_esq, Vector2(16, Y_PRE), Vector2(_lw, H), CARD, 12, LINE, 1)
	DZUI.cabe(DZUI.label(card, "PRÊMIOS POR COLOCAÇÃO", Vector2(14, 10), 20, YEL, true), _lw - 28, 0.75)
	var y := 42.0
	# a colocação final da temporada que acabou
	var ant: Dictionary = st.ant
	if not ant.is_empty():
		var pa := int(ant.pos)
		var pode := pa <= RTS.FIXAS and int(ant.got) == 0
		var bn := _box(card, Vector2(10, y), Vector2(_lw - 20, 54), Color(0.28, 0.2, 0.03, 0.95) if pode else Color(1, 1, 1, 0.06), 8,
			YEL if pode else LINE, 2 if pode else 1)
		DZUI.label(bn, Game.t("TEMPORADA %d ENCERRADA") % (_s - 1), Vector2(12, 5), 14, GREY, false, true)
		DZUI.cabe(DZUI.label(bn, Game.t("VOCÊ FICOU EM %dº") % pa, Vector2(12, 22), 22, YEL if pode else Color.WHITE, true), _lw - 44 - (122 if pode else 0), 0.75)
		if pode:
			var b := _btn(bn, Vector2(_lw - 20 - 122, 10), Vector2(112, 34), "COLETAR")
			DZUI.hit(b, func(): _coletar(_s - 1, pa))
		y += 62.0
	for i in 2:
		_txt(card, ["1º a 3º: skin lendária para sempre + Moedas DZ", "4º a 10º: dinheiro + skin lendária por alguns dias"][i],
			Vector2(14, y + i * 18), _lw - 28, 14, Color(0.88, 0.9, 0.94), false, false, 0.75)
	y += 44.0
	# as 10 caixas
	var gw := (_lw - 20.0 - 4 * 6.0) / 5.0
	var gh := (H - y - 10.0 - 6.0) / 2.0
	for i in RTS.FIXAS:
		var n := i + 1
		var col: Color = CX.RANK_COR[n]
		var meu := int(st.pos) == n
		var pode := int(st.pode) == n
		var tile := _box(card, Vector2(10 + (i % 5) * (gw + 6.0), y + (i / 5) * (gh + 6.0)), Vector2(gw, gh),
			Color(col.r * 0.16, col.g * 0.16, col.b * 0.16, 0.92), 8, YEL if pode else Color(col.r, col.g, col.b, 0.6 if meu else 0.25),
			2 if (pode or meu) else 1)
		tile.pivot_offset = tile.size * 0.5
		var s := minf(gw - 8.0, gh - 26.0)
		_img(tile, "res://assets/ui/ranking/caixa_%d.png" % n, Vector2((gw - s) * 0.5, 3), Vector2(s, s))
		if pode:
			var b := _btn(tile, Vector2(3, gh - 24), Vector2(gw - 6, 21), "COLETAR", 13)
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pu := tile.create_tween().set_loops()
			pu.tween_property(tile, "scale", Vector2.ONE * 1.06, 0.5).set_trans(Tween.TRANS_SINE)
			pu.tween_property(tile, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
		else:
			var nl := DZUI.label(tile, Game.t("%dº") % n, Vector2(0, gh - 23), 18, col.lightened(0.35) if n <= 3 else Color(0.92, 0.93, 0.95), true)
			nl.size = Vector2(gw, 22)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if meu and bool(st.fixo) and not pode:
			var lk := _box(tile, Vector2(gw - 22, 3), Vector2(19, 19), YEL, 10)
			DZUI.icon(lk, "lock" if int(st.got) == 0 else "check", Vector2(3, 3), 13, INK)
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		DZUI.hit(tile, func():
			if pode:
				_coletar(_s, n)
			else:
				_ajuda(), "toque" if pode else "abrir")

## guarda a caixa da colocação no inventário e mostra (ABRIR ou OK)
func _coletar(s: int, pos: int) -> void:
	var k := RTS.premiar(s, pos)
	if k == "":
		return
	_esq_sig = ""
	_monta_esq()
	load("res://scripts/caixa_tela.gd").ganhou(self, k, 1, func(_a):
		_esq_sig = ""
		_monta_esq())

# ---------------- direita: a tabela ao vivo ----------------
func _table() -> void:
	_tx = 16.0 + _lw + 16.0
	_tw = _vs.x - _tx - 16.0
	var top := Y_TEMP
	var panel := _box(root, Vector2(_tx, top), Vector2(_tw, _vs.y - top - 16), CARD, 12, LINE, 1)
	var C := _cols()
	for c in [["POSIÇÃO", C.pos, C.pos_w], ["JOGADOR", C.pic, 200.0], ["PATENTE", C.tier, C.tier_w], ["PONTOS", C.pts, C.pts_w]]:
		var l := DZUI.label(panel, c[0], Vector2(c[1] + 10, 10), 17, GREY, true)
		l.size = Vector2(c[2], 24)
		if c[0] == "POSIÇÃO" or c[0] == "PONTOS":
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box(panel, Vector2(10, 40), Vector2(_tw - 20, 1), LINE, 0)
	var sc := ScrollContainer.new()
	sc.position = Vector2(10, 46)
	sc.size = Vector2(_tw - 16, panel.size.y - 46 - 86)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	_list = Control.new()
	_list.custom_minimum_size = Vector2(_tw - 26, 0)
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(_list)
	# MEU RANKING (fixo embaixo)
	_me_bar = _box(panel, Vector2(8, panel.size.y - 80), Vector2(_tw - 16, 72), Color(0.2, 0.15, 0.04, 0.92), 10, YEL, 2)

func _cols() -> Dictionary:
	var W := _tw - 26.0
	return {"pos": 0.0, "pos_w": 64.0, "box": 66.0, "pic": 118.0, "name": 172.0, "tier": W - 320.0, "tier_w": 200.0,
		"pts": W - 112.0, "pts_w": 104.0}

## coloca as linhas nas colocações de agora; quem mudou de lugar desliza até o lugar novo (quem subiu acende)
func _fill(anim: bool) -> void:
	var n := mini(_ord.size(), MAX_ROWS)
	var vistos := {}
	var lw := _list.custom_minimum_size.x
	for i in n:
		var e: Dictionary = _ord[i]
		var id := String(e.id)
		vistos[id] = true
		var pos := int(e.pos)
		var y := (pos - 1) * (ROW_H + ROW_GAP)
		var mine := id == _me
		var r: Panel = _rows.get(id)
		if r == null:
			r = Panel.new()
			r.size = Vector2(lw, ROW_H)
			r.position = Vector2(0, y)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_list.add_child(r)
			_rows[id] = r
			if anim:
				r.modulate.a = 0.0
				r.create_tween().tween_property(r, "modulate:a", 1.0, 0.3)
		elif int(_row_pos.get(id, pos)) != pos:
			var subiu := pos < int(_row_pos.get(id, pos))
			var old = r.get_meta("tw", null)
			if old is Tween and (old as Tween).is_valid():
				(old as Tween).kill()
			if anim:
				if subiu:
					_list.move_child(r, -1)          # quem sobe passa por cima
				var tw := r.create_tween().set_parallel(true)
				tw.tween_property(r, "position:y", y, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				r.modulate = Color(1.5, 1.45, 1.2) if subiu else Color(0.8, 0.8, 0.8)
				tw.tween_property(r, "modulate", Color.WHITE, 0.8)
				r.set_meta("tw", tw)
			else:
				r.position.y = y
		var sig := "%d|%s|%d|%d|%s|%s" % [pos, e.n, int(e.p), int(e.pic), str(e.fixo), str(mine)]
		if String(_row_sig.get(id, "")) != sig:
			_row_sig[id] = sig
			for c in r.get_children():
				c.queue_free()
			_row(r, e, mine)
		_row_pos[id] = pos
	for id in _rows.keys():
		if not vistos.has(id):
			(_rows[id] as Node).queue_free()
			_rows.erase(id)
			_row_sig.erase(id)
			_row_pos.erase(id)
	_list.custom_minimum_size.y = n * (ROW_H + ROW_GAP)
	_fill_me()

func _row(r: Panel, e: Dictionary, mine: bool) -> void:
	var pos := int(e.pos)
	var top3 := pos <= 3
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	sb.anti_aliasing = true
	if mine:
		sb.bg_color = Color(0.32, 0.24, 0.05, 0.82)
		sb.border_color = YEL
		sb.set_border_width_all(2)
	elif top3:
		var mc: Color = MEDAL[pos - 1]
		sb.bg_color = Color(mc.r * 0.22, mc.g * 0.22, mc.b * 0.22, 0.92)
		sb.border_color = Color(mc.r, mc.g, mc.b, 0.45)
		sb.set_border_width_all(1)
	elif pos <= RTS.FIXAS:
		var rc: Color = CX.RANK_COR[pos]
		sb.bg_color = Color(rc.r * 0.12, rc.g * 0.12, rc.b * 0.12, 0.92)
		sb.border_color = Color(rc.r, rc.g, rc.b, 0.25)
		sb.set_border_width_all(1)
	else:
		sb.bg_color = Color(1, 1, 1, 0.05)
	# fundo opaco: quando uma linha passa por cima da outra (troca de lugar), o texto de baixo não aparece
	sb.bg_color = Color(CARD.r, CARD.g, CARD.b, 1.0).blend(sb.bg_color)
	r.add_theme_stylebox_override("panel", sb)
	_cells(r, e, mine, ROW_H)

## posição, caixa do lugar, foto, nome (com VAGA FIXA), patente e pontos
func _cells(r: Control, e: Dictionary, mine: bool, h: float) -> void:
	var C := _cols()
	var pos := int(e.get("pos", 0))
	var cy := h * 0.5
	if pos >= 1 and pos <= 3:
		_medal(r, Vector2(C.pos + C.pos_w * 0.5, cy), pos)
	else:
		var pl := DZUI.label(r, str(pos) if pos > 0 else "—", Vector2(C.pos, cy - 16), 24, Color.WHITE, true)
		pl.size = Vector2(C.pos_w, 32)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if pos >= 1 and pos <= RTS.FIXAS:
		_img(r, "res://assets/ui/ranking/caixa_%d.png" % pos, Vector2(C.box, cy - 23), Vector2(48, 46))
	var ps := 44.0
	_pic(r, Vector2(C.pic, cy - ps * 0.5), ps, int(e.get("pic", 0)), MEDAL[pos - 1] if pos >= 1 and pos <= 3 else (YEL if mine else Color(1, 1, 1, 0.25)))
	var nome := String(e.get("n", ""))
	if nome.strip_edges() == "":
		nome = String(e.get("id", "Jogador"))
	var fixo := bool(e.get("fixo", false))
	var nw := float(C.tier) - float(C.name) - 12.0
	var nl := _txt(r, nome, Vector2(C.name, cy - (24 if fixo else 15)), nw, 22, YEL if mine else Color.WHITE)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED              # nome de jogador
	if fixo:
		var tag := _box(r, Vector2(C.name, cy + 6), Vector2(92, 20), Color(YEL.r, YEL.g, YEL.b, 0.18), 10, Color(YEL.r, YEL.g, YEL.b, 0.7), 1)
		DZUI.icon(tag, "lock", Vector2(6, 3), 14, YEL)
		DZUI.label(tag, "VAGA FIXA", Vector2(23, 1), 13, YEL, true)
	var lv := RTS.nivel(int(e.get("p", 0)))
	_patente(r, Vector2(C.tier, cy - 22), 44, lv)
	_txt(r, RANKS.title(lv), Vector2(C.tier + 50, cy - 12), float(C.tier_w) - 50.0, 17, RANKS.color(lv).lightened(0.2))
	var pt := DZUI.label(r, _fmt(int(e.get("p", 0))), Vector2(C.pts, cy - 16), 24, Color.WHITE, true)
	pt.size = Vector2(C.pts_w, 32)
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## a minha linha, fixa embaixo da tabela
func _fill_me() -> void:
	var e := {}
	for x in _ord:
		if String(x.id) == _me:
			e = x
			break
	if e.is_empty():
		e = _eu()
	var sig := "%d|%s|%d|%d|%s" % [int(e.get("pos", 0)), e.n, int(e.p), int(e.pic), str(e.get("fixo", false))]
	if sig == _me_sig:
		return
	_me_sig = sig
	for c in _me_bar.get_children():
		c.queue_free()
	var cells := Control.new()
	cells.position = Vector2(2, 0)
	cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_me_bar.add_child(cells)
	_cells(cells, e, true, 72.0)
	var tag := _box(_me_bar, Vector2(14, -12), Vector2(124, 20), YEL, 4)
	var tl := DZUI.label(tag, "MEU RANKING", Vector2.ZERO, 14, INK, true)
	tl.size = Vector2(124, 20)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

## medalha do 1º, 2º e 3º: círculo de metal com louros e o número
func _medal(parent: Control, c: Vector2, n: int) -> void:
	var d := Control.new()
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.position = c - Vector2(30, 30)
	d.size = Vector2(60, 60)
	parent.add_child(d)
	var col: Color = MEDAL[n - 1]
	d.draw.connect(func():
		var o := Vector2(30, 30)
		for side in [-1.0, 1.0]:
			for k in 5:
				var a := deg_to_rad(110.0 + k * 26.0)
				var p := o + Vector2(cos(a) * side * -1.0, sin(a)) * 24.0
				var leaf := PackedVector2Array()
				for j in 8:
					var aa := TAU * j / 8.0
					leaf.append(p + Vector2(cos(aa) * 3.2, sin(aa) * 6.0).rotated(a * side))
				d.draw_colored_polygon(leaf, col.darkened(0.15))
		d.draw_circle(o, 19.0, col.darkened(0.45))
		d.draw_circle(o, 17.0, col)
		d.draw_circle(o + Vector2(-4, -5), 9.0, col.lightened(0.25))
		d.draw_arc(o, 17.0, 0, TAU, 32, col.darkened(0.5), 2.0, true)
		var f: Font = Game.font_title
		var s := str(n)
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		d.draw_string_outline(f, o + Vector2(-w * 0.5, 9), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 4, col.darkened(0.6))
		d.draw_string(f, o + Vector2(-w * 0.5, 9), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE))

# ---------------- "?" ----------------
## o que cada colocação ganha (só os prêmios: o usuário não quer textos de regras aqui)
func _ajuda() -> void:
	var m := DZUI.modal(self, "PRÊMIOS DO RANKING")
	for n in range(1, RTS.FIXAS + 1):
		var I := CX.info("rk%d" % n)
		_linha_ajuda(m.list, "res://assets/ui/ranking/caixa_%d.png" % n, Game.t("%dº LUGAR · %s") % [n, Game.tu(String(I.nome))], CX.conteudo(n),
			(CX.RANK_COR[n] as Color).lightened(0.2))

func _linha_ajuda(list: Control, img: String, t: String, v: String, col: Color) -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	p.add_child(hb)
	if img != "":
		var tr := TextureRect.new()
		tr.texture = load(img)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(56, 52)
		hb.add_child(tr)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)
	var a := Label.new()
	a.text = t
	a.add_theme_font_override("font", Game.font_title)
	a.add_theme_font_size_override("font_size", 20)
	a.add_theme_color_override("font_color", col)
	vb.add_child(a)
	var b := Label.new()
	b.text = v
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 16)
	vb.add_child(b)
	list.add_child(p)
