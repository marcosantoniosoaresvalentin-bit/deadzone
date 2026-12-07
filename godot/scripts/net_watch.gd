## Vigia da internet (fica ligado o jogo todo, criado em Game.init): a cada EVERY s pergunta a um endereço de
## teste do Google (e, se falhar, ao servidor das atualizações). Se a internet cair (FAILS falhas seguidas):
##  - no lobby: volta para a tela de carregamento, que mostra "SEM CONEXÃO" e só entra de novo quando a
##    internet voltar (start.gd);
##  - na partida: cobre a tela com "SEM CONEXÃO" (net_cover.gd) sem parar a partida; quando a internet volta,
##    o jogador escolhe continuar ou desistir (ou vê a tela final, se a partida acabou para ele).
## Ao voltar do segundo plano (celular bloqueado, outro app) zera a contagem: a primeira pergunta pode falhar
## só porque o aparelho ainda está religando a rede.
extends Node

var URLS := ["http://connectivitycheck.gstatic.com/generate_204",
	"https://github.com/marcosantoniosoaresvalentin-bit/deadzone/releases/download/godot-teste/godot-version.json"]
const EVERY := 6.0
const FAILS := 2
const WATCH := ["res://scenes/Lobby.tscn"]
const START := "res://scenes/Start.tscn"
const MATCH := "res://scenes/Match.tscn"

var http: HTTPRequest
var _t := EVERY
var _busy := false
var _try := 0
var _fails := 0
var _off := false
var _cover: Node = null
var _sim := -1.0        # teste no computador: --queda-internet=N[,M] simula a internet caindo depois de N s
var _sim_back := -1.0   # (e voltando depois de M s)
var _urls0: Array

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_cmdline_user_args().has("--no-net-check"):
		set_process(false)
		return
	http = HTTPRequest.new()
	http.timeout = 4.0
	add_child(http)
	http.request_completed.connect(_done)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--queda-internet="):
			var q := a.substr(17).split(",")
			_sim = float(q[0])
			if q.size() > 1:
				_sim_back = float(q[1])

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_fails = 0
		_t = minf(_t, 2.0)

func _process(dt: float) -> void:
	if _sim > 0.0:
		_sim -= dt
		if _sim <= 0.0:
			_urls0 = URLS
			URLS = ["http://127.0.0.1:9/", "http://127.0.0.1:9/"]
	if _sim_back > 0.0:
		_sim_back -= dt
		if _sim_back <= 0.0:
			URLS = _urls0
	if _off:
		_kick()
	if _busy:
		return
	_t -= dt
	if _t <= 0.0:
		_t = EVERY
		_ask(0)

func _ask(i: int) -> void:
	_try = i
	_busy = true
	if http.request(URLS[i]) != OK:
		_done(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())

func _done(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code > 0:
		_busy = false
		_fails = 0
		_off = false
		if is_instance_valid(_cover):
			_cover.net_back()
		return
	if _try + 1 < URLS.size():
		_ask(_try + 1)
		return
	_busy = false
	_fails += 1
	_t = 1.5              # falhou: confere de novo logo
	if _fails >= FAILS:
		_off = true

## sem internet: se estiver numa tela vigiada, volta para o carregamento (ele segura até a conexão voltar)
func _kick() -> void:
	var cs := get_tree().current_scene
	if cs != null and cs.scene_file_path == MATCH:
		_cover_match(cs)
		return
	if cs == null or not WATCH.has(cs.scene_file_path):
		return
	_off = false
	_fails = 0
	get_tree().paused = false
	get_tree().change_scene_to_file(START)

## na partida: capa "SEM CONEXÃO" por cima (a partida continua rodando por baixo)
func _cover_match(m: Node) -> void:
	if not is_instance_valid(_cover):
		if bool(m.get("ended")):
			return                         # já está na tela final: deixa
		_cover = load("res://scripts/net_cover.gd").new()
		m.add_child(_cover)
		_cover.setup(m)
	_cover.net_lost()
