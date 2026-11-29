## CARREGAMENTO DO JOGO (logo depois da verificação/instalação da atualização na tela de abertura):
## a arte do Deadzone em tela cheia, barra fina e porcentagem. Liga o estado do jogo (Game) e
## carrega o lobby em segundo plano; entra quando estiver pronto.
extends Control

var NEXT := "res://scenes/Lobby.tscn"
var bar: Panel
var pc: Label
var shown := 0.0
var t := 0.0

func _ready() -> void:
	Game.init()
	Game.music.call_deferred("loading")    # música da tela de carregamento
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--goto="):
			NEXT = a.substr(7)     # teste no computador: abre outra tela direto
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
	DZUI.label(self, "CARREGANDO", Vector2(vp.x - 260, vp.y - 44), 15, Color(1, 1, 1, 0.85), false, true)
	pc = DZUI.label(self, "0%", Vector2(vp.x - 100, vp.y - 44), 15, Color.WHITE, false, true)
	pc.size = Vector2(60, 22)
	pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var track := DZUI.panel(self, Vector2(0, vp.y - 6), Vector2(vp.x, 6), Color(1, 1, 1, 0.15), 0, Color(0, 0, 0, 0))
	bar = DZUI.panel(track, Vector2.ZERO, Vector2(0, 6), DZUI.YEL, 0, Color(0, 0, 0, 0))
	ResourceLoader.load_threaded_request(NEXT)

func _process(dt: float) -> void:
	t += dt
	var prog := []
	var st := ResourceLoader.load_threaded_get_status(NEXT, prog)
	var target: float = (prog[0] if prog.size() > 0 else 0.0) * 0.9
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		target = 1.0
	target = minf(target, t / 1.2)   # a arte fica pelo menos 1 s na tela
	shown = move_toward(shown, target, dt * 1.2)
	bar.size.x = get_viewport().get_visible_rect().size.x * shown
	pc.text = "%d%%" % int(shown * 100)
	if st == ResourceLoader.THREAD_LOAD_LOADED and shown >= 0.999:
		set_process(false)
		get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(NEXT))
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		set_process(false)
		get_tree().change_scene_to_file(NEXT)
