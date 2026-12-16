## INTERFACE DAS TELAS DE CARREGAMENTO (estilo capa de jogo de tiro): faixa preta com contorno vermelho e aba com
## listras vermelhas no canto de cima à esquerda; logo embaixo à esquerda, em cima do "CARREGANDO..."; o texto em cima de uma
## barra grossa inclinada (trilho preto com borda clara, preenchimento vermelho com um brilho passando) com a
## porcentagem ao lado; faixa preta com aba listrada no canto de baixo à direita. Escurece a parte de baixo da arte
## para o texto ler em qualquer imagem. Usada no carregamento do jogo (start.gd) e no da partida (loading.gd):
## quem usa só chama valor() (0..1), texto() (estado: CARREGANDO, SEM CONEXÃO...), info() e dica().
extends Control

const LOGO := "res://assets/ui/logo.png"        # logo do jogo (enquanto não existir: DEAD ZONE escrito)
const LOGO_H := 96.0                             # altura do logo (a imagem é recortada na parte visível)
const RED := Color(0.93, 0.07, 0.11)
const RED_ESC := Color(0.62, 0.03, 0.07)
const TINTA := Color(0.012, 0.012, 0.018, 0.9)
const BORDA := Color(0.8, 0.81, 0.83, 0.9)
const ERRO := Color(1, 0.35, 0.3)                # texto de SEM CONEXÃO
const INCL := 13.0                               # inclinação das pontas da barra (diferença de x entre cima e baixo)

var v := 0.0                 # 0..1 na barra
var cap: Label               # CARREGANDO...
var pc: Label                # 72%
var info_l: Label            # mapa · modo (partida), à direita em cima da barra
var dica_l: Label            # dica embaixo da barra (partida)
var logo: Control            # logo (imagem ou DEAD ZONE escrito), embaixo à esquerda
var _txt := "CARREGANDO"
var _pontos := true
var _np := -1                # pontos mostrados depois do texto (0..3)
var _t := 0.0
# barra (em _arruma): x0 = ponta de baixo à esquerda, x1 = ponta de cima à direita
var x0 := 64.0
var x1 := 1146.0
var y0 := 644.0
var y1 := 660.0

## topo do logo (y) numa tela de altura vs.y: o que fica no meio (cards de novidades) termina acima dele
static func topo_logo(vs: Vector2) -> float:
	return vs.y - 136.0 - LOGO_H

func _ready() -> void:
	# ocupa a tela toda de verdade (só as âncoras, com o nó já na árvore, deixava o tamanho zerado e o logo fora da tela)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var anton: Font = load("res://assets/fonts/Anton-Regular.ttf")   # reta (o título do jogo é a mesma, inclinada)
	cap = _rotulo(anton, 30)
	pc = _rotulo(anton, 30)
	pc.text = "0%"
	info_l = DZUI.label(self, "", Vector2.ZERO, 15, Color(0.93, 0.94, 0.96), false, true)
	info_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info_l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_sombra(info_l)
	dica_l = DZUI.label(self, "", Vector2.ZERO, 15, Color(1, 1, 1, 0.86))
	_sombra(dica_l)
	_logo()
	resized.connect(_arruma)
	_arruma()
	texto("CARREGANDO")

func _vs() -> Vector2:
	return size if size.x > 1.0 else get_viewport().get_visible_rect().size

func _rotulo(f: Font, fs: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # traduz em texto() (com os pontos no fim)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sombra(l)
	add_child(l)
	return l

func _sombra(l: Label) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)

## logo do jogo (a posição fica em _arruma: embaixo à esquerda, em cima do CARREGANDO)
func _logo() -> void:
	if ResourceLoader.exists(LOGO):
		var tr := TextureRect.new()
		tr.texture = load(LOGO)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS    # sem serrilhar em telas menores
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tr)
		logo = tr
		return
	var lg := HBoxContainer.new()
	lg.add_theme_constant_override("separation", 2)
	lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lg)
	for p in [["DEAD", Color.WHITE], ["ZONE", RED]]:
		var l := DZUI.label(lg, p[0], Vector2.ZERO, 40, p[1], true)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_sombra(l)
	logo = lg

func _arruma() -> void:
	var vs := _vs()
	x0 = 64.0
	x1 = vs.x - 134.0
	y1 = vs.y - 60.0
	y0 = y1 - 16.0
	cap.position = Vector2(x0 + 2.0, y0 - 50.0)
	cap.size = Vector2(minf(560.0, x1 - x0), 46.0)
	cap.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	pc.position = Vector2(x1 + 12.0, (y0 + y1) * 0.5 - 24.0)
	pc.size = Vector2(100.0, 48.0)
	pc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var wi := maxf(160.0, x1 - x0 - 280.0)
	info_l.position = Vector2(x1 - wi, y0 - 30.0)
	info_l.size = Vector2(wi, 24.0)
	dica_l.position = Vector2(x0, y1 + 12.0)
	dica_l.size = Vector2(maxf(200.0, vs.x - x0 - 360.0), 24.0)
	# logo: um pouco acima do CARREGANDO e com a borda da esquerda acompanhando o texto
	var tr := logo as TextureRect
	if tr != null and tr.texture != null:
		var ts := tr.texture.get_size()
		var w := LOGO_H * ts.x / maxf(1.0, ts.y)
		tr.size = Vector2(w, LOGO_H)
		tr.position = Vector2(x0 - 4.0, topo_logo(vs))
	elif logo != null:
		logo.position = Vector2(x0, cap.position.y + 6.0 - logo.get_combined_minimum_size().y)
	queue_redraw()

## 0..1 na barra e na porcentagem
func valor(x: float) -> void:
	v = clampf(x, 0.0, 1.0)
	pc.text = "%d%%" % int(v * 100.0)

## estado em cima da barra: chave de tradução (CARREGANDO, CONECTANDO, SEM CONEXÃO...), cor e pontinhos andando
func texto(chave: String, cor := Color.WHITE, pontos := true) -> void:
	_txt = chave
	_pontos = pontos
	_np = -1
	cap.add_theme_color_override("font_color", cor)
	_atualiza_texto()

## linha à direita em cima da barra (mapa · modo); já traduzida por quem chama
func info(s: String) -> void:
	info_l.text = s
	DZUI.cabe(info_l, info_l.size.x)

## dica embaixo da barra (texto em português: a tradução é a do próprio rótulo)
func dica(s: String) -> void:
	dica_l.text = s
	DZUI.cabe(dica_l, dica_l.size.x)

## esconde/mostra os textos (a tela de login fica por cima da arte)
func textos(sim: bool) -> void:
	for l in [cap, pc, info_l, dica_l]:
		l.visible = sim

func _atualiza_texto() -> void:
	var n := (int(_t / 0.38) % 4) if _pontos else 0
	if n == _np:
		return
	_np = n
	cap.text = Game.tu(_txt) + ".".repeat(n)

func _process(dt: float) -> void:
	_t += dt
	_atualiza_texto()
	queue_redraw()        # brilho passando na barra

func _draw() -> void:
	var vs := _vs()
	# escurece embaixo (texto e barra legíveis em qualquer arte)
	var gy := vs.y - 210.0
	var cl := Color(0, 0, 0, 0)
	var ce := Color(0, 0, 0, 0.72)
	draw_polygon(PackedVector2Array([Vector2(0, gy), Vector2(vs.x, gy), Vector2(vs.x, vs.y), Vector2(0, vs.y)]),
		PackedColorArray([cl, cl, ce, ce]))
	_canto_cima()
	_canto_baixo(vs.x, vs.y)
	_barra()

## polígono com a borda lisa (sozinho ele fica serrilhado nas partes inclinadas)
func _poli(p: Array, col: Color) -> void:
	var pts := PackedVector2Array(p)
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, col, 1.0, true)

func _canto_cima() -> void:
	# faixa preta no alto, contorno vermelho embaixo e na ponta
	_poli([Vector2(0, 0), Vector2(262, 0), Vector2(240, 20), Vector2(0, 20)], TINTA)
	draw_polyline(PackedVector2Array([Vector2(112, 20), Vector2(240, 20), Vector2(262, 0)]), RED, 2.5, true)
	draw_line(Vector2(158, 26), Vector2(228, 26), Color(RED, 0.55), 1.5, true)
	# aba com bloco e listras vermelhas
	_poli([Vector2(0, 23), Vector2(152, 23), Vector2(126, 56), Vector2(0, 56)], TINTA)
	draw_polyline(PackedVector2Array([Vector2(0, 56), Vector2(126, 56), Vector2(152, 23)]), RED, 2.5, true)
	_poli([Vector2(0, 31), Vector2(42, 31), Vector2(29, 48), Vector2(0, 48)], RED_ESC)
	for i in 3:
		var x := 48.0 + 24.0 * i
		_poli([Vector2(x, 31), Vector2(x + 16, 31), Vector2(x + 3, 48), Vector2(x - 13, 48)], RED)

func _canto_baixo(r: float, b: float) -> void:
	# faixa preta na beirada de baixo, contorno vermelho em cima e na ponta
	_poli([Vector2(r - 300, b - 22), Vector2(r, b - 22), Vector2(r, b), Vector2(r - 322, b)], TINTA)
	draw_polyline(PackedVector2Array([Vector2(r - 322, b), Vector2(r - 300, b - 22), Vector2(r, b - 22)]), RED, 2.5, true)
	draw_line(Vector2(r - 262, b - 28), Vector2(r - 130, b - 28), Color(RED, 0.5), 1.5, true)
	# aba com listras na beirada da direita
	_poli([Vector2(r - 74, b - 58), Vector2(r, b - 58), Vector2(r, b - 24), Vector2(r - 100, b - 24)], TINTA)
	draw_polyline(PackedVector2Array([Vector2(r - 100, b - 24), Vector2(r - 74, b - 58), Vector2(r, b - 58)]), RED, 2.5, true)
	for i in 4:
		var x := r - 64.0 + 22.0 * i
		_poli([Vector2(x, b - 52), Vector2(x + 13, b - 52), Vector2(x - 4, b - 30), Vector2(x - 17, b - 30)], RED)

## x na linha inclinada "/" que passa em xb embaixo da barra (y1)
func _xi(xb: float, y: float) -> float:
	return xb + INCL * (y1 - y) / (y1 - y0)

func _faixa(xa: float, xb: float, a: float, b: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(_xi(xa, a), a), Vector2(_xi(xb, a), a), Vector2(_xi(xb, b), b), Vector2(_xi(xa, b), b)])

func _barra() -> void:
	# trilho preto com borda clara
	var tri := _faixa(x0, x1 - INCL, y0, y1)
	draw_colored_polygon(tri, Color(0, 0, 0, 0.82))
	var bt := tri.duplicate()
	bt.append(tri[0])
	draw_polyline(bt, BORDA, 1.6, true)
	if v <= 0.002:
		return
	# preenchimento vermelho (mais claro em cima)
	var a := y0 + 3.0
	var b := y1 - 3.0
	var xl := x0 + 4.0
	var xr := xl + (x1 - INCL - 4.0 - xl) * v
	var f := _faixa(xl, xr, a, b)
	var cc := Color(1.0, 0.2, 0.22)
	var cb := Color(0.8, 0.02, 0.07)
	draw_polygon(f, PackedColorArray([cc, cc, cb, cb]))
	draw_line(f[3], f[0], cc.lerp(cb, 0.5), 1.0, true)
	draw_line(Vector2(f[0].x + 1.0, a + 1.2), Vector2(f[1].x - 1.0, a + 1.2), Color(1, 0.62, 0.62, 0.55), 1.2, true)
	# brilho passando da esquerda para a direita
	var p := fmod(_t, 1.9) / 1.9
	var cx := lerpf(xl - 60.0, xr + 60.0, p)
	for q in Geometry2D.intersect_polygons(_faixa(cx - 45.0, cx + 45.0, a, b), f):
		draw_colored_polygon(q, Color(1, 0.86, 0.86, 0.12))
	for q in Geometry2D.intersect_polygons(_faixa(cx - 12.0, cx + 12.0, a, b), f):
		draw_colored_polygon(q, Color(1, 0.9, 0.9, 0.2))
	# ponta acesa
	draw_line(f[1], f[2], Color(1, 0.8, 0.8, 0.95), 2.0, true)
