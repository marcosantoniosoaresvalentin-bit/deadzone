extends CanvasLayer
## CONVITE NO SAGUÃO. Quando chega um convite de equipe (ou um pedido de amizade), um cartão desce no alto da tela,
## por cima de qualquer tela do saguão (loja, inventário, perfil...): faixa com o tipo, foto, nome e patente de quem
## chamou, a mensagem, as vagas e o modo da equipe dele, os botões RECUSAR e ACEITAR no jeito dos botões do jogo e a
## barra do tempo para responder. Sem resposta o cartão sobe de volta e o convite continua em MENSAGENS (como antes).
## Também mostra os avisos curtos numa faixa no alto ("Lobo entrou na equipe", "Lobo recusou o convite", "Você entrou
## na equipe de Lobo"). Aceitar e recusar continuam no social.gd: aqui é só o visual (lobby_social.gd cria este aviso
## e diz o que fazer em on_aceitar e on_recusar).

const RANKS := preload("res://scripts/ranks.gd")
const YEL := Color("ffc933")
const INK := Color("15110a")
const GREEN := Color(0.35, 0.9, 0.42)
const RED := Color(0.92, 0.3, 0.26)
const SK := 0.2                  # inclinação dos botões (como os botões de AMIGOS)
const TEMPO := 15.0              # segundos para responder
const W := 580.0
const H := 236.0
const TOPO := 70.0               # logo abaixo da barra de cima do saguão

var on_aceitar: Callable         # func(e: Dictionary)
var on_recusar: Callable         # func(e: Dictionary)
var e := {}                      # o convite que está no cartão
var _card: Control
var _barra: Panel
var _seg: Label
var _seg_v := -1
var _t := 0.0                    # segundos que faltam para responder
var _fim := 0                    # hora (Time.get_ticks_msec) em que o tempo acaba: relógio de verdade, mesmo com o jogo lento
var _saindo := false
var _faixa: Control
var _faixa_tw: Tween

func _ready() -> void:
	layer = 35        # por cima das telas cheias do saguão (19 a 32), abaixo dos avisos da conta (40) e do carregamento

## o cartão está na tela esperando a resposta
func aberto() -> bool:
	return _card != null and is_instance_valid(_card) and not _saindo

## número que chegou pela rede (nulo, texto ou lista viram "def": int() neles fecha o APK de lançamento)
static func _num(x, def: int) -> int:
	return int(x) if (x is int or x is float) else def

## o modo da equipe de quem convidou ("Battle Royale · Squad · Ranqueada"; cada parte se traduz sozinha)
static func modo_txt(md) -> String:
	if not (md is Dictionary):
		return ""
	var tab := str(md.get("tab", ""))
	if not Game.TAB_N.has(tab):
		return ""
	var s: String = Game.TAB_N[tab]
	var team := str(md.get("team", ""))
	if tab != "tr" and Game.TEAM_N.has(team):
		s += " · " + String(Game.TEAM_N[team])
	if tab == "br":
		s += " · " + ("Ranqueada" if md.get("ranked") == true else "Normal")
	return s

# ---------------- o cartão do convite ----------------
## mostra o convite (o que estava na tela sai na hora; ele continua em MENSAGENS). soc: social.gd, para a foto e a
## patente de quem mandou quando o convite não traz (versões antigas e pedido de amizade)
func mostrar(ev: Dictionary, soc = null) -> void:
	_tira_card()
	e = ev
	_saindo = false
	_t = TEMPO
	_fim = Time.get_ticks_msec() + int(TEMPO * 1000.0)
	_seg_v = -1
	var amizade := str(ev.get("k", "")) == "fr"
	var from := str(ev.get("from", ""))
	var c: Dictionary = {}
	var dd: Dictionary = {}
	if soc != null and from != "":
		var c0 = soc.card(from)
		if c0 is Dictionary:
			c = c0
		var d0 = soc.dir.get(from, {})
		if d0 is Dictionary:
			dd = d0
	var pic := _num(ev.get("pic", c.get("pic", dd.get("pic", 0))), 0)
	var lvl := _num(ev.get("lvl", c.get("lvl", dd.get("lvl", 0))), 0)
	var nome := str(ev.get("n", from)).substr(0, 24)
	var vs := get_viewport().get_visible_rect().size
	var w := minf(W, vs.x - 24.0)
	var cd := Control.new()
	cd.size = Vector2(w, H)
	cd.position = Vector2(roundf((vs.x - w) * 0.5), -H - 30.0)
	add_child(cd)                     # Control segura o toque: o que está atrás do cartão não recebe
	_card = cd
	# fundo escuro com a borda amarela em cima e sombra
	var bg := DZUI.panel(cd, Vector2.ZERO, Vector2(w, H), Color(0.035, 0.045, 0.06), 6, Color(YEL.r, YEL.g, YEL.b, 0.55))
	var sb := bg.get_theme_stylebox("panel") as StyleBoxFlat
	sb.border_width_top = 3
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0, 6)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# faixa do título: ícone, CONVITE DE EQUIPE e o tempo que falta
	var hd := DZUI.panel(cd, Vector2(1, 3), Vector2(w - 2, 36), Color(YEL.r, YEL.g, YEL.b, 0.1), 0, Color(0, 0, 0, 0))
	hd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DZUI.icon(cd, "user_add" if amizade else "team", Vector2(16, 10), 22, YEL)
	var tt := DZUI.label(cd, "PEDIDO DE AMIZADE" if amizade else "CONVITE DE EQUIPE", Vector2(46, 7), 21, YEL, true)
	DZUI.cabe(tt, w - 46 - 96)
	DZUI.icon(cd, "clock", Vector2(w - 74, 12), 18, Color(1, 1, 1, 0.55))
	_seg = DZUI.label(cd, "", Vector2(w - 50, 8), 19, Color(1, 1, 1, 0.85), false, true)
	_seg.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# foto com moldura amarela e o selo do tipo no canto
	var av := DZUI.panel(cd, Vector2(18, 52), Vector2(94, 94), Color(0.1, 0.12, 0.15), 5, YEL)
	(av.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(2)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ph := TextureRect.new()
	ph.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(pic, 0, 7))
	ph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ph.position = Vector2(3, 3)
	ph.size = Vector2(88, 88)
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.add_child(ph)
	var selo := DZUI.panel(cd, Vector2(18 + 94 - 28, 52 + 94 - 28), Vector2(34, 34), YEL, 17, Color(0.035, 0.045, 0.06))
	(selo.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(3)
	selo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DZUI.icon(selo, "user_add" if amizade else "team", Vector2(8, 8), 18, INK)
	# nome (como está em qualquer língua) + a patente logo depois
	var x0 := 132.0
	var tw_ := w - x0 - 18.0
	var nm := DZUI.label(cd, nome, Vector2(x0, 46), 30, Color.WHITE, true)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var rk_tex: Texture2D = RANKS.icon(lvl) if lvl > 0 else null
	var rk_txt := RANKS.title(lvl) if lvl > 0 else ""
	var rk_w := 0.0
	if lvl > 0:
		rk_w = 10.0 + (28.0 if rk_tex else 0.0) + 120.0
	DZUI.cabe(nm, tw_ - rk_w, 0.7)
	if lvl > 0:
		var rx := x0 + minf(DZUI.largura(nm), tw_ - rk_w) + 12.0
		if rk_tex:
			var ri := TextureRect.new()
			ri.texture = rk_tex
			ri.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ri.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ri.position = Vector2(rx, 54)
			ri.size = Vector2(26, 26)
			ri.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cd.add_child(ri)
			rx += 30.0
		var rl := DZUI.label(cd, rk_txt, Vector2(rx, 57), 15, RANKS.color(lvl).lightened(0.25), false, true)
		rl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED       # RANKS.title já vem traduzido
		DZUI.cabe(rl, w - 18.0 - rx)
	# a mensagem
	var ms := DZUI.label(cd, "quer ser seu amigo" if amizade else "convidou você para a equipe", Vector2(x0, 88), 18,
		Color(0.86, 0.88, 0.92))
	DZUI.cabe(ms, tw_, 0.75)
	# vagas e modo da equipe de quem convidou (ou o ID de quem pediu amizade)
	var cx := x0
	if amizade:
		if from != "":
			_chip(cd, Vector2(cx, 118), "id", from, Color(0.85, 0.9, 0.95), tw_, false)
	else:
		var tm := _num(ev.get("tm", 0), 0)
		if tm > 0:
			var ch := _chip(cd, Vector2(cx, 118), "team", "%d/4" % clampi(tm, 1, 4), Color(0.85, 0.9, 0.95), tw_, false)
			cx += ch.size.x + 8.0
		var mt := modo_txt(ev.get("md"))
		if mt != "" and x0 + tw_ - cx >= 110.0:
			_chip(cd, Vector2(cx, 118), "map", mt, Color(0.85, 0.9, 0.95), x0 + tw_ - cx, true)
	# botões: RECUSAR (escuro) e ACEITAR (amarelo, brilhando)
	var bw1 := 200.0
	var bw2 := 240.0
	var bx := roundf((w - (bw1 + 14.0 + bw2)) * 0.5)
	_botao(cd, Vector2(bx, 164), Vector2(bw1, 52), "RECUSAR", "close", false, _recusar, "fechar")
	var ok := _botao(cd, Vector2(bx + bw1 + 14.0, 164), Vector2(bw2, 52), "ACEITAR", "check", true, _aceitar, "confirmar")
	var osb := ok.get_theme_stylebox("panel") as StyleBoxFlat
	var pul := ok.create_tween().set_loops()
	pul.tween_property(osb, "shadow_size", 14, 0.7).set_trans(Tween.TRANS_SINE)
	pul.tween_property(osb, "shadow_size", 4, 0.7).set_trans(Tween.TRANS_SINE)
	# barra do tempo (fica vermelha nos últimos segundos)
	var trilho := DZUI.panel(cd, Vector2(10, H - 10), Vector2(w - 20, 4), Color(1, 1, 1, 0.08), 2, Color(0, 0, 0, 0))
	trilho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barra = DZUI.panel(cd, Vector2(10, H - 10), Vector2(w - 20, 4), YEL, 2, Color(0, 0, 0, 0))
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tempo()
	# desce com um pequeno balanço
	cd.modulate.a = 0.0
	var tw := cd.create_tween().set_parallel(true)
	tw.tween_property(cd, "position:y", TOPO, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(cd, "modulate:a", 1.0, 0.2)
	DZUI.som("abrir")
	_desce_faixa()

## etiqueta pequena (ícone + texto) da linha das vagas e do modo; o texto corta com "…" se passar de max_w
func _chip(parent: Control, pos: Vector2, ic: String, text: String, col: Color, max_w: float, traduz: bool) -> Panel:
	var p := DZUI.panel(parent, pos, Vector2(40, 30), Color(1, 1, 1, 0.06), 15, Color(1, 1, 1, 0.14))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DZUI.icon(p, ic, Vector2(11, 6), 18, col)
	var l := DZUI.label(p, text, Vector2(36, 4), 15, col, false, true)
	if not traduz:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var w := minf(36.0 + DZUI.largura(l) + 14.0, max_w)
	if 36.0 + DZUI.largura(l) + 14.0 > max_w:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size = Vector2(w - 36.0 - 12.0, 22)
	p.size.x = w
	return p

## botão inclinado do jogo: ícone + texto no meio; aperta um pouco ao tocar
func _botao(parent: Control, pos: Vector2, size: Vector2, text: String, ic: String, quente: bool, cb: Callable, som: String) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	p.pivot_offset = size * 0.5
	var sb := StyleBoxFlat.new()
	sb.skew = Vector2(-SK, 0)
	if quente:
		sb.bg_color = YEL
		sb.border_width_bottom = 3
		sb.border_color = Color(0.75, 0.55, 0.05)
		sb.shadow_color = Color(YEL.r, YEL.g, YEL.b, 0.35)
		sb.shadow_size = 6
	else:
		sb.bg_color = Color(1, 1, 1, 0.06)
		sb.border_color = Color(1, 1, 1, 0.3)
		sb.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var fg := INK if quente else Color(0.92, 0.93, 0.95)
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(hb)
	var ir := DZUI.icon(hb, ic, Vector2.ZERO, 24, fg)
	ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := DZUI.label(hb, text, Vector2.ZERO, 25, fg, true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DZUI.cabe(l, size.x - 70.0, 0.7, false)
	var b := DZUI.hit(p, cb, som)
	b.button_down.connect(func(): p.scale = Vector2(0.95, 0.95))
	b.button_up.connect(func(): p.scale = Vector2.ONE)
	return p

func _aceitar() -> void:
	if not aberto():
		return
	var ev := e
	fechar()
	if on_aceitar.is_valid():
		on_aceitar.call(ev)

func _recusar() -> void:
	if not aberto():
		return
	var ev := e
	fechar()
	if on_recusar.is_valid():
		on_recusar.call(ev)

## o cartão sobe e some (sem resposta ou já respondido): o convite que não foi respondido continua em MENSAGENS
func fechar() -> void:
	if not aberto():
		return
	_saindo = true
	var cd := _card
	var tw := cd.create_tween().set_parallel(true)
	tw.tween_property(cd, "position:y", -H - 30.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(cd, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(_saiu.bind(cd))

func _saiu(cd: Control) -> void:
	if is_instance_valid(cd):
		cd.queue_free()
	if _card == cd:
		_card = null
		_saindo = false

## tira o cartão na hora (chegou outro convite)
func _tira_card() -> void:
	if _card != null and is_instance_valid(_card):
		_card.queue_free()
	_card = null
	_barra = null
	_seg = null
	_saindo = false

func _process(_dt: float) -> void:
	if not aberto():
		return
	_t = (_fim - Time.get_ticks_msec()) / 1000.0
	_tempo()
	if _t <= 0.0:
		fechar()          # sem resposta: o convite continua em MENSAGENS

## barra e número do tempo que falta
func _tempo() -> void:
	var f := clampf(_t / TEMPO, 0.0, 1.0)
	if _barra and is_instance_valid(_barra):
		_barra.size.x = maxf(0.0, (_card.size.x - 20.0) * f)
		var sb := _barra.get_theme_stylebox("panel") as StyleBoxFlat
		sb.bg_color = YEL if _t > 5.0 else YEL.lerp(RED, clampf((5.0 - _t) / 5.0, 0.0, 1.0))
	var s := ceili(maxf(_t, 0.0))
	if _seg and is_instance_valid(_seg) and s != _seg_v:
		_seg_v = s
		_seg.text = "%ds" % s

# ---------------- avisos curtos (faixa no alto) ----------------
## "Lobo entrou na equipe" e afins: texto já traduzido; some sozinho em uns 3 segundos
func aviso(txt: String, cor: Color, ic := "check") -> void:
	if _faixa and is_instance_valid(_faixa):
		_faixa.queue_free()
	var vs := get_viewport().get_visible_rect().size
	var f := Control.new()
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(f)
	_faixa = f
	var bg := DZUI.panel(f, Vector2.ZERO, Vector2(100, 52), Color(0.035, 0.045, 0.06, 0.96), 26, Color(cor.r, cor.g, cor.b, 0.85))
	var sb := bg.get_theme_stylebox("panel") as StyleBoxFlat
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 10
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := DZUI.panel(f, Vector2(8, 8), Vector2(36, 36), cor, 18, Color(1, 1, 1, 0.25))
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DZUI.icon(dot, ic, Vector2(8, 8), 20, INK)
	var l := DZUI.label(f, txt, Vector2(56, 13), 19, Color.WHITE, false, true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # já vem traduzido e com o nome do jogador
	var lw := minf(DZUI.largura(l), vs.x - 140.0)
	DZUI.cabe(l, lw)
	var w := 56.0 + lw + 24.0
	f.size = Vector2(w, 52)
	bg.size = f.size
	var y := TOPO + (H + 12.0 if aberto() else 0.0)
	f.position = Vector2(roundf((vs.x - w) * 0.5), y - 24.0)
	f.modulate.a = 0.0
	var tw := f.create_tween().set_parallel(true)
	tw.tween_property(f, "modulate:a", 1.0, 0.2)
	tw.tween_property(f, "position:y", y, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(3.2)
	tw.chain().tween_property(f, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(f.queue_free)
	_faixa_tw = tw

## chegou convite com um aviso curto na tela: o aviso desce para baixo do cartão (não fica escondido atrás dele)
func _desce_faixa() -> void:
	if _faixa == null or not is_instance_valid(_faixa):
		return
	if _faixa_tw:
		_faixa_tw.kill()
	var f := _faixa
	f.modulate.a = 1.0
	var tw := f.create_tween()
	tw.tween_property(f, "position:y", TOPO + H + 12.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.5)
	tw.tween_property(f, "modulate:a", 0.0, 0.4)
	tw.tween_callback(f.queue_free)
	_faixa_tw = tw
