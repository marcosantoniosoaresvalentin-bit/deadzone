## PÓS-PROCESSAMENTO LEVE dos gráficos Ultra e Extrema: imagem mais nítida e "de cinema" (posfx.gdshader: nitidez
## adaptativa, curva de contraste suave, vibração e vinheta leve). Custa uma cópia da tela e uma passada de 5 amostras
## por pixel: por isso só nos dois níveis de cima.
## Uso (sem class_name):  const POSFX = preload("res://scripts/posfx.gd")
##   POSFX.ligar(self, nivel)    # saguão e ilha (graficos_mudou) e partida (visao.gd aplicar), a cada troca de qualidade
##   POSFX.desligar(self)
## nivel: 3 = Ultra (mais leve), 4 = Extrema (mais forte); abaixo de 3 desliga (Baixa, Média e Alta não pagam a cópia).
## ajuste: valores do shader que trocam os do nível (ex.: {"vinheta": 0.0}). Chamar de novo só troca os valores (a
## camada é a mesma).
## A camada (CanvasLayer "PosFX", filha de no_raiz) se arruma sozinha 4 vezes por segundo:
##  - fica por cima só do 3D e por baixo de toda a interface. Com o fundo do 3D vindo do 2D (saguão: Environment
##    BG_CANVAS, arte do heliponto na camada -1) fica logo acima do fundo (camada 0; a interface do saguão começa na
##    1). Com céu (partida, treino, ilha de espera) fica na -8: por baixo até da luneta, do clarão e da água (-1);
##  - some quando não há 3D na tela (vestuário e armas desligam o 3D; sem câmera) e quando uma tela cheia do jogo
##    (CanvasLayer irmã na camada 19 ou mais, a mesma regra do saguão) cobre tudo: a cópia da tela não é paga à toa;
##  - com a resolução 3D reduzida (scaling_3d_scale < 1: a qualidade automática pode baixar) a nitidez sobe um pouco.
extends RefCounted

const SHADER := preload("posfx.gdshader")
const NOME := "PosFX"
const CAMADA_CEU := -8           # com céu: abaixo de tudo (os efeitos de tela do jogo usam -1, a interface 0 ou mais)
const TELA_CHEIA := 19           # telas cheias do saguão e da partida: daqui para cima

## valores do shader por nível (posfx.gdshader explica cada um; todos aqui, para um ajuste antigo não ficar no
## material). nitidez_res = nitidez a mais com a resolução 3D no mínimo (0,6); no meio do caminho, proporcional.
## Vibração baixa de propósito: a cor dos níveis altos já vem do Environment (graficos.gd COR, quase sem saturar);
## aqui ela só tira o lavado do céu e do concreto (a grama, que já é viva, quase não muda)
const NIVEL := {
	3: {"nitidez": 0.5, "nitidez_res": 0.35, "limiar": 0.008, "raio": 1.0, "contraste": 0.35, "contraste_sombra": 0.2,
		"vibracao": 0.1, "vinheta": 0.08, "vinheta_raio": 0.6},
	4: {"nitidez": 0.7, "nitidez_res": 0.45, "limiar": 0.01, "raio": 1.0, "contraste": 0.5, "contraste_sombra": 0.2,
		"vibracao": 0.15, "vinheta": 0.12, "vinheta_raio": 0.55},
}

static func ligar(no_raiz: Node, nivel: int, ajuste: Dictionary = {}) -> void:
	if no_raiz == null or not is_instance_valid(no_raiz):
		return
	if nivel < 3:
		desligar(no_raiz)
		return
	var c := no_raiz.get_node_or_null(NOME) as _Camada
	if c == null:
		c = _Camada.new()
		c.name = NOME
		no_raiz.add_child(c)
	var p: Dictionary = (NIVEL[mini(nivel, 4)] as Dictionary).duplicate()
	p.merge(ajuste, true)
	c.usar(p)

static func desligar(no_raiz: Node) -> void:
	if no_raiz == null or not is_instance_valid(no_raiz):
		return
	var c := no_raiz.get_node_or_null(NOME)
	if c:
		no_raiz.remove_child(c)         # sai na hora (ligar logo depois cria outra sem achar esta)
		c.queue_free()

static func ligado(no_raiz: Node) -> bool:
	return no_raiz != null and is_instance_valid(no_raiz) and no_raiz.get_node_or_null(NOME) != null


class _Camada extends CanvasLayer:
	var _mat := ShaderMaterial.new()
	var _rect := ColorRect.new()
	var _p := {}
	var _t := 0.0
	var _escala := -1.0

	func _init() -> void:
		layer = CAMADA_CEU
		_mat.shader = SHADER
		_rect.material = _mat
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_rect)
		_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _ready() -> void:
		_arrumar()

	func usar(p: Dictionary) -> void:
		_p = p
		for k in p:
			if k != "nitidez" and k != "nitidez_res":
				_mat.set_shader_parameter(k, p[k])
		_escala = -1.0
		if is_inside_tree():
			_arrumar()

	func _process(dt: float) -> void:
		_t += dt
		if _t >= 0.25:
			_t = 0.0
			_arrumar()

	func _arrumar() -> void:
		var vp := get_viewport()
		if vp == null:
			return
		var cam := vp.get_camera_3d()
		var env: Environment = cam.environment if cam != null else null
		if env == null and vp.find_world_3d() != null:
			env = vp.find_world_3d().environment
		# fundo vindo do 2D: logo acima do fundo (antes disso o 3D ainda não foi desenhado)
		var l := CAMADA_CEU
		if env != null and env.background_mode == Environment.BG_CANVAS:
			l = env.background_canvas_max_layer + 1
		if layer != l:
			layer = l
		var vivo := cam != null and not vp.disable_3d and not _coberta()
		if visible != vivo:
			visible = vivo
		var s := vp.scaling_3d_scale
		if s != _escala:
			_escala = s
			var n := float(_p.get("nitidez", 0.5))
			n += float(_p.get("nitidez_res", 0.0)) * clampf((1.0 - s) / 0.4, 0.0, 1.0)
			_mat.set_shader_parameter("nitidez", n)

	## uma tela cheia do jogo (irmã na camada 19 ou mais) está aberta por cima
	func _coberta() -> bool:
		var pai := get_parent()
		if pai == null:
			return false
		for c in pai.get_children():
			if c != self and c is CanvasLayer and (c as CanvasLayer).visible and (c as CanvasLayer).layer >= TELA_CHEIA \
					and c.get_script() != null:
				return true
		return false
