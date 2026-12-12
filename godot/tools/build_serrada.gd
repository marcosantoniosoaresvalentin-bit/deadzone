## Monta a Serrada do Deadzone: espingarda curta de dois canos lado a lado com punho de pistola, fictícia (desenho
## próprio, não copia arma real nem de jogo), feita só com código, peça por peça: caixa niquelada com a gravação (moldura,
## losango com o botão polido e as divisas) dos dois lados, a traseira curva por cima da mão e a barra com a frente
## redonda em volta do pino da dobradiça polido; guarda-mato niquelado com dois gatilhos dourados e a alavanca de abrir
## em gancho na frente dele; punho de nogueira com o quadriculado dos lados, a tampa niquelada e o aro da fiel;
## monobloco oxidado com as câmaras (as bases de latão dos cartuchos aparecem quando a arma abre) e o gancho de baixo;
## canos oxidados com as faixas de cima e de baixo; telha de nogueira quadriculada com a ferragem niquelada atrás e o
## retém polido na frente; braçadeira preta na boca com a massa (poste com o ponto vermelho); alça de entalhe em U na
## traseira da caixa e o trilho curto para a holográfica (as duas miras deitam quando ela está montada).
##   godot --headless --path . -s res://tools/build_serrada.gd [-- --no-ao]
## Saída: assets/weapons/serradadz.res (miras em pé) e serradadz_f.res (miras deitadas).
## Desenho em cm: x para a frente (0 = face da culatra), y para cima (0 = eixo dos canos), s para a direita.
## Modelo: metros, cano para -Z, origem no eixo dos canos na face da culatra (x = X0).
## O monobloco, os canos, as faixas, a telha, a braçadeira e a massa levam COLOR.a = 0 (MOV): o shader
## (assets/weapons/serradadz.gdshader) os gira em volta do pino da dobradiça ("eixo") quando a arma abre ("abre").
extends "res://tools/dz_kit.gd"

const X0 := 0.0
const SIGHT_Y := 3.2               # ombros do entalhe da alça e ponta do poste da massa, acima do eixo dos canos
const RT := 2.35                    # topo dos dentes do trilho
const OUT := "res://assets/weapons/serradadz.res"
const OUT_F := "res://assets/weapons/serradadz_f.res"
const OUT_C := "res://assets/weapons/serradadz_cart.res"   # cartucho na mão (recarga): origem onde os dedos pegam
const SHADER_S := "res://assets/weapons/serradadz.gdshader"
const TEX_W := "res://assets/weapons/akdz_w.png"

const RECV := 0       # níquel acetinado (caixa, guarda-mato, tampa do punho, ferragem da telha)
const WOODF := 1      # nogueira da telha
const WOODG := 2      # nogueira do punho
const SHELL := 8      # plástico vermelho dos cartuchos
const BRASS := 10     # latão (base dos cartuchos e gatilhos)
const BLUED := 11     # aço oxidado azulado (monobloco e canos)
const WOODCG := 12    # nogueira quadriculada do punho
const WOODCF := 13    # nogueira quadriculada da telha
const ENGR := 14      # fundo da gravação
const CHAMB := 15     # bases dos cartuchos nas câmaras (latão e a espoleta): o shader apaga com a arma vazia

const BS := 1.2                     # meia distância entre os canos
const BR := 1.18                    # raio do cano
const BX1 := 31.0                   # boca
const MX0 := 0.04                   # face da culatra do monobloco (encosta na caixa)
const MX1 := 7.6                    # frente do monobloco
const MW := 2.5                     # meia largura do monobloco
const MY0 := -1.45                  # fundo do monobloco
const MY1 := 1.42                   # topo do monobloco e da caixa
const RW := 2.55                    # meia largura da caixa
const UY0 := -3.4                   # fundo da caixa
const BAR_Y := -1.5                 # topo da barra (embaixo do monobloco)
const RX0 := -11.4                  # traseira do topo da caixa
const HX := 4.6                     # pino da dobradiça
const HY := -2.3
const HR := 1.1                     # raio da frente da barra em volta do pino
const FX0 := 6.4                    # telha: traseira
const FX1 := 18.6                   # telha: frente
const CX0 := 28.0                   # braçadeira da boca
const CX1 := 29.4
const RSX := -10.55                 # lâmina da alça
const FSX := 28.75                  # poste da massa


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
	sm.set_shader_parameter("eixo", Vector2((HY - oy) * 0.01, -(HX - ox) * 0.01))
	return sm

## a peça gira junto com os canos
static func moving(p: Part) -> Part:
	for i in p.m.size():
		p.m[i] = p.m[i] | MOV
	return p

## troca o material dos triângulos: f(centro, normal, código) -> código
static func paint(p: Part, f: Callable) -> Part:
	for i in p.m.size():
		var a := p.v[p.t[i * 3]]
		var b := p.v[p.t[i * 3 + 1]]
		var c := p.v[p.t[i * 3 + 2]]
		p.m[i] = int(f.call((a + b + c) / 3.0, (b - a).cross(c - a), p.m[i]))
	return p

# ---------------- punho ----------------
const GY0 := -2.0                   # topo do punho (dentro da caixa)
const GY1 := -11.2                  # fundo (em cima da tampa)
const GTAN := 0.42                  # inclinação do punho (23 graus)
const GXA := -7.35                  # eixo do punho na altura GY0
static func _gax(y: float) -> float:
	return GXA + (y - GY0) * GTAN

## frente: um apoio leve entre o médio e o anelar, pé alargado
static func _gf(y: float) -> float:
	var x := _gax(y) + 2.0 + 0.16 * exp(-pow((y + 6.2) / 0.45, 2.0))
	return x + smoothstep(-10.3, -11.2, y) * 0.22

## costas: barriga da palma e o pé alargado
static func _gb(y: float) -> float:
	var x := _gax(y) - 2.25
	x -= 0.32 * exp(-pow((y + 7.4) / 1.8, 2.0))
	return x - smoothstep(-10.3, -11.2, y) * 0.25

static func _gw(y: float) -> float:
	return 1.38 + 0.12 * exp(-pow((y + 7.4) / 2.3, 2.0)) + smoothstep(-10.3, -11.2, y) * 0.1

## seção do punho (x, s): frente e costas arredondadas, lados quase retos
func gsec(xf: float, xb: float, b: float, n := 28) -> PackedVector2Array:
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

## punho de nogueira: quadriculado dos lados, tampa niquelada embaixo e o aro da fiel atrás dela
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
	for st in [[0.03, GY1 - 0.05], [0.08, GY1 - 0.42], [0.28, GY1 - 0.55]]:
		var d: float = st[0]
		secs.append(gsec(_gf(GY1) - d, _gb(GY1) + d, _gw(GY1) - d))
		ys.append(st[1])
	var gm := func(c: Vector3, nr: Vector3) -> int:
		var nn := nr.normalized()
		if c.y < GY1 - 0.02:
			return RECV
		if c.y < -4.3 and c.y > -10.1 and absf(nn.z) > 0.6:
			return WOODCG
		return WOODG
	var p := ring_loft(secs, ys, gm, RECV)
	# aro da fiel: argola em pé atrás da tampa, presa num olhal
	var lp := PackedVector2Array()
	for k in 10:
		var a := TAU * float(k) / 10.0
		lp.append(Vector2(0.12 * cos(a), 0.5 + 0.12 * sin(a)))
	var rc := Vector2(_gb(GY1) + 0.75, GY1 - 1.05)
	p.add(lathe(lp, 18, BRIGHT, [], true).xf(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(rc.x, rc.y, 0))))
	p.add(prism(rrect(rc.x - 0.25, rc.y + 0.4, rc.x + 0.25, GY1 - 0.4, 0.1, 2), -0.22, 0.22, 0.05, RECV, 1))
	return p

# ---------------- caixa ----------------
## caixa niquelada: topo reto da culatra até atrás, traseira curva descendo por cima da mão, fundo reto e a barra
## embaixo do monobloco com a frente redonda em volta do pino; gravação dos dois lados
func receiver() -> Part:
	var P := PackedVector2Array()
	P.append(Vector2(0.0, MY1))
	P.append(Vector2(RX0, MY1))
	for q in [Vector2(RX0 - 0.55, 1.2), Vector2(RX0 - 0.9, 0.7), Vector2(RX0 - 1.05, 0.0), Vector2(RX0 - 1.0, -0.8), Vector2(RX0 - 0.75, -1.5),
			Vector2(RX0 - 0.3, -2.15), Vector2(_gb(-2.6) + 0.15, -2.6), Vector2(_gb(-3.2) + 0.5, UY0)]:
		P.append(q)
	P.append(Vector2(HX, UY0))
	for k in range(1, 9):
		var a := -PI * 0.5 + PI * 0.74 * float(k) / 8.0
		P.append(Vector2(HX + cos(a) * HR, HY + sin(a) * HR))
	P.append(Vector2(HX + 0.6, BAR_Y))
	P.append(Vector2(0.0, BAR_Y))
	var body := prism(fillet(P, 0.3, 2), -RW, RW, 0.3, RECV, 3)
	var cuts := []
	var lines := [
		# moldura de cantos chanfrados
		[Vector2(-9.0, 0.85), Vector2(-1.4, 0.85)], [Vector2(-1.4, 0.85), Vector2(-0.8, 0.25)], [Vector2(-0.8, 0.25), Vector2(-0.8, -2.2)],
		[Vector2(-0.8, -2.2), Vector2(-1.4, -2.8)], [Vector2(-1.4, -2.8), Vector2(-9.0, -2.8)], [Vector2(-9.0, -2.8), Vector2(-9.6, -2.2)],
		[Vector2(-9.6, -2.2), Vector2(-9.6, 0.25)], [Vector2(-9.6, 0.25), Vector2(-9.0, 0.85)],
		# losango no meio
		[Vector2(-5.2, 0.2), Vector2(-3.6, -0.97)], [Vector2(-3.6, -0.97), Vector2(-5.2, -2.14)], [Vector2(-5.2, -2.14), Vector2(-6.8, -0.97)],
		[Vector2(-6.8, -0.97), Vector2(-5.2, 0.2)],
		# divisas dos dois lados do losango
		[Vector2(-8.7, 0.05), Vector2(-7.7, -0.97)], [Vector2(-7.7, -0.97), Vector2(-8.7, -1.99)],
		[Vector2(-1.7, 0.05), Vector2(-2.7, -0.97)], [Vector2(-2.7, -0.97), Vector2(-1.7, -1.99)]]
	for sd in [1.0, -1.0]:
		for ln in lines:
			var a: Vector2 = ln[0]
			var b: Vector2 = ln[1]
			cuts.append(capsule3(Vector3(a.x, a.y, RW * sd), Vector3(b.x, b.y, RW * sd), 0.07, ENGR, 3))
	var p := await csg([body], cuts, "caixa")
	# botão polido no meio do losango e o pino da dobradiça (tampa polida dos dois lados, fenda na direita)
	p.add(pin(-5.2, -0.97, 0.3, -RW - 0.05, RW + 0.05, BRIGHT, 18))
	p.add(pin(HX, HY, 0.6, -RW - 0.07, RW + 0.07, BRIGHT, 24))
	p.add(prism(rrect(HX - 0.44, HY - 0.055, HX + 0.44, HY + 0.055, 0.03, 1), RW + 0.04, RW + 0.085, 0.0, DARK))
	return p

## guarda-mato niquelado, dois gatilhos dourados (o da frente dispara o cano direito), alavanca de abrir em gancho na
## frente do guarda-mato e o pino dos gatilhos
func trigger_group() -> Part:
	var p := Part.new()
	var go := prism(fillet(_pv([Vector2(-7.4, UY0 + 0.15), Vector2(-0.4, UY0 + 0.15), Vector2(-0.4, -5.3), Vector2(-1.5, -6.75), Vector2(-6.1, -6.75),
		Vector2(-7.4, -5.5)]), 0.45, 3), -0.48, 0.48, 0.14, RECV, 2)
	var gi := prism(fillet(_pv([Vector2(-6.75, UY0 - 0.3), Vector2(-1.05, UY0 - 0.3), Vector2(-1.05, -5.2), Vector2(-1.85, -6.15), Vector2(-5.85, -6.15),
		Vector2(-6.75, -5.4)]), 0.3, 3), -1.0, 1.0, 0.0, RECV)
	p.add(await csg([go], [gi], "guarda-mato"))
	for xc in [-2.35, -4.25]:
		p.add(prism(_pv([Vector2(xc + 0.28, UY0 + 0.2), Vector2(xc + 0.28, UY0 - 0.5), Vector2(xc + 0.12, -4.75), Vector2(xc - 0.12, -5.3),
			Vector2(xc - 0.48, -5.62), Vector2(xc - 0.6, -5.5), Vector2(xc - 0.33, -5.1), Vector2(xc - 0.24, -4.6), Vector2(xc - 0.24, UY0 + 0.2)]),
			-0.2, 0.2, 0.05, BRASS, 1))
	p.add(prism(fillet(_pv([Vector2(-0.9, UY0 + 0.1), Vector2(0.4, UY0 + 0.1), Vector2(1.0, -4.1), Vector2(1.95, -5.85), Vector2(1.8, -6.55),
		Vector2(1.25, -6.45), Vector2(0.35, -4.95), Vector2(-0.7, -4.6)]), 0.2, 2), -0.42, 0.42, 0.08, BLK, 1))
	p.add(pin(-0.2, -3.9, 0.24, -0.5, 0.5, BRIGHT, 14))
	p.add(pin(-3.3, -2.6, 0.2, -RW - 0.04, RW + 0.04, STEEL, 12))
	return p

# ---------------- canos ----------------
## monobloco (gira): câmaras com as bases de latão dos cartuchos e as espoletas na face da culatra, gancho embaixo
func monobloc() -> Part:
	var p := prism(rr4(-MW, MY0, MW, MY1, 0.85, 1.1, 4), MX0, MX1, 0.18, BLUED, 2, FRONT)
	for sd in [1.0, -1.0]:
		var at := Transform3D(Basis(), Vector3(0, 0, BS * sd))
		p.add(lathe(_pv([Vector2(MX0 - 0.025, 0), Vector2(MX0 - 0.025, 1.02), Vector2(MX0 + 0.05, 1.02), Vector2(MX0 + 0.05, 0)]), 28, CHAMB,
			[false, true, false]).xf(at))
		p.add(lathe(_pv([Vector2(MX0 - 0.035, 0), Vector2(MX0 - 0.035, 0.27), Vector2(MX0 + 0.05, 0.27), Vector2(MX0 + 0.05, 0)]), 16, CHAMB).xf(at))
	p.add(prism(_pv([Vector2(MX0 + 0.3, MY0 + 0.1), Vector2(4.2, MY0 + 0.1), Vector2(4.6, -2.0), Vector2(4.0, -2.9), Vector2(0.8, -2.9),
		Vector2(MX0 + 0.3, -2.4)]), -1.0, 1.0, 0.1, BLUED, 1))
	return moving(p)

## canos oxidados (boca com chanfro e o furo escuro) e as faixas de cima (onde corre a mira) e de baixo
func barrels() -> Part:
	var p := Part.new()
	for sd in [1.0, -1.0]:
		var b := lathe(_pv([Vector2(MX1 - 0.4, 0), Vector2(MX1 - 0.4, BR), Vector2(BX1 - 0.12, BR), Vector2(BX1, BR - 0.1), Vector2(BX1, 0.92),
			Vector2(BX1 - 2.6, 0.92), Vector2(BX1 - 2.6, 0)]), 28, BLUED, [false, false, true, true, false, false], false,
			[BLUED, BLUED, BLUED, BLUED, DARK, DARK])
		p.add(b.xf(Transform3D(Basis(), Vector3(0, 0, BS * sd))))
	p.add(prism(_pv([Vector2(-0.62, 0.5), Vector2(0.62, 0.5), Vector2(0.8, 1.18), Vector2(0.58, 1.47), Vector2(-0.58, 1.47), Vector2(-0.8, 1.18)]),
		MX1 - 0.3, CX0 + 0.2, 0.03, BLUED, 1, FRONT))
	p.add(prism(_pv([Vector2(-0.62, -0.5), Vector2(0.62, -0.5), Vector2(0.75, -1.1), Vector2(0.48, -1.34), Vector2(-0.48, -1.34), Vector2(-0.75, -1.1)]),
		MX1 - 0.3, CX0 + 0.2, 0.03, BLUED, 1, FRONT))
	return moving(p)

## braçadeira preta na boca, abraçando os dois canos
func collar() -> Part:
	return moving(prism(rr4(-(BS + BR + 0.22), -(BR + 0.2), BS + BR + 0.22, BR + 0.3, 1.25, 1.25, 4), CX0, CX1, 0.12, BLK, 2, FRONT))

## telha de nogueira (gira): fundo redondo, ponta com a borda caída, quadriculado dos lados, ferragem niquelada atrás
## (encosta na barra) e o retém polido embaixo, na frente
func forend() -> Part:
	var xs := [FX0, FX0 + 0.35, FX0 + 1.1, FX1 - 2.4, FX1 - 1.0, FX1 - 0.35, FX1]
	var dims := [[2.2, -2.55], [2.5, -2.9], [2.62, -3.02], [2.62, -3.05], [2.68, -3.2], [2.52, -3.0], [2.15, -2.55]]
	var secs := []
	for d in dims:
		secs.append(rr4(-float(d[0]), float(d[1]), float(d[0]), -0.2, 1.35, 0.22, 5))
	var p := loft(secs, xs, WOODF, [true, false, false, false, false, true])
	paint(p, func(c: Vector3, n: Vector3, code: int) -> int:
		var nn := n.normalized()
		return WOODCF if (absf(nn.z) > 0.6 and c.x > FX0 + 1.6 and c.x < FX1 - 1.8 and c.y < -0.75 and c.y > -2.45) else code)
	p.add(loft([rr4(-2.3, -2.6, 2.3, -0.25, 1.2, 0.2, 5), rr4(-2.3, -2.6, 2.3, -0.25, 1.2, 0.2, 5)], [5.95, FX0 + 0.05], RECV, [true]))
	p.add(prism(rrect(FX1 - 2.6, -0.42, FX1 - 1.0, 0.42, 0.25, 3), -3.22, -2.85, 0.06, BRIGHT, 1, TOP))
	return moving(p)

# ---------------- trilho e miras ----------------
## trilho curto em cima da caixa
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

## alça: base na traseira da caixa e a lâmina com o entalhe em U; deita para a frente (fica embaixo da holográfica)
func rear_sight(folded: bool) -> Part:
	var b0 := MY1 - 0.05
	var bt := MY1 + 0.48
	var p := prism(fillet(_pv([Vector2(-11.25, b0), Vector2(-9.85, b0), Vector2(-9.85, bt - 0.12), Vector2(-10.0, bt), Vector2(-11.1, bt),
		Vector2(-11.25, bt - 0.12)]), 0.1, 1), -0.95, 0.95, 0.08, BLK, 1)
	p.add(screw(Vector3(-10.0 - 0.55, b0 + 0.24, 0.95), Vector3(-10.55, b0 + 0.24, 1.15), 0.2, STEEL, 6))
	var pv := Vector2(RSX + 0.2, bt)
	var bl := Part.new()
	var notch := PackedVector2Array([Vector2(-0.88, bt - 0.05), Vector2(0.88, bt - 0.05), Vector2(0.88, SIGHT_Y - 0.06), Vector2(0.82, SIGHT_Y),
		Vector2(0.19, SIGHT_Y)])
	for k in 9:
		var a := lerpf(0.0, -PI, float(k) / 8.0)
		notch.append(Vector2(cos(a) * 0.17, SIGHT_Y - 0.2 + sin(a) * 0.17))
	notch.append_array(PackedVector2Array([Vector2(-0.19, SIGHT_Y), Vector2(-0.82, SIGHT_Y), Vector2(-0.88, SIGHT_Y - 0.06)]))
	bl.add(prism(notch, RSX - 0.18, RSX + 0.18, 0.03, BLK, 1, FRONT))
	bl.add(pin(pv.x, pv.y, 0.12, -0.9, 0.9, STEEL))
	if folded:
		bl.xf(about_s(pv, -PI * 0.5))
	p.add(bl)
	return p

## massa: base na braçadeira e o poste afinando com o ponto vermelho perto da ponta; deita para trás (gira com os canos)
func front_sight(folded: bool) -> Part:
	var p := prism(fillet(_pv([Vector2(CX0 + 0.15, 1.2), Vector2(CX1 - 0.15, 1.2), Vector2(CX1 - 0.15, 1.75), Vector2(CX1 - 0.4, 1.95),
		Vector2(CX0 + 0.4, 1.95), Vector2(CX0 + 0.15, 1.75)]), 0.12, 2), -0.62, 0.62, 0.06, BLK, 1)
	var pv := Vector2(FSX, 1.95)
	var tw := Part.new()
	tw.add(prism(_pv([Vector2(-0.26, 1.85), Vector2(0.26, 1.85), Vector2(0.11, SIGHT_Y + 0.06), Vector2(-0.11, SIGHT_Y + 0.06)]), FSX - 0.15, FSX + 0.15,
		0.0, BLK, 1, FRONT))
	if not folded:
		# deitada, o ponto ficaria virado para cima, aparecendo na janela da holográfica
		tw.add(lathe(_pv([Vector2(FSX - 0.17, 0), Vector2(FSX - 0.17, 0.085), Vector2(FSX + 0.1, 0.085), Vector2(FSX + 0.1, 0)]), 14, GLOW).xf(
			Transform3D(Basis(), Vector3(0, SIGHT_Y - 0.1, 0))))
	tw.add(pin(pv.x, pv.y, 0.14, -0.66, 0.66, STEEL))
	if folded:
		tw.xf(about_s(pv, PI * 0.5))
	p.add(tw)
	return moving(p)

## cartucho de calibre 12 (na mão esquerda durante a recarga): base de latão com a espoleta, corpo de plástico
## vermelho e a ponta dobrada; a origem fica onde o polegar e o indicador seguram, logo à frente do aro
func cartucho() -> Part:
	var p := lathe(_pv([Vector2(-0.6, 0), Vector2(-0.6, 1.11), Vector2(-0.45, 1.11), Vector2(-0.4, 1.05), Vector2(1.1, 1.05),
		Vector2(1.1, 1.03), Vector2(5.9, 1.03), Vector2(6.15, 0.85), Vector2(6.2, 0)]), 20, SHELL, [false, true, true, false, true, false, true],
		false, [BRASS, BRASS, BRASS, BRASS, SHELL, SHELL, SHELL, SHELL])
	p.add(lathe(_pv([Vector2(-0.61, 0), Vector2(-0.61, 0.27), Vector2(-0.59, 0.27)]), 12, BRIGHT))
	return p


func _run() -> void:
	await process_frame
	ox = X0
	oy = 0.0
	var t0 := Time.get_ticks_msec()
	var common := Part.new()
	common.add(await receiver())
	common.add(await trigger_group())
	common.add(grip())
	common.add(monobloc())
	common.add(barrels())
	common.add(collar())
	common.add(forend())
	print("peças prontas em ", Time.get_ticks_msec() - t0, " ms")
	var up := Part.new()
	up.add(common)
	up.add(rail(-8.6, -0.8))
	up.add(rear_sight(false))
	up.add(front_sight(false))
	# com a holográfica: as duas miras deitam
	var fo := Part.new()
	fo.add(common)
	fo.add(rail(-8.6, -0.8))
	fo.add(rear_sight(true))
	fo.add(front_sight(true))
	var mat := material()
	if OS.get_cmdline_user_args().has("--sem-miras"):
		# lendária com mira especial (scripts/gun_skin.gd): a mesma arma sem a alça e a massa, em <OUT>_s.res, e sem o
		# trilho curto também (de trás, colado no olho, ele parecia uma alça); com a holográfica, <OUT>_sf.res com o trilho.
		# Antes confere se o gerador ainda faz o mesmo modelo que está salvo
		var ref_sm: ArrayMesh = load(OUT)
		var up_sm: ArrayMesh = await finish(up, mat, 20.0, 0.35)
		var sm_sm: ArrayMesh = await finish(common, mat, 20.0, 0.35)
		print("SEM MIRAS ", OUT, " vértices ", up_sm.surface_get_array_len(0), " / salvo ", ref_sm.surface_get_array_len(0),
			" aabb igual ", up_sm.get_aabb().is_equal_approx(ref_sm.get_aabb()), " -> sem miras ", sm_sm.surface_get_array_len(0))
		ResourceSaver.save(sm_sm, OUT.replace(".res", "_s.res"), ResourceSaver.FLAG_COMPRESS)
		var sf_sm := Part.new()
		sf_sm.add(common)
		sf_sm.add(rail(-8.6, -0.8))
		ResourceSaver.save(await finish(sf_sm, mat, 20.0, 0.35), OUT.replace(".res", "_sf.res"), ResourceSaver.FLAG_COMPRESS)
		quit()
		return
	var m1: ArrayMesh = await finish(up, mat, 20.0, 0.35)
	var m2: ArrayMesh = await finish(fo, mat, 20.0, 0.35)
	ResourceSaver.save(m1, OUT, ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(m2, OUT_F, ResourceSaver.FLAG_COMPRESS)
	var m3: ArrayMesh = await finish(cartucho(), mat, 20.0, 0.35)
	ResourceSaver.save(m3, OUT_C, ResourceSaver.FLAG_COMPRESS)
	var gy := -7.0
	print("Serrada pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	print("  G=[%.2f, %.1f] GA=[%.2f, -4.4, %.2f, -11.0] SR=[%.2f, %.2f] SF=[%.2f, %.2f] M=[%.2f, 0.0] HG=[%.2f, %.2f, -1.1, 2.35] AH=[%.2f, %.2f]" % [
		_gax(gy) - X0, gy, _gax(-4.4) - X0, _gax(-11.0) - X0, RSX - X0, SIGHT_Y - 0.1, FSX - X0, SIGHT_Y - 0.1, BX1 - X0, FX0 + 0.9 - X0,
		FX1 - 0.9 - X0, HX - X0, HY])
	quit()
