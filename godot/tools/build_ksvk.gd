## Monta a KSVK do Deadzone: fuzil antimaterial de ferrolho fictício de calibre .50 em bullpup (desenho próprio, não
## copia arma real nem de jogo), feito só com código, peça por peça: caixa única de polímero verde-oliva com a coronha
## vazada embaixo (janela para a mão de apoio), o apoio de bochecha áspero em cima e a soleira de borracha côncava com
## os frisos; janela de ejeção na direita (o ferrolho redondo com os dois ressaltos polidos na cabeça aparece nela);
## rasgo comprido na esquerda por onde corre a haste da alavanca, que fica na frente do punho com a bola preta na ponta
## (levanta girando em volta da haste e anda para trás com o ferrolho); poço do pente atrás do punho com o retém de
## pá na frente dele; punho de polímero preto pontilhado, guarda-mato oval e gatilho reto; trava de botão em cima do
## punho; guarda-mão em U embaixo do cano com os furos dos lados, os frisos embaixo e as placas pontilhadas para a mão;
## ponte em cima do cano levando o trilho alto (com os rasgos de alívio) até o anel da frente; bipé de tubo dobrado
## para trás dos lados da ponte; cano liso que afina; freio de boca redondo com três janelas grandes de cada lado,
## respiros em cima, coroa funda e porca sextavada; alça de abertura quadrada com o arco de proteção e massa de poste
## dentro de um anel com o ponto âmbar (as duas deitam quando há luneta); pente de cinco tiros com as janelas
## compridas de conferência, dois frisos dos lados e a base oliva com a aba de puxar.
##   godot --headless --path . -s res://tools/build_ksvk.gd [-- --no-ao]
## Saída: assets/weapons/ksvkdz.res (miras em pé), ksvkdz_f.res (miras deitadas) e ksvkdz_pente.res (o pente sozinho,
## para a troca de pente: origem no meio da boca do pente, mesmos eixos da arma). O estojo vazio é o da M82
## (estojo50dz.res, tools/build_m82.gd).
## Desenho em cm: x para a frente (0 = traseira da caixa, atrás dela a soleira), y para cima (0 = eixo do cano), s para
## a direita. Modelo: metros, cano para -Z, origem no eixo do cano em x = X0 (frente da caixa).
## O ferrolho leva COLOR.a = 0 (gira em volta do eixo do cano com "giro" e anda para trás com "ferrolho"); a alavanca,
## a luva e a haste dela 1/3 (giram em volta do eixo da haste com "giro" e andam com "ferrolho"); o pente 2/3 (some com
## "pente"); os cartuchos de dentro do pente e o transportador levam a posição na pilha em UV2.x
## (assets/weapons/ksvkdz.gdshader).
extends "res://tools/dz_kit.gd"

const X0 := 44.0
const RT := 6.4                     # topo dos dentes do trilho (trilho alto, por cima da bochecha e da alavanca)
const SIGHT_Y := 9.0                # linha de mira: 2,6 acima do trilho (mirando, o trilho fica fora da tela)
const OUT := "res://assets/weapons/ksvkdz.res"
const OUT_F := "res://assets/weapons/ksvkdz_f.res"
const OUT_P := "res://assets/weapons/ksvkdz_pente.res"
const SHADER_M := "res://assets/weapons/ksvkdz.gdshader"

const RECV := 0       # polímero verde-oliva (caixa, guarda-mato, guarda-mão, base do pente)
const BRASS := 10     # latão dos estojos
const COPPER := 11    # cobre das balas
const BARREL := 12    # aço do cano
const FOLL := 14      # transportador do pente
const MAGR := 15      # polímero áspero (apoio de bochecha)

const HW := 2.7                     # meia largura da caixa
const HTOP := 3.6                   # topo da coronha (embaixo da bochecha)
const DECK := 4.95                  # topo da caixa na frente (base do trilho)
const HBOT := -4.4                  # fundo da caixa na frente (punho e guarda-mato)
const HEEL := -7.9                  # fundo da coronha
const HX1 := 44.0                   # frente da caixa
const LIP := -6.2                   # boca do poço do pente
const BO := 15.0                    # curso do ferrolho
const BFX := 25.0                   # face do ferrolho fechado (culatra do cano)
const HY := 1.4                     # eixo da haste da alavanca (y, s): a alavanca gira em volta dele
const HS := -2.3
const LIFT := 65.0                  # quanto a alavanca levanta (graus)
const KX := 40.0                    # bola da alavanca (x, y, s), abaixada
const KY := -0.35
const KS := -4.75
const SLX0 := 23.0                  # rasgo da haste na esquerda
const SLX1 := 42.0

# guarda-mão e ponte do trilho
const FX0 := 44.0
const FX1 := 69.8
const FW := 2.5
const FY0 := -4.2
const FY1 := 0.4
const BRX1 := 74.0
const BRY0 := 3.7
const BRW := 1.6
# cano e boca
const BX1 := 110.0                  # fim do cano (dentro do freio)
const MZ0 := 108.9                  # trás do freio
const MZ1 := 122.0                  # frente do freio
const RSX := 23.6                   # alça (placa da abertura)
const FSX := 72.4                   # massa (poste)

# pente: desenhado no espaço dele (u para a frente, v para cima ao longo do pente, s para a direita), com a boca em v = 0
const MTOP := Vector2(17.0, -1.6)   # meio da boca do pente (no desenho da arma)
const MRAKE := 0.0                  # o pente entra reto
const MD := 7.2                     # meia profundidade (frente-trás)
const MW := 1.86                    # meia largura
const MBOT := -11.8                 # fundo do corpo (a base vem embaixo)
const MPITCH := 1.62                # entre um cartucho e o próximo na pilha (o shader usa o mesmo)
const MV1 := -1.2                   # eixo do cartucho de cima (no meio)
const MV2 := -3.15                  # eixo do 2º (daí para baixo, duas fileiras desencontradas)
const MSX := 0.62                   # lado (s) dos eixos das duas fileiras
const WELL_V := -4.6                # fundo do poço no espaço do pente (o pente entra até aqui)

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--no-ao":
			no_ao = true
	_run()

func material() -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(SHADER_M)
	sm.set_shader_parameter("tex_n", load(TEX_N))
	sm.set_shader_parameter("tex_v", load(TEX_V))
	return sm

## soma "flag" aos códigos de todos os triângulos
static func flag(p: Part, f: int) -> Part:
	for i in p.m.size():
		p.m[i] = p.m[i] | f
	return p

## do espaço do pente (u, v, s) para o desenho da arma
static func mag_xf() -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(MRAKE)), Vector3(MTOP.x, MTOP.y, 0))

static func _side(p: Part, sd: float) -> Part:
	return p.xf(mirror_s()) if sd < 0.0 else p

## cortador de um vão que atravessa a peça de -w a w, com a borda arredondada (raio r) nas duas faces
func win_cut(poly: PackedVector2Array, w: float, r: float, mat: int, frame := SIDE, steps := 3) -> Part:
	var rings := [[r, w + 1.0, false]]
	for k in steps + 1:
		var a := PI * 0.5 * float(k) / float(steps)
		rings.append([r * (1.0 - sin(a)), w - r * (1.0 - cos(a)), k > 0])
	for k in range(steps, -1, -1):
		var a := PI * 0.5 * float(k) / float(steps)
		rings.append([r * (1.0 - sin(a)), -w + r * (1.0 - cos(a)), k < steps])
	rings.append([r, -w - 1.0, false])
	return stack(poly, rings, mat, frame)

## cavidade do poço do pente (no desenho da arma)
func well_cut() -> Part:
	return stack(rrect(-MD - 0.06, -MW - 0.08, MD + 0.06, MW + 0.08, 0.38, 3), [[0.0, 0.6, false], [0.0, WELL_V - 0.8, false]], DARK, TOP).xf(mag_xf())

# ---------------- caixa, ferrolho e alavanca ----------------
static func housing_outline() -> PackedVector2Array:
	return _pv([Vector2(0.0, HTOP), Vector2(0.0, HEEL), Vector2(5.0, HEEL), Vector2(9.3, LIP), Vector2(24.7, LIP), Vector2(24.7, HBOT - 0.4),
		Vector2(25.1, HBOT), Vector2(HX1, HBOT), Vector2(HX1, DECK), Vector2(21.2, DECK), Vector2(19.6, HTOP)])

## caixa única: coronha vazada embaixo, janela de ejeção na direita, rasgo da haste na esquerda, rebaixos rasos dos
## lados, o poço do pente e a fenda do gatilho
func housing() -> Part:
	var body := prism(fillet(housing_outline(), 0.6, 3), -HW, HW, 0.3, RECV, 3)
	var cuts := [well_cut()]
	# janela da coronha (a mão de apoio entra por ela)
	cuts.append(win_cut(fillet(_pv([Vector2(1.8, -1.9), Vector2(7.6, -1.9), Vector2(7.6, -4.6), Vector2(4.6, -6.5), Vector2(1.8, -6.5)]), 1.0, 4), HW, 0.4, RECV))
	# janela de ejeção (direita) e rasgo da haste (esquerda)
	cuts.append(recess(rrect(10.2, -1.0, 25.8, 1.9, 0.4, 3), HW, -0.6, DARK, RECV, 0.08))
	cuts.append(recess(rrect(SLX0, HY - 0.75, SLX1, HY + 0.75, 0.5, 3), HW, HW - 1.3, DARK, RECV, 0.06).xf(mirror_s()))
	# rebaixos rasos dos lados (na frente da janela / embaixo do rasgo) e no poço
	cuts.append(recess(rrect(27.4, -3.6, 42.8, 3.4, 0.7, 3), HW, HW - 0.12, RECV, RECV, 0.05))
	cuts.append(recess(rrect(27.4, -3.6, 42.8, -0.3, 0.5, 3), HW, HW - 0.12, RECV, RECV, 0.05).xf(mirror_s()))
	for sd in [1.0, -1.0]:
		cuts.append(_side(recess(rrect(10.3, -5.75, 23.7, -2.9, 0.45, 3), HW, HW - 0.1, RECV, RECV, 0.04), float(sd)))
		# dois frisos em cima da janela da coronha
		for yy in [-0.7, 0.3]:
			cuts.append(_side(recess(rrect(2.0, float(yy) - 0.11, 8.6, float(yy) + 0.11, 0.1, 1), HW, HW - 0.1, DARK, RECV, 0.03), float(sd)))
	cuts.append(prism(rrect(37.8, -0.3, 39.0, 0.3, 0.15, 2), HBOT - 0.5, HBOT + 1.0, 0.0, DARK, 1, TOP))
	var p := await csg([body], cuts, "caixa")
	# lábio em volta da boca do poço
	var lip := prism(rrect(9.0, LIP - 0.05, 25.0, LIP + 0.6, 0.25, 2), -HW - 0.1, HW + 0.1, 0.12, RECV, 2)
	p.add(await csg([lip], [well_cut()], "lábio do poço"))
	return p

## ferrolho redondo (aço) com o sulco na direita, a cabeça polida com os dois ressaltos e o extrator (gira e anda)
func bolt() -> Part:
	var body := lathe(_pv([Vector2(12.4, 0), Vector2(12.4, 1.1), Vector2(12.6, 1.3), Vector2(23.9, 1.3), Vector2(23.9, 0)]), 24, STEEL, [false, true, false, false])
	var p := await csg([body], [capsule(14.0, 22.4, 0.16, 0.0, 1.3, DARK, 4)], "ferrolho")
	p.add(lathe(_pv([Vector2(23.8, 0), Vector2(23.8, 1.22), Vector2(24.95, 1.22), Vector2(25.0, 1.17), Vector2(25.0, 0)]), 24, BRIGHT, [false, true, false, false]))
	for yy in [1.0, -1.0]:
		var y0 := 1.05 * float(yy)
		var y1 := 1.6 * float(yy)
		p.add(prism(rrect(23.9, minf(y0, y1), 25.0, maxf(y0, y1), 0.1, 1), -0.45, 0.45, 0.05, BRIGHT, 1))
	p.add(prism(rrect(22.2, -0.25, 25.1, 0.25, 0.08, 1), 1.12, 1.42, 0.03, STEEL, 1))
	return flag(p, MOV)

## alavanca do ferrolho na esquerda, na frente do punho: haste que corre no rasgo, luva, braço de aço e a bola preta
## (gira em volta da haste e anda com o ferrolho)
func handle() -> Part:
	var p := Part.new()
	var ax := Transform3D(Basis(), Vector3(0, HY, HS))
	p.add(lathe(_pv([Vector2(SLX0 + 0.8, 0), Vector2(SLX0 + 0.8, 0.32), Vector2(SLX0 + 0.9, 0.4), Vector2(38.6, 0.4), Vector2(38.6, 0)]), 14, STEEL,
		[false, true, false, false]).xf(ax))
	p.add(lathe(_pv([Vector2(38.4, 0), Vector2(38.4, 0.5), Vector2(38.55, 0.6), Vector2(41.35, 0.6), Vector2(41.5, 0.5), Vector2(41.5, 0)]), 18, BLK,
		[false, true, false, true, false]).xf(ax))
	var H := Vector2(HS, HY)
	var K := Vector2(KS, KY)
	var dn := (K - H).normalized()
	var n := Vector2(-dn.y, dn.x)
	p.add(prism(fillet(_pv([H + n * 0.42, K + n * 0.3, K - n * 0.3, H - n * 0.42]), 0.12, 2), KX - 0.5, KX + 0.5, 0.12, STEEL, 2, FRONT))
	var prof := PackedVector2Array()
	for k in 9:
		var a := PI * float(k) / 8.0
		prof.append(Vector2(KX - 0.85 * cos(a), 0.85 * sin(a)))
	p.add(lathe(prof, 16, POLY).xf(Transform3D(Basis(), Vector3(0, KY, KS))))
	return flag(p, HNDL)

## guarda-mato oval (a traseira encosta no punho), gatilho reto, retém de pá na frente do poço, trava de botão em cima
## do punho e os pinos da caixa
func controls() -> Part:
	var p := Part.new()
	var outer := fillet(_pv([Vector2(34.0, HBOT + 0.1), Vector2(43.4, HBOT + 0.1), Vector2(43.4, -6.6), Vector2(42.0, -8.4), Vector2(34.0, -8.4)]), 0.9, 3)
	var inner := fillet(_pv([Vector2(35.5, HBOT + 0.45), Vector2(42.2, HBOT + 0.45), Vector2(42.2, -6.4), Vector2(41.3, -7.55), Vector2(35.5, -7.55)]), 0.7, 3)
	p.add(await csg([prism(outer, -0.7, 0.7, 0.15, RECV, 2)], [win_cut(inner, 0.7, 0.12, RECV)], "guarda-mato"))
	p.add(prism(_pv([Vector2(38.2, HBOT + 0.2), Vector2(38.8, HBOT + 0.2), Vector2(38.7, -5.3), Vector2(38.55, -6.2), Vector2(38.2, -6.75), Vector2(38.02, -6.6),
		Vector2(38.28, -5.85), Vector2(38.32, -5.1)]), -0.25, 0.25, 0.05, STEEL, 1))
	# retém do pente: pá na frente do poço
	p.add(prism(fillet(_pv([Vector2(24.72, HBOT + 0.1), Vector2(25.65, HBOT + 0.1), Vector2(25.55, -5.9), Vector2(25.15, -6.75), Vector2(24.72, -6.6)]), 0.2, 2),
		-0.9, 0.9, 0.1, BLK, 2))
	p.add(pin(25.2, HBOT - 0.3, 0.2, -1.0, 1.0, STEEL, 10))
	# trava de botão atravessada em cima do punho
	p.add(pin(31.6, -2.6, 0.42, -HW - 0.2, HW + 0.2, BLK, 16))
	p.add(pin(31.6, -2.6, 0.58, -HW - 0.05, HW + 0.05, STEEL, 16))
	for pp in [[8.6, 1.9, 0.3], [27.0, -3.9, 0.3], [43.0, -3.7, 0.3], [43.0, 3.9, 0.25], [11.6, -4.9, 0.18], [22.4, -4.9, 0.18]]:
		p.add(pin(float(pp[0]), float(pp[1]), float(pp[2]), -HW - 0.06, HW + 0.06, STEEL, 12))
	return p

# ---------------- punho ----------------
const GXF := 35.3                   # frente do punho na altura HBOT
const GY0 := -4.0                   # topo do punho (dentro da caixa)
const GY1 := -13.0                  # fundo
const GTAN := 0.27                  # inclinação do punho (15 graus)
static func _xf(y: float) -> float:
	return GXF + (y - HBOT) * GTAN

static func _gf(y: float) -> float:
	var x := _xf(y) + 0.1 * exp(-pow((y + 9.0) / 2.4, 2.0))
	for yb in [-8.0, -10.1]:
		x += 0.18 * exp(-pow((y - float(yb)) / 0.45, 2.0))
	return x + smoothstep(-12.3, -12.9, y) * 0.22

static func _gb(y: float) -> float:
	var x := _xf(y) - 4.35
	x -= 0.9 * smoothstep(HBOT - 1.6, HBOT - 0.1, y)
	x -= 0.3 * exp(-pow((y + 8.4) / 2.0, 2.0))
	return x - smoothstep(-12.3, -12.9, y) * 0.22

static func _gw(y: float) -> float:
	return 1.45 + 0.1 * exp(-pow((y + 8.4) / 2.5, 2.0)) + smoothstep(-12.3, -12.9, y) * 0.12

## seção do punho (x, s): frente e costas arredondadas, lados quase retos
func gsec(xf: float, xb: float, b: float, n := 22) -> PackedVector2Array:
	var out := PackedVector2Array()
	var xc := (xf + xb) * 0.5
	var a := (xf - xb) * 0.5
	for k in n:
		var t := TAU * k / n
		var c := cos(t)
		var sn := sin(t)
		var ce := signf(c) * pow(absf(c), 0.77)
		var se := signf(sn) * pow(absf(sn), 0.77)
		out.append(Vector2(xc + a * ce, b * (0.9 - 0.1 * c) * se))
	return out

## punho de polímero preto: dois apoios entre os dedos na frente, barriga da palma atrás, lados pontilhados e o pé
## alargado
func grip() -> Part:
	var ys := []
	var y := GY0
	while y > GY1 + 0.05:
		ys.append(y)
		y -= 0.3
	ys.append(GY1)
	var secs := []
	for yy in ys:
		secs.append(gsec(_gf(yy), _gb(yy), _gw(yy)))
	for st in [[0.12, GY1 - 0.1], [0.3, GY1 - 0.16]]:
		var d: float = st[0]
		secs.append(gsec(_gf(GY1) - d, _gb(GY1) + d, _gw(GY1) - d))
		ys.append(st[1])
	var gm := func(c: Vector3, nr: Vector3) -> int:
		var nn := nr.normalized()
		if c.y < -5.4 and c.y > -12.2 and absf(nn.z) > 0.55:
			return STIPP
		return POLY
	return ring_loft(secs, ys, gm, POLY)

# ---------------- coronha ----------------
## apoio de bochecha de polímero áspero em cima da coronha
func cheek() -> Part:
	return prism(fillet(_pv([Vector2(0.9, HTOP - 0.6), Vector2(19.4, HTOP - 0.6), Vector2(19.4, HTOP + 0.1), Vector2(17.6, 4.6), Vector2(2.4, 4.6),
		Vector2(0.9, 3.9)]), 0.5, 3), -1.95, 1.95, 0.25, MAGR, 3)

## espaçador preto e a soleira de borracha (traseira côncava) com quatro frisos de cada lado
func butt_pad() -> Part:
	var p := prism(fillet(_pv([Vector2(0.05, HTOP - 0.05), Vector2(-0.35, HTOP - 0.05), Vector2(-0.35, HEEL + 0.05), Vector2(0.05, HEEL + 0.05)]), 0.25, 2),
		-HW + 0.05, HW - 0.05, 0.1, BLK, 1)
	var pad := prism(fillet(_pv([Vector2(-0.3, HTOP + 0.35), Vector2(-2.7, HTOP + 0.6), Vector2(-2.4, -2.0), Vector2(-2.75, HEEL - 0.35), Vector2(-0.3, HEEL - 0.2)]),
		0.7, 3), -HW - 0.12, HW + 0.12, 0.5, RUBBER, 3)
	var cuts := []
	for sd in [1.0, -1.0]:
		for yy in [1.6, -0.9, -3.4, -5.9]:
			cuts.append(_side(recess(rrect(-2.2, float(yy) - 0.17, -0.75, float(yy) + 0.17, 0.16, 2), HW + 0.12, HW - 0.08, RUBBER, RUBBER, 0.04), float(sd)))
	p.add(await csg([pad], cuts, "soleira"))
	return p

## copo de engate rápido da bandoleira (dos dois lados), em (x, y)
func qd_cup(x: float, y: float, w: float) -> Part:
	var prof := _pv([Vector2(w - 0.3, 0), Vector2(w - 0.3, 0.6), Vector2(w + 0.04, 0.6), Vector2(w + 0.1, 0.54), Vector2(w + 0.1, 0.36), Vector2(w + 0.02, 0.3),
		Vector2(w + 0.02, 0)])
	var T := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(x, y, 0))
	var p := Part.new()
	for sd in [1.0, -1.0]:
		var c := lathe(prof, 16, STEEL, [false, false, true, false, false, false], false, [STEEL, STEEL, STEEL, STEEL, DARK, DARK]).xf(T)
		p.add(c.xf(mirror_s()) if sd < 0.0 else c)
	return p

# ---------------- guarda-mão, ponte, bipé, cano e boca ----------------
## guarda-mão em U embaixo do cano: três furos de cada lado (o cano aparece), três frisos embaixo e as placas pretas
## pontilhadas dos dois lados onde a mão segura
func fore_end() -> Part:
	var body := prism(rr4(-FW, FY0, FW, FY1, 1.0, 0.45, 4), FX0, FX1, 0.25, RECV, 3, FRONT)
	var cuts := [prism(rr4(-FW + 0.45, -2.3, FW - 0.45, FY1 + 2.0, 1.0, 0.1, 3), FX0 - 1.0, FX1 + 1.0, 0.0, RECV, 1, FRONT)]
	for xx in [48.6, 52.6, 56.6]:
		cuts.append(pin(float(xx), -0.95, 0.55, -FW - 1.0, FW + 1.0, RECV, 16))
	for ss in [-0.8, 0.0, 0.8]:
		cuts.append(capsule3(Vector3(58.6, FY0 + 0.02, float(ss)), Vector3(68.6, FY0 + 0.02, float(ss)), 0.15, RECV, 4))
	var p := await csg([body], cuts, "guarda-mão")
	for sd in [1.0, -1.0]:
		p.add(_side(prism(rrect(58.4, -3.0, 68.8, -0.35, 0.6, 3), FW - 0.1, FW + 0.08, 0.06, STIPP, 2), float(sd)))
	p.add(qd_cup(46.4, -2.3, FW))
	return p

## ponte de alumínio preto em cima do cano (sai da caixa e vai até o anel da frente) e o anel preso no cano com a
## coluna até a ponte e o parafuso de aperto embaixo
func bridge() -> Part:
	var p := prism(rr4(-BRW, BRY0, BRW, DECK + 0.05, 0.5, 0.2, 3), HX1 - 0.5, BRX1, 0.15, BLK, 2, FRONT)
	p.add(lathe(_pv([Vector2(70.0, 1.72), Vector2(70.0, 2.25), Vector2(70.2, 2.45), Vector2(73.8, 2.45), Vector2(74.0, 2.25), Vector2(74.0, 1.72)]), 24, BLK,
		[false, true, false, true, false, false], true))
	p.add(prism(rrect(70.4, 2.0, 73.6, BRY0 + 0.3, 0.3, 2), -1.1, 1.1, 0.15, BLK, 2))
	p.add(prism(rrect(70.4, -2.95, 73.6, -2.0, 0.25, 2), -1.2, 1.2, 0.1, BLK, 2))
	p.add(screw(Vector3(72.0, -2.5, 1.2), Vector3(72.0, -2.5, 1.5), 0.32, STEEL, 6))
	p.add(pin(72.0, -2.5, 0.2, -1.4, 1.2, STEEL, 10))
	return p

## bipé de tubo dobrado para trás dos lados da ponte: abraçadeira, pivô, tubo, anel serrilhado, extensão e o pé de
## borracha
func bipod() -> Part:
	var p := prism(rrect(66.4, BRY0 - 0.35, 69.8, DECK - 0.15, 0.35, 2), -2.05, 2.05, 0.15, BLK, 2)
	for sd in [1.0, -1.0]:
		var q := Part.new()
		q.add(pin(68.2, 4.3, 0.55, 1.95, 2.95, STEEL, 14))
		q.add(capsule3(Vector3(68.2, 4.3, 2.45), Vector3(50.6, 4.3, 2.45), 0.42, BLK, 4))
		q.add(prism(gear(2.45, 4.3, 0.52, 10, 0.06), 50.2, 51.0, 0.0, BLK, 1, FRONT))
		q.add(capsule3(Vector3(51.0, 4.3, 2.45), Vector3(47.8, 4.3, 2.45), 0.3, STEEL, 4))
		q.add(lathe(_pv([Vector2(46.6, 0), Vector2(46.6, 0.3), Vector2(46.9, 0.55), Vector2(47.6, 0.55), Vector2(48.0, 0.35), Vector2(48.0, 0)]), 14, RUBBER,
			[false, true, false, true, false]).xf(Transform3D(Basis(), Vector3(0, 4.3, 2.45))))
		p.add(_side(q, float(sd)))
	return p

## cano de aço: grosso dentro da caixa, degrau na frente da caixa e afinando até o freio
func barrel() -> Part:
	return lathe(_pv([Vector2(BFX, 0), Vector2(BFX, 1.9), Vector2(BFX + 0.1, 2.0), Vector2(HX1 - 0.4, 2.0), Vector2(HX1, 1.78), Vector2(70.0, 1.75),
		Vector2(107.8, 1.55), Vector2(BX1, 1.55), Vector2(BX1, 0)]), 24, BARREL, [false, true, false, false, true, false, false, false])

## freio de boca redondo: três janelas grandes atravessando de lado a lado, respiros em cima, câmara por dentro, coroa
## funda na frente e a porca sextavada atrás
func muzzle() -> Part:
	var body := lathe(_pv([Vector2(MZ0, 0), Vector2(MZ0, 2.2), Vector2(MZ0 + 0.15, 2.35), Vector2(MZ1 - 0.4, 2.35), Vector2(MZ1, 2.0), Vector2(MZ1, 0)]), 28, BLK,
		[false, true, false, true, false])
	var cuts := [lathe(_pv([Vector2(MZ0 - 1.0, 0), Vector2(MZ0 - 1.0, 0.82), Vector2(MZ1 + 1.0, 0.82), Vector2(MZ1 + 1.0, 0)]), 16, DARK)]
	cuts.append(lathe(_pv([Vector2(110.6, 0), Vector2(110.6, 1.7), Vector2(120.6, 1.7), Vector2(120.6, 0)]), 20, DARK))
	for xa in [112.2, 115.4, 118.6]:
		cuts.append(pin(float(xa), 0.0, 0.95, -3.0, 3.0, DARK, 18))
	for xh in [110.8, 113.8, 117.0, 120.0]:
		for ss in [-0.8, 0.8]:
			cuts.append(vcyl(float(xh), float(ss), 0.0, 3.0, 0.24, DARK, 10))
	cuts.append(lathe(_pv([Vector2(MZ1 - 0.35, 0.0), Vector2(MZ1 - 0.35, 1.45), Vector2(MZ1 + 0.5, 1.45), Vector2(MZ1 + 0.5, 0.0)]), 20, DARK))
	var p := await csg([body], cuts, "freio")
	p.add(screw(Vector3(107.5, 0, 0), Vector3(MZ0 + 0.05, 0, 0), 2.45, BLK, 6))
	return p

## trilho alto (com os rasgos de alívio na parte de baixo) da caixa até a ponta da ponte
func rail(x0: float, x1: float) -> Part:
	var dy := RT - 3.87
	var base := _pv([Vector2(-0.8, DECK - 0.45), Vector2(0.8, DECK - 0.45), Vector2(0.8, 3.37 + dy), Vector2(1.06, 3.6 + dy), Vector2(-1.06, 3.6 + dy),
		Vector2(-0.8, 3.37 + dy)])
	var cuts := []
	var x := x0 + 1.6
	while x + 2.4 <= x1 - 1.2:
		cuts.append(win_cut(rrect(x, DECK + 0.2, x + 2.4, 3.37 + dy - 0.22, 0.25, 2), 0.8, 0.06, BLK, SIDE, 1))
		x += 3.4
	var p := await csg([prism(base, x0, x1, 0.04, BLK, 1, FRONT)], cuts, "trilho")
	var tooth := _pv([Vector2(-1.06, 3.52 + dy), Vector2(1.06, 3.52 + dy), Vector2(1.08, 3.79 + dy), Vector2(1.0, RT), Vector2(-1.0, RT),
		Vector2(-1.08, 3.79 + dy)])
	x = x0 + 0.26
	while x + 0.477 <= x1 - 0.1:
		p.add(stack(tooth, [[0.0, x + 0.477, false], [0.0, x, false]], BLK, FRONT, -2, -2, [false, false, true, false, true, false]))
		x += 1.0
	return p

# ---------------- miras ----------------
## alça: base presa no trilho com o botão da trava; haste, placa de abertura quadrada de cantos redondos (o centro é a
## linha de mira) e o arco de proteção por cima; rebate para a frente
func rear_sight(folded: bool) -> Part:
	var b0 := RT - 0.05
	var p := prism(_pv([Vector2(22.0, b0), Vector2(25.4, b0), Vector2(25.4, b0 + 0.45), Vector2(25.05, b0 + 0.8), Vector2(22.35, b0 + 0.8), Vector2(22.0, b0 + 0.45)]),
		-1.3, 1.3, 0.1, BLK, 1)
	p.add(pin(24.7, b0 + 0.36, 0.34, -1.7, -1.3, STEEL))
	var pv := Vector2(RSX + 0.3, b0 + 0.62)
	var tw := Part.new()
	tw.add(prism(_pv([Vector2(-0.45, b0 + 0.45), Vector2(0.45, b0 + 0.45), Vector2(0.17, SIGHT_Y - 0.6), Vector2(-0.17, SIGHT_Y - 0.6)]), RSX - 0.15, RSX + 0.15,
		0.03, BLK, 1, FRONT))
	var outer := rrect(-0.66, SIGHT_Y - 0.66, 0.66, SIGHT_Y + 0.66, 0.24, 3)
	var inner := rrect(-0.38, SIGHT_Y - 0.38, 0.38, SIGHT_Y + 0.38, 0.12, 3)
	tw.add(await csg([prism(outer, RSX - 0.14, RSX + 0.14, 0.03, BLK, 1, FRONT)], [prism(inner, RSX - 1.0, RSX + 1.0, 0.0, DARK, 1, FRONT)], "abertura"))
	# arco: U de cabeça para baixo em volta da placa
	var arch := PackedVector2Array()
	var ro := 1.2
	var ri := 1.02
	var yc := SIGHT_Y - 0.05
	arch.append(Vector2(ro, b0 + 0.45))
	for k in 13:
		var a := PI * float(k) / 12.0
		arch.append(Vector2(cos(a) * ro, yc + sin(a) * ro))
	arch.append(Vector2(-ro, b0 + 0.45))
	arch.append(Vector2(-ri, b0 + 0.45))
	for k in 13:
		var a := PI - PI * float(k) / 12.0
		arch.append(Vector2(cos(a) * ri, yc + sin(a) * ri))
	arch.append(Vector2(ri, b0 + 0.45))
	tw.add(prism(arch, RSX - 0.17, RSX + 0.17, 0.03, BLK, 1, FRONT))
	tw.add(pin(pv.x, pv.y, 0.22, -1.42, 1.42, STEEL))
	if folded:
		tw.xf(about_s(pv, -PI * 0.5))
	p.add(tw)
	return p

## massa: base no trilho da frente; lâmina, o poste fino com o ponto âmbar atrás da ponta e o anel de proteção em volta
## (a ponta do poste fica no meio do anel); rebate para trás
func front_sight(folded: bool) -> Part:
	var b0 := RT - 0.05
	var p := prism(_pv([Vector2(70.9, b0), Vector2(73.9, b0), Vector2(73.9, b0 + 0.5), Vector2(73.55, b0 + 0.85), Vector2(71.25, b0 + 0.85),
		Vector2(70.9, b0 + 0.5)]), -1.3, 1.3, 0.1, BLK, 1)
	p.add(pin(71.6, b0 + 0.38, 0.32, -1.7, -1.3, STEEL))
	var pv := Vector2(FSX - 0.35, b0 + 0.68)
	var tw := Part.new()
	tw.add(prism(_pv([Vector2(-0.5, b0 + 0.5), Vector2(0.5, b0 + 0.5), Vector2(0.3, SIGHT_Y - 0.86), Vector2(-0.3, SIGHT_Y - 0.86)]), FSX - 0.25, FSX + 0.25,
		0.03, BLK, 1, FRONT))
	tw.add(prism(_pv([Vector2(-0.17, SIGHT_Y - 0.95), Vector2(0.17, SIGHT_Y - 0.95), Vector2(0.08, SIGHT_Y + 0.02), Vector2(-0.08, SIGHT_Y + 0.02)]),
		FSX - 0.09, FSX + 0.09, 0.0, BLK, 1, FRONT))
	tw.add(lathe(_pv([Vector2(FSX - 0.36, 0.72), Vector2(FSX - 0.36, 0.9), Vector2(FSX + 0.36, 0.9), Vector2(FSX + 0.36, 0.72)]), 24, BLK,
		[true, true, true, true], true).xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	if not folded:
		# deitada, o ponto ficaria virado para cima, aparecendo na janela da holográfica
		tw.add(lathe(_pv([Vector2(FSX - 0.16, 0), Vector2(FSX - 0.16, 0.075), Vector2(FSX - 0.1, 0.075), Vector2(FSX - 0.1, 0)]), 12, GLOW).xf(
			Transform3D(Basis(), Vector3(0, SIGHT_Y - 0.14, 0))))
	tw.add(pin(pv.x, pv.y, 0.22, -1.0, 1.0, STEEL))
	if folded:
		tw.xf(about_s(pv, PI * 0.5))
	p.add(tw)
	return p

# ---------------- pente ----------------
## cartucho .50 deitado no pente (estojo de latão, bala de cobre na frente): no espaço do pente
func round_lying(v: float, s: float, seg := 12) -> Part:
	var prof := _pv([Vector2(-6.9, 0), Vector2(-6.9, 0.98), Vector2(-6.82, 1.02), Vector2(-6.58, 1.02), Vector2(-6.5, 0.86), Vector2(-6.3, 0.86), Vector2(-6.2, 1.0),
		Vector2(0.6, 0.955), Vector2(1.45, 0.73), Vector2(3.0, 0.72), Vector2(3.0, 0.66), Vector2(4.3, 0.655), Vector2(6.1, 0.38), Vector2(6.75, 0.14), Vector2(6.9, 0)])
	var mats := [BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, COPPER, COPPER, COPPER, COPPER, COPPER]
	return lathe(prof, seg, BRASS, [false, true, false, false, false, false, false, true, false, false, false, false, false, false], false, mats).xf(
		Transform3D(Basis(), Vector3(0, v, s)))

## eixo do cartucho n do pente (v, s): o de cima no meio, os outros em duas fileiras desencontradas
static func slot_at(n: int) -> Vector2:
	if n == 1:
		return Vector2(MV1, 0.0)
	return Vector2(MV2 - float(n - 2) * MPITCH, MSX * (1.0 if n % 2 == 0 else -1.0))

## pente de aço (no espaço da arma): corpo oco, lábios em cima, ressalto da frente (onde o retém engata), uma janela
## comprida de conferência e dois frisos em pé de cada lado, base oliva com a aba de puxar, cinco cartuchos e o
## transportador
func magazine() -> Part:
	var adds := [prism(rrect(-MD, -MW, MD, MW, 0.35, 3), 0.0, MBOT, 0.1, MAGS, 2, TOP)]
	var subs := []
	subs.append(stack(rrect(-MD + 0.2, -MW + 0.2, MD - 0.2, MW - 0.2, 0.25, 3), [[0.0, 0.6, false], [0.0, MBOT + 0.3, false]], MAGS, TOP))
	adds.append(prism(rrect(MD - 0.1, -0.6, MD + 0.35, 0.6, 0.1, 2), -1.7, -2.5, 0.04, MAGS, 1, TOP))
	for sd in [1.0, -1.0]:
		adds.append(_side(prism(rrect(-MD + 0.6, 0.55, 3.2, MW - 0.05, 0.12, 2), 0.0, -0.5, 0.05, MAGS, 1, TOP), float(sd)))
		for ur in [1.4, 4.2]:
			adds.append(_side(prism(rrect(float(ur) - 0.26, -10.8, float(ur) + 0.26, -2.4, 0.24, 3), MW - 0.05, MW + 0.14, 0.06, MAGS, 1), float(sd)))
		subs.append(_side(prism(rrect(-5.6, -9.7, -4.95, -2.7, 0.3, 3), MW - 0.5, MW + 0.5, 0.0, MAGS), float(sd)))
	var p: Part = await csg(adds, subs, "pente")
	p.add(prism(rrect(-MD - 0.25, -MW - 0.2, MD + 0.3, MW + 0.2, 0.55, 3), MBOT + 0.25, MBOT - 1.05, 0.28, RECV, 2, TOP))
	p.add(prism(rrect(-MD - 1.1, -0.85, -MD + 0.4, 0.85, 0.35, 3), MBOT - 0.3, MBOT - 0.95, 0.15, RECV, 2, TOP))
	for n in range(1, 6):
		var q := slot_at(n)
		p.add(flag(round_lying(q.x, q.y, 12 if n == 1 else 8), SLOT * n))
	var vb := MV2 - 3.0 * MPITCH - 1.02 - 0.05
	p.add(flag(prism(rrect(-MD + 0.27, -MW + 0.27, MD - 0.27, MW - 0.27, 0.2, 3), vb, vb - 0.6, 0.1, FOLL, 1, TOP), SLOT * 15))
	return flag(p.xf(mag_xf()), MAGF)


func _run() -> void:
	await process_frame
	ox = X0
	oy = 0.0
	var t0 := Time.get_ticks_msec()
	var common := Part.new()
	var parts := [["caixa", await housing()], ["ferrolho", await bolt()], ["alavanca", handle()], ["comandos", await controls()], ["punho", grip()],
		["bochecha", cheek()], ["soleira", await butt_pad()], ["copo", qd_cup(0.95, -4.3, HW)], ["guarda-mão", await fore_end()], ["ponte", bridge()],
		["bipé", bipod()], ["cano", barrel()], ["freio", await muzzle()], ["trilho", await rail(21.0, BRX1)]]
	for e in parts:
		var pp: Part = e[1]
		print("    %s: %d" % [e[0], pp.t.size() / 3])
		common.add(pp)
	var mag: Part = await magazine()
	print("    pente: %d" % (mag.t.size() / 3))
	common.add(mag)
	print("peças prontas em ", Time.get_ticks_msec() - t0, " ms")
	var up := Part.new()
	up.add(common)
	up.add(await rear_sight(false))
	up.add(front_sight(false))
	var fo := Part.new()
	fo.add(common)
	fo.add(await rear_sight(true))
	fo.add(front_sight(true))
	var mat := material()
	if OS.get_cmdline_user_args().has("--sem-miras"):
		# lendária com mira especial (scripts/gun_skin.gd): a mesma arma sem a alça e a massa, em <OUT>_s.res;
		# antes confere se o gerador ainda faz o mesmo modelo que está salvo
		var ref_sm: ArrayMesh = load(OUT)
		var up_sm: ArrayMesh = await finish(up, mat, 20.0, 0.35)
		var sm_sm: ArrayMesh = await finish(common, mat, 20.0, 0.35)
		print("SEM MIRAS ", OUT, " vértices ", up_sm.surface_get_array_len(0), " / salvo ", ref_sm.surface_get_array_len(0),
			" aabb igual ", up_sm.get_aabb().is_equal_approx(ref_sm.get_aabb()), " -> sem miras ", sm_sm.surface_get_array_len(0))
		ResourceSaver.save(sm_sm, OUT.replace(".res", "_s.res"), ResourceSaver.FLAG_COMPRESS)
		quit()
		return
	var m1: ArrayMesh = await finish(up, mat, 20.0, 0.35)
	var m2: ArrayMesh = await finish(fo, mat, 20.0, 0.35)
	ResourceSaver.save(m1, OUT, ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(m2, OUT_F, ResourceSaver.FLAG_COMPRESS)
	# o pente sozinho: origem no meio da boca dele (mesmos eixos da arma)
	ox = MTOP.x
	oy = MTOP.y
	var m3: ArrayMesh = await finish(mag, mat, 20.0, 0.35)
	ResourceSaver.save(m3, OUT_P, ResourceSaver.FLAG_COMPRESS)
	ox = X0
	oy = 0.0
	print("KSVK pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	var gy := -8.0
	var gc := func(y: float) -> float:
		return (_gf(y) + _gb(y)) * 0.5
	print("  G=[%.2f, %.1f] GA=[%.2f, -4.7, %.2f, -12.0] SR=[%.2f, %.2f] SF=[%.2f, %.2f] M=[%.2f, 0.0] R=[%.2f, %.2f]" % [
		float(gc.call(gy)) - X0, gy, float(gc.call(-4.7)) - X0, float(gc.call(-12.0)) - X0, RSX - X0, SIGHT_Y, FSX - X0, SIGHT_Y, MZ1 - X0, 34.0 - X0, RT])
	print("  HG=[%.2f, %.2f, %.2f, 2.45] F=[%.2f, %.2f] GI=[%.2f, -5.7, -0.8] GT=[%.2f, -4.9, -2.35]" % [
		FX0 + 0.5 - X0, FX1 - 0.4 - X0, (FY0 + FY1) * 0.5, 63.0 - X0, FY0, 38.62 - X0, _xf(-4.9) - X0])
	print("  MG=[%.2f, %.2f] MK=%.1f MR=[%.2f, %.2f] CH=[%.2f, %.2f, %.2f] BH=[%.2f, %.2f] BA=%.1f EJ=[%.2f, 0.3, %.2f] BO=%.1f" % [
		MTOP.x - X0, MTOP.y, MRAKE, MD, WELL_V, KX - X0, KY, KS, HY, HS, LIFT, 15.0 - X0, HW + 0.1, BO])
	# pontas do pente (para ele quicar e deitar no chão): no espaço do modelo do pente, cm
	var rot := Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(MRAKE)), Vector3.ZERO)
	var mb := []
	for c in [Vector3(MD + 0.3, MBOT - 1.05, MW + 0.2), Vector3(MD + 0.3, MBOT - 1.05, -MW - 0.2), Vector3(-MD - 1.1, MBOT - 0.95, 0.85),
		Vector3(-MD - 1.1, MBOT - 0.95, -0.85), Vector3(MD, 0.0, MW), Vector3(MD, 0.0, -MW), Vector3(MD + 0.35, -1.7, 0.6),
		Vector3(MD + 0.35, -1.7, -0.6), Vector3(6.9, MV1, 0.0)]:
		var q: Vector3 = rot * (c as Vector3)
		mb.append("[%.2f, %.2f, %.2f]" % [q.z, q.y, -q.x])
	print("  MB=[", ", ".join(mb), "] ML=[0, %.2f]" % (MW + 0.2))
	quit()
