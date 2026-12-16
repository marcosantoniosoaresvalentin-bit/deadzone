## TROCA PARA O SAGUÃO (fim da partida, sair do treino, sair da ilha de espera, trocar de conta): a tela de
## carregamento aparece na hora, por cima de tudo; só depois a cena atual sai da memória (o engasgo de apagar a partida
## fica escondido atrás dela), o que só a partida usava é solto (memoria.gd) e o saguão carrega em segundo plano. A tela
## só some quando o saguão já está montado e desenhando. Antes o saguão era lido de uma vez com a partida ainda na
## memória: o jogo parava na última imagem da partida e as duas cenas ficavam juntas por um instante.
## Nó na raiz (Game.go_lobby), acima de qualquer cena; Volta.tscn é uma cena vazia de passagem.
extends CanvasLayer

const ALVO := "res://scenes/Lobby.tscn"
const VAZIA := "res://scenes/Volta.tscn"
const ARTE := "res://assets/ui/lobby_bg.jpg"
const CARGA_UI := preload("res://scripts/carga_ui.gd")
const MEM := preload("res://scripts/memoria.gd")
const MIN_T := 0.8              # s carregando: a barra não pisca
const QUADROS_SAGUAO := 4       # quadros do saguão desenhados por baixo antes de a tela sumir (os primeiros pesam)
const ESPERA_MAX := 8.0         # s esperando uma cena que não aparece (troca falhou): segue sem ela, a tela nunca fica presa

var tela: Control
var ui: Control
var fase := 0                   # 0 aparecendo · 1 soltando a cena · 2 carregando o saguão · 3 saguão montando · 4 saindo
var quadros := 0
var t := 0.0
var shown := 0.0
var _na_fase := 0.0             # s na fase atual
var _de := 0                    # cena que estava na tela quando a troca começou (id)

func _ready() -> void:
	layer = 90                  # abaixo do painel e dos avisos (overlay.gd)
	process_mode = Node.PROCESS_MODE_ALWAYS
	tela = Control.new()
	tela.set_anchors_preset(Control.PRESET_FULL_RECT)
	tela.mouse_filter = Control.MOUSE_FILTER_STOP     # nada por baixo recebe toque durante a troca
	add_child(tela)
	var bg := TextureRect.new()
	bg.texture = load(ARTE)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tela.add_child(bg)
	ui = CARGA_UI.new()
	tela.add_child(ui)
	var dicas: Array = load("res://scripts/loading.gd").TIPS
	ui.dica(dicas[randi() % dicas.size()])
	tela.modulate.a = 0.0
	create_tween().tween_property(tela, "modulate:a", 1.0, 0.12)

func _process(dt: float) -> void:
	quadros += 1
	_na_fase += dt
	var cs := get_tree().current_scene
	# outra troca de tela passou na frente desta (ex.: a conta voltou para o início): a tela sai sem segurar nada
	if fase >= 1 and fase <= 3 and _alheia(cs):
		if fase == 2:
			MEM.descartar(ALVO)      # o saguão pedido não tem mais dono
		_sair()
		return
	match fase:
		0:
			# a tela já está inteira na frente: agora a cena atual pode sair
			if tela.modulate.a >= 1.0 and quadros >= 2:
				_de = cs.get_instance_id() if cs != null else 0
				_soltar_capa()
				_fase(1)
				if get_tree().change_scene_to_file(VAZIA) != OK:
					_direto()
		1:
			if cs != null and cs.scene_file_path == VAZIA:
				_fase(2)
				MEM.para_saguao()
				ResourceLoader.load_threaded_request(ALVO)
			elif _na_fase > ESPERA_MAX:
				_direto()            # a cena de passagem não entrou: vai direto, como antes
		2:
			t += dt
			var prog := []
			var st := ResourceLoader.load_threaded_get_status(ALVO, prog)
			var alvo: float = prog[0] if prog.size() > 0 else 0.0
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				alvo = 1.0
			shown = move_toward(shown, minf(alvo, t / MIN_T), dt * 2.5)
			ui.valor(shown)
			if st == ResourceLoader.THREAD_LOAD_LOADED and shown >= 0.999:
				_fase(3)
				get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(ALVO))
			elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_direto()
		3:
			if (cs != null and cs.scene_file_path == ALVO and quadros > QUADROS_SAGUAO) or _na_fase > ESPERA_MAX:
				_sair()

func _fase(f: int) -> void:
	fase = f
	quadros = 0
	_na_fase = 0.0

## a capa da partida (loading.gd, camada 120, na raiz) só sai quando a partida termina de montar; saindo da
## partida antes disso ela ficava por cima do saguão (e da tela de carregamento seguinte) até o relógio de 40 s.
## Aqui esta tela já cobre tudo, então a capa pode sair.
func _soltar_capa() -> void:
	var nome := String(load("res://scripts/loading.gd").COVER)
	for n: String in [nome, nome + "_saindo"]:
		var capa := get_tree().root.get_node_or_null(NodePath(n))
		if capa != null:
			capa.queue_free()

## carrega o saguão de uma vez (reserva, como era antes)
func _direto() -> void:
	_fase(3)
	get_tree().change_scene_to_file(ALVO)

func _alheia(cs: Node) -> bool:
	return cs != null and cs.get_instance_id() != _de and cs.scene_file_path != VAZIA and cs.scene_file_path != ALVO

## a tela some e o nó sai da memória
func _sair() -> void:
	fase = 4
	var tw := create_tween()
	tw.tween_property(tela, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)
