## Emblema do clã (desenhado em código): forma + símbolo + cor.
## emb = forma * 32 + símbolo  (forma 0..FORMAS-1, símbolo 0..n_simbolos()-1); cor = índice em CORES.
## Uso: var e := EMB.novo(emb, cor, 64.0); pai.add_child(e)   (const EMB := preload("res://scripts/cla_emblema.gd"))
## A moldura (sombra, preenchimento com degradê, chanfro, filete e aro dourado) sai de um shader de distância (bordas
## lisas em qualquer tamanho, de 28 a 160 px); o símbolo branco (res://assets/cla/simb_<nome>.svg) vai por cima num
## filho, com um contorno escuro fino (lê até nas cores claras). Com 32 px ou menos na tela o símbolo usa a versão
## simplificada (simb_<nome>_p.svg), quando existe.
extends Control

const FORMAS := 4
const NOMES_FORMAS := ["Escudo", "Círculo", "Hexágono", "Losango"]
## 16 cores (o índice é o código salvo no clã): vermelho, vinho, laranja, ouro, verde, verde-escuro, verde-água, ciano,
## azul, azul-marinho, violeta, púrpura, rosa, marrom, grafite, preto. Tons escolhidos para o símbolo branco ter contraste
## de 3:1 ou mais até no alto do degradê, e para os pares continuarem diferentes para quem tem daltonismo.
const CORES := [Color("c4282f"), Color("8b1234"), Color("e74d00"), Color("a47812"), Color("3d9146"), Color("226b48"),
	Color("0e9183"), Color("138bb9"), Color("2a62d8"), Color("22307a"), Color("6400b5"), Color("a8229e"),
	Color("d13879"), Color("885016"), Color("646f7b"), Color("23262b")]
## símbolos (arquivo res://assets/cla/simb_<nome>.svg); a ordem é a do código salvo no clã: só acrescentar no fim
const SIMBOLOS := ["coroa", "espadas", "caveira", "estrela", "raio", "chama", "asas", "machado",
	"lobo", "aguia", "touro", "garras", "as", "diamante", "lua", "sol",
	"mira", "granada", "divisas", "radiacao", "capacete", "ancora", "tridente", "torre"]

const TEMA := preload("res://scripts/ui_tema.gd")
const GOLD := Color(1, 0.79, 0.2)
const GREY := TEMA.TEXTO_2
## caixa do símbolo em cada forma: (centro x, centro y, lado), em frações do tamanho do emblema, a partir do meio
const CAIXA := [Vector3(0.0, -0.05, 0.56), Vector3(0.0, 0.0, 0.58), Vector3(0.0, 0.0, 0.57), Vector3(0.0, 0.0, 0.57)]
## tamanho óptico de cada símbolo (fator sobre a caixa, em todas as formas): os de traço fino um pouco maiores
const ESC_SIMB := [1.0, 1.08, 0.98, 1.03, 1.04, 1.0, 0.97, 1.0, 0.98, 0.95, 1.0, 1.0, 1.0, 1.0, 1.05, 1.05, 1.03, 1.02,
	1.0, 1.03, 1.0, 1.04, 1.03, 0.98]
## no losango, os símbolos largos nos cantos ficam um pouco menores (folga mínima até o aro)...
const ESC_LOSANGO := [1.0, 0.87, 1.0, 1.0, 0.98, 1.0, 1.0, 1.0, 1.0, 1.0, 0.93, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0,
	0.99, 1.0, 1.0, 1.0, 1.0, 1.0]
## ...e alguns sobem/descem um pouco para caber maiores (fração do emblema, + = para baixo)
const DESL_LOSANGO := [0.0, -0.03, 0.0, 0.0, 0.03, 0.0, 0.0, 0.02, 0.0, 0.0, 0.035, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.02,
	-0.03, 0.0, 0.0, 0.0, 0.02, 0.0]
const EXT := 1.16   # o quadro desenhado passa um pouco do quadrado do emblema (espaço da sombra)
const PEQUENO_PX := 34.0   # símbolo com este lado (px na tela) ou menos usa a versão simplificada
const OURO := 3            # cor com filete de bronze entre o aro e o preenchimento

var emb := 0:
	set(v):
		emb = v
		_trocou()
var cor := 0:
	set(v):
		cor = v
		_trocou()

var _simb: Control
var _tex: Texture2D     # carregadas fora do desenho (carregar dentro do _draw sai um quadrado branco)
var _tex_p: Texture2D

static var _shader: Shader
static var _mats := {}
static var _mat_s: ShaderMaterial
static var _texs := {}


static func n_simbolos() -> int:
	return SIMBOLOS.size()


static func forma_de(e: int) -> int:
	return clampi(e / 32, 0, FORMAS - 1)


static func simbolo_de(e: int) -> int:
	return clampi(e % 32, 0, n_simbolos() - 1)


static func cod(forma: int, simbolo: int) -> int:
	return clampi(forma, 0, FORMAS - 1) * 32 + clampi(simbolo, 0, n_simbolos() - 1)


static func novo(e: int, c: int, tam: float) -> Control:
	var n: Control = load("res://scripts/cla_emblema.gd").new()
	n.emb = e
	n.cor = c
	n.custom_minimum_size = Vector2(tam, tam)
	n.size = Vector2(tam, tam)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


static func textura(simbolo: int) -> Texture2D:
	return _carrega("res://assets/cla/simb_%s.svg" % String(SIMBOLOS[clampi(simbolo, 0, n_simbolos() - 1)]))


## versão simplificada para tamanhos pequenos (ou a normal, se o símbolo não tem)
static func textura_p(simbolo: int) -> Texture2D:
	var t := _carrega("res://assets/cla/simb_%s_p.svg" % String(SIMBOLOS[clampi(simbolo, 0, n_simbolos() - 1)]))
	return t if t else textura(simbolo)


static func _carrega(p: String) -> Texture2D:
	if not _texs.has(p):
		_texs[p] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	return _texs[p]


## lado do símbolo em frações do emblema (caixa da forma x tamanho óptico do símbolo)
static func lado_simbolo(e: int) -> float:
	var f := forma_de(e)
	var s := simbolo_de(e)
	var k: float = ESC_SIMB[s] * (ESC_LOSANGO[s] if f == 3 else 1.0)
	return float(CAIXA[f].z) * k


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_simb = Control.new()
	_simb.name = "Simbolo"
	_simb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_simb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_simb.material = _mat_simbolo()
	_simb.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_simb, false, Node.INTERNAL_MODE_FRONT)
	_simb.draw.connect(_desenha_simbolo)
	_trocou()


func mudar(e: int, c: int) -> void:
	emb = e
	cor = c


func _trocou() -> void:
	material = _mat(forma_de(emb), clampi(cor, 0, CORES.size() - 1))
	_tex = textura(simbolo_de(emb))
	_tex_p = textura_p(simbolo_de(emb))
	queue_redraw()
	if _simb:
		_simb.queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	if s <= 0.0:
		return
	var o := size * 0.5
	var h := s * 0.5 * EXT
	var w := Color.WHITE   # a cor do clã vai no material; o branco deixa o modulate valer para o emblema todo
	draw_polygon(PackedVector2Array([o + Vector2(-h, -h), o + Vector2(h, -h), o + Vector2(h, h), o + Vector2(-h, h)]),
		PackedColorArray([w, w, w, w]),
		PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))


## escala da tela (o Control pode estar dentro de algo escalado, e a janela estica tudo em canvas_items)
func _escala_tela() -> float:
	var k := absf(get_global_transform_with_canvas().get_scale().x)
	var vp := get_viewport()
	if vp:
		k *= absf(vp.get_stretch_transform().get_scale().x)
	return k if k > 0.01 else 1.0


func _desenha_simbolo() -> void:
	var s := minf(size.x, size.y)
	if s <= 0.0 or _tex == null:
		return
	var cx: Vector3 = CAIXA[forma_de(emb)]
	var lado := s * lado_simbolo(emb)
	var k := _escala_tela()
	var tex := _tex_p if lado * k <= PEQUENO_PX and _tex_p else _tex
	# o quadro do símbolo cresce uns px para caber o contorno e a sombra (a textura fica em UV 0..1)
	var m := 3.5 / k
	var c := size * 0.5 + Vector2(cx.x, cx.y) * s
	if forma_de(emb) == 3:
		c.y += float(DESL_LOSANGO[simbolo_de(emb)]) * s
	var r := Rect2(c - Vector2(lado, lado) * 0.5 - Vector2(m, m), Vector2(lado, lado) + Vector2(m, m) * 2.0)
	var u := m / lado
	var uv := PackedVector2Array([Vector2(-u, -u), Vector2(1.0 + u, -u), Vector2(1.0 + u, 1.0 + u), Vector2(-u, 1.0 + u)])
	var w := Color.WHITE
	_simb.draw_polygon(_quad(r.position, r.size), PackedColorArray([w, w, w, w]), uv, tex)


static func _quad(p: Vector2, sz: Vector2) -> PackedVector2Array:
	return PackedVector2Array([p, p + Vector2(sz.x, 0), p + sz, p + Vector2(0, sz.y)])


## um material por forma e cor (no máximo 4 x 16), dividido por todos os emblemas iguais
static func _mat(forma: int, c: int) -> ShaderMaterial:
	var k := forma * 100 + c
	if _mats.has(k):
		return _mats[k]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var col: Color = CORES[c]
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("forma", forma)
	m.set_shader_parameter("cor_base", Vector3(col.r, col.g, col.b))
	m.set_shader_parameter("filete", 1.0 if c == OURO else 0.0)
	_mats[k] = m
	return m


## material do símbolo (um só para todos): contorno escuro de ~1,2 px e sombra curta, medidos na tela
static func _mat_simbolo() -> ShaderMaterial:
	if _mat_s == null:
		var sh := Shader.new()
		sh.code = SHADER_SIMB
		_mat_s = ShaderMaterial.new()
		_mat_s.shader = sh
	return _mat_s


# ------------------------------------------------------------------------------------------------- seletor
const CEL_MIN := 52.0   # toque mínimo
const CEL_MAX := 72.0   # célula quadrada no máximo deste tamanho (sobra vai para o centro, não estica)
const VAO := 8.0
const VAO_COR := 6.0

## seletor de emblema: fileira das 4 formas (cada uma já com o símbolo e a cor escolhidos), grade de símbolos e
## 16 cores; a escolha atual fica com a borda dourada (na cor, com um anel branco por dentro). ao_mudar(emb, cor) a
## cada toque. Devolve o Control (posição pos, largura larg; a altura fica em size.y). Toques de 52 px ou mais.
## As três fileiras usam a mesma largura útil (centrada em larg) e terminam no mesmo x.
static func seletor(pai: Control, pos: Vector2, larg: float, e: int, c: int, ao_mudar: Callable) -> Control:
	var box := Control.new()
	box.position = pos
	box.size = Vector2(larg, 10)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	pai.add_child(box)
	var st := {"e": cod(forma_de(e), simbolo_de(e)), "c": clampi(c, 0, CORES.size() - 1)}
	var formas: Array = []
	var simbs: Array = []
	var cores: Array = []
	var g := _grade(larg)
	var lw: float = g.w
	var x0 := floorf((larg - lw) * 0.5)
	var y := 0.0

	var repinta := func() -> void:
		for f in formas.size():
			var t: Dictionary = formas[f]
			_estilo(t.p, f == forma_de(st.e))
			t.emb.mudar(cod(f, simbolo_de(st.e)), st.c)
		for i in simbs.size():
			_estilo(simbs[i], i == simbolo_de(st.e))
		for i in cores.size():
			var t2: Dictionary = cores[i]
			_estilo(t2.p, i == st.c)
			t2.ok.visible = i == st.c
			t2.anel.visible = i == st.c

	# formas
	_rotulo(box, "FORMA", x0, y, lw)
	y += 26.0
	var fw := floorf((lw - VAO * 3.0) / 4.0)
	var fh := clampf(roundf(fw * 0.62), 64.0, 84.0)
	for f in FORMAS:
		var p := _tile(box, Vector2(x0 + _col(f, 4, fw, lw), y), Vector2(fw, fh))
		var et := fh - 14.0
		var em := novo(cod(f, simbolo_de(st.e)), st.c, et)
		em.position = Vector2(roundf((fw - et) * 0.5), 7.0)
		p.add_child(em)
		formas.append({"p": p, "emb": em})
		DZUI.hit(p, func():
			st.e = cod(f, simbolo_de(st.e))
			repinta.call()
			ao_mudar.call(st.e, st.c), "aba")
	y += fh + 18.0

	# símbolos
	_rotulo(box, "SÍMBOLO", x0, y, lw)
	y += 26.0
	var cols: int = g.ns
	var cs: float = g.cs
	var ic := roundf(cs * 0.64)
	for i in n_simbolos():
		var p := _tile(box, Vector2(x0 + _col(i % cols, cols, cs, lw), y + (i / cols) * (cs + VAO)), Vector2(cs, cs))
		var t := TextureRect.new()
		t.texture = textura(i)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.position = Vector2(roundf((cs - ic) * 0.5), roundf((cs - ic) * 0.5))
		t.size = Vector2(ic, ic)
		p.add_child(t)
		simbs.append(p)
		DZUI.hit(p, func():
			st.e = cod(forma_de(st.e), i)
			repinta.call()
			ao_mudar.call(st.e, st.c), "aba")
	var linhas := ceili(n_simbolos() / float(cols))
	y += linhas * cs + (linhas - 1) * VAO + 18.0

	# cores (16 numa linha na tela larga; 8 x 2 ou 6 x 3 alinhadas com as colunas dos símbolos)
	_rotulo(box, "COR", x0, y, lw)
	y += 26.0
	var ccols: int = g.nc
	var cc: float = g.cc
	var cvao := VAO if ccols == cols else VAO_COR
	for i in CORES.size():
		var p := _tile(box, Vector2(x0 + _col(i % ccols, ccols, cc, lw), y + (i / ccols) * (cc + cvao)), Vector2(cc, cc))
		var chip := Control.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.position = Vector2(8, 8)
		chip.size = Vector2(cc - 16.0, cc - 16.0)
		var k: Color = CORES[i]
		chip.draw.connect(func(): _chip(chip, k))
		p.add_child(chip)
		# anel branco por dentro da borda dourada (a borda some sobre a amostra de ouro; o branco não)
		var anel := Control.new()
		anel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		anel.position = Vector2(4.5, 4.5)
		anel.size = Vector2(cc - 9.0, cc - 9.0)
		anel.draw.connect(func():
			var pts := _rrect(Rect2(Vector2.ZERO, anel.size), 6.0)
			pts.append(pts[0])
			anel.draw_polyline(pts, Color(1, 1, 1, 0.95), 2.0, true))
		p.add_child(anel)
		# marca da cor escolhida: selo escuro redondo com o visto branco (lê em qualquer cor, até no ouro)
		var ok := Control.new()
		ok.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ok.position = Vector2(roundf((cc - 24.0) * 0.5), roundf((cc - 24.0) * 0.5))
		ok.size = Vector2(24, 24)
		ok.draw.connect(func():
			ok.draw_circle(Vector2(12, 12.5), 11.5, Color(0, 0, 0, 0.30), true, -1.0, true)
			ok.draw_circle(Vector2(12, 12), 10.5, Color(0.05, 0.055, 0.065, 0.78), true, -1.0, true)
			ok.draw_circle(Vector2(12, 12), 10.5, Color(1, 1, 1, 0.22), false, 1.0, true))
		p.add_child(ok)
		DZUI.icon(ok, "check", Vector2(4, 4), 16)
		cores.append({"p": p, "ok": ok, "anel": anel})
		DZUI.hit(p, func():
			st.c = i
			repinta.call()
			ao_mudar.call(st.e, st.c), "aba")
	var clin := ceili(CORES.size() / float(ccols))
	y += cc * clin + cvao * (clin - 1)
	box.size.y = y
	box.custom_minimum_size = box.size
	repinta.call()
	return box


## grade do seletor para a largura larg: colunas de símbolos (24 = 12x2, 8x3, 6x4, 4x6) e de cores (16, 8, 6, 4),
## células quadradas de CEL_MIN a CEL_MAX; w = largura útil comum das três fileiras
static func _grade(larg: float) -> Dictionary:
	for op in [[12, 16], [8, 8], [6, 6], [4, 4]]:
		var ns: int = op[0]
		var nc: int = op[1]
		var cs := minf(CEL_MAX, floorf((larg - VAO * (ns - 1)) / ns))
		if cs < CEL_MIN:
			continue
		var w := ns * cs + VAO * (ns - 1)
		var cc := cs
		if nc != ns:
			cc = minf(CEL_MAX, floorf((w - VAO_COR * (nc - 1)) / nc))
			if cc < CEL_MIN:
				continue
		return {"w": w, "ns": ns, "cs": cs, "nc": nc, "cc": cc}
	return {"w": 4 * CEL_MIN + 3 * VAO, "ns": 4, "cs": CEL_MIN, "nc": 4, "cc": CEL_MIN}


## x da coluna i de n (células de lado c) espalhando a sobra nos vãos: a primeira começa em 0 e a última acaba em w
static func _col(i: int, n: int, c: float, w: float) -> float:
	return 0.0 if n <= 1 else roundf(i * (w - c) / (n - 1))


static func _rotulo(pai: Control, txt: String, x: float, y: float, w: float) -> void:
	var l := TEMA.rotulo(pai, "", "legenda", GREY)
	l.add_theme_font_override("font", TEMA.fonte_corpo(700))
	l.add_theme_font_size_override("font_size", 17)
	l.position = Vector2(x + 2.0, y)
	l.text = txt
	l.size = Vector2(w - 4.0, 22)


static func _tile(pai: Control, pos: Vector2, sz: Vector2) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	pai.add_child(p)
	_estilo(p, false)
	return p


## célula do seletor (caixa do TEMA, chanfrada): a escolhida com a seleção verde do TEMA (borda e brilho verdes)
static func _estilo(p: Panel, on: bool) -> void:
	if on:
		p.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"chanfros": [6, 0, 6, 0], "borda": 2.0,
			"cor_borda": TEMA.VERDE_CLARO, "cor_borda_base": Color(TEMA.VERDE_CLARO, 0.55), "cor_topo": Color("2f3a22", 0.96),
			"cor_base": Color("1b2116", 0.96), "brilho_cor": Color(TEMA.VERDE_CLARO, 0.16), "brilho_alt": 0.55, "margens": [0, 0]}))
	else:
		p.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"chanfros": [6, 0, 6, 0], "margens": [0, 0]}))


## amostra de cor: o mesmo degradê do emblema (claro em cima, escuro embaixo), cantos arredondados, aro claro fino
static func _chip(n: Control, k: Color) -> void:
	var r := Rect2(Vector2.ZERO, n.size)
	var pts := _rrect(r, 6.0)
	var top := Color((k.r + (1.0 - k.r) * 0.06) * 1.03, (k.g + (1.0 - k.g) * 0.06) * 1.03, (k.b + (1.0 - k.b) * 0.06) * 1.03)
	var bot := Color(k.r * 0.62, k.g * 0.62, k.b * 0.62)
	var cs := PackedColorArray()
	for q in pts:
		cs.append(top.lerp(bot, clampf(q.y / maxf(1.0, r.size.y), 0.0, 1.0)))
	n.draw_polygon(pts, cs)
	pts.append(pts[0])
	n.draw_polyline(pts, Color(1, 1, 1, 0.28), 1.0, true)


static func _rrect(r: Rect2, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cs := [r.position + Vector2(r.size.x - rad, rad), r.end - Vector2(rad, rad), r.position + Vector2(rad, r.size.y - rad),
		r.position + Vector2(rad, rad)]
	for i in 4:
		for j in 7:
			var a := (i * 90.0 - 90.0 + j * 15.0) * PI / 180.0
			pts.append(cs[i] + Vector2(cos(a), sin(a)) * rad)
	return pts


# ------------------------------------------------------------------------------------------------- shaders
## símbolo: textura branca + contorno escuro (dilatação de ~1,2 px, 8 amostras) + sombra curta para baixo. O quadro
## desenhado é maior que a caixa (UV fora de 0..1 = transparente). vcor traz o modulate do emblema.
const SHADER_SIMB := """
shader_type canvas_item;
uniform float contorno = 1.2;
uniform float contorno_a = 0.42;
uniform float sombra_a = 0.24;
uniform vec3 c_topo = vec3(1.0);
uniform vec3 c_base = vec3(0.87, 0.90, 0.94);
varying vec4 vcor;

void vertex() {
	vcor = COLOR;
}

void fragment() {
	vec2 px = fwidth(UV);
	vec2 dentro = step(vec2(0.0), UV) * step(UV, vec2(1.0));
	float a = texture(TEXTURE, UV).a * dentro.x * dentro.y;
	vec2 dirs[8] = vec2[8](vec2(1.0, 0.0), vec2(0.7071, 0.7071), vec2(0.0, 1.0), vec2(-0.7071, 0.7071),
		vec2(-1.0, 0.0), vec2(-0.7071, -0.7071), vec2(0.0, -1.0), vec2(0.7071, -0.7071));
	float o = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 q = UV + dirs[i] * px * contorno;
		vec2 e = step(vec2(0.0), q) * step(q, vec2(1.0));
		o = max(o, texture(TEXTURE, q).a * e.x * e.y);
	}
	vec2 qs = UV - vec2(0.0, px.y * (contorno + 1.0));
	vec2 es = step(vec2(0.0), qs) * step(qs, vec2(1.0));
	float s = texture(TEXTURE, qs).a * es.x * es.y;
	float halo = max(o * contorno_a, s * sombra_a);
	float A = a + halo * (1.0 - a);
	vec3 cor = mix(c_topo, c_base, clamp(UV.y, 0.0, 1.0));
	COLOR = vec4(cor * a / max(A, 1e-4), A) * vcor;
}
"""

const SHADER := """
shader_type canvas_item;
uniform int forma = 0;
uniform vec3 cor_base = vec3(0.84, 0.16, 0.16);
uniform float filete = 0.0;   // 0: filete escuro de 1 px entre aro e preenchimento; 1: ouro (2 px, bronze escuro)
const float EXT = 1.16;

// escudo: topo reto (cantos r), lados retos até Y0, depois um arco de cada lado até a ponta
const float EW = 0.80;
const float EYT = -0.87;
const float EY0 = -0.10;
const float EYB = 0.98;
const float ER = 0.13;

float smin(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return min(a, b) - h * h * k * 0.25;
}

float esc_R() {
	float dy = EYB - EY0;
	return (EW * EW + dy * dy) / (2.0 * EW);
}

// distância exata até a borda do escudo, peça por peça (sem as emendas de juntar formas com min)
float sd_escudo(vec2 p) {
	float R = esc_R();
	vec2 q = vec2(abs(p.x), p.y);
	vec2 ca = vec2(EW - R, EY0);
	vec2 vt = normalize(vec2(-ca.x, EYB - EY0));
	vec2 cc = vec2(EW - ER, EYT + ER);
	float d_top = length(vec2(max(q.x - cc.x, 0.0), q.y - EYT));
	bool canto = q.x >= cc.x && q.y <= cc.y;
	float d_cor = canto ? abs(length(q - cc) - ER) : 1e3;
	float d_lado = length(vec2(q.x - EW, max(max(cc.y - q.y, q.y - EY0), 0.0)));
	vec2 d = q - ca;
	bool cunha = d.y >= 0.0 && (d.x * vt.y - d.y * vt.x) >= 0.0;
	float d_arc = cunha ? abs(length(d) - R) : length(q - vec2(0.0, EYB));
	float dist = min(min(d_top, d_cor), min(d_lado, d_arc));
	bool dentro = q.y >= EYT && ((q.y <= EY0) ? (q.x <= EW && !(canto && length(q - cc) > ER)) : (length(d) <= R));
	return dentro ? -dist : dist;
}

// distância (por dentro) até o lado reto (sem fim para cima) + arco de baixo, do lado do ponto q
float esc_lado(vec2 q, float R) {
	vec2 ca = vec2(EW - R, EY0);
	vec2 vt = normalize(vec2(-ca.x, EYB - EY0));
	vec2 d = q - ca;
	float dl = (q.y <= EY0) ? abs(EW - q.x) : length(q - vec2(EW, EY0));
	bool cunha = d.y >= 0.0 && (d.x * vt.y - d.y * vt.x) >= 0.0;
	float da = cunha ? abs(length(d) - R) : length(q - vec2(0.0, EYB));
	return min(dl, da);
}

// profundidades lisas (para o chanfro): min suave entre os lados vizinhos, sem vincos nos cantos
float prof(vec2 p) {
	if (forma == 1) {
		return 0.93 - length(p);
	} else if (forma == 2) {
		vec2 q = abs(p);
		float da = 0.855 - q.x;
		float db = 0.855 - dot(q, vec2(0.5, 0.8660254));
		float dc = 0.855 - dot(q, vec2(-0.5, 0.8660254));
		return smin(smin(da, db, 0.22), dc, 0.22);
	} else if (forma == 3) {
		vec2 q = abs(p);
		vec2 n = normalize(vec2(1.0, 0.97));
		float h0 = 0.97 / length(vec2(0.97, 1.0));
		float d1 = h0 - dot(q, n);
		float d2 = h0 - dot(q, vec2(n.x, -n.y));
		float d3 = h0 - dot(q, vec2(-n.x, n.y));
		return smin(smin(d1, d2, 0.22), d3, 0.22);
	}
	float R = esc_R();
	vec2 q = vec2(abs(p.x), p.y);
	float dd = smin(q.y - EYT, esc_lado(q, R), 0.24);
	return smin(dd, esc_lado(vec2(-q.x, q.y), R), 0.16);
}

float sd_hex(vec2 p, float r) {
	const vec3 k = vec3(-0.866025404, 0.5, 0.577350269);
	p = abs(p);
	p -= 2.0 * min(dot(k.xy, p), 0.0) * k.xy;
	p -= vec2(clamp(p.x, -k.z * r, k.z * r), r);
	return length(p) * sign(p.y);
}

float ndot(vec2 a, vec2 b) { return a.x * b.x - a.y * b.y; }

float sd_rhombus(vec2 p, vec2 b) {
	p = abs(p);
	float h = clamp(ndot(b - 2.0 * p, b) / dot(b, b), -1.0, 1.0);
	float d = length(p - 0.5 * b * vec2(1.0 - h, 1.0 + h));
	return d * sign(p.x * b.y + p.y * b.x - b.x * b.y);
}

float sdf(vec2 p) {
	if (forma == 1) {
		return length(p) - 0.93;
	} else if (forma == 2) {
		float rr = 0.11;
		return sd_hex(p.yx, 0.855 - rr) - rr;
	} else if (forma == 3) {
		vec2 b = vec2(0.97, 1.0);
		float rr = 0.11;
		float h0 = b.x * b.y / length(b);
		return sd_rhombus(p, b * (h0 - rr) / h0) - rr;
	}
	return sd_escudo(p);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * EXT;
	float px = max(fwidth(p.x), 1e-4);
	vec4 base = COLOR;
	float d = sdf(p);
	float t = clamp((p.y + 1.0) * 0.5, 0.0, 1.0);

	// sombra projetada (macia, um pouco para baixo)
	float soff = max(0.05, 0.9 * px);
	float sblur = max(0.10, 1.8 * px);
	float ds = sdf(p - vec2(0.0, soff));
	float sh = (1.0 - smoothstep(-sblur * 0.6, sblur, ds)) * 0.6;

	// aro dourado: largura com mínimo de 1,5 px e máximo de 6 px na tela
	float rw = clamp(0.085, 1.5 * px, 6.0 * px);
	float rpx = rw / px;
	float det = smoothstep(2.0, 4.5, rpx);   // detalhes finos só quando o aro tem pixels suficientes

	// preenchimento: degradê vertical com o topo no máximo ~12% mais claro (o símbolo branco lê no alto também)
	vec3 c = cor_base;
	vec3 top = (c + (1.0 - c) * 0.06) * 1.03;
	vec3 bot = c * 0.62;
	vec3 fill = mix(top, bot, smoothstep(0.05, 0.95, t));
	// chanfro escuro junto ao aro, da profundidade lisa (sem emendas nos cantos do escudo)
	float di = prof(p) - rw;
	float bev = 1.0 - smoothstep(0.0, 0.20, di);
	fill *= 1.0 - 0.40 * bev * bev;
	float hl = (1.0 - smoothstep(0.0, max(0.025, 1.1 * px), abs(di - max(0.03, 1.2 * px)))) * smoothstep(0.25, -0.8, p.y);
	fill = mix(fill, vec3(1.0), 0.16 * hl * det);
	// filete escuro entre o preenchimento e o aro (no ouro, 2 px de bronze: o aro se separa do fundo dourado)
	float kw = mix(1.0, mix(1.5, 2.0, det), filete) * px;
	float kin = smoothstep(-rw - kw - 0.5 * px, -rw - kw + 0.5 * px, d);
	vec3 kcor = mix(fill * 0.42, vec3(0.27, 0.17, 0.035), filete);
	fill = mix(fill, kcor, kin * mix(0.8, 0.95, filete));

	// aro: ouro com relevo (meio claro, beiradas escuras), mais escuro embaixo
	float u = clamp(-d / rw, 0.0, 1.0);
	float bead = sin(u * 3.14159);
	vec3 g_hi = vec3(1.0, 0.95, 0.70);
	vec3 g_mid = vec3(1.0, 0.79, 0.20);
	vec3 g_lo = vec3(0.66, 0.42, 0.06);
	vec3 gold = mix(g_mid, g_lo, smoothstep(0.30, 1.0, t));
	gold = mix(gold, g_hi, (0.15 + 0.55 * bead * det) * (1.0 - 0.75 * t));
	gold *= 1.0 - 0.25 * (1.0 - bead) * det;

	float in_rim = smoothstep(-0.5 * px, 0.5 * px, d + rw);
	vec3 body = mix(fill, gold, in_rim);
	// contorno escuro por fora
	float ol = smoothstep(-1.0 * px, 0.0, d);
	body *= 1.0 - 0.45 * ol;

	float cov = 1.0 - smoothstep(-0.5 * px, 0.5 * px, d);
	float a = cov + sh * (1.0 - cov);
	vec3 rgb = body * cov / max(a, 1e-4);
	COLOR = vec4(rgb * base.rgb, a * base.a);
}
"""
