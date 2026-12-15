## SONS DOS BOTÕES (saguão, telas, janelas e menus; os botões do HUD da partida não têm som).
## Cada tipo de botão tem o seu som, feito do zero em código (tools/gen_sons_botoes.py -> assets/sfx/ui/btn_*.ogg):
##   toque     a maioria dos botões: estalo duplo de uma chave de metal
##   aba       trocar de aba ou de seção
##   abrir     abrir uma tela ou janela
##   fechar    fechar, voltar, cancelar
##   confirmar confirmar, equipar, escolher, pronto
##   iniciar   INICIAR a partida (alavanca de manejo e o ferrolho batendo)
##   comprar   compra feita
##   negado    não deu (falta dinheiro, mapa ou nível; equipe ainda não está pronta)
##   premio    coletar prêmio
## Os botões feitos por DZUI.hit (ui.gd) tocam sozinhos o som do tipo deles, ANTES da ação (a ação pode montar
## uma tela inteira e o som não espera por isso). O resultado de uma ação (comprar, negado, premio) é pedido por
## quem sabe o resultado (DZUI.som) e corta o toque do mesmo aperto, que acabou de começar.
## Toca no barramento "Interface": volume em Configurações > Gráficos e Som > Sons dos botões (som_ui, 0 a 100).
## Fica vivo o jogo todo (criado em Game.init).
extends Node

## [arquivo, volume (dB, já igualado pelo que o alto-falante do celular toca), variação do tom a cada toque]
const SONS := {
	"toque": ["res://assets/sfx/ui/btn_toque.ogg", -6.7, 0.04],
	"aba": ["res://assets/sfx/ui/btn_aba.ogg", -9.8, 0.03],
	"abrir": ["res://assets/sfx/ui/btn_abrir.ogg", -7.2, 0.02],
	"fechar": ["res://assets/sfx/ui/btn_fechar.ogg", -6.7, 0.02],
	"confirmar": ["res://assets/sfx/ui/btn_confirmar.ogg", -7.1, 0.0],
	"iniciar": ["res://assets/sfx/ui/btn_iniciar.ogg", -5.6, 0.0],
	"comprar": ["res://assets/sfx/ui/btn_comprar.ogg", -12.1, 0.0],
	"negado": ["res://assets/sfx/ui/btn_negado.ogg", -8.5, 0.0],
	"premio": ["res://assets/sfx/ui/btn_premio.ogg", -9.2, 0.0],
}
## sons que contam o resultado do aperto (cortam o toque que acabou de sair)
const RESULTADO := ["comprar", "negado", "premio", "iniciar"]
const BUS := &"Interface"
const PADRAO := 80              # volume padrão (Configurações)

static var _eu: Node = null
static var contagem := {}       # testes: quantas vezes cada som tocou
var _tocador := {}
var _ult_tipo := ""
var _ult_ms := -100000
var _ult_p: AudioStreamPlayer = null

func _ready() -> void:
	_eu = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, &"Master")
	volume()
	for k in SONS:
		var st = load(String(SONS[k][0]))
		if st == null:
			continue
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = BUS
		p.volume_db = float(SONS[k][1])
		p.max_polyphony = 3
		add_child(p)
		_tocador[k] = p

func _exit_tree() -> void:
	if _eu == self:
		_eu = null

## toca o som do tipo (sem nada: o toque comum; "" não toca nada)
static func tocar(tipo := "toque") -> void:
	if tipo == "":
		return
	contagem[tipo] = int(contagem.get(tipo, 0)) + 1
	if _eu != null and is_instance_valid(_eu):
		_eu._tocar(tipo)

func _tocar(tipo: String) -> void:
	var p: AudioStreamPlayer = _tocador.get(tipo)
	if p == null:
		tipo = "toque"
		p = _tocador.get(tipo)
		if p == null:
			return
	var agora := Time.get_ticks_msec()
	if tipo == _ult_tipo and agora - _ult_ms < 60:
		return                                  # o mesmo aperto chegou duas vezes (botão dentro de botão)
	if tipo in RESULTADO and agora - _ult_ms < 150 and not (_ult_tipo in RESULTADO) and is_instance_valid(_ult_p):
		_ult_p.stop()                           # o resultado fala pelo aperto que acabou de soar
	var v := float(SONS[tipo][2])
	p.pitch_scale = 1.0 + randf_range(-v, v) if v > 0.0 else 1.0
	p.play()
	_ult_tipo = tipo
	_ult_ms = agora
	_ult_p = p

## volume das configurações (0 a 100) no barramento da interface
static func volume() -> void:
	var i := AudioServer.get_bus_index(BUS)
	if i < 0:
		return
	var v := clampf(float(Game.settings.get("som_ui", PADRAO)) / 100.0, 0.0, 1.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)
