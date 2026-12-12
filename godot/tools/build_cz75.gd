## Monta a CZ 75 do Deadzone: pistola de serviço de tamanho cheio, toda de aço, fictícia (desenho próprio, não copia arma
## real nem de jogo), feita só com código, peça por peça: ferrolho de aço azulado polido, baixo e de topo redondo, que corre
## por dentro dos trilhos da armação (só a parte de cima aparece), com o nariz descendo na frente da capa, frisos retos
## atrás e a janela de ejeção na direita mostrando a câmara do cano (o ferrolho é oco: aberto, aparecem a câmara e a
## vareta da mola); armação de aço preto fosco com a capa comprida, o guarda-mato redondo, a cauda comprida por cima da
## mão e a frente e as costas do punho quadriculadas; placas de nogueira quadriculadas com a borda lisa e um parafuso no
## meio; cão de anel armado, gatilho curvo, retém do ferrolho com o apoio do polegar, trava na armação e o botão do pente
## na esquerda; alça de entalhe redondo com dois pontos brancos e massa com o ponto laranja aceso. Pente de 16 de aço
## azulado com a base de aço e os furos de conferência na direita (4, 8, 12 e 16) mostrando o latão.
##   godot --headless --path . -s res://tools/build_cz75.gd [-- --no-ao]
## Saída: assets/weapons/cz75dz.res (a arma) e cz75dz_pente.res (o pente sozinho, para a troca: origem no meio da boca
## dele, mesmos eixos da arma). O estojo vazio que sai pela janela é o de 9 mm da M9 (estojo9dz.res).
## Desenho em cm: x para a frente (0 = traseira do ferrolho), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem na boca do pente (x = X0, y = OY). O punho tem as medidas do da M9 (as mãos
## pegam do mesmo jeito).
## O ferrolho (com as miras e o extrator) leva COLOR.a = 0 (anda com "ferrolho") e o pente 2/3 (some com "pente"); os
## cartuchos do pente levam a posição em UV2.x (assets/weapons/cz75dz.gdshader).
extends "res://tools/dz_kit.gd"

const X0 := 5.0
const OY := -1.5
const OUT := "res://assets/weapons/cz75dz.res"
const OUT_P := "res://assets/weapons/cz75dz_pente.res"
const SHADER_S := "res://assets/weapons/cz75dz.gdshader"
const TEX_W := "res://assets/weapons/akdz_w.png"

const SLIDE := 0      # aço azulado polido do ferrolho
const FRAME := 1      # aço preto fosco da armação
const WOOD := 2       # nogueira quadriculada
const BASE := 5       # base do pente (aço preto)
const COPPER := 8     # ponta dos cartuchos
const BRASS := 10
const BARREL := 11    # cano de aço escuro
const MAGB := 12      # corpo do pente (aço azulado)
const WHITE := 13     # pontos brancos da alça
const FRAMER := 14    # armação quadriculada (frente e costas do punho)
const WOODL := 15     # nogueira lisa (borda das placas)

# ferrolho
const SX1 := 19.6                   # frente
const SW := 1.2                     # meia largura
const SY0 := -1.1                   # fundo (dentro dos trilhos da armação)
const SY1 := 1.5                    # topo
const ST := 2.15                    # topo da alça e da massa (mesma altura)
const SIGHT_Y := 1.95               # linha de mira: centro dos três pontos
const BO := 3.6                     # curso do ferrolho (cm)
const NX := 17.35                   # começo do nariz (na frente da capa da armação)
const NY := -2.75                   # fundo do nariz
# cano
const CHX := 6.75                   # traseira da câmara (face do ferrolho)
const BR := 0.6
const MZ := 19.52                   # boca
const RY := -1.6                    # altura da vareta da mola
# armação
const FW := 1.4                     # meia largura
const RT := -0.45                   # topo dos trilhos (as paredes que abraçam o ferrolho)
const FY_D := -2.9                  # fundo da capa
const FX1 := 17.3                   # frente da capa
# punho (o mesmo da M9): o eixo do pente, inclinado RAKE graus, passa pela boca do pente MTOP
const MTOP := Vector2(5.0, -1.5)
const RAKE := 17.0
const GD := 2.65                    # meia profundidade (frente-trás)
const GWP := 1.64                   # meia largura com as placas
const GRIP_T := 12.0                # fundo do punho (ao longo do eixo, a partir da boca)
const MAG_L := 12.65                # comprimento do pente (da boca até o fundo da base)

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
	sm.set_shader_parameter("tex_w", load(TEX_W))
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
## seção (s, y) do ferrolho: lados retos e o topo bem redondo (a faixa lisa de cima fica estreita)
static func sl_sec(d: float) -> PackedVector2Array:
	return off(rr4(-SW, SY0, SW, SY1, 0.22, 0.85, 5), d)
## seção do nariz: desce até NY na frente da capa e cobre a vareta da mola
static func nose_sec(d: float) -> PackedVector2Array:
	return off(rr4(-SW, NY, SW, SY1, 0.55, 0.85, 5), d)

func slide() -> Part:
	var xs := [0.0, 0.14, NX - 0.02, NX, SX1 - 0.18, SX1]
	var body := loft([sl_sec(-0.12), sl_sec(0.0), sl_sec(0.0), nose_sec(0.0), nose_sec(-0.06), nose_sec(-0.18)], xs, SLIDE,
		[true, false, false, false, true])
	var cuts := []
	# oco por dentro (o cano e a vareta ficam aí) e aberto embaixo dentro da armação; túnel da mola no nariz
	cuts.append(prism(rrect(1.9, SY0 - 0.4, 19.3, 0.78, 0.12, 2), -0.92, 0.92, 0.0, DARK))
	cuts.append(lathe(_pv([Vector2(NX - 0.5, 0), Vector2(NX - 0.5, 0.48), Vector2(19.3, 0.48), Vector2(19.3, 0)]), 16, DARK).xf(
		Transform3D(Basis(), Vector3(0, RY, 0))))
	# furos da frente: cano e vareta
	cuts.append(lathe(_pv([Vector2(18.9, 0), Vector2(18.9, 0.66), Vector2(20.6, 0.66), Vector2(20.6, 0)]), 22, DARK))
	cuts.append(lathe(_pv([Vector2(18.9, 0), Vector2(18.9, 0.32), Vector2(20.6, 0.32), Vector2(20.6, 0)]), 14, DARK).xf(
		Transform3D(Basis(), Vector3(0, RY, 0))))
	# janela de ejeção na direita (passa por cima até perto do meio)
	cuts.append(prism(rrect(6.9, -0.3, 10.75, 3.0, 0.3, 3), 0.12, 2.5, 0.0, SLIDE))
	# frisos retos atrás, dos dois lados
	for k in 11:
		var x := 0.72 + 0.34 * float(k)
		cuts.append(capsule3(Vector3(x, -0.75, SW + 0.02), Vector3(x, 0.72, SW + 0.02), 0.1, SLIDE, 3))
		cuts.append(capsule3(Vector3(x, -0.75, -SW - 0.02), Vector3(x, 0.72, -SW - 0.02), 0.1, SLIDE, 3))
	# rasgo do cão embaixo atrás
	cuts.append(prism(rrect(-0.6, SY0 - 0.4, 1.5, -0.3, 0.15, 2), -0.5, 0.5, 0.0, DARK))
	var p := await csg([body], cuts, "ferrolho")
	# ponta do percussor atrás
	p.add(disc(-0.03, 0.02, 0.15, 0.08, 0.0, STEEL, 14))
	# extrator na direita, atrás da janela
	p.add(prism(fillet(_pv([Vector2(4.5, 0.18), Vector2(6.95, 0.18), Vector2(7.05, 0.45), Vector2(6.9, 0.68), Vector2(4.5, 0.68)]), 0.12, 2),
		SW - 0.05, SW + 0.06, 0.03, STEEL, 1))
	p.add(scyl(4.95, 0.43, 0.09, SW + 0.02, SW + 0.08, STEEL, 10))
	if not OS.get_cmdline_user_args().has("--sem-miras"):   # lendária com mira especial: sem alça e massa
		# alça: bloco na cauda de andorinha com o entalhe redondo e dois pontos brancos atrás
		var rs := prism(_pv([Vector2(0.85, 1.05), Vector2(2.95, 1.05), Vector2(2.95, 1.55), Vector2(2.45, ST), Vector2(0.85, ST)]), -0.95, 0.95, 0.05, BLK, 1)
		var u := PackedVector2Array([Vector2(-0.22, 3.2)])
		for k in 9:
			var a := PI + PI * float(k) / 8.0
			u.append(Vector2(0.0, 2.0) + Vector2.from_angle(a) * 0.22)
		u.append(Vector2(0.22, 3.2))
		var notch := prism(u, 0.4, 3.4, 0.0, BLK, 1, FRONT)
		var rsc: Part = await csg([rs], [notch], "alça")
		for sd in [-0.56, 0.56]:
			rsc.add(disc(0.82, 0.87, 0.085, SIGHT_Y, sd, WHITE))
		p.add(rsc)
		# massa: rampa na base e a lâmina com o ponto aceso atrás
		p.add(prism(_pv([Vector2(18.15, 1.2), Vector2(19.35, 1.2), Vector2(19.2, 1.62), Vector2(18.4, 1.62)]), -0.4, 0.4, 0.04, BLK, 1))
		p.add(prism(_pv([Vector2(18.45, 1.3), Vector2(19.2, 1.3), Vector2(19.0, ST), Vector2(18.45, ST)]), -0.15, 0.15, 0.025, BLK, 1))
		p.add(disc(18.42, 18.47, 0.085, SIGHT_Y, 0.0, GLOW))
	return flag(p, MOV)

# ---------------- cano ----------------
## cano: a câmara (bloco que aparece na janela, com a boca escura atrás), o tubo e a boca com a coroa; vareta da mola
## embaixo
func barrel() -> Part:
	var p := lathe(_pv([Vector2(10.9, 0), Vector2(10.9, BR), Vector2(MZ - 0.08, BR), Vector2(MZ, BR - 0.08), Vector2(MZ, 0.42), Vector2(MZ - 1.2, 0.42),
		Vector2(MZ - 1.2, 0)]), 24, BARREL, [false, false, true, false, false, false], false, [BARREL, BARREL, BARREL, BARREL, DARK, DARK])
	p.add(prism(rr4(-0.88, -0.62, 0.88, 0.76, 0.15, 0.25, 3), CHX, 11.1, 0.06, BARREL, 1, FRONT))
	p.add(disc(CHX - 0.02, CHX + 0.03, 0.48, 0.0, 0.0, DARK, 18))
	p.add(lathe(_pv([Vector2(12.0, 0), Vector2(12.0, 0.28), Vector2(MZ - 0.02, 0.28), Vector2(MZ + 0.04, 0.22), Vector2(MZ + 0.04, 0)]), 14, STEEL,
		[false, false, true, false]).xf(Transform3D(Basis(), Vector3(0, RY, 0))))
	return p

# ---------------- armação ----------------
## ponta redonda da cauda (atrás, por cima da mão), de baixo para cima
static func tang_tip() -> PackedVector2Array:
	var out := PackedVector2Array()
	for a in [-80.0, -115.0, -150.0, 180.0, 150.0, 115.0, 85.0]:
		out.append(Vector2(-1.55, -2.0) + Vector2.from_angle(deg_to_rad(a)) * 0.36)
	return out

func frame() -> Part:
	var ft := gpy(-3.3, GD)                         # frente do punho um pouco abaixo do topo da abertura do guarda-mato
	var A := fillet(_pv([Vector2(-0.1, RT), Vector2(FX1 - 0.2, RT), Vector2(FX1, RT - 0.2), Vector2(FX1, FY_D + 0.35), Vector2(FX1 - 0.35, FY_D),
		Vector2(13.2, FY_D), Vector2(12.6, -3.3), ft, gp(GRIP_T, GD), gp(GRIP_T, -GD), gp(1.96, -GD), Vector2(0.9, -2.5), Vector2(-0.2, -2.42),
		Vector2(-1.0, -2.36)]) + tang_tip() + _pv([Vector2(-1.0, -1.62), Vector2(-0.62, -1.45), Vector2(-0.42, -1.0), Vector2(-0.25, -0.62)]), 0.25, 3)
	var body := prism(A, -FW, FW, 0.16, FRAME, 2)
	# guarda-mato redondo (mais fino que a armação)
	var B := fillet(_pv([Vector2(12.6, -2.95), Vector2(13.4, -2.95), Vector2(13.75, -3.6), Vector2(13.82, -4.6), Vector2(13.45, -5.72),
		Vector2(12.55, -6.32), Vector2(7.2, -6.4), Vector2(6.3, -6.1), Vector2(6.05, -3.0)]), 0.45, 3)
	var guard := prism(B, -0.55, 0.55, 0.16, FRAME, 2)
	var cuts := []
	cuts.append(prism(fillet(_pv([gpy(-3.15, GD - 0.08), Vector2(12.6, -3.15), Vector2(13.0, -3.7), Vector2(13.06, -4.6), Vector2(12.75, -5.45),
		Vector2(12.1, -5.8), gpy(-5.8, GD - 0.08)]), 0.4, 3), -2.5, 2.5, 0.0, FRAME))
	# canal onde o ferrolho corre (as paredes dos trilhos ficam dos lados)
	cuts.append(prism(_pv([Vector2(-3.0, SY0 - 0.02), Vector2(FX1 + 1.0, SY0 - 0.02), Vector2(FX1 + 1.0, 1.0), Vector2(-3.0, 1.0)]),
		-(SW + 0.02), SW + 0.02, 0.0, FRAME))
	# risco dos dois lados separando os trilhos do corpo da armação
	for sd in [1.0, -1.0]:
		cuts.append(capsule(1.2, 16.7, 0.07, -0.98, sd * (FW + 0.03), FRAME, 4))
	# rasgo do cão atrás
	cuts.append(prism(fillet(_pv([Vector2(-0.95, 1.0), Vector2(-0.95, -1.35), Vector2(-0.35, -1.6), Vector2(-0.2, -2.35), Vector2(1.2, -2.35),
		Vector2(1.45, 1.0)]), 0.12, 2), -0.5, 0.5, 0.0, DARK))
	var p := await csg([body, guard], cuts, "armação")
	# frente e costas do punho quadriculadas
	var n3 := Vector3(nvec().x, nvec().y, 0.0)
	p = paint(p, func(c: Vector3, nr: Vector3, code: int) -> int:
		var nn := nr.normalized()
		if code == FRAME and nn.dot(n3) > 0.75 and c.y < -6.75:
			return FRAMER
		if code == FRAME and nn.dot(-n3) > 0.75 and c.y < -3.0:
			return FRAMER
		return code)
	# pinos: gatilho, cão; ponta do pino do retém na direita
	p.add(scyl(8.45, -2.45, 0.15, -FW - 0.03, FW + 0.03, STEEL, 12))
	p.add(scyl(HAM_P.x, HAM_P.y, 0.14, -FW - 0.03, FW + 0.03, STEEL, 12))
	p.add(scyl(12.3, -1.55, 0.16, FW - 0.02, FW + 0.05, STEEL, 12))
	return p

## placa de nogueira da direita (a da esquerda é o espelho): borda lisa, o quadriculado rebaixado no meio e um parafuso
## com a volta lisa
func panel(left: bool) -> Part:
	var poly := fillet(_pv([gp(1.75, -GD + 0.4), Vector2(3.9, -2.78), Vector2(4.95, -3.2), Vector2(5.3, -4.15), gp(2.75, GD - 0.4),
		gp(11.6, GD - 0.4), gp(11.6, -GD + 0.4)]), 0.6, 3)
	var pl := prism(poly, 1.25, GWP, 0.16, WOODL, 2)
	var cuts := []
	cuts.append(recess(off(poly, -0.36), GWP, GWP - 0.05, WOOD, WOODL, 0.03))
	var p := await csg([pl], cuts, "placa")
	var q := gp(6.6, 0.0)
	p.add(slathe(_pv([Vector2(GWP - 0.1, 0), Vector2(GWP - 0.1, 0.5), Vector2(GWP - 0.035, 0.5), Vector2(GWP - 0.005, 0.47), Vector2(GWP - 0.005, 0)]),
		20, WOODL, q.x, q.y, [false, false, true, false]))
	p.add(slathe(_pv([Vector2(GWP - 0.06, 0), Vector2(GWP - 0.06, 0.21), Vector2(GWP + 0.015, 0.21), Vector2(GWP + 0.045, 0.17), Vector2(GWP + 0.045, 0)]),
		16, STEEL, q.x, q.y, [false, false, true, false]))
	var d := dvec() * 0.16
	var n := nvec() * 0.028
	p.add(prism(_pv([q - d - n, q + d - n, q + d + n, q - d + n]), GWP + 0.02, GWP + 0.05, 0.0, DARK))
	if left:
		p.xf(mirror_s())
	return p

## gatilho curvo (a face côncava para o dedo)
func trigger() -> Part:
	return prism(fillet(_pv([Vector2(8.2, -2.6), Vector2(8.85, -2.6), Vector2(8.88, -3.1), Vector2(9.02, -3.6), Vector2(9.25, -4.05), Vector2(9.58, -4.45),
		Vector2(9.85, -4.7), Vector2(9.72, -5.02), Vector2(9.35, -4.98), Vector2(9.02, -4.75), Vector2(8.72, -4.42), Vector2(8.48, -3.95),
		Vector2(8.32, -3.4), Vector2(8.22, -2.9)]), 0.1, 2), -0.3, 0.3, 0.08, BLK, 1)

## cão de anel armado (inclinado para trás): base redonda em volta do pino, pescoço fino e o anel com o furo e os sulcos
## para o polegar na ponta; desenhado em (a ao longo do cão, b para cima e para a frente) a partir do pino
const HAM_P := Vector2(0.4, -1.65)
const HAM_A := 124.0
const RING_A := 2.2
const RING_R := 0.7
func hammer() -> Part:
	var u := Vector2.from_angle(deg_to_rad(HAM_A))
	var v := Vector2(u.y, -u.x)
	var ab := []
	for a in [70.0, 110.0, 150.0, 180.0, 210.0, 250.0, 290.0]:
		ab.append(Vector2.from_angle(deg_to_rad(a)) * 0.55)
	ab.append(Vector2(0.95, -0.36))
	for a in [-128.0, -100.0, -70.0, -40.0, -15.0, 0.0, 15.0, 40.0, 70.0, 100.0, 128.0]:
		ab.append(Vector2(RING_A, 0.0) + Vector2.from_angle(deg_to_rad(a)) * RING_R)
	ab.append(Vector2(0.95, 0.36))
	var poly := PackedVector2Array()
	for q in ab:
		poly.append(HAM_P + u * (q as Vector2).x + v * (q as Vector2).y)
	var h := prism(fillet(poly, 0.1, 2), -0.42, 0.42, 0.08, STEEL, 2)
	var cuts := []
	var hc := HAM_P + u * RING_A
	cuts.append(scyl(hc.x, hc.y, 0.34, -1.0, 1.0, DARK, 16))
	# sulcos na ponta do anel (atravessam a largura)
	for a in [-36.0, -12.0, 12.0, 36.0]:
		var c := HAM_P + u * RING_A + (u * cos(deg_to_rad(a)) + v * sin(deg_to_rad(a))) * (RING_R + 0.03)
		cuts.append(capsule3(Vector3(c.x, c.y, -0.9), Vector3(c.x, c.y, 0.9), 0.06, STEEL, 3))
	return await csg([h], cuts, "cão")

## comandos da esquerda: retém do ferrolho (pino na frente, apoio do polegar atrás), trava na armação e o botão do pente
func controls() -> Part:
	var p := Part.new()
	p.add(prism(fillet(_pv([Vector2(12.75, -1.3), Vector2(12.65, -1.9), Vector2(11.9, -2.0), Vector2(9.3, -1.78), Vector2(8.15, -1.72),
		Vector2(7.85, -1.35), Vector2(8.1, -0.9), Vector2(8.95, -0.92), Vector2(11.6, -1.08)]), 0.15, 2), -FW - 0.16, -FW + 0.02, 0.05, STEEL, 1))
	p.add(scyl(12.3, -1.55, 0.22, -FW - 0.24, -FW - 0.1, STEEL, 12))
	var pad := prism(fillet(_pv([Vector2(7.95, -1.62), Vector2(8.95, -1.6), Vector2(8.95, -0.98), Vector2(8.15, -0.95), Vector2(7.9, -1.3)]), 0.12, 2),
		-FW - 0.36, -FW - 0.1, 0.05, STEEL, 1)
	var gr := []
	for x in [8.25, 8.5, 8.75]:
		gr.append(capsule3(Vector3(float(x), -1.9, -FW - 0.38), Vector3(float(x), -0.7, -FW - 0.38), 0.06, STEEL, 3))
	p.add(await csg([pad], gr, "retém"))
	# trava: placa com o pino atrás e o apoio do polegar na frente (para fora, com sulcos)
	p.add(prism(fillet(_pv([Vector2(0.45, -0.85), Vector2(1.25, -0.72), Vector2(3.55, -1.35), Vector2(3.75, -1.75), Vector2(3.45, -2.1),
		Vector2(1.25, -1.95), Vector2(0.45, -1.55)]), 0.15, 2), -FW - 0.16, -FW + 0.02, 0.05, STEEL, 1))
	p.add(scyl(1.0, -1.25, 0.24, -FW - 0.25, -FW - 0.1, STEEL, 12))
	var pad2 := prism(fillet(_pv([Vector2(2.75, -1.22), Vector2(3.6, -1.42), Vector2(3.75, -1.75), Vector2(3.5, -2.05), Vector2(2.75, -1.95)]), 0.1, 2),
		-FW - 0.42, -FW - 0.1, 0.05, STEEL, 1)
	var gr2 := []
	for x in [3.0, 3.25, 3.5]:
		gr2.append(capsule3(Vector3(float(x), -2.4, -FW - 0.44), Vector3(float(x) + 0.12, -0.9, -FW - 0.44), 0.055, STEEL, 3))
	p.add(await csg([pad2], gr2, "trava"))
	# botão do pente (redondo, saltado da placa)
	p.add(slathe(_pv([Vector2(-FW + 0.1, 0), Vector2(-FW + 0.1, 0.42), Vector2(-GWP - 0.12, 0.42), Vector2(-GWP - 0.19, 0.35), Vector2(-GWP - 0.19, 0)]),
		18, BLK, 5.95, -4.0, [false, false, true, false]))
	return p

# ---------------- pente ----------------
## pente de 16 (no espaço da arma, encaixado): corpo de aço com a frente redonda e os lábios, base de aço com a aba da
## frente, quatro furos de conferência na direita (o latão aparece se tem munição até ali) e o cartucho de cima
const MARKS := [[4, -1.05], [8, -3.05], [12, -5.05], [16, -7.05]]
func magazine() -> Part:
	var body := prism(fillet(_pv([Vector2(-1.6, -1.12), Vector2(0.95, -1.12), Vector2(1.62, -0.55), Vector2(1.62, 0.55), Vector2(0.95, 1.12),
		Vector2(-1.6, 1.12)]), 0.22, 3), -12.1, -0.35, 0.05, MAGB, 1, TOP)
	body.add(prism(fillet(_pv([Vector2(-1.5, -0.75), Vector2(1.3, -0.75), Vector2(1.5, -0.4), Vector2(1.5, 0.4), Vector2(1.3, 0.75), Vector2(-1.5, 0.75)]),
		0.15, 2), -0.45, 0.0, 0.05, MAGB, 1, TOP))
	var cuts := []
	for mk in MARKS:
		cuts.append(slathe(_pv([Vector2(0.8, 0), Vector2(0.8, 0.16), Vector2(1.4, 0.16), Vector2(1.4, 0)]), 12, DARK, -0.55, float(mk[1])))
	var p: Part = await csg([body], cuts, "pente")
	for mk in MARKS:
		p.add(flag(slathe(_pv([Vector2(0.95, 0), Vector2(0.95, 0.155), Vector2(0.99, 0.155), Vector2(0.99, 0)]), 12, BRASS, -0.55, float(mk[1])),
			SLOT * int(mk[0])))
	p.add(base_plate())
	p.xf(mag_xf())
	# cartucho de cima, deitado (a ponta para a frente)
	var c := mag_xf() * Vector3(0, 0.45, 0)
	var prof := _pv([Vector2(-1.48, 0), Vector2(-1.48, 0.47), Vector2(-1.45, 0.495), Vector2(-1.38, 0.495), Vector2(-1.35, 0.42), Vector2(-1.25, 0.42),
		Vector2(-1.21, 0.49), Vector2(0.45, 0.48), Vector2(0.47, 0.452), Vector2(0.82, 0.45), Vector2(1.22, 0.33), Vector2(1.45, 0.15), Vector2(1.49, 0)])
	var mats := [BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, COPPER, COPPER, COPPER, COPPER]
	p.add(flag(lathe(prof, 14, BRASS, [false, true, false, false, false, false, false, true, false, false, false, false], false, mats).xf(
		Transform3D(Basis(), Vector3(c.x, c.y, 0))), SLOT * 1))
	return flag(p, MAGF)

## base do pente (no espaço do pente): chapa de aço com a aba da frente e um degrau embaixo
func base_plate() -> Part:
	var p := prism(fillet(_pv([Vector2(-1.8, -1.22), Vector2(1.5, -1.22), Vector2(2.15, -0.75), Vector2(2.15, 0.75), Vector2(1.5, 1.22), Vector2(-1.8, 1.22)]),
		0.28, 3), -12.35, -11.95, 0.1, BASE, 2, TOP)
	p.add(prism(fillet(_pv([Vector2(-1.7, -1.1), Vector2(1.4, -1.1), Vector2(1.95, -0.7), Vector2(1.95, 0.7), Vector2(1.4, 1.1), Vector2(-1.7, 1.1)]),
		0.25, 3), -MAG_L, -12.3, 0.08, BASE, 2, TOP))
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
	gun.add(await panel(false))
	gun.add(await panel(true))
	gun.add(trigger())
	gun.add(await hammer())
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
	ox = X0
	oy = OY
	print("CZ 75 pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	var g := gp(4.18, 0.0)
	print("  G=[%.2f, %.2f] SR=[%.2f, %.2f] SF=[%.2f, %.2f] M=[%.2f, %.2f] EJ=[%.2f, %.2f, %.2f]" % [g.x - X0, g.y - OY, 0.85 - X0, SIGHT_Y - OY,
		18.45 - X0, SIGHT_Y - OY, MZ - X0, -OY, 8.85 - X0, 0.6 - OY, SW])
	# pontas do pente que batem no chão (modelo do pente, cm): cantos da base e da boca
	var mb := PackedStringArray()
	for q in [Vector3(2.15, -MAG_L, 1.2), Vector3(-1.8, -MAG_L, 1.2), Vector3(1.62, 0.0, 1.12), Vector3(-1.6, -0.35, 1.12)]:
		for sd in [1.0, -1.0]:
			var w := mag_xf() * Vector3(q.x, q.y, q.z * sd)
			mb.append("[%.2f, %.2f, %.2f]" % [w.z, w.y - MTOP.y, -(w.x - MTOP.x)])
	print("  MB=[", ", ".join(mb), "]")
	quit()
