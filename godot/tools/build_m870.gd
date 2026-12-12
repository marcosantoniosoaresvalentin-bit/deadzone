## Monta a M870 do Deadzone: escopeta de bomba fictícia (desenho próprio, não copia arma real nem de jogo), feita só
## com código, peça por peça: caixa em cerakote bronze queimado com o friso dos dois lados, a janela de ejeção (o
## ferrolho polido aparece nela) e a boca de carregar embaixo; placa do gatilho e guarda-mato de alumínio preto, trava
## atravessada com o anel vermelho e o retém da ação na esquerda; punho cinza-lobo com o rabo de castor, o apoio do dedo
## médio embaixo do guarda-mato e a tampa preta; coronha fixa com a janela grande, o apoio de bochecha áspero, a fenda
## da bandoleira e a soleira de borracha em sanfona; cano com a faixa ventilada em cima e o choke de oito faces com três
## respiros; tubo do carregador com a porca, a tampa estriada e o olhal; braçadeira ligando o cano e o tubo; telha
## (bomba) com as beiradas que seguram a mão, sete sulcos em V de cada lado e o fundo áspero; suporte lateral com
## quatro cartuchos vermelhos de base de latão; trilho na caixa e miras próprias (alça de anel grosso com orelhas e
## massa de poste com orelhas e ponto amarelo), que deitam quando há a holográfica.
##   godot --headless --path . -s res://tools/build_m870.gd [-- --no-ao]
## Saída: assets/weapons/m870dz.res (miras em pé) e m870dz_f.res (miras deitadas).
## Desenho em cm: x para a frente (0 = traseira da caixa), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem no eixo do cano em x = X0 (frente da caixa).
## A telha, as barras de ação e o ferrolho levam COLOR.a = 0 (MOV): o shader (assets/weapons/m870dz.gdshader) os
## empurra para trás com "bomba" (m) quando a arma é bombeada.
extends "res://tools/dz_kit.gd"

const X0 := 22.0
const SIGHT_Y := 4.7                # linha de mira (centro do anel da alça e ponto amarelo da massa) acima do eixo do cano
const RT := 3.0                     # topo dos dentes do trilho
const OUT := "res://assets/weapons/m870dz.res"
const OUT_F := "res://assets/weapons/m870dz_f.res"
const SHADER_M := "res://assets/weapons/m870dz.gdshader"

const RECV := 0       # cerakote bronze queimado (caixa)
const SHELL := 8      # plástico vermelho dos cartuchos (e o anel da trava)
const BRASS := 10     # latão da base dos cartuchos

const RW := 1.75                    # meia largura da caixa
const UY0 := -4.4                   # fundo da caixa
const UY1 := 2.1                    # topo da caixa
const UX1 := 22.0                   # frente da caixa
const MY := -2.75                   # eixo do tubo do carregador
const MR := 1.25                    # raio do tubo
const BR := 1.18                    # raio do cano
const PX0 := 31.0                   # telha (para a frente): traseira
const PX1 := 49.5                   # telha: frente
const PW := 2.4                     # meia largura da telha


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

## a peça anda junto com a telha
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

# ---------------- caixa ----------------
## caixa: janela de ejeção na direita (fundo escuro; o ferrolho é outra peça), boca de carregar embaixo com o elevador
## de aço no fundo, friso comprido dos dois lados e os rebaixos de alívio
func receiver() -> Part:
	var body := prism(_pv([Vector2(0.0, UY0), Vector2(UX1 - 0.5, UY0), Vector2(UX1, UY0 + 0.5), Vector2(UX1, UY1 - 0.3), Vector2(UX1 - 0.3, UY1),
		Vector2(0.0, UY1)]), -RW, RW, 0.25, RECV, 2)
	var cuts := []
	cuts.append(recess(rrect(9.0, -0.95, 17.4, 1.45, 0.3, 3), RW, 0.3, DARK, RECV, 0.06))
	cuts.append(stack(rrect(12.9, -1.15, 20.7, 1.15, 0.45, 3), [[0.0, -3.05, false], [0.0, UY0 + 0.08, false], [0.06, UY0 + 0.02, true],
		[0.06, UY0 - 1.5, false]], RECV, TOP, STEEL, -2))
	for sd in [1.0, -1.0]:
		cuts.append(capsule(1.0, 21.3, 0.15, -1.6, (RW + 0.07) * sd, RECV, 4))
		var r := recess(rrect(1.5, -3.95, 8.4, -2.25, 0.45, 3), RW, RW - 0.13, RECV, RECV, 0.05)
		cuts.append(r.xf(mirror_s()) if sd < 0.0 else r)
	cuts.append(recess(rrect(13.4, -3.95, 21.0, -2.25, 0.45, 3), RW, RW - 0.13, RECV, RECV, 0.05))
	return await csg([body], cuts, "caixa")

## ferrolho polido na janela de ejeção, com o sulco do extrator (anda com a telha)
func bolt() -> Part:
	var b := prism(rrect(9.1, -0.82, 16.9, 1.32, 0.18, 2), 0.32, RW - 0.27, 0.06, BRIGHT, 1)
	return moving(await csg([b], [capsule(9.7, 16.3, 0.13, 0.78, RW - 0.27, DARK, 4)], "ferrolho"))

## placa do gatilho e guarda-mato (alumínio preto), gatilho curvo, trava atravessada (anel vermelho na esquerda),
## retém da ação na esquerda e os pinos da placa
func trigger_group() -> Part:
	var p := Part.new()
	p.add(prism(fillet(_pv([Vector2(0.0, UY0 + 0.2), Vector2(12.9, UY0 + 0.2), Vector2(12.9, -5.0), Vector2(12.4, -5.2), Vector2(0.0, -5.2)]), 0.25, 2),
		-1.45, 1.45, 0.12, BLK, 2))
	var go := prism(fillet(_pv([Vector2(4.1, -5.0), Vector2(12.9, -5.0), Vector2(12.9, -6.3), Vector2(12.1, -7.7), Vector2(5.7, -7.7), Vector2(4.1, -6.6)]),
		0.5, 3), -0.62, 0.62, 0.15, BLK, 2)
	var gi := prism(fillet(_pv([Vector2(4.85, -5.05), Vector2(12.15, -5.05), Vector2(12.15, -6.1), Vector2(11.55, -7.05), Vector2(6.05, -7.05),
		Vector2(4.85, -6.3)]), 0.35, 3), -1.0, 1.0, 0.0, BLK)
	p.add(await csg([go], [gi], "guarda-mato"))
	p.add(prism(_pv([Vector2(8.55, -4.9), Vector2(9.15, -4.9), Vector2(9.0, -5.6), Vector2(8.75, -6.3), Vector2(8.3, -6.75), Vector2(8.15, -6.6),
		Vector2(8.45, -6.0), Vector2(8.55, -5.5)]), -0.24, 0.24, 0.05, STEEL, 1))
	p.add(pin(3.4, -4.72, 0.36, -1.66, 1.62, BLK, 16))
	p.add(pin(3.4, -4.72, 0.375, -1.6, -1.47, SHELL, 16))
	p.add(prism(fillet(_pv([Vector2(13.0, -4.25), Vector2(14.3, -4.25), Vector2(14.3, -4.75), Vector2(13.4, -5.45), Vector2(13.0, -5.1)]), 0.12, 1),
		-RW - 0.22, -RW + 0.1, 0.04, BLK, 1))
	for xp in [1.9, 11.8]:
		p.add(pin(xp, -3.55, 0.22, -RW - 0.06, RW + 0.06, STEEL, 12))
	return p

# ---------------- punho e coronha ----------------
const GY0 := -4.6                   # topo do punho (dentro da placa do gatilho)
const GY1 := -12.6                  # fundo
const GTAN := 0.325                 # inclinação do punho (18 graus)
static func _gax(y: float) -> float:
	return 2.6 + (y - GY0) * GTAN

## frente: apoio do dedo médio logo abaixo do guarda-mato, saliência entre o anelar e o mindinho, pé alargado
static func _gf(y: float) -> float:
	var x := _gax(y) + 2.05 + 0.28 * exp(-pow((y + 8.05) / 0.45, 2.0)) + 0.12 * exp(-pow((y + 9.9) / 0.5, 2.0))
	return x + smoothstep(-11.7, -12.5, y) * 0.18

## costas: rabo de castor em cima (cobre a mão) e barriga da palma
static func _gb(y: float) -> float:
	var x := _gax(y) - 2.3
	x -= 0.7 * smoothstep(-6.4, -5.0, y)
	x -= 0.35 * exp(-pow((y + 8.7) / 1.9, 2.0))
	return x - smoothstep(-11.7, -12.5, y) * 0.2

static func _gw(y: float) -> float:
	return 1.42 + 0.12 * exp(-pow((y + 8.7) / 2.3, 2.0)) + smoothstep(-11.7, -12.5, y) * 0.1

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

## punho de polímero cinza-lobo com os lados ásperos e a tampa preta embaixo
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
		if c.y < -5.6 and c.y > -11.8 and absf(nn.z) > 0.55:
			return STIPP
		return POLY
	return ring_loft(secs, ys, gm, BLK)

## coronha fixa (polímero cinza-lobo): janela grande, fenda da bandoleira atrás, apoio de bochecha áspero, espaçador
## preto e soleira de borracha em sanfona
const SBX := -23.0
func stock() -> Part:
	var outer := _pv([Vector2(0.2, UY1 - 0.05), Vector2(-3.0, 2.15), Vector2(-21.4, 2.55), Vector2(-22.5, 2.42), Vector2(SBX, 1.95), Vector2(SBX, -10.4),
		Vector2(-22.55, -11.0), Vector2(-21.3, -11.15), Vector2(-0.7, -5.5), Vector2(0.2, -4.6)])
	var body := prism(fillet(outer, 0.45, 3), -1.62, 1.62, 0.4, POLY, 3)
	var cuts := []
	cuts.append(prism(fillet(_pv([Vector2(-3.9, -2.5), Vector2(-6.3, 0.05), Vector2(-19.4, 0.05), Vector2(-19.4, -8.1), Vector2(-6.6, -5.35)]), 1.0, 4),
		-3.0, 3.0, 0.0, POLY))
	cuts.append(prism(rrect(-22.2, -9.4, -21.0, -6.6, 0.5, 3), -3.0, 3.0, 0.0, POLY))
	var p := await csg([body], cuts, "coronha")
	p.add(prism(rrect(-17.8, 0.55, -7.2, 2.05, 0.55, 3), -1.76, 1.76, 0.14, STIPP, 2))
	var sec := rr4(-1.66, -11.2, 1.66, 2.62, 0.7, 0.7, 4)
	p.add(prism(sec, SBX + 0.05, SBX - 0.3, 0.05, BLK, 1, FRONT))
	var rings := [[0.0, SBX - 0.25, false], [0.07, SBX - 0.5, true], [0.07, SBX - 0.95, false], [-0.1, SBX - 1.05, true], [0.07, SBX - 1.15, true],
		[0.07, SBX - 1.6, false], [-0.1, SBX - 1.7, true], [0.05, SBX - 1.8, true], [-0.04, SBX - 2.0, false], [-0.28, SBX - 2.1, true]]
	p.add(stack(sec, rings, RUBBER, FRONT))
	return p

# ---------------- cano, tubo e telha ----------------
## cano de aço: mais grosso na saída da caixa, ponta escura (o furo do choke)
func barrel() -> Part:
	return lathe(_pv([Vector2(21.0, 0), Vector2(21.0, 1.5), Vector2(23.3, 1.5), Vector2(23.5, 1.4), Vector2(24.3, BR), Vector2(65.2, BR), Vector2(65.2, 0)]),
		28, STEEL, [false, false, true, false, false, false], false, [STEEL, STEEL, STEEL, STEEL, STEEL, DARK])

## choke de oito faces (alumínio preto) com três respiros inclinados em cima
const CZ0 := 64.6
const CZ1 := 69.0
func choke() -> Part:
	var body := lathe(_pv([Vector2(CZ0, 0), Vector2(CZ0, 1.28), Vector2(CZ0 + 0.3, 1.5), Vector2(CZ1 - 0.35, 1.5), Vector2(CZ1, 1.28), Vector2(CZ1, 0)]), 8, BLK,
		[false, true, false, true, false]).xf(Transform3D(Basis(Vector3(1, 0, 0), PI / 8.0), Vector3.ZERO))
	var cuts := [lathe(_pv([Vector2(CZ0 - 1.0, 0), Vector2(CZ0 - 1.0, 0.92), Vector2(CZ1 + 1.0, 0.92), Vector2(CZ1 + 1.0, 0)]), 20, DARK)]
	for k in 3:
		var xc := CZ0 + 1.25 + 1.05 * float(k)
		cuts.append(prism(_pv([Vector2(xc - 0.22, 0.2), Vector2(xc + 0.22, 0.2), Vector2(xc + 0.62, 2.5), Vector2(xc + 0.18, 2.5)]), -0.48, 0.48, 0.0, DARK))
	return await csg([body], cuts, "choke")

## faixa ventilada em cima do cano (pezinhos com vãos entre eles)
func rib() -> Part:
	var p := prism(_pv([Vector2(-0.5, 1.92), Vector2(0.5, 1.92), Vector2(0.5, 2.12), Vector2(0.4, 2.22), Vector2(-0.4, 2.22), Vector2(-0.5, 2.12)]),
		24.6, 62.4, 0.04, BLK, 1, FRONT)
	var x := 25.0
	while x < 62.0:
		p.add(prism(rrect(x, 0.95, x + 0.7, 1.96, 0.12, 2), -0.3, 0.3, 0.04, BLK, 1))
		x += 3.4
	return p

## tubo do carregador (aço), porca na frente da caixa, tampa estriada com a ponta redonda e o olhal da bandoleira
func mag_tube() -> Part:
	var up := Transform3D(Basis(), Vector3(0, MY, 0))
	var p := lathe(_pv([Vector2(20.9, 0), Vector2(20.9, MR), Vector2(60.6, MR), Vector2(60.6, 0)]), 24, STEEL).xf(up)
	p.add(prism(circle(1.52, 6, Vector2(0, MY)), UX1 - 0.15, UX1 + 0.8, 0.06, BLK, 1, FRONT))
	p.add(prism(gear(0.0, MY, 1.45, 14, 0.09), 60.3, 62.5, 0.12, BLK, 2, FRONT))
	p.add(lathe(_pv([Vector2(62.4, 0), Vector2(62.4, 1.36), Vector2(62.9, 1.25), Vector2(63.3, 0.9), Vector2(63.45, 0.4), Vector2(63.45, 0)]), 24, BLK,
		[false, false, true, false, false]).xf(up))
	var lp := PackedVector2Array()
	for k in 10:
		var a := TAU * float(k) / 10.0
		lp.append(Vector2(0.17 * cos(a), 0.62 + 0.17 * sin(a)))
	p.add(lathe(lp, 16, STEEL, [], true).xf(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(61.4, MY - 1.95, 0))))
	return p

## braçadeira ligando o cano e o tubo, com um parafuso de cada lado
func clamp_band() -> Part:
	var sec := PackedVector2Array()
	var rr := 1.55
	for k in 13:
		var a := PI * float(k) / 12.0
		sec.append(Vector2(cos(a) * rr, sin(a) * rr))
	for k in 13:
		var a := PI + PI * float(k) / 12.0
		sec.append(Vector2(cos(a) * rr, MY + sin(a) * rr))
	var p := prism(sec, 56.4, 58.5, 0.15, BLK, 2, FRONT)
	for sd in [1.0, -1.0]:
		p.add(screw(Vector3(57.45, MY * 0.5, (rr - 0.25) * sd), Vector3(57.45, MY * 0.5, (rr + 0.2) * sd), 0.34, STEEL, 6))
	return p

## seção da telha (s, y): corpo em volta do tubo, abas subindo dos lados do cano e o canal do cano em cima. drop
## abaixa o fundo (beiradas), grow engorda tudo. Sempre o mesmo número de pontos, anti-horário.
func pump_sec(drop: float, grow: float) -> PackedVector2Array:
	var W := PW + grow
	var yb := MY - 2.25 - drop
	var top := -0.15 + grow * 0.3
	var rc := 0.95
	var out := PackedVector2Array()
	for k in 6:
		var a := -PI * 0.5 + PI * 0.5 * float(k) / 5.0
		out.append(Vector2(W - rc + cos(a) * rc, yb + rc + sin(a) * rc))
	out.append(Vector2(W, -1.2))
	out.append(Vector2(W - 0.45, top))
	var rch := 1.42
	var sc := sqrt(rch * rch - top * top)
	var a0 := atan2(top, sc)
	var a1 := -PI - a0
	for k in 13:
		var a := lerpf(a0, a1, float(k) / 12.0)
		out.append(Vector2(cos(a) * rch, sin(a) * rch))
	out.append(Vector2(-(W - 0.45), top))
	out.append(Vector2(-W, -1.2))
	for k in 6:
		var a := PI + PI * 0.5 * float(k) / 5.0
		out.append(Vector2(-(W - rc) + cos(a) * rc, yb + rc + sin(a) * rc))
	return out

## telha (anda): beiradas atrás e na frente, sete sulcos em V de cada lado, fundo áspero; barras de ação dos dois lados
## do tubo entrando na caixa
func pump() -> Part:
	var xs := [PX0, PX0 + 0.15, PX0 + 0.9, PX0 + 1.6, PX1 - 1.9, PX1 - 1.1, PX1 - 0.2, PX1]
	var dg := [[0.3, -0.12], [0.45, 0.0], [0.45, 0.0], [0.0, -0.05], [0.0, -0.05], [0.85, 0.08], [0.85, 0.08], [0.7, -0.07]]
	var secs := []
	for i in xs.size():
		secs.append(pump_sec(float(dg[i][0]), float(dg[i][1])))
	var body := loft(secs, xs, POLY, [true, false, false, false, false, false, true])
	var cuts := []
	for k in 7:
		var xa := PX0 + 4.0 + 1.75 * float(k)
		var yc := MY - 0.15
		var chev := _pv([Vector2(xa, yc), Vector2(xa - 0.95, yc + 1.1), Vector2(xa - 1.35, yc + 1.1), Vector2(xa - 0.4, yc), Vector2(xa - 1.35, yc - 1.1),
			Vector2(xa - 0.95, yc - 1.1)])
		cuts.append(recess(chev, PW - 0.05, PW - 0.27, POLY, POLY, 0.05))
		cuts.append(recess(chev, PW - 0.05, PW - 0.27, POLY, POLY, 0.05).xf(mirror_s()))
	var p := await csg([body], cuts, "telha")
	paint(p, func(c: Vector3, n: Vector3, code: int) -> int:
		return STIPP if (n.normalized().y < -0.7 and c.x > PX0 + 1.8 and c.x < PX1 - 2.1) else code)
	for sd in [1.0, -1.0]:
		var bar := prism(rrect(12.5, MY - 0.3, PX0 + 1.0, MY + 0.3, 0.08, 1), MR + 0.02, MR + 0.2, 0.03, STEEL, 1)
		p.add(bar.xf(mirror_s()) if sd < 0.0 else bar)
	return moving(p)

# ---------------- suporte lateral com cartuchos ----------------
const SHX := [11.3, 13.85, 16.4, 18.95]
const SHS := -3.33                  # lado (s) do eixo dos cartuchos
const SHY := -5.65                  # ponta de baixo dos cartuchos

## cartucho em pé com a base de latão para cima: casco vermelho com a ponta dobrada, aro e espoleta
func shell(x: float, s: float, y0: float) -> Part:
	var prof := _pv([Vector2(0.12, 0), Vector2(0.0, 0.42), Vector2(0.05, 0.95), Vector2(0.28, 1.16), Vector2(5.3, 1.16), Vector2(5.3, 1.19),
		Vector2(6.48, 1.19), Vector2(6.5, 1.28), Vector2(6.7, 1.28), Vector2(6.76, 1.2), Vector2(6.76, 0.36), Vector2(6.8, 0.31), Vector2(6.8, 0)])
	var mats := [SHELL, SHELL, SHELL, SHELL, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRIGHT, BRIGHT]
	return lathe(prof, 18, SHELL, [false, false, false, false, true, false, true, false, true, false, false, false], false, mats).xf(
		Transform3D(Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), Vector3(x, y0, s)))

## placa na esquerda da caixa (dois parafusos), duas cintas recortadas em volta dos cartuchos e os quatro cartuchos
func saddle() -> Part:
	var p := prism(rrect(10.0, -3.7, 20.2, 0.95, 0.4, 3), -RW - 0.42, -RW + 0.05, 0.08, BLK, 1)
	for xs in [10.75, 19.45]:
		p.add(screw(Vector3(xs, -1.6, -RW - 0.36), Vector3(xs, -1.6, -RW - 0.56), 0.24, STEEL, 6))
	var R := 1.32
	var d := float(SHX[1]) - float(SHX[0])
	var al := acos(clampf(d * 0.5 / R, -1.0, 1.0))
	var outl := PackedVector2Array()
	outl.append(Vector2(float(SHX[0]) - R, -RW - 0.3))
	for i in SHX.size():
		var t0 := PI if i == 0 else PI + al
		var t1 := TAU if i == SHX.size() - 1 else TAU - al
		for k in range(0 if i == 0 else 1, 9):
			var t := lerpf(t0, t1, float(k) / 8.0)
			outl.append(Vector2(float(SHX[i]) + cos(t) * R, SHS + sin(t) * R))
	outl.append(Vector2(float(SHX[-1]) + R, -RW - 0.3))
	for yc in [-3.15, -1.0]:
		p.add(prism(outl, yc - 0.45, yc + 0.45, 0.08, BLK, 1, TOP))
	for xs in SHX:
		p.add(shell(float(xs), SHS, SHY))
	return p

# ---------------- trilho e miras ----------------
## trilho por cima da caixa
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

## alça de anel grosso (fantasma) com orelhas dos dois lados, presa no trilho; rebate para a frente
const RSX := 2.65
func rear_sight(folded: bool) -> Part:
	var b0 := RT - 0.05
	var p := prism(_pv([Vector2(0.9, b0), Vector2(4.4, b0), Vector2(4.4, b0 + 0.45), Vector2(4.0, b0 + 0.8), Vector2(1.3, b0 + 0.8), Vector2(0.9, b0 + 0.45)]),
		-1.25, 1.25, 0.1, BLK, 1)
	p.add(screw(Vector3(3.7, b0 + 0.35, 1.25), Vector3(3.7, b0 + 0.35, 1.55), 0.28, STEEL, 6))
	var pv := Vector2(3.15, b0 + 0.65)
	var tw := Part.new()
	tw.add(prism(_pv([Vector2(-1.15, b0 + 0.55), Vector2(1.15, b0 + 0.55), Vector2(1.15, b0 + 0.85), Vector2(0.42, SIGHT_Y - 0.62), Vector2(-0.42, SIGHT_Y - 0.62),
		Vector2(-1.15, b0 + 0.85)]), RSX - 0.2, RSX + 0.2, 0.04, BLK, 1, FRONT))
	tw.add(lathe(_pv([Vector2(RSX - 0.24, 0.42), Vector2(RSX - 0.24, 0.8), Vector2(RSX + 0.24, 0.8), Vector2(RSX + 0.24, 0.42)]), 32, BLK,
		[true, false, true, false], true).xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	for sd in [1.0, -1.0]:
		var ear := prism(fillet(_pv([Vector2(RSX - 0.55, b0 + 0.55), Vector2(RSX + 0.7, b0 + 0.55), Vector2(RSX + 0.45, SIGHT_Y + 0.55),
			Vector2(RSX - 0.25, SIGHT_Y + 0.72), Vector2(RSX - 0.55, SIGHT_Y + 0.5)]), 0.18, 2), 0.98, 1.2, 0.04, BLK, 1)
		tw.add(ear.xf(mirror_s()) if sd < 0.0 else ear)
	tw.add(pin(pv.x, pv.y, 0.2, -1.3, 1.3, STEEL))
	if folded:
		tw.xf(about_s(pv, -PI * 0.5))
	p.add(tw)
	return p

## massa: braçadeira no cano (na ponta da faixa ventilada) e a torre com o poste fino, as duas orelhas e o ponto
## amarelo atrás da ponta do poste; rebate para trás
const FSX := 63.3
func front_sight(folded: bool) -> Part:
	var p := prism(fillet(_pv([Vector2(62.2, 0.8), Vector2(64.35, 0.8), Vector2(64.35, 2.45), Vector2(64.0, 2.75), Vector2(62.55, 2.75), Vector2(62.2, 2.45)]),
		0.15, 2), -0.78, 0.78, 0.1, BLK, 2)
	p.add(screw(Vector3(63.45, 1.75, 0.7), Vector3(63.45, 1.75, 1.02), 0.24, STEEL, 6))
	var pv := Vector2(62.65, 2.6)
	var tw := Part.new()
	tw.add(prism(_pv([Vector2(-0.2, 2.55), Vector2(0.2, 2.55), Vector2(0.1, SIGHT_Y + 0.14), Vector2(-0.1, SIGHT_Y + 0.14)]), FSX - 0.16, FSX + 0.16, 0.0,
		BLK, 1, FRONT))
	tw.add(prism(_pv([Vector2(-0.8, 2.5), Vector2(0.8, 2.5), Vector2(0.8, 2.95), Vector2(-0.8, 2.95)]), FSX - 0.45, FSX + 0.55, 0.06, BLK, 1, FRONT))
	for sd in [1.0, -1.0]:
		var ear := prism(fillet(_pv([Vector2(FSX - 0.45, 2.6), Vector2(FSX + 0.55, 2.6), Vector2(FSX + 0.4, SIGHT_Y + 0.25), Vector2(FSX - 0.05, SIGHT_Y + 0.42),
			Vector2(FSX - 0.45, SIGHT_Y + 0.25)]), 0.15, 2), 0.58, 0.8, 0.04, BLK, 1)
		tw.add(ear.xf(mirror_s()) if sd < 0.0 else ear)
	if not folded:
		# deitada, o ponto ficaria virado para cima, aparecendo na janela da holográfica
		tw.add(lathe(_pv([Vector2(FSX - 0.25, 0), Vector2(FSX - 0.25, 0.1), Vector2(FSX - 0.12, 0.1), Vector2(FSX - 0.12, 0)]), 16, GLOW).xf(
			Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	tw.add(pin(pv.x, pv.y, 0.18, -0.85, 0.85, STEEL))
	if folded:
		tw.xf(about_s(pv, PI * 0.5))
	p.add(tw)
	return p


func _run() -> void:
	await process_frame
	ox = X0
	oy = 0.0
	var t0 := Time.get_ticks_msec()
	var common := Part.new()
	common.add(await receiver())
	common.add(await bolt())
	common.add(await trigger_group())
	common.add(grip())
	common.add(await stock())
	common.add(barrel())
	common.add(await choke())
	common.add(rib())
	common.add(mag_tube())
	common.add(clamp_band())
	common.add(await pump())
	common.add(saddle())
	common.add(rail(0.8, 21.4))
	print("peças prontas em ", Time.get_ticks_msec() - t0, " ms")
	var up := Part.new()
	up.add(common)
	up.add(rear_sight(false))
	up.add(front_sight(false))
	# com a holográfica: as duas miras deitam
	var fo := Part.new()
	fo.add(common)
	fo.add(rear_sight(true))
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
	var G := Vector2(_gax(-7.0), -7.0)
	print("M870 pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	print("  G=[%.2f, -7.0] GA=[%.2f, -5.0, %.2f, -12.0] SR=[%.2f, %.1f] SF=[%.2f, %.1f] M=[%.2f, 0.0] HG=[%.2f, %.2f, %.2f, %.2f] coronha=%.2f" % [
		G.x - X0, _gax(-5.0) - X0, _gax(-12.0) - X0, RSX - X0, SIGHT_Y, FSX - X0, SIGHT_Y, CZ1 - X0, PX0 + 0.9 - X0, PX1 - 1.1 - X0, MY, PW,
		G.x - (SBX - 2.1)])
	quit()
