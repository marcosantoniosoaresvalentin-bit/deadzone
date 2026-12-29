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
const TEMA = preload("res://scripts/ui_tema.gd")
const MEDAL := [Color(1.0, 0.8, 0.25), Color(0.8, 0.84, 0.9), Color(0.86, 0.52, 0.28)]
const MAX_ROWS := 100
const ROW_H := 58.0
const ROW_GAP := 4.0
const AVISO_DIAS := 7          # a colocação final da temporada que acabou fica à mostra nos primeiros dias da nova
# coluna da esquerda (altura de cada cartão)
const Y_TEMP := 84.0
const H_TEMP := 98.0
const Y_PAT := 192.0
const H_PAT := 172.0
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
var _x0 := 16.0               # bordas úteis da tela (área segura do celular)
var _x1 := 1264.0
var _vazio: Control           # tabela quase vazia: troféu e quantos jogadores há (embaixo das linhas)
var _vazio_n: Label
var _vazio_c: Label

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
	root.theme = TEMA.tema()
	add_child(root)
	var area := TEMA.area_util(root, 16.0)
	_x0 = area.position.x
	_x1 = area.end.x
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
	TEMA.entrar(self)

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

func _box(parent: Control, pos: Vector2, sz: Vector2, caixa: StyleBox) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	p.add_theme_stylebox_override("panel", caixa)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

## texto que não passa da largura (corta com reticências); title = letra de título, senão Roboto (bold = mais forte)
## (encolhe < 1: antes de cortar, a letra diminui até esse tanto do tamanho — textos maiores em outras línguas)
func _txt(parent: Control, t: String, pos: Vector2, w: float, sz: int, col: Color, title := true, bold := false, encolhe := 1.0) -> Label:
	var l := TEMA.rotulo(parent, "", "titulo_secao" if title else ("corpo_forte" if bold else "corpo_medio"), col)
	l.add_theme_font_size_override("font_size", sz)
	l.position = pos
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size.x = w
	l.text = t
	if encolhe < 1.0:
		DZUI.cabe(l, w, encolhe)
	return l

func _pic(parent: Control, pos: Vector2, s: float, k: int, border: Color) -> void:
	var fr := _box(parent, pos, Vector2(s, s), TEMA.caixa_painel("escuro", {"borda": 2.0, "cor_borda": border,
		"cor_borda_base": border, "chanfros": [5, 0, 5, 0], "margens": [0, 0]}))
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

## faixa âmbar pequena com o texto (o COLETAR dentro da caixa do prêmio; o toque é da caixa inteira)
func _btn(parent: Control, pos: Vector2, sz: Vector2, t: String, fs := 18) -> Panel:
	var b := _box(parent, pos, sz, TEMA.caixa_tag(TEMA.AMBAR, {"chanfros": [6, 0, 6, 0], "margens": [0, 0]}))
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	var l := TEMA.rotulo(b, "", "botao", TEMA.TINTA)
	l.add_theme_font_size_override("font_size", fs)
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = t
	TEMA.caber(l, sz.x - 4)
	return b

## fundo neutro das telas de progressão: grafite com degradê e uma textura de chapa bem fraca
static func _caixa_fundo() -> StyleBox:
	return TEMA.caixa_painel("escuro", {"chanfros": [0, 0, 0, 0], "borda": 0.0, "cor_topo": Color("161b1e"),
		"cor_base": Color("0b0d0f"), "hachura": 11.0, "hachura_larg": 1.0, "cor_hachura": Color(1, 1, 1, 0.016),
		"brilho_cor": Color(0.43, 0.49, 0.25, 0.06), "brilho_alt": 0.55, "margens": [0, 0]})

func _backdrop() -> void:
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel", _caixa_fundo())
	root.add_child(bg)

## cabeçalho do tema: voltar, RANKING MUNDIAL (a segunda palavra em verde) e o "?"
func _header() -> void:
	var cab := TEMA.cabecalho(root, "RANKING", close)
	var hb: Control = cab.titulo.get_parent()
	var mund := TEMA.rotulo(hb, "", "titulo_tela", TEMA.VERDE_CLARO)
	mund.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mund.size_flags_vertical = Control.SIZE_FILL
	mund.text = "MUNDIAL"
	# "?": o que cada colocação ganha
	var help := Button.new()
	help.focus_mode = Control.FOCUS_NONE
	TEMA.estilizar_botao(help, "icone")
	help.custom_minimum_size = Vector2(52, 52)
	help.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	help.add_theme_font_override("font", TEMA.fonte_titulo())
	help.add_theme_font_size_override("font_size", 30)
	help.text = "?"
	DZUI.com_som(help, "abrir")
	help.pressed.connect(_ajuda)
	hb.add_child(help)

# ---------------- esquerda ----------------
## temporada: número e nome, quando acaba (com o tempo que falta, ao vivo) e quantos jogadores estão nela
func _card_temporada() -> void:
	var card := TEMA.painel(root, Vector2(_x0, Y_TEMP), Vector2(_lw, H_TEMP), "normal")
	var t := TEMA.rotulo(card, "", "titulo_secao", TEMA.VERDE_CLARO)
	t.add_theme_font_size_override("font_size", 26)
	t.position = Vector2(16, 6)
	t.text = Game.t("TEMPORADA %d") % _s
	var x := 16.0 + t.get_minimum_size().x + 10.0
	_txt(card, RTS.nome_temporada(_s).to_upper(), Vector2(x, 6), _lw - x - 14, 26, TEMA.TEXTO, true, false, 0.75)
	DZUI.icon(card, "clock", Vector2(16, 46), 18, TEMA.TEXTO_2)
	var d := Time.get_date_dict_from_unix_time(BP.EPOCH + _s * BP.SEASON_DAYS * 86400 - 1)
	var cd := TEMA.rotulo(card, "", "corpo_forte", TEMA.TEXTO)
	cd.add_theme_font_size_override("font_size", 16)
	cd.position = Vector2(42, 43)
	TS.live(cd, func(): return RTS.falta(), func(tm: String): return Game.t("Termina dia %02d/%02d · faltam %s") % [int(d.day), int(d.month), tm])
	DZUI.cabe(cd, _lw - 56, 0.75)
	DZUI.icon(card, "friends", Vector2(16, 70), 18, TEMA.TEXTO_2)
	_ativos_lbl = TEMA.rotulo(card, "", "corpo_forte", TEMA.TEXTO)
	_ativos_lbl.add_theme_font_size_override("font_size", 16)
	_ativos_lbl.position = Vector2(42, 67)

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
	if _vazio_n:
		_vazio_n.text = _ativos_lbl.text if _ativos_lbl else ""
		_vazio_c.visible = not _online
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
	var card := _box(_esq, Vector2(_x0, Y_PAT), Vector2(_lw, H_PAT), TEMA.caixa_painel("normal", {"faixa_lado": SIDE_LEFT,
		"faixa": 4.0, "cor_faixa": col}))
	var ic := 100.0
	_patente(card, Vector2(14, 14), ic, lv)
	var x := ic + 26.0
	var w := _lw - x - 14.0
	# colocação (canto de cima)
	var pos := int(st.pos)
	var ch := TEMA.rotulo(card, "", "titulo_secao", TEMA.TEXTO)
	ch.add_theme_font_size_override("font_size", 20)
	ch.text = ("#%d" % pos) if pos > 0 else "—"
	var cw := ch.get_minimum_size().x + 22.0
	var chip := _box(card, Vector2(_lw - 12 - cw, 10), Vector2(cw, 30), TEMA.caixa_tag(TEMA.OLIVA, {"chanfros": [8, 0, 8, 0], "margens": [0, 0]}))
	ch.reparent(chip, false)
	ch.position = Vector2.ZERO
	ch.size = Vector2(cw, 30)
	ch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ch.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_txt(card, "MINHA PATENTE", Vector2(x, 9), _lw - x - cw - 20, 15, TEMA.TEXTO_2, false, true, 0.8)
	var nm := _txt(card, RANKS.title(lv).to_upper(), Vector2(x, 30), _lw - x - 14, 30, col.lightened(0.15), true, false, 0.62)
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	nm.add_theme_constant_override("outline_size", 6)
	_txt(card, Game.t("%s PONTOS") % _fmt(p), Vector2(x, 68), w, 22, TEMA.TEXTO, true, false, 0.75)
	var pr := RTS.progresso(p)
	var bar := _box(card, Vector2(x, 102), Vector2(w, 10), TEMA.caixa_barra_fundo())
	_box(bar, Vector2.ZERO, Vector2(maxf(10.0, w * float(pr[2])), 10), TEMA.caixa_barra_cheia(col))
	if lv < RTS.MAX:
		_txt(card, Game.t("%s / %s até %s") % [_fmt(int(pr[0])), _fmt(int(pr[1])), RANKS.title(lv + 1)], Vector2(x, 113), w, 15, TEMA.TEXTO_2, false, false, 0.8)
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
	var strip := _box(card, Vector2(10, H_PAT - 38), Vector2(_lw - 20, 30), TEMA.caixa_tag(TEMA.VERDE, {"chanfros": [8, 0, 8, 0],
		"margens": [0, 0], "borda": 1.0, "cor_borda": Color(TEMA.VERDE_CLARO, 0.7)}) if hot else TEMA.caixa_painel("escuro"))
	var sl := TEMA.rotulo(strip, "", "titulo_secao" if hot else "corpo_forte", TEMA.VERDE_CLARO.lightened(0.15) if hot else TEMA.TEXTO_2)
	sl.add_theme_font_size_override("font_size", 17 if hot else 16)
	sl.size = Vector2(_lw - 20, 30)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sl.text = txt
	DZUI.cabe(sl, _lw - 24, 0.75)

## os prêmios por colocação (uma caixa para cada lugar); a minha vaga fixa tem o COLETAR
func _card_premios(st: Dictionary) -> void:
	var H := _vs.y - 16.0 - Y_PRE
	var card := TEMA.painel(_esq, Vector2(_x0, Y_PRE), Vector2(_lw, H), "normal")
	var fi := ColorRect.new()
	fi.color = TEMA.VERDE_CLARO
	fi.position = Vector2(14, 13)
	fi.size = Vector2(4, 22)
	fi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(fi)
	_txt(card, "PRÊMIOS POR COLOCAÇÃO", Vector2(26, 8), _lw - 40, 22, TEMA.TEXTO, true, false, 0.75)
	var y := 46.0
	# a colocação final da temporada que acabou
	var ant: Dictionary = st.ant
	if not ant.is_empty():
		var pa := int(ant.pos)
		var pode := pa <= RTS.FIXAS and int(ant.got) == 0
		var bn := _box(card, Vector2(10, y), Vector2(_lw - 20, 60), TEMA.caixa_painel("destaque", {"cor_faixa": TEMA.AMBAR,
			"sombra": 0.0}) if pode else TEMA.caixa_painel("escuro"))
		var tw := _lw - 48 - (124 if pode else 0)
		_txt(bn, Game.t("TEMPORADA %d ENCERRADA") % (_s - 1), Vector2(14, 5), tw, 15, TEMA.TEXTO_2, false, true, 0.75)
		_txt(bn, Game.t("VOCÊ FICOU EM %dº") % pa, Vector2(14, 24), tw, 24, TEMA.AMBAR_CLARO if pode else TEMA.TEXTO, true, false, 0.75)
		if pode:
			var b := TEMA.botao(bn, "COLETAR", func(): _coletar(_s - 1, pa), "principal", "", "toque")
			b.custom_minimum_size = Vector2.ZERO
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b.add_theme_font_size_override("font_size", 22)
			TEMA.caber(b, 108)
			b.position = Vector2(_lw - 20 - 122, 6)
			b.size = Vector2(112, 48)
		y += 68.0
	for i in 2:
		_txt(card, ["1º a 3º: skin lendária para sempre + Moedas DZ", "4º a 10º: dinheiro + skin lendária por alguns dias"][i],
			Vector2(14, y + i * 20), _lw - 28, 15, TEMA.TEXTO_2, false, false, 0.75)
	y += 48.0
	# as 10 caixas (o pódio com a cor da medalha; as outras em metal)
	var gw := (_lw - 20.0 - 4 * 6.0) / 5.0
	var gh := (H - y - 12.0 - 6.0) / 2.0
	for i in RTS.FIXAS:
		var n := i + 1
		var mc: Color = MEDAL[n - 1] if n <= 3 else TEMA.METAL
		var meu := int(st.pos) == n
		var pode := int(st.pode) == n
		var ex := {}
		if pode:
			ex = {"borda": 2.0, "cor_borda": TEMA.AMBAR, "cor_borda_base": Color(TEMA.AMBAR, 0.6)}
		var tile := _box(card, Vector2(10 + (i % 5) * (gw + 6.0), y + (i / 5) * (gh + 6.0)), Vector2(gw, gh),
			TEMA.caixa_card("selecionado" if meu and not pode else "normal", mc, ex))
		tile.pivot_offset = tile.size * 0.5
		var s := minf(gw - 8.0, gh - 28.0)
		_img(tile, "res://assets/ui/ranking/caixa_%d.png" % n, Vector2((gw - s) * 0.5, 4), Vector2(s, s))
		if pode:
			var b := _btn(tile, Vector2(3, gh - 26), Vector2(gw - 6, 23), "COLETAR", 14)
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pu := tile.create_tween().set_loops()
			pu.tween_property(tile, "scale", Vector2.ONE * 1.06, 0.5).set_trans(Tween.TRANS_SINE)
			pu.tween_property(tile, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
		else:
			var nl := _txt(tile, Game.t("%dº") % n, Vector2(0, gh - 27), gw, 19, mc.lightened(0.25) if n <= 3 else TEMA.TEXTO)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if meu and bool(st.fixo) and not pode:
			var lk := _box(tile, Vector2(gw - 23, 4), Vector2(19, 19), TEMA.caixa_tag(TEMA.VERDE_CLARO, {"chanfros": [5, 0, 5, 0], "margens": [0, 0]}))
			DZUI.icon(lk, "lock" if int(st.got) == 0 else "check", Vector2(3, 3), 13, TEMA.GRAFITE)
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		var h := DZUI.hit(tile, func():
			if pode:
				_coletar(_s, n)
			else:
				_ajuda(), "toque" if pode else "abrir")
		if not pode:
			TEMA.animar_toque(h, tile)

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
	_tx = _x0 + _lw + 16.0
	_tw = _x1 - _tx
	var top := Y_TEMP
	var panel := TEMA.painel(root, Vector2(_tx, top), Vector2(_tw, _vs.y - top - 16), "normal")
	# os nomes das colunas numa faixa escura
	_box(panel, Vector2(6, 6), Vector2(_tw - 12, 38), TEMA.caixa_painel("escuro", {"chanfros": [10, 0, 0, 0]}))
	var C := _cols()
	for c in [["POSIÇÃO", C.pos, C.pos_w], ["JOGADOR", C.pic, 200.0], ["PATENTE", C.tier, C.tier_w], ["PONTOS", C.pts, C.pts_w]]:
		var l := TEMA.rotulo(panel, "", "titulo_secao", TEMA.TEXTO_2)
		l.add_theme_font_size_override("font_size", 18)
		l.position = Vector2(c[1] + 10, 10)
		l.size = Vector2(c[2], 28)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if c[0] == "POSIÇÃO" or c[0] == "PONTOS":
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text = c[0]
		TEMA.caber(l, c[2])
	var sc := ScrollContainer.new()
	sc.position = Vector2(10, 50)
	sc.size = Vector2(_tw - 16, panel.size.y - 50 - 94)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	_list = Control.new()
	_list.custom_minimum_size = Vector2(_tw - 26, 0)
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(_list)
	# poucos jogadores na tabela: o troféu e quantos estão na temporada embaixo das linhas
	var lw := _tw - 26.0
	_vazio = Control.new()
	_vazio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vazio.size = Vector2(lw, 150)
	_list.add_child(_vazio)
	DZUI.icon(_vazio, "trophy", Vector2(lw * 0.5 - 32, 0), 64, Color(TEMA.METAL, 0.4))
	_vazio_n = TEMA.rotulo(_vazio, "", "titulo_secao", TEMA.TEXTO_2)
	_vazio_n.position = Vector2(0, 74)
	_vazio_n.size = Vector2(lw, 32)
	_vazio_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vazio_c = TEMA.rotulo(_vazio, "", "corpo_medio", TEMA.TEXTO_2)
	_vazio_c.position = Vector2(0, 110)
	_vazio_c.size = Vector2(lw, 26)
	_vazio_c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vazio_c.text = "Carregando ranking…"
	# MEU RANKING (fixo embaixo)
	_me_bar = _box(panel, Vector2(8, panel.size.y - 84), Vector2(_tw - 16, 74), TEMA.caixa_painel("normal", {"cor_topo": Color("2b3421"),
		"cor_base": Color("1d2317"), "borda": 2.0, "cor_borda": TEMA.VERDE_CLARO, "cor_borda_base": Color(TEMA.VERDE_CLARO, 0.6),
		"sombra": 0.0, "riscos": 0}))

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
	if _vazio:
		var livre := (_list.get_parent() as Control).size.y - n * (ROW_H + ROW_GAP)
		_vazio.visible = livre >= 170.0
		_vazio.position.y = n * (ROW_H + ROW_GAP) + maxf(16.0, (livre - 150.0) * 0.4)
	_fill_me()

func _row(r: Panel, e: Dictionary, mine: bool) -> void:
	r.add_theme_stylebox_override("panel", _caixa_linha(int(e.pos), mine))
	_cells(r, e, mine, ROW_H)

## fundo da linha, guardado por tipo (opaco: quando uma linha passa por cima da outra, o texto de baixo não aparece)
static func _caixa_linha(pos: int, mine: bool) -> StyleBox:
	var ex := {"cor_topo": Color("242a2e"), "cor_base": Color("1a1f22"), "sombra": 0.0, "riscos": 0,
		"chanfros": [10, 0, 10, 0], "margens": [0, 0], "cor_borda": Color(TEMA.METAL, 0.18)}
	if mine:
		ex.merge({"cor_topo": Color("2c3622"), "cor_base": Color("1f2618"), "borda": 2.0, "cor_borda": TEMA.VERDE_CLARO,
			"cor_borda_base": Color(TEMA.VERDE_CLARO, 0.6), "faixa_lado": SIDE_LEFT, "faixa": 4.0, "cor_faixa": TEMA.VERDE_CLARO}, true)
	elif pos >= 1 and pos <= 3:
		var mc: Color = MEDAL[pos - 1]
		ex.merge({"cor_topo": Color("2b3033"), "cor_base": Color("1d2225"), "cor_borda": Color(mc, 0.4),
			"faixa_lado": SIDE_LEFT, "faixa": 4.0, "cor_faixa": mc}, true)
	elif pos >= 1 and pos <= RTS.FIXAS:
		ex.merge({"faixa_lado": SIDE_LEFT, "faixa": 3.0, "cor_faixa": Color(TEMA.METAL, 0.6)}, true)
	return TEMA.caixa_painel("normal", ex)

## posição, caixa do lugar, foto, nome (com VAGA FIXA), patente e pontos
func _cells(r: Control, e: Dictionary, mine: bool, h: float) -> void:
	var C := _cols()
	var pos := int(e.get("pos", 0))
	var cy := h * 0.5
	if pos >= 1 and pos <= 3:
		_medal(r, Vector2(C.pos + C.pos_w * 0.5, cy), pos)
	else:
		var pl := TEMA.rotulo(r, "", "titulo_secao", TEMA.TEXTO)
		pl.position = Vector2(C.pos, cy - 17)
		pl.size = Vector2(C.pos_w, 34)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.text = str(pos) if pos > 0 else "—"
	if pos >= 1 and pos <= RTS.FIXAS:
		_img(r, "res://assets/ui/ranking/caixa_%d.png" % pos, Vector2(C.box, cy - 23), Vector2(48, 46))
	var ps := 44.0
	_pic(r, Vector2(C.pic, cy - ps * 0.5), ps, int(e.get("pic", 0)), MEDAL[pos - 1] if pos >= 1 and pos <= 3 else (TEMA.VERDE_CLARO if mine else Color(TEMA.METAL, 0.35)))
	var nome := String(e.get("n", ""))
	if nome.strip_edges() == "":
		nome = String(e.get("id", "Jogador"))
	var fixo := bool(e.get("fixo", false))
	var nw := float(C.tier) - float(C.name) - 12.0
	var nl := _txt(r, "", Vector2(C.name, cy - (26 if fixo else 14)), nw, 20, TEMA.VERDE_CLARO if mine else TEMA.TEXTO, false, true)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED              # nome de jogador
	nl.text = nome
	if fixo:
		var tag := _box(r, Vector2(C.name, cy + 5), Vector2(100, 21), TEMA.caixa_tag(TEMA.OLIVA, {"margens": [0, 0]}))
		DZUI.icon(tag, "lock", Vector2(6, 4), 13, TEMA.TEXTO)
		var tl := _txt(tag, "VAGA FIXA", Vector2(23, 0), 74, 14, TEMA.TEXTO, true, false, 0.8)
		tl.size.y = 21
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var lv := RTS.nivel(int(e.get("p", 0)))
	_patente(r, Vector2(C.tier, cy - 22), 44, lv)
	_txt(r, RANKS.title(lv), Vector2(C.tier + 50, cy - 13), float(C.tier_w) - 50.0, 18, RANKS.color(lv).lightened(0.2))
	var pt := TEMA.rotulo(r, "", "titulo_secao", TEMA.TEXTO)
	pt.position = Vector2(C.pts, cy - 17)
	pt.size = Vector2(C.pts_w, 34)
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pt.text = _fmt(int(e.get("p", 0)))
	TEMA.caber(pt, C.pts_w)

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
	_cells(cells, e, true, 74.0)
	var tag := _box(_me_bar, Vector2(14, -12), Vector2(136, 22), TEMA.caixa_tag(TEMA.VERDE_CLARO, {"chanfros": [6, 0, 6, 0], "margens": [0, 0]}))
	var tl := TEMA.rotulo(tag, "", "titulo_secao", TEMA.GRAFITE)
	tl.add_theme_font_size_override("font_size", 15)
	tl.size = Vector2(136, 22)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tl.text = "MEU RANKING"
	TEMA.caber(tl, 128)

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
	var j := TEMA.janela(self, "PRÊMIOS DO RANKING", 760.0)
	var w := minf(760.0, TEMA.area_util(root).size.x) - 56.0
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(w, clampf(_vs.y - 260.0, 240.0, 460.0))
	j.corpo.add_child(sc)
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(w - 14, 0)
	list.add_theme_constant_override("separation", 8)
	sc.add_child(list)
	for n in range(1, RTS.FIXAS + 1):
		var I := CX.info("rk%d" % n)
		_linha_ajuda(list, "res://assets/ui/ranking/caixa_%d.png" % n, Game.t("%dº LUGAR · %s") % [n, Game.tu(String(I.nome))], CX.conteudo(n),
			(MEDAL[n - 1] as Color).lightened(0.15) if n <= 3 else TEMA.TEXTO)
	var b := TEMA.botao(j.botoes, "FECHAR", j.fechar, "secundario", "", "fechar")
	b.custom_minimum_size.x = 200

func _linha_ajuda(list: Control, img: String, t: String, v: String, col: Color) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"margens": [12, 8]}))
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
	var a := TEMA.rotulo(vb, "", "titulo_secao", col)
	a.add_theme_font_size_override("font_size", 20)
	a.text = t
	var b := TEMA.rotulo(vb, "", "corpo_medio", TEMA.TEXTO_2)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 16)
	b.text = v
	list.add_child(p)
