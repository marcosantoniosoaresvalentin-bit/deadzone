## DZ ROYALE — itens que podem sair dos baús, tirados dos catálogos que o jogo já tem (nada novo inventado aqui):
##  - ROUPAS: conjuntos, camisetas, calças, calçados, mochilas, óculos e máscaras (outfit.gd) + chaveiros (chaveiros.gd)
##  - ARMAS: skins das armas (gun_skin.gd), separadas por categoria (fuzis, submetralhadoras, escopetas, snipers, pistolas)
##  - VEÍCULOS: skins de avião, helicóptero, moto, carro, planador e paraquedas (veh_skin.gd)
## Ficam de fora: roupa de iniciante, partes de conjunto, o que é só do passe (e exclusivas de passe), pintura grátis.
## Raridade do DZ ROYALE (6): a do item no jogo, com "incomum" = as comuns mais caras e "mítico" = as lendárias do topo
## (a configuração pode trocar a raridade, o peso, as durações ou desligar cada item: itens."tipo:id").
## Entrega: todo prêmio é temporário (some sozinho quando vence; o mesmo item de novo soma o tempo):
##   roupas em Game.profile.roupa_temp {id: até}, chaveiros em chav_temp {id: até}, veículos em veh_temp {"tipo:id": até},
##   armas em gun_temp {skin: até} (o mesmo das skins de presente). Comprar na loja deixa para sempre.
extends RefCounted

const CFG = preload("res://scripts/dz_royale/dzr_config.gd")
const Outfit = preload("res://scripts/outfit.gd")
const CH = preload("res://scripts/chaveiros.gd")
const GS = preload("res://scripts/gun_skin.gd")
const VS = preload("res://scripts/veh_skin.gd")
const TS = preload("res://scripts/tempo_skin.gd")
const ITEMS = preload("res://scripts/items.gd")
const DIA := 86400

## categorias de arma do baú ARMAS: [id, nome, começo do id da arma]
const SUB_ARMAS := [["fuzis", "FUZIS", "rifle_"], ["smg", "SUBMETRALHADORAS", "smg_"], ["escopetas", "ESCOPETAS", "shotgun_"],
	["snipers", "SNIPERS", "sniper_"], ["pistolas", "PISTOLAS", "pistol_"]]
## itens que nunca saem (grátis para todos ou só do passe; os de passe já ficam de fora pelo campo "bp")
const FORA := {"veiculo:heli:soberano": true}

static var _todos := {}            # cat -> Array de itens (catálogo inteiro, sem olhar o jogador)

## catálogo inteiro da categoria (sub = categoria de arma; "" = todas), sem tirar o que o jogador já tem
static func catalogo(cat: String, sub := "") -> Array:
	if not _todos.has(cat):
		_todos[cat] = _montar(cat)
	var out := []
	for it in _todos[cat]:
		if sub == "" or String(it.sub) == sub:
			out.append(it)
	return out

## esquece o catálogo montado (a configuração mudou)
static func limpar() -> void:
	_todos.clear()

static func _montar(cat: String) -> Array:
	var out := []
	match cat:
		"roupas":
			var listas := [[Outfit.SETS, "CONJUNTO"], [Outfit.SHIRTS, "CAMISETA"], [Outfit.PANTS, "CALÇA"],
				[Outfit.SHOES, "CALÇADO"], [Outfit.BAGS, "MOCHILA"]]
			for L in listas:
				var D: Dictionary = L[0]
				for id in D:
					_roupa(out, String(id), D[id], String(L[1]))
			for id in Outfit.ACESS:
				var a: Dictionary = Outfit.ACESS[id]
				_roupa(out, String(id), a, "ÓCULOS" if String(a.get("slot", "")) == "oculos" else "MÁSCARA")
			for id in CH.ITENS:
				var c: Dictionary = CH.ITENS[id]
				if not (c.has("price") or c.has("dz")):
					continue
				out.append(_novo("chav", String(id), "", String(c.name), "CHAVEIRO", _rar_jogo(c),
					String(c.get("rar", "comum")), CH.icone(String(id))))
		"armas":
			for id in GS.SKINS:
				var s: Dictionary = GS.SKINS[id]
				var sid := String(id)
				if GS.exclusiva(sid) or not (s.has("price") or s.has("dz")):
					continue
				var w := String(s.get("w", ""))
				var sub := ""
				for S in SUB_ARMAS:
					if w.begins_with(String(S[2])):
						sub = String(S[0])
				if sub == "":
					continue
				var r := String(s.get("rar", "comum"))
				if r == "lendario" and s.has("mesh"):
					r = "mitico"          # as lendárias com modelo próprio, efeitos e mira especial (M4 Labareda, Kar98 Glacial)
				var arma := String(ITEMS.WEAPONS.get(w, {}).get("name", w))
				var it := _novo("arma", sid, "", String(s.get("name", sid)), arma, r, String(s.get("rar", "comum")),
					String(s.get("icon", "res://assets/ui/armas/%s.png" % sid)))
				it["sub"] = sub
				it["w"] = w
				out.append(it)
		"veiculos":
			for K in VS.KINDS:
				var k := String(K[0])
				for S in VS.SKINS.get(k, []):
					var sid := String(S[0])
					var key := k + ":" + sid
					if (S as Array).size() >= 5 or FORA.has("veiculo:" + key):
						continue          # só do passe / grátis
					if not (VS.PRICE.has(key) or VS.PRICE_DZ.has(key)):
						continue
					var rj := String(S[2])
					var r := rj
					if rj == "comum":
						r = "comum" if int(VS.PRICE.get(key, 0)) <= 1000 else "incomum"
					elif rj == "lendario":
						r = "mitico" if int(VS.PRICE_DZ.get(key, 0)) >= 1600 else "lendario"
					var it := _novo("veiculo", sid, k, String(S[1]), String(K[1]), r, rj, VS.ICONS % [k, sid])
					out.append(it)
	# configuração da equipe: raridade, peso e durações de cada item; desligado não sai
	var cfg := CFG.dados()
	var D2: Dictionary = cfg.get("duracoes", {})
	var fim := []
	for it in out:
		var ic := CFG.item_cfg(String(it.k))
		if ic.has("ativo") and not bool(ic.ativo):
			continue
		if ic.has("rar"):
			it["rar"] = String(ic.rar)
		it["peso"] = float(ic.get("peso", 1.0))
		it["dias"] = ic.get("dias", D2.get(String(it.rar), [[1, 100]]))
		if float(it.peso) <= 0.0:
			continue
		fim.append(it)
	return fim

static func _roupa(out: Array, id: String, it: Dictionary, grupo: String) -> void:
	if it.has("set") or it.has("bp") or Outfit.is_base(id):
		return            # parte de conjunto, do passe ou de iniciante
	if not (it.has("price") or it.has("dz")):
		return
	out.append(_novo("roupa", id, "", String(it.get("name", id)), grupo, _rar_jogo(it), String(it.get("rar", "comum")),
		"res://assets/outfit/%s_icone.png" % id))

## raridade do DZ ROYALE de uma roupa/chaveiro a partir da do jogo
static func _rar_jogo(it: Dictionary) -> String:
	match String(it.get("rar", "comum")):
		"comum":
			return "comum" if int(it.get("price", 0)) <= 700 else "incomum"
		"raro":
			return "raro"
		"epico":
			return "epico"
		"lendario":
			return "mitico" if int(it.get("dz", 0)) >= 1200 else "lendario"
	return "comum"

static func _novo(tipo: String, id: String, kind: String, nome: String, grupo: String, rar: String, rar_jogo: String,
		icone: String) -> Dictionary:
	var k := tipo + ":" + (kind + ":" if kind != "" else "") + id
	return {"k": k, "tipo": tipo, "id": id, "kind": kind, "nome": nome, "grupo": grupo, "rar": rar, "rar_jogo": rar_jogo,
		"icone": icone, "sub": ""}

## item pela chave ("roupa:id", "chav:id", "arma:id", "veiculo:tipo:id"); {} = não existe (ou desligado)
static func por_chave(k: String) -> Dictionary:
	var p := k.split(":")
	var cat := "roupas"
	if p[0] == "arma":
		cat = "armas"
	elif p[0] == "veiculo":
		cat = "veiculos"
	for it in catalogo(cat):
		if String(it.k) == k:
			return it
	return {}

# ---------------- o que o jogador tem ----------------
## o jogador tem para sempre (comprou na loja, pegou no passe...)
static func permanente(it: Dictionary) -> bool:
	match String(it.get("tipo", "")):
		"roupa":
			return Outfit.permanente(String(it.id))
		"chav":
			return CH.permanente(String(it.id))
		"arma":
			return GS.bought(String(it.id))
		"veiculo":
			return VS.bought(String(it.kind), String(it.id))
	return false

## até quando vale o item por tempo (0 = não tem por tempo)
static func ate(it: Dictionary) -> int:
	var P: Dictionary = Game.profile
	match String(it.get("tipo", "")):
		"roupa":
			return Outfit.temp_ate(String(it.id))
		"chav":
			return CH.temp_ate(String(it.id))
		"arma":
			return GS.temp_until(String(it.id))
		"veiculo":
			return VS.temp_until(String(it.kind), String(it.id))
	return 0

## pode sair para este jogador: serve no personagem dele (roupa) e, se configurado, ele ainda não tem para sempre
static func elegivel(it: Dictionary, ch := "") -> bool:
	if String(it.tipo) == "roupa" and not Outfit.serve(String(it.id), ch):
		return false
	if bool(CFG.dados().get("excluir_permanentes", true)) and permanente(it):
		return false
	return true

## itens que podem sair para o jogador, separados por raridade
static func por_raridade(cat: String, sub := "", ch := "") -> Dictionary:
	var out := {}
	for r in CFG.RARS:
		out[r] = []
	for it in catalogo(cat, sub):
		if elegivel(it, ch):
			(out[String(it.rar)] as Array).append(it)
	return out

# ---------------- entrega ----------------
## dá o item por "dias" dias a partir de "agora" (hora firme da nuvem) e devolve até quando ele vale.
## repetido = "somar": soma ao tempo que ainda falta; "maior": fica o que durar mais. Não grava (quem chama grava).
static func entregar(it: Dictionary, dias: int, agora: int, repetido := "somar") -> int:
	var P: Dictionary = Game.profile
	var seg := maxi(dias, 1) * DIA
	var chave := ""
	var loja := ""
	var atual := ate(it)
	match String(it.tipo):
		"roupa":
			loja = "roupa_temp"
			chave = String(it.id)
		"chav":
			loja = "chav_temp"
			chave = String(it.id)
		"arma":
			loja = "gun_temp"
			chave = String(it.id)
		"veiculo":
			loja = "veh_temp"
			chave = String(it.kind) + ":" + String(it.id)
	if loja == "":
		return 0
	var novo := maxi(atual, agora) + seg if repetido != "maior" else maxi(atual, agora + seg)
	var T = P.get(loja, {})
	if not (T is Dictionary):
		T = {}
	(T as Dictionary)[chave] = novo
	P[loja] = T
	return novo

## limpa das listas de tempo o que venceu há mais de 30 dias (o perfil não cresce para sempre)
static func podar(agora: int) -> void:
	var P: Dictionary = Game.profile
	for loja in ["roupa_temp", "chav_temp", "veh_temp"]:
		var T = P.get(loja)
		if not (T is Dictionary):
			continue
		for k in (T as Dictionary).keys():
			if int(T[k]) < agora - 30 * DIA:
				(T as Dictionary).erase(k)

## categoria de arma do baú ARMAS pelo id ("fuzis"...): nome na tela
static func nome_sub(sub: String) -> String:
	for S in SUB_ARMAS:
		if String(S[0]) == sub:
			return String(S[1])
	return ""
