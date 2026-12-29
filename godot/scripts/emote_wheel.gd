## Roda de emotes (8 lugares em volta): na partida abre segurando o botão e escolhe soltando em cima do emote
## (soltar no meio cancela); no lobby abre tocando no próprio personagem e escolhe tocando. Só ícones e o nome.
## No saguão ela abre sempre no mesmo lugar: em volta do personagem (open com o centro dele). A roda da águia
## (open_aguia: aguia_gestos.gd, 4 lugares, só os equipados aparecem, com o nome embaixo) abre em volta da águia.
extends Control

const EM := preload("res://scripts/emotes.gd")
const AG := preload("res://scripts/aguia_gestos.gd")
const Nuvem := preload("res://scripts/nuvem.gd")
const YEL := Color(1.0, 0.79, 0.2)
const TEMA = preload("res://scripts/ui_tema.gd")      # só as cores (a roda é desenhada aqui; medidas iguais às de antes)
const RAD := 165.0
const RAD_AG := 118.0
const ANG_AG := [PI, 0.0, -PI * 0.5, PI * 0.5]   # roda da águia: esquerda, direita, em cima, embaixo
var center := Vector2.ZERO
var aguia := false             # roda da águia aberta (os ids são de aguia_gestos.gd)
var _rad := RAD
var _n := EM.SLOTS
var _aviso := ["SEM GESTOS", "Compre na LOJA > GESTOS"]
var pivot := Vector2.INF       # onde o dedo apertou o botão: a direção é contada a partir daqui (girar em volta do botão)
var slots: Array = []
var hi := -1
var on_pick: Callable          # (id)
var _tex := {}
var _font: Font
var _vazia := false            # a conta não tem nenhum gesto: aviso no meio de onde comprar
var _sb_aviso: StyleBox

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_font = Game.font_title

func open(at: Vector2, from := Vector2.INF) -> void:
	aguia = false
	_rad = RAD
	_n = EM.SLOTS
	pivot = from
	slots = EM.wheel()
	_vazia = EM.owned().is_empty()
	_aviso = ["SEM GESTOS", "Compre na LOJA > GESTOS"]
	_abrir(at)

## a roda da águia (no saguão, tocando nela): os gestos equipados no Inventário > PET, em volta dela
func open_aguia(at: Vector2) -> void:
	aguia = true
	_rad = RAD_AG
	_n = AG.SLOTS
	pivot = Vector2.INF
	slots = AG.roda()
	_vazia = AG.owned().is_empty() or slots.filter(func(x): return String(x) != "").is_empty()
	_aviso = ["SEM GESTOS DA ÁGUIA", "Compre na LOJA > GESTOS"] if AG.owned().is_empty() else ["RODA DA ÁGUIA VAZIA", "Equipe no Inventário > PET"]
	_abrir(at)

func _abrir(at: Vector2) -> void:
	Nuvem.limpar_avisos(self)          # aviso do Inventário que ainda estava na tela não fica por cima da roda
	var vs := get_viewport_rect().size
	var m := _rad + 70.0
	center = Vector2(clampf(at.x, m, maxf(m, vs.x - m)), clampf(at.y, m, maxf(m, vs.y - m)))
	hi = -1
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)
	queue_redraw()

func close() -> void:
	visible = false
	hi = -1

func _ang(i: int) -> float:
	if aguia:
		return float(ANG_AG[i % ANG_AG.size()])
	return -PI * 0.5 + TAU * float(i) / float(_n)

func _slot_pos(i: int) -> Vector2:
	var a := _ang(i)
	return center + Vector2(cos(a), sin(a)) * _rad

## dedo/ponteiro em "p": acende o lugar apontado (o de ângulo mais perto)
func point(p: Vector2) -> void:
	var d := p - (center if pivot == Vector2.INF else pivot)
	var h := -1
	if d.length() > ((40.0 if aguia else 55.0) if pivot == Vector2.INF else 26.0):
		var a := atan2(d.y, d.x)
		var melhor := INF
		for i in _n:
			var dif := absf(wrapf(a - _ang(i), -PI, PI))
			if dif < melhor:
				melhor = dif
				h = i
	if h != hi:
		hi = h
		queue_redraw()

## soltou/tocou em "p": escolhe (ou cancela no meio / lugar vazio)
func pick(p: Vector2) -> String:
	point(p)
	var id := ""
	if hi >= 0 and hi < slots.size():
		id = String(slots[hi])
	close()
	if id != "" and on_pick.is_valid():
		on_pick.call(id)
	return id

func _icon(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path)
	return _tex[path]

func _draw() -> void:
	if not visible:
		return
	var LST: Dictionary = AG.LIST if aguia else EM.LIST
	var r_fora := _rad + 62.0
	# fundo grafite; na roda da águia é um anel (o meio fica livre para a águia, que está ali embaixo, aparecer)
	if aguia:
		var r_dentro := _rad - 56.0
		draw_arc(center, (r_fora + r_dentro) * 0.5, 0, TAU, 96, Color(TEMA.GRAFITE, 0.66), r_fora - r_dentro, false)
		draw_arc(center, r_dentro, 0, TAU, 72, Color(TEMA.METAL, 0.3), 1.5, true)
	else:
		draw_circle(center, r_fora, Color(TEMA.GRAFITE, 0.74))
	# setor apontado: faixa clara atrás do lugar e o trecho aceso no anel de fora
	var meio := (PI * 0.25) if aguia else (PI / float(_n))
	if hi >= 0 and not _vazia:
		var ah := _ang(hi)
		draw_arc(center, _rad, ah - meio + 0.04, ah + meio - 0.04, 32, Color(TEMA.VERDE_CLARO, 0.1), 112.0, false)
	# anel de fora metálico com as divisões entre os lugares
	draw_arc(center, r_fora, 0, TAU, 96, Color(TEMA.METAL_CLARO, 0.42), 2.0, true)
	draw_arc(center, r_fora - 7.0, 0, TAU, 96, Color(TEMA.METAL, 0.2), 1.0, true)
	for k in (4 if aguia else _n):
		var ad := (PI * 0.25 + PI * 0.5 * float(k)) if aguia else (_ang(k) + meio)
		var dv := Vector2(cos(ad), sin(ad))
		draw_line(center + dv * (r_fora - 14.0), center + dv * (r_fora - 1.0), Color(TEMA.METAL_CLARO, 0.5), 2.0, true)
	if hi >= 0 and not _vazia:
		var ah2 := _ang(hi)
		draw_arc(center, r_fora - 3.0, ah2 - meio + 0.06, ah2 + meio - 0.06, 32, TEMA.VERDE_CLARO, 4.0, true)
	if not _vazia:
		# roda da águia: o meio fica quase transparente para a águia (que está ali embaixo) aparecer
		draw_circle(center, 24.0 if aguia else 50.0, Color(TEMA.GRAFITE, 0.3 if aguia else 0.85))
		draw_arc(center, 24.0 if aguia else 50.0, 0, TAU, 48, Color(TEMA.METAL, 0.35), 1.5, true)
	for i in _n:
		var p := _slot_pos(i)
		var on := i == hi
		var id := String(slots[i]) if i < slots.size() else ""
		if aguia and id == "" and not on:
			continue                       # roda da águia: o lugar vazio não aparece
		if on:
			draw_circle(p, 46.0, Color(TEMA.VERDE, 0.94))
			draw_arc(p, 50.0, 0, TAU, 48, Color(TEMA.VERDE_CLARO, 0.3), 4.0, true)
			draw_arc(p, 46.0, 0, TAU, 48, TEMA.VERDE_CLARO, 3.0, true)
		else:
			draw_circle(p, 46.0, Color(TEMA.GRAFITE_2, 0.9) if id != "" else Color(TEMA.GRAFITE_2, 0.55))
			draw_arc(p, 46.0, 0, TAU, 48, Color(TEMA.METAL_CLARO, 0.5) if id != "" else Color(TEMA.METAL, 0.28), 2.0, true)
		if id != "" and LST.has(id):
			var t := _icon(String(LST[id].icon))
			if t:
				# sombra embaixo do ícone: lê em qualquer fundo
				draw_texture_rect(t, Rect2(p - Vector2(34, 32), Vector2(68, 68)), false, Color(0, 0, 0, 0.5))
				draw_texture_rect(t, Rect2(p - Vector2(34, 34), Vector2(68, 68)), false)
			if aguia:
				# o nome embaixo do ícone (são poucos)
				var nm0: String = Game.t(String(LST[id].name))
				var fs0 := 17
				while fs0 > 12 and _font.get_string_size(nm0, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0).x > 150.0:
					fs0 -= 1
				var w0 := _font.get_string_size(nm0, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0).x
				var q := p + Vector2(-w0 * 0.5, 46.0 + 20.0)
				draw_string(_font, q + Vector2(1.5, 1.5), nm0, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0, Color(0, 0, 0, 0.85))
				draw_string(_font, q, nm0, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0, TEMA.VERDE_CLARO if on else TEMA.TEXTO)
	if _vazia:
		_aviso_vazia()
		return
	# nome do emote apontado, no meio (a roda da águia já mostra o nome embaixo de cada um)
	if not aguia and hi >= 0 and hi < slots.size() and String(slots[hi]) != "" and LST.has(String(slots[hi])):
		var nm: String = Game.t(LST[String(slots[hi])].name)
		var w := _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(_font, center + Vector2(-w * 0.5, 9.5), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0, 0, 0, 0.7))
		draw_string(_font, center + Vector2(-w * 0.5, 8), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, TEMA.TEXTO)
	else:
		draw_arc(center, 14.0, 0, TAU, 24, Color(TEMA.METAL_CLARO, 0.65), 2.0, true)
		draw_line(center - Vector2(9, 9), center + Vector2(9, 9), Color(TEMA.METAL_CLARO, 0.65), 2.0)

## sem nenhum gesto: no meio da roda, onde comprar
func _aviso_vazia() -> void:
	if _sb_aviso == null:
		_sb_aviso = TEMA.caixa_painel("elevado", {"chanfros": [12, 0, 12, 0], "faixa_lado": SIDE_TOP, "faixa": 2.0,
			"cor_faixa": TEMA.VERDE_CLARO, "margens": [0, 0]})
	var r := Rect2(center - Vector2(112, 40), Vector2(224, 80))
	_sb_aviso.draw(get_canvas_item(), r)
	var l1: String = Game.t(String(_aviso[0]))
	var l2: String = Game.t(String(_aviso[1]))
	var f1 := 24
	while f1 > 14 and _font.get_string_size(l1, HORIZONTAL_ALIGNMENT_LEFT, -1, f1).x > 206.0:
		f1 -= 1
	var w1 := _font.get_string_size(l1, HORIZONTAL_ALIGNMENT_LEFT, -1, f1).x
	draw_string(_font, center + Vector2(-w1 * 0.5, -6), l1, HORIZONTAL_ALIGNMENT_LEFT, -1, f1, TEMA.VERDE_CLARO)
	var fs := 16
	while fs > 11 and _font.get_string_size(l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 206.0:
		fs -= 1
	var w2 := _font.get_string_size(l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, center + Vector2(-w2 * 0.5, 22), l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TEMA.TEXTO_2)
