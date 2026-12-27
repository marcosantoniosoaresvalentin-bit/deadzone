## DZ ROYALE — núcleo com as regras de "servidor": saldo de cartões, transformação, abertura dos baús, sorteio com
## gerador criptográfico (Crypto), entrega dos prêmios temporários, histórico, pedido único (idempotente) e limites.
## As telas só pedem, mostram e animam: o resultado é decidido aqui e GRAVADO ANTES da animação (fechar o jogo no meio
## não perde nada; a tela mostra o prêmio de novo na próxima vez). Cobrança e prêmio entram juntos numa gravação só.
## Hoje roda no aparelho, com o perfil assinado (game.gd) e a hora firme da nuvem (conta.gd agora_firme); quando o
## servidor próprio existir, estas mesmas funções viram pedidos para ele, com as mesmas respostas, sem mudar as telas.
## Dados em Game.profile.dzr:
##   c / t   cartões DZ comuns / transformados
##   h       histórico (mais novo no fim): aberturas, transformações e cartões ganhos (máx. MAX_HIST)
##   at      prêmios por tempo ainda valendo [{k, ate}] (para avisar quando vencem)
##   dia / n aberturas de hoje (limite diário)        pend    pedido cuja animação ainda não foi vista
extends RefCounted

const CFG = preload("res://scripts/dz_royale/dzr_config.gd")
const IT = preload("res://scripts/dz_royale/dzr_itens.gd")
const TS = preload("res://scripts/tempo_skin.gd")
const DIA := 86400
const MAX_HIST := 150

static var agora_teste := 0        # testes: hora firme fixa (0 = a da nuvem)
static var _ultimo_ms := -1000000  # último pedido aceito (contra toques repetidos)
static var _cr: Crypto = null

# ---------------- dados ----------------
static func _d() -> Dictionary:
	var P: Dictionary = Game.profile
	var D = P.get("dzr")
	if not (D is Dictionary):
		D = {}
		P["dzr"] = D
	for k in ["c", "t", "dia", "n"]:
		if not D.has(k):
			D[k] = 0
	for k in ["h", "at"]:
		if not (D.get(k) is Array):
			D[k] = []
	return D

static func comuns() -> int:
	var D = Game.profile.get("dzr")
	return int(D.get("c", 0)) if D is Dictionary else 0

static func transformados() -> int:
	var D = Game.profile.get("dzr")
	return int(D.get("t", 0)) if D is Dictionary else 0

static func historico() -> Array:
	return _d().h

# ---------------- hora ----------------
static func _conta() -> Node:
	var t := Game.tree()
	return t.root.get_node_or_null("Conta") if t and t.root else null

## hora firme da nuvem (0 = a nuvem ainda não respondeu: não dá para abrir baú)
static func agora() -> int:
	if agora_teste > 0:
		return agora_teste
	var c := _conta()
	if c != null and c.has_method("agora_firme"):
		return int(c.agora_firme())
	return 0

static func hora_ok() -> bool:
	return agora() > 0

## hora para mostrar/registrar quando a firme ainda não veio
static func _agora_ou_celular() -> int:
	var t := agora()
	return t if t > 0 else int(Time.get_unix_time_from_system())

static func _dia(t: int) -> int:
	return int((t - 3 * 3600) / DIA)      # dia do Brasil

# ---------------- sorteio ----------------
## inteiro sem viés em [0, n) do gerador criptográfico
static func _rand(n: int) -> int:
	if n <= 1:
		return 0
	if _cr == null:
		_cr = Crypto.new()
	var lim: int = 4294967296 - (4294967296 % n)
	for i in 64:
		var v: int = _cr.generate_random_bytes(4).decode_u32(0)
		if v < lim:
			return v % n
	return randi() % n

## índice sorteado pelos pesos inteiros (-1 = nenhum peso)
static func _escolher(pesos: Array) -> int:
	var tot := 0
	for p in pesos:
		tot += maxi(int(p), 0)
	if tot <= 0:
		return -1
	var r := _rand(tot)
	for i in pesos.size():
		r -= maxi(int(pesos[i]), 0)
		if r < 0:
			return i
	return pesos.size() - 1

## valor sorteado de uma lista [[valor, peso %], ...]
static func _de_pesos(L: Array) -> int:
	var pesos := []
	for p in L:
		pesos.append(CFG.bp(p[1]))
	var i := _escolher(pesos)
	return int(L[maxi(i, 0)][0])

static func novo_pedido() -> String:
	if _cr == null:
		_cr = Crypto.new()
	return _cr.generate_random_bytes(12).hex_encode()

# ---------------- chances ----------------
## chances de verdade para este jogador agora, em centésimos de % (somam 10000 exatos). Raridade sem item para ele
## (não existe nesta categoria, ou ele já tem todos para sempre) e "sem recompensa" desligado passam a chance para as
## raridades de item que têm itens, na mesma proporção. Devolve {bp: {saída: n}, pools: {raridade: [itens]}, fechado}
static func tabela(cat: String, sub := "", ch := "") -> Dictionary:
	var cfg := CFG.dados()
	if cfg.is_empty() or not (cfg.tabelas as Dictionary).has(cat):
		return {"bp": {}, "pools": {}, "fechado": true}
	var T: Dictionary = cfg.tabelas[cat]
	var pools := IT.por_raridade(cat, sub, ch)
	var bp := {}
	for k in CFG.SAIDAS:
		bp[k] = CFG.bp(T.get(k, 0))
	var sobra := 0
	if not bool(cfg.get("sem_premio", true)):
		sobra += int(bp.nada)
		bp.nada = 0
	for r in CFG.RARS:
		if (pools[r] as Array).is_empty() and int(bp[r]) > 0:
			sobra += int(bp[r])
			bp[r] = 0
	var alvo: Array = CFG.RARS.filter(func(r): return int(bp[r]) > 0)
	if alvo.is_empty():
		alvo = ["cartoes", "transformado", "nada"].filter(func(k): return int(bp[k]) > 0)
	var base := 0
	for k in alvo:
		base += int(bp[k])
	if sobra > 0:
		if base <= 0:
			return {"bp": bp, "pools": pools, "fechado": true}
		# divide a sobra na proporção (maiores restos levam o centésimo que sobra: a soma fica exata)
		var dado := 0
		var restos := []
		for k in alvo:
			var num: int = sobra * int(bp[k])
			var q: int = num / base
			bp[k] = int(bp[k]) + q
			dado += q
			restos.append([num % base, k])
		restos.sort_custom(func(a, b): return a[0] > b[0])
		for i in (sobra - dado):
			var k2: String = restos[i % restos.size()][1]
			bp[k2] = int(bp[k2]) + 1
	return {"bp": bp, "pools": pools, "fechado": false}

## chance de um item sair (centésimos de %, com fração) dentro da tabela do jogador
static func chance_item(tab: Dictionary, it: Dictionary) -> float:
	var pool: Array = tab.get("pools", {}).get(String(it.rar), [])
	var soma := 0.0
	var achou := false
	for x in pool:
		soma += float(x.peso)
		achou = achou or String(x.k) == String(it.k)
	if not achou or soma <= 0.0:
		return 0.0
	return float(tab.bp.get(String(it.rar), 0)) * float(it.peso) / soma

# ---------------- transformação ----------------
static func transformacoes_possiveis() -> int:
	if not CFG.ok():
		return 0
	return comuns() / CFG.por_transformado()

## troca qtd x (5 comuns) por qtd transformados. tx = pedido único (o mesmo pedido de novo não cobra duas vezes)
static func transformar(qtd: int, tx: String) -> Dictionary:
	var velho := _por_tx(tx)
	if not velho.is_empty():
		return _resposta(velho, true)
	if not CFG.ok():
		return {"ok": false, "erro": "DZ ROYALE indisponível no momento."}
	if tx.length() < 8 or tx.length() > 48:
		return {"ok": false, "erro": "Pedido inválido."}
	var por := CFG.por_transformado()
	if qtd < 1:
		return {"ok": false, "erro": "Escolha quantos cartões transformar."}
	if comuns() < qtd * por:
		return {"ok": false, "erro": "Cartões DZ Comuns insuficientes."}
	if not _ritmo_ok():
		return {"ok": false, "erro": "Aguarde um instante."}
	var D := _d()
	D.c = int(D.c) - qtd * por
	D.t = int(D.t) + qtd
	var e := {"tx": tx, "q": _agora_ou_celular(), "cat": "transformar", "n": qtd, "usou": qtd * por}
	_hist(e)
	_ultimo_ms = Time.get_ticks_msec()
	Game.save()
	return _resposta(e, false)

# ---------------- baús ----------------
## preço do baú pela forma de pagamento ("cartao" = cartões transformados, "din" = dinheiro); 0 = não aceita
static func preco(cat: String, pg: String) -> int:
	var B := CFG.bau(cat)
	return int(B.get("cartoes" if pg == "cartao" else "dinheiro", 0))

## "" = pode abrir; senão a mensagem do motivo
static func pode_abrir(cat: String, sub: String, pg: String) -> String:
	var cfg := CFG.dados()
	if cfg.is_empty() or not bool(cfg.get("ativo", true)):
		return "DZ ROYALE indisponível no momento."
	if not (cat in CFG.CATS) or not bool(CFG.bau(cat).get("ativo", false)):
		return "Este baú está fechado no momento."
	if cat == "armas":
		if IT.nome_sub(sub) == "":
			return "Escolha a categoria de arma."
	elif sub != "":
		return "Pedido inválido."
	if not hora_ok():
		return "Conectando à hora do servidor. Tente de novo em instantes."
	var t := agora()
	var ini := CFG.data_unix(String(cfg.get("inicio", "")))
	var fim := CFG.data_unix(String(cfg.get("fim", "")))
	if (ini > 0 and t < ini) or (fim > 0 and t >= fim):
		return "DZ ROYALE fechado no momento."
	var lim := int(cfg.get("limite_dia", 0))
	var D := _d()
	if lim > 0 and int(D.dia) == _dia(t) and int(D.n) >= lim:
		return "Limite de aberturas de hoje atingido."
	var p := preco(cat, pg)
	if pg == "cartao":
		if p <= 0:
			return "Este baú não abre com cartão."
		if transformados() < p:
			return "Cartões DZ Transformados insuficientes."
	elif pg == "din":
		if p <= 0:
			return "Este baú não abre com dinheiro."
		if int(Game.profile.get("coins", 0)) < p:
			return "Dinheiro insuficiente."
	else:
		return "Pedido inválido."
	if bool(tabela(cat, sub).fechado):
		return "Este baú está fechado no momento."
	return ""

## abre um baú: confere, cobra, sorteia, entrega, registra e grava (tudo de uma vez). tx = pedido único: o mesmo
## pedido repetido (toque duplo, rede caindo, reenvio) devolve o MESMO resultado sem cobrar de novo.
## Resposta: {ok, tx, cat, sub, pg, v (preço pago), s ("item" | "cartoes" | "transformado" | "nada"), k, nm, rar,
## dias, ate, n (cartões), ver (versão da tabela), item ({} se não for item), repetido}; erro: {ok: false, erro}
static func abrir(cat: String, sub: String, pg: String, tx: String) -> Dictionary:
	var velho := _por_tx(tx)
	if not velho.is_empty():
		return _resposta(velho, true)
	if tx.length() < 8 or tx.length() > 48:
		return {"ok": false, "erro": "Pedido inválido."}
	var erro := pode_abrir(cat, sub, pg)
	if erro != "":
		return {"ok": false, "erro": erro}
	if not _ritmo_ok():
		return {"ok": false, "erro": "Aguarde um instante."}
	var cfg := CFG.dados()
	var t := agora()
	var tab := tabela(cat, sub)
	var sorte := sortear(tab)
	var saida := String(sorte.s)
	if saida == "":
		return {"ok": false, "erro": "Este baú está fechado no momento."}
	var D := _d()
	var p := preco(cat, pg)
	var e := {"tx": tx, "q": t, "cat": cat, "sub": sub, "pg": pg, "v": p, "ver": CFG.versao()}
	# cobrança (junto com o prêmio, na mesma gravação)
	if pg == "cartao":
		D.t = int(D.t) - p
	else:
		Game.profile["coins"] = int(Game.profile.get("coins", 0)) - p
	match saida:
		"cartoes":
			var n := _de_pesos(cfg.qtd_cartoes)
			D.c = int(D.c) + n
			e["s"] = "cartoes"
			e["n"] = n
		"transformado":
			var n2 := _de_pesos(cfg.qtd_transformado)
			D.t = int(D.t) + n2
			e["s"] = "transformado"
			e["n"] = n2
		"nada":
			e["s"] = "nada"
		_:
			var it: Dictionary = sorte.it
			var dias := _de_pesos(it.dias)
			var ate := IT.entregar(it, dias, t, String(cfg.get("repetido", "somar")))
			e["s"] = "item"
			e["k"] = String(it.k)
			e["nm"] = String(it.nome)
			e["rar"] = saida
			e["dias"] = dias
			e["ate"] = ate
			_ativo(String(it.k), ate)
	if int(D.dia) != _dia(t):
		D.dia = _dia(t)
		D.n = 0
	D.n = int(D.n) + 1
	D["pend"] = tx
	_hist(e)
	IT.podar(t)
	_ultimo_ms = Time.get_ticks_msec()
	Game.save()
	return _resposta(e, false)

## sorteio puro (sem cobrar nem entregar): {s: saída ("" = nada a sortear), it: item sorteado ({} se não for item)}.
## Primeiro a saída pela tabela do jogador (centésimos de %), depois o item dentro da raridade pelo peso de cada um
static func sortear(tab: Dictionary) -> Dictionary:
	var saidas: Array = CFG.SAIDAS
	var pesos := []
	for k in saidas:
		pesos.append(int(tab.get("bp", {}).get(k, 0)))
	var i := _escolher(pesos)
	if i < 0 or bool(tab.get("fechado", false)):
		return {"s": "", "it": {}}
	var saida: String = saidas[i]
	if not (saida in CFG.RARS):
		return {"s": saida, "it": {}}
	var pool: Array = tab.pools[saida]
	var pw := []
	for x in pool:
		pw.append(roundi(float(x.peso) * 100.0))
	var j := _escolher(pw)
	if j < 0:
		return {"s": "", "it": {}}
	return {"s": saida, "it": pool[j]}

## a animação do pedido tx foi vista até o fim (não precisa mostrar de novo)
static func visto(tx: String) -> void:
	var D := _d()
	if String(D.get("pend", "")) == tx:
		D.erase("pend")
		Game.save()

## abertura gravada cuja animação não terminou (o jogo fechou no meio): {} = nenhuma
static func pendente() -> Dictionary:
	var D = Game.profile.get("dzr")
	if not (D is Dictionary) or String(D.get("pend", "")) == "":
		return {}
	var e := _por_tx(String(D.pend))
	return _resposta(e, true) if not e.is_empty() else {}

# ---------------- cartões ganhos fora do DZ ROYALE ----------------
## soma cartões (missões, vitória no BR, equipe) e registra no histórico. Não grava: quem chama grava.
static func ganhar_cartoes(c: int, t: int, origem: String) -> void:
	if c <= 0 and t <= 0:
		return
	var D := _d()
	D.c = int(D.c) + maxi(c, 0)
	D.t = int(D.t) + maxi(t, 0)
	_hist({"tx": "", "q": _agora_ou_celular(), "cat": "ganho", "o": origem, "c": maxi(c, 0), "t": maxi(t, 0)})

## contas da equipe (game.gd _grant_everything): cartões para testar o DZ ROYALE, uma vez só. Devolve se mudou.
static func cartoes_teste() -> bool:
	var D := _d()
	if int(D.get("adm", 0)) >= 1:
		return false
	D["adm"] = 1
	ganhar_cartoes(50, 10, "equipe")
	return true

# ---------------- prêmios por tempo ----------------
static func _ativo(k: String, ate: int) -> void:
	var A: Array = _d().at
	for x in A:
		if x is Dictionary and String(x.get("k", "")) == k:
			x["ate"] = ate
			return
	A.append({"k": k, "ate": ate})

## prêmios do DZ ROYALE que acabaram de vencer (para avisar o jogador uma vez): saem da lista. Quem chama grava.
## O que foi comprado para sempre ou ganhou mais tempo por outro caminho não conta como vencido.
static func vencidos() -> Array:
	var D = Game.profile.get("dzr")
	if not (D is Dictionary) or not (D.get("at") is Array) or (D.at as Array).is_empty():
		return []
	var agora_t := TS.now()
	var out := []
	var A: Array = D.at
	for x in A.duplicate():
		if not (x is Dictionary):
			A.erase(x)
			continue
		var it := IT.por_chave(String(x.get("k", "")))
		if it.is_empty() or IT.permanente(it):
			A.erase(x)
			continue
		var fim := IT.ate(it)
		if fim > agora_t:
			x["ate"] = fim
			continue
		out.append(it)
		A.erase(x)
	return out

# ---------------- histórico ----------------
static func _hist(e: Dictionary) -> void:
	var H: Array = _d().h
	H.append(e)
	while H.size() > MAX_HIST:
		H.pop_front()

static func _por_tx(tx: String) -> Dictionary:
	if tx == "":
		return {}
	var D = Game.profile.get("dzr")
	if not (D is Dictionary) or not (D.get("h") is Array):
		return {}
	var H: Array = D.h
	for i in range(H.size() - 1, -1, -1):
		var e = H[i]
		if e is Dictionary and String(e.get("tx", "")) == tx:
			return e
	return {}

static func _resposta(e: Dictionary, repetido: bool) -> Dictionary:
	var r := e.duplicate()
	r["ok"] = true
	r["repetido"] = repetido
	r["item"] = IT.por_chave(String(e.k)) if e.has("k") else {}
	r["c_total"] = comuns()
	r["t_total"] = transformados()
	return r

static func _ritmo_ok() -> bool:
	var ms := int(CFG.dados().get("intervalo_ms", 700))
	return Time.get_ticks_msec() - _ultimo_ms >= ms
