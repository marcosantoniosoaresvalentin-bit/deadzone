## DZ PAINEL: abertura (logo animado) → entrada (e-mail e senha) → painel. A nuvem (nuvem.gd) cuida da conta e da
## trava do celular; o painel (shell.gd) tem o topo, o menu e as abas.
extends Control

const UI = preload("res://scripts/ui.gd")
const NUVEM = preload("res://scripts/nuvem.gd")

const TRAVA_MS := 5 * 60 * 1000  # minimizado por mais de 5 minutos: pede a senha de novo

var nuvem: Node
var tela: Control
var aviso_entrada := ""          # por que voltou para a entrada (mostrado na tela de entrada)
var teclado_teste := 0.0         # testes no computador: altura de um teclado de mentira
var _pausou := 0


func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var tema := Theme.new()
	tema.default_font = UI.fonte(500)
	tema.default_font_size = 18
	theme = tema
	nuvem = NUVEM.new()
	nuvem.name = "Nuvem"
	add_child(nuvem)
	nuvem.saiu.connect(_saiu)
	var fundo := TextureRect.new()
	fundo.texture = load("res://assets/arte/fundo.jpg")
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fundo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fundo)
	for a in NUVEM.args():              # opções de teste: só no computador
		if a.begins_with("--teclado="):
			teclado_teste = float(a.substr(10))
	if "--direto" in NUVEM.args():
		mostrar("entrada")
	else:
		mostrar("abertura")


## teclado do celular aberto: a tela sobe para o campo que está sendo digitado ficar à vista
func _process(dt: float) -> void:
	if not is_instance_valid(tela):
		return
	var alvo := 0.0
	var kh := teclado_teste
	if kh <= 0.0 and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		kh = float(DisplayServer.virtual_keyboard_get_height())
	if kh > 0.0:
		var f := get_viewport().gui_get_focus_owner()
		if f != null and (f is LineEdit or f is TextEdit) and tela.is_ancestor_of(f) and f.is_visible_in_tree():
			var vp := get_viewport_rect().size
			var ws := Vector2(DisplayServer.window_get_size())
			var khv := kh * vp.y / maxf(1.0, ws.y)
			var r := f.get_global_rect()
			var fundo := r.position.y + minf(r.size.y, 120.0) - tela.position.y
			alvo = minf(0.0, vp.y - khv - fundo - 14.0)
	if absf(tela.position.y - alvo) > 0.5:
		tela.position.y = lerpf(tela.position.y, alvo, minf(1.0, dt * 12.0))
	elif tela.position.y != alvo:
		tela.position.y = alvo


## margens da tela (recorte da câmera nas laterais), em pixels do app: Vector2(esquerda, direita)
func margens() -> Vector2:
	var sa := DisplayServer.get_display_safe_area()
	var ws := Vector2(DisplayServer.window_get_size())
	if sa.size.x <= 0 or ws.x <= 0:
		return Vector2.ZERO
	var k := get_viewport_rect().size.x / ws.x
	return Vector2(maxf(0.0, sa.position.x * k), maxf(0.0, (ws.x - sa.end.x) * k))


func mostrar(qual: String, dados := {}) -> void:
	if is_instance_valid(tela):
		tela.queue_free()
	UI.teclado_fora()
	var s: GDScript = load("res://scripts/%s.gd" % qual)
	tela = s.new()
	tela.name = qual.capitalize()
	tela.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(tela)
	if tela.has_method("iniciar"):
		tela.iniciar(self, dados)


func _saiu(motivo: String) -> void:
	aviso_entrada = motivo
	mostrar("entrada")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(tela) and tela.has_method("voltar") and tela.voltar():
			return
		get_tree().quit()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		# app minimizado: ao voltar pede a senha de novo depois de um tempo
		_pausou = Time.get_ticks_msec()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		if _pausou > 0 and Time.get_ticks_msec() - _pausou > TRAVA_MS and nuvem.entrou():
			nuvem.sair()
			aviso_entrada = "O painel ficou fechado por um tempo: entre de novo."
			mostrar("entrada")
		_pausou = 0

