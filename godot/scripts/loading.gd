## TELA DE CARREGAMENTO da partida (como no jogo): imagem do mapa, logo, modo, dica e barra com porcentagem.
## Carrega a partida em segundo plano e entra quando estiver pronta.
extends Control

const IMGS := ["load0", "load1", "load2", "load3"]
const TIPS := ["Abaixe atrás de muros e carros para recarregar com segurança.",
	"A Ilha Zênite tem o melhor equipamento, mas é a mais disputada.",
	"Puxe o botão de tiro para cima perto do inimigo para dar capa.",
	"A zona de loot melhor aparece em amarelo no mapa.",
	"No avião, toque em Seguir para pular junto com o parceiro."]
const SCENE := "res://scenes/Match.tscn"
const ISLAND := "res://scenes/Espera.tscn"
const KEEP = preload("res://scripts/keep.gd")
var bar: Panel
var island := false          # Battle Royale: primeiro a ilha de espera (a partida continua carregando por trás)
var visit := false           # Treinamento > Ilha de Passeio: só a ilha, para passear (nenhuma partida por trás)
var pc: Label
var shown := 0.0

func _ready() -> void:
	Game.init()
	var bx = load("res://scripts/baixar.gd")
	bx.pausar(true)                   # na partida não baixa nada (a internet e o processador ficam para o jogo)
	visit = Game.island_visit()
	# o mapa da partida não está no celular (não baixou ainda): volta para o saguão (lá aparece o aviso)
	var mp: String = "" if visit else String(bx.mapa_de(String(Game.sel.tab)))
	if mp != "" and not bx.ok(mp):
		set_process(false)
		Game.go_lobby()
		return
	island = visit or (Game.sel.tab == "br" and not Game.sel.has("island_done"))
	Game.sel.erase("island_done")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/" + IMGS[randi() % IMGS.size()] + ".jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# faixa escura embaixo (estilo cinema) para o texto e a barra
	var gr := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0.8))
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gr.texture = gt
	gr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gr.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	gr.offset_top = -220
	add_child(gr)
	var vp := get_viewport().get_visible_rect().size
	var lg := HBoxContainer.new()
	lg.position = Vector2(40, vp.y - 150)
	lg.add_theme_constant_override("separation", 2)
	add_child(lg)
	DZUI.label(lg, "DEAD", Vector2.ZERO, 46, Color.WHITE, true)
	DZUI.label(lg, "ZONE", Vector2.ZERO, 46, DZUI.YEL, true)
	DZUI.label(self, Game.sel.map.to_upper() + "  ·  " + Game.mode_line().to_upper(), Vector2(44, vp.y - 88), 15, Color(0.9, 0.93, 0.95), false, true)
	var tip := DZUI.label(self, TIPS[randi() % TIPS.size()], Vector2(vp.x * 0.42, vp.y - 72), 16, Color(1, 1, 1, 0.9))
	tip.size = Vector2(vp.x * 0.58 - 40, 24)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var track := DZUI.panel(self, Vector2(0, vp.y - 6), Vector2(vp.x, 6), Color(1, 1, 1, 0.15), 0, Color(0, 0, 0, 0))
	bar = DZUI.panel(track, Vector2.ZERO, Vector2(0, 6), DZUI.YEL, 0, Color(0, 0, 0, 0))
	pc = DZUI.label(self, "0%", Vector2(vp.x - 100, vp.y - 40), 18, Color.WHITE, false, true)
	pc.size = Vector2(60, 24)
	pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if not visit:
		ResourceLoader.load_threaded_request(SCENE)
		KEEP.request()
	if island:
		ResourceLoader.load_threaded_request(ISLAND)
	if Game.sel.tab != "tr":          # o campo de treino não usa os blocos da ilha
		for tp in DZMap.tile_paths():
			ResourceLoader.load_threaded_request(tp)

func _process(dt: float) -> void:
	if island:
		var ip := []
		var ist := ResourceLoader.load_threaded_get_status(ISLAND, ip)
		shown = move_toward(shown, 0.3 + 0.7 * (ip[0] if ip.size() > 0 else 0.0), dt * 1.5)
		bar.size.x = get_viewport().get_visible_rect().size.x * shown
		pc.text = "%d%%" % int(shown * 100)
		if ist == ResourceLoader.THREAD_LOAD_LOADED and shown >= 0.999:
			set_process(false)
			get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(ISLAND))
		elif ist == ResourceLoader.THREAD_LOAD_FAILED or ist == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			set_process(false)
			get_tree().change_scene_to_file(ISLAND)
		return
	var prog := []
	var st := ResourceLoader.load_threaded_get_status(SCENE, prog)
	var target: float = (prog[0] if prog.size() > 0 else 0.0) * 0.2
	# blocos do mapa
	var paths := DZMap.tile_paths() if Game.sel.tab != "tr" else []
	var done := 0.0
	var all := true
	for tp in paths:
		var pp := []
		var s2 := ResourceLoader.load_threaded_get_status(tp, pp)
		done += 1.0 if s2 == ResourceLoader.THREAD_LOAD_LOADED else (pp[0] if pp.size() > 0 else 0.0)
		if s2 == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			all = false
	if paths.size() > 0:
		target += 0.72 * done / paths.size()
	# sons, ícones e o resto que a partida usa (keep.gd): tudo pronto antes de entrar
	var kd := KEEP.collect()
	target += 0.06 * kd
	if kd < 1.0:
		all = false
	if st == ResourceLoader.THREAD_LOAD_LOADED and all:
		target = 1.0
	shown = move_toward(shown, target, dt * 0.9)
	bar.size.x = get_viewport().get_visible_rect().size.x * shown
	pc.text = "%d%%" % int(shown * 100)
	if st == ResourceLoader.THREAD_LOAD_LOADED and all and shown >= 0.999:
		set_process(false)
		_cover()
		get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(SCENE))
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		set_process(false)
		_cover()
		get_tree().change_scene_to_file(SCENE)

## a tela de carregamento fica por cima até a partida montar tudo (avião, bots, HUD): sem ela aparecia por alguns
## segundos a cidade vista de cima, no meio da neblina, enquanto a partida terminava de montar. A partida tira
## a capa (uncover) quando o primeiro quadro já é o avião.
const COVER := "CapaCarregando"
func _cover() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 120
	cl.name = COVER
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	cl.add_child(c)
	get_tree().root.add_child(cl)
	for n in get_children():
		n.reparent(c, false)
	# se a partida não tirar (deu erro no meio), some sozinha (ligado direto na capa: se ela já saiu, a ligação
	# some junto e o relógio não chama nada)
	get_tree().create_timer(40.0).timeout.connect(cl.queue_free)

static func uncover() -> void:
	var cl: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null(COVER)
	if cl == null:
		return
	cl.name = COVER + "_saindo"
	var tw := cl.create_tween()
	tw.tween_property(cl.get_child(0), "modulate:a", 0.0, 0.22)
	tw.tween_callback(cl.queue_free)
