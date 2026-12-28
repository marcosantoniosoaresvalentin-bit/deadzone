## PETS do jogador. Por enquanto só a ÁGUIA DE RECONHECIMENTO (pet.gd na partida, eagle.gd o modelo), em dois visuais:
##  - "aguia": a Águia de Reconhecimento (LOJA > ITENS, 2500 Moedas DZ);
##  - "aguia_fogo": a ÁGUIA DE FOGO, lendária (LOJA > ITENS, 5000 Moedas DZ, para sempre; no Dead Pass da Temporada 1 ela
##    é TEMPORÁRIA: "dias" no prêmio). É a mesma águia com o mesmo reconhecimento (quem só tem ela também tem a águia),
##    com outro visual (eagle.gd skin "fogo", aguia_fogo.gd). Só uma vai equipada: equipar uma tira a outra.
##  - As compradas ficam em Game.profile["pets"] = ["aguia", "aguia_fogo", ...] (para sempre). A do passe fica no prêmio
##    guardado no inventário do passe (Game.profile.bp_items, {"pet": id, "exp": até quando}), igual às skins de arma
##    temporárias: quando vence ela some sozinha (e sai de equipada; quem tem a comum volta a ficar com ela). Comprar na
##    loja depois deixa ela para sempre. As contas com tudo liberado (Game.ALL_ACCESS) ganham as duas em
##    Game._grant_everything().
##  - Só funciona no Clássico e no Ranqueado (Battle Royale): main.gd não cria a águia no Contra Squad, nas salas
##    personalizadas nem no treino.
##  - Na partida, quem tem manda "ag" no estado (match_net.gd), e "ags" com o visual: só aparece a águia dos parceiros
##    que têm, com o visual de cada um.
##  - Equipar/tirar no Inventário > PET (equipada/equipar): tirada, ela não vai para a partida e some do saguão. Equipada,
##    fica pousada do lado do dono no saguão (aguia_pousada.gd: a minha e a dos parceiros, pelo "pet" e "pet_skin" do
##    cartão da equipe).
extends RefCounted

const TS := preload("res://scripts/tempo_skin.gd")

const AGUIA := "aguia"
const PRECO_AGUIA := 2500        # Moedas DZ na loja
const ICONE_AGUIA := "res://assets/pet/aguia_icone.png"
const NOME_AGUIA := "Águia de Reconhecimento"
const DESC_AGUIA := "Voa com você; no reconhecimento marca inimigos a até 100 m por 10 s (recarga de 120 s)"
const DESC_AGUIA_BR := "Voa com você; no reconhecimento marca inimigos a até 100 m por 10 s (recarga de 120 s). Só no Clássico e no Ranqueado."
const AGUIA_FOGO := "aguia_fogo"
const PRECO_FOGO := 5000         # Moedas DZ na loja (a lendária)
const ICONE_FOGO := "res://assets/pet/aguia_fogo_icone.png"
const NOME_FOGO := "Águia de Fogo"
const DESC_FOGO := "Envolta em chamas; no reconhecimento marca inimigos a até 100 m por 10 s (recarga de 120 s)"
const DESC_FOGO_BR := "Envolta em chamas; no reconhecimento marca inimigos a até 100 m por 10 s (recarga de 120 s). Só no Clássico e no Ranqueado."
## as águias, na ordem da loja e do inventário, e o visual de cada uma (eagle.gd skin)
const AGUIAS := [AGUIA, AGUIA_FOGO]
const SKIN := {AGUIA: "", AGUIA_FOGO: "fogo"}
const PRECO := {AGUIA: PRECO_AGUIA, AGUIA_FOGO: PRECO_FOGO}
const NOME := {AGUIA: NOME_AGUIA, AGUIA_FOGO: NOME_FOGO}
const ICONE := {AGUIA: ICONE_AGUIA, AGUIA_FOGO: ICONE_FOGO}
const DESC_BR := {AGUIA: DESC_AGUIA_BR, AGUIA_FOGO: DESC_FOGO_BR}

static func _lista() -> Array:
	var P: Dictionary = Game.profile
	if not (P.get("pets") is Array):
		P["pets"] = []
	return P["pets"]

## comprada (para sempre: loja, ou as contas com tudo liberado)
static func comprada(id := AGUIA) -> bool:
	return _lista().has(id)

## até quando vale a águia ganha no passe (0 = não ganhou): o prêmio guardado no inventário do passe leva "pet" e "exp"
static func temp_ate(id := AGUIA) -> int:
	var best := 0
	var B = Game.profile.get("bp_items", [])
	if B is Array:
		for b in B:
			if b is Dictionary and String((b as Dictionary).get("pet", "")) == id:
				best = maxi(best, int((b as Dictionary).get("exp", 0)))
	return best

## tem (comprada, ou a do passe ainda valendo)
static func tem(id := AGUIA) -> bool:
	return comprada(id) or temp_ate(id) > TS.now()

## temporária: a do passe, ainda valendo e não comprada (o tempo conta e ela some quando vence)
static func temporaria(id := AGUIA) -> bool:
	return not comprada(id) and temp_ate(id) > TS.now()

## segundos até a temporária vencer (0 = para sempre, ou não tem)
static func resta(id := AGUIA) -> int:
	if comprada(id):
		return 0
	return maxi(0, temp_ate(id) - TS.now())

## tem alguma das águias (a comum ou a de fogo: as duas dão a águia e o reconhecimento)
static func tem_aguia() -> bool:
	for id in AGUIAS:
		if tem(String(id)):
			return true
	return false

## a águia equipada ("" = nenhuma). Quem compra (ou ganha no passe) já fica com ela equipada; os perfis de antes
## desta opção (sem a chave "pet_eq") ficam com a que tiverem (a de fogo primeiro). Tirada no Inventário > PET ela não
## vai para a partida (sem a águia e sem o botão de reconhecimento) e some do saguão — para quem quer jogar sem o poder dela
static func eq_id() -> String:
	var P: Dictionary = Game.profile
	if P.has("pet_eq"):
		var v := String(P.pet_eq)
		if v == "" or tem(v):
			return v
	if tem(AGUIA_FOGO):
		return AGUIA_FOGO
	return AGUIA if tem(AGUIA) else ""

## equipada? id "" = qualquer uma das águias (pet.gd, saguão, perfil); com id, só aquela (Inventário > PET)
static func equipada(id := "") -> bool:
	var e := eq_id()
	return e != "" if id == "" else e == id

## o pet equipado ("" = nenhum), para o cartão da equipe (os parceiros mostram a águia do meu lado no saguão deles).
## As duas águias vão como "aguia" (as versões de antes só conhecem essa); o visual vai à parte (skin)
static func equipado() -> String:
	return AGUIA if eq_id() != "" else ""

## o visual da águia equipada (eagle.gd skin): "" a comum ou nenhuma, "fogo" a Águia de Fogo
static func skin() -> String:
	return String(SKIN.get(eq_id(), ""))

## equipa (true) ou tira (false), grava e manda o cartão novo para a equipe. Equipar uma águia tira a outra
static func equipar(on: bool, id := AGUIA) -> void:
	if on and not tem(id):
		return
	if not on and eq_id() != id:
		return                   # tirar uma que nem está equipada: nada muda
	var v := id if on else ""
	if Game.profile.has("pet_eq") and String(Game.profile.pet_eq) == v:
		return
	Game.profile["pet_eq"] = v
	Game.save()
	_cartao()

## dá o pet (não grava: quem chama grava); devolve se mudou. equipa: já fica com ela equipada (compra e passe)
static func dar(id := AGUIA, equipa := false) -> bool:
	if not SKIN.has(id):
		return false
	var L := _lista()
	if L.has(id):
		return false
	L.append(id)
	if equipa:
		Game.profile["pet_eq"] = id
	return true

## compra com Moedas DZ e grava (já equipada, e o cartão novo vai para a equipe); false se faltam moedas ou já comprou.
## Quem tem a temporária do passe pode comprar: aí ela fica para sempre
static func comprar(id := AGUIA) -> bool:
	if comprada(id) or not PRECO.has(id):
		return false
	var P: Dictionary = Game.profile
	var preco := int(PRECO[id])
	if int(P.get("dz", 0)) < preco:
		return false
	P["dz"] = int(P.get("dz", 0)) - preco
	dar(id, true)
	Game.save()
	_cartao()
	return true

## prêmio "pet" coletado no passe (battle_pass.gd claim; entry é o prêmio guardado em bp_items): com "dias" ela é
## temporária (entry leva até quando vale) e já fica equipada; sem "dias" vira da conta para sempre. Quem já comprou
## continua com a dele para sempre
static func on_claim(entry: Dictionary, R: Dictionary) -> void:
	var id := String(R.get("pet", AGUIA_FOGO))
	if not SKIN.has(id):
		return
	var dias := int(R.get("dias", 0))
	if dias <= 0:
		dar(id, true)
		return
	entry["pet"] = id
	entry["exp"] = TS.now() + dias * 86400
	Game.profile["pet_eq"] = id

## o saguão chama a cada meio segundo (lobby.gd pet_changed): se a águia equipada mudou sem ninguém mexer (a do passe
## venceu, ou acabou de ser coletada), manda o cartão novo para a equipe
static var _ult := "-"
static func vigia() -> void:
	var e := eq_id()
	if _ult == "-":
		_ult = e
	elif e != _ult:
		_cartao()

## manda o cartão novo para a equipe (o visual da águia do meu lado no saguão deles)
static func _cartao() -> void:
	_ult = eq_id()
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var soc = (ml as SceneTree).root.get_node_or_null("Social")
		if soc and soc.has_method("publish_card"):
			soc.publish_card()
