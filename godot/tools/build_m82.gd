## Monta a M82 do Deadzone: fuzil antimaterial semiautomático fictício de calibre .50 (desenho próprio, não copia arma
## real nem de jogo), feito só com código, peça por peça: caixa de cima larga em cerâmica coiote com o painel fresado
## dos dois lados, a janela de ejeção na direita (o portador do ferrolho escuro com a cabeça polida aparece nela) e o
## rasgo comprido da manivela na esquerda com a pá retangular de três sulcos (não volta com o tiro); caixa de baixo com
## o poço do pente saliente, o guarda-mato em L que encosta no punho, o botão do retém na direita e o seletor na
## esquerda; trilho corrido do fim da coronha até a frente do guarda-mão; guarda-mão em tubo com a treliça de janelas
## triangulares dos dois lados (o cano grosso aparece por elas), três sulcos embaixo para a mão e o anel de trás com os
## parafusos; tampa da frente com a dobradiça do bipé; bipé dobrado para a frente embaixo do cano (pernas de alumínio
## com os rasgos, extensão de aço e pé de borracha em garra); cano canelado; freio de boca em caixa com três janelas
## inclinadas de cada lado, dois respiros em cima e a porca sextavada; coronha de treliça (três janelas triangulares),
## apoio de bochecha áspero com a roda de regulagem, soleira de borracha vazada, monopé curto embaixo e os copos da
## bandoleira; punho de polímero preto pontilhado; pente de cinco tiros de aço com os frisos, os furos de conferência e
## a base coiote; alça de losango com as orelhas e massa de poste com o ponto âmbar entre duas asas (as duas deitam
## quando há luneta).
##   godot --headless --path . -s res://tools/build_m82.gd [-- --no-ao]
## Saída: assets/weapons/m82dz.res (miras em pé), m82dz_f.res (miras deitadas), m82dz_pente.res (o pente sozinho, para
## a troca de pente: origem no meio da boca do pente, mesmos eixos da arma) e estojo50dz.res (o estojo vazio que sai
## pela janela; eixo no cano, boca para a frente).
## Desenho em cm: x para a frente (0 = traseira da caixa), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem no eixo do cano em x = X0 (frente da caixa).
## O ferrolho leva COLOR.a = 0 (anda com "ferrolho"), a manivela 1/3 ("manivela") e o pente 2/3 (some com "pente");
## os cartuchos de dentro do pente e o transportador levam a posição na pilha em UV2.x (assets/weapons/m82dz.gdshader).
extends "res://tools/dz_kit.gd"

const X0 := 36.0
const RT := 3.95                    # topo dos dentes do trilho
const SIGHT_Y := 6.55               # linha de mira (centro do losango da alça e ponta do poste da massa): 2,6 acima do
                                    # trilho, a alça perto do olho (mirando, o trilho fica fora da tela)
const OUT := "res://assets/weapons/m82dz.res"
const OUT_F := "res://assets/weapons/m82dz_f.res"
const OUT_P := "res://assets/weapons/m82dz_pente.res"
const OUT_C := "res://assets/weapons/estojo50dz.res"
const SHADER_M := "res://assets/weapons/m82dz.gdshader"

const RECV := 0       # cerâmica coiote (caixas, guarda-mão, coronha, base do pente)
const BRASS := 10     # latão dos estojos
const COPPER := 11    # cobre das balas
const BARREL := 12    # aço nitretado do cano
const FOLL := 14      # transportador do pente
const MAGR := 15      # polímero áspero (apoio de bochecha)

const RW := 2.45                    # meia largura da caixa de cima
const UY0 := -1.7                   # fundo da caixa de cima (emenda com a de baixo)
const UY1 := 3.0                    # topo da caixa de cima e do guarda-mão (base do trilho)
const UX1 := 36.0                   # frente da caixa
const LW := 2.3                     # meia largura da caixa de baixo
const LB := -4.7                    # fundo da caixa de baixo atrás do poço
const MWB := -6.4                   # fundo do poço do pente
const CHX := 31.5                   # manivela (pá) em repouso
const CHY := 0.8
const BO := 12.0                    # curso do ferrolho e da manivela

# guarda-mão
const SX0 := 36.0
const SX1 := 61.9
const SHW := 2.5
const SY0 := -2.85
const SYT := 0.5                    # quanto o fundo do guarda-mão sobe até a frente
# cano e boca
const BX1 := 85.2                   # fim do cano (dentro do freio)
const MZ0 := 83.6                   # porca do freio
const MZ1 := 96.0                   # frente do freio
const RSX := 2.8                    # alça (placa do losango)
const FSX := 61.4                   # massa (poste)

# pente: desenhado no espaço dele (u para a frente, v para cima ao longo do pente, s para a direita), com a boca em v = 0
const MTOP := Vector2(25.2, -1.7)   # meio da boca do pente (no desenho da arma)
const MRAKE := 2.0                  # o pente inclina para a frente embaixo (graus)
const MD := 7.3                     # meia profundidade (frente-trás)
const MW := 1.86                    # meia largura
const MBOT := -11.8                 # fundo do corpo (a base vem embaixo)
const MPITCH := 1.62                # entre um cartucho e o próximo na pilha (o shader usa o mesmo)
const MV1 := -1.2                   # eixo do cartucho de cima (no meio)
const MV2 := -3.15                  # eixo do 2º (daí para baixo, duas fileiras desencontradas)
const MSX := 0.62                   # lado (s) dos eixos das duas fileiras
const WELL_V := -4.7                # fundo do poço no espaço do pente (o pente entra até aqui)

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

## troca o material dos triângulos: f(centro, normal, código) -> código
static func paint(p: Part, f: Callable) -> Part:
	for i in p.m.size():
		var a := p.v[p.t[i * 3]]
		var b := p.v[p.t[i * 3 + 1]]
		var c := p.v[p.t[i * 3 + 2]]
		p.m[i] = int(f.call((a + b + c) / 3.0, (b - a).cross(c - a), p.m[i]))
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

## parte do contorno do lado de "inside" da reta a-b
static func _clip(poly: PackedVector2Array, a: Vector2, b: Vector2, inside: Vector2) -> PackedVector2Array:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	if (inside - a).dot(n) < 0.0:
		n = -n
	var L := 300.0
	var hp := _pv([a - d * L, b + d * L, b + d * L + n * L, a - d * L + n * L])
	var r := Geometry2D.intersect_polygons(poly, hp)
	return r[0] if r.size() > 0 else PackedVector2Array()

static func _shrink(poly: PackedVector2Array, d: float) -> PackedVector2Array:
	var r := Geometry2D.offset_polygon(poly, -d, Geometry2D.JOIN_MITER)
	return r[0] if r.size() > 0 else PackedVector2Array()

# ---------------- caixas, ferrolho e manivela ----------------
## caixa de cima: painel fresado raso dos dois lados com dois frisos atrás, janela de ejeção na direita e o rasgo da
## manivela na esquerda
func upper() -> Part:
	var body := prism(_pv([Vector2(0.0, UY0), Vector2(UX1, UY0), Vector2(UX1, UY1), Vector2(0.7, UY1), Vector2(0.0, UY1 - 0.7)]), -RW, RW, 0.18, RECV, 2)
	var cuts := []
	for sd in [1.0, -1.0]:
		cuts.append(_side(recess(rrect(2.6, -1.15, 34.2, 2.35, 0.55, 3), RW, RW - 0.14, RECV, RECV, 0.06), float(sd)))
		for yy in [1.55, 0.25]:
			cuts.append(_side(recess(rrect(3.4, float(yy) - 0.11, 12.4, float(yy) + 0.11, 0.1, 1), RW - 0.14, RW - 0.24, DARK, RECV, 0.03), float(sd)))
	cuts.append(recess(rrect(13.8, -0.95, 24.6, 1.95, 0.35, 3), RW, 0.2, DARK, RECV, 0.07))
	cuts.append(recess(rrect(15.2, CHY - 0.42, 33.2, CHY + 0.42, 0.4, 3), RW, RW - 1.0, DARK, RECV, 0.05).xf(mirror_s()))
	return await csg([body], cuts, "caixa de cima")

## caixa de baixo: corpo com o poço do pente saliente, rebaixos dos lados (em cima do gatilho e no poço com três
## frisos), fenda do gatilho e o lábio do poço
func lower() -> Part:
	var outline := fillet(_pv([Vector2(0.9, UY0 + 0.02), Vector2(35.4, UY0 + 0.02), Vector2(35.4, -3.4), Vector2(34.5, MWB), Vector2(16.8, MWB),
		Vector2(16.8, LB), Vector2(1.6, LB), Vector2(0.9, LB + 0.7)]), 0.35, 2)
	var body := prism(outline, -LW, LW, 0.16, RECV, 2)
	var cuts := []
	cuts.append(stack(rrect(-MD - 0.06, -MW - 0.08, MD + 0.06, MW + 0.08, 0.38, 3), [[0.0, 0.6, false], [0.0, WELL_V - 0.8, false]], DARK, TOP)
		.xf(mag_xf()))
	cuts.append(prism(rrect(9.6, -0.35, 11.0, 0.35, 0.15, 2), LB - 0.5, LB + 1.0, 0.0, DARK, 1, TOP))
	for sd in [1.0, -1.0]:
		cuts.append(_side(recess(rrect(2.4, -4.25, 15.6, -2.15, 0.4, 3), LW, LW - 0.12, RECV, RECV, 0.05), float(sd)))
		cuts.append(_side(recess(rrect(18.4, MWB + 0.55, 33.4, -2.3, 0.5, 3), LW, LW - 0.12, RECV, RECV, 0.05), float(sd)))
		for yy in [-3.2, -4.3, -5.4]:
			cuts.append(_side(recess(rrect(19.4, float(yy) - 0.1, 32.4, float(yy) + 0.1, 0.09, 1), LW - 0.12, LW - 0.21, DARK, RECV, 0.03), float(sd)))
	var p := await csg([body], cuts, "caixa de baixo")
	# lábio em volta da boca do poço
	var lip := prism(rrect(16.6, MWB - 0.05, 34.7, MWB + 0.55, 0.25, 2), -LW - 0.12, LW + 0.12, 0.12, RECV, 2)
	var hole := stack(rrect(-MD - 0.06, -MW - 0.08, MD + 0.06, MW + 0.08, 0.38, 3), [[0.0, 0.6, false], [0.0, WELL_V - 0.8, false]], DARK, TOP).xf(mag_xf())
	p.add(await csg([lip], [hole], "lábio do poço"))
	return p

## portador do ferrolho na janela (aço escuro com dois sulcos), a cabeça polida na frente e o extrator (anda com o tiro)
func bolt() -> Part:
	var b := prism(rrect(12.2, -0.75, 24.2, 1.75, 0.3, 2), 0.3, RW - 0.32, 0.08, STEEL, 1)
	var cut := [capsule(13.0, 21.4, 0.14, 1.1, RW - 0.32, DARK, 4), capsule(13.0, 21.4, 0.14, 0.0, RW - 0.32, DARK, 4)]
	var p := await csg([b], cut, "ferrolho")
	p.add(prism(rrect(22.0, -0.5, 24.55, 1.5, 0.22, 2), 0.3, RW - 0.27, 0.05, BRIGHT, 1))
	p.add(prism(rrect(22.9, 1.0, 24.4, 1.38, 0.06, 1), RW - 0.3, RW - 0.19, 0.02, STEEL, 1))
	return flag(p, MOV)

## manivela na esquerda, na frente do rasgo: haste e a pá retangular de alumínio preto com três sulcos (só anda quando
## a mão puxa)
func handle() -> Part:
	var p := prism(rrect(CHX - 0.6, CHY - 0.34, CHX + 0.6, CHY + 0.34, 0.15, 2), -RW + 0.95, -RW - 0.95, 0.05, STEEL, 1)
	var paddle := prism(fillet(_pv([Vector2(CHX - 1.2, CHY - 0.95), Vector2(CHX + 1.0, CHY - 0.95), Vector2(CHX + 1.2, CHY + 1.0), Vector2(CHX - 1.0, CHY + 1.0)]),
		0.35, 3), -RW - 0.85, -RW - 1.7, 0.12, BLK, 2)
	var grooves := []
	for k in 3:
		grooves.append(capsule(CHX - 1.5, CHX + 1.5, 0.1, CHY - 0.5 + 0.5 * float(k), -RW - 1.72, BLK, 3))
	p.add(await csg([paddle], grooves, "pá da manivela"))
	return flag(p, HNDL)

## guarda-mato em L (perna da frente no poço e a barra que encosta no punho), gatilho reto, botão do retém na direita,
## seletor de alavanca na esquerda, os pinos e a placa entre a caixa e a coronha
func controls() -> Part:
	var p := Part.new()
	var leg := prism(rrect(15.95, -8.9, 17.0, LB + 0.1, 0.35, 2), -0.75, 0.75, 0.14, RECV, 2)
	var bar := prism(fillet(_pv([Vector2(5.8, -9.5), Vector2(17.0, -9.5), Vector2(17.0, -8.45), Vector2(6.25, -8.45)]), 0.35, 2), -0.75, 0.75, 0.14, RECV, 2)
	p.add(await csg([leg, bar], [], "guarda-mato"))
	p.add(prism(_pv([Vector2(10.0, LB + 0.2), Vector2(10.6, LB + 0.2), Vector2(10.5, -5.6), Vector2(10.35, -6.5), Vector2(10.0, -7.05), Vector2(9.82, -6.9),
		Vector2(10.08, -6.15), Vector2(10.12, -5.4)]), -0.25, 0.25, 0.05, STEEL, 1))
	# retém do pente: botão redondo na direita, atrás do poço
	p.add(pin(15.9, -3.3, 0.52, LW - 0.1, LW + 0.26, BLK, 18))
	p.add(pin(15.9, -3.3, 0.66, LW - 0.1, LW + 0.08, STEEL, 18))
	# seletor: disco e a alavanca para trás (esquerda, no polegar)
	p.add(pin(5.3, -3.2, 0.55, -LW - 0.22, -LW + 0.1, BLK, 18))
	p.add(prism(fillet(_pv([Vector2(5.3, -2.8), Vector2(2.4, -2.95), Vector2(2.1, -3.3), Vector2(2.45, -3.6), Vector2(5.3, -3.6)]), 0.15, 2),
		-LW - 0.38, -LW - 0.2, 0.04, BLK, 1))
	for pp in [[2.3, -3.4, 0.3], [34.4, -2.6, 0.3], [8.6, -3.7, 0.18], [12.0, -3.7, 0.18]]:
		p.add(pin(float(pp[0]), float(pp[1]), float(pp[2]), -LW - 0.07, LW + 0.07, STEEL, 12))
	p.add(prism(fillet(_pv([Vector2(0.35, UY1 - 0.15), Vector2(-0.3, UY1 - 0.15), Vector2(-0.3, LB + 0.15), Vector2(0.35, LB + 0.15)]), 0.15, 2),
		-RW + 0.1, RW - 0.1, 0.08, BLK, 1))
	return p

# ---------------- punho ----------------
const GXF := 8.0                    # frente do punho na altura LB
const GY0 := -4.4                   # topo do punho (dentro da caixa de baixo)
const GY1 := -13.4                  # fundo
const GTAN := 0.32                  # inclinação do punho (18 graus)
static func _xf(y: float) -> float:
	return GXF + (y - LB) * GTAN

static func _gf(y: float) -> float:
	var x := _xf(y) + 0.1 * exp(-pow((y + 9.4) / 2.4, 2.0))
	for yb in [-8.4, -10.5]:
		x += 0.18 * exp(-pow((y - float(yb)) / 0.45, 2.0))
	return x + smoothstep(-12.7, -13.3, y) * 0.22

static func _gb(y: float) -> float:
	var x := _xf(y) - 4.35
	x -= 0.9 * smoothstep(LB - 1.6, LB - 0.1, y)
	x -= 0.3 * exp(-pow((y + 8.8) / 2.0, 2.0))
	return x - smoothstep(-12.7, -13.3, y) * 0.22

static func _gw(y: float) -> float:
	return 1.45 + 0.1 * exp(-pow((y + 8.8) / 2.5, 2.0)) + smoothstep(-12.7, -13.3, y) * 0.12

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
		if c.y < -5.8 and c.y > -12.6 and absf(nn.z) > 0.55:
			return STIPP
		return POLY
	return ring_loft(secs, ys, gm, POLY)

# ---------------- coronha ----------------
const SBX := -24.8                  # traseira da coronha (antes da soleira)
const STY := 2.75                   # topo da coronha
const SBY := -10.0                  # fundo da coronha atrás
const SW := 1.6                     # meia largura da coronha

static func stock_outline() -> PackedVector2Array:
	return _pv([Vector2(0.25, STY), Vector2(SBX, STY), Vector2(SBX, SBY), Vector2(-4.4, SBY), Vector2(-0.9, -6.4), Vector2(0.25, -4.5)])

## coronha de treliça em cerâmica coiote: banzo de cima (reto, na linha do cano), banzo de baixo, montante da frente e
## de trás e duas diagonais em V invertido (três janelas triangulares de borda arredondada)
func stock() -> Part:
	var body := prism(fillet(stock_outline(), 0.7, 3), -SW, SW, 0.35, RECV, 3)
	var inner := _shrink(stock_outline(), 1.1)
	var A := Vector2(-13.4, STY - 1.1)
	var FB := Vector2(-5.4, SBY + 1.1)
	var RB := Vector2(SBX + 1.1, SBY + 1.1)
	var wins := [_clip(inner, A, FB, Vector2(-1.5, 0.0)), _clip(_clip(inner, A, FB, Vector2(-13.4, -7.0)), A, RB, Vector2(-13.4, -7.0)),
		_clip(inner, A, RB, Vector2(-22.5, 0.0))]
	var cuts := []
	for w in wins:
		var s := _shrink(w as PackedVector2Array, 0.8)
		if s.size() >= 3:
			cuts.append(win_cut(fillet(s, 0.9, 4), SW, 0.4, RECV))
	return await csg([body], cuts, "coronha")

## apoio de bochecha de polímero áspero em cima do banzo, com a roda de regulagem serrilhada na esquerda
func cheek() -> Part:
	var p := prism(fillet(_pv([Vector2(-3.6, STY - 0.1), Vector2(-20.2, STY - 0.1), Vector2(-20.6, STY + 1.0), Vector2(-19.4, STY + 1.85),
		Vector2(-5.0, STY + 1.85), Vector2(-3.2, STY + 0.9)]), 0.6, 3), -1.45, 1.45, 0.45, MAGR, 3)
	p.add(prism(gear(-5.9, STY - 0.75, 0.72, 10, 0.08), -SW - 0.05, -SW - 0.5, 0.0, BLK, 1))
	p.add(pin(-5.9, STY - 0.75, 0.3, -SW - 0.5, -SW - 0.62, STEEL, 12))
	return p

## espaçador preto e a soleira de borracha (traseira côncava) com três vãos atravessados
func butt_pad() -> Part:
	var p := prism(fillet(_pv([Vector2(SBX + 0.3, STY + 0.05), Vector2(SBX - 0.5, STY + 0.05), Vector2(SBX - 0.5, SBY - 0.05), Vector2(SBX + 0.3, SBY - 0.05)]),
		0.2, 2), -SW - 0.02, SW + 0.02, 0.08, BLK, 1)
	var pad := prism(fillet(_pv([Vector2(SBX - 0.45, STY + 0.25), Vector2(SBX - 2.75, STY + 0.5), Vector2(SBX - 2.45, -3.6), Vector2(SBX - 2.75, SBY - 0.3),
		Vector2(SBX - 0.45, SBY - 0.15)]), 0.6, 3), -SW - 0.15, SW + 0.15, 0.45, RUBBER, 3)
	var cuts := []
	for yy in [0.9, -3.6, -8.1]:
		cuts.append(win_cut(rrect(SBX - 1.95, float(yy) - 0.5, SBX - 1.0, float(yy) + 0.5, 0.45, 2), SW + 0.15, 0.12, RUBBER, SIDE, 1))
	p.add(await csg([pad], cuts, "soleira"))
	for yy in [STY - 1.2, SBY + 1.2]:
		p.add(pin(SBX - 0.1, float(yy), 0.22, -SW - 0.1, SW + 0.1, STEEL, 6))
	return p

## monopé curto embaixo da coronha: braçadeira, tubo, anel serrilhado e o pé de borracha
func monopod() -> Part:
	var p := prism(rrect(-20.7, SBY - 0.6, -17.3, SBY + 0.3, 0.3, 2), -1.25, 1.25, 0.1, BLK, 2)
	p.add(vcyl(-19.0, 0.0, SBY - 2.6, SBY - 0.5, 0.62, BLK, 16))
	p.add(prism(gear(-19.0, 0.0, 0.86, 12, 0.08), SBY - 1.85, SBY - 1.2, 0.0, STEEL, 1, TOP))
	p.add(vcyl(-19.0, 0.0, SBY - 3.05, SBY - 2.55, 1.0, RUBBER, 18))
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

# ---------------- guarda-mão, bipé, cano e boca ----------------
## seção do guarda-mão (s, y) em x: fundo bem arredondado, topo reto embaixo do trilho; afina para a frente (o fundo
## sobe e os lados entram); d engorda
static func sh_sec(d: float, x := SX0) -> PackedVector2Array:
	var t := clampf((x - SX0) / (SX1 - SX0), 0.0, 1.0)
	return off(rr4(-SHW + 0.15 * t, SY0 + SYT * t, SHW - 0.15 * t, UY1, 1.25, 0.45, 4), d)

static func sh_y0(x: float) -> float:
	return SY0 + SYT * clampf((x - SX0) / (SX1 - SX0), 0.0, 1.0)

## guarda-mão em tubo: treliça de seis janelas triangulares dos dois lados e três sulcos embaixo
func shroud() -> Part:
	var body := tube([sh_sec(0.0, SX0), sh_sec(0.0, SX1)], [sh_sec(-0.38, SX0), sh_sec(-0.38, SX1)], [SX0, SX1], RECV, [], RECV)
	var cuts := []
	var yl := -1.25
	var yh := 2.3
	var x0 := 38.8
	var dx := (59.4 - x0) / 7.0
	for k in 6:
		var tri := PackedVector2Array()
		if k % 2 == 0:
			tri = _pv([Vector2(x0 + dx * k, yl), Vector2(x0 + dx * (k + 2), yl), Vector2(x0 + dx * (k + 1), yh)])
		else:
			tri = _pv([Vector2(x0 + dx * k, yh), Vector2(x0 + dx * (k + 1), yl), Vector2(x0 + dx * (k + 2), yh)])
		var w := _shrink(tri, 0.36)
		if w.size() >= 3:
			cuts.append(win_cut(fillet(w, 0.35, 3), SHW, 0.1, RECV))
	for ss in [-0.8, 0.0, 0.8]:
		cuts.append(capsule3(Vector3(40.0, sh_y0(40.0) + 0.02, float(ss)), Vector3(57.6, sh_y0(57.6) + 0.02, float(ss)), 0.15, RECV, 4))
	var p := await csg([body], cuts, "guarda-mão")
	return p

## anel de trás do guarda-mão (preso na caixa) com três parafusos de cada lado, a tampa da frente com o furo do cano e o
## bloco da dobradiça do bipé embaixo
func shroud_ends() -> Part:
	var p := prism(sh_sec(0.14, SX0), SX0 - 0.05, SX0 + 1.6, 0.08, RECV, 1, FRONT)
	for sd in [1.0, -1.0]:
		for yy in [-1.6, 0.2, 2.0]:
			p.add(_side(screw(Vector3(SX0 + 0.8, float(yy), SHW + 0.05), Vector3(SX0 + 0.8, float(yy), SHW + 0.3), 0.26, STEEL, 6), float(sd)))
	var cap := prism(sh_sec(0.1, SX1), SX1 - 0.3, 63.4, 0.15, RECV, 2, FRONT)
	var hole := lathe(_pv([Vector2(SX1 - 1.0, 0), Vector2(SX1 - 1.0, 1.75), Vector2(64.5, 1.75), Vector2(64.5, 0)]), 24, DARK)
	p.add(await csg([cap], [hole], "tampa do guarda-mão"))
	var yb := sh_y0(SX1)
	p.add(prism(rrect(60.4, yb - 1.15, 63.4, yb + 0.4, 0.3, 2), -1.95, 1.95, 0.12, BLK, 2))
	p.add(pin(61.9, yb - 0.5, 0.3, -2.1, 2.1, STEEL, 12))
	p.add(qd_cup(62.5, -0.6, SHW + 0.1))
	return p

## bipé dobrado para a frente embaixo do cano: pernas de alumínio preto com dois rasgos, extensão de aço, botão da
## trava e o pé de borracha em garra
func bipod() -> Part:
	var p := Part.new()
	for sd in [1.0, -1.0]:
		var leg := prism(rrect(61.4, -3.55, 75.5, -2.1, 0.35, 2), 0.82, 1.78, 0.12, BLK, 2)
		var slots := [recess(rrect(63.6, -3.15, 67.8, -2.5, 0.3, 3), 1.78, 1.6, DARK, BLK, 0.04),
			recess(rrect(69.0, -3.15, 73.2, -2.5, 0.3, 3), 1.78, 1.6, DARK, BLK, 0.04)]
		var q: Part = await csg([leg], slots, "perna do bipé")
		q.add(prism(rrect(75.0, -3.32, 80.6, -2.33, 0.3, 2), 0.95, 1.65, 0.08, STEEL, 1))
		q.add(pin(74.4, -2.82, 0.24, 1.7, 1.92, STEEL, 10))
		q.add(prism(fillet(_pv([Vector2(79.6, -2.2), Vector2(81.5, -2.2), Vector2(81.8, -3.5), Vector2(81.1, -4.7), Vector2(80.2, -4.7), Vector2(79.6, -3.5)]),
			0.3, 2), 0.78, 1.82, 0.12, RUBBER, 2))
		p.add(_side(q, float(sd)))
	return p

## cano de aço nitretado: grosso dentro da caixa, canelado na parte de fora (seis caneluras)
func barrel() -> Part:
	var body := lathe(_pv([Vector2(30.0, 0), Vector2(30.0, 1.9), Vector2(37.6, 1.9), Vector2(38.2, 1.7), Vector2(61.6, 1.7), Vector2(62.2, 1.6),
		Vector2(BX1, 1.6), Vector2(BX1, 0)]), 24, BARREL, [false, false, true, false, false, true, false])
	var cuts := []
	for k in 6:
		var a := TAU * (float(k) + 0.5) / 6.0
		var rr := 1.6 + 0.32 - 0.17
		cuts.append(capsule(64.6, 82.4, 0.32, cos(a) * rr, sin(a) * rr, BARREL, 4))
	return await csg([body], cuts, "cano")

## freio de boca em caixa: três janelas inclinadas para trás de cada lado, dois respiros em cima, a coroa da frente e a
## porca sextavada atrás
func muzzle() -> Part:
	var body := prism(rr4(-2.05, -1.85, 2.05, 1.95, 0.8, 0.8, 4), 84.8, MZ1, 0.2, BLK, 2, FRONT)
	var cuts := [lathe(_pv([Vector2(83.0, 0), Vector2(83.0, 0.82), Vector2(MZ1 + 1.0, 0.82), Vector2(MZ1 + 1.0, 0)]), 16, DARK)]
	for xa in [85.9, 88.75, 91.6]:
		var xx := float(xa)
		cuts.append(win_cut(fillet(_pv([Vector2(xx, -1.2), Vector2(xx + 2.0, -1.2), Vector2(xx + 1.45, 1.25), Vector2(xx - 0.55, 1.25)]), 0.35, 2),
			2.05, 0.15, BLK, SIDE, 1))
	for xh in [94.3, 95.2]:
		cuts.append(vcyl(float(xh), 0.0, 0.0, 3.0, 0.27, DARK, 12))
	cuts.append(lathe(_pv([Vector2(MZ1 - 0.25, 0.0), Vector2(MZ1 - 0.25, 1.35), Vector2(MZ1 + 0.5, 1.35), Vector2(MZ1 + 0.5, 0.0)]), 16, DARK))
	var p := await csg([body], cuts, "freio")
	p.add(screw(Vector3(MZ0, 0, 0), Vector3(84.95, 0, 0), 1.95, BLK, 6))
	return p

## trilho corrido em cima das caixas e do guarda-mão
func rail(x0: float, x1: float) -> Part:
	var dy := RT - 3.87
	var base := _pv([Vector2(-0.8, 2.5), Vector2(0.8, 2.5), Vector2(0.8, 3.37 + dy), Vector2(1.06, 3.6 + dy), Vector2(-1.06, 3.6 + dy),
		Vector2(-0.8, 3.37 + dy)])
	var p := prism(base, x0, x1, 0.04, BLK, 1, FRONT)
	var tooth := _pv([Vector2(-1.06, 3.52 + dy), Vector2(1.06, 3.52 + dy), Vector2(1.08, 3.79 + dy), Vector2(1.0, RT), Vector2(-1.0, RT),
		Vector2(-1.08, 3.79 + dy)])
	var x := x0 + 0.26
	while x + 0.477 <= x1 - 0.1:
		p.add(stack(tooth, [[0.0, x + 0.477, false], [0.0, x, false]], BLK, FRONT, -2, -2, [false, false, true, false, true, false]))
		x += 1.0
	return p

# ---------------- miras ----------------
## alça de losango: base presa no trilho com o botão da trava; haste fina, moldura em losango (o centro é a linha de
## mira) e duas orelhas dos lados; rebate para a frente
func rear_sight(folded: bool) -> Part:
	var b0 := RT - 0.05
	var p := prism(_pv([Vector2(1.3, b0), Vector2(4.6, b0), Vector2(4.6, b0 + 0.45), Vector2(4.25, b0 + 0.8), Vector2(1.65, b0 + 0.8), Vector2(1.3, b0 + 0.45)]),
		-1.3, 1.3, 0.1, BLK, 1)
	p.add(pin(3.95, b0 + 0.36, 0.34, -1.7, -1.3, STEEL))
	var pv := Vector2(RSX + 0.3, b0 + 0.62)
	var tw := Part.new()
	tw.add(prism(_pv([Vector2(-0.45, b0 + 0.45), Vector2(0.45, b0 + 0.45), Vector2(0.17, SIGHT_Y - 0.6), Vector2(-0.17, SIGHT_Y - 0.6)]), RSX - 0.15, RSX + 0.15,
		0.03, BLK, 1, FRONT))
	var dout := _pv([Vector2(0.0, SIGHT_Y - 0.68), Vector2(0.68, SIGHT_Y), Vector2(0.0, SIGHT_Y + 0.68), Vector2(-0.68, SIGHT_Y)])
	var din := _pv([Vector2(0.0, SIGHT_Y - 0.38), Vector2(0.38, SIGHT_Y), Vector2(0.0, SIGHT_Y + 0.38), Vector2(-0.38, SIGHT_Y)])
	tw.add(await csg([prism(fillet(dout, 0.1, 2), RSX - 0.14, RSX + 0.14, 0.03, BLK, 1, FRONT)], [prism(din, RSX - 1.0, RSX + 1.0, 0.0, DARK, 1, FRONT)],
		"losango"))
	for sd in [1.0, -1.0]:
		var ear := fillet(_pv([Vector2(RSX - 0.45, b0 + 0.45), Vector2(RSX + 0.55, b0 + 0.45), Vector2(RSX + 0.42, SIGHT_Y - 0.1), Vector2(RSX - 0.28, SIGHT_Y + 0.12)]),
			0.12, 2)
		tw.add(_side(prism(ear, 0.92, 1.14, 0.04, BLK, 1), float(sd)))
	tw.add(pin(pv.x, pv.y, 0.22, -1.42, 1.42, STEEL))
	if folded:
		tw.xf(about_s(pv, -PI * 0.5))
	p.add(tw)
	return p

## massa: base no trilho da frente; lâmina, o poste fino com o ponto âmbar atrás da ponta e as duas asas dos lados;
## rebate para trás
func front_sight(folded: bool) -> Part:
	var b0 := RT - 0.05
	var p := prism(_pv([Vector2(59.9, b0), Vector2(62.9, b0), Vector2(62.9, b0 + 0.5), Vector2(62.55, b0 + 0.85), Vector2(60.25, b0 + 0.85),
		Vector2(59.9, b0 + 0.5)]), -1.3, 1.3, 0.1, BLK, 1)
	p.add(pin(60.6, b0 + 0.38, 0.32, -1.7, -1.3, STEEL))
	var pv := Vector2(FSX - 0.35, b0 + 0.68)
	var tw := Part.new()
	tw.add(prism(_pv([Vector2(-0.5, b0 + 0.5), Vector2(0.5, b0 + 0.5), Vector2(0.34, SIGHT_Y - 0.95), Vector2(-0.34, SIGHT_Y - 0.95)]), FSX - 0.25, FSX + 0.25,
		0.03, BLK, 1, FRONT))
	tw.add(prism(_pv([Vector2(-0.17, SIGHT_Y - 1.0), Vector2(0.17, SIGHT_Y - 1.0), Vector2(0.08, SIGHT_Y + 0.02), Vector2(-0.08, SIGHT_Y + 0.02)]),
		FSX - 0.09, FSX + 0.09, 0.0, BLK, 1, FRONT))
	for sd in [1.0, -1.0]:
		var wing := fillet(_pv([Vector2(FSX - 0.5, b0 + 0.45), Vector2(FSX + 0.6, b0 + 0.45), Vector2(FSX + 0.4, SIGHT_Y + 0.3), Vector2(FSX - 0.35, SIGHT_Y + 0.42)]),
			0.12, 2)
		tw.add(_side(prism(wing, 0.72, 0.95, 0.04, BLK, 1), float(sd)))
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

## pente de aço (no espaço da arma): corpo oco, lábios em cima, ressalto de trás (onde o retém engata), dois frisos
## de cada lado, quatro furos de conferência atrás dos dois lados, base coiote com o calço da frente, cinco cartuchos e
## o transportador
func magazine() -> Part:
	var adds := [prism(rrect(-MD, -MW, MD, MW, 0.35, 3), 0.0, MBOT, 0.1, MAGS, 2, TOP)]
	var subs := []
	subs.append(stack(rrect(-MD + 0.2, -MW + 0.2, MD - 0.2, MW - 0.2, 0.25, 3), [[0.0, 0.6, false], [0.0, MBOT + 0.3, false]], MAGS, TOP))
	adds.append(prism(rrect(-MD - 0.35, -0.6, -MD + 0.1, 0.6, 0.1, 2), -1.7, -2.5, 0.04, MAGS, 1, TOP))
	for sd in [1.0, -1.0]:
		adds.append(_side(prism(rrect(-MD + 0.6, 0.55, 3.2, MW - 0.05, 0.12, 2), 0.0, -0.5, 0.05, MAGS, 1, TOP), float(sd)))
		for vr in [-5.6, -9.2]:
			adds.append(_side(prism(rrect(-MD + 0.9, float(vr) - 0.3, MD - 0.9, float(vr) + 0.3, 0.28, 3), MW - 0.05, MW + 0.15, 0.06, MAGS, 1), float(sd)))
		for n in range(2, 6):
			var q := slot_at(n)
			subs.append(_side(prism(circle(0.3, 10, Vector2(-5.0, q.x)), MW - 0.5, MW + 0.5, 0.0, MAGS), float(sd)))
	var p: Part = await csg(adds, subs, "pente")
	p.add(prism(rrect(-MD - 0.25, -MW - 0.2, MD + 0.75, MW + 0.2, 0.55, 3), MBOT + 0.25, MBOT - 1.05, 0.28, RECV, 2, TOP))
	for n in range(1, 6):
		var q := slot_at(n)
		p.add(flag(round_lying(q.x, q.y, 12 if n == 1 else 8), SLOT * n))
	var vb := MV2 - 3.0 * MPITCH - 1.02 - 0.05
	p.add(flag(prism(rrect(-MD + 0.27, -MW + 0.27, MD - 0.27, MW - 0.27, 0.2, 3), vb, vb - 0.6, 0.1, FOLL, 1, TOP), SLOT * 15))
	return flag(p.xf(mag_xf()), MAGF)

## estojo vazio de .50 (centro na origem, boca para a frente): latão, a espoleta e a boca escura
func casing() -> Part:
	var p := lathe(_pv([Vector2(-4.95, 0), Vector2(-4.95, 0.98), Vector2(-4.87, 1.02), Vector2(-4.63, 1.02), Vector2(-4.55, 0.86), Vector2(-4.35, 0.86),
		Vector2(-4.25, 1.0), Vector2(2.55, 0.955), Vector2(3.4, 0.73), Vector2(4.95, 0.72), Vector2(4.95, 0.64), Vector2(3.6, 0.64), Vector2(3.6, 0)]), 16, BRASS,
		[false, true, false, false, false, false, false, true, false, true, false, false], false,
		[BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, DARK, DARK])
	p.add(lathe(_pv([Vector2(-4.97, 0), Vector2(-4.97, 0.4), Vector2(-4.93, 0.4), Vector2(-4.93, 0)]), 14, BRIGHT))
	return p


func _run() -> void:
	await process_frame
	ox = X0
	oy = 0.0
	var t0 := Time.get_ticks_msec()
	var common := Part.new()
	var parts := [["caixa de cima", await upper()], ["caixa de baixo", await lower()], ["ferrolho", await bolt()], ["manivela", await handle()],
		["comandos", await controls()], ["punho", grip()], ["coronha", await stock()], ["bochecha", cheek()], ["soleira", await butt_pad()],
		["monopé", monopod()], ["copo", qd_cup(-21.0, SBY + 0.95, SW)], ["guarda-mão", await shroud()], ["pontas do guarda-mão", await shroud_ends()],
		["bipé", await bipod()], ["cano", await barrel()], ["freio", await muzzle()], ["trilho", rail(1.0, 63.0)]]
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
	# o estojo vazio
	ox = 0.0
	oy = 0.0
	var m4: ArrayMesh = await finish(casing(), mat, 40.0, 0.2)
	ResourceSaver.save(m4, OUT_C, ResourceSaver.FLAG_COMPRESS)
	ox = X0
	oy = 0.0
	print("M82 pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	var gy := -8.0
	var gc := func(y: float) -> float:
		return (_gf(y) + _gb(y)) * 0.5
	print("  G=[%.2f, %.1f] GA=[%.2f, -5.0, %.2f, -12.4] SR=[%.2f, %.2f] SF=[%.2f, %.2f] M=[%.2f, 0.0] R=[%.2f, %.2f]" % [
		float(gc.call(gy)) - X0, gy, float(gc.call(-5.0)) - X0, float(gc.call(-12.4)) - X0, RSX - X0, SIGHT_Y, FSX - X0, SIGHT_Y, MZ1 - X0, 17.5 - X0, RT])
	print("  HG=[%.2f, %.2f, %.2f, 2.7] F=[%.2f, %.2f] GI=[%.2f, -6.0, -0.8] GT=[%.2f, -5.2, -2.35]" % [
		38.5 - X0, 59.5 - X0, (SY0 + UY1) * 0.5, 45.0 - X0, SY0, 10.42 - X0, _xf(-5.2) - X0])
	print("  MG=[%.2f, %.2f] MK=%.1f MR=[%.2f, %.2f] CH=[%.2f, %.2f, %.2f] EJ=[%.2f, 0.4, %.2f] BO=%.1f" % [
		MTOP.x - X0, MTOP.y, MRAKE, MD, WELL_V, CHX - X0, CHY, -RW - 1.3, 19.2 - X0, RW + 0.1, BO])
	# pontas do pente (para ele quicar e deitar no chão): no espaço do modelo do pente, cm
	var rot := Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(MRAKE)), Vector3.ZERO)
	var mb := []
	for c in [Vector3(MD + 0.75, MBOT - 1.05, MW + 0.2), Vector3(MD + 0.75, MBOT - 1.05, -MW - 0.2), Vector3(-MD - 0.25, MBOT - 1.05, MW + 0.2),
		Vector3(-MD - 0.25, MBOT - 1.05, -MW - 0.2), Vector3(MD, 0.0, MW), Vector3(MD, 0.0, -MW), Vector3(-MD - 0.35, -1.7, 0.6),
		Vector3(-MD - 0.35, -1.7, -0.6), Vector3(6.9, MV1, 0.0)]:
		var q: Vector3 = rot * (c as Vector3)
		mb.append("[%.2f, %.2f, %.2f]" % [q.z, q.y, -q.x])
	print("  MB=[", ", ".join(mb), "] ML=[0, %.2f]" % (MW + 0.2))
	quit()
