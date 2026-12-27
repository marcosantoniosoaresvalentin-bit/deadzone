## PRÊMIO DIÁRIO em tela cheia: o calendário de 7 dias (regras e prêmios em diario.gd). Abre pelo botão DIÁRIO do
## saguão e sozinho na primeira entrada do dia com prêmio para pegar (lobby.gd _ao_entrar).
##  - 7 cartões: os dias 1 a 6 do mesmo tamanho e o dia 7 maior e dourado (Caixa Lendária + skin lendária por 3 dias).
##    A cor de cada dia sobe com o valor do prêmio (comum, raro, épico, lendário).
##  - Já pego: escuro com o visto verde. Hoje: borda dourada pulsando e a faixa HOJE. Pego hoje: o próximo tem AMANHÃ.
##  - RESGATAR entrega o prêmio de hoje e mostra cada item (caixa_tela.gd mostrar_item: caixa com ABRIR ou OK, skin
##    com EQUIPAR ou OK). Depois: a contagem até o próximo prêmio (meia-noite de Brasília).
##  - Sem resposta da nuvem ainda (hora certa), o botão espera a conexão (CONECTANDO...).
extends CanvasLayer

const DI := preload("res://scripts/diario.gd")
const SC := preload("res://scripts/sala_criar.gd")
const PR := preload("res://scripts/presentes.gd")
const CX := preload("res://scripts/caixas.gd")
const GS := preload("res://scripts/gun_skin.gd")
const BP := preload("res://scripts/battle_pass.gd")
const TS := preload("res://scripts/tempo_skin.gd")
const T := preload("res://scripts/cla_tela.gd")

const GOLD := Color(1.0, 0.79, 0.2)
const INK := Color("15110a")
const VERDE := Color(0.36, 0.86, 0.48)
const CINZA := Color(0.66, 0.69, 0.74)
const RAR := ["comum", "comum", "raro", "raro", "epico", "epico", "lendario"]   # cor de cada dia (o valor sobe)
const RAR_TXT := {"comum": "COMUM", "raro": "RARA", "epico": "ÉPICA", "lendario": "LENDÁRIA"}   # igual à revelação (caixa)
const GAP := 14.0
const TOPO := 140.0              # onde começam os cartões
const ALTO := 326.0              # altura dos cartões

var lobby: Node
var root: Control
var vs: Vector2
var _corpo: Control              # cartões e botão (refeitos a cada mudança)
var _ocupado := false            # mostrando os prêmios ganhos
var _fechando := false
var _primeira := true            # os cartões entram animados só na primeira montagem
var _pego_agora := -1            # cartão que acabou de ser pego (o visto entra animado)
var _semana: Label


func _ready() -> void:
	layer = 19
	vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP          # o saguão por trás não recebe os toques
	root.theme = T.tema()
	add_child(root)
	SC.saguao(lobby, false)
	SC.fundo(root, vs)
	SC.cabecalho(root, vs, "PRÊMIO DIÁRIO", null, "calendario", _voltar)
	_semana = DZUI.label(root, "", Vector2.ZERO, 26, GOLD, true)
	_corpo = Control.new()
	_corpo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_corpo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_corpo)
	_montar()
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)


func _voltar() -> void:
	if _fechando or _ocupado:
		return
	close()


func _unhandled_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_voltar()


func close() -> void:
	if _fechando:
		return
	_fechando = true
	SC.saguao(lobby, true)
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)


# ---------------- montagem ----------------
func _montar() -> void:
	for c in _corpo.get_children():
		_corpo.remove_child(c)
		c.queue_free()
	var completa := DI.semana_completa()
	var pode := DI.pode()
	var prox := DI.indice()                    # dia do próximo prêmio (0 = dia 1)
	var feitos := 7 if completa else prox      # cartões já pegos desta semana
	# a semana, à direita do cabeçalho
	_semana.text = Game.t("SEMANA %d") % DI.semana_vista()
	_semana.size = Vector2.ZERO
	var sw := _semana.get_minimum_size().x
	_semana.position = Vector2(vs.x - 40.0 - sw, 20)
	# frase de cima
	var sub := _rotulo(_corpo, "Entre todo dia e pegue o seu prêmio. A cada dia o prêmio fica melhor!",
		Vector2(40, 92), Vector2(vs.x - 80.0, 30), 19, CINZA, false, HORIZONTAL_ALIGNMENT_CENTER)
	DZUI.cabe(sub, vs.x - 80.0)
	# os 7 cartões, no meio da tela
	var aw := vs.x - 80.0
	var w := clampf((aw - 6.0 * GAP) / 7.8, 118.0, 184.0)
	var w7 := roundf(w * 1.8)
	w = roundf(w)
	var rw := 6.0 * w + w7 + 6.0 * GAP
	var x := roundf((vs.x - rw) * 0.5)
	for i in 7:
		var est := "falta"
		if i < feitos:
			est = "pego"
		elif i == prox and pode:
			est = "hoje"
		elif i == prox and not pode and not completa:
			est = "amanha"
		var cw := w7 if i == 6 else w
		var c := _cartao_7(Vector2(x, TOPO), Vector2(cw, ALTO), est) if i == 6 \
			else _cartao(i, Vector2(x, TOPO), Vector2(cw, ALTO), est)
		if _primeira:
			c.modulate.a = 0.0
			c.position.y += 24.0
			var tw := c.create_tween().set_parallel()
			tw.tween_property(c, "modulate:a", 1.0, 0.22).set_delay(0.05 * i)
			tw.tween_property(c, "position:y", TOPO, 0.3).set_delay(0.05 * i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		x += cw + GAP
	_primeira = false
	# botão ou contagem
	var by := TOPO + ALTO + 52.0
	if pode:
		if DI.hora_ok():
			var b := SC.botao(_corpo, Vector2(roundf(vs.x * 0.5 - 200.0), by), Vector2(400, 76), "RESGATAR", "gold",
				_resgatar, "toque", "gift")
			_pulsar(b)
		else:
			# a hora ainda não veio da nuvem: espera a conexão e confere de novo
			SC.botao(_corpo, Vector2(roundf(vs.x * 0.5 - 200.0), by), Vector2(400, 76), "CONECTANDO...", "", func(): pass, "")
			var tm := Timer.new()
			tm.wait_time = 1.0
			tm.autostart = true
			_corpo.add_child(tm)
			tm.timeout.connect(func():
				if DI.hora_ok() and not _ocupado:
					_montar())
	else:
		var cx := DZUI.panel(_corpo, Vector2(roundf(vs.x * 0.5 - 300.0), by - 4.0), Vector2(600, 96), Color(0, 0, 0, 0.45), 10,
			Color(GOLD.r, GOLD.g, GOLD.b, 0.35))
		cx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t1 := _rotulo(cx, "SEMANA COMPLETA!" if completa else "VOLTE AMANHÃ", Vector2(0, 8), Vector2(600, 40), 32,
			GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
		DZUI.cabe(t1, 560)
		var t2 := _rotulo(cx, "", Vector2(0, 58), Vector2(600, 30), 20, Color.WHITE, false, HORIZONTAL_ALIGNMENT_CENTER)
		t2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var chave := "NOVA SEMANA EM %s" if completa else "PRÓXIMO PRÊMIO EM %s"
		# à meia-noite falta() volta a 86400 sem passar pelo 0: quando o dia vira (pode), a contagem termina
		TS.live(t2, func() -> int: return 0 if DI.pode() else DI.falta(), func(tt: String) -> String: return Game.t(chave) % tt, func():
			if is_inside_tree() and not _ocupado:
				_montar())
	# como funciona (embaixo)
	var info := _rotulo(_corpo, "", Vector2(60, by + (100.0 if pode else 116.0)), Vector2(vs.x - 120.0, 48), 16,
		Color(1, 1, 1, 0.55), false,
		HORIZONTAL_ALIGNMENT_CENTER)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if pode and not DI.hora_ok():
		info.text = "É preciso estar conectado à internet para pegar o prêmio."
	else:
		info.text = "Faltou um dia? Sem problema: você continua de onde parou. Depois do dia 7, começa uma semana nova."
	DZUI.cabe_bloco(info, 48)


## cartão dos dias 1 a 6
func _cartao(i: int, pos: Vector2, sz: Vector2, est: String) -> Panel:
	var it: Dictionary = DI.itens(i)[0]
	var rar := String(RAR[i])
	var cor: Color = PR.RAR_COL[rar]
	var c := _fundo_cartao(pos, sz, est, cor)
	_faixa(c, sz.x, Game.t("DIA %d") % (i + 1), cor, false)
	# foto do prêmio com o brilho da cor atrás (dinheiro: mais maços quanto maior o valor)
	var area := Rect2(10, 48, sz.x - 20, sz.y - 48 - 92)
	_brilho(c, area.get_center(), minf(area.size.x, area.size.y) * 1.25, cor, 0.5)
	var din := String(it.get("tipo", "")) == "din"
	if din:
		_macos(c, int(it.get("n", 0)), area.grow(-6.0))
	else:
		_foto(c, it, area.grow(-6.0))
	# nome e raridade (no dinheiro, só a cor do cartão)
	var nm := _rotulo(c, "", Vector2(8, sz.y - 94), Vector2(sz.x - 16, 48), 17, Color.WHITE, false,
		HORIZONTAL_ALIGNMENT_CENTER, true)
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nm.text = _nome(it)
	_cabe_nome(nm, 48.0)
	var textos: Array[Label] = [nm]
	if not din:
		var rr := _rotulo(c, String(RAR_TXT[rar]), Vector2(8, sz.y - 40), Vector2(sz.x - 16, 24), 16, cor.lightened(0.35),
			false, HORIZONTAL_ALIGNMENT_CENTER, true)
		DZUI.cabe(rr, sz.x - 16)
		textos.append(rr)
	var ctrs: Array[Vector2] = [area.get_center()]
	_estado(c, i, sz, est, ctrs, 34.0, textos)
	return c


## cartão do dia 7: Caixa Lendária + skin lendária por 3 dias (ou dinheiro, para quem já tem todas).
## A skin é o destaque da semana: fica à direita, maior, numa placa dourada e com a foto sem as bordas vazias.
func _cartao_7(pos: Vector2, sz: Vector2, est: String) -> Panel:
	var L := DI.itens(6)
	var cor: Color = PR.RAR_COL["lendario"]
	var c := _fundo_cartao(pos, sz, est, GOLD, true)
	_faixa(c, sz.x, Game.t("DIA %d") % 7, GOLD, true)
	var area := Rect2(10, 72, sz.x - 20, sz.y - 72 - 92)
	_brilho(c, area.get_center(), maxf(area.size.x, area.size.y) * 1.15, cor, 0.55)
	var n := mini(L.size(), 2)
	var meio := 36.0                                          # coluna do "+"
	var cols: Array[Rect2] = [area]
	if n == 2:
		var w0 := roundf((area.size.x - meio) * 0.45)
		cols = [Rect2(area.position.x, area.position.y, w0, area.size.y),
			Rect2(area.position.x + w0 + meio, area.position.y, area.size.x - w0 - meio, area.size.y)]
	# primeiro as fotos (o escuro do "pego" entra entre as fotos e os nomes)
	var ctrs: Array[Vector2] = []
	for k in n:
		var it: Dictionary = L[k]
		var r: Rect2 = cols[k]
		match String(it.get("tipo", "")):
			"arma":
				var pl := DZUI.panel(c, r.position + Vector2(0, 6), r.size - Vector2(0, 12), Color(0.035, 0.025, 0.012, 0.62), 10,
					Color(GOLD.r, GOLD.g, GOLD.b, 0.6))
				pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_brilho(c, r.get_center() - Vector2(0, 14), maxf(r.size.x, r.size.y) * 0.95, Color(1.0, 0.94, 0.82), 0.32)
				_foto(c, it, Rect2(r.position + Vector2(8, 14), r.size - Vector2(16, 60)), true)
				# por quantos dias vale, num selinho com relógio embaixo da foto (relógio e texto centrados juntos)
				var pw := minf(r.size.x - 14.0, 132.0)
				var d := DZUI.panel(c, Vector2(roundf(r.get_center().x - pw * 0.5), r.end.y - 42.0), Vector2(pw, 26),
					Color(0.06, 0.045, 0.02, 0.95), 13, GOLD)
				d.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var dl := _rotulo(d, "", Vector2.ZERO, Vector2(pw - 30.0, 26), 14, GOLD, false, HORIZONTAL_ALIGNMENT_LEFT, true)
				dl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				var dias := int(it.get("dias", 0))
				dl.text = Game.t("POR %d DIAS") % dias
				if DZUI.largura(dl) * 0.88 > pw - 30.0:
					dl.text = Game.t("%d DIAS") % dias
				DZUI.cabe(dl, pw - 30.0)
				var tw := minf(DZUI.largura(dl), pw - 30.0)
				var x0 := roundf((pw - (16.0 + 5.0 + tw)) * 0.5)
				DZUI.icon(d, "clock", Vector2(x0, 5), 16, GOLD)
				dl.position.x = x0 + 21.0
				dl.size.x = tw + 2.0
			"din":
				_macos(c, int(it.get("n", 0)), r.grow(-4.0))
			_:
				_foto(c, it, r.grow(-2.0))
		ctrs.append(r.get_center())
	if n == 2:
		_mais(c, Vector2(cols[0].end.x + meio * 0.5, area.get_center().y))
	var tt := _rotulo(c, "PRÊMIO DA SEMANA", Vector2(8, 44), Vector2(sz.x - 16, 24), 16, GOLD, false,
		HORIZONTAL_ALIGNMENT_CENTER, true)
	DZUI.cabe(tt, sz.x - 16)
	# nomes, cada um na sua metade (encolhe ou quebra em 2 linhas sem encostar na borda)
	var textos: Array[Label] = [tt]
	for k in n:
		var r: Rect2 = cols[k]
		var nm := _rotulo(c, "", Vector2(r.position.x + 2.0, sz.y - 94), Vector2(r.size.x - 4.0, 48), 15, Color.WHITE, false,
			HORIZONTAL_ALIGNMENT_CENTER, true)
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		nm.text = _nome(L[k])
		_cabe_nome(nm, 48.0)
		textos.append(nm)
	var rr := _rotulo(c, String(RAR_TXT["lendario"]), Vector2(8, sz.y - 40), Vector2(sz.x - 16, 24), 16,
		cor.lightened(0.35), false, HORIZONTAL_ALIGNMENT_CENTER, true)
	DZUI.cabe(rr, sz.x - 16)
	textos.append(rr)
	_estado(c, 6, sz, est, ctrs, 27.0 if n == 2 else 34.0, textos)
	return c


## o "+" entre os dois prêmios do dia 7: bolinha escura com a cruz dourada (aparece bem no fundo dourado)
func _mais(c: Control, ctr: Vector2) -> void:
	var r := 12.0
	var b := DZUI.panel(c, (ctr - Vector2(r, r)).round(), Vector2(r, r) * 2.0, Color(0.08, 0.06, 0.03, 0.94), int(r), GOLD)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for v: Vector2 in [Vector2(14, 4), Vector2(4, 14)]:
		var x := ColorRect.new()
		x.color = GOLD
		x.size = v
		x.position = Vector2(r, r) - v * 0.5
		x.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(x)


func _fundo_cartao(pos: Vector2, sz: Vector2, est: String, cor: Color, dourado := false) -> Panel:
	var c := Panel.new()
	c.position = pos
	c.size = sz
	c.pivot_offset = sz * 0.5
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.085, 0.07, 0.04, 0.97) if dourado else Color(0.055, 0.06, 0.075, 0.97)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.55) if dourado else Color(cor.r, cor.g, cor.b, 0.35)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 8
	if est == "hoje":
		sb.set_border_width_all(3)
		sb.border_color = GOLD
		sb.shadow_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.5)
		sb.shadow_size = 14
		var tw := c.create_tween().set_loops()
		tw.tween_property(sb, "shadow_size", 22, 0.7).set_trans(Tween.TRANS_SINE)
		tw.tween_property(sb, "shadow_size", 10, 0.7).set_trans(Tween.TRANS_SINE)
	c.add_theme_stylebox_override("panel", sb)
	_corpo.add_child(c)
	return c


## faixa de cima do cartão com o dia (no dia 7, dourada com estrelas)
func _faixa(c: Control, w: float, txt: String, cor: Color, dourado: bool) -> void:
	var f := Panel.new()
	f.position = Vector2(2, 2)
	f.size = Vector2(w - 4, 36)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.95) if dourado else Color(cor.r * 0.55, cor.g * 0.55, cor.b * 0.55, 0.95)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	f.add_theme_stylebox_override("panel", sb)
	c.add_child(f)
	var l := _rotulo(f, txt, Vector2.ZERO, f.size, 22, INK if dourado else Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if dourado:
		var lw := minf(l.get_minimum_size().x, f.size.x - 80.0)
		for s: float in [-1.0, 1.0]:
			var ix: float = f.size.x * 0.5 + s * (lw * 0.5 + 14.0) - 10.0
			DZUI.icon(f, "star", Vector2(ix, 8), 20, INK)


## o que o cartão mostra por cima conforme o estado: visto (pego), HOJE ou AMANHÃ.
## ctrs: o meio de cada foto (um visto em cada); textos: nomes e raridade (ficam por cima do escuro)
func _estado(c: Panel, i: int, sz: Vector2, est: String, ctrs: Array[Vector2], r: float, textos: Array[Label]) -> void:
	match est:
		"pego":
			# o escuro cobre a faixa e as fotos; os nomes ficam por cima, em cinza claro (dá para ler o que foi ganho)
			var sombra := DZUI.panel(c, Vector2.ZERO, sz, Color(0, 0, 0, 0.58), 10, Color(0, 0, 0, 0))
			sombra.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if not textos.is_empty():
				c.move_child(sombra, textos[0].get_index())
			for l in textos:
				l.modulate = Color(0.66, 0.66, 0.66)
				if l.position.y >= sz.y - 42.0:
					l.visible = false                 # a raridade dá lugar ao RESGATADO
			var bolas: Array[Panel] = []
			for ctr in ctrs:
				var bola := DZUI.panel(c, (ctr - Vector2(r, r)).round(), Vector2(r, r) * 2.0, Color(0.08, 0.3, 0.15, 0.95),
					int(r), VERDE)
				bola.mouse_filter = Control.MOUSE_FILTER_IGNORE
				(bola.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(3)
				var ic := roundf(r * 1.18)
				DZUI.icon(bola, "check", Vector2(r - ic * 0.5, r - ic * 0.5), int(ic), VERDE)
				bolas.append(bola)
			var pl := _rotulo(c, "RESGATADO", Vector2(8, sz.y - 40), Vector2(sz.x - 16, 24), 16, VERDE, false,
				HORIZONTAL_ALIGNMENT_CENTER, true)
			DZUI.cabe(pl, sz.x - 16)
			if i == _pego_agora:
				for bola in bolas:
					bola.pivot_offset = Vector2(r, r)
					bola.scale = Vector2.ZERO
					var tw := bola.create_tween()
					tw.tween_property(bola, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				sombra.modulate.a = 0.0
				sombra.create_tween().tween_property(sombra, "modulate:a", 1.0, 0.25)
		"hoje", "amanha":
			var hoje := est == "hoje"
			var pw := clampf(sz.x * 0.7, 96.0, 150.0)
			var p := DZUI.panel(c, Vector2(roundf((sz.x - pw) * 0.5), sz.y - 15.0), Vector2(pw, 30),
				GOLD if hoje else Color(0.1, 0.11, 0.13, 0.98), 15, Color(1, 0.95, 0.75) if hoje else Color(1, 1, 1, 0.45))
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pl := _rotulo(p, "HOJE" if hoje else "AMANHÃ", Vector2.ZERO, Vector2(pw, 30), 16, INK if hoje else Color.WHITE,
				false, HORIZONTAL_ALIGNMENT_CENTER, true)
			pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			DZUI.cabe(pl, pw - 12.0)


## foto do item dentro do retângulo (mantém a proporção). recortar: tira as bordas transparentes antes (skins)
func _foto(c: Control, it: Dictionary, r: Rect2, recortar := false) -> void:
	var p := PR.icone(it)
	if p == "" or not ResourceLoader.exists(p):
		return
	var tex: Texture2D = load(p)
	if recortar and tex != null:
		var img := tex.get_image()
		if img != null and not img.is_empty() and not img.is_compressed():
			var ur := img.get_used_rect().grow(2).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
			if ur.size.x > 8 and ur.size.y > 8 and ur.size != img.get_size():
				var at := AtlasTexture.new()
				at.atlas = tex
				at.region = Rect2(ur)
				tex = at
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = r.position
	t.size = r.size
	c.add_child(t)


## dinheiro: 1, 2 ou 3 maços conforme o valor, para o prêmio crescer também na foto ($ 300, $ 600, $ 1.000)
func _macos(c: Control, n: int, r: Rect2) -> void:
	var k := 1 if n < 500 else (2 if n < 900 else 3)
	var lado := minf(r.size.x, r.size.y)
	var s: float = lado * [0.8, 0.66, 0.58][k - 1]
	var offs: Array[Vector2] = [Vector2.ZERO]
	if k == 2:
		offs = [Vector2(-0.16, -0.1), Vector2(0.16, 0.1)]
	elif k == 3:
		offs = [Vector2(-0.2, -0.1), Vector2(0.2, -0.1), Vector2(0.0, 0.13)]
	for o in offs:
		var q := Rect2(r.get_center() + o * lado - Vector2(s, s) * 0.5, Vector2(s, s))
		_foto(c, {"tipo": "din", "n": n}, q)


## brilho redondo da cor do prêmio atrás da foto
func _brilho(c: Control, ctr: Vector2, d: float, cor: Color, a: float) -> void:
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(cor.r, cor.g, cor.b, a))
	gr.set_color(1, Color(cor.r, cor.g, cor.b, 0.0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = ctr - Vector2(d, d) * 0.5
	t.size = Vector2(d, d)
	c.add_child(t)


## nome do item no cartão ($ 300, CAIXA TÁTICA, nome da skin), já na língua do jogador
func _nome(it: Dictionary) -> String:
	match String(it.get("tipo", "")):
		"caixa":
			return Game.tu(String(CX.info(String(it.get("id", "comum"))).get("nome", "Caixa")))
		"arma":
			return Game.tu(String(GS.info(String(it.get("id", ""))).get("name", "SKIN")))
	return PR.nome(it)


## nome de prêmio em até 2 linhas: diminui a letra até o bloco caber na altura h e nenhuma palavra passar da largura
## (em francês, russo etc. as palavras são compridas: assim a linha nunca quebra no meio da palavra)
func _cabe_nome(l: Label, h: float) -> void:
	var t := l.text.to_upper() if l.uppercase else l.text
	var f: Font = l.get_theme_font("font")
	var fs0 := l.get_theme_font_size("font_size")
	var fs := fs0
	var lim := maxi(9, int(round(fs0 * 0.55)))
	var w := l.size.x
	while fs > lim and (_maior_palavra(f, t, fs) > w or f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, w, fs, -1,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND).y > h):
		fs -= 1
	if fs != fs0:
		l.add_theme_font_size_override("font_size", fs)


func _maior_palavra(f: Font, t: String, fs: int) -> float:
	var m := 0.0
	for p in t.split(" ", false):
		m = maxf(m, f.get_string_size(p, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	return m


## Label do jeito certo: criado vazio, com tamanho e alinhamento, e só então o texto (senão o tamanho trava no antigo)
func _rotulo(pai: Control, txt: String, pos: Vector2, sz: Vector2, fs: int, cor: Color, titulo := false,
		al := HORIZONTAL_ALIGNMENT_LEFT, negrito := false) -> Label:
	var l := DZUI.label(pai, "", pos, fs, cor, titulo, negrito)
	l.size = sz
	l.horizontal_alignment = al
	l.text = txt
	return l


func _pulsar(b: Control) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween().set_loops()
	tw.tween_property(b, "scale", Vector2.ONE * 1.04, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(b, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE)


# ---------------- resgatar ----------------
func _resgatar() -> void:
	if _ocupado or _fechando:
		return
	var i := DI.indice()
	var L := DI.resgatar()
	if L.is_empty():
		_montar()
		return
	_ocupado = true
	DZUI.som("premio")
	if is_instance_valid(lobby) and lobby.has_method("_refresh"):
		lobby.call("_refresh")
	_pego_agora = i
	_montar()
	_pego_agora = -1
	get_tree().create_timer(0.55).timeout.connect(func():
		if not is_inside_tree():
			return
		# a revelação fica sozinha na tela: o calendário some por trás (senão aparece fraquinho pelo fundo)
		_corpo.create_tween().tween_property(_corpo, "modulate:a", 0.0, 0.15)
		_um_por_um(L, 0))


func _um_por_um(L: Array, k: int) -> void:
	if not is_inside_tree():
		return
	if k >= L.size():
		_ocupado = false
		_montar()
		_corpo.create_tween().tween_property(_corpo, "modulate:a", 1.0, 0.2)
		return
	load("res://scripts/caixa_tela.gd").mostrar_item(self, L[k], func(_a): _um_por_um(L, k + 1))
