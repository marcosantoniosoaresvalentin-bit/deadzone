## DISTÂNCIAS DE DESENHO: um lugar só para regular até onde e com que detalhe cada coisa aparece.
## Quem aplica: scripts/visao.gd (qualidade, mapa, sombras, neblina e a qualidade automática) e cada sistema
## (bots, jogadores da rede, loot, árvores, veículos, vidros, portas, lojas, caixas, base militar), que leem daqui
## quando a partida começa e sempre que a qualidade muda (grupo "dz_dist", função aplicar_dist).
##
## Cada categoria tem quatro faixas, pela distância até a câmera:
##   PERTO   - modelo completo, animação todo quadro, sombra, detalhes;
##   MEIO    - versão simplificada (menos triângulos, animação mais espaçada);
##   LONGE   - bem leve (só a casca, a foto da árvore, o nível mais simples do modelo);
##   FORA    - não desenha (ou só um substituto).
## Os números são o FIM de cada faixa em metros, por qualidade gráfica: [Baixa, Média, Alta, Ultra, Extrema]
## (scripts/graficos.gd tem o resto do que cada nível muda): chegando perto, é ali que a coisa aparece (ou troca para o
## nível de cima).
## HISTERESE: o que apareceu em X só some um pouco depois (X + 2 × margem; loot, portas e caixas: X + margem), então
## andar na fronteira não fica piscando.
## A troca entre os níveis de um modelo (LOD) é do próprio Godot, pelo tamanho do erro na tela (LOD_LIMIAR).
extends RefCounted

const BAIXA := 0
const MEDIA := 1
const ALTA := 2
const ULTRA := 3
const EXTREMA := 4

# ------------------------------------------------------------------------------------------- jogadores
## Inimigos e parceiros (bots e jogadores de verdade): alcance PRÓPRIO, igual em todas as qualidades e nunca
## reduzido pela qualidade automática: no celular fraco os inimigos aparecem tão longe quanto no forte.
## Só muda o desenho: posição, movimento, tiros e rede continuam iguais a qualquer distância.
const JOGADOR_ALCANCE := 400.0
const JOGADOR_MARGEM := 25.0
## com luneta o inimigo longe aparece grande: o alcance cresce junto com o zoom (até o fim da visão)
const JOGADOR_ZOOM := true
## animação (metros, já descontado o zoom da mira): todo quadro até [0], a cada 2 quadros até [1], depois a cada 3
const JOGADOR_ANIM := [45.0, 110.0]
## até aqui sempre animado, mesmo fora da tela (virar a câmera não mostra boneco parado; com sombra ligada a sombra
## dele aparece na tela antes dele)
const JOGADOR_SEMPRE := [70.0, 110.0, 150.0, 180.0, 220.0]
## LOD do corpo: acima de 1 segura o modelo cheio mais longe (reconhecer o inimigo vale mais que triângulos)
const JOGADOR_LOD_BIAS := 4.0

# ------------------------------------------------------------------------------------------------ loot
## LOOT no chão. Longe ele nem existe como objeto 3D (só nos dados); a partir de LOOT_APARECE entra com o
## modelo leve, melhora sozinho chegando perto (níveis feitos por tools/loot_lod.gd) e a menos de LOOT_ORIGINAL é
## sempre o modelo original. Some de novo em LOOT_APARECE + LOOT_MARGEM.
const LOOT_APARECE := [45.0, 60.0, 80.0, 100.0, 120.0]
const LOOT_MARGEM := 15.0
const LOOT_ORIGINAL := [4.0, 6.0, 8.0, 10.0, 12.0]
## andando ou dirigindo, o loot à frente aparece como se você já estivesse este tanto de segundos adiante
const LOOT_ANTECIPA := 1.2
## itens novos por quadro (os mais perto primeiro): nunca uma leva grande de uma vez
const LOOT_POR_QUADRO := 4
## escondido atrás de parede só a partir daqui; mais perto fica sempre desenhado (entrar numa casa nunca mostra
## item "nascendo" na sua frente)
const LOOT_OCULTA_DE := 14.0

# ---------------------------------------------------------------------------------------------- prédios
## perto: interiores; meio: detalhes (molduras, grades, beiradas); longe: paredes de dentro (têm colisão: só o
## desenho some); fora disso: só a casca de fora, na versão mais leve. O Godot mede até o CENTRO de cada pedaço de
## 64 m, então tudo a menos de "alcance - 45 m" aparece sempre.
const PREDIO_DENTRO := [45.0, 70.0, 100.0, 130.0, 160.0]
## no mapa próprio do Contra Squad (pequeno e fechado) as paredes de dentro aparecem pelo menos até aqui
const CS1_DENTRO := 120.0
const PREDIO_DETALHE := [120.0, 200.0, 300.0, 400.0, 500.0]
const PREDIO_PAREDES := [260.0, 420.0, 600.0, 800.0, 1000.0]
const PREDIO_FORA := [700.0, 1500.0, 1500.0, 2000.0, 2600.0]
const PREDIO_FORA_AR := 1500.0          # no avião / caindo: as cidades inteiras
## LOD da casca: na Baixa troca para as versões leves (tools/predios_leves.gd) mais cedo
const PREDIO_LOD_BIAS := [0.3, 1.0, 1.0, 1.5, 2.0]
const PREDIO_MARGEM := 10.0
## sombra dos prédios (malhas só de sombra): na Baixa não há sombra, então nem ficam na memória (~44 MB)
const PREDIO_SOMBRA := [0.0, 230.0, 230.0, 300.0, 350.0]

# ---------------------------------------------------------------------------------------------- setores
## SETORES DO MAPA (scripts/setores.gd): os detalhes dos prédios (PREDIO_DETALHE) e as malhas de sombra
## (PREDIO_SOMBRA) só ficam na memória perto da câmera. Entram SETOR_PREPARA metros antes do alcance (ninguém vê
## chegar) e saem SETOR_MARGEM metros depois disso (andar na divisa não fica tirando e pondo).
const SETOR_PREPARA := 150.0
const SETOR_MARGEM := 120.0
## andando, dirigindo ou caindo: prepara também onde a câmera vai estar daqui a tantos segundos
const SETOR_ANTECIPA := 3.0
## de quanto em quanto tempo refaz a conta (s) e quantas camadas tira da memória por quadro, no máximo
const SETOR_CONTA := 0.25
const SETOR_SAI_POR_QUADRO := 2

# -------------------------------------------------------------------------------------------- vegetação
## árvores: perto = tronco inteiro e copa de placas, meio = tronco grosso e copa, longe = a foto (duas placas)
const ARVORE := [[16.0, 75.0, 560.0], [26.0, 75.0, 750.0], [26.0, 90.0, 900.0], [30.0, 100.0, 1000.0], [40.0, 130.0, 1300.0]]
## árvores do nível meio também fazem sombra (Alta para cima; saem no 2º degrau automático). Antes só as de perto (até
## 26 m): a sombra longa da Alta não tinha árvore nenhuma para mostrar e o campo ficava igual ao da Média
const ARVORE_SOMBRA_MEIO := [false, false, true, true, true]

# --------------------------------------------------------------------------------------------- veículos
## [detalhe (peças miúdas: retrovisor, farol, alavancas), fim (some)] por qualidade; parado ou andando, de qualquer jogador.
## Rodas e o resto vão até o fim (na luneta um carro sem roda apareceria)
const VEICULO := {
	"buggy": [[220.0, 560.0], [320.0, 700.0], [420.0, 800.0], [520.0, 1000.0], [630.0, 1200.0]],
	"moto": [[160.0, 480.0], [250.0, 600.0], [320.0, 700.0], [400.0, 880.0], [480.0, 1050.0]],
	"heli": [[400.0, 900.0], [700.0, 1500.0], [900.0, 1500.0], [1100.0, 1900.0], [1350.0, 2250.0]],
	"planador": [[350.0, 800.0], [600.0, 1200.0], [800.0, 1200.0], [1000.0, 1500.0], [1200.0, 1800.0]],
}
const VEICULO_MARGEM := 20.0

# ----------------------------------------------------------------------------------------- objetos do mapa
## portas: as de entrada são um desenho só para o mapa inteiro (2 chamadas de desenho, sempre); as de dentro só perto
## do jogador (num conjunto de 192): aparecem até aqui e somem com OBJETO_MARGEM a mais
const PORTA_DENTRO := [36.0, 40.0, 50.0, 60.0, 70.0]
## vidros das janelas (pedaços de 64 m)
const VIDRO := [170.0, 230.0, 300.0, 400.0, 500.0]
## decoração: base militar (destroços, portões, cancelas), lojinhas do mapa, caixas de quem morreu (a caixa só vira
## objeto 3D até aqui: longe ela fica só nos dados)
const DECOR := [300.0, 600.0, 800.0, 1000.0, 1200.0]
const LOJA := [350.0, 700.0, 900.0, 1100.0, 1300.0]
const CAIXA := [140.0, 160.0, 200.0, 240.0, 280.0]
const OBJETO_MARGEM := 15.0

# ---------------------------------------------------------------------------------------- visão e sombras
## resolução 3D (a interface fica sempre cheia). Acima de 1 (Ultra e Extrema) desenha maior e reduz: bordas lisas (o modo de
## desenho do celular não tem outro anti-serrilhado que preste); é a primeira coisa que sai no ajuste automático
const RESOLUCAO := [0.7, 0.9, 1.0, 1.25, 1.5]
const VISAO := [560.0, 1200.0, 2200.0, 2600.0, 3000.0]   # fim da visão no chão
const VISAO_AR := [2400.0, 3300.0, 3300.0, 3300.0, 3300.0]   # no avião / caindo (ilha menor: do caminho do avião a terra mais longe fica a ~2950 m)
## neblina por distância [começo, fim]: limpa até o começo e fecha de vez no fim da visão (esconde o corte sem esconder
## ninguém). Antes era neblina exponencial, que começa colada na câmera: na Baixa um inimigo a 200 m ficava 57% coberto e
## a 400 m 81%; agora até o alcance dos jogadores (400 m) a imagem fica limpa em todas as qualidades. O modo da neblina
## é escolhido uma vez só, quando a partida é montada (trocar o modo no meio refaz os shaders e trava).
const NEBLINA := [[400.0, 560.0], [300.0, 1200.0], [300.0, 2200.0], [400.0, 2600.0], [500.0, 3000.0]]
const NEBLINA_AR := [[500.0, 2400.0], [600.0, 3300.0], [600.0, 3300.0], [600.0, 3300.0], [600.0, 3300.0]]
## erro máximo (pontos da tela) antes de trocar para um nível mais leve do modelo
const LOD_LIMIAR := [6.0, 2.0, 0.7, 0.5, 0.35]
## sombra do sol: 0 = sem; Média uma faixa só, perto; Alta e Ultra duas faixas; Extrema quatro (graficos.gd SOMBRA_MODO)
const SOMBRA := [0.0, 45.0, 110.0, 150.0, 200.0]

# --------------------------------------------------------------------------------- qualidade automática
## Na partida o jogo mede o FPS. Abaixo da meta por um tempo, desce um degrau; com folga por mais tempo, tenta
## subir de novo (e espera o dobro se não aguentou). Cada degrau multiplica, por cima da qualidade escolhida:
##   veg: alcance das árvores (média e longa) | obj: decoração, vidros, lojas, caixas, portas de entrada, veículos
##   som: distância da sombra do sol          | det: detalhes e paredes de dentro dos prédios
##   lod: limiar do LOD (modelos de longe mais leves) | res: resolução 3D (só nos últimos degraus)
##   pos: 1 = pós de tela ligado (posfx.gd: nitidez, contraste e vinheta do Ultra/Extrema); é a primeira coisa a sair
##        (custa a tela inteira e sai sem travar)
## A sombra só encurta, nunca desliga sozinha: ligar/desligar a sombra no meio da partida refaz os shaders (trava).
## Ultra e Extrema descem no máximo até AUTO_MAX (continuam com a cara do nível: sombra suave, brilho, cor); se ainda
## faltar fôlego, entra a taxa automática (60 -> 30). Desligado nas Configurações ("Ajuste automático dos gráficos"),
## fica sempre no primeiro degrau.
## Inimigos (JOGADOR_*) e loot nunca entram aqui.
const AUTO := [
	{"veg": 1.0, "obj": 1.0, "som": 1.0, "det": 1.0, "lod": 1.0, "res": 1.0, "pos": 1.0},
	{"veg": 0.85, "obj": 0.85, "som": 0.75, "det": 1.0, "lod": 1.3, "res": 1.0, "pos": 0.0},
	{"veg": 0.7, "obj": 0.7, "som": 0.5, "det": 0.85, "lod": 1.7, "res": 1.0, "pos": 0.0},
	{"veg": 0.55, "obj": 0.6, "som": 0.35, "det": 0.75, "lod": 2.2, "res": 0.93, "pos": 0.0},
	{"veg": 0.45, "obj": 0.5, "som": 0.25, "det": 0.65, "lod": 2.8, "res": 0.86, "pos": 0.0},
]
## último degrau de cada nível [Baixa, Média, Alta, Ultra, Extrema]
const AUTO_MAX := [4, 4, 4, 3, 2]
## resolução 3D mínima (fração da tela), mesmo no último degrau da Baixa
const RESOLUCAO_MIN := 0.6
const AUTO_DESCE := 0.88        # FPS abaixo de 88% da meta numa janela: janela ruim
const AUTO_SOBE := 0.97         # acima de 97% da meta: janela boa
const AUTO_JANELA := 2.0        # segundos de cada medida
const AUTO_RUINS := 2           # janelas ruins seguidas para descer um degrau
const AUTO_BOAS_S := 14.0       # segundos bons seguidos para tentar subir (dobra a cada volta, até AUTO_BOAS_MAX)
const AUTO_BOAS_MAX := 112.0
const AUTO_PAUSA := 4.0         # depois de pousar, entrar em veículo, trocar qualidade... espera antes de medir

# ------------------------------------------------------------------------------------- estado da partida
## qualidade escolhida (0 Baixa, 1 Média, 2 Alta, 3 Ultra, 4 Extrema) e degrau da qualidade automática: visao.gd atualiza
static var q := 0
static var nivel := 0
static var no_ar := false

static func auto(chave: String) -> float:
	return float((AUTO[clampi(nivel, 0, AUTO.size() - 1)] as Dictionary)[chave])

## ajuste automático ligado (Configurações > "Ajuste automático dos gráficos", padrão ligado)
static func auto_ligado() -> bool:
	return bool(Game.settings.get("graf_auto", true))

## último degrau do nível atual
static func auto_max() -> int:
	return mini(int(AUTO_MAX[clampi(q, 0, AUTO_MAX.size() - 1)]), AUTO.size() - 1)

## valor de uma tabela [começo, fim] / lista por nível, sem estourar o índice
static func lista_q(t: Array) -> Array:
	return t[clampi(q, 0, t.size() - 1)] as Array

## valor da tabela [Baixa, Média, Alta, Ultra, Extrema] na qualidade atual
static func por_q(t: Array) -> float:
	return float(t[clampi(q, 0, t.size() - 1)])

## luzes que acendem na hora (clarão do tiro, granada, fogo, veículo explodindo ou pegando fogo): da Média para
## cima. Cada material perto de uma luz dessas vira outro programa de shader (o celular montava na hora, no meio da
## briga) e cada pixel iluminado custa mais. Na Baixa o clarão, o fogo e a explosão continuam aparecendo, só não
## iluminam em volta.
static func luz_efeito() -> bool:
	return q >= 1

## fim de faixa de um objeto/decoração na qualidade atual, com o degrau automático
static func objeto(t: Array) -> float:
	return por_q(t) * auto("obj")

## alcance dos jogadores com o zoom da mira (1 = sem zoom), até o fim da visão
static func jogador_alcance(zoom := 1.0) -> float:
	var a := JOGADOR_ALCANCE
	if JOGADOR_ZOOM and zoom > 1.01:
		a = minf(JOGADOR_ALCANCE * zoom, por_q(VISAO_AR if no_ar else VISAO))
	return a

## zoom da câmera (1 = sem zoom; luneta de 4x dá perto de 4): o mesmo objeto aparece tantas vezes maior.
## A câmera normal do jogo tem 70° (player.gd): com ela o zoom é 1 e o inimigo aparece em JOGADOR_ALCANCE certinho.
const FOV_NORMAL := 70.0
static func zoom_de(cam: Camera3D) -> float:
	if cam == null or cam.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return 1.0
	return maxf(1.0, tan(deg_to_rad(FOV_NORMAL * 0.5)) / tan(deg_to_rad(maxf(1.0, cam.fov) * 0.5)))

## faixas das árvores [curta, média, longa] com o degrau automático (a curta não muda: é a de perto)
static func arvore_sombra_meio() -> bool:
	return bool(ARVORE_SOMBRA_MEIO[clampi(q, 0, ARVORE_SOMBRA_MEIO.size() - 1)]) and nivel <= 1

## resolução 3D do nível com o degrau automático (o que passa de 1 sai já no 1º degrau)
static func resolucao() -> float:
	var r := por_q(RESOLUCAO)
	if nivel >= 1:
		r = minf(r, 1.0)
	return maxf(RESOLUCAO_MIN, r * auto("res"))

static func arvore() -> Array:
	var f := ARVORE[clampi(q, 0, ARVORE.size() - 1)] as Array
	var v := auto("veg")
	var c := float(f[0])
	var m := maxf(c + 10.0, float(f[1]) * v)
	var l := maxf(m + 40.0, float(f[2]) * v)
	return [c, m, l]

## [detalhe, fim] de um tipo de veículo
static func veiculo(tipo: String) -> Array:
	var t: Array = VEICULO.get(tipo, VEICULO.buggy)
	var f: Array = t[clampi(q, 0, t.size() - 1)]
	var o := auto("obj")
	return [float(f[0]) * o, float(f[1]) * maxf(o, 0.75)]

## faixas de um veículo: peças miúdas (caixa menor que VEICULO_MIUDO) até o detalhe, o resto até o fim
const VEICULO_MIUDO := 0.6
static func veiculo_faixa(no: Node, tipo: String) -> void:
	var f := veiculo(tipo)
	var gs: Array = no.find_children("*", "GeometryInstance3D", true, false)
	for g in gs:
		var gi := g as GeometryInstance3D
		var tam := gi.get_aabb().size.length() * gi.global_transform.basis.get_scale().x if gi.is_inside_tree() else 9.0
		_gi(gi, float(f[0]) if tam < VEICULO_MIUDO else float(f[1]), VEICULO_MARGEM, 0.0)

## O Godot, com margem, mostra o objeto quando ele chega a "fim - margem" e só esconde depois de "fim + margem".
## Aqui todo número de distância é ONDE APARECE: o fim que vai para o Godot é alcance + margem (aparece no alcance e
## some um pouco depois, em alcance + 2 × margem: andar na divisa não fica piscando).
static func fim_godot(alcance: float, margem: float) -> float:
	return alcance + margem if alcance > 0.0 else 0.0

## põe o fim de faixa (com a margem de histerese) em todas as malhas debaixo de um nó
static func faixa(no: Node, fim: float, margem: float, comeco := 0.0) -> void:
	if no is GeometryInstance3D:
		_gi(no as GeometryInstance3D, fim, margem, comeco)
	for g in no.find_children("*", "GeometryInstance3D", true, false):
		_gi(g as GeometryInstance3D, fim, margem, comeco)

static func _gi(g: GeometryInstance3D, fim: float, margem: float, comeco: float) -> void:
	g.visibility_range_begin = comeco
	g.visibility_range_end = fim_godot(fim, margem)
	g.visibility_range_end_margin = margem
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
