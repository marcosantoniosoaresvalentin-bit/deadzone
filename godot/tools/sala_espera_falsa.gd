## SALA DE ESPERA FALSA (só para testes das telas SALAS e CRIAR SALA): guarda o que recebeu e mostra uma
## faixa simples dizendo que abriu.
extends CanvasLayer

static var ultima: Node = null
static var abertas := 0

var net
var lobby
var ao_comecar: Callable
var pode_pronto: Callable
var pode_iniciar: Callable
var ct_ate := -1

func _init() -> void:
	ultima = self
	abertas += 1

func _ready() -> void:
	layer = 19
	var vs := get_viewport().get_visible_rect().size
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.04, 0.05)
	bg.size = vs
	add_child(bg)
	var l := Label.new()
	l.text = "SALA DE ESPERA (falsa)"
	l.position = Vector2(40, 40)
	l.add_theme_font_size_override("font_size", 40)
	add_child(l)
