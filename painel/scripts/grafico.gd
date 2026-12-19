## GRÁFICO DE BARRAS por dia (estatísticas). Uma série = barras simples; duas = lado a lado ou empilhadas.
## Tocar numa barra mostra o dia e os números.
extends Control

const UI = preload("res://scripts/ui.gd")

var series: Array = []            # [{"nome", "cor", "valores": [int por dia]}]
var rotulos: Array = []           # "19/12" por dia
var empilhar := false
var sel := -1                     # barra tocada

const ESQ := 42.0
const BAIXO := 26.0
const CIMA := 12.0
const DIR := 6.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	resized.connect(queue_redraw)


func dados(s: Array, r: Array, emp := false) -> void:
	series = s
	rotulos = r
	empilhar = emp
	sel = -1
	queue_redraw()


func _n() -> int:
	return rotulos.size()


func _maximo() -> int:
	var m := 0
	for i in _n():
		var soma := 0
		for s in series:
			var v := int((s.valores as Array)[i]) if i < (s.valores as Array).size() else 0
			if empilhar:
				soma += v
			else:
				soma = maxi(soma, v)
		m = maxi(m, soma)
	return m


## topo "redondo" do eixo (1, 2, 5, 10, 20, 50...)
static func _topo(m: int) -> int:
	if m <= 4:
		return 4
	var p := 1
	while p * 10 < m:
		p *= 10
	for k in [1, 2, 4, 5, 10]:
		if k * p >= m:
			return k * p
	return 10 * p


func _gui_input(ev: InputEvent) -> void:
	var toque := (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and
		(ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	if toque and _n() > 0:
		var x := (ev as InputEventMouseButton).position.x
		var w := size.x - ESQ - DIR
		var i := int(floor((x - ESQ) / (w / _n())))
		sel = -1 if i < 0 or i >= _n() or i == sel else i
		queue_redraw()


func _draw() -> void:
	var f := UI.fonte(500)
	var n := _n()
	var w := size.x - ESQ - DIR
	var h := size.y - CIMA - BAIXO
	if n == 0 or w <= 10 or h <= 10:
		return
	var topo := _topo(_maximo())
	# linhas de fundo e números do eixo
	for k in 3:
		var v := topo * k / 2
		var y := CIMA + h - h * k / 2.0
		draw_line(Vector2(ESQ, y), Vector2(ESQ + w, y), Color(1, 1, 1, 0.07 if k > 0 else 0.16), 1.0)
		draw_string(f, Vector2(0, y + 4), UI.num(v), HORIZONTAL_ALIGNMENT_RIGHT, ESQ - 8, 12, UI.TEXTO3)
	var slot := w / n
	if sel >= 0:
		draw_rect(Rect2(ESQ + sel * slot, CIMA, slot, h), Color(1, 1, 1, 0.05))
	# barras (2 px de espaço entre elas; ponta arredondada só em cima)
	var ns := series.size()
	var lado := not empilhar and ns > 1
	var bw := maxf(1.0, (slot - 2.0) / (ns if lado else 1))
	for i in n:
		var base := CIMA + h
		for si in ns:
			var s: Dictionary = series[si]
			var v := int((s.valores as Array)[i]) if i < (s.valores as Array).size() else 0
			if v <= 0:
				continue
			var bh := maxf(2.0, h * v / float(topo))
			var x := ESQ + i * slot + 1.0 + (si * bw if lado else 0.0)
			var y := (base - bh) if empilhar else (CIMA + h - bh)
			var ultimo := true
			if empilhar:
				for sj in range(si + 1, ns):
					if i < (series[sj].valores as Array).size() and int(series[sj].valores[i]) > 0:
						ultimo = false
			var r := Rect2(x, y, maxf(1.0, bw - (1.0 if lado else 0.0)), bh - (2.0 if empilhar and not ultimo else 0.0))
			var sb := StyleBoxFlat.new()
			sb.bg_color = s.cor if sel < 0 or sel == i else Color(s.cor, 0.45)
			if ultimo and r.size.x >= 6.0:
				sb.corner_radius_top_left = 3
				sb.corner_radius_top_right = 3
			draw_style_box(sb, r)
			if empilhar:
				base -= bh
	# dias embaixo (sem amontoar)
	var passo := maxi(1, ceili(n * 44.0 / w))
	for i in range(n - 1, -1, -passo):
		var cx := ESQ + i * slot + slot * 0.5
		draw_string(f, Vector2(cx - 30, size.y - 7), String(rotulos[i]), HORIZONTAL_ALIGNMENT_CENTER, 60, 12, UI.TEXTO3)
	if _maximo() == 0:
		draw_string(f, Vector2(ESQ, CIMA + h * 0.5), "Nada no período", HORIZONTAL_ALIGNMENT_CENTER, w, 15, UI.TEXTO3)
	# dia tocado: quadrinho com os números
	if sel >= 0 and sel < n:
		var linhas := [String(rotulos[sel])]
		var total := 0
		for s in series:
			var v := int((s.valores as Array)[sel]) if sel < (s.valores as Array).size() else 0
			total += v
			linhas.append("%s: %s" % [String(s.nome), UI.num(v)])
		if empilhar and series.size() > 1:
			linhas.append("Total: %s" % UI.num(total))
		var lw := 0.0
		for l in linhas:
			lw = maxf(lw, f.get_string_size(String(l), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
		var bwid := lw + 24.0
		var bh2 := 12.0 + linhas.size() * 19.0
		var bx := clampf(ESQ + sel * slot + slot * 0.5 - bwid * 0.5, 0.0, size.x - bwid)
		var by := CIMA
		var caixa := StyleBoxFlat.new()
		caixa.bg_color = Color("1f2127")
		caixa.border_color = UI.BORDA_CLARA
		caixa.set_border_width_all(1)
		caixa.set_corner_radius_all(6)
		draw_style_box(caixa, Rect2(bx, by, bwid, bh2))
		for li in linhas.size():
			var cor := UI.TEXTO if li == 0 else UI.TEXTO2
			var tx := bx + 12.0
			if li > 0 and li - 1 < series.size():
				draw_rect(Rect2(tx, by + 12.0 + li * 19.0 - 9.0, 8, 8), series[li - 1].cor)
				tx += 14.0
			draw_string(UI.fonte(700) if li == 0 else f, Vector2(tx, by + 10.0 + li * 19.0 + 9.0), String(linhas[li]),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, cor)
