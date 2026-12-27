## CHAVEIROS da mochila (modelos feitos em código: tools/build_chaveiros.gd -> assets/chaveiros/<id>.res, ícone
## assets/chaveiros/<id>_icone.png).
##  - Nenhum é de graça: os comuns e os raros custam dinheiro (as notas, "price"), os top (épicos e lendários, com efeito
##    animado e corrente dourada) custam Moedas DZ ("dz"). Ficam à venda na LOJA > CHAVEIROS.
##  - Comprados ficam em Game.profile["chav"] = [ids]; os pendurados em Game.profile["chav_eq"] = 6 lugares (LUGARES:
##    dois em cada lateral e dois no zíper da frente), "" = vazio. Cada chaveiro fica em um lugar só.
##  - Na mochila: mochila.gd lê a meta "chav" do personagem (os 6 lugares) e mochila_fis.gd pendura (chav_fis.gd) nos
##    ganchos do corpo da mochila (tools/build_mochila.gd, metadado "ganchos", na mesma ordem dos LUGARES).
##  - Na rede: cada chaveiro tem um código de 2 letras ("c"); os 6 lugares vão em "kc" (12 letras, "--" = vazio).
extends RefCounted

const TS = preload("res://scripts/tempo_skin.gd")
const LUGARES := ["esq0", "esq1", "dir0", "dir1", "frente0", "frente1"]
## os 3 locais da mochila no editor (cada um com 2 lugares)
const LOCAIS := [["esq", "Lateral esquerda", [0, 1]], ["dir", "Lateral direita", [2, 3]], ["frente", "Zíper da frente", [4, 5]]]

## "c" = código da rede (nunca mudar); "rar": comum/raro (dinheiro), epico/lendario (Moedas DZ)
const ITENS := {
	# ---- dinheiro: comuns ----
	"plaqueta": {"c": "pl", "name": "Plaqueta Militar", "desc": "Plaqueta de aço com borda de borracha preta e letras em relevo", "rar": "comum", "price": 500},
	"cartucho": {"c": "ca", "name": "Cartucho", "desc": "Cartucho de fuzil em latão com ponta vermelha", "rar": "comum", "price": 450},
	"dado": {"c": "da", "name": "Dado da Sorte", "desc": "Dado marfim com pontos pretos e argola de rosca", "rar": "comum", "price": 450},
	"mosquetao": {"c": "mo", "name": "Mosquetão", "desc": "Mosquetão laranja com chaveirinho trançado de paracord", "rar": "comum", "price": 500},
	"apito": {"c": "ap", "name": "Apito de Resgate", "desc": "Apito laranja de sobrevivência", "rar": "comum", "price": 450},
	"pimenta": {"c": "pi", "name": "Pimenta Ardida", "desc": "Pimenta vermelha brilhante com cabinho verde", "rar": "comum", "price": 550},
	"abacaxi": {"c": "ab", "name": "Abacaxi", "desc": "Abacaxi dourado com coroa de folhas", "rar": "comum", "price": 600},
	"patinho": {"c": "pa", "name": "Patinho Soldado", "desc": "Patinho de borracha de capacete camuflado, pronto para o combate", "rar": "comum", "price": 650},
	"ferradura": {"c": "fe", "name": "Ferradura da Sorte", "desc": "Ferradura de aço gasto, aberta para cima", "rar": "comum", "price": 550},
	"raio": {"c": "ra", "name": "Raio Amarelo", "desc": "Raio de esmalte amarelo com contorno escuro", "rar": "comum", "price": 500},
	"estrela": {"c": "es", "name": "Estrela Militar", "desc": "Estrela de esmalte verde-oliva com aro de prata e estrelinha branca", "rar": "comum", "price": 600},
	"lua": {"c": "lu", "name": "Lua Crescente", "desc": "Lua crescente cor de creme com crateras e estrelinha de ouro", "rar": "comum", "price": 650},
	"bola": {"c": "bo", "name": "Bola de Futebol", "desc": "Bola de futebol clássica de gomos brancos e pentágonos pretos", "rar": "comum", "price": 550},
	"cacto": {"c": "ct", "name": "Cacto", "desc": "Cacto espinhudo com florzinha rosa num vasinho de barro", "rar": "comum", "price": 600},
	"peixe": {"c": "px", "name": "Peixinho", "desc": "Peixinho em degradê amarelo-turquesa com olhão brilhante", "rar": "comum", "price": 650},
	"coracao": {"c": "co", "name": "Coração", "desc": "Coração de esmalte vermelho com moldura dourada", "rar": "comum", "price": 700},
	# ---- dinheiro: raros ----
	"bussola": {"c": "bu", "name": "Bússola", "desc": "Bússola de bolso dourada com aro serrilhado e agulha vermelha", "rar": "raro", "price": 950},
	"lanterna": {"c": "la", "name": "Lanterninha", "desc": "Lanterna mini de alumínio com a lente acesa", "rar": "raro", "price": 900},
	"ancora": {"c": "an", "name": "Âncora", "desc": "Âncora de metal com corda enrolada", "rar": "raro", "price": 1000},
	"caveira": {"c": "cv", "name": "Caveira de Metal", "desc": "Caveira de prata envelhecida sobre ossos cruzados", "rar": "raro", "price": 1200},
	"granadinha": {"c": "gr", "name": "Granadinha", "desc": "Granadinha de gomos verde-oliva pendurada pela argola de puxar", "rar": "raro", "price": 1100},
	"chave": {"c": "ch", "name": "Chave Antiga", "desc": "Chave antiga de latão com trevo vazado e pedrinha vermelha", "rar": "raro", "price": 1000},
	"ficha_dz": {"c": "fd", "name": "Ficha DZ", "desc": "Ficha DZ de ouro com anel vermelho e relevo nos dois lados", "rar": "raro", "price": 1300},
	"capacete": {"c": "cp", "name": "Capacete Mini", "desc": "Capacete verde-oliva com óculos âmbar e jugular de couro", "rar": "raro", "price": 1150},
	# ---- Moedas DZ: top ----
	"cristal": {"c": "cr", "name": "Cristal Neon", "desc": "Gema de neon lapidada que pulsa com uma faixa de luz subindo", "rar": "epico", "dz": 450},
	"chama": {"c": "cm", "name": "Chama Eterna", "desc": "Lanterna de ouro com uma chama viva que nunca se apaga", "rar": "epico", "dz": 500},
	"holograma": {"c": "ho", "name": "Holograma DZ", "desc": "Projetor que exibe o DZ num holograma ciano tremeluzente", "rar": "epico", "dz": 400},
	"ampulheta": {"c": "am", "name": "Ampulheta Dourada", "desc": "Ampulheta de ouro e madeira com areia dourada que brilha", "rar": "epico", "dz": 450},
	"plasma": {"c": "pz", "name": "Tubo de Plasma", "desc": "Plasma vivo preso no vidro: raios violeta e ciano que nunca param", "rar": "epico", "dz": 500},
	"asas": {"c": "as", "name": "Asas de Luz", "desc": "Asas de penas e ouro com um coração lapidado que bate de verdade", "rar": "epico", "dz": 550},
	"nucleo": {"c": "nu", "name": "Núcleo de Energia", "desc": "Núcleo de energia pura girando num giroscópio de três anéis", "rar": "lendario", "dz": 650},
	"galaxia": {"c": "ga", "name": "Globo Galáxia", "desc": "Uma galáxia inteira girando dentro de um globo de vidro", "rar": "lendario", "dz": 700},
	"caveira_gelo": {"c": "cg", "name": "Caveira de Gelo", "desc": "Caveira de gelo eterno que brilha por dentro e pinga sem parar", "rar": "lendario", "dz": 650},
	"coroa": {"c": "cc", "name": "Coroa Real", "desc": "Coroa real de ouro e veludo, cravejada de rubis, safiras e esmeraldas", "rar": "lendario", "dz": 800},
	"dragao": {"c": "dr", "name": "Dragão de Jade", "desc": "Dragão de jade com veios de ouro vivos guardando a pérola sagrada", "rar": "lendario", "dz": 800},
	"granada_ouro": {"c": "go", "name": "Granada de Ouro", "desc": "Granada de ouro maciço com rubi engastado: puro luxo explosivo", "rar": "lendario", "dz": 750},
}

static var _por_codigo := {}

static func info(id: String) -> Dictionary:
	return ITENS.get(id, {})

static func top(id: String) -> bool:
	return info(id).has("dz")

## corrente do chaveiro: "ouro" nos top, "prata" nos outros
static func corrente(id: String) -> String:
	return "ouro" if top(id) else "prata"

static func icone(id: String) -> String:
	return "res://assets/chaveiros/%s_icone.png" % id

## à venda (dinheiro primeiro, do mais barato ao mais caro; depois Moedas DZ)
static func a_venda(dz: bool) -> Array:
	var L := []
	for id in ITENS:
		if (ITENS[id] as Dictionary).has("dz") == dz:
			L.append(String(id))
	var k := "dz" if dz else "price"
	L.sort_custom(func(a, b): return int(ITENS[a][k]) < int(ITENS[b][k]) or (int(ITENS[a][k]) == int(ITENS[b][k]) and a < b))
	return L

## tela de carregamento da partida (aquecer.gd): os materiais de todos os chaveiros e das correntes (vêm dentro das
## malhas). Os chaveiros dos outros jogadores só chegam pela rede no meio da partida: sem isto o shader de cada um
## era montado na primeira vez que ele aparecia perto (engasgo justo quando o outro chega perto)
static func aquecer_mats() -> Array:
	var out := []
	for id in ITENS.keys() + ["corrente_ouro", "corrente_prata"]:
		var p := "res://assets/chaveiros/%s.res" % id
		if not ResourceLoader.exists(p):
			continue
		var m: Mesh = load(p)
		for i in m.get_surface_count():
			var mt := m.surface_get_material(i)
			if mt:
				out.append(mt)
	return out

static func _lista() -> Array:
	var P: Dictionary = Game.profile
	if not (P.get("chav") is Array):
		P["chav"] = []
	return P["chav"]

## tem o chaveiro: comprado (para sempre) ou ganho por tempo no DZ ROYALE (Game.profile.chav_temp = {id: até quando})
static func tem(id: String) -> bool:
	return _lista().has(id) or temp_ate(id) > TS.now()

## comprado (para sempre), sem contar o ganho por tempo
static func permanente(id: String) -> bool:
	return _lista().has(id)

## até quando vale o chaveiro ganho por tempo (0 = não tem por tempo)
static func temp_ate(id: String) -> int:
	var T = Game.profile.get("chav_temp")
	return int((T as Dictionary).get(id, 0)) if T is Dictionary else 0

static func meus() -> Array:
	var out: Array = _lista().filter(func(id): return ITENS.has(String(id)))
	var T = Game.profile.get("chav_temp")
	if T is Dictionary:
		var agora := TS.now()
		for id in T:
			var cid := String(id)
			if ITENS.has(cid) and not out.has(cid) and int(T[id]) > agora:
				out.append(cid)
	return out

## dá o chaveiro (não grava: quem chama grava); devolve se mudou
static func dar(id: String) -> bool:
	if not ITENS.has(id) or permanente(id):
		return false
	_lista().append(id)
	return true

## compra (dinheiro ou Moedas DZ) e grava; false se falta saldo ou já tem
static func comprar(id: String) -> bool:
	var it := info(id)
	if it.is_empty() or permanente(id):
		return false
	var P: Dictionary = Game.profile
	if it.has("dz"):
		if int(P.get("dz", 0)) < int(it.dz):
			return false
		P["dz"] = int(P.get("dz", 0)) - int(it.dz)
	else:
		if int(P.get("coins", 0)) < int(it.price):
			return false
		P["coins"] = int(P.get("coins", 0)) - int(it.price)
	dar(id)
	Game.save()
	return true

## os 6 lugares pendurados (só chaveiros que o jogador tem)
static func equipados() -> Array:
	var P: Dictionary = Game.profile
	var E = P.get("chav_eq", [])
	var out := []
	for k in LUGARES.size():
		var id := String(E[k]) if E is Array and k < (E as Array).size() else ""
		out.append(id if id != "" and ITENS.has(id) and tem(id) else "")
	return out

## pendura (id) ou tira ("") no lugar k e grava; o mesmo chaveiro sai do lugar em que estava
static func equipar(k: int, id: String) -> void:
	if k < 0 or k >= LUGARES.size():
		return
	var E := equipados()
	if id != "":
		if not tem(id):
			return
		for j in E.size():
			if E[j] == id:
				E[j] = ""
	E[k] = id
	Game.profile["chav_eq"] = E
	Game.save()

## rede: 6 lugares -> 12 letras ("" se nenhum)
static func codigo(ids: Array) -> String:
	var s := ""
	var algum := false
	for k in LUGARES.size():
		var id := String(ids[k]) if k < ids.size() else ""
		if ITENS.has(id):
			s += String(ITENS[id].c)
			algum = true
		else:
			s += "--"
	return s if algum else ""

## rede: 12 letras -> 6 lugares
static func de_codigo(s: String) -> Array:
	if _por_codigo.is_empty():
		for id in ITENS:
			_por_codigo[String(ITENS[id].c)] = String(id)
	var out := []
	for k in LUGARES.size():
		var c := s.substr(k * 2, 2) if s.length() >= k * 2 + 2 else "--"
		out.append(String(_por_codigo.get(c, "")))
	return out
