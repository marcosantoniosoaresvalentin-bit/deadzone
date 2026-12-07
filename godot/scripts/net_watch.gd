## Vigia da internet (fica ligado o jogo todo, criado em Game.init): a cada EVERY s pergunta a um endereço de
## teste do Google (e, se falhar, ao servidor das atualizações). Os avisos ficam em net_ui.gd:
##  - primeira falha, ou resposta que demorou mais de SLOW ms: Wi-Fi vermelho piscando no meio da tela
##    (internet ficando ruim), sem atrapalhar o jogo;
##  - FAILS falhas seguidas (uns 10 s sem internet): "SEM CONEXÃO" por cima de tudo, com REINICIAR; na partida
##    o jogo continua rodando por baixo e, se a internet voltar, o jogador escolhe CONTINUAR ou DESISTIR
##    (ou vê a tela final, se a partida acabou para ele); no lobby o aviso some sozinho.
## Ao voltar do segundo plano (celular bloqueado, outro app) zera a contagem: a primeira pergunta pode falhar
## só porque o aparelho ainda está religando a rede.
extends Node

var URLS := ["http://connectivitycheck.gstatic.com/generate_204",
	"https://github.com/marcosantoniosoaresvalentin-bit/deadzone/releases/download/godot-teste/godot-version.json"]
const EVERY := 6.0
const FAILS := 4
const SLOW := 2500
const SKIP := ["res://scenes/Boot.tscn", "res://scenes/Start.tscn"]   # essas telas cuidam da internet sozinhas

var http: HTTPRequest
var ui: CanvasLayer
var _t := EVERY
var _busy := false
var _try := 0
var _fails := 0
var _asked := 0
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
	ui = load("res://scripts/net_ui.gd").new()
	add_child(ui)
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
	if _busy:
		return
	_t -= dt
	if _t <= 0.0:
		_t = EVERY
		_asked = Time.get_ticks_msec()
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
		if Time.get_ticks_msec() - _asked > SLOW and not _skip():
			ui.weak()                 # respondeu, mas devagar: internet ruim
		ui.ok()
		return
	if _try + 1 < URLS.size():
		_ask(_try + 1)
		return
	_busy = false
	_fails += 1
	_t = 2.5                  # falhou: confere de novo logo
	if _skip():
		return
	if _fails >= FAILS:
		ui.down()
	else:
		ui.weak()

func _skip() -> bool:
	var cs := get_tree().current_scene
	return cs == null or SKIP.has(cs.scene_file_path)
