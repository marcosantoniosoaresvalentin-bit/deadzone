## Chaveiros top A (loja, moeda paga): cristal de neon, chama na cápsula, núcleo de energia, globo de galáxia,
## emissor de holograma e ampulheta. Os efeitos animados ficam nos shaders assets/chaveiros/<id>_*.gdshader e nos
## materiais mat_<id>_*.tres (LIB.fx). Espaço do pingente: ver tools/chav_lib.gd (origem no olhal, pendurado para
## -Y, frente para +Z).
extends RefCounted

const LIB = preload("res://tools/chav_lib.gd")

const OURO := Color(1.0, 0.75, 0.32)
const PRATA := Color(0.86, 0.87, 0.9)
const ESCURO := Color(0.16, 0.17, 0.2)


## cristal de neon facetado (ciano → magenta) com núcleo que pulsa, faixa de luz subindo e capa dourada com garras
func m_cristal(L) -> void:
	_fx("cristal_gema")
	# gema: anéis [y, raio, giro em graus] de cima para baixo; entre anéis desencontrados 30° as facetas são
	# triângulos (lapidação em zigue-zague), cada um com a sua normal (liso por faceta)
	var aneis := [[-0.0108, 0.0046, 0.0], [-0.0152, 0.0094, 30.0], [-0.0226, 0.0118, 0.0], [-0.0338, 0.0100, 30.0],
		[-0.0452, 0.0060, 0.0]]
	var P := []
	for a in aneis:
		var anel := []
		for i in 6:
			var ang := deg_to_rad(float(a[2]) + 60.0 * i)
			anel.append(Vector3(cos(ang) * float(a[1]), float(a[0]), sin(ang) * float(a[1])))
		P.append(anel)
	for k in aneis.size() - 1:
		var A: Array = P[k]
		var B: Array = P[k + 1]
		var oa := float(aneis[k][2])
		var ob := float(aneis[k + 1][2])
		for i in 6:
			var j := posmod(roundi((oa + 60.0 * i + 30.0 - ob) / 60.0), 6)
			_faceta(L, "cristal_gema", Color.WHITE, A[i], A[(i + 1) % 6], B[j])
			var m := posmod(roundi((ob + 60.0 * i + 30.0 - oa) / 60.0), 6)
			_faceta(L, "cristal_gema", Color.WHITE, B[i], B[(i + 1) % 6], A[m])
	var U: Array = P[P.size() - 1]
	for i in 6:
		_faceta(L, "cristal_gema", Color.WHITE, U[i], U[(i + 1) % 6], Vector3(0, -0.0605, 0))
	# aura de neon em volta da gema
	_fx("cristal_aura")
	L.esfera("cristal_aura", Color.WHITE, Vector3(0, -0.0378, 0), Vector3(0.0148, 0.0262, 0.0148), 12, 8)
	# capa dourada: olhal, colar, cúpula e aro com contas
	L.olhal(OURO, 0.0036, 0.00115)
	L.torno("metal", OURO, Vector3.ZERO, [Vector2(0, -0.0118), Vector2(0.0050, -0.0118), Vector2(0.0066, -0.0113),
		Vector2(0.0071, -0.0106), Vector2(0.0070, -0.0099), Vector2(0.0064, -0.0095), Vector2(0.0059, -0.0092),
		Vector2(0.0056, -0.0085), Vector2(0.0049, -0.0076), Vector2(0.0039, -0.0068), Vector2(0.0028, -0.0062),
		Vector2(0.0021, -0.0058), Vector2(0.0019, -0.0053), Vector2(0.0022, -0.0049), Vector2(0, -0.0045)], 24)
	L.toro("metal", OURO, Vector3(0, -0.0058, 0), Vector3.UP, 0.0021, 0.00045, 16, 5)
	for i in 12:
		var a := deg_to_rad(15.0 + 30.0 * i)
		L.esfera("metal", OURO.lightened(0.08), Vector3(cos(a) * 0.0073, -0.0105, sin(a) * 0.0073), Vector3.ONE * 0.00078, 6, 4)
	# garras: descem deitadas no meio das facetas de cima, afinando até a ponta do segundo anel
	for i in 6:
		var a := deg_to_rad(30.0 + 60.0 * i)
		var d := Vector3(cos(a), 0, sin(a))
		var q0 := d * 0.00398 + Vector3(0, -0.0108, 0)
		var q1 := d * 0.0094 + Vector3(0, -0.0152, 0)
		var nrm := d * 0.630 + Vector3(0, 0.776, 0)
		var pts := []
		for k in 5:
			var f := float(k) / 4.0
			pts.append(q0.lerp(q1, f * 1.03) + nrm * lerpf(0.00075, 0.00025, f))
		L.tubo("metal", OURO, pts, func(t: float) -> float: return lerpf(0.00078, 0.00022, t), 6, 2, true)


## chama viva numa lanterna de vidro com tampas e grades douradas, prato de brasas, faíscas subindo e brilho quente
func m_chama(L) -> void:
	_fx("chama_fogo")
	_fx("chama_vidro", {}, 1)
	L.olhal(OURO)
	# tampa de cima (cúpula com frisos) e de baixo (com a ponta)
	L.torno("metal", OURO, Vector3.ZERO, [Vector2(0.00000, -0.0136), Vector2(0.00989, -0.0136), Vector2(0.01023, -0.0132),
		Vector2(0.01058, -0.0124), Vector2(0.01058, -0.0124), Vector2(0.01115, -0.0120), Vector2(0.01115, -0.0112),
		Vector2(0.01058, -0.0108), Vector2(0.01058, -0.0108), Vector2(0.01035, -0.0098), Vector2(0.00943, -0.0086),
		Vector2(0.00690, -0.0072), Vector2(0.00345, -0.0062), Vector2(0.00345, -0.0058), Vector2(0.00218, -0.0052),
		Vector2(0.00195, -0.0046), Vector2(0.00000, -0.0043)], 20)
	L.torno("metal", OURO, Vector3.ZERO, [Vector2(0.00000, -0.0560), Vector2(0.00115, -0.0548), Vector2(0.00253, -0.0534),
		Vector2(0.00299, -0.0524), Vector2(0.00230, -0.0516), Vector2(0.00322, -0.0510), Vector2(0.00575, -0.0502),
		Vector2(0.00862, -0.0490), Vector2(0.01012, -0.0478), Vector2(0.01058, -0.0468), Vector2(0.01058, -0.0468),
		Vector2(0.01115, -0.0464), Vector2(0.01115, -0.0456), Vector2(0.01058, -0.0452), Vector2(0.01058, -0.0452),
		Vector2(0.01023, -0.0444), Vector2(0.00989, -0.0440), Vector2(0.00000, -0.0440)], 20)
	# grades da lanterna: três hastes douradas por fora do vidro, com uma conta no meio
	for az in [30.0, 150.0, 270.0]:
		var d := Vector3(cos(deg_to_rad(az)), 0, sin(deg_to_rad(az)))
		var pts := []
		for k in 5:
			var f := float(k) / 4.0
			pts.append(d * (0.0103 + 0.0010 * sin(PI * f)) + Vector3(0, lerpf(-0.0127, -0.0453, f), 0))
		L.tubo("metal", OURO, pts, 0.00045, 5, 2, false)
		L.esfera("metal", OURO, d * 0.0113 + Vector3(0, -0.0290, 0), Vector3(0.0008, 0.0011, 0.0008), 6, 4)
	# coroa de pontinhas em volta da cúpula
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		L.cone("metal", OURO, d * 0.0097 + Vector3(0, -0.0096, 0), d * 0.0103 + Vector3(0, -0.0077, 0), 0.00058, 0.0, 5)
	# prato de onde a chama sai
	L.torno("metal", OURO, Vector3.ZERO, [Vector2(0.00000, -0.0441), Vector2(0.00149, -0.0441), Vector2(0.00127, -0.0426),
		Vector2(0.00207, -0.0421), Vector2(0.00391, -0.0413), Vector2(0.00472, -0.0404), Vector2(0.00414, -0.0402),
		Vector2(0.00000, -0.0406)], 14)
	# vidro (tubo levemente estufado, pontas escondidas nas tampas)
	L.torno("chama_vidro", Color.WHITE, Vector3.ZERO, [Vector2(0.00920, -0.0452), Vector2(0.00954, -0.0372),
		Vector2(0.00978, -0.0290), Vector2(0.00954, -0.0208), Vector2(0.00920, -0.0128)], 28)
	# fogo: chama de fora, miolo, brilho em volta e brasas
	var base := Vector3(0, -0.0404, 0)
	L.uv2 = Vector2(1, 0)
	L.torno("chama_fogo", Color.WHITE, base, [Vector2(0, -0.0004), Vector2(0.0018, 0.0), Vector2(0.0036, 0.0018),
		Vector2(0.0047, 0.0045), Vector2(0.0050, 0.0074), Vector2(0.0047, 0.0105), Vector2(0.0039, 0.0140),
		Vector2(0.0028, 0.0175), Vector2(0.0016, 0.0208), Vector2(0.0006, 0.0232), Vector2(0, 0.0245)], 14)
	L.uv2 = Vector2(2, 0)
	L.torno("chama_fogo", Color.WHITE, base, [Vector2(0, 0.0), Vector2(0.0014, 0.0006), Vector2(0.0025, 0.0028),
		Vector2(0.0029, 0.0055), Vector2(0.0026, 0.0088), Vector2(0.0018, 0.0118), Vector2(0.0008, 0.0145),
		Vector2(0, 0.0160)], 12)
	L.uv2 = Vector2(3, 0)
	L.esfera("chama_fogo", Color.WHITE, Vector3(0, -0.0300, 0), Vector3(0.0082, 0.0124, 0.0082), 12, 9)
	for i in 6:
		L.uv2 = Vector2(4, i / 6.0)
		var a := TAU * i / 6.0 + 0.4
		L.esfera("chama_fogo", Color.WHITE, base + Vector3(cos(a) * 0.0017, 0.0120 + 0.0012 * (i % 3), sin(a) * 0.0017),
			Vector3.ONE * 0.00045, 5, 3)
	L.uv2 = Vector2.ZERO


## núcleo de energia azul pulsando num giroscópio de três anéis que giram (cardã) dentro de uma gaiola de metal escuro
func m_nucleo(L) -> void:
	var c := Vector3(0, -0.0300, 0)
	_fx("nucleo_nucleo", {"centro": c})
	_fx("nucleo_halo")
	_fx("nucleo_aneis", {"centro": c})
	L.olhal(OURO)
	# tampas de metal escuro com friso dourado e anel aceso
	L.torno("metal", ESCURO, Vector3.ZERO, [Vector2(0, -0.0146), Vector2(0.0040, -0.0139), Vector2(0.0056, -0.0127),
		Vector2(0.0060, -0.0117), Vector2(0.0054, -0.0108), Vector2(0.0046, -0.0098), Vector2(0.0040, -0.0082),
		Vector2(0.0027, -0.0065), Vector2(0.0019, -0.0056), Vector2(0.0021, -0.0050), Vector2(0, -0.0046)], 16)
	L.torno("metal", ESCURO, Vector3.ZERO, [Vector2(0, -0.0552), Vector2(0.0016, -0.0536), Vector2(0.0022, -0.0527),
		Vector2(0.0018, -0.0520), Vector2(0.0030, -0.0508), Vector2(0.0048, -0.0496), Vector2(0.0060, -0.0485),
		Vector2(0.0056, -0.0473), Vector2(0.0040, -0.0461), Vector2(0, -0.0454)], 16)
	L.toro("metal", OURO, Vector3(0, -0.0099, 0), Vector3.UP, 0.0046, 0.0004, 12, 3)
	L.toro("metal", OURO, Vector3(0, -0.0497, 0), Vector3.UP, 0.0047, 0.0004, 12, 3)
	L.uv2 = Vector2(1, 0)
	L.toro("nucleo_nucleo", Color.WHITE, Vector3(0, -0.0117, 0), Vector3.UP, 0.0060, 0.00045, 16, 4)
	L.toro("nucleo_nucleo", Color.WHITE, Vector3(0, -0.0484, 0), Vector3.UP, 0.0059, 0.00045, 16, 4)
	L.uv2 = Vector2.ZERO
	# gaiola: dois arcos verticais (quatro meridianos) e os pinos de cima e de baixo do anel de fora
	for az in [45.0, 135.0]:
		var d := Vector3(cos(deg_to_rad(az)), 0, sin(deg_to_rad(az)))
		L.toro("metal", ESCURO.lightened(0.12), c, d.cross(Vector3.UP), 0.0160, 0.0007, 24, 4)
	L.cilindro("metal", OURO, c + Vector3(0, 0.0136, 0), c + Vector3(0, 0.0158, 0), 0.00055, 8)
	L.cilindro("metal", OURO, c - Vector3(0, 0.0158, 0), c - Vector3(0, 0.0136, 0), 0.00055, 8)
	# núcleo e aura
	L.esfera("nucleo_nucleo", Color.WHITE, c, Vector3.ONE * 0.0066, 12, 9)
	L.esfera("nucleo_halo", Color.WHITE, c, Vector3.ONE * 0.0102, 10, 7)
	# anéis do cardã: de fora (plano XY, gira em Y), do meio (plano XZ, gira em X), de dentro (plano YZ, gira em Z)
	var R1 := 0.0139
	var R2 := 0.0122
	var R3 := 0.0105
	var rr := 0.00058
	L.uv2 = Vector2(1, 0)
	L.toro("nucleo_aneis", Color.WHITE, c, Vector3.BACK, R1, rr, 32, 4)
	L.uv2 = Vector2(1, 1)
	L.cilindro("nucleo_aneis", Color.WHITE, c + Vector3(R2 - 0.0003, 0, 0), c + Vector3(R1 + 0.0002, 0, 0), 0.0004, 5)
	L.cilindro("nucleo_aneis", Color.WHITE, c - Vector3(R1 + 0.0002, 0, 0), c - Vector3(R2 - 0.0003, 0, 0), 0.0004, 5)
	L.uv2 = Vector2(1, 2)
	for sx in [-1.0, 1.0]:
		L.esfera("nucleo_aneis", Color.WHITE, c + Vector3(sx * R1, 0, 0), Vector3.ONE * 0.0009, 6, 4)
	L.uv2 = Vector2(2, 0)
	L.toro("nucleo_aneis", Color.WHITE, c, Vector3.UP, R2, rr, 28, 4)
	L.uv2 = Vector2(2, 1)
	L.cilindro("nucleo_aneis", Color.WHITE, c + Vector3(0, 0, R3 - 0.0003), c + Vector3(0, 0, R2 + 0.0002), 0.0004, 5)
	L.cilindro("nucleo_aneis", Color.WHITE, c - Vector3(0, 0, R2 + 0.0002), c - Vector3(0, 0, R3 - 0.0003), 0.0004, 5)
	L.uv2 = Vector2(2, 2)
	for sz in [-1.0, 1.0]:
		L.esfera("nucleo_aneis", Color.WHITE, c + Vector3(0, 0, sz * R2), Vector3.ONE * 0.0008, 6, 4)
	L.uv2 = Vector2(3, 0)
	L.toro("nucleo_aneis", Color.WHITE, c, Vector3.RIGHT, R3, rr, 26, 4)
	L.uv2 = Vector2.ZERO


## globo de vidro com uma galáxia espiral girando por dentro, estrelas piscando e capa dourada com pétalas e aro de prata
func m_galaxia(L) -> void:
	var c := Vector3(0, -0.0345, 0)
	_fx("galaxia_fundo", {"centro": c})
	_fx("galaxia_disco")
	_fx("galaxia_vidro", {"centro": c}, 1)
	L.olhal(OURO)
	# capa em sino: por baixo acompanha a esfera (fica entre o fundo e o vidro), saia que abre, bojo, colar e pescoço
	L.torno("metal", OURO, Vector3.ZERO, [Vector2(0, -0.0187), Vector2(0.0060, -0.0199), Vector2(0.0110, -0.0231),
		Vector2(0.0119, -0.0227), Vector2(0.0117, -0.0214), Vector2(0.0096, -0.0200), Vector2(0.0068, -0.0182),
		Vector2(0.0054, -0.0164), Vector2(0.0055, -0.0145), Vector2(0.0049, -0.0127), Vector2(0.0036, -0.0112),
		Vector2(0.0040, -0.0101), Vector2(0.0030, -0.0092), Vector2(0.0019, -0.0070), Vector2(0.0022, -0.0055),
		Vector2(0, -0.0046)], 18)
	L.toro("metal", PRATA, Vector3(0, -0.0221, 0), Vector3.UP, 0.0119, 0.0007, 28, 4)
	L.toro("metal", PRATA, Vector3(0, -0.0101, 0), Vector3.UP, 0.0040, 0.0004, 14, 4)
	# pétalas lapidadas (pontudas) deitadas na esfera, logo abaixo do aro
	for i in 8:
		var az := deg_to_rad(22.5 + 45.0 * i)
		var th := deg_to_rad(55.0)
		var radial := Vector3(sin(th) * cos(az), cos(th), sin(th) * sin(az))
		var horiz := Vector3(-sin(az), 0, cos(az))
		var merid := Vector3(cos(th) * cos(az), -sin(th), cos(th) * sin(az))
		L.push(Transform3D(Basis(horiz, merid, radial), c + radial * 0.0163))
		L.bloco("metal", OURO, Vector3.ZERO, Vector3(0.0018, 0.0034, 0.0007), 1.4, 8, 4)
		L.pop()
	# ponta de baixo
	L.torno("metal", OURO, Vector3.ZERO, [Vector2(0, -0.0568), Vector2(0.0021, -0.0554), Vector2(0.0026, -0.0544),
		Vector2(0.0015, -0.0530), Vector2(0.0018, -0.0525), Vector2(0.0034, -0.0515), Vector2(0.0042, -0.0505),
		Vector2(0.0036, -0.0499), Vector2(0, -0.0503)], 12)
	# céu por dentro, galáxia inclinada, bojo e estrelinhas soltas
	L.esfera("galaxia_fundo", Color.WHITE, c, Vector3.ONE * 0.0152, 18, 11)
	var b := Basis(Vector3(0, 0, 1), deg_to_rad(20.0)) * Basis(Vector3(1, 0, 0), deg_to_rad(-60.0))
	_disco(L, "galaxia_disco", Color.WHITE, c, b, 0.0128, 28, 3)
	L.uv2 = Vector2(1, 0)
	L.push(Transform3D(b, c))
	L.esfera("galaxia_disco", Color.WHITE, Vector3.ZERO, Vector3(0.0028, 0.0028, 0.0016), 10, 6)
	L.pop()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var feitas := 0
	while feitas < 12:
		var p := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.0128
		if p.length() > 0.0128 or p.length() < 0.004:
			continue
		L.uv2 = Vector2(2, rng.randf())
		_octaedro(L, "galaxia_disco", Color.WHITE, c + p, 0.00034)
		feitas += 1
	L.uv2 = Vector2.ZERO
	# vidro
	L.esfera("galaxia_vidro", Color.WHITE, c, Vector3.ONE * 0.0162, 24, 13)


## emissor de holograma: disco de metal com anel de luz que projeta um "DZ" ciano flutuando dentro de uma moldura que gira
func m_holograma(L) -> void:
	var ce := Vector3(0, -0.0335, 0)
	_fx("holograma_luz")
	_fx("holograma_feixe", {"y0": -0.0142, "y1": -0.0525})
	_fx("holograma_holo", {"centro": ce, "raio": 0.0165})
	L.olhal(OURO)
	# cápsula de metal escuro em cúpula, com botão dourado em cima, frisos dourados e ranhuras na saia
	L.torno("metal", ESCURO, Vector3.ZERO, [Vector2(0, -0.0127), Vector2(0.0104, -0.0127), Vector2(0.0113, -0.0123),
		Vector2(0.0118, -0.0115), Vector2(0.0118, -0.0103), Vector2(0.0113, -0.0091), Vector2(0.0099, -0.0079),
		Vector2(0.0077, -0.0069), Vector2(0.0050, -0.0062), Vector2(0.0026, -0.0059), Vector2(0, -0.0058)], 20)
	L.torno("metal", OURO, Vector3.ZERO, [Vector2(0, -0.0061), Vector2(0.0032, -0.0061), Vector2(0.0031, -0.0057),
		Vector2(0.0024, -0.0053), Vector2(0.0019, -0.0049), Vector2(0, -0.0045)], 16)
	L.toro("metal", OURO, Vector3(0, -0.0103, 0), Vector3.UP, 0.01185, 0.00055, 24, 4)
	L.toro("metal", OURO, Vector3(0, -0.0071, 0), Vector3.UP, 0.0082, 0.0004, 24, 4)
	for i in 18:
		var a := TAU * i / 18.0
		L.caixa("metal", ESCURO.lightened(0.22), Vector3(cos(a) * 0.0117, -0.0115, sin(a) * 0.0117), Vector3(0.0003, 0.0006, 0.0006),
			Basis(Vector3.UP, -a))
	# bico do projetor embaixo (dourado) com a lente acesa, anel emissor em volta e três leds na frente
	L.torno("metal", OURO, Vector3.ZERO, [Vector2(0, -0.0136), Vector2(0.0035, -0.0136), Vector2(0.0042, -0.0141),
		Vector2(0.0050, -0.0138), Vector2(0.0058, -0.0132), Vector2(0.0062, -0.0126), Vector2(0, -0.0126)], 16)
	L.uv2 = Vector2(1, 0)
	L.toro("holograma_luz", Color.WHITE, Vector3(0, -0.0128, 0), Vector3.UP, 0.0086, 0.0007, 24, 4)
	L.uv2 = Vector2(2, 0)
	L.esfera("holograma_luz", Color.WHITE, Vector3(0, -0.0137, 0), Vector3(0.0034, 0.0012, 0.0034), 12, 6)
	for i in 3:
		L.uv2 = Vector2(3, i)
		var a := deg_to_rad(70.0 + 20.0 * i)
		L.esfera("holograma_luz", Color.WHITE, Vector3(cos(a) * 0.0104, -0.0084, sin(a) * 0.0104), Vector3.ONE * 0.0006, 6, 4)
	L.uv2 = Vector2.ZERO
	# feixe de luz descendo da lente
	L.cone("holograma_feixe", Color.WHITE, Vector3(0, -0.0142, 0), Vector3(0, -0.0525, 0), 0.0040, 0.0160, 28, false)
	# névoa de luz atrás das letras (vem antes para ser desenhada primeiro)
	L.uv2 = Vector2(5, 0)
	_disco(L, "holograma_holo", Color.WHITE, ce + Vector3(0, 0, -0.0012), Basis(), 0.0150, 24, 2)
	L.uv2 = Vector2.ZERO
	# letras DZ (o D sem sobreposição entre as peças: luz somada dobraria nas emendas)
	var h := 0.0140
	var w := h * 0.78
	var t := h * 0.24
	var gap := 0.0018
	var oD := Vector2(-(2.0 * w + gap) * 0.5, ce.y - h * 0.5)
	var oZ := oD + Vector2(w + gap, 0)
	var pecas: Array = LIB.letra2d("D", h, oD)
	for k in [1, 2]:
		var pc: PackedVector2Array = pecas[k]
		for i in pc.size():
			if absf(pc[i].x - (oD.x + t * 0.9)) < 1e-6:
				pc[i] = Vector2(oD.x + t, pc[i].y)
		pecas[k] = pc
	pecas.append_array(LIB.letra2d("Z", h, oZ))
	L.uv2 = Vector2(1, 0)
	for pc in pecas:
		L.chapa("holograma_holo", Color.WHITE, pc, 0.0010)
	# contornos acesos das letras
	L.uv2 = Vector2(2, 0)
	var r := h * 0.5
	var fora := [Vector2(oD.x, oD.y + h), Vector2(oD.x, oD.y), Vector2(oD.x + w - r, oD.y)]
	var dentro := [Vector2(oD.x + t, oD.y + h - t), Vector2(oD.x + t, oD.y + t), Vector2(oD.x + w - r, oD.y + t)]
	for i in range(1, 12):
		var a := deg_to_rad(-90.0 + 180.0 * i / 12.0)
		fora.append(Vector2(oD.x + w - r, oD.y + r) + Vector2(cos(a), sin(a)) * r)
		dentro.append(Vector2(oD.x + w - r, oD.y + r) + Vector2(cos(a), sin(a)) * (r - t))
	fora.append(Vector2(oD.x + w - r, oD.y + h))
	dentro.append(Vector2(oD.x + w - r, oD.y + h - t))
	var z: PackedVector2Array = LIB.letra2d("Z", h, oZ)[0]
	for cont in [fora, dentro, Array(z)]:
		var pts := []
		for p in cont:
			pts.append(Vector3(p.x, p.y, 0))
		pts.append(pts[0])
		L.tubo("holograma_holo", Color.WHITE, pts, 0.00022, 3, 1, false)
	# moldura: três arcos que giram e um círculo fino
	L.uv2 = Vector2(3, 0)
	for i in 3:
		var a0 := 120.0 * i + 10.0
		L.chapa("holograma_holo", Color.WHITE, LIB.arco2d(Vector2(ce.x, ce.y), 0.0165, 0.0157, a0, a0 + 80.0, 9), 0.0006)
	L.uv2 = Vector2(4, 0)
	L.toro("holograma_holo", Color.WHITE, ce, Vector3.BACK, 0.0149, 0.00016, 32, 3)
	L.uv2 = Vector2.ZERO


## ampulheta de madeira escura e ouro com areia dourada acesa que escorre (o monte de cima desce, o de baixo cresce)
func m_ampulheta(L) -> void:
	var yn := -0.0285
	var fundo := -0.0464
	_fx("ampulheta_areia", {"bico": Vector3(0, yn + 0.0003, 0), "y_fundo": fundo})
	_fx("ampulheta_vidro", {}, 1)
	L.olhal(OURO)
	var madeira := Color(0.30, 0.15, 0.07)
	# tampas: disco de madeira com a borda arredondada aparecendo e um aro dourado por fora; enfeite dourado em
	# cima (com o olhal) e ponta embaixo
	for s in [1.0, -1.0]:
		var a: float = yn + s * 0.0179
		var b: float = yn + s * 0.0210
		var lo := minf(a, b)
		var hi := maxf(a, b)
		var m := (lo + hi) * 0.5
		L.torno("plastico", madeira, Vector3.ZERO, [Vector2(0, lo), Vector2(0.0126, lo), Vector2(0.0132, lo + 0.0003),
			Vector2(0.0134, m), Vector2(0.0132, hi - 0.0003), Vector2(0.0126, hi), Vector2(0, hi)], 20)
		L.toro("metal", OURO, Vector3(0, b - s * 0.0002, 0), Vector3.UP, 0.0130, 0.00048, 24, 4)
	L.torno("metal", OURO, Vector3.ZERO, [Vector2(0, -0.0077), Vector2(0.0058, -0.0077), Vector2(0.0056, -0.0068),
		Vector2(0.0045, -0.0061), Vector2(0.0030, -0.0056), Vector2(0.0021, -0.0052), Vector2(0.0019, -0.0047),
		Vector2(0, -0.0044)], 14)
	L.torno("metal", OURO, Vector3.ZERO, [Vector2(0, -0.0552), Vector2(0.0010, -0.0548), Vector2(0.0022, -0.0538),
		Vector2(0.0026, -0.0530), Vector2(0.0022, -0.0522), Vector2(0.0030, -0.0516), Vector2(0.0045, -0.0510),
		Vector2(0.0056, -0.0501), Vector2(0.0058, -0.0493), Vector2(0, -0.0493)], 14)
	# colunas douradas torneadas (duas na frente dos lados, uma atrás)
	var pf := [Vector2(0, 0), Vector2(0.0013, 0), Vector2(0.0013, 0.0009), Vector2(0.0008, 0.0016), Vector2(0.0012, 0.0040),
		Vector2(0.0007, 0.0070), Vector2(0.0007, 0.0140), Vector2(0.0012, 0.0182), Vector2(0.0007, 0.0224),
		Vector2(0.0007, 0.0294), Vector2(0.0012, 0.0324), Vector2(0.0008, 0.0348), Vector2(0.0013, 0.0355),
		Vector2(0.0013, 0.0364), Vector2(0, 0.0364)]
	for az in [30.0, 150.0, 270.0]:
		var a := deg_to_rad(az)
		L.torno("metal", OURO, Vector3(cos(a) * 0.0117, yn - 0.0182, sin(a) * 0.0117), pf, 6)
		L.esfera("metal", OURO, Vector3(cos(a) * 0.0117, -0.0066, sin(a) * 0.0117), Vector3.ONE * 0.00105, 6, 4)
	# vidro: dois bulbos pelo gargalo (perfil em s = distância do gargalo)
	var meia := [Vector2(0.0012, 0.0), Vector2(0.0030, 0.0028), Vector2(0.0054, 0.0052), Vector2(0.0075, 0.0075),
		Vector2(0.0090, 0.0097), Vector2(0.0096, 0.0120), Vector2(0.0092, 0.0145), Vector2(0.0083, 0.0163),
		Vector2(0.0078, 0.0177), Vector2(0.0077, 0.0185)]
	var vid := []
	for i in range(meia.size() - 1, 0, -1):
		vid.append(Vector2(meia[i].x, yn - meia[i].y))
	for i in meia.size():
		vid.append(Vector2(meia[i].x, yn + meia[i].y))
	_torno_liso(L, "ampulheta_vidro", Color.WHITE, vid, 18)
	# areia: monte de cima (cone com cratera), monte de baixo e o fio
	L.uv2 = Vector2(1, 0)
	L.torno("ampulheta_areia", Color.WHITE, Vector3.ZERO, [Vector2(0, yn + 0.0003), Vector2(0.0081, yn + 0.0090),
		Vector2(0.0045, yn + 0.0088), Vector2(0.0015, yn + 0.0082), Vector2(0, yn + 0.0079)], 14)
	L.uv2 = Vector2(2, 0)
	L.torno("ampulheta_areia", Color.WHITE, Vector3.ZERO, [Vector2(0, fundo), Vector2(0.0074, fundo),
		Vector2(0.0077, fundo + 0.0008), Vector2(0.0062, fundo + 0.0018), Vector2(0.0040, fundo + 0.0039),
		Vector2(0.0016, fundo + 0.0064), Vector2(0.0005, fundo + 0.0073), Vector2(0, fundo + 0.0075)], 14)
	L.uv2 = Vector2(3, 0)
	L.cilindro("ampulheta_areia", Color.WHITE, Vector3(0, fundo + 0.0006, 0), Vector3(0, yn + 0.0004, 0), 0.00028, 6, false)
	L.uv2 = Vector2.ZERO


# ------------------------------------------------------------------ ajudantes

## material de efeito (shader assets/chaveiros/<nome>.gdshader); prioridade = ordem entre os transparentes
static func _fx(nome: String, params := {}, prioridade := 0) -> Material:
	var m: Material = LIB.fx(nome, nome + ".gdshader", params)
	if prioridade != 0:
		m.render_priority = prioridade
		ResourceSaver.save(m, LIB.DIR + "mat_%s.tres" % nome)
	return m


## faceta lisa (a normal da face, virada para longe do eixo Y na altura da faceta)
static func _faceta(L, acab: String, cor: Variant, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	var m := (a + b + c) / 3.0
	if n.dot(m - Vector3(0, m.y, 0)) < 0.0:
		n = -n
	L.tri(acab, cor, a, b, c, n, n, n)


## octaedro pequeno (estrelinha) de faces lisas
static func _octaedro(L, acab: String, cor: Variant, c: Vector3, r: float) -> void:
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var a := c + Vector3(sx * r, 0, 0)
				var b := c + Vector3(0, sy * r, 0)
				var d := c + Vector3(0, 0, sz * r)
				var n := Vector3(sx, sy, sz).normalized()
				L.tri(acab, cor, a, b, d, n, n, n)


## torno liso pela superfície (normais médias, para fora): bom para perfis abertos como o vidro
static func _torno_liso(L, acab: String, cor: Variant, perfil: Array, seg: int) -> void:
	var n := perfil.size()
	L.superficie(acab, cor, func(u: float, v: float) -> Vector3:
		var p: Vector2 = perfil[clampi(roundi(v * (n - 1)), 0, n - 1)]
		var a := u * TAU
		return Vector3(cos(a) * p.x, p.y, sin(a) * p.x), seg, n - 1)


## disco plano (galáxia): centro c, base b (b.z = normal), raio R; UV = posição no disco (-1..1)
static func _disco(L, acab: String, cor: Variant, c: Vector3, b: Basis, R: float, seg := 28, aneis := 3) -> void:
	var nn := b.z.normalized()
	for k in aneis:
		var r0 := float(k) / aneis
		var r1 := float(k + 1) / aneis
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var p00 := Vector2(cos(a0), sin(a0)) * r0
			var p01 := Vector2(cos(a1), sin(a1)) * r0
			var p10 := Vector2(cos(a0), sin(a0)) * r1
			var p11 := Vector2(cos(a1), sin(a1)) * r1
			var A := c + b * Vector3(p00.x * R, p00.y * R, 0)
			var B := c + b * Vector3(p01.x * R, p01.y * R, 0)
			var C := c + b * Vector3(p10.x * R, p10.y * R, 0)
			var D := c + b * Vector3(p11.x * R, p11.y * R, 0)
			if k == 0:
				L.tri(acab, cor, A, C, D, nn, nn, nn, p00, p10, p11)
			else:
				L.tri(acab, cor, A, C, D, nn, nn, nn, p00, p10, p11)
				L.tri(acab, cor, A, D, B, nn, nn, nn, p00, p11, p01)
