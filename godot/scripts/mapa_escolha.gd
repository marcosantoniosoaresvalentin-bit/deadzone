## ESCOLHA DO MAPA do Battle Royale e do Contra Squad (abre no TROCAR MAPA ou tocando na foto do mapa da escolha de modo,
## scripts/mode_select.gd): os mapas em cartões grandes lado a lado, com a foto, o nome, o tamanho, quantos jogadores
## e os lugares principais. O mapa novo tem o selo NOVO; o que ainda não foi baixado fica escuro com a nuvem (tocar na
## nuvem baixa, tocar no resto do cartão escolhe). O escolhido fica com a borda amarela brilhando e o selo SELECIONADO.
## SELECIONAR (ou tocar de novo no escolhido) volta para a escolha de modo com ele; quem salva em Game.sel é o
## CONFIRMAR de lá. O fundo é a foto do mapa escolhido, bem escura (troca junto).
## Também tem as peças do cartão grande do mapa da escolha de modo (foto com cantos redondos e degradê, etiquetas,
## selo NOVO): desenhadas com polígonos, sem shader nem recorte extra (leve no celular).
extends Control

const Baixar = preload("res://scripts/baixar.gd")
const Nuvem = preload("res://scripts/nuvem.gd")
const TEMA = preload("res://scripts/ui_tema.gd")

const INK := Color("1a1405")
const NOVO_COR := Color("6e7c3f")          # selo NOVO: oliva do TEMA
const CARTAO := Color(0.055, 0.08, 0.105)
const CINZA := Color("b2b9b2")             # TEMA.TEXTO_2
const RAIO := 14.0                         # chanfro dos cartões (o do TEMA: em cima à esquerda e embaixo à direita)
const PASSOS := 1                          # cantos das fotos: 1 = chanfro reto (o motivo do TEMA)

## o que cada mapa mostra além do nome e do tamanho (TABS de mode_select.gd): jogadores, os lugares principais (os
## nomes do minimapa, que já têm tradução) e "novo" (selo NOVO). Mapa que não está aqui mostra só nome e tamanho.
const INFO := {
	"Ilha Zona Morta": {"jog": 100, "lugares": ["Nova Esperança", "Porto", "Presídio", "Hospital", "Base Militar", "Zênite"]},
	"Deserto Rubro": {"jog": 50, "novo": true,
		"lugares": ["Vila Poeira", "Posto Miragem", "Mina do Corvo", "Estação Ferroviária", "Base Escorpião", "Oásis"]},
	# Contra Squad: o mapa próprio (fechado, feito para o modo) e as arenas sorteadas nas cidades da Ilha
	"Moenda": {"novo": true,
		"lugares": ["Armazém do Açúcar", "Garagem da Usina", "Praça da Caixa d'Água", "Colônia Velha", "Pátio da Cana", "Largo Leste"]},
	"Arenas da Ilha": {"lugares": ["Nova Esperança", "Vila Serena", "Cerro Azul", "Rio Claro", "São Jorge"]},
}

var mapas: Array = []           # os mapas da aba: [[nome, tamanho, descrição, foto], ...]
var tab := "br"
var sel := 0                    # o escolhido agora (começa no da escolha de modo)
var escolheu := Callable()      # escolheu.call(i): SELECIONAR

var _cards: Array = []          # por mapa: {c, halo (brilho do escolhido), moldura, foto, selo, hit}
var _fundo: Array = []          # duas fotos no fundo (uma aparece enquanto a outra some)
var _fundo_i := 0
var _pulso: Tween
var _saindo := false

static func info(nome: String) -> Dictionary:
	return INFO.get(nome, {})

static func textura(img: String) -> Texture2D:
	var p := "res://assets/ui/" + img + ".jpg"
	return load(p) if ResourceLoader.exists(p) else null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)     # já na árvore: só as âncoras deixariam o tamanho 0
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TEMA.tema()                    # outra camada: o tema da escolha de modo não chega aqui
	var vp := get_viewport().get_visible_rect().size
	sel = clampi(sel, 0, maxi(0, mapas.size() - 1))
	# fundo: grafite com a foto do mapa escolhido bem apagada; mais escuro em cima e embaixo (título e botões)
	var base := ColorRect.new()
	base.color = TEMA.GRAFITE
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	for i in 2:
		var b := TextureRect.new()
		b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		b.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.modulate = Color(0.34, 0.34, 0.37, 0.0)
		add_child(b)
		_fundo.append(b)
	var vg := TextureRect.new()
	vg.texture = degrade([[0.0, 0.92], [0.22, 0.55], [0.6, 0.5], [1.0, 0.94]])
	vg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vg.stretch_mode = TextureRect.STRETCH_SCALE
	vg.set_anchors_preset(Control.PRESET_FULL_RECT)
	vg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vg)
	# topo: o cabeçalho do TEMA (voltar e o título) e o modo à direita
	var cab := TEMA.cabecalho(self, "ESCOLHA O MAPA", _fechar)
	TEMA.caber(cab.titulo, vp.x * 0.5 - 100.0)
	var md := TEMA.rotulo(cab.direita, "", "corpo_forte", CINZA)
	md.uppercase = true
	md.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	md.text = String(Game.TAB_N.get(tab, ""))
	# os cartões lado a lado (do tamanho que couber; muito largos ficam no meio)
	var a := TEMA.area_util(self)
	var n := maxi(1, mapas.size())
	var top := TEMA.ALT_CABECALHO + 16.0
	var bar_h := 76.0
	var bar_y := vp.y - 16.0 - bar_h
	var h := bar_y - 18.0 - top
	var gap := 28.0
	var w := minf((a.size.x - gap * (n - 1)) / n, h * 1.32)
	var x0 := a.position.x + (a.size.x - (w * n + gap * (n - 1))) * 0.5
	for i in mapas.size():
		_cards.append(_cartao(i, Rect2(x0 + i * (w + gap), top, w, h)))
	# barra de baixo: dica e SELECIONAR (no mesmo lugar do CONFIRMAR da escolha de modo)
	var ok_w := clampf(roundf(a.size.x * 0.215), 260.0, 330.0)
	var bar := TEMA.painel(self, Vector2(a.position.x, bar_y), Vector2(a.size.x - ok_w - 14.0, bar_h), "elevado")
	DZUI.icon(bar, "toque", Vector2(22, (bar_h - 32) * 0.5), 32, TEMA.VERDE_CLARO)
	var dica := TEMA.rotulo(bar, "", "corpo_medio", TEMA.TEXTO)
	dica.add_theme_font_size_override("font_size", 19)
	dica.position = Vector2(66, 0)
	dica.size = Vector2(bar.size.x - 66 - 20, bar_h)
	dica.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dica.text = "Toque num mapa para escolher"
	DZUI.cabe(dica, bar.size.x - 66 - 20)
	var ok := TEMA.botao(self, "SELECIONAR", _selecionar, "principal", "check", "confirmar")
	ok.size = Vector2(ok_w, bar_h)
	ok.position = Vector2(a.end.x - ok_w, bar_y)
	cabe_botao(ok, ok_w - 6.0)
	ok.size = Vector2(ok_w, bar_h)            # (a letra menor deixa o botão voltar ao tamanho pedido)
	TEMA.brilho_corrida(ok)
	_marca(false)
	# entrada: a tela aparece e os cartões sobem um depois do outro
	modulate.a = 0.0
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.16)
	for i in _cards.size():
		var c: Control = _cards[i].c
		var y0 := c.position.y
		c.position.y += 28.0
		tw.tween_property(c, "position:y", y0, 0.34).set_delay(0.05 + 0.07 * i)
	if sel < _cards.size():
		brilhar(_cards[sel].foto, 0.3)

## um cartão: foto (nome, NOVO, SELECIONADO e a nuvem por cima), tamanho e jogadores, lugares principais
func _cartao(i: int, r: Rect2) -> Dictionary:
	var m: Array = mapas[i]
	var nome := String(m[0])
	var inf := info(nome)
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.pivot_offset = r.size * 0.5
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	# brilho verde em volta do escolhido (atrás de tudo) e o corpo do cartão (painel chanfrado do TEMA)
	var hl := halo(c, r.size)
	var fundo := Panel.new()
	fundo.size = r.size
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fundo.add_theme_stylebox_override("panel", TEMA.caixa_painel("elevado", {"chanfros": [RAIO, 0, RAIO, 0], "sombra": 0.0,
		"riscos": 0}))
	c.add_child(fundo)
	var info_h := 172.0
	var fh := r.size.y - info_h
	var foto := foto_mapa(c, textura(String(m[3])), Rect2(0, 0, r.size.x, fh), RAIO, 1, 0.5)
	# tocar no cartão escolhe (a nuvem fica por cima: tocar nela baixa o mapa)
	var hit := DZUI.hit(c, func(): _toca(i), "aba")
	var mid := Baixar.mapa_de(tab, nome)
	if mid != "":
		nuvem_redonda(c, Rect2(0, 0, r.size.x, fh), [mid], RAIO, 1, 96.0)
	# nome em cima do degradê da foto; NOVO no canto
	var nl := TEMA.rotulo(c, "", "titulo_tela", Color.WHITE)
	nl.position = Vector2(22, fh - 64)
	nl.add_theme_font_size_override("font_size", 42)
	nl.text = nome
	sombra(nl)
	DZUI.cabe(nl, r.size.x - 44)
	if bool(inf.get("novo", false)):
		selo_novo(c, Vector2(18, 18), 17)
	# linha fina entre a foto e as informações
	var ln := ColorRect.new()
	ln.color = Color(TEMA.METAL, 0.28)
	ln.position = Vector2(0, fh)
	ln.size = Vector2(r.size.x, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(ln)
	# tamanho e jogadores
	var y := fh + 16.0
	var x := 18.0
	x += chip(c, Vector2(x, y), "map", String(m[1])).size.x + 8.0
	if inf.has("jog"):
		chip(c, Vector2(x, y), "team", "%d JOGADORES" % int(inf.jog))
	# lugares principais
	var lg: Array = inf.get("lugares", [])
	if not lg.is_empty():
		DZUI.icon(c, "pin", Vector2(18, y + 47), 16, TEMA.VERDE_CLARO)
		var lt := TEMA.rotulo(c, "", "mini", TEMA.TEXTO_2)
		lt.position = Vector2(40, y + 46)
		lt.text = "LUGARES PRINCIPAIS"
		DZUI.cabe(lt, r.size.x - 58)
		lugares(c, Rect2(18, y + 70, r.size.x - 36, 64), lg)
	else:
		var dl := TEMA.rotulo(c, "", "legenda", CINZA)
		dl.position = Vector2(20, y + 48)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size = Vector2(r.size.x - 40, 80)
		dl.text = String(m[2])
		DZUI.cabe_bloco(dl, 80)
	# moldura por cima de tudo (verde no escolhido) e o selo SELECIONADO
	var mold := moldura(c, r.size, false)
	var selo := _selo_sel(c, r.size.x)
	return {"c": c, "halo": hl, "moldura": mold, "foto": foto, "selo": selo, "hit": hit}

## selo verde "✓ SELECIONADO" no canto de cima à direita da foto
func _selo_sel(c: Control, w: float) -> Control:
	var l := TEMA.rotulo(c, "", "mini", TEMA.TEXTO)
	l.add_theme_font_size_override("font_size", 15)
	l.text = "SELECIONADO"
	var lw := minf(DZUI.largura(l), w * 0.5)
	var pw := lw + 50.0
	var p := Panel.new()
	p.position = Vector2(w - 18 - pw, 18)
	p.size = Vector2(pw, 34)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", TEMA.caixa_tag(TEMA.VERDE, {"cor_topo": Color("61763c"), "cor_base": Color("3b4a22"),
		"borda": 1.0, "cor_borda": Color(TEMA.VERDE_CLARO, 0.8), "cor_borda_base": Color(TEMA.VERDE_CLARO, 0.35),
		"chanfros": [8, 0, 8, 0], "sombra": 6.0, "cor_sombra": Color(0, 0, 0, 0.4)}))
	c.add_child(p)
	p.pivot_offset = p.size * 0.5
	DZUI.icon(p, "check", Vector2(11, 6), 22, TEMA.TEXTO)
	l.reparent(p, false)
	l.position = Vector2(38, 0)
	l.size = Vector2(lw + 4, 34)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, lw + 2)
	return p

## mostra quem está escolhido (anim: troca com animação; o escolhido cresce, brilha e o selo pula)
func _marca(anim: bool) -> void:
	if _pulso:
		_pulso.kill()
		_pulso = null
	for i in _cards.size():
		var d: Dictionary = _cards[i]
		var on := i == sel
		var c: Control = d.c
		var halo: CanvasItem = d.halo
		var selo: Control = d.selo
		var esc := Vector2.ONE if on else Vector2.ONE * 0.965
		var mod := Color.WHITE if on else Color(0.8, 0.82, 0.85)
		var fmod := Color.WHITE if on else Color(0.62, 0.63, 0.65)
		(d.moldura as Panel).add_theme_stylebox_override("panel", caixa_moldura(on))
		DZUI.som_de(d.hit, "confirmar" if on else "aba")     # tocar de novo no escolhido = SELECIONAR
		selo.visible = on
		if anim:
			var tw := c.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(c, "scale", esc, 0.22)
			tw.tween_property(c, "modulate", mod, 0.22)
			tw.tween_property(d.foto, "modulate", fmod, 0.22)
			tw.tween_property(halo, "modulate:a", 1.0 if on else 0.0, 0.22)
			if on:
				selo.scale = Vector2.ONE * 0.4
				tw.tween_property(selo, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK)
				brilhar(d.foto, 0.08)
		else:
			c.scale = esc
			c.modulate = mod
			(d.foto as CanvasItem).modulate = fmod
			halo.modulate.a = 1.0 if on else 0.0
	# o brilho do escolhido pulsa devagar (só a transparência do halo: não redesenha nada)
	if sel < _cards.size():
		var hs: CanvasItem = _cards[sel].halo
		_pulso = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_pulso.tween_interval(0.25 if anim else 0.0)
		_pulso.tween_property(hs, "modulate:a", 0.45, 0.9)
		_pulso.tween_property(hs, "modulate:a", 1.0, 0.9)
	# fundo: a foto do escolhido aparece por cima da outra
	if sel < mapas.size():
		var novo: TextureRect = _fundo[1 - _fundo_i] if anim else _fundo[_fundo_i]
		var velho: TextureRect = _fundo[_fundo_i]
		novo.texture = textura(String(mapas[sel][3]))
		if anim:
			_fundo_i = 1 - _fundo_i
			var tf := create_tween().set_parallel()
			tf.tween_property(novo, "modulate:a", 1.0, 0.35)
			tf.tween_property(velho, "modulate:a", 0.0, 0.35)
		else:
			novo.modulate.a = 1.0

func _toca(i: int) -> void:
	if _saindo:
		return
	if i == sel:
		_selecionar()
		return
	sel = i
	_marca(true)

func _selecionar() -> void:
	if _saindo:
		return
	_saindo = true
	if escolheu.is_valid():
		escolheu.call(sel)
	_sai()

func _fechar() -> void:
	if _saindo:
		return
	_saindo = true
	_sai()

func _sai() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.16)
	tw.tween_callback(queue_free)

# ---------------- peças (também no cartão do mapa da escolha de modo) ----------------

## textura de degradê vertical preto: pontos [[posição 0..1, opacidade], ...]
static func degrade(pts: Array) -> GradientTexture2D:
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for p in pts:
		offs.append(float(p[0]))
		cols.append(Color(0, 0, 0, float(p[1])))
	var g := Gradient.new()
	g.offsets = offs
	g.colors = cols
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 128
	return gt

## pontos de um retângulo com os cantos redondos (sentido horário, sem pontos repetidos). cantos: 1 em cima à
## esquerda, 2 em cima à direita, 4 embaixo à direita, 8 embaixo à esquerda. limita: o raio não passa da metade do
## lado menor (false: a faixa de baixo do degradê, que tem a altura do raio)
static func pontos_redondo(r: Rect2, raio: float, cantos := 15, passos := 7, limita := true) -> PackedVector2Array:
	var p := PackedVector2Array()
	if limita:
		raio = minf(raio, minf(r.size.x, r.size.y) * 0.5)
	var cs := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var dentro := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for k in 4:
		var redondo := (cantos & (1 << k)) != 0 and raio >= 0.5
		var cc: Vector2 = cs[k] + dentro[k] * raio
		var a0 := PI + k * PI * 0.5
		for s in (passos + 1 if redondo else 1):
			var v: Vector2 = cc + Vector2(cos(a0 + PI * 0.5 * s / passos), sin(a0 + PI * 0.5 * s / passos)) * raio if redondo else cs[k]
			if p.is_empty() or p[p.size() - 1].distance_to(v) >= 0.05:
				p.append(v)
	if p.size() > 2 and p[0].distance_to(p[p.size() - 1]) < 0.05:
		p.remove_at(p.size() - 1)
	return p

## UV para a foto cobrir o retângulo (como STRETCH_KEEP_ASPECT_COVERED); zoom > 1 aproxima
static func uv_cobre(pts: PackedVector2Array, r: Rect2, ts: Vector2, zoom := 1.0) -> PackedVector2Array:
	var s := maxf(r.size.x / ts.x, r.size.y / ts.y) * zoom
	var org := (ts - r.size / s) * 0.5
	var uv := PackedVector2Array()
	uv.resize(pts.size())
	for i in pts.size():
		uv[i] = (org + (pts[i] - r.position) / s) / ts
	return uv

## foto do mapa no retângulo r com os cantos chanfrados (cantos: 1 te, 2 td, 4 bd, 8 be) e, se deg > 0, o degradê escuro do pedaço de baixo (de deg da
## altura até o fim) onde fica o nome. meta "zoom" (1 = cobre certinho): mudar e chamar queue_redraw()
static func foto_mapa(pai: Control, tex: Texture2D, r: Rect2, raio: float, cantos := 15, deg := 0.0, deg_a := 0.86) -> Control:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta("zoom", 1.0)
	var gt: GradientTexture2D = degrade([[0.0, 0.0], [0.45, deg_a * 0.42], [1.0, deg_a]]) if deg > 0.0 else null
	c.draw.connect(func():
		var rr := Rect2(Vector2.ZERO, c.size)
		var pts := pontos_redondo(rr, raio, cantos, PASSOS)
		if tex:
			c.draw_polygon(pts, PackedColorArray([Color.WHITE]), uv_cobre(pts, rr, tex.get_size(), float(c.get_meta("zoom", 1.0))), tex)
		else:
			c.draw_colored_polygon(pts, Color(0.1, 0.12, 0.15))
		var bp := float(c.get_meta("brilho", -1.0))
		if bp >= 0.0 and bp <= 1.0:
			_brilho(c, pts, c.size, bp)
		if gt:
			# embaixo com cantos redondos: o degradê vai até onde a curva começa e a faixa da curva é da cor do fim
			var rb := minf(raio, c.size.y * 0.5) if (cantos & 12) != 0 else 0.0
			var y0 := c.size.y * deg
			var y1 := c.size.y - rb
			if y1 > y0:
				c.draw_texture_rect(gt, Rect2(0, y0, c.size.x, y1 - y0), false)
			if rb >= 0.5:
				c.draw_colored_polygon(pontos_redondo(Rect2(0, y1, c.size.x, rb), rb, cantos & 12, PASSOS, false), Color(0, 0, 0, deg_a)))
	pai.add_child(c)
	return c

## faixa de luz inclinada (/) atravessando a foto (b: 0 = antes da esquerda, 1 = depois da direita), recortada na
## forma da foto; sobe e desce de claridade (duas metades com a cor mudando em linha reta)
static func _brilho(c: CanvasItem, forma: PackedVector2Array, tam: Vector2, b: float) -> void:
	var larg := maxf(30.0, tam.x * 0.13)
	var incl := tam.y * 0.5
	var cx := lerpf(-larg, tam.x + larg + incl, b)
	for lado in 2:
		var x0 := cx - larg if lado == 0 else cx
		var faixa := PackedVector2Array([Vector2(x0, 0), Vector2(x0 + larg, 0), Vector2(x0 + larg - incl, tam.y), Vector2(x0 - incl, tam.y)])
		for pol in Geometry2D.intersect_polygons(forma, faixa):
			if pol.size() < 3 or Geometry2D.triangulate_polygon(pol).is_empty():
				continue                        # pedaço fino demais (a faixa passando no chanfro): não desenha
			var cols := PackedColorArray()
			for v in pol:
				var u := clampf((v.x + v.y / tam.y * incl - x0) / larg, 0.0, 1.0)
				cols.append(Color(1, 1, 1, 0.32 * (u if lado == 0 else 1.0 - u)))
			c.draw_polygon(pol, cols)

## passa a faixa de luz pela foto uma vez (foto de foto_mapa)
static func brilhar(foto: Control, atraso := 0.0, dur := 0.6) -> void:
	var tw0 = foto.get_meta("brilho_tw") if foto.has_meta("brilho_tw") else null
	if tw0 is Tween and (tw0 as Tween).is_valid():
		(tw0 as Tween).kill()                   # a faixa anterior para (tocou em outro antes de terminar)
	var tw := foto.create_tween()
	foto.set_meta("brilho_tw", tw)
	tw.tween_interval(atraso)
	tw.tween_method(func(v: float):
		foto.set_meta("brilho", v)
		foto.queue_redraw(), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		foto.set_meta("brilho", -1.0)
		foto.queue_redraw())

## nuvem de download (scripts/nuvem.gd) em cima de uma foto com cantos redondos: a cortina da nuvem é quadrada (os
## cantos dela passariam da foto), então ela fica invisível e uma cortina com os mesmos cantos da foto vai junto com
## ela (desce conforme baixa e some quando termina). Tocar na nuvem baixa, como sempre. null = nada para baixar.
static func nuvem_redonda(pai: Control, r: Rect2, ids: Array, raio: float, cantos: int, ic_max: float) -> Control:
	var hold := Control.new()
	hold.position = r.position
	hold.size = r.size
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(hold)
	var cort := Control.new()
	cort.size = r.size
	cort.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold.add_child(cort)
	var n := Nuvem.cobrir(hold, ids, Callable(), true, ic_max)
	if n == null:
		hold.queue_free()
		return null
	var quad: ColorRect = null             # a cortina da nuvem (o retângulo escuro; a linha amarela fica como está)
	for ch in n.get_children():
		if ch is ColorRect and (ch as ColorRect).color.v < 0.2:
			quad = ch
			break
	if quad == null:
		cort.queue_free()                  # nuvem diferente: fica a cortina dela
		return n
	quad.self_modulate.a = 0.0
	cort.draw.connect(func():
		if not is_instance_valid(quad):
			return
		var y0 := quad.position.y
		if y0 >= cort.size.y - 0.5:
			return
		var forma := pontos_redondo(Rect2(Vector2.ZERO, cort.size), raio, cantos, PASSOS)
		var faixa := PackedVector2Array([Vector2(-1, y0), Vector2(cort.size.x + 1, y0), Vector2(cort.size.x + 1, cort.size.y + 1), Vector2(-1, cort.size.y + 1)])
		for pol in Geometry2D.intersect_polygons(forma, faixa):
			cort.draw_colored_polygon(pol, quad.color))
	quad.item_rect_changed.connect(cort.queue_redraw)
	n.tree_exiting.connect(cort.queue_free)
	return n

## sombra escura atrás das letras (texto em cima de foto)
static func sombra(l: Label, forte := 0.75) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, forte))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 6)

## etiqueta com ícone verde e texto (tamanho, jogadores): pontas cortadas, grafite com filete metálico
static func chip(pai: Control, pos: Vector2, icone: String, txt: String, fs := 17, h := 34.0) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = Vector2(10, h)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _caixa("chip", {"cor_topo": Color(TEMA.CHUMBO, 0.88),
		"cor_base": Color(TEMA.GRAFITE, 0.88), "borda": 1.0, "cor_borda": Color(TEMA.METAL, 0.45),
		"cor_borda_base": Color(TEMA.METAL, 0.16), "cor_filete": Color(TEMA.METAL_CLARO, 0.14), "chanfros": [8, 8, 8, 8]}))
	pai.add_child(p)
	var ic := roundf(h * 0.56)
	DZUI.icon(p, icone, Vector2(12, (h - ic) * 0.5), ic, TEMA.VERDE_CLARO)
	var l := TEMA.rotulo(p, "", "corpo_forte", TEMA.TEXTO)
	l.add_theme_font_size_override("font_size", fs)
	l.position = Vector2(12 + ic + 7, 0)
	l.text = txt
	l.size = Vector2(DZUI.largura(l) + 2, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.size.x = l.position.x + l.size.x + 14
	return p

## os lugares em etiquetas pequenas, em até duas linhas dentro de r (o que não couber fica de fora)
static func lugares(pai: Control, r: Rect2, nomes: Array, fs := 15, h := 28.0) -> void:
	var x := 0.0
	var y := 0.0
	var cx := _caixa("lugar", {"cor_topo": Color(TEMA.GRAFITE_2, 0.9), "cor_base": Color(TEMA.GRAFITE, 0.9), "borda": 1.0,
		"cor_borda": Color(TEMA.METAL, 0.26), "cor_borda_base": Color(TEMA.METAL, 0.1), "filete": 0.0,
		"chanfros": [0, 0, 6, 0]})
	for nm in nomes:
		var p := Panel.new()
		p.size = Vector2(10, h)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", cx)
		pai.add_child(p)
		var l := TEMA.rotulo(p, "", "legenda", Color("dfe3de"))
		l.add_theme_font_size_override("font_size", fs)
		l.position = Vector2(11, 0)
		l.text = String(nm)
		var w := minf(DZUI.largura(l) + 22.0, r.size.x)
		if x > 0.0 and x + w > r.size.x:
			x = 0.0
			y += h + 6.0
		if y + h > r.size.y + 0.5:
			p.queue_free()
			break
		p.position = r.position + Vector2(x, y)
		p.size.x = w
		l.size = Vector2(w - 22.0, h)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(l, w - 22.0)
		x += w + 6.0

## selo "★ NOVO" (mapa novo): etiqueta oliva do TEMA
static func selo_novo(pai: Control, pos: Vector2, fs := 18) -> Panel:
	var h := float(fs) + 14.0
	var p := Panel.new()
	p.position = pos
	p.size = Vector2(10, h)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _caixa("novo", {"cor_topo": Color("7d8c48"), "cor_base": Color("515d2a"),
		"borda": 1.0, "cor_borda": Color(TEMA.VERDE_CLARO, 0.85), "cor_borda_base": Color(TEMA.VERDE_CLARO, 0.3),
		"cor_filete": Color(1, 1, 0.9, 0.3), "chanfros": [6, 0, 6, 0], "sombra": 6.0, "cor_sombra": Color(0, 0, 0, 0.45)}))
	pai.add_child(p)
	var ic := roundf(h * 0.52)
	DZUI.icon(p, "star", Vector2(9, (h - ic) * 0.5), ic, TEMA.TEXTO)
	var l := TEMA.rotulo(p, "", "botao", TEMA.TEXTO)
	l.add_theme_font_size_override("font_size", fs)
	l.position = Vector2(9 + ic + 5, 0)
	l.text = "NOVO"
	l.size = Vector2(DZUI.largura(l) + 2, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.size.x = l.position.x + l.size.x + 11
	return p

## moldura por cima de um cartão com foto (do tamanho tam): borda metálica fina; escolhido = borda verde-oliva
## clara, marca do lado esquerdo, contorno interno e um brilho suave subindo da base
static func moldura(pai: Control, tam: Vector2, escolhido: bool, ch := RAIO) -> Panel:
	var p := Panel.new()
	p.size = tam
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", caixa_moldura(escolhido, ch))
	pai.add_child(p)
	return p

static func caixa_moldura(escolhido: bool, ch := RAIO) -> StyleBox:
	var op := {"cor_topo": Color(0, 0, 0, 0), "cor_base": Color(0, 0, 0, 0), "borda": 1.0,
		"cor_borda": Color(TEMA.METAL, 0.45), "cor_borda_base": Color(TEMA.METAL, 0.16), "filete": 1.0,
		"cor_filete": Color(TEMA.METAL_CLARO, 0.2), "chanfros": [ch, 0, ch, 0], "riscos": 3, "riscos_lado": SIDE_BOTTOM,
		"riscos_pos": 1.0, "cor_riscos": Color(TEMA.METAL, 0.45), "riscos_tam": Vector2(2, 4), "riscos_passo": 4.0}
	if escolhido:
		op.merge({"borda": 2.0, "cor_borda": TEMA.VERDE_CLARO, "cor_borda_base": Color(TEMA.VERDE_CLARO, 0.75),
			"cor_filete": Color(0.95, 1, 0.85, 0.35), "interno": 4.0, "cor_interno": Color(TEMA.VERDE_CLARO, 0.24),
			"faixa_lado": SIDE_LEFT, "faixa": 5.0, "cor_faixa": TEMA.VERDE_CLARO, "brilho_cor": Color(TEMA.VERDE_CLARO, 0.13),
			"brilho_alt": 0.4, "cor_riscos": Color(TEMA.VERDE_CLARO, 0.7), "cantoneira": 12.0, "cantoneira_larg": 2.0,
			"cantoneira_dist": 5.0, "cantoneiras": 10, "cor_cantoneira": Color(TEMA.VERDE_CLARO, 0.9)}, true)
	return _caixa("mold_%s_%d" % [escolhido, int(ch)], op)

## brilho verde em volta do cartão escolhido (fica atrás da foto: só o esfumado de fora aparece)
static func halo(pai: Control, tam: Vector2, ch := RAIO) -> Panel:
	var p := Panel.new()
	p.size = tam
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _caixa("halo_%d" % int(ch), {"cor_topo": Color(0, 0, 0, 0),
		"cor_base": Color(0, 0, 0, 0), "borda": 0.0, "filete": 0.0, "chanfros": [ch, 0, ch, 0], "sombra": 18.0,
		"cor_sombra": Color(TEMA.VERDE_CLARO, 0.32), "sombra_desloc": Vector2.ZERO}))
	pai.add_child(p)
	return p

## letra do botão diminui até o texto caber na largura w (o DZUI.cabe conta o ícone pelo tamanho do arquivo,
## maior que o desenhado: aqui conta o ícone pelo tamanho máximo do tema)
static func cabe_botao(b: Button, w: float, minimo := 0.62) -> void:
	var f: Font = b.get_theme_font("font")
	var fs0 := b.get_theme_font_size("font_size")
	var t := b.atr(b.text) if b.can_auto_translate() else b.text
	var sb := b.get_theme_stylebox("normal")
	var extra := (sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT)) if sb else 0.0
	if b.icon:
		var iw := float(b.icon.get_width())
		var mx := b.get_theme_constant("icon_max_width")
		if mx > 0:
			iw = minf(iw, float(mx))
		extra += iw + b.get_theme_constant("h_separation")
	var fs := fs0
	var lim := maxi(9, roundi(fs0 * minimo))
	while fs > lim and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + extra > w:
		fs -= 1
	if fs != fs0:
		b.add_theme_font_size_override("font_size", fs)

static var _caixas := {}

## caixas do TEMA guardadas por nome (a mesma chamada devolve a mesma caixa: a geometria fica guardada)
static func _caixa(k: String, op: Dictionary) -> StyleBox:
	if not _caixas.has(k):
		_caixas[k] = TEMA.caixa(op)
	return _caixas[k]
