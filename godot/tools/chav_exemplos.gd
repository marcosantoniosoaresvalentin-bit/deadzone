## Chaveiros de exemplo (comuns): plaqueta militar, coração e dado. Ver tools/chav_lib.gd (espaço do pingente:
## origem no olhal, pendurado para -Y, frente para +Z).
extends RefCounted

const LIB = preload("res://tools/chav_lib.gd")

## plaqueta militar de aço com borda dobrada, letras em relevo e o silenciador de borracha em volta
func m_plaqueta(L) -> void:
	var aco := Color(0.74, 0.75, 0.77)
	var w := 0.0145
	var top := 0.0045
	var bot := -0.0455
	var forma: PackedVector2Array = LIB.arredondar(PackedVector2Array([Vector2(-w, bot), Vector2(w, bot), Vector2(w, top), Vector2(-w, top)]), 0.0062, 5)
	L.chapa("metal_fosco", aco, forma, 0.0011, Vector3.ZERO, 0.0003)
	# borda dobrada em relevo (frente e trás)
	var dentro: PackedVector2Array = LIB.encolher(LIB.ccw(forma.duplicate()), 0.0017)
	for sz in [1.0, -1.0]:
		var pts := []
		for p in dentro:
			pts.append(Vector3(p.x, p.y, sz * 0.00055))
		pts.append(pts[0])
		L.tubo("metal_fosco", aco.lightened(0.08), pts, 0.00035, 5, 1, false)
	# silenciador de borracha preta em volta da borda
	var borda := []
	for p in LIB.ccw(forma.duplicate()):
		borda.append(Vector3(p.x, p.y, 0.0))
	borda.append(borda[0])
	L.tubo("fosco", Color(0.06, 0.06, 0.065), borda, 0.0011, 6, 1, false)
	# furo do chaveiro (escuro com aro)
	for sz in [1.0, -1.0]:
		L.cilindro("fosco", Color(0.02, 0.02, 0.02), Vector3(0, 0, sz * 0.0004), Vector3(0, 0, sz * 0.00062), 0.0019, 12)
	L.toro("metal", aco, Vector3.ZERO, Vector3.BACK, 0.0024, 0.0005, 14, 6)
	# letras em relevo: 5 linhas de "texto" (blocos de letras com espaços)
	var linhas := [[5, 0, 6], [4, 3, 0], [7, 0, 0], [3, 0, 5], [2, 4, 0]]
	for r in linhas.size():
		var y := -0.0115 - r * 0.0058
		var x := -0.0098
		for palavra in linhas[r]:
			if palavra == 0:
				continue
			for i in palavra:
				if x > 0.0098:
					break
				L.caixa("metal_fosco", aco.darkened(0.12), Vector3(x, y, 0.00062), Vector3(0.00062, 0.0011, 0.00018))
				x += 0.0019
			x += 0.0022

## coração de esmalte vermelho estufado, com moldura dourada e um brilho
func m_coracao(L) -> void:
	var tam := 0.021
	var k := tam / 16.0
	var oy := -0.006 - 5.0 * k
	var forma: PackedVector2Array = LIB.coracao2d(tam, 40, Vector2(0, oy))
	var ouro := Color(1.0, 0.74, 0.3)
	# esmalte estufado (um pouco menor que a moldura)
	var miolo: PackedVector2Array = LIB.encolher(LIB.ccw(forma.duplicate()), 0.0012)
	L.almofada("esmalte", func(p: Vector3) -> Color:
		# vermelho mais claro em cima, mais escuro embaixo (fica com volume)
		var t := clampf((p.y - oy + 0.02) / 0.032, 0.0, 1.0)
		return Color(0.62, 0.02, 0.06).lerp(Color(0.95, 0.12, 0.16), t), miolo, 0.0105, Vector3.ZERO, 5, Vector2(0, oy - 0.003))
	# moldura dourada em volta
	var borda := []
	for p in LIB.ccw(forma.duplicate()):
		borda.append(Vector3(p.x, p.y, 0.0))
	borda.append(borda[0])
	L.tubo("metal", ouro, borda, 0.0013, 6, 1, false)
	# alça do olhal: do furinho até o vão de cima do coração
	L.olhal(ouro)
	L.cilindro("metal", ouro, Vector3(0, -0.0028, 0), Vector3(0, oy + 5.0 * k + 0.0006, 0), 0.0011, 10)
	# brilho no lóbulo esquerdo (estrelinha branca acesa)
	var est: PackedVector2Array = LIB.estrela2d(4, 0.0032, 0.0007, Vector2(-0.0085, oy + 4.5 * k))
	L.chapa("brilho", Color(1, 1, 1), est, 0.0004, Vector3(0, 0, 0.0052), 0.0)
	L.esfera("brilho", Color(1, 0.95, 0.95), Vector3(-0.0047, oy + 7.2 * k, 0.0049), Vector3(0.0011, 0.0011, 0.0005), 8, 6)

## dado branco de cantos arredondados com pontos pretos, pendurado pelo parafuso de olhal no meio da face de cima
func m_dado(L) -> void:
	var h := 0.0112
	var c := Vector3(0, -0.0045 - h, 0)
	L.bloco("plastico", Color(0.94, 0.92, 0.86), c, Vector3(h, h, h), 0.2, 24, 14)
	# parafuso de olhal
	L.olhal(Color(0.8, 0.8, 0.82))
	L.cilindro("metal", Color(0.75, 0.75, 0.78), Vector3(0, -0.0031, 0), Vector3(0, c.y + h + 0.0006, 0), 0.0012, 10)
	L.cilindro("metal", Color(0.7, 0.7, 0.72), Vector3(0, c.y + h - 0.0001, 0), Vector3(0, c.y + h + 0.0009, 0), 0.0021, 12)
	# pontos: face -> [normal, eixo u, eixo v, número]
	var faces := [[Vector3.BACK, Vector3.RIGHT, Vector3.UP, 5], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP, 2],
		[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP, 3], [Vector3.LEFT, Vector3.BACK, Vector3.UP, 4], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK, 6]]
	var d := h * 0.5
	var pos := {2: [[-1, 1], [1, -1]], 3: [[-1, 1], [0, 0], [1, -1]], 4: [[-1, -1], [-1, 1], [1, -1], [1, 1]],
		5: [[-1, -1], [-1, 1], [0, 0], [1, -1], [1, 1]], 6: [[-1, -1], [-1, 0], [-1, 1], [1, -1], [1, 0], [1, 1]]}
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		for q in pos[int(f[3])]:
			var p: Vector3 = c + n * (h - 0.0002) + u * (float(q[0]) * d) + v * (float(q[1]) * d)
			L.cilindro("esmalte", Color(0.05, 0.05, 0.06), p - n * 0.0002, p + n * 0.00045, 0.0018, 9)
