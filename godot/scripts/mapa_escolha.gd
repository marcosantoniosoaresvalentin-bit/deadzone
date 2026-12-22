## ESCOLHA DO MAPA do Battle Royale (abre no TROCAR MAPA ou tocando na foto do mapa da escolha de modo,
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

const INK := Color("1a1405")
const NOVO_COR := Color("ff4b2b")
const CARTAO := Color(0.055, 0.08, 0.105)
const CINZA := Color(0.62, 0.68, 0.75)
const RAIO := 16.0

## o que cada mapa mostra além do nome e do tamanho (TABS de mode_select.gd): jogadores, os lugares principais (os
## nomes do minimapa, que já têm tradução) e "novo" (selo NOVO). Mapa que não está aqui mostra só nome e tamanho.
const INFO := {
	"Ilha Zona Morta": {"jog": 100, "lugares": ["Nova Esperança", "Porto", "Presídio", "Hospital", "Base Militar", "Zênite"]},
	"Deserto Rubro": {"jog": 50, "novo": true,
		"lugares": ["Vila Poeira", "Posto Miragem", "Mina do Corvo", "Estação Ferroviária", "Base Escorpião", "Oásis"]},
}

var mapas: Array = []           # os mapas da aba: [[nome, tamanho, descrição, foto], ...]
var tab := "br"
var sel := 0                    # o escolhido agora (começa no da escolha de modo)
var escolheu := Callable()      # escolheu.call(i): SELECIONAR

var _cards: Array = []          # por mapa: {c, sb (fundo: brilho), bsb (borda), foto, selo, hit}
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
	var vp := get_viewport().get_visible_rect().size
	sel = clampi(sel, 0, maxi(0, mapas.size() - 1))
	# fundo: escuro com a foto do mapa escolhido bem apagada; mais escuro em cima e embaixo (título e botões)
	var base := ColorRect.new()
	base.color = Color(0.025, 0.035, 0.05)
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
	# topo: voltar e o título
	var back := DZUI.panel(self, Vector2(16, 12), Vector2(54, 48), Color(1, 1, 1, 0.08), 6)
	DZUI.icon(back, "back", Vector2(13, 10), 28)
	DZUI.hit(back, _fechar, "fechar")
	DZUI.panel(self, Vector2(84, 15), Vector2(5, 42), DZUI.YEL, 2, Color(0, 0, 0, 0)).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tl := DZUI.label(self, "ESCOLHA O MAPA", Vector2(100, 9), 36, Color.WHITE, true)
	DZUI.cabe(tl, vp.x * 0.5 - 100.0)
	var md := DZUI.label(self, "Battle Royale" if tab == "br" else "", Vector2(vp.x * 0.5, 24), 17, CINZA, false, true)
	md.uppercase = true
	md.size = Vector2(vp.x * 0.5 - 28, 26)
	md.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# os cartões lado a lado (do tamanho que couber; muito largos ficam no meio)
	var n := maxi(1, mapas.size())
	var top := 82.0
	var h := vp.y - 108.0 - top
	var gap := 28.0
	var w := minf((vp.x - 48.0 - gap * (n - 1)) / n, h * 1.32)
	var x0 := (vp.x - (w * n + gap * (n - 1))) * 0.5
	for i in mapas.size():
		_cards.append(_cartao(i, Rect2(x0 + i * (w + gap), top, w, h)))
	# barra de baixo: dica e SELECIONAR (no mesmo lugar do CONFIRMAR da escolha de modo)
	var bar := DZUI.panel(self, Vector2(24, vp.y - 96), Vector2(vp.x - 48, 80), Color(0.06, 0.09, 0.12, 0.92), 10)
	DZUI.icon(bar, "toque", Vector2(20, 24), 32, CINZA)
	var dica := DZUI.label(bar, "Toque num mapa para escolher", Vector2(62, 0), 17, CINZA, false, true)
	dica.size = Vector2(bar.size.x - 62 - 250, 80)
	dica.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(dica, bar.size.x - 62 - 250)
	var ok := Button.new()
	ok.text = "SELECIONAR"
	ok.position = Vector2(bar.size.x - 230, 12)
	ok.size = Vector2(214, 56)
	ok.focus_mode = Control.FOCUS_NONE
	ok.add_theme_font_override("font", Game.font_title)
	ok.add_theme_font_size_override("font_size", 28)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ffc21a")
	sb.set_corner_radius_all(6)
	for s in ["normal", "hover", "pressed"]:
		ok.add_theme_stylebox_override(s, sb)
	ok.add_theme_color_override("font_color", INK)
	ok.add_theme_color_override("font_hover_color", INK)
	ok.add_theme_color_override("font_pressed_color", INK)
	DZUI.com_som(ok, "confirmar")
	ok.pressed.connect(_selecionar)
	bar.add_child(ok)
	DZUI.cabe(ok, ok.size.x - 14)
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
	# fundo do cartão (a sombra amarela dele é o brilho do escolhido)
	var fundo := DZUI.panel(c, Vector2.ZERO, r.size, CARTAO, int(RAIO), Color(0, 0, 0, 0))
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := fundo.get_theme_stylebox("panel") as StyleBoxFlat
	sb.set_border_width_all(0)
	sb.shadow_size = 22
	sb.shadow_color = Color(DZUI.YEL, 0.0)
	var info_h := 172.0
	var fh := r.size.y - info_h
	var foto := foto_mapa(c, textura(String(m[3])), Rect2(0, 0, r.size.x, fh), RAIO, 3, 0.5)
	# tocar no cartão escolhe (a nuvem fica por cima: tocar nela baixa o mapa)
	var hit := DZUI.hit(c, func(): _toca(i), "aba")
	var mid := Baixar.mapa_de(tab, nome)
	if mid != "":
		nuvem_redonda(c, Rect2(0, 0, r.size.x, fh), [mid], RAIO, 3, 96.0)
	# nome em cima do degradê da foto; NOVO no canto
	var nl := DZUI.label(c, nome, Vector2(20, fh - 66), 42, Color.WHITE, true)
	sombra(nl)
	DZUI.cabe(nl, r.size.x - 40)
	if bool(inf.get("novo", false)):
		selo_novo(c, Vector2(16, 16), 19)
	# tamanho e jogadores
	var y := fh + 16.0
	var x := 18.0
	x += chip(c, Vector2(x, y), "map", String(m[1])).size.x + 8.0
	if inf.has("jog"):
		chip(c, Vector2(x, y), "team", "%d JOGADORES" % int(inf.jog))
	# lugares principais
	var lg: Array = inf.get("lugares", [])
	if not lg.is_empty():
		DZUI.icon(c, "pin", Vector2(18, y + 47), 16, DZUI.YEL)
		var lt := DZUI.label(c, "LUGARES PRINCIPAIS", Vector2(39, y + 45), 13, CINZA, false, true)
		DZUI.cabe(lt, r.size.x - 58)
		lugares(c, Rect2(18, y + 70, r.size.x - 36, 62), lg)
	else:
		var dl := DZUI.label(c, String(m[2]), Vector2(20, y + 48), 15, CINZA)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size = Vector2(r.size.x - 40, 80)
		DZUI.cabe_bloco(dl, 80)
	# borda por cima de tudo (amarela no escolhido) e o selo SELECIONADO
	var borda := Panel.new()
	borda.size = r.size
	borda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsb := StyleBoxFlat.new()
	bsb.draw_center = false
	bsb.set_corner_radius_all(int(RAIO))
	bsb.set_border_width_all(2)
	bsb.border_color = Color(1, 1, 1, 0.12)
	borda.add_theme_stylebox_override("panel", bsb)
	c.add_child(borda)
	var selo := _selo_sel(c, r.size.x)
	return {"c": c, "sb": sb, "bsb": bsb, "foto": foto, "selo": selo, "hit": hit}

## selo amarelo "✓ SELECIONADO" no canto de cima à direita da foto
func _selo_sel(c: Control, w: float) -> Control:
	var l := DZUI.label(c, "SELECIONADO", Vector2.ZERO, 15, INK, false, true)
	var lw := minf(DZUI.largura(l), w * 0.5)
	var pw := lw + 52.0
	var p := DZUI.panel(c, Vector2(w - 16 - pw, 16), Vector2(pw, 32), DZUI.YEL, 16, Color(1, 1, 1, 0.45))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.pivot_offset = p.size * 0.5
	var psb := p.get_theme_stylebox("panel") as StyleBoxFlat
	psb.shadow_color = Color(0, 0, 0, 0.35)
	psb.shadow_size = 6
	DZUI.icon(p, "check", Vector2(10, 5), 22, INK)
	l.reparent(p, false)
	l.position = Vector2(36, 0)
	l.size = Vector2(lw + 4, 32)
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
		var sb: StyleBoxFlat = d.sb
		var bsb: StyleBoxFlat = d.bsb
		var selo: Control = d.selo
		var esc := Vector2.ONE if on else Vector2.ONE * 0.965
		var mod := Color.WHITE if on else Color(0.8, 0.82, 0.85)
		var fmod := Color.WHITE if on else Color(0.66, 0.66, 0.68)
		var bc := DZUI.YEL if on else Color(1, 1, 1, 0.12)
		bsb.set_border_width_all(3 if on else 2)
		DZUI.som_de(d.hit, "confirmar" if on else "aba")     # tocar de novo no escolhido = SELECIONAR
		selo.visible = on
		if anim:
			var tw := c.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(c, "scale", esc, 0.22)
			tw.tween_property(c, "modulate", mod, 0.22)
			tw.tween_property(d.foto, "modulate", fmod, 0.22)
			tw.tween_property(bsb, "border_color", bc, 0.18)
			tw.tween_property(sb, "shadow_color", Color(DZUI.YEL, 0.5 if on else 0.0), 0.22)
			if on:
				selo.scale = Vector2.ONE * 0.4
				tw.tween_property(selo, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK)
				brilhar(d.foto, 0.08)
		else:
			c.scale = esc
			c.modulate = mod
			(d.foto as CanvasItem).modulate = fmod
			bsb.border_color = bc
			sb.shadow_color = Color(DZUI.YEL, 0.5 if on else 0.0)
	# o brilho do escolhido pulsa devagar
	if sel < _cards.size():
		var ssb: StyleBoxFlat = _cards[sel].sb
		_pulso = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_pulso.tween_interval(0.25 if anim else 0.0)
		_pulso.tween_property(ssb, "shadow_color", Color(DZUI.YEL, 0.24), 0.9)
		_pulso.tween_property(ssb, "shadow_color", Color(DZUI.YEL, 0.5), 0.9)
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

## foto do mapa no retângulo r com os cantos redondos e, se deg > 0, o degradê escuro do pedaço de baixo (de deg da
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
		var pts := pontos_redondo(rr, raio, cantos)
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
				c.draw_colored_polygon(pontos_redondo(Rect2(0, y1, c.size.x, rb), rb, cantos & 12, 7, false), Color(0, 0, 0, deg_a)))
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
			var cols := PackedColorArray()
			for v in pol:
				var u := clampf((v.x + v.y / tam.y * incl - x0) / larg, 0.0, 1.0)
				cols.append(Color(1, 1, 1, 0.32 * (u if lado == 0 else 1.0 - u)))
			c.draw_polygon(pol, cols)

## passa a faixa de luz pela foto uma vez (foto de foto_mapa)
static func brilhar(foto: Control, atraso := 0.0, dur := 0.6) -> void:
	var tw0 = foto.get_meta("brilho_tw", null)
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
		var forma := pontos_redondo(Rect2(Vector2.ZERO, cort.size), raio, cantos)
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

## etiqueta com ícone amarelo e texto (tamanho, jogadores)
static func chip(pai: Control, pos: Vector2, icone: String, txt: String, fs := 17, h := 34.0) -> Panel:
	var p := DZUI.panel(pai, pos, Vector2(10, h), Color(1, 1, 1, 0.08), int(h * 0.5), Color(1, 1, 1, 0.1))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := roundf(h * 0.56)
	DZUI.icon(p, icone, Vector2(12, (h - ic) * 0.5), ic, DZUI.YEL)
	var l := DZUI.label(p, txt, Vector2(12 + ic + 7, 0), fs, Color.WHITE, false, true)
	l.size = Vector2(DZUI.largura(l) + 2, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.size.x = l.position.x + l.size.x + 14
	return p

## os lugares em etiquetas pequenas, em até duas linhas dentro de r (o que não couber fica de fora)
static func lugares(pai: Control, r: Rect2, nomes: Array, fs := 14, h := 28.0) -> void:
	var x := 0.0
	var y := 0.0
	for nm in nomes:
		var p := DZUI.panel(pai, Vector2.ZERO, Vector2(10, h), Color(1, 1, 1, 0.06), 6, Color(1, 1, 1, 0.09))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := DZUI.label(p, String(nm), Vector2(11, 0), fs, Color(0.88, 0.9, 0.93))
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

## selo vermelho "★ NOVO" (mapa novo)
static func selo_novo(pai: Control, pos: Vector2, fs := 18) -> Panel:
	var h := float(fs) + 14.0
	var p := DZUI.panel(pai, pos, Vector2(10, h), NOVO_COR, 6, Color(1, 1, 1, 0.4))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
	sb.shadow_color = Color(NOVO_COR, 0.45)
	sb.shadow_size = 8
	var ic := roundf(h * 0.52)
	DZUI.icon(p, "star", Vector2(9, (h - ic) * 0.5), ic)
	var l := DZUI.label(p, "NOVO", Vector2(9 + ic + 5, 0), fs, Color.WHITE, true)
	l.size = Vector2(DZUI.largura(l) + 2, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.size.x = l.position.x + l.size.x + 11
	return p
