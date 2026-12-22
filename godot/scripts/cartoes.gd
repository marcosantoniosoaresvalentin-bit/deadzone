## CARTÕES do jogador (Inventário > OUTROS > CARTÕES, wardrobe.gd).
##  - Ficam em Game.profile["cartoes"] = [{"t": tipo, "ate": hora em que some (0 = não vence)}, ...]
##    tipo "nome": CARTÃO DE TROCA DE NOME (o 3D é cartao_nome.gd): troca o nome da conta uma vez (troca_nome.gd).
##  - O que chega de presente no correio (presentes.gd) vale 10 dias depois de resgatado: se não for usado até lá,
##    some do inventário. O comprado na loja (LOJA > ITENS ou a promoção de OFERTAS da RECARGA) não vence.
##  - grupos(): o que o inventário mostra: cada cartão que vence numa carta própria (com o tempo contando) e os que
##    não vencem juntos numa carta com a quantidade.
##  - usar(): gasta um cartão (o da carta escolhida) e grava o perfil.
##    tipo "sala": CARTÃO CRIAR SALA (o 3D é cartao_sala.gd): abre a tela CRIAR SALA (sala_criar.gd). O comprado na
##    loja (LOJA > ITENS, 200 Moedas DZ) é gasto quando a partida da sala começa (gastar_sala); o do Passe (grátis 10
##    dias, pago 15 dias) não é gasto: enquanto vale, cria salas à vontade.
extends RefCounted

const TS = preload("res://scripts/tempo_skin.gd")
const CN = preload("res://scripts/cartao_nome.gd")
const DIA := 86400
const DIAS_PRESENTE := 10     # o cartão do presente vale isto depois de resgatado
const PRECO := 100            # Moedas DZ na loja (LOJA > ITENS)
const PRECO_PROMO := 50       # na promoção de OFERTAS
const PRECO_SALA := 200       # CARTÃO CRIAR SALA na loja (LOJA > ITENS)
const SALA := "res://scripts/cartao_sala.gd"

static func _todos() -> Array:
	var P: Dictionary = Game.profile
	if not (P.get("cartoes") is Array):
		P["cartoes"] = []
	return P["cartoes"]

## tira os que venceram; devolve true se tirou algum (não grava)
static func podar() -> bool:
	var L := _todos()
	var t := TS.now()
	var ok := L.filter(func(c): return c is Dictionary and (int(c.get("ate", 0)) <= 0 or int(c.get("ate", 0)) > t))
	if ok.size() == L.size():
		return false
	Game.profile["cartoes"] = ok
	return true

## dá um cartão (dias > 0: some depois desse tempo; 0: não vence). Não grava: quem chama grava
static func add(tipo: String, dias := 0) -> void:
	_todos().append({"t": tipo, "ate": (TS.now() + dias * DIA) if dias > 0 else 0})

## quantos cartões desse tipo a pessoa tem agora
static func qtd(tipo := "nome") -> int:
	if podar():
		Game.save()
	var n := 0
	for c in _todos():
		if String(c.get("t", "")) == tipo:
			n += 1
	return n

## o que o inventário mostra: [{"t", "ate", "n"}]; os que vencem um por carta (o que vence antes primeiro), os que
## não vencem juntos
static func grupos() -> Array:
	if podar():
		Game.save()
	var tmp := []
	var perm := {}
	for c in _todos():
		var t := String(c.get("t", ""))
		var ate := int(c.get("ate", 0))
		if ate > 0:
			tmp.append({"t": t, "ate": ate, "n": 1})
		else:
			perm[t] = int(perm.get(t, 0)) + 1
	tmp.sort_custom(func(a, b): return int(a.ate) < int(b.ate))
	var out := tmp
	for t in perm:
		out.append({"t": t, "ate": 0, "n": int(perm[t])})
	return out

## ainda tem esse cartão? (o que vence em "ate"; ate 0 = um que não vence; ate < 0 = qualquer um)
static func tem(tipo: String, ate := -1) -> bool:
	if podar():
		Game.save()
	for c in _todos():
		if String(c.get("t", "")) == tipo and (ate < 0 or int(c.get("ate", 0)) == ate):
			return true
	return false

## gasta um cartão do tipo: o que vence em "ate" (o da carta escolhida); ate < 0: o que vence antes. Grava
static func usar(tipo: String, ate := -1) -> bool:
	podar()
	var L := _todos()
	var achou := -1
	for i in L.size():
		var c: Dictionary = L[i]
		if String(c.get("t", "")) != tipo:
			continue
		var a := int(c.get("ate", 0))
		if ate >= 0:
			if a == ate:
				achou = i
				break
		elif achou < 0 or (a > 0 and (int(L[achou].get("ate", 0)) <= 0 or a < int(L[achou].get("ate", 0)))):
			achou = i
	if achou < 0:
		return false
	L.remove_at(achou)
	Game.save()
	return true

# ---------------- como mostrar ----------------
## o script do 3D/ícone de cada tipo (cartao_nome.gd ou cartao_sala.gd: a mesma API)
static func modelo_de(tipo := "nome"):
	if tipo == "sala" and ResourceLoader.exists(SALA):
		return load(SALA)
	return CN

static func nome(tipo := "nome") -> String:
	if tipo == "sala":
		return modelo_de(tipo).nome() if ResourceLoader.exists(SALA) else Game.t("CARTÃO CRIAR SALA")
	return CN.nome()

static func desc(tipo := "nome") -> String:
	if tipo == "sala":
		return "Crie uma sala personalizada (1 x 1, 2 x 2 ou 4 x 4) e jogue com os amigos."
	return "Troque o nome da sua conta uma vez."

static func rar(tipo := "nome") -> String:
	return "lendario" if tipo == "sala" else "epico"

static func icone(tipo := "nome") -> String:
	if tipo == "sala":
		return modelo_de(tipo).icone() if ResourceLoader.exists(SALA) else "res://assets/icons/card.svg"
	return CN.icone()

## preço na loja (Moedas DZ)
static func preco(tipo := "nome") -> int:
	return PRECO_SALA if tipo == "sala" else PRECO

# ---------------- CARTÃO CRIAR SALA ----------------
## tem algum cartão de sala (do Passe valendo ou comprado)?
static func tem_sala() -> bool:
	return qtd("sala") > 0

## tem um cartão de sala do Passe valendo (cria salas à vontade sem gastar)?
static func sala_temporaria() -> bool:
	if podar():
		Game.save()
	var t := TS.now()
	for c in _todos():
		if String(c.get("t", "")) == "sala" and int(c.get("ate", 0)) > t:
			return true
	return false

## começo da partida da sala (só o dono): com um cartão do Passe valendo não gasta nada; senão gasta um comprado.
## false: não tem nenhum (venceu ou acabou)
static func gastar_sala() -> bool:
	if sala_temporaria():
		return true
	return usar("sala", 0)
