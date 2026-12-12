## Monta a Saiga do Deadzone: escopeta semiautomática de pente, fictícia (desenho próprio, não copia arma real nem de
## jogo), feita só com código, peça por peça: caixa fresada em cerakote grafite com os rebaixos dos lados, a janela de
## ejeção na direita (o ferrolho polido aparece nela) e o rasgo da manivela na esquerda; tampa sextavada com os respiros
## inclinados na frente e o trilho em cima; poço do pente alargado embaixo da caixa; guarda-mato, gatilho, retém do pente
## de alavanca e o seletor redondo; punho verde-oliva com os apoios dos dedos e os lados ásperos; coronha esqueleto de
## dobrar para a direita (dobradiça, tubo de cima, braço de baixo, apoio de bochecha verde e soleira de borracha com
## frisos); cano grosso na saída da caixa, tubo de gases, guarda-mão verde-oliva com a colmeia de respiros sextavados, o
## fundo áspero e o batente dos dedos na frente; bloco de gases com a massa (poste no túnel com o ponto verde-limão) e o
## olhal da bandoleira; boca dentada com os furos de alívio; manivela na esquerda (não volta com o tiro); pente fumê de
## duas fileiras com as janelas dos lados mostrando os cartuchos vermelhos, o transportador laranja, os frisos e a
## base preta; alça de janela redonda numa placa com orelhas no trilho (as duas miras deitam quando há a holográfica).
##   godot --headless --path . -s res://tools/build_saiga.gd [-- --no-ao]
## Saída: assets/weapons/saigadz.res (miras em pé), saigadz_f.res (miras deitadas) e saigadz_pente.res (o pente sozinho,
## para a troca de pente: origem no meio da boca do pente, mesmos eixos da arma).
## Desenho em cm: x para a frente (0 = traseira da caixa), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem no eixo do cano em x = X0 (frente da caixa).
## O ferrolho leva COLOR.a = 0 (anda com "ferrolho"), a manivela 1/3 ("manivela") e o pente 2/3 (some com "pente");
## os cartuchos de dentro do pente e o transportador levam a posição na pilha em UV2.x (assets/weapons/saigadz.gdshader).
extends "res://tools/dz_kit.gd"

const X0 := 26.0
const SIGHT_Y := 5.4                # linha de mira (centro da janela da alça e ponto verde da massa) acima do eixo do cano
const RT := 3.95                    # topo dos dentes do trilho
const OUT := "res://assets/weapons/saigadz.res"
const OUT_F := "res://assets/weapons/saigadz_f.res"
const OUT_P := "res://assets/weapons/saigadz_pente.res"
const SHADER_S := "res://assets/weapons/saigadz.gdshader"

const RECV := 0       # cerakote grafite (caixa, tampa, bloco de gases)
const MAGP := 11      # polímero fumê do pente
const MAGR := 12      # polímero fumê áspero (frisos do pente)
const SHELL := 8      # plástico vermelho dos cartuchos
const BRASS := 10     # latão da base dos cartuchos
const FOLL := 14      # transportador laranja do pente

const RW := 1.9                     # meia largura da caixa
const UY0 := -3.9                   # fundo da caixa
const UY1 := 1.3                    # topo das paredes da caixa (a tampa vai em cima)
const CY := 2.95                    # topo da tampa
const UX1 := 26.0                   # frente da caixa
const BR := 1.22                    # raio do cano
const GTY := 2.1                    # eixo do tubo de gases
const HX0 := 26.3                   # guarda-mão: traseira
const HX1 := 47.6                   # guarda-mão: frente
const HW := 2.35                    # meia largura do guarda-mão
const HY0 := -2.0                   # fundo do guarda-mão
const HY1 := 3.0                    # topo do guarda-mão
const GBX0 := 47.9                  # bloco de gases
const GBX1 := 52.4
const BX1 := 67.4                   # fim do cano (dentro da boca)
const MZ0 := 66.6                   # boca dentada
const MZ1 := 71.6

# pente: desenhado no espaço dele (u para a frente, v para cima ao longo do pente, s para a direita), com a boca em v = 0
const MTOP := Vector2(18.5, -2.4)   # meio da boca do pente (no desenho da arma)
const MRAKE := 6.0                  # o pente inclina para a frente embaixo (graus)
const MD := 3.7                     # meia profundidade (frente-trás)
const MW := 2.15                    # meia largura
const MBOT := -12.2                 # fundo do corpo (a base vem embaixo)
const MPITCH := 1.02                # entre um cartucho e o próximo na pilha (o shader usa o mesmo)
const MV1 := -1.75                  # eixo do cartucho de cima (no meio)
const MV2 := -3.55                  # eixo do 2º (daí para baixo, duas fileiras desencontradas)
const MS := 0.88                    # lado (s) dos eixos das duas fileiras
const WELL_V := -2.85               # fundo do poço do pente (v)
const MU := 1.72                    # meia largura da parte de cima do pente (a que entra na caixa)
const MSTEP := -1.95                # onde o pente alarga (v): já fora da caixa, dentro do poço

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

## do espaço do pente (u, v, s) para o desenho da arma
static func mag_xf() -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(MRAKE)), Vector3(MTOP.x, MTOP.y, 0))

static func mag_pt(u: float, v: float) -> Vector2:
	var q := mag_xf() * Vector3(u, v, 0)
	return Vector2(q.x, q.y)

# ---------------- caixa e tampa ----------------
## caixa: janela de ejeção na direita (o ferrolho é outra peça), rasgo da manivela na esquerda, rebaixos fresados dos
## dois lados, canelura comprida em cima deles e o poço do pente (fundo escuro) embaixo
func receiver() -> Part:
	var body := prism(_pv([Vector2(0.0, UY0 + 0.45), Vector2(0.45, UY0), Vector2(UX1 - 0.7, UY0), Vector2(UX1, UY0 + 0.7), Vector2(UX1, UY1),
		Vector2(0.0, UY1)]), -RW, RW, 0.2, RECV, 2)
	var cuts := []
	cuts.append(recess(rrect(10.4, -0.95, 20.6, 1.2, 0.3, 3), RW, 0.3, DARK, RECV, 0.06))
	cuts.append(recess(rrect(14.4, 0.3, 25.3, 1.05, 0.3, 3), RW, RW - 0.55, DARK, RECV, 0.05).xf(mirror_s()))
	for sd in [1.0, -1.0]:
		var pk := recess(fillet(_pv([Vector2(1.3, -3.35), Vector2(9.9, -3.35), Vector2(9.9, -1.55), Vector2(2.4, -1.55), Vector2(1.3, -2.2)]), 0.3, 3),
			RW, RW - 0.16, RECV, RECV, 0.05)
		cuts.append(pk.xf(mirror_s()) if sd < 0.0 else pk)
		cuts.append(capsule(1.2, 9.6 if sd > 0.0 else 13.6, 0.16, 0.45, (RW + 0.08) * sd, RECV, 4))
		var fr := recess(fillet(_pv([Vector2(23.6, -3.35), Vector2(25.3, -3.35), Vector2(25.3, -0.6), Vector2(23.6, -1.3)]), 0.25, 2),
			RW, RW - 0.14, RECV, RECV, 0.05)
		cuts.append(fr.xf(mirror_s()) if sd < 0.0 else fr)
	# poço do pente: a boca estreita do pente entra na caixa (com o pente fora, aparece o buraco escuro)
	cuts.append(stack(rrect(-MD + 0.02, -MU - 0.06, MD - 0.02, MU + 0.06, 0.45, 3), [[0.0, 0.25, false], [0.0, WELL_V - 0.5, false]], DARK, TOP)
		.xf(mag_xf()))
	return await csg([body], cuts, "caixa")

## tampa sextavada: três respiros inclinados de cada lado na frente e o botão da trava atrás
func cover() -> Part:
	var sec := _pv([Vector2(RW, UY1 - 0.05), Vector2(RW, 2.2), Vector2(1.15, CY), Vector2(-1.15, CY), Vector2(-RW, 2.2), Vector2(-RW, UY1 - 0.05)])
	var body := prism(sec, 0.15, UX1 - 0.1, 0.12, RECV, 2, FRONT)
	var cuts := []
	for sd in [1.0, -1.0]:
		for k in 3:
			var xc := 19.6 + 1.6 * float(k)
			var v := recess(_pv([Vector2(xc - 0.25, 1.55), Vector2(xc + 0.35, 1.55), Vector2(xc + 0.85, 2.15), Vector2(xc + 0.25, 2.15)]), RW + 0.1,
				RW - 0.35, DARK, RECV, 0.04)
			cuts.append(v.xf(mirror_s()) if sd < 0.0 else v)
	var p := await csg([body], cuts, "tampa")
	p.add(prism(rrect(-0.35, 1.45, 0.4, 2.3, 0.2, 2), -0.55, 0.55, 0.08, STEEL, 1))
	return p

## ferrolho polido na janela de ejeção, com o sulco do extrator (anda com o tiro)
func bolt() -> Part:
	var b := prism(rrect(10.6, -0.78, 20.4, 1.02, 0.16, 2), 0.36, RW - 0.28, 0.06, BRIGHT, 1)
	var cut := [capsule(11.2, 19.8, 0.14, 0.62, RW - 0.28, DARK, 4), capsule(11.2, 19.8, 0.14, -0.35, RW - 0.28, DARK, 4)]
	return flag(await csg([b], cut, "ferrolho"), MOV)

## manivela na esquerda (na frente do rasgo): haste e a pá arredondada com estrias (só anda quando a mão puxa)
func handle() -> Part:
	var p := prism(rrect(23.85, 0.42, 25.0, 0.95, 0.12, 2), -RW + 0.4, -RW - 1.25, 0.05, BRIGHT, 1)
	var pad := prism(fillet(_pv([Vector2(23.0, -0.15), Vector2(25.7, -0.15), Vector2(26.05, 0.65), Vector2(25.7, 1.5), Vector2(23.0, 1.5)]), 0.45, 3),
		-RW - 1.15, -RW - 2.05, 0.18, BRIGHT, 2)
	var cuts := []
	for k in 4:
		var xc := 23.5 + 0.6 * float(k)
		cuts.append(prism(rrect(xc - 0.11, -0.6, xc + 0.11, 2.0, 0.05, 1), -RW - 2.3, -RW - 1.9, 0.0, DARK))
	p.add(await csg([pad], cuts, "manivela"))
	return flag(p, HNDL)

## poço do pente alargado (saia embaixo da caixa, quinas chanfradas): a boca larga guia o pente
func magwell() -> Part:
	var outer := stack(rrect(-MD - 0.45, -MW - 0.42, MD + 0.45, MW + 0.42, 0.6, 3), [[0.0, 0.6, false], [0.0, WELL_V + 0.2, false], [-0.18, WELL_V, true]],
		RECV, TOP).xf(mag_xf())
	var hole := stack(rrect(-MD - 0.08, -MW - 0.08, MD + 0.08, MW + 0.08, 0.5, 3), [[0.0, 1.0, false], [0.0, WELL_V + 0.35, false],
		[0.28, WELL_V, false], [0.28, WELL_V - 0.6, false]], DARK, TOP).xf(mag_xf())
	# em cima ela some dentro da caixa (topo reto logo acima do fundo da caixa)
	var cut := prism(rrect(5.0, -6.0, 32.0, 6.0, 0.1, 1), UY0 + 0.05, UY0 + 8.0, 0.0, RECV, 1, TOP)
	return await csg([outer], [hole, cut], "poço")

# ---------------- gatilho, punho e coronha ----------------
## guarda-mato (aço preto), gatilho curvo, retém do pente de alavanca atrás do poço, seletor redondo dos dois lados
## e os pinos
func trigger_group() -> Part:
	var p := Part.new()
	var go := prism(fillet(_pv([Vector2(6.6, -3.95), Vector2(12.9, -3.95), Vector2(12.9, -5.4), Vector2(12.1, -7.0), Vector2(8.1, -7.0),
		Vector2(6.6, -6.0)]), 0.5, 3), -0.6, 0.6, 0.14, BLK, 2)
	var gi := prism(fillet(_pv([Vector2(7.3, -4.0), Vector2(12.2, -4.0), Vector2(12.2, -5.25), Vector2(11.6, -6.4), Vector2(8.5, -6.4),
		Vector2(7.3, -5.65)]), 0.35, 3), -1.0, 1.0, 0.0, BLK)
	p.add(await csg([go], [gi], "guarda-mato"))
	p.add(prism(_pv([Vector2(10.75, -3.85), Vector2(11.35, -3.85), Vector2(11.2, -4.6), Vector2(10.95, -5.3), Vector2(10.5, -5.8), Vector2(10.33, -5.65),
		Vector2(10.65, -5.0), Vector2(10.75, -4.5)]), -0.24, 0.24, 0.05, STEEL, 1))
	# retém do pente: alavanca atrás do poço, a pá larga embaixo
	p.add(prism(fillet(_pv([Vector2(13.35, -3.9), Vector2(14.05, -3.9), Vector2(14.15, -5.3), Vector2(13.85, -6.0), Vector2(13.2, -6.0),
		Vector2(13.45, -5.3)]), 0.15, 2), -0.55, 0.55, 0.06, BLK, 1))
	p.add(prism(rrect(13.05, -6.25, 13.95, -5.85, 0.15, 2), -1.05, 1.05, 0.08, BLK, 1))
	# seletor: disco com a alavanca curta (dos dois lados)
	for sd in [1.0, -1.0]:
		var sel := Part.new()
		sel.add(pin(4.4, -2.45, 0.62, RW - 0.02, RW + 0.2, BLK, 20))
		sel.add(pin(4.4, -2.45, 0.22, RW + 0.18, RW + 0.28, STEEL, 6))
		sel.add(prism(fillet(_pv([Vector2(4.4, -2.1), Vector2(6.6, -1.75), Vector2(6.85, -2.1), Vector2(6.6, -2.45), Vector2(4.4, -2.8)]), 0.15, 2),
			RW + 0.12, RW + 0.3, 0.04, BLK, 1))
		p.add(sel.xf(mirror_s()) if sd < 0.0 else sel)
	for pp in [[8.1, -2.9], [12.2, -2.9], [24.6, -2.6], [24.6, 0.2]]:
		p.add(pin(float(pp[0]), float(pp[1]), 0.2, -RW - 0.05, RW + 0.05, STEEL, 12))
	return p

const GY0 := -3.7                   # topo do punho (dentro da caixa)
const GY1 := -12.3                  # fundo
const GTAN := 0.30                  # inclinação do punho (17 graus)
const GXA := 5.4                    # eixo do punho na altura GY0
static func _gax(y: float) -> float:
	return GXA + (y - GY0) * GTAN

## frente: três apoios de dedo (ondas) abaixo do guarda-mato e o pé alargado
static func _gf(y: float) -> float:
	var x := _gax(y) + 2.0
	x += 0.22 * exp(-pow((y + 7.6) / 0.42, 2.0)) + 0.2 * exp(-pow((y + 9.35) / 0.42, 2.0)) + 0.12 * exp(-pow((y + 11.0) / 0.4, 2.0))
	return x + smoothstep(-11.5, -12.3, y) * 0.2

## costas: o alto passa por cima da mão (rabo curto) e a barriga da palma
static func _gb(y: float) -> float:
	var x := _gax(y) - 2.25
	x -= 0.55 * smoothstep(-5.8, -4.5, y)
	x -= 0.32 * exp(-pow((y + 8.6) / 1.9, 2.0))
	return x - smoothstep(-11.5, -12.3, y) * 0.18

static func _gw(y: float) -> float:
	return 1.4 + 0.12 * exp(-pow((y + 8.6) / 2.3, 2.0)) + smoothstep(-11.5, -12.3, y) * 0.1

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

## punho de polímero verde-oliva com os lados ásperos e a tampa preta embaixo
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
		if c.y < -5.0 and c.y > -11.6 and absf(nn.z) > 0.55:
			return STIPP
		return POLY
	return ring_loft(secs, ys, gm, BLK)

## coronha esqueleto de dobrar para a direita: bloco da dobradiça (com o nó do pino do lado direito), tubo de cima,
## braço de baixo, apoio de bochecha verde-oliva, placa da soleira e a soleira de borracha com frisos
const SBX := -22.4
func stock() -> Part:
	var p := Part.new()
	p.add(prism(fillet(_pv([Vector2(-3.1, -3.4), Vector2(0.25, -3.4), Vector2(0.25, 1.25), Vector2(-3.1, 1.25)]), 0.35, 2), -1.75, 1.75, 0.15, BLK, 2))
	p.add(vcyl(-1.55, 1.72, -3.1, 0.95, 0.72, BLK, 18))
	p.add(vcyl(-1.55, 1.72, 0.95, 1.2, 0.36, STEEL, 12))
	p.add(vcyl(-1.55, 1.72, -3.35, -3.1, 0.36, STEEL, 12))
	# tubo de cima (sai do bloco e vai até a placa da soleira)
	p.add(lathe(_pv([Vector2(SBX + 0.2, 0), Vector2(SBX + 0.2, 0.98), Vector2(-2.9, 0.98), Vector2(-2.9, 0)]), 22, BLK).xf(
		Transform3D(Basis(), Vector3(0, 0.15, 0))))
	# braço de baixo inclinado
	p.add(capsule3(Vector3(-2.6, -2.75, 0), Vector3(SBX + 0.35, -8.9, 0), 0.72, BLK))
	# apoio de bochecha em cima do tubo
	var ch := prism(fillet(_pv([Vector2(-6.6, 0.4), Vector2(-17.8, 0.4), Vector2(-18.4, 1.6), Vector2(-17.6, 2.45), Vector2(-7.4, 2.45),
		Vector2(-6.2, 1.5)]), 0.5, 3), -1.3, 1.3, 0.35, POLY, 3)
	p.add(paint(ch, func(c: Vector3, n: Vector3, code: int) -> int:
		return STIPP if (n.normalized().y > 0.6 and c.x < -8.0 and c.x > -16.5) else code))
	for xs in [-8.0, -16.4]:
		p.add(pin(xs, 0.15, 0.24, -1.4, 1.4, STEEL, 10))
	# placa da soleira (alumínio preto) e a soleira de borracha com frisos
	p.add(prism(fillet(_pv([Vector2(SBX + 0.4, -10.4), Vector2(SBX - 1.0, -10.4), Vector2(SBX - 1.0, 2.6), Vector2(SBX + 0.4, 2.6)]), 0.4, 2),
		-1.6, 1.6, 0.25, BLK, 2))
	var pad := prism(fillet(_pv([Vector2(SBX - 0.95, -10.5), Vector2(SBX - 2.6, -10.3), Vector2(SBX - 2.6, 2.5), Vector2(SBX - 0.95, 2.7)]), 0.5, 3),
		-1.7, 1.7, 0.4, RUBBER, 3)
	var cuts := []
	var y := -9.2
	while y < 2.0:
		cuts.append(capsule3(Vector3(SBX - 2.72, y, -2.2), Vector3(SBX - 2.72, y, 2.2), 0.22, RUBBER, 3))
		y += 1.05
	p.add(await csg([pad], cuts, "soleira"))
	return p

# ---------------- cano, gases, guarda-mão ----------------
## cano de aço: grosso na saída da caixa
func barrel() -> Part:
	return lathe(_pv([Vector2(25.4, 0), Vector2(25.4, 1.55), Vector2(27.1, 1.55), Vector2(27.4, 1.4), Vector2(28.1, BR), Vector2(BX1, BR), Vector2(BX1, 0)]),
		26, STEEL, [false, false, true, false, false, false])

## tubo de gases em cima do cano (aparece entre a caixa e o guarda-mão e entre o guarda-mão e o bloco)
func gas_tube() -> Part:
	return lathe(_pv([Vector2(25.7, 0), Vector2(25.7, 0.7), Vector2(48.2, 0.7), Vector2(48.2, 0)]), 16, RECV).xf(Transform3D(Basis(), Vector3(0, GTY, 0)))

## seção do guarda-mão (s, y): quadrado de cantos bem redondos; drop desce o fundo (batente dos dedos), d engorda
static func hg_sec(drop: float, d: float) -> PackedVector2Array:
	return off(rr4(-HW, HY0 - drop, HW, HY1, 1.6 + drop * 0.5, 1.4, 5), d)

## guarda-mão verde-oliva: colmeia de respiros sextavados dos dois lados, fundo áspero, batente dos dedos na frente
## e o sulco em cima
func handguard() -> Part:
	var st := [[HX0, 0.0, -0.14], [HX0 + 0.15, 0.0, 0.0], [45.6, 0.0, 0.0], [46.2, 0.7, 0.0], [47.45, 0.85, 0.0], [HX1, 0.85, -0.14]]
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
	for k in 15:
		var xc := 29.0 + 1.06 * float(k)
		var yc := 0.55 + (0.47 if k % 2 == 0 else -0.47)
		var hx := PackedVector2Array()
		for j in 6:
			var a := TAU * float(j) / 6.0
			hx.append(Vector2(xc + cos(a) * 0.5, yc + sin(a) * 0.5))
		cuts.append(recess(hx, HW + 0.2, HW - 0.42, DARK, POLY, 0.05))
		cuts.append(recess(hx, HW + 0.2, HW - 0.42, DARK, POLY, 0.05).xf(mirror_s()))
	cuts.append(capsule(29.0, 44.5, 0.22, HY1 + 0.05, 0.0, POLY, 4))
	var p := await csg([body], cuts, "guarda-mão")
	return paint(p, func(c: Vector3, n: Vector3, code: int) -> int:
		return STIPP if (n.normalized().y < -0.55 and c.x > 28.4 and c.x < 45.2 and code == POLY) else code)

## bloco de gases (une o cano e o tubo) com o olhal da bandoleira na esquerda e dois parafusos embaixo
func gas_block() -> Part:
	var pts := circle(1.5, 24)
	pts.append_array(circle(1.08, 24, Vector2(0, GTY)))
	var hull := Geometry2D.convex_hull(pts)
	if hull.size() > 1 and hull[0].is_equal_approx(hull[hull.size() - 1]):
		hull.remove_at(hull.size() - 1)
	var p := prism(hull, GBX0, GBX1, 0.14, RECV, 2, FRONT)
	p.add(lathe(_pv([Vector2(GBX1 - 0.1, 0), Vector2(GBX1 - 0.1, 0.62), Vector2(GBX1 + 0.35, 0.62), Vector2(GBX1 + 0.45, 0.5), Vector2(GBX1 + 0.45, 0)]),
		16, STEEL, [false, false, true, false]).xf(Transform3D(Basis(), Vector3(0, GTY, 0))))
	for xs in [48.8, 51.5]:
		p.add(screw(Vector3(xs, -1.3, 0.0), Vector3(xs, -1.75, 0.0), 0.26, STEEL, 6))
	var lp := PackedVector2Array()
	for k in 10:
		var a := TAU * float(k) / 10.0
		lp.append(Vector2(0.17 * cos(a), 0.6 + 0.17 * sin(a)))
	p.add(lathe(lp, 16, STEEL, [], true).xf(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(50.15, -2.0, 0))))
	return p

## boca dentada: quatro dentes na frente, duas fileiras de furos de alívio dos lados e o furo escuro
func muzzle() -> Part:
	var body := lathe(_pv([Vector2(MZ0, 0), Vector2(MZ0, 1.38), Vector2(MZ0 + 0.3, 1.6), Vector2(MZ1 - 0.2, 1.6), Vector2(MZ1, 1.45), Vector2(MZ1, 0)]), 24,
		BLK, [false, true, false, true, false])
	var cuts := [lathe(_pv([Vector2(MZ0 - 1.0, 0), Vector2(MZ0 - 1.0, 1.0), Vector2(MZ1 + 1.0, 1.0), Vector2(MZ1 + 1.0, 0)]), 20, DARK)]
	for k in 4:
		var a := PI * 0.25 + PI * 0.5 * float(k)
		cuts.append(prism(rrect(MZ1 - 0.95, -0.42, MZ1 + 1.0, 0.42, 0.15, 2), 0.6, 2.4, 0.0, BLK).xf(
			Transform3D(Basis(Vector3(1, 0, 0), a), Vector3.ZERO)))
	for row in [0.0, 1.0]:
		for k in 6:
			var a: float = PI / 6.0 + PI / 3.0 * float(k) + float(row) * PI / 6.0
			var xc: float = MZ0 + 1.25 + 1.2 * float(row)
			cuts.append(lathe(_pv([Vector2(0.0, 0), Vector2(0.0, 0.3), Vector2(2.5, 0.3), Vector2(2.5, 0)]), 10, BLK)
				.xf(Transform3D(Basis(Vector3(1, 0, 0), a) * Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(xc, 0, 0))))
	return await csg([body], cuts, "boca")

# ---------------- pente ----------------
## cartucho deitado no pente (base de latão atrás): no espaço do pente
func shell_lying(v: float, s: float) -> Part:
	var prof := _pv([Vector2(-3.2, 0), Vector2(-3.2, 1.1), Vector2(-3.05, 1.12), Vector2(-2.95, 1.0), Vector2(-1.9, 1.0), Vector2(-1.85, 0.98),
		Vector2(3.0, 0.98), Vector2(3.2, 0.72), Vector2(3.2, 0)])
	var mats := [BRASS, BRASS, BRASS, BRASS, BRASS, SHELL, SHELL, SHELL]
	return lathe(prof, 10, SHELL, [false, true, false, false, true, false, true, false], false, mats).xf(Transform3D(Basis(), Vector3(0, v, s)))

## eixo do cartucho n do pente (v, s): o de cima no meio (a boca é estreita), os outros em duas fileiras desencontradas
static func slot_at(n: int) -> Vector2:
	if n == 1:
		return Vector2(MV1, 0.0)
	return Vector2(MV2 - float(n - 2) * MPITCH, MS * (1.0 if n % 2 == 0 else -1.0))

## pente fumê de duas fileiras (no espaço da arma): corpo oco com a parte de cima estreita e a boca, janelas compridas
## dos dois lados (com a moldura em relevo), frisos atrás, base preta com o batente de borracha, oito cartuchos e o
## transportador laranja
func magazine() -> Part:
	var upper := prism(rrect(-MD + 0.1, -MU, MD - 0.1, MU, 0.4, 3), 0.0, MSTEP - 0.15, 0.12, MAGP, 1, TOP)
	var body := prism(rrect(-MD, -MW, MD, MW, 0.45, 3), MSTEP, MBOT, 0.2, MAGP, 2, TOP)
	var adds := [upper, body]
	var subs := []
	subs.append(stack(rrect(-MD + 0.37, -MU + 0.27, MD - 0.37, MU - 0.27, 0.3, 3), [[0.0, -0.5, false], [0.0, MSTEP - 0.35, false]], MAGP, TOP))
	subs.append(stack(rrect(-MD + 0.27, -MW + 0.27, MD - 0.27, MW - 0.27, 0.3, 3), [[0.0, MSTEP - 0.15, false], [0.0, MBOT + 0.3, false]], MAGP, TOP))
	subs.append(stack(rrect(-MD + 0.6, -1.1, MD - 0.6, 1.1, 0.35, 3), [[0.0, 0.6, false], [0.0, -0.7, false]], MAGP, TOP))
	var win := rrect(-0.95, -10.5, 0.95, -3.3, 0.9, 5)
	for sd in [1.0, -1.0]:
		var rim := prism(off(win, 0.24), MW - 0.05, MW + 0.12, 0.05, MAGP, 1)
		var cut := prism(win, MW - 0.6, MW + 0.6, 0.0, MAGP)
		adds.append(rim.xf(mirror_s()) if sd < 0.0 else rim)
		subs.append(cut.xf(mirror_s()) if sd < 0.0 else cut)
		for k in 4:
			var vc := -4.0 - 1.6 * float(k)
			var rb := prism(rrect(-MD + 0.45, vc - 0.17, -1.55, vc + 0.17, 0.12, 2), MW - 0.05, MW + 0.12, 0.04, MAGR, 1)
			adds.append(rb.xf(mirror_s()) if sd < 0.0 else rb)
	var p: Part = await csg(adds, subs, "pente")
	# base preta (encaixa por baixo) com o batente de borracha e a trava
	p.add(prism(rrect(-MD - 0.25, -MW - 0.22, MD + 0.25, MW + 0.22, 0.55, 3), MBOT + 0.15, MBOT - 1.05, 0.22, BLK, 2, TOP))
	p.add(prism(rrect(-MD + 0.3, -MW + 0.1, MD - 0.3, MW - 0.1, 0.4, 3), MBOT - 1.0, MBOT - 1.35, 0.12, RUBBER, 1, TOP))
	p.add(pin(-MD - 0.3, MBOT - 0.45, 0.22, -0.6, 0.6, STEEL, 10))
	# cartuchos e o transportador embaixo do último: a posição na pilha vai no código
	for n in range(1, 9):
		var q := slot_at(n)
		p.add(flag(shell_lying(q.x, q.y), SLOT * n))
	var vb := MV2 - 6.0 * MPITCH - 1.05
	var fo := prism(rrect(-MD + 0.32, -MW + 0.32, MD - 0.32, MW - 0.32, 0.3, 3), vb, vb - 0.9, 0.12, FOLL, 1, TOP)
	p.add(flag(fo, SLOT * 15))
	return flag(p.xf(mag_xf()), MAGF)

# ---------------- trilho e miras ----------------
## trilho em cima da tampa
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

## alça: base presa no trilho e a placa com a janela redonda (anel chanfrado) e as orelhas; rebate para a frente
const RSX := 2.6
func rear_sight(folded: bool) -> Part:
	var b0 := RT - 0.05
	var p := prism(_pv([Vector2(1.0, b0), Vector2(4.3, b0), Vector2(4.3, b0 + 0.4), Vector2(3.9, b0 + 0.75), Vector2(1.4, b0 + 0.75), Vector2(1.0, b0 + 0.4)]),
		-1.25, 1.25, 0.1, BLK, 1)
	p.add(screw(Vector3(3.6, b0 + 0.35, 1.25), Vector3(3.6, b0 + 0.35, 1.55), 0.27, STEEL, 6))
	var pv := Vector2(3.1, b0 + 0.6)
	var plate := prism(fillet(_pv([Vector2(-1.2, b0 + 0.5), Vector2(1.2, b0 + 0.5), Vector2(1.2, SIGHT_Y + 0.35), Vector2(0.75, SIGHT_Y + 0.95),
		Vector2(-0.75, SIGHT_Y + 0.95), Vector2(-1.2, SIGHT_Y + 0.35)]), 0.22, 2), RSX - 0.17, RSX + 0.17, 0.04, BLK, 1, FRONT)
	var hole := lathe(_pv([Vector2(RSX - 0.5, 0), Vector2(RSX - 0.5, 0.52), Vector2(RSX - 0.08, 0.36), Vector2(RSX + 0.5, 0.36), Vector2(RSX + 0.5, 0)]), 24,
		BLK).xf(Transform3D(Basis(), Vector3(0, SIGHT_Y, 0)))
	var tw: Part = await csg([plate], [hole], "alça")
	for sd in [1.0, -1.0]:
		var ear := prism(fillet(_pv([Vector2(RSX - 0.5, b0 + 0.5), Vector2(RSX + 0.65, b0 + 0.5), Vector2(RSX + 0.4, SIGHT_Y + 1.05),
			Vector2(RSX - 0.2, SIGHT_Y + 1.15), Vector2(RSX - 0.5, SIGHT_Y + 0.9)]), 0.18, 2), 1.15, 1.38, 0.04, BLK, 1)
		tw.add(ear.xf(mirror_s()) if sd < 0.0 else ear)
	tw.add(pin(pv.x, pv.y, 0.2, -1.4, 1.4, STEEL))
	if folded:
		tw.xf(about_s(pv, -PI * 0.5))
	p.add(tw)
	return p

## massa: em cima do bloco de gases, base, túnel fechado em cima e o poste fino com o ponto verde-limão atrás da ponta;
## rebate para trás
const FSX := 50.15
func front_sight(folded: bool) -> Part:
	var top := GTY + 1.1
	var p := prism(fillet(_pv([Vector2(48.4, top - 0.4), Vector2(51.9, top - 0.4), Vector2(51.9, top + 0.3), Vector2(51.4, top + 0.65),
		Vector2(48.9, top + 0.65), Vector2(48.4, top + 0.3)]), 0.15, 2), -0.95, 0.95, 0.1, RECV, 2)
	var pv := Vector2(49.2, top + 0.5)
	var tw := Part.new()
	var hood := prism(fillet(_pv([Vector2(-1.0, top + 0.4), Vector2(1.0, top + 0.4), Vector2(1.0, SIGHT_Y + 0.75), Vector2(0.6, SIGHT_Y + 1.15),
		Vector2(-0.6, SIGHT_Y + 1.15), Vector2(-1.0, SIGHT_Y + 0.75)]), 0.25, 3), FSX - 0.75, FSX + 0.75, 0.08, BLK, 2, FRONT)
	var tun := prism(fillet(_pv([Vector2(-0.68, top + 0.75), Vector2(0.68, top + 0.75), Vector2(0.68, SIGHT_Y + 0.55), Vector2(0.4, SIGHT_Y + 0.82),
		Vector2(-0.4, SIGHT_Y + 0.82), Vector2(-0.68, SIGHT_Y + 0.55)]), 0.2, 3), FSX - 1.5, FSX + 1.5, 0.0, BLK, 1, FRONT)
	tw.add(await csg([hood], [tun], "túnel da massa"))
	tw.add(prism(_pv([Vector2(-0.2, top + 0.7), Vector2(0.2, top + 0.7), Vector2(0.1, SIGHT_Y + 0.12), Vector2(-0.1, SIGHT_Y + 0.12)]), FSX - 0.15,
		FSX + 0.15, 0.0, BLK, 1, FRONT))
	if not folded:
		# deitada, o ponto ficaria virado para cima, aparecendo na janela da holográfica
		tw.add(lathe(_pv([Vector2(FSX - 0.26, 0), Vector2(FSX - 0.26, 0.1), Vector2(FSX - 0.13, 0.1), Vector2(FSX - 0.13, 0)]), 16, GLOW).xf(
			Transform3D(Basis(), Vector3(0, SIGHT_Y, 0))))
	tw.add(pin(pv.x, pv.y, 0.18, -1.05, 1.05, STEEL))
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
	common.add(await cover())
	common.add(await bolt())
	common.add(await handle())
	common.add(await magwell())
	common.add(await trigger_group())
	common.add(grip())
	common.add(await stock())
	common.add(barrel())
	common.add(gas_tube())
	common.add(await handguard())
	common.add(gas_block())
	common.add(await muzzle())
	common.add(rail(1.0, 25.4))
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
	# o pente sozinho: origem no meio da boca dele (mesmos eixos da arma)
	ox = MTOP.x
	oy = MTOP.y
	var m3: ArrayMesh = await finish(mag, mat, 20.0, 0.35)
	ResourceSaver.save(m3, OUT_P, ResourceSaver.FLAG_COMPRESS)
	ox = X0
	oy = 0.0
	var gy := -7.0
	var pc := mag_xf() * Vector3(-0.6, -6.5, -MW)
	print("Saiga pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	print("  G=[%.2f, %.1f] GA=[%.2f, -5.0, %.2f, -11.8] SR=[%.2f, %.2f] SF=[%.2f, %.2f] M=[%.2f, 0.0] HG=[%.2f, %.2f, %.2f, %.2f] R=[%.2f, %.2f]" % [
		_gax(gy) - X0, gy, _gax(-5.0) - X0, _gax(-11.8) - X0, RSX - X0, SIGHT_Y, FSX - X0, SIGHT_Y, MZ1 - X0, HX0 + 0.9 - X0, HX1 - 1.3 - X0,
		(HY0 + HY1) * 0.5, HW, 13.0 - X0, RT])
	print("  MG=[%.2f, %.2f] palma no pente (arma)=[%.2f, %.2f, %.2f] coronha=%.2f gatilho x=%.2f" % [MTOP.x - X0, MTOP.y, pc.x - X0, pc.y, pc.z,
		_gax(gy) - (SBX - 2.7), 10.9 - X0])
	quit()
