## PERFIL DO MAPA DA PARTIDA: a Ilha Zona Morta (4 × 4 km, 100 jogadores) ou o Deserto Rubro (2 × 2 km, 50 jogadores).
## Um lugar só com o que muda de um mapa para o outro. Os sistemas da partida (blocos, zona, avião, bots, passos, loot,
## portas, vidros, veículos, lojinhas, minimapa, luz) perguntam aqui; na Ilha tudo continua com os valores de sempre
## (cada sistema guarda os da Ilha e só troca quando o perfil é o Deserto).
## O Deserto é só do Battle Royale (Clássico e Ranqueada): o Contra Squad, o treino e a ilha de espera não mudam.
extends RefCounted

const ILHA := "Ilha Zona Morta"
const DESERTO := "Deserto Rubro"
const PACOTE_ILHA := "mapa:ilha"
const PACOTE_DESERTO := "mapa:deserto"

static var id := "ilha"

## mapa de um modo + nome escolhido (lobby, equipe, fila, carregamento)
static func de(tab: String, mapa: String) -> String:
	return "deserto" if tab == "br" and mapa == DESERTO else "ilha"

## decide o mapa da partida que vai começar: o modo e o mapa escolhidos (ou os da partida da equipe, que valem mais).
## --deserto (computador, testes) força o Deserto no Battle Royale.
static func definir() -> String:
	var a := Game.args()
	if "--deserto" in a:
		Game.sel.tab = "br"
		Game.sel.map = DESERTO
	var tab := String(Game.sel.get("tab", "br"))
	var mapa := String(Game.sel.get("map", ""))
	var mi = Game.sel.get("match", {})
	if mi is Dictionary and (mi as Dictionary).has("tab") and ((mi as Dictionary).get("m", []) as Array).size() > 1:
		tab = String(mi.get("tab", tab))
		mapa = String(mi.get("map", mapa))
	if "--treino" in a or "--contra" in a:
		tab = "tr"
	id = de(tab, mapa)
	return id

static func deserto() -> bool:
	return id == "deserto"

## pasta dos arquivos do mapa (blocos, materiais, loot, portas, vidros, escadas, chão dos passos)
static func pasta() -> String:
	return "res://map_deserto/" if deserto() else "res://map/"

static func pacote() -> String:
	return PACOTE_DESERTO if deserto() else PACOTE_ILHA

## material do terreno (a qualidade troca o detalhe dele: visao.gd)
static func mat_terreno() -> String:
	return pasta() + ("mats/terreno.tres" if deserto() else "mats/terrain.tres")

## materiais da porta e da maçaneta (doors.gd, aquecer.gd)
static func mat_porta() -> String:
	return pasta() + ("mats/porta.tres" if deserto() else "mats/m_0.tres")

static func mat_macaneta() -> String:
	return pasta() + ("mats/macaneta.tres" if deserto() else "mats/m_1.tres")

## vidros das janelas (glass.gd): [vidro comum, vitrine]
static func mats_vidro() -> Array:
	if deserto():
		return [pasta() + "mats/vidro.tres", pasta() + "mats/vidro2.tres"]
	return [pasta() + "mats/m_13.tres", pasta() + "mats/m_52.tres"]

## centro e raio da área de jogo (fora dela o vento do paraquedas leva de volta: player.gd)
static func centro() -> Vector2:
	return Vector2(0.0, 20.0) if deserto() else Vector2(-19.0, -31.0)

static func raio() -> float:
	return 1050.0 if deserto() else 1700.0

## código do chão (steps.gd) que é "mar": na Ilha a água funda; no Deserto as montanhas de fora da área de jogo
## (o lago do oásis é raso, dá para andar nele)
static func codigo_mar() -> int:
	return 13 if deserto() else 12

## jogadores na partida (você + bots / gente de verdade)
static func jogadores() -> int:
	return 50 if deserto() else 100

## onde o jogador aparece sem avião (testes --noplane) e o centro dos bots no chão
static func spawn() -> Vector2:
	return Vector2(-470.0, 60.0) if deserto() else Vector2(250.0, -400.0)

## ZONA do Deserto (zone.gd): mapa menor, fases mais curtas (≈13 min no total, a Ilha tem ≈17)
const ZONA_DESERTO := {
	"c": Vector2(0.0, 20.0), "r0": 1150.0, "final_r": 420.0, "start": 60.0,
	"radii": [620.0, 430.0, 260.0, 130.0, 50.0, 0.0],
	"wait": [90.0, 90.0, 75.0, 60.0, 50.0, 40.0],
	"shrink": [80.0, 60.0, 50.0, 45.0, 40.0, 50.0],
}

## AVIÃO do Deserto (drop.gd): cruza os 2 km em ≈30 s
const VOO_DESERTO := {"c": Vector2(0.0, 20.0), "raio": 950.0, "margem": 200.0, "vel": 75.0}

## LOJINHAS do Deserto (map_shops.gd): [x, chão, z, direção]; 6 por partida, longe da zona final
const LOJAS_N_DESERTO := 6
const LOJAS_LONGE_DESERTO := 150.0
const LOJAS_DESERTO := [
	[-537.7, 58.82, 87.7, 0.785],      # Vila Poeira
	[-430.0, 58.82, 168.0, 2.314],     # Vila Poeira (leste)
	[414.3, 56.38, -282.4, 2.513],     # Posto Miragem
	[609.3, 59.92, -661.5, 1.885],     # Mina do Corvo
	[449.3, 55.27, 178.5, 1.885],      # Estação Ferroviária
	[660.0, 57.49, 720.0, -3.142],     # Base Escorpião
	[-530.0, 54.03, 640.0, -3.142],    # Cemitério de Aviões
	[-654.2, 58.18, -560.0, 1.294],    # Oásis
	[87.7, 57.19, 677.7, 2.356],       # Fazenda Seca
	[-70.0, 94.17, -110.0, 1.571],     # Observatório
	[110.4, 56.51, -60.9, 0.449],      # meio do mapa
	[-200.0, 58.39, 330.0, 0.0],       # sul
]

## VEÍCULOS do Deserto (vehicles.gd): buggies [x, z, direção] (moto do lado de um sim, um não), ultraleves (o lugar
## da pista é procurado em volta) e o helicóptero no heliponto da Base Escorpião
const BUGGY_DESERTO := [
	[-519.3, 110.0, 0.026],      # Vila Poeira
	[-403.0, 60.0, 1.571],       # Vila Poeira (leste)
	[429.4, -300.8, 1.582],      # Posto Miragem
	[585.7, -633.4, 2.552],      # Mina do Corvo
	[409.9, 192.2, -2.241],      # Estação Ferroviária
	[639.5, 596.0, -3.028],      # Base Escorpião (fora do muro)
	[-561.4, 535.2, 0.17],       # Cemitério de Aviões
	[-638.7, -524.2, -2.923],    # Oásis
	[71.3, 621.8, -0.064],       # Fazenda Seca
	[-80.1, 199.8, 0.823],       # sul
]
const PLANADORES_DESERTO := [[-470.0, 700.0], [140.0, 560.0], [300.0, -420.0]]
const HELI_DESERTO := Vector2(572.0, 702.0)
const HELI_YAW_DESERTO := PI * 0.5

## posto de gasolina do Deserto (loot.gd: galão e pneu): retângulos [x0, z0, x1, z1] da cobertura das bombas e da
## loja de conveniência; os pontos de loot que caem dentro deles viram os lugares do galão e do pneu
const POSTO_BOMBAS_DESERTO := [367.0, -328.0, 393.0, -314.0]
const POSTO_LOJA_DESERTO := [372.5, -347.5, 387.5, -338.5]

## MINIMAPA do Deserto (minimap.gd): imagem de cima, metade do lado (m) e nomes dos lugares
const MINI_TEX_DESERTO := "res://assets/ui/mapa_deserto.jpg"
const MINI_HALF_DESERTO := 1280.0
const LUGARES_DESERTO := [
	["Vila Poeira", -520.0, 70.0],
	["Posto Miragem", 390.0, -300.0],
	["Mina do Corvo", 600.0, -690.0],
	["Estação Ferroviária", 440.0, 150.0],
	["Base Escorpião", 640.0, 720.0],
	["Cemitério de Aviões", -560.0, 640.0],
	["Oásis", -640.0, -610.0],
	["Fazenda Seca", 70.0, 660.0],
	["Observatório", -70.0, -130.0],
	["Parada 47", -790.0, -300.0],
	["Ferro-Velho", 815.0, -248.0],
	["Pátio de Trens", -790.0, 296.0],
	["Pedreira", 815.0, 104.0],
	["Encruzilhada", -92.0, 206.0],
]

## lugares com nome da Ilha (os mesmos do minimapa: minimap.gd PLACES) — a zona azul (zona_azul.gd) sorteia um deles
const LUGARES_ILHA := [
	["Nova Esperança", 250, -420], ["Vila Serena", -150, 780], ["Cerro Azul", 854, 737], ["Zênite", -1535, 420],
	["Monte Alto", 780, 120], ["Recanto", -922, 235], ["São Jorge", -620, -620], ["Rio Claro", -180, 240],
	["Lagoa Seca", 654, -471], ["Campo Belo", -760, -137], ["Base Militar", -145, -1018], ["Escola", 420, 520],
	["Porto", 380, 1303], ["Galpões", -700, 450], ["Posto", 420, -80], ["Fazenda", -510, 894],
	["Pedreira", -866, -748], ["Praia", -480, 1316], ["Usina", 1048, 310], ["Presídio", 486, -784], ["Hospital", -420, -120]]
## lugares com nome do mapa da partida: [nome, x, z]
static func lugares() -> Array:
	return LUGARES_DESERTO if deserto() else LUGARES_ILHA
## LUZ do Deserto (main.gd _environment): céu mais quente, horizonte de poeira, sol forte e baixo
static func ambiente(sky: ShaderMaterial, env: Environment, sun: DirectionalLight3D) -> void:
	if sky:
		sky.set_shader_parameter("top_color", Color(0.22, 0.42, 0.76))
		sky.set_shader_parameter("horizon_color", Color(0.78, 0.75, 0.68))
		sky.set_shader_parameter("ground_horizon", Color(0.78, 0.75, 0.68))
		sky.set_shader_parameter("ground_bottom", Color(0.74, 0.7, 0.62))
		sky.set_shader_parameter("cobertura", 0.25)
	if env:
		env.ambient_light_energy = 0.3
		env.ambient_light_sky_contribution = 0.25
		env.ambient_light_color = Color(0.62, 0.58, 0.52)
		env.fog_light_color = Color(0.78, 0.75, 0.68)
	if sun:
		sun.rotation_degrees = Vector3(-46, -38, 0)
		sun.light_energy = 1.0
		sun.light_color = Color(1.0, 0.94, 0.84)
