## PRÊMIO DIÁRIO: calendário de 7 dias (tela diario_tela.gd; botão DIÁRIO do saguão, que abre sozinho na primeira
## entrada do dia quando tem prêmio para pegar).
##  - Um prêmio por dia. O dia vira à meia-noite de Brasília, pela hora firme da nuvem (Conta.agora_firme: a hora da
##    última resposta da nuvem + o relógio interno do jogo): mexer no relógio do celular não dá prêmio a mais. Sem
##    nenhuma resposta da nuvem ainda, dá para ver o calendário mas o RESGATAR espera a conexão.
##  - Faltou um dia: continua de onde parou (não zera). Depois do 7º dia começa de novo no dia 1 (semana seguinte).
##  - Prêmios sem Moedas DZ: dinheiro e caixas do passe (caixas.gd, vão para o Inventário com ABRIR ou OK). No 7º dia,
##    Caixa Lendária + uma skin lendária por 3 dias, sorteada no começo da semana entre as que a pessoa não tem (já
##    aparece no calendário); quem já tem todas ganha dinheiro no lugar dela.
##  - Fica em Game.profile["diario"] = {"n": prêmios já pegos (todas as semanas), "d": dia do último (20261227),
##    "sk": skin lendária sorteada, "skw": semana dela}. Vai junto com o perfil (assinado) para a nuvem da conta.
##  - Substitui o PRESENTE DO DIA antigo (+20 de dinheiro na tela PRESENTES): as cartinhas dele saem da lista
##    (presentes.gd checar).
extends RefCounted

const CX = preload("res://scripts/caixas.gd")
const GS = preload("res://scripts/gun_skin.gd")

## prêmio de cada dia da semana (itens no formato dos presentes: presentes.gd / caixas.gd entregar)
const DIAS := [
	[{"tipo": "din", "n": 300}],
	[{"tipo": "caixa", "id": "comum"}],
	[{"tipo": "din", "n": 600}],
	[{"tipo": "caixa", "id": "raro"}],
	[{"tipo": "din", "n": 1000}],
	[{"tipo": "caixa", "id": "epico"}],
	[{"tipo": "caixa", "id": "lendario"}, {"tipo": "arma", "id": "", "dias": 3}],
]
const SKIN_DIAS := 3
const SEM_SKIN_DIN := 5000       # já tem todas as lendárias: o lugar da skin vira dinheiro
const FUSO := -3 * 3600          # o dia vira à meia-noite de Brasília

static var agora_teste := 0      # testes: hora fingida (0 = hora de verdade)

static func _conta() -> Node:
	var tr := Game.tree()
	return tr.root.get_node_or_null("Conta") if tr and tr.root else null

## hora firme da nuvem (Conta.agora_firme); 0 = a nuvem ainda não respondeu
static func _firme() -> int:
	if agora_teste > 0:
		return agora_teste
	var c := _conta()
	if c != null and c.has_method("agora_firme"):
		return int(c.agora_firme())
	return 0

## a hora já veio da nuvem? (só então dá para resgatar)
static func hora_ok() -> bool:
	return _firme() > 0

## hora certa: a firme da nuvem; antes da primeira resposta, a do celular (só para mostrar o calendário)
static func agora() -> int:
	var t := _firme()
	return t if t > 0 else int(Time.get_unix_time_from_system())

## dia de Brasília em número (20261227)
static func dia_de(t: int) -> int:
	var d := Time.get_datetime_dict_from_unix_time(t + FUSO)
	return int(d.year) * 10000 + int(d.month) * 100 + int(d.day)

static func hoje() -> int:
	return dia_de(agora())

## segundos até o dia virar (meia-noite de Brasília)
static func falta() -> int:
	return 86400 - posmod(agora() + FUSO, 86400)

static func estado() -> Dictionary:
	var e = Game.profile.get("diario", null)
	if not (e is Dictionary):
		e = {"n": 0, "d": 0, "sk": ""}
		Game.profile["diario"] = e
	return e

## prêmios já pegos (todas as semanas)
static func pegos() -> int:
	return maxi(0, int(estado().get("n", 0)))

## dia da semana do próximo prêmio: 0 = dia 1 ... 6 = dia 7
static func indice() -> int:
	return pegos() % 7

## semana do próximo prêmio (1, 2, 3...)
static func semana() -> int:
	return pegos() / 7 + 1

## dá para pegar o prêmio de hoje?
static func pode() -> bool:
	return hoje() > int(estado().get("d", 0))

## acabou de pegar o 7º dia hoje: o calendário mostra a semana completa até o dia virar
static func semana_completa() -> bool:
	return not pode() and pegos() > 0 and indice() == 0

## semana que o calendário mostra: a do próximo prêmio; logo depois do 7º dia, a que acabou de completar
static func semana_vista() -> int:
	return (pegos() - 1) / 7 + 1 if semana_completa() else semana()

## skin lendária do 7º dia da semana mostrada (sorteia uma vez por semana; "" = já tem todas)
static func skin_semana() -> String:
	var e := estado()
	var w := semana_vista()
	var sk := String(e.get("sk", ""))
	if int(e.get("skw", 0)) == w and (sk == "" or (GS.SKINS.has(sk) and not GS.bought(sk) and not GS.exclusiva(sk))):
		if sk != "" or CX.sortear_lendaria(false) == "":
			return sk
	var nova := CX.sortear_lendaria(false)
	if nova != sk or int(e.get("skw", 0)) != w:
		e["sk"] = nova
		e["skw"] = w
		Game.save()
	return nova

## itens do dia i (0 a 6) com a skin da semana já escolhida
static func itens(i: int) -> Array:
	var out := []
	for it in DIAS[clampi(i, 0, 6)]:
		var x: Dictionary = (it as Dictionary).duplicate()
		if String(x.get("tipo", "")) == "arma":
			var sk := skin_semana()
			if sk == "":
				x = {"tipo": "din", "n": SEM_SKIN_DIN}
			else:
				x["id"] = sk
				x["dias"] = SKIN_DIAS
		out.append(x)
	return out

## entrega o prêmio de hoje; devolve os itens ([] se hoje já pegou ou a hora ainda não veio da nuvem)
static func resgatar() -> Array:
	if not hora_ok() or not pode():
		return []
	var e := estado()
	var i := indice()
	var L := itens(i)
	for it in L:
		CX.entregar(it)
	e["n"] = pegos() + 1
	e["d"] = hoje()
	Game.save()
	return L
