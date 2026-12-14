## PRESENTES: o que o próprio jogo dá para o jogador. Cada presente é uma cartinha na tela de PRESENTES
## (presentes_screen.gd, botão PRESENTE do saguão) com a mensagem, a foto do item, a hora em que chegou e, se o item
## for temporário, por quanto tempo vale.
##  - Ficam em Game.profile["presentes"] (vão junto com o perfil para a nuvem da conta):
##    {"id", "de", "titulo", "texto", "quando" (hora em que chegou), "item": {...}, "pego" (hora do resgate; 0 = falta)}
##    item: {"tipo": "arma", "id": skin de gun_skin.gd, "dias": N (0 = para sempre)}
##          {"tipo": "din", "n": dinheiro} | {"tipo": "dz", "n": Moedas DZ} | {"tipo": "caixa", "id": tipo da caixa (caixas.gd)}
##    A caixa resgatada vai para o inventário e aparece com ABRIR ou OK (caixa_tela.gd).
##  - dar(): manda um presente. Os que só chegam uma vez por conta (boas-vindas) ficam anotados em
##    Game.profile["presentes_ids"], então não chegam de novo nem depois de a cartinha sair da lista.
##  - checar() (o saguão chama): entrega as boas-vindas e o presente do dia.
##    Boas-vindas: M4 LABAREDA por 28 dias, uma vez para toda conta (agradecimento e parabéns).
##    Presente do dia: +20 de dinheiro, uma cartinha por dia; a de um dia que passou sem ser aberta some.
##  - Skin de arma temporária ganha aqui: Game.profile["gun_temp"] = {skin: até quando vale} (gun_skin.gd temp_until).
##    Ganhar de novo soma os dias no que falta.
extends RefCounted

const TS = preload("res://scripts/tempo_skin.gd")
const GS = preload("res://scripts/gun_skin.gd")
const BP = preload("res://scripts/battle_pass.gd")
const CX = preload("res://scripts/caixas.gd")

const MAX := 40          # cartinhas guardadas (as mais antigas já resgatadas saem primeiro)
const DIA := 86400

## {nome} vira o nome do jogador na hora de mostrar
const BOAS_VINDAS := {"id": "boas_vindas", "de": "EQUIPE DEADZONE", "titulo": "BEM-VINDO AO DEADZONE!",
	"texto": "Parabéns, {nome}! Sua conta está pronta e a zona agora também é sua. Muito obrigado por fazer parte do DEADZONE: é por jogadores como você que o jogo existe. Para começar com estilo, preparamos um presente especial. Boa sorte e boas partidas!",
	"item": {"tipo": "arma", "id": "m4_labareda", "dias": 28}}

const DO_DIA := {"de": "EQUIPE DEADZONE", "titulo": "PRESENTE DO DIA",
	"texto": "Que bom ver você de novo, {nome}! Todo dia que você entra no jogo tem um presente esperando aqui. Volte amanhã para pegar o próximo.",
	"item": {"tipo": "din", "n": 20}}

const RAR_COL := {"comum": Color(0.62, 0.66, 0.7), "raro": Color(0.25, 0.6, 1.0), "epico": Color(0.68, 0.35, 1.0),
	"lendario": Color(1.0, 0.62, 0.15)}
const RAR_NOME := {"comum": "COMUM", "raro": "RARO", "epico": "ÉPICO", "lendario": "LENDÁRIO"}

# ---------------- lista ----------------
static func lista() -> Array:
	var P: Dictionary = Game.profile
	if not (P.get("presentes") is Array):
		P["presentes"] = []
	return P["presentes"]

static func _ids() -> Array:
	var P: Dictionary = Game.profile
	if not (P.get("presentes_ids") is Array):
		P["presentes_ids"] = []
	return P["presentes_ids"]

## as cartinhas, a mais nova primeiro (as que faltam resgatar antes das já resgatadas)
static func ordenada() -> Array:
	var L := lista().filter(func(g): return g is Dictionary)
	L.sort_custom(func(a, b):
		var pa := int(a.get("pego", 0)) > 0
		var pb := int(b.get("pego", 0)) > 0
		if pa != pb:
			return pb
		return int(a.get("quando", 0)) > int(b.get("quando", 0)))
	return L

static func achar(id: String) -> Dictionary:
	for g in lista():
		if g is Dictionary and String(g.get("id", "")) == id:
			return g
	return {}

## quantas faltam resgatar (o número no botão PRESENTE)
static func novos() -> int:
	var n := 0
	for g in lista():
		if g is Dictionary and int(g.get("pego", 0)) <= 0:
			n += 1
	return n

## manda um presente (devolve false se esse já chegou antes); unico: nunca chega de novo nesta conta
static func dar(p: Dictionary, unico := true) -> bool:
	var id := String(p.get("id", ""))
	if id == "" or not achar(id).is_empty() or (unico and _ids().has(id)):
		return false
	var g := p.duplicate(true)
	g["quando"] = TS.now()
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
	var velhos := L.filter(func(g): return g is Dictionary and int(g.get("pego", 0)) > 0)
	velhos.sort_custom(func(a, b): return int(a.get("quando", 0)) < int(b.get("quando", 0)))
	while L.size() > MAX and not velhos.is_empty():
		L.erase(velhos.pop_front())
	var ids := _ids()
	while ids.size() > 400:
		ids.remove_at(0)

# ---------------- o que chega sozinho ----------------
## dia de hoje no celular ("2026-12-14")
static func hoje() -> String:
	return Time.get_date_string_from_system()

## boas-vindas (só conta cadastrada: no celular não se joga sem conta) e o presente do dia; devolve true se mudou
static func checar() -> bool:
	var mudou := false
	if _tem_conta() and dar(BOAS_VINDAS):
		mudou = true
	# presente do dia: o de um dia que passou sem ser aberto some; o de hoje chega se ainda não veio
	var dia := hoje()
	var L := lista()
	for g in L.duplicate():
		if g is Dictionary and String(g.get("id", "")).begins_with("dia_") and int(g.get("pego", 0)) <= 0 \
				and String(g.get("id", "")) != "dia_" + dia:
			L.erase(g)
			mudou = true
	# quem pegou o presente diário antigo hoje (janela que existia antes) não ganha outro no mesmo dia
	if String(Game.profile.get("gift_day", "")) != dia:
		var d := DO_DIA.duplicate(true)
		d["id"] = "dia_" + dia
		if dar(d, false):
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
	if g.is_empty() or int(g.get("pego", 0)) > 0:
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
	g["pego"] = TS.now()
	if String(g.get("id", "")).begins_with("dia_"):
		P["gift_day"] = hoje()
	Game.save()
	return it

static func _ganhar_arma(sk: String, dias: int) -> void:
	CX.ganhar_arma(sk, dias)

## resgata todas as que faltam; devolve os itens
static func pegar_todos() -> Array:
	var out := []
	for g in ordenada():
		if int(g.get("pego", 0)) <= 0:
			var it := pegar(String(g.get("id", "")))
			if not it.is_empty():
				out.append(it)
	return out

# ---------------- como mostrar ----------------
static func texto(g: Dictionary) -> String:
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
	return ""

static func rar(it: Dictionary) -> String:
	match String(it.get("tipo", "")):
		"arma":
			return String(GS.info(String(it.get("id", ""))).get("rar", "comum"))
		"dz":
			return "lendario"
		"caixa":
			return String(CX.info(String(it.get("id", "comum"))).get("rar", "comum"))
	return "raro"

static func cor(it: Dictionary) -> Color:
	return RAR_COL.get(rar(it), RAR_COL.raro)

## dias que o item vale (0 = para sempre ou não é item que vence)
static func dias(it: Dictionary) -> int:
	return int(it.get("dias", 0)) if String(it.get("tipo", "")) == "arma" else 0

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
