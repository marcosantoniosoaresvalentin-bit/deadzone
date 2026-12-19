## CARREGAMENTO DO JOGO (logo depois da verificação/instalação da atualização na tela de abertura):
## a arte do Deadzone em tela cheia com a interface de carregamento (carga_ui.gd: CARREGANDO..., barra vermelha
## inclinada e porcentagem, cantos pretos com listras, logo). Liga o estado do jogo (Game) e
## carrega o lobby em segundo plano; entra quando estiver pronto E com internet: sem conexão o jogo não entra
## (fica em "SEM CONEXÃO" e tenta de novo a cada RETRY s). A conexão é conferida no servidor das atualizações
## e, se ele falhar, num endereço de teste do Google (o servidor fora do ar não prende quem tem internet).
## Pronto para entrar: sem conta com nome registrado não entra; aparece a tela de login (tela_login.gd: ENTRAR ou
## CADASTRAR). Sair ou excluir a conta nas Configurações volta para cá (Conta._ao_inicio) e a tela aparece de novo.
## BANIDO (banimento.gd): o aviso CONTA BANIDA aparece aqui mesmo, por cima do carregamento, e o jogo não entra
## (também quando o banimento chega da nuvem ao entrar na conta). Antes de entrar espera a conferência do
## banimento na nuvem (conta.gd conferir_ban: a conta e o aparelho; no máximo BAN_ESPERA s, sem internet segue e o
## saguão confere de novo depois); perdoado pela equipe, o aviso some e o jogo segue.
## NOVIDADES: enquanto carrega, o carrossel de novidades (scripts/novidades_carga.gd) fica no meio da tela, sobre a
## arte desfocada; a barra anda junto com os cards (pelo menos CARDS_MIN s). Em SOME os cards somem e a arte aparece
## nítida; a barra termina (pelo menos FIM s) e o jogo entra. --semnovidades: sem os cards (testes).
extends Control

const NOVIDADES := preload("res://scripts/novidades_carga.gd")
const CARGA_UI := preload("res://scripts/carga_ui.gd")
const BAN := preload("res://scripts/banimento.gd")
const DESFOQUE := "res://assets/ui/load0_desfoque.jpg"    # a arte de fundo desfocada (tools/gen_desfoque.py)
const CARDS_MIN := 6.0     # s (relógio): com novidades, os cards ficam pelo menos isso na tela
const SOME := 0.86         # a barra chega aqui: os cards somem e a arte aparece inteira
const FIM := 1.3           # s: tempo mínimo da barra de SOME até 100% (a arte nítida antes de entrar)
const BAN_ESPERA := 5000   # ms: espera pela conferência do banimento na nuvem antes de entrar (e depois do login)

var NET_URLS := ["https://github.com/marcosantoniosoaresvalentin-bit/deadzone/releases/download/godot-teste/godot-version.json",
	"http://connectivitycheck.gstatic.com/generate_204"]
const RETRY := 3.0

var NEXT := "res://scenes/Lobby.tscn"
var ui: Control                   # interface do carregamento (carga_ui.gd)
var shown := 0.0
var t := 0.0
var online := false
var http: HTTPRequest
var _try := 0
static var _goto_done := false
var _net_wait := -1.0
var _login: Control = null
var _login_ok := false
var nov: Control = null           # carrossel de novidades (null = sem novidades ou já sumiu)
var fundo_cards: Control = null   # arte desfocada e escurecida atrás dos cards (some junto com eles)
var _t0 := 0                      # relógio (ms) do começo
var _t_some := -1.0               # s (relógio) em que os cards começaram a sumir
var _banido := false              # conta banida: o aviso fica aqui e o jogo não entra
var _ban_ate := 0                 # ms: até quando espera a conferência do banimento na nuvem (0 = não está esperando)

func _ready() -> void:
	Game.init()
	Game.music.call_deferred("loading")    # música da tela de carregamento
	for a in Game.args():
		if a.begins_with("--goto=") and not _goto_done:
			NEXT = a.substr(7)     # teste no computador: abre outra tela direto (só na primeira vez)
			_goto_done = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/load0.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# entra suave (do preto para a arte). Vindo da abertura nova (boot.gd marca "dz_abertura"), a tela já está igual
	# (arte, logo, cantos e barra): continua dali sem piscar e só os cards de novidades aparecem aos poucos
	RenderingServer.set_default_clear_color(Color.BLACK)
	var continua := get_tree().root.has_meta("dz_abertura")
	if continua:
		get_tree().root.remove_meta("dz_abertura")
	else:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.3)
	_t0 = Time.get_ticks_msec()
	var com_nov := NEXT == "res://scenes/Lobby.tscn" and not Game.args().has("--semnovidades") and NOVIDADES.tem()
	if com_nov:
		fundo_cards = Control.new()
		fundo_cards.set_anchors_preset(Control.PRESET_FULL_RECT)
		fundo_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(fundo_cards)
		if ResourceLoader.exists(DESFOQUE):
			var bl := TextureRect.new()
			bl.texture = load(DESFOQUE)
			bl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bl.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			bl.set_anchors_preset(Control.PRESET_FULL_RECT)
			bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fundo_cards.add_child(bl)
		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.3)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fundo_cards.add_child(dim)
		if continua:
			fundo_cards.modulate.a = 0.0      # a arte nítida da abertura vai desfocando junto com os cards entrando
			create_tween().tween_property(fundo_cards, "modulate:a", 1.0, 0.35)
	ui = CARGA_UI.new()
	add_child(ui)
	if com_nov:
		nov = NOVIDADES.new()
		add_child(nov)
	ResourceLoader.load_threaded_request(NEXT)
	var args := Game.args()
	online = args.has("--no-net-check") or NEXT != "res://scenes/Lobby.tscn"     # testes no computador
	if args.has("--sem-internet"):
		NET_URLS = ["http://127.0.0.1:9/", "http://127.0.0.1:9/"]     # teste no computador: simula sem conexão
	if not online:
		http = HTTPRequest.new()
		http.timeout = 8.0
		add_child(http)
		http.request_completed.connect(_on_net)
		_ask(0)

## pergunta a um dos endereços; qualquer resposta do servidor (mesmo erro HTTP) prova que há internet
func _ask(i: int) -> void:
	_try = i
	if http.request(NET_URLS[i]) != OK:
		_on_net(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())

func _on_net(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code > 0:
		online = true
		ui.texto("CARREGANDO")
		return
	if _try + 1 < NET_URLS.size():
		_ask(_try + 1)
		return
	ui.texto("SEM CONEXÃO", CARGA_UI.ERRO, false)
	_net_wait = RETRY

func _process(dt: float) -> void:
	if _banido and BAN.ativo().is_empty():
		_banido = false           # a equipe perdoou (conta.gd conferir_ban): o aviso sumiu e o jogo segue
		ui.textos(true)
	if _banido or _ver_ban():
		return
	t += dt
	var prog := []
	var st := ResourceLoader.load_threaded_get_status(NEXT, prog)
	var target: float = (prog[0] if prog.size() > 0 else 0.0) * 0.9
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		target = 1.0
	target = minf(target, t / 1.2)   # a arte fica pelo menos 1 s na tela
	if fundo_cards != null:
		# com novidades: a barra anda junto com os cards até SOME; dali até o fim leva pelo menos FIM s
		var tr := float(Time.get_ticks_msec() - _t0) / 1000.0
		if _t_some < 0.0:
			target = minf(target, SOME * minf(1.0, tr / CARDS_MIN))
			if shown >= SOME - 0.002:
				_some_cards()
		else:
			target = minf(target, SOME + (1.0 - SOME) * clampf((tr - _t_some) / FIM, 0.0, 1.0))
	if not online:
		target = minf(target, 0.9)      # sem internet a barra não termina
		if _net_wait > 0.0:
			_net_wait -= dt
			if _net_wait <= 0.0:
				ui.texto("CONECTANDO")
				_ask(0)
	shown = move_toward(shown, target, dt * 1.2)
	ui.valor(shown)
	if not online:
		return
	if st == ResourceLoader.THREAD_LOAD_LOADED and shown >= 0.999:
		if _espera_ban():
			return
		if not _login_ok and _pedir_login():
			return
		if _espera_ban():
			return                # a conta que acabou de entrar (login) ainda está sendo conferida
		set_process(false)
		get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(NEXT))
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		set_process(false)
		get_tree().change_scene_to_file(NEXT)

## banido? o aviso CONTA BANIDA aparece aqui na tela de carregamento (só fechar o jogo) e o jogo não entra
func _ver_ban() -> bool:
	if NEXT != "res://scenes/Lobby.tscn" or BAN.ativo().is_empty():
		return false
	_banido = true
	ui.textos(false)
	_some_cards()
	if is_instance_valid(_login):
		_login.queue_free()
	_login = null
	BAN.tela(self)
	return true

## a nuvem ainda está conferindo o banimento (a conta e o aparelho): espera um pouco antes de entrar. Sem resposta
## em BAN_ESPERA ms segue (sem internet o banimento guardado no aparelho continua valendo)
func _espera_ban() -> bool:
	var C := get_tree().root.get_node_or_null("Conta")
	if C == null or NEXT != "res://scenes/Lobby.tscn" or not C._nuvem_ban():
		return false
	var esperando: bool = C.ban_conferindo or (C.ban_ok_t < -999.0 and C.ban_falhou_t < -999.0)
	if not esperando:
		_ban_ate = 0
		return false
	if _ban_ate == 0:
		_ban_ate = Time.get_ticks_msec() + BAN_ESPERA
	return Time.get_ticks_msec() < _ban_ate

## tela de login por cima da arte (só para quem precisa); true enquanto ela estiver aberta
func _pedir_login() -> bool:
	if _login != null:
		return true
	var C := get_tree().root.get_node_or_null("Conta")
	if C == null or NEXT != "res://scenes/Lobby.tscn" or not C.precisa_tela():
		return false
	ui.textos(false)
	_some_cards()
	_login = load("res://scripts/tela_login.gd").new()
	add_child(_login)
	_login.pronto.connect(func(): _login_ok = true)
	return true

## os cards de novidades somem e a arte de fundo aparece nítida (a barra continua até o fim)
func _some_cards() -> void:
	if fundo_cards == null or _t_some >= 0.0:
		return
	_t_some = float(Time.get_ticks_msec() - _t0) / 1000.0
	if is_instance_valid(nov):
		nov.sumir()
	var tw := create_tween()
	tw.tween_property(fundo_cards, "modulate:a", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
