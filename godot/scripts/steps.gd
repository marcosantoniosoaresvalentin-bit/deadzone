## Passos: o som de cada passo depende do chão embaixo do pé — asfalto e calçada (bota no duro), piso de
## cerâmica, madeira, metal (escadas e passarelas), grama, terra, cascalho, areia e água rasa.
## Gravações reais (OpenGameArt, CC0/CC-BY) recortadas e com o volume igualado por tipo de chão.
## O tipo de chão vem do mapa res://map/chao.png (1 pixel = 2 m, feito a partir das malhas e dos solos do
## mapa: o chão de baixo e o "andar de cima" de cada lugar) e da colisão embaixo do pé, que diz se o pé
## está no terreno, num piso térreo ou num andar de cima/escada/telhado.
extends RefCounted

const MAP := "res://map/chao.png"
const CELL := 2.0
const ORG := -2048.0
## Deserto Rubro (mapa_perfil.gd): o mesmo formato, 2,56 km de lado; 13 = montanhas de fora da área de jogo
const MAP_DESERTO := "res://map_deserto/chao.png"
const ORG_DESERTO := -1280.0
## mapa próprio do Contra Squad: 512 m de lado em volta da origem; 13 = do lado de fora do muro
const MAP_CS1 := "res://map_cs1/chao.png"
const ORG_CS1 := -256.0
const PERFIL = preload("res://scripts/mapa_perfil.gd")
const NAMES := {1: "duro", 2: "duro", 3: "piso", 4: "madeira", 5: "metal", 6: "grama", 8: "grama", 9: "terra",
	10: "cascalho", 11: "areia", 12: "agua", 13: "cascalho"}
const COUNT := {"duro": 9, "piso": 9, "madeira": 9, "metal": 8, "grama": 9, "terra": 8, "cascalho": 10,
	"areia": 8, "agua": 7, "roupa": 3}
static var _img: Image
static var _img_de := ""      # de que mapa é a imagem guardada (a partida seguinte pode ser no outro)
static var arena := false     # campo/Vila de Treino: chão de concreto no y = 0 (lá não tem mar nem o mapa da ilha)
static var kind_fn: Callable  # ilha de espera: ela mesma diz o chão (space, pé, exclude) -> tipo
static var _snd := {}
static var _last := {}

static func sounds(kind: String) -> Array:
	if not _snd.has(kind):
		var L := []
		for i in int(COUNT.get(kind, 0)):
			var s: AudioStream = load("res://assets/sfx/passos/%s_%d.ogg" % [kind, i])
			if s:
				L.append(s)
		_snd[kind] = L
	return _snd[kind]

## um som do tipo pedido, sem repetir o último
static func pick(kind: String) -> AudioStream:
	var L := sounds(kind)
	if L.is_empty():
		return null
	var k := randi() % L.size()
	if L.size() > 1 and k == int(_last.get(kind, -1)):
		k = (k + 1 + randi() % (L.size() - 1)) % L.size()
	_last[kind] = k
	return L[k]

static func code_at(x: float, z: float) -> int:
	var des := PERFIL.id != "ilha"           # Deserto e o mapa do Contra Squad: fora da imagem é 13 (nunca água)
	var cs1 := PERFIL.cs1()
	var mp := MAP_CS1 if cs1 else (MAP_DESERTO if des else MAP)
	if _img_de != mp:
		_img = null
		_img_de = mp
	if _img == null or _img.is_empty():
		# o mapa é baixado dentro do jogo (scripts/baixar.gd): sem ele, não guarda o "vazio" e tenta de novo depois
		# (baixou no meio da sessão, a próxima partida já acha o chão)
		if not ResourceLoader.exists(mp):
			return 0
		var res = load(mp)
		_img = res if res is Image else Image.new()
		if _img.is_empty():
			return 0
	var org := ORG_CS1 if cs1 else (ORG_DESERTO if des else ORG)
	var px := int(floor((x - org) / CELL))
	var pz := int(floor((z - org) / CELL))
	if px < 0 or pz < 0 or px >= _img.get_width() or pz >= _img.get_height():
		return 13 if des else 12
	return int(round(_img.get_pixel(px, pz).r * 255.0))

## chão firme para pousar / a zona terminar (nem mar, nem lago, nem as montanhas de fora da área de jogo)
static func terra(x: float, z: float) -> bool:
	var c := code_at(x, z) & 15
	return c != 12 and c != 13

## "mar" do mapa: a água funda da Ilha; no Deserto, as montanhas de fora da área de jogo (o lago é raso)
static func mar(x: float, z: float) -> bool:
	return (code_at(x, z) & 15) == PERFIL.codigo_mar()

## tipo de chão embaixo do ponto "p" (pés do personagem)
static func kind_at(space: PhysicsDirectSpaceState3D, p: Vector3, exclude: Array) -> String:
	if kind_fn.is_valid():
		return String(kind_fn.call(space, p, exclude))
	if arena:
		return "duro"             # treino: concreto, asfalto e pisos (bota no duro)
	if p.y < 0.04:
		return "agua"             # mar raso, lagoa
	var c := code_at(p.x, p.z)
	var g := c & 15
	var up := c >> 4
	var hard := g >= 1 and g <= 6
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 1.2, 0))
	q.exclude = exclude
	var hit := space.intersect_ray(q)
	if hit.is_empty() or (hit.collider is Node and (hit.collider as Node).name == "chao"):
		return NAMES.get(g, "terra")
	# caixa de colisão (piso, escada, calçada, telhado): está no térreo ou num andar de cima?
	var ex := exclude.duplicate()
	ex.append(hit.rid)
	var q2 := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 60, 0))
	q2.exclude = ex
	var hit2 := space.intersect_ray(q2)
	var th: float = (hit2.position as Vector3).y if not hit2.is_empty() else -100.0
	var hy: float = (hit.position as Vector3).y
	if hy - th < 0.9:
		return NAMES.get(g, "duro") if hard else "duro"
	if up > 0:
		return NAMES.get(up, "duro")
	return NAMES.get(g, "duro") if hard else "duro"
