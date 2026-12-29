## DZ ROYALE — ABERTURA DE BAÚ: mostra a abertura de um resultado JÁ SORTEADO E GRAVADO pelo dzr.gd (abrir() ou
## pendente()). Esta tela só anima: não sorteia, não muda e não grava nada; o que o jogador escolhe aqui (a carta)
## não muda o prêmio.
##  1. BAÚ no palco 3D transparente (dzr_palco.gd + dzr_bau.gd; sem eles, um baú desenhado em 2D): fechado -> a energia
##     sobe -> as travas acendem -> treme -> abre -> clarão na cor do resultado (item: a cor da raridade; cartões: prata;
##     transformado: ouro; "nada": só um chiado fraco, sem clarão).
##  2. REVELAÇÃO de cada categoria:
##     ROUPAS: três cartas viradas saem do baú; o jogador toca numa (sozinha depois de ESPERA_CARTA); ela vira e mostra
##       o prêmio; as outras somem sem mostrar nada (nunca "o que poderia ter ganhado").
##     ARMAS: o núcleo de energia sobe e projeta o holograma do prêmio (ciano, linhas e tremor), que vira a imagem de
##       verdade.
##     VEÍCULOS: a cápsula abre e o prêmio sobe na plataforma girando, com um facho de luz passando (lendário e mítico
##       ganham raios e faíscas).
##     Cartões: a arte do cartão no lugar do item; "nada": a revelação vem vazia.
##  3. PAINEL do resultado: a imagem grande com a moldura e o brilho da raridade, a raridade, o nome, o tipo, a duração
##     e "Já está no seu inventário."; cartões: a arte e "+N CARTÕES DZ ..."; nada: "Não foi dessa vez." (é um resultado
##     publicado, não um erro). Lendário e mítico: raios girando e faíscas douradas (vermelhas no mítico).
##     Botões: OK ("ok") e ABRIR DE NOVO ("de_novo", só com pode_de_novo).
## PULAR (canto de cima) vai direto para o painel a qualquer momento. rapido = sem baú nem revelação: o painel entra
## com um pulinho curto. pendente = resultado de uma abertura que não chegou a aparecer (o jogo fechou no meio):
## título "RESULTADO DA ÚLTIMA ABERTURA" e direto para o painel. ESC/voltar: na sequência = PULAR; no painel = OK.
## Leve para celular fraco: no máximo ~110 partículas 2D juntas (mais as do baú 3D), efeitos com mistura somada e um
## shader pequeno (a imagem do prêmio: holograma, materializar e facho de luz); o palco 3D só vive durante o baú e a
## revelação (some quando o painel entra) e tudo é solto no fim.
## Uso:
##   var ab = load("res://scripts/dz_royale/dzr_abertura.gd").new()
##   ab.cat = "roupas"            # "roupas" | "armas" | "veiculos"
##   ab.res = res                 # resposta de DZR.abrir() ou DZR.pendente()
##   ab.rapido = false
##   ab.pendente = false
##   ab.pode_de_novo = true
##   ab.ao_fim = func(acao: String): ...      # "ok" ou "de_novo", chamado uma vez só (depois a tela some sozinha)
##   host.add_child(ab)
extends CanvasLayer

const E = preload("res://scripts/dz_royale/dzr_estilo.gd")
const PALCO := "res://scripts/dz_royale/dzr_palco.gd"
const BAU := "res://scripts/dz_royale/dzr_bau.gd"

const PALCO_W := 1040.0              # largura do palco 3D (a altura é a da tela: a luz que sobe some na borda da tela)
const PALCO_REF := 620.0             # altura de tela para a qual as câmeras do dzr_bau.gd foram pensadas
# os tempos do baú (segundos desde o começo): a energia sobe, as travas acendem, treme e abre
const T_ENERGIA := Vector2(0.25, 1.05)
const T_TRAVAS := Vector2(0.95, 1.55)
const T_TREME := Vector2(1.3, 2.05)
const T_ABRE := 2.05
const DUR_ABRE := {"roupas": 0.95, "armas": 1.5, "veiculos": 1.3}
const T_CLARAO := {"roupas": 0.3, "armas": 0.78, "veiculos": 0.5}      # depois de T_ABRE
const ALT_CLARAO := {"roupas": 0.7, "armas": 0.74, "veiculos": 0.42}   # altura (m) de onde o clarão sai no palco
const TAM_PREMIO := {"armas": 0.95, "veiculos": 1.25}                  # tamanho do prêmio no palco (m, dzr_bau.gd)
const ESC_PREMIO := {"armas": 1.75, "veiculos": 1.6}
const CONE_TOPO := 1.12                      # diâmetro do alto do cone do projetor das armas (m, dzr_bau.gd; baú 2D)
const ESPERA_CARTA := 6.0            # a carta do meio vira sozinha depois disso
const CARTA := Vector2(196, 286)
const CARTA_DX := 238.0
const COR_NADA := Color(0.36, 0.36, 0.44)
const HOLO := Color(0.32, 0.9, 1.0)
## ícones de veículo que vêm deitados na imagem (o paraquedas é a cúpula vista na diagonal): [graus para girar no
## sentido do relógio e ficar reto, largura e altura da peça já girada, centro dela em relação ao meio da imagem
## (tudo em proporção da largura da imagem recortada)]. Medido nos ícones de assets/vehicles/skins/icones/.
const GIRO_ICONE := {"paraquedas": [50.2, 1.19, 0.52, Vector2(-0.015, -0.029)]}

var cat := "roupas"
var res: Dictionary = {}
var rapido := false
var pendente := false
var pode_de_novo := true
var ao_fim: Callable = Callable()
var _teste_2d := false               # testes: força o baú desenhado em 2D

var root: Control
var _vs := Vector2(1280, 720)
var _fundo: Control
var _cena: Control                   # baú, revelação e efeitos: congela e some quando o painel entra
var _atras: Control                  # brilhos atrás do prêmio
var _fx: Control                     # clarões e faíscas por cima de tudo da cena
var _topo: Control
var _pular_b: Panel
var _painel: Control
var _palco: Control
var _bau: Node3D
var _b2d: Bau2D
var _premio: TextureRect             # imagem do prêmio na revelação (armas e veículos)
var _premio_glow: TextureRect
var _sombra: TextureRect             # sombra do veículo na plataforma
var _premio_aspecto := 1.0
var _mat_premio: ShaderMaterial
var _cartas: Array = []
var _textos_carta: Array = []
var _l_conta: Label                  # "A carta do meio abre sozinha em 5 s."
var _cresce := 1.0                   # armas: 0 = holograma dentro do feixe do projetor, 1 = tamanho cheio (materializado)
var _perfil_holo: Array = []         # armas: faixas da imagem com desenho [v de baixo, u esquerdo, u direito] (de 0 a 1)
var _conta_ult := -1
var _escolha := -1
var _t_cartas := -1.0                # quando as cartas ficaram prontas para a escolha
var _t_real := -1.0                  # quando a revelação de armas/veículos mostra o prêmio de verdade
var _t_painel := -1.0                # quando o painel entra sozinho
var _fase := ""                      # "seq" (baú e revelação) | "painel"
var _t := 0.0
var _feito := {}
var _ult := {}
var _treme := 0.0
var _fechando := false
var _cam0: Array = []                # câmera fechada [pos, alvo, fov]
var _cam1: Array = []                # câmera aberta
# o resultado (lido de res)
var _s := "nada"                     # item | cartoes | transformado | nada
var _it: Dictionary = {}
var _rar := "comum"
var _cor := Color.WHITE              # cor do resultado
var _img := ""                       # imagem do prêmio (ícone do item ou arte do cartão)
var _img_p := ""                     # a mesma, pequena (face da carta)
var _tex: Texture2D                  # a imagem do prêmio sem a sobra transparente em volta (enche a moldura)
var _tex_p: Texture2D                # a da face da carta
var _nome := ""
var _n := 0                          # cartões
var _alto := false                   # lendário ou mítico

static var _sh_premio: Shader
static var _t_faixa: GradientTexture2D
static var _t_anel: GradientTexture2D
static var _t_faisca: GradientTexture2D

# ---------------------------------------------------------------- começo

func _ready() -> void:
	layer = 22
	if not (cat in E.CATS):
		cat = "roupas"
	_vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	_le_resultado()
	_monta_fundo()
	_cena = _ctrl(root)
	_monta_topo()
	if rapido or pendente:
		_mostra_painel()
		return
	_monta_palco()
	_atras = _ctrl(_cena)
	_fx = _ctrl(_cena)
	_fase = "seq"

func _le_resultado() -> void:
	_s = String(res.get("s", "nada"))
	if not (_s in ["item", "cartoes", "transformado", "nada"]):
		_s = "nada"
	var it = res.get("item", {})
	_it = it if it is Dictionary else {}
	_rar = String(res.get("rar", _it.get("rar", "comum")))
	if not (_rar in E.RARS):
		_rar = "comum"
	_n = maxi(1, int(res.get("n", 1)))
	match _s:
		"item":
			_cor = E.rar_cor(_rar)
			_img = String(_it.get("icone", ""))
			if _img == "" or not ResourceLoader.exists(_img):
				_img = ""
			_img_p = _img
			_nome = String(res.get("nm", _it.get("nome", "")))
			if _nome == "":
				_nome = String(_it.get("nome", ""))
			_alto = _rar in ["lendario", "mitico"]
		"cartoes":
			_cor = E.PRATA
			_img = E.TEX_COMUM
			_img_p = E.TEX_COMUM_P
		"transformado":
			_cor = E.OURO_CLARO
			_img = E.TEX_TRANSF
			_img_p = E.TEX_TRANSF_P
		_:
			_cor = COR_NADA
	_tex = _recorte(E.tex(_img)) if _s == "item" else E.tex(_img)
	_tex_p = _tex if _s == "item" else E.tex(_img_p)
	if cat == "armas" and _s != "nada":
		_perfil_holo = _perfil(_tex)

## a imagem sem a sobra transparente em volta (os ícones têm margens grandes): o prêmio enche a moldura e o pé da
## imagem é o pé do veículo. Uma cópia pequena só desta tela (some junto com ela).
static func _recorte(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null or img.is_empty():
		return tex
	if img.is_compressed() and img.decompress() != OK:
		return tex
	var r := img.get_used_rect()
	if r.size.x < 8 or r.size.y < 8 or (r.size.x >= img.get_width() - 2 and r.size.y >= img.get_height() - 2):
		return tex
	var m := int(maxf(r.size.x, r.size.y) * 0.03)
	r = r.grow(m).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var sub := img.get_region(r)
	sub.generate_mipmaps()
	return ImageTexture.create_from_image(sub)

## as faixas da imagem que têm desenho: [v de baixo, u da esquerda, u da direita] (de 0 a 1), uma a cada 1/n da
## altura. O holograma das armas cabe no feixe pelo desenho (os cantos vazios do retângulo podem passar da borda).
## Vazio se não der para ler a imagem (aí vale o retângulo inteiro).
static func _perfil(tex: Texture2D, n := 20) -> Array:
	var out: Array = []
	if tex == null:
		return out
	var img := tex.get_image()
	if img == null or img.is_empty():
		return out
	if img.is_compressed() and img.decompress() != OK:
		return out
	var W := img.get_width()
	var H := img.get_height()
	if W < 4 or H < 4:
		return out
	var passo := maxi(1, int(W / 160))
	for i in n:
		var ya := int(float(H) * float(i) / float(n))
		var yb := maxi(ya + 1, int(float(H) * float(i + 1) / float(n)))
		var u0 := W
		var u1 := -1
		for y in [ya, int((ya + yb) / 2), yb - 1]:
			var yy := clampi(int(y), 0, H - 1)
			var x := 0
			while x < u0 and img.get_pixel(x, yy).a <= 0.25:
				x += passo
			u0 = mini(u0, x)
			x = W - 1
			while x > u1 and img.get_pixel(x, yy).a <= 0.25:
				x -= passo
			u1 = maxi(u1, x)
		if u1 >= u0 and u0 < W:
			out.append(Vector3(float(yb) / float(H), float(u0) / float(W), float(u1 + 1) / float(W)))
	return out

# ---------------------------------------------------------------- peças

func _ctrl(pai: Control) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(c)
	return c

## brilho redondo somado (luz) com o meio em centro
func _brilho(pai: Control, cor: Color, tam: Vector2, centro: Vector2) -> TextureRect:
	var g := TextureRect.new()
	g.texture = E.tex_brilho()
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.size = tam
	g.pivot_offset = tam * 0.5
	g.position = centro - tam * 0.5
	g.modulate = cor
	g.material = E.mat_soma()
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(g)
	return g

## leque de raios suaves (borda que some dos lados), somados, girando em volta de centro
func _raios(pai: Control, centro: Vector2, n: int, raio: float, cores: Array, alfa: float) -> Control:
	var r := Control.new()
	r.position = centro
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = E.mat_soma()
	pai.add_child(r)
	var tex := _tex_faixa()
	var uv := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	r.draw.connect(func():
		for i in n:
			var a := TAU * i / float(n)
			var w := 0.085 if i % 2 == 0 else 0.05
			var c: Color = cores[i % cores.size()]
			var ci := Color(c.r, c.g, c.b, alfa * (1.0 if i % 2 == 0 else 0.6))
			var co := Color(c.r, c.g, c.b, 0.0)
			var d0 := raio * 0.05
			r.draw_polygon(PackedVector2Array([Vector2(cos(a - w), sin(a - w)) * d0, Vector2(cos(a + w), sin(a + w)) * d0,
				Vector2(cos(a + w), sin(a + w)) * raio, Vector2(cos(a - w), sin(a - w)) * raio]),
				PackedColorArray([ci, ci, co, co]), uv, tex))
	return r

## faíscas (uma vez: estouro; sempre: sobem devagar). Saem de pos (raio rad) com a cor cor
func _faiscas(pai: Control, pos: Vector2, cor: Color, n: int, forca: float, rad := 24.0) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = n
	p.lifetime = 1.15
	p.one_shot = true
	p.explosiveness = 0.9
	p.texture = _tex_faisca()
	p.material = E.mat_soma()
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = rad
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.gravity = Vector2(0, 340)
	p.initial_velocity_min = 200.0 * forca
	p.initial_velocity_max = 560.0 * forca
	p.damping_min = 90.0
	p.damping_max = 200.0
	p.scale_amount_min = 0.18
	p.scale_amount_max = 0.5
	var lc := cor.lerp(Color.WHITE, 0.45)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.6, 1.0])
	g.colors = PackedColorArray([Color.WHITE, lc, Color(cor.r, cor.g, cor.b, 0.8), Color(cor.r, cor.g, cor.b, 0.0)])
	p.color_ramp = g
	pai.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p

## brasas subindo devagar (sem parar) numa faixa de largura w, com cores sorteadas entre c1 e c2
func _brasas(pai: Control, pos: Vector2, w: float, c1: Color, c2: Color, n: int) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = n
	p.lifetime = 2.6
	p.preprocess = 1.2
	p.texture = _tex_faisca()
	p.material = E.mat_soma()
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(w * 0.5, 14)
	p.direction = Vector2(0, -1)
	p.spread = 22.0
	p.gravity = Vector2(0, -26)
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 95.0
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.36
	var gi := Gradient.new()
	gi.set_color(0, c1)
	gi.set_color(1, c2)
	p.color_initial_ramp = gi
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	p.color_ramp = g
	pai.add_child(p)
	return p

## faixa de luz: forte no meio, some dos lados (raios e colunas)
static func _tex_faixa() -> GradientTexture2D:
	if _t_faixa == null:
		var gt := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.3), Color(1, 1, 1, 1), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
		gt.gradient = gr
		gt.width = 64
		gt.height = 4
		_t_faixa = gt
	return _t_faixa

## anel suave (onda do clarão)
static func _tex_anel() -> GradientTexture2D:
	if _t_anel == null:
		var gt := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.6, 0.86, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
		gt.gradient = gr
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 256
		gt.height = 256
		_t_anel = gt
	return _t_anel

## faísca: miolo forte e borda curta
static func _tex_faisca() -> GradientTexture2D:
	if _t_faisca == null:
		var gt := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.16, 0.42, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
		gt.gradient = gr
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_t_faisca = gt
	return _t_faisca

## shader da imagem do prêmio: holograma (ciano, linhas de varredura, piscar e tremor de faixas), materializar de baixo
## para cima (com a borda acesa) e o facho de luz que atravessa na diagonal. holo 0 + faixa fora = a imagem normal.
static func _shader_premio() -> Shader:
	if _sh_premio == null:
		_sh_premio = Shader.new()
		_sh_premio.code = """shader_type canvas_item;
uniform float holo : hint_range(0.0, 1.0) = 0.0;
uniform float corte : hint_range(0.0, 1.0) = 1.0;
uniform float tremor : hint_range(0.0, 1.0) = 0.0;
uniform float faixa = -1.0;
uniform vec4 cor_holo : source_color = vec4(0.32, 0.9, 1.0, 1.0);
uniform vec4 cor_faixa : source_color = vec4(1.0, 0.96, 0.86, 1.0);
varying vec4 vcor;
float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
void vertex() {
	vcor = COLOR;
}
void fragment() {
	vec2 uv = UV;
	float tq = floor(TIME * 12.0);
	float r = h1(floor(UV.y * 28.0) * 1.7 + tq * 3.1);
	uv.x += (r - 0.5) * 0.07 * tremor * step(0.8, r);
	vec4 tx = texture(TEXTURE, uv);
	float y = 1.0 - UV.y;
	float b = corte * 1.12 - 0.06;
	float vis = 1.0 - smoothstep(b - 0.015, b + 0.015, y);
	float linha = (1.0 - smoothstep(0.0, 0.03, abs(y - b))) * step(0.002, corte) * (1.0 - step(0.998, corte));
	float lum = dot(tx.rgb, vec3(0.299, 0.587, 0.114));
	float scan = 0.62 + 0.38 * sin(UV.y * 240.0 - TIME * 16.0);
	float pisca = 0.82 + 0.18 * h1(tq);
	vec3 hc = cor_holo.rgb * (0.8 + 1.1 * lum) * scan * pisca + vec3(0.06, 0.12, 0.14) * lum;
	float ha = tx.a * (0.66 + 0.3 * scan) * pisca;
	vec3 rgb = mix(tx.rgb, hc, holo);
	float a = mix(tx.a, ha, holo) * vis;
	float ta = texture(TEXTURE, UV).a;
	rgb = mix(rgb, cor_holo.rgb * 1.5, linha * ta);
	a = max(a, linha * ta * 0.95);
	float d = (UV.x + y * 0.5) / 1.5;
	float f = 1.0 - smoothstep(0.0, 0.075, abs(d - faixa));
	rgb += cor_faixa.rgb * f * 0.85 * tx.a;
	COLOR = vec4(rgb, a) * vcor;
}
"""
	return _sh_premio

func _mat_imagem() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader_premio()
	# todos os parâmetros com valor desde já (o tween só anima parâmetro que o material já tem)
	m.set_shader_parameter("holo", 0.0)
	m.set_shader_parameter("corte", 1.0)
	m.set_shader_parameter("tremor", 0.0)
	m.set_shader_parameter("faixa", -1.0)
	m.set_shader_parameter("cor_holo", HOLO)
	m.set_shader_parameter("cor_faixa", Color(1.0, 0.96, 0.86))
	return m

func _textura_premio() -> Texture2D:
	return _tex

## [graus, largura, altura, centro] se a imagem do prêmio vem deitada (GIRO_ICONE); [] se fica como está
func _giro() -> Array:
	if cat != "veiculos" or _s != "item":
		return []
	return GIRO_ICONE.get(String(_it.get("kind", "")), [])

## imagem do prêmio (ou o ícone da categoria se o item não tiver imagem) dentro de pos/tam
func _imagem_premio(pai: Control, pos: Vector2, tam: Vector2, tex: Texture2D) -> TextureRect:
	var t: TextureRect
	if tex != null:
		t = TextureRect.new()
		t.texture = tex
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.position = pos
		t.size = tam
		pai.add_child(t)
	else:
		t = DZUI.icon(pai, String(E.CAT_ICONE.get(cat, "box")), pos, minf(tam.x, tam.y) * 0.6, _cor.lerp(Color.WHITE, 0.3))
		t.custom_minimum_size = Vector2.ZERO
		t.position = pos + (tam - t.size) * 0.5
	return t

## acontece uma vez só
func _uma(nome: String) -> bool:
	if _feito.has(nome):
		return false
	_feito[nome] = true
	return true

func _som_resultado() -> void:
	if not _uma("som_resultado"):
		return
	match _s:
		"item":
			E.som(self, "dzr_rar_" + _rar)
		"cartoes", "transformado":
			E.som(self, "dzr_cartoes_ganhos")
		_:
			E.som(self, "dzr_nada")

## rótulo centrado na largura da tela (texto traduzido sozinho, ou já pronto com traduz = false)
func _txt(pai: Control, texto: String, y: float, fs: int, cor: Color, titulo: bool, traduz := true, w := 980.0) -> Label:
	var l := DZUI.label(pai, "", Vector2.ZERO, fs, cor, titulo, not titulo)
	if not traduz:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var lw := minf(_vs.x - 80.0, w)
	l.position = Vector2((_vs.x - lw) * 0.5, y)
	l.size = Vector2(lw, fs * 1.4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.text = texto
	DZUI.cabe(l, lw, 0.6)
	return l

func _contorno(l: Label, cor: Color, tam: int) -> void:
	l.add_theme_color_override("font_outline_color", cor)
	l.add_theme_constant_override("outline_size", tam)

# ---------------------------------------------------------------- fundo e topo

func _monta_fundo() -> void:
	_fundo = _ctrl(root)
	E.fundo(_fundo, _vs)
	var cc: Color = E.CAT_COR.get(cat, E.VIOLETA)
	_brilho(_fundo, Color(cc.r, cc.g, cc.b, 0.2), Vector2(1180, 820), _vs * 0.5 + Vector2(0, 20))
	# vinheta: escurece as bordas
	var v := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gr.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.6)])
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	v.texture = gt
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode = TextureRect.STRETCH_SCALE
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fundo.add_child(v)
	_fundo.modulate.a = 0.0
	_fundo.create_tween().tween_property(_fundo, "modulate:a", 1.0, 0.2)

func _monta_topo() -> void:
	_topo = _ctrl(root)
	# identidade: losango dourado + DZ ROYALE + a categoria
	var lo := Control.new()
	lo.position = Vector2(30, 29)
	lo.size = Vector2(14, 14)
	lo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_topo.add_child(lo)
	lo.draw.connect(func():
		lo.draw_colored_polygon(PackedVector2Array([Vector2(7, 0), Vector2(14, 7), Vector2(7, 14), Vector2(0, 7)]), E.OURO_CLARO))
	var l1 := DZUI.label(_topo, "", Vector2(52, 18), 24, E.OURO_CLARO, true)
	l1.text = "DZ ROYALE"
	var x2 := 52.0 + DZUI.largura(l1) + 14.0
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.22)
	sep.position = Vector2(x2, 25)
	sep.size = Vector2(2, 22)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_topo.add_child(sep)
	var cc: Color = E.CAT_COR.get(cat, E.VIOLETA)
	var l2 := DZUI.label(_topo, "", Vector2(x2 + 14.0, 18), 24, cc.lerp(Color.WHITE, 0.25), true)
	l2.text = String(E.CAT_NOME.get(cat, ""))
	if not (rapido or pendente):
		_pular_b = E.botao(_topo, Vector2(_vs.x - 178.0, 22), Vector2(152, 48), "PULAR", "escuro", _pular, "toque", "next")
		_pular_b.modulate.a = 0.0
		var tw := _pular_b.create_tween()
		tw.tween_property(_pular_b, "modulate:a", 1.0, 0.25).set_delay(0.35)

# ---------------------------------------------------------------- palco 3D (ou o baú 2D)

func _monta_palco() -> void:
	if not _teste_2d and ResourceLoader.exists(BAU) and ResourceLoader.exists(PALCO):
		var SB = load(BAU)
		var SPc = load(PALCO)
		if SB is GDScript and (SB as GDScript).can_instantiate() and SPc is GDScript and (SPc as GDScript).can_instantiate() \
				and _tem_metodo(SB, "novo"):
			_palco = SPc.new()
			_cena.add_child(_palco)
			_palco.position = Vector2(roundf((_vs.x - PALCO_W) * 0.5), 0.0)
			_palco.call("montar", Vector2(PALCO_W, _vs.y))
			var b = SB.novo(cat)
			var raiz = _palco.get("raiz")
			if b is Node3D and raiz is Node3D:
				_bau = b
				(raiz as Node3D).add_child(_bau)
				_bau.set("cor_raridade", HOLO if cat == "armas" and _s != "nada" else _cor_bau())
				_cameras()
				_camera(0.0)
				_palco.modulate = Color(0, 0, 0, 0)
				var tw := _palco.create_tween()
				tw.tween_property(_palco, "modulate", Color.WHITE, 0.35)
				_bau.scale = Vector3.ONE * 0.86
				_bau.create_tween().tween_property(_bau, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				return
			if b is Node:
				(b as Node).free()
			_palco.queue_free()
			_palco = null
	# sem o palco 3D: o baú desenhado
	_b2d = Bau2D.new()
	_b2d.cat = cat
	_b2d.cor = E.CAT_COR.get(cat, E.VIOLETA)
	_b2d.cor_raridade = _cor_bau()
	_b2d.tx_faixa = _tex_faixa()
	_b2d.position = Vector2(_vs.x * 0.5, _vs.y * 0.5 + 70.0)
	_b2d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cena.add_child(_b2d)
	_b2d.modulate.a = 0.0
	_b2d.scale = Vector2.ONE * 0.86
	var tw2 := _b2d.create_tween().set_parallel(true)
	tw2.tween_property(_b2d, "modulate:a", 1.0, 0.3)
	tw2.tween_property(_b2d, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

static func _tem_metodo(S: Script, m: String) -> bool:
	for d in S.get_script_method_list():
		if String(d.get("name", "")) == m:
			return true
	return false

## cor da luz de dentro do baú: a do resultado (no "nada", um cinza fraco: chiado em vez de clarão)
func _cor_bau() -> Color:
	return Color(0.22, 0.22, 0.27) if _s == "nada" else _cor

## câmeras fechada e aberta (as do dzr_bau.gd, com o campo de visão acertado para a altura do palco)
func _cameras() -> void:
	var cf := {"pos": Vector3(0.8, 1.2, 2.6), "alvo": Vector3(0, 0.45, 0), "fov": 30.0}
	var ca := cf
	if _bau.has_method("camera_fechado"):
		var d = _bau.call("camera_fechado")
		if d is Dictionary and d.has("pos"):
			cf = d
	if _bau.has_method("camera_aberto"):
		var d2 = _bau.call("camera_aberto")
		if d2 is Dictionary and d2.has("pos"):
			ca = d2
	var k := _vs.y / PALCO_REF
	var f0 := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(cf.fov)) * 0.5) * k))
	var f1 := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(ca.fov)) * 0.5) * k * 1.08))
	var p1: Vector3 = ca.pos
	var a1: Vector3 = ca.alvo
	if cat == "roupas":
		# as cartas saem da boca: não precisa olhar para o prêmio subindo
		p1 = (cf.pos as Vector3).lerp(ca.pos, 0.45)
		a1 = (cf.alvo as Vector3).lerp(ca.alvo, 0.35)
		f1 = lerpf(f0, f1, 0.5)
	_cam0 = [cf.pos, cf.alvo, f0]
	_cam1 = [p1, a1, f1]

func _camera(k: float) -> void:
	if not is_instance_valid(_palco) or _cam0.is_empty():
		return
	var p: Vector3 = (_cam0[0] as Vector3).lerp(_cam1[0], k)
	var a: Vector3 = (_cam0[1] as Vector3).lerp(_cam1[1], k)
	_palco.call("enquadrar", p, a, lerpf(float(_cam0[2]), float(_cam1[2]), k))

## muda uma propriedade do baú (3D ou 2D) só quando muda de verdade
func _st(p: String, v: float) -> void:
	if is_equal_approx(float(_ult.get(p, -1.0)), v):
		return
	_ult[p] = v
	if is_instance_valid(_bau):
		_bau.set(p, v)
	elif is_instance_valid(_b2d):
		_b2d.set(p, v)

## ponto do palco 3D (do mundo dele) na tela
func _tela3d(p: Vector3) -> Vector2:
	if is_instance_valid(_palco):
		return _palco.position + _palco.call("ponto_tela", p)
	if is_instance_valid(_b2d):
		return _b2d.position + _b2d.boca()
	return _vs * 0.5

## onde o prêmio fica na revelação (o marcador do baú na tela)
func _ponto_premio() -> Vector2:
	if is_instance_valid(_bau) and _bau.has_method("marcador"):
		var m = _bau.call("marcador")
		if m is Node3D:
			return _tela3d((m as Node3D).global_position)
	if is_instance_valid(_b2d):
		return _b2d.position + _b2d.premio()
	return _vs * 0.5

## 0 a 1: o marcador do baú crescendo (o prêmio aparece junto)
func _escala_marcador() -> float:
	if is_instance_valid(_bau) and _bau.has_method("marcador"):
		var m = _bau.call("marcador")
		if m is Node3D:
			return clampf((m as Node3D).scale.x, 0.0, 1.0) if (m as Node3D).visible else 0.0
	if is_instance_valid(_b2d):
		return smoothstep(0.35, 0.8, float(_b2d.abrir))
	return 1.0

## pontos de tela por metro no marcador (o tamanho do prêmio acompanha a câmera)
func _px_metro() -> float:
	if is_instance_valid(_bau) and is_instance_valid(_palco) and _bau.has_method("marcador"):
		var m = _bau.call("marcador")
		var cam = _palco.call("camera")
		if m is Node3D and cam is Camera3D:
			var p: Vector3 = (m as Node3D).global_position
			var dx: Vector3 = (cam as Camera3D).global_transform.basis.x * 0.5
			return (_tela3d(p + dx) - _tela3d(p - dx)).length()
	return 300.0

# ---------------------------------------------------------------- a sequência

func _process(dt: float) -> void:
	if _fase != "seq":
		return
	_t += minf(dt, 0.1)
	_anim_bau()
	if cat == "roupas":
		_anim_cartas()
	else:
		_anim_premio()
	if _treme > 0.05:
		_cena.position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _treme
		_treme = move_toward(_treme, 0.0, dt * 28.0)
	elif _cena.position != Vector2.ZERO:
		_cena.position = Vector2.ZERO
	if _t_painel > 0.0 and _t >= _t_painel:
		_mostra_painel()

## o baú: energia -> travas -> treme -> abre (com a câmera indo da fechada para a aberta) -> clarão
func _anim_bau() -> void:
	var t := _t
	var da := float(DUR_ABRE[cat])
	var u := clampf((t - T_ABRE) / da, 0.0, 1.0)
	_st("energia", smoothstep(T_ENERGIA.x, T_ENERGIA.y, t))
	_st("travas", smoothstep(T_TRAVAS.x, T_TRAVAS.y, t))
	_st("vibrar", smoothstep(T_TREME.x, T_TREME.y, t) * (1.0 - smoothstep(T_ABRE, T_ABRE + 0.2, t)))
	_st("abrir", u)
	if u > 0.0 and (u < 1.0 or _uma("cam_fim")):
		_camera(smoothstep(0.0, 1.0, u))
	if t >= T_ENERGIA.x and _uma("s_energia"):
		E.som(self, "dzr_bau_energia")
	if cat == "veiculos" and t >= T_TRAVAS.x and _uma("s_travas"):
		E.som(self, "dzr_capsula_travas")
	if t >= T_TREME.x and _uma("s_treme"):
		E.som(self, "dzr_bau_treme")
	if t >= T_ABRE and _uma("s_abre"):
		if cat == "armas":
			E.som(self, "dzr_nucleo_gira")
		elif cat == "veiculos":
			E.som(self, "dzr_capsula_abre")
	if t >= T_ABRE + float(T_CLARAO[cat]) and _uma("clarao"):
		var p := _tela3d(Vector3(0.0, float(ALT_CLARAO[cat]), 0.0))
		if _s == "nada":
			_chiado(p)
		else:
			_clarao(p, _cor, 1.0)
			_treme = 6.0
		if is_instance_valid(_palco):
			_palco.call("luz_raridade", _cor_bau(), 0.15 if _s == "nada" else 1.0)
	if cat == "roupas" and t >= T_ABRE + 0.55 and _uma("cartas"):
		_cartas_entram()
	elif cat == "armas" and u >= 0.6 and _uma("premio"):
		_premio_entra()
	elif cat == "veiculos" and u >= 0.22 and _uma("premio"):
		_premio_entra()

## clarão da abertura na cor do resultado: luz grande, miolo branco, onda, raios, faíscas e um clarão na tela
func _clarao(p: Vector2, cor: Color, forca: float) -> void:
	var lc := cor.lerp(Color.WHITE, 0.3)
	var g := _brilho(_fx, Color(lc.r, lc.g, lc.b, 0.6), Vector2(760, 760) * forca, p)
	g.scale = Vector2.ONE * 0.2
	var tw := g.create_tween().set_parallel(true)
	tw.tween_property(g, "scale", Vector2.ONE * 1.2, 0.75).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(g, "modulate:a", 0.0, 0.85).set_delay(0.12)
	tw.chain().tween_callback(g.queue_free)
	var w := _brilho(_fx, Color(1, 1, 1, 0.6), Vector2(250, 250) * forca, p)
	w.scale = Vector2.ONE * 0.4
	var tw2 := w.create_tween().set_parallel(true)
	tw2.tween_property(w, "scale", Vector2.ONE * 1.5, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw2.tween_property(w, "modulate:a", 0.0, 0.4)
	tw2.chain().tween_callback(w.queue_free)
	var a := TextureRect.new()
	a.texture = _tex_anel()
	a.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	a.size = Vector2(700, 700) * forca
	a.pivot_offset = a.size * 0.5
	a.position = p - a.size * 0.5
	a.modulate = Color(lc.r, lc.g, lc.b, 0.6)
	a.material = E.mat_soma()
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.scale = Vector2.ONE * 0.08
	_fx.add_child(a)
	var tw3 := a.create_tween().set_parallel(true)
	tw3.tween_property(a, "scale", Vector2.ONE * 1.15, 0.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw3.tween_property(a, "modulate:a", 0.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw3.chain().tween_callback(a.queue_free)
	var r := _raios(_fx, p, 14, 640.0 * forca, [lc], 0.36)
	r.scale = Vector2.ONE * 0.3
	r.modulate.a = 0.0
	var tw4 := r.create_tween().set_parallel(true)
	tw4.tween_property(r, "modulate:a", 1.0, 0.12)
	tw4.tween_property(r, "scale", Vector2.ONE * 1.1, 1.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw4.tween_property(r, "rotation", 0.45, 1.5)
	tw4.tween_property(r, "modulate:a", 0.0, 1.0).set_delay(0.45)
	tw4.chain().tween_callback(r.queue_free)
	_faiscas(_fx, p, cor, 40, forca)
	var f := ColorRect.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.color = Color(cor.r, cor.g, cor.b, 0.12)
	f.material = E.mat_soma()
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(f)
	var tw5 := f.create_tween()
	tw5.tween_property(f, "color:a", 0.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw5.tween_callback(f.queue_free)

## "nada": um chiado fraco (sem clarão): luz cinza curta e umas faíscas caindo
func _chiado(p: Vector2) -> void:
	var g := _brilho(_fx, Color(0.6, 0.6, 0.7, 0.32), Vector2(260, 260), p)
	g.scale = Vector2.ONE * 0.5
	var tw := g.create_tween().set_parallel(true)
	tw.tween_property(g, "scale", Vector2.ONE, 0.25)
	tw.tween_property(g, "modulate:a", 0.0, 0.5).set_delay(0.1)
	tw.chain().tween_callback(g.queue_free)
	var f := _faiscas(_fx, p, Color(0.55, 0.55, 0.62), 10, 0.35, 16.0)
	f.gravity = Vector2(0, 420)

# ---------------------------------------------------------------- ROUPAS: as três cartas

func _cartas_entram() -> void:
	var boca := _tela3d(Vector3(0.0, 0.74, 0.0))
	var cy := _vs.y * 0.5 + 8.0
	for i in 3:
		var c := _carta(i)
		var alvo := Vector2(_vs.x * 0.5 + (i - 1) * CARTA_DX, cy) - CARTA * 0.5
		var ini := boca - CARTA * 0.5
		var meio := (ini + alvo) * 0.5 + Vector2(0, -170)
		c.position = ini
		c.scale = Vector2.ONE * 0.15
		c.rotation = deg_to_rad([-24.0, 6.0, 26.0][i])
		c.modulate.a = 0.0
		var d := 0.09 * i
		var tw := c.create_tween().set_parallel(true)
		tw.tween_property(c, "modulate:a", 1.0, 0.12).set_delay(d)
		tw.tween_method(func(k: float): c.position = ini.lerp(meio, k).lerp(meio.lerp(alvo, k), k), 0.0, 1.0, 0.55) \
			.set_delay(d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "scale", Vector2.ONE, 0.55).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "rotation", 0.0, 0.6).set_delay(d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_t_cartas = _t + 0.8
	# o baú sai de cena (as cartas ficam sozinhas no fundo)
	var b: Control = _palco if is_instance_valid(_palco) else _b2d
	if is_instance_valid(b):
		var tw2 := b.create_tween()
		tw2.tween_property(b, "modulate", Color(0, 0, 0, 0), 0.5).set_delay(0.35)
		tw2.tween_callback(b.queue_free)
	# textos
	var l1 := _txt(_atras, "Escolha uma carta", cy - CARTA.y * 0.5 - 76.0, 34, Color.WHITE, true)
	_contorno(l1, Color(0.05, 0.02, 0.1, 0.9), 8)
	var l2 := _txt(_atras, "O prêmio já foi sorteado. A carta apenas o revela.", cy + CARTA.y * 0.5 + 28.0, 17, E.CINZA, false)
	_l_conta = _txt(_atras, "", cy + CARTA.y * 0.5 + 56.0, 17, E.PRATA, false, false)
	for l in [l1, l2, _l_conta]:
		l.modulate.a = 0.0
		var tw3: Tween = (l as Control).create_tween()
		tw3.tween_property(l, "modulate:a", 1.0, 0.3).set_delay(0.55)
	_textos_carta = [l1, l2, _l_conta]

## uma carta virada para baixo: brilho violeta aatras_p, o verso desenhado e a face (escondida até virar)
func _carta(i: int) -> Control:
	var c := Control.new()
	c.size = CARTA
	c.pivot_offset = CARTA * 0.5
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(c)
	var corpo := Control.new()
	corpo.name = "Corpo"
	corpo.size = CARTA
	corpo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(corpo)
	var gl := _brilho(corpo, Color(E.VIOLETA.r, E.VIOLETA.g, E.VIOLETA.b, 0.32), CARTA * 1.9, CARTA * 0.5)
	gl.name = "Brilho"
	var verso := _verso(corpo)
	verso.name = "Verso"
	var face := _face(corpo)
	face.name = "Face"
	face.visible = false
	DZUI.hit(c, func(): _escolher(i), "")
	_cartas.append(c)
	return c

## verso da carta, todo em código: grafite, borda violeta, moldura e pontinhos dourados, losango e o monograma "DZ"
func _verso(pai: Control) -> Control:
	var d := Control.new()
	d.size = CARTA
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(d)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("16131f")
	sb.border_color = E.VIOLETA
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(E.VIOLETA.r, E.VIOLETA.g, E.VIOLETA.b, 0.4)
	sb.shadow_size = 12
	sb.anti_aliasing = true
	var sb2 := StyleBoxFlat.new()
	sb2.draw_center = false
	sb2.border_color = Color(E.OURO.r, E.OURO.g, E.OURO.b, 0.6)
	sb2.set_border_width_all(1)
	sb2.set_corner_radius_all(9)
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0.55, 0.12, 0.85, 0.55))
	gr.set_color(1, Color(0.55, 0.12, 0.85, 0.0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	var brilho_lin := GradientTexture2D.new()
	var gr2 := Gradient.new()
	gr2.set_color(0, Color(1, 1, 1, 0.09))
	gr2.set_color(1, Color(1, 1, 1, 0.0))
	brilho_lin.gradient = gr2
	brilho_lin.fill_from = Vector2(0, 0)
	brilho_lin.fill_to = Vector2(0.7, 0.7)
	brilho_lin.width = 32
	brilho_lin.height = 32
	d.draw.connect(func():
		var W := d.size.x
		var H := d.size.y
		d.draw_style_box(sb, Rect2(Vector2.ZERO, d.size))
		d.draw_texture_rect(gt, Rect2(Vector2(-W * 0.2, H * 0.5 - W * 0.7), Vector2(W * 1.4, W * 1.4)), false)
		# pontinhos em losango (trama fina)
		var cp := Color(E.OURO.r, E.OURO.g, E.OURO.b, 0.16)
		var y := 22.0
		var lin := 0
		while y < H - 18.0:
			var x := 22.0 + (8.0 if lin % 2 == 1 else 0.0)
			while x < W - 18.0:
				d.draw_colored_polygon(PackedVector2Array([Vector2(x, y - 2), Vector2(x + 2, y), Vector2(x, y + 2), Vector2(x - 2, y)]), cp)
				x += 16.0
			y += 14.0
			lin += 1
		d.draw_style_box(sb2, Rect2(Vector2(10, 10), d.size - Vector2(20, 20)))
		# losango e monograma
		var c := d.size * 0.5
		var r := 58.0
		var dia := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		d.draw_colored_polygon(dia, Color(0.05, 0.03, 0.08, 0.85))
		dia.append(dia[0])
		d.draw_polyline(dia, Color(E.OURO_CLARO.r, E.OURO_CLARO.g, E.OURO_CLARO.b, 0.95), 2.0, true)
		var r2 := r + 9.0
		d.draw_polyline(PackedVector2Array([c + Vector2(0, -r2), c + Vector2(r2, 0), c + Vector2(0, r2), c + Vector2(-r2, 0), c + Vector2(0, -r2)]),
			Color(E.VIOLETA.r, E.VIOLETA.g, E.VIOLETA.b, 0.7), 1.0, true)
		var f: Font = Game.font_title
		var fs := 50
		var sz := f.get_string_size("DZ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var base := Vector2(c.x - sz.x * 0.5, c.y + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5)
		d.draw_string_outline(f, base, "DZ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.12, 0.05, 0.0, 0.9))
		d.draw_string(f, base, "DZ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, E.OURO_CLARO)
		# pontas: quatro losangos pequenos
		for q in [Vector2(24, 24), Vector2(W - 24, 24), Vector2(24, H - 24), Vector2(W - 24, H - 24)]:
			d.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -5), q + Vector2(5, 0), q + Vector2(0, 5), q + Vector2(-5, 0)]),
				Color(E.OURO_CLARO.r, E.OURO_CLARO.g, E.OURO_CLARO.b, 0.85))
		d.draw_texture_rect(brilho_lin, Rect2(Vector2(4, 4), d.size - Vector2(8, 8)), false))
	return d

## face da carta: o prêmio (item com a moldura da raridade; arte do cartão; ou vazia no "nada")
func _face(pai: Control) -> Control:
	var p := Panel.new()
	p.size = CARTA
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.062, 0.085, 0.98)
	var bc := _cor if _s != "nada" else Color(1, 1, 1, 0.22)
	sb.border_color = Color(bc.r, bc.g, bc.b, 0.95 if _s != "nada" else bc.a)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	if _s != "nada":
		sb.shadow_color = Color(_cor.r, _cor.g, _cor.b, 0.55)
		sb.shadow_size = 18
	p.add_theme_stylebox_override("panel", sb)
	pai.add_child(p)
	if _s != "nada":
		var g := TextureRect.new()
		var gt := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.set_color(0, Color(_cor.r, _cor.g, _cor.b, 0.5))
		gr.set_color(1, Color(_cor.r, _cor.g, _cor.b, 0.0))
		gt.gradient = gr
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.62)
		gt.fill_to = Vector2(0.5, 0.0)
		gt.width = 64
		gt.height = 64
		g.texture = gt
		g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		g.position = Vector2(3, 3)
		g.size = CARTA - Vector2(6, 6)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(g)
	match _s:
		"item":
			_imagem_premio(p, Vector2(18, 30), Vector2(CARTA.x - 36, CARTA.x - 44), _tex_p)
			var et := E.etiqueta_rar(p, _rar, Vector2.ZERO, 15)
			et.position = Vector2((CARTA.x - et.size.x) * 0.5, CARTA.y - et.size.y - 24.0)
		"cartoes", "transformado":
			_imagem_premio(p, Vector2(16, 54), Vector2(CARTA.x - 32, 112), _tex_p)
			var l := E.rotulo_pronto(p, "+%d" % _n, Vector2.ZERO, 50, Color.WHITE if _s == "cartoes" else E.OURO_CLARO, true)
			l.size = Vector2(CARTA.x, 66)
			l.position = Vector2(0, CARTA.y - 104)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_contorno(l, Color(0.04, 0.02, 0.08, 0.95), 8)
		_:
			var ic := DZUI.icon(p, "box", Vector2((CARTA.x - 84) * 0.5, (CARTA.y - 84) * 0.5 - 6), 84, Color(1, 1, 1, 0.16))
			ic.name = "Vazio"
	return p

## o jogador tocou numa carta (ou passou o tempo): ela vai para o meio e vira; as outras somem sem mostrar nada
func _escolher(i: int) -> void:
	if _escolha >= 0 or _fase != "seq" or _t_cartas < 0.0 or i < 0 or i >= _cartas.size():
		return
	_escolha = i
	for j in _cartas.size():
		var o: Control = _cartas[j]
		if j == i or not is_instance_valid(o):
			continue
		var tw := o.create_tween().set_parallel(true)
		tw.tween_property(o, "modulate", Color(0, 0, 0, 0), 0.3)
		tw.tween_property(o, "position:y", o.position.y + 40.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(o, "scale", Vector2.ONE * 0.86, 0.3)
		tw.chain().tween_callback(o.hide)
	for l in _textos_carta:
		if is_instance_valid(l):
			(l as Control).create_tween().tween_property(l, "modulate:a", 0.0, 0.2)
	var c: Control = _cartas[i]
	var meio := Vector2(_vs.x * 0.5, _vs.y * 0.5 + 8.0) - CARTA * 0.5
	var corpo := c.get_node("Corpo") as Control
	corpo.position = Vector2.ZERO
	E.som(self, "dzr_carta_vira")
	var tm := c.create_tween()
	tm.tween_property(c, "position", meio, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var tf := c.create_tween()
	tf.tween_property(c, "scale", Vector2(0.0, 1.16), 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tf.tween_callback(func():
		(corpo.get_node("Verso") as Control).visible = false
		(corpo.get_node("Face") as Control).visible = true
		var gl := corpo.get_node("Brilho") as Control
		gl.modulate = Color(_cor.r, _cor.g, _cor.b, 0.45 if _s != "nada" else 0.1))
	tf.tween_property(c, "scale", Vector2(1.16, 1.16), 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tf.tween_callback(_carta_revelada)

func _carta_revelada() -> void:
	if _fase != "seq":
		return
	_som_resultado()
	var p := Vector2(_vs.x * 0.5, _vs.y * 0.5 + 8.0)
	if _s == "nada":
		_chiado(p)
	else:
		var g := _brilho(_atras, Color(_cor.r, _cor.g, _cor.b, 0.55), Vector2(560, 560), p)
		g.scale = Vector2.ONE * 0.3
		g.create_tween().tween_property(g, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var r := _raios(_atras, p, 16, 520.0, [_cor.lerp(Color.WHITE, 0.3)], 0.3 if not _alto else 0.45)
		r.scale = Vector2.ONE * 0.4
		var tw := r.create_tween().set_parallel(true)
		tw.tween_property(r, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(r, "rotation", 0.7, 2.2)
		_faiscas(_fx, p, _cor, 28 if not _alto else 40, 0.8, 40.0)
	_t_painel = _t + 1.45

func _anim_cartas() -> void:
	if _t_cartas < 0.0:
		return
	if _escolha < 0:
		if _t >= _t_cartas:
			# esperando: as cartas boiam e o brilho pulsa
			for i in _cartas.size():
				var c: Control = _cartas[i]
				if not is_instance_valid(c):
					continue
				var corpo := c.get_node("Corpo") as Control
				corpo.position.y = sin(_t * 2.3 + i * 1.9) * 5.0
				var gl := corpo.get_node("Brilho") as Control
				gl.modulate.a = 0.22 + 0.16 * (0.5 + 0.5 * sin(_t * 3.1 + i * 1.3))
			var resta := ceili(_t_cartas + ESPERA_CARTA - _t)
			if resta > 0 and resta != _conta_ult and is_instance_valid(_l_conta):
				_conta_ult = resta
				_l_conta.text = Game.t("A carta do meio abre sozinha em %d s.") % resta
		if _t >= _t_cartas + ESPERA_CARTA:
			_escolher(1)

# ---------------------------------------------------------------- ARMAS e VEÍCULOS: o prêmio no palco

func _premio_entra() -> void:
	_mat_premio = _mat_imagem()
	_premio = TextureRect.new()
	_premio.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_premio.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_premio.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_premio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := _textura_premio()
	if tex == null and _s == "item":
		tex = load("res://assets/icons/%s.svg" % String(E.CAT_ICONE.get(cat, "box"))) as Texture2D
	_premio.texture = tex
	_premio.visible = _s != "nada" and tex != null
	_premio_aspecto = float(tex.get_width()) / maxf(1.0, float(tex.get_height())) if tex else 1.0
	_premio.material = _mat_premio
	var gc := HOLO if cat == "armas" else _cor
	_premio_glow = _brilho(_atras, Color(gc.r, gc.g, gc.b, 0.0), Vector2(520, 520), _vs * 0.5)
	if cat == "veiculos":
		# sombra de contato na plataforma (o veículo assenta, não flutua)
		_sombra = TextureRect.new()
		_sombra.texture = E.tex_brilho()
		_sombra.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_sombra.stretch_mode = TextureRect.STRETCH_SCALE
		_sombra.modulate = Color(0, 0, 0, 0.0)
		_sombra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_atras.add_child(_sombra)
		if is_instance_valid(_bau):
			_bau.set("girar", 0.9)
	_atras.add_child(_premio)
	if cat == "armas":
		_cresce = 0.0
		_mat_premio.set_shader_parameter("holo", 1.0)
		_mat_premio.set_shader_parameter("corte", 0.0)
		_mat_premio.set_shader_parameter("tremor", 1.0)
		E.som(self, "dzr_holograma")
		if _s == "nada":
			# o projetor tenta e falha: a luz pisca, o cone apaga e não aparece nada
			var tg := _premio_glow.create_tween()
			for a in [0.3, 0.05, 0.24, 0.03, 0.14, 0.0]:
				tg.tween_property(_premio_glow, "modulate:a", a, 0.09)
			if is_instance_valid(_bau) and "falha" in _bau:
				var tf := _bau.create_tween()
				for f in [[0.7, 0.08], [0.1, 0.08], [0.85, 0.09], [0.35, 0.08], [1.0, 0.4]]:
					tf.tween_property(_bau, "falha", float(f[0]), float(f[1]))
		else:
			var tw := _premio.create_tween().set_parallel(true)
			tw.tween_property(_mat_premio, "shader_parameter/corte", 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(_mat_premio, "shader_parameter/tremor", 0.2, 0.9)
			tw.tween_property(_premio_glow, "modulate:a", 0.42, 0.5)
		_t_real = _t + 1.3
		_t_painel = _t + 2.75
	else:
		E.som(self, "dzr_plataforma")
		_premio.modulate.a = 0.0
		var tw2 := _premio.create_tween().set_parallel(true)
		# o veículo só aparece depois do clarão (não fica uma silhueta branca)
		tw2.tween_property(_premio, "modulate:a", 1.0 if _s != "nada" else 0.0, 0.35).set_delay(0.6)
		tw2.tween_property(_premio_glow, "modulate:a", 0.3 if _s != "nada" else 0.08, 0.6)
		tw2.tween_property(_sombra, "modulate:a", 0.55 if _s != "nada" else 0.0, 0.4)
		_t_real = _t + 1.0
		_t_painel = _t + 2.65
	_anim_premio()

## o prêmio acompanha o marcador do baú; na hora certa vira "de verdade" (armas) ou recebe o facho de luz (veículos)
func _anim_premio() -> void:
	if not is_instance_valid(_premio):
		return
	# depois de aberto a câmera ainda anda um pouco em volta (o palco não fica parado)
	var t_fim := T_ABRE + float(DUR_ABRE[cat])
	if _t > t_fim:
		_camera_orbita(smoothstep(0.0, 2.6, _t - t_fim))
	var k := _escala_marcador()
	var w := clampf(_px_metro() * float(TAM_PREMIO.get(cat, 1.0)) * float(ESC_PREMIO.get(cat, 1.4)), 220.0,
		480.0 if cat == "armas" else 420.0)
	# o tamanho da imagem por unidade da largura pedida (a altura segue a proporção da imagem)
	var f := Vector2(1.0, 1.0 / maxf(_premio_aspecto, 0.2))
	var giro := _giro()
	if not giro.is_empty():
		# deitado na imagem: a largura pedida é a da peça já girada
		f /= float(giro[1])
	elif _s != "item":
		f *= 0.8
	elif f.y > 0.8:
		f = Vector2(0.8 * _premio_aspecto, 0.8)
	if cat == "armas" and f.y > 0.58:
		f *= 0.58 / f.y           # arma alta (pistola): no tamanho cheio não desce por cima da tampa do estojo
	var p := _ponto_premio()
	if cat == "armas" and _cresce < 1.0:
		# o holograma fica inteiro dentro do feixe (no alto do cone, onde ele é mais largo); ao materializar, cresce até
		# o tamanho cheio e desce para o marcador
		var hf := _holo_no_feixe(f, k, w)
		if hf.is_empty():
			w = lerpf(minf(w, _px_metro() * CONE_TOPO * 0.88), w, _cresce)
		else:
			w = lerpf(float(hf[1]), w, _cresce)
			p = (hf[0] as Vector2).lerp(p, _cresce)
	var tam := f * w
	_premio.size = tam
	if not giro.is_empty():
		# o paraquedas aberto e reto, flutuando um pouco acima da plataforma e balançando de leve
		var alto := tam.x * float(giro[2])
		var cen := p + Vector2(0.0, -(alto * 0.5 + w * 0.3 + 30.0) + sin(_t * 1.8) * 5.0)
		_premio.pivot_offset = tam * 0.5
		_premio.rotation = deg_to_rad(float(giro[0]) + sin(_t * 1.3) * 2.0)
		_premio.position = cen - (giro[3] as Vector2) * tam.x - tam * 0.5
		if is_instance_valid(_sombra):
			_sombra.size = Vector2(w * 0.55, w * 0.09)
			_sombra.pivot_offset = _sombra.size * 0.5
			_sombra.position = p - _sombra.size * 0.5
			_sombra.scale = Vector2.ONE * maxf(k, 0.001)
			_sombra.self_modulate.a = 0.5
	elif cat == "veiculos":
		# assentado na plataforma: o pé da imagem (recortada) no marcador
		_premio.pivot_offset = Vector2(tam.x * 0.5, tam.y * 0.97)
		_premio.position = p - _premio.pivot_offset
		if is_instance_valid(_sombra):
			_sombra.size = Vector2(tam.x * 0.92, tam.x * 0.2)
			_sombra.pivot_offset = _sombra.size * 0.5
			_sombra.position = p - _sombra.size * 0.5 + Vector2(0, -tam.x * 0.02)
			_sombra.scale = Vector2.ONE * maxf(k, 0.001)
	else:
		_premio.pivot_offset = tam * 0.5
		_premio.position = p - tam * 0.5
	_premio.scale = Vector2.ONE * maxf(k, 0.001)
	if is_instance_valid(_premio_glow):
		var gs := maxf(tam.x, tam.y) * 1.7
		_premio_glow.size = Vector2(gs, gs)
		_premio_glow.pivot_offset = _premio_glow.size * 0.5
		var gcen := _premio.position + tam * 0.5
		_premio_glow.position = gcen - _premio_glow.size * 0.5
		_premio_glow.scale = Vector2.ONE * maxf(k, 0.001)
	if _t_real > 0.0 and _t >= _t_real and _uma("real"):
		_premio_revela()

## armas: [centro na tela, largura pedida] do holograma inteiro dentro do feixe do projetor: o alto da imagem logo
## abaixo da linha do topo do cone e os cantos de baixo dentro das bordas dele, com folga (f = tamanho da imagem por
## unidade de largura, k = escala, w_max = a largura cheia). Vazio sem o cone 3D (baú 2D ou cone apagado).
func _holo_no_feixe(f: Vector2, k: float, w_max: float) -> Array:
	if not is_instance_valid(_bau) or not _bau.has_method("feixe") or not is_instance_valid(_palco):
		return []
	var fe: Array = _bau.call("feixe")
	var cam = _palco.call("camera")
	if fe.size() < 4 or not (cam is Camera3D):
		return []
	var dx: Vector3 = (cam as Camera3D).global_transform.basis.x
	dx.y = 0.0
	if dx.length() < 0.01:
		return []
	dx = dx.normalized()
	var v: Vector3 = fe[0]
	var t: Vector3 = fe[1]
	var e0 := _tela3d(v - dx * float(fe[2]))    # borda esquerda do cone na tela: embaixo e no topo
	var e1 := _tela3d(t - dx * float(fe[3]))
	var d0 := _tela3d(v + dx * float(fe[2]))    # borda direita
	var d1 := _tela3d(t + dx * float(fe[3]))
	if e0.y - e1.y < 4.0 or d0.y - d1.y < 4.0:
		return []
	# quanto cada borda anda em x por pixel descendo (a esquerda vai para a direita, a direita para a esquerda)
	var se := (e0.x - e1.x) / (e0.y - e1.y)
	var sd := (d0.x - d1.x) / (d0.y - d1.y)
	var yt := (e1.y + d1.y) * 0.5 + (e0.y - e1.y) * 0.05
	var xe := e1.x + se * (yt - e1.y)
	var xd := d1.x + sd * (yt - d1.y)
	var meia := (xd - xe) * 0.5                 # meia largura do feixe na linha do alto da imagem
	if meia <= 1.0:
		return []
	# a imagem (W = k*w*f.x, H = k*w*f.y) com o alto em yt e o meio no meio do feixe: o ponto (u, v) da imagem fica em
	# x = meio(yt) + (se + sd)/4*H + (u - 0.5)*W, y = yt + v*H. Cada faixa com desenho fica entre as bordas do feixe
	# na altura do pé dela (o feixe afina para baixo), com folga.
	var folga := 0.92
	var kk := maxf(k, 0.001)
	var w := minf(w_max, _px_metro() * CONE_TOPO * 0.88)
	var faixas: Array = _perfil_holo if not _perfil_holo.is_empty() else [Vector3(1.0, 0.0, 1.0)]
	for fx in faixas:
		var fv := fx as Vector3
		var ae := (0.5 - fv.y) * f.x + (se * fv.x - (se + sd) * 0.25) * f.y
		var ad := (fv.z - 0.5) * f.x + ((se + sd) * 0.25 - sd * fv.x) * f.y
		if ae > 0.0001:
			w = minf(w, folga * meia / (kk * ae))
		if ad > 0.0001:
			w = minf(w, folga * meia / (kk * ad))
	w = maxf(w, 40.0)
	var hy := kk * w * f.y * 0.5
	return [Vector2((xe + xd) * 0.5 + (se + sd) * 0.5 * hy, yt + hy), w]

## a câmera aberta girando um pouco em volta do alvo (k de 0 a 1)
func _camera_orbita(k: float) -> void:
	if not is_instance_valid(_palco) or _cam1.is_empty():
		return
	var alvo: Vector3 = _cam1[1]
	var pos: Vector3 = alvo + ((_cam1[0] as Vector3) - alvo).rotated(Vector3.UP, deg_to_rad(-8.0) * k)
	_palco.call("enquadrar", pos, alvo, float(_cam1[2]))

func _premio_revela() -> void:
	var c := _premio.position + _premio.size * 0.5
	_som_resultado()
	if _s == "nada":
		_chiado(c)
		return
	if cat == "armas":
		var tw := _premio.create_tween().set_parallel(true)
		tw.tween_property(_mat_premio, "shader_parameter/holo", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		# primeiro vira "de verdade" dentro do feixe; depois cresce até o tamanho cheio, sem passar dele
		tw.tween_property(self, "_cresce", 1.0, 0.45).set_delay(0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_mat_premio, "shader_parameter/tremor", 0.0, 0.2)
		tw.tween_property(_premio_glow, "modulate", Color(_cor.r, _cor.g, _cor.b, 0.5), 0.35)
		var w := _brilho(_fx, Color(1, 1, 1, 0.75), Vector2(1, 1) * _premio.size.x * 1.1, c)
		w.scale = Vector2(0.6, 0.35)
		var tw2 := w.create_tween().set_parallel(true)
		tw2.tween_property(w, "scale", Vector2(1.3, 0.7), 0.3)
		tw2.tween_property(w, "modulate:a", 0.0, 0.4)
		tw2.chain().tween_callback(w.queue_free)
		_faiscas(_fx, c, _cor, 34 if not _alto else 46, 0.85, _premio.size.x * 0.25)
		if is_instance_valid(_palco):
			_palco.call("luz_raridade", _cor, 1.2)
		if is_instance_valid(_bau):
			_bau.create_tween().tween_property(_bau, "cor_raridade", _cor, 0.35)
	else:
		# facho de luz passando no prêmio e na cena inteira (cinema)
		_mat_premio.set_shader_parameter("cor_faixa", _cor.lerp(Color.WHITE, 0.6))
		var tw3 := _premio.create_tween()
		tw3.tween_property(_mat_premio, "shader_parameter/faixa", 1.25, 0.8).from(-0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_facho_cena(_cor.lerp(Color.WHITE, 0.55))
		_faiscas(_fx, c, _cor, 26 if not _alto else 40, 0.7, _premio.size.x * 0.3)
	if _alto:
		# lendário e mítico: raios girando atrás e brasas subindo
		var r := _raios(_atras, c, 14, 560.0, [_cor.lerp(Color.WHITE, 0.25), E.OURO_CLARO], 0.38)
		_atras.move_child(r, 0)
		r.scale = Vector2.ONE * 0.3
		r.modulate.a = 0.0
		var tw4 := r.create_tween().set_parallel(true)
		tw4.tween_property(r, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw4.tween_property(r, "modulate:a", 1.0, 0.3)
		tw4.tween_property(r, "rotation", 0.8, 2.5)
		_brasas(_fx, c + Vector2(0, _premio.size.y * 0.45), _premio.size.x, E.OURO_CLARO,
			E.VERMELHO if _rar == "mitico" else E.OURO, 24)

## faixa de luz alta e inclinada atravessando a tela (o "facho de cinema" dos veículos)
func _facho_cena(cor: Color) -> void:
	var f := TextureRect.new()
	f.texture = _tex_faixa()
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.stretch_mode = TextureRect.STRETCH_SCALE
	f.size = Vector2(340, _vs.y * 1.7)
	f.pivot_offset = f.size * 0.5
	f.rotation = deg_to_rad(16.0)
	f.modulate = Color(cor.r, cor.g, cor.b, 0.3)
	f.material = E.mat_soma()
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.position = Vector2(-460.0, -_vs.y * 0.35)
	_fx.add_child(f)
	var tw := f.create_tween()
	tw.tween_property(f, "position:x", _vs.x + 160.0, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(f.queue_free)

# ---------------------------------------------------------------- PULAR e o painel do resultado

func _pular() -> void:
	if _fase == "painel" or _fechando:
		return
	_mostra_painel()

func _mostra_painel() -> void:
	if _fase == "painel" or _fechando:
		return
	var tinha_cena := _fase == "seq"
	_fase = "painel"
	if is_instance_valid(_pular_b):
		_pular_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var b := _pular_b
		var tp := b.create_tween()
		tp.tween_property(b, "modulate:a", 0.0, 0.15)
		tp.tween_callback(b.queue_free)
		_pular_b = null
	# a cena (palco 3D, baú, cartas, holograma) para onde está e some depressa: o 3D não fica vivo atrás do painel
	if is_instance_valid(_cena):
		var c := _cena
		c.process_mode = Node.PROCESS_MODE_DISABLED
		var tc := root.create_tween()
		tc.tween_property(c, "modulate", Color(0, 0, 0, 0), 0.14)
		tc.tween_callback(c.queue_free)
	_cena = null
	_som_resultado()
	_painel = _ctrl(root)
	_monta_painel()
	if tinha_cena:
		# o painel (com as animações dele paradas no começo) só entra quando a cena já quase sumiu: nunca as duas
		# imagens juntas na tela
		var pn := _painel
		pn.process_mode = Node.PROCESS_MODE_DISABLED
		var ta := root.create_tween()
		ta.tween_interval(0.12)
		ta.tween_callback(func():
			if is_instance_valid(pn):
				pn.process_mode = Node.PROCESS_MODE_INHERIT)

## tamanho da moldura do prêmio
func _tam_quadro() -> Vector2:
	match _s:
		"item":
			if not _giro().is_empty():
				return Vector2(440, 250)
			match cat:
				"armas":
					return Vector2(580, 250)
				"veiculos":
					return Vector2(360, 290)
			return Vector2(290, 290)
		"cartoes", "transformado":
			return Vector2(430, 270)
	return Vector2(260, 260)

func _monta_painel() -> void:
	var cx := _vs.x * 0.5
	var ft := _tam_quadro()
	var nada := _s == "nada"
	# "nada": a moldura e o texto ficam no meio do espaço entre o título e os botões
	var fy := (313.0 if _s in ["cartoes", "transformado"] else 280.0) if not nada else (305.0 if pendente else 342.0)
	var fc := Vector2(cx, fy)
	var cc: Color = E.CAT_COR.get(cat, E.VIOLETA)
	var anim: Array = []           # [nó, atraso] que entram subindo
	# título
	var tit := "RESULTADO DA ÚLTIMA ABERTURA" if pendente else ("VOCÊ GANHOU!" if not nada else "Não foi dessa vez.")
	if tit != "":
		var lt := _txt(_painel, tit, 42.0 if not pendente else 50.0, 46 if not pendente else 34, Color.WHITE if not pendente else E.OURO_CLARO, true)
		_contorno(lt, Color(0.06, 0.02, 0.12, 0.95), 10)
		anim.append([lt, 0.0])
	# luz atrás da moldura (lendário e mítico: raios girando e brasas)
	var atras_p := _ctrl(_painel)
	var gc := _cor if not nada else cc
	var g := _brilho(atras_p, Color(gc.r, gc.g, gc.b, 0.42 if not nada else 0.16), Vector2(1, 1) * maxf(ft.x, ft.y) * 2.2, fc)
	g.scale = Vector2.ONE * 0.5
	g.create_tween().tween_property(g, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _alto:
		var r := _raios(atras_p, fc, 18, 620.0, [_cor.lerp(Color.WHITE, 0.2), E.OURO_CLARO] if _rar == "mitico" else [E.OURO_CLARO, _cor], 0.34)
		r.scale = Vector2.ONE * 0.3
		r.create_tween().tween_property(r, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		var tr := r.create_tween().set_loops()
		tr.tween_property(r, "rotation", TAU, 40.0).as_relative()
		var tg := g.create_tween().set_loops()
		tg.tween_property(g, "modulate:a", 0.6, 1.1).set_trans(Tween.TRANS_SINE).set_delay(0.4)
		tg.tween_property(g, "modulate:a", 0.38, 1.1).set_trans(Tween.TRANS_SINE)
	elif _s == "transformado":
		var r2 := _raios(atras_p, fc, 14, 520.0, [E.OURO_CLARO], 0.2)
		var tr2 := r2.create_tween().set_loops()
		tr2.tween_property(r2, "rotation", TAU, 50.0).as_relative()
	# moldura
	var q := _quadro(_painel, fc - ft * 0.5, ft)
	q.pivot_offset = ft * 0.5
	q.scale = Vector2.ONE * 0.72
	q.modulate.a = 0.0
	var tq := q.create_tween().set_parallel(true)
	tq.tween_property(q, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tq.tween_property(q, "modulate:a", 1.0, 0.16)
	if _alto:
		# brasas douradas (vermelhas e douradas no mítico) subindo pela frente da moldura
		var br := _brasas(_painel, Vector2(cx, fy + ft.y * 0.5 + 6.0), ft.x + 170.0, E.OURO_CLARO,
			E.VERMELHO if _rar == "mitico" else E.OURO, 40)
		br.lifetime = 3.0
		br.initial_velocity_min = 40.0
		br.initial_velocity_max = 120.0
		br.scale_amount_min = 0.16
		br.scale_amount_max = 0.42
	# textos embaixo
	var y := fy + ft.y * 0.5 + (16.0 if not nada else 18.0)
	match _s:
		"item":
			var et := E.etiqueta_rar(_painel, _rar, Vector2.ZERO, 16)
			et.position = Vector2(cx - et.size.x * 0.5, y)
			anim.append([et, 0.06])
			y += et.size.y + 6.0
			var ln := _txt(_painel, Game.t(_nome), y, 40, Color.WHITE, true, false)
			_contorno(ln, Color(0, 0, 0, 0.75), 6)
			anim.append([ln, 0.1])
			y += 60.0
			var lt2 := _linha_tipo(y)
			if lt2:
				anim.append([lt2, 0.14])
				y += 32.0
			anim.append([_linha_inventario(y), 0.18])
		"cartoes", "transformado":
			var txt := ""
			if _s == "cartoes":
				txt = Game.t("+%d CARTÕES DZ COMUNS") % _n if _n != 1 else Game.t("+1 CARTÃO DZ COMUM")
			else:
				txt = Game.t("+%d CARTÕES DZ TRANSFORMADOS") % _n if _n != 1 else Game.t("+1 CARTÃO DZ TRANSFORMADO")
			var lc := _txt(_painel, txt, y + 4.0, 38, E.PRATA if _s == "cartoes" else E.OURO_CLARO, true, false)
			_contorno(lc, Color(0, 0, 0, 0.75), 6)
			anim.append([lc, 0.08])
			y += 62.0
			anim.append([_linha_inventario(y), 0.14])
		_:
			if pendente:
				var l1 := _txt(_painel, "Não foi dessa vez.", y, 40, E.TXT, true)
				_contorno(l1, Color(0, 0, 0, 0.7), 6)
				anim.append([l1, 0.06])
				y += 56.0 + 12.0
			var l2 := _txt(_painel, "Esta abertura não deu prêmio.", y, 19, E.CINZA, false)
			anim.append([l2, 0.12])
	for a in anim:
		var n: Control = a[0]
		var y0 := n.position.y
		n.position.y = y0 + 12.0
		n.modulate.a = 0.0
		var tw := n.create_tween().set_parallel(true)
		tw.tween_property(n, "modulate:a", 1.0, 0.2).set_delay(float(a[1]))
		tw.tween_property(n, "position:y", y0, 0.26).set_delay(float(a[1])).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# botões (entram por último: um toque da revelação não aperta sem querer)
	var bt := _ctrl(_painel)
	var by := _vs.y - 96.0
	if pode_de_novo:
		var w1 := 230.0
		var w2 := 320.0
		var x0 := cx - (w1 + 28.0 + w2) * 0.5
		E.botao(bt, Vector2(x0, by), Vector2(w1, 62), "OK", "roxo", func(): _fim("ok"), "confirmar")
		_botao_de_novo(bt, Vector2(x0 + w1 + 28.0, by), Vector2(w2, 62))
	else:
		E.botao(bt, Vector2(cx - 140.0, by), Vector2(280, 62), "OK", "roxo", func(): _fim("ok"), "confirmar")
	bt.visible = false
	bt.modulate.a = 0.0
	var tb := bt.create_tween()
	tb.tween_interval(0.24)
	tb.tween_callback(bt.show)
	tb.tween_property(bt, "modulate:a", 1.0, 0.18)
	_painel.modulate.a = 0.0
	_painel.create_tween().tween_property(_painel, "modulate:a", 1.0, 0.14)

## moldura do prêmio: fundo escuro, borda e brilho na cor do resultado, cantoneiras douradas e a imagem
func _quadro(pai: Control, pos: Vector2, tam: Vector2) -> Panel:
	var nada := _s == "nada"
	var c := _cor
	var cb: Color = E.CAT_COR.get(cat, E.VIOLETA)
	var p := Panel.new()
	p.position = pos
	p.size = tam
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.058, 0.08, 0.97)
	sb.border_color = Color(c.r, c.g, c.b, 0.95) if not nada else Color(cb.r, cb.g, cb.b, 0.5)
	sb.set_border_width_all(2)
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(16)
	sb.shadow_color = Color(c.r, c.g, c.b, 0.5) if not nada else Color(cb.r, cb.g, cb.b, 0.22)
	sb.shadow_size = 22 if not nada else 16
	p.add_theme_stylebox_override("panel", sb)
	pai.add_child(p)
	# brilho da cor vindo de baixo
	var g := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	var gc := c if not nada else cb
	gr.set_color(0, Color(gc.r, gc.g, gc.b, 0.45 if not nada else 0.2))
	gr.set_color(1, Color(gc.r, gc.g, gc.b, 0.0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 1.0)
	gt.fill_to = Vector2(0.5, 0.1)
	gt.width = 64
	gt.height = 64
	g.texture = gt
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.position = Vector2(2, 2)
	g.size = tam - Vector2(4, 6)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(g)
	# cantoneiras douradas
	var cn := Control.new()
	cn.size = tam
	cn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(cn)
	var cc := Color(E.OURO_CLARO.r, E.OURO_CLARO.g, E.OURO_CLARO.b, 0.9 if not nada else 0.4)
	cn.draw.connect(func():
		var m := 9.0
		var L := 24.0
		var W := cn.size.x
		var H := cn.size.y
		for q in [[Vector2(m, m), Vector2(1, 1)], [Vector2(W - m, m), Vector2(-1, 1)], [Vector2(m, H - m - 2), Vector2(1, -1)],
				[Vector2(W - m, H - m - 2), Vector2(-1, -1)]]:
			var o: Vector2 = q[0]
			var s: Vector2 = q[1]
			cn.draw_polyline(PackedVector2Array([o + Vector2(0, L * s.y), o, o + Vector2(L * s.x, 0)]), cc, 2.0, true))
	# a imagem
	match _s:
		"item":
			var pad := 20.0
			var area := tam - Vector2(pad, pad) * 2.0
			var giro := _giro()
			if giro.is_empty() or _tex == null:
				var im := _imagem_premio(p, Vector2(pad, pad), area, _tex)
				_brilho_imagem(im, 0.28)
			else:
				# deitado na imagem: gira em volta do meio e cabe na moldura já girado
				var lw := minf(area.x / float(giro[1]), area.y / float(giro[2]))
				var asp := float(_tex.get_width()) / maxf(1.0, float(_tex.get_height()))
				var ts := Vector2(lw, lw / maxf(asp, 0.2))
				var cen := tam * 0.5 - (giro[3] as Vector2) * lw
				var im3 := _imagem_premio(p, cen - ts * 0.5, ts, _tex)
				im3.pivot_offset = ts * 0.5
				im3.rotation = deg_to_rad(float(giro[0]))
				_brilho_imagem(im3, 0.28)
		"cartoes", "transformado":
			var im2 := _imagem_premio(p, Vector2(16, 14), tam - Vector2(32, 28), _tex)
			_brilho_imagem(im2, 0.3)
		_:
			_vaga_vazia(p, tam, cb)
	return p

## "nada": a vaga do prêmio vazia (anel tracejado girando devagar na cor do baú, com o ícone da categoria apagado)
func _vaga_vazia(p: Control, tam: Vector2, cb: Color) -> void:
	var cen := tam * 0.5
	var r := minf(tam.x, tam.y) * 0.31
	_brilho(p, Color(cb.r, cb.g, cb.b, 0.2), Vector2(r, r) * 3.0, cen)
	var d := Control.new()
	d.size = tam
	d.pivot_offset = cen
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(d)
	d.draw.connect(func():
		var n := 30
		for i in n:
			var a0 := TAU * i / float(n)
			d.draw_arc(cen, r, a0, a0 + TAU / float(n) * 0.55, 6, Color(cb.r, cb.g, cb.b, 0.8), 3.0, true)
		d.draw_arc(cen, r - 13.0, 0.0, TAU, 72, Color(cb.r, cb.g, cb.b, 0.2), 1.5, true))
	var tr := d.create_tween().set_loops()
	tr.tween_property(d, "rotation", TAU, 24.0).as_relative()
	var isz := roundf(r * 0.95)
	var ico := "target" if cat == "armas" else String(E.CAT_ICONE.get(cat, "box"))
	DZUI.icon(p, ico, cen - Vector2(isz, isz) * 0.5, isz, Color(cb.r, cb.g, cb.b, 0.42))

## "ABRIR DE NOVO" com o custo dentro do botão (do mesmo jeito que esta abertura foi paga: cartão ou dinheiro)
func _botao_de_novo(pai: Control, pos: Vector2, tam: Vector2) -> Panel:
	var v := int(res.get("v", 0))
	if v <= 0:
		return E.botao(pai, pos, tam, "ABRIR DE NOVO", "ouro", func(): _fim("de_novo"), "toque", "replay")
	var b := E.botao(pai, pos, tam, "ABRIR DE NOVO", "ouro", func(): _fim("de_novo"), "toque")
	var l := b.get_node_or_null("L") as Label
	if l == null:
		return b
	var cartao := String(res.get("pg", "cartao")) == "cartao"
	var g := Control.new()
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(g)
	var sep := ColorRect.new()
	sep.color = Color(E.OURO_CLARO.r, E.OURO_CLARO.g, E.OURO_CLARO.b, 0.35)   # o botão "ouro" agora é escuro: separador claro
	sep.size = Vector2(2, roundf(tam.y * 0.44))
	sep.position = Vector2(0, roundf((tam.y - sep.size.y) * 0.5))
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(sep)
	var x := 14.0
	if cartao:
		# aro escuro atrás do cartão: sem ele a arte vira uma mancha no botão dourado
		var aro := DZUI.panel(g, Vector2(x, roundf((tam.y - 32.0) * 0.5)), Vector2(46, 32), Color(0.05, 0.03, 0.09, 0.95), 5,
			Color(E.OURO_CLARO.r, E.OURO_CLARO.g, E.OURO_CLARO.b, 0.55))
		aro.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := TextureRect.new()
		t.texture = E.tex(E.TEX_TRANSF_P)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.size = Vector2(40, 27)
		t.position = Vector2(x + 3.0, roundf((tam.y - 27.0) * 0.5))
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(t)
		x += 54.0
	var lc := DZUI.label(g, "", Vector2(x, 0), int(tam.y * 0.36), E.OURO_CLARO, true)   # preço legível no fundo escuro
	lc.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	lc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lc.text = str(v) if cartao else E.din(v)
	var lcw := DZUI.largura(lc)
	lc.size = Vector2(lcw + 4.0, tam.y)
	var cw := x + lcw
	g.size = Vector2(cw, tam.y)
	# o texto encolhe se precisar; o par [texto | custo] fica no meio do botão
	var livre := tam.x - 32.0 - cw - 14.0
	DZUI.cabe(l, livre, 0.6)
	var lw := minf(DZUI.largura(l), livre)
	var x0 := roundf((tam.x - lw - 14.0 - cw) * 0.5)
	l.position = Vector2(x0, 0)
	l.size = Vector2(lw + 4.0, tam.y)
	g.position = Vector2(x0 + lw + 14.0, 0)
	return b

## facho de luz passando na imagem (uma vez quando entra; lendário e mítico de novo de tempos em tempos)
func _brilho_imagem(im: TextureRect, atraso: float) -> void:
	if not (im.texture is Texture2D) or String(im.texture.resource_path).ends_with(".svg"):
		return
	var m := _mat_imagem()
	m.set_shader_parameter("cor_faixa", _cor.lerp(Color.WHITE, 0.65))
	im.material = m
	var tw := im.create_tween()
	tw.tween_property(m, "shader_parameter/faixa", 1.25, 0.75).from(-0.25).set_delay(atraso).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _alto or _s == "transformado":
		var tl := im.create_tween().set_loops()
		tl.tween_interval(2.4)
		tl.tween_property(m, "shader_parameter/faixa", 1.25, 0.8).from(-0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## "CAMISETA  ·  [relógio] 7 DIAS" centrado (o tipo e a duração do prêmio)
func _linha_tipo(y: float) -> Control:
	var grupo := String(_it.get("grupo", ""))
	var dias := int(res.get("dias", 0))
	if grupo == "" and dias <= 0:
		return null
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.add_child(box)
	var x := 0.0
	if grupo != "":
		var lg := E.rotulo_pronto(box, Game.t(grupo), Vector2(x, 0), 19, E.CINZA, false)
		x += DZUI.largura(lg)
		if dias > 0:
			var dot := E.rotulo_pronto(box, "·", Vector2(x + 10.0, 0), 19, Color(1, 1, 1, 0.35), false)
			x += 10.0 + DZUI.largura(dot) + 10.0
	if dias > 0:
		DZUI.icon(box, "clock", Vector2(x, 2), 20, E.OURO_CLARO)
		x += 26.0
		var ld := E.rotulo_pronto(box, E.dias(dias), Vector2(x, 0), 19, E.OURO_CLARO, false)
		x += DZUI.largura(ld)
	box.size = Vector2(x, 26)
	box.position = Vector2(roundf((_vs.x - x) * 0.5), y)
	return box

## "[ok] Já está no seu inventário." centrado
func _linha_inventario(y: float) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.add_child(box)
	DZUI.icon(box, "check", Vector2(0, 1), 18, Color("3fd47e"))
	var l := E.rotulo_pronto(box, Game.t("Já está no seu inventário."), Vector2(26, 0), 17, Color(0.8, 0.82, 0.88), false)
	var w := 26.0 + DZUI.largura(l)
	box.size = Vector2(w, 24)
	box.position = Vector2(roundf((_vs.x - w) * 0.5), y)
	return box

# ---------------------------------------------------------------- fim

## chama ao_fim uma vez só e some (apaga em 0,2 s)
func _fim(acao: String) -> void:
	if _fechando:
		return
	_fechando = true
	if ao_fim.is_valid():
		ao_fim.call(acao)
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(root):
		return
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)

func _unhandled_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k and k.pressed and not k.echo and (k.keycode == KEY_ESCAPE or k.keycode == KEY_BACK):
		get_viewport().set_input_as_handled()
		if _fase == "painel":
			_fim("ok")
		else:
			_pular()

# ---------------------------------------------------------------- baú 2D (sem o palco 3D)

## baú desenhado, com as mesmas propriedades do dzr_bau.gd (energia, travas, vibrar, abrir, cor_raridade). Origem no
## meio da frente do corpo; roupas = baú violeta; armas = estojo azul com anéis de energia girando em cima; veículos =
## cápsula laranja com a plataforma subindo.
class Bau2D extends Control:
	var cat := "roupas"
	var cor := Color(0.76, 0.17, 1.0)
	var cor_raridade := Color.WHITE
	var energia := 0.0
	var travas := 0.0
	var vibrar := 0.0
	var abrir := 0.0
	var tx_faixa: Texture2D
	var _t := 0.0

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	## de onde a luz e o clarão saem (a boca do baú), em coordenadas locais
	func boca() -> Vector2:
		return Vector2(0.0, -70.0)

	## onde o prêmio aparece (sobe com a abertura)
	func premio() -> Vector2:
		if cat == "veiculos":
			return Vector2(0.0, lerpf(66.0, -10.0, smoothstep(0.3, 0.9, abrir)))   # no centro da plataforma
		return Vector2(0.0, -150.0 - 60.0 * smoothstep(0.4, 1.0, abrir))

	func _draw() -> void:
		var j := Vector2(sin(_t * 61.0) * 3.0, sin(_t * 47.0) * 2.0) * vibrar * vibrar
		var ce := cor.lerp(Color.WHITE, 0.2)
		var lc := cor.lerp(cor_raridade, smoothstep(0.4, 0.9, abrir))
		var ouro := Color("d4a62e")
		var uv := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		# chão: sombra e anel de luz
		draw_set_transform(Vector2(0, 104), 0.0, Vector2(1.0, 0.26))
		for i in 6:
			draw_circle(Vector2.ZERO, 250.0 - i * 34.0, Color(0, 0, 0, 0.1))
		for i in 3:
			draw_arc(Vector2.ZERO, 236.0, 0.0, TAU, 72, Color(ce.r, ce.g, ce.b, (0.12 + 0.3 * energia) / (i + 1.0)), 4.0 + i * 8.0, true)
		draw_set_transform(j, 0.0, Vector2.ONE)
		# luz de dentro (atrás da tampa)
		var la := smoothstep(0.1, 0.6, abrir)
		if la > 0.01:
			var c0 := Color(lc.r, lc.g, lc.b, 0.8 * la)
			var c1 := Color(lc.r, lc.g, lc.b, 0.0)
			draw_polygon(PackedVector2Array([Vector2(-130, -60), Vector2(130, -60), Vector2(200, -560), Vector2(-200, -560)]),
				PackedColorArray([c0, c0, c1, c1]), uv, tx_faixa)
		var w := 300.0
		var top := -56.0
		var bot := 100.0
		if cat == "veiculos":
			# cápsula: base octogonal e a cúpula que se divide ao abrir
			var bw := 170.0
			draw_colored_polygon(PackedVector2Array([Vector2(-bw, 70), Vector2(bw, 70), Vector2(bw + 20, 100), Vector2(-bw - 20, 100)]), Color("15151c"))
			draw_line(Vector2(-bw - 20, 100), Vector2(bw + 20, 100), ouro, 4.0, true)
			var k := 0.0
			while k < 1.0:
				var x0 := lerpf(-bw, bw, k)
				draw_colored_polygon(PackedVector2Array([Vector2(x0, 76), Vector2(x0 + 12, 76), Vector2(x0 + 4, 94), Vector2(x0 - 8, 94)]),
					Color(1.0, 0.6, 0.1, 0.5))
				k += 0.08
			var ab := smoothstep(0.0, 0.6, abrir)
			var pl := lerpf(66.0, -10.0, smoothstep(0.3, 0.9, abrir))
			draw_set_transform(j + Vector2(0, pl), 0.0, Vector2(1.0, 0.3))
			draw_circle(Vector2.ZERO, 120.0, Color("1d1d26"))
			draw_arc(Vector2.ZERO, 120.0, 0.0, TAU, 64, Color(lc.r, lc.g, lc.b, 0.4 + 0.6 * energia), 6.0, true)
			draw_set_transform(j, 0.0, Vector2.ONE)
			for s in [-1.0, 1.0]:
				var dx: float = s * ab * 150.0
				var half := PackedVector2Array()
				for i in 13:
					var a := PI + i * PI / 24.0
					if s > 0.0:
						a = 1.5 * PI + i * PI / 24.0
					half.append(Vector2(cos(a) * 150.0 + dx, sin(a) * 140.0 + 70.0))
				half.append(Vector2(dx, 70.0))
				draw_colored_polygon(half, Color("14141b"))
				var arco := half.slice(0, 13)
				draw_polyline(arco, ouro, 3.0, true)
				draw_line(Vector2(dx, -70.0), Vector2(dx, 70.0), Color(ce.r, ce.g, ce.b, 0.3 + 0.7 * energia), 3.0, true)
			for i in 3:
				var on := smoothstep(i / 3.0, (i + 1) / 3.0, travas)
				var p := Vector2(0, -30 + i * 36)
				draw_circle(p, 10.0, Color(0.06, 0.06, 0.08))
				draw_circle(p, 6.0, Color("ff334f").lerp(ce, on))
			return
		# corpo (roupas: baú; armas: estojo mais baixo)
		if cat == "armas":
			top = -10.0
		draw_polygon(PackedVector2Array([Vector2(-w * 0.5, top), Vector2(w * 0.5, top), Vector2(w * 0.5, bot), Vector2(-w * 0.5, bot)]),
			PackedColorArray([Color("23222e"), Color("23222e"), Color("101018"), Color("101018")]))
		draw_line(Vector2(-w * 0.5, top + 4), Vector2(w * 0.5, top + 4), ouro, 4.0, true)
		draw_line(Vector2(-w * 0.5, bot - 2), Vector2(w * 0.5, bot - 2), ouro, 4.0, true)
		var ne := Color(ce.r, ce.g, ce.b, 0.2 + 0.8 * energia)
		draw_polyline(PackedVector2Array([Vector2(-w * 0.5 + 16, top + 16), Vector2(w * 0.5 - 16, top + 16), Vector2(w * 0.5 - 16, bot - 14),
			Vector2(-w * 0.5 + 16, bot - 14), Vector2(-w * 0.5 + 16, top + 16)]), ne, 2.0, true)
		for i in 3:
			var on2 := smoothstep(i / 3.0, (i + 1) / 3.0, travas)
			var pt := Vector2(-80 + i * 80, (top + bot) * 0.5 + 4.0)
			var tc := Color("ff334f").lerp(ce, on2)
			draw_circle(pt, 22.0, Color(tc.r, tc.g, tc.b, 0.12 + 0.2 * on2))
			draw_circle(pt, 13.0, Color(0.06, 0.06, 0.08))
			draw_circle(pt, 8.0, tc)
		# tampa: gira para trás (fica mais fina e sobe)
		var ab2 := smoothstep(0.0, 0.5, abrir)
		var lh := lerpf(44.0 if cat == "roupas" else 22.0, 8.0, ab2)
		var ly := top - lh - 34.0 * ab2
		draw_polygon(PackedVector2Array([Vector2(-w * 0.5 - 6, ly + lh), Vector2(w * 0.5 + 6, ly + lh), Vector2(w * 0.5 - 8, ly), Vector2(-w * 0.5 + 8, ly)]),
			PackedColorArray([Color("1a1a24"), Color("1a1a24"), Color("2c2a3a"), Color("2c2a3a")]))
		draw_line(Vector2(-w * 0.5 - 6, ly + lh), Vector2(w * 0.5 + 6, ly + lh), ouro, 3.0, true)
		draw_line(Vector2(-w * 0.5 + 8, ly), Vector2(w * 0.5 - 8, ly), Color(ce.r, ce.g, ce.b, 0.3 + 0.7 * energia), 2.0, true)
		if cat == "armas":
			# anéis de energia girando em cima quando abre
			var sobe := smoothstep(0.2, 0.7, abrir)
			if sobe > 0.01:
				var cc := Vector2(0, lerpf(-20.0, -120.0, sobe))
				draw_circle(cc, 16.0 * sobe, Color(0.85, 0.97, 1.0, 0.95))
				for i in 3:
					var ang := _t * (2.0 + i * 1.3) * (1.0 if i % 2 == 0 else -1.0)
					draw_set_transform(j + cc, ang, Vector2(1.0, 0.36))
					draw_arc(Vector2.ZERO, (44.0 + i * 16.0) * sobe, 0.0, TAU * 0.8, 48, Color(lc.r, lc.g, lc.b, 0.9), 3.0, true)
				draw_set_transform(j, 0.0, Vector2.ONE)
