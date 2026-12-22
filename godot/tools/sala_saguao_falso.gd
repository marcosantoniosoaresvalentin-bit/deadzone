## SAGUÃO FALSO (só para testes das telas SALAS e CRIAR SALA): o ui que as telas escondem, o _refresh e o
## _criar_sala, que abre o CRIAR SALA com a rede e a espera falsas (como o saguão de verdade faz).
extends Node

const Nuvem := preload("res://scripts/nuvem.gd")

var ui: Control
var social = null
var chat: Control
var refresh_n := 0
var criar_n := 0
var comecou_n := 0
var criar_tela: Node = null
var sem_cartao := false                 # true: o _criar_sala só avisa (como o saguão sem o Cartão Criar Sala)

func _ready() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(ui)
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.2, 0.3)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bg)
	chat = Control.new()
	chat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(chat)

func _refresh() -> void:
	refresh_n += 1

func _criar_sala(ate := -1) -> void:
	criar_n += 1
	if sem_cartao:
		Nuvem.aviso(self, "Sem cartão (saguão falso)")
		return
	var sc = load("res://scripts/sala_criar.gd").new()
	sc.lobby = self
	sc.ct_ate = ate
	sc.net_path = "res://tools/sala_net_falso.gd"
	sc.espera_path = "res://tools/sala_espera_falsa.gd"
	criar_tela = sc
	add_child(sc)

func _sala_comecou(_info: Dictionary) -> void:
	comecou_n += 1

func _sala_pode_pronto() -> String:
	return ""

func _sala_pode_iniciar() -> String:
	return ""
