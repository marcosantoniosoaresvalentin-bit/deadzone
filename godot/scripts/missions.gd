## MISSÕES: regras e progresso (sem tela). A tela fica em missions_screen.gd.
##  - DIÁRIAS: 5 missões sorteadas pelo dia (iguais para todo mundo no mesmo dia); renovam à meia-noite (hora do aparelho);
##  - SEMANAIS: 5 missões maiores, sorteadas pela semana; renovam segunda-feira à meia-noite;
##  - DESAFIOS: 10 metas da conta inteira (não renovam).
## Cada missão concluída é recebida e dá estrelas; as estrelas enchem a barra (0 a 100) e liberam 5 caixas
## (Comum, Incomum, Rara, Épica e Lendária) com dinheiro (nenhuma dá Moedas DZ: a moeda paga só vem da recarga).
## O progresso vem do fim de cada partida (match_end.gd chama record() com os números da partida).
extends RefCounted

const TABS := ["d", "w", "c"]
const BOX_AT := [20, 40, 60, 80, 100]
const BOX_NAME := ["Caixa Comum", "Caixa Incomum", "Caixa Rara", "Caixa Épica", "Caixa Lendária"]
const BOX_COL := [Color(0.72, 0.75, 0.8), Color(0.55, 0.78, 0.35), Color(0.3, 0.62, 1.0), Color(0.72, 0.42, 1.0), Color(1.0, 0.79, 0.2)]
## recompensa de cada caixa: dinheiro
const BOX_REW := {
	"d": [300, 700, 1200, 1800, 3000],
	"w": [1800, 3500, 6000, 9000, 14000],
	"c": [3500, 7000, 12000, 18000, 30000],
}
## tipos de missão: estatística, texto (%s = quantidade), ícone
## [frase no plural, ícone, frase no singular (meta 1)]
const KIND := {
	"kill": ["Elimine %s inimigos em qualquer modo.", "target", "Elimine %s inimigo em qualquer modo."],
	"match": ["Jogue %s partidas.", "missions", "Jogue %s partida."],
	"win": ["Vença %s partidas.", "trophy", "Vença %s partida."],
	"top10": ["Fique entre os 10 melhores %s vezes.", "medal", "Fique entre os 10 melhores %s vez."],
	"box": ["Saqueie %s caixas de loot.", "box", "Saqueie %s caixa de loot."],
	"air": ["Saqueie %s caixas do Airdrop.", "gift", "Saqueie %s caixa do Airdrop."],
	"dist": ["Corra %s metros.", "run", "Corra %s metro."],
	"drive": ["Dirija ou pilote por %s metros.", "car", "Dirija ou pilote por %s metro."],
	"heal": ["Use %s itens de cura.", "hud/heal", "Use %s item de cura."],
	"medkit": ["Use %s kits médicos ou primeiros socorros.", "hud/heal", "Use %s kit médico ou primeiros socorros."],
	"dmg": ["Cause %s de dano.", "fire", "Cause %s de dano."],
	"hs": ["Faça %s abates com tiro na cabeça.", "aim", "Faça %s abate com tiro na cabeça."],
	"time": ["Sobreviva %s minutos somando as partidas.", "clock", "Sobreviva %s minuto somando as partidas."],
	"rev": ["Reanime %s parceiros.", "hud/revive", "Reanime %s parceiro."],
}
const DAILY := [["kill", 2], ["kill", 3], ["kill", 5], ["match", 1], ["match", 2], ["match", 3], ["box", 1], ["box", 2],
	["dist", 1000], ["dist", 2000], ["dist", 3000], ["drive", 500], ["drive", 1000], ["heal", 2], ["heal", 3], ["medkit", 1],
	["dmg", 300], ["dmg", 500], ["hs", 1], ["top10", 1], ["time", 10], ["time", 15]]
const WEEKLY := [["kill", 20], ["kill", 30], ["match", 10], ["match", 15], ["win", 1], ["top10", 5], ["box", 10], ["air", 2],
	["dist", 15000], ["drive", 5000], ["heal", 15], ["dmg", 3000], ["hs", 5], ["time", 60], ["rev", 3]]
## desafios: metas da conta (estatística, quantidade, estrelas)
const CHALLENGES := [["kill", 100], ["win", 5], ["match", 50], ["top10", 20], ["hs", 25], ["dist", 50000], ["dmg", 20000],
	["drive", 20000], ["box", 50], ["rev", 10]]
const STARS := 20          # diárias e semanais: 5 x 20 = 100
const C_STARS := 10        # desafios: 10 x 10 = 100

# ---------------- tempo (hora do aparelho) ----------------
static func _local() -> int:
	return int(Time.get_unix_time_from_system()) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60

static func day_key() -> int:
	return int(floor(_local() / 86400.0))

## semana começa na segunda (1/1/1970 foi quinta)
static func week_key() -> int:
	return int(floor((day_key() + 3) / 7.0))

## segundos até renovar
static func left(tab: String) -> int:
	if tab == "d":
		return (day_key() + 1) * 86400 - _local()
	if tab == "w":
		return ((week_key() + 1) * 7 - 3) * 86400 - _local()
	return -1

static func left_text(tab: String) -> String:
	var s := left(tab)
	if s < 0:
		return ""
	var d := s / 86400
	var h := (s % 86400) / 3600
	var m := (s % 3600) / 60
	if d > 0:
		return Game.t("%dd %dh") % [d, h]
	if h > 0:
		return Game.t("%dh %02dmin") % [h, m]
	return Game.t("%dmin %02ds") % [m, s % 60]

# ---------------- dados (Game.profile["mis"]) ----------------
static func data() -> Dictionary:
	var P: Dictionary = Game.profile
	if not (P.get("mis") is Dictionary):
		P["mis"] = {}
	var M: Dictionary = P["mis"]
	for t in TABS:
		if not (M.get(t) is Dictionary):
			M[t] = {}
	if not (M.get("tot") is Dictionary):
		M["tot"] = {}
	_roll(M["d"], day_key(), DAILY, 11)
	_roll(M["w"], week_key(), WEEKLY, 977)
	return M

## dia (ou semana) novo: sorteia as missões de novo e zera o progresso e as caixas
static func _roll(T: Dictionary, key: int, pool: Array, salt: int) -> void:
	if int(T.get("key", -1)) == key and T.get("list") is Array:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = key * 7919 + salt
	var idx := range(pool.size())
	var out := []
	var kinds := {}
	while out.size() < 5 and idx.size() > 0:
		var j: int = idx.pop_at(rng.randi() % idx.size())
		var k: String = pool[j][0]
		if kinds.has(k):
			continue
		kinds[k] = true
		out.append([k, int(pool[j][1])])
	T.clear()
	T["key"] = key
	T["list"] = out
	T["prog"] = [0, 0, 0, 0, 0]
	T["got"] = []
	T["box"] = []

## lista da aba: [{k, n, v (progresso), stars, txt, ic, done, got}]
static func missions(tab: String) -> Array:
	var M := data()
	var out := []
	if tab == "c":
		var C: Dictionary = M["c"]
		var got: Array = C.get("got", [])
		for i in CHALLENGES.size():
			var k: String = CHALLENGES[i][0]
			var n: int = CHALLENGES[i][1]
			out.append(_item(k, n, _total(k), C_STARS, got.has(i)))
		return out
	var T: Dictionary = M[tab]
	var L: Array = T.list
	for i in L.size():
		out.append(_item(String(L[i][0]), int(L[i][1]), int(T.prog[i]), STARS, (T.got as Array).has(i)))
	return out

static func _item(k: String, n: int, v: int, stars: int, got: bool) -> Dictionary:
	var K: Array = KIND[k]
	var nt := _num(n)
	var txt := Game.t(String(K[2] if n == 1 else K[0])) % nt
	return {"k": k, "n": n, "v": mini(v, n), "stars": stars, "txt": txt, "ic": K[1], "done": v >= n, "got": got}

static func _num(v: int) -> String:
	var s := str(v)
	var out := ""
	while s.length() > 3:
		out = Game.milhar() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

## total da conta (desafios): usa o que o perfil já guarda e o que as missões somam
static func _total(k: String) -> int:
	var P: Dictionary = Game.profile
	var tot: Dictionary = data()["tot"]
	match k:
		"kill": return int(P.get("kills", 0))
		"win": return int(P.get("wins", 0))
		"match": return int(P.get("matches", 0))
		"top10": return int(P.get("top10", 0))
		"hs": return int(P.get("hs", 0))
		"dist": return int(P.get("dist_total", 0))
		"dmg": return int(P.get("dmg_total", 0))
	return _n(tot.get(k, 0))

## número guardado no perfil (o que não for número conta como zero)
static func _n(x) -> int:
	return int(x) if x is int or x is float else 0

## estrelas da aba (só das missões já recebidas)
static func stars(tab: String) -> int:
	var s := 0
	for m in missions(tab):
		if m.got:
			s += int(m.stars)
	return mini(s, 100)

## estado de cada caixa: 0 bloqueada, 1 pode resgatar, 2 coletada
static func box_state(tab: String, i: int) -> int:
	var M := data()
	if (M[tab].get("box", []) as Array).has(i):
		return 2
	return 1 if stars(tab) >= BOX_AT[i] else 0

static func claimable(tab: String) -> int:
	var n := 0
	for m in missions(tab):
		if m.done and not m.got:
			n += 1
	for i in 5:
		if box_state(tab, i) == 1:
			n += 1
	return n

# ---------------- receber ----------------
static func claim_mission(tab: String, i: int) -> bool:
	var L := missions(tab)
	if i < 0 or i >= L.size() or not L[i].done or L[i].got:
		return false
	var T: Dictionary = data()[tab]
	if not (T.get("got") is Array):
		T["got"] = []
	(T["got"] as Array).append(i)
	# cada missão recebida dá XP do Passe de Batalha (battle_pass.gd)
	var BP = load("res://scripts/battle_pass.gd")
	BP.add_xp(int(BP.XP_MISSION.get(tab, 0)))
	Game.save()
	return true

## caixa: vai para o inventário (caixas.gd, tipo "m:<aba>:<i>"; dentro tem o dinheiro de BOX_REW) e a tela mostra
## ABRIR ou OK (caixa_tela.gd); devolve o dinheiro que tem dentro (-1 se não pode)
static func claim_box(tab: String, i: int) -> int:
	if box_state(tab, i) != 1:
		return -1
	var T: Dictionary = data()[tab]
	if not (T.get("box") is Array):
		T["box"] = []
	(T["box"] as Array).append(i)
	load("res://scripts/caixas.gd").add(box_kind(tab, i))
	Game.save()
	return int(BOX_REW[tab][i])

## tipo da caixa i da aba no inventário (caixas.gd)
static func box_kind(tab: String, i: int) -> String:
	return "m:%s:%d" % [tab, i]

# ---------------- fim de partida ----------------
## números da partida (main.gd): kills, hs, dmg, dist, time, place, win e "mis" (drive, rev, heal, medkit, box, air)
static func record(st: Dictionary, win: bool) -> void:
	var M := data()
	var x: Dictionary = st.get("mis", {}) if st.get("mis", {}) is Dictionary else {}
	var place := int(st.get("place", 0))
	var v := {
		"kill": int(st.get("kills", 0)), "match": 1, "win": 1 if win else 0,
		"top10": 1 if place > 0 and place <= 10 else 0, "hs": int(st.get("hs", 0)),
		"dist": int(st.get("dist", 0)), "dmg": int(st.get("dmg", 0)), "time": int(st.get("time", 0)) / 60,
		"drive": int(x.get("drive", 0)), "rev": int(x.get("rev", 0)), "heal": int(x.get("heal", 0)),
		"medkit": int(x.get("medkit", 0)), "box": int(x.get("box", 0)), "air": int(x.get("air", 0)),
	}
	# tempo: guarda os segundos que sobram para a próxima partida
	var tot: Dictionary = M["tot"]
	var secs := _n(tot.get("time_s", 0)) + int(st.get("time", 0))
	v["time"] = secs / 60
	tot["time_s"] = secs % 60
	for k in ["drive", "rev", "heal", "medkit", "box", "air"]:
		tot[k] = _n(tot.get(k, 0)) + int(v[k])
	for t in ["d", "w"]:
		var T: Dictionary = M[t]
		var L: Array = T.list
		for i in L.size():
			var k := String(L[i][0])
			T.prog[i] = mini(int(T.prog[i]) + int(v.get(k, 0)), int(L[i][1]))
