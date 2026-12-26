## GESTOS DA ÁGUIA: a roda da águia no saguão (tocar na águia pousada do meu lado abre a roda dela, sempre no mesmo
## lugar, em volta dela).
##  - Comprados na LOJA > GESTOS com dinheiro; ficam em Game.profile["ag_gestos"].
##  - Equipados/tirados no Inventário > PET: Game.profile["ag_roda"] = os que entram na roda (quem compra já entra).
##  - O gesto toca na minha águia (aguia_pousada.gd emote) e vai para a equipe (social.gd send_emote com o id "ag_..."):
##    os parceiros veem na águia do meu lado no saguão deles (lobby_social.gd).
##  - As contas com tudo liberado (Game.ALL_ACCESS) ganham em Game._grant_everything().
extends RefCounted

const SLOTS := 4
const LIST := {
	# (o id "ag_grito" ficou o do gesto antigo, o Grito de Guerra: quem tinha continua tendo, agora o Mortal no Ar)
	"ag_grito": {"name": "Mortal no Ar", "icon": "res://assets/emotes/ag_mortal.png", "rar": "epico", "price": 7500, "len": 4.5,
		"desc": "Sobe voando, dá um mortal no ar e pousa de novo."},
	"ag_voo": {"name": "Voo Real", "icon": "res://assets/emotes/ag_voo.png", "rar": "epico", "price": 7500, "len": 6.5,
		"desc": "Decola, dá uma volta inteira em volta de você e pousa."},
}

static func _lista() -> Array:
	var P: Dictionary = Game.profile
	if not (P.get("ag_gestos") is Array):
		P["ag_gestos"] = []
	return P["ag_gestos"]

static func tem(id: String) -> bool:
	return LIST.has(id) and _lista().has(id)

## os gestos da águia que a conta tem, na ordem de LIST
static func owned() -> Array:
	var out := []
	for id in LIST:
		if tem(String(id)):
			out.append(String(id))
	return out

## dá o gesto e já põe na roda (não grava: quem chama grava); devolve se mudou
static func dar(id: String) -> bool:
	if not LIST.has(id) or tem(id):
		return false
	_lista().append(id)
	var r := _roda_crua()
	if not r.has(id) and r.size() < SLOTS:
		r.append(id)
	return true

## à venda na LOJA > GESTOS (dinheiro)
static func a_venda() -> Array:
	var L := []
	for id in LIST:
		if (LIST[id] as Dictionary).has("price"):
			L.append(String(id))
	return L

## compra com dinheiro e grava; false se falta dinheiro ou já tem
static func comprar(id: String) -> bool:
	var it: Dictionary = LIST.get(id, {})
	if not it.has("price") or tem(id):
		return false
	var P: Dictionary = Game.profile
	if int(P.get("coins", 0)) < int(it.price):
		return false
	P["coins"] = int(P.get("coins", 0)) - int(it.price)
	dar(id)
	Game.save()
	return true

static func _roda_crua() -> Array:
	var P: Dictionary = Game.profile
	if not (P.get("ag_roda") is Array):
		P["ag_roda"] = []
	return P["ag_roda"]

## na roda da águia (equipado no Inventário > PET)?
static func equipado(id: String) -> bool:
	return tem(id) and _roda_crua().has(id)

## equipa (true) ou tira (false) da roda e grava; false se a roda está cheia ou não tem
static func equipar(id: String, on: bool) -> bool:
	var r := _roda_crua()
	if on:
		if not tem(id) or r.has(id):
			return false
		if r.size() >= SLOTS:
			return false
		r.append(id)
	else:
		if not r.has(id):
			return false
		r.erase(id)
	Game.save()
	return true

## a roda da águia: os SLOTS lugares ("" = vazio), na ordem em que foram equipados
static func roda() -> Array:
	var out := []
	for x in _roda_crua():
		if tem(String(x)) and not out.has(String(x)) and out.size() < SLOTS:
			out.append(String(x))
	while out.size() < SLOTS:
		out.append("")
	return out

## gesto de águia? (os da rede chegam pelo mesmo "em" dos gestos do personagem, com o id começando em "ag_")
static func e_da_aguia(id: String) -> bool:
	return LIST.has(id)
