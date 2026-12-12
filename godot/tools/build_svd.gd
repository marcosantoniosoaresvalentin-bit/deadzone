## Monta a SVD do Deadzone: fuzil de precisão semiautomático fictício (desenho próprio, não copia arma real nem de
## jogo), feito só com código, peça por peça: caixa fresada em aço oxidado azulado com a janela de ejeção na direita (o
## ferrolho polido aparece nela), o rasgo e a manivela de botão redondo na esquerda (não volta com o tiro), os rebites
## do munhão e o retém de pá na frente do guarda-mato; tampa arredondada com dois frisos de cada lado e o trilho corrido
## em cima; bloco da alça na frente da caixa com a alça de entalhe em U (barra branca embaixo); cano comprido, tubo de
## gases, guarda-mão oval de madeira laminada camuflada (verde-musgo, marrom, areia e quase preto) com o canal dos
## dedos, seis respiros redondos de cada lado e o fundo pontilhado; bloco de gases com o regulador; massa de capuz
## redondo com o poste e o ponto amarelo, o ressalto da baioneta embaixo; quebra-chamas cônico de três fendas com a
## coroa dentada; coronha esqueleto de laminada com o vão do polegar e o vão de trás, punho pontilhado, apoio de
## bochecha de polímero em dois pinos e soleira de borracha com frisos; pente de dez tiros de polímero com a grade de
## quadrados na frente, a fresta dos dois lados mostrando os estojos e a base preta (as miras deitam quando há luneta).
##   godot --headless --path . -s res://tools/build_svd.gd [-- --no-ao]
## Saída: assets/weapons/svddz.res (miras em pé), svddz_f.res (miras deitadas), svddz_pente.res (o pente sozinho, para
## a troca de pente: origem no meio da boca do pente, mesmos eixos da arma) e estojo762dz.res (o estojo vazio que sai
## pela janela; eixo no cano, boca para a frente).
## Desenho em cm: x para a frente (0 = traseira da caixa), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem no eixo do cano em x = X0 (frente da caixa).
## O ferrolho leva COLOR.a = 0 (anda com "ferrolho"), a manivela 1/3 ("manivela") e o pente 2/3 (some com "pente");
## os cartuchos de dentro do pente e o transportador levam a posição na pilha em UV2.x (assets/weapons/svddz.gdshader).
extends "res://tools/dz_kit.gd"

const X0 := 26.5
const SIGHT_Y := 5.8                # linha de mira (topo da alça e ponta do poste da massa) acima do eixo do cano;
                                    # 1,75 acima do trilho (mirando, o trilho não toma a metade de baixo da tela)
const RT := 4.05                    # topo dos dentes do trilho
const OUT := "res://assets/weapons/svddz.res"
const OUT_F := "res://assets/weapons/svddz_f.res"
const OUT_P := "res://assets/weapons/svddz_pente.res"
const OUT_C := "res://assets/weapons/estojo762dz.res"
const SHADER_S := "res://assets/weapons/svddz.gdshader"
const TEX_W := "res://assets/weapons/akdz_w.png"

const RECV := 0       # aço oxidado azulado (caixa, tampa, blocos)
const LAM := 1        # madeira laminada
const LAMS := 2       # madeira laminada pontilhada
const MAGP := 8       # polímero cinza-chumbo do pente
const BRASS := 10     # latão dos estojos
const COPPER := 11    # cobre das balas
const BARREL := 12    # aço do cano
const WHITE := 13     # tinta branca
const FOLL := 14      # transportador do pente
const MAGR := 15      # polímero áspero (grade do pente e apoio de bochecha)

const RW := 1.75                    # meia largura da caixa
const UY0 := -3.5                   # fundo da caixa
const UY1 := 1.0                    # topo das paredes (a tampa vai em cima)
const CY := 3.0                     # topo da tampa
const UX1 := 26.5                   # frente da caixa
const GTY := 1.95                   # eixo do tubo de gases
const HX0 := 29.1                   # guarda-mão: traseira
const HX1 := 51.6                   # guarda-mão: frente
const HW := 2.15                    # meia largura do guarda-mão
const HY0 := -1.85                  # fundo do guarda-mão
const HY1 := 3.15                   # topo do guarda-mão
const GBX0 := 52.3                  # bloco de gases
const GBX1 := 55.4
const BX1 := 80.2                   # fim do cano (dentro do quebra-chamas)
const MZ0 := 79.2                   # quebra-chamas
const MZ1 := 87.2
const RSX := 23.2                   # alça (placa do entalhe)
const FSX := 77.6                   # massa (poste)
const CHX := 23.55                  # manivela (botão)
const CHY := 0.45

# pente: desenhado no espaço dele (u para a frente, v para cima ao longo do pente, s para a direita), com a boca em v = 0
const MTOP := Vector2(15.9, -1.25)  # meio da boca do pente (no desenho da arma)
const MRAKE := 8.0                  # o pente inclina para a frente embaixo (graus)
const MD := 4.5                     # meia profundidade (frente-trás)
const MW := 1.32                    # meia largura
const MBOT := -10.6                 # fundo do corpo (a base vem embaixo)
const MPITCH := 0.75                # entre um cartucho e o próximo na pilha (o shader usa o mesmo)
const MV1 := -0.95                  # eixo do cartucho de cima (no meio)
const MV2 := -2.1                   # eixo do 2º (daí para baixo, duas fileiras desencontradas)
const MSX := 0.5                    # lado (s) dos eixos das duas fileiras
const WELL_V := -2.27               # fundo da caixa no espaço do pente (o pente entra até aqui)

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

## do espaço do pente (u, v, s) para o desenho da arma
static func mag_xf() -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(MRAKE)), Vector3(MTOP.x, MTOP.y, 0))

static func _side(p: Part, sd: float) -> Part:
	return p.xf(mirror_s()) if sd < 0.0 else p

# ---------------- caixa, tampa, ferrolho e manivela ----------------
## caixa: janela de ejeção na direita (o ferrolho é outra peça), rasgo da manivela na esquerda, rebaixos fresados embaixo
## dos dois lados (atrás do pente e no munhão), canelura em cima do rebaixo de trás, poço do pente e a fenda do gatilho
func receiver() -> Part:
	var body := prism(_pv([Vector2(0.0, UY0 + 0.5), Vector2(0.5, UY0), Vector2(UX1 - 0.5, UY0), Vector2(UX1, UY0 + 0.5), Vector2(UX1, UY1),
		Vector2(0.0, UY1)]), -RW, RW, 0.16, RECV, 2)
	var cuts := []
	cuts.append(recess(rrect(11.6, -0.6, 20.8, UY1 + 0.8, 0.35, 3), RW, 0.3, DARK, RECV, 0.06))
	cuts.append(recess(rrect(13.4, 0.08, 24.7, 0.82, 0.3, 3), RW, RW - 0.6, DARK, RECV, 0.05).xf(mirror_s()))
	for sd in [1.0, -1.0]:
		cuts.append(_side(recess(fillet(_pv([Vector2(1.3, -3.0), Vector2(9.9, -3.0), Vector2(9.9, -1.5), Vector2(2.2, -1.5), Vector2(1.3, -2.1)]), 0.3, 3),
			RW, RW - 0.14, RECV, RECV, 0.05), float(sd)))
		cuts.append(_side(recess(rrect(21.4, -3.0, 25.9, -0.7, 0.3, 3), RW, RW - 0.12, RECV, RECV, 0.05), float(sd)))
		cuts.append(capsule(1.4, 10.0, 0.15, -0.55, (RW + 0.07) * float(sd), RECV, 4))
	cuts.append(stack(rrect(-MD - 0.06, -MW - 0.08, MD + 0.45, MW + 0.08, 0.3, 3), [[0.0, 0.6, false], [0.0, WELL_V - 0.8, false]], DARK, TOP)
		.xf(mag_xf()))
	cuts.append(prism(rrect(5.3, -0.38, 7.6, 0.38, 0.15, 2), UY0 - 0.5, UY0 + 1.2, 0.0, DARK, 1, TOP))
	return await csg([body], cuts, "caixa")

## seção da tampa (s, y): lados retos e o alto arredondado
static func cover_sec(d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var w := RW + 0.02 + d
	out.append(Vector2(w, UY1 - 0.05))
	out.append(Vector2(w, 1.75))
	for k in range(1, 12):
		var a := PI * float(k) / 12.0
		out.append(Vector2(cos(a) * w, 1.75 + sin(a) * (CY + d - 1.75)))
	out.append(Vector2(-w, 1.75))
	out.append(Vector2(-w, UY1 - 0.05))
	return out

## tampa: dois frisos de cada lado e o botão da trava atrás
func cover() -> Part:
	var body := prism(cover_sec(0.0), 0.3, 22.2, 0.12, RECV, 2, FRONT)
	var cuts := []
	for sd in [1.0, -1.0]:
		for yy in [1.22, 1.55]:
			cuts.append(capsule(2.4, 20.0, 0.13, float(yy), (RW + 0.07) * float(sd), RECV, 4))
	var p := await csg([body], cuts, "tampa")
	p.add(prism(rrect(-0.45, 1.25, 0.45, 2.05, 0.2, 2), -0.35, 0.4, 0.05, STEEL, 1, FRONT))
	return p

## ferrolho polido na janela de ejeção, com os sulcos e o extrator (anda com o tiro)
func bolt() -> Part:
	var b := prism(rrect(11.75, -0.5, 20.65, 0.95, 0.18, 2), 0.25, RW - 0.25, 0.06, BRIGHT, 1)
	var cut := [capsule(12.3, 18.9, 0.12, 0.55, RW - 0.25, DARK, 4), capsule(12.3, 18.9, 0.12, -0.1, RW - 0.25, DARK, 4)]
	var p := await csg([b], cut, "ferrolho")
	p.add(prism(rrect(19.25, 0.12, 20.5, 0.52, 0.08, 1), RW - 0.32, RW - 0.18, 0.02, STEEL, 1))
	return flag(p, MOV)

## manivela na esquerda, na frente do rasgo: braço e o botão redondo com dois anéis, de aço escuro (mirando, aparece no
## canto de baixo da tela; claro, roubava o olho). Só anda quando a mão puxa
func handle() -> Part:
	var p := prism(rrect(CHX - 0.5, CHY - 0.27, CHX + 0.5, CHY + 0.27, 0.12, 2), -RW + 0.5, -RW - 1.0, 0.05, STEEL, 1)
	var knob := slathe(_pv([Vector2(-RW - 0.8, 0), Vector2(-RW - 0.8, 0.4), Vector2(-RW - 0.92, 0.55), Vector2(-RW - 2.05, 0.55),
		Vector2(-RW - 2.2, 0.4), Vector2(-RW - 2.2, 0)]), 18, STEEL, CHX, CHY, [false, true, false, true, false])
	# anéis: dois sulcos rasos em volta do botão
	var rings := []
	for ss in [-RW - 1.3, -RW - 1.7]:
		rings.append(lathe(_pv([Vector2(float(ss) - 0.06, 0.49), Vector2(float(ss) - 0.06, 0.8), Vector2(float(ss) + 0.06, 0.8),
			Vector2(float(ss) + 0.06, 0.49)]), 18, STEEL, [], true).xf(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)),
			Vector3(CHX, CHY, 0))))
	p.add(await csg([knob], rings, "botão da manivela"))
	return flag(p, HNDL)

# ---------------- gatilho, coronha ----------------
## guarda-mato de aço, gatilho curvo, retém do pente de pá na frente do guarda-mato, seletor de alavanca curta na
## direita e os pinos e rebites
func trigger_group() -> Part:
	var p := Part.new()
	var go := prism(fillet(_pv([Vector2(10.45, -3.45), Vector2(10.45, -5.3), Vector2(9.6, -6.45), Vector2(3.9, -6.45), Vector2(2.3, -5.35),
		Vector2(2.3, -3.45)]), 0.5, 3), -0.55, 0.55, 0.12, RECV, 2)
	var gi := prism(fillet(_pv([Vector2(9.75, -3.4), Vector2(9.75, -5.15), Vector2(9.25, -5.85), Vector2(4.15, -5.85), Vector2(3.0, -5.1),
		Vector2(3.0, -3.4)]), 0.35, 3), -1.0, 1.0, 0.0, RECV)
	p.add(await csg([go], [gi], "guarda-mato"))
	p.add(prism(_pv([Vector2(6.55, -3.4), Vector2(7.15, -3.4), Vector2(7.0, -4.15), Vector2(6.75, -4.85), Vector2(6.3, -5.35), Vector2(6.13, -5.2),
		Vector2(6.45, -4.55), Vector2(6.55, -4.05)]), -0.24, 0.24, 0.05, STEEL, 1))
	# retém do pente: alavanca na frente do guarda-mato, a pá larga embaixo
	p.add(prism(fillet(_pv([Vector2(10.5, -3.45), Vector2(11.2, -3.45), Vector2(11.25, -4.6), Vector2(11.0, -5.05), Vector2(10.45, -5.05),
		Vector2(10.6, -4.5)]), 0.12, 2), -0.45, 0.45, 0.05, BLK, 1))
	p.add(prism(rrect(10.3, -5.32, 11.2, -4.95, 0.12, 2), -0.85, 0.85, 0.06, BLK, 1))
	# seletor: disco e a alavanca curta descendo para a frente (direita)
	p.add(pin(3.0, -1.7, 0.55, RW - 0.02, RW + 0.2, BLK, 18))
	p.add(pin(3.0, -1.7, 0.2, RW + 0.18, RW + 0.28, STEEL, 8))
	p.add(prism(fillet(_pv([Vector2(3.0, -1.32), Vector2(6.6, -2.4), Vector2(6.9, -2.85), Vector2(6.5, -3.05), Vector2(3.0, -2.08)]), 0.15, 2),
		RW + 0.1, RW + 0.28, 0.04, BLK, 1))
	for pp in [[4.6, -2.6], [8.4, -2.6], [22.7, -2.55], [24.9, -2.55], [22.7, -1.2], [24.9, -1.2]]:
		p.add(pin(float(pp[0]), float(pp[1]), 0.2, -RW - 0.05, RW + 0.05, STEEL, 12))
	return p

const GY0 := -3.5                   # topo do punho (fundo da caixa)
const GY1 := -12.6                  # fundo do punho
const GTAN := 0.364                 # inclinação do punho (20 graus)
const GXA := 0.65                   # eixo do punho na altura GY0
static func _gax(y: float) -> float:
	return GXA + (y - GY0) * GTAN

## cortador de um vão da coronha: as bordas do vão ficam arredondadas nas duas faces (raio 0,8)
func hole_cut(poly: PackedVector2Array, w: float) -> Part:
	return stack(poly, [[0.8, w + 1.0, false], [0.8, w, false], [0.41, w - 0.1, false], [0.22, w - 0.25, false], [0.08, w - 0.45, false],
		[0.0, w - 0.8, false], [0.0, -w + 0.8, false], [0.08, -w + 0.45, false], [0.22, -w + 0.25, false], [0.41, -w + 0.1, false],
		[0.8, -w, false], [0.8, -w - 1.0, false]], LAM, SIDE)

## coronha esqueleto de laminada: punho inclinado (lados pontilhados), crista de cima, vão do polegar atrás do punho,
## a perna inclinada no meio, o vão de trás, a barra de baixo e a traseira
const SBX := -27.6                  # traseira da coronha (antes da soleira)
const SW := 1.4                     # meia largura da coronha
func stock() -> Part:
	var outline := fillet(_pv([Vector2(0.1, UY1), Vector2(-24.0, 0.35), Vector2(-26.6, 0.9), Vector2(SBX, 0.55), Vector2(SBX, -13.7),
		Vector2(-26.7, -14.35), Vector2(-24.6, -14.35), Vector2(_gax(GY1) - 2.6, GY1 - 0.35), Vector2(_gax(GY1) + 2.25, GY1 - 0.35),
		Vector2(_gax(-11.2) + 2.05, -11.2), Vector2(_gax(-8.4) + 2.15, -8.4), Vector2(_gax(-5.0) + 2.0, -5.0), Vector2(_gax(GY0) + 2.0, GY0 + 0.02),
		Vector2(0.1, GY0 + 0.02)]), 0.75, 3)
	var body := prism(outline, -SW, SW, 0.45, LAM, 3)
	var hole1 := fillet(_pv([Vector2(_gax(-1.6) - 2.25, -1.6), Vector2(-11.6, -1.85), Vector2(-13.3, -10.05), Vector2(_gax(-10.3) - 2.25, -10.4),
		Vector2(_gax(-6.0) - 2.3, -6.0)]), 1.3, 4)
	var hole2 := fillet(_pv([Vector2(-14.9, -2.0), Vector2(-24.2, -2.3), Vector2(-24.2, -11.35), Vector2(-17.0, -11.0)]), 1.4, 4)
	var p := await csg([body], [hole_cut(hole1, SW), hole_cut(hole2, SW)], "coronha")
	return paint(p, func(c: Vector3, n: Vector3, code: int) -> int:
		var nn := n.normalized()
		if code == LAM and absf(nn.z) > 0.7 and c.y < -4.6 and c.y > -11.8 and c.x > _gax(c.y) - 2.0 and c.x < _gax(c.y) + 1.9:
			return LAMS
		return code)

## apoio de bochecha de polímero áspero em cima da crista, preso por dois pinos
func cheek() -> Part:
	var p := prism(fillet(_pv([Vector2(-5.4, 0.3), Vector2(-19.6, -0.05), Vector2(-20.1, 1.6), Vector2(-19.2, 3.05), Vector2(-6.5, 3.15),
		Vector2(-5.0, 2.0)]), 0.6, 3), -1.3, 1.3, 0.5, MAGR, 3)
	for xs in [-7.6, -17.4]:
		p.add(pin(float(xs), 0.75, 0.24, -1.4, 1.4, STEEL, 12))
	return p

## soleira de borracha com frisos e a placa preta entre ela e a coronha
func butt_pad() -> Part:
	var pad := prism(fillet(_pv([Vector2(SBX + 0.3, 0.75), Vector2(SBX - 1.55, 1.0), Vector2(SBX - 1.65, -13.95), Vector2(SBX + 0.3, -14.4)]), 0.5, 3),
		-1.7, 1.7, 0.45, RUBBER, 3)
	var cuts := []
	var y := -13.0
	while y < 0.2:
		cuts.append(capsule3(Vector3(SBX - 1.8, y, -2.2), Vector3(SBX - 1.8, y, 2.2), 0.2, RUBBER, 3))
		y += 1.1
	var p := await csg([pad], cuts, "soleira")
	p.add(prism(fillet(_pv([Vector2(SBX + 0.35, 0.62), Vector2(SBX - 0.05, 0.7), Vector2(SBX - 0.05, -14.15), Vector2(SBX + 0.35, -14.2)]), 0.15, 2),
		-1.48, 1.48, 0.08, BLK, 1))
	return p

# ---------------- cano, gases, guarda-mão, miras e boca ----------------
## cano de aço: grosso na câmara, fino até o quebra-chamas
func barrel() -> Part:
	return lathe(_pv([Vector2(26.0, 0), Vector2(26.0, 1.3), Vector2(28.8, 1.3), Vector2(29.4, 1.05), Vector2(31.0, 0.98), Vector2(52.8, 0.95),
		Vector2(53.6, 0.88), Vector2(BX1, 0.84), Vector2(BX1, 0)]), 24, BARREL, [false, false, true, false, false, true, false, false])

## tubo de gases em cima do cano
func gas_tube() -> Part:
	return lathe(_pv([Vector2(28.0, 0), Vector2(28.0, 0.72), Vector2(53.0, 0.72), Vector2(53.0, 0)]), 16, RECV).xf(Transform3D(Basis(), Vector3(0, GTY, 0)))

## bloco da alça na frente da caixa (em cima do munhão, abraça o cano e a traseira do tubo de gases)
const RS_B := 4.45                  # topo da torre (a alça fica em pé em cima)
func sight_block() -> Part:
	return prism(fillet(_pv([Vector2(22.2, 0.9), Vector2(22.2, 3.25), Vector2(26.9, 3.25), Vector2(28.75, 2.9), Vector2(28.75, -1.6), Vector2(26.3, -1.6),
		Vector2(26.3, 0.9)]), 0.3, 2), -1.55, 1.55, 0.14, RECV, 2)

## torre da alça em cima do bloco (levanta a linha de mira acima do trilho), com as duas orelhas que seguram o pino da
## alça: vai junto com as miras (a lendária com mira especial, --sem-miras, não tem)
func sight_tower() -> Part:
	var tw := fillet(_pv([Vector2(21.95, 3.0), Vector2(25.05, 3.0), Vector2(24.55, RS_B), Vector2(22.35, RS_B)]), 0.35, 3)
	var p := prism(tw, -1.28, 1.28, 0.12, RECV, 2)
	for sd in [1.0, -1.0]:
		var ear := fillet(_pv([Vector2(RSX - 0.42, RS_B - 0.15), Vector2(RSX + 0.68, RS_B - 0.15), Vector2(RSX + 0.68, RS_B + 0.32),
			Vector2(RSX + 0.4, RS_B + 0.5), Vector2(RSX - 0.14, RS_B + 0.5), Vector2(RSX - 0.42, RS_B + 0.3)]), 0.12, 2)
		p.add(_side(prism(ear, 0.93, 1.24, 0.04, RECV, 1), float(sd)))
	return p

## seção do guarda-mão (s, y): oval de lados retos; d engorda
static func hg_sec(d: float) -> PackedVector2Array:
	return off(rr4(-HW, HY0, HW, HY1, 1.75, 1.55, 5), d)

## guarda-mão de laminada: canal dos dedos e seis respiros redondos de cada lado, fundo dos lados pontilhado
func handguard() -> Part:
	var st := [[HX0, -0.18], [HX0 + 0.2, 0.0], [HX1 - 0.8, 0.0], [HX1 - 0.15, -0.12], [HX1, -0.3]]
	var secs := []
	var xs := []
	var ed := []
	for e in st:
		secs.append(hg_sec(float(e[1])))
		xs.append(float(e[0]))
	for i in st.size() - 1:
		ed.append(i == 0 or i >= st.size() - 3)
	var body := loft(secs, xs, LAM, ed)
	var cuts := []
	for sd in [1.0, -1.0]:
		cuts.append(capsule(31.2, 48.6, 0.5, -0.15, (HW + 0.32) * float(sd), LAM, 5))
		for k in 6:
			var xc := 31.8 + 3.1 * float(k)
			cuts.append(_side(recess(circle(0.36, 14, Vector2(xc, 1.75)), HW + 0.3, HW - 0.55, DARK, LAM, 0.06), float(sd)))
	var p := await csg([body], cuts, "guarda-mão")
	return paint(p, func(c: Vector3, n: Vector3, code: int) -> int:
		var nn := n.normalized()
		return LAMS if (code == LAM and c.y < -0.75 and nn.y < 0.3 and c.x > 32.0 and c.x < 48.0) else code)

## anéis de aço que prendem o guarda-mão (atrás, no bloco da alça, e na frente)
func hg_rings() -> Part:
	var p := prism(hg_sec(0.1), HX0 - 0.42, HX0 + 0.12, 0.05, RECV, 1, FRONT)
	p.add(prism(hg_sec(0.06), HX1 - 0.05, HX1 + 0.55, 0.05, RECV, 1, FRONT))
	return p

## bloco de gases (une o cano e o tubo) com o regulador redondo na direita e a tampa da frente do tubo
func gas_block() -> Part:
	var pts := circle(1.3, 24)
	pts.append_array(circle(0.98, 24, Vector2(0, GTY)))
	var hull := Geometry2D.convex_hull(pts)
	if hull.size() > 1 and hull[0].is_equal_approx(hull[hull.size() - 1]):
		hull.remove_at(hull.size() - 1)
	var p := prism(hull, GBX0, GBX1, 0.14, RECV, 2, FRONT)
	p.add(pin(53.85, GTY, 0.55, 0.85, 1.45, STEEL, 16))
	p.add(prism(rrect(53.35, GTY - 0.08, 54.35, GTY + 0.08, 0.04, 1), 1.38, 1.5, 0.0, DARK))
	p.add(lathe(_pv([Vector2(GBX1 - 0.1, 0), Vector2(GBX1 - 0.1, 0.66), Vector2(GBX1 + 0.4, 0.66), Vector2(GBX1 + 0.5, 0.52), Vector2(GBX1 + 0.5, 0)]), 16,
		STEEL, [false, false, true, false]).xf(Transform3D(Basis(), Vector3(0, GTY, 0))))
	return p

## bloco da massa preso no cano (o capuz e o poste vão por cima) e o ressalto da baioneta embaixo
const FS_B := 3.3                   # topo do bloco da massa (de onde sobem as pernas do capuz e o poste)
func front_block() -> Part:
	var pts := circle(1.2, 24)
	pts.append_array(_pv([Vector2(-0.72, FS_B + 0.1), Vector2(0.72, FS_B + 0.1)]))
	var hull := Geometry2D.convex_hull(pts)
	if hull.size() > 1 and hull[0].is_equal_approx(hull[hull.size() - 1]):
		hull.remove_at(hull.size() - 1)
	var p := prism(hull, FSX - 1.4, FSX + 1.4, 0.12, RECV, 2, FRONT)
	p.add(prism(fillet(_pv([Vector2(FSX - 1.2, -1.0), Vector2(FSX + 1.2, -1.0), Vector2(FSX + 1.2, -1.75), Vector2(FSX - 0.7, -1.75)]), 0.15, 2),
		-0.45, 0.45, 0.05, RECV, 1))
	p.add(prism(rrect(FSX - 1.2, -2.05, FSX + 1.2, -1.7, 0.1, 1), -0.75, 0.75, 0.04, RECV, 1))
	return p

## quebra-chamas: porca sextavada atrás, corpo cônico com três fendas compridas e a coroa de seis dentes rasos
func muzzle() -> Part:
	var body := lathe(_pv([Vector2(MZ0 + 0.9, 0), Vector2(MZ0 + 0.9, 1.0), Vector2(MZ0 + 1.3, 1.02), Vector2(MZ1 - 0.5, 1.22), Vector2(MZ1, 1.15),
		Vector2(MZ1, 0)]), 24, BLK, [false, true, false, true, false])
	var cuts := [lathe(_pv([Vector2(MZ0 + 1.6, 0), Vector2(MZ0 + 1.6, 0.62), Vector2(MZ1 + 1.0, 0.75), Vector2(MZ1 + 1.0, 0)]), 20, DARK)]
	for k in 3:
		var a := -PI * 0.5 + TAU * float(k) / 3.0
		cuts.append(prism(rrect(MZ0 + 2.6, -0.17, MZ1 - 1.0, 0.17, 0.17, 3), 0.3, 2.0, 0.0, BLK).xf(Transform3D(Basis(Vector3(1, 0, 0), a), Vector3.ZERO)))
	for k in 6:
		var a := TAU * float(k) / 6.0
		cuts.append(prism(rrect(MZ1 - 0.35, -0.25, MZ1 + 0.5, 0.25, 0.1, 2), 0.7, 2.0, 0.0, BLK).xf(Transform3D(Basis(Vector3(1, 0, 0), a), Vector3.ZERO)))
	var p := await csg([body], cuts, "quebra-chamas")
	p.add(screw(Vector3(MZ0, 0, 0), Vector3(MZ0 + 1.0, 0, 0), 1.18, BLK, 6))
	return p

## trilho em cima da tampa
func rail(x0: float, x1: float) -> Part:
	var dy := RT - 3.87
	var base := _pv([Vector2(-0.8, 2.5), Vector2(0.8, 2.5), Vector2(0.8, 3.37 + dy), Vector2(1.06, 3.6 + dy), Vector2(-1.06, 3.6 + dy),
		Vector2(-0.8, 3.37 + dy)])
	var p := prism(base, x0, x1, 0.04, BLK, 1, FRONT)
	var tooth := _pv([Vector2(-1.06, 3.52 + dy), Vector2(1.06, 3.52 + dy), Vector2(1.08, 3.62 + dy), Vector2(1.08, 3.79 + dy), Vector2(1.0, RT),
		Vector2(-1.0, RT), Vector2(-1.08, 3.79 + dy), Vector2(-1.08, 3.62 + dy)])
	var x := x0 + 0.26
	while x + 0.477 <= x1 - 0.1:
		p.add(stack(tooth, [[0.0, x + 0.477, false], [0.0, x, false]], BLK, FRONT, -2, -2, [false, false, false, true, false, true, false, false]))
		x += 1.0
	return p

## alça: placa com o entalhe em U (o topo da placa é a linha de mira) e a barra branca embaixo do entalhe; rebate para
## a frente em cima do bloco
func rear_sight(folded: bool) -> Part:
	var b0 := RS_B
	var pv := Vector2(RSX + 0.16, b0 + 0.12)
	var plate := prism(fillet(_pv([Vector2(-0.86, b0 - 0.03), Vector2(0.86, b0 - 0.03), Vector2(0.86, b0 + 0.55), Vector2(1.05, b0 + 0.7),
		Vector2(1.05, SIGHT_Y - 0.25), Vector2(0.8, SIGHT_Y), Vector2(-0.8, SIGHT_Y), Vector2(-1.05, SIGHT_Y - 0.25), Vector2(-1.05, b0 + 0.7),
		Vector2(-0.86, b0 + 0.55)]), 0.12, 2), RSX - 0.16, RSX + 0.16, 0.03, BLK, 1, FRONT)
	var notch := prism(rrect(-0.19, SIGHT_Y - 0.52, 0.19, SIGHT_Y + 1.0, 0.19, 4), RSX - 0.5, RSX + 0.5, 0.0, BLK, 1, FRONT)
	var tw: Part = await csg([plate], [notch], "alça")
	tw.add(prism(rrect(-0.055, SIGHT_Y - 1.12, 0.055, SIGHT_Y - 0.62, 0.03, 1), RSX - 0.18, RSX - 0.12, 0.0, WHITE, 1, FRONT))
	tw.add(pin(pv.x, pv.y, 0.16, -1.3, 1.3, STEEL, 10))
	if folded:
		tw.xf(about_s(pv, -PI * 0.5))
	return tw

## massa: capuz redondo (anel) em duas pernas, o poste no meio com o ponto amarelo atrás da ponta; rebate para trás
func front_sight(folded: bool) -> Part:
	var base_top := FS_B
	var pv := Vector2(FSX - 0.9, base_top + 0.05)
	var yc := SIGHT_Y - 0.15
	var tw := Part.new()
	tw.add(lathe(_pv([Vector2(FSX - 0.75, 1.0), Vector2(FSX - 0.75, 1.18), Vector2(FSX + 0.75, 1.18), Vector2(FSX + 0.75, 1.0)]), 28, BLK,
		[false, true, false, true], true).xf(Transform3D(Basis(), Vector3(0, yc, 0))))
	for sd in [1.0, -1.0]:
		tw.add(_side(prism(fillet(_pv([Vector2(FSX - 0.55, base_top - 0.1), Vector2(FSX + 0.55, base_top - 0.1), Vector2(FSX + 0.4, yc - 0.6),
			Vector2(FSX - 0.4, yc - 0.6)]), 0.1, 1), 0.72, 0.95, 0.03, BLK, 1), float(sd)))
	tw.add(prism(_pv([Vector2(-0.2, base_top - 0.1), Vector2(0.2, base_top - 0.1), Vector2(0.09, SIGHT_Y), Vector2(-0.09, SIGHT_Y)]), FSX - 0.12, FSX + 0.12,
		0.0, BLK, 1, FRONT))
	if not folded:
		tw.add(lathe(_pv([Vector2(FSX - 0.15, 0), Vector2(FSX - 0.15, 0.075), Vector2(FSX - 0.1, 0.075), Vector2(FSX - 0.1, 0)]), 12, GLOW).xf(
			Transform3D(Basis(), Vector3(0, SIGHT_Y - 0.14, 0))))
	tw.add(pin(pv.x, pv.y, 0.16, -0.98, 0.98, STEEL, 10))
	if folded:
		tw.xf(about_s(pv, PI * 0.5))
	return tw

# ---------------- pente ----------------
## cartucho deitado no pente (aro e base de latão atrás, bala de cobre na frente): no espaço do pente
func round_lying(v: float, s: float) -> Part:
	var prof := _pv([Vector2(-3.85, 0), Vector2(-3.85, 0.68), Vector2(-3.74, 0.72), Vector2(-3.68, 0.62), Vector2(0.1, 0.575), Vector2(0.55, 0.435),
		Vector2(1.5, 0.425), Vector2(1.5, 0.395), Vector2(2.45, 0.395), Vector2(3.35, 0.25), Vector2(3.72, 0.1), Vector2(3.85, 0)])
	var mats := [BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, COPPER, COPPER, COPPER, COPPER]
	return lathe(prof, 10, BRASS, [false, true, false, false, true, false, false, false, false, false, false], false, mats).xf(
		Transform3D(Basis(), Vector3(0, v, s)))

## eixo do cartucho n do pente (v, s): o de cima no meio, os outros em duas fileiras desencontradas
static func slot_at(n: int) -> Vector2:
	if n == 1:
		return Vector2(MV1, 0.0)
	return Vector2(MV2 - float(n - 2) * MPITCH, MSX * (1.0 if n % 2 == 0 else -1.0))

## pente de polímero cinza-chumbo (no espaço da arma): corpo oco, lábios em cima, ressalto da frente (engata na caixa) e
## o da trava atrás, fresta dos dois lados mostrando os estojos, grade de quadrados em relevo na frente, base preta com o
## botão, dez cartuchos e o transportador
func magazine() -> Part:
	var adds := [prism(rrect(-MD, -MW, MD, MW, 0.4, 3), 0.0, MBOT, 0.12, MAGP, 2, TOP)]
	var subs := []
	subs.append(stack(rrect(-MD + 0.22, -MW + 0.22, MD - 0.22, MW - 0.22, 0.25, 3), [[0.0, 0.6, false], [0.0, MBOT + 0.35, false]], MAGP, TOP))
	adds.append(prism(rrect(MD - 0.15, -0.7, MD + 0.42, 0.7, 0.12, 2), -0.05, -0.75, 0.05, MAGP, 1, TOP))
	adds.append(prism(rrect(-MD - 0.32, -0.55, -MD + 0.1, 0.55, 0.1, 2), -0.85, -1.25, 0.04, MAGP, 1, TOP))
	var win := rrect(-2.75, -8.6, -2.25, -1.9, 0.24, 3)
	for sd in [1.0, -1.0]:
		adds.append(_side(prism(rrect(-MD + 0.25, 0.5, 1.4, MW - 0.05, 0.12, 2), 0.0, -0.42, 0.06, MAGP, 1, TOP), float(sd)))
		subs.append(_side(prism(win, MW - 0.5, MW + 0.5, 0.0, MAGP), float(sd)))
		for row in 6:
			for col in 2:
				var uc := 0.85 + 1.45 * float(col)
				var vc := -2.4 - 1.25 * float(row)
				adds.append(_side(prism(rrect(uc - 0.55, vc - 0.48, uc + 0.55, vc + 0.48, 0.15, 2), MW - 0.05, MW + 0.12, 0.0, MAGR), float(sd)))
	var p: Part = await csg(adds, subs, "pente")
	p.add(prism(rrect(-MD - 0.22, -MW - 0.16, MD + 0.3, MW + 0.16, 0.45, 3), MBOT + 0.2, MBOT - 0.75, 0.2, BLK, 2, TOP))
	p.add(vcyl(-1.6, 0.0, MBOT - 0.85, MBOT - 0.7, 0.32, STEEL, 12))
	for n in range(1, 11):
		var q := slot_at(n)
		p.add(flag(round_lying(q.x, q.y), SLOT * n))
	var vb := MV2 - 8.0 * MPITCH - 0.62 - 0.05
	p.add(flag(prism(rrect(-MD + 0.27, -MW + 0.27, MD - 0.27, MW - 0.27, 0.2, 3), vb, vb - 0.6, 0.1, FOLL, 1, TOP), SLOT * 15))
	return flag(p.xf(mag_xf()), MAGF)

## estojo vazio de 7,62 com aro (centro na origem, boca para a frente): latão, a espoleta e a boca escura
func casing() -> Part:
	var p := lathe(_pv([Vector2(-2.68, 0), Vector2(-2.68, 0.68), Vector2(-2.57, 0.72), Vector2(-2.51, 0.62), Vector2(1.27, 0.575), Vector2(1.72, 0.435),
		Vector2(2.68, 0.425), Vector2(2.68, 0.37), Vector2(1.85, 0.37), Vector2(1.85, 0)]), 14, BRASS,
		[false, true, false, false, true, false, true, false, false], false, [BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, DARK, DARK])
	p.add(lathe(_pv([Vector2(-2.7, 0), Vector2(-2.7, 0.27), Vector2(-2.66, 0.27), Vector2(-2.66, 0)]), 12, BRIGHT))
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
	common.add(await trigger_group())
	common.add(await stock())
	common.add(cheek())
	common.add(await butt_pad())
	common.add(barrel())
	common.add(gas_tube())
	common.add(sight_block())
	common.add(await handguard())
	common.add(hg_rings())
	common.add(gas_block())
	common.add(front_block())
	common.add(await muzzle())
	common.add(rail(1.6, 21.2))
	var mag: Part = await magazine()
	common.add(mag)
	print("peças prontas em ", Time.get_ticks_msec() - t0, " ms")
	var up := Part.new()
	up.add(common)
	up.add(sight_tower())
	up.add(await rear_sight(false))
	up.add(front_sight(false))
	var fo := Part.new()
	fo.add(common)
	fo.add(sight_tower())
	fo.add(await rear_sight(true))
	fo.add(front_sight(true))
	var mat := material()
	if OS.get_cmdline_user_args().has("--sem-miras"):
		# lendária com mira especial (scripts/gun_skin.gd): a mesma arma sem a alça, a torre dela e a massa, em <OUT>_s.res;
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
	print("SVD pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	var gy := -7.0
	print("  G=[%.2f, %.1f] GA=[%.2f, -4.4, %.2f, -11.8] SR=[%.2f, %.2f] SF=[%.2f, %.2f] M=[%.2f, 0.0] HG=[%.2f, %.2f, %.2f, %.2f] R=[%.2f, %.2f]" % [
		_gax(gy) - X0, gy, _gax(-4.4) - X0, _gax(-11.8) - X0, RSX - X0, SIGHT_Y, FSX - X0, SIGHT_Y, MZ1 - X0, HX0 + 0.9 - X0, HX1 - 1.3 - X0,
		(HY0 + HY1) * 0.5, HW, 11.4 - X0, RT])
	print("  MG=[%.2f, %.2f] MK=%.1f MR=[%.2f, %.2f] CH=[%.2f, %.2f, %.2f] EJ=[%.2f, 0.2, %.2f] GI=[%.2f, -4.75, -0.8] GT=[%.2f, -4.1, -2.35]" % [
		MTOP.x - X0, MTOP.y, MRAKE, MD, WELL_V, CHX - X0, CHY, -RW - 1.5, 16.2 - X0, RW + 0.1, 7.25 - X0, _gax(-4.1) - 0.2 - X0])
	# pontas do pente (para ele quicar e deitar no chão): no espaço do modelo do pente, cm
	var rot := Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(MRAKE)), Vector3.ZERO)
	var mb := []
	for c in [Vector3(MD + 0.3, MBOT - 0.75, MW + 0.16), Vector3(MD + 0.3, MBOT - 0.75, -MW - 0.16), Vector3(-MD - 0.22, MBOT - 0.75, MW + 0.16),
		Vector3(-MD - 0.22, MBOT - 0.75, -MW - 0.16), Vector3(MD + 0.42, -0.05, 0.7), Vector3(MD + 0.42, -0.05, -0.7), Vector3(-MD, 0.0, MW),
		Vector3(-MD, 0.0, -MW), Vector3(3.85, MV1, 0.0)]:
		var q: Vector3 = rot * (c as Vector3)
		mb.append("[%.2f, %.2f, %.2f]" % [q.z, q.y, -q.x])
	print("  MB=[", ", ".join(mb), "] ML=[0, %.2f]" % (MW + 0.16))
	quit()
