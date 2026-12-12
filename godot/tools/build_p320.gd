## Monta a P320 do Deadzone: pistola compacta de .45, fictícia (desenho próprio, não copia arma real nem de jogo), feita
## só com código, peça por peça: ferrolho de aço preto quadrado com as quinas de cima chanfradas, o nariz afinando na
## frente, frisos inclinados para trás atrás e na frente, placa da mira no topo (presa por dois parafusos) e a janela de
## ejeção na direita mostrando a câmara do cano (o ferrolho é oco: aberto, aparecem a câmara e a vareta da mola);
## armação de polímero verde-oliva com o trilho de acessórios embaixo da capa, guarda-mato quadrado, a cauda por cima da
## mão e o punho curto com a textura áspera nos lados, na frente e atrás; sem cão (percussor por dentro, tampa atrás),
## gatilho de face reta, retém do ferrolho, alavanca de desmontagem e o botão do pente na esquerda; alça de entalhe
## quadrado e massa com os pontos verdes acesos. Pente de 10 de aço azulado com a base de polímero e os furos de
## conferência atrás (5 e 10) mostrando o latão.
##   godot --headless --path . -s res://tools/build_p320.gd [-- --no-ao]
## Saída: assets/weapons/p320dz.res (a arma), p320dz_pente.res (o pente sozinho, para a troca: origem no meio da boca
## dele, mesmos eixos da arma) e estojo45dz.res (o estojo vazio de .45 que sai pela janela; eixo no cano, boca para a
## frente).
## Desenho em cm: x para a frente (0 = traseira do ferrolho), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem na boca do pente (x = X0, y = OY). O punho tem a inclinação e a grossura do da
## M9 (as mãos pegam do mesmo jeito), só que mais curto.
## O ferrolho (com as miras, a placa e o extrator) leva COLOR.a = 0 (anda com "ferrolho") e o pente 2/3 (some com
## "pente"); os cartuchos do pente levam a posição em UV2.x (assets/weapons/p320dz.gdshader).
extends "res://tools/dz_kit.gd"

const X0 := 5.0
const OY := -1.5
const OUT := "res://assets/weapons/p320dz.res"
const OUT_P := "res://assets/weapons/p320dz_pente.res"
const OUT_C := "res://assets/weapons/estojo45dz.res"
const SHADER_S := "res://assets/weapons/p320dz.gdshader"

const SLIDE := 0      # aço preto nitretado do ferrolho
const FRAME := 1      # polímero verde-oliva da armação
const GRIPT := 2      # polímero áspero dos lados do punho
const BASE := 5       # base do pente (polímero preto)
const COPPER := 8     # ponta dos cartuchos
const BRASS := 10
const BARREL := 11    # cano de aço inox fosco
const MAGB := 12      # corpo do pente (aço azulado)
const WHITE := 13
const FRAMER := 14    # polímero áspero (frente e costas do punho)

# ferrolho
const SX1 := 18.2                   # frente
const SW := 1.48                    # meia largura
const SY0 := -1.55                  # fundo (em cima da armação)
const SY1 := 1.75                   # topo
const CHF := 0.5                    # chanfro das quinas de cima
const ST := 2.45                    # topo da alça e da massa (mesma altura)
const SIGHT_Y := 2.2                # linha de mira: centro dos três pontos
const BO := 3.4                     # curso do ferrolho (cm)
const NOSE := 16.4                  # o nariz começa a afinar aqui
# cano
const CHX := 7.5                    # traseira da câmara (face do ferrolho)
const BR := 0.68
const MZ := 18.05                   # boca
const RY := -1.12                   # altura da vareta da mola
# armação
const FW := 1.4                     # meia largura
const FY_D := -3.15                 # fundo da capa
const FX1 := 16.3                   # frente da capa
# punho: o eixo do pente, inclinado RAKE graus, passa pela boca do pente MTOP
const MTOP := Vector2(5.0, -1.5)
const RAKE := 17.0
const GD := 2.65                    # meia profundidade (frente-trás)
const GWP := 1.64                   # meia largura com a textura
const GRIP_T := 10.3                # fundo do punho (ao longo do eixo, a partir da boca)
const MAG_L := 10.95                # comprimento do pente (da boca até o fundo da base)

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--no-ao":
			no_ao = true
	_run()

func material() -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(SHADER_S)
	sm.set_shader_parameter("tex_n", load(TEX_N))
	sm.set_shader_parameter("tex_v", load(TEX_V))
	return sm

## soma "flag" aos códigos de todos os triângulos
static func flag(p: Part, f: int) -> Part:
	for i in p.m.size():
		p.m[i] = p.m[i] | f
	return p

## troca o material dos triângulos: f(centro, normal, código) -> código
static func paint(p: Part, f: Callable) -> Part:
	for i in p.m.size():
		var a := p.v[p.t[i * 3]]
		var b := p.v[p.t[i * 3 + 1]]
		var c := p.v[p.t[i * 3 + 2]]
		p.m[i] = int(f.call((a + b + c) / 3.0, (b - a).cross(c - a), p.m[i]))
	return p

## para baixo pelo eixo do pente (para trás e para baixo) e a perpendicular para a frente
static func dvec() -> Vector2:
	var a := deg_to_rad(RAKE)
	return Vector2(-sin(a), -cos(a))
static func nvec() -> Vector2:
	var a := deg_to_rad(RAKE)
	return Vector2(cos(a), -sin(a))
## ponto do punho: t ao longo do eixo do pente (a partir da boca), u para a frente
static func gp(t: float, u: float) -> Vector2:
	return MTOP + dvec() * t + nvec() * u
## ponto do punho na altura y, na linha u (frente u > 0, costas u < 0)
static func gpy(y: float, u: float) -> Vector2:
	return gp((y - gp(0.0, u).y) / dvec().y, u)
## do espaço do pente (u para a frente, v para cima pelo eixo, s) para o desenho da arma
static func mag_xf() -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(-RAKE)), Vector3(MTOP.x, MTOP.y, 0))
## disco fino virado para trás (eixo x), centro (y, s), entre x0 e x1
func disc(x0: float, x1: float, r: float, y: float, s: float, mat: int, seg := 14) -> Part:
	return lathe(_pv([Vector2(x0, 0), Vector2(x0, r), Vector2(x1, r), Vector2(x1, 0)]), seg, mat).xf(Transform3D(Basis(), Vector3(0, y, s)))
## cilindro ao longo de s (pino, furo) com o centro em (x, y), de s0 a s1
func scyl(x: float, y: float, r: float, s0: float, s1: float, mat: int, seg := 14) -> Part:
	return slathe(_pv([Vector2(s0, 0), Vector2(s0, r), Vector2(s1, r), Vector2(s1, 0)]), seg, mat, x, y)

# ---------------- ferrolho ----------------
## octógono (s, y) de meia largura w, de y0 a y1, com as quinas de baixo chanfradas cb e as de cima ct (45 graus)
static func oct_sec(w: float, y0: float, y1: float, cb: float, ct: float) -> PackedVector2Array:
	return _pv([Vector2(-w + cb, y0), Vector2(w - cb, y0), Vector2(w, y0 + cb), Vector2(w, y1 - ct), Vector2(w - ct, y1), Vector2(-w + ct, y1),
		Vector2(-w, y1 - ct), Vector2(-w, y0 + cb)])

## seção do ferrolho: lados retos, fundo quase reto e as quinas de cima chanfradas; d < 0 encolhe (a traseira toda, o
## nariz só dos lados e de cima: o fundo fica reto até a frente, por baixo do furo da vareta)
static func sl_sec(d: float, nose := false) -> PackedVector2Array:
	return oct_sec(SW + d, SY0 if nose else SY0 - d, SY1 + d, maxf(0.03, 0.12 + 0.586 * d), CHF + 0.586 * d)

## friso inclinado para trás (o topo vai para trás) na lateral, de y0 a y1 a partir de x embaixo
func serr(x: float, sd: float) -> Part:
	return capsule3(Vector3(x, -1.4, sd * (SW + 0.02)), Vector3(x - 0.32, 0.95, sd * (SW + 0.02)), 0.12, SLIDE, 3)

func slide() -> Part:
	var xs := [0.0, 0.14, NOSE, SX1 - 0.18, SX1]
	var body := loft([sl_sec(-0.12), sl_sec(0.0), sl_sec(0.0), sl_sec(-0.16, true), sl_sec(-0.28, true)], xs, SLIDE, [true, false, false, true])
	var cuts := []
	# oco por dentro (o cano e a vareta da mola ficam aí) e aberto embaixo
	cuts.append(prism(rrect(1.9, SY0 - 0.4, 17.9, 1.0, 0.12, 2), -1.05, 1.05, 0.0, DARK))
	# furos da frente: cano e vareta
	cuts.append(lathe(_pv([Vector2(17.6, 0), Vector2(17.6, 0.74), Vector2(19.0, 0.74), Vector2(19.0, 0)]), 22, DARK))
	cuts.append(lathe(_pv([Vector2(17.6, 0), Vector2(17.6, 0.3), Vector2(19.0, 0.3), Vector2(19.0, 0)]), 14, DARK).xf(
		Transform3D(Basis(), Vector3(0, RY, 0))))
	# janela de ejeção na direita (passa por cima até perto do meio)
	cuts.append(prism(rrect(7.7, -0.4, 11.6, 3.3, 0.3, 3), 0.2, 2.6, 0.0, SLIDE))
	# frisos atrás e na frente, dos dois lados
	for k in 9:
		for sd in [1.0, -1.0]:
			cuts.append(serr(1.15 + 0.36 * float(k), sd))
	for k in 6:
		for sd in [1.0, -1.0]:
			cuts.append(serr(12.75 + 0.36 * float(k), sd))
	# rebaixo da placa da mira no topo
	cuts.append(prism(rrect(2.95, -0.92, 7.3, 0.92, 0.1, 2), SY1 - 0.15, SY1 + 1.0, 0.0, SLIDE, 1, TOP))
	var p := await csg([body], cuts, "ferrolho")
	# tampa do percussor atrás
	p.add(prism(rr4(-0.55, -1.3, 0.55, 0.5, 0.18, 0.18, 3), -0.05, 0.03, 0.03, BLK, 1, FRONT))
	p.add(disc(-0.07, -0.03, 0.12, -0.4, 0.0, STEEL, 12))
	# extrator na direita, atrás da janela
	p.add(prism(fillet(_pv([Vector2(5.1, 0.15), Vector2(7.75, 0.15), Vector2(7.85, 0.42), Vector2(7.7, 0.68), Vector2(5.1, 0.68)]), 0.12, 2),
		SW - 0.05, SW + 0.07, 0.03, STEEL, 1))
	p.add(scyl(5.55, 0.42, 0.1, SW + 0.03, SW + 0.1, STEEL, 10))
	# placa da mira (tampa) com dois parafusos
	p.add(prism(rrect(3.0, -0.87, 7.25, 0.87, 0.08, 2), SY1 - 0.15, SY1 + 0.04, 0.03, BLK, 1, TOP))
	for x in [3.55, 6.7]:
		p.add(screw(Vector3(float(x), SY1 + 0.0, 0.0), Vector3(float(x), SY1 + 0.08, 0.0), 0.17, STEEL, 12))
	if not OS.get_cmdline_user_args().has("--sem-miras"):   # lendária com mira especial: sem alça e massa
		# alça: bloco com o entalhe quadrado e dois pontos verdes atrás
		var rs := prism(_pv([Vector2(0.85, SY1 - 0.1), Vector2(2.75, SY1 - 0.1), Vector2(2.75, SY1 + 0.3), Vector2(2.3, ST), Vector2(0.85, ST)]), -1.02, 1.02,
			0.05, BLK, 1)
		var notch := prism(_pv([Vector2(-0.25, 2.03), Vector2(0.25, 2.03), Vector2(0.25, 3.5), Vector2(-0.25, 3.5)]), 0.4, 3.2, 0.0, BLK, 1, FRONT)
		var rsc: Part = await csg([rs], [notch], "alça")
		for sd in [-0.62, 0.62]:
			rsc.add(disc(0.81, 0.87, 0.14, SIGHT_Y, sd, WHITE, 16))
			rsc.add(disc(0.79, 0.83, 0.085, SIGHT_Y, sd, GLOW, 12))
		p.add(rsc)
		# massa: base e o poste com o ponto verde aceso atrás
		p.add(prism(_pv([Vector2(16.75, SY1 - 0.12), Vector2(17.75, SY1 - 0.12), Vector2(17.6, SY1 + 0.14), Vector2(16.95, SY1 + 0.14)]), -0.45, 0.45, 0.03, BLK, 1))
		p.add(prism(_pv([Vector2(17.0, SY1 - 0.05), Vector2(17.6, SY1 - 0.05), Vector2(17.45, ST), Vector2(17.0, ST)]), -0.17, 0.17, 0.025, BLK, 1))
		p.add(disc(16.97, 17.02, 0.13, SIGHT_Y, 0.0, WHITE, 16))
		p.add(disc(16.95, 16.99, 0.08, SIGHT_Y, 0.0, GLOW, 12))
	return flag(p, MOV)

# ---------------- cano ----------------
## cano: a câmara (bloco que aparece na janela, com a boca escura atrás), o tubo e a boca com a coroa; vareta da mola
## embaixo
func barrel() -> Part:
	var p := lathe(_pv([Vector2(11.4, 0), Vector2(11.4, BR), Vector2(MZ - 0.08, BR), Vector2(MZ, BR - 0.08), Vector2(MZ, 0.5), Vector2(MZ - 1.2, 0.5),
		Vector2(MZ - 1.2, 0)]), 24, BARREL, [false, false, true, false, false, false], false, [BARREL, BARREL, BARREL, BARREL, DARK, DARK])
	p.add(prism(rr4(-0.98, -0.7, 0.98, 0.98, 0.15, 0.25, 3), CHX, 11.6, 0.06, BARREL, 1, FRONT))
	p.add(disc(CHX - 0.02, CHX + 0.03, 0.56, 0.0, 0.0, DARK, 18))
	p.add(lathe(_pv([Vector2(12.5, 0), Vector2(12.5, 0.24), Vector2(MZ - 0.02, 0.24), Vector2(MZ + 0.04, 0.19), Vector2(MZ + 0.04, 0)]), 14, STEEL,
		[false, false, true, false]).xf(Transform3D(Basis(), Vector3(0, RY, 0))))
	return p

# ---------------- armação ----------------
## ponta redonda da cauda (atrás, por cima da mão), de baixo para cima
static func tang_tip() -> PackedVector2Array:
	var out := PackedVector2Array()
	for a in [-70.0, -110.0, -145.0, 180.0, 145.0, 110.0]:
		out.append(Vector2(-1.05, -1.92) + Vector2.from_angle(deg_to_rad(a)) * 0.36)
	return out

func frame() -> Part:
	var ft := gpy(-3.35, GD)
	var A := fillet(_pv([Vector2(-0.6, SY0), Vector2(FX1 - 0.3, SY0), Vector2(FX1, SY0 - 0.35), Vector2(FX1, FY_D + 0.35), Vector2(FX1 - 0.35, FY_D),
		Vector2(12.9, FY_D), Vector2(12.4, -3.35), ft, gp(GRIP_T, GD), gp(GRIP_T, -GD), gp(1.96, -GD), Vector2(1.0, -2.5), Vector2(0.0, -2.4),
		Vector2(-0.75, -2.28)]) + tang_tip(), 0.3, 3)
	var body := prism(A, -FW, FW, 0.2, FRAME, 2)
	# guarda-mato quadrado, sem gancho (mais fino que a armação)
	var B := fillet(_pv([Vector2(12.4, -3.1), Vector2(13.2, -3.1), Vector2(13.45, -3.5), Vector2(13.45, -5.55), Vector2(13.1, -6.2), Vector2(12.6, -6.32),
		Vector2(6.9, -6.38), Vector2(6.2, -6.05), Vector2(6.0, -3.1)]), 0.32, 3)
	var guard := prism(B, -0.75, 0.75, 0.22, FRAME, 2)
	var cuts := []
	cuts.append(prism(fillet(_pv([gpy(-3.2, GD - 0.08), Vector2(12.55, -3.2), Vector2(12.72, -3.45), Vector2(12.72, -5.4), Vector2(12.42, -5.78),
		gpy(-5.78, GD - 0.08)]), 0.35, 3), -2.5, 2.5, 0.0, FRAME))
	# trilho de acessórios embaixo da capa: sulco dos dois lados e três fendas
	for sd in [1.0, -1.0]:
		cuts.append(capsule(13.0, 16.6, 0.17, -2.78, sd * (FW + 0.05), FRAME, 4))
	for x in [13.55, 14.45, 15.35]:
		cuts.append(prism(rrect(float(x), FY_D - 0.4, float(x) + 0.45, FY_D + 0.3, 0.06, 1), -2.5, 2.5, 0.0, FRAME))
	var p := await csg([body, guard], cuts, "armação")
	# frente e costas do punho ásperas
	var n3 := Vector3(nvec().x, nvec().y, 0.0)
	p = paint(p, func(c: Vector3, nr: Vector3, code: int) -> int:
		var nn := nr.normalized()
		if code == FRAME and nn.dot(n3) > 0.75 and c.y < -6.7:
			return FRAMER
		if code == FRAME and nn.dot(-n3) > 0.75 and c.y < -3.0:
			return FRAMER
		return code)
	# pinos: gatilho e o eixo do retém (a ponta aparece na direita)
	p.add(scyl(8.45, -2.45, 0.15, -FW - 0.03, FW + 0.03, STEEL, 12))
	p.add(scyl(12.2, -2.1, 0.17, FW - 0.02, FW + 0.05, STEEL, 12))
	return p

## textura áspera do lado direito do punho (a da esquerda é o espelho): um campo levemente saltado, sem parafusos, com
## a cavidade do polegar em cima
func grip_tex(left: bool) -> Part:
	var poly := fillet(_pv([gp(1.75, -GD + 0.38), Vector2(3.9, -2.85), Vector2(4.95, -3.25), Vector2(5.3, -4.2), gp(2.75, GD - 0.38),
		gp(GRIP_T - 0.4, GD - 0.38), gp(GRIP_T - 0.4, -GD + 0.38)]), 0.55, 3)
	var p := prism(poly, 1.2, GWP - 0.03, 0.2, GRIPT, 2)
	if left:
		p.xf(mirror_s())
	return p

## gatilho de face quase reta
func trigger() -> Part:
	return prism(fillet(_pv([Vector2(8.2, -2.7), Vector2(8.85, -2.7), Vector2(8.88, -3.1), Vector2(9.0, -3.7), Vector2(9.15, -4.25), Vector2(9.38, -4.7),
		Vector2(9.55, -4.98), Vector2(9.2, -5.05), Vector2(8.95, -4.82), Vector2(8.7, -4.4), Vector2(8.5, -3.9), Vector2(8.33, -3.3)]), 0.1, 2),
		-0.28, 0.28, 0.08, BLK, 1)

## comandos da esquerda: retém do ferrolho (o apoio do polegar atrás encosta no ferrolho), alavanca de desmontagem e
## o botão do pente
func controls() -> Part:
	var p := Part.new()
	p.add(prism(fillet(_pv([Vector2(12.45, -1.85), Vector2(12.6, -2.3), Vector2(12.15, -2.58), Vector2(8.4, -2.45), Vector2(7.25, -2.52),
		Vector2(6.9, -2.25), Vector2(7.05, -1.66), Vector2(7.75, -1.62), Vector2(8.6, -1.98), Vector2(11.6, -1.85)]), 0.15, 2), -FW - 0.18, -FW + 0.02,
		0.06, STEEL, 1))
	p.add(scyl(12.2, -2.1, 0.22, -FW - 0.26, -FW - 0.12, STEEL, 12))
	var tab := prism(fillet(_pv([Vector2(6.95, -2.3), Vector2(7.9, -2.3), Vector2(7.95, -1.68), Vector2(7.05, -1.66)]), 0.1, 2), -FW - 0.36, -FW - 0.1,
		0.05, STEEL, 1)
	var gr := []
	for x in [7.2, 7.45, 7.7]:
		gr.append(capsule3(Vector3(float(x), -2.6, -FW - 0.38), Vector3(float(x), -1.4, -FW - 0.38), 0.055, STEEL, 3))
	p.add(await csg([tab], gr, "retém"))
	# desmontagem: disco com a aba para a frente
	p.add(scyl(14.1, -2.3, 0.42, -FW - 0.16, -FW + 0.02, STEEL, 16))
	p.add(prism(fillet(_pv([Vector2(14.1, -2.02), Vector2(15.25, -2.1), Vector2(15.37, -2.35), Vector2(14.1, -2.58)]), 0.1, 2), -FW - 0.16, -FW + 0.02,
		0.04, STEEL, 1))
	# botão do pente (redondo, saltado da textura)
	p.add(slathe(_pv([Vector2(-FW + 0.1, 0), Vector2(-FW + 0.1, 0.42), Vector2(-GWP - 0.1, 0.42), Vector2(-GWP - 0.17, 0.35), Vector2(-GWP - 0.17, 0)]),
		18, BLK, 5.95, -4.0, [false, false, true, false]))
	return p

# ---------------- pente ----------------
## pente de 10 (no espaço da arma, encaixado): corpo de aço com a frente redonda e os lábios, base de polímero com a aba
## da frente, dois furos de conferência atrás (o latão aparece se tem munição até ali) e o cartucho de cima
const MARKS := [[5, -2.8], [10, -5.55]]
func magazine() -> Part:
	var body := prism(fillet(_pv([Vector2(-1.7, -1.15), Vector2(1.05, -1.15), Vector2(1.72, -0.6), Vector2(1.72, 0.6), Vector2(1.05, 1.15),
		Vector2(-1.7, 1.15)]), 0.22, 3), -MAG_L + 0.6, -0.35, 0.05, MAGB, 1, TOP)
	body.add(prism(fillet(_pv([Vector2(-1.6, -0.8), Vector2(1.4, -0.8), Vector2(1.6, -0.42), Vector2(1.6, 0.42), Vector2(1.4, 0.8), Vector2(-1.6, 0.8)]),
		0.15, 2), -0.45, 0.0, 0.05, MAGB, 1, TOP))
	var cuts := []
	for mk in MARKS:
		cuts.append(lathe(_pv([Vector2(-2.0, 0), Vector2(-2.0, 0.18), Vector2(-1.58, 0.18), Vector2(-1.58, 0)]), 12, MAGB, [], false,
			[MAGB, MAGB, DARK]).xf(Transform3D(Basis(), Vector3(0, float(mk[1]), 0))))
	var p: Part = await csg([body], cuts, "pente")
	for mk in MARKS:
		p.add(flag(disc(-1.6, -1.57, 0.175, float(mk[1]), 0.0, BRASS, 12), SLOT * int(mk[0])))
	p.add(base_plate())
	p.xf(mag_xf())
	# cartucho de cima, deitado (a ponta para a frente)
	var c := mag_xf() * Vector3(0, 0.6, 0)
	var mats := [BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, COPPER, COPPER, COPPER, COPPER, COPPER]
	p.add(flag(lathe(cart_prof(), 14, BRASS, [false, true, false, false, false, false, false, true, false, false, false, false, false], false, mats).xf(
		Transform3D(Basis(), Vector3(c.x, c.y, 0))), SLOT * 1))
	return flag(p, MAGF)

## perfil (x, r) do cartucho de .45: estojo de 2,28 cm com o sulco do extrator e a ponta redonda de cobre
static func cart_prof() -> PackedVector2Array:
	return _pv([Vector2(-1.62, 0), Vector2(-1.62, 0.6), Vector2(-1.59, 0.625), Vector2(-1.5, 0.625), Vector2(-1.47, 0.54), Vector2(-1.36, 0.54),
		Vector2(-1.32, 0.6), Vector2(0.64, 0.59), Vector2(0.66, 0.57), Vector2(0.8, 0.57), Vector2(1.15, 0.5), Vector2(1.42, 0.33), Vector2(1.58, 0.12),
		Vector2(1.6, 0)])

## base do pente (no espaço do pente): polímero com a aba da frente
func base_plate() -> Part:
	return prism(fillet(_pv([Vector2(-2.2, -1.34), Vector2(1.8, -1.34), Vector2(2.5, -0.82), Vector2(2.5, 0.82), Vector2(1.8, 1.34), Vector2(-2.2, 1.34)]),
		0.3, 3), -MAG_L, -MAG_L + 0.7, 0.15, BASE, 2, TOP)

## estojo vazio de .45 (centro na origem, boca para a frente): latão com o sulco do extrator e a espoleta
func casing() -> Part:
	var p := lathe(_pv([Vector2(-1.14, 0), Vector2(-1.14, 0.625), Vector2(-1.04, 0.625), Vector2(-1.02, 0.54), Vector2(-0.92, 0.54), Vector2(-0.88, 0.6),
		Vector2(1.14, 0.59), Vector2(1.14, 0.55), Vector2(0.5, 0.55), Vector2(0.5, 0)]), 16, BRASS, [false, true, false, false, false, false, true, false,
		false], false, [BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, DARK, DARK])
	p.add(disc(-1.155, -1.13, 0.24, 0.0, 0.0, BRIGHT, 12))
	return p


func _run() -> void:
	await process_frame
	ox = X0
	oy = OY
	var t0 := Time.get_ticks_msec()
	var gun := Part.new()
	gun.add(await slide())
	gun.add(barrel())
	gun.add(await frame())
	gun.add(grip_tex(false))
	gun.add(grip_tex(true))
	gun.add(trigger())
	gun.add(await controls())
	var mag: Part = await magazine()
	# na arma só aparece a base do pente (o resto fica dentro do punho)
	gun.add(flag(base_plate().xf(mag_xf()), MAGF))
	print("peças prontas em ", Time.get_ticks_msec() - t0, " ms")
	var mat := material()
	var m1: ArrayMesh = await finish(gun, mat, 20.0, 0.35)
	if OS.get_cmdline_user_args().has("--sem-miras"):
		# lendária com mira especial (scripts/gun_skin.gd): a mesma pistola sem a alça e a massa, em <OUT>_s.res
		var ref_sm: ArrayMesh = load(OUT)
		print("SEM MIRAS ", OUT, " aabb salvo ", ref_sm.get_aabb(), " novo ", m1.get_aabb(), " vértices ", ref_sm.surface_get_array_len(0), " -> ", m1.surface_get_array_len(0))
		ResourceSaver.save(m1, OUT.replace(".res", "_s.res"), ResourceSaver.FLAG_COMPRESS)
		quit()
		return
	ResourceSaver.save(m1, OUT, ResourceSaver.FLAG_COMPRESS)
	# o pente sozinho: origem na boca dele (mesmos eixos da arma)
	ox = MTOP.x
	oy = MTOP.y
	var m2: ArrayMesh = await finish(mag, mat, 20.0, 0.35)
	ResourceSaver.save(m2, OUT_P, ResourceSaver.FLAG_COMPRESS)
	# o estojo vazio
	ox = 0.0
	oy = 0.0
	var m3: ArrayMesh = await finish(casing(), mat, 40.0, 0.2)
	ResourceSaver.save(m3, OUT_C, ResourceSaver.FLAG_COMPRESS)
	ox = X0
	oy = OY
	print("P320 pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	print("  SR=[%.2f, %.2f] SF=[%.2f, %.2f] M=[%.2f, %.2f] EJ=[%.2f, %.2f, %.2f] R=[%.2f, %.2f]" % [0.85 - X0, SIGHT_Y - OY, 17.0 - X0, SIGHT_Y - OY,
		MZ - X0, -OY, 9.65 - X0, 0.6 - OY, SW, 5.1 - X0, SY1 - OY])
	# pontas do pente que batem no chão (modelo do pente, cm): cantos da base e da boca
	var mb := PackedStringArray()
	for q in [Vector3(2.5, -MAG_L, 1.34), Vector3(-2.2, -MAG_L, 1.34), Vector3(1.72, 0.0, 1.15), Vector3(-1.7, -0.35, 1.15)]:
		for sd in [1.0, -1.0]:
			var w := mag_xf() * Vector3(q.x, q.y, q.z * sd)
			mb.append("[%.2f, %.2f, %.2f]" % [w.z, w.y - MTOP.y, -(w.x - MTOP.x)])
	var tip := mag_xf() * Vector3(0, 0.6, 0) + Vector3(1.6, 0, 0)
	mb.append("[0.0, %.2f, %.2f]" % [tip.y - MTOP.y, -(tip.x - MTOP.x)])
	print("  MB=[", ", ".join(mb), "]")
	quit()
