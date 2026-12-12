## Monta a Kar98 do Deadzone: fuzil antigo de ferrolho (desenho próprio feito do zero, só com código, peça por peça):
## coronha inteiriça de nogueira com o punho semi-pistola, o rasgo da bandoleira com o rebaixo em volta atravessando a
## soleira, a cava do polegar na esquerda e os sulcos dos dedos dos dois lados; soleira de aço com dois parafusos;
## guarda-mão de cima de madeira entre a alça e a cinta; cinta de duas voltas, as molas chatas dos lados e a ponteira com
## o ressalto da baioneta, o pino embaixo e a vareta de limpeza.
## Caixa da culatra redonda: anel grosso na frente, janela de carregar em cima (parede da direita mais baixa), ponte
## atrás com o rasgo da guia do carregador; ferrolho polido com o extrator comprido e a alavanca descendo na direita até
## a bola quadriculada; capa atrás com a trava atravessada em cima e a peça de armar; guarda-mato em arco com a espiga no
## punho, gatilho curvo e a chapa do depósito rente à coronha. Alça de folha com o cursor e o entalhe em U atrás; massa
## de poste com o ponto âmbar dentro do capuz de chapa.
## Depósito de cinco cartuchos em duas fileiras desencontradas (aparecem pela janela com o ferrolho aberto).
##   godot --headless --path . -s res://tools/build_kar98.gd [-- --no-ao]
## Saída: assets/weapons/kar98dz.res (sem luneta), kar98dz_f.res (com a base e o trilho da luneta em cima da caixa),
## kar98dz_clip.res (carregador de cinco: origem no meio da base dele, na guia), kar98dz_clipv.res (o carregador vazio
## que pula fora quando o ferrolho fecha: deitado, comprido em Z, origem no meio), kar98dz_bala.res (um cartucho, origem
## no meio) e kar98dz_estojo.res (o estojo vazio que sai, origem no meio).
## Desenho em cm: x para a frente (0 = traseira da soleira), y para cima (0 = eixo do cano), s para a direita. Modelo:
## metros, cano para -Z, origem no eixo do cano em x = X0.
## O ferrolho e a alavanca levam COLOR.a = 0 (giram em volta do eixo do cano com "giro" e andam para trás com
## "ferrolho"); a capa e a peça de armar 1/3 (só andam); os cartuchos do depósito e o transportador 2/3 com a posição
## na pilha em UV2.x (assets/weapons/kar98dz.gdshader).
## Com --skin=gelo: a KAR98 GLACIAL (skin lendária de gelo) em kar98gelo.res (sem mira de ferro: sem a alça e sem o poste
## e o capuz da massa, com a coroa de cristal da mira especial no bloco da massa) e kar98gelo_f.res (só a montagem da
## luneta, também sem mira de ferro), as duas com os espinhos de gelo; material assets/weapons/kar98gelo.gdshader (a nogueira vira
## gelo, CRYS = cristal) com as texturas de tools/make_kar98_gelo.py.
extends "res://tools/dz_kit.gd"

const X0 := 54.0
const SIGHT_Y := 3.0                # fundo do entalhe da alça
const LINE_Y := 3.36                # linha de mira: ombros do entalhe da alça e ponta do poste da massa
const RT := 4.4                     # topo do trilho da luneta (só no modelo com luneta)
const OUT := "res://assets/weapons/kar98dz.res"
const OUT_F := "res://assets/weapons/kar98dz_f.res"
const OUT_CLIP := "res://assets/weapons/kar98dz_clip.res"
const OUT_CLIPV := "res://assets/weapons/kar98dz_clipv.res"
const OUT_BALA := "res://assets/weapons/kar98dz_bala.res"
const OUT_EST := "res://assets/weapons/kar98dz_estojo.res"
const SHADER_M := "res://assets/weapons/kar98dz.gdshader"
const TEX_W := "res://assets/weapons/akdz_w.png"

const BLUE := 0       # aço gasto (caixa, guarda-mato, alça, massa, cintas, ponteira, soleira)
const WOOD := 1       # nogueira da coronha
const WOOD2 := 2      # nogueira do guarda-mão de cima
const KNURL := 5      # bola lisa da alavanca
const BRASS := 10     # latão dos estojos
const COPPER := 11    # cobre das balas
const BARREL := 12    # aço do cano
const TINTA := 13     # tinta branca da escala da alça
const FOLL := 14      # transportador do depósito
const CLIPM := 15     # aço do carregador
const CRYS := 8       # KAR98 GLACIAL: cristal de gelo (espinhos e a base da mira especial)

const OUT_GELO := "res://assets/weapons/kar98gelo.res"
const OUT_GELO_F := "res://assets/weapons/kar98gelo_f.res"
const SHADER_GELO := "res://assets/weapons/kar98gelo.gdshader"
const GELO_X := 75.2                # base da mira especial (o retículo aparece em cima dela, na linha de mira)
var skin := ""

const BO := 9.0                     # curso do ferrolho
const LIFT := -90.0                 # quanto a alavanca gira (graus; negativo = a bola sobe pela direita)
const KNOB := Vector3(36.33, -3.1, 4.95)   # bola da alavanca abaixada (x, y, s)
const KNOB_R := 1.3
const SR_X := 60.35                 # placa do entalhe da alça
const SF_X := 108.45                # poste da massa
const EJX := 45.0                   # janela de ejeção (meio)
const HG_TOP := 2.35                # topo do guarda-mão (e da base da alça)
const HG_BOT := 0.12

## cartucho de 7,9 mm: perfil (x a partir da base, raio)
const CART := [Vector2(0.0, 0.0), Vector2(0.0, 0.55), Vector2(0.04, 0.595), Vector2(0.11, 0.595), Vector2(0.15, 0.5), Vector2(0.28, 0.5),
	Vector2(0.34, 0.592), Vector2(4.62, 0.58), Vector2(5.06, 0.455), Vector2(5.72, 0.45), Vector2(5.72, 0.41), Vector2(6.35, 0.41),
	Vector2(7.15, 0.33), Vector2(7.75, 0.17), Vector2(8.1, 0.0)]
const CART_L := 8.1

# depósito: cartuchos desencontrados embaixo do ferrolho (base em MAG_X)
const MAG_X := 41.3
const MAG_Y1 := -1.98               # eixo do cartucho de cima
const MAG_P := 0.58                 # entre um e o próximo, na vertical (o shader usa o mesmo)
const MAG_S := 0.52                 # lado das duas fileiras
# carregador: cartuchos em pé um em cima do outro, base na guia
const CLIP_Y1 := 0.72               # eixo do cartucho de baixo, a partir da base do carregador
const CLIP_P := 1.2
const CLIP_H := 6.4
const CLIP_AT := Vector3(40.55, 1.55, 0.0)   # base do carregador encaixado na guia (x, y, s)

# perfil da coronha (x, y) e meia largura (x, s); expoentes da seção em cima e embaixo (2 = elipse, maior = quadrada)
const P_BOT := [Vector2(0.0, -17.62), Vector2(0.5, -17.46), Vector2(4.5, -16.27), Vector2(9.5, -14.45), Vector2(14.5, -12.61),
	Vector2(17.5, -11.49), Vector2(19.5, -10.8), Vector2(20.6, -10.88), Vector2(21.5, -11.17), Vector2(22.5, -11.67), Vector2(23.5, -11.88),
	Vector2(24.5, -11.93), Vector2(25.5, -11.72), Vector2(26.5, -10.7), Vector2(27.5, -9.1), Vector2(28.5, -7.88), Vector2(29.5, -7.01),
	Vector2(30.5, -6.49), Vector2(31.5, -6.15), Vector2(33.0, -5.78), Vector2(36.0, -5.58), Vector2(39.6, -5.5), Vector2(44.0, -5.32),
	Vector2(48.0, -5.13), Vector2(52.0, -4.9), Vector2(56.0, -4.74), Vector2(60.0, -4.58), Vector2(70.0, -4.22), Vector2(80.0, -3.88),
	Vector2(81.0, -3.86), Vector2(82.6, -3.6), Vector2(84.0, -3.55), Vector2(93.6, -3.5), Vector2(94.6, -3.5)]
const P_TOP := [Vector2(0.0, -2.47), Vector2(5.0, -2.14), Vector2(10.0, -1.73), Vector2(15.0, -1.39), Vector2(18.5, -1.16), Vector2(19.9, -1.08),
	Vector2(20.7, -1.12), Vector2(21.5, -1.36), Vector2(22.5, -1.9), Vector2(23.5, -2.25), Vector2(24.5, -2.33), Vector2(25.5, -2.2),
	Vector2(26.5, -1.98), Vector2(27.5, -1.66), Vector2(28.5, -1.33), Vector2(29.5, -1.04), Vector2(30.5, -0.78), Vector2(31.6, -0.45),
	Vector2(33.0, -0.12), Vector2(35.0, 0.12), Vector2(81.0, 0.15), Vector2(81.6, 0.15), Vector2(82.6, -0.3), Vector2(94.6, -0.3)]
const P_WID := [Vector2(0.0, 2.47), Vector2(14.0, 2.5), Vector2(17.5, 2.47), Vector2(20.0, 2.42), Vector2(23.0, 2.36), Vector2(26.0, 2.33),
	Vector2(28.5, 2.31), Vector2(30.5, 2.34), Vector2(32.5, 2.45), Vector2(34.5, 2.58), Vector2(37.0, 2.66), Vector2(40.5, 2.72), Vector2(45.0, 2.74),
	Vector2(50.0, 2.65), Vector2(55.0, 2.58), Vector2(60.0, 2.5), Vector2(70.0, 2.44), Vector2(80.0, 2.41), Vector2(81.4, 2.41), Vector2(82.6, 2.0),
	Vector2(85.0, 1.95), Vector2(93.6, 1.83), Vector2(94.6, 1.83)]
const P_ET := [Vector2(0.0, 3.3), Vector2(17.5, 3.3), Vector2(20.5, 2.6), Vector2(27.0, 2.6), Vector2(30.5, 4.5), Vector2(62.0, 4.5), Vector2(67.0, 12.0),
	Vector2(81.4, 12.0), Vector2(82.6, 4.5), Vector2(94.6, 4.5)]
const P_EB := [Vector2(0.0, 3.2), Vector2(17.5, 3.2), Vector2(20.5, 3.6), Vector2(27.0, 3.6), Vector2(31.0, 4.6), Vector2(49.0, 5.0), Vector2(56.0, 3.8),
	Vector2(81.0, 3.0), Vector2(82.6, 2.6), Vector2(94.6, 2.6)]
const NSEC := 32

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--no-ao":
			no_ao = true
		if a.begins_with("--skin="):
			skin = a.substr(7)
	_run()

func material() -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(SHADER_M if skin == "" else SHADER_GELO)
	sm.set_shader_parameter("tex_n", load(TEX_N))
	sm.set_shader_parameter("tex_v", load(TEX_V))
	if skin == "":
		sm.set_shader_parameter("tex_w", load(TEX_W))
	else:
		sm.set_shader_parameter("tex_d", load("res://assets/weapons/kar98gelo_d.png"))
		sm.set_shader_parameter("tex_t", load("res://assets/weapons/kar98gelo_t.png"))
	return sm

## soma "flag" aos códigos de todos os triângulos
static func flag(p: Part, f: int) -> Part:
	for i in p.m.size():
		p.m[i] = p.m[i] | f
	return p

static func _side(p: Part, sd: float) -> Part:
	return p.xf(mirror_s()) if sd < 0.0 else p

## curva suave pelos pontos (x crescente): Hermite com as tangentes de Catmull-Rom
static func _cr(pts: Array, x: float) -> float:
	var n := pts.size()
	var a: Vector2 = pts[0]
	var z: Vector2 = pts[n - 1]
	if x <= a.x:
		return a.y
	if x >= z.x:
		return z.y
	var i := 0
	while i < n - 2 and x > (pts[i + 1] as Vector2).x:
		i += 1
	var p1: Vector2 = pts[i]
	var p2: Vector2 = pts[i + 1]
	var p0: Vector2 = pts[i - 1] if i > 0 else p1 - (p2 - p1)
	var p3: Vector2 = pts[i + 2] if i + 2 < n else p2 + (p2 - p1)
	var h := p2.x - p1.x
	var t := (x - p1.x) / h
	var m1 := (p2.y - p0.y) / (p2.x - p0.x) * h
	var m2 := (p3.y - p1.y) / (p3.x - p1.x) * h
	var t2 := t * t
	var t3 := t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * p1.y + (t3 - 2.0 * t2 + t) * m1 + (-2.0 * t3 + 3.0 * t2) * p2.y + (t3 - t2) * m2

## seção (s, y): superelipse de yb a yt com meia largura w; et/eb = expoentes de cima e de baixo
static func ssec(yt: float, yb: float, w: float, et: float, eb: float, n := NSEC) -> PackedVector2Array:
	var out := PackedVector2Array()
	var yc := (yt + yb) * 0.5
	var h := (yt - yb) * 0.5
	for k in n:
		var a := TAU * float(k) / float(n)
		var c := cos(a)
		var s := sin(a)
		var e := et if s >= 0.0 else eb
		out.append(Vector2(w * signf(c) * pow(absf(c), 2.0 / e), yc + h * signf(s) * pow(absf(s), 2.0 / e)))
	return out

static func stock_sec(x: float, grow := 0.0) -> PackedVector2Array:
	return ssec(_cr(P_TOP, x) + grow, _cr(P_BOT, x) - grow, _cr(P_WID, x) + grow, _cr(P_ET, x), _cr(P_EB, x))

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

## peça de revolução em volta de um eixo qualquer: perfil (ao longo do eixo a partir de c, raio)
func lathe_at(prof: PackedVector2Array, seg: int, mat: int, c: Vector3, ax: Vector3, edges := [], mats := []) -> Part:
	var bx := ax.normalized()
	var by := (Vector3(0, 0, 1) if absf(bx.z) < 0.9 else Vector3(1, 0, 0)).cross(bx).normalized()
	return lathe(prof, seg, mat, edges, false, mats).xf(Transform3D(Basis(bx, by, bx.cross(by)), c))

## cartucho deitado (base em x0, ponta para a frente) com o eixo em (y, s)
func cartridge(x0: float, y: float, s: float, seg := 12, primer := false) -> Part:
	var mats := []
	for i in CART.size() - 1:
		mats.append(BRASS if i < 10 else COPPER)
	var edges := [false, true, false, false, false, false, false, true, false, true, false, false, false, false]
	var p := lathe(_pv(CART), seg, BRASS, edges, false, mats)
	if primer:
		p.add(lathe(_pv([Vector2(-0.015, 0), Vector2(-0.015, 0.26), Vector2(0.02, 0.26), Vector2(0.02, 0)]), 10, BRIGHT))
	return p.xf(Transform3D(Basis(), Vector3(x0, y, s)))

# ---------------- coronha ----------------
static func stock_xs() -> Array:
	var xs := []
	var x := 0.0
	while x < 94.6 - 0.05:
		xs.append(x)
		var st := 1.6
		if x < 17.0:
			st = 1.1
		elif x < 34.0:
			st = 0.5
		elif x < 50.0:
			st = 0.9
		elif x >= 80.6 and x < 83.4:
			st = 0.4
		x += st
	xs.append(94.6)
	return xs

## soleira inclinada: a ponta de baixo da coronha fica uns 0,7 cm mais para a frente que o calcanhar
static func butt_shear(p: Part) -> Part:
	var vv := p.v
	for i in vv.size():
		var q := vv[i]
		var k := clampf(1.0 - q.x / 18.0, 0.0, 1.0)
		if k > 0.0 and q.y < -2.4:
			q.x += 0.05 * (-2.4 - q.y) * k
			vv[i] = q
	p.v = vv
	return p

## largura (s) de uma superelipse na altura y
static func _se_w(y: float, yt: float, yb: float, w: float, et: float, eb: float) -> float:
	var yc := (yt + yb) * 0.5
	var h := (yt - yb) * 0.5
	if h <= 0.0:
		return 0.0
	var t := clampf(absf(y - yc) / h, 0.0, 1.0)
	var e := et if y >= yc else eb
	return w * pow(maxf(1.0 - pow(t, e), 0.0), 1.0 / e)

## contorno (s, y) da coronha com o guarda-mão por cima em x (a cinta abraça isso), crescido g
func band_sec(x: float, g: float, n := 20) -> PackedVector2Array:
	var yb := _cr(P_BOT, x)
	var yt := _cr(P_TOP, x)
	var wst := _cr(P_WID, x)
	var right := []
	for k in n + 1:
		var y := lerpf(yb, HG_TOP, 0.5 - 0.5 * cos(PI * float(k) / float(n)))
		var w1 := _se_w(y, yt, yb, wst, _cr(P_ET, x), _cr(P_EB, x)) if y <= yt else 0.0
		var w2 := _se_w(y, HG_TOP, HG_BOT, wst - 0.04, 2.4, 9.0) if y >= HG_BOT else 0.0
		right.append(Vector2(maxf(w1, w2), y))
	var poly := PackedVector2Array()
	for k in n + 1:
		poly.append(right[k])
	for k in range(n - 1, 0, -1):
		var q: Vector2 = right[k]
		poly.append(Vector2(-q.x, q.y))
	return off(poly, g)

## elipsoide (semieixos rx ao longo de x, r nos outros) com o centro em c
func ellipsoid(c: Vector3, rx: float, r: float, mat: int, seg := 40, rows := 16) -> Part:
	var prof := PackedVector2Array()
	for k in rows + 1:
		var th := PI * float(k) / float(rows)
		prof.append(Vector2(-cos(th), sin(th) * r))
	var p := lathe(prof, seg, mat)
	return p.xf(Transform3D(Basis.from_scale(Vector3(rx, 1, 1)), c))

## coronha inteiriça de nogueira: perfil por seções; canal do ferrolho, rebaixo da alavanca, poço do depósito, rasgo da
## bandoleira com o rebaixo em volta, sulcos dos dedos e a cava do polegar
func stock() -> Part:
	var xs := stock_xs()
	var secs := []
	for x in xs:
		secs.append(stock_sec(float(x)))
	var body := loft(secs, xs, WOOD)
	var cuts := []
	# canal atrás da ponte: a capa fica nele e o ferrolho aberto corre por ele
	cuts.append(lathe(_pv([Vector2(29.6, 0), Vector2(29.6, 1.46), Vector2(37.05, 1.46), Vector2(37.05, 0)]), 32, WOOD))
	# rebaixo da alavanca na direita
	cuts.append(prism(rrect(35.25, -2.7, 37.75, 2.5, 0.6, 3), 1.2, 3.6, 0.0, WOOD, 1))
	# depósito embaixo da janela
	cuts.append(prism(rrect(41.25, -5.0, 49.0, -0.4, 0.3, 2), -1.16, 1.16, 0.0, DARK, 1))
	# rasgo da bandoleira atravessando a soleira, com o rebaixo raso em volta dos dois lados
	cuts.append(win_cut(rrect(16.95, -6.75, 17.75, -3.85, 0.38, 3), 3.0, 0.1, WOOD))
	for sd in [1.0, -1.0]:
		cuts.append(_side(recess(rrect(16.0, -7.45, 18.7, -3.15, 0.95, 4), 2.47, 2.27, WOOD, WOOD, 0.08), float(sd)))
	# sulcos dos dedos dos dois lados, embaixo da alça
	for sd in [1.0, -1.0]:
		cuts.append(_side(capsule(55.2, 64.0, 1.05, -1.62, 2.5 + 1.05 - 0.26, WOOD, 4), float(sd)))
	# cava do polegar na esquerda, atrás da ponte
	cuts.append(ellipsoid(Vector3(36.0, -2.85, -5.25), 4.8, 3.0, WOOD))
	return butt_shear(await csg([body], cuts, "coronha"))

## guarda-mão de cima: telhado de nogueira em cima do cano, da alça até a cinta, da largura da coronha
func handguard() -> Part:
	var xs := []
	var secs := []
	for x in [69.5, 69.56, 69.66, 69.8, 70.0, 70.6, 72.0, 74.0, 76.0, 78.0, 80.0, 81.3]:
		var k := 0.86 + 0.14 * sin(PI * 0.5 * clampf((float(x) - 69.5) / 0.5, 0.0, 1.0))
		var w := _cr(P_WID, float(x)) - 0.04
		xs.append(x)
		secs.append(ssec(HG_BOT + (HG_TOP - HG_BOT) * k, HG_BOT, w * k, 2.4, 9.0))
	return loft(secs, xs, WOOD2)

## soleira de aço: copo na traseira da coronha com dois parafusos
func butt_plate() -> Part:
	var s0 := stock_sec(0.0, 0.09)
	var s1 := stock_sec(0.0, 0.03)
	var p := loft([s1, s0, s0], [-0.66, -0.52, 0.32], BLK, [true, false])
	for yy in [-4.7, -15.1]:
		p.add(screw(Vector3(-0.6, float(yy), 0.0), Vector3(-0.76, float(yy), 0.0), 0.36, STEEL, 12))
		p.add(prism(rrect(-0.8, float(yy) - 0.05, -0.71, float(yy) + 0.05, 0.02, 1), -0.32, 0.32, 0.0, DARK, 1))
	return butt_shear(p)

# ---------------- caixa da culatra ----------------
## anel grosso na frente, meio aberto em cima (parede da direita mais baixa) com o poço do depósito embaixo, ponte
## atrás com o rasgo da guia do carregador, a espiga em cima do punho e o parafuso atravessado
func receiver() -> Part:
	var p := lathe(_pv([Vector2(49.2, 0), Vector2(49.2, 2.2), Vector2(49.38, 2.38), Vector2(55.22, 2.38), Vector2(55.4, 2.2), Vector2(55.4, 0)]), 44, BLUE,
		[false, true, false, true, false])
	var mid := lathe(_pv([Vector2(37.0, 0), Vector2(37.0, 2.12), Vector2(37.18, 2.3), Vector2(40.95, 2.3), Vector2(40.95, 2.07), Vector2(49.25, 2.07),
		Vector2(49.25, 0)]), 44, BLUE, [false, true, false, true, false, false])
	var cuts := []
	cuts.append(lathe(_pv([Vector2(36.0, 0), Vector2(36.0, 1.42), Vector2(50.0, 1.42), Vector2(50.0, 0)]), 32, DARK))
	cuts.append(prism(rrect(41.15, 1.25, 49.05, 4.0, 0.3, 3), -3.0, 3.0, 0.0, BLUE, 1))
	cuts.append(prism(rrect(41.15, 1.0, 49.05, 4.0, 0.3, 3), 0.2, 3.0, 0.0, BLUE, 1))
	cuts.append(prism(rrect(41.25, -3.0, 49.0, -0.45, 0.2, 2), -1.16, 1.16, 0.0, DARK, 1))
	# rasgo da guia do carregador na frente da ponte
	cuts.append(prism(rrect(40.08, 1.5, 40.92, 4.0, 0.06, 1), -0.84, 0.84, 0.0, DARK, 1))
	p.add(await csg([mid], cuts, "caixa"))
	# espiga atrás (embaixo da capa) com o parafuso
	p.add(prism(fillet(_pv([Vector2(27.3, -1.72), Vector2(37.1, -1.72), Vector2(37.1, -1.28), Vector2(28.6, -1.28), Vector2(27.6, -1.44)]), 0.1, 2),
		-0.78, 0.78, 0.04, BLUE, 2))
	p.add(vcyl(28.25, 0.0, -1.5, -1.2, 0.32, STEEL, 12))
	p.add(prism(rrect(27.95, -1.23, 28.55, -1.17, 0.02, 1), -0.05, 0.05, 0.0, DARK, 1))
	# parafuso atravessado na coronha, embaixo do anel, com as arruelas dos dois lados
	p.add(pin(51.6, -2.15, 0.36, -2.74, 2.74, STEEL, 16))
	for sd in [1.0, -1.0]:
		p.add(_side(pin(51.6, -2.15, 0.56, 2.56, 2.67, STEEL, 18), float(sd)))
	p.add(prism(rrect(51.27, -2.2, 51.93, -2.1, 0.02, 1), 2.7, 2.78, 0.0, DARK, 1))
	return p

## ferrolho polido (gira e anda): corpo com os dois respiros, o extrator comprido na direita, a raiz atrás e a alavanca
## descendo para fora até a bola quadriculada
func bolt() -> Part:
	var body := lathe(_pv([Vector2(36.0, 0), Vector2(36.0, 1.3), Vector2(36.1, 1.38), Vector2(49.15, 1.38), Vector2(49.3, 1.28), Vector2(49.3, 0)]), 32,
		BRIGHT, [false, true, false, true, false])
	var vents := []
	for xx in [46.3, 47.3]:
		vents.append(pin(float(xx), -0.35, 0.17, 0.6, 1.6, DARK, 8))
	var p := await csg([body], vents, "ferrolho")
	p.add(prism(rrect(40.6, -0.32, 49.15, 0.32, 0.12, 2), 1.26, 1.44, 0.03, BLUE, 1))
	p.add(lathe(_pv([Vector2(35.75, 0), Vector2(35.75, 1.5), Vector2(35.92, 1.65), Vector2(37.18, 1.65), Vector2(37.35, 1.5), Vector2(37.35, 0)]), 32,
		BLUE, [false, true, false, true, false]))
	# haste lisa saindo do alto do lado direito da raiz e descendo inclinada até a bola, afinando
	var a := Vector3(36.45, 1.2, 1.75)
	var ax := (KNOB - a).normalized()
	var L := a.distance_to(KNOB)
	p.add(lathe_at(_pv([Vector2(-0.4, 0), Vector2(-0.4, 0.74), Vector2(0.6, 0.7), Vector2(1.6, 0.63), Vector2(2.6, 0.56), Vector2(L - 1.2, 0.5),
		Vector2(L - 0.6, 0.48), Vector2(L - 0.6, 0)]), 20, BLUE, a, ax, [false, false, false, false, false, false, false]))
	var prof := PackedVector2Array()
	for k in 25:
		var th := PI * float(k) / 24.0
		prof.append(Vector2(-KNOB_R * cos(th), KNOB_R * sin(th)))
	p.add(lathe_at(prof, 28, KNURL, KNOB, ax))
	return flag(p, MOV)

## capa atrás do ferrolho com a trava atravessada em cima e a peça de armar saindo atrás (só andam com o ferrolho)
func shroud() -> Part:
	# peça de armar: botão redondo atrás (centro um pouco acima do eixo, como na referência)
	var p := lathe(_pv([Vector2(31.2, 0), Vector2(31.2, 0.5), Vector2(31.38, 0.82), Vector2(31.65, 0.95), Vector2(32.2, 0.95), Vector2(32.2, 0)]), 24,
		BLUE, [false, true, false, false, false]).xf(Transform3D(Basis(), Vector3(0, 0.5, 0)))
	# parte de trás da capa
	p.add(lathe(_pv([Vector2(32.15, 0), Vector2(32.15, 1.1), Vector2(33.7, 1.1), Vector2(33.7, 0)]), 24, BLUE, [false, true, true, false]).xf(
		Transform3D(Basis(), Vector3(0, 0.4, 0))))
	# frente da capa em pera com a nervura em cima (meia largura por altura, medida na referência; a nervura um pouco
	# mais baixa para não subir na linha de mira)
	var hw := [[-1.0, 1.2], [-0.6, 1.42], [-0.2, 1.5], [0.2, 1.56], [0.6, 1.58], [1.0, 1.54], [1.4, 1.4], [1.8, 1.13], [1.91, 0.86], [2.0, 0.64],
		[2.07, 0.56], [2.2, 0.52], [2.27, 0.4], [2.3, 0.0]]
	var sec := PackedVector2Array()
	for e in hw:
		sec.append(Vector2(float(e[1]), float(e[0])))
	for i in range(hw.size() - 2, -1, -1):
		sec.append(Vector2(-float(hw[i][1]), float(hw[i][0])))
	p.add(prism(sec, 33.6, 35.8, 0.12, BLUE, 2, FRONT))
	# trava: poste e a alavanca deitada para a esquerda (posição de atirar)
	p.add(prism(rr4(-0.9, 0.9, 0.9, 1.85, 0.1, 0.4, 2), 32.3, 33.5, 0.08, BLUE, 1, FRONT))
	p.add(pin(32.9, 1.85, 0.4, -1.95, 0.5, BLUE, 16))
	return flag(p, HNDL)

## pontos de um arco (centro, raio, ângulo inicial e final, n trechos)
static func _arc(c: Vector2, r: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in n + 1:
		var a := lerpf(a0, a1, float(k) / float(n))
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out

## guarda-mato em arco com a espiga deitada embaixo do punho, gatilho curvo, chapa do depósito rente à coronha com o botão
## e o parafuso da frente
func guard() -> Part:
	# arco medido na referência: por fora 33.4..39.95 e fundo em -9.27, por dentro 34.1..39.1 e fundo em -8.5, cantos redondos
	var outer := _pv([Vector2(32.95, -4.9), Vector2(33.08, -5.7), Vector2(33.3, -6.2), Vector2(33.4, -6.7)])
	outer.append_array(_arc(Vector2(34.75, -7.92), 1.35, PI, PI * 1.5, 7))
	outer.append_array(_arc(Vector2(38.6, -7.92), 1.35, PI * 1.5, TAU, 7))
	outer.append_array(_pv([Vector2(39.95, -6.3), Vector2(40.02, -5.7), Vector2(40.1, -4.9)]))
	var inner := _pv([Vector2(34.1, -5.0), Vector2(34.1, -6.9)])
	inner.append_array(_arc(Vector2(34.88, -7.72), 0.78, PI, PI * 1.5, 6))
	inner.append_array(_arc(Vector2(38.32, -7.72), 0.78, PI * 1.5, TAU, 6))
	inner.append_array(_pv([Vector2(39.1, -6.4), Vector2(38.85, -5.85), Vector2(38.7, -5.0)]))
	var p := await csg([prism(outer, -0.56, 0.56, 0.32, BLUE, 4)], [win_cut(inner, 0.56, 0.3, BLUE)], "guarda-mato")
	p.add(prism(fillet(_pv([Vector2(29.3, -7.16), Vector2(30.5, -6.62), Vector2(31.5, -6.28), Vector2(33.0, -5.9), Vector2(33.0, -5.45),
		Vector2(31.5, -5.86), Vector2(30.5, -6.22), Vector2(29.3, -6.78)]), 0.15, 2), -0.5, 0.5, 0.1, BLUE, 2))
	# gatilho: lâmina larga em cima, côncava atrás (lado do dedo), ponta descendo quase reta
	p.add(prism(_pv([Vector2(34.5, -5.3), Vector2(34.72, -6.2), Vector2(34.96, -7.0), Vector2(35.18, -7.7), Vector2(35.36, -8.22), Vector2(35.5, -8.48),
		Vector2(35.62, -8.3), Vector2(35.7, -7.9), Vector2(35.78, -7.2), Vector2(35.8, -6.5), Vector2(35.75, -5.3)]), -0.18, 0.18, 0.05, STEEL, 1))
	var fp := PackedVector2Array()
	for k in 9:
		var xx := lerpf(39.9, 49.4, float(k) / 8.0)
		fp.append(Vector2(xx, _cr(P_BOT, xx) - 0.06))
	for k in range(8, -1, -1):
		var xx := lerpf(39.9, 49.4, float(k) / 8.0)
		fp.append(Vector2(xx, _cr(P_BOT, xx) + 0.3))
	p.add(prism(fillet(fp, 0.12, 2), -1.18, 1.18, 0.08, BLUE, 2))
	p.add(vcyl(40.65, 0.0, _cr(P_BOT, 40.65) - 0.15, _cr(P_BOT, 40.65), 0.36, STEEL, 12))
	p.add(vcyl(48.35, 0.0, _cr(P_BOT, 48.35) - 0.14, _cr(P_BOT, 48.35), 0.3, STEEL, 12))
	return p

# ---------------- cano, miras, cintas ----------------
## cano: grosso na frente do anel, degraus na alça e na massa, coroa com o furo escuro
func barrel() -> Part:
	var mats := []
	for i in 16:
		mats.append(DARK if i >= 14 else BARREL)
	return lathe(_pv([Vector2(49.3, 0), Vector2(49.3, 1.8), Vector2(59.5, 1.78), Vector2(59.8, 1.55), Vector2(69.4, 1.3), Vector2(81.0, 1.15),
		Vector2(83.6, 1.11), Vector2(94.0, 1.04), Vector2(96.6, 1.0), Vector2(99.0, 0.97), Vector2(109.7, 0.95), Vector2(109.78, 0.89),
		Vector2(110.85, 0.88), Vector2(111.0, 0.8), Vector2(111.0, 0.42), Vector2(110.8, 0.38), Vector2(110.8, 0.0)]), 32, BARREL,
		[false, false, true, false, false, false, false, false, false, false, true, false, true, true, false, false], false, mats)

## alça: base em caixa abraçando o cano (rente ao guarda-mão), folha deitada com a dobradiça na frente, cursor atrás com
## os botões e a placa do entalhe em U em cima dele (fundo do U na linha de mira); plate = false: sem a placa (KAR98
## GLACIAL sem luneta: a mira especial toma o lugar)
func rear_sight(plate := true) -> Part:
	var p := prism(rr4(-1.42, -0.3, 1.42, HG_TOP, 0.3, 0.32, 3), 59.4, 69.45, 0.1, BLUE, 2, FRONT)
	p.add(prism(rrect(60.3, 2.2, 68.3, 2.72, 0.12, 2), -0.62, 0.62, 0.05, BLUE, 1))
	p.add(pin(68.1, 2.6, 0.4, -0.88, 0.88, BLUE, 18))
	p.add(pin(68.1, 2.6, 0.17, -0.98, 0.98, STEEL, 10))
	p.add(prism(rrect(60.1, 2.2, 61.95, 2.95, 0.12, 2), -0.84, 0.84, 0.06, BLUE, 1))
	for sd in [1.0, -1.0]:
		p.add(_side(prism(rrect(60.45, 2.32, 61.6, 2.78, 0.18, 2), 0.84, 1.02, 0.05, STEEL, 1), float(sd)))
	for k in 6:
		var xx := 62.7 + float(k) * 0.8
		p.add(prism(rrect(xx, 2.7, xx + 0.07, 2.75, 0.01, 1), -0.45, 0.45, 0.0, TINTA, 1))
	if not plate:
		return p
	var pl := _pv([Vector2(-0.68, 2.8), Vector2(0.68, 2.8), Vector2(0.68, 3.28), Vector2(0.6, LINE_Y), Vector2(0.22, LINE_Y), Vector2(0.17, 3.08),
		Vector2(0.11, SIGHT_Y), Vector2(-0.11, SIGHT_Y), Vector2(-0.17, 3.08), Vector2(-0.22, LINE_Y), Vector2(-0.6, LINE_Y), Vector2(-0.68, 3.28)])
	p.add(prism(pl, SR_X - 0.22, SR_X + 0.22, 0.04, BLUE, 1, FRONT))
	return p

## massa: luva no cano, bloco em cima, poste afinando com o ponto âmbar atrás da ponta e o capuz de chapa (arco em cima
## com as pernas descendo dos lados do bloco); post = false: só a luva e o bloco (KAR98 GLACIAL sem luneta: a coroa de gelo
## da mira especial fica no lugar)
func front_sight(post := true) -> Part:
	var p := lathe(_pv([Vector2(107.2, 0), Vector2(107.2, 0.95), Vector2(107.32, 1.07), Vector2(109.62, 1.07), Vector2(109.74, 0.95), Vector2(109.74, 0)]),
		28, BLK, [false, true, false, true, false])
	p.add(prism(rr4(-1.2, 0.2, 1.2, 1.72, 0.35, 0.12, 3), 107.3, 109.65, 0.05, BLK, 1, FRONT))
	if post:
		p.add(prism(_pv([Vector2(-0.34, 1.62), Vector2(0.34, 1.62), Vector2(0.2, 2.9), Vector2(0.14, LINE_Y), Vector2(-0.14, LINE_Y), Vector2(-0.2, 2.9)]),
			SF_X - 0.22, SF_X + 0.22, 0.02, BLK, 1, FRONT))
		p.add(lathe(_pv([Vector2(SF_X - 0.26, 0), Vector2(SF_X - 0.26, 0.085), Vector2(SF_X - 0.2, 0.085), Vector2(SF_X - 0.2, 0)]), 12, GLOW).xf(
			Transform3D(Basis(), Vector3(0, LINE_Y - 0.16, 0))))
	else:
		return p
	var hood := PackedVector2Array()
	var ro := 1.0
	var ri := 0.84
	hood.append(Vector2(1.37, -0.38))
	for k in 7:
		var t := PI * 0.5 * float(k) / 6.0
		hood.append(Vector2(1.37 - ro + cos(t) * ro, 4.02 - ro + sin(t) * ro))
	for k in 7:
		var t := PI * 0.5 + PI * 0.5 * float(k) / 6.0
		hood.append(Vector2(-1.37 + ro + cos(t) * ro, 4.02 - ro + sin(t) * ro))
	hood.append(Vector2(-1.37, -0.38))
	hood.append(Vector2(-1.21, -0.38))
	for k in 7:
		var t := PI - PI * 0.5 * float(k) / 6.0
		hood.append(Vector2(-1.21 + ri + cos(t) * ri, 3.86 - ri + sin(t) * ri))
	for k in 7:
		var t := PI * 0.5 - PI * 0.5 * float(k) / 6.0
		hood.append(Vector2(1.21 - ri + cos(t) * ri, 3.86 - ri + sin(t) * ri))
	hood.append(Vector2(1.21, -0.38))
	# cantos de cima do capuz arredondados vistos de lado
	var rc := 0.75
	var ca := _pv([Vector2(106.75, 4.02 - rc)])
	ca.append_array(_arc(Vector2(107.25 + rc, 4.02 - rc), rc, PI, PI * 0.5, 6))
	ca.append_array(_pv([Vector2(107.25 + rc, 4.5), Vector2(106.75, 4.5)]))
	var cb := _pv([Vector2(110.2, 4.02 - rc), Vector2(110.2, 4.5), Vector2(109.68 - rc, 4.5)])
	cb.append_array(_arc(Vector2(109.68 - rc, 4.02 - rc), rc, PI * 0.5, 0.0, 6))
	p.add(await csg([prism(hood, 107.25, 109.68, 0.04, BLK, 1, FRONT)], [prism(ca, -2.0, 2.0, 0.0, BLK, 1), prism(cb, -2.0, 2.0, 0.0, BLK, 1)], "capuz"))
	return p

## cinta de duas voltas (a de trás abraça a coronha e o guarda-mão, a da frente é mais baixa) e as molas chatas dos dois
## lados da coronha (uma atrás da cinta, outra atrás da ponteira)
func upper_band() -> Part:
	var a := band_sec(81.75, 0.1)
	var b := band_sec(81.75, 0.04)
	var p := loft([b, a, a, b], [81.15, 81.25, 82.2, 82.3], BLK, [true, false, true])
	var c0 := ssec(1.74, -3.66, 2.1, 2.2, 3.0, 40)
	var c1 := ssec(1.4, -3.62, 2.04, 2.2, 3.0, 40)
	var cb0 := ssec(1.68, -3.6, 2.04, 2.2, 3.0, 40)
	var cb1 := ssec(1.34, -3.56, 1.98, 2.2, 3.0, 40)
	p.add(loft([cb0, c0, c1, cb1], [82.25, 82.35, 83.5, 83.6], BLK, [true, false, true]))
	for sd in [1.0, -1.0]:
		for sp in [[83.85, 86.5, true], [91.6, 94.0, false]]:
			var x0 := float(sp[0])
			var x1 := float(sp[1])
			var w := _cr(P_WID, (x0 + x1) * 0.5)
			var bar := prism(rrect(x0, -1.5, x1, -1.1, 0.1, 2), w - 0.06, w + 0.07, 0.03, BLUE, 1)
			var hx := x0 if bool(sp[2]) else x1 - 0.32
			bar.add(prism(rrect(hx, -1.75, hx + 0.32, -0.85, 0.08, 2), w - 0.06, w + 0.1, 0.03, BLUE, 1))
			p.add(_side(bar, float(sd)))
	return p

## ponteira: anel grande na frente da coronha, corpo na frente abraçando o cano com o ressalto da baioneta e o furo da
## vareta, e o pino redondo embaixo
func nose_cap() -> Part:
	var ring := rr4(-2.42, -3.64, 2.42, 1.34, 1.45, 1.2, 5)
	var ring_s := rr4(-2.36, -3.58, 2.36, 1.28, 1.4, 1.15, 5)
	var p := loft([ring_s, ring, ring, ring_s], [93.72, 93.82, 96.4, 96.5], BLK, [true, false, true])
	var lug := prism(rr4(-1.72, -3.5, 1.72, 1.02, 0.7, 1.0, 5), 96.45, 98.6, 0.1, BLK, 2, FRONT)
	var cuts := [lathe(_pv([Vector2(98.0, 0), Vector2(98.0, 0.36), Vector2(99.5, 0.36), Vector2(99.5, 0)]), 14, DARK).xf(
		Transform3D(Basis(), Vector3(0, -2.62, 0)))]
	p.add(await csg([lug], cuts, "ponteira"))
	p.add(lathe(_pv([Vector2(-4.28, 0), Vector2(-4.28, 0.18), Vector2(-4.2, 0.34), Vector2(-4.02, 0.42), Vector2(-3.5, 0.42), Vector2(-3.5, 0)]), 16,
		BLK).xf(Transform3D(Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), Vector3(95.75, 0, 0))))
	return p

## vareta de limpeza embaixo do cano, saindo da ponteira
func rod() -> Part:
	return lathe(_pv([Vector2(98.3, 0), Vector2(98.3, 0.31), Vector2(107.1, 0.31), Vector2(107.3, 0.26), Vector2(107.42, 0.14), Vector2(107.44, 0)]), 16,
		STEEL, [false, false, true, false, false]).xf(Transform3D(Basis(), Vector3(0, -2.62, 0)))

# ---------------- depósito ----------------
## eixo (y, s) do cartucho n do depósito: o de cima de um lado, o próximo do outro, descendo
static func mag_slot(n: int) -> Vector2:
	return Vector2(MAG_Y1 - float(n - 1) * MAG_P, MAG_S * (1.0 if n % 2 == 1 else -1.0))

## cinco cartuchos desencontrados e o transportador embaixo deles
func magazine() -> Part:
	var p := Part.new()
	for n in range(1, 6):
		var q := mag_slot(n)
		p.add(flag(cartridge(MAG_X, q.x, q.y, 12 if n <= 2 else 8), SLOT * n))
	var fy := MAG_Y1 - 4.0 * MAG_P - 0.62
	p.add(flag(prism(rrect(41.4, fy - 0.12, 48.8, fy, 0.03, 1), -1.05, 1.05, 0.0, FOLL, 1), SLOT * 15))
	return flag(p, MAGF)

# ---------------- montagem da luneta (modelo com luneta) ----------------
## duas bases (na ponte e no anel) e o trilho por cima; entre as bases fica o vão para pôr os cartuchos com a mão
func mount() -> Part:
	var p := Part.new()
	for bx in [[38.2, 40.02], [49.6, 53.9]]:
		var x0 := float(bx[0])
		var x1 := float(bx[1])
		p.add(prism(rr4(-1.02, 1.2, 1.02, RT - 0.86, 0.3, 0.12, 3), x0, x1, 0.1, BLK, 2, FRONT))
		for sd in [1.0, -1.0]:
			p.add(_side(screw(Vector3((x0 + x1) * 0.5, 2.6, 0.98), Vector3((x0 + x1) * 0.5, 2.6, 1.14), 0.26, STEEL, 6), float(sd)))
	var base := _pv([Vector2(-0.8, RT - 0.95), Vector2(0.8, RT - 0.95), Vector2(0.8, RT - 0.5), Vector2(1.06, RT - 0.27), Vector2(-1.06, RT - 0.27),
		Vector2(-0.8, RT - 0.5)])
	var x0r := 37.7
	var x1r := 54.3
	p.add(prism(base, x0r, x1r, 0.04, BLK, 1, FRONT))
	var tooth := _pv([Vector2(-1.06, RT - 0.35), Vector2(1.06, RT - 0.35), Vector2(1.08, RT - 0.08), Vector2(1.0, RT), Vector2(-1.0, RT), Vector2(-1.08, RT - 0.08)])
	var x := x0r + 0.26
	while x + 0.477 <= x1r - 0.1:
		p.add(stack(tooth, [[0.0, x + 0.477, false], [0.0, x, false]], BLK, FRONT, -2, -2, [false, false, true, false, true, false]))
		x += 1.0
	return p

# ---------------- carregador, cartucho e estojo soltos ----------------
## carregador em U (segura as bases pelo sulco) com os cartuchos em pé um em cima do outro (1 = o de baixo): origem no
## meio da base dele, na altura da base dos cartuchos. Sem os cartuchos (rounds = false): o vazio que pula fora, deitado
## (o comprimento vai para x, a frente dos cartuchos para cima) com a origem no meio
func clip(rounds := true) -> Part:
	var cs := _pv([Vector2(-0.13, -0.78), Vector2(0.25, -0.78), Vector2(0.25, -0.45), Vector2(0.15, -0.45), Vector2(0.15, -0.7), Vector2(-0.05, -0.7),
		Vector2(-0.05, 0.7), Vector2(0.15, 0.7), Vector2(0.15, 0.45), Vector2(0.25, 0.45), Vector2(0.25, 0.78), Vector2(-0.13, 0.78)])
	var p := prism(cs, 0.0, CLIP_H, 0.0, CLIPM, 1, TOP)
	# mola chata no fundo e as duas abas dobradas nas pontas
	p.add(prism(rrect(-0.04, 0.12, 0.02, CLIP_H - 0.12, 0.02, 1), -0.42, 0.42, 0.0, CLIPM, 1))
	for yy in [0.0, CLIP_H - 0.12]:
		p.add(prism(rrect(-0.13, float(yy), 0.25, float(yy) + 0.12, 0.03, 1), -0.78, 0.78, 0.0, CLIPM, 1))
	if not rounds:
		return p.xf(Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(CLIP_H * 0.5, 0, 0)))
	for n in range(1, 6):
		p.add(flag(cartridge(0.0, CLIP_Y1 + float(n - 1) * CLIP_P, 0.0, 12, true), MOV | (SLOT * n)))
	return p

## um cartucho solto (origem no meio dele)
func one_round() -> Part:
	return cartridge(-CART_L * 0.5, 0.0, 0.0, 14, true)

## estojo vazio (origem no meio, boca para a frente): latão, espoleta e a boca escura
func casing() -> Part:
	var p := lathe(_pv([Vector2(-2.86, 0), Vector2(-2.86, 0.55), Vector2(-2.82, 0.595), Vector2(-2.75, 0.595), Vector2(-2.71, 0.5), Vector2(-2.58, 0.5),
		Vector2(-2.52, 0.592), Vector2(1.76, 0.58), Vector2(2.2, 0.455), Vector2(2.86, 0.45), Vector2(2.86, 0.39), Vector2(2.1, 0.39), Vector2(2.1, 0)]), 14,
		BRASS, [false, true, false, false, false, false, false, true, false, true, false, false], false,
		[BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, BRASS, DARK, DARK])
	p.add(lathe(_pv([Vector2(-2.875, 0), Vector2(-2.875, 0.26), Vector2(-2.84, 0.26), Vector2(-2.84, 0)]), 10, BRIGHT))
	return p

# ---------------- KAR98 GLACIAL (--skin=gelo) ----------------
## ponto (x, y, s) de uma seção superelíptica no ângulo a (0 = direita, PI/2 = em cima, -PI/2 = embaixo)
static func _se3(x: float, a: float, yt: float, yb: float, w: float, et: float, eb: float) -> Vector3:
	var c := cos(a)
	var s := sin(a)
	var e := et if s >= 0.0 else eb
	return Vector3(x, (yt + yb) * 0.5 + (yt - yb) * 0.5 * signf(s) * pow(absf(s), 2.0 / e), w * signf(c) * pow(absf(c), 2.0 / e))

static func _sec_pt(x: float, a: float) -> Vector3:
	return _se3(x, a, _cr(P_TOP, x), _cr(P_BOT, x), _cr(P_WID, x), _cr(P_ET, x), _cr(P_EB, x))

## [ponto, normal para fora] na superfície da coronha na seção x, ângulo a
static func stock_pt(x: float, a: float) -> Array:
	var p := _sec_pt(x, a)
	var n := (_sec_pt(x, a + 0.02) - _sec_pt(x, a - 0.02)).cross(_sec_pt(x + 0.25, a) - _sec_pt(x - 0.25, a)).normalized()
	if n.dot(Vector3(0.0, p.y - (_cr(P_TOP, x) + _cr(P_BOT, x)) * 0.5, p.z)) < 0.0:
		n = -n
	return [p, n]

## [ponto, normal] numa seção fixa (cinta, ponteira): a normal só na seção
static func sec_pt(x: float, a: float, yt: float, yb: float, w: float, et: float, eb: float) -> Array:
	var p := _se3(x, a, yt, yb, w, et, eb)
	var tg := _se3(x, a + 0.02, yt, yb, w, et, eb) - _se3(x, a - 0.02, yt, yb, w, et, eb)
	return [p, Vector3(0.0, -tg.z, tg.y).normalized() if tg.z * (p.y - (yt + yb) * 0.5) <= 0.0 else Vector3(0.0, tg.z, -tg.y).normalized()]

## cristal de gelo: prisma facetado reto (um pouco torto) da base enterrada no ponto a até a ponta em a + d * L, afinando
## num ombro e na ponta em pirâmide; r = raio da base, sd = semente. n = normal da superfície (a base afunda por ela)
func shard(a: Vector3, n: Vector3, d: Vector3, L: float, r: float, sd: int, sides := 6) -> Part:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var dd := d.normalized()
	var emb := r * 1.4 + 0.25
	var refv := n.normalized().cross(dd)
	if refv.length() < 0.05:
		refv = dd.cross(Vector3(0, 0, 1) if absf(dd.z) < 0.8 else Vector3(1, 0, 0))
	refv = refv.normalized()
	var u0 := refv
	var w0 := dd.cross(u0)
	var bend := (u0 * rng.randf_range(-1.0, 1.0) + w0 * rng.randf_range(-1.0, 1.0)) * L * 0.06
	# anéis: (distância da superfície ao longo de d, raio)
	var ss := [-emb, L * rng.randf_range(0.42, 0.55), L * rng.randf_range(0.66, 0.74)]
	var rs := [r, r * rng.randf_range(0.8, 0.9), r * rng.randf_range(0.46, 0.56)]
	var tw := rng.randf() * TAU
	var p := Part.new()
	var rows := []
	for i in ss.size():
		var t: float = ss[i]
		var k := clampf(t / L, 0.0, 1.0)
		var c := a - n.normalized() * 0.08 + dd * t + bend * k * k
		var row := PackedInt32Array()
		for j in sides:
			var ang := tw + TAU * float(j) / float(sides) + rng.randf_range(-0.12, 0.12) + float(i) * 0.08
			row.append(p.vert(c + (u0 * cos(ang) + w0 * sin(ang)) * float(rs[i]) * rng.randf_range(0.88, 1.1)))
		rows.append(row)
	var tip := p.vert(a + dd * L + bend + (u0 * rng.randf_range(-1.0, 1.0) + w0 * rng.randf_range(-1.0, 1.0)) * r * 0.1)
	var b0: PackedInt32Array = rows[0]
	for j in range(1, sides - 1):
		p.tri(b0[0], b0[j + 1], b0[j], CRYS)
	for i in rows.size() - 1:
		var r0: PackedInt32Array = rows[i]
		var r1: PackedInt32Array = rows[i + 1]
		for j in sides:
			var j2 := (j + 1) % sides
			p.tri(r0[j], r0[j2], r1[j2], CRYS)
			p.tri(r0[j], r1[j2], r1[j], CRYS)
	var rl: PackedInt32Array = rows[rows.size() - 1]
	for j in sides:
		p.tri(rl[j], rl[(j + 1) % sides], tip, CRYS)
	return p.orient()

## tufo de cristais na coronha: o maior na seção x, ângulo a (graus), apontando para a normal + puxa, e k menores em volta
## (na superfície), abrindo para longe do maior
func cluster(x: float, a_deg: float, puxa: Vector3, L: float, r: float, k: int, sd: int, abre := 0.5) -> Part:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var e := stock_pt(x, deg_to_rad(a_deg))
	var n: Vector3 = e[1]
	var d := (n + puxa).normalized()
	var p := shard(e[0], n, d, L, r, sd * 31 + 1)
	for i in k:
		var ang := TAU * (float(i) + rng.randf_range(0.0, 0.6)) / float(k)
		var e2 := stock_pt(x + cos(ang) * r * rng.randf_range(1.6, 2.6), deg_to_rad(a_deg + sin(ang) * rng.randf_range(10.0, 20.0)))
		var n2: Vector3 = e2[1]
		var off: Vector3 = (e2[0] as Vector3) - (e[0] as Vector3)
		var side := off - d * off.dot(d)
		var d2 := d
		if side.length() > 0.01:
			d2 = d.rotated(d.cross(side).normalized(), abre * rng.randf_range(0.55, 1.0))
		d2 = (d2 + n2 * 0.25).normalized()
		p.add(shard(e2[0], n2, d2, L * rng.randf_range(0.32, 0.62), r * rng.randf_range(0.42, 0.66), sd * 31 + 2 + i, 5 + (i % 2)))
	return p

## espinhos de gelo da KAR98 GLACIAL: crista de tufos em cima da soleira (maiores atrás), tufos embaixo dela, embaixo e dos
## lados da coronha na frente da mão esquerda, colar embaixo da cinta, na frente dela e dos lados da ponteira. Nada no
## punho, no apoio do rosto, onde a mão esquerda pega (x 47..64) nem atrás da soleira (ombro)
func spikes() -> Part:
	var p := Part.new()
	var butt := Part.new()
	# crista em cima da soleira: para cima e um pouco para trás. Os cristais da soleira (x < 22) só aparecem na vitrine:
	# na mão ela entra no peito, e o shader recolhe eles para dentro da coronha (kar98gelo.gdshader, "coronha")
	butt.add(cluster(2.4, 84.0, Vector3(-0.5, 0.5, 0.06), 6.4, 0.95, 5, 11, 0.55))
	butt.add(cluster(6.6, 98.0, Vector3(-0.55, 0.45, -0.05), 4.8, 0.78, 4, 12, 0.5))
	butt.add(cluster(10.6, 86.0, Vector3(-0.6, 0.4, 0.04), 3.4, 0.62, 3, 13, 0.5))
	butt.add(cluster(14.0, 96.0, Vector3(-0.6, 0.35, 0.0), 2.2, 0.48, 2, 14, 0.45))
	# embaixo da soleira (a ponta de trás fica livre: encosta no peito): para baixo e para trás
	butt.add(cluster(6.8, -82.0, Vector3(-0.45, -0.35, 0.0), 4.4, 0.78, 4, 21, 0.5))
	butt.add(cluster(11.4, -98.0, Vector3(-0.5, -0.3, 0.0), 3.6, 0.66, 3, 22, 0.5))
	butt.add(cluster(15.6, -86.0, Vector3(-0.55, -0.3, 0.0), 2.6, 0.52, 2, 23, 0.45))
	# lados da soleira embaixo: rompendo para fora
	for sgn in [1.0, -1.0]:
		var a := -34.0 if sgn > 0.0 else -146.0
		butt.add(cluster(4.6, a, Vector3(-0.6, -0.25, 0.0), 2.6, 0.55, 2, 31 + int(sgn), 0.45))
		butt.add(cluster(10.2, a + 8.0 * sgn, Vector3(-0.6, -0.2, 0.0), 1.9, 0.44, 2, 35 + int(sgn), 0.45))
	p.add(butt_shear(butt))
	# embaixo da coronha na frente da mão esquerda: para baixo e varridos para trás
	p.add(cluster(68.4, -84.0, Vector3(-0.5, -0.3, 0.0), 3.6, 0.66, 3, 41, 0.5))
	p.add(cluster(74.2, -96.0, Vector3(-0.55, -0.3, 0.0), 4.4, 0.74, 4, 42, 0.5))
	p.add(cluster(79.4, -88.0, Vector3(-0.55, -0.25, 0.0), 2.8, 0.56, 3, 43, 0.5))
	# lados de baixo da coronha (x 66..80): para fora e para trás
	for sgn in [1.0, -1.0]:
		var a := -30.0 if sgn > 0.0 else -150.0
		p.add(cluster(71.2, a, Vector3(-0.65, -0.15, 0.0), 2.6, 0.5, 2, 51 + int(sgn), 0.45))
		p.add(cluster(77.0, a - 6.0 * sgn, Vector3(-0.65, -0.15, 0.0), 2.0, 0.44, 2, 55 + int(sgn), 0.45))
	# colar embaixo da cinta da frente (contorno da volta da frente da cinta)
	for k in 7:
		var a := deg_to_rad(lerpf(-160.0, -20.0, float(k) / 6.0))
		var e := sec_pt(82.95, a, 1.74, -3.66, 2.1, 2.2, 3.0)
		var n: Vector3 = e[1]
		var big := 1.0 - absf(float(k) - 3.0) / 3.0
		p.add(shard(e[0], n, n + Vector3(-0.5, 0.0, 0.0), lerpf(1.3, 2.5, big), lerpf(0.34, 0.5, big), 61 + k, 5))
	# na frente da cinta (x 84..93): tufos embaixo e dos lados, varridos para trás
	p.add(cluster(88.4, -92.0, Vector3(-0.6, -0.3, 0.0), 2.8, 0.52, 3, 71, 0.5))
	for sgn in [1.0, -1.0]:
		var a := -22.0 if sgn > 0.0 else -158.0
		p.add(cluster(86.4, a, Vector3(-0.7, -0.05, 0.0), 2.0, 0.44, 2, 73 + int(sgn), 0.45))
		p.add(cluster(91.6, a - 14.0 * sgn, Vector3(-0.7, -0.1, 0.0), 1.7, 0.4, 1, 77 + int(sgn), 0.45))
	# dos lados da ponteira
	for sgn in [1.0, -1.0]:
		var a := deg_to_rad(-24.0 if sgn > 0.0 else -156.0)
		var e := sec_pt(95.2, a, 1.34, -3.64, 2.42, 3.0, 3.0)
		var n: Vector3 = e[1]
		p.add(shard(e[0], n, n + Vector3(-0.7, -0.15, 0.0), 1.6, 0.38, 81 + int(sgn), 5))
	return p

## mira especial da KAR98 GLACIAL (sem luneta): coroa de gelo no bloco da massa, no lugar do poste e do capuz. Dois
## cristais altos dos lados (as orelhas: o meio do retículo fica entre elas, na linha de mira), dois médios e um baixo no
## meio, e a pedra acesa na frente; o retículo "Floco Polar" aparece em cima dela (scripts/gun_skin.gd)
func ice_sight() -> Part:
	var p := Part.new()
	var x := SF_X
	var top := 1.72
	for sgn in [1.0, -1.0]:
		p.add(shard(Vector3(x - 0.15, top - 0.05, 0.92 * sgn), Vector3(0, 1, 0.3 * sgn), Vector3(-0.08, 1.0, 0.2 * sgn), 2.15, 0.3, 7101 + int(sgn), 6))
		p.add(shard(Vector3(x + 0.55, top - 0.05, 0.62 * sgn), Vector3(0, 1, 0.2 * sgn), Vector3(0.12, 1.0, 0.42 * sgn), 1.15, 0.22, 7105 + int(sgn), 5))
		p.add(shard(Vector3(x - 0.75, top - 0.05, 0.5 * sgn), Vector3(0, 1, 0.2 * sgn), Vector3(-0.3, 1.0, 0.5 * sgn), 0.95, 0.2, 7109 + int(sgn), 5))
		# para fora dos lados do bloco
		p.add(shard(Vector3(x, 1.0, 1.2 * sgn), Vector3(0, 0, sgn), Vector3(-0.3, 0.35, 1.0 * sgn), 1.1, 0.24, 7113 + int(sgn), 5))
	p.add(shard(Vector3(x + 0.2, top - 0.05, 0.0), Vector3.UP, Vector3(0.05, 1.0, 0.0), 0.62, 0.2, 7117, 6))
	# pedra (bipirâmide de seis lados, acesa) deitada na frente do bloco
	p.add(lathe(_pv([Vector2(x + 1.0, 0), Vector2(x + 1.25, 0.2), Vector2(x + 1.5, 0)]), 6, GLOW).xf(Transform3D(Basis(), Vector3(0, top, 0))))
	return p

func _run() -> void:
	await process_frame
	ox = X0
	oy = 0.0
	var t0 := Time.get_ticks_msec()
	var gelo := skin == "gelo"
	var common := Part.new()
	var parts := [["coronha", await stock()], ["guarda-mão", handguard()], ["soleira", butt_plate()], ["caixa", await receiver()],
		["ferrolho", await bolt()], ["capa", shroud()], ["guarda-mato", await guard()], ["cano", barrel()], ["cinta", upper_band()],
		["ponteira", await nose_cap()], ["vareta", rod()], ["depósito", magazine()]]
	if gelo:
		parts.append(["espinhos", spikes()])
	for e in parts:
		var pp: Part = e[1]
		print("    %s: %d" % [e[0], pp.t.size() / 3])
		common.add(pp)
	print("peças prontas em ", Time.get_ticks_msec() - t0, " ms")
	# sem luneta: miras de ferro. Na GLACIAL (lendária com mira especial) nada de mira de ferro: sem a alça, só a luva e o
	# bloco da massa com a coroa de cristal em cima (a mira especial aparece sobre ela); com luneta, só a montagem
	var up := Part.new()
	up.add(common)
	if gelo:
		up.add(await front_sight(false))
		up.add(ice_sight())
	else:
		up.add(rear_sight())
		up.add(await front_sight())
	var fo := Part.new()
	fo.add(common)
	if not gelo:
		fo.add(rear_sight())
		fo.add(await front_sight())
	fo.add(mount())
	var mat := material()
	var m1: ArrayMesh = await finish(up, mat, 20.0, 0.35)
	var m2: ArrayMesh = await finish(fo, mat, 20.0, 0.35)
	ResourceSaver.save(m1, OUT_GELO if gelo else OUT, ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(m2, OUT_GELO_F if gelo else OUT_F, ResourceSaver.FLAG_COMPRESS)
	if gelo:
		print("KAR98 GLACIAL pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms; mira especial em (modelo) ",
			model(Vector3(GELO_X, LINE_Y, 0.0)))
		quit()
		return
	# carregador: origem no meio da base (onde encaixa na guia)
	ox = 0.0
	oy = 0.0
	var m3: ArrayMesh = await finish(clip(), mat, 40.0, 0.3)
	ResourceSaver.save(m3, OUT_CLIP, ResourceSaver.FLAG_COMPRESS)
	var m3v: ArrayMesh = await finish(clip(false), mat, 40.0, 0.3)
	ResourceSaver.save(m3v, OUT_CLIPV, ResourceSaver.FLAG_COMPRESS)
	var m4: ArrayMesh = await finish(one_round(), mat, 40.0, 0.2)
	ResourceSaver.save(m4, OUT_BALA, ResourceSaver.FLAG_COMPRESS)
	var m5: ArrayMesh = await finish(casing(), mat, 40.0, 0.2)
	ResourceSaver.save(m5, OUT_EST, ResourceSaver.FLAG_COMPRESS)
	ox = X0
	print("Kar98 pronta: ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	print("  M=[%.2f, 0.0] SR=[%.2f, %.2f] SF=[%.2f, %.2f] R=[%.2f, %.2f] CH=[%.2f, %.2f, %.2f] BO=%.1f BA=%.1f EJ=[%.2f, 1.3, 0.9]" % [
		111.0 - X0, SR_X - X0, LINE_Y, SF_X - X0, LINE_Y, 45.8 - X0, RT, KNOB.x - X0, KNOB.y, KNOB.z, BO, LIFT, EJX - X0])
	print("  bola (modelo): ", model(KNOB), " eixo da bola: ", (model(KNOB) - model(Vector3(36.35, -2.15, 3.85))).normalized())
	print("  clip na guia (modelo, m): ", model(CLIP_AT), " vazio: ", m3v.get_aabb())
	quit()
