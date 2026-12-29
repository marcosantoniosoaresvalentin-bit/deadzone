## Tela de escolha de MODO (igual à do jogo): abas Battle Royale · Contra Squad · Duelo · Treinamento,
## mapas com foto, tamanho da equipe, Ranqueada/Normal (só no Battle Royale), completar equipe e CONFIRMAR.
## O Battle Royale tem dois mapas (Ilha Zona Morta e Deserto Rubro): o cartão mostra o escolhido (tamanho,
## jogadores, lugares) e TROCAR MAPA abre a escolha em cartões grandes (scripts/mapa_escolha.gd).
## O Treinamento tem dois mapas: o Campo de Treino e a Ilha de Passeio (passeio livre com quem estiver nela, chat).
extends CanvasLayer

const Baixar = preload("res://scripts/baixar.gd")
const RTS = preload("res://scripts/rank_temporada.gd")
const BP = preload("res://scripts/battle_pass.gd")
const ME = preload("res://scripts/mapa_escolha.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const SC = preload("res://scripts/sala_criar.gd")
const CH := 14.0               # chanfro das fotos e cartões (o do TEMA)

var done: Callable
var tab := "br"
var team := "squad"
var ranked := true
var fill := true
var map_i := 0               # mapa escolhido dentro da aba
var root: Control
var body: Control
var _mapas: Control          # escolha do mapa aberta (por cima da tela)
var _anim_mapa := false      # o mapa acabou de trocar: a foto nova aparece com animação
var _map_tab := {}           # mapa escolhido em cada aba enquanto a tela está aberta

const TABS := [
	["br", "Battle Royale", [["Ilha Zona Morta", "4 km × 4 km", "100 jogadores · cidades, vilas, porto, presídio, hospital e a Ilha Zênite", "map_br"],
		["Deserto Rubro", "2 km × 2 km", "50 jogadores · vila, posto, mina, estação, base militar, cânion e oásis", "map_deserto"]], [["solo", "Solo"], ["duo", "Dupla"], ["trio", "Trio"], ["squad", "Squad"]]],
	["sq", "Contra Squad", [["Moenda", "148 m × 168 m", "Mapa fechado feito para o Contra Squad · bases protegidas longe uma da outra · três caminhos com muita cobertura · troca de lado a cada rodada · quem vencer 5 rodadas leva", "map_cs1"],
		["Arenas da Ilha", "5 cidades", "Vermelho contra amarelo · arena sorteada a cada rodada · loja · quem vencer 5 rodadas leva", "map_sq"]], [["trio", "Trio"], ["squad", "Squad"]]],
	["du", "Duelo", [["Pátio de Containers", "30 m × 70 m", "Mano a mano entre os contêineres", "map_du"]], [["1v1", "1 x 1"], ["2v2", "2 x 2"]]],
	["tr", "Treinamento", [["Campo de Treino", "80 m × 244 m", "Mesas com todas as armas e itens · alvos de 10 a 200 m", "map_tr"],
		["Ilha de Passeio", "160 m × 160 m", "Passeio livre com quem estiver na ilha · chat, bancos, luneta, farol, cachoeira e praia", "map_ilha"]], []],
]

func _ready() -> void:
	layer = 15
	tab = Game.sel.tab
	team = Game.sel.team
	ranked = bool(Game.sel.ranked) and RTS.pode_ranqueada()     # Ranqueada fechada: começa no Normal
	fill = Game.sel.fill
	map_i = _map_index(String(Game.sel.get("map", "")))
	root = ColorRect.new()
	(root as ColorRect).color = TEMA.GRAFITE     # opaco: os ícones do saguão não aparecem atrás das abas
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = TEMA.tema()                     # o tema do jogo não atravessa a camada
	add_child(root)
	_paint()
	TEMA.entrar(self)

func _paint() -> void:
	for c in root.get_children():
		c.queue_free()
	var vp := get_viewport().get_visible_rect().size
	SC.fundo(root, vp)
	# topo: o cabeçalho do TEMA com voltar e "MODO DE JOGO" (a segunda palavra em verde)
	var cab := TEMA.cabecalho(root, "MODO DE", func(): queue_free(), false, "fechar")
	var tl: Label = cab.titulo
	var jl := TEMA.rotulo(tl.get_parent(), "", "titulo_tela", TEMA.VERDE_CLARO)
	jl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	jl.size_flags_vertical = Control.SIZE_FILL
	jl.text = "JOGO"
	# medidas: coluna dos modos à esquerda, o cartão do mapa no meio e o painel das opções à direita
	var a := TEMA.area_util(root)
	var top := TEMA.ALT_CABECALHO + 14.0
	var bar_h := 76.0
	var bar_y := vp.y - 16.0 - bar_h
	var h := bar_y - 12.0 - top
	var gap := 14.0
	var col_w := clampf(roundf(a.size.x * 0.17), 200.0, 280.0)
	var side_w := clampf(roundf(a.size.x * 0.215), 260.0, 330.0)
	var cx := a.position.x + col_w + gap
	var cw := a.size.x - col_w - side_w - gap * 2.0
	var sx := cx + cw + gap
	# os modos: cartões com a foto, o nome e o estado (escolhido / EM BREVE)
	var nt := TABS.size()
	var mh := floorf((h - 10.0 * (nt - 1)) / nt)
	for i in nt:
		_cartao_modo(Rect2(a.position.x, top + i * (mh + 10.0), col_w, mh), TABS[i])
	var T := _tab()
	# cartão do mapa: a foto chanfrada com o degradê embaixo e o nome. Battle Royale (mais de um mapa): tamanho,
	# jogadores e lugares principais, e TROCAR MAPA (ou tocar na foto) abre a escolha em cartões grandes
	var m: Array = T[2][clampi(map_i, 0, T[2].size() - 1)]
	var breve := tab in Game.MODOS_EM_BREVE       # modo ainda não lançado: só o cartão, com o selo EM BREVE
	var multi: bool = (tab == "br" or tab == "sq") and T[2].size() > 1 and not breve
	var card := Control.new()
	card.position = Vector2(cx, top)
	card.size = Vector2(cw, h)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)
	var W := card.size.x
	var H := card.size.y
	var foto := ME.foto_mapa(card, ME.textura(String(m[3])), Rect2(Vector2.ZERO, card.size), CH, 5, 0.4 if multi else 0.62)
	if multi:
		DZUI.hit(card, _abre_mapas, "abrir")
	# mapa que não vem no APK e ainda não foi baixado: escurecido com a nuvem no meio (tocar baixa; um mapa por vez)
	var mid := Baixar.mapa_de(tab, String(m[0])) if tab != "tr" and not breve else ""
	if mid != "":
		ME.nuvem_redonda(card, Rect2(Vector2.ZERO, card.size), [mid], CH, 5, 130.0)
	if breve:
		var veu := Panel.new()
		veu.size = card.size
		veu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		veu.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"cor_topo": Color(0, 0, 0, 0.55),
			"cor_base": Color(0, 0, 0, 0.62), "borda": 0.0, "chanfros": [CH, 0, CH, 0], "hachura": 9.0,
			"cor_hachura": Color(1, 1, 1, 0.025)}))
		card.add_child(veu)
		_selo(card, Vector2(W * 0.5 - 180, (H - 92) * 0.5 - 44), Vector2(360, 88), 54)
	var cap := Control.new()
	cap.size = card.size
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(cap)
	if multi:
		# nome (e NOVO), tamanho e jogadores, lugares principais; TROCAR MAPA embaixo à direita
		var inf := ME.info(String(m[0]))
		var bt := _botao_trocar(card, T[2])
		var nl := TEMA.rotulo(cap, "", "titulo_tela", Color.WHITE)
		nl.add_theme_font_size_override("font_size", 48)
		nl.position = Vector2(26, H - 168)
		nl.text = m[0]
		ME.sombra(nl)
		DZUI.cabe(nl, W * 0.62)
		if bool(inf.get("novo", false)):
			ME.selo_novo(cap, Vector2(26 + minf(DZUI.largura(nl), W * 0.62) + 16, H - 152), 18)
		var px := 26.0
		px += ME.chip(cap, Vector2(px, H - 98), "map", String(m[1])).size.x + 8.0
		if inf.has("jog"):
			ME.chip(cap, Vector2(px, H - 98), "team", "%d JOGADORES" % int(inf.jog))
		# lugares principais: os que couberem do lado do botão, com a letra do tamanho normal
		var lg: Array = inf.get("lugares", [])
		if not lg.is_empty():
			DZUI.icon(cap, "pin", Vector2(26, H - 48), 18, TEMA.VERDE_CLARO)
			var pl := TEMA.rotulo(cap, "", "corpo_medio", Color("dfe3de"))
			pl.add_theme_font_size_override("font_size", 17)
			pl.position = Vector2(50, H - 51)
			var lw := bt.position.x - 50.0 - 20.0
			for k in range(lg.size(), 0, -1):
				pl.text = " · ".join(PackedStringArray(lg.slice(0, k)))
				if DZUI.largura(pl) <= lw:
					break
			ME.sombra(pl, 0.6)
			DZUI.cabe(pl, lw)
	else:
		# um mapa só: o nome e o tamanho (a descrição do modo fica no painel da direita)
		var nl2 := TEMA.rotulo(cap, "", "titulo_tela", Color.WHITE)
		nl2.add_theme_font_size_override("font_size", 44)
		nl2.position = Vector2(26, H - 112)
		nl2.text = m[0]
		ME.sombra(nl2)
		DZUI.cabe(nl2, W - 52)
		ME.chip(cap, Vector2(26, H - 54), "map", String(m[1]))
	ME.moldura(card, card.size, false, CH)
	# acabou de trocar de mapa: a foto nova aparece aproximando de leve e o nome entra da esquerda
	if _anim_mapa:
		_anim_mapa = false
		foto.modulate.a = 0.0
		foto.set_meta("zoom", 1.08)
		cap.position.x = -22.0
		cap.modulate.a = 0.0
		var tw := card.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(foto, "modulate:a", 1.0, 0.3)
		tw.tween_method(func(z: float):
			foto.set_meta("zoom", z)
			foto.queue_redraw(), 1.08, 1.0, 0.65)
		tw.tween_property(cap, "position:x", 0.0, 0.38).set_delay(0.1)
		tw.tween_property(cap, "modulate:a", 1.0, 0.3).set_delay(0.1)
		ME.brilhar(foto, 0.25, 0.7)
	# lateral: Ranqueada / Normal (só Battle Royale)
	var side := TEMA.painel(root, Vector2(sx, top), Vector2(side_w, h), "normal")
	var sw := side_w - 36.0
	if tab == "br":
		# Ranqueada: na 1ª temporada do jogador só abre no nível do Passe (rank_temporada.gd); fechada fica com cadeado
		var pode := RTS.pode_ranqueada()
		if not pode:
			ranked = false
		SC.titulo_secao(side, "trophy", "TIPO DE PARTIDA", Vector2(18, 18), sw)
		for i in 2:
			var v := i == 0
			var rb := _opcao(side, Vector2(18, 60 + i * 64), Vector2(sw, 56), ["Ranqueada", "Normal"][i], ["medal", "target"][i],
				ranked == v)
			rb.pressed.connect(func(): ranked = v; _paint())
			if i == 0 and not pode:
				rb.disabled = true
				rb.icon = TEMA.icone_tex("lock")
		if pode:
			var dl := TEMA.rotulo(side, "", "legenda", TEMA.TEXTO_2)
			dl.position = Vector2(18, 196)
			dl.size = Vector2(sw, 48)
			dl.text = "Ranqueada vale pontos de patente.\nNormal não mexe na patente."
			DZUI.cabe(dl, sw)
		else:
			_cadeado(side)
	elif T[2].size() > 1 and tab != "sq":
		# mais de um mapa na aba (Treinamento): escolhe aqui (o Contra Squad troca pelo cartão, como o Battle Royale,
		# e aqui mostra o que o mapa escolhido tem)
		SC.titulo_secao(side, "map", "MAPA", Vector2(18, 18), sw)
		var n: int = T[2].size()
		var oh := clampf((h - 60.0 - 18.0 - 12.0 * (n - 1)) / n, 56.0, 170.0)
		for i in n:
			var v: int = i
			var mb := _opcao_mapa(side, Vector2(18, 60 + i * (oh + 12.0)), Vector2(sw, oh), T[2][i], i == map_i)
			mb.pressed.connect(func(): map_i = v; _paint())
		# (o que tem no mapa escolhido vai na barra de baixo, que no Treinamento não tem equipe para escolher)
	else:
		# o nome do modo e o que ele tem (a descrição traduzida inteira, um pedaço por linha)
		SC.titulo_secao(side, "map", T[1], Vector2(18, 18), sw)
		_descricao(side, String(m[2]), 62.0, sw, h - (110.0 if tab == "sq" and not breve else 0.0))     # (o resumo embaixo)
	# embaixo do painel, logo acima do CONFIRMAR: o que vai ser confirmado (mapa, equipe e o tipo de partida)
	if not breve and (tab == "br" or tab == "sq"):
		var linhas: Array = [["map", String(m[0])]]
		for o in T[3]:
			if String(o[0]) == team:
				linhas.append(["team", String(o[1])])
		if tab == "br":
			linhas.append(["medal" if ranked else "target", "Ranqueada" if ranked else "Normal"])
		var ry := h - 18.0 - linhas.size() * 34.0
		var dv := ColorRect.new()
		dv.color = Color(TEMA.METAL, 0.22)
		dv.position = Vector2(18, ry - 12.0)
		dv.size = Vector2(sw, 1)
		dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.add_child(dv)
		for i in linhas.size():
			DZUI.icon(side, String(linhas[i][0]), Vector2(18, ry + i * 34.0 + 5.0), 20, TEMA.VERDE_CLARO)
			var rl := TEMA.rotulo(side, "", "corpo_forte", TEMA.TEXTO)
			rl.add_theme_font_size_override("font_size", 17)
			rl.position = Vector2(48, ry + i * 34.0)
			rl.size = Vector2(sw - 30.0, 30)
			rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			rl.text = String(linhas[i][1])
			DZUI.cabe(rl, sw - 30.0)
	# barra de baixo: equipe, completar, confirmar
	var bar := TEMA.painel(root, Vector2(a.position.x, bar_y), Vector2(sx - gap - a.position.x, bar_h), "elevado")
	var bx := 14.0
	for o in ([] if breve else T[3]):
		var k: String = o[0]
		var tb := TEMA.aba(bar, String(o[1]), Callable(), "", false, "toque")
		tb.pressed.connect(func(): team = k; _paint())
		TEMA.marcar_aba(tb, team == k)
		tb.position = Vector2(bx, (bar_h - 52) * 0.5)
		tb.size = Vector2(128, 52)
		DZUI.cabe(tb, 128 - 12)
		bx += 134
	if breve:
		# modo que ainda não abriu: os tamanhos de equipe que ele vai ter, só para ver (não são botões)
		DZUI.icon(bar, "lock", Vector2(bx + 4, (bar_h - 26) * 0.5), 26, TEMA.TEXTO_3)
		bx += 42.0
		for o in T[3]:
			var tg := ME.chip(bar, Vector2(bx, (bar_h - 40) * 0.5), "team", String(o[1]), 18, 40.0)
			tg.modulate = Color(1, 1, 1, 0.75)
			bx += tg.size.x + 8.0
	elif T[3].is_empty():
		# sem equipe para escolher (Treinamento): o que tem no mapa escolhido
		DZUI.icon(bar, "map", Vector2(22, (bar_h - 28) * 0.5), 28, TEMA.VERDE_CLARO)
		var dl2 := TEMA.rotulo(bar, "", "corpo_medio", TEMA.TEXTO)
		dl2.position = Vector2(62, 0)
		dl2.size = Vector2(bar.size.x - 62 - 20, bar_h)
		dl2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dl2.text = m[2]
		DZUI.cabe(dl2, bar.size.x - 82)
	var ok := TEMA.botao(root, "CONFIRMAR", Callable(), "principal", "check", "confirmar")
	ok.size = Vector2(side_w, bar_h)
	ok.position = Vector2(sx, bar_y)
	# Contra Squad sempre completa as duas equipes (3 x 3 no Trio, 4 x 4 no Squad): sem a opção de completar
	if tab != "tr" and tab != "sq" and not breve:
		var fb := _chave(bar, Vector2(bx + 10, (bar_h - 52) * 0.5), "Completar equipe", fill, bar.size.x - bx - 34.0)
		fb.toggled.connect(func(v): fill = v)
	if breve:
		ok.text = "EM BREVE"
		ok.icon = null
		ok.disabled = true
		ME.cabe_botao(ok, side_w - 6)
		ok.size = Vector2(side_w, bar_h)          # (a letra menor deixa o botão voltar ao tamanho da coluna)
		return
	ME.cabe_botao(ok, side_w - 6)
	ok.size = Vector2(side_w, bar_h)
	ok.pressed.connect(_confirm)
	TEMA.brilho_corrida(ok)

## cartão de um modo na coluna da esquerda: a foto do primeiro mapa, o nome e o estado (o escolhido tem a borda
## verde-oliva clara, a marca do lado esquerdo e o brilho em volta; EM BREVE no canto). Tocar troca de aba
func _cartao_modo(r: Rect2, t: Array) -> Button:
	var k: String = t[0]
	var on: bool = k == tab
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	var e := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, e)
	b.position = r.position
	b.size = r.size
	root.add_child(b)
	if on:
		ME.halo(b, r.size, 12.0)
	var foto := ME.foto_mapa(b, ME.textura(String(t[2][0][3])), Rect2(Vector2.ZERO, r.size), 12.0, 5, 0.28, 0.92)
	foto.modulate = Color.WHITE if on else Color(0.58, 0.6, 0.62)
	var nl := TEMA.rotulo(b, "", "titulo_secao", TEMA.TEXTO if on else Color("c9cec8"))
	nl.position = Vector2(18, r.size.y - 44)
	nl.size = Vector2(r.size.x - 30, 36)
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nl.text = String(t[1])
	ME.sombra(nl, 0.8)
	DZUI.cabe(nl, r.size.x - 30)
	if k in Game.MODOS_EM_BREVE:
		_selo(b, Vector2(r.size.x - 12 - 104, 10), Vector2(104, 26), 14)
	ME.moldura(b, r.size, on, 12.0)
	if on:
		TEMA.marca_selecao(b, TEMA.VERDE_CLARO, true, 5.0, [12, 0, 12, 0])
	DZUI.com_som(b, "aba")
	b.pressed.connect(func(): _set_tab(k))
	TEMA.animar_toque(b)
	return b

## opção do painel da direita (Ranqueada / Normal, os mapas do Treinamento): item de lista do TEMA, marcado em verde
func _opcao(pai: Control, pos: Vector2, tam: Vector2, texto: String, icone: String, marcado: bool) -> Button:
	var b := TEMA.aba(pai, texto, Callable(), icone, true, "toque")
	TEMA.marcar_aba(b, marcado)
	b.position = pos
	b.size = tam
	ME.cabe_botao(b, tam.x - 8)
	return b

## mapa do Treinamento no painel da direita: cartão com a foto do mapa e o nome (como os cartões dos modos, menor);
## o escolhido fica aceso com a moldura verde
func _opcao_mapa(pai: Control, pos: Vector2, tam: Vector2, mp: Array, marcado: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	var e := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, e)
	b.position = pos
	b.size = tam
	pai.add_child(b)
	var foto := ME.foto_mapa(b, ME.textura(String(mp[3])), Rect2(Vector2.ZERO, tam), 10.0, 5, 0.3, 0.92)
	foto.modulate = Color.WHITE if marcado else Color(0.55, 0.57, 0.59)
	var nl := TEMA.rotulo(b, "", "titulo_secao", TEMA.TEXTO if marcado else Color("c9cec8"))
	nl.add_theme_font_size_override("font_size", 24)
	nl.position = Vector2(40, tam.y - 40)
	nl.size = Vector2(tam.x - 52, 32)
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nl.text = String(mp[0])
	ME.sombra(nl, 0.8)
	DZUI.cabe(nl, tam.x - 52)
	DZUI.icon(b, "pin", Vector2(14, tam.y - 36), 22, TEMA.VERDE_CLARO if marcado else Color("c9cec8"))
	ME.moldura(b, tam, marcado, 10.0)
	DZUI.com_som(b, "toque")
	TEMA.animar_toque(b)
	return b

## a descrição do mapa (chave traduzida inteira) partida nos " · ", um pedaço por linha com a setinha verde
func _descricao(side: Control, txt: String, y0: float, sw: float, h: float) -> void:
	var y := y0
	for parte in Game.t(txt).split(" · ", false):
		DZUI.icon(side, "next", Vector2(16, y + 2), 18, TEMA.VERDE_CLARO)
		var pl2 := TEMA.rotulo(side, "", "corpo", TEMA.TEXTO_2)
		pl2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # já traduzido
		pl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pl2.position = Vector2(42, y)
		pl2.size = Vector2(sw - 24.0, 0)
		pl2.text = String(parte).strip_edges()
		var ph := pl2.get_minimum_size().y
		pl2.size.y = ph
		y += ph + 12.0
		if y > h - 40.0:
			break

## chave liga/desliga (Completar equipe): botão do TEMA com o texto e a chavinha desenhada à direita
func _chave(pai: Control, pos: Vector2, texto: String, ligado: bool, larg_max: float) -> Button:
	var b := Button.new()
	b.text = ""
	b.toggle_mode = true
	b.button_pressed = ligado
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	TEMA.aplicar_nivel(b, "corpo_forte")
	var off := TEMA.caixa_botao("secundario", "normal", {"content_margin_right": 74.0, "riscos": 0})
	var on := TEMA.caixa_botao("secundario", "normal", {"content_margin_right": 74.0, "riscos": 0,
		"cor_borda": Color(TEMA.VERDE_CLARO, 0.7), "cor_borda_base": Color(TEMA.VERDE_CLARO, 0.25),
		"brilho_cor": Color(TEMA.VERDE_CLARO, 0.1), "brilho_alt": 0.5})
	for st in ["normal", "hover", "disabled"]:
		b.add_theme_stylebox_override(st, off)
	for st in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, on)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, TEMA.TEXTO)
	pai.add_child(b)
	b.position = pos
	b.text = texto
	var w := clampf(DZUI.largura(b) + 8.0, 200.0, maxf(200.0, larg_max))
	b.size = Vector2(w, 52)
	DZUI.cabe(b, w - 8.0)
	var sw := Control.new()
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sw.position = Vector2(w - 64, 13)
	sw.size = Vector2(48, 26)
	b.add_child(sw)
	var trilho_off := TEMA.caixa({"cor_topo": Color(TEMA.GRAFITE, 0.95), "cor_base": Color(TEMA.GRAFITE_2, 0.95),
		"borda": 1.0, "cor_borda": Color(TEMA.METAL, 0.4), "cor_borda_base": Color(TEMA.METAL, 0.15), "filete": 0.0,
		"chanfros": [5, 0, 5, 0]})
	var trilho_on := TEMA.caixa({"cor_topo": Color("5b6e3b"), "cor_base": Color("3c4b25"), "borda": 1.0,
		"cor_borda": Color(TEMA.VERDE_CLARO, 0.8), "cor_borda_base": Color(TEMA.VERDE_CLARO, 0.35), "filete": 0.0,
		"chanfros": [5, 0, 5, 0]})
	sw.draw.connect(func():
		var lig := b.button_pressed
		sw.draw_style_box(trilho_on if lig else trilho_off, Rect2(Vector2.ZERO, sw.size))
		var kx := sw.size.x - 23.0 if lig else 3.0
		var pts := PackedVector2Array([Vector2(kx + 4, 3), Vector2(kx + 20, 3), Vector2(kx + 20, 19), Vector2(kx + 16, 23),
			Vector2(kx, 23), Vector2(kx, 7)])
		sw.draw_colored_polygon(pts, TEMA.TEXTO if lig else TEMA.METAL))
	b.toggled.connect(func(_v: bool): sw.queue_redraw())
	DZUI.com_som(b, "toque")
	TEMA.animar_toque(b)
	return b

## botão TROCAR MAPA (embaixo à direita do cartão do mapa): ícone, texto e a foto pequena de cada um dos outros
## mapas (com o selo NOVO no canto se algum deles for novo). Apertar afunda um pouco; solto abre a escolha do mapa.
func _botao_trocar(card: Control, ms: Array) -> Control:
	var h := 64.0
	var p := Panel.new()
	p.size = Vector2(10, h)
	card.add_child(p)
	DZUI.icon(p, "swap", Vector2(16, (h - 30) * 0.5), 30, TEMA.VERDE_CLARO)
	var l := TEMA.rotulo(p, "", "botao", TEMA.TEXTO)
	l.add_theme_font_size_override("font_size", 24)
	l.position = Vector2(56, 0)
	l.text = "TROCAR MAPA"
	var lw := minf(DZUI.largura(l), 230.0)
	l.size = Vector2(lw + 4, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, lw + 2)
	var x := 56.0 + lw + 14.0
	var novo := false
	for i in ms.size():
		if i == map_i:
			continue
		var r := Rect2(x, 10, 66, h - 20)
		ME.foto_mapa(p, ME.textura(String(ms[i][3])), r, 6.0, 5)
		var bd := Panel.new()
		bd.position = r.position
		bd.size = r.size
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bd.add_theme_stylebox_override("panel", ME.caixa_moldura(false, 6.0))
		p.add_child(bd)
		novo = novo or bool(ME.info(String(ms[i][0])).get("novo", false))
		x += 72.0
	p.size.x = x + 8.0
	p.position = Vector2(card.size.x - 22.0 - p.size.x, card.size.y - 22.0 - h)
	var hb := DZUI.hit(p, _abre_mapas, "abrir")
	TEMA.estados_hit(hb, p, TEMA.caixa_botao("secundario", "normal"), TEMA.caixa_botao("secundario", "pressed"))
	if novo:
		var s := ME.selo_novo(p, Vector2.ZERO, 13)
		s.position = Vector2(p.size.x - s.size.x + 10.0, -s.size.y * 0.5 - 2.0)
	return p

## abre a escolha do mapa em cartões grandes (scripts/mapa_escolha.gd); SELECIONAR troca o mapa daqui
func _abre_mapas() -> void:
	if is_instance_valid(_mapas):
		return
	var p: Control = ME.new()
	p.mapas = _tab()[2]
	p.tab = tab
	p.sel = map_i
	p.escolheu = func(i: int):
		if i != map_i:
			map_i = i
			_anim_mapa = true
			_paint()
	add_child(p)
	_mapas = p

## Ranqueada fechada: quanto falta (nível do Passe que abre, barra e de onde vem o XP)
func _cadeado(side: Control) -> void:
	var f: Array = RTS.falta_ranq()
	var lv := int(f[0])
	var need := int(f[1])
	var li: Array = BP.level_info()
	var fr := clampf((float(lv - 1) + float(li[1]) / maxf(1.0, float(li[2]))) / float(maxi(1, need - 1)), 0.0, 1.0)
	var cw := side.size.x - 36.0
	var c := TEMA.painel(side, Vector2(18, 196), Vector2(cw, 220), "escuro")
	c.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"hachura": 8.0, "cor_hachura": Color(1, 1, 1, 0.025),
		"faixa_lado": SIDE_LEFT, "faixa": 3.0, "cor_faixa": Color(TEMA.METAL_CLARO, 0.6)}))
	DZUI.icon(c, "lock", Vector2(14, 12), 26, TEMA.METAL_CLARO)
	var bl := TEMA.rotulo(c, "", "botao", TEMA.TEXTO)
	bl.position = Vector2(48, 10)
	bl.text = "BLOQUEADA"
	DZUI.cabe(bl, cw - 60.0)
	var t := TEMA.rotulo(c, "", "legenda", TEMA.TEXTO_2)
	t.position = Vector2(14, 48)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # (texto depois do tamanho, senão a largura não quebra)
	t.size = Vector2(cw - 28.0, 104)
	t.text = Game.t("Na sua primeira temporada, a Ranqueada abre no nível %d do Passe. O XP do Passe vem das partidas do Clássico.") % need
	DZUI.cabe_bloco(t, 104)
	var pb := TEMA.barra(c, fr, 1.0, TEMA.VERDE_CLARO, 10.0)
	pb.position = Vector2(14, 164)
	pb.size = Vector2(cw - 28.0, 10)
	var nv := TEMA.rotulo(c, "", "corpo_forte", TEMA.TEXTO)
	nv.add_theme_font_size_override("font_size", 16)
	nv.position = Vector2(14, 182)
	nv.text = Game.t("NÍVEL %d / %d") % [mini(lv, need), need]

func _tab() -> Array:
	for t in TABS:
		if t[0] == tab:
			return t
	return TABS[0]

## posição do mapa salvo na aba atual (outro mapa ou outra aba: o primeiro)
func _map_index(name: String) -> int:
	var ms: Array = _tab()[2]
	for i in ms.size():
		if String(ms[i][0]) == name:
			return i
	return 0

func _set_tab(k: String) -> void:
	_map_tab[tab] = map_i                    # olhar outra aba não perde o mapa escolhido nesta (até fechar a tela)
	tab = k
	map_i = int(_map_tab.get(k, _map_index(String(Game.sel.get("map", "")))))
	var T := _tab()
	var ok := false
	for o in T[3]:
		if o[0] == team:
			ok = true
	if not ok and T[3].size() > 0:
		team = T[3][T[3].size() - 1][0]
	_paint()

## selo "EM BREVE" (no cartão do modo e no meio da foto do modo que ainda não abre): placa grafite com borda
## metálica e hachura (estado, não ação: sem âmbar)
func _selo(pai: Control, pos: Vector2, tam: Vector2, fs: int) -> void:
	var p := Panel.new()
	p.position = pos
	p.size = tam
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ch := 12.0 if tam.y > 40.0 else 6.0
	p.add_theme_stylebox_override("panel", TEMA.caixa_tag(TEMA.GRAFITE_2, {"cor_topo": Color(TEMA.GRAFITE_2, 0.94),
		"cor_base": Color(TEMA.GRAFITE, 0.94), "borda": 1.5 if tam.y > 40.0 else 1.0, "cor_borda": Color(TEMA.METAL_CLARO, 0.7),
		"cor_borda_base": Color(TEMA.METAL, 0.3), "chanfros": [ch, 0, ch, 0], "sombra": 8.0, "cor_sombra": Color(0, 0, 0, 0.45),
		"hachura": 7.0, "cor_hachura": Color(1, 1, 1, 0.03)}))
	pai.add_child(p)
	var l := TEMA.rotulo(p, "", "botao", TEMA.TEXTO)
	l.add_theme_font_size_override("font_size", fs)
	l.size = tam
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = "EM BREVE"
	DZUI.cabe(l, tam.x - 12)

func _confirm() -> void:
	if tab in Game.MODOS_EM_BREVE:
		return
	Game.sel.tab = tab
	Game.sel.team = team
	Game.sel.ranked = ranked
	if tab != "sq":
		Game.sel.fill = fill                   # no Contra Squad não muda a escolha dos outros modos
	var ms: Array = _tab()[2]
	Game.sel.map = ms[clampi(map_i, 0, ms.size() - 1)][0]
	Game.save()
	if done.is_valid():
		done.call()
	queue_free()
