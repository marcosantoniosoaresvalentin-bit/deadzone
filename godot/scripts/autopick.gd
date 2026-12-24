## COLETA AUTOMÁTICA (configurações → Avançado): ao passar perto, o jogador pega sozinho os itens do chão
## (e das caixas de loot de quem morreu, pelo pedido da caixa)
## até o limite que escolheu para cada um (munição de cada calibre, curas, energéticos, granadas e
## Moedas DZ, sem limite). Munição só do calibre de alguma arma que o jogador tem (sem arma que use, fica no chão).
## Respeita o espaço da mochila e as regras do inventário (pega só o que cabe e só até o limite; o que sobra
## fica no chão). Opcional: trocar sozinho por capacete/colete/mochila de nível maior.
## Só itens que existem no jogo (items.gd); a escolha fica salva em Game.settings.
extends RefCounted

const DZItems = preload("res://scripts/items.gd")
const RANGE := 2.2
## grupos e itens: [chave, passo do + e -, máximo]
const GROUPS := [
	["Munição", [["ammo:a556", 10, 300], ["ammo:a545", 10, 300], ["ammo:a762", 10, 300], ["ammo:a9", 10, 300], ["ammo:a45", 10, 300], ["ammo:a12", 5, 100], ["ammo:a50", 5, 100]]],
	["Cura", [["bandagem", 1, 30], ["socorros", 1, 10], ["adrenalina", 1, 1]]],
	["Energia", [["energetico", 1, 10], ["analgesico", 1, 10]]],
	["Granadas", [["granada", 1, 10], ["fumaca", 1, 10], ["atordoante", 1, 10], ["molotov", 1, 10]]],
]
## Moedas DZ da partida: sem limite (não aparecem nas configurações; não pesam na mochila)
const MONEY_MAX := 999999
const DEFAULT := {"ammo:a556": 180, "ammo:a545": 150, "ammo:a762": 150, "ammo:a9": 120, "ammo:a45": 100, "ammo:a12": 40, "ammo:a50": 20,
	"bandagem": 15, "socorros": 3, "adrenalina": 1, "energetico": 4, "analgesico": 2, "granada": 3, "fumaca": 2, "atordoante": 2, "molotov": 2, "moedas": MONEY_MAX}

static func limits() -> Dictionary:
	var L = Game.settings.get("auto_pick", {})
	var out := DEFAULT.duplicate()
	if L is Dictionary:
		for k in L:
			if out.has(k) and k != "moedas":
				out[k] = int(L[k])
	return out

static func enabled() -> bool:
	return bool(Game.settings.get("auto_pick_on", true))

static func name_of(key: String) -> String:
	return DZItems.label(key)

## uma passada: pega o que está perto, até o limite de cada item e o que couber na mochila
static func tick(p) -> void:
	if not enabled() or p.loot == null or p.dead or p.downed or p.veh != null or not p.rope.is_empty() or p.air != DZPlayer.Air.NONE:
		return
	var L := limits()
	var inv = p.inv
	var took := false
	var ids: Array = p.loot.nearby(p.global_position, RANGE)
	if p.boxes:
		ids.append_array(p.boxes.items_near(p.global_position, RANGE))     # caixa de loot: igual ao chão
	for id in ids:
		if not p.loot.items.has(id) or p.no_auto.has(id):
			continue
		var it: Dictionary = p.loot.items[id]
		var key: String = it.key
		if L.has(key):
			# munição: só a do calibre de alguma arma que o jogador tem (sem arma que use, fica no chão)
			if key.begins_with("ammo:") and not inv.usa_calibre(key.substr(5)):
				continue
			var want: int = int(L[key]) - inv.count(key)
			if want <= 0:
				continue
			var n: int = inv.fits(key, mini(want, int(it.n)))
			if n <= 0:
				continue
			if it.has("box"):
				p.boxes.request(id, -1, n)       # da caixa: pedido (a resposta põe na mochila)
				continue
			inv.add(key, n)
			it.n = int(it.n) - n
			if int(it.n) <= 0:
				p.loot.remove(id)
			took = true
		elif bool(Game.settings.get("auto_gear", true)):
			# equipamento de nível maior troca sozinho (o antigo fica no chão)
			var I: Dictionary = DZItems.ITEMS.get(key, {})
			var t := String(I.get("type", ""))
			var lv := int(I.get("lv", 0))
			var cur := 0
			if t == "helmet":
				cur = int(DZItems.ITEMS[inv.helmet].lv) if inv.helmet != "" else 0
			elif t == "vest":
				cur = int(DZItems.ITEMS[inv.vest].lv) if inv.vest != "" else 0
			elif t == "bag":
				cur = int(inv.bag)
			else:
				continue
			if lv > cur:
				p.pick(id)
	if took:
		p._play_sfx(load("res://assets/sfx/armas/pegar.ogg"), randf_range(-0.05, 0.05), -10.0)
		if p.gun and p.gun.has_weapon() and int(inv.weapon().mag) == 0:
			p.gun.reload()
