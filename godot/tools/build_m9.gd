## Monta a M9 do Deadzone: pistola de serviço de tamanho cheio, fictícia (desenho próprio, não copia arma real nem de
## jogo), feita só com código, peça por peça: ferrolho de aço preto com o nariz chanfrado em cima, frisos inclinados atrás
## e na frente, canal fosco em cima entre as miras e a janela de ejeção na direita mostrando a câmara do cano inox (o
## ferrolho é oco: aberto, aparecem a câmara e a vareta da mola); armação de alumínio cinza azulado com a capa do trilho
## (duas fendas), guarda-mato quadrado com o gancho na frente, cauda comprida por cima da mão e o punho inclinado com a
## frente e as costas ásperas; placas de polímero com o medalhão liso e os sulcos embaixo; cão armado com o furo,
## gatilho curvo, retém do ferrolho, trava e botão do pente na esquerda, alavanca de desmontagem na frente; alça de
## entalhe com dois pontos brancos e massa com o ponto verde aceso. Pente de 15 de aço azulado com a base de polímero e
## os furos de conferência (5, 10 e 15) mostrando o latão.
##   godot --headless --path . -s res://tools/build_m9.gd [-- --no-ao]
## Saída: assets/weapons/m9dz.res (a arma), m9dz_pente.res (o pente sozinho, para a troca: origem no meio da boca dele,
## mesmos eixos da arma) e estojo9dz.res (o estojo vazio de 9 mm que sai pela janela; eixo no cano, boca para a frente).
## Desenho em cm: x para a frente (0 = traseira do ferrolho), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem na boca do pente (x = X0, y = OY).
## O ferrolho (com as miras e o extrator) leva COLOR.a = 0 (anda com "ferrolho") e o pente 2/3 (some com "pente"); os
## cartuchos do pente levam a posição em UV2.x (assets/weapons/m9dz.gdshader).
extends "res://tools/dz_kit.gd"

const X0 := 5.0
const OY := -1.5
const OUT := "res://assets/weapons/m9dz.res"
const OUT_P := "res://assets/weapons/m9dz_pente.res"
const OUT_C := "res://assets/weapons/estojo9dz.res"
const SHADER_S := "res://assets/weapons/m9dz.gdshader"

const SLIDE := 0      # aço preto nitretado do ferrolho
const FRAME := 1      # alumínio cinza azulado da armação
const PANEL := 2      # placas do punho (polímero áspero)
const BASE := 5       # base do pente (polímero)
const COPPER := 8     # ponta dos cartuchos
const BRASS := 10
const BARREL := 11    # cano inox
const MAGB := 12      # corpo do pente (aço azulado)
const WHITE := 13     # pontos brancos da alça
const FRAMER := 14    # armação áspera (frente e costas do punho)

# ferrolho
const SX1 := 20.2                   # frente
const SW := 1.42                    # meia largura
const SY0 := -1.55                  # fundo (em cima da armação)
const SY1 := 1.65                   # topo
const ST := 2.35                    # topo da alça e da massa (mesma altura)
const SIGHT_Y := 2.15               # linha de mira: centro dos três pontos
const BO := 3.8                     # curso do ferrolho (cm)
# cano
const CHX := 7.0                    # traseira da câmara (face do ferrolho)
const BR := 0.62
const MZ := 20.05                   # boca
# armação
const FW := 1.38                    # meia largura
const FY_D := -3.05                 # fundo da capa do trilho
const FX1 := 17.6                   # frente da capa
# punho: o eixo do pente, inclinado RAKE graus, passa pela boca do pente MTOP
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
## do espaço do pente (u para a frente, v para cima pelo eixo, s) para o desenho da arma
static func mag_xf() -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(-RAKE)), Vector3(MTOP.x, MTOP.y, 0))
## disco fino virado para trás (eixo x), centro (y, s), entre x0 e x1
func disc(x0: float, x1: float, r: float, y: float, s: float, mat: int, seg := 14) -> Part:
	return lathe(_pv([Vector2(x0, 0), Vector2(x0, r), Vector2(x1, r), Vector2(x1, 0)]), seg, mat).xf(Transform3D(Basis(), Vector3(0, y, s)))

# ---------------- ferrolho ----------------
## seção (s, y) do ferrolho: cantos de cima bem redondos
static func sl_sec(d: float) -> PackedVector2Array:
	return off(rr4(-SW, SY0, SW, SY1, 0.3, 0.62, 5), d)

## friso inclinado (o topo vai para a frente) que corta a lateral direita a partir de x
static func serr(x: float) -> PackedVector2Array:
	return _pv([Vector2(x - 0.08, -1.32), Vector2(x + 0.08, -1.32), Vector2(x + 0.6, 1.2), Vector2(x + 0.44, 1.2)])

func slide() -> Part:
	var xs := [0.0, 0.16, SX1 - 0.22, SX1]
	var body := loft([sl_sec(-0.14), sl_sec(0.0), sl_sec(0.0), sl_sec(-0.2)], xs, SLIDE, [true, false, true])
	var cuts := []
	# oco por dentro (o cano e a vareta da mola ficam aí) e aberto embaixo
	cuts.append(prism(rrect(1.9, SY0 - 0.4, 19.4, 0.88, 0.12, 2), -0.95, 0.95, 0.0, DARK))
	# furos da frente: cano e vareta
	cuts.append(lathe(_pv([Vector2(19.0, 0), Vector2(19.0, 0.68), Vector2(20.6, 0.68), Vector2(20.6, 0)]), 22, DARK))
	cuts.append(lathe(_pv([Vector2(19.0, 0), Vector2(19.0, 0.34), Vector2(20.6, 0.34), Vector2(20.6, 0)]), 14, DARK).xf(
		Transform3D(Basis(), Vector3(0, -1.05, 0))))
	# janela de ejeção na direita (passa por cima até perto do meio)
	cuts.append(prism(rrect(7.3, -0.35, 11.3, 3.2, 0.3, 3), 0.22, 2.5, 0.0, SLIDE))
	# frisos de trás e da frente, dos dois lados
	for x in [1.25, 1.67, 2.09, 2.51, 2.93, 3.35, 3.77, 4.19, 13.9, 14.32, 14.74, 15.16, 15.58]:
		var g := prism(serr(float(x)), SW - 0.12, SW + 0.6, 0.0, SLIDE)
		cuts.append(g)
		cuts.append(prism(serr(float(x)), SW - 0.12, SW + 0.6, 0.0, SLIDE).xf(mirror_s()))
	# degrau raso nas laterais entre os frisos (a parte de cima fica mais estreita)
	for sd in [1.0, -1.0]:
		var stp := prism(rrect(4.75, 0.62, 13.45, 3.0, 0.32, 3), SW - 0.09, SW + 0.6, 0.0, SLIDE)
		cuts.append(stp if sd > 0.0 else stp.xf(mirror_s()))
	# canal fosco em cima entre as miras
	cuts.append(prism(rrect(3.4, -0.34, 18.2, 0.34, 0.2, 2), SY1 - 0.07, SY1 + 0.6, 0.0, SLIDE, 1, TOP))
	# nariz chanfrado em cima e a quina de trás
	cuts.append(prism(_pv([Vector2(19.45, SY1), Vector2(20.2, 0.95), Vector2(20.8, 0.95), Vector2(20.8, SY1 + 0.8), Vector2(19.45, SY1 + 0.8)]),
		-2.5, 2.5, 0.0, SLIDE))
	cuts.append(prism(_pv([Vector2(-0.5, 0.45), Vector2(1.0, 2.25), Vector2(-0.5, 2.25)]), -2.5, 2.5, 0.0, SLIDE))
	# rasgo do cão embaixo atrás
	cuts.append(prism(rrect(-0.6, SY0 - 0.4, 1.4, -0.85, 0.15, 2), -0.52, 0.52, 0.0, DARK))
	var p := await csg([body], cuts, "ferrolho")
	# extrator na direita, atrás da janela
	p.add(prism(fillet(_pv([Vector2(4.4, 0.22), Vector2(7.15, 0.22), Vector2(7.25, 0.5), Vector2(7.1, 0.74), Vector2(4.4, 0.74)]), 0.12, 2),
		SW - 0.05, SW + 0.07, 0.03, STEEL, 1))
	p.add(pin(4.85, 0.48, 0.1, SW + 0.04, SW + 0.1, STEEL, 10))
	if not OS.get_cmdline_user_args().has("--sem-miras"):   # lendária com mira especial: sem alça e massa
		# alça: bloco na cauda de andorinha com o entalhe e dois pontos brancos atrás
		var rs := prism(_pv([Vector2(1.05, SY1 - 0.08), Vector2(3.15, SY1 - 0.08), Vector2(2.6, ST), Vector2(1.05, ST)]), -1.1, 1.1, 0.05, BLK, 1)
		var notch := prism(rrect(0.6, 1.95, 3.6, 3.2, 0.04, 1), -0.26, 0.26, 0.0, BLK)
		var rsc: Part = await csg([rs], [notch], "alça")
		for sd in [-0.62, 0.62]:
			rsc.add(disc(1.02, 1.07, 0.085, SIGHT_Y, sd, WHITE))
		rsc.add(screw(Vector3(2.35, SY1 + 0.25, 1.08), Vector3(2.35, SY1 + 0.25, 1.16), 0.13, STEEL, 8))
		p.add(rsc)
		# massa: base e o poste com o ponto aceso atrás
		p.add(prism(_pv([Vector2(18.35, SY1 - 0.08), Vector2(19.6, SY1 - 0.08), Vector2(19.45, SY1 + 0.16), Vector2(18.5, SY1 + 0.16)]), -0.5, 0.5, 0.03, BLK, 1))
		p.add(prism(_pv([Vector2(18.75, SY1), Vector2(19.42, SY1), Vector2(19.25, ST), Vector2(18.75, ST)]), -0.16, 0.16, 0.025, BLK, 1))
		p.add(disc(18.72, 18.77, 0.08, SIGHT_Y, 0.0, GLOW))
	return flag(p, MOV)

# ---------------- cano ----------------
## cano inox: a câmara (bloco que aparece na janela, com a boca escura atrás), o tubo e a boca com a coroa; vareta da
## mola embaixo
func barrel() -> Part:
	var p := lathe(_pv([Vector2(11.2, 0), Vector2(11.2, BR), Vector2(MZ - 0.08, BR), Vector2(MZ, BR - 0.08), Vector2(MZ, 0.44), Vector2(MZ - 1.2, 0.44),
		Vector2(MZ - 1.2, 0)]), 24, BARREL, [false, false, true, false, false, false], false, [BARREL, BARREL, BARREL, BARREL, DARK, DARK])
	p.add(prism(rr4(-0.9, -0.62, 0.9, 0.86, 0.15, 0.25, 3), CHX, 11.4, 0.06, BARREL, 1, FRONT))
	p.add(disc(CHX - 0.02, CHX + 0.03, 0.5, 0.0, 0.0, DARK, 18))
	# vareta da mola (a ponta aparece no furo da frente)
	p.add(lathe(_pv([Vector2(16.8, 0), Vector2(16.8, 0.3), Vector2(20.02, 0.3), Vector2(20.08, 0.24), Vector2(20.08, 0)]), 14, STEEL,
		[false, false, true, false]).xf(Transform3D(Basis(), Vector3(0, -1.05, 0))))
	return p

# ---------------- armação ----------------
## ponta redonda da cauda (atrás, por cima da mão), de baixo para cima
static func tang_tip() -> PackedVector2Array:
	var out := PackedVector2Array()
	for a in [-70.0, -110.0, -145.0, 180.0, 145.0, 115.0]:
		out.append(Vector2(-1.0, -1.88) + Vector2.from_angle(deg_to_rad(a)) * 0.33)
	return out

func frame() -> Part:
	var ft := gp(0.0, GD)
	ft = gp((-3.3 - ft.y) / dvec().y, GD)           # frente do punho um pouco abaixo do topo da abertura do guarda-mato
	var A := fillet(_pv([Vector2(-1.0, SY0), Vector2(FX1 - 0.25, SY0), Vector2(FX1, SY0 - 0.3), Vector2(FX1, FY_D + 0.4), Vector2(FX1 - 0.4, FY_D),
		Vector2(13.3, FY_D), Vector2(12.6, -3.3), ft, gp(GRIP_T, GD), gp(GRIP_T, -GD), gp(1.96, -GD), Vector2(1.0, -2.45), Vector2(0.0, -2.32),
		Vector2(-0.6, -2.22)]) + tang_tip(), 0.28, 3)
	var body := prism(A, -FW, FW, 0.18, FRAME, 2)
	# guarda-mato: quadrado com o gancho na frente embaixo (mais fino que a armação)
	var B := fillet(_pv([Vector2(12.8, -3.0), Vector2(13.5, -3.0), Vector2(13.66, -3.35), Vector2(13.62, -5.45), Vector2(13.95, -5.68),
		Vector2(13.95, -5.98), Vector2(13.45, -6.35), Vector2(6.6, -6.35), Vector2(6.0, -6.1), Vector2(6.2, -3.0)]), 0.25, 3)
	var guard := prism(B, -0.55, 0.55, 0.18, FRAME, 2)
	var cuts := []
	var o_top := gp(0.0, GD - 0.08)
	o_top = gp((-3.15 - o_top.y) / dvec().y + 0.0, GD - 0.08)
	var ob := gp((-5.75 - gp(0.0, GD - 0.08).y) / dvec().y, GD - 0.08)
	cuts.append(prism(fillet(_pv([o_top, Vector2(12.85, -3.15), Vector2(12.98, -3.4), Vector2(12.98, -5.45), Vector2(12.68, -5.75), ob]), 0.35, 3),
		-2.5, 2.5, 0.0, FRAME))
	# trilho embaixo da capa: sulco dos dois lados e duas fendas
	for sd in [1.0, -1.0]:
		cuts.append(capsule(14.0, 17.9, 0.17, -2.62, sd * (FW + 0.05), FRAME, 4))
	for x in [14.75, 16.05]:
		cuts.append(prism(rrect(float(x), FY_D - 0.4, float(x) + 0.45, FY_D + 0.28, 0.06, 1), -2.5, 2.5, 0.0, FRAME))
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
	# pinos: gatilho, cão, retém
	p.add(pin(8.45, -2.45, 0.15, -FW - 0.03, FW + 0.03, STEEL, 12))
	p.add(pin(0.6, -1.95, 0.14, -FW - 0.03, FW + 0.03, STEEL, 12))
	return p

## placa do punho da direita (a da esquerda é o espelho): medalhão liso em cima, cinco sulcos embaixo, dois parafusos
func panel(left: bool) -> Part:
	var poly := fillet(_pv([gp(2.0, -GD + 0.42), Vector2(4.2, -2.85), Vector2(5.4, -3.6), gp(2.769, GD - 0.42), gp(11.55, GD - 0.42),
		gp(11.55, -GD + 0.42)]), 0.55, 3)
	var pl := prism(poly, 1.25, GWP, 0.16, PANEL, 2)
	var cuts := []
	var oval := PackedVector2Array()
	var c := gp(4.5, 0.15)
	for k in 24:
		var a := TAU * float(k) / 24.0
		oval.append(c + nvec() * cos(a) * 0.95 - dvec() * sin(a) * 1.35)
	cuts.append(recess(oval, GWP, GWP - 0.08, BLK, PANEL, 0.04))
	for t in [7.3, 8.15, 9.0, 9.85, 10.7]:
		var a2 := gp(float(t), -1.75)
		var b2 := gp(float(t), 1.75)
		cuts.append(capsule3(Vector3(a2.x, a2.y, GWP + 0.03), Vector3(b2.x, b2.y, GWP + 0.03), 0.15, PANEL, 3))
	var p := await csg([pl], cuts, "placa")
	for st in [[2.75, -0.5], [6.35, 0.2]]:
		var q := gp(float(st[0]), float(st[1]))
		p.add(screw(Vector3(q.x, q.y, GWP - 0.05), Vector3(q.x, q.y, GWP + 0.06), 0.2, STEEL, 10))
	if left:
		p.xf(mirror_s())
	return p

## gatilho curvo (a face côncava para o dedo)
func trigger() -> Part:
	return prism(fillet(_pv([Vector2(8.2, -2.7), Vector2(8.8, -2.7), Vector2(8.8, -3.05), Vector2(8.92, -3.55), Vector2(9.12, -4.0), Vector2(9.42, -4.38),
		Vector2(9.75, -4.62), Vector2(9.62, -4.98), Vector2(9.3, -4.95), Vector2(9.02, -4.76), Vector2(8.75, -4.5), Vector2(8.51, -4.15),
		Vector2(8.33, -3.6), Vector2(8.2, -3.0)]), 0.1, 2), -0.3, 0.3, 0.07, BLK, 1)

## cão armado (inclinado para trás): base redonda em volta do pino, pescoço e a cabeça larga com o furo e a espora
## para o polegar; desenhado em (a ao longo do cão, b para cima e para a frente) a partir do pino
const HAM_P := Vector2(0.6, -1.95)
const HAM_A := 128.0
func hammer() -> Part:
	var u := Vector2.from_angle(deg_to_rad(HAM_A))
	var v := Vector2(u.y, -u.x)
	var ab := [[0.0, 0.62], [-0.44, 0.44], [-0.62, 0.0], [-0.44, -0.44], [0.0, -0.62], [1.0, -0.42], [1.9, -0.5], [2.7, -0.6], [3.3, -0.66],
		[3.66, -0.5], [3.78, -0.14], [3.62, 0.22], [3.25, 0.5], [2.55, 0.58], [1.8, 0.42], [1.0, 0.44], [0.45, 0.6]]
	var poly := PackedVector2Array()
	for q in ab:
		poly.append(HAM_P + u * float(q[0]) + v * float(q[1]))
	var h := prism(fillet(poly, 0.12, 2), -0.46, 0.46, 0.09, STEEL, 2)
	var cuts := []
	var hc := HAM_P + u * 2.45 + v * 0.02
	cuts.append(lathe(_pv([Vector2(-1.0, 0), Vector2(-1.0, 0.24), Vector2(1.0, 0.24), Vector2(1.0, 0)]), 14, DARK).xf(
		Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(hc.x, hc.y, 0))))
	# frisos na ponta da espora (atravessam a largura)
	for q in [[3.71, -0.36], [3.79, -0.06], [3.68, 0.24]]:
		var c := HAM_P + u * float(q[0]) + v * float(q[1])
		cuts.append(capsule3(Vector3(c.x, c.y, -0.9), Vector3(c.x, c.y, 0.9), 0.06, STEEL, 3))
	return await csg([h], cuts, "cão")

## comandos da esquerda: retém do ferrolho, alavanca de desmontagem, trava atrás e o botão do pente
func controls() -> Part:
	var p := Part.new()
	p.add(prism(fillet(_pv([Vector2(12.25, -1.8), Vector2(12.45, -2.2), Vector2(12.1, -2.55), Vector2(8.0, -2.6), Vector2(6.75, -2.82),
		Vector2(6.3, -2.62), Vector2(6.45, -2.1), Vector2(7.6, -1.85)]), 0.18, 2), -FW - 0.2, -FW + 0.02, 0.06, STEEL, 1))
	p.add(pin(12.0, -2.2, 0.2, -FW - 0.27, -FW - 0.1, STEEL, 12))
	# desmontagem: disco com a aba para a frente
	p.add(pin(14.2, -2.25, 0.42, -FW - 0.16, -FW + 0.02, STEEL, 16))
	p.add(prism(fillet(_pv([Vector2(14.2, -1.97), Vector2(15.3, -2.05), Vector2(15.42, -2.3), Vector2(14.2, -2.53)]), 0.1, 2), -FW - 0.16, -FW + 0.02,
		0.04, STEEL, 1))
	# trava: placa atrás e o apoio do polegar
	p.add(prism(fillet(_pv([Vector2(3.3, -1.78), Vector2(3.35, -2.3), Vector2(1.9, -2.48), Vector2(0.75, -2.3), Vector2(0.5, -1.95), Vector2(0.75, -1.75)]),
		0.15, 2), -FW - 0.16, -FW + 0.02, 0.05, STEEL, 1))
	p.add(prism(fillet(_pv([Vector2(2.55, -2.12), Vector2(3.45, -2.12), Vector2(3.45, -2.48), Vector2(2.55, -2.48)]), 0.1, 2), -FW - 0.5, -FW - 0.1,
		0.06, STEEL, 1))
	p.add(pin(1.0, -2.0, 0.22, -FW - 0.22, -FW - 0.1, STEEL, 12))
	# botão do pente (redondo, saltado da placa)
	p.add(slathe(_pv([Vector2(-FW + 0.1, 0), Vector2(-FW + 0.1, 0.42), Vector2(-GWP - 0.12, 0.42), Vector2(-GWP - 0.19, 0.35), Vector2(-GWP - 0.19, 0)]),
		18, BLK, 5.95, -4.0, [false, false, true, false]))
	return p

# ---------------- pente ----------------
## pente de 15 (no espaço da arma, encaixado): corpo de aço com a frente redonda e os lábios, base de polímero com a
## aba da frente, três furos de conferência atrás (o latão aparece se tem munição até ali) e o cartucho de cima
func magazine() -> Part:
	var body := prism(fillet(_pv([Vector2(-1.6, -1.12), Vector2(0.95, -1.12), Vector2(1.62, -0.55), Vector2(1.62, 0.55), Vector2(0.95, 1.12),
		Vector2(-1.6, 1.12)]), 0.22, 3), -12.0, -0.35, 0.05, MAGB, 1, TOP)
	body.add(prism(fillet(_pv([Vector2(-1.5, -0.75), Vector2(1.3, -0.75), Vector2(1.5, -0.4), Vector2(1.5, 0.4), Vector2(1.3, 0.75), Vector2(-1.5, 0.75)]),
		0.15, 2), -0.45, 0.0, 0.05, MAGB, 1, TOP))
	var cuts := []
	var marks := [[5, -1.55], [10, -4.05], [15, -6.55]]
	for mk in marks:
		cuts.append(lathe(_pv([Vector2(-1.9, 0), Vector2(-1.9, 0.17), Vector2(-1.48, 0.17), Vector2(-1.48, 0)]), 12, MAGB, [], false,
			[MAGB, MAGB, DARK]).xf(Transform3D(Basis(), Vector3(0, float(mk[1]), 0))))
	var p: Part = await csg([body], cuts, "pente")
	for mk in marks:
		p.add(flag(disc(-1.5, -1.47, 0.165, float(mk[1]), 0.0, BRASS, 12), SLOT * int(mk[0])))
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

## base do pente (no espaço do pente)
func base_plate() -> Part:
	return prism(fillet(_pv([Vector2(-1.85, -1.3), Vector2(1.45, -1.3), Vector2(2.25, -0.8), Vector2(2.25, 0.8), Vector2(1.45, 1.3), Vector2(-1.85, 1.3)]),
		0.3, 3), -MAG_L, -11.95, 0.15, BASE, 2, TOP)

## estojo vazio de 9 mm (centro na origem, boca para a frente): latão com o sulco do extrator e a espoleta
func casing() -> Part:
	var p := lathe(_pv([Vector2(-0.96, 0), Vector2(-0.96, 0.495), Vector2(-0.86, 0.495), Vector2(-0.84, 0.43), Vector2(-0.74, 0.43), Vector2(-0.70, 0.49),
		Vector2(0.96, 0.475), Vector2(0.96, 0.43), Vector2(0.4, 0.43), Vector2(0.4, 0)]), 14, BRASS, [false, true, false, false, false, false, true, false, false],
		false, [BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, DARK, DARK])
	p.add(disc(-0.975, -0.95, 0.2, 0.0, 0.0, BRIGHT, 12))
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
	gun.add(controls())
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
	print("M9 pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	var g := gp(4.18, 0.0)
	var ga0 := gp(1.2, 0.0)
	var ga1 := gp(11.5, 0.0)
	print("  G=[%.2f, %.2f] GA=[%.2f, %.2f, %.2f, %.2f] SR=[%.2f, %.2f] SF=[%.2f, %.2f] M=[%.2f, %.2f]" % [g.x - X0, g.y - OY, ga0.x - X0, ga0.y - OY,
		ga1.x - X0, ga1.y - OY, 1.05 - X0, SIGHT_Y - OY, 18.75 - X0, SIGHT_Y - OY, MZ - X0, -OY])
	print("  MG=[%.2f, %.2f] MK=%.1f CH=[%.2f, %.2f, 0] EJ=[%.2f, %.2f, %.2f] GI=[%.2f, %.2f, -0.5] GT=[%.2f, %.2f, -1.85]" % [MTOP.x - X0, MTOP.y - OY,
		-RAKE, 3.0 - X0, 0.3 - OY, 9.3 - X0, 0.6 - OY, SW, 8.45 - X0, -4.2 - OY, 9.8 - X0, -2.0 - OY])
	quit()
