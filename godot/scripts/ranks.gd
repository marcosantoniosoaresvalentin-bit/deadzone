## PATENTES DA CONTA: 50 níveis (10 patentes com I a V). Game.profile.level vai de 1 (Recruta I) a 50 (Dead Lord V).
## O XP para subir vem do fim de partida (match_end.gd). Imagens (as do autor, só recortadas) em
## assets/ui/patentes/p_01..p_50.png; a patente sem imagem aparece só com o nome.
extends RefCounted

const MAX := 50
const TIERS := ["Recruta", "Combatente", "Operador", "Veterano", "Especialista", "Elite", "Comandante", "Lenda",
	"Mito", "Dead Lord"]
const ROMAN := ["I", "II", "III", "IV", "V"]
## cor de cada patente (para textos e barras)
const COLS := [Color("c9a06a"), Color("8fd14f"), Color("4fb3e8"), Color("e8c24f"), Color("a678ff"), Color("ff4d4d"),
	Color("5b9bff"), Color("3fd08a"), Color("b070ff"), Color("ffc23a")]
## XP para passar do nível n para o n + 1 (índice n - 1)
const NEED := [150, 200, 250, 300, 400, 500, 600, 700, 800, 1000, 1200, 1400, 1600, 1800, 2200, 2500, 2800, 3100, 3500,
	4000, 4500, 5000, 5500, 6000, 7000, 8000, 9000, 10000, 11000, 13000, 15000, 17000, 19000, 21000, 25000, 28000, 31000,
	34000, 38000, 45000, 50000, 55000, 60000, 70000, 80000, 90000, 100000, 120000, 150000]

static func clamp_lv(lv: int) -> int:
	return clampi(lv, 1, MAX)

static func need(lv: int) -> int:
	lv = clamp_lv(lv)
	return 0 if lv >= MAX else int(NEED[lv - 1])

static func tier(lv: int) -> int:
	return (clamp_lv(lv) - 1) / 5

static func title(lv: int) -> String:
	lv = clamp_lv(lv)
	return "%s %s" % [Game.t(TIERS[tier(lv)]), ROMAN[(lv - 1) % 5]]

static func color(lv: int) -> Color:
	return COLS[tier(lv)]

## imagem da patente (null enquanto a imagem dela ainda não foi colocada no jogo)
static func icon(lv: int) -> Texture2D:
	var p := "res://assets/ui/patentes/p_%02d.png" % clamp_lv(lv)
	return load(p) if ResourceLoader.exists(p) else null

## soma XP ao perfil e sobe as patentes; devolve o nível novo
static func add_xp(P: Dictionary, v: int) -> int:
	var lv := clamp_lv(int(P.get("level", 1)))
	var x := int(P.get("xp", 0)) + v
	while lv < MAX and x >= need(lv):
		x -= need(lv)
		lv += 1
	if lv >= MAX:
		x = 0
	P.level = lv
	P.xp = x
	return lv

## [XP no nível, XP do nível, fração 0..1] (no máximo: barra cheia)
static func progress(P: Dictionary) -> Array:
	var lv := clamp_lv(int(P.get("level", 1)))
	if lv >= MAX:
		return [0, 0, 1.0]
	var n := need(lv)
	var x := clampi(int(P.get("xp", 0)), 0, n)
	return [x, n, clampf(float(x) / n, 0, 1)]
