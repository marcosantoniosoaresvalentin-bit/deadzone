## PASSE DE BATALHA: regras, XP e progresso (sem tela). A tela fica em battle_pass_screen.gd e as
## temporadas (itens de cada uma) em battle_pass_seasons.gd.
##  - 200 níveis por temporada: ZONE PASS (1 a 100, grátis) e DEAD PASS (101 a 200, pago com Moedas DZ).
##    Chegando ao nível 100 com todos os prêmios do Zone Pass coletados, quem tem o Dead Pass ATUALIZA e
##    continua subindo até o 200. Os prêmios do Dead Pass só saem para quem comprou.
##  - XP progressivo: cada nível pede um pouco mais que o anterior; os do Dead Pass pedem bem mais.
##  - XP vem das partidas (record_match, chamado pelo fim de partida) e das missões recebidas
##    (missions.gd: diárias, semanais e desafios). Dá também para comprar níveis.
##  - Temporada: 8 semanas, contadas a partir de EPOCH; virou a temporada, o progresso zera e os prêmios mudam.
##  - Progresso em Game.profile["bp"]: {season, xp, dead (comprou), upg (atualizou), gz/gd (níveis coletados), seen}.
##  - Nenhum prêmio dá Moedas DZ (a moeda paga só vem da recarga). As caixas coletadas vão para o inventário
##    (Game.profile["caixas"] = {raridade: quantas}, seção OUTROS > CAIXAS do wardrobe.gd) e aparecem na hora com
##    ABRIR ou OK (caixa_tela.gd); abertas, dão dinheiro (caixas.gd).
extends RefCounted

const SEASONS_DATA := preload("res://scripts/battle_pass_seasons.gd")
const EPOCH := 1796083200            # 01/12/2026 00:00 (UTC); a temporada vira à meia-noite do aparelho
const SEASON_DAYS := 56
const MAX_ZONE := 100
const MAX_LV := 200
const DEAD_PRICE := 600              # Moedas DZ
const LEVEL_PRICE := 100             # Moedas DZ por nível comprado
const XP_MISSION := {"d": 500, "w": 2000, "c": 4000}
const XP_CARD := 1500                # cartão de XP (prêmio)
const GAPS := [3, 4, 5, 3, 5, 4, 4, 3, 5]     # níveis entre um prêmio e o próximo
const RAR_COL := {"comum": Color(0.62, 0.66, 0.7), "raro": Color(0.25, 0.6, 1.0), "epico": Color(0.68, 0.35, 1.0),
	"lendario": Color(1.0, 0.62, 0.15)}
const RAR_NAME := {"comum": "COMUM", "raro": "RARO", "epico": "ÉPICO", "lendario": "LENDÁRIO"}
const TYPE_NAME := {"skin": "TRAJE", "mascara": "MÁSCARA", "capacete": "CAPACETE", "mochila": "MOCHILA", "colete": "COLETE",
	"paraquedas": "PARAQUEDAS", "gesto": "GESTO", "chaveiro": "CHAVEIRO", "spray": "SPRAY", "emblema": "EMBLEMA",
	"titulo": "TÍTULO", "pintura": "PINTURA", "camiseta": "CAMISETA", "calca": "CALÇA", "conjunto": "CONJUNTO", "arma": "SKIN DE ARMA", "din": "DINHEIRO", "caixa": "CAIXA", "xp": "CARTÃO DE XP", "cartao": "CARTÃO", "pet": "PET"}
## caixas: [nome, dinheiro mínimo, dinheiro máximo] (só dinheiro: nenhuma dá Moedas DZ)
const BOXES := {"comum": ["Caixa de Suprimentos", 300, 600], "raro": ["Caixa Tática", 900, 1600],
	"epico": ["Caixa de Elite", 2000, 3000], "lendario": ["Caixa Lendária", 4500, 7000]}
const BOX_ORDER := ["comum", "raro", "epico", "lendario"]
const BOX_PIC := {"comum": 0, "raro": 2, "epico": 3, "lendario": 4}     # res://assets/ui/missoes/caixa_N.png

# ---------------- tempo e temporada ----------------
static func _local() -> int:
	return int(Time.get_unix_time_from_system()) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60

static func season_index() -> int:
	return maxi(0, int(floor((_local() - EPOCH) / float(SEASON_DAYS * 86400))))

## dados da temporada atual: número, nome, cor e as duas trilhas montadas
static func season() -> Dictionary:
	var i := season_index()
	var D: Dictionary = SEASONS_DATA.SEASONS[i % SEASONS_DATA.SEASONS.size()]
	return {"n": i + 1, "name": String(D.name), "col": D.col, "zone": _track(_desta(D.zone, i + 1), 1, MAX_ZONE, i * 2 + 1),
		"dead": _track(_desta(D.dead, i + 1), MAX_ZONE + 1, MAX_LV, i * 2 + 2)}

## itens da lista que valem na temporada n: os com "so" só na temporada deles (não voltam quando a lista recomeça)
static func _desta(items: Array, n: int) -> Array:
	return items.filter(func(it): return not (it as Dictionary).has("so") or int(it.so) == n)

static func left() -> int:
	return (EPOCH + (season_index() + 1) * SEASON_DAYS * 86400) - _local()

static func left_text() -> String:
	var s := maxi(0, left())
	return Game.t("%dD %dH %02dMIN") % [s / 86400, (s % 86400) / 3600, (s % 3600) / 60]

## trilha: {nível: prêmio}. Níveis com prêmio a cada 3-5 níveis (sempre o primeiro e o último);
## os itens especiais vão espalhados (o último no fim) e o resto é recheio (dinheiro, caixas, XP).
static func _track(items: Array, a: int, b: int, salt: int) -> Dictionary:
	var lv := [a]
	var gi := salt % GAPS.size()
	while true:
		var nx: int = lv[-1] + int(GAPS[gi % GAPS.size()])
		gi += 1
		if nx >= b - 1:
			break
		lv.append(nx)
	if lv[-1] != b:
		lv.append(b)
	var out := {}
	var fixed := []
	var spread := []
	var fixed_lv := {}
	var desl := []
	for it in items:
		if (it as Dictionary).has("desloca"):
			desl.append(it)          # entra no fim, sem mexer no resto da trilha
			continue
		(fixed if (it as Dictionary).has("at") else spread).append(it)
		if (it as Dictionary).has("at"):
			fixed_lv[int(it.at)] = true
	items = spread
	# nível fixo vira nível com prêmio, e os especiais espalhados só vão para os outros (ninguém sai do lugar por cima)
	for f in fixed_lv:
		if f >= a and f <= b and not lv.has(f):
			lv.append(f)
	lv.sort()
	var free := []
	for j in lv.size():
		if not fixed_lv.has(lv[j]):
			free.append(j)
	var n := lv.size()
	var k := items.size()
	var spots := {}
	for j in k:
		# espalha os especiais: o último fica no último nível livre
		spots[free[int(round(float(j + 1) / k * (free.size() - 1)))]] = items[j]
	var dead := a > MAX_ZONE
	var fill := 0
	for j in n:
		if spots.has(j):
			out[lv[j]] = (spots[j] as Dictionary).duplicate()
			continue
		var t := fill % 5
		fill += 1
		var tier := clampi(int(float(lv[j] - a) / (b - a) * 3.0), 0, 2)
		match t:
			0, 3:
				var v: int = [500, 1000, 2000][tier] * (2 if dead else 1)
				out[lv[j]] = {"t": "din", "n": v, "name": Game.t("%s Dinheiro") % _num(v), "rar": "comum"}
			1:
				# caixa um pouco mais simples que a do recheio 2
				var r1: String = (["comum", "raro", "epico"] if dead else ["comum", "comum", "raro"])[tier]
				out[lv[j]] = {"t": "caixa", "id": r1, "name": String(BOXES[r1][0]), "rar": r1}
			2:
				var r: String = (["raro", "epico", "lendario"] if dead else ["comum", "raro", "epico"])[tier]
				out[lv[j]] = {"t": "caixa", "id": r, "name": String(BOXES[r][0]), "rar": r}
			4:
				out[lv[j]] = {"t": "xp", "n": XP_CARD, "name": "Cartão de XP", "rar": "raro"}
	for it in fixed:
		out[int(it.at)] = (it as Dictionary).duplicate()
	# "desloca": o item fica no "at" e o prêmio que estava lá desce para o nível "desloca"
	for it in desl:
		var at := int(it.at)
		var dl := int(it.desloca)
		if out.has(at) and not out.has(dl):
			out[dl] = out[at]
		out[at] = (it as Dictionary).duplicate()
	return out

static func _num(v: int) -> String:
	var s := str(v)
	var out := ""
	while s.length() > 3:
		out = Game.milhar() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

# ---------------- XP ----------------
## XP para passar do nível lv para o lv + 1
static func need(lv: int) -> int:
	if lv < MAX_ZONE:
		return 200 + 20 * lv
	return 1800 + 12 * (lv - MAX_ZONE)

# ---------------- dados do jogador ----------------
static func data() -> Dictionary:
	var P: Dictionary = Game.profile
	var sid := season_index()
	if not (P.get("bp") is Dictionary) or int(P["bp"].get("season", -1)) != sid:
		# temporada nova (ou primeira vez): tudo do zero
		P["bp"] = {"season": sid, "xp": 0, "dead": false, "upg": false, "gz": [], "gd": [], "seen": 1, "dl": 1}
	if not (P["bp"] as Dictionary).has("dl"):
		_desloca(P["bp"], sid)
	return P["bp"]

## item com "desloca" (battle_pass_seasons.gd) que chegou com a temporada já começada: quem já tinha coletado o nível
## dele ganhou o prêmio que estava lá (e que desceu para o "desloca"); a coleta passa para o "desloca" e o nível fica
## livre para coletar o item novo. Uma vez por temporada ("dl")
static func _desloca(B: Dictionary, sid: int) -> void:
	B["dl"] = 1
	var D: Dictionary = SEASONS_DATA.SEASONS[sid % SEASONS_DATA.SEASONS.size()]
	var tem := {}
	var BI = Game.profile.get("bp_items", [])
	if BI is Array:
		for b in BI:
			if b is Dictionary:
				tem[String((b as Dictionary).get("id", ""))] = true
	for tr in ["zone", "dead"]:
		var got = B.get("gz" if tr == "zone" else "gd")
		if not (got is Array):
			continue
		for it in _desta(D[tr], sid + 1):
			if not (it as Dictionary).has("desloca") or tem.has(String(it.id)):
				continue
			if (got as Array).has(int(it.at)) and not (got as Array).has(int(it.desloca)):
				(got as Array).erase(int(it.at))
				(got as Array).append(int(it.desloca))

## nível máximo que dá para alcançar agora (100 até atualizar para o Dead Pass)
static func cap() -> int:
	var B := data()
	return MAX_LV if bool(B.upg) else MAX_ZONE

## [nível, XP dentro do nível, XP do nível] (o XP que passa do limite fica guardado para depois de atualizar)
static func level_info() -> Array:
	var x := int(data().xp)
	var lv := 1
	var c := cap()
	while lv < c and x >= need(lv):
		x -= need(lv)
		lv += 1
	if lv >= c:
		return [c, need(c), need(c)]
	return [lv, x, need(lv)]

static func level() -> int:
	return int(level_info()[0])

static func add_xp(v: int) -> void:
	if v <= 0:
		return
	var B := data()
	B.xp = int(B.xp) + v
	Game.profile["pass_level"] = level()

## XP de uma partida (fim de partida)
static func record_match(st: Dictionary, win: bool) -> int:
	var place := int(st.get("place", 0))
	var total := maxi(1, int(st.get("total", 100)))
	var v := 120 + int(st.get("kills", 0)) * 60 + int(st.get("time", 0)) / 60 * 15
	if place > 0:
		v += int(300.0 * float(total - place) / float(total))
	if win:
		v += 400
	add_xp(v)
	return v

# ---------------- prêmios ----------------
## estado de um prêmio: 0 bloqueado, 1 pode coletar, 2 coletado, 3 bloqueado por não ter o Dead Pass
static func state(track: String, lv: int) -> int:
	var B := data()
	var got: Array = B.gz if track == "zone" else B.gd
	if got.has(lv):
		return 2
	if track == "dead" and not bool(B.dead):
		return 3
	return 1 if level() >= lv else 0

static func zone_done() -> bool:
	var S := season()
	for lv in S.zone:
		if state("zone", int(lv)) != 2:
			return false
	return true

## dá para atualizar para o Dead Pass (nível 100 e todo o Zone Pass coletado)
static func can_upgrade() -> bool:
	var B := data()
	return not bool(B.upg) and level() >= MAX_ZONE and zone_done()

static func buy_dead() -> bool:
	var P: Dictionary = Game.profile
	var B := data()
	if bool(B.dead) or int(P.get("dz", 0)) < DEAD_PRICE:
		return false
	P["dz"] = int(P.get("dz", 0)) - DEAD_PRICE
	B.dead = true
	Game.save()
	return true

static func upgrade() -> bool:
	var B := data()
	if not bool(B.dead) or not can_upgrade():
		return false
	B.upg = true
	Game.save()
	return true

## compra n níveis (o XP que falta até o nível seguinte, n vezes)
static func buy_levels(n: int) -> bool:
	var P: Dictionary = Game.profile
	var li := level_info()
	n = mini(n, cap() - int(li[0]))
	if n <= 0 or int(P.get("dz", 0)) < LEVEL_PRICE * n:
		return false
	P["dz"] = int(P.get("dz", 0)) - LEVEL_PRICE * n
	var v := int(li[2]) - int(li[1])
	for i in range(1, n):
		v += need(int(li[0]) + i)
	add_xp(v)
	Game.save()
	return true

## coleta o prêmio; devolve o que foi dado ({} se não pode): {name, t, n?}
static func claim(track: String, lv: int) -> Dictionary:
	if state(track, lv) != 1:
		return {}
	var S := season()
	var R: Dictionary = S[track][lv]
	var B := data()
	(B.gz if track == "zone" else B.gd).append(lv)
	var P: Dictionary = Game.profile
	var out := R.duplicate()
	match String(R.t):
		"din":
			P.coins = int(P.coins) + int(R.n)
		"xp":
			add_xp(int(R.n))
		"caixa":
			add_box(String(R.id))        # guardada no inventário (OUTROS > CAIXAS); abre lá
		"cartao":
			# vai para o inventário (OUTROS > CARTÕES); com "dias" some depois desse tempo
			preload("res://scripts/cartoes.gd").add(String(R.get("ct", "sala")), int(R.get("dias", 0)))
		_:
			# item da conta: fica guardado no inventário do passe
			if not (P.get("bp_items") is Array):
				P["bp_items"] = []
			var it := {"id": String(R.id), "t": String(R.t), "name": String(R.name), "rar": String(R.rar), "season": int(S.n)}
			if String(R.t) == "arma":
				preload("res://scripts/gun_skin.gd").on_claim(it)      # temporária: guarda até quando vale e equipa
			elif String(R.t) == "pintura":
				preload("res://scripts/veh_skin.gd").on_claim(it)      # se for temporária: soma os dias e equipa
			elif String(R.t) == "gesto":
				# emote de verdade: vira da conta (e entra sozinho na roda); quem já comprou fica com o mesmo
				var EMO = load("res://scripts/emotes.gd")
				var eid: String = EMO.by_bp(String(R.id))
				if eid != "":
					EMO.dar(eid)
			elif String(R.t) == "pet":
				# a águia de verdade (pets.gd): com "dias" é temporária (o prêmio guardado leva até quando vale) e já
				# fica equipada; quem já comprou fica com a dele para sempre
				load("res://scripts/pets.gd").on_claim(it, R)
			(P["bp_items"] as Array).append(it)
	Game.save()
	return out

## coleta tudo o que dá; devolve a lista do que saiu
static func claim_all() -> Array:
	var S := season()
	var got := []
	for tr in ["zone", "dead"]:
		var keys: Array = (S[tr] as Dictionary).keys()
		keys.sort()
		for lv in keys:
			var r := claim(tr, int(lv))
			if not r.is_empty():
				got.append(r)
	return got

# ---------------- caixas guardadas (Game.profile["caixas"] = {raridade: quantas}) ----------------
static func boxes() -> Dictionary:
	var P: Dictionary = Game.profile
	if not (P.get("caixas") is Dictionary):
		P["caixas"] = {}
	return P["caixas"]

static func box_count(r: String) -> int:
	return int(boxes().get(r, 0))

static func add_box(r: String, n := 1) -> void:
	if not BOXES.has(r):
		return
	var C := boxes()
	C[r] = int(C.get(r, 0)) + n

static func box_icon(r: String) -> String:
	return "res://assets/ui/missoes/caixa_%d.png" % int(BOX_PIC.get(r, 0))

## abre uma caixa guardada: só dinheiro; devolve quanto deu (-1 se não tem caixa dessa)
static func open_box(r: String) -> int:
	var C := boxes()
	if not BOXES.has(r) or int(C.get(r, 0)) <= 0:
		return -1
	C[r] = int(C[r]) - 1
	if int(C[r]) <= 0:
		C.erase(r)
	var bx: Array = BOXES[r]
	var din := randi_range(int(bx[1]), int(bx[2])) / 10 * 10
	var P: Dictionary = Game.profile
	P.coins = int(P.coins) + din
	Game.save()
	return din

static func claimable() -> int:
	var S := season()
	var n := 0
	for tr in ["zone", "dead"]:
		for lv in S[tr]:
			if state(tr, int(lv)) == 1:
				n += 1
	return n
