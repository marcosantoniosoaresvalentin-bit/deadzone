## Rede FALSA da sala para os testes da SALA DE ESPERA (tools/sala_espera_teste.gd): a mesma API do sala_net.gd,
## sem MQTT. O teste monta o estado (sala); cada ação fica anotada em "feito" e muda o estado como o dono mudaria
## (trocar de equipe zera o PRONTO, expulsar tira, iniciar confere e começa). Os números chegam como float, igual
## ao JSON da rede. Aguenta estado torto (os testes de dados ruins).
extends Node

signal mudou
signal entrou(ok: bool, motivo: String)
signal fechou(motivo: String)
signal comecou(info: Dictionary)
signal lista_mudou

const MODOS := {"1v1": 1, "2v2": 2, "4v4": 4}

var eu := ""
var dono := false
var sala := {}
var salas := {}
var feito: Array = []              # [ação, argumentos...] na ordem em que a tela chamou
var prefixo_txt := "dz3d/g1/salas/b0/r/TESTE/"
var responde := true               # false: as ações só ficam anotadas (o estado não muda: rede lenta)
var iniciar_resp := ""             # "" = confere de verdade; senão a resposta forçada de iniciar()

func criar(nome: String, modo: String, senha: String) -> void:
	feito.append(["criar", nome, modo, senha])

func entrar(id: String, senha: String) -> void:
	feito.append(["entrar", id, senha])

func ouvir_lista() -> void:
	feito.append(["ouvir_lista"])

func parar_lista() -> void:
	feito.append(["parar_lista"])

## os dois lados (null se o estado estiver torto)
func _L() -> Variant:
	var L = sala.get("lados")
	if L is Array and (L as Array).size() >= 2 and L[0] is Array and L[1] is Array:
		return L
	return null

func _je(pid: String) -> Variant:
	var J = sala.get("j")
	if J is Dictionary:
		var e = (J as Dictionary).get(pid)
		if e is Dictionary:
			return e
	return null

func trocar(lado: int, vaga := -1) -> void:
	feito.append(["trocar", lado, vaga])
	var L = _L()
	if not responde or lado < 0 or lado > 1 or L == null:
		return
	var f: Array = L[lado]
	if vaga < 0 or vaga >= f.size() or str(f[vaga]) != "":
		vaga = f.find("")
	if vaga < 0:
		return
	for l in 2:
		var g: Array = L[l]
		for i in g.size():
			if str(g[i]) == eu:
				g[i] = ""
	f[vaga] = eu
	var j = _je(eu)
	if j != null and not dono:
		j["pr"] = false
	mudou.emit()

func pronto(v: bool) -> void:
	feito.append(["pronto", v])
	if not responde or dono:
		return
	var j = _je(eu)
	if j != null:
		j["pr"] = v
	mudou.emit()

func mic(v: bool) -> void:
	feito.append(["mic", v])
	if not responde:
		return
	var j = _je(eu)
	if j != null:
		j["mic"] = v
	mudou.emit()

func iniciar() -> String:
	feito.append(["iniciar"])
	if iniciar_resp != "":
		return iniciar_resp
	var L = _L()
	if not dono or meu_lado() < 0 or L == null:
		return "nao_dono"
	if not (L[0] as Array).any(func(p): return str(p) != "") or not (L[1] as Array).any(func(p): return str(p) != ""):
		return "lado_vazio"
	if not todos_prontos():
		return "faltam_prontos"
	sala["st"] = "jogo"
	var m := []
	var side := {}
	for l in 2:
		for p in L[l]:
			if str(p) != "":
				m.append(str(p))
				side[str(p)] = l
	var info := {"host": eu, "m": m, "side": side, "seed": 1234, "t0": 0, "tab": "sq", "team": str(sala.get("modo")),
		"fill": false, "b": 0, "sala": {"id": str(sala.get("id")), "nome": str(sala.get("nome")), "modo": str(sala.get("modo"))}}
	mudou.emit()
	comecou.emit.call_deferred(info)              # como no sala_net: o começo volta do servidor
	return ""

func expulsar(pid: String) -> void:
	feito.append(["expulsar", pid])
	var L = _L()
	if not responde or not dono or L == null:
		return
	for l in 2:
		var g: Array = L[l]
		for i in g.size():
			if str(g[i]) == pid:
				g[i] = ""
	var J = sala.get("j")
	if J is Dictionary:
		(J as Dictionary).erase(pid)
	mudou.emit()

func sair() -> void:
	feito.append(["sair"])
	sala = {}

func todos_prontos() -> bool:
	var L = _L()
	if L == null:
		return false
	var n := 0
	for f in L:
		for p in f:
			var pid := str(p)
			if pid == "":
				continue
			n += 1
			var e = _je(pid)
			if pid != str(sala.get("dono", "")) and not (e != null and e.get("pr", false) == true):
				return false
	return n > 0

func meu_lado() -> int:
	return lado_de(eu)

func lado_de(pid: String) -> int:
	var L = _L()
	if pid == "" or L == null:
		return -1
	for i in 2:
		if (L[i] as Array).has(pid):
			return i
	return -1

func vagas() -> int:
	var m = sala.get("modo")
	return int(MODOS.get(m, 1)) if m is String else 1

func prefixo() -> String:
	return prefixo_txt if not sala.is_empty() else ""

func feitos(acao: String) -> Array:
	return feito.filter(func(f): return f is Array and (f as Array).size() > 0 and f[0] == acao)

static func codigo() -> String:
	return "K7Q2MX"

static func hash_senha(id: String, senha: String) -> String:
	return "" if senha == "" else (id + ":" + senha).sha256_text()
