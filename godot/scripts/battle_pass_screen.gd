## PASSE DE BATALHA (tela cheia, por cima do lobby). Regras em battle_pass.gd, itens em battle_pass_seasons.gd.
##  - topo: temporada, tempo até acabar, Moedas DZ, nível atual e X;
##  - ZONE PASS (grátis, ciano) em cima e DEAD PASS (pago, dourado e vermelho) embaixo: uma fileira de
##    cartões cada (só os níveis que têm prêmio), arrastando para os lados. Tocar em qualquer cartão (ou na próxima
##    recompensa) abre a JANELA DO PRÊMIO (_detalhe): o prêmio grande e claro, nome, tipo, o que é, quanto dura e o
##    botão do que dá para fazer (COLETAR, LIBERAR DEAD PASS ou OK); a faixa COLETAR do cartão liberado coleta direto;
##  - à esquerda do Dead Pass: COMPRAR (Moedas DZ) e, no nível 100 com o Zone Pass todo coletado, ATUALIZAR;
##  - embaixo: nível, barra de XP, comprar nível, coletar tudo e a próxima recompensa.
## Subindo de nível (partidas, missões ou compra) a tela mostra o NÍVEL novo com animação.
## Prêmio exclusivo do passe (skin de arma com "excl", gun_skin.gd: SCAR OSSUÁRIO no 197 da Temporada 1): cartão
## preto e vermelho com brilho que respira e a faixa EXCLUSIVO; coletado, aparece no VOCÊ GANHOU (premio.gd).
extends CanvasLayer

const BP := preload("res://scripts/battle_pass.gd")
const GunSkin := preload("res://scripts/gun_skin.gd")
const VehSkin := preload("res://scripts/veh_skin.gd")
const Outfit := preload("res://scripts/outfit.gd")
const EXR := Color(0.78, 0.1, 0.07)          # vermelho do cartão exclusivo
const Nuvem := preload("res://scripts/nuvem.gd")
const Conteudo := preload("res://scripts/conteudo.gd")
const NUVEM_AREA := Rect2(8, 40, 112, 86)     # a foto do prêmio no cartão (CW - 16 de largura)
const TEMA = preload("res://scripts/ui_tema.gd")
const ZONA := Color("a9bd70")                 # Zone Pass (grátis): o verde do jogo
const OURO := Color("d6a447")                 # Dead Pass (pago): ouro queimado
const OURO_ESC := Color("8a6420")
const CW := 128.0
const CH := 196.0
const GAP := 10.0

var lobby
var layer_at := 19
var root: Control
var _vs := Vector2(1280, 720)
var S: Dictionary                 # temporada
var _rows := {}                   # "zone"/"dead" -> {clip, content, scroll, cards: [{lv, c, ...}]}
var _drag := {}                   # linha sendo arrastada
var _time_lb: Label
var _time_w := 300.0          # espaço do tempo da temporada no cabeçalho (o que sobra ao lado do título)
var _time_fs := 18
var _lv_lb: Label
var _dz_lb: Label
var _big_lv: Label
var _xp_lb: Label
var _bar: Panel
var _bar_w := 0.0
var _next_ic: Control
var _next_lb: Label
var _dead_box: Control
var _all_btn: Button
var _buy_btn: Button
var _all_brilho: Control          # o brilho que corre no COLETAR TUDO (só quando tem o que coletar)
var _toast: Panel
var _t := 0.0
var _sec := 0.0
var _ov: Control                  # janela por cima (confirmação / nível novo)
var _det: Control                 # janela do prêmio (_detalhe)
var _next := {}                   # próxima recompensa (tocar nela abre a janela do prêmio)

func _ready() -> void:
	layer = layer_at
	_vs = get_viewport().get_visible_rect().size
	S = BP.season()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = TEMA.tema()
	add_child(root)
	if lobby:
		lobby.ui.visible = false
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = false
		if lobby.chat:
			lobby.chat.visible = false
	_build()
	_refresh()
	_jump_rows()
	for tr in _rows:
		_near(tr)
	TEMA.entrar(self)
	var B := BP.data()
	if BP.level() > int(B.get("seen", 1)):
		_level_up(BP.level())

func close() -> void:
	if lobby:
		lobby.ui.visible = true
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = true
		if lobby.chat:
			lobby.chat.visible = true
		lobby._refresh()
	queue_free()

# ---------------- peças ----------------
func _sb(col: Color, r := 6, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(r)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.anti_aliasing = true
	return sb

func _panel(parent: Control, pos: Vector2, sz: Vector2, sb: StyleBox) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p

func _label(parent: Control, t: String, pos: Vector2, sz: int, col := Color.WHITE, title := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", TEMA.fonte_titulo() if title else TEMA.fonte_corpo(500))
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = pos
	parent.add_child(l)
	return l

func _tex(parent: Control, tex: Texture2D, pos: Vector2, sz: Vector2, col := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = pos
	t.size = sz
	t.modulate = col
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

## botão do tema (tipo: "principal" = âmbar das ações, "secundario"); o texto fica no filho "L" (o _refresh troca)
func _button(parent: Control, pos: Vector2, sz: Vector2, txt: String, tipo: String, cb: Callable, fs := 20, som := "toque") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	TEMA.estilizar_botao(b, tipo)
	b.custom_minimum_size = Vector2.ZERO
	b.position = pos
	b.size = sz
	DZUI.com_som(b, som)
	b.pressed.connect(cb)
	parent.add_child(b)
	var l := _label(b, txt, Vector2.ZERO, fs, TEMA.TINTA if tipo == "principal" else TEMA.TEXTO)
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.name = "L"
	if txt != "":
		TEMA.caber(l, sz.x - 12)
	return b

func _diamond(parent: Control, c: Vector2, r: float, col: Color) -> void:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	p.color = col
	parent.add_child(p)
	var q := Polygon2D.new()
	var r2 := r * 0.45
	q.polygon = PackedVector2Array([c + Vector2(0, -r2), c + Vector2(r2, 0), c + Vector2(0, r2), c + Vector2(-r2, 0)])
	q.color = TEMA.GRAFITE_2
	parent.add_child(q)

## ícone de cada prêmio
static func icon_of(R: Dictionary) -> Array:
	var t := String(R.t)
	match t:
		"din":
			return [load("res://assets/ui/loja/din_%d.png" % clampi(int(log(float(R.n) / 400.0) / log(2.0)), 0, 4)), Color.WHITE]
		"caixa":
			return [load(BP.box_icon(String(R.id))), Color.WHITE]
		"cartao":
			return [load(preload("res://scripts/cartoes.gd").icone(String(R.get("ct", "sala")))), Color.WHITE]
		"capacete":
			return [load("res://assets/icons/loot/capacete3.png"), BP.RAR_COL[R.rar].lightened(0.35)]
		"colete":
			return [load("res://assets/icons/loot/colete3.png"), BP.RAR_COL[R.rar].lightened(0.35)]
		"mochila":
			return [load("res://assets/icons/loot/mochila3.png"), BP.RAR_COL[R.rar].lightened(0.35)]
		"paraquedas", "pintura":
			var ic: String = preload("res://scripts/veh_skin.gd").bp_icon(String(R.get("id", "")))
			if ic != "" and ResourceLoader.exists(ic):
				return [load(ic), Color.WHITE]
		"arma":
			var gic: String = preload("res://scripts/gun_skin.gd").bp_icon(String(R.get("id", "")))
			if gic != "" and ResourceLoader.exists(gic):
				return [load(gic), Color.WHITE]
		"camiseta", "calca", "conjunto":
			var oid: String = preload("res://scripts/outfit.gd").by_bp(String(R.get("id", "")))
			var oic := "res://assets/outfit/%s_icone.png" % oid
			if oid != "" and ResourceLoader.exists(oic):
				return [load(oic), Color.WHITE]
		"gesto":
			var EMO = load("res://scripts/emotes.gd")
			var eid: String = EMO.by_bp(String(R.get("id", "")))
			if eid != "":
				return [load(String(EMO.LIST[eid].icon)), Color.WHITE]
		"pet":
			var PT = load("res://scripts/pets.gd")
			var pic := String(PT.ICONE.get(String(R.get("pet", "")), ""))
			if pic != "" and ResourceLoader.exists(pic):
				return [load(pic), Color.WHITE]
	var svg: String = {"xp": "star", "titulo": "id", "emblema": "medal", "chaveiro": "rarity", "spray": "paint",
		"gesto": "gesture", "skin": "soldier", "mascara": "mask", "paraquedas": "burst", "pintura": "car", "camiseta": "shirt", "calca": "pants", "conjunto": "hanger", "arma": "gun"}.get(t, "gift")
	var col: Color = ZONA if t == "xp" else BP.RAR_COL[R.rar].lightened(0.2)
	return [load("res://assets/icons/%s.svg" % svg), col]

## nome do prêmio na tela: roupa do passe com versão de cada personagem mostra a que serve no personagem escolhido
static func _nome(R: Dictionary) -> String:
	match String(R.get("t", "")):
		"camiseta", "calca", "conjunto":
			var o := Outfit.by_bp(String(R.get("id", "")))
			if o != "":
				return String(Outfit.info(o).get("name", R.get("name", "")))
	return String(R.get("name", ""))

static func sub_of(R: Dictionary) -> String:
	match String(R.t):
		"din", "xp":
			return BP.TYPE_NAME[R.t] if String(R.t) == "xp" else ""
		"caixa":
			return BP.RAR_NAME[R.rar]
	# a ordem muda com a língua (EPIC OUTFIT): a tradução de "{tipo} {rar}" decide
	return Game.t("{tipo} {rar}").format({"tipo": Game.t(String(BP.TYPE_NAME[R.t])), "rar": Game.t(String(BP.RAR_NAME[R.rar]))})

# ---------------- montagem ----------------
func _build() -> void:
	var W := _vs.x
	var H := _vs.y
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel", _caixa_fundo())
	root.add_child(bg)
	var area := TEMA.area_util(root, 8.0)
	var x0 := area.position.x
	var aw := area.size.x
	var top := TEMA.ALT_CABECALHO + 8.0
	var bot_h := 124.0
	var row_h := (H - top - bot_h - 8.0 - 8.0 - 8.0) / 2.0
	# ---- topo: o cabeçalho do jogo (voltar fecha a tela, como o X de antes) ----
	var cab := TEMA.cabecalho(root, Game.t("TEMPORADA %d: %s") % [int(S.n), Game.t(String(S.name))], close)
	var dir: HBoxContainer = cab.direita
	var ck := TextureRect.new()
	ck.texture = load("res://assets/icons/clock.svg")
	ck.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ck.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ck.custom_minimum_size = Vector2(24, 24)
	ck.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ck.modulate = TEMA.TEXTO_2
	ck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dir.add_child(ck)
	_time_lb = TEMA.rotulo(dir, "", "corpo_forte", TEMA.TEXTO_2)
	_time_lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_time_lb.clip_text = true
	_time_lb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_time_fs = _time_lb.get_theme_font_size("font_size")
	var esp := Control.new()
	esp.custom_minimum_size.x = 6
	esp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dir.add_child(esp)
	var chip := TEMA.chip_moeda(dir, load("res://assets/ui/moeda_dz_loja.png"), "0", Callable(), 150.0)
	_dz_lb = chip.valor
	_lv_lb = TEMA.rotulo(dir, "", "titulo_secao", ZONA)
	_lv_lb.add_theme_font_size_override("font_size", 30)
	_lv_lb.custom_minimum_size.x = 118
	_lv_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lv_lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lv_lb.text = "NÍV. 1"
	TEMA.caber(cab.titulo, maxf(260.0, W - 700.0))
	# o resto da linha: relógio, moeda (150), nível (118), separações e margens; o bloco do título tem voltar + recuo
	_time_w = maxf(150.0, W - 378.0 - (minf(DZUI.largura(cab.titulo), maxf(260.0, W - 700.0)) + 52.0 + 16.0 + 70.0))
	# ---- trilhas ----
	_track_panel("zone", Vector2(x0, top), Vector2(aw, row_h))
	_track_panel("dead", Vector2(x0, top + row_h + 8.0), Vector2(aw, row_h))
	# ---- barra embaixo: nível, XP, comprar nível, coletar tudo, missões e a próxima recompensa ----
	var bb := TEMA.painel(root, Vector2(x0, H - bot_h - 8.0), Vector2(aw, bot_h), "elevado")
	DZUI.cabe(_label(bb, "NÍVEL", Vector2(24, 12), 18, TEMA.TEXTO_2), 120, 0.7)
	_big_lv = _label(bb, "1", Vector2(22, 30), 64, TEMA.TEXTO)
	_panel(bb, Vector2(150, 16), Vector2(1, bot_h - 32), _sb(Color(TEMA.METAL, 0.3), 0))
	var bx := 176.0
	var nx := aw - 346.0
	_bar_w = nx - 24.0 - bx
	_xp_lb = _label(bb, "", Vector2(bx, 8), 22, TEMA.TEXTO)
	var trilho := _panel(bb, Vector2(bx, 44), Vector2(_bar_w, 14), TEMA.caixa_barra_fundo())
	_bar = _panel(trilho, Vector2.ZERO, Vector2(10, 14), TEMA.caixa_barra_cheia(ZONA))
	_buy_btn = _button(bb, Vector2(bx, 66), Vector2(232, 48), "", "secundario", _ask_level, 19, "abrir")
	_all_btn = _button(bb, Vector2(bx + 244, 66), Vector2(252, 48), "", "principal", _claim_all, 19, "")
	_all_brilho = TEMA.brilho_corrida(_all_btn)
	var mb := _button(bb, Vector2(bx + 508, 66), Vector2(176, 48), "MISSÕES", "secundario", _missions, 19, "abrir")
	var ml: Label = mb.get_node("L")
	ml.position.x = 40
	ml.size.x = 176 - 50
	TEMA.caber(ml, 176 - 56)
	_tex(mb, load("res://assets/icons/missions.svg"), Vector2(14, 12), Vector2(24, 24), ZONA)
	_panel(bb, Vector2(nx - 14, 16), Vector2(1, bot_h - 32), _sb(Color(TEMA.METAL, 0.3), 0))
	DZUI.cabe(_label(bb, "PRÓXIMA RECOMPENSA", Vector2(nx, 12), 18, TEMA.TEXTO_2), 206, 0.7)
	_next_lb = _label(bb, "", Vector2(nx, 40), 18, ZONA)
	_quebra(_next_lb)
	_next_lb.clip_text = true
	_next_lb.size = Vector2(206, 70)
	var nb := Control.new()
	nb.position = Vector2(aw - 16 - 112, 10)
	nb.size = Vector2(112, bot_h - 20)
	nb.pivot_offset = nb.size * 0.5
	nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bb.add_child(nb)
	_next_ic = _panel(nb, Vector2.ZERO, nb.size, TEMA.caixa_card("normal", TEMA.METAL))
	# tocar na próxima recompensa também abre a janela do prêmio
	var nh := DZUI.hit(nb, func():
		if not _next.is_empty():
			DZUI.som("abrir")
			_detalhe(String(_next.tr), int(_next.lv)), "")
	TEMA.animar_toque(nh, nb)
	# aviso de prêmio
	_toast = _panel(root, Vector2(W * 0.5 - 270, H - bot_h - 8.0 - 84.0), Vector2(540, 70), TEMA.caixa_janela())
	var tl := _label(_toast, "", Vector2(72, 0), 19, TEMA.TEXTO, false)
	tl.add_theme_font_override("font", TEMA.fonte_corpo(700))
	tl.name = "L"
	_quebra(tl)
	tl.size = Vector2(450, 70)
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ti := _tex(_toast, null, Vector2(14, 11), Vector2(48, 48))
	ti.name = "I"
	_toast.visible = false

## fundo neutro: grafite com degradê e uma textura de chapa bem fraca
static func _caixa_fundo() -> StyleBox:
	return TEMA.caixa_painel("escuro", {"chanfros": [0, 0, 0, 0], "borda": 0.0, "cor_topo": Color("161b1e"),
		"cor_base": Color("0b0d0f"), "hachura": 11.0, "hachura_larg": 1.0, "cor_hachura": Color(1, 1, 1, 0.016),
		"brilho_cor": Color(0.43, 0.49, 0.25, 0.06), "brilho_alt": 0.55, "margens": [0, 0]})

## painel da trilha: o Zone Pass com a faixa verde; o Dead Pass (pago) com a moldura e o filete de ouro queimado
static func _caixa_trilha(dead: bool) -> StyleBox:
	if dead:
		return TEMA.caixa_painel("normal", {"faixa_lado": SIDE_LEFT, "faixa": 4.0, "cor_faixa": OURO, "borda": 1.5,
			"cor_borda": Color(OURO, 0.75), "cor_borda_base": Color(OURO_ESC, 0.6), "cor_filete": Color("f3d48a", 0.4),
			"filete_brilho": 10.0, "brilho_cor": Color(OURO, 0.08), "brilho_alt": 0.5})
	return TEMA.caixa_painel("normal", {"faixa_lado": SIDE_LEFT, "faixa": 4.0, "cor_faixa": ZONA})

## o cartão de cada estado (0/3 bloqueado, 1 liberado: a faixa COLETAR já marca, 2 coletado: apagado); o exclusivo em vermelho
static func _caixa_cartao(st: int, rc: Color, ex: bool) -> StyleBox:
	var cor: Color = EXR if ex else rc
	var extra := {}
	if ex:
		extra = {"cor_topo": Color("2b100d"), "cor_base": Color("150807")}
	if st == 2:
		return TEMA.caixa_card("desabilitado", cor, extra)
	if st == 0 or st == 3:
		return TEMA.caixa_card("bloqueado", cor, extra)
	return TEMA.caixa_card("normal", cor, extra)

## faixa do nível no alto do cartão: na cor da trilha quando o jogador já chegou nele
static func _caixa_nivel(dead: bool, chegou: bool) -> StyleBox:
	if chegou:
		return TEMA.caixa_tag(OURO if dead else ZONA, {"chanfros": [10, 0, 0, 0], "margens": [0, 0]})
	return TEMA.caixa_painel("escuro", {"chanfros": [10, 0, 0, 0], "margens": [0, 0]})

static func _caixa_foto(rc: Color) -> StyleBox:
	return TEMA.caixa_painel("escuro", {"chanfros": [8, 0, 8, 0], "brilho_cor": Color(rc, 0.24), "brilho_alt": 0.75,
		"cor_borda": Color(rc, 0.25), "margens": [0, 0]})

static func _caixa_sombra() -> StyleBox:
	return TEMA.caixa_painel("escuro", {"chanfros": [12, 0, 12, 0], "cor_topo": Color(0.02, 0.025, 0.03, 0.5),
		"cor_base": Color(0.02, 0.025, 0.03, 0.5), "borda": 0.0, "margens": [0, 0]})

## degradê na ponta da fileira (mostra que ela continua); não segura o toque
func _fade(parent: Control, pos: Vector2, sz: Vector2, esquerda: bool) -> TextureRect:
	var f := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	var cor := Color("191d20")
	gr.set_color(0, Color(cor, 0.95) if esquerda else Color(cor, 0.0))
	gr.set_color(1, Color(cor, 0.0) if esquerda else Color(cor, 0.95))
	gt.gradient = gr
	gt.width = 32
	gt.height = 4
	f.texture = gt
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.stretch_mode = TextureRect.STRETCH_SCALE
	f.position = pos
	f.size = sz
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(f)
	return f

func _track_panel(tr: String, pos: Vector2, sz: Vector2) -> void:
	var dead := tr == "dead"
	var acc := OURO if dead else ZONA
	var p := _panel(root, pos, sz, _caixa_trilha(dead))
	DZUI.cabe(_label(p, "DEAD PASS" if dead else "ZONE PASS", Vector2(22, 8), 34, acc.lightened(0.1)), 176, 0.7)
	_diamond(p, Vector2(32, 70), 10, acc)
	DZUI.cabe(_label(p, "TRILHA PREMIUM" if dead else "TRILHA GRATUITA", Vector2(50, 58), 18, acc), 150, 0.7)
	var cnt := _label(p, "", Vector2(22, 88), 16, TEMA.TEXTO_2, false)
	cnt.name = "Cnt"
	if dead:
		_dead_box = Control.new()
		_dead_box.position = Vector2(18, sz.y - 84)
		_dead_box.size = Vector2(176, 72)
		_dead_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(_dead_box)
	else:
		_label(p, "NÍVEIS 1 A 100", Vector2(22, sz.y - 36), 16, TEMA.TEXTO_2, false)
	var clip := Control.new()
	clip.position = Vector2(206, (sz.y - CH) * 0.5)
	clip.size = Vector2(sz.x - 206 - 14, CH)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_STOP
	p.add_child(clip)
	var content := Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(content)
	# onde a trilha está agora: a linha entre o último nível alcançado e o próximo (o _refresh põe no lugar)
	var mk := ColorRect.new()
	mk.color = Color(acc, 0.9)
	mk.size = Vector2(4, CH)
	mk.visible = false
	mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(mk)
	var keys: Array = (S[tr] as Dictionary).keys()
	keys.sort()
	# cada cartão só é montado quando chega perto da parte visível da fileira (_near): abrir a tela não monta os 200
	var cards := []
	for i in keys.size():
		cards.append({"lv": int(keys[i]), "tr": tr, "i": i, "st": -1})
	content.size = Vector2(keys.size() * (CW + GAP), CH)
	# degradês nas pontas: a fileira continua (arrasta para o lado); o _process mostra só onde tem mais
	var fr := _fade(p, Vector2(clip.position.x + clip.size.x - 44.0, clip.position.y), Vector2(44, CH), false)
	var fl := _fade(p, clip.position, Vector2(44, CH), true)
	var R := {"clip": clip, "content": content, "scroll": 0.0, "vel": 0.0, "cards": cards, "panel": p,
		"max": maxf(0.0, content.size.x - clip.size.x), "mk": mk, "fl": fl, "fr": fr}
	_rows[tr] = R
	clip.gui_input.connect(func(ev): _row_input(tr, ev))

func _card(parent: Control, tr: String, lv: int, pos: Vector2) -> Dictionary:
	var dead := tr == "dead"
	var R: Dictionary = S[tr][lv]
	var ex := _excl(R)
	var rc: Color = BP.RAR_COL[R.rar]
	var c := _panel(parent, pos, Vector2(CW, CH), _caixa_cartao(0, rc, ex != ""))
	# o nível no alto do cartão (na cor da trilha quando o jogador já chegou nele: _state)
	var head := _panel(c, Vector2(2, 2), Vector2(CW - 4, 30), _caixa_nivel(dead, false))
	var hl := _label(head, str(lv), Vector2.ZERO, 24, TEMA.TEXTO_3)
	hl.size = Vector2(CW - 4, 30)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# fundo do ícone na luz da raridade
	var well := _panel(c, Vector2(8, 40), Vector2(CW - 16, 86), _caixa_foto(rc))
	var band: Panel = null
	var glow: TextureRect = null
	if ex != "":
		# exclusivo: brilho vermelho atrás da foto (respira em _process)
		glow = TextureRect.new()
		var gt := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.set_color(0, Color(EXR.r, EXR.g, EXR.b, 0.75))
		gr.set_color(1, Color(EXR.r, EXR.g, EXR.b, 0.0))
		gt.gradient = gr
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		glow.texture = gt
		glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glow.position = Vector2(4, 36)
		glow.size = Vector2(CW - 8, 94)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(glow)
	var IC: Array = icon_of(R)
	var ic := _tex(c, IC[0], Vector2(20, 44), Vector2(CW - 40, 78), IC[1])
	if ex != "":
		ic.position = Vector2(10, 42)
		ic.size = Vector2(CW - 20, 64)
		band = _panel(c, Vector2(2, 106), Vector2(CW - 4, 20), TEMA.caixa_tag(EXR, {"chanfros": [0, 0, 0, 0], "margens": [0, 0]}))
		var bl := _label(band, ex, Vector2.ZERO, 14, Color(1.0, 0.9, 0.85))
		bl.size = Vector2(CW - 4, 20)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(bl, CW - 10, 0.93)
	var nm := _label(c, Game.tu(_nome(R)), Vector2(4, 128), 15, TEMA.TEXTO, false)
	nm.add_theme_font_override("font", TEMA.fonte_corpo(700))
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size = Vector2(CW - 8, 38)
	nm.size = Vector2(CW - 8, 38)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.add_theme_constant_override("line_spacing", -3)
	DZUI.cabe_bloco(nm, 40, 0.87)
	if nm.get_line_count() > 2:
		# nome comprido (outras línguas) que ainda pede 3 linhas: a foto encolhe 12 e o nome sobe, para a faixa
		# COLETAR (embaixo) não cobrir a última linha; mais que isso termina em "…"
		var d := 12.0
		well.size.y -= d
		ic.size.y -= d
		if band:
			band.position.y -= d
		if glow:
			glow.size.y -= d
		nm.position.y -= d
		nm.custom_minimum_size.y += d
		nm.size.y += d
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var sb := _label(c, sub_of(R), Vector2(4, 168), 13, rc.lightened(0.3), false)
	sb.add_theme_font_override("font", TEMA.fonte_corpo(700))
	sb.size = Vector2(CW - 8, 20)
	sb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(sb, CW - 8, 1.0)
	# estados (trancado: só o cadeado pequeno no canto; a foto do prêmio fica à mostra)
	var lock := _panel(c, Vector2(CW - 34, 38), Vector2(28, 28), TEMA.caixa_painel("escuro", {"chanfros": [6, 0, 6, 0],
		"cor_borda": Color(TEMA.METAL_CLARO, 0.45)}))
	_tex(lock, load("res://assets/icons/lock.svg"), Vector2(6, 6), Vector2(16, 16), TEMA.TEXTO)
	var shade := _panel(c, Vector2.ZERO, Vector2(CW, CH), _caixa_sombra())
	var chk := _panel(c, Vector2(CW - 34, 38), Vector2(28, 28), TEMA.caixa_tag(TEMA.VERDE_CLARO, {"chanfros": [6, 0, 6, 0], "margens": [0, 0]}))
	_tex(chk, load("res://assets/icons/check.svg"), Vector2(5, 5), Vector2(18, 18), TEMA.GRAFITE)
	# liberado: a faixa COLETAR embaixo; tocar nela coleta direto (_tap). Grafite com letra âmbar: o âmbar cheio
	# fica só no COLETAR TUDO (a ação principal da tela)
	var strip := _panel(c, Vector2(4, CH - 32), Vector2(CW - 8, 28), TEMA.caixa_tag(TEMA.CHUMBO_2, {"chanfros": [8, 0, 8, 0],
		"margens": [0, 0], "borda": 1.5, "cor_borda": Color(TEMA.AMBAR, 0.9), "cor_borda_base": Color(TEMA.AMBAR_ESC, 0.9)}))
	var stl := _label(strip, "COLETAR", Vector2.ZERO, 18, TEMA.AMBAR_CLARO)
	stl.size = Vector2(CW - 8, 28)
	stl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(stl, CW - 14, 0.75)
	# skin ainda não baixada: a nuvem no meio da foto (só mostra; baixa pela janela do prêmio, _detalhe)
	var nv = Nuvem.no_cartao(c, NUVEM_AREA, Conteudo.do_passe(R), Callable(), 40.0, false)
	lock.move_to_front()          # o cadeado por cima da nuvem
	return {"lv": lv, "tr": tr, "c": c, "ic": ic, "lock": lock, "shade": shade, "chk": chk, "strip": strip, "sub": sb, "nv": nv,
		"ex": ex != "", "glow": glow, "head": head, "hl": hl}

## prêmio exclusivo do passe (skin de arma com "excl", gun_skin.gd): o texto da faixa ("" = não é)
static func _excl(R: Dictionary) -> String:
	if String(R.get("t", "")) != "arma":
		return ""
	return GunSkin.excl_tag(GunSkin.by_bp(String(R.get("id", ""))))

## coletou o exclusivo: o VOCÊ GANHOU com a skin (EQUIPAR ou OK); depois, fim (as caixas, se tiver)
func _reveal(list: Array, fim: Callable) -> bool:
	for r in list:
		if String(r.get("t", "")) == "cartao":
			load("res://scripts/premio.gd").mostrar(self, {"tipo": "cartao", "id": String(r.get("ct", "sala")), "dias": int(r.get("dias", 0))},
				func(_a): fim.call())
			return true
		if String(r.get("t", "")) == "pet":
			load("res://scripts/premio.gd").mostrar(self, {"tipo": "pet", "id": String(r.get("pet", "aguia_fogo")), "dias": int(r.get("dias", 0))},
				func(_a): fim.call())
			return true
		if _excl(r) != "":
			load("res://scripts/premio.gd").mostrar(self, {"tipo": "arma", "id": GunSkin.by_bp(String(r.id)), "dias": 0},
				func(_a): fim.call())
			return true
	return false

# ---------------- estado ----------------
func _refresh() -> void:
	var B := BP.data()
	var li := BP.level_info()
	var lv := int(li[0])
	_lv_lb.text = Game.t("NÍV. %d") % lv
	_big_lv.text = str(lv)
	_dz_lb.text = BP._num(int(Game.profile.get("dz", 0)))
	var maxed := lv >= BP.cap()
	_xp_lb.text = ("NÍVEL MÁXIMO" if lv >= BP.MAX_LV else (Game.t("%s / %s XP") % [BP._num(int(li[1])), BP._num(int(li[2]))])) if not maxed or lv >= BP.MAX_LV else "NÍVEL 100  ·  ATUALIZE PARA O DEAD PASS"
	var k := 1.0 if maxed else clampf(float(li[1]) / float(li[2]), 0.0, 1.0)
	_bar.size.x = maxf(6.0, _bar_w * k)
	_bar.add_theme_stylebox_override("panel", TEMA.caixa_barra_cheia(OURO if lv > BP.MAX_ZONE else ZONA))
	for tr in _rows:
		var got := 0
		var marca := -1
		var cards: Array = _rows[tr].cards
		for i in cards.size():
			var cd: Dictionary = cards[i]
			_state(cd)
			if int(cd.st) == 2:
				got += 1
			if marca < 0 and int(cd.lv) > lv:
				marca = i
		var cn: Label = (_rows[tr].panel as Control).get_node("Cnt")
		cn.text = Game.t("%d de %d coletados") % [got, cards.size()]
		# a linha de onde a trilha está: entre o último nível alcançado e o próximo
		var mk: Control = _rows[tr].mk
		mk.visible = marca > 0
		if marca > 0:
			mk.position.x = marca * (CW + GAP) - GAP * 0.5 - 2.0
	# Dead Pass: comprar / atualizar / ativo
	for ch in _dead_box.get_children():
		ch.queue_free()
	if not bool(B.dead):
		var b := _button(_dead_box, Vector2(0, 12), Vector2(176, 60), "", "principal", _ask_dead, 22, "abrir")
		var L: Label = b.get_node("L")
		L.text = "COMPRAR"
		L.position.y = -11
		TEMA.caber(L, 164)
		var pr := _label(b, BP._num(BP.DEAD_PRICE), Vector2(74, 29), 19, TEMA.TINTA)
		pr.size = Vector2(70, 26)
		_tex(b, load("res://assets/ui/moeda_dz_loja.png"), Vector2(46, 31), Vector2(22, 22))
	elif BP.can_upgrade():
		var b2 := _button(_dead_box, Vector2(0, 12), Vector2(176, 60), "ATUALIZAR", "principal", _upgrade, 24, "confirmar")
		b2.set_meta("pulse", true)
	elif not bool(B.upg):
		_ativo(_dead_box, "Libera no nível 100")
	else:
		_ativo(_dead_box, "NÍVEIS 101 A 200")
	# botões de baixo (sem nada para fazer: o estado desabilitado do tema)
	var can_lv := lv < BP.cap()
	var bl: Label = _buy_btn.get_node("L")
	bl.add_theme_font_size_override("font_size", 19)
	bl.text = Game.t("+1 NÍVEL  ·  %d DZ") % BP.LEVEL_PRICE
	TEMA.caber(bl, bl.size.x - 12)
	_buy_btn.disabled = not can_lv
	bl.add_theme_color_override("font_color", TEMA.TEXTO if can_lv else TEMA.TEXTO_3)
	var n := BP.claimable()
	var al: Label = _all_btn.get_node("L")
	al.add_theme_font_size_override("font_size", 19)
	al.text = Game.t("COLETAR TUDO (%d)") % n
	TEMA.caber(al, al.size.x - 12)
	_all_btn.disabled = n == 0
	al.add_theme_color_override("font_color", TEMA.TINTA if n > 0 else TEMA.TEXTO_3)
	_all_brilho.modulate.a = 1.0 if n > 0 else 0.0   # o laço do brilho mexe em visible; modulate fica só aqui
	# próxima recompensa
	for ch in _next_ic.get_children():
		ch.queue_free()
	var nxt := _next_reward(lv)
	_next = nxt
	if nxt.is_empty():
		_next_lb.text = "TUDO LIBERADO"
		_next_lb.add_theme_color_override("font_color", TEMA.VERDE_CLARO)
		_next_lb.add_theme_font_size_override("font_size", 18)
		_tex(_next_ic, load("res://assets/icons/check.svg"), (_next_ic.size - Vector2(44, 44)) * 0.5, Vector2(44, 44), TEMA.VERDE_CLARO)
	else:
		var tr2 := String(nxt.tr)
		_next_lb.text = Game.t("%s NÍV. %d\n%s") % ["DEAD PASS" if tr2 == "dead" else "ZONE PASS", int(nxt.lv), Game.t(_nome(nxt.r))]
		_next_lb.add_theme_color_override("font_color", OURO if tr2 == "dead" else ZONA)
		# até 2 linhas: o nome comprido diminui a letra (e no limite termina em "…")
		_next_lb.add_theme_font_size_override("font_size", 18)
		_next_lb.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		_encaixa(_next_lb, 0.75)
		var IC: Array = icon_of(nxt.r)
		_tex(_next_ic, IC[0], Vector2(8, 8), _next_ic.size - Vector2(16, 16), IC[1])
	_time_lb.text = Game.t("TERMINA EM %s") % BP.left_text()
	_cabe_tempo()

## o tempo da temporada cabe no espaço ao lado do título (outras línguas: letra menor e, no limite, "…")
func _cabe_tempo() -> void:
	_time_lb.add_theme_font_size_override("font_size", _time_fs)
	DZUI.cabe(_time_lb, _time_w, 0.7, false)
	_time_lb.custom_minimum_size.x = minf(DZUI.largura(_time_lb), _time_w)

## Dead Pass já comprado: o selo ATIVO (verde) e embaixo o que ele libera
func _ativo(parent: Control, sub: String) -> void:
	var tg := _panel(parent, Vector2(0, 12), Vector2(124, 32), TEMA.caixa_tag(TEMA.VERDE, {"chanfros": [8, 0, 8, 0], "margens": [0, 0],
		"cor_topo": Color("3d4b26"), "cor_base": Color("2a3419")}))
	_tex(tg, load("res://assets/icons/check.svg"), Vector2(10, 7), Vector2(18, 18), TEMA.VERDE_CLARO)
	var l := _label(tg, "ATIVO", Vector2(34, 0), 22, TEMA.VERDE_CLARO.lightened(0.15))
	l.size = Vector2(84, 32)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, 84, 0.7)
	var s := _label(parent, sub, Vector2(0, 48), 15, TEMA.TEXTO_2, false)
	s.size = Vector2(176, 22)
	DZUI.cabe(s, 176, 0.87)

## estado do cartão (bloqueado / liberado para coletar / coletado) e o visual dele, se já foi montado
func _state(cd: Dictionary) -> void:
	var st := BP.state(String(cd.tr), int(cd.lv))
	cd.st = st
	if not cd.has("c"):
		return
	(cd.lock as Control).visible = st == 0 or st == 3
	(cd.ic as Control).modulate.a = 0.85 if st == 0 or st == 3 else 1.0
	(cd.shade as Control).visible = st == 2
	(cd.chk as Control).visible = st == 2
	(cd.strip as Control).visible = st == 1
	(cd.sub as Control).visible = st != 1
	var R: Dictionary = S[cd.tr][cd.lv]
	(cd.c as Panel).add_theme_stylebox_override("panel", _caixa_cartao(st, BP.RAR_COL[R.rar], bool(cd.get("ex", false))))
	var chegou := st == 1 or st == 2 or (st == 3 and BP.level() >= int(cd.lv))
	(cd.head as Panel).add_theme_stylebox_override("panel", _caixa_nivel(String(cd.tr) == "dead", chegou))
	(cd.hl as Label).add_theme_color_override("font_color", TEMA.TINTA if chegou else TEMA.TEXTO_3)

## monta os cartões que estão na parte visível da fileira (e um de cada lado)
func _near(tr: String) -> void:
	var R: Dictionary = _rows[tr]
	var cards: Array = R.cards
	if cards.is_empty():
		return
	var step := CW + GAP
	var w: float = (R.clip as Control).size.x
	var i0 := maxi(0, int(floor(float(R.scroll) / step)) - 1)
	var i1 := mini(cards.size() - 1, int(ceil((float(R.scroll) + w) / step)) + 1)
	for i in range(i0, i1 + 1):
		var cd: Dictionary = cards[i]
		if cd.has("c"):
			continue
		cd.merge(_card(R.content, tr, int(cd.lv), Vector2(i * step, 0)))
		_state(cd)

func _next_reward(lv: int) -> Dictionary:
	for tr in ["zone", "dead"]:
		var keys: Array = (S[tr] as Dictionary).keys()
		keys.sort()
		for l in keys:
			if int(l) > lv:
				return {"tr": tr, "lv": int(l), "r": S[tr][l]}
	return {}

## cada fileira começa no primeiro prêmio que ainda falta coletar
func _jump_rows() -> void:
	for tr in _rows:
		var R: Dictionary = _rows[tr]
		var i := 0
		for j in (R.cards as Array).size():
			if BP.state(tr, int(R.cards[j].lv)) != 2:
				i = j
				break
		R.scroll = clampf(maxf(0, i - 1) * (CW + GAP), 0.0, float(R.max))

func _process(dt: float) -> void:
	_t += dt
	_sec += dt
	if _sec > 1.0:
		_sec = 0.0
		var tt := Game.t("TERMINA EM %s") % BP.left_text()
		if tt != _time_lb.text:
			_time_lb.text = tt
			_cabe_tempo()
	for tr in _rows:
		var R: Dictionary = _rows[tr]
		if not _drag.has(tr) and absf(float(R.vel)) > 1.0:
			R.scroll = clampf(float(R.scroll) + float(R.vel) * dt, 0.0, float(R.max))
			R.vel = float(R.vel) * pow(0.04, dt)
		(R.content as Control).position.x = -float(R.scroll)
		_near(tr)
		# degradês das pontas: só do lado em que a fileira continua
		(R.fl as Control).visible = float(R.scroll) > 2.0
		(R.fr as Control).visible = float(R.scroll) < float(R.max) - 2.0
		# os liberados ficam com a borda âmbar parada (o estilo não muda a cada quadro); o exclusivo respira
		for cd in R.cards:
			if cd.get("glow") != null and is_instance_valid(cd.glow):
				(cd.glow as Control).modulate.a = 0.6 + 0.4 * sin(_t * 2.4)
	for b in _dead_box.get_children():
		if b.has_meta("pulse"):
			b.modulate = Color(1, 1, 1).lerp(Color(1.2, 1.1, 0.9), 0.5 + 0.5 * sin(_t * 4.0))

# ---------------- toque: arrastar rola, tocar abre o prêmio ----------------
func _row_input(tr: String, ev: InputEvent) -> void:
	var R: Dictionary = _rows[tr]
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		if mb.pressed:
			_drag[tr] = {"p0": mb.position.x, "s0": float(R.scroll), "moved": false, "last": mb.position.x}
			R.vel = 0.0
		elif _drag.has(tr):
			var d: Dictionary = _drag[tr]
			_drag.erase(tr)
			if not bool(d.moved):
				_tap(tr, mb.position.x + float(R.scroll), mb.position.y)
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		var bi := (ev as InputEventMouseButton).button_index
		if bi == MOUSE_BUTTON_WHEEL_DOWN or bi == MOUSE_BUTTON_WHEEL_UP:
			R.scroll = clampf(float(R.scroll) + (140.0 if bi == MOUSE_BUTTON_WHEEL_DOWN else -140.0), 0.0, float(R.max))
	elif ev is InputEventMouseMotion and _drag.has(tr):
		var mm := ev as InputEventMouseMotion
		var d2: Dictionary = _drag[tr]
		if not bool(d2.moved) and absf(mm.position.x - float(d2.p0)) > 14.0:
			d2.moved = true
		if bool(d2.moved):
			R.scroll = clampf(float(d2.s0) - (mm.position.x - float(d2.p0)), 0.0, float(R.max))
			R.vel = lerpf(float(R.vel), -(mm.position.x - float(d2.last)) / maxf(get_process_delta_time(), 0.008), 0.5)
		d2.last = mm.position.x

func _tap(tr: String, x: float, y := -1.0) -> void:
	var i := int(x / (CW + GAP))
	var cards: Array = _rows[tr].cards
	if i < 0 or i >= cards.size() or fmod(x, CW + GAP) > CW:
		return
	var cd: Dictionary = cards[i]
	# liberado: a faixa COLETAR de baixo coleta direto; o resto do cartão (de qualquer estado) abre o prêmio grande
	if BP.state(tr, int(cd.lv)) == 1 and y >= CH - 32.0:
		_coletar(tr, int(cd.lv))
		return
	DZUI.som("abrir")
	_detalhe(tr, int(cd.lv))

## o cartão de um nível ({} se o nível não tem prêmio)
func _cd(tr: String, lv: int) -> Dictionary:
	for cd in _rows[tr].cards:
		if int(cd.lv) == lv:
			return cd
	return {}

## coleta o prêmio do nível: o cartão dá um pulinho; caixa: ABRIR ou OK; exclusivo: VOCÊ GANHOU; o resto: aviso
func _coletar(tr: String, lv: int) -> void:
	var r := BP.claim(tr, lv)
	if r.is_empty():
		return
	var cd := _cd(tr, lv)
	if cd.has("c"):
		var c: Control = cd.c
		c.pivot_offset = c.size * 0.5
		var tw := create_tween()
		tw.tween_property(c, "scale", Vector2(1.12, 1.12), 0.08)
		tw.tween_property(c, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	DZUI.som("toque" if String(r.t) == "caixa" else "premio")
	if String(r.t) == "caixa":
		# caixa: ABRIR ou OK (OK deixa no inventário)
		load("res://scripts/caixa_tela.gd").ganhou(self, String(r.id), 1, func(_a): _refresh())
	elif not _reveal([r], _refresh):
		_show_toast([r])
	var lv0 := int(BP.data().get("seen", 1))
	_refresh()
	if BP.level() > lv0:
		_level_up(BP.level())

func _claim_all() -> void:
	var lv0 := BP.level()
	var got := BP.claim_all()
	if got.is_empty():
		return
	# as caixas aparecem uma por uma (ABRIR ou OK); o resto no aviso
	var cx := {}
	var resto := []
	for r in got:
		if String(r.t) == "caixa":
			cx[String(r.id)] = int(cx.get(String(r.id), 0)) + 1
		else:
			resto.append(r)
	DZUI.som("premio" if not resto.is_empty() else "toque")
	if not resto.is_empty():
		_show_toast(resto)
	var caixas := func():
		if not cx.is_empty():
			var L := []
			for k in ["lendario", "epico", "raro", "comum"]:
				if cx.has(k):
					L.append([k, int(cx[k])])
			load("res://scripts/caixa_tela.gd").fila(self, L, func(_a): _refresh())
	# o exclusivo aparece primeiro no VOCÊ GANHOU; as caixas vêm depois dele
	var depois := func():
		caixas.call()
		_refresh()
	if not _reveal(resto, depois):
		caixas.call()
	_refresh()
	if BP.level() > lv0:
		_level_up(BP.level())

func _reward_text(r: Dictionary) -> String:
	match String(r.t):
		"din":
			return Game.t("+%s Dinheiro") % BP._num(int(r.n))
		"xp":
			return Game.t("+%s XP do passe") % BP._num(int(r.n))
		"caixa":
			return Game.t("%s guardada no inventário") % Game.t(_nome(r))
	return "%s: %s" % [Game.t(String(BP.TYPE_NAME[r.t]).capitalize()), Game.t(_nome(r))]

func _show_toast(list: Array) -> void:
	var l: Label = _toast.get_node("L")
	var ic: TextureRect = _toast.get_node("I")
	if list.size() == 1:
		l.text = _reward_text(list[0])
	else:
		var din := 0
		var cx := 0
		for r in list:
			if String(r.t) == "din":
				din += int(r.n)
			elif String(r.t) == "caixa":
				cx += 1
		var parts := PackedStringArray()
		if din > 0:
			parts.append(Game.t("+%s Dinheiro") % BP._num(din))
		if cx > 0:
			parts.append((Game.t("%d caixa no inventário") if cx == 1 else Game.t("%d caixas no inventário")) % cx)
		l.text = Game.t("%d prêmios coletados") % list.size() + ("\n" + "  ·  ".join(parts) if parts.size() > 0 else "")
	var IC: Array = icon_of(list[0])
	ic.texture = IC[0]
	ic.modulate = IC[1]
	_toast.visible = true
	_toast.modulate.a = 1.0
	if _toast.has_meta("tw"):
		var old: Tween = _toast.get_meta("tw")
		if old and old.is_valid():
			old.kill()
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func(): _toast.visible = false)
	_toast.set_meta("tw", tw)

# ---------------- janela do prêmio ----------------
## JANELA DO PRÊMIO (tocar em qualquer cartão ou na próxima recompensa): o prêmio grande e claro, sem cadeado nem
## sombra por cima — a foto na luz da raridade (título: a placa com o nome; ícone desenhado: num medalhão), o tipo e a
## raridade, o nome, o que é (o texto da skin, da roupa ou da caixa), quanto dura e a temporada. Embaixo, o estado e o
## botão do que dá para fazer: COLETAR (liberado), LIBERAR DEAD PASS (sem o Dead Pass) ou OK. Cadeado ou visto ficam
## pequenos no canto da foto; skin ainda não baixada: a nuvem (toca para baixar) no canto de baixo da foto.
## Fecha no X, no OK ou tocando fora.
func _detalhe(tr: String, lv: int) -> void:
	if not (S[tr] as Dictionary).has(lv):
		return
	_fecha_det()
	var R: Dictionary = S[tr][lv]
	var dead := tr == "dead"
	var acc := OURO if dead else ZONA
	var rc: Color = BP.RAR_COL[R.rar]
	var st := BP.state(tr, lv)
	var ex := _excl(R)
	var ov := ColorRect.new()
	ov.color = TEMA.VEU
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(ov)
	_det = ov
	ov.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			DZUI.som("fechar")
			_fecha_det())
	var w := minf(_vs.x - 80.0, 1040.0)
	var h := minf(_vs.y - 40.0, 620.0)
	var p := _panel(ov, ((_vs - Vector2(w, h)) * 0.5).round(), Vector2(w, h), TEMA.caixa_janela(false, {"cor_faixa": EXR if ex != "" else acc}))
	p.mouse_filter = Control.MOUSE_FILTER_STOP          # tocar no painel não fecha
	# ---- topo: trilha e nível ----
	var trn := "DEAD PASS" if dead else "ZONE PASS"
	_label(p, trn, Vector2(26, 12), 30, acc.lightened(0.1))
	var tx := 26.0 + TEMA.fonte_titulo().get_string_size(Game.t(trn), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	_diamond(p, Vector2(tx + 20, 32), 7, acc)
	_label(p, Game.t("NÍV. %d") % lv, Vector2(tx + 40, 12), 30, TEMA.TEXTO)
	var xb := TEMA.botao_icone(p, "close", _fecha_det, "fechar", 52.0)
	xb.position = Vector2(w - 12 - 56, 8)
	_panel(p, Vector2(18, 68), Vector2(w - 36, 1), _sb(Color(TEMA.METAL, 0.3), 0))
	# ---- a foto grande ----
	var iw := roundf(w * 0.52)
	var bcor: Color = EXR if ex != "" else rc
	var box := _panel(p, Vector2(18, 80), Vector2(iw, h - 80 - 18), TEMA.caixa_painel("escuro", {"chanfros": [0, 0, 0, 0],
		"borda": 1.5, "cor_borda": Color(bcor, 0.6), "cor_borda_base": Color(bcor, 0.35)}))
	box.clip_contents = true
	var bs := box.size
	var gc := EXR if ex != "" else rc
	var glow := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(gc.r, gc.g, gc.b, 0.5))
	gr.set_color(1, Color(gc.r, gc.g, gc.b, 0.0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	glow.texture = gt
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.size = bs
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(glow)
	# raios girando devagar atrás do prêmio
	var rays := Control.new()
	rays.position = bs * 0.5
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rl := bs.length()
	rays.draw.connect(func():
		for i in 12:
			var a := TAU * i / 12.0
			rays.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(cos(a - 0.07), sin(a - 0.07)) * rl,
				Vector2(cos(a + 0.07), sin(a + 0.07)) * rl]), Color(gc.r, gc.g, gc.b, 0.07)))
	box.add_child(rays)
	rays.create_tween().set_loops().tween_property(rays, "rotation", TAU, 70.0).from(0.0)
	var band_h := 38.0 if ex != "" else 0.0
	_foto(box, R, Vector2(bs.x, bs.y - band_h))
	if ex != "":
		var band := _panel(box, Vector2(0, bs.y - band_h), Vector2(bs.x, band_h), TEMA.caixa_tag(EXR, {"chanfros": [0, 0, 0, 0], "margens": [0, 0]}))
		var bl := _label(band, ex, Vector2.ZERO, 22, Color(1.0, 0.88, 0.82))
		bl.size = Vector2(bs.x, band_h)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(bl, bs.x - 20, 0.7)
	# cadeado / visto pequenos no canto (a foto continua clara)
	if st != 1:
		var ok2 := st == 2
		var bd := _panel(box, Vector2(bs.x - 64, 12), Vector2(52, 52), TEMA.caixa_tag(TEMA.VERDE_CLARO, {"chanfros": [10, 0, 10, 0],
			"margens": [0, 0]}) if ok2 else TEMA.caixa_painel("escuro", {"chanfros": [10, 0, 10, 0], "cor_borda": Color(TEMA.METAL_CLARO, 0.45)}))
		_tex(bd, load("res://assets/icons/check.svg" if ok2 else "res://assets/icons/lock.svg"), Vector2(13, 13), Vector2(26, 26),
			TEMA.GRAFITE if ok2 else TEMA.TEXTO)
	# skin ainda não baixada: a nuvem no canto de baixo (tocar baixa; baixou, some)
	var lista := Conteudo.do_passe(R)
	if not lista.is_empty() and Nuvem.falta(lista):
		var nb := Control.new()
		nb.position = Vector2(bs.x - 12 - 168, bs.y - band_h - 12 - 112)
		nb.size = Vector2(168, 112)
		nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(nb)
		Nuvem.cobrir(nb, lista, func():
			if is_instance_valid(nb):
				nb.queue_free(), true, 48.0)
		_panel(nb, Vector2.ZERO, nb.size, TEMA.caixa_painel("escuro", {"cor_topo": Color(0, 0, 0, 0), "cor_base": Color(0, 0, 0, 0),
			"borda": 2.0, "cor_borda": Color(TEMA.AMBAR, 0.7), "cor_borda_base": Color(TEMA.AMBAR, 0.7), "chanfros": [8, 0, 8, 0]}))
	# ---- à direita: o que é ----
	var rx := 18.0 + iw + 24.0
	var rw := w - rx - 22.0
	var by := h - 22.0 - 64.0               # botão de baixo
	var sy := by - 74.0                     # estado
	var y := 86.0
	# raridade (na cor dela) e o tipo; dinheiro: só o tipo
	var t := String(R.t)
	var x0 := rx
	if t != "din":
		var rn := String(BP.RAR_NAME[R.rar])
		var pw := minf(rw * 0.5, TEMA.fonte_titulo().get_string_size(Game.t(rn), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 30.0)
		var pill := _panel(p, Vector2(rx, y), Vector2(pw, 34), TEMA.caixa_painel("escuro", {"chanfros": [8, 0, 8, 0], "borda": 1.5,
			"cor_borda": rc, "cor_borda_base": Color(rc, 0.6), "brilho_cor": Color(rc, 0.28), "brilho_alt": 0.9}))
		var pl := _label(pill, rn, Vector2.ZERO, 18, rc.lightened(0.4))
		pl.size = Vector2(pw, 34)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(pl, pw - 16, 0.7)
		x0 += pw + 12.0
	var tyl := _label(p, String(BP.TYPE_NAME.get(t, "")), Vector2(x0, y + 4), 21, TEMA.TEXTO_2)
	DZUI.cabe(tyl, rx + rw - x0, 0.7)
	y += 48.0
	# nome: até 2 linhas (a letra diminui até caber)
	var nm := _label(p, Game.tu(_nome(R)), Vector2(rx, y), 40, TEMA.TEXTO)
	nm.add_theme_constant_override("line_spacing", -6)
	_quebra(nm)
	nm.clip_text = true
	nm.size = Vector2(rw, 104)
	_encaixa(nm, 0.6)
	y += _alto(nm) + 12.0
	var du := _dura(R)
	var ds := _desc(R)
	if ds != "":
		var dh := sy - 22.0 - y - (40.0 if du != "" else 0.0) - 28.0
		var dl := _label(p, ds, Vector2(rx, y), 19, TEMA.TEXTO_2, false)
		_quebra(dl)
		dl.clip_text = true
		dl.size = Vector2(rw, maxf(dh, 24.0))
		_encaixa(dl, 0.68)
		y += minf(dl.size.y, _alto(dl)) + 14.0
	if du != "":
		_tex(p, load("res://assets/icons/clock.svg"), Vector2(rx, y + 3), Vector2(24, 24), acc)
		var dul := _label(p, du, Vector2(rx + 32, y), 21, acc)
		DZUI.cabe(dul, rw - 32, 0.7)
		y += 40.0
	var tl := _label(p, Game.t("TEMPORADA %d: %s") % [int(S.n), Game.t(String(S.name))], Vector2(rx, y), 16, TEMA.TEXTO_2, false)
	DZUI.cabe(tl, rw, 0.7)
	# ---- embaixo: estado e o botão ----
	_panel(p, Vector2(rx, sy - 12), Vector2(rw, 1), _sb(Color(TEMA.METAL, 0.3), 0))
	var s1 := ""
	var s2 := ""
	var sc := TEMA.AMBAR_CLARO
	match st:
		1:
			s1 = "PRONTO PARA COLETAR"
		0:
			s1 = Game.t("LIBERA NO NÍVEL %d") % lv
			s2 = Game.t("Você está no nível %d") % BP.level()
			sc = TEMA.TEXTO
		2:
			s1 = "JÁ COLETADO"
			sc = TEMA.VERDE_CLARO
		3:
			s1 = "PRÊMIO DO DEAD PASS"
			sc = OURO
			if BP.level() < lv:
				s2 = Game.t("Libera no nível %d") % lv + "  ·  " + Game.t("Você está no nível %d") % BP.level()
	var l1 := _label(p, s1, Vector2(rx, sy), 24, sc)
	DZUI.cabe(l1, rw, 0.65)
	if s2 != "":
		var l2 := _label(p, s2, Vector2(rx, sy + 32), 17, TEMA.TEXTO_2, false)
		DZUI.cabe(l2, rw, 0.7)
	match st:
		1:
			_button(p, Vector2(rx, by), Vector2(rw, 64), "COLETAR", "principal", func():
				_fecha_det()
				_coletar(tr, lv), 30, "")
		3:
			var b := _button(p, Vector2(rx, by), Vector2(rw, 64), "LIBERAR DEAD PASS", "principal",
				func(): _ask_dead(func(): _detalhe(tr, lv)), 24, "abrir")
			var L: Label = b.get_node("L")
			L.size.x = rw - 112.0
			DZUI.cabe(L, rw - 124.0, 0.6)
			_panel(b, Vector2(rw - 114, 12), Vector2(2, 40), _sb(Color(TEMA.TINTA, 0.3), 0))
			_tex(b, load("res://assets/ui/moeda_dz_loja.png"), Vector2(rw - 104, 17), Vector2(30, 30))
			_label(b, BP._num(BP.DEAD_PRICE), Vector2(rw - 70, 14), 26, TEMA.TINTA)
		_:
			_button(p, Vector2(rx, by), Vector2(rw, 64), "OK", "secundario", _fecha_det, 28, "fechar")
	# abre com um pulinho
	p.pivot_offset = p.size * 0.5
	p.scale = Vector2(0.94, 0.94)
	ov.modulate.a = 0.0
	var tw := ov.create_tween().set_parallel(true)
	tw.tween_property(ov, "modulate:a", 1.0, 0.14)
	tw.tween_property(p, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _fecha_det() -> void:
	if _det and is_instance_valid(_det):
		_det.queue_free()
	_det = null

## a foto do prêmio dentro da caixa (área bs): a imagem do item; título vira a placa com o nome; o que só tem o ícone
## desenhado (svg pequeno, ícone do loot) fica num medalhão na cor da raridade, sem esticar demais
func _foto(box: Control, R: Dictionary, bs: Vector2) -> void:
	var rc: Color = BP.RAR_COL[R.rar]
	if String(R.t) == "titulo":
		var pw := bs.x - 80.0
		var ph := 124.0
		var pl := _panel(box, ((bs - Vector2(pw, ph)) * 0.5).round(), Vector2(pw, ph), TEMA.caixa_painel("escuro", {"chanfros": [14, 0, 14, 0],
			"borda": 3.0, "cor_borda": rc, "cor_borda_base": rc, "cor_topo": Color(TEMA.GRAFITE_2, 0.96), "cor_base": Color(TEMA.GRAFITE, 0.96)}))
		_panel(pl, Vector2(10, 10), Vector2(pw - 20, ph - 20), TEMA.caixa_painel("escuro", {"chanfros": [8, 0, 8, 0], "borda": 1.0,
			"cor_topo": Color(0, 0, 0, 0), "cor_base": Color(0, 0, 0, 0), "cor_borda": Color(rc, 0.35), "cor_borda_base": Color(rc, 0.35)}))
		_diamond(pl, Vector2(30, ph * 0.5), 11, rc)
		_diamond(pl, Vector2(pw - 30, ph * 0.5), 11, rc)
		var tl := _label(pl, Game.t(_nome(R)), Vector2.ZERO, 44, rc.lightened(0.5))
		tl.size = Vector2(pw, ph)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		tl.add_theme_constant_override("outline_size", 6)
		DZUI.cabe(tl, pw - 90, 0.5)
		return
	var IC: Array = icon_of(R)
	var tex: Texture2D = IC[0]
	if tex == null:
		return
	var pad := 30.0
	var area := bs - Vector2(pad * 2.0, pad * 2.0)
	if tex.get_width() <= 200:
		var d := minf(area.x, area.y) * 0.92
		var md := Control.new()
		md.position = bs * 0.5
		md.mouse_filter = Control.MOUSE_FILTER_IGNORE
		md.draw.connect(func():
			md.draw_circle(Vector2.ZERO, d * 0.5, Color(rc.r, rc.g, rc.b, 0.13))
			md.draw_arc(Vector2.ZERO, d * 0.5, 0.0, TAU, 96, Color(rc.r, rc.g, rc.b, 0.8), 4.0, true)
			md.draw_arc(Vector2.ZERO, d * 0.5 - 14.0, 0.0, TAU, 96, Color(rc.r, rc.g, rc.b, 0.3), 2.0, true))
		box.add_child(md)
		var s := minf(d * 0.6, float(tex.get_width()) * 2.5)
		_tex(box, tex, (bs * 0.5 - Vector2(s, s) * 0.5).round(), Vector2(s, s), IC[1])
		return
	_tex(box, tex, Vector2(pad, pad), area, IC[1])

## liga a quebra de linha do rótulo. O Godot só refaz o tamanho mínimo do rótulo sozinho quando ele corta o texto:
## sem o update_minimum_size o rótulo fica preso na largura do texto inteiro numa linha e sai pela borda
static func _quebra(l: Label) -> void:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.update_minimum_size()

## rótulo com quebra de linha e clip_text: diminui a letra até todas as linhas caberem na altura dele (contando no
## próprio rótulo, com o espaço entre linhas); se nem no mínimo couber, a última linha que aparece termina em "…"
static func _encaixa(l: Label, minimo: float) -> void:
	var fs := l.get_theme_font_size("font_size")
	var lim := maxi(9, int(round(fs * minimo)))
	while fs > lim and l.get_line_count() > l.get_visible_line_count():
		fs -= 1
		l.add_theme_font_size_override("font_size", fs)
	if l.get_line_count() > l.get_visible_line_count():
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

## altura que as linhas que aparecem no rótulo ocupam (já com a quebra de linha e o espaço entre linhas)
static func _alto(l: Label) -> float:
	var n := mini(l.get_line_count(), l.get_visible_line_count())
	if n <= 0:
		return 0.0
	return n * l.get_line_height() + (n - 1) * l.get_theme_constant("line_spacing")

## skin de veículo de um prêmio do passe: [tipo, skin] ([] = não tem skin de verdade)
static func _veh_de(bp: String) -> Array:
	for kind in VehSkin.SKINS:
		for s in VehSkin.SKINS[kind]:
			if (s as Array).size() >= 5 and String(s[4]) == bp:
				return [String(kind), String(s[0])]
	for key in VehSkin.TEMP:
		if (VehSkin.TEMP[key] as Dictionary).has(bp):
			return [String(key).get_slice(":", 0), String(key).get_slice(":", 1)]
	return []

## o que o prêmio é: o texto da skin, da roupa ou da caixa ("" = sem texto)
static func _desc(R: Dictionary) -> String:
	var id := String(R.get("id", ""))
	match String(R.t):
		"xp":
			return Game.t("+%s XP do passe") % BP._num(int(R.n))
		"cartao":
			if String(R.get("ct", "")) == "sala":
				return Game.t("Crie salas personalizadas (1 x 1, 2 x 2 ou 4 x 4) para jogar com os amigos, à vontade enquanto o cartão valer. Fica no Inventário, em OUTROS > CARTÕES.")
		"caixa":
			var bx: Array = BP.BOXES.get(id, [])
			if bx.size() >= 3:
				return Game.t("Vai para o inventário. Aberta, dá de %s a %s de dinheiro.") % [BP._num(int(bx[1])), BP._num(int(bx[2]))]
		"arma":
			var k := GunSkin.by_bp(id)
			if k != "":
				return Game.t(String(GunSkin.info(k).get("desc", "")))
		"paraquedas", "pintura":
			var vk := _veh_de(id)
			if not vk.is_empty():
				return Game.t(String(VehSkin.info(String(vk[0]), String(vk[1])).get("desc", "")))
		"camiseta", "calca", "conjunto":
			var o := Outfit.by_bp(id)
			if o != "":
				return Game.t(String(Outfit.info(o).get("desc", "")))
		"gesto":
			var EMO = load("res://scripts/emotes.gd")
			var eid: String = EMO.by_bp(id)
			if eid != "":
				return Game.t(String(EMO.LIST[eid].get("desc", ""))) + " " + Game.t("Entra sozinho na roda de gestos.")
		"pet":
			var PT = load("res://scripts/pets.gd")
			var pid := String(R.get("pet", ""))
			if PT.DESC_BR.has(pid):
				if int(R.get("dias", 0)) > 0:
					return Game.t(String(PT.DESC_BR[pid])) + " " + Game.t("Temporária: fica %d dias no Inventário, em PET, e já vem equipada.") % int(R.dias)
				return Game.t(String(PT.DESC_BR[pid])) + " " + Game.t("Fica no Inventário, em PET, e já vem equipada.")
	return ""

## quanto tempo o prêmio dura ("" = não se aplica): skin temporária (dias) ou para sempre
static func _dura(R: Dictionary) -> String:
	var id := String(R.get("id", ""))
	match String(R.t):
		"cartao":
			return Game.t("DURA %d DIAS") % int(R.get("dias", 0)) if int(R.get("dias", 0)) > 0 else Game.t("PARA SEMPRE")
		"arma":
			var k := GunSkin.by_bp(id)
			if k != "":
				var inf := GunSkin.info(k)
				if inf.has("days"):
					return Game.t("DURA %d DIAS") % int(inf.days)
				return Game.t("PARA SEMPRE")
		"paraquedas", "pintura":
			for key in VehSkin.TEMP:
				if (VehSkin.TEMP[key] as Dictionary).has(id):
					return Game.t("DURA %d DIAS") % int(VehSkin.TEMP[key][id])
			if not _veh_de(id).is_empty():
				return Game.t("PARA SEMPRE")
		"camiseta", "calca", "conjunto":
			if Outfit.by_bp(id) != "":
				return Game.t("PARA SEMPRE")
		"gesto":
			if load("res://scripts/emotes.gd").by_bp(id) != "":
				return Game.t("PARA SEMPRE")
		"pet":
			return Game.t("DURA %d DIAS") % int(R.get("dias", 0)) if int(R.get("dias", 0)) > 0 else Game.t("PARA SEMPRE")
	return ""

# ---------------- compras ----------------
## depois: chamado se comprou (a janela do prêmio abre de novo, já liberada)
func _ask_dead(depois := Callable()) -> void:
	var B := BP.data()
	if bool(B.dead):
		return
	_confirm("DEAD PASS", Game.t("Libera a trilha premium da Temporada %d: mais 100 níveis (101 a 200) e todos os prêmios do Dead Pass.") % int(S.n),
		BP.DEAD_PRICE, func():
			if BP.buy_dead():
				DZUI.som("comprar")
				_refresh()
				if depois.is_valid():
					depois.call()
			else:
				_no_dz())

func _ask_level() -> void:
	if BP.level() >= BP.cap():
		return
	_confirm("COMPRAR NÍVEL", Game.t("Sobe do nível %d para o %d agora.") % [BP.level(), BP.level() + 1], BP.LEVEL_PRICE, func():
		var lv0 := BP.level()
		if BP.buy_levels(1):
			DZUI.som("comprar")
			_refresh()
			if BP.level() > lv0:
				_level_up(BP.level())
		else:
			_no_dz())

func _upgrade() -> void:
	if BP.upgrade():
		_refresh()
		_level_up(BP.level(), true)

func _no_dz() -> void:
	DZUI.som("negado")
	_confirm("MOEDAS DZ INSUFICIENTES", "Você não tem Moedas DZ suficientes.", 0, func():
		DZUI.som("abrir")
		var sh: CanvasLayer = load("res://scripts/shop.gd").new()
		add_child(sh)
		sh.tree_exited.connect(func():
			if is_inside_tree():
				_refresh()), "LOJA")

func _missions() -> void:
	var ms: CanvasLayer = load("res://scripts/missions_screen.gd").new()
	add_child(ms)
	ms.layer = layer + 2
	ms.tree_exited.connect(func():
		if is_inside_tree():
			_refresh())

## janela de confirmação (preço em Moedas DZ; 0 = sem preço)
func _confirm(title: String, txt: String, price: int, ok: Callable, ok_txt := "CONFIRMAR") -> void:
	if _ov:
		_ov.queue_free()
	_ov = ColorRect.new()
	(_ov as ColorRect).color = TEMA.VEU
	_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ov.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_ov)
	var w := 580.0
	var h := 310.0
	var p := _panel(_ov, ((_vs - Vector2(w, h)) * 0.5).round(), Vector2(w, h), TEMA.caixa_janela())
	var tl := _label(p, title, Vector2(0, 20), 32, TEMA.TEXTO)
	tl.size = Vector2(w, 44)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(tl, w - 60, 0.7)
	var bl := _label(p, txt, Vector2(40, 74), 20, TEMA.TEXTO_2, false)
	_quebra(bl)
	bl.clip_text = true
	bl.size = Vector2(w - 80, 90)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_encaixa(bl, 0.7)
	if price > 0:
		var pr := _label(p, BP._num(price), Vector2(w * 0.5 - 10, 170), 30, TEMA.AMBAR_CLARO)
		_tex(p, load("res://assets/ui/moeda_dz_loja.png"), Vector2(w * 0.5 - 52, 172), Vector2(36, 36))
		pr.size = Vector2(120, 40)
	var ov := _ov
	_button(p, Vector2(40, h - 80), Vector2(230, 56), "CANCELAR", "secundario", func():
		ov.queue_free()
		_ov = null, 24, "fechar")
	_button(p, Vector2(w - 270, h - 80), Vector2(230, 56), ok_txt, "principal", func():
		ov.queue_free()
		_ov = null
		ok.call(), 24, "")
	TEMA.entrar(p, Vector2(0, 10))

## animação de nível novo (some sozinha ou com um toque)
func _level_up(lv: int, dead_open := false) -> void:
	BP.data()["seen"] = lv
	Game.save()
	var ov := ColorRect.new()
	ov.color = Color(0, 0, 0, 0.0)
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(ov)
	var acc := OURO if lv > BP.MAX_ZONE or dead_open else ZONA
	var c := _vs * 0.5
	var rays := Control.new()
	rays.position = c
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rays.draw.connect(func():
		for i in 16:
			var a := TAU * i / 16.0
			var pts := PackedVector2Array([Vector2.ZERO, Vector2(cos(a - 0.08), sin(a - 0.08)) * 520.0, Vector2(cos(a + 0.08), sin(a + 0.08)) * 520.0])
			rays.draw_colored_polygon(pts, Color(acc.r, acc.g, acc.b, 0.08)))
	ov.add_child(rays)
	var box := Control.new()
	box.position = c - Vector2(300, 150)
	box.size = Vector2(600, 300)
	box.pivot_offset = Vector2(300, 150)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(box)
	_diamond(box, Vector2(300, 150), 130, Color(acc.r, acc.g, acc.b, 0.25))
	var t1 := _label(box, "DEAD PASS LIBERADO" if dead_open else "NÍVEL", Vector2(0, 0), 30, acc)
	t1.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	t1.add_theme_constant_override("outline_size", 8)
	t1.size = Vector2(600, 40)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var t2 := _label(box, str(lv), Vector2(0, 58), 130, TEMA.TEXTO)
	t2.size = Vector2(600, 170)
	t2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t2.add_theme_color_override("font_outline_color", acc.darkened(0.4))
	t2.add_theme_constant_override("outline_size", 10)
	var t3 := _label(box, "ZONE PASS" if lv <= BP.MAX_ZONE and not dead_open else "DEAD PASS", Vector2(0, 262), 22, TEMA.TEXTO_2)
	t3.size = Vector2(600, 30)
	t3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.scale = Vector2(0.3, 0.3)
	box.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ov, "color:a", 0.75, 0.25)
	tw.tween_property(box, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "modulate:a", 1.0, 0.25)
	tw.tween_property(rays, "rotation", 0.6, 2.2)
	var done := func():
		if is_instance_valid(ov):
			var t := create_tween()
			t.tween_property(ov, "modulate:a", 0.0, 0.3)
			t.tween_callback(ov.queue_free)
	ov.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			done.call())
	get_tree().create_timer(2.2).timeout.connect(done)
