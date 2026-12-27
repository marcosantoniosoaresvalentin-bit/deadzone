## CAIXAS: todas as caixas que o jogador ganha (passe, missões, presentes e ranking) e o que sai de cada uma.
##  - Ficam guardadas em Game.profile["caixas"] = {tipo: quantas} (Inventário > OUTROS > CAIXAS, wardrobe.gd).
##  - Tipos: "comum", "raro", "epico", "lendario" (passe: dinheiro sorteado na faixa de battle_pass.gd BOXES);
##    "m:<aba>:<i>" (missões: o dinheiro da caixa i da aba d/w/c, missions.gd BOX_REW);
##    "rk<N>" (ranking, N = 1 a 10: prêmio da colocação, RANK).
##  - Abrir: tira uma do inventário, entrega o que tem dentro e devolve a lista de itens para a animação mostrar,
##    no mesmo formato dos presentes (presentes.gd): {"tipo": "din"|"dz"|"arma", ...}.
## A tela de ganhar (ABRIR ou OK) e de abrir fica em caixa_tela.gd.
extends RefCounted

const BP = preload("res://scripts/battle_pass.gd")
const MS = preload("res://scripts/missions.gd")
const GS = preload("res://scripts/gun_skin.gd")
const TS = preload("res://scripts/tempo_skin.gd")
const DIA := 86400

## prêmio de cada colocação do ranking: do 1º ao 3º, skin lendária PARA SEMPRE + Moedas DZ; do 4º ao 10º,
## dinheiro + skin lendária por alguns dias. A skin é sorteada entre as lendárias que a pessoa ainda não tem.
const RANK := {
	1: {"nome": "Caixa do Campeão", "dz": 3000, "dias": 0},
	2: {"nome": "Caixa de Prata", "dz": 2000, "dias": 0},
	3: {"nome": "Caixa de Bronze", "dz": 1000, "dias": 0},
	4: {"nome": "Caixa Rubi", "din": 25000, "dias": 21},
	5: {"nome": "Caixa Safira", "din": 20000, "dias": 18},
	6: {"nome": "Caixa Ametista", "din": 16000, "dias": 15},
	7: {"nome": "Caixa Esmeralda", "din": 13000, "dias": 12},
	8: {"nome": "Caixa Quartzo", "din": 10000, "dias": 10},
	9: {"nome": "Caixa Turquesa", "din": 8000, "dias": 8},
	10: {"nome": "Caixa Ônix", "din": 6000, "dias": 7},
}
const RANK_COR := {1: Color(1.0, 0.78, 0.22), 2: Color(0.82, 0.87, 0.94), 3: Color(0.86, 0.5, 0.26), 4: Color(0.95, 0.2, 0.25),
	5: Color(0.25, 0.48, 1.0), 6: Color(0.68, 0.35, 1.0), 7: Color(0.2, 0.85, 0.48), 8: Color(1.0, 0.42, 0.72),
	9: Color(0.15, 0.85, 0.88), 10: Color(0.62, 0.66, 0.72)}
const MS_RAR := ["comum", "comum", "raro", "epico", "lendario"]
const MS_ABA := {"d": "Missões diárias", "w": "Missões semanais", "c": "Desafios da conta"}
## a caixa 3D (caixa_tela.gd): cor da pintura (sRGB) e metal (0 = o do modelo, 1 = ouro, 2 = cromo, 3 = cobre).
## As cores das imagens (assets/ui/missoes/caixa_N.png, N = 0 a 4, e assets/ui/ranking/caixa_N.png), um pouco mais
## vivas na 3D por causa da luz.
const TINTA_IMG := [Color(0.36, 0.37, 0.39), Color(0.34, 0.4, 0.2), Color(0.22, 0.36, 0.56), Color(0.42, 0.24, 0.56),
	Color(0.74, 0.57, 0.17)]
const TINTA_RANK := {1: [Color(0.075, 0.068, 0.072), 1], 2: [Color(0.64, 0.67, 0.72), 2], 3: [Color(0.47, 0.24, 0.1), 3],
	4: [Color(0.7, 0.06, 0.11), 0], 5: [Color(0.09, 0.23, 0.74), 0], 6: [Color(0.46, 0.14, 0.7), 0],
	7: [Color(0.05, 0.52, 0.28), 0], 8: [Color(0.88, 0.27, 0.6), 0], 9: [Color(0.04, 0.58, 0.62), 0],
	10: [Color(0.27, 0.28, 0.3), 0]}

# ---------------- o que é cada caixa ----------------
static func existe(k: String) -> bool:
	return not info(k).is_empty()

## {nome, img, rar, cor, desc, ordem}
static func info(k: String) -> Dictionary:
	if BP.BOXES.has(k):
		var b: Array = BP.BOXES[k]
		return {"nome": String(b[0]), "img": BP.box_icon(k), "rar": k, "cor": BP.RAR_COL[k],
			"desc": Game.t("Dinheiro de %s a %s") % [BP._num(int(b[1])), BP._num(int(b[2]))], "ordem": 20 + BP.BOX_ORDER.find(k)}
	if k.begins_with("m:"):
		var p := k.split(":")
		if p.size() != 3 or not MS.BOX_REW.has(p[1]):
			return {}
		var i := int(p[2])
		if i < 0 or i >= 5:
			return {}
		return {"nome": String(MS.BOX_NAME[i]), "img": "res://assets/ui/missoes/caixa_%d.png" % i, "rar": String(MS_RAR[i]),
			"cor": MS.BOX_COL[i], "desc": "%s · $ %s" % [String(MS_ABA[p[1]]), BP._num(int(MS.BOX_REW[p[1]][i]))], "ordem": 30 + i}
	if k.begins_with("rk"):
		var n := int(k.substr(2))
		if not RANK.has(n):
			return {}
		var R: Dictionary = RANK[n]
		return {"nome": String(R.nome), "img": "res://assets/ui/ranking/caixa_%d.png" % n, "rar": "lendario" if n <= 3 else "epico",
			"cor": RANK_COR[n], "desc": Game.t("%dº lugar do ranking · %s") % [n, conteudo(n)], "ordem": n, "pos": n}
	return {}

## como a caixa 3D fica pintada: {"tinta": Color (sRGB), "metal": 0 a 3}
static func aparencia(k: String) -> Dictionary:
	if k.begins_with("rk"):
		var r: Array = TINTA_RANK.get(int(k.substr(2)), [TINTA_IMG[4], 0])
		return {"tinta": r[0], "metal": int(r[1])}
	var i := 0
	if BP.BOXES.has(k):
		i = int(BP.BOX_PIC.get(k, 0))
	elif k.begins_with("m:"):
		i = clampi(int(k.get_slice(":", 2)), 0, 4)
	return {"tinta": TINTA_IMG[i], "metal": 0}

## o que vem na caixa do ranking, em texto
static func conteudo(n: int) -> String:
	var R: Dictionary = RANK.get(n, {})
	if R.is_empty():
		return ""
	if int(R.get("dias", 0)) <= 0:
		return Game.t("Skin lendária para sempre + %s Moedas DZ") % BP._num(int(R.dz))
	return Game.t("$ %s + skin lendária por %d dias") % [BP._num(int(R.din)), int(R.dias)]

# ---------------- inventário ----------------
static func todas() -> Dictionary:
	return BP.boxes()

static func qtd(k: String) -> int:
	return int(todas().get(k, 0))

static func add(k: String, n := 1) -> void:
	if not existe(k):
		return
	var C := todas()
	C[k] = int(C.get(k, 0)) + n

## caixas guardadas, na ordem do inventário: ranking, passe (lendária primeiro) e missões
static func lista() -> Array:
	var out := []
	var C := todas()
	for k in C:
		if int(C[k]) > 0 and existe(String(k)):
			var I := info(String(k))
			I["k"] = String(k)
			I["n"] = int(C[k])
			out.append(I)
	out.sort_custom(func(a, b): return int(a.ordem) < int(b.ordem))
	return out

# ---------------- abrir ----------------
## tira uma caixa do inventário, entrega o que tem dentro e devolve os itens ([] se não tem a caixa)
static func abrir(k: String) -> Array:
	var C := todas()
	if not existe(k) or int(C.get(k, 0)) <= 0:
		return []
	C[k] = int(C[k]) - 1
	if int(C[k]) <= 0:
		C.erase(k)
	var itens := sortear(k)
	for it in itens:
		entregar(it)
	Game.save()
	return itens

## o que sai da caixa (sem entregar)
static func sortear(k: String) -> Array:
	if BP.BOXES.has(k):
		var b: Array = BP.BOXES[k]
		return [{"tipo": "din", "n": randi_range(int(b[1]), int(b[2])) / 10 * 10}]
	if k.begins_with("m:"):
		var p := k.split(":")
		var out_m := [{"tipo": "din", "n": int(MS.BOX_REW[p[1]][int(p[2])])}]
		# caixa das 100 estrelas: também um Cartão DZ Comum (DZ ROYALE; quantidade na configuração, 0 = desligado)
		var nc: int = load("res://scripts/dz_royale/dzr_config.gd").fonte("missao_100")
		if int(p[2]) == MS.BOX_AT.size() - 1 and nc > 0:
			out_m.append({"tipo": "dzc", "n": nc})
		return out_m
	if k.begins_with("rk"):
		var n := int(k.substr(2))
		var R: Dictionary = RANK.get(n, {})
		var dias := int(R.get("dias", 0))
		var sk := sortear_lendaria(dias <= 0)
		var out := []
		if sk != "":
			out.append({"tipo": "arma", "id": sk, "dias": dias})
		if dias <= 0:
			# já tem todas as lendárias para sempre: o valor de uma vira Moedas DZ
			out.append({"tipo": "dz", "n": int(R.dz) + (0 if sk != "" else 1800)})
		else:
			out.append({"tipo": "din", "n": int(R.din) + (0 if sk != "" else 10000)})
		return out
	return []

## skin lendária sorteada: para sempre, entre as que a pessoa ainda não comprou; por dias, de preferência uma que
## ela nem tem agora ("" = já tem todas). As exclusivas de passe ("excl", gun_skin.gd) nunca entram no sorteio
static func sortear_lendaria(sempre: bool) -> String:
	var livres := []
	var nao_tem := []
	for id in GS.SKINS:
		if String(GS.SKINS[id].get("rar", "")) != "lendario" or GS.bought(String(id)) or GS.exclusiva(String(id)):
			continue
		livres.append(String(id))
		if not GS.owned(String(id)):
			nao_tem.append(String(id))
	if livres.is_empty():
		return ""
	if not sempre and not nao_tem.is_empty():
		return String(nao_tem[randi() % nao_tem.size()])
	return String(livres[randi() % livres.size()])

# ---------------- entregar ----------------
## entrega um item (dinheiro, Moedas DZ, skin de arma ou caixa) — sem salvar
static func entregar(it: Dictionary) -> void:
	var P: Dictionary = Game.profile
	match String(it.get("tipo", "")):
		"din":
			P.coins = int(P.coins) + int(it.get("n", 0))
		"dz":
			P["dz"] = int(P.get("dz", 0)) + int(it.get("n", 0))
		"caixa":
			add(String(it.get("id", "comum")))
		"arma":
			ganhar_arma(String(it.get("id", "")), int(it.get("dias", 0)))
		"dzc", "dzt":
			# cartões do DZ ROYALE (dzr.gd); a caixa das missões é a única que dá
			var n := clampi(int(it.get("n", 1)), 1, 50)
			var c := n if String(it.get("tipo", "")) == "dzc" else 0
			load("res://scripts/dz_royale/dzr.gd").ganhar_cartoes(c, n - c, "missao")

## skin de arma ganha: dias <= 0 = para sempre (como comprada); senão soma os dias ao tempo que ainda falta.
## Não equipa sozinha (a tela mostra EQUIPAR ou OK). Exclusiva de passe ("excl") não sai de caixa nem de presente
static func ganhar_arma(sk: String, dias: int) -> void:
	if not GS.SKINS.has(sk) or GS.bought(sk) or GS.exclusiva(sk):
		return
	var P: Dictionary = Game.profile
	if dias <= 0:
		var L = P.get("gun_skins", [])
		if not (L is Array):
			L = []
		if not (L as Array).has(sk):
			(L as Array).append(sk)
		P["gun_skins"] = L
		return
	var G = P.get("gun_temp", {})
	if not (G is Dictionary):
		G = {}
	(G as Dictionary)[sk] = maxi(GS.temp_until(sk), TS.now()) + dias * DIA
	P["gun_temp"] = G
