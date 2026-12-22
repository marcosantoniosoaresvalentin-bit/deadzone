## Rede da sala FALSA (só para testes e fotos das telas SALAS e CRIAR SALA, sem internet): a mesma API de
## scripts/sala_net.gd do contrato, com salas de exemplo e respostas com atraso.
##  - exemplo "cheio": várias salas (pública, privada, cheia, em jogo, nome comprido); "vazio": nenhuma;
##    "ruim": dados quebrados (tipos errados, nulos, campos faltando) para ver que a tela não cai;
##  - entrar confere: em jogo, cheia, senha (SENHAS); código que não existe nunca responde; a sala escondida
##    Q8Z3KD (privada, senha 2468) só entra pelo código;
##  - chamadas guarda tudo o que a tela pediu ([nome, argumentos...]) para os testes conferirem.
extends Node

const SC := preload("res://scripts/sala_criar.gd")      # num/txt/sim: os dados "ruim" têm de tudo

signal mudou
signal entrou(ok: bool, motivo: String)
signal fechou(motivo: String)
signal comecou(info: Dictionary)
signal lista_mudou

static var exemplo := "cheio"          # "cheio" | "vazio" | "ruim"
static var ultima: Node = null         # a última rede criada (os testes olham as chamadas)
static var criadas := 0                # quantas já foram criadas
static var atraso := 0.6               # segundos até o "dono" responder
static var atraso_sala := {}           # id -> atraso próprio (resposta atrasada de propósito)
static var vivo := false               # muda um número a cada 3 s (lista ao vivo)
static var resp_depois_de_sair := false  # a resposta chega mesmo depois de sair (resposta atrasada)
static var sairam := 0                  # quantas vezes alguma rede falsa chamou sair() (vale mesmo depois de liberada)

const SENHAS := {"P4ZW8R": "4321", "M5XJ7D": "1111", "R3TY6U": "2580", "Q8Z3KD": "2468"}
const ESCONDIDA := {"id": "Q8Z3KD", "nome": "Treino Secreto", "modo": "1v1", "priv": true, "n": 1, "max": 2,
	"dono_n": "Ninja", "st": "espera"}

var eu := ""
var dono := false
var sala := {}
var salas = {}                          # (sem tipo: o exemplo "ruim" põe lixo aqui também)
var chamadas: Array = []
var ouvindo := false
var _t := 0.0
var _resp: Array = []                   # [tempo que falta, ok, motivo, id]

func _init() -> void:
	ultima = self
	criadas += 1

func _ready() -> void:
	eu = String(Game.profile.get("id", "DZ-TESTE"))

func chamou(nome: String) -> int:
	var n := 0
	for c in chamadas:
		if c is Array and not (c as Array).is_empty() and String(c[0]) == nome:
			n += 1
	return n

func ultima_chamada(nome: String) -> Array:
	for i in range(chamadas.size() - 1, -1, -1):
		var c = chamadas[i]
		if c is Array and not (c as Array).is_empty() and String(c[0]) == nome:
			return c
	return []

static func agora() -> int:
	return int(Time.get_unix_time_from_system())

func _exemplos() -> Dictionary:
	var ts := agora()
	match exemplo:
		"vazio":
			return {}
		"ruim":
			return {
				"X1": "lixo",
				"BAD2": {"id": 12345, "nome": null, "modo": "9v9", "priv": "sim", "n": "3", "max": -1, "dono_n": 77, "st": 5},
				"K7Q2MX": {"id": "K7Q2MX", "nome": "   ", "n": 99, "max": 4.0, "st": "jogo", "priv": 1},
				"FECH01": {"id": "FECH01", "st": "fechada", "nome": "Fechada"},
				"NAN001": {"id": "NAN001", "nome": "Números ruins", "n": NAN, "max": INF, "modo": null},
				"LONGO1": {"id": "LONGO1", "nome": "Um nome comprido demais para caber na linha da lista", "modo": "4v4",
					"n": 2.0, "max": 8.0, "dono_n": "Alguém com nome muito grande mesmo", "priv": false, "st": "espera"},
				"VAZIO1": {},
				"ARR001": {"id": ["A"], "nome": {"x": 1}, "modo": 2, "n": [], "max": {}, "st": [], "dono_n": []},
			}
	return {
		"K7Q2MX": {"id": "K7Q2MX", "nome": "Sala do Marco", "modo": "2v2", "priv": false, "n": 3.0, "max": 4.0,
			"dono_n": "Marco", "st": "espera", "ts": ts, "b": 321},
		"P4ZW8R": {"id": "P4ZW8R", "nome": "Só os Brabos", "modo": "4v4", "priv": true, "n": 5.0, "max": 8.0,
			"dono_n": "LoboSolitario", "st": "espera", "ts": ts, "b": 321},
		"H2N9TQ": {"id": "H2N9TQ", "nome": "Treino 1x1 rápido", "modo": "1v1", "priv": false, "n": 1.0, "max": 2.0,
			"dono_n": "Duda", "st": "espera", "ts": ts, "b": 321},
		"B8VC3K": {"id": "B8VC3K", "nome": "Clã Fênix Vermelha", "modo": "4v4", "priv": false, "n": 8.0, "max": 8.0,
			"dono_n": "FenixBR", "st": "espera", "ts": ts, "b": 321},
		"M5XJ7D": {"id": "M5XJ7D", "nome": "Desafio da Madrugada", "modo": "2v2", "priv": true, "n": 4.0, "max": 4.0,
			"dono_n": "Corujão", "st": "jogo", "ts": ts, "b": 321},
		"R3TY6U": {"id": "R3TY6U", "nome": "Amigos do Bairro", "modo": "2v2", "priv": true, "n": 2.0, "max": 4.0,
			"dono_n": "Zé", "st": "espera", "ts": ts, "b": 321},
		"W6EF4G": {"id": "W6EF4G", "nome": "Sala dos Campeões BR", "modo": "4v4", "priv": false, "n": 6.0, "max": 8.0,
			"dono_n": "CampeãoDZ", "st": "espera", "ts": ts, "b": 321},
	}

# ---------------- API do contrato ----------------

func ouvir_lista() -> void:
	chamadas.append(["ouvir_lista"])
	ouvindo = true
	salas = _exemplos()
	lista_mudou.emit.call_deferred()

func parar_lista() -> void:
	chamadas.append(["parar_lista"])
	ouvindo = false

func criar(nome: String, modo: String, senha := "") -> void:
	chamadas.append(["criar", nome, modo, senha])
	dono = true
	var id := codigo()
	sala = {"id": id, "nome": nome, "modo": modo, "priv": senha != "", "dono": eu, "st": "espera",
		"lados": [[eu], [""]], "j": {eu: {"n": String(Game.profile.get("name", "")), "pic": 0, "pr": true, "mic": false, "lv": 1}},
		"seq": 1, "b": 321}
	mudou.emit.call_deferred()

func entrar(id: String, senha := "") -> void:
	chamadas.append(["entrar", id, senha])
	var s = null
	if salas is Dictionary:
		s = (salas as Dictionary).get(id)
	if id == String(ESCONDIDA.id):
		s = ESCONDIDA
	if not (s is Dictionary):
		return                                   # código que não existe: ninguém responde
	var d := s as Dictionary
	var at := float(atraso_sala.get(id, atraso))
	if SC.txt(d.get("st", "")) == "jogo":
		_resp.append([at, false, "jogo", id])
	elif SC.num(d.get("n", 0)) >= SC.num(d.get("max", 0)) and SC.num(d.get("max", 0)) > 0:
		_resp.append([at, false, "cheia", id])
	elif SC.sim(d.get("priv", false)) and senha != SC.txt(SENHAS.get(id, "")):
		_resp.append([at, false, "senha", id])
	else:
		_resp.append([at, true, "", id])

func sair() -> void:
	chamadas.append(["sair"])
	sairam += 1
	sala = {}
	dono = false
	if not resp_depois_de_sair:
		_resp.clear()

func trocar(lado: int, vaga := -1) -> void:
	chamadas.append(["trocar", lado, vaga])

func pronto(v: bool) -> void:
	chamadas.append(["pronto", v])

func mic(v: bool) -> void:
	chamadas.append(["mic", v])

func iniciar() -> String:
	chamadas.append(["iniciar"])
	return ""

func expulsar(pid: String) -> void:
	chamadas.append(["expulsar", pid])

func todos_prontos() -> bool:
	return true

func meu_lado() -> int:
	return 0

func lado_de(_pid: String) -> int:
	return 0

func vagas() -> int:
	return 2

func prefixo() -> String:
	return "dz3d/g1/salas/b321/r/%s/" % String(sala.get("id", ""))

static func codigo() -> String:
	var a := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var s := ""
	for i in 6:
		s += a[randi() % a.length()]
	return s

static func hash_senha(id: String, senha: String) -> String:
	return (id + ":" + senha).sha256_text().left(16)

# ---------------- "dono" respondendo ----------------

func _process(dt: float) -> void:
	for i in range(_resp.size() - 1, -1, -1):
		var r: Array = _resp[i]
		r[0] = float(r[0]) - dt
		if float(r[0]) <= 0.0:
			_resp.remove_at(i)
			if bool(r[1]):
				var id := String(r[3])
				sala = {"id": id, "nome": "", "modo": "2v2", "priv": false, "dono": "DZ-OUTRO", "st": "espera",
					"lados": [["DZ-OUTRO", eu], ["", ""]], "j": {}, "seq": 1, "b": 321}
			entrou.emit(bool(r[1]), String(r[2]))
	if ouvindo and vivo:
		_t += dt
		if _t >= 3.0:
			_t = 0.0
			if salas is Dictionary and (salas as Dictionary).has("K7Q2MX"):
				var k: Dictionary = (salas as Dictionary)["K7Q2MX"]
				k["n"] = 2.0 if SC.num(k.get("n", 0)) >= 3 else 3.0
				k["ts"] = agora()
			lista_mudou.emit()
