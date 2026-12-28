## DZ ROYALE — ANIMAÇÃO DA TRANSFORMAÇÃO: 5 CARTÕES DZ COMUNS viram 1 CARTÃO DZ TRANSFORMADO (tela cheia, por cima
## de tudo). Só mostra: o resultado já foi gravado antes (dzr.gd); aqui nada mexe no perfil nem grava.
##  1. A tela escurece (roxo bem escuro) e os 5 cartões comuns sobem de baixo até um arco em volta do centro e ficam
##     flutuando de leve.
##  2. Fios de energia violeta ligam cada cartão ao centro (luz somada, pulsando, com tremor elétrico) e o núcleo de
##     energia nasce no meio.
##  3. Os cartões giram em volta do centro (anel deitado: o da frente passa por cima do núcleo, o de trás por baixo),
##     cada vez mais rápido, encolhendo e chegando perto, com rastro de luz; faíscas são puxadas para o núcleo.
##  4. Fusão: clarão branco-violeta, tremida curta, onda de choque e faíscas violeta e douradas.
##  5. O cartão transformado nasce do centro (cresce passando um pouco do tamanho e volta, saindo "em brasa"), com
##     halo e raios de luz girando devagar atrás.
##  6. A coroa e as asas da arte acendem: brilho somado só no dourado da arte (shader pequeno) mais brilhos redondos
##     pulsando por cima; estrelinhas piscam no ouro, um reflexo passa pelo cartão de tempos em tempos e sobem faíscas
##     douradas.
##  7. Título, "xN" (qtd > 1, contando até N), "Usou N Cartões DZ Comuns" e CONTINUAR.
## PULAR (canto de cima, durante a sequência) vai direto para o fim (já parado, só o brilho em laço); rapido = true
## começa no fim (aparece em 0,3 s). Com qtd > 1 a animação continua com 5 cartões (é simbólica).
## Tudo é função do tempo (_t): o PULAR só adianta o relógio e marca os eventos (sons, estouros) como feitos.
## Uso:
##   var fx = load("res://scripts/dz_royale/dzr_fx_transformar.gd").new()
##   fx.qtd = 3            # cartões transformados recebidos (>= 1)
##   fx.usados = 15        # cartões comuns gastos
##   fx.rapido = false     # true = direto no fim
##   fx.ao_fim = func(): ...   # uma vez, no CONTINUAR; depois a tela some sozinha (0,2 s) e se apaga
##   host.add_child(fx)
extends CanvasLayer

const E = preload("res://scripts/dz_royale/dzr_estilo.gd")

var qtd := 1
var usados := 5
var rapido := false
var ao_fim: Callable = Callable()

# tempos da sequência (s)
const T_ENTRA := 0.12        # os cartões começam a subir (um depois do outro)
const T_LIGA := 1.2          # fios de energia
const T_GIRA := 2.0          # começam a girar
const T_FUSAO := 3.4         # clarão
const T_NASCE := 3.46        # o cartão transformado aparece
const T_COROA := 3.95        # coroa e asas acendem
const T_TEXTO := 4.2         # título, contador, texto e botão
const T_FIM := 4.8           # tudo no lugar (fica no brilho em laço)
const N := 5
const ESC_C := 0.72          # escala dos cartões comuns (arte pequena 256x152)
const ESC_T := 0.54          # escala do cartão transformado (arte grande 1024x659)
const ARCO := Vector2(420.0, 205.0)                  # elipse do arco dos cartões em volta do centro
const ANG := [-195.0, -142.5, -90.0, -37.5, 15.0]     # ângulo de cada cartão no arco (graus, 0 = direita)
const SOBE := -24.0          # o centro do efeito fica um pouco acima do meio da tela
const W0 := 1.3              # giro: velocidade no começo (rad/s), cresce até ~W0 * e^(KW * 1,4)
const KW := 1.75
const PF := 10               # pontos de cada fio de energia
const PR := 12               # pontos de cada rastro
# onde ficam a coroa e as asas na arte do cartão transformado (UV, 0 a 1)
const UV_COROA := Vector2(0.466, 0.205)
const UV_ASA_E := Vector2(0.215, 0.405)
const UV_ASA_D := Vector2(0.755, 0.35)
# estrelinhas no ouro da arte (UV): pontas da coroa, asas e cantos da moldura
const UV_ESTRELAS := [Vector2(0.345, 0.175), Vector2(0.527, 0.085), Vector2(0.598, 0.12), Vector2(0.125, 0.315),
	Vector2(0.835, 0.2), Vector2(0.075, 0.27), Vector2(0.93, 0.13), Vector2(0.11, 0.875), Vector2(0.885, 0.85)]
# posições da interface em relação ao meio da tela
const Y_TITULO := -342.0
const Y_TRACO := -268.0
const Y_USOU := 170.0
const Y_BOTAO := 222.0

## luz da coroa e das asas: soma só o dourado da arte (vermelho bem maior que azul), em manchas suaves em volta da
## coroa e das asas, mais um reflexo em diagonal ("faixa") que passa pelo cartão
const SHADER_LUZ := """shader_type canvas_item;
render_mode blend_add;
uniform float coroa = 0.0;
uniform float asas = 0.0;
uniform float faixa = -9.0;
uniform vec2 c_coroa = vec2(0.466, 0.205);
uniform vec2 c_asa_e = vec2(0.215, 0.405);
uniform vec2 c_asa_d = vec2(0.755, 0.35);
void fragment() {
	vec4 c = COLOR;
	float ouro = clamp((c.r - c.b) * 2.4 - 0.25, 0.0, 1.0);
	vec2 q = (UV - c_coroa) * vec2(5.2, 6.0);
	vec2 a = (UV - c_asa_e) * vec2(6.5, 4.8);
	vec2 b = (UV - c_asa_d) * vec2(6.5, 4.4);
	float k = exp(-dot(q, q)) * coroa + (exp(-dot(a, a)) + exp(-dot(b, b))) * asas;
	float s = max(1.0 - abs(UV.x + UV.y * 0.45 - faixa) * 8.0, 0.0);
	vec3 quente = c.rgb * (c.rgb + vec3(0.35, 0.25, 0.08));
	COLOR = vec4(quente * (ouro * k) + c.rgb * (s * s * (0.2 + ouro * 0.8)), c.a);
}"""

var _raiz: Control
var _amb: Sprite2D                       # brilho violeta do ambiente
var _palco: Node2D                       # efeitos, com o centro no centro do efeito (treme na fusão)
var _raios: Node2D
var _raios2: Node2D
var _halo: Sprite2D
var _halo2: Sprite2D
var _fios: Array[Line2D] = []            # brilho largo dos fios de energia
var _fios_n: Array[Line2D] = []          # miolo fino dos fios
var _rastros: Array[Line2D] = []
var _cartas: Array[Sprite2D] = []
var _auras: Array[Sprite2D] = []
var _nucleo: Sprite2D
var _nucleo2: Sprite2D
var _junta: CPUParticles2D               # faíscas puxadas para o núcleo
var _est_v: CPUParticles2D               # estouro violeta
var _est_o: CPUParticles2D               # estouro dourado (riscos)
var _sobe: CPUParticles2D                # faíscas douradas subindo no fim
var _carta: Sprite2D                     # o cartão transformado
var _luz: Sprite2D
var _mat_luz: ShaderMaterial
var _suave: GradientTexture2D            # brilho redondo de borda bem suave (brilhos grandes)
var _gl: Array[Sprite2D] = []            # brilhos redondos da coroa e das asas
var _aneis: Array[Sprite2D] = []         # anel de luz que abre quando a coroa e as asas acendem
var _estrelas: Array[Node2D] = []
var _clarao: Sprite2D
var _onda: Sprite2D
var _flash: ColorRect
var _ui: Control
var _titulo: Label
var _traco: TextureRect
var _cont: Label
var _usou: Label
var _bt_cont: Panel
var _canto: Control
var _bt_pular: Panel

var _t := 0.0
var _final := false
var _saindo := false
var _chamou := false
var _feito := {}
var _som_flut: AudioStreamPlayer = null
var _rng := RandomNumberGenerator.new()
var _jit := 0.0
var _jit_off := PackedFloat32Array()
var _n_mostrado := -1
var _tw_entra: Tween

func _ready() -> void:
	layer = 22
	qtd = maxi(qtd, 1)
	usados = maxi(usados, 0)
	_rng.randomize()
	_jit_off.resize(N * PF)
	_monta()
	_raiz.modulate.a = 0.0
	_tw_entra = create_tween()
	_tw_entra.tween_property(_raiz, "modulate:a", 1.0, 0.3 if rapido else 0.22)
	if rapido:
		_ir_final()
		_palco.scale = Vector2(0.86, 0.86)
		var tp := create_tween()
		tp.tween_property(_palco, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		E.som(self, "dzr_cartao_novo")
	_process(0.0)

# ---------------- montagem ----------------
func _monta() -> void:
	_raiz = Control.new()
	_raiz.name = "Raiz"
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_STOP           # nenhum toque passa para a tela de baixo
	add_child(_raiz)
	# fundo roxo bem escuro, opaco (a aba de baixo não aparece por trás), com os cantos mais escuros (uma camada só)
	var fundo := TextureRect.new()
	fundo.texture = _grad([0.0, 0.5, 1.0], [Color(E.ROXO.darkened(0.93), 1.0), Color(E.ROXO.darkened(0.94), 1.0),
		Color(E.ROXO.darkened(0.98), 1.0)], 128, 128)
	fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fundo.stretch_mode = TextureRect.STRETCH_SCALE
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(fundo)

	_palco = Node2D.new()
	_raiz.add_child(_palco)
	_amb = _glow(_palco, Color(E.ROXO, 0.0), Vector2(1250, 860))
	# atrás do cartão transformado: raios e halo
	_raios2 = _faz_raios(10, 500.0, 1.3, _cl(E.VIOLETA, 0.78, 0.34), _cl(E.OURO_CLARO, 0.3, 0.3))
	_raios = _faz_raios(12, 620.0, 2.5, Color(E.VIOLETA, 0.42), Color(E.OURO.lerp(E.OURO_CLARO, 0.5), 0.32))
	_halo = _glow(_palco, Color(E.VIOLETA, 0.0), Vector2(980, 660))
	_halo2 = _glow(_palco, Color(E.OURO_CLARO, 0.0), Vector2(700, 460))
	# rastros e fios (por baixo dos cartões)
	var mole := _grad([0.0, 0.3, 0.5, 0.7, 1.0], [Color(1, 1, 1, 0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 1),
		Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)], 4, 64, false)
	var afina := Curve.new()
	afina.add_point(Vector2(0, 1))
	afina.add_point(Vector2(1, 0))
	for i in N:
		var r := _linha(PR, 30.0, mole, _cl(E.VIOLETA, 0.45, 0.9), Color(E.ROXO, 0.0))
		r.width_curve = afina
		_rastros.append(r)
	for i in N:
		_fios.append(_linha(PF, 34.0, mole, Color(E.ROXO.lerp(E.VIOLETA, 0.3), 0.8), _cl(E.VIOLETA, 0.15)))
		_fios_n.append(_linha(PF, 5.0, mole, _cl(E.VIOLETA, 0.66, 0.9), _cl(E.VIOLETA, 0.95)))
	# os 5 cartões comuns, cada um com a aura violeta atrás
	var tc := E.tex(E.TEX_COMUM_P)
	var tam_c := tc.get_size() if tc else Vector2(256, 152)
	for i in N:
		var s := Sprite2D.new()
		s.texture = tc
		s.visible = false
		s.z_index = 1
		var au := _glow(s, Color(E.VIOLETA, 0.45), tam_c * Vector2(1.5, 2.1))
		au.show_behind_parent = true
		_palco.add_child(s)
		_cartas.append(s)
		_auras.append(au)
	_nucleo = _glow(_palco, Color(E.VIOLETA, 0.0), Vector2(260, 260))
	_nucleo.z_index = 2
	_nucleo2 = _glow(_palco, _cl(E.VIOLETA, 0.92, 0.0), Vector2(80, 80), false)
	_nucleo2.z_index = 2
	var risco := _grad([0.0, 0.4, 1.0], [Color(1, 1, 1, 1), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)], 16, 64)
	_junta = _part(30, risco, 0.6, [0.0, 0.35, 1.0], [Color(E.VIOLETA, 0.0), _cl(E.VIOLETA, 0.4),
		_cl(E.VIOLETA, 0.93)])
	_junta.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE
	_junta.emission_sphere_radius = 290.0
	_junta.gravity = Vector2.ZERO
	_junta.initial_velocity_min = 0.0
	_junta.initial_velocity_max = 0.0
	_junta.radial_accel_min = -1500.0
	_junta.radial_accel_max = -1300.0
	_junta.particle_flag_align_y = true
	_junta.scale_amount_min = 0.35
	_junta.scale_amount_max = 0.6
	_junta.z_index = 2

	# o cartão transformado (com a luz da coroa e das asas por cima)
	var tt := E.tex(E.TEX_TRANSF)
	var tam_t := tt.get_size() if tt else Vector2(1024, 659)
	_carta = Sprite2D.new()
	_carta.texture = tt
	_carta.visible = false
	_carta.z_index = 4
	_palco.add_child(_carta)
	_luz = Sprite2D.new()
	_luz.texture = tt
	var sh := Shader.new()
	sh.code = SHADER_LUZ
	_mat_luz = ShaderMaterial.new()
	_mat_luz.shader = sh
	_mat_luz.set_shader_parameter("c_coroa", UV_COROA)
	_mat_luz.set_shader_parameter("c_asa_e", UV_ASA_E)
	_mat_luz.set_shader_parameter("c_asa_d", UV_ASA_D)
	_luz.material = _mat_luz
	_carta.add_child(_luz)
	var anel := _grad([0.0, 0.66, 0.85, 0.93, 1.0], [Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1),
		Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)], 256, 256)
	for d in [[UV_COROA, Vector2(430, 290)], [UV_ASA_E, Vector2(330, 360)], [UV_ASA_D, Vector2(330, 380)]]:
		var pos := (Vector2(d[0]) - Vector2(0.5, 0.5)) * tam_t
		var g := _glow(_carta, Color(E.OURO_CLARO, 0.0), d[1])
		g.position = pos
		_gl.append(g)
		var an := Sprite2D.new()
		an.texture = anel
		an.material = E.mat_soma()
		an.modulate = _cl(E.OURO_CLARO, 0.15, 0.0)
		an.position = pos
		an.visible = false
		_carta.add_child(an)
		_aneis.append(an)
	for uv in UV_ESTRELAS:
		var st := _estrela(_carta, (Vector2(uv) - Vector2(0.5, 0.5)) * tam_t, 120.0)
		st.visible = false
		_estrelas.append(st)

	_est_v = _part(46, E.tex_brilho(), 1.15, [0.0, 0.2, 1.0], [Color.WHITE, _cl(E.VIOLETA, 0.35),
		Color(E.ROXO, 0.0)])
	_est_v.one_shot = true
	_est_v.explosiveness = 1.0
	_est_v.spread = 180.0
	_est_v.gravity = Vector2(0, 40)
	_est_v.initial_velocity_min = 220.0
	_est_v.initial_velocity_max = 620.0
	_est_v.damping_min = 260.0
	_est_v.damping_max = 480.0
	_est_v.scale_amount_min = 0.07
	_est_v.scale_amount_max = 0.17
	_est_v.scale_amount_curve = afina
	_est_v.lifetime_randomness = 0.45
	_est_v.z_index = 5
	_est_o = _part(36, risco, 0.95, [0.0, 0.25, 1.0], [_cl(E.OURO_CLARO, 0.85), E.OURO_CLARO,
		Color(E.OURO, 0.0)])
	_est_o.one_shot = true
	_est_o.explosiveness = 1.0
	_est_o.spread = 180.0
	_est_o.gravity = Vector2.ZERO
	_est_o.initial_velocity_min = 380.0
	_est_o.initial_velocity_max = 860.0
	_est_o.damping_min = 700.0
	_est_o.damping_max = 1000.0
	_est_o.particle_flag_align_y = true
	_est_o.scale_amount_min = 0.45
	_est_o.scale_amount_max = 0.9
	_est_o.lifetime_randomness = 0.4
	_est_o.z_index = 5
	_sobe = _part(28, E.tex_brilho(), 3.2, [0.0, 0.2, 0.75, 1.0], [Color(E.OURO_CLARO, 0.0),
		E.OURO_CLARO, _cl(E.OURO_CLARO, 0.35, 0.75), _cl(E.OURO_CLARO, 0.35, 0.0)])
	_sobe.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_sobe.emission_rect_extents = Vector2(330, 170)
	_sobe.direction = Vector2.UP
	_sobe.spread = 25.0
	_sobe.gravity = Vector2(0, -12)
	_sobe.initial_velocity_min = 14.0
	_sobe.initial_velocity_max = 40.0
	_sobe.scale_amount_min = 0.035
	_sobe.scale_amount_max = 0.085
	_sobe.lifetime_randomness = 0.35
	_sobe.z_index = 5

	_clarao = _glow(_palco, _cl(E.VIOLETA, 0.92, 0.0), Vector2(300, 300))
	_clarao.z_index = 6
	_clarao.visible = false
	_onda = Sprite2D.new()
	_onda.texture = anel
	_onda.material = E.mat_soma()
	_onda.modulate = _cl(E.VIOLETA, 0.5, 0.0)
	_onda.z_index = 6
	_onda.visible = false
	_palco.add_child(_onda)

	_flash = ColorRect.new()
	_flash.color = _cl(E.VIOLETA, 0.82, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.z_index = 8
	_flash.visible = false
	_raiz.add_child(_flash)

	# textos e botão do fim (em volta do meio da tela)
	_ui = Control.new()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.z_index = 10
	_raiz.add_child(_ui)
	_titulo = DZUI.label(_ui, "", Vector2(-560, Y_TITULO), 46, Color.WHITE, true)
	_titulo.size = Vector2(1120, 70)
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_titulo.add_theme_color_override("font_outline_color", E.ROXO.darkened(0.55))
	_titulo.add_theme_constant_override("outline_size", 8)
	_titulo.add_theme_color_override("font_shadow_color", Color(E.VIOLETA, 0.5))
	_titulo.add_theme_constant_override("shadow_offset_x", 0)
	_titulo.add_theme_constant_override("shadow_offset_y", 4)
	_titulo.text = "CARTÃO DZ TRANSFORMADO"
	DZUI.cabe(_titulo, 1100.0)
	_traco = TextureRect.new()
	_traco.texture = _grad([0.0, 0.5, 1.0], [Color(E.OURO, 0.0), Color(E.OURO_CLARO, 1.0), Color(E.OURO, 0.0)], 64, 4,
		false, true)
	_traco.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_traco.stretch_mode = TextureRect.STRETCH_SCALE
	_traco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_traco.position = Vector2(-240, Y_TRACO)
	_traco.size = Vector2(480, 3)
	_traco.pivot_offset = _traco.size * 0.5
	_ui.add_child(_traco)
	_cont = DZUI.label(_ui, "", Vector2(250, 44), 84, E.OURO_CLARO, true)
	_cont.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_cont.size = Vector2(240, 120)
	_cont.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cont.add_theme_color_override("font_outline_color", E.INK)
	_cont.add_theme_constant_override("outline_size", 12)
	_cont.add_theme_color_override("font_shadow_color", Color(E.VIOLETA, 0.55))
	_cont.add_theme_constant_override("shadow_offset_x", 0)
	_cont.add_theme_constant_override("shadow_offset_y", 5)
	_cont.pivot_offset = Vector2(60, 60)
	_cont.rotation = -0.08
	_cont.text = "x%d" % qtd
	_cont.visible = false
	_usou = DZUI.label(_ui, "", Vector2(-520, Y_USOU), 22, E.PRATA, false, true)
	_usou.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_usou.size = Vector2(1040, 34)
	_usou.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_usou.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_usou.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_usou.add_theme_constant_override("shadow_offset_y", 2)
	_usou.text = Game.t("Usou %d Cartões DZ Comuns") % usados
	DZUI.cabe(_usou, 1000.0)
	_bt_cont = E.botao(_ui, Vector2(-150, Y_BOTAO), Vector2(300, 64), "CONTINUAR", "roxo", _continuar, "confirmar")
	_bt_cont.pivot_offset = _bt_cont.size * 0.5
	_bt_cont.visible = false
	_canto = Control.new()
	_canto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canto.z_index = 10
	_raiz.add_child(_canto)
	_bt_pular = E.botao(_canto, Vector2(-178, 22), Vector2(152, 48), "PULAR", "escuro", _pular, "toque", "next")

## sprite de brilho redondo somado (tam em pixels do pai). suave: queda em sino até a borda (os brilhos grandes não
## mostram o contorno do círculo); senão o brilho do estilo, de miolo forte (estrelinhas, núcleo)
func _glow(pai: Node, cor: Color, tam: Vector2, suave := true) -> Sprite2D:
	if suave and _suave == null:
		_suave = _grad([0.0, 0.25, 0.5, 0.75, 0.9, 1.0], [Color(1, 1, 1, 1), Color(1, 1, 1, 0.78), Color(1, 1, 1, 0.37),
			Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.025), Color(1, 1, 1, 0)], 128, 128)
		_suave.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	var tex: Texture2D = _suave if suave else E.tex_brilho()
	var s := Sprite2D.new()
	s.texture = tex
	s.material = E.mat_soma()
	s.modulate = cor
	s.scale = tam / tex.get_size()
	pai.add_child(s)
	return s

## degradê: radial (do meio para a borda) ou linear (vertical; horiz = da esquerda para a direita)
func _grad(offs: Array, cores: Array, w: int, h: int, radial := true, horiz := false) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offs)
	g.colors = PackedColorArray(cores)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = w
	t.height = h
	if radial:
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
	else:
		t.fill_from = Vector2.ZERO
		t.fill_to = Vector2(1, 0) if horiz else Vector2(0, 1)
	return t

## linha de luz somada (fio de energia ou rastro) com borda suave (textura mole atravessada)
func _linha(n: int, larg: float, tex: Texture2D, c0: Color, c1: Color) -> Line2D:
	var l := Line2D.new()
	var pts := PackedVector2Array()
	pts.resize(n)
	l.points = pts
	l.width = larg
	l.texture = tex
	l.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.material = E.mat_soma()
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	l.gradient = g
	l.z_index = 1
	l.visible = false
	_palco.add_child(l)
	return l

func _part(n: int, tex: Texture2D, vida: float, offs: Array, cores: Array) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = n
	p.lifetime = vida
	p.texture = tex
	p.material = E.mat_soma()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offs)
	g.colors = PackedColorArray(cores)
	p.color_ramp = g
	p.emitting = false
	_palco.add_child(p)
	return p

## leque de raios de luz (desenhado uma vez; gira pela rotação do nó). Cada raio é claro no meio e some nas bordas;
## ao longo do comprimento, enfraquece até 40% e depois some até a ponta (dois trechos, sem "tábua" de luz).
func _faz_raios(n: int, comp: float, larg_graus: float, c1: Color, c2: Color) -> Node2D:
	var r := Node2D.new()
	r.material = E.mat_soma()
	r.visible = false
	r.draw.connect(func():
		for i in n:
			var par := i % 2 == 0
			var a := TAU * i / n
			var L := comp * (1.0 if par else 0.66)
			var w := deg_to_rad(larg_graus) * (1.0 if par else 0.7)
			var c := c1 if par else c2
			var c0 := Color(c.r, c.g, c.b, 0.0)
			var cm := Color(c.r, c.g, c.b, c.a * 0.45)
			var m1 := Vector2.from_angle(a) * L * 0.4
			var m2 := Vector2.from_angle(a) * L
			var e1 := Vector2.from_angle(a - w) * L * 0.4
			var d1 := Vector2.from_angle(a + w) * L * 0.4
			var e2 := Vector2.from_angle(a - w) * L
			var d2 := Vector2.from_angle(a + w) * L
			r.draw_polygon(PackedVector2Array([Vector2.ZERO, e1, m1]), PackedColorArray([c, c0, cm]))
			r.draw_polygon(PackedVector2Array([Vector2.ZERO, m1, d1]), PackedColorArray([c, cm, c0]))
			r.draw_polygon(PackedVector2Array([m1, e1, e2]), PackedColorArray([cm, c0, c0]))
			r.draw_polygon(PackedVector2Array([m1, e2, m2]), PackedColorArray([cm, c0, c0]))
			r.draw_polygon(PackedVector2Array([m1, m2, d2]), PackedColorArray([cm, c0, c0]))
			r.draw_polygon(PackedVector2Array([m1, d2, d1]), PackedColorArray([cm, c0, c0])))
	_palco.add_child(r)
	return r

## estrelinha de brilho (dois riscos cruzados e o miolo)
func _estrela(pai: Node2D, pos: Vector2, tam: float) -> Node2D:
	var n := Node2D.new()
	n.position = pos
	for v in [Vector2(1.0, 0.07), Vector2(0.07, 1.0), Vector2(0.3, 0.3)]:
		_glow(n, _cl(E.OURO_CLARO, 0.6), v * tam, false)
	pai.add_child(n)
	return n

# ---------------- animação ----------------
func _process(delta: float) -> void:
	if _raiz == null:
		return
	_t += minf(delta, 0.1)                 # um engasgo do celular não pula pedaços da animação
	var tam := _raiz.size
	if tam.x < 2.0:
		tam = get_viewport().get_visible_rect().size
	_palco.position = Vector2(tam.x * 0.5, tam.y * 0.5 + SOBE) + _treme()
	_ui.position = tam * 0.5
	_canto.position = Vector2(tam.x, 0.0)
	_eventos()
	_anima_cartas(delta, tam)
	_anima_fusao()
	_anima_final()
	_anima_textos()
	if not _final and _t >= T_FIM:
		_final = true
		_bt_pular.visible = false

## evento que acontece uma vez quando o relógio passa de "quando" (o PULAR marca todos como feitos)
func _ev(nome: String, quando: float) -> bool:
	if _final or _t < quando or _feito.has(nome):
		return false
	_feito[nome] = true
	return true

func _eventos() -> void:
	if _ev("entra", T_ENTRA):
		E.som(self, "dzr_cartas_entram")
	if _ev("flutua", T_ENTRA + 0.6):
		_som_flut = _som_laco("dzr_flutuar", -5.0)
	if _ev("liga", T_LIGA):
		E.som(self, "dzr_energia_liga")
	if _ev("gira", T_GIRA):
		_para_flutuar()
		E.som(self, "dzr_carga")
		_junta.emitting = true
	if _ev("junta", T_FUSAO - 0.25):
		_junta.emitting = false
	if _ev("fusao", T_FUSAO):
		E.som(self, "dzr_fusao")
		_est_v.restart()
		_est_o.restart()
	if _ev("nasce", T_NASCE):
		E.som(self, "dzr_cartao_novo")
	if _ev("sobe", T_NASCE + 0.55):
		_sobe.emitting = true

## som em laço (o flutuar): se o arquivo não vier em laço, toca uma cópia em laço
func _som_laco(nome: String, vol: float) -> AudioStreamPlayer:
	var a := E.som(self, nome, vol)
	if a and a.stream is AudioStreamOggVorbis and not (a.stream as AudioStreamOggVorbis).loop:
		var st := (a.stream as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		st.loop = true
		a.stream = st
		a.play()
	return a

func _para_flutuar() -> void:
	var a := _som_flut
	_som_flut = null
	if a and is_instance_valid(a):
		var tw := a.create_tween()
		tw.tween_property(a, "volume_db", -40.0, 0.25)
		tw.tween_callback(a.queue_free)

## tremida curta da fusão (some em 0,4 s)
func _treme() -> Vector2:
	var f := _t - T_FUSAO
	if f < 0.0 or f > 0.4:
		return Vector2.ZERO
	var a := 9.0 * (1.0 - f / 0.4) * (1.0 - f / 0.4)
	return Vector2(_rng.randf_range(-a, a), _rng.randf_range(-a, a))

func _anima_cartas(delta: float, tam: Vector2) -> void:
	var fim := _t >= T_FUSAO
	_jit -= delta
	var novo := _jit <= 0.0
	if novo:
		_jit = 0.05
	var u := clampf((_t - T_GIRA) / (T_FUSAO - T_GIRA), 0.0, 1.0)      # 0 a 1 durante o giro
	var tau := maxf(_t - T_GIRA, 0.0)
	var b := _sm(0.0, 0.3, u)                                          # do arco para o anel
	var giro := W0 / KW * (exp(KW * tau) - 1.0)
	var w := W0 * exp(KW * tau)
	var ry := lerpf(ARCO.y / ARCO.x, 0.36, b)                         # o anel deita
	var raio := ARCO.x * (1.0 - u * u)
	for i in N:
		var s := _cartas[i]
		var ti := T_ENTRA + i * 0.075
		if _t < ti or fim:
			s.visible = false
			_fios[i].visible = false
			_fios_n[i].visible = false
			_rastros[i].visible = false
			continue
		s.visible = true
		var a0 := deg_to_rad(float(ANG[i]))
		var alvo := Vector2(cos(a0) * ARCO.x, sin(a0) * ARCO.y)
		var incl := deg_to_rad((float(ANG[i]) + 90.0) * 0.2)
		var p := clampf((_t - ti) / 0.62, 0.0, 1.0)
		var fl := _sm(0.0, 0.5, _t - ti - 0.62)
		var bob := Vector2(0.0, sin((_t - ti) * 2.2 + i * 1.3) * 7.0 * fl)
		var rbob := sin((_t - ti) * 1.6 + i * 0.8) * 0.035 * fl
		var pos: Vector2
		var rot: float
		var esc: float
		var luz := 1.0
		var fi := 0.0
		if u <= 0.0:
			var ini := Vector2(alvo.x * 0.4, tam.y * 0.5 + 140.0)
			pos = ini.lerp(alvo, _eob(p, 1.1)) + bob
			rot = lerpf(incl + (0.45 if i % 2 == 0 else -0.45), incl, _eoc(p)) + rbob
			esc = ESC_C * lerpf(0.62, 1.0, _eoc(p))
		else:
			var e := deg_to_rad(-90.0 + (i - 2) * 72.0)
			fi = lerpf(a0, e, b) + giro
			pos = Vector2(cos(fi) * raio, sin(fi) * raio * ry) + bob * (1.0 - b)
			rot = lerpf(incl + rbob, -cos(fi) * 0.15, b)
			var prof := sin(fi) * b                                    # > 0 = na frente do núcleo
			esc = ESC_C * lerpf(1.0, 0.3, _sm(0.25, 1.0, u)) * (1.0 + 0.18 * prof)
			s.z_index = 3 if prof > 0.0 else 1
			luz = (1.0 + 1.5 * _sm(0.55, 1.0, u)) * (1.0 - 0.3 * maxf(-prof, 0.0))
		s.position = pos
		s.rotation = rot
		s.scale = Vector2(esc, esc)
		s.modulate = Color(luz, luz * 0.94, luz * 1.06, clampf(p * 5.0, 0.0, 1.0))
		var chega := _t - ti - 0.42                                    # o cartão chegou no arco: a aura pisca
		_auras[i].modulate.a = 0.4 + 0.35 * u + (0.55 * exp(-chega * 5.0) if chega > 0.0 else 0.0)
		# fio de energia: nasce no cartão e cresce até o centro
		if _t >= T_LIGA:
			var g := _eoc(clampf((_t - T_LIGA - i * 0.05) / 0.28, 0.0, 1.0))
			var pul := 0.75 + 0.25 * sin(_t * 13.0 + i * 2.1)
			_fio(i, pos, pos.lerp(Vector2.ZERO, g), novo, g * pul, 1.0 + 0.6 * u)
		# rastro do giro (calculado na própria órbita: liso em qualquer FPS)
		var R := _rastros[i]
		var ra := b * _sm(0.05, 0.35, u)
		R.visible = ra > 0.01
		if R.visible:
			var dfi := clampf(w * 0.022, 0.03, 0.2)
			for k in PR:
				var fk := fi - dfi * k
				var uk := maxf(u - 0.01 * k, 0.0)
				var rk := ARCO.x * (1.0 - uk * uk)
				R.set_point_position(k, Vector2(cos(fk) * rk, sin(fk) * rk * ry))
			R.modulate.a = ra
			R.width = 30.0 * esc / ESC_C
	# núcleo de energia no centro
	var en := 0.0
	if _t >= T_LIGA and not fim:
		en = _sm(T_LIGA, T_LIGA + 0.5, _t) * (0.5 + 0.5 * _sm(T_GIRA, T_FUSAO, _t))
	_nucleo.visible = en > 0.0
	_nucleo2.visible = en > 0.0
	if en > 0.0:
		var tr := 1.0 + 0.07 * sin(_t * 31.0) + 0.05 * sin(_t * 17.0)
		var liga := _sm(T_LIGA, T_LIGA + 0.3, _t)
		var toque := _t - T_LIGA - 0.3                                 # os fios chegaram no centro: o núcleo pulsa
		if toque > 0.0:
			tr += 0.6 * exp(-toque * 6.0)
		_nucleo.scale = Vector2.ONE * (280.0 * (0.7 + 1.1 * en) * tr / 128.0)
		_nucleo.modulate.a = liga * (0.5 + 0.5 * en)
		_nucleo2.scale = Vector2.ONE * (110.0 * (0.6 + 1.4 * en) * tr / 128.0)
		_nucleo2.modulate.a = liga * (0.7 + 0.3 * en)
	# brilho do ambiente: cresce com a energia
	_amb.modulate.a = 0.16 * _sm(0.0, 0.4, _t) + 0.16 * _sm(T_LIGA, T_FUSAO, _t) \
		+ 0.03 * sin(_t * 1.7) * _sm(T_NASCE, T_FIM, _t)

## posiciona um fio de energia de a até b, com tremor elétrico (sorteado a cada 0,05 s, mais forte no meio)
func _fio(i: int, a: Vector2, b: Vector2, novo: bool, alfa: float, forte: float) -> void:
	var L := _fios[i]
	var Ln := _fios_n[i]
	L.visible = alfa > 0.01
	Ln.visible = L.visible
	if not L.visible:
		return
	var d := b - a
	var nrm := Vector2(-d.y, d.x).normalized() if d.length() > 0.5 else Vector2.ZERO
	for k in PF:
		var f := float(k) / (PF - 1)
		if novo:
			_jit_off[i * PF + k] = _rng.randf_range(-1.0, 1.0)
		var off := nrm * (_jit_off[i * PF + k] * 9.0 * sin(PI * f))
		var p := a.lerp(b, f)
		Ln.set_point_position(k, p + off)
		L.set_point_position(k, p + off * 0.5)
	L.width = 34.0 * forte * (0.85 + 0.2 * sin(_t * 9.0 + i))
	Ln.width = 5.0 * forte
	L.modulate.a = alfa
	Ln.modulate.a = alfa

func _anima_fusao() -> void:
	var f := _t - T_FUSAO
	_flash.visible = f >= 0.0 and f < 0.5
	if _flash.visible:
		_flash.color.a = 0.78 * exp(-f * 10.0)
	_clarao.visible = f >= 0.0 and f < 0.5
	if _clarao.visible:
		var k := f / 0.5
		_clarao.scale = Vector2.ONE * (lerpf(220.0, 1300.0, _eoc(k)) / 128.0)
		_clarao.modulate.a = 0.75 * pow(1.0 - k, 2.5)
	_onda.visible = f >= 0.0 and f < 0.75
	if _onda.visible:
		var k := f / 0.75
		_onda.scale = Vector2.ONE * lerpf(0.25, 5.0, _eoc(k))
		_onda.modulate.a = (1.0 - k) * 0.75
	if f > 1.6:
		_est_v.visible = false
		_est_o.visible = false

func _anima_final() -> void:
	var r := _t - T_NASCE
	var vis := r >= 0.0
	_carta.visible = vis
	_halo.visible = vis
	_halo2.visible = vis
	_raios.visible = vis
	_raios2.visible = vis
	if not vis:
		return
	var pp := clampf(r / 0.55, 0.0, 1.0)
	var esc := ESC_T * lerpf(0.12, 1.0, _eob(pp))
	_carta.scale = Vector2(esc, esc)
	_carta.rotation = lerpf(-0.14, 0.0, _eoc(pp)) + sin(_t * 0.9) * 0.01
	_carta.position = Vector2(0.0, sin(_t * 1.4) * 4.0)
	var brasa := 1.0 + 1.1 * (1.0 - _eoc(clampf(r / 0.5, 0.0, 1.0)))
	_carta.modulate = Color(brasa, brasa, brasa, clampf(r / 0.12, 0.0, 1.0))
	var h := _eoc(clampf(r / 0.6, 0.0, 1.0))
	var resp := 1.0 + 0.05 * sin(_t * 2.1)
	_halo.scale = Vector2(980, 660) / 128.0 * (0.4 + 0.6 * h) * resp
	_halo.modulate.a = 0.5 * h
	_halo2.scale = Vector2(700, 460) / 128.0 * (0.4 + 0.6 * h) * (2.0 - resp)
	_halo2.modulate.a = 0.26 * h
	var ra := _sm(0.0, 0.9, r)
	_raios.modulate.a = ra
	_raios2.modulate.a = ra * 0.85
	_raios.rotation = _t * 0.12
	_raios2.rotation = -_t * 0.07
	# coroa e asas acendem (estalo de luz e depois pulsando)
	var c := _t - T_COROA
	var kc := _acende(c, 0.0)
	var ka := _acende(c - 0.18, 1.9)
	_mat_luz.set_shader_parameter("coroa", kc)
	_mat_luz.set_shader_parameter("asas", ka)
	var fx := fmod(maxf(c - 0.5, 0.0), 3.8)
	_mat_luz.set_shader_parameter("faixa", -0.4 + fx * 2.6 if c > 0.5 else -9.0)
	_gl[0].modulate.a = 0.55 * kc
	_gl[1].modulate.a = 0.5 * ka
	_gl[2].modulate.a = 0.5 * ka
	for j in 3:
		var cj := c if j == 0 else c - 0.18
		var an := _aneis[j]
		an.visible = cj >= 0.0 and cj < 0.6
		if an.visible:
			var k := cj / 0.6
			an.scale = Vector2.ONE * lerpf(0.4, 2.0 if j == 0 else 1.7, _eoc(k))
			an.modulate.a = 0.9 * (1.0 - k) * (1.0 - k)
	for j in _estrelas.size():
		var st := _estrelas[j]
		var v := 0.0
		if c > 0.2:
			v = pow(maxf(sin(_t * (1.3 + j * 0.17) + j * 2.4), 0.0), 10.0)
		st.visible = v > 0.02
		if st.visible:
			st.scale = Vector2(v, v)
			st.rotation = _t * 0.6

## força da luz da coroa/asas c segundos depois de acender: estalo forte e depois pulsando (0,35 a 0,85)
func _acende(c: float, fase: float) -> float:
	if c <= 0.0:
		return 0.0
	return _sm(0.0, 0.25, c) * (0.6 + 0.25 * sin(_t * 3.1 + fase)) + 1.4 * exp(-c * 4.0) * _sm(0.0, 0.06, c)

func _anima_textos() -> void:
	var x := _t - T_TEXTO
	_titulo.visible = x >= 0.0
	_traco.visible = x >= 0.1
	_usou.visible = x >= 0.35
	_bt_cont.visible = x >= 0.5
	_cont.visible = qtd > 1 and x >= 0.25
	if x < 0.0:
		return
	_titulo.modulate.a = _sm(0.0, 0.35, x)
	_titulo.position.y = Y_TITULO + 18.0 * (1.0 - _eoc(clampf(x / 0.4, 0.0, 1.0)))
	var a2 := _eoc(clampf((x - 0.1) / 0.45, 0.0, 1.0))
	_traco.scale = Vector2(a2, 1.0)
	_traco.modulate.a = a2
	if _cont.visible:
		var x3 := x - 0.25
		var dur := clampf(0.07 * qtd, 0.25, 0.8)
		var n := clampi(int(round(lerpf(1.0, float(qtd), _eoc(clampf(x3 / dur, 0.0, 1.0))))), 1, qtd)
		if n != _n_mostrado:
			_n_mostrado = n
			_cont.text = "x%d" % n
		var pop := x3 - dur
		var es := 1.0
		if pop >= 0.0 and pop < 0.3:
			es = 1.0 + 0.28 * sin(pop / 0.3 * PI)
		_cont.scale = Vector2(es, es)
		_cont.modulate.a = _sm(0.0, 0.15, x3)
	if _usou.visible:
		_usou.modulate.a = _sm(0.35, 0.7, x)
	if _bt_cont.visible:
		var x5 := x - 0.5
		_bt_cont.modulate.a = _sm(0.0, 0.3, x5)
		_bt_cont.position.y = Y_BOTAO + 14.0 * (1.0 - _eoc(clampf(x5 / 0.35, 0.0, 1.0)))

# ---------------- botões ----------------
func _pular() -> void:
	if _final or _saindo:
		return
	_ir_final()

## direto para o fim: adianta o relógio (tudo é função dele), para o que estava no meio e solta as faíscas do fim
## já espalhadas
func _ir_final() -> void:
	_final = true
	_t = maxf(_t, T_FIM + 2.0)
	_para_flutuar()
	for p in [_junta, _est_v, _est_o]:
		(p as CPUParticles2D).emitting = false
		(p as CPUParticles2D).visible = false
	_sobe.preprocess = 2.0
	_sobe.emitting = true
	_bt_pular.visible = false
	_process(0.0)

func _continuar() -> void:
	if _saindo:
		return
	_saindo = true
	if not _chamou:
		_chamou = true
		if ao_fim.is_valid():
			ao_fim.call()
	if not is_inside_tree():
		return
	if _tw_entra and _tw_entra.is_valid():
		_tw_entra.kill()                       # tocou durante o aparecer: não briga com o sumir
	var tw := create_tween()
	tw.tween_property(_raiz, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)

# ---------------- curvas e cores ----------------
## cor do DZ ROYALE clareada para o branco (t de 0 a 1), com alfa a: os tons dos efeitos saem das cores do estilo
static func _cl(c: Color, t: float, a := 1.0) -> Color:
	return Color(c.lerp(Color.WHITE, t), a)

static func _sm(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

static func _eoc(x: float) -> float:
	var y := 1.0 - x
	return 1.0 - y * y * y

## sai rápido e passa um pouco do alvo antes de parar (s = quanto passa)
static func _eob(x: float, s := 1.70158) -> float:
	var y := x - 1.0
	return 1.0 + (s + 1.0) * y * y * y + s * y * y
