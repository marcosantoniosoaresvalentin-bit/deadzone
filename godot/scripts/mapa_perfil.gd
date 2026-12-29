## PERFIL DO MAPA DA PARTIDA: a Ilha Zona Morta (4 × 4 km, 100 jogadores) ou o Deserto Rubro (2 × 2 km, 50 jogadores).
## Um lugar só com o que muda de um mapa para o outro. Os sistemas da partida (blocos, zona, avião, bots, passos, loot,
## portas, vidros, veículos, lojinhas, minimapa, luz) perguntam aqui; na Ilha tudo continua com os valores de sempre
## (cada sistema guarda os da Ilha e só troca quando o perfil é o Deserto).
## O Deserto é só do Battle Royale (Clássico e Ranqueada). O CONTRA SQUAD tem um mapa próprio e fechado ("cs1",
## res://map_cs1/, vem no APK: não precisa baixar nada) e continua podendo jogar nas Arenas da Ilha (cidades da ilha).
## O treino e a ilha de espera não mudam.
extends RefCounted

const ILHA := "Ilha Zona Morta"
const DESERTO := "Deserto Rubro"
const CS1 := "Moenda"                    # mapa próprio do Contra Squad (padrão do modo): vila de usina de cana
const ARENAS_ILHA := "Arenas da Ilha"    # o Contra Squad nas cidades da ilha (pacote da ilha)
const PACOTE_ILHA := "mapa:ilha"
const PACOTE_DESERTO := "mapa:deserto"

static var id := "ilha"

## mapa de um modo + nome escolhido (lobby, equipe, fila, carregamento). No Contra Squad o padrão é o mapa próprio:
## só "Arenas da Ilha" vai para a ilha
static func de(tab: String, mapa: String) -> String:
	if tab == "br" and mapa == DESERTO:
		return "deserto"
	if tab == "sq" and mapa != ARENAS_ILHA:
		return "cs1"
	return "ilha"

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
	if "--treino" in a:
		tab = "tr"
	elif "--contra" in a:
		# testes do Contra Squad no computador: --csmapa=cs1 joga no mapa próprio (sem ele, nas Arenas da Ilha)
		tab = "sq"
		mapa = ARENAS_ILHA
		for x in a:
			if x.begins_with("--csmapa="):
				mapa = CS1 if x.get_slice("=", 1) == "cs1" else ARENAS_ILHA
	id = de(tab, mapa)
	return id

static func deserto() -> bool:
	return id == "deserto"

## o mapa próprio do Contra Squad
static func cs1() -> bool:
	return id == "cs1"

## nome do mapa da partida que o jogador vê (resultado, histórico, carregamento) no Contra Squad
static func nome_cs() -> String:
	return CS1 if cs1() else ARENAS_ILHA

## pasta dos arquivos do mapa (blocos, materiais, loot, portas, vidros, escadas, chão dos passos)
static func pasta() -> String:
	if cs1():
		return "res://map_cs1/"
	return "res://map_deserto/" if deserto() else "res://map/"

## pacote para baixar ("" = vem no APK)
static func pacote() -> String:
	if cs1():
		return ""
	return PACOTE_DESERTO if deserto() else PACOTE_ILHA

## material do terreno (a qualidade troca o detalhe dele: visao.gd). O mapa do Contra Squad usa os nomes do Deserto
static func mat_terreno() -> String:
	return pasta() + ("mats/terrain.tres" if id == "ilha" else "mats/terreno.tres")

## materiais da porta e da maçaneta (doors.gd, aquecer.gd)
static func mat_porta() -> String:
	return pasta() + ("mats/m_0.tres" if id == "ilha" else "mats/porta.tres")

static func mat_macaneta() -> String:
	return pasta() + ("mats/m_1.tres" if id == "ilha" else "mats/macaneta.tres")

## vidros das janelas (glass.gd): [vidro comum, vitrine]
static func mats_vidro() -> Array:
	if id != "ilha":
		return [pasta() + "mats/vidro.tres", pasta() + "mats/vidro2.tres"]
	return [pasta() + "mats/m_13.tres", pasta() + "mats/m_52.tres"]

## centro e raio da área de jogo (fora dela o vento do paraquedas leva de volta: player.gd)
static func centro() -> Vector2:
	if cs1():
		return Vector2.ZERO
	return Vector2(0.0, 20.0) if deserto() else Vector2(-19.0, -31.0)

static func raio() -> float:
	if cs1():
		return 150.0
	return 1050.0 if deserto() else 1700.0

## código do chão (steps.gd) que é "mar": na Ilha a água funda; no Deserto as montanhas de fora da área de jogo
## (o lago do oásis é raso, dá para andar nele); no mapa do Contra Squad, o lado de fora do muro
static func codigo_mar() -> int:
	return 12 if id == "ilha" else 13

## jogadores na partida (você + bots / gente de verdade)
static func jogadores() -> int:
	if cs1():
		return 8
	return 50 if deserto() else 100

## onde o jogador aparece sem avião (testes --noplane) e o centro dos bots no chão. No mapa do Contra Squad é onde
## todos esperam a 1ª rodada (céu aberto: o chão é procurado de cima para baixo)
static func spawn() -> Vector2:
	if cs1():
		var e: Array = cs_info().get("espera", [0.0, 0.0])
		return Vector2(float(e[0]), float(e[1]))
	return Vector2(-470.0, 60.0) if deserto() else Vector2(250.0, -400.0)

# ---------------------------------------------------------------- mapa próprio do Contra Squad
## dados do mapa (tools/build_cs1.gd grava em map_cs1/info.json): pares de bases das equipes, gás, limites, lugares
static var _csi := {}
static func cs_info() -> Dictionary:
	if _csi.is_empty():
		var f := "res://map_cs1/info.json"
		if FileAccess.file_exists(f):
			var d = JSON.parse_string(FileAccess.get_file_as_string(f))
			if d is Dictionary:
				_csi = d
		if _csi.is_empty():
			_csi = {"pads": [[[0.0, -80.0], [0.0, 80.0]]], "meio": 100.0, "espera": [0.0, 0.0]}
	return _csi

## retângulo que envolve a área jogável (dentro do muro da borda). A área pode ser um polígono (cs_borda): a Moenda
## é uma cruz; aí o retângulo inclui os cantos de fora da cruz, e quem precisa do formato certo usa cs_dentro/cs_perto
static func cs_limites() -> Rect2:
	var b := cs_borda()
	if b.size() >= 3:
		var r := Rect2(b[0], Vector2.ZERO)
		for v in b:
			r = r.expand(v)
		return r
	var m := float(cs_info().get("meio", 100.0))
	return Rect2(-m, -m, 2.0 * m, 2.0 * m)

## polígono da área jogável (lado de dentro do muro), [x, z] em ordem; vazio no mapa antigo (quadrado de "meio")
static var _bord := PackedVector2Array()
static var _bord_ok := false
static func cs_borda() -> PackedVector2Array:
	if not _bord_ok:
		_bord_ok = true
		for v in cs_info().get("borda", []):
			if v is Array and (v as Array).size() >= 2:
				_bord.append(Vector2(float(v[0]), float(v[1])))
		if _bord.size() < 3:
			_bord = PackedVector2Array()
	return _bord

## o ponto (x, z) está na área jogável? folga > 0 aceita até essa distância do lado de fora do muro; folga < 0 exige
## ficar essa distância para dentro
static func cs_dentro(p: Vector2, folga := 0.0) -> bool:
	var b := cs_borda()
	if b.size() < 3:
		return cs_limites().grow(folga).has_point(p)
	var dentro := Geometry2D.is_point_in_polygon(p, b)
	if folga == 0.0:
		return dentro
	var d := _dist_borda(p, b)
	return (dentro and (folga > 0.0 or d >= -folga)) or (not dentro and folga > 0.0 and d <= folga)

## o ponto da área jogável mais perto de p, a pelo menos "recuo" metros do muro (p mesmo, se já estiver lá dentro)
static func cs_perto(p: Vector2, recuo := 2.0) -> Vector2:
	var b := cs_borda()
	if b.size() < 3:
		var r := cs_limites().grow(-recuo)
		return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	var poli := b
	if recuo > 0.0:
		var enc := Geometry2D.offset_polygon(b, -recuo, Geometry2D.JOIN_MITER)
		if not enc.is_empty():
			poli = enc[0]
	if Geometry2D.is_point_in_polygon(p, poli):
		return p
	var melhor := p
	var dm := INF
	for i in poli.size():
		var q := Geometry2D.get_closest_point_to_segment(p, poli[i], poli[(i + 1) % poli.size()])
		if p.distance_squared_to(q) < dm:
			dm = p.distance_squared_to(q)
			melhor = q
	return melhor

static func _dist_borda(p: Vector2, b: PackedVector2Array) -> float:
	var dm := INF
	for i in b.size():
		dm = minf(dm, p.distance_to(Geometry2D.get_closest_point_to_segment(p, b[i], b[(i + 1) % b.size()])))
	return dm

## pares de bases [[x, z] da equipe 0, [x, z] da equipe 1]
static func cs_bases() -> Array:
	return cs_info().get("pads", [])

## gás do mapa próprio: raio inicial e cada etapa (raio, espera antes, tempo fechando, dano). Bem maior e mais lento
## que o das arenas da ilha (rodadas mais longas); o mapa pode trazer o dele em info.json ("gas")
const GAS_CS1 := {"r0": 150.0, "radii": [95.0, 55.0, 25.0, 0.0], "wait": [45.0, 30.0, 22.0, 14.0],
	"shrink": [16.0, 16.0, 14.0, 20.0], "dps": [5.0, 8.0, 12.0, 16.0, 22.0]}
static func cs_gas() -> Dictionary:
	var g: Dictionary = GAS_CS1.duplicate(true)
	var gi = cs_info().get("gas")
	if gi is Dictionary:
		for k in g:
			if (gi as Dictionary).has(k) and typeof(gi[k]) == typeof(g[k]):
				g[k] = gi[k]
	# o círculo do começo cobre o mapa inteiro (o canto do quadrado fica a meia diagonal do meio)
	g["r0"] = maxf(float(g.r0), float(cs_info().get("meio", 100.0)) * 1.42 + 4.0)
	return g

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
## MINIMAPA do mapa próprio do Contra Squad (minimap.gd): imagem de cima (com folga além do muro, para o minimapa
## na beirada não sair da foto), metade do lado (m), o alcance do minimapa (m, do centro até a borda) e os lugares
const MINI_TEX_CS1 := "res://assets/ui/mapa_cs1.jpg"
const MINI_HALF_CS1 := 220.0
const MINI_R_CS1 := 80.0
## lugares com nome do mapa próprio (map_cs1/info.json, "lugares": [nome, x, z])
static func cs_lugares() -> Array:
	var out := []
	for l in cs_info().get("lugares", []):
		if l is Array and (l as Array).size() >= 3:
			out.append([String(l[0]), float(l[1]), float(l[2])])
	return out
## mapa grande do mapa próprio: só a área de jogo (até o muro) com uma beirada
static func big_half_cs1() -> float:
	return float(cs_info().get("muro", float(cs_info().get("meio", 100.0)) + 4.0)) + 8.0
## lugares com nome do mapa da partida: [nome, x, z]
static func lugares() -> Array:
	if cs1():
		return cs_lugares()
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
