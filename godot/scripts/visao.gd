## VISÃO DA PARTIDA (filho do main.gd). Aplica a qualidade gráfica e as distâncias de desenho; os números ficam todos
## em scripts/distancias.gd, aqui só se aplica:
##  - aplicar(): resolução 3D, LOD, sombra do sol, céu, terreno, neblina por distância, alcance dos prédios, e avisa os
##    outros sistemas (grupo "dz_dist": cada um chama aplicar_dist() e relê as suas faixas);
##  - no ar a câmera enxerga a ilha inteira; acima de 300 m as árvores e os objetos pequenos não são desenhados;
##  - QUALIDADE AUTOMÁTICA: mede o FPS em janelas de 2 s. Abaixo da meta por duas janelas seguidas desce um degrau
##    (árvores, decoração, sombra, detalhes dos prédios, LOD e, por último, a resolução); com folga por um tempo tenta
##    subir de novo (e espera o dobro se não aguentou). Inimigos e loot nunca entram nisso.
extends Node

const D = preload("res://scripts/distancias.gd")

var main: Node
var _nos := {}                  # nós do mapa por tipo (uma busca só: o mapa tem dezenas de milhares de nós)
var _feito := {}                # último valor aplicado em cada tipo (não refaz o que não mudou)
var _sombra_q := -1             # o mapa de sombra só é refeito quando a qualidade muda (refazer a cada pouso travava)
var _ar := false
var _props := true

# qualidade automática
var _us := 0                    # relógio do quadro anterior (µs)
var _jt := 0.0                  # tempo somado na janela (s)
var _jn := 0                    # quadros na janela
var _ruins := 0                 # janelas ruins seguidas
var _boas := 0.0                # segundos bons seguidos
var _espera: Array = []         # segundos bons para tentar subir de cada degrau (dobra quando a subida não aguenta)
var _pausa := 6.0               # não mede logo depois de trocas pesadas (começo, pouso, veículo, qualidade...)
var _subiu_de := -1             # degrau de onde subiu por último e quando (cair logo depois = não aguentou)
var _subiu_t := 0.0
var _t := 0.0
var _veic := false
var _vendo := false
var trocas := 0                 # quantas vezes o degrau mudou nesta partida (teste)

func _ready() -> void:
	for i in D.AUTO.size():
		_espera.append(D.AUTO_BOAS_S)

## tudo de novo (começo da partida, troca de qualidade, degrau automático novo)
func aplicar() -> void:
	var q: int = int(main.quality)
	D.q = q
	D.no_ar = _ar
	var vp := get_viewport()
	# no Godot 4.7 a resolução 3D reduzida não some mais com pedaços dos modelos (no 4.3 sumia)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	var res := maxf(D.RESOLUCAO_MIN, D.por_q(D.RESOLUCAO) * D.auto("res"))
	if absf(vp.scaling_3d_scale - res) > 0.001:
		vp.scaling_3d_scale = res
	vp.mesh_lod_threshold = D.por_q(D.LOD_LIMIAR) * D.auto("lod")
	# sem MSAA: no modo de desenho do celular ele estraga o rosto (olhos e boca pretos) e o cabelo
	vp.msaa_3d = Viewport.MSAA_DISABLED
	# sombra: Baixa sem; Média uma faixa só, curta; Alta duas faixas. O degrau automático só encurta a distância
	var sun: DirectionalLight3D = main.sun
	var som := D.por_q(D.SOMBRA)
	sun.shadow_enabled = som > 0.0
	if som > 0.0:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q == 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = maxf(12.0, som * D.auto("som"))
	# Alta: sombras com borda suave e mapa de sombra maior, texturas nítidas de lado, brilho do sol e cores mais vivas
	var hi := q == 2
	if _sombra_q != q:
		_sombra_q = q
		RenderingServer.directional_shadow_atlas_set_size(4096 if hi else 2048, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if hi else RenderingServer.SHADOW_QUALITY_HARD)
	vp.anisotropic_filtering_level = Viewport.ANISOTROPY_8X if hi else (Viewport.ANISOTROPY_2X if q == 1 else Viewport.ANISOTROPY_DISABLED)
	var env: Environment = main.env
	env.glow_enabled = hi
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = hi
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	var sky: ShaderMaterial = main.sky_mat
	if sky and sky.get_shader_parameter("nuvens") != q:
		sky.set_shader_parameter("nuvens", q)       # mudar o céu refaz a luz ambiente: só quando muda
	var terr = load("res://map/mats/terrain.tres") if ResourceLoader.exists("res://map/mats/terrain.tres") else null
	if terr is ShaderMaterial:
		(terr as ShaderMaterial).set_shader_parameter("lite", q == 0)
		(terr as ShaderMaterial).set_shader_parameter("hi", q == 2)
	_predios()
	_neblina()
	get_tree().call_group("dz_dist", "aplicar_dist")

## fim da visão e neblina (no chão ou no ar)
func _neblina() -> void:
	var nb: Array = (D.NEBLINA_AR if _ar else D.NEBLINA)[D.q]
	var env: Environment = main.env
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0                 # na neblina por distância isto é o máximo (1 = fecha de vez no fim)
	env.fog_depth_curve = 1.0
	env.fog_depth_begin = float(nb[0])
	env.fog_depth_end = float(nb[1])
	var p = main.player
	if p and p.cam:
		p.cam.far = float((D.VISAO_AR if _ar else D.VISAO)[D.q])

## neblina com o jeito da antiga exponencial (densidade k) no modo por distância: usada por quem quer um clima
## (fim da partida). Não troca o modo da neblina (trocar refaz os shaders).
static func neblina_exp(env: Environment, k: float) -> void:
	if env.fog_mode != Environment.FOG_MODE_DEPTH:
		env.fog_density = k
		return
	env.fog_density = 1.0
	env.fog_depth_begin = 0.0
	env.fog_depth_end = 3.0 / maxf(k, 0.0001)     # onde a exponencial chega a 95%
	env.fog_depth_curve = 0.3                     # sobe rápido perto da câmera, como a exponencial

## alcance dos prédios (no ar a casca volta ao alcance cheio para ver as cidades)
func _predios() -> void:
	var w = main.world
	if w == null:
		return
	_coleta()
	var vies := D.por_q(D.PREDIO_LOD_BIAS)
	var det := D.auto("det")
	_faixa("predios", D.PREDIO_FORA_AR if _ar else D.por_q(D.PREDIO_FORA), vies)
	# (os detalhes, predios_det, entram e saem da memória por setor: o alcance deles é de scripts/setores.gd)
	_faixa("predios_par", D.por_q(D.PREDIO_PAREDES) * det, vies)
	_faixa("interior", D.por_q(D.PREDIO_DENTRO), -1.0)

func _faixa(tipo: String, fim: float, vies: float) -> void:
	var k := Vector2(fim, vies)
	if _feito.get(tipo, Vector2.INF) == k:
		return
	_feito[tipo] = k
	for n in _nos.get(tipo, []):
		if not is_instance_valid(n):
			continue
		var g := n as GeometryInstance3D
		g.visibility_range_end = D.fim_godot(fim, D.PREDIO_MARGEM)
		g.visibility_range_end_margin = D.PREDIO_MARGEM
		if vies > 0.0:
			g.lod_bias = vies

func _coleta() -> void:
	if not _nos.is_empty() or main.world == null:
		return
	_nos = {"predios": [], "predios_par": [], "interior": [], "mm": []}
	for n in (main.world as Node).find_children("*", "GeometryInstance3D", true, false):
		if n is MultiMeshInstance3D:
			_nos.mm.append(n)
			continue
		var nm := String(n.name)
		if nm.begins_with("predios_par"):
			nm = "predios_par"
		if _nos.has(nm):
			_nos[nm].append(n)

## o mapa trocou pedaços (map.gd): busca os nós de novo na próxima vez
func mapa_mudou() -> void:
	_nos.clear()
	_feito.clear()

func _process(dt: float) -> void:
	var p = main.player
	if p == null:
		return
	var a: bool = p.air != DZPlayer.Air.NONE
	if a != _ar:
		# no ar a câmera enxerga a ilha inteira (longe e quase sem neblina); no chão volta ao normal
		_ar = a
		D.no_ar = a
		_neblina()
		_predios()
		pausar()
	# lá no alto (acima de 300 m) as árvores e objetos pequenos não são desenhados (de lá são pontinhos e pesariam no
	# celular); aparecem de novo na descida
	var high: bool = a and p.cam.global_position.y > (280.0 if not _props else 320.0)
	if high == _props:
		_props = not high
		_coleta()
		for mm in _nos.get("mm", []):
			# as árvores de perto e do meio se mostram sozinhas (arvores.gd: só os quadrados com pés na faixa)
			if is_instance_valid(mm) and not (mm as Node).has_meta("filtra"):
				(mm as MultiMeshInstance3D).visible = _props
	_auto(dt)

## não mede por um tempo (o quadro fica mais pesado ou mais leve por um motivo que não é a qualidade)
func pausar(s := D.AUTO_PAUSA) -> void:
	_pausa = maxf(_pausa, s)
	_jt = 0.0
	_jn = 0

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		pausar()

## meta de FPS: o limite escolhido nas configurações, até o que a tela aguenta
static func meta() -> float:
	var m := float(Game.fps_cap())
	if Game.screen_hz > 0:
		m = minf(m, float(Game.screen_hz))
	return maxf(m, 20.0)

func _auto(dt: float) -> void:
	var us := Time.get_ticks_usec()
	var fdt := float(us - _us) / 1000000.0 if _us > 0 else dt
	_us = us
	if not D.AUTO_LIGADO:
		return
	_t += fdt
	var p = main.player
	var veic: bool = p.veh != null
	var vendo: bool = bool(main.get("spectating"))
	if veic != _veic or vendo != _vendo:
		_veic = veic
		_vendo = vendo
		pausar()
	if main.ended:
		return
	if _pausa > 0.0:
		_pausa -= fdt
		return
	if fdt > 0.25:
		return                      # engasgo (carregamento, aplicativo voltando): não é falta de fôlego da placa
	_jt += fdt
	_jn += 1
	if _jt < D.AUTO_JANELA:
		return
	var fps := float(_jn) / _jt
	var m := meta()
	var janela := _jt
	_jt = 0.0
	_jn = 0
	if fps < m * D.AUTO_DESCE:
		_boas = 0.0
		_ruins += 1
		if _ruins >= D.AUTO_RUINS and D.nivel < D.AUTO.size() - 1:
			# caiu logo depois de subir: aquela subida não aguentou, espera o dobro antes de tentar de novo
			if _subiu_de == D.nivel + 1 and _t - _subiu_t < 30.0:
				_espera[D.nivel + 1] = minf(float(_espera[D.nivel + 1]) * 2.0, D.AUTO_BOAS_MAX)
			_muda(D.nivel + 1)
	elif fps >= m * D.AUTO_SOBE:
		_ruins = 0
		_boas += janela
		if D.nivel > 0 and _boas >= float(_espera[D.nivel]):
			_subiu_de = D.nivel
			_subiu_t = _t
			_muda(D.nivel - 1)
	else:
		_ruins = 0
		_boas = 0.0

func _muda(n: int) -> void:
	D.nivel = clampi(n, 0, D.AUTO.size() - 1)
	trocas += 1
	_ruins = 0
	_boas = 0.0
	aplicar()
	pausar()

## troca de qualidade pelo jogador: volta ao primeiro degrau
func qualidade_mudou() -> void:
	D.nivel = 0
	_ruins = 0
	_boas = 0.0
	for i in _espera.size():
		_espera[i] = D.AUTO_BOAS_S
	aplicar()
	pausar()
