## SONS DOS BOTÕES (saguão, telas, janelas e menus; os botões do HUD da partida não têm som).
## Cada tipo de botão tem o seu som, feito de gravações reais de licença livre CC0 (interruptores, trava de metal,
## ferrolho de fuzil, moedas, madeira e tecido; a lista está em tools/fontes_sons/LICENCAS.txt), tratadas em
## tools/gen_sons_botoes.py -> assets/sfx/ui/btn_*.ogg:
##   toque     a maioria dos botões: interruptor firme e curto
##   aba       trocar de aba ou de seção: estalo mais leve
##   abrir     abrir uma tela ou janela: ar de tecido subindo e o estalo
##   fechar    fechar, voltar, cancelar: estalo mais grave e o ar descendo
##   config    a engrenagem das Configurações (saguão): catraca de três dentes
##   confirmar confirmar, equipar, escolher, pronto: aperto e trava de metal
##   iniciar   INICIAR a partida: alavanca de manejo de um fuzil puxada e solta
##   comprar   compra feita: moedas
##   negado    não deu (falta dinheiro, mapa ou nível; equipe ainda não está pronta): duas batidas abafadas
##   premio    coletar prêmio: brilho das moedas, a bolsa caindo e as moedas
## Os botões feitos por DZUI.hit (ui.gd) tocam sozinhos o som do tipo deles, ANTES da ação (a ação pode montar
## uma tela inteira e o som não espera por isso). O resultado de uma ação (comprar, negado, premio) é pedido por
## quem sabe o resultado (DZUI.som) e corta o toque do mesmo aperto, que acabou de começar.
## Volume FIXO (não tem barra nas Configurações): o barramento "Interface" fica em 0 dB e cada som tem o seu
## volume na tabela. Para o botão aparecer mesmo com a música no máximo sem precisar ser alto, a música abaixa
## um pouco por um instante quando um botão toca (só com a música acima da metade; quanto mais alta, mais abaixa).
## Fica vivo o jogo todo (criado em Game.init).
extends Node

## [arquivo, volume (dB, já igualado pelo que o alto-falante do celular toca), variação do tom a cada toque,
##  quanto a música abaixa (dB, com a música no máximo)]
const SONS := {
	"toque": ["res://assets/sfx/ui/btn_toque.ogg", -1.7, 0.03, -6.0],
	"aba": ["res://assets/sfx/ui/btn_aba.ogg", -0.3, 0.03, -6.0],
	"abrir": ["res://assets/sfx/ui/btn_abrir.ogg", -2.1, 0.02, -6.0],
	"fechar": ["res://assets/sfx/ui/btn_fechar.ogg", -2.1, 0.02, -6.0],
	"config": ["res://assets/sfx/ui/btn_config.ogg", -3.4, 0.0, -6.0],
	"confirmar": ["res://assets/sfx/ui/btn_confirmar.ogg", -2.4, 0.0, -6.0],
	"iniciar": ["res://assets/sfx/ui/btn_iniciar.ogg", -4.3, 0.0, -8.0],
	"comprar": ["res://assets/sfx/ui/btn_comprar.ogg", -1.8, 0.0, -6.0],
	"negado": ["res://assets/sfx/ui/btn_negado.ogg", -1.4, 0.0, -6.0],
	"premio": ["res://assets/sfx/ui/btn_premio.ogg", -0.4, 0.0, -7.0],
}
## sons que contam o resultado do aperto (cortam o toque que acabou de sair)
const RESULTADO := ["comprar", "negado", "premio", "iniciar"]
const BUS := &"Interface"
const MUSICA := &"Musica"
const SEGURA := 0.07            # s que a música fica abaixada antes de voltar
const VOLTA := 22.0             # dB por segundo na volta da música

static var _eu: Node = null
static var contagem := {}       # testes: quantas vezes cada som tocou
var _tocador := {}
var _ult_tipo := ""
var _ult_ms := -100000
var _ult_p: AudioStreamPlayer = null
var _abaixa: AudioEffectAmplify = null
var _duck := 0.0                # quanto a música está abaixada agora (dB, <= 0)
var _duck0 := 0.0               # quanto ela abaixou no último toque (dB, <= 0)
var _t_duck := 0                # quando foi esse toque (µs do relógio: um quadro lento não estica a volta)

func _ready() -> void:
	_eu = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	# a música antes da interface: o barramento de índice maior é misturado primeiro
	_barramento(MUSICA)
	_barramento(BUS)
	volume()
	var mi := AudioServer.get_bus_index(MUSICA)
	for e in AudioServer.get_bus_effect_count(mi):
		if AudioServer.get_bus_effect(mi, e) is AudioEffectAmplify:
			_abaixa = AudioServer.get_bus_effect(mi, e)
	if _abaixa == null:
		_abaixa = AudioEffectAmplify.new()
		AudioServer.add_bus_effect(mi, _abaixa)
	_abaixa.volume_db = 0.0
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

func _barramento(nome: StringName) -> void:
	if AudioServer.get_bus_index(nome) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, nome)
		AudioServer.set_bus_send(i, &"Master")

func _exit_tree() -> void:
	if _eu == self:
		_eu = null
	if _abaixa != null:
		_abaixa.volume_db = 0.0

func _process(_delta: float) -> void:
	if _duck >= 0.0:
		return
	var t := float(Time.get_ticks_usec() - _t_duck) / 1000000.0
	_duck = minf(0.0, _duck0 + maxf(0.0, t - SEGURA) * VOLTA)
	if _abaixa != null:
		_abaixa.volume_db = _duck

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
	_abaixar(float(SONS[tipo][3]))
	_ult_tipo = tipo
	_ult_ms = agora
	_ult_p = p

## abaixa a música junto com o som (no mesmo pedaço de áudio em que o som começa) e ela volta sozinha
func _abaixar(maximo_db: float) -> void:
	if _abaixa == null:
		return
	var m := clampf(float(Game.settings.get("music", 70)) / 100.0, 0.0, 1.0)
	var d := maximo_db * clampf((m - 0.5) / 0.5, 0.0, 1.0)
	if d >= 0.0:
		return
	_duck = minf(_duck, d)
	_duck0 = _duck
	_t_duck = Time.get_ticks_usec()
	_abaixa.volume_db = _duck

## volume fixo: o barramento da interface sempre em 0 dB e ligado
static func volume() -> void:
	var i := AudioServer.get_bus_index(BUS)
	if i < 0:
		return
	AudioServer.set_bus_volume_db(i, 0.0)
	AudioServer.set_bus_mute(i, false)
