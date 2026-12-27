## QUALIDADE GRÁFICA: os 5 níveis (0 Baixa · 1 Média · 2 Alta · 3 Ultra · 4 Extrema) e tudo o que cada um muda na
## imagem. Um lugar só para a tabela; quem desenha 3D chama as funções daqui. Trocar nas Configurações muda a imagem NA
## HORA (por trás da tela de Configurações, que é opaca):
##   - saguão (lobby.gd), ilha de espera (espera.gd) e partida (main.gd -> visao.gd; vale para BR, treino, Contra Squad
##     e salinha) entram no grupo GRUPO e refazem tudo em graficos_mudou();
##   - telas com vitrine 3D própria (vestuário/armas, caixa, mochila) leem o nível quando abrem;
##   - até onde cada coisa aparece na partida (prédios, árvores, loot, visão, sombra) fica em distancias.gd, com as
##     mesmas 5 posições.
## O que é do motor inteiro (tamanho do mapa de sombra, filtro da borda da sombra) vale para todas as telas ao mesmo
## tempo: aplicar_global() guarda o último valor e só refaz quando muda (refazer o mapa custa).
## No modo de desenho do jogo (compatibilidade, o que roda em todo celular) funcionam e aparecem (medido): sombra
## (distância, faixas, filtro, tamanho do mapa), brilho, cor, resolução 3D, nuvens, detalhe e nitidez do chão,
## distâncias e LOD, e o pós de tela do Ultra/Extrema (posfx.gd: nitidez, contraste e vinheta). Não existem nele ou não
## aparecem: FXAA/TAA, reflexo de tela, luz volumétrica, cor da neblina pelo céu, e a oclusão de ambiente fica invisível
## na distância normal (custa até 23% e só aparece no contato com força alta): por isso nenhum nível usa.
## ATENÇÃO (medido): o sol com sombra é somado num passe à parte e clareia o que está ao sol (muito mais quando a imagem
## não passa pelo pós-processamento). Por isso a partida, o saguão e a ilha passam sempre pelo pós (cor neutra ligada)
## e, sem sombra (Baixa), o sol ganha SOL_SEM_SOMBRA de energia para o chão ao sol não ficar mais escuro que nos outros.
## Uso: const GRAF = preload("res://scripts/graficos.gd")   (sem class_name: o pacote de atualização não registra classes)
extends RefCounted

const NOMES := ["Baixa", "Média", "Alta", "Ultra", "Extrema"]
const BAIXA := 0
const MEDIA := 1
const ALTA := 2
const ULTRA := 3
const EXTREMA := 4
const GRUPO := "dz_graf"          # quem refaz na hora implementa func graficos_mudou()

## o que aparece embaixo da escolha nas Configurações
const DESCRICAO := [
	"Mais leve: sem sombras, visão mais curta e menos detalhes. Para celulares fracos.",
	"Sombras de perto, nuvens e mais detalhes nos prédios e nas árvores.",
	"Sombras suaves e longas (das árvores também), chão mais detalhado e brilho do sol.",
	"Sombras bem suaves, imagem mais nítida, nuvens realistas e visão mais longa. Pede um celular forte.",
	"Tudo no máximo: imagem mais lisa e nítida, sombras e visão até o horizonte. Pode esquentar o celular.",
]

# ------------------------------------------------------------------------------- motor inteiro (todas as telas)
## mapa de sombra do sol (lado, pixels): maior = sombra mais nítida. 8192 seriam 128 MB de vídeo: não
const ATLAS := [2048, 2048, 4096, 4096, 4096]
## borda da sombra: dura (1 leitura) / suave (5 leituras) / bem suave (13 leituras). Dura só na Baixa (que nem tem
## sombra do sol): na Média ela saía em quadradinhos
const FILTRO := [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
	RenderingServer.SHADOW_QUALITY_SOFT_HIGH]

# ----------------------------------------------------------------------------------------- ambiente (cada tela)
## brilho em volta do que é muito claro (sol, céu, metal ao sol): [intensidade, espalhamento, a partir de]
const BRILHO := [[], [], [0.5, 0.05, 1.0], [0.6, 0.07, 0.95], [0.7, 0.09, 0.9]]
## cor: [contraste, saturação]. Quase sem saturar: a grama da Alta já é viva e saturar mais deixa cara de desenho
## (o realismo dos níveis altos vem da sombra, do céu, da nitidez e do contraste)
const COR := [[], [1.04, 1.02], [1.06, 1.03], [1.08, 1.03], [1.1, 1.04]]
## céu (map/shaders/sky.gdshader): 0 sem nuvens, 1 nuvens simples, 2 nuvens com camadas, sombra embaixo e borda
## iluminada, 3 nuvens com forma e luz medida até o sol + névoa no horizonte, 4 o mesmo mais caprichado e com cirros
const NUVENS := [0, 1, 2, 3, 4]
## faixas da sombra do sol (partida e ilha): perto nítida, longe mais suave. -1 = sem sombra. Uma faixa só (Média
## antiga) espalhava o mapa pela distância inteira: a sombra do personagem virava quadrados descolados do pé
const SOMBRA_MODO := [-1, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
	DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS]
## terreno: "lite" (menos texturas) e "hi" (grão fino perto da câmera); a partir de NITIDO_DE o chão usa a versão do
## shader com filtro anisotrópico (nítido de longe, visto de lado)
const TERRENO_LITE := [true, false, false, false, false]
const TERRENO_HI := [false, false, true, true, true]
const NITIDO_DE := ULTRA

## mar da partida (map/shaders/water.gdshader): Alta = 3ª camada de ondinhas e reflexo do céu pelo ângulo; Ultra e
## Extrema = também água rasa clara e espuma na beira. Cada lista vira #define numa cópia do shader
const AGUA := [[], [], ["AGUA_ALTA"], ["AGUA_ALTA", "AGUA_ULTRA"], ["AGUA_ALTA", "AGUA_ULTRA"]]

# ---------------------------------------------------------------------------------------------- por lugar
## resolução 3D (1 = a da tela; acima de 1 desenha maior e reduz: bordas lisas, inclusive folhas, alambrado e capim).
## É o único anti-serrilhado que presta no celular (ver aplicar_viewport). A partida usa distancias.gd RESOLUCAO (por
## causa do ajuste automático)
## (saguão na Alta 1: o fundo pintado passa pela mesma resolução e reduzir de 1,25 deixava ele mole; da Ultra para cima
## o pós de tela devolve a nitidez)
const ESCALA_SAGUAO := [1.0, 1.0, 1.0, 1.5, 2.0]
const ESCALA_ILHA := [1.0, 1.0, 1.0, 1.25, 1.5]
## maior lado da imagem 3D com escala acima de 1: há celulares que não passam de 4096
const LADO_MAX := 4096.0
## LOD (erro máximo em pontos da tela antes de trocar para a versão leve do modelo). Fica na tela de cima de uma cena
## para a outra: cada lugar põe o seu (o saguão herdava o da última partida)
const LOD_SAGUAO := [1.0, 1.0, 0.7, 0.5, 0.3]
const LOD_ILHA := [3.0, 1.5, 1.0, 0.6, 0.4]
## sombra do sol na ilha (metros); Baixa sem
const SOMBRA_ILHA := [0.0, 70.0, 90.0, 110.0, 130.0]
## sol sem sombra (Baixa): energia a mais para o que está ao sol ficar com o mesmo brilho dos níveis com sombra (ver o
## começo). Multiplica a energia que a cena pôs (Deserto, fim da partida): aplicar_sol só troca o fator quando ele muda.
## Medido nas fotos: com 1,8 a luz média da Baixa fica igual à dos outros níveis (campo, cidade e ilha)
const SOL_SEM_SOMBRA := 1.8

# ------------------------------------------------------------------------------------------------- estado
static var _glob := []

## nível escolhido (Configurações; Automática = Baixa no celular, Alta no computador)
static func q() -> int:
	return clampi(Game.quality(), 0, NOMES.size() - 1)

## valor da tabela no nível (qq < 0 = o escolhido)
static func de(t: Array, qq := -1):
	return t[clampi(q() if qq < 0 else qq, 0, t.size() - 1)]

static func nome(qq := -1) -> String:
	return String(de(NOMES, qq))

## Configurações > "Ajuste automático dos gráficos": na partida, com o FPS abaixo da meta, diminui distâncias e detalhes
## aos poucos (e volta quando melhora). Desligado: o nível escolhido vale sempre
static func auto_ligado() -> bool:
	return bool(Game.settings.get("graf_auto", true))

## o que é do motor inteiro: tamanho do mapa de sombra e filtro da sombra. filtro_min: a tela quer pelo menos esse
## filtro (o saguão: sombra dura no personagem vira mancha na roupa)
static func aplicar_global(qq := -1, filtro_min := -1) -> void:
	var g := [int(de(ATLAS, qq)), maxi(int(de(FILTRO, qq)), filtro_min)]
	if g == _glob:
		return
	_glob = g
	RenderingServer.directional_shadow_atlas_set_size(g[0], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(g[1])

## viewport de cima (ou de uma vitrine): resolução 3D, LOD e sem MSAA. No Android o motor faz o MSAA por outro caminho
## (extensão do celular) em que a profundidade pode não valer (0.88.0: olhos e boca pretos, roupa errada) e, com
## escala/brilho/cor/fundo de tela, cria um framebuffer novo a cada quadro (a memória cresce). O FXAA do motor
## não existe neste modo de desenho. Quem alisa é a escala acima de 1 (ESCALA_*, distancias.gd RESOLUCAO); o PC fica
## igual ao celular (as fotos de teste mostram o que o jogador vê)
static func aplicar_viewport(vp: Viewport, escala: float, lod: float) -> void:
	if vp == null:
		return
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	if escala > 1.0:
		var tam: Vector2 = vp.get_texture().get_size() if vp.get_texture() else Vector2.ONE
		escala = clampf(LADO_MAX / maxf(1.0, maxf(tam.x, tam.y)), 1.0, escala)
	if absf(vp.scaling_3d_scale - escala) > 0.001:
		vp.scaling_3d_scale = escala
	vp.mesh_lod_threshold = lod
	vp.msaa_3d = Viewport.MSAA_DISABLED

## brilho, cor e nuvens de um Environment. Não mexe em cor do céu, energia, neblina (o Deserto, o fim da partida e a
## luneta da ilha mexem nelas). sempre_pos: a cor fica ligada (neutra) mesmo sem efeito, para a imagem passar sempre
## pelo pós e o brilho não mudar de um nível para o outro
static func aplicar_ambiente(env: Environment, ceu: ShaderMaterial = null, sempre_pos := false, qq := -1) -> void:
	if env == null:
		return
	var b: Array = de(BRILHO, qq)
	env.glow_enabled = not b.is_empty()
	if not b.is_empty():
		env.glow_intensity = float(b[0])
		env.glow_bloom = float(b[1])
		env.glow_hdr_threshold = float(b[2])
	var c: Array = de(COR, qq)
	env.adjustment_enabled = sempre_pos or not c.is_empty()
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = float(c[0]) if not c.is_empty() else 1.0
	env.adjustment_saturation = float(c[1]) if not c.is_empty() else 1.0
	env.ssao_enabled = false                           # (não aparece neste modo de desenho e custa: ver o começo)
	if ceu:
		var n := int(de(NUVENS, qq))
		var atual = ceu.get_shader_parameter("nuvens")
		if atual == null or int(atual) != n:
			ceu.set_shader_parameter("nuvens", n)       # mudar o céu refaz a luz ambiente: só quando muda

## sombra do sol: distância (0 = sem sombra) e faixas do nível. Sem sombra o sol fica SOL_SEM_SOMBRA mais forte
static func aplicar_sol(sol: DirectionalLight3D, distancia: float, qq := -1) -> void:
	if sol == null:
		return
	var f := SOL_SEM_SOMBRA if distancia <= 0.0 else 1.0
	var f0 := float(sol.get_meta(&"graf_sol", 1.0))
	if absf(f - f0) > 0.001:
		sol.light_energy *= f / f0                 # só o fator: a energia da cena (Deserto, fim da partida) fica
		sol.set_meta(&"graf_sol", f)
	sol.shadow_enabled = distancia > 0.0
	if distancia > 0.0:
		var m := int(de(SOMBRA_MODO, qq))
		if m >= 0:
			sol.directional_shadow_mode = m
		sol.directional_shadow_max_distance = distancia
		sol.directional_shadow_blend_splits = m != DirectionalLight3D.SHADOW_ORTHOGONAL
		# a 1ª faixa tem tamanho fixo em metros (o personagem fica a ~4 m da câmera: a sombra dele e do que está perto
		# sai nítida em qualquer distância de sombra); 4 faixas: 8 m, 25 m, 70 m e a última pega as árvores de longe
		var quatro := m == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		if quatro:
			sol.directional_shadow_split_1 = clampf(8.0 / distancia, 0.03, 0.2)
			sol.directional_shadow_split_2 = clampf(25.0 / distancia, sol.directional_shadow_split_1 + 0.05, 0.45)
			sol.directional_shadow_split_3 = clampf(70.0 / distancia, sol.directional_shadow_split_2 + 0.1, 0.7)
		else:
			sol.directional_shadow_split_1 = clampf(12.0 / distancia, 0.1, 0.4)

## material do terreno: lite/hi e, do NITIDO_DE para cima, a versão do shader com filtro anisotrópico (o chão é o que
## mais aparece visto de lado; no modo de compatibilidade só a textura marcada como anisotrópica fica nítida de longe)
static var _shader_nitido := {}
static func aplicar_terreno(mat: Material, qq := -1) -> void:
	var sm := mat as ShaderMaterial
	if sm == null or sm.shader == null:
		return
	sm.set_shader_parameter("lite", bool(de(TERRENO_LITE, qq)))
	sm.set_shader_parameter("hi", bool(de(TERRENO_HI, qq)))
	var lv := q() if qq < 0 else qq
	var orig: Shader = sm.get_meta(&"shader_orig") if sm.has_meta(&"shader_orig") else sm.shader
	var quer: Shader = _nitido(orig) if lv >= NITIDO_DE else orig
	if quer and sm.shader != quer:
		if not sm.has_meta(&"shader_orig"):
			sm.set_meta(&"shader_orig", orig)
		sm.shader = quer

## mar: a cópia do shader com os #define do nível (AGUA); o material guarda o original em "shader_orig"
static func aplicar_agua(mat: Material, qq := -1) -> void:
	var sm := mat as ShaderMaterial
	if sm == null or sm.shader == null:
		return
	var orig: Shader = sm.get_meta(&"shader_orig") if sm.has_meta(&"shader_orig") else sm.shader
	var quer := variante(orig, de(AGUA, qq))
	if quer and sm.shader != quer:
		if not sm.has_meta(&"shader_orig"):
			sm.set_meta(&"shader_orig", orig)
		sm.shader = quer

## cópia de um shader com #define logo depois do "shader_type ...;" (feita uma vez por shader e lista; lista vazia =
## o próprio shader)
static var _variantes := {}
static func variante(orig: Shader, defs: Array) -> Shader:
	if orig == null or defs.is_empty():
		return orig
	var k := (orig.resource_path if orig.resource_path != "" else str(orig.get_instance_id())) + "#" + ",".join(defs)
	if _variantes.has(k):
		return _variantes[k]
	var src := orig.code
	var fim := src.find(";", src.find("shader_type")) + 1
	var linhas := ""
	for d in defs:
		linhas += "\n#define " + String(d)
	var s := Shader.new()
	s.code = src.substr(0, fim) + linhas + src.substr(fim)
	_variantes[k] = s
	return s

## cópia do shader com as texturas filtradas de forma anisotrópica (feita uma vez por shader)
static func _nitido(orig: Shader) -> Shader:
	if orig == null:
		return null
	var k := orig.resource_path if orig.resource_path != "" else str(orig.get_instance_id())
	if _shader_nitido.has(k):
		return _shader_nitido[k]
	var src := orig.code
	var rx := RegEx.create_from_string("filter_(linear|nearest)_mipmap(?!_anisotropic)")
	var novo := rx.sub(src, "filter_$1_mipmap_anisotropic", true)
	var s := orig
	if novo != src:
		s = Shader.new()
		s.code = novo
	_shader_nitido[k] = s
	return s

## o jogador trocou o nível: o que é do motor na hora e cada tela refaz o seu (fora deste quadro)
static func mudou() -> void:
	aplicar_global()
	var t := Game.tree()
	if t:
		t.call_group_flags(SceneTree.GROUP_CALL_DEFERRED, GRUPO, "graficos_mudou")
