## TELA DE CARREGAMENTO da partida: a arte do modo (load_br, load_ranq, load_sq, load_du, load_tr, load_ilha; sem ela,
## uma das capas load0..3 sorteada) com a interface de carregamento (carga_ui.gd: CARREGANDO..., barra vermelha,
## porcentagem, mapa · modo e uma dica).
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
const ILHA_CENA := "res://assets/ilha/ilha.scn"   # o cenário da ilha: vem junto em segundo plano (espera.gd usa)
const KEEP = preload("res://scripts/keep.gd")
const CARGA_UI := preload("res://scripts/carga_ui.gd")
var ui: Control              # interface do carregamento (carga_ui.gd)
const MONTA_MS := 8.0           # ms por quadro montando os blocos do mapa (a tela continua lisa)
var island := false          # Battle Royale: primeiro a ilha de espera (a partida continua carregando por trás)
var visit := false           # Treinamento > Ilha de Passeio: só a ilha, para passear (nenhuma partida por trás)
var shown := 0.0

func _ready() -> void:
	Game.init()
	load("res://scripts/memoria.gd").parar_partida()    # o que ficou carregando sem dono volta a ser desta tela
	var bx = load("res://scripts/baixar.gd")
	bx.pausar(true)                   # na partida não baixa nada (a internet e o processador ficam para o jogo)
	visit = Game.island_visit()
	# mapa da partida (Ilha ou Deserto Rubro, mapa_perfil.gd): os blocos pedidos aqui são os dele
	var PERFIL = load("res://scripts/mapa_perfil.gd")
	PERFIL.definir()
	# o mapa da partida não está no celular (não baixou ainda): volta para o saguão (lá aparece o aviso). O pacote vem do
	# perfil (o mapa da partida da equipe, que vale mais que o escolhido aqui); o treino e o mapa próprio do Contra
	# Squad vêm no APK
	var mp: String = "" if visit or Game.sel.tab == "tr" else String(PERFIL.pacote())
	if mp != "" and not bx.ok(mp):
		set_process(false)
		Game.go_lobby()
		return
	island = visit or (Game.sel.tab == "br" and not Game.sel.has("island_done"))
	Game.sel.erase("island_done")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = load(_arte())
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	ui = CARGA_UI.new()
	add_child(ui)
	var partes := PackedStringArray([Game.tu(String(Game.sel.map))])
	for p in Game.mode_line().split(" · "):
		partes.append(Game.tu(p))
	ui.info("  ·  ".join(partes))
	ui.dica(TIPS[randi() % TIPS.size()])
	if not visit:
		pede(SCENE)
		KEEP.request()
	if island:
		pede(ISLAND)
		pede(ILHA_CENA)
	if Game.sel.tab != "tr":          # o campo de treino não usa os blocos da ilha
		for tp in DZMap.tile_paths():
			pede(tp)

## pede em segundo plano só o que ainda não está sendo lido. A ilha de espera volta para esta tela com a partida e o
## mapa já carregando: pedir de novo deixava um pedido a mais sem ninguém para buscar, e a partida e o mapa inteiro
## ficavam presos na memória depois da partida (até no saguão)
static func pede(p: String) -> void:
	var st := ResourceLoader.load_threaded_get_status(p)
	if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS and st != ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_request(p)

func _process(dt: float) -> void:
	if island:
		var ip := []
		var ist := ResourceLoader.load_threaded_get_status(ISLAND, ip)
		# o cenário (a maior parte): se falhar em segundo plano, a ilha lê na hora (espera.gd)
		var cp := []
		var c_ok := ResourceLoader.load_threaded_get_status(ILHA_CENA, cp) != ResourceLoader.THREAD_LOAD_IN_PROGRESS
		var p_ilha: float = ip[0] if ip.size() > 0 else 0.0
		var p_cena: float = 1.0 if c_ok else (cp[0] if cp.size() > 0 else 0.0)
		shown = move_toward(shown, 0.3 + 0.7 * (p_ilha * 0.25 + p_cena * 0.75), dt * 1.5)
		ui.valor(shown)
		if ist == ResourceLoader.THREAD_LOAD_LOADED and c_ok and shown >= 0.999:
			set_process(false)
			get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(ISLAND))
		elif ist == ResourceLoader.THREAD_LOAD_FAILED or ist == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			set_process(false)
			get_tree().change_scene_to_file(ISLAND)
		return
	var prog := []
	var st := ResourceLoader.load_threaded_get_status(SCENE, prog)
	var target: float = (prog[0] if prog.size() > 0 else 0.0) * 0.2
	# blocos do mapa: carregados em segundo plano e montados aqui, poucos por quadro (DZMap.preparar); a partida só
	# coloca no mundo o que já está montado (antes montava o mapa inteiro no primeiro quadro)
	var paths := DZMap.tile_paths() if Game.sel.tab != "tr" else []
	var done := 0.0
	var all := true
	for tp in paths:
		if DZMap.prontos.has(tp):
			done += 1.0
			continue
		var pp := []
		var s2 := ResourceLoader.load_threaded_get_status(tp, pp)
		done += 1.0 if s2 == ResourceLoader.THREAD_LOAD_LOADED else (pp[0] if pp.size() > 0 else 0.0)
		if s2 == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			all = false
	if paths.size() > 0:
		var feitos := DZMap.preparar(MONTA_MS)
		if feitos < paths.size():
			all = false
		target += 0.72 * (done + feitos) / (2.0 * paths.size())
	# sons, ícones e o resto que a partida usa (keep.gd): tudo pronto antes de entrar
	var kd := KEEP.collect()
	target += 0.06 * kd
	if kd < 1.0:
		all = false
	if st == ResourceLoader.THREAD_LOAD_LOADED and all:
		target = 1.0
	shown = move_toward(shown, target, dt * 0.9)
	ui.valor(shown)
	if st == ResourceLoader.THREAD_LOAD_LOADED and all and shown >= 0.999:
		set_process(false)
		_cover()
		get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(SCENE))
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		set_process(false)
		_cover()
		get_tree().change_scene_to_file(SCENE)

## arte do carregamento do modo; enquanto o modo não tiver a sua, uma das capas sorteada
func _arte() -> String:
	var n := "load_" + String(Game.sel.tab)
	if visit:
		n = "load_ilha"
	elif Game.sel.tab == "br" and Game.sel.ranked:
		n = "load_ranq"
	elif Game.sel.tab == "sq" and load("res://scripts/mapa_perfil.gd").cs1():
		n = "load_sq_cs1"                 # mapa próprio do Contra Squad
	var p := "res://assets/ui/" + n + ".jpg"
	if ResourceLoader.exists(p):
		return p
	return "res://assets/ui/" + IMGS[randi() % IMGS.size()] + ".jpg"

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
