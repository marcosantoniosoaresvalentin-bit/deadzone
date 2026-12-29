## UI_CAIXA — a caixa desenhada do visual novo do saguão (StyleBox próprio). Quem monta as caixas prontas é o
## scripts/ui_tema.gd (TEMA.caixa_botao, TEMA.caixa_painel...); este arquivo só sabe desenhar.
##
## O que ela desenha, de trás para a frente:
##   sombra      esfumado barato em volta (anel com o alfa indo a zero), deslocável
##   corpo       forma chanfrada (chanfro próprio em cada canto; "redondo" usa os chanfros como raio) com
##               degradê vertical (cor_topo -> cor_base, cores por vértice)
##   brilho      cor que sobe da base (ou desce do topo) até sumir: destaque de selecionado, raridade
##   hachura     riscos finos inclinados, só numa parte da caixa se quiser (hachura_area, em fração)
##   borda       borda com degradê (metal: claro em cima, escuro embaixo) e suavizada dos dois lados
##   interno     segundo contorno fino por dentro (acabamento usinado)
##   filete      filete de luz no topo, que some nas pontas, com brilho suave opcional embaixo dele
##   faixa       faixa de destaque num lado (segue o chanfro)
##   entalhe     barrinha técnica num lado; riscos: régua de riscos curtos num lado
##   cantoneiras cantos em L (ou chanfrados) por fora ou por dentro da forma
## Tudo vira UM comando de triângulos (RenderingServer.canvas_item_add_triangle_array). A geometria fica guardada
## por retângulo (e pelo tamanho do pixel da tela): só é montada de novo quando o tamanho ou uma propriedade muda.
## Nada aqui redesenha sozinho: a caixa só é desenhada quando o controle se redesenha.
## As bordas inclinadas têm suavização (aa = 1 pixel da tela, medido na escala atual do canvas).
##
## Uso direto (normalmente use as fábricas do TEMA):
##   var sb = preload("res://scripts/ui_caixa.gd").new()
##   sb.chanfro_te = 10; sb.cor_topo = Color("2a3035"); sb.cor_base = Color("181c1f")
##   painel.add_theme_stylebox_override("panel", sb)
## As margens do conteúdo são as content_margin_* do StyleBox (as fábricas já acertam).
## Diagnóstico: n_desenhos (vezes que alguma caixa foi desenhada), n_montagens e us_montagem (geometria montada).
extends StyleBox

const R2 := 1.41421356
const CACHE_MAX := 24

static var n_desenhos := 0
static var n_montagens := 0
static var us_montagem := 0
static var _px := 1.0              # tamanho de 1 pixel da tela em unidades do canvas
static var _px_quadro := -1

# ---------------- forma ----------------
@export var chanfro_te := 0.0:      ## canto de cima à esquerda (px)
	set(v):
		chanfro_te = v
		_mudou()
@export var chanfro_td := 0.0:      ## canto de cima à direita
	set(v):
		chanfro_td = v
		_mudou()
@export var chanfro_bd := 0.0:      ## canto de baixo à direita
	set(v):
		chanfro_bd = v
		_mudou()
@export var chanfro_be := 0.0:      ## canto de baixo à esquerda
	set(v):
		chanfro_be = v
		_mudou()
@export var redondo := false:       ## os chanfros viram raios (pílulas, bolinhas)
	set(v):
		redondo = v
		_mudou()
@export var aa := 1.0:              ## suavização das bordas, em pixels da tela (0 = sem)
	set(v):
		aa = v
		_mudou()
@export var recuo := Vector2.ZERO:  ## a forma fica recuada x dos lados e y em cima e embaixo (negativo = passa do retângulo)
	set(v):
		recuo = v
		_mudou()
# ---------------- corpo ----------------
@export var cor_topo := Color(0.13, 0.15, 0.16, 0.94):
	set(v):
		cor_topo = v
		_mudou()
@export var cor_base := Color(0.08, 0.09, 0.1, 0.94):
	set(v):
		cor_base = v
		_mudou()
@export var brilho_cor := Color(1, 1, 1, 0):     ## alfa 0 = sem brilho
	set(v):
		brilho_cor = v
		_mudou()
@export var brilho_alt := 0.5:      ## fração da altura; > 0 sobe da base, < 0 desce do topo
	set(v):
		brilho_alt = v
		_mudou()
# ---------------- borda ----------------
@export var borda := 1.0:
	set(v):
		borda = v
		_mudou()
@export var cor_borda := Color(1, 1, 1, 0.16):        ## em cima
	set(v):
		cor_borda = v
		_mudou()
@export var cor_borda_base := Color(1, 1, 1, 0.06):   ## embaixo
	set(v):
		cor_borda_base = v
		_mudou()
@export var interno := 0.0:         ## distância do contorno interno (0 = sem)
	set(v):
		interno = v
		_mudou()
@export var cor_interno := Color(1, 1, 1, 0.05):
	set(v):
		cor_interno = v
		_mudou()
# ---------------- filete de luz ----------------
@export var filete := 1.0:          ## espessura (0 = sem)
	set(v):
		filete = v
		_mudou()
@export var cor_filete := Color(1, 1, 1, 0.14):
	set(v):
		cor_filete = v
		_mudou()
@export var filete_brilho := 0.0:   ## altura do brilho suave embaixo do filete
	set(v):
		filete_brilho = v
		_mudou()
# ---------------- faixa de destaque ----------------
@export var faixa_lado := -1:       ## SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM ou -1
	set(v):
		faixa_lado = v
		_mudou()
@export var faixa := 0.0:           ## largura
	set(v):
		faixa = v
		_mudou()
@export var cor_faixa := Color(0.64, 0.72, 0.42, 1):
	set(v):
		cor_faixa = v
		_mudou()
# ---------------- cantoneiras ----------------
@export var cantoneira := 0.0:      ## perna do L (0 = sem)
	set(v):
		cantoneira = v
		_mudou()
@export var cantoneira_larg := 2.0:
	set(v):
		cantoneira_larg = v
		_mudou()
@export var cantoneira_dist := 3.0: ## > 0 por fora da forma, < 0 por dentro
	set(v):
		cantoneira_dist = v
		_mudou()
@export var cantoneiras := 15:      ## quais cantos: 1 te, 2 td, 4 bd, 8 be
	set(v):
		cantoneiras = v
		_mudou()
@export var cor_cantoneira := Color(0.64, 0.72, 0.42, 1):
	set(v):
		cor_cantoneira = v
		_mudou()
# ---------------- hachura ----------------
@export var hachura := 0.0:         ## distância entre os riscos (0 = sem)
	set(v):
		hachura = v
		_mudou()
@export var hachura_larg := 1.0:
	set(v):
		hachura_larg = v
		_mudou()
@export var hachura_ang := 45.0:    ## graus: 45 = "/", 135 = "\", 90 = em pé
	set(v):
		hachura_ang = v
		_mudou()
@export var cor_hachura := Color(1, 1, 1, 0.05):
	set(v):
		cor_hachura = v
		_mudou()
@export var hachura_area := Rect2(0, 0, 1, 1):   ## parte da caixa com hachura (fração da largura e da altura)
	set(v):
		hachura_area = v
		_mudou()
# ---------------- entalhe e riscos ----------------
@export var entalhe := Vector2.ZERO:   ## comprimento x espessura da barrinha (0 = sem)
	set(v):
		entalhe = v
		_mudou()
@export var entalhe_lado := SIDE_TOP:
	set(v):
		entalhe_lado = v
		_mudou()
@export var entalhe_pos := 0.0:     ## 0 = começo do lado, 1 = fim
	set(v):
		entalhe_pos = v
		_mudou()
@export var cor_entalhe := Color(0.64, 0.72, 0.42, 1):
	set(v):
		cor_entalhe = v
		_mudou()
@export var riscos := 0:            ## quantos riscos (0 = sem)
	set(v):
		riscos = v
		_mudou()
@export var riscos_lado := SIDE_BOTTOM:
	set(v):
		riscos_lado = v
		_mudou()
@export var riscos_pos := 1.0:      ## 0 = começo do lado, 1 = fim
	set(v):
		riscos_pos = v
		_mudou()
@export var riscos_tam := Vector2(1, 7):
	set(v):
		riscos_tam = v
		_mudou()
@export var riscos_passo := 3.0:
	set(v):
		riscos_passo = v
		_mudou()
@export var cor_riscos := Color(1, 1, 1, 0.25):
	set(v):
		cor_riscos = v
		_mudou()
# ---------------- sombra ----------------
@export var sombra := 0.0:          ## tamanho do esfumado (0 = sem)
	set(v):
		sombra = v
		_mudou()
@export var sombra_desloc := Vector2(0, 2):
	set(v):
		sombra_desloc = v
		_mudou()
@export var cor_sombra := Color(0, 0, 0, 0.4):
	set(v):
		cor_sombra = v
		_mudou()

var _cache := {}
# montagem (só durante _montar)
var _r := Rect2()
var _cb := PackedFloat32Array([0, 0, 0, 0])
var _ix := PackedInt32Array()
var _pt := PackedVector2Array()
var _co := PackedColorArray()

func _init() -> void:
	content_margin_left = 12
	content_margin_right = 12
	content_margin_top = 8
	content_margin_bottom = 8

func _mudou() -> void:
	_cache.clear()
	emit_changed()

## todas as margens do conteúdo de uma vez (h = esquerda e direita, v = em cima e embaixo)
func margens(h: float, v: float) -> void:
	content_margin_left = h
	content_margin_right = h
	content_margin_top = v
	content_margin_bottom = v

## os quatro chanfros de uma vez (te, td, bd, be)
func chanfros(te: float, td: float, bd: float, be: float) -> void:
	chanfro_te = te
	chanfro_td = td
	chanfro_bd = bd
	chanfro_be = be

static func _tamanho_px() -> float:
	var f := Engine.get_process_frames()
	if f != _px_quadro:
		_px_quadro = f
		var ml := Engine.get_main_loop() as SceneTree
		if ml and ml.root:
			var s := ml.root.get_final_transform().get_scale()
			_px = 1.0 / clampf(absf(s.y), 0.25, 8.0)
	return _px

func _get_draw_rect(rect: Rect2) -> Rect2:
	var g := 1.0
	if cantoneira > 0.0:
		g = maxf(g, cantoneira_dist + cantoneira_larg + 1.0)
	var base := rect.grow_individual(-recuo.x, -recuo.y, -recuo.x, -recuo.y)
	var r := base.grow(g).merge(rect)
	if sombra > 0.0 and cor_sombra.a > 0.0:
		var s := base.grow(sombra)
		s.position += sombra_desloc
		r = r.merge(s)
	return r

func _draw(ci: RID, rect: Rect2) -> void:
	n_desenhos += 1
	if recuo != Vector2.ZERO:
		rect = rect.grow_individual(-recuo.x, -recuo.y, -recuo.x, -recuo.y)
	if rect.size.x < 1.0 or rect.size.y < 1.0:
		return
	var px := _tamanho_px()
	var g = _cache.get(rect)
	if g == null or float(g[3]) != px:
		if _cache.size() >= CACHE_MAX:
			_cache.clear()
		g = _montar(rect, px)
		_cache[rect] = g
	if not (g[0] as PackedInt32Array).is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci, g[0], g[1], g[2])

# =====================================================================================================
# montagem da geometria
# =====================================================================================================
func _montar(r: Rect2, px: float) -> Array:
	var t0 := Time.get_ticks_usec()
	n_montagens += 1
	_r = r
	_ix = PackedInt32Array()
	_pt = PackedVector2Array()
	_co = PackedColorArray()
	var lim := minf(r.size.x, r.size.y) * 0.5
	_cb = PackedFloat32Array([clampf(chanfro_te, 0, lim), clampf(chanfro_td, 0, lim), clampf(chanfro_bd, 0, lim),
		clampf(chanfro_be, 0, lim)])
	var a := aa * px
	var h2 := a * 0.5
	var bw := maxf(0.0, borda)
	# ---- sombra: por dentro inteira (sem deslocar, para não marcar caixa transparente), esfumado para fora ----
	if sombra > 0.0 and cor_sombra.a > 0.0:
		var s_in := _contorno(0.0)
		var s_out := _contorno(sombra, sombra_desloc)
		_leque_cor(s_in, cor_sombra)
		_anel(s_in, s_out, _cores(s_in, cor_sombra), _cores(s_out, Color(cor_sombra, 0.0)))
	# ---- corpo com degradê ----
	var c0 := _contorno(-h2)
	_leque(c0, _cores_y(c0, cor_topo, cor_base))
	# ---- brilho que sobe da base / desce do topo ----
	if brilho_cor.a > 0.0 and absf(brilho_alt) > 0.0:
		var hb := clampf(absf(brilho_alt), 0.0, 1.0) * r.size.y
		var bp: PackedVector2Array
		var y_cheio: float
		var y_zero: float
		if brilho_alt > 0.0:
			y_zero = r.end.y - hb
			y_cheio = r.end.y
			bp = _cortar(c0, 1, y_zero, false)
		else:
			y_zero = r.position.y + hb
			y_cheio = r.position.y
			bp = _cortar(c0, 1, y_zero, true)
		if bp.size() >= 3:
			var cs := PackedColorArray()
			for p in bp:
				var t := clampf((p.y - y_zero) / (y_cheio - y_zero), 0.0, 1.0)
				cs.append(Color(brilho_cor, brilho_cor.a * t))
			_leque(bp, cs)
	# ---- hachura ----
	if hachura > 1.0 and cor_hachura.a > 0.0:
		_hachura(_contorno(-bw - h2), px)
	# ---- borda (degradê metálico), suavizada por dentro ----
	if bw > 0.0 and (cor_borda.a > 0.0 or cor_borda_base.a > 0.0):
		var b_in := _contorno(-bw)
		var cb_out := _cores_y(c0, cor_borda, cor_borda_base)
		var cb_in := _cores_y(b_in, cor_borda, cor_borda_base)
		_anel(c0, b_in, cb_out, cb_in)
		if a > 0.0:
			var b_in2 := _contorno(-bw - h2)
			var cz := PackedColorArray()
			for c in cb_in:
				cz.append(Color(c, 0.0))
			_anel(b_in, b_in2, cb_in, cz)
	# ---- suavização de fora: a cor de borda já composta sobre o corpo (e a faixa, se estiver nela) ----
	if a > 0.0:
		var e_out := _contorno(h2)
		var ce := PackedColorArray()
		var cz2 := PackedColorArray()
		for p in c0:
			var c := _cor_y(p.y, cor_topo, cor_base)
			if bw > 0.0:
				c = c.blend(_cor_y(p.y, cor_borda, cor_borda_base))
			if faixa > 0.0 and faixa_lado >= 0 and _na_faixa(p):
				c = c.blend(cor_faixa)
			ce.append(c)
			cz2.append(Color(c, 0.0))
		_anel(c0, e_out, ce, cz2)
	# ---- contorno interno ----
	if interno > 0.0 and cor_interno.a > 0.0:
		_trilha(_contorno(-interno), 1.0, PackedColorArray([cor_interno]), true, px)
	# ---- filete de luz no topo ----
	if filete > 0.0 and cor_filete.a > 0.0:
		_filete(bw, px)
	# ---- faixa de destaque num lado ----
	if faixa > 0.0 and faixa_lado >= 0 and cor_faixa.a > 0.0:
		var fp := c0
		match faixa_lado:
			SIDE_LEFT:
				fp = _cortar(c0, 0, r.position.x + faixa, true)
			SIDE_RIGHT:
				fp = _cortar(c0, 0, r.end.x - faixa, false)
			SIDE_TOP:
				fp = _cortar(c0, 1, r.position.y + faixa, true)
			_:
				fp = _cortar(c0, 1, r.end.y - faixa, false)
		if fp.size() >= 3:
			_leque_cor(fp, cor_faixa)
	# ---- entalhe e riscos ----
	if entalhe.x > 0.0 and entalhe.y > 0.0 and cor_entalhe.a > 0.0:
		_entalhe()
	if riscos > 0 and cor_riscos.a > 0.0:
		_riscos(bw)
	# ---- cantoneiras ----
	if cantoneira > 0.0 and cor_cantoneira.a > 0.0 and cantoneiras != 0:
		_cantoneiras(px)
	us_montagem += Time.get_ticks_usec() - t0
	var res := [_ix, _pt, _co, px]
	_ix = PackedInt32Array()
	_pt = PackedVector2Array()
	_co = PackedColorArray()
	return res

## contorno da forma deslocado d (d > 0 cresce para fora); o número de pontos não depende de d
func _contorno(d: float, desl := Vector2.ZERO) -> PackedVector2Array:
	var x0 := _r.position.x - d + desl.x
	var y0 := _r.position.y - d + desl.y
	var x1 := _r.end.x + d + desl.x
	var y1 := _r.end.y + d + desl.y
	var p := PackedVector2Array()
	_canto(p, 0, Vector2(x0, y0), d)
	_canto(p, 1, Vector2(x1, y0), d)
	_canto(p, 2, Vector2(x1, y1), d)
	_canto(p, 3, Vector2(x0, y1), d)
	return p

func _canto(p: PackedVector2Array, k: int, c: Vector2, d: float) -> void:
	var c0 := _cb[k]
	if c0 <= 0.0:
		p.append(c)
		return
	# direção de cada canto: de que lado vem e para que lado vai (sentido horário na tela)
	var sx := 1.0 if k == 0 or k == 3 else -1.0
	var sy := 1.0 if k == 0 or k == 1 else -1.0
	if redondo:
		var rr := maxf(0.0, c0 + d)
		var ctr := c + Vector2(sx * rr, sy * rr)
		var n := clampi(int(c0 / 2.5) + 2, 3, 14)
		var a0 := [PI, PI * 1.5, 0.0, PI * 0.5][k] as float
		for i in n + 1:
			var ang := a0 + PI * 0.5 * float(i) / float(n)
			p.append(ctr + Vector2(cos(ang), sin(ang)) * rr)
		return
	var cc := maxf(0.0, c0 + d * (2.0 - R2))
	match k:
		0:
			p.append(Vector2(c.x, c.y + cc))
			p.append(Vector2(c.x + cc, c.y))
		1:
			p.append(Vector2(c.x - cc, c.y))
			p.append(Vector2(c.x, c.y + cc))
		2:
			p.append(Vector2(c.x, c.y - cc))
			p.append(Vector2(c.x - cc, c.y))
		_:
			p.append(Vector2(c.x + cc, c.y))
			p.append(Vector2(c.x, c.y - cc))

## quantos pontos o canto k tem no contorno
func _pontos_canto(k: int) -> int:
	if _cb[k] <= 0.0:
		return 1
	if redondo:
		return clampi(int(_cb[k] / 2.5) + 2, 3, 14) + 1
	return 2

func _cor_y(y: float, ca: Color, cb: Color) -> Color:
	return ca.lerp(cb, clampf((y - _r.position.y) / maxf(1.0, _r.size.y), 0.0, 1.0))

func _cores_y(pts: PackedVector2Array, ca: Color, cb: Color) -> PackedColorArray:
	var cs := PackedColorArray()
	cs.resize(pts.size())
	for i in pts.size():
		cs[i] = _cor_y(pts[i].y, ca, cb)
	return cs

func _cores(pts: PackedVector2Array, c: Color) -> PackedColorArray:
	var cs := PackedColorArray()
	cs.resize(pts.size())
	cs.fill(c)
	return cs

func _na_faixa(p: Vector2) -> bool:
	match faixa_lado:
		SIDE_LEFT:
			return p.x <= _r.position.x + faixa + 0.01
		SIDE_RIGHT:
			return p.x >= _r.end.x - faixa - 0.01
		SIDE_TOP:
			return p.y <= _r.position.y + faixa + 0.01
	return p.y >= _r.end.y - faixa - 0.01

## leque (polígono convexo) com cor por vértice
func _leque(pts: PackedVector2Array, cs: PackedColorArray) -> void:
	var n := pts.size()
	if n < 3:
		return
	var b := _pt.size()
	_pt.append_array(pts)
	_co.append_array(cs)
	for i in range(1, n - 1):
		_ix.append(b)
		_ix.append(b + i)
		_ix.append(b + i + 1)

func _leque_cor(pts: PackedVector2Array, c: Color) -> void:
	_leque(pts, _cores(pts, c))

## anel fechado entre dois contornos com o mesmo número de pontos
func _anel(a: PackedVector2Array, b: PackedVector2Array, ca: PackedColorArray, cb: PackedColorArray) -> void:
	var n := a.size()
	if n < 2 or b.size() != n:
		return
	var o := _pt.size()
	_pt.append_array(a)
	_pt.append_array(b)
	_co.append_array(ca)
	_co.append_array(cb)
	for i in n:
		var j := (i + 1) % n
		_ix.append_array(PackedInt32Array([o + i, o + j, o + n + j, o + i, o + n + j, o + n + i]))

## corta um polígono convexo por uma reta x = v (eixo 0) ou y = v (eixo 1), ficando com o lado menor ou maior
static func _cortar(poly: PackedVector2Array, eixo: int, v: float, menor: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := poly.size()
	for i in n:
		var p := poly[i]
		var q := poly[(i + 1) % n]
		var dp := (p[eixo] - v) * (-1.0 if menor else 1.0)
		var dq := (q[eixo] - v) * (-1.0 if menor else 1.0)
		var p_in := dp >= 0.0
		var q_in := dq >= 0.0
		if p_in:
			out.append(p)
		if p_in != q_in:
			var t := dp / (dp - dq)
			out.append(p.lerp(q, t))
	return out

## trilha (linha grossa) por pontos, com emendas em esquadria e borda suavizada; cores: uma ou uma por ponto
func _trilha(pts: PackedVector2Array, larg: float, cores: PackedColorArray, fechada: bool, px: float) -> void:
	var n := pts.size()
	if n < 2:
		return
	var a := aa * px
	var hw := larg * 0.5
	# perfil da linha: 4 fileiras (suavizada nos dois lados) ou 3 (linha mais fina que a suavização)
	var offs: PackedFloat32Array
	var alf: PackedFloat32Array
	if a <= 0.0:
		offs = PackedFloat32Array([-hw, hw])
		alf = PackedFloat32Array([1, 1])
	elif hw > a * 0.5:
		offs = PackedFloat32Array([-hw - a * 0.5, -hw + a * 0.5, hw - a * 0.5, hw + a * 0.5])
		alf = PackedFloat32Array([0, 1, 1, 0])
	else:
		offs = PackedFloat32Array([-hw - a * 0.5, 0.0, hw + a * 0.5])
		alf = PackedFloat32Array([0, clampf(larg / maxf(0.001, a), 0.0, 1.0), 0])
	var rows := offs.size()
	# normais em esquadria
	var nrm := PackedVector2Array()
	nrm.resize(n)
	for i in n:
		var d_in := Vector2.ZERO
		var d_out := Vector2.ZERO
		if i > 0 or fechada:
			d_in = (pts[i] - pts[(i - 1 + n) % n]).normalized()
		if i < n - 1 or fechada:
			d_out = (pts[(i + 1) % n] - pts[i]).normalized()
		if d_in == Vector2.ZERO:
			d_in = d_out
		if d_out == Vector2.ZERO:
			d_out = d_in
		var n_in := Vector2(-d_in.y, d_in.x)
		var n_out := Vector2(-d_out.y, d_out.x)
		var m := (n_in + n_out)
		if m.length_squared() < 0.000001:
			m = n_out
		m = m.normalized()
		var k := m.dot(n_out)
		nrm[i] = m / maxf(0.35, k)
	var o := _pt.size()
	for i in n:
		var c: Color = cores[i] if cores.size() == n else cores[0]
		for j in rows:
			_pt.append(pts[i] + nrm[i] * offs[j])
			_co.append(Color(c, c.a * alf[j]))
	var segs := n if fechada else n - 1
	for i in segs:
		var i2 := (i + 1) % n
		for j in rows - 1:
			var a0 := o + i * rows + j
			var a1 := o + i * rows + j + 1
			var b0 := o + i2 * rows + j
			var b1 := o + i2 * rows + j + 1
			_ix.append_array(PackedInt32Array([a0, b0, b1, a0, b1, a1]))

func _filete(bw: float, px: float) -> void:
	var lim := bw + filete * 0.5
	var cc0 := maxf(0.0, _cb[0] - lim * (2.0 - R2)) if not redondo else _cb[0]
	var cc1 := maxf(0.0, _cb[1] - lim * (2.0 - R2)) if not redondo else _cb[1]
	var y := _r.position.y + bw + filete * 0.5
	var xa := _r.position.x + bw + cc0
	var xb := _r.end.x - bw - cc1
	if xb - xa < 4.0:
		return
	var fade := minf(36.0, (xb - xa) * 0.22)
	var pts := PackedVector2Array([Vector2(xa, y), Vector2(xa + fade, y), Vector2(xb - fade, y), Vector2(xb, y)])
	var c := cor_filete
	_trilha(pts, filete, PackedColorArray([Color(c, 0.0), c, c, Color(c, 0.0)]), false, px)
	if filete_brilho > 0.0:
		var y1 := y + filete * 0.5
		var y2 := y1 + filete_brilho
		var cg := Color(c, c.a * 0.4)
		var o := _pt.size()
		var xs := [xa, xa + fade, xb - fade, xb]
		var al := [0.0, 1.0, 1.0, 0.0]
		for i in 4:
			_pt.append(Vector2(xs[i], y1))
			_co.append(Color(cg, cg.a * float(al[i])))
			_pt.append(Vector2(xs[i], y2))
			_co.append(Color(cg, 0.0))
		for i in 3:
			var a0 := o + i * 2
			_ix.append_array(PackedInt32Array([a0, a0 + 2, a0 + 3, a0, a0 + 3, a0 + 1]))

func _hachura(area_poly: PackedVector2Array, px: float) -> void:
	var r := _r
	var ar := Rect2(r.position + r.size * hachura_area.position, r.size * hachura_area.size)
	var poly := area_poly
	poly = _cortar(poly, 0, ar.position.x, false)
	poly = _cortar(poly, 0, ar.end.x, true)
	poly = _cortar(poly, 1, ar.position.y, false)
	poly = _cortar(poly, 1, ar.end.y, true)
	if poly.size() < 3:
		return
	var ang := deg_to_rad(hachura_ang)
	var u := Vector2(cos(ang), -sin(ang))
	var nv := Vector2(-u.y, u.x)
	var s_min := INF
	var s_max := -INF
	var ctr := Vector2.ZERO
	for p in poly:
		var s := (p - r.position).dot(nv)
		s_min = minf(s_min, s)
		s_max = maxf(s_max, s)
		ctr += p
	ctr /= float(poly.size())
	var passo := maxf(hachura, (s_max - s_min) / 240.0)     # no máximo ~240 riscos
	var k0 := int(ceil(s_min / passo))
	var k1 := int(floor(s_max / passo))
	var cs := PackedColorArray([cor_hachura])
	for k in range(k0, k1 + 1):
		var p0 := r.position + nv * (float(k) * passo)
		var tt := _linha_no_poligono(poly, ctr, p0, u)
		if tt.y - tt.x > 1.0:
			_trilha(PackedVector2Array([p0 + u * tt.x, p0 + u * tt.y]), hachura_larg, cs, false, px)

## pedaço de uma reta (p + u*t) dentro de um polígono convexo: Vector2(t_min, t_max)
static func _linha_no_poligono(poly: PackedVector2Array, ctr: Vector2, p: Vector2, u: Vector2) -> Vector2:
	var t0 := -INF
	var t1 := INF
	var n := poly.size()
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var e := b - a
		if e.length_squared() < 0.0001:
			continue
		var ne := Vector2(-e.y, e.x)
		if ne.dot(ctr - a) < 0.0:
			ne = -ne
		var num := ne.dot(p - a)
		var den := ne.dot(u)
		if absf(den) < 0.000001:
			if num < 0.0:
				return Vector2(0, -1)
			continue
		var t := -num / den
		if den > 0.0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
	if t0 == -INF or t1 == INF:
		return Vector2(0, -1)
	return Vector2(t0, t1)

func _quad(a: Vector2, b: Vector2, c: Color) -> void:
	var o := _pt.size()
	_pt.append_array(PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]))
	_co.append_array(PackedColorArray([c, c, c, c]))
	_ix.append_array(PackedInt32Array([o, o + 1, o + 2, o, o + 2, o + 3]))

## ponto do lado (0 = começo, 1 = fim) já descontando os chanfros
func _no_lado(lado: int, f: float, rec: float) -> Array:
	var r := _r
	match lado:
		SIDE_TOP:
			return [Vector2(lerpf(r.position.x + _cb[0], r.end.x - _cb[1], f), r.position.y + rec), Vector2(1, 0)]
		SIDE_BOTTOM:
			return [Vector2(lerpf(r.position.x + _cb[3], r.end.x - _cb[2], f), r.end.y - rec), Vector2(1, 0)]
		SIDE_LEFT:
			return [Vector2(r.position.x + rec, lerpf(r.position.y + _cb[0], r.end.y - _cb[3], f)), Vector2(0, 1)]
	return [Vector2(r.end.x - rec, lerpf(r.position.y + _cb[1], r.end.y - _cb[2], f)), Vector2(0, 1)]

func _entalhe() -> void:
	var info := _no_lado(entalhe_lado, entalhe_pos, 0.0)
	var c: Vector2 = info[0]
	var dir: Vector2 = info[1]
	var ins := 1.0 if entalhe_lado == SIDE_TOP or entalhe_lado == SIDE_LEFT else -1.0
	var half := entalhe.x * 0.5
	var p_a: Vector2
	var p_b: Vector2
	if dir.x != 0.0:
		var x0 := clampf(c.x - half, _r.position.x + _cb[0], _r.end.x - _cb[1] - entalhe.x)
		p_a = Vector2(x0, c.y)
		p_b = Vector2(x0 + entalhe.x, c.y + entalhe.y * ins)
	else:
		var y0 := clampf(c.y - half, _r.position.y + _cb[0], _r.end.y - _cb[3] - entalhe.x)
		p_a = Vector2(c.x, y0)
		p_b = Vector2(c.x + entalhe.y * ins, y0 + entalhe.x)
	_quad(Vector2(minf(p_a.x, p_b.x), minf(p_a.y, p_b.y)), Vector2(maxf(p_a.x, p_b.x), maxf(p_a.y, p_b.y)), cor_entalhe)

func _riscos(bw: float) -> void:
	var tot := float(riscos - 1) * riscos_passo + riscos_tam.x
	var info := _no_lado(riscos_lado, riscos_pos, bw + 3.0)
	var c: Vector2 = info[0]
	var dir: Vector2 = info[1]
	var ins := 1.0 if riscos_lado == SIDE_TOP or riscos_lado == SIDE_LEFT else -1.0
	# o grupo fica inteiro dentro do lado: encosta no começo (pos 0), no fim (pos 1) ou centrado
	var ini := -tot * riscos_pos
	var pad := 6.0
	if dir.x != 0.0:
		var x_min := _r.position.x + _cb[0 if riscos_lado == SIDE_TOP else 3] + pad
		var x_max := _r.end.x - _cb[1 if riscos_lado == SIDE_TOP else 2] - pad
		var x0 := clampf(c.x + ini, x_min, maxf(x_min, x_max - tot))
		x0 = roundf(x0)
		for i in riscos:
			var x := x0 + float(i) * roundf(riscos_passo)
			var ya := c.y
			var yb := c.y + riscos_tam.y * ins
			_quad(Vector2(x, minf(ya, yb)), Vector2(x + riscos_tam.x, maxf(ya, yb)), cor_riscos)
	else:
		var y_min := _r.position.y + _cb[0 if riscos_lado == SIDE_LEFT else 1] + pad
		var y_max := _r.end.y - _cb[3 if riscos_lado == SIDE_LEFT else 2] - pad
		var y0 := clampf(c.y + ini, y_min, maxf(y_min, y_max - tot))
		y0 = roundf(y0)
		for i in riscos:
			var y := y0 + float(i) * roundf(riscos_passo)
			var xa := c.x
			var xb := c.x + riscos_tam.y * ins
			_quad(Vector2(minf(xa, xb), y), Vector2(maxf(xa, xb), y + riscos_tam.x), cor_riscos)

func _cantoneiras(px: float) -> void:
	var d := cantoneira_dist + (cantoneira_larg * 0.5 if cantoneira_dist >= 0.0 else -cantoneira_larg * 0.5)
	var ct := _contorno(d)
	var inicio := PackedInt32Array()
	var idx := 0
	for k in 4:
		inicio.append(idx)
		idx += _pontos_canto(k)
	var n := ct.size()
	var cs := PackedColorArray([cor_cantoneira])
	for k in 4:
		if (cantoneiras & (1 << k)) == 0:
			continue
		var s := inicio[k]
		var e := s + _pontos_canto(k) - 1
		var prev := ct[(s - 1 + n) % n]
		var nxt := ct[(e + 1) % n]
		var p_s := ct[s]
		var p_e := ct[e]
		var l_in := minf(cantoneira, p_s.distance_to(prev) * 0.42)
		var l_out := minf(cantoneira, p_e.distance_to(nxt) * 0.42)
		var pts := PackedVector2Array()
		pts.append(p_s + (prev - p_s).normalized() * l_in)
		for i in range(s, e + 1):
			pts.append(ct[i])
		pts.append(p_e + (nxt - p_e).normalized() * l_out)
		_trilha(pts, cantoneira_larg, cs, false, px)
