extends Node
## Listas que rolam passando o dedo em cima dos itens, em todas as telas.
##
## Os itens das listas (cartões, painéis e botões) seguravam o toque só para eles, então a
## lista (ScrollContainer) só rolava arrastando a barrinha fina do lado. Aqui cada item que
## está dentro de uma lista passa o toque para a lista também: um toque curto continua
## apertando o botão e, se o dedo anda, a lista rola (o próprio Godot cancela o aperto do
## botão quando a lista começa a rolar, então arrastar não compra nem abre nada).
## Fica ligado o jogo todo (criado em Game.init) e pega sozinho as telas novas (node_added).

## quanto o dedo anda (em pontos da tela de 1280x720) antes de a lista rolar:
## um toque com o dedo tremendo um pouco ainda aperta o botão
const ZONA := 14

## controles que precisam do toque só para eles (arrastar neles é mexer neles, não rolar a lista)
const SEGURAM := ["Slider", "ScrollBar", "SpinBox", "LineEdit", "TextEdit", "ItemList", "Tree",
	"GraphEdit", "TabBar", "ColorPicker"]

var _fila: Array = []
var _marcado := false

func _ready() -> void:
	get_tree().node_added.connect(_novo)
	_fila.append_array(get_tree().root.find_children("*", "Control", true, false))
	_marcar()

func _novo(n: Node) -> void:
	if n is Control:
		_fila.append(n)
		if not _marcado:
			_marcar()

func _marcar() -> void:
	_marcado = true
	_tratar_fila.call_deferred()

## no fim do quadro: a tela que acabou de ser montada já está com tudo no lugar
func _tratar_fila() -> void:
	_marcado = false
	var f := _fila
	_fila = []
	for n in f:
		if is_instance_valid(n) and (n as Control).is_inside_tree():
			tratar(n)

static func tratar(c: Control) -> void:
	if c is ScrollContainer:
		_lista(c)
		return
	if c.mouse_filter != Control.MOUSE_FILTER_STOP or c.has_meta("sem_arrastar"):
		return
	for k in SEGURAM:
		if c.is_class(k):
			return
	if not c.gui_input.get_connections().is_empty():
		return      # quem trata o toque por conta própria continua com ele só para si
	if dentro(c) != null:
		c.mouse_filter = Control.MOUSE_FILTER_PASS

static func _lista(sc: ScrollContainer) -> void:
	if sc.mouse_filter == Control.MOUSE_FILTER_IGNORE or sc.has_meta("sem_arrastar"):
		return
	if sc.scroll_deadzone == 0:
		sc.scroll_deadzone = ZONA
	# a lista segura o toque (não vaza para o que está atrás dela); lista dentro de lista
	# passa para a de fora o arrasto que ela não usa (o outro sentido, ou quando chega no fim)
	sc.mouse_filter = Control.MOUSE_FILTER_PASS if dentro(sc) != null else Control.MOUSE_FILTER_STOP

## a lista em que o controle está; null se não estiver numa lista que rola com o dedo, ou se
## estiver dentro de um botão (aí continua segurando o toque, para não apertar os dois botões)
static func dentro(c: Control) -> ScrollContainer:
	var p := c.get_parent()
	while p is Control:
		if p is ScrollContainer:
			return null if (p as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE else p
		if p is BaseButton or (p as Control).top_level:
			return null
		p = p.get_parent()
	return null
