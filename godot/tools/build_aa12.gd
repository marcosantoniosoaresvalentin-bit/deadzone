## Monta a AA-12 do Deadzone: escopeta automática de tambor, fictícia (desenho próprio, não copia arma real nem de
## jogo), feita só com código, peça por peça: caixa de cima em aço preto fosco de cantos redondos (janela de ejeção na
## direita com o ferrolho aparecendo e o defletor atrás dela, rasgo da manivela na esquerda com os rebaixos ovais) e o
## trilho em cima; caixa de baixo em polímero areia, mais larga, com o apoio do polegar áspero, o guarda-mato grande,
## gatilho reto, seletor de pá dos dois lados e o retém de pá atrás do poço; punho areia com o gancho dos dedos e a
## cauda por cima da mão; coronha esqueleto em linha com o cano (viga de cima que serve de apoio do rosto, braço de
## baixo inclinado) e o amortecedor de aço aparecendo no vão, soleira de borracha com dois sulcos e o olhal; guarda-mão
## areia com duas fileiras de rasgos compridos e o batente dos dedos; torre da massa presa no cano (orelhas abertas e
## o poste com a fibra laranja) e o freio de boca quadrado com três janelas de cada lado e dois furos em cima; alça de
## anel grosso no trilho (as duas miras deitam quando há a holográfica). Tambor de 20 em polímero grafite: torre de
## alimentação com os lábios e o cartucho de cima, o disco com os frisos, atrás três janelas em arco mostrando as bases
## de latão dos cartuchos (somem conforme a munição acaba) e na frente a chave de corda de alumínio.
##   godot --headless --path . -s res://tools/build_aa12.gd [-- --no-ao]
## Saída: assets/weapons/aa12dz.res (miras em pé), aa12dz_f.res (miras deitadas) e aa12dz_tambor.res (o tambor sozinho,
## para a troca: origem no meio da boca da torre, mesmos eixos da arma).
## Desenho em cm: x para a frente (0 = traseira da caixa), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem no eixo do cano em x = X0 (frente da caixa de cima).
## O ferrolho leva COLOR.a = 0 (anda com "ferrolho"), a manivela 1/3 ("manivela") e o tambor 2/3 (some com "pente");
## os cartuchos do tambor levam a posição em UV2.x (assets/weapons/aa12dz.gdshader).
extends "res://tools/dz_kit.gd"

const X0 := 34.0
const SIGHT_Y := 6.3                # linha de mira (centro do anel da alça e ponta do poste) acima do eixo do cano
const RT := 4.6                     # topo dos dentes do trilho
const OUT := "res://assets/weapons/aa12dz.res"
const OUT_F := "res://assets/weapons/aa12dz_f.res"
const OUT_P := "res://assets/weapons/aa12dz_tambor.res"
const SHADER_S := "res://assets/weapons/aa12dz.gdshader"

const RECV := 0       # aço preto fosco (caixa de cima)
const DRUM := 11      # polímero grafite do tambor
const DRUMR := 12     # polímero grafite áspero (frisos do tambor)
const SHELL := 8      # plástico vermelho dos cartuchos
const BRASS := 10     # latão da base dos cartuchos
const ALU := 14       # alumínio da chave do tambor

const UW := 2.15                    # meia largura da caixa de cima
const UY0 := -1.8                   # fundo da caixa de cima
const UY1 := 3.6                    # topo da caixa de cima (o trilho vai em cima)
const UX1 := 34.0                   # frente da caixa de cima
const LW := 2.3                     # meia largura da caixa de baixo
const LY0 := -4.6                   # fundo da caixa de baixo
const LX1 := 31.0                   # frente da caixa de baixo
const HX0 := 34.3                   # guarda-mão: traseira
const HX1 := 53.4                   # guarda-mão: frente
const HW := 2.45                    # meia largura do guarda-mão
const HY0 := -2.6                   # fundo do guarda-mão
const HY1 := 2.9                    # topo do guarda-mão
const BR := 1.3                     # raio do cano
const FSX := 55.8                   # poste da massa
const MZ0 := 64.6                   # freio de boca
const MZ1 := 71.6

# tambor: desenhado no espaço dele (u para a frente, v para cima, s para a direita), com a boca da torre em v = 0
const MTOP := Vector2(20.5, -1.9)   # meio da boca da torre (no desenho da arma)
const MD := 4.2                     # meia profundidade da torre (frente-trás; o cartucho tem 7 cm)
const MWT := 1.75                   # meia largura da torre
const TV1 := -5.6                   # fundo da torre (já dentro do disco)
const DCV := -13.2                  # centro do disco
const DR := 8.9                     # raio do disco
const DT := 4.3                     # meia espessura do disco (frente-trás)
const RS := 6.9                     # raio do anel dos cartuchos
const WELL_V := -4.4                # fundo da saia do poço (v)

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

## do espaço do tambor (u, v, s) para o desenho da arma
static func mag_xf() -> Transform3D:
	return Transform3D(Basis(), Vector3(MTOP.x, MTOP.y, 0))

## arco (s, y) de a0 a a1 graus entre os raios r0 e r1, em volta de (0, cy): contorno fechado
static func arc_band(r0: float, r1: float, a0: float, a1: float, cy: float, n := 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in n + 1:
		var a := deg_to_rad(lerpf(a0, a1, float(k) / float(n)))
		out.append(Vector2(cos(a) * r1, cy + sin(a) * r1))
	for k in n + 1:
		var a := deg_to_rad(lerpf(a1, a0, float(k) / float(n)))
		out.append(Vector2(cos(a) * r0, cy + sin(a) * r0))
	return out

# ---------------- caixa de cima ----------------
## seção (s, y) da caixa de cima: cantos de cima bem redondos
static func up_sec(d: float) -> PackedVector2Array:
	return off(rr4(-UW, UY0, UW, UY1, 0.32, 1.1, 5), d)

## caixa de cima: janela de ejeção na direita (canelura em cima, atrás dela, e um rebaixo oval na frente), rasgo da
## manivela e dois rebaixos ovais na esquerda, pinos atravessados
func upper() -> Part:
	var xs := [0.0, 0.22, UX1 - 0.3, UX1]
	var secs := [up_sec(-0.18), up_sec(0.0), up_sec(0.0), up_sec(-0.25)]
	var body := loft(secs, xs, RECV, [true, false, true])
	var cuts := []
	cuts.append(recess(rrect(12.0, -0.9, 21.5, 1.7, 0.35, 3), UW, 0.3, DARK, RECV, 0.06))
	cuts.append(recess(rrect(17.0, 1.85, 30.4, 2.75, 0.3, 3), UW, UW - 0.6, DARK, RECV, 0.05).xf(mirror_s()))
	for r in [[2.4, 8.9], [9.6, 15.6]]:
		var pk := recess(rrect(float(r[0]), -1.1, float(r[1]), 1.15, 1.05, 4), UW, UW - 0.2, RECV, RECV, 0.05)
		cuts.append(pk.xf(mirror_s()))
	cuts.append(capsule(1.4, 10.8, 0.17, 2.45, UW + 0.06, RECV, 4))
	# rebaixo oval na direita, na frente da janela
	cuts.append(recess(rrect(23.6, -1.1, 31.6, 1.15, 1.05, 4), UW, UW - 0.2, RECV, RECV, 0.05))
	var p := await csg([body], cuts, "caixa de cima")
	# defletor atrás da janela: rampa que sai da parede (a face inclinada olha para a janela e joga o vazio para a frente)
	p.add(prism(fillet(_pv([Vector2(11.75, UW - 0.2), Vector2(11.75, UW + 0.12), Vector2(10.3, UW + 0.78), Vector2(8.9, UW + 0.78), Vector2(8.6, UW - 0.2)]), 0.18, 2),
		-0.5, 2.0, 0.14, RECV, 2, TOP))
	# pinos atravessados (atrás e na frente)
	for pp in [[1.3, -0.9], [32.6, -0.9]]:
		p.add(pin(float(pp[0]), float(pp[1]), 0.2, -UW - 0.04, UW + 0.04, STEEL, 12))
	# anel do cano na frente
	p.add(lathe(_pv([Vector2(UX1 - 0.4, 0), Vector2(UX1 - 0.4, 1.95), Vector2(UX1 + 0.6, 1.95), Vector2(UX1 + 0.8, 1.7), Vector2(UX1 + 0.8, 0)]), 24, STEEL,
		[false, false, true, false]))
	return p

## ferrolho de aço na janela de ejeção, com o sulco do extrator e os frisos (anda com o tiro)
func bolt() -> Part:
	var b := prism(rrect(12.2, -0.72, 21.3, 1.52, 0.16, 2), 0.36, UW - 0.26, 0.06, STEEL, 1)
	var cut := [capsule(12.8, 20.6, 0.14, 0.95, UW - 0.26, DARK, 4)]
	for k in 4:
		var xc := 13.2 + 0.55 * float(k)
		cut.append(prism(rrect(xc - 0.1, -0.5, xc + 0.1, 0.5, 0.05, 1), UW - 0.45, UW, 0.0, DARK))
	return flag(await csg([b], cut, "ferrolho"), MOV)

## manivela na esquerda (na frente do rasgo): haste e o botão serrilhado (só anda quando a mão puxa)
const CHX := 29.45
const CHY := 2.3
func handle() -> Part:
	var p := prism(rrect(28.9, 1.98, 30.0, 2.62, 0.12, 2), -UW + 0.4, -UW - 0.95, 0.05, STEEL, 1)
	p.add(prism(gear(CHX, CHY, 0.78, 12, 0.07), -UW - 0.75, -UW - 2.35, 0.1, BRIGHT, 2))
	p.add(lathe(_pv([Vector2(-UW - 2.4, 0), Vector2(-UW - 2.4, 0.42), Vector2(-UW - 2.3, 0.5), Vector2(-UW - 2.25, 0)]), 14, STEEL).xf(
		Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(CHX, CHY, 0))))
	return flag(p, HNDL)

## trilho em cima da caixa
func rail(x0: float, x1: float) -> Part:
	var dy := RT - 3.87
	var base := _pv([Vector2(-0.8, 2.84 + dy), Vector2(0.8, 2.84 + dy), Vector2(0.8, 3.37 + dy), Vector2(1.06, 3.6 + dy), Vector2(-1.06, 3.6 + dy),
		Vector2(-0.8, 3.37 + dy)])
	var p := prism(base, x0, x1, 0.04, BLK, 1, FRONT)
	var tooth := _pv([Vector2(-1.06, 3.52 + dy), Vector2(1.06, 3.52 + dy), Vector2(1.08, 3.62 + dy), Vector2(1.08, 3.79 + dy), Vector2(1.0, RT),
		Vector2(-1.0, RT), Vector2(-1.08, 3.79 + dy), Vector2(-1.08, 3.62 + dy)])
	var x := x0 + 0.26
	while x + 0.477 <= x1 - 0.1:
		p.add(stack(tooth, [[0.0, x + 0.477, false], [0.0, x, false]], BLK, FRONT, -2, -2, [false, false, false, true, false, true, false, false]))
		x += 1.0
	return p

# ---------------- caixa de baixo, gatilho, punho ----------------
## caixa de baixo de polímero areia (mais larga que a de cima): apoio do polegar áspero dos dois lados e o poço
func lower() -> Part:
	var body := prism(fillet(_pv([Vector2(-0.6, UY0 + 0.3), Vector2(LX1, UY0 + 0.3), Vector2(LX1, -2.7), Vector2(LX1 - 1.5, LY0), Vector2(0.9, LY0),
		Vector2(-0.6, LY0 + 1.0)]), 0.45, 3), -LW, LW, 0.3, POLY, 2)
	var cuts := []
	for sd in [1.0, -1.0]:
		var th := recess(fillet(_pv([Vector2(1.6, -3.95), Vector2(8.4, -3.95), Vector2(8.4, -2.25), Vector2(2.6, -2.25)]), 0.4, 3), LW, LW - 0.15,
			STIPP, POLY, 0.05)
		cuts.append(th.xf(mirror_s()) if sd < 0.0 else th)
	cuts.append(stack(rrect(-MD - 0.1, -MWT - 0.1, MD + 0.1, MWT + 0.1, 0.45, 3), [[0.0, 2.0, false], [0.0, -6.0, false]], DARK, TOP).xf(mag_xf()))
	var p := await csg([body], cuts, "caixa de baixo")
	for pp in [[1.7, -3.3], [29.4, -3.0]]:
		p.add(pin(float(pp[0]), float(pp[1]), 0.22, -LW - 0.05, LW + 0.05, STEEL, 12))
	return p

## saia do poço do tambor embaixo da caixa (boca larga que guia a torre)
func magwell() -> Part:
	var outer := stack(rrect(-MD - 0.5, -MWT - 0.5, MD + 0.5, MWT + 0.5, 0.6, 3), [[0.0, 0.2, false], [0.0, WELL_V + 0.25, false], [-0.2, WELL_V, true]],
		POLY, TOP).xf(mag_xf())
	var hole := stack(rrect(-MD - 0.1, -MWT - 0.1, MD + 0.1, MWT + 0.1, 0.45, 3), [[0.0, 1.0, false], [0.0, WELL_V + 0.4, false],
		[0.3, WELL_V, false], [0.3, WELL_V - 0.6, false]], DARK, TOP).xf(mag_xf())
	var cut := prism(rrect(5.0, -6.0, 32.0, 6.0, 0.1, 1), LY0 + 0.05, LY0 + 8.0, 0.0, POLY, 1, TOP)
	return await csg([outer], [hole, cut], "poço")

## guarda-mato grande de polímero, gatilho reto, retém de pá atrás do poço e o seletor de pá dos dois lados
const TRX := 11.55                  # face do gatilho (o indicador encosta aqui)
func trigger_group() -> Part:
	var p := Part.new()
	var go := prism(fillet(_pv([Vector2(7.0, LY0 + 0.3), Vector2(14.4, LY0 + 0.3), Vector2(14.4, -6.1), Vector2(13.3, -7.7), Vector2(8.6, -7.7),
		Vector2(7.0, -6.5)]), 0.6, 3), -0.68, 0.68, 0.16, POLY, 2)
	var gi := prism(fillet(_pv([Vector2(7.85, LY0 + 0.05), Vector2(13.65, LY0 + 0.05), Vector2(13.65, -5.95), Vector2(12.9, -6.95), Vector2(9.1, -6.95),
		Vector2(7.85, -6.1)]), 0.45, 3), -1.0, 1.0, 0.0, POLY)
	p.add(await csg([go], [gi], "guarda-mato"))
	# gatilho reto: face lisa na frente, a ponta de baixo dobra para trás
	p.add(prism(fillet(_pv([Vector2(10.9, -4.4), Vector2(TRX, -4.4), Vector2(TRX, -6.4), Vector2(TRX - 0.15, -6.72), Vector2(TRX - 0.45, -6.78),
		Vector2(10.95, -6.55), Vector2(10.98, -5.4)]), 0.08, 2), -0.3, 0.3, 0.06, STEEL, 1))
	# retém do tambor: pá atrás do poço, a ponta dobra para a frente embaixo
	p.add(prism(fillet(_pv([Vector2(14.75, LY0 + 0.1), Vector2(15.45, LY0 + 0.1), Vector2(15.55, -6.0), Vector2(15.95, -6.6), Vector2(15.7, -6.85),
		Vector2(15.1, -6.6), Vector2(14.8, -5.9)]), 0.15, 2), -0.95, 0.95, 0.08, BLK, 1))
	# seletor: botão redondo e a pá apontando para trás
	for sd in [1.0, -1.0]:
		var sel := Part.new()
		sel.add(pin(5.2, -2.9, 0.55, LW - 0.02, LW + 0.18, BLK, 18))
		sel.add(prism(fillet(_pv([Vector2(5.2, -2.45), Vector2(2.8, -2.65), Vector2(2.45, -2.95), Vector2(2.8, -3.25), Vector2(5.2, -3.35)]), 0.18, 2),
			LW + 0.1, LW + 0.32, 0.05, BLK, 1))
		p.add(sel.xf(mirror_s()) if sd < 0.0 else sel)
	return p

const GY0 := -4.4                   # topo do punho (dentro da caixa)
const GY1 := -13.2                  # fundo
const GTAN := 0.30                  # inclinação do punho
const GXA := 5.5                    # eixo do punho na altura GY0
static func _gax(y: float) -> float:
	return GXA + (y - GY0) * GTAN

## frente: o gancho dos dedos (entre o médio e o anelar) e o pé alargado
static func _gf(y: float) -> float:
	var x := _gax(y) + 2.05
	x += 0.34 * exp(-pow((y + 8.9) / 0.5, 2.0))
	x -= 0.18 * exp(-pow((y + 7.3) / 1.1, 2.0))
	return x + smoothstep(-12.2, -13.2, y) * 0.35

## costas: a cauda por cima da mão (passa para trás no alto) e a barriga da palma
static func _gb(y: float) -> float:
	var x := _gax(y) - 2.3
	x -= 1.0 * smoothstep(-5.6, -4.6, y)
	x -= 0.36 * exp(-pow((y + 9.0) / 2.0, 2.0))
	return x - smoothstep(-12.2, -13.2, y) * 0.25

static func _gw(y: float) -> float:
	return 1.42 + 0.14 * exp(-pow((y + 9.0) / 2.3, 2.0)) + smoothstep(-12.2, -13.2, y) * 0.12

## seção do punho (x, s): frente e costas arredondadas, lados quase retos
func gsec(xf: float, xb: float, b: float, n := 28) -> PackedVector2Array:
	var out := PackedVector2Array()
	var xc := (xf + xb) * 0.5
	var a := (xf - xb) * 0.5
	for k in n:
		var t := TAU * k / n
		var c := cos(t)
		var sn := sin(t)
		var ce := signf(c) * pow(absf(c), 0.75)
		var se := signf(sn) * pow(absf(sn), 0.75)
		out.append(Vector2(xc + a * ce, b * (0.9 - 0.1 * c) * se))
	return out

## punho de polímero areia com os lados ásperos e a tampa preta embaixo
func grip() -> Part:
	var ys := []
	var y := GY0
	while y > GY1 + 0.05:
		ys.append(y)
		y -= 0.25
	ys.append(GY1)
	var secs := []
	for yy in ys:
		secs.append(gsec(_gf(yy), _gb(yy), _gw(yy)))
	for st in [[0.12, GY1 - 0.1], [0.32, GY1 - 0.17]]:
		var d: float = st[0]
		secs.append(gsec(_gf(GY1) - d, _gb(GY1) + d, _gw(GY1) - d))
		ys.append(st[1])
	var gm := func(c: Vector3, nr: Vector3) -> int:
		var nn := nr.normalized()
		if c.y < GY1 + 0.3:
			return BLK
		if c.y < -5.4 and c.y > -12.2 and absf(nn.z) > 0.55:
			return STIPP
		return POLY
	return ring_loft(secs, ys, gm, BLK)

# ---------------- coronha ----------------
## coronha esqueleto em linha: viga de cima (apoio do rosto áspero), coluna da soleira e o braço de baixo; o amortecedor
## de aço aparece no vão; soleira de borracha com dois sulcos e o olhal embaixo
func stock() -> Part:
	var outer := prism(fillet(_pv([Vector2(0.4, 3.45), Vector2(-18.2, 3.05), Vector2(-20.2, 2.95), Vector2(-21.7, 2.1), Vector2(-21.7, -11.0),
		Vector2(-20.6, -11.8), Vector2(-18.6, -11.8), Vector2(-4.2, -5.0), Vector2(-1.6, LY0 + 0.15), Vector2(0.4, LY0 + 0.15)]), 0.6, 3),
		-1.85, 1.85, 0.45, POLY, 3)
	var hole := prism(fillet(_pv([Vector2(-2.4, 1.35), Vector2(-17.6, 1.05), Vector2(-18.9, 0.3), Vector2(-18.9, -8.7), Vector2(-18.0, -9.5),
		Vector2(-5.6, -3.9), Vector2(-2.4, -3.0)]), 0.8, 3), -3.0, 3.0, 0.0, POLY)
	var p := await csg([outer], [hole], "coronha")
	p = paint(p, func(c: Vector3, n: Vector3, code: int) -> int:
		return STIPP if (n.normalized().y > 0.6 and c.y > 2.5 and c.x < -3.5 and c.x > -17.5) else code)
	# amortecedor: tubo de aço com anéis e a luva no meio
	p.add(lathe(_pv([Vector2(-19.2, 0), Vector2(-19.2, 1.0), Vector2(-14.6, 1.0), Vector2(-14.5, 1.1), Vector2(-14.0, 1.1), Vector2(-13.9, 1.0),
		Vector2(-9.2, 1.0), Vector2(-9.0, 1.28), Vector2(-7.4, 1.28), Vector2(-7.2, 1.0), Vector2(-4.6, 1.0), Vector2(-4.5, 1.1), Vector2(-4.0, 1.1),
		Vector2(-3.9, 1.0), Vector2(0.5, 1.0), Vector2(0.5, 0)]), 22, BLK, [false, false, true, false, true, false, true, false, true, false, true, false, false]))
	# soleira de borracha com dois sulcos
	var pad := prism(fillet(_pv([Vector2(-21.5, -11.5), Vector2(-23.9, -11.1), Vector2(-24.2, -4.0), Vector2(-24.0, 2.3), Vector2(-21.5, 2.85)]), 0.6, 3),
		-2.0, 2.0, 0.5, RUBBER, 3)
	var cuts := []
	for yy in [-7.2, -1.6]:
		cuts.append(capsule3(Vector3(-24.35, yy, -2.6), Vector3(-24.35, yy, 2.6), 0.42, RUBBER, 3))
	p.add(await csg([pad], cuts, "soleira"))
	# olhal da bandoleira embaixo da coluna
	var lp := PackedVector2Array()
	for k in 10:
		var a := TAU * float(k) / 10.0
		lp.append(Vector2(0.17 * cos(a), 0.72 + 0.17 * sin(a)))
	p.add(lathe(lp, 16, STEEL, [], true).xf(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(-19.8, -12.35, 0))))
	return p

# ---------------- cano, guarda-mão, massa e freio ----------------
func barrel() -> Part:
	return lathe(_pv([Vector2(33.6, 0), Vector2(33.6, 1.6), Vector2(35.0, 1.6), Vector2(35.4, BR), Vector2(MZ0 + 0.4, BR), Vector2(MZ0 + 0.4, 0)]),
		26, STEEL, [false, false, true, false, false])

## seção do guarda-mão (s, y): cantos de baixo menos redondos que os de cima; drop desce o fundo (batente dos dedos)
static func hg_sec(drop: float, d: float) -> PackedVector2Array:
	return off(rr4(-HW, HY0 - drop, HW, HY1, 1.0 + drop * 0.4, 1.5, 5), d)

## guarda-mão de polímero areia: duas fileiras de rasgos compridos dos dois lados, fundo áspero e o batente na frente
func handguard() -> Part:
	var st := [[HX0, 0.0, -0.14], [HX0 + 0.15, 0.0, 0.0], [50.6, 0.0, 0.0], [51.5, 1.2, 0.0], [52.9, 1.35, 0.0], [HX1, 1.35, -0.14]]
	var secs := []
	var xs := []
	var ed := []
	for e in st:
		secs.append(hg_sec(float(e[1]), float(e[2])))
		xs.append(float(e[0]))
	for i in st.size() - 1:
		ed.append(i == 0 or i == st.size() - 2)
	var body := loft(secs, xs, POLY, ed)
	var cuts := []
	for row in [[1.25, 36.2], [-0.75, 37.5]]:
		for k in 4:
			var x0: float = float(row[1]) + 3.25 * float(k)
			var yc: float = row[0]
			var sl := recess(rrect(x0, yc - 0.33, x0 + 2.55, yc + 0.33, 0.32, 3), HW + 0.2, HW - 0.5, DARK, POLY, 0.05)
			cuts.append(sl)
			cuts.append(recess(rrect(x0, yc - 0.33, x0 + 2.55, yc + 0.33, 0.32, 3), HW + 0.2, HW - 0.5, DARK, POLY, 0.05).xf(mirror_s()))
	cuts.append(capsule(36.0, 49.5, 0.22, HY1 + 0.05, 0.0, POLY, 4))
	var p := await csg([body], cuts, "guarda-mão")
	return paint(p, func(c: Vector3, n: Vector3, code: int) -> int:
		return STIPP if (n.normalized().y < -0.55 and c.x > 36.0 and c.x < 50.2 and code == POLY) else code)

## torre da massa: abraçadeira no cano (com o parafuso), base, e a parte que rebate (orelhas abertas e o poste com a
## fibra laranja na ponta); rebate para trás
func front_sight(folded: bool) -> Part:
	var p := lathe(_pv([Vector2(FSX - 1.2, 0), Vector2(FSX - 1.2, 1.72), Vector2(FSX - 1.0, 1.9), Vector2(FSX + 1.0, 1.9), Vector2(FSX + 1.2, 1.72),
		Vector2(FSX + 1.2, 0)]), 22, BLK, [false, true, false, true, false])
	p.add(prism(fillet(_pv([Vector2(FSX - 0.95, 1.2), Vector2(FSX + 0.95, 1.2), Vector2(FSX + 0.95, 2.75), Vector2(FSX - 0.95, 2.75)]), 0.2, 2),
		-0.95, 0.95, 0.12, BLK, 1))
	p.add(screw(Vector3(FSX, -1.2, 1.2), Vector3(FSX, -1.2, 1.75), 0.24, STEEL, 6))
	var pv := Vector2(FSX - 0.5, 2.55)
	var tw := Part.new()
	for sd in [1.0, -1.0]:
		var ear := prism(fillet(_pv([Vector2(FSX - 0.8, 2.5), Vector2(FSX + 0.8, 2.5), Vector2(FSX + 0.65, SIGHT_Y + 0.75), Vector2(FSX + 0.1, SIGHT_Y + 1.05),
			Vector2(FSX - 0.6, SIGHT_Y + 0.85)]), 0.2, 2), 0.62, 0.92, 0.05, BLK, 1)
		tw.add(ear.xf(mirror_s()) if sd < 0.0 else ear)
	tw.add(prism(rrect(FSX - 0.8, 2.45, FSX + 0.8, 2.95, 0.12, 2), -0.92, 0.92, 0.05, BLK, 1))
	tw.add(prism(_pv([Vector2(-0.21, 2.8), Vector2(0.21, 2.8), Vector2(0.11, SIGHT_Y + 0.1), Vector2(-0.11, SIGHT_Y + 0.1)]), FSX - 0.17, FSX + 0.17, 0.0,
		BLK, 1, FRONT))
	if not folded:
		tw.add(lathe(_pv([Vector2(FSX - 0.3, 0), Vector2(FSX - 0.3, 0.1), Vector2(FSX - 0.15, 0.1), Vector2(FSX - 0.15, 0)]), 16, GLOW).xf(
			Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	tw.add(pin(pv.x, pv.y, 0.18, -1.0, 1.0, STEEL))
	if folded:
		tw.xf(about_s(pv, PI * 0.5))
	p.add(tw)
	return p

## freio de boca quadrado: três janelas atravessando dos lados, dois furos em cima e o furo escuro
func muzzle() -> Part:
	var body := prism(rr4(-1.85, -1.75, 1.85, 1.95, 0.7, 0.7, 4), MZ0, MZ1, 0.25, BLK, 2, FRONT)
	var cuts := [lathe(_pv([Vector2(MZ0 - 1.0, 0), Vector2(MZ0 - 1.0, 0.98), Vector2(MZ1 + 1.0, 0.98), Vector2(MZ1 + 1.0, 0)]), 20, DARK)]
	for k in 3:
		var x0 := MZ0 + 1.45 + 1.65 * float(k)
		cuts.append(prism(rrect(x0, -1.15, x0 + 0.8, 1.3, 0.3, 3), -3.0, 3.0, 0.0, BLK, 1))
	for xx in [MZ0 + 1.9, MZ0 + 4.4]:
		cuts.append(vcyl(xx, 0.0, 0.5, 3.0, 0.38, BLK, 12))
	return await csg([body], cuts, "freio")

## alça: base presa no trilho e o anel grosso num poste, com as orelhas em triângulo; rebate para a frente
const RSX := 3.1
func rear_sight(folded: bool) -> Part:
	var b0 := RT - 0.05
	var p := prism(_pv([Vector2(1.5, b0), Vector2(4.9, b0), Vector2(4.9, b0 + 0.4), Vector2(4.5, b0 + 0.72), Vector2(1.9, b0 + 0.72), Vector2(1.5, b0 + 0.4)]),
		-1.25, 1.25, 0.1, BLK, 1)
	p.add(screw(Vector3(4.1, b0 + 0.35, 1.25), Vector3(4.1, b0 + 0.35, 1.55), 0.27, STEEL, 6))
	var pv := Vector2(3.7, b0 + 0.58)
	var ring := PackedVector2Array()
	for k in 24:
		var a := TAU * float(k) / 24.0
		ring.append(Vector2(cos(a) * 1.0, SIGHT_Y + sin(a) * 1.0))
	var plate := prism(ring, RSX - 0.2, RSX + 0.2, 0.05, BLK, 1, FRONT)
	var stem := prism(rrect(-0.32, b0 + 0.45, 0.32, SIGHT_Y - 0.8, 0.1, 1), RSX - 0.18, RSX + 0.18, 0.04, BLK, 1, FRONT)
	var hole := lathe(_pv([Vector2(RSX - 0.6, 0), Vector2(RSX - 0.6, 0.56), Vector2(RSX - 0.1, 0.4), Vector2(RSX + 0.6, 0.4), Vector2(RSX + 0.6, 0)]), 24,
		BLK).xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0)))
	var tw: Part = await csg([plate, stem], [hole], "alça")
	for sd in [1.0, -1.0]:
		var ear := prism(_pv([Vector2(RSX - 0.45, b0 + 0.5), Vector2(RSX + 0.75, b0 + 0.5), Vector2(RSX + 0.2, SIGHT_Y + 1.25),
			Vector2(RSX - 0.2, SIGHT_Y + 1.25)]), 1.25, 1.48, 0.04, BLK, 1)
		tw.add(ear.xf(mirror_s()) if sd < 0.0 else ear)
	tw.add(pin(pv.x, pv.y, 0.2, -1.55, 1.55, STEEL))
	if folded:
		tw.xf(about_s(pv, -PI * 0.5))
	p.add(tw)
	return p

# ---------------- tambor ----------------
## cartucho deitado na torre (base de latão atrás), no espaço do tambor
func shell_top() -> Part:
	var prof := _pv([Vector2(-3.5, 0), Vector2(-3.5, 1.1), Vector2(-3.35, 1.12), Vector2(-3.25, 1.0), Vector2(-2.2, 1.0), Vector2(-2.15, 0.98),
		Vector2(3.3, 0.98), Vector2(3.5, 0.72), Vector2(3.5, 0)])
	var mats := [BRASS, BRASS, BRASS, BRASS, BRASS, SHELL, SHELL, SHELL]
	return lathe(prof, 12, SHELL, [false, true, false, false, true, false, true, false], false, mats).xf(Transform3D(Basis(), Vector3(0, -1.3, 0)))

## base de um cartucho do anel (só o pedaço que aparece na janela de trás): latão com a espoleta e o começo do plástico
func shell_ring(a_deg: float) -> Part:
	var u0 := -DT + 0.55
	var prof := _pv([Vector2(u0, 0), Vector2(u0, 0.3), Vector2(u0 + 0.03, 0.3), Vector2(u0 + 0.03, 1.08), Vector2(u0 + 0.14, 1.12), Vector2(u0 + 0.2, 1.0),
		Vector2(u0 + 0.95, 1.0), Vector2(u0 + 1.0, 0.98), Vector2(u0 + 2.3, 0.98), Vector2(u0 + 2.3, 0)])
	var mats := [BRIGHT, BRIGHT, BRASS, BRASS, BRASS, BRASS, SHELL, SHELL, SHELL]
	var a := deg_to_rad(a_deg)
	return lathe(prof, 12, BRASS, [false, false, false, true, false, false, false, false, false], false, mats).xf(
		Transform3D(Basis(), Vector3(0, DCV + sin(a) * RS, cos(a) * RS)))

## ângulo (graus, no plano s-y visto de trás, 90 = em cima) do cartucho n do anel (n = 2 a 20, na ordem em que sobem)
static func ring_angle(n: int) -> float:
	return 90.0 + 18.0 * float(n - 1)

## tambor de 20 (no espaço da arma): torre com os lábios e o cartucho de cima, disco com os frisos, três janelas em arco
## atrás mostrando as bases dos cartuchos, cubo atrás com três parafusos e na frente o cubo com a chave de corda
func magazine() -> Part:
	# torre: em cima os lábios (a boca estreita segura o cartucho), embaixo entra no disco
	var tower := prism(rrect(-MD, -MWT, MD, MWT, 0.35, 3), 0.0, TV1, 0.12, DRUM, 1, TOP)
	var pocket := stack(rrect(-MD + 0.35, -1.15, MD - 0.35, 1.15, 0.45, 3), [[-0.33, 1.0, false], [-0.33, -0.3, false], [0.0, -0.55, false],
		[0.0, -2.7, false]], DRUM, TOP)
	# disco: a borda com dois frisos ásperos
	var dprof := _pv([Vector2(-DT, 0), Vector2(-DT, DR - 0.6), Vector2(-DT + 0.25, DR - 0.12), Vector2(-DT + 0.7, DR), Vector2(-2.35, DR), Vector2(-2.25, DR - 0.16),
		Vector2(-1.65, DR - 0.16), Vector2(-1.55, DR), Vector2(1.55, DR), Vector2(1.65, DR - 0.16), Vector2(2.25, DR - 0.16), Vector2(2.35, DR),
		Vector2(DT - 0.7, DR), Vector2(DT - 0.25, DR - 0.12), Vector2(DT, DR - 0.6), Vector2(DT, 0)])
	var dm := [DRUM, DRUM, DRUM, DRUM, DRUMR, DRUMR, DRUMR, DRUM, DRUMR, DRUMR, DRUMR, DRUM, DRUM, DRUM, DRUM]
	var disc := lathe(dprof, 48, DRUM, [false, true, false, false, false, false, false, false, false, false, false, false, false, true, false], false, dm).xf(
		Transform3D(Basis(), Vector3(0, DCV, 0)))
	# janelas atrás: três arcos (em cima fica a caixa da alimentação, entre eles os raios)
	var subs := [pocket]
	for w in [[128.0, 196.0], [208.0, 332.0], [344.0, 412.0]]:
		var band := arc_band(RS - 0.72, RS + 0.72, float(w[0]), float(w[1]), DCV, 20)
		subs.append(stack(band, [[0.0, -DT + 2.25, false], [0.0, -DT + 0.12, false], [0.1, -DT + 0.02, true], [0.1, -DT - 0.6, false]], DRUM, FRONT, DARK, -2))
	var p: Part = await csg([tower, disc], subs, "tambor")
	# cubo de trás com três parafusos
	p.add(lathe(_pv([Vector2(-DT - 0.35, 0), Vector2(-DT - 0.35, 1.9), Vector2(-DT - 0.2, 2.1), Vector2(-DT + 0.1, 2.1), Vector2(-DT + 0.1, 0)]), 28, BLK,
		[false, true, false, false]).xf(Transform3D(Basis(), Vector3(0, DCV, 0))))
	for k in 3:
		var a := deg_to_rad(90.0 + 120.0 * float(k))
		var c := Vector3(-DT - 0.33, DCV + sin(a) * 1.35, cos(a) * 1.35)
		p.add(screw(c, c - Vector3(0.12, 0, 0), 0.26, STEEL, 6))
	# frente: cubo e a chave de corda (barra com o botão)
	p.add(lathe(_pv([Vector2(DT - 0.1, 0), Vector2(DT - 0.1, 2.5), Vector2(DT + 0.3, 2.5), Vector2(DT + 0.5, 2.3), Vector2(DT + 0.5, 0)]), 28, BLK,
		[false, false, true, false]).xf(Transform3D(Basis(), Vector3(0, DCV, 0))))
	p.add(prism(rrect(-2.05, DCV - 0.38, 2.05, DCV + 0.38, 0.32, 3), DT + 0.45, DT + 1.25, 0.12, ALU, 2, FRONT))
	p.add(lathe(_pv([Vector2(DT + 0.45, 0), Vector2(DT + 0.45, 0.85), Vector2(DT + 1.45, 0.85), Vector2(DT + 1.6, 0.6), Vector2(DT + 1.6, 0)]), 20, ALU,
		[false, false, true, false]).xf(Transform3D(Basis(), Vector3(0, DCV, 0))))
	# presilhas na junta das duas metades em volta da borda (bloco com o parafuso)
	for ang in [0.0, -60.0, -120.0, 180.0]:
		var lug := prism(rrect(-0.62, DR - 0.35, 0.62, DR + 0.26, 0.14, 2), -1.0, 1.0, 0.1, DRUM, 1, FRONT)
		lug.add(screw(Vector3(0, DR + 0.22, 0), Vector3(0, DR + 0.36, 0), 0.3, STEEL, 6))
		p.add(lug.xf(Transform3D(Basis(Vector3(1, 0, 0), deg_to_rad(90.0 - ang)), Vector3(0, DCV, 0))))
	# seta branca pintada na frente (o sentido da corda)
	var arrow := prism(arc_band(4.9, 5.15, 200.0, 328.0, DCV, 18), DT - 0.02, DT + 0.03, 0.0, 13, 1, FRONT)
	var a0 := deg_to_rad(328.0)
	var a1 := deg_to_rad(343.0)
	arrow.add(prism(_pv([Vector2(cos(a0) * 4.6, DCV + sin(a0) * 4.6), Vector2(cos(a1) * 5.03, DCV + sin(a1) * 5.03),
		Vector2(cos(a0) * 5.45, DCV + sin(a0) * 5.45)]), DT - 0.02, DT + 0.03, 0.0, 13, 1, FRONT))
	p.add(arrow)
	# cartuchos: o da torre é o 1, o anel do 2 ao 20 (a posição vai no código)
	p.add(flag(shell_top(), SLOT * 1))
	for n in range(2, 21):
		p.add(flag(shell_ring(ring_angle(n)), SLOT * n))
	return flag(p.xf(mag_xf()), MAGF)


func _run() -> void:
	await process_frame
	ox = X0
	oy = 0.0
	var t0 := Time.get_ticks_msec()
	var common := Part.new()
	common.add(await upper())
	common.add(await bolt())
	common.add(handle())
	common.add(rail(0.8, 33.2))
	common.add(await lower())
	common.add(await magwell())
	common.add(await trigger_group())
	common.add(grip())
	common.add(await stock())
	common.add(barrel())
	common.add(await handguard())
	common.add(await muzzle())
	var mag: Part = await magazine()
	common.add(mag)
	print("peças prontas em ", Time.get_ticks_msec() - t0, " ms")
	var up := Part.new()
	up.add(common)
	up.add(await rear_sight(false))
	up.add(await front_sight(false))
	# com a holográfica: as duas miras deitam
	var fo := Part.new()
	fo.add(common)
	fo.add(await rear_sight(true))
	fo.add(await front_sight(true))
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
	# o tambor sozinho: origem no meio da boca da torre (mesmos eixos da arma)
	ox = MTOP.x
	oy = MTOP.y
	var m3: ArrayMesh = await finish(mag, mat, 20.0, 0.35)
	ResourceSaver.save(m3, OUT_P, ResourceSaver.FLAG_COMPRESS)
	ox = X0
	oy = 0.0
	var gy := -7.2
	print("AA-12 pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	print("  G=[%.2f, %.1f] GA=[%.2f, -5.0, %.2f, -12.6] SR=[%.2f, %.2f] SF=[%.2f, %.2f] M=[%.2f, 0.0] HG=[%.2f, %.2f, %.2f, %.2f] R=[%.2f, %.2f]" % [
		_gax(gy) - X0, gy, _gax(-5.0) - X0, _gax(-12.6) - X0, RSX - X0, SIGHT_Y, FSX - X0, SIGHT_Y, MZ1 - X0, HX0 + 0.9 - X0, HX1 - 1.3 - X0,
		(HY0 + HY1) * 0.5, HW, 14.0 - X0, RT])
	print("  MG=[%.2f, %.2f] palma no tambor (arma)=[%.2f, %.2f, %.2f] CH=[%.2f, %.2f, %.2f] EJ=[%.2f, 0.4, %.2f] coronha=%.2f" % [
		MTOP.x - X0, MTOP.y, MTOP.x - X0, MTOP.y + DCV, -DR, CHX - X0, CHY, -UW - 1.55, 16.8 - X0, UW, _gax(gy) - (-24.2)])
	print("  GI=[%.2f, -5.5, -0.8] GT=[%.2f, -3.5, %.2f]" % [TRX - X0, _gax(-3.5) + 2.1 - X0, -LW - 0.25])
	quit()
