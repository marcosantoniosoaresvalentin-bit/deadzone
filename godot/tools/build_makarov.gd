## Monta a Makarov do Deadzone: pistola compacta de 9 mm, toda de aço, fictícia (desenho próprio, não copia arma real
## nem de jogo), feita só com código, peça por peça: ferrolho de aço oxidado com o topo todo redondo, o nariz afinando na
## frente em volta do cano (a mola fica em volta dele, sem vareta), frisos retos no meio, a trava na esquerda atrás e a
## janela de ejeção na direita mostrando a câmara redonda do cano; armação do mesmo aço com a capa comprida, o
## guarda-mato redondo e a cauda curta; cão exposto de espora com o furo de alívio e os sulcos; punho envolvido por uma
## peça só de baquelite castanho-avermelhada quadriculada (lados e costas), com a borda lisa, um medalhão redondo em cada
## lado e o parafuso atrás; argola de fiel no pé do punho; retém do ferrolho e botão do pente na esquerda; alça de
## entalhe quadrado com o traço branco embaixo e a lâmina da massa com a tinta vermelha atrás. Pente de 8 (uma fileira)
## de aço azulado com a base de aço e dois furos de conferência na direita (4 e 8) mostrando o latão.
##   godot --headless --path . -s res://tools/build_makarov.gd [-- --no-ao]
## Saída: assets/weapons/mkdz.res (a arma) e mkdz_pente.res (o pente sozinho, para a troca: origem no meio da boca dele,
## mesmos eixos da arma). O estojo vazio que sai pela janela é o de 9 mm da M9 (estojo9dz.res).
## Desenho em cm: x para a frente (0 = traseira do ferrolho), y para cima (0 = eixo do cano), s para a direita.
## Modelo: metros, cano para -Z, origem na boca do pente (x = X0, y = OY). O punho tem a inclinação e a grossura do da
## M9 (as mãos pegam do mesmo jeito), só que mais curto.
## O ferrolho (com as miras, a trava e o extrator) leva COLOR.a = 0 (anda com "ferrolho") e o pente 2/3 (some com
## "pente"); os cartuchos do pente levam a posição em UV2.x (assets/weapons/mkdz.gdshader).
extends "res://tools/dz_kit.gd"

const X0 := 5.0
const OY := -1.5
const OUT := "res://assets/weapons/mkdz.res"
const OUT_P := "res://assets/weapons/mkdz_pente.res"
const SHADER_S := "res://assets/weapons/mkdz.gdshader"
const TEX_W := "res://assets/weapons/akdz_w.png"

const SLIDE := 0      # aço oxidado do ferrolho
const FRAME := 1      # aço oxidado da armação
const BAKC := 2       # baquelite quadriculada
const BASE := 5       # base do pente (aço)
const RED := 6        # tinta vermelha da massa
const COPPER := 8     # ponta dos cartuchos
const BRASS := 10
const BARREL := 11    # cano de aço oxidado
const MAGB := 12      # corpo do pente (aço azulado)
const WHITE := 13
const RINGM := 14     # argola de fiel
const BAKL := 15      # baquelite lisa

# ferrolho
const SX1 := 16.2                   # frente
const SW := 1.25                    # meia largura (e raio do topo redondo)
const SY0 := -1.3                   # fundo (em cima da armação)
const SY1 := 1.55                   # topo
const YC := SY1 - SW                # centro do arco do topo
const ST := 2.25                    # topo da alça e da massa (mesma altura)
const NB := 1.85                    # fundo do entalhe da alça
const SIGHT_Y := 2.05               # linha de mira: meio do entalhe e da tinta vermelha da massa
const BO := 3.0                     # curso do ferrolho (cm)
const NOSE := 14.6                  # o nariz começa a afinar aqui
# cano
const CHX := 6.6                    # traseira da câmara (face do ferrolho)
const BR := 0.6
const MZ := 16.05                   # boca
# armação
const FW := 1.25                    # meia largura
const FY_D := -2.85                 # fundo da capa
const FX1 := 15.4                   # frente da capa
# punho: o eixo do pente, inclinado RAKE graus, passa pela boca do pente MTOP
const MTOP := Vector2(5.0, -1.5)
const RAKE := 17.0
const GD := 2.65                    # meia profundidade (frente-trás) da armação
const GWP := 1.64                   # meia largura com a baquelite
const GRIP_T := 9.6                 # fundo do punho (ao longo do eixo, a partir da boca)
const MAG_L := 10.1                 # comprimento do pente (da boca até o fundo da base)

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
## anel (toro) em volta de um eixo paralelo a s passando por (x, y), no plano s = s0: raio R, grossura r
func sring(x: float, y: float, s0: float, R: float, r: float, mat: int, seg := 18) -> Part:
	var prof := PackedVector2Array()
	for k in 8:
		var a := TAU * float(k) / 8.0
		prof.append(Vector2(s0 + cos(a) * r, R + sin(a) * r))
	return lathe(prof, seg, mat, [], true).xf(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(x, y, 0)))

# ---------------- ferrolho ----------------
## seção (s, y) do ferrolho: lados retos, o topo um meio círculo e as quinas de baixo chanfradas; d < 0 encolhe (a
## traseira toda, o nariz só dos lados e de cima: o fundo fica reto até a frente)
static func sl_sec(d: float, nose := false) -> PackedVector2Array:
	var w := SW + d
	var y0 := SY0 if nose else SY0 - d
	var cb := maxf(0.03, 0.1 + 0.586 * d)
	var out := PackedVector2Array([Vector2(-w + cb, y0), Vector2(w - cb, y0), Vector2(w, y0 + cb)])
	for k in 13:
		out.append(Vector2(0.0, YC) + Vector2.from_angle(PI * float(k) / 12.0) * w)
	out.append(Vector2(-w, y0 + cb))
	return out

func slide() -> Part:
	var xs := [0.0, 0.12, NOSE, SX1 - 0.45, SX1 - 0.15, SX1]
	var body := loft([sl_sec(-0.1), sl_sec(0.0), sl_sec(0.0), sl_sec(-0.1, true), sl_sec(-0.28, true), sl_sec(-0.4, true)], xs, SLIDE,
		[true, false, false, false, true])
	var cuts := []
	# oco na frente da face do ferrolho (o cano fica aí) e aberto embaixo
	cuts.append(prism(rrect(CHX - 0.02, SY0 - 0.4, 15.85, 0.85, 0.12, 2), -0.85, 0.85, 0.0, DARK))
	# furo do cano na frente
	cuts.append(lathe(_pv([Vector2(15.7, 0), Vector2(15.7, 0.66), Vector2(17.0, 0.66), Vector2(17.0, 0)]), 22, DARK))
	# janela de ejeção na direita (passa por cima até perto do meio)
	cuts.append(prism(rrect(6.8, -0.25, 9.7, 2.4, 0.3, 3), 0.3, 2.5, 0.0, SLIDE))
	# frisos retos no meio, dos dois lados
	for k in 11:
		var x := 2.6 + 0.22 * float(k)
		for sd in [1.0, -1.0]:
			cuts.append(capsule3(Vector3(x, -1.05, sd * (SW + 0.015)), Vector3(x, 0.22, sd * (SW + 0.015)), 0.075, SLIDE, 3))
	# canal do cão atrás (o ferrolho corre por cima dele)
	cuts.append(prism(rrect(-0.6, SY0 - 0.4, BO + 0.45, 0.68, 0.15, 2), -0.45, 0.45, 0.0, DARK))
	var p := await csg([body], cuts, "ferrolho")
	# extrator na direita, atrás da janela
	p.add(prism(fillet(_pv([Vector2(5.6, 0.2), Vector2(6.85, 0.2), Vector2(6.95, 0.45), Vector2(6.8, 0.66), Vector2(5.6, 0.66)]), 0.1, 2),
		SW - 0.05, SW + 0.06, 0.03, STEEL, 1))
	p.add(scyl(5.95, 0.43, 0.08, SW + 0.02, SW + 0.08, STEEL, 10))
	# trava na esquerda atrás: disco no pino e a aba para trás com sulcos
	var lev := prism(fillet(_pv([Vector2(1.6, 0.3), Vector2(0.4, 0.42), Vector2(0.15, 0.18), Vector2(0.22, -0.32), Vector2(1.6, -0.5)]), 0.12, 2),
		-SW - 0.13, -SW + 0.02, 0.04, STEEL, 1)
	lev.add(scyl(1.6, -0.1, 0.42, -SW - 0.13, -SW + 0.02, STEEL, 16))
	var gr := []
	for x in [0.38, 0.6, 0.82]:
		gr.append(capsule3(Vector3(float(x), -0.7, -SW - 0.15), Vector3(float(x), 0.8, -SW - 0.15), 0.045, STEEL, 3))
	p.add(await csg([lev], gr, "trava"))
	p.add(scyl(1.6, -0.1, 0.13, -SW - 0.16, -SW - 0.1, BRIGHT, 10))
	if not OS.get_cmdline_user_args().has("--sem-miras"):   # lendária com mira especial: sem alça e massa
		# alça: bloco com o entalhe quadrado e o traço branco embaixo dele, atrás
		var rs := prism(_pv([Vector2(0.6, 1.2), Vector2(1.95, 1.2), Vector2(1.95, SY1 + 0.15), Vector2(1.6, ST), Vector2(0.6, ST)]), -0.72, 0.72, 0.05, BLK, 1)
		var notch := prism(_pv([Vector2(-0.2, NB), Vector2(0.2, NB), Vector2(0.2, 3.5), Vector2(-0.2, 3.5)]), 0.3, 2.3, 0.0, BLK, 1, FRONT)
		var rsc: Part = await csg([rs], [notch], "alça")
		rsc.add(prism(rrect(-0.055, SY1 + 0.02, 0.055, NB - 0.04, 0.025, 1), 0.565, 0.61, 0.0, WHITE, 1, FRONT))
		p.add(rsc)
		# massa: base na rampa e a lâmina com a tinta vermelha atrás
		p.add(prism(_pv([Vector2(14.1, SY1 - 0.25), Vector2(15.4, SY1 - 0.25), Vector2(15.25, SY1 + 0.08), Vector2(14.4, SY1 + 0.08)]), -0.32, 0.32, 0.03, BLK, 1))
		p.add(prism(_pv([Vector2(14.45, SY1 - 0.05), Vector2(15.1, SY1 - 0.05), Vector2(14.95, ST), Vector2(14.45, ST)]), -0.13, 0.13, 0.025, BLK, 1))
		p.add(prism(rrect(-0.1, 1.9, 0.1, ST - 0.04, 0.03, 1), 14.415, 14.46, 0.0, RED, 1, FRONT))
	return flag(p, MOV)

# ---------------- cano ----------------
## cano fixo: a câmara redonda (aparece na janela, com a boca escura atrás), o tubo e a boca com a coroa
func barrel() -> Part:
	var p := lathe(_pv([Vector2(CHX, 0), Vector2(CHX, 0.75), Vector2(9.75, 0.75), Vector2(9.9, BR), Vector2(MZ - 0.08, BR), Vector2(MZ, BR - 0.08),
		Vector2(MZ, 0.42), Vector2(MZ - 1.2, 0.42), Vector2(MZ - 1.2, 0)]), 24, BARREL, [false, true, false, false, true, false, false, false], false,
		[BARREL, BARREL, BARREL, BARREL, BARREL, BARREL, DARK, DARK])
	p.add(disc(CHX - 0.02, CHX + 0.03, 0.45, 0.0, 0.0, DARK, 18))
	return p

# ---------------- armação ----------------
## ponta redonda da cauda curta (atrás, por cima da mão), de baixo para cima
static func tang_tip() -> PackedVector2Array:
	var out := PackedVector2Array()
	for a in [-80.0, -115.0, -150.0, 180.0, 150.0, 115.0]:
		out.append(Vector2(-0.75, -1.95) + Vector2.from_angle(deg_to_rad(a)) * 0.34)
	return out

func frame() -> Part:
	var ft := gpy(-3.05, GD)
	var A := fillet(_pv([Vector2(-0.6, SY0), Vector2(FX1 - 0.35, SY0), Vector2(FX1, SY0 - 0.35), Vector2(FX1, FY_D + 0.45), Vector2(FX1 - 0.45, FY_D),
		Vector2(12.6, FY_D), Vector2(12.2, -3.05), ft, gp(GRIP_T, GD), gp(GRIP_T, -GD), gp(1.96, -GD), Vector2(1.0, -2.45), Vector2(0.1, -2.35),
		Vector2(-0.45, -2.28)]) + tang_tip(), 0.25, 3)
	var body := prism(A, -FW, FW, 0.16, FRAME, 2)
	# guarda-mato redondo (mais fino que a armação)
	var B := fillet(_pv([Vector2(12.1, -2.75), Vector2(12.9, -2.75), Vector2(13.35, -3.4), Vector2(13.45, -4.4), Vector2(13.1, -5.5), Vector2(12.2, -6.15),
		Vector2(7.4, -6.3), Vector2(6.5, -6.0), Vector2(6.25, -3.0)]), 0.5, 3)
	var guard := prism(B, -0.55, 0.55, 0.16, FRAME, 2)
	var cuts := []
	cuts.append(prism(fillet(_pv([gpy(-3.05, GD - 0.08), Vector2(12.2, -3.05), Vector2(12.6, -3.6), Vector2(12.68, -4.45), Vector2(12.4, -5.3),
		Vector2(11.8, -5.65), gpy(-5.65, GD - 0.08)]), 0.4, 3), -2.5, 2.5, 0.0, FRAME))
	# rasgo do cão atrás
	cuts.append(prism(fillet(_pv([Vector2(-0.5, 1.0), Vector2(-0.5, -2.45), Vector2(0.95, -2.45), Vector2(0.95, 1.0)]), 0.12, 2), -0.45, 0.45, 0.0, DARK))
	var p := await csg([body, guard], cuts, "armação")
	# pinos: gatilho, cão e o do retém na direita
	p.add(scyl(8.45, -2.45, 0.15, -FW - 0.03, FW + 0.03, STEEL, 12))
	p.add(scyl(HAM_P.x, HAM_P.y, 0.14, -FW - 0.03, FW + 0.03, STEEL, 12))
	p.add(scyl(11.2, -1.6, 0.15, FW - 0.02, FW + 0.05, STEEL, 12))
	return p

## punho de baquelite de uma peça só (lados e costas): borda lisa, o quadriculado rebaixado nos lados e nas costas, um
## medalhão redondo liso em cada lado com o anel saltado, o parafuso nas costas e a argola de fiel no pé
func grip() -> Part:
	var poly := fillet(_pv([gp(1.75, -GD - 0.03), Vector2(3.9, -2.78), Vector2(4.95, -3.2), Vector2(5.3, -4.15), gp(2.75, GD - 0.6),
		gp(GRIP_T - 0.02, GD - 0.6), gp(GRIP_T - 0.02, -GD - 0.03)]), 0.5, 3)
	var w := prism(poly, -GWP, GWP, 0.32, BAKL, 3)
	var field := off(poly, -0.36)
	var cuts := []
	cuts.append(recess(field, GWP, GWP - 0.05, BAKC, BAKL, 0.03))
	cuts.append(recess(field, GWP, GWP - 0.05, BAKC, BAKL, 0.03).xf(mirror_s()))
	var p: Part = await csg([w], cuts, "punho")
	# costas quadriculadas (a face de trás, abaixo da cauda)
	var n3 := Vector3(nvec().x, nvec().y, 0.0)
	p = paint(p, func(c: Vector3, nr: Vector3, code: int) -> int:
		if code == BAKL and nr.normalized().dot(-n3) > 0.9 and c.y < -4.2 and c.y > -10.6 and absf(c.z) < GWP - 0.36:
			return BAKC
		return code)
	# medalhões
	var q := gp(3.35, -0.25)
	for sd in [1.0, -1.0]:
		var m := slathe(_pv([Vector2(GWP - 0.1, 0), Vector2(GWP - 0.1, 0.62), Vector2(GWP - 0.035, 0.62), Vector2(GWP - 0.005, 0.59), Vector2(GWP - 0.005, 0)]),
			22, BAKL, q.x, q.y, [false, false, true, false])
		m.add(sring(q.x, q.y, GWP - 0.005, 0.4, 0.05, BAKL, 22))
		m.add(slathe(_pv([Vector2(GWP - 0.06, 0), Vector2(GWP - 0.06, 0.12), Vector2(GWP + 0.025, 0.12), Vector2(GWP + 0.04, 0.09), Vector2(GWP + 0.04, 0)]),
			12, BAKL, q.x, q.y, [false, false, true, false]))
		if sd < 0.0:
			m.xf(mirror_s())
		p.add(m)
	# parafuso nas costas
	var n2 := nvec()
	var sc := gp(6.1, -GD - 0.03)
	p.add(screw(Vector3(sc.x + n2.x * 0.06, sc.y + n2.y * 0.06, 0.0), Vector3(sc.x - n2.x * 0.06, sc.y - n2.y * 0.06, 0.0), 0.27, STEEL, 18))
	var d2 := dvec() * 0.17
	var a1 := sc - n2 * 0.065
	p.add(prism(_pv([a1 - d2 - n2 * 0.02, a1 + d2 - n2 * 0.02, a1 + d2 + n2 * 0.02, a1 - d2 + n2 * 0.02]), -0.025, 0.025, 0.0, DARK))
	# argola de fiel no pé, atrás: o pino saindo das costas e o anel pendurado
	var st := gp(GRIP_T - 0.55, -GD - 0.03)
	p.add(screw(Vector3(st.x + n2.x * 0.1, st.y + n2.y * 0.1, 0.0), Vector3(st.x - n2.x * 0.3, st.y - n2.y * 0.3, 0.0), 0.15, RINGM, 12))
	var rc := st - n2 * 0.55 + dvec() * 0.05
	p.add(sring(rc.x, rc.y, 0.0, 0.34, 0.075, RINGM, 20))
	return p

## gatilho curvo (a face côncava para o dedo)
func trigger() -> Part:
	return prism(fillet(_pv([Vector2(8.2, -2.6), Vector2(8.85, -2.6), Vector2(8.88, -3.1), Vector2(9.02, -3.6), Vector2(9.25, -4.05), Vector2(9.58, -4.45),
		Vector2(9.85, -4.7), Vector2(9.72, -5.02), Vector2(9.35, -4.98), Vector2(9.02, -4.75), Vector2(8.72, -4.42), Vector2(8.48, -3.95),
		Vector2(8.32, -3.4), Vector2(8.22, -2.9)]), 0.1, 2), -0.3, 0.3, 0.08, BLK, 1)

## cão de espora em repouso (encostado atrás do ferrolho): base redonda em volta do pino, corpo subindo, a espora
## curvada para trás com os sulcos em cima e o furo de alívio
const HAM_P := Vector2(0.2, -1.75)
func hammer() -> Part:
	var poly := _pv([Vector2(0.2, -2.25), Vector2(0.55, -2.1), Vector2(0.7, -1.75), Vector2(0.6, -1.4), Vector2(-0.03, -1.0), Vector2(-0.06, 0.1),
		Vector2(-0.22, 0.45), Vector2(-0.55, 0.62), Vector2(-0.95, 0.66), Vector2(-1.3, 0.55), Vector2(-1.45, 0.35), Vector2(-1.32, 0.2),
		Vector2(-0.88, 0.14), Vector2(-0.62, -0.2), Vector2(-0.42, -0.9), Vector2(-0.25, -1.55), Vector2(-0.2, -2.05)])
	var h := prism(fillet(poly, 0.1, 2), -0.38, 0.38, 0.07, STEEL, 2)
	var cuts := []
	cuts.append(scyl(-0.42, 0.0, 0.17, -1.0, 1.0, DARK, 14))
	for c in [Vector2(-0.62, 0.66), Vector2(-0.86, 0.69), Vector2(-1.1, 0.66), Vector2(-1.3, 0.58)]:
		cuts.append(capsule3(Vector3(c.x, c.y, -0.9), Vector3(c.x, c.y, 0.9), 0.05, STEEL, 3))
	return await csg([h], cuts, "cão")

## comandos da esquerda: retém do ferrolho (pino na frente, apoio do polegar atrás) e o botão do pente
func controls() -> Part:
	var p := Part.new()
	var lev := prism(fillet(_pv([Vector2(11.6, -1.34), Vector2(11.55, -1.85), Vector2(10.9, -1.98), Vector2(8.6, -1.82), Vector2(7.6, -1.8),
		Vector2(7.35, -1.55), Vector2(7.5, -1.34)]), 0.1, 2), -FW - 0.14, -FW + 0.02, 0.04, STEEL, 1)
	var gr := []
	for x in [7.7, 7.92, 8.14]:
		gr.append(capsule3(Vector3(float(x), -2.2, -FW - 0.16), Vector3(float(x), -1.0, -FW - 0.16), 0.045, STEEL, 3))
	p.add(await csg([lev], gr, "retém"))
	p.add(scyl(11.2, -1.6, 0.2, -FW - 0.2, -FW - 0.08, STEEL, 12))
	p.add(slathe(_pv([Vector2(-FW + 0.1, 0), Vector2(-FW + 0.1, 0.38), Vector2(-GWP - 0.1, 0.38), Vector2(-GWP - 0.17, 0.31), Vector2(-GWP - 0.17, 0)]),
		18, BLK, 5.95, -4.0, [false, false, true, false]))
	return p

# ---------------- pente ----------------
## pente de 8 em uma fileira (no espaço da arma, encaixado): corpo de aço com a frente redonda e os lábios, base de aço,
## dois furos de conferência na direita (o latão aparece se tem munição até ali) e o cartucho de cima
const MARKS := [[4, -3.4], [8, -7.3]]
func magazine() -> Part:
	var body := prism(fillet(_pv([Vector2(-1.45, -0.62), Vector2(0.95, -0.62), Vector2(1.45, -0.3), Vector2(1.45, 0.3), Vector2(0.95, 0.62),
		Vector2(-1.45, 0.62)]), 0.15, 2), -MAG_L + 0.45, -0.3, 0.04, MAGB, 1, TOP)
	body.add(prism(fillet(_pv([Vector2(-1.35, -0.48), Vector2(1.2, -0.48), Vector2(1.36, -0.22), Vector2(1.36, 0.22), Vector2(1.2, 0.48),
		Vector2(-1.35, 0.48)]), 0.1, 2), -0.4, 0.0, 0.04, MAGB, 1, TOP))
	var cuts := []
	for mk in MARKS:
		cuts.append(slathe(_pv([Vector2(0.3, 0), Vector2(0.3, 0.16), Vector2(0.9, 0.16), Vector2(0.9, 0)]), 12, DARK, -0.45, float(mk[1])))
	var p: Part = await csg([body], cuts, "pente")
	for mk in MARKS:
		p.add(flag(slathe(_pv([Vector2(0.42, 0), Vector2(0.42, 0.155), Vector2(0.46, 0.155), Vector2(0.46, 0)]), 12, BRASS, -0.45, float(mk[1])),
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

## base do pente (no espaço do pente): chapa de aço com a aba da frente
func base_plate() -> Part:
	return prism(fillet(_pv([Vector2(-1.9, -0.76), Vector2(1.55, -0.76), Vector2(1.95, -0.45), Vector2(1.95, 0.45), Vector2(1.55, 0.76), Vector2(-1.9, 0.76)]),
		0.22, 3), -MAG_L, -MAG_L + 0.5, 0.1, BASE, 2, TOP)


func _run() -> void:
	await process_frame
	ox = X0
	oy = OY
	var t0 := Time.get_ticks_msec()
	var gun := Part.new()
	gun.add(await slide())
	gun.add(barrel())
	gun.add(await frame())
	gun.add(await grip())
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
	print("Makarov pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	print("  SR=[%.2f, %.2f] SF=[%.2f, %.2f] M=[%.2f, %.2f] EJ=[%.2f, %.2f, %.2f] R=[%.2f, %.2f] CH=[%.2f, %.2f]" % [0.6 - X0, SIGHT_Y - OY,
		14.45 - X0, SIGHT_Y - OY, MZ - X0, -OY, 8.25 - X0, 0.6 - OY, SW, 3.5 - X0, SY1 - OY, 3.5 - X0, SY1 - OY])
	# pontas do pente que batem no chão (modelo do pente, cm): cantos da base e da boca
	var mb := PackedStringArray()
	for q in [Vector3(1.95, -MAG_L, 0.76), Vector3(-1.9, -MAG_L, 0.76), Vector3(1.45, 0.0, 0.62), Vector3(-1.45, -0.3, 0.62)]:
		for sd in [1.0, -1.0]:
			var w := mag_xf() * Vector3(q.x, q.y, q.z * sd)
			mb.append("[%.2f, %.2f, %.2f]" % [w.z, w.y - MTOP.y, -(w.x - MTOP.x)])
	var tip := mag_xf() * Vector3(0, 0.45, 0) + Vector3(1.49, 0, 0)
	mb.append("[0.0, %.2f, %.2f]" % [tip.y - MTOP.y, -(tip.x - MTOP.x)])
	print("  MB=[", ", ".join(mb), "]")
	quit()
