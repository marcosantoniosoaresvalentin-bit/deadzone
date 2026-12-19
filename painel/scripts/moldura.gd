## MOLDURA do DZ Painel: placa escura de cantos cortados, borda fina, brilho vermelho nas quinas e listras "///".
## Desenhada em código (fica nítida em qualquer tela).
extends Control

var corte := 16.0                 # tamanho do corte das quinas
var cantos := [true, false, true, false]   # quinas cortadas: cima-esq, cima-dir, baixo-dir, baixo-esq
var cor_cima := Color("17191e")
var cor_baixo := Color("0f1013")
var cor_borda := Color("2c2f36")
var brilho := 0.0                 # 0..1: brilho vermelho nas quinas cortadas
var listras := false              # "///" vermelhas embaixo à direita
var faixa_cima := false           # linha vermelha em cima
var cor_destaque := Color("e21a1f")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	resized.connect(queue_redraw)


func pontos(margem := 0.0) -> PackedVector2Array:
	var w := size.x - margem
	var h := size.y - margem
	var m := margem
	var c := minf(corte, minf(size.x, size.y) * 0.45)
	var p := PackedVector2Array()
	if cantos[0]:
		p.append(Vector2(m, m + c)); p.append(Vector2(m + c, m))
	else:
		p.append(Vector2(m, m))
	if cantos[1]:
		p.append(Vector2(w - c, m)); p.append(Vector2(w, m + c))
	else:
		p.append(Vector2(w, m))
	if cantos[2]:
		p.append(Vector2(w, h - c)); p.append(Vector2(w - c, h))
	else:
		p.append(Vector2(w, h))
	if cantos[3]:
		p.append(Vector2(m + c, h)); p.append(Vector2(m, h - c))
	else:
		p.append(Vector2(m, h))
	return p


func _draw() -> void:
	if size.x < 4 or size.y < 4:
		return
	var p := pontos()
	var cores := PackedColorArray()
	for v in p:
		cores.append(cor_cima.lerp(cor_baixo, clampf(v.y / size.y, 0.0, 1.0)))
	draw_polygon(p, cores)
	var fechado := p.duplicate()
	fechado.append(p[0])
	draw_polyline(fechado, cor_borda, 1.2, true)
	var c := minf(corte, minf(size.x, size.y) * 0.45)
	if brilho > 0.0:
		# brilho nas quinas cortadas: a diagonal e um pedaço das bordas vizinhas
		var vermelho := cor_destaque
		for i in 4:
			if not cantos[i]:
				continue
			var trecho := _quina(i, c, minf(90.0, size.x * 0.25))
			for k in 3:
				var larg: float = [7.0, 3.5, 1.6][k]
				var a: float = float([0.10, 0.22, 0.95][k]) * brilho
				draw_polyline(trecho, Color(vermelho, a), larg, true)
	if faixa_cima:
		var x0 := c + 6.0 if cantos[0] else 6.0
		var x1 := size.x - (c + 6.0 if cantos[1] else 6.0)
		draw_line(Vector2(x0, 1.0), Vector2(x1, 1.0), Color(cor_destaque, 0.85), 2.0, true)
	if listras:
		var bx := size.x - (c + 18.0 if cantos[2] else 22.0)
		var by := size.y - 9.0
		for i in 3:
			var x := bx - i * 12.0
			var q := PackedVector2Array([Vector2(x, by - 5), Vector2(x + 6, by - 5), Vector2(x + 2, by + 3), Vector2(x - 4, by + 3)])
			draw_colored_polygon(q, Color(cor_destaque, 0.9 - i * 0.22))


## linha da quina i (diagonal + um pedaço das duas bordas)
func _quina(i: int, c: float, lado: float) -> PackedVector2Array:
	var w := size.x
	var h := size.y
	var l := minf(lado, minf(w, h) * 0.5)
	match i:
		0:
			return PackedVector2Array([Vector2(0.5, c + l * 0.6), Vector2(0.5, c), Vector2(c, 0.5), Vector2(c + l, 0.5)])
		1:
			return PackedVector2Array([Vector2(w - c - l, 0.5), Vector2(w - c, 0.5), Vector2(w - 0.5, c), Vector2(w - 0.5, c + l * 0.6)])
		2:
			return PackedVector2Array([Vector2(w - 0.5, h - c - l * 0.6), Vector2(w - 0.5, h - c), Vector2(w - c, h - 0.5), Vector2(w - c - l, h - 0.5)])
	return PackedVector2Array([Vector2(c + l, h - 0.5), Vector2(c, h - 0.5), Vector2(0.5, h - c), Vector2(0.5, h - c - l * 0.6)])


## cria uma moldura pronta
static func nova(pai: Node, pos: Vector2, tam: Vector2, opcoes := {}) -> Control:
	var m: Control = load("res://scripts/moldura.gd").new()
	m.position = pos
	m.size = tam
	for k in opcoes:
		m.set(k, opcoes[k])
	pai.add_child(m)
	return m
