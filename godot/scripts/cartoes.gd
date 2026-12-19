## CARTÕES do jogador (Inventário > OUTROS > CARTÕES, wardrobe.gd).
##  - Ficam em Game.profile["cartoes"] = [{"t": tipo, "ate": hora em que some (0 = não vence)}, ...]
##    tipo "nome": CARTÃO DE TROCA DE NOME (o 3D é cartao_nome.gd): troca o nome da conta uma vez (troca_nome.gd).
##  - O que chega de presente no correio (presentes.gd) vale 10 dias depois de resgatado: se não for usado até lá,
##    some do inventário. O comprado na loja (LOJA > ITENS ou a promoção de OFERTAS da RECARGA) não vence.
##  - grupos(): o que o inventário mostra: cada cartão que vence numa carta própria (com o tempo contando) e os que
##    não vencem juntos numa carta com a quantidade.
##  - usar(): gasta um cartão (o da carta escolhida) e grava o perfil.
extends RefCounted

const TS = preload("res://scripts/tempo_skin.gd")
const CN = preload("res://scripts/cartao_nome.gd")
const DIA := 86400
const DIAS_PRESENTE := 10     # o cartão do presente vale isto depois de resgatado
const PRECO := 100            # Moedas DZ na loja (LOJA > ITENS)
const PRECO_PROMO := 50       # na promoção de OFERTAS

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
static func nome(_tipo := "nome") -> String:
	return CN.nome()

static func desc(_tipo := "nome") -> String:
	return "Troque o nome da sua conta uma vez."

static func rar(_tipo := "nome") -> String:
	return "epico"

static func icone(_tipo := "nome") -> String:
	return CN.icone()
