## PRESENTES: o que o próprio jogo dá para o jogador. Cada presente é uma cartinha na tela de PRESENTES
## (presentes_screen.gd, botão PRESENTE do saguão) com a mensagem, a foto do item, a hora em que chegou e, se o item
## for temporário, por quanto tempo vale.
##  - Ficam em Game.profile["presentes"] (vão junto com o perfil para a nuvem da conta):
##    {"id", "de", "titulo", "texto", "quando" (hora em que chegou), "prazo" (até quando dá para resgatar), "item": {...},
##     "pego" (hora do resgate; 0 = falta)}
##    item: {"tipo": "arma", "id": skin de gun_skin.gd, "dias": N (0 = para sempre)}
##          {"tipo": "din", "n": dinheiro} | {"tipo": "dz", "n": Moedas DZ} | {"tipo": "caixa", "id": tipo da caixa (caixas.gd)}
##          {"tipo": "cartao", "id": tipo do cartão (cartoes.gd), "dias": N (vale N dias depois de resgatado)}
##    A caixa resgatada vai para o inventário e aparece com ABRIR ou OK (caixa_tela.gd); o cartão vai para
##    Inventário > OUTROS > CARTÕES.
##  - Prazo: todo presente tem 24 horas para ser resgatado. Passou sem resgatar, a cartinha continua na lista, mas
##    INDISPONÍVEL (não dá mais para resgatar). Os que já estavam esperando quando o prazo começou a existir ganham
##    24 horas a partir daí.
##  - dar(): manda um presente. Os que só chegam uma vez por conta (boas-vindas) ficam anotados em
##    Game.profile["presentes_ids"], então não chegam de novo nem depois de a cartinha sair da lista.
##  - checar() (o saguão chama): entrega as boas-vindas e o cartão de troca de nome.
##    Boas-vindas: M4 LABAREDA por 28 dias, uma vez para toda conta (agradecimento e parabéns).
##    Cartão de troca de nome: uma vez para toda conta (as que já existiam também); resgatado, vale 10 dias.
##    O prêmio de todo dia não vem mais aqui: é o PRÊMIO DIÁRIO (calendário de 7 dias, diario.gd / diario_tela.gd,
##    botão DIÁRIO do saguão). As cartinhas do antigo "presente do dia" (+20 de dinheiro, id "dia_...") saem da lista.
##  - Skin de arma temporária ganha aqui: Game.profile["gun_temp"] = {skin: até quando vale} (gun_skin.gd temp_until).
##    Ganhar de novo soma os dias no que falta.
##  - PRESENTES tem só o que dá item: o presente ganho (ex.: M4 por N dias) e o cartão de troca de nome.
##  - Cartinhas da EQUIPE (de_equipe; chegam do correio da nuvem, mandadas pelo app DZ Painel): mensagem, advertência,
##    resposta do suporte e ajuste de Moedas DZ ou dinheiro. NÃO ficam em PRESENTES: ficam em Game.profile["cartas"]
##    e aparecem na cartinha MENSAGENS do saguão (lobby_social.gd) e na tela CONTA BANIDA (banimento.gd); a carta
##    aberta usa a tela de PRESENTES no modo "cartas" (presentes_screen.gd). As que versões antigas guardaram em
##    PRESENTES passam sozinhas para lá. Não têm item para resgatar: o ajuste entra (ou sai) na hora. Ficam com NOVO
##    até o jogador abrir ("lido"). O texto já chega na língua do jogador.
extends RefCounted

const TS = preload("res://scripts/tempo_skin.gd")
const GS = preload("res://scripts/gun_skin.gd")
const BP = preload("res://scripts/battle_pass.gd")
const CX = preload("res://scripts/caixas.gd")
const CT = preload("res://scripts/cartoes.gd")

const MAX := 40          # cartinhas guardadas (as mais antigas já resgatadas saem primeiro)
const MAX_CARTAS := 40   # cartinhas da equipe guardadas (as mais antigas já lidas saem primeiro)
const DIA := 86400
const PRAZO := 86400     # tempo para resgatar cada presente (24 horas)

## {nome} vira o nome do jogador na hora de mostrar
const BOAS_VINDAS := {"id": "boas_vindas", "de": "EQUIPE DEADZONE", "titulo": "BEM-VINDO AO DEADZONE!",
	"texto": "Parabéns, {nome}! Sua conta está pronta e a zona agora também é sua. Muito obrigado por fazer parte do DEADZONE: é por jogadores como você que o jogo existe. Para começar com estilo, preparamos um presente especial. Boa sorte e boas partidas!",
	"item": {"tipo": "arma", "id": "m4_labareda", "dias": 28}}

const CARTAO_NOME := {"id": "cartao_nome", "de": "EQUIPE DEADZONE", "titulo": "CARTÃO DE TROCA DE NOME",
	"texto": "{nome}, este cartão é seu! Com ele você troca o nome da sua conta uma vez: resgate e use no Inventário, em OUTROS > CARTÕES. Depois de resgatado, ele vale por 10 dias.",
	"item": {"tipo": "cartao", "id": "nome", "dias": 10}}

const RAR_COL := {"comum": Color(0.62, 0.66, 0.7), "raro": Color(0.25, 0.6, 1.0), "epico": Color(0.68, 0.35, 1.0),
	"lendario": Color(1.0, 0.62, 0.15)}
const RAR_NOME := {"comum": "COMUM", "raro": "RARO", "epico": "ÉPICO", "lendario": "LENDÁRIO"}

# ---------------- lista ----------------
static func lista() -> Array:
	var P: Dictionary = Game.profile
	if not (P.get("presentes") is Array):
		P["presentes"] = []
	var L: Array = P["presentes"]
	if L.any(func(g): return g is Dictionary and equipe(g)):
		_mudar_cartas(L)
	return L

## cartinhas da equipe que versões antigas guardaram em PRESENTES: passam para a lista delas (MENSAGENS)
static func _mudar_cartas(L: Array) -> void:
	var C := _cartas_lista()
	for g in L.duplicate():
		if g is Dictionary and equipe(g):
			L.erase(g)
			if _em(C, String(g.get("id", ""))).is_empty():
				C.append(g)
	_podar_cartas()

static func _em(L: Array, id: String) -> Dictionary:
	for g in L:
		if g is Dictionary and String(g.get("id", "")) == id:
			return g
	return {}

static func _ids() -> Array:
	var P: Dictionary = Game.profile
	if not (P.get("presentes_ids") is Array):
		P["presentes_ids"] = []
	return P["presentes_ids"]

## as cartinhas, a mais nova primeiro (as novidades antes das resgatadas, lidas e indisponíveis); fixas: IDs que
## continuam no grupo das novidades (a tela aberta não reordena a lista quando o jogador lê uma cartinha)
static func ordenada(fixas := {}) -> Array:
	var L := lista().filter(func(g): return g is Dictionary)
	L.sort_custom(func(a, b):
		var pa := not (pendente(a) or fixas.has(String(a.get("id", ""))))
		var pb := not (pendente(b) or fixas.has(String(b.get("id", ""))))
		if pa != pb:
			return pb
		return int(a.get("quando", 0)) > int(b.get("quando", 0)))
	return L

## o prazo para resgatar passou sem resgate (a cartinha fica INDISPONÍVEL)
static func vencido(g: Dictionary) -> bool:
	return int(g.get("pego", 0)) <= 0 and int(g.get("prazo", 0)) > 0 and TS.now() >= int(g.get("prazo", 0))

## ainda dá para resgatar
static func pode_pegar(g: Dictionary) -> bool:
	return int(g.get("pego", 0)) <= 0 and not vencido(g)

## segundos que faltam para o prazo de resgatar acabar (0 = já acabou ou já foi resgatado)
static func prazo_falta(g: Dictionary) -> int:
	if int(g.get("pego", 0)) > 0:
		return 0
	return maxi(0, int(g.get("prazo", 0)) - TS.now())

static func achar(id: String) -> Dictionary:
	for g in lista():
		if g is Dictionary and String(g.get("id", "")) == id:
			return g
	return {}

## quantas são novidade (o número no botão PRESENTE): as que ainda dá para resgatar
static func novos() -> int:
	var n := 0
	for g in lista():
		if g is Dictionary and pendente(g):
			n += 1
	return n

## quantas ainda dá para resgatar (RESGATAR TODOS)
static func resgataveis() -> int:
	var n := 0
	for g in lista():
		if g is Dictionary and pode_pegar(g):
			n += 1
	return n

## novidade: dá para resgatar ou é da equipe e ainda não foi aberta
static func pendente(g: Dictionary) -> bool:
	return pode_pegar(g) or (equipe(g) and not bool(g.get("lido", false)))

## manda um presente (devolve false se esse já chegou antes); unico: nunca chega de novo nesta conta
static func dar(p: Dictionary, unico := true) -> bool:
	var id := String(p.get("id", ""))
	if id == "" or not achar(id).is_empty() or (unico and _ids().has(id)):
		return false
	var g := p.duplicate(true)
	g["quando"] = TS.now()
	g["prazo"] = int(g.quando) + PRAZO
	g["pego"] = 0
	lista().append(g)
	if unico:
		_ids().append(id)
	_podar()
	return true

static func _podar() -> void:
	var L := lista()
	if L.size() <= MAX:
		return
	var velhos := L.filter(func(g): return g is Dictionary and not pendente(g))
	velhos.sort_custom(func(a, b): return int(a.get("quando", 0)) < int(b.get("quando", 0)))
	while L.size() > MAX and not velhos.is_empty():
		L.erase(velhos.pop_front())
	var ids := _ids()
	while ids.size() > 400:
		ids.remove_at(0)

# ---------------- o que chega sozinho ----------------
## boas-vindas e cartão de troca de nome (só conta cadastrada: no celular não se joga sem conta); devolve true se mudou
static func checar() -> bool:
	var mudou := false
	# os que já esperavam antes de existir o prazo: 24 horas a partir de agora
	for g in lista():
		if g is Dictionary and int(g.get("pego", 0)) <= 0 and int(g.get("prazo", 0)) <= 0:
			g["prazo"] = TS.now() + PRAZO
			mudou = true
	if _tem_conta() and dar(BOAS_VINDAS):
		mudou = true
	if _tem_conta() and dar(CARTAO_NOME):
		mudou = true
	# o antigo "presente do dia" (+20 de dinheiro) virou o PRÊMIO DIÁRIO (diario.gd): as cartinhas dele saem da lista
	var L := lista()
	for i in range(L.size() - 1, -1, -1):
		var g = L[i]
		if g is Dictionary and String(g.get("id", "")).begins_with("dia_"):
			L.remove_at(i)
			mudou = true
	if mudou:
		Game.save()
	return mudou

static func _tem_conta() -> bool:
	if not OS.has_feature("mobile"):
		return true                          # computador (testes): sem tela de login
	var c: Node = Game.tree().root.get_node_or_null("Conta") if Game.tree() else null
	return c != null and c.has_method("registrado") and bool(c.registrado())

# ---------------- resgatar ----------------
## entrega o item da cartinha; devolve o item (vazio se não deu: já pego ou não existe)
static func pegar(id: String) -> Dictionary:
	var g := achar(id)
	if g.is_empty() or not pode_pegar(g):
		return {}
	var it: Dictionary = g.get("item", {})
	var P: Dictionary = Game.profile
	match String(it.get("tipo", "")):
		"din":
			P.coins = int(P.coins) + int(it.get("n", 0))
		"dz":
			P["dz"] = int(P.get("dz", 0)) + int(it.get("n", 0))
		"caixa":
			CX.add(String(it.get("id", "comum")))
		"arma":
			_ganhar_arma(String(it.get("id", "")), int(it.get("dias", 0)))
		"cartao":
			CT.add(String(it.get("id", "nome")), int(it.get("dias", 0)))
		"dzc", "dzt":
			_dz_cartoes(it, "presente")
	g["pego"] = TS.now()
	Game.save()
	return it

static func _ganhar_arma(sk: String, dias: int) -> void:
	CX.ganhar_arma(sk, dias)

## cartões do DZ ROYALE ({"tipo": "dzc" (comum) | "dzt" (transformado), "n": quantos}); não grava
static func _dz_cartoes(it: Dictionary, origem: String) -> void:
	var n := clampi(int(it.get("n", 1)), 1, 50)
	var c := n if String(it.get("tipo", "")) == "dzc" else 0
	load("res://scripts/dz_royale/dzr.gd").ganhar_cartoes(c, n - c, origem)

## resgata todas as que faltam; devolve os itens
static func pegar_todos() -> Array:
	var out := []
	for g in ordenada():
		if pode_pegar(g):
			var it := pegar(String(g.get("id", "")))
			if not it.is_empty():
				out.append(it)
	return out

# ---------------- cartinhas da equipe (app DZ Painel) ----------------
## tipo -> [título, ícone (assets/icons), cor]
const EQUIPE := {
	"msg": ["MENSAGEM DA EQUIPE", "mail", Color(0.3, 0.62, 1.0)],
	"aviso": ["ADVERTÊNCIA", "alert", Color(1.0, 0.36, 0.2)],
	"resp": ["RESPOSTA DO SUPORTE", "chat", Color(0.35, 0.85, 0.5)],
	"ajuste": ["AJUSTE NA SUA CONTA", "coin", Color(1.0, 0.75, 0.2)],
}
const AVISOS_MAX := 3            # a 4ª advertência bane a conta (o app faz o banimento)
const AJUSTE_MAX := 10000000

static func equipe(g: Dictionary) -> bool:
	return g.has("equipe")

static func _cartas_lista() -> Array:
	var P: Dictionary = Game.profile
	if not (P.get("cartas") is Array):
		P["cartas"] = []
	return P["cartas"]

## as cartinhas da equipe (MENSAGENS)
static func cartas() -> Array:
	lista()                          # as que ainda estavam em PRESENTES passam para cá
	return _cartas_lista()

static func carta(id: String) -> Dictionary:
	return _em(cartas(), id)

## as cartinhas da equipe: as não abertas primeiro, depois a mais nova; fixas: IDs que continuam no grupo das não
## abertas (a tela aberta não reordena a lista quando o jogador lê uma)
static func cartas_ordenadas(fixas := {}) -> Array:
	var L := cartas().filter(func(g): return g is Dictionary)
	L.sort_custom(func(a, b):
		var na := not bool(a.get("lido", false)) or fixas.has(String(a.get("id", "")))
		var nb := not bool(b.get("lido", false)) or fixas.has(String(b.get("id", "")))
		if na != nb:
			return na
		return int(a.get("quando", 0)) > int(b.get("quando", 0)))
	return L

## quantas cartinhas da equipe ainda não foram abertas (o número na cartinha MENSAGENS do saguão)
static func cartas_novas() -> int:
	var n := 0
	for g in cartas():
		if g is Dictionary and not bool(g.get("lido", false)):
			n += 1
	return n

static func _podar_cartas() -> void:
	var L := _cartas_lista()
	if L.size() <= MAX_CARTAS:
		return
	var velhas := L.filter(func(g): return not (g is Dictionary) or bool(g.get("lido", false)))
	velhas.sort_custom(func(a, b): return int(a.get("quando", 0) if a is Dictionary else 0) < int(b.get("quando", 0) if b is Dictionary else 0))
	while L.size() > MAX_CARTAS and not velhas.is_empty():
		L.erase(velhas.pop_front())

## primeira linha da carta (lista de MENSAGENS e tela CONTA BANIDA); o ajuste: o que entrou ou saiu
static func eq_resumo(g: Dictionary) -> String:
	if String(g.get("equipe", "")) == "ajuste":
		return " · ".join(eq_ajuste(g))
	var l := texto(g).strip_edges().split("\n", false)
	return String(l[0]) if not l.is_empty() else ""

## carta do correio da equipe (conta.gd correio_checar): vira cartinha em MENSAGENS; o ajuste de Moedas DZ e dinheiro
## entra (ou sai, sem ficar negativo) na hora. Devolve false se essa carta já tinha chegado (não entra duas vezes)
static func de_equipe(cid: String, c: Dictionary) -> bool:
	cid = cid.strip_edges().left(48)
	if cid == "":
		return false
	var id := "eq_" + cid
	if _ids().has(id) or not carta(id).is_empty():
		return false
	var tipo := String(c.get("tipo", "msg"))
	if not EQUIPE.has(tipo):
		tipo = "msg"
	var agora := TS.now()
	var t := int(c.get("t", 0))
	if t <= 0 or t > agora:
		t = agora
	var g := {"id": id, "de": "EQUIPE DEADZONE", "titulo": String(EQUIPE[tipo][0]), "texto": String(c.get("texto", "")).strip_edges().left(2000),
		"quando": t, "prazo": 0, "item": {}, "pego": agora, "equipe": tipo, "lido": false}
	if tipo == "aviso":
		g["n"] = clampi(int(c.get("n", 1)), 1, AVISOS_MAX)
	elif tipo == "ajuste":
		var P: Dictionary = Game.profile
		var dz := clampi(int(c.get("dz", 0)), -AJUSTE_MAX, AJUSTE_MAX)
		var din := clampi(int(c.get("din", 0)), -AJUSTE_MAX, AJUSTE_MAX)
		if dz != 0:
			var a := int(P.get("dz", 0))
			P["dz"] = maxi(0, a + dz)
			dz = int(P["dz"]) - a          # o que mudou de verdade (tirar mais do que tem só zera)
		if din != 0:
			var b := int(P.get("coins", 0))
			P["coins"] = maxi(0, b + din)
			din = int(P["coins"]) - b
		g["dz"] = dz
		g["din"] = din
	_cartas_lista().append(g)
	_ids().append(id)
	_podar_cartas()
	return true

## o jogador abriu a cartinha da equipe (sai o NOVO); devolve true se mudou
static func ler(id: String) -> bool:
	var g := carta(id)
	if g.is_empty() or not equipe(g) or bool(g.get("lido", false)):
		return false
	g["lido"] = true
	Game.save()
	return true

## título na língua do jogador ("ADVERTÊNCIA 2 DE 3")
static func eq_titulo(g: Dictionary) -> String:
	if String(g.get("equipe", "")) == "aviso":
		return Game.t("ADVERTÊNCIA %d DE %d") % [int(g.get("n", 1)), AVISOS_MAX]
	return Game.t(String(g.get("titulo", "MENSAGEM DA EQUIPE")))

static func eq_icone(g: Dictionary) -> String:
	return String(EQUIPE.get(String(g.get("equipe", "msg")), EQUIPE.msg)[1])

static func eq_cor(g: Dictionary) -> Color:
	return EQUIPE.get(String(g.get("equipe", "msg")), EQUIPE.msg)[2]

## linhas do ajuste: ["+500 MOEDAS DZ", "-1.000 DE DINHEIRO"] (na língua do jogador)
static func eq_ajuste(g: Dictionary) -> Array:
	var out := []
	var dz := int(g.get("dz", 0))
	var din := int(g.get("din", 0))
	if dz != 0:
		out.append(("+" if dz > 0 else "-") + Game.t("%s MOEDAS DZ") % BP._num(absi(dz)))
	if din != 0:
		out.append(("+" if din > 0 else "-") + "$ " + BP._num(absi(din)))
	return out

# ---------------- como mostrar ----------------
static func texto(g: Dictionary) -> String:
	if equipe(g):
		return String(g.get("texto", ""))
	return Game.t(String(g.get("texto", ""))).replace("{nome}", String(Game.profile.get("name", "jogador")))

static func nome(it: Dictionary) -> String:
	match String(it.get("tipo", "")):
		"arma":
			return String(GS.info(String(it.get("id", ""))).get("name", "SKIN"))
		"din":
			return "$ " + BP._num(int(it.get("n", 0)))
		"dz":
			return Game.t("%s MOEDAS DZ") % BP._num(int(it.get("n", 0)))
		"caixa":
			return String(CX.info(String(it.get("id", ""))).get("nome", "CAIXA")).to_upper()
		"cartao":
			return CT.nome(String(it.get("id", "nome")))
		"dzc":
			return (Game.t("%s CARTÕES DZ COMUNS") % int(it.get("n", 1))) if int(it.get("n", 1)) > 1 else "CARTÃO DZ COMUM"
		"dzt":
			return (Game.t("%s CARTÕES DZ TRANSFORMADOS") % int(it.get("n", 1))) if int(it.get("n", 1)) > 1 else "CARTÃO DZ TRANSFORMADO"
		"pet":
			return String(load("res://scripts/pets.gd").NOME.get(String(it.get("id", "")), "PET"))
	return "PRESENTE"

static func tipo_nome(it: Dictionary) -> String:
	match String(it.get("tipo", "")):
		"arma":
			return "SKIN DE ARMA"
		"din":
			return "DINHEIRO"
		"dz":
			return "MOEDAS DZ"
		"caixa":
			return "CAIXA"
		"cartao":
			return "CARTÃO"
		"dzc", "dzt":
			return "DZ ROYALE"
		"pet":
			return "PET"
	return ""

static func icone(it: Dictionary) -> String:
	match String(it.get("tipo", "")):
		"arma":
			return String(GS.info(String(it.get("id", ""))).get("icon", ""))
		"din":
			return "res://assets/ui/dinheiro.png"
		"dz":
			return "res://assets/ui/moeda_dz_loja.png"
		"caixa":
			return String(CX.info(String(it.get("id", "comum"))).get("img", BP.box_icon("comum")))
		"cartao":
			return CT.icone(String(it.get("id", "nome")))
		"dzc":
			return "res://assets/dz_royale/cartao_comum_p.png"
		"dzt":
			return "res://assets/dz_royale/cartao_transformado_p.png"
		"pet":
			return String(load("res://scripts/pets.gd").ICONE.get(String(it.get("id", "")), ""))
	return ""

static func rar(it: Dictionary) -> String:
	match String(it.get("tipo", "")):
		"arma":
			return String(GS.info(String(it.get("id", ""))).get("rar", "comum"))
		"dz":
			return "lendario"
		"caixa":
			return String(CX.info(String(it.get("id", "comum"))).get("rar", "comum"))
		"cartao":
			return CT.rar(String(it.get("id", "nome")))
		"dzc":
			return "epico"
		"dzt", "pet":
			return "lendario"
	return "raro"

static func cor(it: Dictionary) -> Color:
	return RAR_COL.get(rar(it), RAR_COL.raro)

## dias que o item vale (0 = para sempre ou não é item que vence); o cartão: dias depois de resgatado
static func dias(it: Dictionary) -> int:
	return int(it.get("dias", 0)) if String(it.get("tipo", "")) in ["arma", "cartao", "pet"] else 0

## skin desta cartinha ("" se não é skin)
static func skin(it: Dictionary) -> String:
	return String(it.get("id", "")) if String(it.get("tipo", "")) == "arma" else ""

## segundos até a skin ganha vencer (0 = para sempre ou já venceu)
static func falta(it: Dictionary) -> int:
	var sk := skin(it)
	if sk == "" or GS.bought(sk):
		return 0
	return GS.left(sk)

## "HOJE ÀS 14:32", "ONTEM ÀS 09:10", "12/12/2026 ÀS 09:10" (hora do celular)
## forma curta (pouco espaço, outras línguas): só a hora se chegou hoje; senão só dia/mês
static func quando_curto(t: int) -> String:
	if t <= 0:
		return ""
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(t + bias)
	if int((t + bias) / DIA) == int((int(Time.get_unix_time_from_system()) + bias) / DIA):
		return "%02d:%02d" % [int(d.hour), int(d.minute)]
	return "%02d/%02d" % [int(d.day), int(d.month)]

static func quando(t: int) -> String:
	if t <= 0:
		return ""
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(t + bias)
	var agora := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_system()) + bias)
	var hm := "%02d:%02d" % [int(d.hour), int(d.minute)]
	var dia_t := int((t + bias) / DIA)
	var dia_a := int((int(Time.get_unix_time_from_system()) + bias) / DIA)
	if dia_t == dia_a:
		return "HOJE ÀS " + hm
	if dia_t == dia_a - 1:
		return "ONTEM ÀS " + hm
	if int(d.year) == int(agora.year):
		return Game.t("%02d/%02d ÀS %s") % [int(d.day), int(d.month), hm]
	return Game.t("%02d/%02d/%d ÀS %s") % [int(d.day), int(d.month), int(d.year), hm]
