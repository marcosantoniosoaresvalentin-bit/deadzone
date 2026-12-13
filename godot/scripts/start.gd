## CARREGAMENTO DO JOGO (logo depois da verificação/instalação da atualização na tela de abertura):
## a arte do Deadzone em tela cheia, barra fina e porcentagem. Liga o estado do jogo (Game) e
## carrega o lobby em segundo plano; entra quando estiver pronto E com internet: sem conexão o jogo não entra
## (fica em "SEM CONEXÃO" e tenta de novo a cada RETRY s). A conexão é conferida no servidor das atualizações
## e, se ele falhar, num endereço de teste do Google (o servidor fora do ar não prende quem tem internet).
## Pronto para entrar: sem conta com nome registrado não entra; aparece a tela de login (tela_login.gd: ENTRAR ou
## CADASTRAR). Sair ou excluir a conta nas Configurações volta para cá (Conta._ao_inicio) e a tela aparece de novo.
extends Control

var NET_URLS := ["https://github.com/marcosantoniosoaresvalentin-bit/deadzone/releases/download/godot-teste/godot-version.json",
	"http://connectivitycheck.gstatic.com/generate_204"]
const RETRY := 3.0

var NEXT := "res://scenes/Lobby.tscn"
var bar: Panel
var pc: Label
var shown := 0.0
var t := 0.0
var online := false
var cap: Label
var http: HTTPRequest
var _try := 0
static var _goto_done := false
var _net_wait := -1.0
var _login: Control = null
var _login_ok := false

func _ready() -> void:
	Game.init()
	Game.music.call_deferred("loading")    # música da tela de carregamento
	for a in OS.get_cmdline_user_args():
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
	var gr := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0.75))
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	gr.texture = gt
	gr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gr.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	gr.offset_top = -160
	add_child(gr)
	var vp := get_viewport().get_visible_rect().size
	var lg := HBoxContainer.new()
	lg.position = Vector2(40, vp.y - 110)
	lg.add_theme_constant_override("separation", 2)
	add_child(lg)
	DZUI.label(lg, "DEAD", Vector2.ZERO, 46, Color.WHITE, true)
	DZUI.label(lg, "ZONE", Vector2.ZERO, 46, DZUI.YEL, true)
	cap = DZUI.label(self, "CARREGANDO", Vector2(vp.x - 360, vp.y - 44), 15, Color(1, 1, 1, 0.85), false, true)
	cap.size = Vector2(250, 22)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pc = DZUI.label(self, "0%", Vector2(vp.x - 100, vp.y - 44), 15, Color.WHITE, false, true)
	pc.size = Vector2(60, 22)
	pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var track := DZUI.panel(self, Vector2(0, vp.y - 6), Vector2(vp.x, 6), Color(1, 1, 1, 0.15), 0, Color(0, 0, 0, 0))
	bar = DZUI.panel(track, Vector2.ZERO, Vector2(0, 6), DZUI.YEL, 0, Color(0, 0, 0, 0))
	ResourceLoader.load_threaded_request(NEXT)
	var args := OS.get_cmdline_user_args()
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
		cap.text = "CARREGANDO"
		cap.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
		return
	if _try + 1 < NET_URLS.size():
		_ask(_try + 1)
		return
	cap.text = "SEM CONEXÃO"
	cap.add_theme_color_override("font_color", Color(1, 0.35, 0.3))
	_net_wait = RETRY

func _process(dt: float) -> void:
	t += dt
	var prog := []
	var st := ResourceLoader.load_threaded_get_status(NEXT, prog)
	var target: float = (prog[0] if prog.size() > 0 else 0.0) * 0.9
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		target = 1.0
	target = minf(target, t / 1.2)   # a arte fica pelo menos 1 s na tela
	if not online:
		target = minf(target, 0.9)      # sem internet a barra não termina
		if _net_wait > 0.0:
			_net_wait -= dt
			if _net_wait <= 0.0:
				cap.text = "CONECTANDO"
				cap.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
				_ask(0)
	shown = move_toward(shown, target, dt * 1.2)
	bar.size.x = get_viewport().get_visible_rect().size.x * shown
	pc.text = "%d%%" % int(shown * 100)
	if not online:
		return
	if st == ResourceLoader.THREAD_LOAD_LOADED and shown >= 0.999:
		if not _login_ok and _pedir_login():
			return
		set_process(false)
		get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(NEXT))
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		set_process(false)
		get_tree().change_scene_to_file(NEXT)

## tela de login por cima da arte (só para quem precisa); true enquanto ela estiver aberta
func _pedir_login() -> bool:
	if _login != null:
		return true
	var C := get_tree().root.get_node_or_null("Conta")
	if C == null or NEXT != "res://scenes/Lobby.tscn" or not C.precisa_tela():
		return false
	cap.visible = false
	pc.visible = false
	_login = load("res://scripts/tela_login.gd").new()
	add_child(_login)
	_login.pronto.connect(func(): _login_ok = true)
	return true
