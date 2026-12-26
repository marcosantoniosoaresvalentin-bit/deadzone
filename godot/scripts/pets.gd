## PETS do jogador. Por enquanto só a ÁGUIA DE RECONHECIMENTO (pet.gd na partida, eagle.gd o modelo).
##  - Ficam em Game.profile["pets"] = ["aguia", ...]. Não é mais de graça: compra na LOJA > ITENS (2500 Moedas DZ).
##    As contas com tudo liberado (Game.ALL_ACCESS) ganham em Game._grant_everything().
##  - Só funciona no Clássico e no Ranqueado (Battle Royale): main.gd não cria a águia no Contra Squad, nas salas
##    personalizadas nem no treino.
##  - Na partida, quem tem manda "ag" no estado (match_net.gd): só aparece a águia dos parceiros que têm.
##  - Equipar/tirar no Inventário > PET (equipada/equipar): tirada, ela não vai para a partida e some do saguão. Equipada,
##    fica pousada do lado do dono no saguão (aguia_pousada.gd: a minha e a dos parceiros, pelo "pet" do cartão).
extends RefCounted

const AGUIA := "aguia"
const PRECO_AGUIA := 2500        # Moedas DZ na loja
const ICONE_AGUIA := "res://assets/pet/aguia_icone.png"
const NOME_AGUIA := "Águia de Reconhecimento"
const DESC_AGUIA := "Voa com você; no reconhecimento marca inimigos a até 100 m por 10 s (recarga de 120 s)"
const DESC_AGUIA_BR := "Voa com você; no reconhecimento marca inimigos a até 100 m por 10 s (recarga de 120 s). Só no Clássico e no Ranqueado."

static func _lista() -> Array:
	var P: Dictionary = Game.profile
	if not (P.get("pets") is Array):
		P["pets"] = []
	return P["pets"]

static func tem(id := AGUIA) -> bool:
	return _lista().has(id)

## equipada? Quem compra já fica com ela equipada (e os perfis de antes desta opção também: sem a chave "pet_eq").
## Tirada no Inventário > PET ela não vai para a partida (sem a águia e sem o botão de reconhecimento) e some do
## saguão — para quem quer jogar sem o poder dela
static func equipada(id := AGUIA) -> bool:
	return tem(id) and String(Game.profile.get("pet_eq", id)) == id

## o pet equipado ("" = nenhum), para o cartão da equipe (os parceiros mostram a águia do meu lado no saguão deles)
static func equipado() -> String:
	return AGUIA if equipada(AGUIA) else ""

## equipa (true) ou tira (false), grava e manda o cartão novo para a equipe
static func equipar(on: bool, id := AGUIA) -> void:
	if on and not tem(id):
		return
	var v := id if on else ""
	if Game.profile.has("pet_eq") and String(Game.profile.pet_eq) == v:
		return
	Game.profile["pet_eq"] = v
	Game.save()
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var soc = (ml as SceneTree).root.get_node_or_null("Social")
		if soc and soc.has_method("publish_card"):
			soc.publish_card()

## dá o pet (não grava: quem chama grava); devolve se mudou
static func dar(id := AGUIA) -> bool:
	var L := _lista()
	if L.has(id):
		return false
	L.append(id)
	return true

## compra com Moedas DZ e grava; false se faltam moedas ou já tem
static func comprar(id := AGUIA) -> bool:
	if tem(id):
		return false
	var P: Dictionary = Game.profile
	if int(P.get("dz", 0)) < PRECO_AGUIA:
		return false
	P["dz"] = int(P.get("dz", 0)) - PRECO_AGUIA
	dar(id)
	Game.save()
	return true
