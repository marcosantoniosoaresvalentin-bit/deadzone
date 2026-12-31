## Monta as lunetas do Deadzone (2x, 3x, 4x, 6x, 8x e a tática de caixa, zoom 2x a 10x com medidor a laser e telinha):
## desenho próprio de cada uma (não copia luneta de verdade nem de jogo), feitas só com código, com o kit de
## tools/dz_kit.gd e o mesmo material das armas novas.
## Cada luneta sai com duas malhas:
##  - o modelo inteiro (na arma, no chão, na mochila e no ícone): corpo, ocular, objetiva com o vidro, trava no trilho;
##  - a "ocular" (meta "ocular"): só a parte de trás, vista do olho na visão de mira (gun.gd), bem redonda; por dentro
##    da lente nada aparece (as paredes na frente da lente abrem mais que a visão do olho e ficam de costas para ele).
##   godot --headless --path . -s res://tools/build_lunetas.gd [-- --no-ao] [--only=2,4,_tat] [--dir=res://outra/pasta/]
## Saída: assets/items/luneta{2,3,4,6,8,_tat}dz.res. Metas (m): "eye_y" = eixo acima do trilho, "lens_r" = raio da lente
## vista do olho, "eye_d" = olho atrás da lente, "ring_r"/"ring_b" = onde a ocular acaba na tela (raio e quanto fica
## atrás da lente), "shadow" = largura da sombra na borda da lente. Só na tática (janela de retângulo chanfrado, não
## redonda): "lens_h" = meia altura da janela na tela (fração da altura), "win" = forma da janela (meia largura, chanfro
## de cima, chanfro de baixo, raio dos cantos, em frações da meia altura), "tela" = cantos do vidro da telinha (m, no
## modelo inteiro), "aro" = beirada esquerda da cabeça vista do olho (m; a roda de zoom do HUD fica à esquerda dela),
## "borda" = grossura do aro da ocular (fração da meia altura).
## Desenho em cm: x para a frente (0 = traseira da ocular), y para cima (0 = topo do trilho), s para a direita.
extends "res://tools/dz_kit.gd"

const GLASS := 11
const CERA := 12       # cerâmica clara (módulo do medidor da tática)
const VID_AZ := 13     # vidro azulado da objetiva (tática)
const VID_AM := 14     # vidro âmbar das janelas do medidor (tática)
const VID_TELA := 15   # vidro da telinha, aceso de leve (tática)
## lente vista do olho: raio da lente / distância do olho (igual em todas: a lente fica do mesmo tamanho na tela,
## ~230 px de raio numa tela de 720 px de altura com a visão de mira de gun.gd); "eye_d" de cada uma sai daqui
const LENS_K := 0.2333
const SEG := 40                 # voltas das peças redondas no modelo inteiro
const SEG_O := 112              # e na ocular (vista de pertinho, enche a tela)

var only := []
var out_dir := "res://assets/items/"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--no-ao":
			no_ao = true
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
		if a.begins_with("--dir="):
			out_dir = a.substr(6)
	_run()

func _run() -> void:
	await process_frame
	for k in ["2", "3", "4", "6", "8", "_tat"]:
		if not only.is_empty() and not (k in only):
			continue
		if not has_method("scope_" + k.trim_prefix("_")):
			continue
		var t0 := Time.get_ticks_msec()
		var S: Dictionary = call("scope_" + k.trim_prefix("_"))
		var mat := material()
		if S.has("ruido"):
			mat.set_shader_parameter("ruido", float(S.ruido))
		if S.has("fosco"):
			mat.set_shader_parameter("escuro_fosco", float(S.fosco))
		ox = float(S.xm)
		oy = 0.0
		var am: ArrayMesh = await finish(S.full, mat, 32.0, float(S.get("wear", 0.3)))
		ox = float(S.xl)
		oy = float(S.ay)
		var om: ArrayMesh = await finish(S.ocular, mat, 40.0, 0.3)
		am.set_meta("ocular", om)
		am.set_meta("eye_y", float(S.ay) / 100.0)
		am.set_meta("lens_r", float(S.lens_r) / 100.0)
		am.set_meta("eye_d", float(S.eye_d) / 100.0)
		am.set_meta("ring_r", float(S.ring_r) / 100.0)
		am.set_meta("ring_b", float(S.ring_b) / 100.0)
		am.set_meta("shadow", float(S.get("shadow", 0.15)))
		for mk in ["lens_h", "win", "tela", "aro", "borda"]:
			if S.has(mk):
				am.set_meta(mk, S[mk])
		var path: String = out_dir + "luneta%sdz.res" % k
		ResourceSaver.save(am, path, ResourceSaver.FLAG_COMPRESS)
		# conferência: tamanho na tela (720 px de altura, visão de mira de 40 graus) e nada na frente da lente
		var tk := tan(deg_to_rad(20.0))
		var ed := float(S.eye_d)
		print("LUNETA %sx pronta: %s %s em %d ms | lente %d px, borda %d px, peças na frente da lente: %d" % [k, path,
			am.get_aabb(), Time.get_ticks_msec() - t0, roundi(float(S.lens_r) / ed / tk * 360.0),
			roundi(float(S.ring_r) / (ed - float(S.ring_b)) / tk * 360.0), cone_hits(S.ocular, float(S.xl), float(S.lens_r), float(S.ay), ed)])
	quit()

# ---------------- ajudas das lunetas ----------------
## quantos triângulos da ocular ficam na frente da lente dentro da visão do olho (apareceriam por dentro da lente,
## tapando o mundo): tem que dar 0
static func cone_hits(oc: Part, xl: float, lr: float, ay: float, ed: float) -> int:
	var k := lr / ed
	var n := 0
	for i in range(0, oc.t.size(), 3):
		var g := (oc.v[oc.t[i]] + oc.v[oc.t[i + 1]] + oc.v[oc.t[i + 2]]) / 3.0
		if g.x > xl + 0.02 and Vector2(g.y - ay, g.z).length() < lr + k * (g.x - xl) - 0.005:
			n += 1
	return n

## contorno poly (em volta de c) refeito com n pontos em ângulos iguais, no mesmo sentido: ligado num círculo de n
## pontos (circ_like) o furo fica redondo de verdade (com poucos pontos num lado reto o furo virava corda e entrava
## na frente da lente)
static func ray_poly(poly: PackedVector2Array, n: int, c: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in n:
		var a := TAU * float(k) / float(n)
		var d := Vector2(cos(a), sin(a))
		var best := INF
		for i in poly.size():
			var p0 := poly[i] - c
			var e := poly[(i + 1) % poly.size()] - poly[i]
			var den := e.x * d.y - e.y * d.x
			if absf(den) < 1e-9:
				continue
			var t := -(p0.x * d.y - p0.y * d.x) / den
			var sd := (p0 + e * t).dot(d)
			if t >= -1e-6 and t <= 1.0 + 1e-6 and sd > 0.0:
				best = minf(best, sd)
		out.append(c + d * best)
	if (area2(out) < 0.0) != (area2(poly) < 0.0):
		out.reverse()
	return out

## pontos do círculo de raio r em volta de c nos mesmos ângulos dos pontos de poly (para ligar um contorno no outro)
static func circ_like(poly: PackedVector2Array, r: float, c := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in poly:
		out.append(c + (q - c).normalized() * r)
	return out

## peça redonda em volta do eixo da luneta (altura y): perfil (x, raio)
func lathe_y(prof: PackedVector2Array, seg: int, mat: int, y: float, edges := [], loop := false, mats := []) -> Part:
	return lathe(prof, seg, mat, edges, loop, mats).xf(Transform3D(Basis(), Vector3(0, y, 0)))

## serrilhado em volta do eixo: anel de raio r com n dentes de profundidade d, de x0 a x1 (chanfro c nas pontas)
func knurl_ring(x0: float, x1: float, r: float, n: int, d: float, y: float, mat := BLK, c := 0.08) -> Part:
	var poly := PackedVector2Array()
	for k in n * 4:
		var a := TAU * float(k) / float(n * 4)
		var rr := r if (k % 4 == 0 or k % 4 == 1) else r - d
		poly.append(Vector2(cos(a) * rr, y + sin(a) * rr))
	return stack(poly, [[-c, x1, false], [0.0, x1 - c, true], [0.0, x0 + c, false], [-c, x0, true]], mat, FRONT)

## trava no trilho (de x0 a x1): base, duas garras e o parafuso atravessado (porca serrilhada na direita e a cabeça
## sextavada na esquerda), como nas outras peças do jogo
func rail_clamp(x0: float, x1: float, top: float, bx: float) -> Part:
	var p := Part.new()
	p.add(prism(rrect(x0, -0.02, x1, top, 0.12, 2), -1.52, 1.52, 0.1, BLK, 1, SIDE))
	var jaw := _pv([Vector2(0.98, 0.02), Vector2(1.56, 0.02), Vector2(1.56, -0.75), Vector2(1.36, -0.95), Vector2(0.98, -0.95)])
	p.add(prism(jaw, x0 + 0.2, x1 - 0.2, 0.07, BLK, 1, FRONT))
	p.add(prism(jaw, x0 + 0.2, x1 - 0.2, 0.07, BLK, 1, FRONT).xf(mirror_s()))
	p.add(prism(gear(bx, -0.45, 0.6, 22, 0.05), 1.54, 2.06, 0.0, BLK, 1, SIDE))
	p.add(slathe(_pv([Vector2(2.04, 0.0), Vector2(2.04, 0.44), Vector2(2.13, 0.36), Vector2(2.13, 0.0)]), 22, BLK, bx, -0.45, [false, true, false]))
	p.add(screw(Vector3(bx, -0.45, -1.54), Vector3(bx, -0.45, -1.82), 0.33, STEEL, 6))
	return p

# ---------------- 2x "Brasa": prisma compacto ----------------
## Corpo de prisma quadradão (cantos redondos, topo mais arredondado), ocular redonda de metal embutida na traseira,
## painéis em relevo dos lados, botão do brilho serrilhado na esquerda (com a marca branca), dois parafusos na
## direita, trilhinho em cima (para uma mira pequena) e a objetiva curta na frente com a borda do para-sol.
const B2_AY := 4.0      # eixo acima do trilho
const B2_XL := 0.42     # vidro da ocular (afundado na borda)
const B2_LR := 1.48     # raio da lente
const B2_W := 2.15      # meia largura do corpo
const B2_Y0 := -2.05    # fundo do corpo (a partir do eixo)
const B2_Y1 := 1.95     # topo do corpo
const B2_X0 := 0.62     # traseira do corpo
const B2_X1 := 7.3      # frente do corpo
const B2_XO := 9.9      # frente da objetiva
const B2_OR := 1.8      # raio da objetiva

func _b2_body_sec(inset := 0.0, seg := 5) -> PackedVector2Array:
	return rr4(-B2_W + inset, B2_AY + B2_Y0 + inset, B2_W - inset, B2_AY + B2_Y1 - inset, 0.5 - inset * 0.5, 0.78 - inset * 0.5, seg)

## borda da ocular: perfil (x, raio) da lente até a frente (o vidro é a primeira parte quando glass = true)
func _b2_bezel(seg: int, glass: bool) -> Part:
	var lr := B2_LR
	if glass:
		var prof := _pv([Vector2(B2_XL, 0.0), Vector2(B2_XL, lr), Vector2(0.1, lr + 0.05), Vector2(0.0, lr + 0.15), Vector2(0.0, lr + 0.38),
			Vector2(0.07, lr + 0.45), Vector2(B2_X0 + 0.2, lr + 0.45), Vector2(B2_X0 + 0.2, 0.0)])
		return lathe_y(prof, seg, BLK, B2_AY, [false, false, true, false, true, false, false], false,
			[GLASS, DARK, BLK, BLK, BLK, BLK, BLK])
	# ocular (visão de mira): anel fechado, com a boca da frente abrindo bem mais que a visão do olho
	var prof2 := _pv([Vector2(B2_XL, lr), Vector2(0.1, lr + 0.05), Vector2(0.0, lr + 0.15), Vector2(0.0, lr + 0.38), Vector2(0.07, lr + 0.45),
		Vector2(B2_X0 + 0.2, lr + 0.45), Vector2(B2_X0 + 0.2, lr + 0.3)])
	return lathe_y(prof2, seg, BLK, B2_AY, [false, true, false, true, false, false, false], true,
		[DARK, BLK, BLK, BLK, BLK, BLK, DARK])

## quatro parafusos nos cantos da traseira do corpo
func _b2_screws(seg: int) -> Part:
	var p := Part.new()
	for q in [Vector2(-1.5, 1.38), Vector2(1.5, 1.38), Vector2(-1.5, -1.42), Vector2(1.5, -1.42)]:
		p.add(screw(Vector3(B2_X0 + 0.04, B2_AY + q.y, q.x), Vector3(B2_X0 - 0.07, B2_AY + q.y, q.x), 0.15, STEEL, seg))
	return p

func scope_2() -> Dictionary:
	var full := Part.new()
	full.add(_b2_bezel(SEG, true))
	full.add(prism(_b2_body_sec(), B2_X0, B2_X1, 0.2, BLK, 2, FRONT))
	# painéis em relevo dos lados
	for sd in [-1.0, 1.0]:
		var pn := prism(rrect(1.5, B2_AY - 1.15, 6.3, B2_AY + 0.75, 0.3, 3), B2_W - 0.05, B2_W + 0.09, 0.05, BLK, 1, SIDE)
		full.add(pn if sd > 0.0 else pn.xf(mirror_s()))
	# botão do brilho na esquerda: disco serrilhado, tampa e a marca branca
	full.add(prism(gear(4.1, B2_AY + 0.05, 0.92, 30, 0.05), -B2_W - 0.62, -B2_W + 0.02, 0.0, BLK, 1, SIDE))
	full.add(slathe(_pv([Vector2(-B2_W - 0.6, 0.0), Vector2(-B2_W - 0.6, 0.7), Vector2(-B2_W - 0.7, 0.62), Vector2(-B2_W - 0.7, 0.0)]), 26, BLK, 4.1, B2_AY + 0.05,
		[false, true, false]))
	full.add(prism(rrect(4.03, B2_AY + 0.32, 4.17, B2_AY + 0.62, 0.05, 1), -B2_W - 0.73, -B2_W - 0.66, 0.0, PAINT, 1, SIDE))
	# parafusos na direita
	for x in [2.2, 5.6]:
		full.add(screw(Vector3(x, B2_AY - 0.2, B2_W + 0.05), Vector3(x, B2_AY - 0.2, B2_W + 0.15), 0.17, STEEL, 10))
	# trilhinho em cima: base e cinco dentes
	var ty := B2_AY + B2_Y1 - 0.12
	full.add(prism(rrect(2.1, ty, 6.4, ty + 0.3, 0.08, 1), -0.95, 0.95, 0.06, BLK, 1, SIDE))
	for i in 5:
		var x0 := 2.3 + float(i) * 0.86
		full.add(prism(_pv([Vector2(-0.98, ty + 0.25), Vector2(0.98, ty + 0.25), Vector2(0.84, ty + 0.62), Vector2(-0.84, ty + 0.62)]), x0, x0 + 0.42, 0.04, BLK, 1, FRONT))
	# objetiva: para-sol com a borda, vidro afundado
	var op := _pv([Vector2(B2_X1 - 0.3, 0.0), Vector2(B2_X1 - 0.3, B2_OR), Vector2(B2_X1 + 1.45, B2_OR), Vector2(B2_X1 + 1.55, B2_OR + 0.08),
		Vector2(B2_XO - 0.06, B2_OR + 0.08), Vector2(B2_XO, B2_OR + 0.02), Vector2(B2_XO, B2_OR - 0.2), Vector2(B2_XO - 0.42, B2_OR - 0.3),
		Vector2(B2_XO - 0.42, 0.0)])
	full.add(lathe_y(op, SEG, BLK, B2_AY, [false, false, true, false, true, true, false, false], false,
		[BLK, BLK, BLK, BLK, BLK, BLK, DARK, GLASS]))
	# trava no trilho embaixo do corpo
	full.add(rail_clamp(1.3, 6.5, B2_AY + B2_Y0 + 0.35, 3.9))
	full.add(_b2_screws(10))
	# ocular (visão de mira): borda redonda e a traseira do corpo, com o furo
	var oc := Part.new()
	oc.add(_b2_bezel(SEG_O, false))
	oc.add(_b2_screws(16))
	var c := Vector2(0.0, B2_AY)
	var sec := ray_poly(_b2_body_sec(0.0, 16), 128, c)
	var sec_in := ray_poly(_b2_body_sec(0.2, 16), 128, c)
	var hole := B2_LR + 0.42
	oc.add(tube([sec_in, sec, sec], [circ_like(sec_in, hole, c), circ_like(sec, hole, c), circ_like(sec, hole, c)],
		[B2_X0, B2_X0 + 0.2, B2_X0 + 0.9], BLK, [true, false]))
	return {"full": full, "ocular": oc, "xm": 3.9, "xl": B2_XL, "ay": B2_AY, "lens_r": B2_LR, "eye_d": B2_LR / LENS_K,
		"ring_r": 2.05, "ring_b": B2_XL - B2_X0, "shadow": 0.13}

# ---------------- mais ajudas ----------------
## perfil em lista [x, raio, material do pedaço até o próximo ponto, quina?] (o último ponto só fecha)
func plathe(spec: Array, seg: int, y: float, loop := false) -> Part:
	return plathe_warp(spec, seg, y, loop, Callable())

## o mesmo, mas cada ponto pode andar em x conforme o ângulo (warp.call(índice, ângulo); ângulo 0 = em cima,
## PI/2 = direita): abas e costelas da borracha da ocular
func plathe_warp(spec: Array, seg: int, y: float, loop: bool, warp: Callable) -> Part:
	var part := Part.new()
	var rows := []
	for i in spec.size():
		var e: Array = spec[i]
		var x := float(e[0])
		var r := float(e[1])
		var row := PackedInt32Array()
		if r <= 0.00001:
			row.append(part.vert(Vector3(x, y, 0.0)))
		else:
			for k in seg:
				var a := TAU * float(k) / float(seg)
				var dx := float(warp.call(i, a)) if warp.is_valid() else 0.0
				row.append(part.vert(Vector3(x + dx, y + r * cos(a), r * sin(a))))
		rows.append(row)
	var ns := spec.size() if loop else spec.size() - 1
	for i in ns:
		var A: PackedInt32Array = rows[i]
		var B: PackedInt32Array = rows[(i + 1) % spec.size()]
		var e: Array = spec[i]
		var mm: int = (int(e[2]) if e.size() > 2 else BLK) | (E if (e.size() > 3 and bool(e[3])) else 0)
		if A.size() == 1 and B.size() == 1:
			continue
		for k in seg:
			var k2 := (k + 1) % seg
			if A.size() == 1:
				part.tri(A[0], B[k], B[k2], mm)
			elif B.size() == 1:
				part.tri(A[k], B[0], A[k2], mm)
			else:
				part.tri(A[k], B[k], B[k2], mm)
				part.tri(A[k], B[k2], A[k2], mm)
	return part.orient()

## anel serrilhado com furo (dentes por fora, n dentes de profundidade d), de x0 a x1, chanfro c nas pontas
func gear_ring(x0: float, x1: float, ro: float, ri: float, n: int, d: float, y: float, mat := BLK, c := 0.06) -> Part:
	var g := PackedVector2Array()
	var gc := PackedVector2Array()
	var gi := PackedVector2Array()
	for k in n * 4:
		var a := TAU * float(k) / float(n * 4)
		var rr := ro if (k % 4 == 0 or k % 4 == 1) else ro - d
		g.append(Vector2(cos(a) * rr, y + sin(a) * rr))
		gc.append(Vector2(cos(a) * (rr - c), y + sin(a) * (rr - c)))
		gi.append(Vector2(cos(a) * ri, y + sin(a) * ri))
	return tube([gc, g, g, gc], [gi, gi, gi, gi], [x0, x0 + c, x1 - c, x1], mat, [true, false, true])

## anel de luneta (aperta o tubo de raio tr) no x, com a base até a trava e dois parafusos de cada lado
func scope_ring(x: float, tr: float, ay: float, w := 0.7, seg := SEG) -> Part:
	var p := Part.new()
	var ro := tr + 0.5
	p.add(plathe([[x - w, tr - 0.05], [x - w, ro - 0.08, BLK, true], [x - w + 0.08, ro], [x + w - 0.08, ro, BLK, true], [x + w, ro - 0.08], [x + w, tr - 0.05]], seg, ay, true))
	p.add(prism(rrect(x - w, 0.4, x + w, ay - tr + 0.2, 0.1, 2), -1.25, 1.25, 0.08, BLK, 2, SIDE))
	for sd in [-1.0, 1.0]:
		for dx in [-0.38, 0.38]:
			p.add(screw(Vector3(x + dx, ay + 0.3, sd * (ro - 0.12)), Vector3(x + dx, ay + 0.3, sd * (ro + 0.08)), 0.13, STEEL, 10))
	return p

# ---------------- 3x "Trilha": tubo compacto com bloco no meio ----------------
## Tubo de 26 mm. Ocular de borracha com abas dos lados (tapam a luz que vem de lado) e costelas por fora, anel
## serrilhado do foco, bloco do meio com duas tampas baixas (em cima e na direita, com a marca branca) e o botão
## serrilhado do brilho na esquerda, objetiva que abre um pouco, pedestal inteiriço até a trava.
const T3_AY := 4.2
const T3_XL := 0.55
const T3_LR := 1.53
const T3_ER := 1.8
const T3_TR := 1.3
const T3_SX0 := 6.6
const T3_SX1 := 10.2
const T3_XO := 16.2
const T3_WING := 0.32

func _t3_wing(i: int, a: float, i0: int, i1: int) -> float:
	if i < i0 or i > i1:
		return 0.0
	var sv := absf(sin(a))
	return -T3_WING * sv * sv * sv

## borracha da ocular: da lente até a frente da borracha
func _t3_cup() -> Array:
	var lr := T3_LR
	var er := T3_ER
	return [[T3_XL, lr, DARK], [0.12, lr + 0.07, RUBBER, true], [0.0, lr + 0.11, RUBBER], [0.0, er - 0.1, RUBBER, true],
		[0.1, er, RUBBER], [0.55, er, RUBBER], [0.62, er - 0.05, RUBBER], [0.86, er - 0.05, RUBBER], [0.93, er, RUBBER],
		[1.3, er, RUBBER], [1.37, er - 0.05, RUBBER], [1.61, er - 0.05, RUBBER], [1.68, er, RUBBER], [2.3, er, RUBBER, true],
		[2.36, er - 0.1, BLK]]

func scope_3() -> Dictionary:
	var ay := T3_AY
	var full := Part.new()
	var cup: Array = [[T3_XL, 0.0, GLASS]] + _t3_cup() + [[2.36, 0.0]]
	full.add(plathe_warp(cup, SEG, ay, false, _t3_wing.bind(2, 5)))
	full.add(plathe([[2.25, 0.0], [2.25, 1.76], [2.4, 1.8, BLK, true], [3.4, 1.8, BLK, true], [3.5, 1.74], [4.7, T3_TR], [4.9, T3_TR], [4.9, 0.0]], SEG, ay))
	full.add(gear_ring(2.5, 3.3, 1.88, 1.6, 40, 0.06, ay))
	full.add(plathe([[4.6, 0.0], [4.6, T3_TR], [13.2, T3_TR], [13.2, 0.0]], SEG, ay))
	full.add(prism(rr4(-1.62, ay - 1.5, 1.62, ay + 1.55, 0.5, 0.62, 4), T3_SX0, T3_SX1, 0.15, BLK, 2, FRONT))
	var cx := (T3_SX0 + T3_SX1) * 0.5
	# tampa de cima e da direita (baixas, lisas, com a marca branca) e o botão do brilho na esquerda
	full.add(vcyl(cx, 0.0, ay + 1.45, ay + 2.12, 0.92, BLK, 28))
	full.add(prism(rrect(cx - 0.04, -0.62, cx + 0.04, -0.12, 0.02, 1), ay + 2.1, ay + 2.135, 0.0, PAINT, 1, TOP))
	full.add(slathe(_pv([Vector2(1.5, 0.0), Vector2(1.5, 0.92), Vector2(2.1, 0.92), Vector2(2.18, 0.84), Vector2(2.18, 0.0)]), 28, BLK, cx, ay, [false, false, true, false]))
	full.add(prism(rrect(cx - 0.04, ay + 0.12, cx + 0.04, ay + 0.62, 0.02, 1), 2.17, 2.205, 0.0, PAINT, 1, SIDE))
	full.add(prism(gear(cx, ay, 1.0, 32, 0.06), -2.2, -1.5, 0.0, BLK, 1, SIDE))
	full.add(slathe(_pv([Vector2(-2.2, 0.0), Vector2(-2.2, 0.78), Vector2(-2.3, 0.7), Vector2(-2.3, 0.0)]), 26, BLK, cx, ay, [false, true, false]))
	full.add(prism(rrect(cx - 0.07, ay + 0.42, cx + 0.07, ay + 0.56, 0.05, 1), -2.335, -2.29, 0.0, PAINT, 1, SIDE))
	# objetiva
	var xo := T3_XO
	full.add(plathe([[13.0, 0.0], [13.0, T3_TR], [14.3, 1.72], [15.55, 1.72, BLK, true], [15.62, 1.8], [xo - 0.05, 1.8, BLK, true], [xo, 1.75, BLK, true],
		[xo, 1.57, DARK], [xo - 0.4, 1.5, GLASS], [xo - 0.4, 0.0]], SEG, ay))
	# pedestal inteiriço e a trava
	full.add(prism(rrect(T3_SX0 + 0.25, 0.5, T3_SX1 - 0.25, ay - 1.3, 0.15, 2), -1.35, 1.35, 0.1, BLK, 2, SIDE))
	for sd in [-1.0, 1.0]:
		var rec := prism(rrect(T3_SX0 + 0.9, 1.15, T3_SX1 - 0.9, ay - 2.05, 0.3, 3), 1.33, 1.37, 0.0, DARK, 1, SIDE)
		full.add(rec if sd > 0.0 else rec.xf(mirror_s()))
	full.add(rail_clamp(T3_SX0 - 0.2, T3_SX1 + 0.2, 0.7, cx))
	# ocular: a borracha com as abas
	var oc := Part.new()
	var cup2: Array = _t3_cup().slice(0, 9) + [[1.0, T3_ER - 0.05, DARK]]
	oc.add(plathe_warp(cup2, SEG_O, ay, true, _t3_wing.bind(1, 4)))
	return {"full": full, "ocular": oc, "xm": cx, "xl": T3_XL, "ay": ay, "lens_r": T3_LR, "eye_d": T3_LR / LENS_K,
		"ring_r": T3_ER, "ring_b": T3_XL - 0.1, "shadow": 0.14}

# ---------------- 4x "Farol": corpo de oito faces ----------------
## Corpo forjado de oito faces (quinas chanfradas), ocular redonda de borracha saindo da traseira (com quatro
## parafusos nas faces de quina em volta), tampas de cima e da direita protegidas por duas abas cada, para-sol
## redondo na frente, trava de soltar rápido com duas alavancas na esquerda.
const F4_AY := 4.6
const F4_XL := 0.9
const F4_LR := 1.75
const F4_ER := 1.95
const F4_A := 2.5
const F4_C := 0.32
const F4_BX0 := 1.15
const F4_BX1 := 11.0
const F4_XO := 14.4

func _f4_cup() -> Array:
	var lr := F4_LR
	var er := F4_ER
	return [[F4_XL, lr, DARK], [0.1, lr + 0.05, RUBBER, true], [0.0, lr + 0.07, RUBBER], [0.0, er - 0.08, RUBBER, true],
		[0.1, er, RUBBER], [F4_BX0 + 0.3, er, BLK]]

func _f4_screws(seg: int) -> Part:
	var p := Part.new()
	for k in 4:
		var a := PI * 0.25 + PI * 0.5 * float(k)
		var q := Vector2(cos(a), sin(a)) * 2.2
		p.add(screw(Vector3(F4_BX0 + 0.04, F4_AY + q.y, q.x), Vector3(F4_BX0 - 0.07, F4_AY + q.y, q.x), 0.15, STEEL, seg))
	return p

func scope_4() -> Dictionary:
	var ay := F4_AY
	var full := Part.new()
	full.add(plathe([[F4_XL, 0.0, GLASS]] + _f4_cup() + [[F4_BX0 + 0.3, 0.0]], SEG, ay))
	full.add(prism(octa(F4_A, F4_C, ay), F4_BX0, F4_BX1, 0.14, BLK, 1, FRONT))
	full.add(_f4_screws(10))
	# tampa de cima com as duas abas
	var tx := 6.2
	full.add(vcyl(tx, 0.0, ay + 2.3, ay + 2.95, 0.78, BLK, 28))
	full.add(prism(rrect(tx - 0.04, -0.55, tx + 0.04, -0.1, 0.02, 1), ay + 2.94, ay + 2.965, 0.0, PAINT, 1, TOP))
	var fin := fillet(_pv([Vector2(tx - 1.3, ay + 2.3), Vector2(tx + 1.3, ay + 2.3), Vector2(tx + 1.0, ay + 3.15), Vector2(tx - 1.0, ay + 3.15)]), 0.25, 3)
	full.add(prism(fin, 0.95, 1.25, 0.05, BLK, 1, SIDE))
	full.add(prism(fin, 0.95, 1.25, 0.05, BLK, 1, SIDE).xf(mirror_s()))
	# tampa da direita com as abas em cima e embaixo
	full.add(slathe(_pv([Vector2(2.3, 0.0), Vector2(2.3, 0.78), Vector2(2.88, 0.78), Vector2(2.95, 0.7), Vector2(2.95, 0.0)]), 28, BLK, tx, ay, [false, false, true, false]))
	full.add(prism(rrect(tx - 0.04, ay + 0.1, tx + 0.04, ay + 0.55, 0.02, 1), 2.94, 2.97, 0.0, PAINT, 1, SIDE))
	var fin2 := fillet(_pv([Vector2(tx - 1.3, 2.3), Vector2(tx + 1.3, 2.3), Vector2(tx + 1.0, 3.15), Vector2(tx - 1.0, 3.15)]), 0.25, 3)
	full.add(prism(fin2, ay + 0.95, ay + 1.25, 0.05, BLK, 1, TOP))
	full.add(prism(fin2, ay - 1.25, ay - 0.95, 0.05, BLK, 1, TOP))
	# para-sol redondo
	var xo := F4_XO
	full.add(plathe([[F4_BX1 - 0.2, 0.0], [F4_BX1 - 0.2, 2.0], [13.6, 2.0, BLK, true], [13.68, 2.08], [xo - 0.05, 2.08, BLK, true], [xo, 2.03, BLK, true],
		[xo, 1.82, DARK], [xo - 0.42, 1.75, GLASS], [xo - 0.42, 0.0]], SEG, ay))
	# trava: dois pés, garras e as alavancas na esquerda
	full.add(rail_clamp(2.0, 10.0, 0.6, 6.0))
	for px in [2.4, 8.1]:
		full.add(prism(rrect(px, 0.4, px + 1.5, ay - 2.3, 0.12, 2), -1.3, 1.3, 0.1, BLK, 2, SIDE))
		var lv := fillet(_pv([Vector2(px - 0.1, -0.75), Vector2(px + 0.35, -0.75), Vector2(px + 1.85, 0.95), Vector2(px + 1.4, 0.95)]), 0.15, 2)
		full.add(prism(lv, -1.9, -1.58, 0.05, BLK, 1, SIDE))
		full.add(screw(Vector3(px + 0.12, -0.55, -1.86), Vector3(px + 0.12, -0.55, -1.98), 0.16, STEEL, 10))
	# ocular: a borracha, a traseira do corpo (oito faces) com o furo e os parafusos
	var oc := Part.new()
	oc.add(plathe(_f4_cup().slice(0, 5) + [[0.8, F4_ER, RUBBER], [0.85, F4_ER - 0.08, DARK]], SEG_O, ay, true))
	var c := Vector2(0.0, ay)
	var o0 := ray_poly(octa(F4_A - 0.14, F4_C, ay), 128, c)
	var o1 := ray_poly(octa(F4_A, F4_C, ay), 128, c)
	oc.add(tube([o0, o1, o1], [circ_like(o0, F4_ER - 0.04, c), circ_like(o1, F4_ER - 0.04, c), circ_like(o1, F4_ER - 0.04, c)],
		[F4_BX0, F4_BX0 + 0.14, F4_BX0 + 0.3], BLK, [true, false]))
	return {"full": full, "ocular": oc, "xm": 6.0, "xl": F4_XL, "ay": ay, "lens_r": F4_LR, "eye_d": F4_LR / LENS_K,
		"ring_r": F4_A, "ring_b": F4_XL - F4_BX0 - 0.14, "shadow": 0.15}

# ---------------- 6x "Mira-fina": tubo de 30 mm com torres ----------------
## Tubo de 30 mm, ocular de borracha fina com o anel serrilhado grande do foco logo atrás (os dentes aparecem em volta
## na mira), torres serrilhadas em cima (altura) e na direita (vento), botão grande na esquerda, objetiva que abre
## para 47 mm com para-sol, dois anéis com quatro parafusos cada.
const M6_AY := 4.9
const M6_XL := 0.7
const M6_LR := 1.69
const M6_RR := 1.9
const M6_KR := 2.3
const M6_TR := 1.5
const M6_XO := 24.0

func _m6_cup() -> Array:
	var lr := M6_LR
	return [[M6_XL, lr, DARK], [0.1, lr + 0.04, RUBBER, true], [0.0, lr + 0.06, RUBBER], [0.0, M6_RR - 0.07, RUBBER, true],
		[0.08, M6_RR, RUBBER], [0.7, M6_RR, BLK]]

func scope_6() -> Dictionary:
	var ay := M6_AY
	var full := Part.new()
	full.add(plathe([[M6_XL, 0.0, GLASS]] + _m6_cup() + [[2.05, M6_RR], [2.05, 0.0]], SEG, ay))
	full.add(gear_ring(0.65, 1.95, M6_KR, 1.86, 48, 0.1, ay))
	full.add(plathe([[1.9, 0.0], [1.9, 2.0], [3.6, 2.0, BLK, true], [3.75, 1.9], [5.3, M6_TR], [5.5, M6_TR], [5.5, 0.0]], SEG, ay))
	full.add(plathe([[5.2, 0.0], [5.2, M6_TR], [17.6, M6_TR], [17.6, 0.0]], SEG, ay))
	# bloco das torres
	var tx := 11.3
	full.add(plathe([[9.6, 0.0], [9.6, 1.75], [9.75, 1.9, BLK, true], [12.85, 1.9, BLK, true], [13.0, 1.75], [13.0, 0.0]], SEG, ay))
	# torre de cima: colar liso, tampa serrilhada, disco e a marca
	full.add(vcyl(tx, 0.0, ay + 1.7, ay + 2.05, 1.05, BLK, 32))
	full.add(prism(gear(tx, 0.0, 1.12, 36, 0.06), ay + 2.0, ay + 2.85, 0.0, BLK, 1, TOP))
	full.add(vcyl(tx, 0.0, ay + 2.82, ay + 2.95, 0.98, BLK, 32))
	full.add(prism(rrect(tx - 0.04, -1.08, tx + 0.04, -0.7, 0.02, 1), ay + 1.75, ay + 2.06, 0.0, PAINT, 1, TOP))
	# torre da direita
	full.add(slathe(_pv([Vector2(1.7, 0.0), Vector2(1.7, 1.05), Vector2(2.05, 1.05), Vector2(2.05, 0.0)]), 32, BLK, tx, ay))
	full.add(prism(gear(tx, ay, 1.12, 36, 0.06), 2.0, 2.8, 0.0, BLK, 1, SIDE))
	full.add(slathe(_pv([Vector2(2.78, 0.0), Vector2(2.78, 0.98), Vector2(2.9, 0.9), Vector2(2.9, 0.0)]), 32, BLK, tx, ay, [false, true, false]))
	full.add(prism(rrect(tx - 0.04, ay + 0.7, tx + 0.04, ay + 1.08, 0.02, 1), 1.75, 2.06, 0.0, PAINT, 1, SIDE))
	# botão grande da esquerda
	full.add(slathe(_pv([Vector2(-2.05, 0.0), Vector2(-2.05, 1.05), Vector2(-1.7, 1.05), Vector2(-1.7, 0.0)]), 32, BLK, tx, ay))
	full.add(prism(gear(tx, ay, 1.32, 44, 0.05), -2.65, -2.0, 0.0, BLK, 1, SIDE))
	full.add(slathe(_pv([Vector2(-2.63, 0.0), Vector2(-2.63, 1.0), Vector2(-2.74, 0.9), Vector2(-2.74, 0.0)]), 32, BLK, tx, ay, [false, true, false]))
	full.add(prism(rrect(tx - 0.07, ay + 0.62, tx + 0.07, ay + 0.76, 0.05, 1), -2.775, -2.73, 0.0, PAINT, 1, SIDE))
	# objetiva
	var xo := M6_XO
	full.add(plathe([[17.3, 0.0], [17.3, M6_TR], [20.0, 2.3], [21.0, 2.3, BLK, true], [21.08, 2.38], [xo - 0.06, 2.38, BLK, true], [xo, 2.32, BLK, true],
		[xo, 2.12, DARK], [xo - 0.5, 2.05, GLASS], [xo - 0.5, 0.0]], SEG, ay))
	# anéis e travas
	for rx in [6.6, 15.9]:
		full.add(scope_ring(rx, M6_TR, ay))
		full.add(rail_clamp(rx - 0.95, rx + 0.95, 0.6, rx))
	# ocular: a borracha e o anel serrilhado
	var oc := Part.new()
	oc.add(plathe(_m6_cup() + [[1.15, M6_RR - 0.05, DARK]], SEG_O, ay, true))
	oc.add(gear_ring(0.65, 1.2, M6_KR, 1.86, 48, 0.1, ay))
	return {"full": full, "ocular": oc, "xm": 9.5, "xl": M6_XL, "ay": ay, "lens_r": M6_LR, "eye_d": M6_LR / LENS_K,
		"ring_r": M6_KR - 0.06, "ring_b": M6_XL - 0.65, "shadow": 0.16}

# ---------------- 8x "Longo": tubo de 34 mm, objetiva de 56 mm ----------------
## Tubo grosso de 34 mm, ocular funda de borracha com a borda de trás em ondas (costelas), corpo da ocular com o anel
## serrilhado, torres altas (altura e vento) e a roda grande de foco na esquerda, objetiva de 56 mm com para-sol
## comprido, montagem inteiriça (dois anéis ligados pela base) com duas travas.
const L8_AY := 5.6
const L8_XL := 1.2
const L8_LR := 2.01
const L8_CR := 2.3
const L8_TR := 1.7
const L8_XO := 31.0

func _l8_rib(i: int, a: float, i0: int, i1: int) -> float:
	if i < i0 or i > i1:
		return 0.0
	var w := maxf(0.0, cos(a * 16.0))
	return -0.075 * w * w

func _l8_cup() -> Array:
	var lr := L8_LR
	return [[L8_XL, lr, DARK], [0.2, lr + 0.05, RUBBER, true], [0.0, lr + 0.09, RUBBER], [0.0, L8_CR - 0.09, RUBBER, true],
		[0.1, L8_CR, RUBBER], [1.3, L8_CR, BLK], [1.35, 2.26, BLK]]

func scope_8() -> Dictionary:
	var ay := L8_AY
	var full := Part.new()
	full.add(plathe_warp([[L8_XL, 0.0, GLASS]] + _l8_cup() + [[1.6, 2.26], [1.6, 0.0]], SEG, ay, false, _l8_rib.bind(3, 4)))
	full.add(plathe([[1.5, 0.0], [1.5, 2.26], [4.2, 2.26, BLK, true], [4.35, 2.18], [6.0, L8_TR], [6.2, L8_TR], [6.2, 0.0]], SEG, ay))
	full.add(gear_ring(2.3, 3.6, 2.36, 2.0, 52, 0.07, ay))
	full.add(plathe([[5.9, 0.0], [5.9, L8_TR], [22.2, L8_TR], [22.2, 0.0]], SEG, ay))
	# bloco das torres
	var tx := 14.0
	full.add(plathe([[11.8, 0.0], [11.8, 1.98], [11.95, 2.15, BLK, true], [16.05, 2.15, BLK, true], [16.2, 1.98], [16.2, 0.0]], SEG, ay))
	# torre de cima: colar, tampa serrilhada alta com o anel branco do zero, disco
	full.add(vcyl(tx, 0.0, ay + 1.95, ay + 2.3, 1.3, BLK, 36))
	full.add(prism(gear(tx, 0.0, 1.38, 44, 0.06), ay + 2.25, ay + 3.55, 0.0, BLK, 1, TOP))
	full.add(vcyl(tx, 0.0, ay + 2.6, ay + 2.66, 1.4, PAINT, 36))
	full.add(vcyl(tx, 0.0, ay + 3.52, ay + 3.66, 1.25, BLK, 36))
	full.add(prism(rrect(tx - 0.045, -1.34, tx + 0.045, -0.9, 0.02, 1), ay + 2.0, ay + 2.31, 0.0, PAINT, 1, TOP))
	# torre da direita
	full.add(slathe(_pv([Vector2(1.95, 0.0), Vector2(1.95, 1.3), Vector2(2.3, 1.3), Vector2(2.3, 0.0)]), 36, BLK, tx, ay))
	full.add(prism(gear(tx, ay, 1.38, 44, 0.06), 2.25, 3.3, 0.0, BLK, 1, SIDE))
	full.add(slathe(_pv([Vector2(3.28, 0.0), Vector2(3.28, 1.25), Vector2(3.42, 1.15), Vector2(3.42, 0.0)]), 36, BLK, tx, ay, [false, true, false]))
	full.add(prism(rrect(tx - 0.045, ay + 0.9, tx + 0.045, ay + 1.34, 0.02, 1), 2.0, 2.31, 0.0, PAINT, 1, SIDE))
	# roda grande de foco na esquerda
	full.add(slathe(_pv([Vector2(-2.3, 0.0), Vector2(-2.3, 1.2), Vector2(-1.95, 1.2), Vector2(-1.95, 0.0)]), 36, BLK, tx, ay))
	full.add(prism(gear(tx, ay, 2.0, 60, 0.06), -2.95, -2.25, 0.0, BLK, 1, SIDE))
	full.add(slathe(_pv([Vector2(-2.93, 0.0), Vector2(-2.93, 1.1), Vector2(-3.05, 1.0), Vector2(-3.05, 0.0)]), 32, BLK, tx, ay, [false, true, false]))
	full.add(prism(rrect(tx - 0.07, ay + 1.62, tx + 0.07, ay + 1.86, 0.05, 1), -2.985, -2.94, 0.0, PAINT, 1, SIDE))
	# objetiva de 56 mm
	var xo := L8_XO
	full.add(plathe([[22.0, 0.0], [22.0, L8_TR], [25.5, 2.95], [26.4, 2.95, BLK, true], [26.5, 3.05], [xo - 0.07, 3.05, BLK, true], [xo, 2.98, BLK, true],
		[xo, 2.75, DARK], [xo - 0.6, 2.65, GLASS], [xo - 0.6, 0.0]], SEG, ay))
	# montagem inteiriça: dois anéis, a base que liga e duas travas
	for rx in [7.6, 19.0]:
		full.add(scope_ring(rx, L8_TR, ay, 0.8))
	full.add(prism(rrect(6.8, 0.35, 19.8, 1.3, 0.25, 3), -1.2, 1.2, 0.1, BLK, 2, SIDE))
	full.add(rail_clamp(6.7, 10.2, 0.6, 8.45))
	full.add(rail_clamp(16.4, 19.9, 0.6, 18.15))
	# ocular: a borracha funda com as costelas
	var oc := Part.new()
	oc.add(plathe_warp(_l8_cup() + [[1.6, 2.2, DARK]], SEG_O, ay, true, _l8_rib.bind(2, 3)))
	return {"full": full, "ocular": oc, "xm": 13.3, "xl": L8_XL, "ay": ay, "lens_r": L8_LR, "eye_d": L8_LR / LENS_K,
		"ring_r": L8_CR, "ring_b": L8_XL - 0.1, "shadow": 0.18}

# ---------------- 2x a 10x "Vigia" (luneta_tat): tática de caixa, zoom variável, medidor a laser e telinha ----------------
## Luneta tática de caixa, nada redondo à vista: corpo de alumínio preto com seção de retângulo chanfrado em três blocos
## (a cabeça alta atrás, a cintura no meio com as costelas de pegar e o bloco da objetiva na frente, ligados por rampas
## de 45 graus). Ocular de borracha em formato de viseira: a janela é larga, com os cantos de cima bem chanfrados e os
## de baixo pouco; o aro é fino em cima e mais grosso dos lados e embaixo e, por dentro, abre para o olho (túnel preto
## fosco). Logo acima da ocular, na traseira da cabeça, a telinha do medidor: vidro aceso de leve numa moldura saliente,
## inclinado para o olho, com o capuz em U por cima e a luzinha âmbar do lado (o número da distância o HUD acende em
## cima do vidro, pelos cantos da meta "tela"). Na esquerda a roda serrilhada do zoom (disco sobre uma base, tampa de
## cerâmica clara com a marca branca, a marca fixa em cima e cinco riscos em volta), escondida atrás da cabeça quando
## vista do olho; na direita da cabeça a placa com o botão do laser. Por cima do corpo corre o módulo do medidor a laser
## em cerâmica clara (a espinha), baixo atrás e mais alto na frente (sem passar da cabeça), onde ficam as duas janelas
## âmbar das lentes (a grande recebe, a pequena emite) acima do para-sol; o botão de borracha fica no topo dele e mais
## dois no topo da cabeça. Na direita a tampa da pilha retangular com a trava e dois parafusos; na esquerda do bloco da
## objetiva a placa com três rasgos. Na frente o para-sol de parede grossa cortado em ângulo (mais comprido em cima) com
## o vidro azulado retangular chanfrado lá dentro. Embaixo os dois pés em trapézio, a barra chata entre eles e as duas
## travas no trilho. Material: menos relevo e manchas (meta "ruido") e quinas mais gastas que nas outras lunetas.
const TV_AY := 4.0      # eixo acima do trilho
const TV_XL := 0.55     # vidro da ocular (a janela)
const TV_WW := 2.05     # janela: meia largura
const TV_WH := 1.45     # meia altura (= "lens_r")
const TV_CT := 0.6      # chanfro dos cantos de cima (45 graus)
const TV_CB := 0.3      # chanfro dos cantos de baixo
const TV_RQ := 0.1      # raio dos cantos da janela
const TV_LH := 0.23     # meia altura da janela na tela / altura da tela ("lens_h"; nas redondas vale gun.SCOPE_LENS_H)
const TV_XM := 14.0     # origem do modelo (encaixe no trilho)
const TV_XB := 1.12     # traseira da cabeça
const TV_XO := 20.6     # frente do bloco da objetiva (começa o para-sol)
const TV_HXF := 22.25   # frente do módulo do medidor
const TV_WX := 4.6      # roda do zoom: centro em x
const TV_WY := -0.2     # centro em y (a partir do eixo)
const TV_WR := 1.3      # raio da roda
const TV_DS := 0.96     # telinha: meia largura do vidro
const TV_DY0 := 2.06    # fundo e topo do vidro (a partir do eixo)
const TV_DY1 := 2.5
const TV_DX := 0.9      # vidro da telinha (antes de inclinar)
const TV_TILT := 10.0   # inclinação da telinha para o olho (graus; o topo vai para trás)
## estações do corpo [x, meia largura, topo, fundo (a partir do eixo), chanfro de cima, de baixo]: a quina de trás, a
## cabeça, a rampa, a cintura, a rampa, o bloco da objetiva e a quina da frente
const TV_BODY := [
	[0.98, 2.67, 2.8, 2.0, 0.82, 0.52], [TV_XB, 2.72, 2.85, 2.05, 0.85, 0.55], [6.4, 2.72, 2.82, 2.05, 0.85, 0.55],
	[6.5, 2.67, 2.74, 1.99, 0.83, 0.53], [7.35, 2.09, 1.79, 1.66, 0.7, 0.45], [7.45, 2.05, 1.72, 1.62, 0.68, 0.44],
	[13.35, 2.05, 1.72, 1.62, 0.68, 0.44], [13.45, 2.09, 1.79, 1.67, 0.7, 0.46], [14.2, 2.5, 2.0, 1.9, 0.78, 0.53],
	[14.3, 2.55, 2.05, 1.95, 0.8, 0.55], [TV_XO - 0.08, 2.55, 2.05, 1.95, 0.8, 0.55], [TV_XO, 2.47, 1.97, 1.87, 0.75, 0.5]]
## estações do módulo do medidor [x, topo, fundo] (a partir do eixo; o fundo sobe na frente para ficar em cima do
## para-sol)
const TV_SPINE := [[6.2, 2.45, 1.3], [16.9, 2.45, 1.3], [17.0, 2.47, 1.3], [17.9, 2.68, 1.3], [18.0, 2.72, 1.3],
	[20.4, 2.72, 1.3], [20.5, 2.72, 1.98], [TV_HXF - 0.1, 2.72, 1.98], [TV_HXF, 2.64, 2.06]]

## contorno de retângulo chanfrado (s, y) em volta de (0, cy): meia largura hw, topo cy + ht, fundo cy - hb, chanfros
## de 45 graus ct (cantos de cima) e cb (de baixo), os 8 cantos arredondados com raio rq (seg pedaços cada); sempre
## 8 * (seg + 1) pontos, anti-horário, começando embaixo na direita (contornos com o mesmo seg se ligam ponto a ponto).
## É a mesma forma que os shaders da volta da luneta recortam na tela (assets/ui/luneta_*.gdshader, forma = 1).
static func _tv_poly(hw: float, ht: float, hb: float, ct: float, cb: float, rq: float, seg: int, cy: float) -> PackedVector2Array:
	var V := [Vector2(hw, cy - hb + cb), Vector2(hw, cy + ht - ct), Vector2(hw - ct, cy + ht), Vector2(-hw + ct, cy + ht),
		Vector2(-hw, cy + ht - ct), Vector2(-hw, cy - hb + cb), Vector2(-hw + cb, cy - hb), Vector2(hw - cb, cy - hb)]
	var out := PackedVector2Array()
	var t := rq * tan(PI / 8.0)
	for i in 8:
		var b: Vector2 = V[i]
		var a: Vector2 = V[(i + 7) % 8]
		var din := (b - a).normalized()
		var p1 := b - din * t
		var ctr := p1 + Vector2(-din.y, din.x) * rq
		var a1 := (p1 - ctr).angle()
		for k in seg + 1:
			out.append(ctr + Vector2.from_angle(a1 + PI * 0.25 * float(k) / float(seg)) * rq)
	return out

## janela vista do olho (e o vidro da ocular), estufada em d (o contorno anda d para fora)
static func _tv_win(d := 0.0, seg := 3) -> PackedVector2Array:
	return _tv_poly(TV_WW + d, TV_WH + d, TV_WH + d, TV_CT + d * 0.586, TV_CB + d * 0.586, maxf(0.03, TV_RQ + d), seg, TV_AY)

## ponto do desenho (x, y, s em cm) no modelo inteiro (m; origem em TV_XM, no topo do trilho)
static func _tv_m(q: Vector3) -> Vector3:
	return Vector3(q.z, q.y, -(q.x - TV_XM)) * 0.01

## corpo: seções de retângulo chanfrado ao longo de x (só a quina de trás e a da frente com a marca de quina: nas
## rampas o desgaste ficava tracejado, com cara de costura)
func _tv_body() -> Part:
	var secs := []
	var xs := []
	var ed := []
	for i in TV_BODY.size():
		var e: Array = TV_BODY[i]
		secs.append(_tv_poly(float(e[1]), float(e[2]), float(e[3]), float(e[4]), float(e[5]), 0.16, 2, TV_AY))
		xs.append(float(e[0]))
		ed.append(i == 0 or i == TV_BODY.size() - 2)
	return loft(secs, xs, BLK, ed)

## ocular de borracha em viseira, de x = 0 até "ate": por fora o aro fino em cima e grosso dos lados e embaixo (beirada
## arredondada), por dentro a janela abrindo para o olho (no modelo inteiro entra na cabeça; na meta "ocular" para no
## vidro)
func _tv_hood(ate: float) -> Part:
	var O0 := _tv_poly(TV_WW + 0.37, TV_WH + 0.16, TV_WH + 0.34, TV_CT + 0.12, TV_CB + 0.2, 0.2, 3, TV_AY)
	var O1 := _tv_poly(TV_WW + 0.45, TV_WH + 0.24, TV_WH + 0.42, TV_CT + 0.16, TV_CB + 0.25, 0.24, 3, TV_AY)
	var xs := [0.0, 0.08, TV_XL]
	var outer := [O0, O1, O1]
	var inner := [_tv_win(0.08), _tv_win(0.06), _tv_win(0.0)]
	if ate > TV_XL + 0.01:
		xs.append(ate)
		outer.append(_tv_poly(TV_WW + 0.5, TV_WH + 0.28, TV_WH + 0.47, TV_CT + 0.18, TV_CB + 0.28, 0.26, 3, TV_AY))
		inner.append(_tv_win(-0.1))
	return tube(outer, inner, xs, RUBBER, [true, false, false], DARK)

## telinha do medidor na traseira da cabeça, acima da ocular: moldura saliente, o vidro um tiquinho inclinado para o
## olho, o capuz em U por cima (teto e duas abas) e a luzinha âmbar do lado. Devolve [peça, cantos do vidro (x, y, s) vistos do olho: em cima à
## esquerda, em cima à direita, embaixo à direita, embaixo à esquerda]
func _tv_display() -> Array:
	var p := Part.new()
	var y0 := TV_AY + TV_DY0
	var y1 := TV_AY + TV_DY1
	var ob := rrect(-TV_DS - 0.15, y0 - 0.11, TV_DS + 0.15, y1 + 0.11, 0.12, 2)
	var ib := rrect(-TV_DS, y0, TV_DS, y1, 0.06, 2)
	p.add(tube([off(ob, -0.04), ob, ob], [ib, ib, ib], [0.72, 0.77, TV_XB - 0.1], BLK, [true, false], DARK))
	var T := about_s(Vector2(TV_DX, (y0 + y1) * 0.5), deg_to_rad(TV_TILT))
	p.add(prism(ib, TV_DX, TV_DX + 0.03, 0.0, VID_TELA, 1, FRONT).xf(T))
	var roof := _pv([Vector2(0.6, y1 + 0.11), Vector2(TV_XB, y1 + 0.11), Vector2(TV_XB, y1 + 0.21), Vector2(0.6, y1 + 0.19)])
	p.add(prism(roof, -TV_DS - 0.3, TV_DS + 0.3, 0.0, BLK, 1, SIDE))
	var tab := _pv([Vector2(0.6, y1 - 0.12), Vector2(0.6, y1 + 0.13), Vector2(TV_XB, y1 + 0.13), Vector2(TV_XB, y0 - 0.11)])
	p.add(prism(tab, TV_DS + 0.16, TV_DS + 0.29, 0.0, BLK, 1, SIDE))
	p.add(prism(tab, TV_DS + 0.16, TV_DS + 0.29, 0.0, BLK, 1, SIDE).xf(mirror_s()))
	var ls := TV_DS + 0.52
	var ly := (y0 + y1) * 0.5
	p.add(screw(Vector3(TV_XB - 0.1, ly, ls), Vector3(TV_XB - 0.17, ly, ls), 0.11, DARK, 14))
	p.add(screw(Vector3(TV_XB - 0.12, ly, ls), Vector3(TV_XB - 0.2, ly, ls), 0.065, GLOW, 12))
	var cs := []
	for q in [Vector2(-TV_DS, y1), Vector2(TV_DS, y1), Vector2(TV_DS, y0), Vector2(-TV_DS, y0)]:
		cs.append(T * Vector3(TV_DX, q.y, q.x))
	return [p, cs]

## roda do zoom na lateral esquerda da cabeça: base saliente, disco serrilhado, tampa de cerâmica com a marca branca,
## cinco riscos em volta (2x a 10x, de 50 graus para cada lado da marca fixa de cima; o de 10x mais comprido; o do meio
## na direção da marca da tampa) e a marca fixa em cima
func _tv_wheel() -> Part:
	var p := Part.new()
	var wy := TV_AY + TV_WY
	p.add(prism(rrect(TV_WX - 1.58, wy - 1.38, TV_WX + 1.58, wy + 1.5, 0.45, 3), -2.82, -2.62, 0.05, BLK, 1, SIDE))
	p.add(prism(gear(TV_WX, wy, TV_WR, 32, 0.09), -3.02, -2.7, 0.03, BLK, 1, SIDE))
	p.add(slathe(_pv([Vector2(-3.0, 0.0), Vector2(-3.0, 0.84), Vector2(-3.12, 0.74), Vector2(-3.12, 0.0)]), 28, CERA, TV_WX, wy,
		[false, true, false]))
	p.add(prism(rrect(TV_WX - 0.06, wy + 0.24, TV_WX + 0.06, wy + 0.64, 0.04, 1), -3.145, -3.11, 0.0, PAINT, 1, SIDE))
	for k in 5:
		var ln := 0.2 if k == 4 else 0.12
		var tk := prism(rrect(TV_WX + 1.36, wy - 0.025, TV_WX + 1.36 + ln, wy + 0.025, 0.015, 1), -2.845, -2.815, 0.0, PAINT, 1, SIDE)
		p.add(tk.xf(about_s(Vector2(TV_WX, wy), deg_to_rad(140.0 - 25.0 * float(k)))))
	p.add(prism(rrect(TV_WX - 0.05, TV_AY + 1.34, TV_WX + 0.05, TV_AY + 1.64, 0.03, 1), -2.745, -2.71, 0.0, PAINT, 1, SIDE))
	return p

## módulo do medidor a laser por cima do corpo (cerâmica): baixo atrás, cabeça alta na frente
func _tv_spine() -> Part:
	var secs := []
	var xs := []
	var ed := []
	var n := TV_SPINE.size()
	for i in n:
		var e: Array = TV_SPINE[i]
		var w := 1.3 if i < n - 1 else 1.22
		secs.append(_tv_poly(w, float(e[1]), -float(e[2]), 0.3, 0.08, 0.12, 2, TV_AY))
		xs.append(float(e[0]))
		ed.append(i == n - 2)
	return loft(secs, xs, CERA, ed)

## janela de lente do medidor na face da frente (fx): moldura preta saliente, fundo escuro e o vidro; retângulo
## (s0, y0)-(s1, y1) de cantos com raio r
func _tv_rf_win(fx: float, s0: float, y0: float, s1: float, y1: float, r: float, glass := VID_AM) -> Part:
	var p := Part.new()
	var ob := rrect(s0 - 0.08, y0 - 0.08, s1 + 0.08, y1 + 0.08, r + 0.06, 2)
	var ib := rrect(s0, y0, s1, y1, r, 2)
	p.add(tube([ob, ob, off(ob, -0.03)], [ib, ib, ib], [fx - 0.1, fx + 0.05, fx + 0.08], BLK, [false, true], DARK))
	p.add(prism(ib, fx + 0.005, fx + 0.025, 0.0, glass, 1, FRONT))
	return p

## para-sol: contorno de fora O e de dentro I (s, y), de x0 até a boca cortada em ângulo (xb embaixo, xt em cima), com
## a quina da boca chanfrada
func _tv_shade(O: PackedVector2Array, I: PackedVector2Array, x0: float, xb: float, xt: float) -> Part:
	var p := Part.new()
	var y0 := INF
	var y1 := -INF
	for q in O:
		y0 = minf(y0, q.y)
		y1 = maxf(y1, q.y)
	var specs := [[O, 0.0, true], [O, -0.05, false], [off(O, -0.05), 0.0, false], [I, 0.0, false], [I, 0.0, true]]
	var rows := []
	for sp in specs:
		var C: PackedVector2Array = sp[0]
		var row := PackedInt32Array()
		for q in C:
			var x := x0 if bool(sp[2]) else lerpf(xb, xt, clampf((q.y - y0) / (y1 - y0), 0.0, 1.0)) + float(sp[1])
			row.append(p.vert(Vector3(x, q.y, q.x)))
		rows.append(row)
	var mats := [BLK, BLK | E, BLK, DARK, BLK]
	var n := O.size()
	for i in rows.size():
		var A: PackedInt32Array = rows[i]
		var B: PackedInt32Array = rows[(i + 1) % rows.size()]
		for j in n:
			var j2 := (j + 1) % n
			p.tri(A[j], B[j], B[j2], mats[i])
			p.tri(A[j], B[j2], A[j2], mats[i])
	return p.orient()

func scope_tat() -> Dictionary:
	var ay := TV_AY
	var full := Part.new()
	# corpo, ocular de borracha e o vidro da janela
	full.add(_tv_body())
	full.add(_tv_hood(TV_XB + 0.1))
	full.add(prism(_tv_win(0.0), TV_XL, TV_XL + 0.03, 0.0, GLASS, 1, FRONT))
	# telinha em cima da ocular
	var dsp: Array = _tv_display()
	full.add(dsp[0])
	# dois botões de borracha no topo da cabeça (direita)
	for bx in [2.1, 3.2]:
		full.add(prism(rrect(bx, 0.95, bx + 0.75, 1.6, 0.18, 3), ay + 2.78, ay + 2.94, 0.05, RUBBER, 1, TOP))
	# roda do zoom na esquerda
	full.add(_tv_wheel())
	# lateral direita da cabeça: placa com dois parafusos e o botão do laser de borracha no meio
	full.add(prism(rrect(1.9, ay - 1.05, 5.7, ay + 1.25, 0.25, 3), 2.66, 2.8, 0.04, BLK, 1, SIDE))
	for q in [Vector2(2.35, ay + 0.85), Vector2(5.25, ay - 0.65)]:
		full.add(screw(Vector3(q.x, q.y, 2.78), Vector3(q.x, q.y, 2.87), 0.13, STEEL, 8))
	full.add(prism(rrect(3.25, ay - 0.4, 4.45, ay + 0.5, 0.22, 3), 2.76, 2.93, 0.05, RUBBER, 1, SIDE))
	# costelas de pegar nos dois lados da cintura
	for i in 4:
		var rx := 8.5 + float(i) * 1.15
		var rib := rrect(rx, ay - 0.95, rx + 0.45, ay + 0.85, 0.08, 1)
		full.add(prism(rib, 1.98, 2.22, 0.02, BLK, 1, SIDE))
		full.add(prism(rib, 1.98, 2.22, 0.02, BLK, 1, SIDE).xf(mirror_s()))
	# módulo do medidor: a espinha, o botão de medir no topo e as duas janelas das lentes na frente
	full.add(_tv_spine())
	full.add(prism(rrect(8.1, -0.42, 9.1, 0.42, 0.2, 3), ay + 2.38, ay + 2.53, 0.05, RUBBER, 1, TOP))
	full.add(_tv_rf_win(TV_HXF, -0.86, ay + 2.17, -0.16, ay + 2.47, 0.1))
	full.add(_tv_rf_win(TV_HXF, 0.16, ay + 2.2, 0.54, ay + 2.44, 0.08))
	# tampa da pilha na direita do bloco da objetiva: placa, trava e dois parafusos
	full.add(prism(rrect(15.1, ay - 1.15, 19.5, ay + 1.05, 0.3, 3), 2.5, 2.66, 0.05, BLK, 1, SIDE))
	full.add(prism(rrect(18.55, ay - 0.45, 19.05, ay + 0.35, 0.12, 2), 2.62, 2.79, 0.04, CERA, 1, SIDE))
	for y in [ay + 0.62, ay - 0.72]:
		full.add(screw(Vector3(15.55, y, 2.64), Vector3(15.55, y, 2.73), 0.12, STEEL, 8))
	# lateral esquerda do bloco da objetiva: placa com três rasgos
	full.add(prism(rrect(15.2, ay - 0.95, 19.4, ay + 0.95, 0.25, 3), -2.68, -2.5, 0.04, BLK, 1, SIDE))
	for y in [ay + 0.45, ay, ay - 0.45]:
		full.add(prism(rrect(15.8, y - 0.11, 18.8, y + 0.11, 0.09, 2), -2.69, -2.66, 0.0, DARK, 1, SIDE))
	# objetiva: fundo escuro e o vidro retangular chanfrado (azulado) na frente do bloco, o para-sol de parede grossa
	# cortado em ângulo (~14 graus)
	var so := _tv_poly(2.49, 1.99, 1.89, 0.77, 0.52, 0.15, 2, ay)
	var si := _tv_poly(2.28, 1.78, 1.68, 0.77 - 0.21 * 0.586, 0.52 - 0.21 * 0.586, 0.03, 2, ay)
	full.add(prism(si, TV_XO - 0.02, TV_XO + 0.01, 0.0, DARK, 1, FRONT))
	full.add(prism(_tv_poly(2.2, 1.6, 1.6, 0.62, 0.36, 0.12, 2, ay), TV_XO + 0.01, TV_XO + 0.15, 0.06, VID_AZ, 1, FRONT))
	full.add(_tv_shade(so, si, TV_XO - 0.06, 21.5, 22.45))
	# embaixo: dois pés em trapézio (base mais comprida e mais larga que o topo), a barra chata entre eles (as pontas
	# entram nos pés) e as duas travas no trilho
	for e in [[6.8, 10.2, 1.62], [15.6, 19.0, 1.95]]:
		var yb := ay - float(e[2]) + 0.25
		var x0 := float(e[0]) + 0.12
		var x1 := float(e[1]) - 0.12
		var fb := rrect(x0, -1.3, x1, 1.3, 0.12, 2)
		var ftop := rrect(x0 + 0.45, -1.05, x1 - 0.45, 1.05, 0.12, 2)
		full.add(ring_loft([fb, ftop], [0.45, yb], func(_c, _n): return BLK, BLK))
	full.add(prism(rrect(7.3, 0.4, 18.5, 0.95, 0.06, 1), -1.0, 1.0, 0.03, BLK, 1, SIDE))
	full.add(rail_clamp(6.8, 10.2, 0.6, 8.5))
	full.add(rail_clamp(15.6, 19.0, 0.6, 17.3))
	var tela := PackedVector3Array()
	for q in (dsp[1] as Array):
		tela.append(_tv_m(q))
	return {"full": full, "ocular": _tv_hood(TV_XL), "xm": TV_XM, "xl": TV_XL, "ay": ay, "lens_r": TV_WH, "eye_d": TV_WH / LENS_K,
		"ring_r": TV_WH + 0.42, "ring_b": TV_XL, "shadow": 0.14, "lens_h": TV_LH,
		"win": Vector4(TV_WW / TV_WH, TV_CT / TV_WH, TV_CB / TV_WH, TV_RQ / TV_WH), "tela": tela,
		"aro": _tv_m(Vector3(TV_XB, ay, -2.72)), "borda": 0.45 / TV_WH, "ruido": 0.5, "wear": 0.5, "fosco": 1.0}
