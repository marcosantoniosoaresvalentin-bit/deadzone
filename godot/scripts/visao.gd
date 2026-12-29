## VISÃO DA PARTIDA (filho do main.gd). Aplica a qualidade gráfica e as distâncias de desenho; os números ficam em
## scripts/distancias.gd (até onde cada coisa aparece) e scripts/graficos.gd (o resto de cada nível), aqui só se aplica:
##  - aplicar(): resolução 3D, LOD, sombra do sol, brilho/cor, pós de tela, céu, terreno, neblina por distância, alcance dos
##    prédios, e avisa os outros sistemas (grupo "dz_dist": cada um chama aplicar_dist() e relê as suas faixas).
##    Roda no começo, quando o jogador troca o nível nas Configurações (main.graficos_mudou) e a cada degrau automático;
##  - no ar a câmera enxerga a ilha inteira; acima de 300 m as árvores e os objetos pequenos não são desenhados;
##  - QUALIDADE AUTOMÁTICA: mede o FPS em janelas de 2 s. Abaixo da meta por duas janelas seguidas desce um degrau
##    (árvores, decoração, sombra, detalhes dos prédios, LOD e, por último, a resolução); com folga por um tempo tenta
##    subir de novo (e espera o dobro se não aguentou). Inimigos e loot nunca entram nisso.
##  - TAXA AUTOMÁTICA (Configurações > Taxa de quadros "Automática", o padrão): começa em 60. Se o aparelho não segura
##    (muito abaixo de 60 em qualquer degrau, ou abaixo de 60 no último degrau), a partida passa para 30: 30 sempre
##    igual fica mais liso que 40-50 variando (cada quadro aparecia por 1, 2 ou 3 batidas da tela) e esquenta menos o
##    celular; com a meta em 30 os degraus voltam a subir. A escolha fica guardada (settings "fps_auto") e a próxima
##    partida já começa em 30. Com muita folga em 30 (cada quadro ocupado bem menos que o tempo de um quadro de 60),
##    testa 60 de novo (uma vez por partida); se não segura, volta para 30 e espera mais partidas antes do próximo
##    teste. Trocar a qualidade começa de novo em 60. No saguão fica sempre 60.
extends Node

const D = preload("res://scripts/distancias.gd")
const GRAF = preload("res://scripts/graficos.gd")
const POSFX = preload("res://scripts/posfx.gd")

var main: Node
var _nos := {}                  # nós do mapa por tipo (uma busca só: o mapa tem dezenas de milhares de nós)
var _feito := {}                # último valor aplicado em cada tipo (não refaz o que não mudou)
var _ar := false
var _props := true
var _cs1 := false               # partida no mapa próprio do Contra Squad (mapa_perfil.gd)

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

# taxa automática
const F_MUITO := 0.75           # abaixo de 75% de 60 (45 FPS) numa janela: muito abaixo
const F_FOLGA_MS := 11.0        # em 30: quadros ocupados até isso (90% deles) = folga para tentar 60
const F_FOLGA_S := 30.0         # segundos seguidos com folga antes de testar 60
const F_TESTE_S := 20.0         # quanto tempo 60 precisa segurar no teste
var _f_ruins := 0
var _f_teste := 0.0             # testando 60: segundos que faltam
var _f_testou := false          # já testou 60 (ou já desceu para 30) nesta partida
var _f_folga := 0.0
var _ocup := PackedFloat32Array()   # ms ocupados de cada quadro da janela (do começo da física ao fim do desenho)
var _q0 := 0
var ocup_ult := 0.0             # ms ocupados da última janela (90% dos quadros ficam abaixo disso; painel de desempenho)
var taxa_trocas := 0            # (teste) quantas vezes a taxa mudou nesta partida

func _ready() -> void:
	_cs1 = load("res://scripts/mapa_perfil.gd").cs1()
	for i in D.AUTO.size():
		_espera.append(D.AUTO_BOAS_S)
	if Game.fps_escolha() <= 0:
		var dec: Dictionary = Game.settings.get("fps_auto", {})
		if int(dec.get("q", -9)) != Game.quality():
			dec = {}                    # trocou a qualidade: começa de novo em 60
		Game.fps_auto_30 = int(dec.get("cap", 60)) == 30
		if Game.fps_auto_30 and int(dec.get("pula", 0)) > 0:
			dec = dec.duplicate()
			dec["pula"] = int(dec.pula) - 1
			Game.settings["fps_auto"] = dec
			Game.save()
		Game.apply_fps()
	get_tree().physics_frame.connect(_q_ini)
	get_tree().process_frame.connect(_q_ini)
	RenderingServer.frame_post_draw.connect(_q_fim)

func _exit_tree() -> void:
	if get_tree().physics_frame.is_connected(_q_ini):
		get_tree().physics_frame.disconnect(_q_ini)
		get_tree().process_frame.disconnect(_q_ini)
	if RenderingServer.frame_post_draw.is_connected(_q_fim):
		RenderingServer.frame_post_draw.disconnect(_q_fim)
	if Game.fps_auto_30:
		Game.fps_auto_30 = false        # saguão em 60
		Game.apply_fps()

## tempo ocupado do quadro: do primeiro passo (física ou processo) até o fim do desenho (sem a espera do limitador)
func _q_ini() -> void:
	if _q0 == 0:
		_q0 = Time.get_ticks_usec()

func _q_fim() -> void:
	if _q0 > 0:
		if _ocup.size() < 512:
			_ocup.append(float(Time.get_ticks_usec() - _q0) / 1000.0)
		_q0 = 0

## tudo de novo (começo da partida, troca de qualidade, degrau automático novo)
func aplicar() -> void:
	var q: int = clampi(int(main.quality), 0, GRAF.NOMES.size() - 1)
	D.q = q
	D.no_ar = _ar
	if D.nivel > D.auto_max():
		D.nivel = D.auto_max()
	var vp := get_viewport()
	# resolução 3D e LOD (no Godot 4.7 a resolução reduzida não some mais com pedaços dos modelos; no 4.3 sumia).
	# Sem MSAA: no modo de desenho do celular ele estraga o rosto (olhos e boca pretos) e o cabelo
	GRAF.aplicar_viewport(vp, D.resolucao(), D.por_q(D.LOD_LIMIAR) * D.auto("lod"))
	# mapa de sombra e borda da sombra (do motor inteiro: só refaz quando o nível muda; refazer a
	# cada pouso travava)
	GRAF.aplicar_global(q)
	# sombra do sol: Baixa sem; Média uma faixa curta; Alta/Ultra duas faixas; Extrema quatro. O degrau automático só
	# encurta a distância (ligar/desligar no meio da partida refaz os shaders)
	var som := D.por_q(D.SOMBRA)
	GRAF.aplicar_sol(main.sun, maxf(12.0, som * D.auto("som")) if som > 0.0 else 0.0, q)
	# brilho do sol, cor e nuvens
	GRAF.aplicar_ambiente(main.env, main.sky_mat, false, q)
	# Ultra/Extrema: nitidez, contraste e vinheta por cima do 3D (posfx.gd); é a 1ª coisa que o ajuste automático tira
	POSFX.ligar(main, q if D.auto("pos") > 0.5 else 0)
	# chão: menos texturas na Baixa, grão fino da Alta para cima, nítido de longe da Ultra para cima
	var mt: String = load("res://scripts/mapa_perfil.gd").mat_terreno()
	var terr = load(mt) if ResourceLoader.exists(mt) else null
	if terr is ShaderMaterial:
		GRAF.aplicar_terreno(terr, q)
	var w = main.get("world")
	if w != null and is_instance_valid(w):
		var mar = w.get("mar_mat")
		if mar is ShaderMaterial:
			GRAF.aplicar_agua(mar, q)
	_predios()
	if not main.ended:
		_neblina()                    # (no fim da partida match_end.gd fecha a neblina: não desfaz)
	get_tree().call_group("dz_dist", "aplicar_dist")

## fim da visão e neblina (no chão ou no ar)
func _neblina() -> void:
	var nb: Array = D.lista_q(D.NEBLINA_AR if _ar else D.NEBLINA)
	var env: Environment = main.env
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0                 # na neblina por distância isto é o máximo (1 = fecha de vez no fim)
	env.fog_depth_curve = 1.0
	env.fog_depth_begin = float(nb[0])
	env.fog_depth_end = float(nb[1])
	var p = main.player
	if p and p.cam:
		p.cam.far = D.por_q(D.VISAO_AR if _ar else D.VISAO)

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
	# mapa próprio do Contra Squad (pequeno, de rodadas, tiro de uma casa na outra): as paredes de dentro aparecem de
	# mais longe, para ninguém ver através de uma casa que a bala não atravessa
	var dentro := D.por_q(D.PREDIO_DENTRO)
	if _cs1:
		dentro = maxf(dentro, D.CS1_DENTRO)
	_faixa("interior", dentro, -1.0)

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
			# as árvores de perto e do meio se mostram sozinhas (arvores.gd põe o meta "filtra" antes de pôr o nó no
			# mapa e ninguém tira): ficam fora da lista
			if not n.has_meta(&"filtra"):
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
			# (as árvores de perto e do meio não estão na lista: arvores.gd mostra só os quadrados com pés na faixa)
			if is_instance_valid(mm):
				(mm as MultiMeshInstance3D).visible = _props
	_auto(dt)

## não mede por um tempo (o quadro fica mais pesado ou mais leve por um motivo que não é a qualidade)
func pausar(s := D.AUTO_PAUSA) -> void:
	_pausa = maxf(_pausa, s)
	_jt = 0.0
	_jn = 0
	_ocup.clear()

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
	if not D.auto_ligado():
		if D.nivel > 0:
			_muda(0)                # desligou o ajuste automático no meio da partida: o nível escolhido inteiro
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
	ocup_ult = _p90(_ocup)
	_ocup.clear()
	if Game.fps_escolha() <= 0 and _taxa_auto(fps, janela):
		return                      # a taxa mudou: esta janela não conta para os degraus
	if _f_teste > 0.0:
		return                      # testando 60: os degraus ficam parados (mede com a mesma imagem)
	if fps < m * D.AUTO_DESCE:
		_boas = 0.0
		_ruins += 1
		if _ruins >= D.AUTO_RUINS and D.nivel < D.auto_max():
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

## taxa automática; true = trocou a taxa agora
func _taxa_auto(fps: float, janela: float) -> bool:
	var ocup := ocup_ult
	if not Game.fps_auto_30:
		var ruim := fps < 60.0 * D.AUTO_DESCE
		if _f_teste > 0.0:
			# testando 60: duas janelas ruins seguidas = não segura
			_f_ruins = _f_ruins + 1 if ruim else 0
			if _f_ruins >= 2:
				_para_30(true)
				return true
			_f_teste -= janela
			if _f_teste <= 0.0:
				_f_teste = 0.0
				Game.settings["fps_auto"] = {"cap": 60, "q": Game.quality(), "falhas": 0, "pula": 0}
				Game.save()
			return false
		var ultimo := D.nivel >= D.auto_max()
		if fps < 60.0 * F_MUITO or (ruim and ultimo):
			_f_ruins += 1
			if _f_ruins >= (2 if ultimo else 3):
				_para_30(false)
				return true
		else:
			_f_ruins = 0
		return false
	# em 30: folga grande por um tempo -> testa 60 (uma vez por partida, e só se não está esperando partidas)
	var dec: Dictionary = Game.settings.get("fps_auto", {})
	if _f_testou or D.nivel > 0 or fps < 30.0 * D.AUTO_SOBE or ocup <= 0.0 or ocup > F_FOLGA_MS \
			or int(dec.get("pula", 0)) > 0:
		_f_folga = 0.0
		return false
	_f_folga += janela
	if _f_folga < F_FOLGA_S:
		return false
	_f_folga = 0.0
	_f_testou = true
	_f_teste = F_TESTE_S
	_f_ruins = 0
	Game.fps_auto_30 = false
	Game.apply_fps()
	taxa_trocas += 1
	pausar(2.0)
	return true

## não segura 60: 30 até o fim da partida (e nas próximas). falhou = era um teste de 60 (espera mais partidas)
func _para_30(falhou: bool) -> void:
	Game.fps_auto_30 = true
	Game.apply_fps()
	taxa_trocas += 1
	_f_teste = 0.0
	_f_ruins = 0
	_f_testou = true
	var dec: Dictionary = Game.settings.get("fps_auto", {})
	var k := int(dec.get("falhas", 0)) + 1 if falhou else 0
	Game.settings["fps_auto"] = {"cap": 30, "q": Game.quality(), "falhas": k, "pula": mini(1 << k, 16) if falhou else 0}
	Game.save()
	# meta nova (30): os degraus podem voltar a subir logo
	_ruins = 0
	_boas = 0.0
	for i in _espera.size():
		_espera[i] = D.AUTO_BOAS_S
	pausar()

static func _p90(a: PackedFloat32Array) -> float:
	if a.size() < 10:
		return 0.0
	var b := a.duplicate()
	b.sort()
	return b[int(b.size() * 0.9)]

func _muda(n: int) -> void:
	D.nivel = clampi(n, 0, D.auto_max())
	trocas += 1
	_ruins = 0
	_boas = 0.0
	aplicar()
	pausar()

## troca de qualidade pelo jogador (Configurações, no meio da partida): volta ao primeiro degrau
func qualidade_mudou() -> void:
	D.nivel = 0
	_ruins = 0
	_boas = 0.0
	for i in _espera.size():
		_espera[i] = D.AUTO_BOAS_S
	# taxa automática: a decisão guardada (60 ou 30) era da qualidade de antes; com a nova começa de novo e, se estava
	# em 30, testa 60 (não segurando, volta para 30 sozinha)
	if Game.fps_escolha() <= 0:
		var dec: Dictionary = Game.settings.get("fps_auto", {})
		if not dec.is_empty() and int(dec.get("q", -9)) != Game.quality():
			Game.settings["fps_auto"] = {}
			Game.save()
		if Game.fps_auto_30:
			Game.fps_auto_30 = false
			Game.apply_fps()
			taxa_trocas += 1
			_f_testou = true
			_f_teste = F_TESTE_S
			_f_ruins = 0
	aplicar()
	pausar()
