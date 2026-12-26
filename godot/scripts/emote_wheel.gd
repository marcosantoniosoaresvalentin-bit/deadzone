## Roda de emotes (8 lugares em volta): na partida abre segurando o botão e escolhe soltando em cima do emote
## (soltar no meio cancela); no lobby abre tocando no próprio personagem e escolhe tocando. Só ícones e o nome.
## No saguão ela abre sempre no mesmo lugar: em volta do personagem (open com o centro dele). A roda da águia
## (open_aguia: aguia_gestos.gd, 4 lugares, só os equipados aparecem, com o nome embaixo) abre em volta da águia.
extends Control

const EM := preload("res://scripts/emotes.gd")
const AG := preload("res://scripts/aguia_gestos.gd")
const Nuvem := preload("res://scripts/nuvem.gd")
const YEL := Color(1.0, 0.79, 0.2)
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
var _sb_aviso: StyleBoxFlat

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
	draw_circle(center, _rad + 62.0, Color(0.03, 0.04, 0.06, 0.35 if aguia else 0.55))
	draw_arc(center, _rad + 62.0, 0, TAU, 72, Color(1, 1, 1, 0.12), 2.0, true)
	if not _vazia:
		# roda da águia: o meio fica quase transparente para a águia (que está ali embaixo) aparecer
		draw_circle(center, 24.0 if aguia else 50.0, Color(0.03, 0.04, 0.06, 0.3 if aguia else 0.8))
	for i in _n:
		var p := _slot_pos(i)
		var on := i == hi
		var id := String(slots[i]) if i < slots.size() else ""
		if aguia and id == "" and not on:
			continue                       # roda da águia: o lugar vazio não aparece
		draw_circle(p, 46.0, Color(YEL.r, YEL.g, YEL.b, 0.9) if on else Color(1, 1, 1, 0.08))
		draw_arc(p, 46.0, 0, TAU, 40, Color(1, 1, 1, 0.5 if id != "" else 0.18), 2.0, true)
		if id != "" and LST.has(id):
			var t := _icon(String(LST[id].icon))
			if t:
				draw_texture_rect(t, Rect2(p - Vector2(34, 34), Vector2(68, 68)), false)
			if aguia:
				# o nome embaixo do ícone (são poucos)
				var nm0: String = Game.t(String(LST[id].name))
				var fs0 := 17
				while fs0 > 12 and _font.get_string_size(nm0, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0).x > 150.0:
					fs0 -= 1
				var w0 := _font.get_string_size(nm0, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0).x
				var q := p + Vector2(-w0 * 0.5, 46.0 + 20.0)
				draw_string(_font, q + Vector2(1.5, 1.5), nm0, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0, Color(0, 0, 0, 0.75))
				draw_string(_font, q, nm0, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0, YEL if on else Color.WHITE)
	if _vazia:
		_aviso_vazia()
		return
	# nome do emote apontado, no meio (a roda da águia já mostra o nome embaixo de cada um)
	if not aguia and hi >= 0 and hi < slots.size() and String(slots[hi]) != "" and LST.has(String(slots[hi])):
		var nm: String = Game.t(LST[String(slots[hi])].name)
		var w := _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(_font, center + Vector2(-w * 0.5, 8), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	else:
		draw_arc(center, 14.0, 0, TAU, 24, Color(1, 1, 1, 0.5), 2.0, true)
		draw_line(center - Vector2(9, 9), center + Vector2(9, 9), Color(1, 1, 1, 0.5), 2.0)

## sem nenhum gesto: no meio da roda, onde comprar
func _aviso_vazia() -> void:
	if _sb_aviso == null:
		_sb_aviso = StyleBoxFlat.new()
		_sb_aviso.bg_color = Color(0.03, 0.04, 0.06, 0.92)
		_sb_aviso.border_color = Color(YEL.r, YEL.g, YEL.b, 0.7)
		_sb_aviso.set_border_width_all(2)
		_sb_aviso.set_corner_radius_all(14)
	var r := Rect2(center - Vector2(112, 40), Vector2(224, 80))
	_sb_aviso.draw(get_canvas_item(), r)
	var l1: String = Game.t(String(_aviso[0]))
	var l2: String = Game.t(String(_aviso[1]))
	var f1 := 24
	while f1 > 14 and _font.get_string_size(l1, HORIZONTAL_ALIGNMENT_LEFT, -1, f1).x > 206.0:
		f1 -= 1
	var w1 := _font.get_string_size(l1, HORIZONTAL_ALIGNMENT_LEFT, -1, f1).x
	draw_string(_font, center + Vector2(-w1 * 0.5, -6), l1, HORIZONTAL_ALIGNMENT_LEFT, -1, f1, YEL)
	var fs := 16
	while fs > 11 and _font.get_string_size(l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 206.0:
		fs -= 1
	var w2 := _font.get_string_size(l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, center + Vector2(-w2 * 0.5, 22), l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.85))
