## ENTRADAS: a chegada do personagem quando ele entra numa equipe (no saguão, todo mundo da equipe vê).
## Uma equipada por vez: Game.profile["entrada"] ("" = nenhuma, chega como sempre). As da conta ficam em
## Game.profile["entradas"] = [ids]. Compra na LOJA > ENTRADAS com Moedas DZ ("dz"); as contas com tudo liberado
## (game.gd ALL_ACCESS) ganham todas. A equipada vai no cartão da equipe (social.gd my_card, campo "en"): é assim que
## os parceiros sabem qual entrada tocar quando você chega. Quem toca é lobby_social.gd (parceiro que acabou de entrar)
## e lobby.gd play_entrada() (você, quando entra na equipe de alguém, e a prévia do inventário).
## Para uma entrada nova: o efeito num script próprio (como entrada_tele.gd: tocar(personagem), sinal terminou,
## materiais_aquecer()) e uma linha em LIST.
extends RefCounted

const LIST := {
	# um raio de luz cai do céu, o feixe abre e o personagem se monta em holograma azul dos pés à cabeça
	"teleporte": {"name": "Teletransporte", "rar": "lendario", "dz": 1500, "len": 2.95,
		"icon": "res://assets/entradas/teleporte.png", "fx": "res://scripts/entrada_tele.gd",
		"desc": "Um raio de luz cai do céu, o feixe abre e você se monta em holograma azul dos pés à cabeça até aparecer de verdade."},
	# um rasgo de luz abre um portal atrás do lugar e o personagem sai andando de dentro do redemoinho
	"portal": {"name": "Portal", "rar": "lendario", "dz": 1500, "len": 3.1,
		"icon": "res://assets/entradas/portal.png", "fx": "res://scripts/entrada_portal.gd",
		"desc": "Um rasgo de luz abre um portal atrás de você, o redemoinho gira e você sai andando lá de dentro cheio de energia. Depois ele se fecha num estouro."},
	# o helicóptero da partida chega voando, para lá em cima e joga a corda; o personagem desce escorregando, solta perto
	# do chão e cai no pouso de herói levantando poeira, e o helicóptero vai embora subindo
	"helicoptero": {"name": "Helicóptero", "rar": "lendario", "dz": 1500, "len": 5.45,
		"icon": "res://assets/entradas/helicoptero.png", "fx": "res://scripts/entrada_heli.gd",
		"desc": "O helicóptero chega voando, para lá em cima e joga a corda. Você desce escorregando, solta perto do chão e cai no pouso de herói levantando poeira. Depois ele vai embora subindo."},
}

static func _lista() -> Array:
	var P: Dictionary = Game.profile
	if not (P.get("entradas") is Array):
		P["entradas"] = []
	return P["entradas"]

## entradas que a conta tem, na ordem de LIST
static func owned() -> Array:
	var out := []
	for id in LIST:
		if tem(String(id)):
			out.append(String(id))
	return out

static func tem(id: String) -> bool:
	return LIST.has(id) and _lista().has(id)

## dá a entrada (não grava: quem chama grava); devolve se mudou
static func dar(id: String) -> bool:
	if not LIST.has(id) or tem(id):
		return false
	_lista().append(id)
	return true

## à venda na LOJA > ENTRADAS (Moedas DZ), da mais barata à mais cara
static func a_venda() -> Array:
	var L := []
	for id in LIST:
		if (LIST[id] as Dictionary).has("dz"):
			L.append(String(id))
	L.sort_custom(func(a, b): return int(LIST[a].dz) < int(LIST[b].dz) or (int(LIST[a].dz) == int(LIST[b].dz) and a < b))
	return L

## compra com Moedas DZ e grava; false se faltam moedas, já tem ou não está à venda
static func comprar(id: String) -> bool:
	var it: Dictionary = LIST.get(id, {})
	if not it.has("dz") or tem(id):
		return false
	var P: Dictionary = Game.profile
	if int(P.get("dz", 0)) < int(it.dz):
		return false
	P["dz"] = int(P.get("dz", 0)) - int(it.dz)
	dar(id)
	if equipada() == "":
		P["entrada"] = id
	Game.save()
	_avisar_equipe()
	return true

## a entrada equipada ("" = nenhuma; uma que a conta não tem mais não vale)
static func equipada() -> String:
	var id := String(Game.profile.get("entrada", ""))
	return id if tem(id) else ""

## equipa ("" tira), grava e manda o cartão novo para a equipe
static func equipar(id: String) -> void:
	if id != "" and not tem(id):
		return
	if String(Game.profile.get("entrada", "")) == id:
		return
	Game.profile["entrada"] = id
	Game.save()
	_avisar_equipe()

## o cartão da equipe leva a entrada equipada: manda de novo para os parceiros já saberem
static func _avisar_equipe() -> void:
	var ml := Engine.get_main_loop()
	if not (ml is SceneTree):
		return
	var soc = (ml as SceneTree).root.get_node_or_null("Social")
	if soc and soc.has_method("publish_card"):
		soc.publish_card()

## nome traduzido (para avisos)
static func nome(id: String) -> String:
	return Game.t(String(LIST.get(id, {}).get("name", "")))

static func duracao(id: String) -> float:
	return float(LIST.get(id, {}).get("len", 0.0))

## toca a entrada no personagem: o efeito fica em "pai" (não no personagem) e some sozinho no fim.
## plano: som sem posição (a vitrine do inventário é outro mundo 3D). Devolve o efeito (sinal "terminou") ou null
static func tocar(id: String, pai: Node, personagem: Node3D, plano := false) -> Node:
	var it: Dictionary = LIST.get(id, {})
	if it.is_empty() or pai == null or personagem == null or not is_instance_valid(personagem):
		return null
	if not pai.is_inside_tree() or not personagem.is_inside_tree():
		return null
	var sc = load(String(it.fx))
	if sc == null:
		return null
	var fx = sc.new()
	fx.set("som_plano", plano)
	pai.add_child(fx)
	fx.tocar(personagem)
	return fx

## materiais de todos os efeitos, para o saguão montar os shaders antes da primeira entrada
static func materiais_aquecer() -> Array:
	var out := []
	var vistos := {}
	for id in LIST:
		var p := String(LIST[id].fx)
		if vistos.has(p):
			continue
		vistos[p] = true
		var sc = load(p)
		if sc:
			out.append_array(sc.materiais_aquecer())
	return out
