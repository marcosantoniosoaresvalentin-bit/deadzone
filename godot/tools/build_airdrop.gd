## Ferramenta (roda no computador, não vai no jogo): CAIXA DE SUPRIMENTOS DO AIRDROP feita do zero em código (desenho
## próprio). Caixa reforçada de lançamento aéreo: moldura de perfis de aço com as quinas chanfradas, cantoneiras de
## reforço nos 8 cantos (com chapas em esquadro e parafusos), painéis estampados com nervuras, base com 3 patins (vãos
## para a empilhadeira, pontas chanfradas para arrastar), alças de dobrar nas cabeceiras, cintas de carga com catraca nas
## laterais maiores, dobradiças, manilhas de içamento nos 4 cantos de cima e a luz sinalizadora num poste curto sobre a
## travessa de cima da cabeceira +x (centro da lente em (0,62, 1,08, -0,38)). Por dentro: fundo falso de espuma a 0,74 m (para a carga
## aparecer de quem olha de pé, com a caixa aberta), paredes de espuma até a borda e 3 maletas rígidas presas com cinta.
## As texturas vêm de tools/make_airdrop_tex.py, num atlas só (as constantes R_* daqui são as mesmas de lá, em pixels).
## Grava (metros; origem = centro da base, no chão; y = 0 é a sola dos patins; caixa 1,30 em x, 1,00 em z, topo da
## moldura em y = 0,98):
##  - res://assets/items/airdrop_corpo.res: o corpo sem as tampas. Surface 0 = material "airdrop"; surface 1 = "luz",
##    só a lente da luz sinalizadora (UV de 0 a 1: o jogo troca o material dela por um que pisca).
##  - res://assets/items/airdrop_tampa.res: UMA meia-tampa (o jogo usa duas), com a origem no eixo da dobradiça (ao
##    longo de x). Fechada vai de z = 0 (eixo) até z = +0,47, x de -0,59 a +0,59, topo em y = +0,02. No jogo: tampa A
##    em (0, 0,96, -0,47); tampa B em (0, 0,96, +0,47) girada 180° em y; abrir = girar no x local com ângulo negativo.
##    O fecho fica em x = +0,30 e o batente em x = -0,30: com a outra tampa girada, um encaixa no outro.
## Os dois com níveis de detalhe (de longe o Godot desenha versões mais leves).
## uso:
##  1. python3 tools/make_airdrop_tex.py   (grava assets/items/airdrop_cor/orm/normal.png)
##  2. godot --headless --path . --import
##  3. godot --headless --path . -s res://tools/build_airdrop.gd
extends SceneTree

const OUT := "res://assets/items/airdrop"
const PX := 1024.0          # lado do atlas
const TD := 640.0           # perfis da moldura: px por metro ao longo da faixa

# ---------------------------------------------------------------- medidas (m)
const XF := 0.639           # face de fora dos perfis (x)
const ZF := 0.489           # face de fora dos perfis (z)
const XC := 0.6455          # face de fora das cantoneiras (x); com a cabeça dos parafusos a caixa vai até 0,65
const ZC := 0.4955          # ... (z); com os parafusos, até 0,50
const YT := 0.98            # topo da moldura (e da tampa fechada)
const XP := 0.62            # painéis das cabeceiras (x)
const ZP := 0.47            # painéis das laterais maiores (z)
const XI := 0.57            # paredes de dentro (x)
const ZI := 0.45            # paredes de dentro (z)
const YF := 0.74            # fundo falso de dentro (espuma); embaixo dele a caixa é fechada e não tem nada
const YB := 0.10            # topo dos patins (pé da moldura)
const YR0 := 0.19           # topo das travessas de baixo
const YR1 := 0.855          # pé das travessas de cima
const YL := 0.94            # topo da travessa de cima das laterais maiores (a tampa encosta aqui, a dobradiça passa por cima)
const HY := 0.96            # eixo das dobradiças (altura)
const HZ := 0.47            # eixo das dobradiças (z)
const LX := 0.589           # meia largura da tampa (1 mm de folga da moldura)
const LT := 0.02            # meia espessura da tampa
const KR := 0.02            # raio dos nós das dobradiças (no eixo: girar a tampa não os tira do lugar)
const RIB := [0.27, 0.775]  # nervuras estampadas dos painéis (altura do meio)
## maletas de dentro: x, z do meio da base, meias-medidas (x, y, z), giro em y (graus), estampa (0 laranja, 1 areia).
## Topos a 0,915 / 0,92 / 0,915 (2 cm abaixo da borda de 0,94); a alça é deitada e fica no máximo em 0,931 (a tampa
## fechada começa em 0,94)
const MALETAS := [[0.0, -0.255, 0.46, 0.0875, 0.145, 0.0, 0], [-0.27, 0.172, 0.205, 0.09, 0.182, 4.0, 1],
	[0.272, 0.165, 0.195, 0.0875, 0.172, -3.0, 0]]
## emissão fraca só por dentro (espuma, maletas e as cintas delas; ~20 % do albedo), para o interior não ficar preto
## na sombra. Vai numa máscara pequena guardada dentro do .res (512 px = 2 px do atlas por texel; os retângulos do
## atlas são todos pares, então não vaza para as regiões vizinhas)
const EMI := [[R_FOAMW, [44, 45, 46]], [R_FOAMF, [44, 45, 46]], [R_CASE_A, [101, 52, 10]], [R_CASE_B, [90, 75, 48]],
	[R_WEB, [70, 70, 68]]]
const HINGE := [-0.28, 0.28]  # dobradiças: x do meio (nó da tampa com 0,10; nós do corpo de 0,046 dos dois lados)
const STRAP := [-0.44, 0.44]  # cintas das laterais maiores (x do meio)
const LUZ := Vector2(0.62, -0.38)  # luz sinalizadora (x, z): sobre a travessa de cima da cabeceira +x, perto do canto -z

# ---------------------------------------------------------------- atlas (px: x, y, largura, altura) = make_airdrop_tex.py
const R_LONG := Rect2(0, 0, 640, 368)       # painel da lateral maior: x -0,60..0,60 (u), y 0,87..0,18 (v)
const R_LID := Rect2(0, 368, 640, 244)      # tampa por cima: x 0,59..-0,59 (u), z 0,47..0,02 (v)
const R_END := Rect2(640, 0, 384, 294)      # painel da cabeceira: z 0,45..-0,45 (u, na +x), y 0,87..0,18 (v)
const M_ZINC := Rect2(640, 294, 192, 40)    # aço zincado (chapas)
const M_ZINCT := Rect2(832, 294, 192, 40)   # aço zincado (tubos: u ao longo, v na volta)
const C_FX := Rect2(640, 334, 100, 60)      # cantoneira: face de fora (lado comprido = altura)
const C_FZ := Rect2(640, 394, 100, 46)      # cantoneira: a outra face de fora
const C_TOP := Rect2(740, 334, 60, 46)      # cantoneira: topo
const C_GE := Rect2(740, 380, 92, 60)       # chapa em esquadro da cabeceira
const C_GL := Rect2(640, 440, 96, 46)       # chapa em esquadro da lateral maior
const C_CH := Rect2(736, 440, 96, 46)       # chanfros das cantoneiras (bem gastos)
const M_DARK := Rect2(832, 334, 96, 76)     # aço oxidado preto (catraca, fecho)
const M_PLATE := Rect2(928, 334, 96, 76)    # chapa zincada (presilhas)
const M_BLACK := Rect2(832, 410, 96, 76)    # plástico preto (corpo da luz)
const M_GRIP := Rect2(928, 410, 96, 76)     # borracha (punhos)
const R_CASE_A := Rect2(640, 486, 192, 126) # maleta grafite (em cima 55%, lados embaixo)
const R_CASE_B := Rect2(832, 486, 192, 126) # maleta areia
const R_T1 := Rect2(0, 612, 1024, 80)       # perfil: travessa de cima das cabeceiras (0,125 m)
const R_T2 := Rect2(0, 692, 1024, 56)       # perfil: travessa de cima das laterais maiores (0,085 m)
const R_T3 := Rect2(0, 748, 1024, 58)       # perfil: travessas de baixo (0,09 m)
const R_T4 := Rect2(0, 806, 1024, 36)       # perfil: colunas, topos e faces estreitas
const R_T5 := Rect2(0, 842, 1024, 12)       # chanfros dos perfis (gastos, aparece o aço)
const R_ZEB := Rect2(0, 854, 1024, 48)      # zebrado dos patins (480 px/m)
const R_FOAMW := Rect2(0, 902, 256, 122)    # espuma das paredes de dentro, do fundo falso até 0,86 (v = 0 em cima)
const R_FOAMF := Rect2(256, 902, 256, 122)  # espuma do fundo falso (com a sombra de contato das maletas)
const R_STRAP := Rect2(512, 902, 512, 24)   # cinta laranja (u ao longo)
const R_WEB := Rect2(512, 926, 512, 14)     # cinta cinza das maletas
const R_DIRT := Rect2(512, 940, 256, 84)    # fundo de baixo e patins (cinza grafite com poeira)
const R_LIDB := Rect2(768, 940, 256, 84)    # tampa por baixo (chapa pintada com reforços): x (u), z (v)

const AXV := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
const FK := [["x-", "x+"], ["y-", "y+"], ["z-", "z+"]]

var st: SurfaceTool
var st_corpo := SurfaceTool.new()
var st_luz := SurfaceTool.new()
var st_tampa := SurfaceTool.new()
var xf := Transform3D.IDENTITY      # peças giradas (maletas)
var lente_c := Vector3.ZERO

func _init() -> void:
	for s in [st_corpo, st_luz, st_tampa]:
		(s as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	st = st_corpo
	_base()
	_moldura()
	_paineis()
	_cantoneiras()
	_alcas()
	_cintas()
	_dobradicas_corpo()
	_manilhas()
	_luz()
	_interior()
	st = st_tampa
	_tampa()
	var mat := _material()
	var lente := StandardMaterial3D.new()
	lente.resource_name = "luz"
	lente.albedo_color = Color(1.0, 0.32, 0.12)
	lente.roughness = 0.15
	lente.emission_enabled = true
	lente.emission = Color(1.0, 0.22, 0.06)
	lente.emission_energy_multiplier = 1.5
	_salva(OUT + "_corpo.res", [[st_corpo, mat, "airdrop"], [st_luz, lente, "luz"]])
	_salva(OUT + "_tampa.res", [[st_tampa, mat, "airdrop"]])
	print("centro da lente da luz: ", lente_c)
	quit()

func _material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "airdrop"
	mat.albedo_texture = load(OUT + "_cor.png")
	mat.metallic = 1.0
	mat.roughness = 1.0
	mat.metallic_texture = load(OUT + "_orm.png")
	mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mat.roughness_texture = load(OUT + "_orm.png")
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.ao_enabled = true
	mat.ao_texture = load(OUT + "_orm.png")
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled = true
	mat.normal_texture = load(OUT + "_normal.png")
	var img := Image.create(512, 512, false, Image.FORMAT_RGB8)
	img.fill(Color.BLACK)
	for e in EMI:
		var r: Rect2 = e[0]
		var c: Array = e[1]
		img.fill_rect(Rect2i(int(r.position.x) / 2, int(r.position.y) / 2, int(r.size.x) / 2, int(r.size.y) / 2),
			Color8(c[0], c[1], c[2]))
	mat.emission_enabled = true
	# multiplicar: só a máscara brilha (somar faria a caixa inteira ganhar +1 de branco)
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission = Color.WHITE
	mat.emission_energy_multiplier = 1.0
	mat.emission_texture = ImageTexture.create_from_image(img)
	return mat

## surfs = [[SurfaceTool, material, nome], ...] -> ArrayMesh com níveis de detalhe
func _salva(path: String, surfs: Array) -> void:
	var im := ImporterMesh.new()
	var tris := []
	for s in surfs:
		var t: SurfaceTool = s[0]
		t.index()
		t.generate_tangents()
		var arr := t.commit_to_arrays()
		tris.append((arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, s[1], s[2])
	im.generate_lods(25.0, 60.0, [])
	var info := []
	for i in im.get_surface_count():
		var l := []
		for k in im.get_surface_lod_count(i):
			l.append(im.get_surface_lod_indices(i, k).size() / 3)
		info.append(l)
	var am := im.get_mesh()
	print(path, " ", ResourceSaver.save(am, path, ResourceSaver.FLAG_COMPRESS), " — triângulos por surface ", tris,
		", níveis ", info, ", caixa ", am.get_aabb())

# ================================================================ primitivas

## ponto (s, t) de 0 a 1 dentro de um retângulo do atlas (px), com 1,5 px de margem (os níveis de mipmap não puxam a
## cor do vizinho)
static func _uv(r: Rect2, s: float, t: float) -> Vector2:
	return (r.position + Vector2(1.5, 1.5) + (r.size - Vector2(3.0, 3.0)) * Vector2(s, t)) / PX

## pedaço de uma faixa de perfil (R_T*) para uma face de comprimento len (m), a partir de u0 px
static func _tr(t: Rect2, len: float, u0: float = 0.0) -> Rect2:
	return Rect2(t.position.x + u0, t.position.y, minf(len * TD, t.size.x - u0), t.size.y)

## triângulo com a frente para "out" (o Godot desenha a face da frente no sentido horário); passa pela transformação xf
func _tri(p: Array, n: Array, uv: Array, out: Vector3) -> void:
	var q := []
	var nn := []
	for k in 3:
		q.append(xf * (p[k] as Vector3))
		nn.append((xf.basis * (n[k] as Vector3)).normalized())
	var o: Vector3 = xf.basis * out
	var a: Vector3 = q[0]
	var b: Vector3 = q[1]
	var c: Vector3 = q[2]
	var order := [0, 1, 2]
	if (b - a).cross(c - a).dot(o) > 0.0:
		order = [0, 2, 1]
	for k in order:
		st.set_normal(nn[k])
		st.set_uv(uv[k])
		st.add_vertex(q[k])

func _quad(p: Array, n: Array, uv: Array, out: Vector3) -> void:
	_tri([p[0], p[1], p[2]], [n[0], n[1], n[2]], [uv[0], uv[1], uv[2]], out)
	_tri([p[0], p[2], p[3]], [n[0], n[2], n[3]], [uv[0], uv[2], uv[3]], out)

## polígono plano convexo (em leque), normal n; uvf.call(ponto) -> UV
func _poly(p: Array, n: Vector3, uvf: Callable) -> void:
	for i in range(1, p.size() - 1):
		_tri([p[0], p[i], p[i + 1]], [n, n, n], [uvf.call(p[0]), uvf.call(p[i]), uvf.call(p[i + 1])], n)

## UV de uma face da caixa chanfrada: u no lado mais comprido da face (para +), v no outro (de cima para baixo se é o y)
func _fuv(r: Rect2, p: Vector3, c: Vector3, h: Vector3, b: float, i: int) -> Vector2:
	var j := (i + 1) % 3
	var k := (i + 2) % 3
	var L := j if h[j] >= h[k] else k
	var S := k if L == j else j
	var hl: float = maxf(h[L] - b, 1e-6)
	var hs: float = maxf(h[S] - b, 1e-6)
	var s: float = (p[L] - c[L] + hl) / (2.0 * hl)
	var t: float = (p[S] - c[S] + hs) / (2.0 * hs)
	if S == 1:
		t = 1.0 - t
	return _uv(r, s, t)

## caixa com todas as quinas chanfradas (b): centro c, meias-medidas h. regs: retângulo do atlas por face ("x-", "x+",
## "y-", "y+", "z-", "z+"; "*" = as que faltam; "ch" = chanfros e cantos). Cada face estica no seu retângulo.
## skip: faces que ficam escondidas (não faz). ch_len: comprimento de chanfro que ocupa a faixa "ch" inteira
func _bbox(c: Vector3, h: Vector3, b: float, regs: Dictionary, skip: Array = [], ch_len: float = 1.2) -> void:
	var dflt: Rect2 = regs.get("*", M_ZINC)
	for i in 3:
		var j := (i + 1) % 3
		var k := (i + 2) % 3
		for si in [-1.0, 1.0]:
			var key: String = FK[i][0 if si < 0.0 else 1]
			if key in skip:
				continue
			var n: Vector3 = AXV[i] * si
			var fc: Vector3 = c + n * h[i]
			var ej: Vector3 = AXV[j] * (h[j] - b)
			var ek: Vector3 = AXV[k] * (h[k] - b)
			var q := [fc - ej - ek, fc + ej - ek, fc + ej + ek, fc - ej + ek]
			var r: Rect2 = regs.get(key, dflt)
			var uvs := []
			for p in q:
				uvs.append(_fuv(r, p, c, h, b, i))
			_quad(q, [n, n, n, n], uvs, n)
	if b <= 0.0:
		return
	var rc: Rect2 = regs.get("ch", dflt)
	for i in 3:
		for j in range(i + 1, 3):
			var k := 3 - i - j
			for si in [-1.0, 1.0]:
				for sj in [-1.0, 1.0]:
					var n: Vector3 = (AXV[i] * si + AXV[j] * sj).normalized()
					var pa: Vector3 = c + AXV[i] * (si * h[i]) + AXV[j] * (sj * (h[j] - b))
					var pb: Vector3 = c + AXV[i] * (si * (h[i] - b)) + AXV[j] * (sj * h[j])
					var ek: Vector3 = AXV[k] * (h[k] - b)
					var uw := clampf(2.0 * (h[k] - b) / ch_len, 0.03, 1.0)
					var u0 := fmod(absf(c[k]) * 1.7, 1.0 - uw) if uw < 1.0 else 0.0
					_quad([pa - ek, pa + ek, pb + ek, pb - ek], [n, n, n, n],
						[_uv(rc, u0, 0.0), _uv(rc, u0 + uw, 0.0), _uv(rc, u0 + uw, 1.0), _uv(rc, u0, 1.0)], n)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var n := Vector3(sx, sy, sz).normalized()
				var p0 := c + Vector3(sx * h.x, sy * (h.y - b), sz * (h.z - b))
				var p1 := c + Vector3(sx * (h.x - b), sy * h.y, sz * (h.z - b))
				var p2 := c + Vector3(sx * (h.x - b), sy * (h.y - b), sz * h.z)
				_tri([p0, p1, p2], [n, n, n], [_uv(rc, 0.0, 0.0), _uv(rc, 0.03, 0.0), _uv(rc, 0.015, 1.0)], n)

## chapa plana (polígono convexo pts2 no plano da face) com espessura: "eixo" 0 = chapa no plano yz (pts2 = (z, y)),
## 2 = chapa no plano xy (pts2 = (x, y)); w0..w1 = de onde até onde vai no eixo da normal; sn = lado de fora (+1/-1).
## uvf.call(Vector2) -> UV da face de fora; bordas na faixa rb; skip_e: índices de borda escondidos
func _chapa(pts2: Array, eixo: int, w0: float, w1: float, sn: float, uvf: Callable, rb: Rect2, skip_e: Array = []) -> void:
	var P3 := func(v: Vector2, w: float) -> Vector3:
		return Vector3(w, v.y, v.x) if eixo == 0 else Vector3(v.x, v.y, w)
	var nf := Vector3(sn, 0, 0) if eixo == 0 else Vector3(0, 0, sn)
	var fora := []
	for v in pts2:
		fora.append(P3.call(v, w1))
	var uvs := []
	for v in pts2:
		uvs.append(uvf.call(v))
	for i in range(1, pts2.size() - 1):
		_tri([fora[0], fora[i], fora[i + 1]], [nf, nf, nf], [uvs[0], uvs[i], uvs[i + 1]], nf)
	var cen := Vector2.ZERO
	for v in pts2:
		cen += v
	cen /= pts2.size()
	for i in pts2.size():
		if i in skip_e:
			continue
		var a: Vector2 = pts2[i]
		var b: Vector2 = pts2[(i + 1) % pts2.size()]
		var d := b - a
		var n2 := Vector2(d.y, -d.x).normalized()
		if n2.dot((a + b) * 0.5 - cen) < 0.0:
			n2 = -n2
		var n: Vector3 = P3.call(n2, 0.0)
		var ln := clampf(d.length() / 0.15, 0.05, 1.0)
		_quad([P3.call(a, w0), P3.call(b, w0), P3.call(b, w1), P3.call(a, w1)], [n, n, n, n],
			[_uv(rb, 0.0, 0.0), _uv(rb, ln, 0.0), _uv(rb, ln, 1.0), _uv(rb, 0.0, 1.0)], n)

## tubo pela linha P (normais suaves, transporte paralelo do referencial), raio r, seg lados; UV: u ao longo, v na volta
func _tube(P: Array, r: float, seg: int, reg: Rect2, caps := true) -> void:
	var n := P.size()
	var T := []
	for i in n:
		var a: Vector3 = P[maxi(i - 1, 0)]
		var b: Vector3 = P[mini(i + 1, n - 1)]
		T.append((b - a).normalized())
	var t0: Vector3 = T[0]
	var nrm := t0.cross(Vector3.UP if absf(t0.y) < 0.9 else Vector3.RIGHT).normalized()
	var F := []
	for i in n:
		var t: Vector3 = T[i]
		nrm = (nrm - t * nrm.dot(t)).normalized()
		F.append([nrm, t.cross(nrm)])
	var L := [0.0]
	for i in range(1, n):
		L.append(float(L[i - 1]) + (P[i] as Vector3).distance_to(P[i - 1]))
	var tot: float = maxf(L[n - 1], 1e-6)
	for i in n - 1:
		var fa: Array = F[i]
		var fb: Array = F[i + 1]
		var pa: Vector3 = P[i]
		var pb: Vector3 = P[i + 1]
		var u0: float = float(L[i]) / tot
		var u1: float = float(L[i + 1]) / tot
		for s in seg:
			var a0 := TAU * s / seg
			var a1 := TAU * (s + 1) / seg
			var d00: Vector3 = fa[0] * cos(a0) + fa[1] * sin(a0)
			var d01: Vector3 = fa[0] * cos(a1) + fa[1] * sin(a1)
			var d10: Vector3 = fb[0] * cos(a0) + fb[1] * sin(a0)
			var d11: Vector3 = fb[0] * cos(a1) + fb[1] * sin(a1)
			var v0 := float(s) / seg
			var v1 := float(s + 1) / seg
			_quad([pa + d00 * r, pa + d01 * r, pb + d11 * r, pb + d10 * r], [d00, d01, d11, d10],
				[_uv(reg, u0, v0), _uv(reg, u0, v1), _uv(reg, u1, v1), _uv(reg, u1, v0)], d00 + d01 + d10 + d11)
	if caps:
		for e in [[0, -1.0], [n - 1, 1.0]]:
			var i: int = e[0]
			var c: Vector3 = P[i]
			var nn: Vector3 = (T[i] as Vector3) * float(e[1])
			var f: Array = F[i]
			var ring := []
			for s in seg:
				var a := TAU * s / seg
				var d: Vector3 = f[0] * cos(a) + f[1] * sin(a)
				ring.append(c + d * r)
			_poly(ring, nn, func(_q: Vector3) -> Vector2: return _uv(reg, 0.5, 0.5))

## sólido de revolução em volta do eixo vertical que passa por c: P = [[r, y, quina], ...]; UV: u na volta, v ao longo
## do perfil (de 0 a 1), dentro de reg
func _lathe(c: Vector3, P: Array, seg: int, reg: Rect2) -> void:
	var sn := []
	var L := [0.0]
	for i in P.size() - 1:
		var d := Vector2(float(P[i + 1][0]) - float(P[i][0]), float(P[i + 1][1]) - float(P[i][1]))
		sn.append(Vector2(d.y, -d.x).normalized())
		L.append(float(L[i]) + d.length())
	var tot: float = maxf(L[L.size() - 1], 1e-6)
	for i in P.size() - 1:
		var na: Vector2 = sn[i]
		var nb: Vector2 = sn[i]
		if i > 0 and not P[i][2]:
			na = (sn[i - 1] + sn[i]).normalized()
		if i < P.size() - 2 and not P[i + 1][2]:
			nb = (sn[i] + sn[i + 1]).normalized()
		var ra: float = P[i][0]
		var ya: float = P[i][1]
		var rb: float = P[i + 1][0]
		var yb: float = P[i + 1][1]
		var si: Vector2 = sn[i]
		var va: float = float(L[i]) / tot
		var vb: float = float(L[i + 1]) / tot
		for s in seg:
			var a0 := TAU * s / seg
			var a1 := TAU * (s + 1) / seg
			var d0 := Vector3(cos(a0), 0.0, -sin(a0))
			var d1 := Vector3(cos(a1), 0.0, -sin(a1))
			var pa0: Vector3 = c + d0 * ra + Vector3(0, ya, 0)
			var pa1: Vector3 = c + d1 * ra + Vector3(0, ya, 0)
			var pb1: Vector3 = c + d1 * rb + Vector3(0, yb, 0)
			var pb0: Vector3 = c + d0 * rb + Vector3(0, yb, 0)
			var n0a: Vector3 = (d0 * na.x + Vector3(0, na.y, 0)).normalized()
			var n1a: Vector3 = (d1 * na.x + Vector3(0, na.y, 0)).normalized()
			var n1b: Vector3 = (d1 * nb.x + Vector3(0, nb.y, 0)).normalized()
			var n0b: Vector3 = (d0 * nb.x + Vector3(0, nb.y, 0)).normalized()
			var out: Vector3 = (d0 + d1) * 0.5 * si.x + Vector3(0, si.y, 0)
			if ra < 1e-6:            # ponta no eixo: triângulo
				_tri([pa0, pb1, pb0], [n0a, n1b, n0b], [_uv(reg, float(s) / seg, va), _uv(reg, float(s + 1) / seg, vb),
					_uv(reg, float(s) / seg, vb)], out)
			elif rb < 1e-6:
				_tri([pa0, pa1, pb0], [n0a, n1a, n0b], [_uv(reg, float(s) / seg, va), _uv(reg, float(s + 1) / seg, va),
					_uv(reg, float(s) / seg, vb)], out)
			else:
				_quad([pa0, pa1, pb1, pb0], [n0a, n1a, n1b, n0b], [_uv(reg, float(s) / seg, va),
					_uv(reg, float(s + 1) / seg, va), _uv(reg, float(s + 1) / seg, vb), _uv(reg, float(s) / seg, vb)], out)

## parafuso sextavado na superfície (p, normal n)
func _parafuso(p: Vector3, n: Vector3, r: float = 0.0065, hh: float = 0.0035) -> void:
	var a := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var bq := n.cross(a)
	var ring := []
	for i in 6:
		var ang := TAU * i / 6.0 + 0.4
		ring.append(a * (cos(ang) * r) + bq * (sin(ang) * r))
	var top := []
	for i in 6:
		var d: Vector3 = ring[i]
		var d2: Vector3 = ring[(i + 1) % 6]
		var fn := ((d + d2).normalized() + n * 0.35).normalized()
		var ua := 0.1 + 0.13 * i
		_quad([p + d, p + d2, p + d2 * 0.82 + n * hh, p + d * 0.82 + n * hh], [fn, fn, fn, fn],
			[_uv(M_ZINC, ua, 0.2), _uv(M_ZINC, ua + 0.1, 0.2), _uv(M_ZINC, ua + 0.1, 0.35), _uv(M_ZINC, ua, 0.35)], fn)
		top.append(p + d * 0.82 + n * hh)
	_poly(top, n, func(_q: Vector3) -> Vector2: return _uv(M_ZINC, 0.8, 0.7))

# ================================================================ peças do corpo

## base: 3 patins ao longo de z (os de fora rentes à moldura, um no meio) e o fundo que aparece pelos vãos da empilhadeira
func _base() -> void:
	for xr in [[0.47, XF], [-0.09, 0.09], [-XF, -0.47]]:
		_patim(xr[0], xr[1])
	# chapa do fundo só entre as travessas de baixo (elas mostram o amarelo por baixo; nos cantos ficam os patins). Vai até
	# onde começa a face de baixo das travessas (0,57 / 0,44 + chanfro de 6 mm): cobre o chanfro e não fica no mesmo plano
	var n := Vector3.DOWN
	_quad([Vector3(-0.576, YB, -0.446), Vector3(0.576, YB, -0.446), Vector3(0.576, YB, 0.446), Vector3(-0.576, YB, 0.446)], [n, n, n, n],
		[_uv(R_DIRT, 0, 0), _uv(R_DIRT, 1, 0), _uv(R_DIRT, 1, 1), _uv(R_DIRT, 0, 1)], n)

## patim de x0 a x1: perfil (z, y) com as pontas chanfradas embaixo; zebrado por fora, aço sujo por dentro e embaixo
func _patim(x0: float, x1: float) -> void:
	var zt := ZF
	var zb := 0.43
	var yc := 0.045
	var P := [Vector2(-zt, YB), Vector2(-zt, yc), Vector2(-zb, 0.0), Vector2(zb, 0.0), Vector2(zt, yc), Vector2(zt, YB)]
	for e in [[x0, -1.0], [x1, 1.0]]:
		var x: float = e[0]
		var n := Vector3(float(e[1]), 0, 0)
		var fora := absf(x) > 0.6
		var pts := []
		for v in P:
			pts.append(Vector3(x, v.y, v.x))
		var uvf: Callable
		if fora:
			uvf = func(p: Vector3) -> Vector2:
				return (R_ZEB.position + Vector2(1.5 + (p.z + zt) * 480.0, 1.5 + (YB - p.y) / YB * (R_ZEB.size.y - 3.0))) / PX
		else:
			uvf = func(p: Vector3) -> Vector2: return _uv(R_DIRT, (p.z + zt) / (2.0 * zt), (YB - p.y) / YB)
		_poly(pts, n, uvf)
	var U0 := {0: 500.0, 1: 600.0, 3: 700.0, 4: 800.0}
	for i in P.size() - 1:
		var a: Vector2 = P[i]
		var b: Vector2 = P[i + 1]
		var d := b - a
		var n2 := Vector2(d.y, -d.x).normalized()
		var n := Vector3(0, n2.y, n2.x)
		var q := [Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x)]
		var uvs := []
		if i == 2:
			uvs = [_uv(R_DIRT, 0, 0), _uv(R_DIRT, 1, 0), _uv(R_DIRT, 1, 1), _uv(R_DIRT, 0, 1)]
		else:
			var u0: float = U0[i]
			var w := (x1 - x0) * 480.0
			var ln := minf(d.length() * 480.0, R_ZEB.size.y - 3.0)
			var o := R_ZEB.position + Vector2(1.5, 1.5)
			uvs = [(o + Vector2(u0, 0)) / PX, (o + Vector2(u0 + w, 0)) / PX, (o + Vector2(u0 + w, ln)) / PX, (o + Vector2(u0, ln)) / PX]
		_quad(q, [n, n, n, n], uvs, n)

## moldura: colunas dos cantos, travessas de baixo e de cima (as pontas ficam dentro das cantoneiras) e a aba de dentro
## onde a tampa encosta nas cabeceiras
func _moldura() -> void:
	var b := 0.006
	var k := 0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Vector3(sx * (0.59 + XF) * 0.5, 0.54, sz * (0.44 + ZF) * 0.5)
			var h := Vector3((XF - 0.59) * 0.5, 0.34, (ZF - 0.44) * 0.5)
			_bbox(c, h, b, {"*": _tr(R_T4, 0.68, 450.0 * (k % 2)), "ch": R_T5}, ["y-", "y+"])
			k += 1
	for sz in [-1.0, 1.0]:
		var ko: String = "z+" if sz > 0.0 else "z-"
		var ki: String = "z-" if sz > 0.0 else "z+"
		_bbox(Vector3(0, (YB + YR0) * 0.5, sz * (0.44 + ZF) * 0.5), Vector3(0.59, (YR0 - YB) * 0.5, (ZF - 0.44) * 0.5), b,
			{ko: _tr(R_T3, 1.18), "y+": _tr(R_T4, 1.18), "y-": _tr(R_T4, 1.18), ki: _tr(R_T4, 1.18), "ch": R_T5}, ["x-", "x+"])
		# (as pontas entram 1 cm na coluna/cantoneira: o chanfro da ponta fica escondido e não abre fresta no canto)
		_bbox(Vector3(0, (YR1 + YL) * 0.5, sz * (0.445 + ZF) * 0.5), Vector3(0.60, (YL - YR1) * 0.5, (ZF - 0.445) * 0.5), b,
			{ko: _tr(R_T2, 1.20), "y+": _tr(R_T4, 1.20), "y-": _tr(R_T4, 1.20), ki: _tr(R_T4, 1.20), "ch": R_T5}, ["x-", "x+"])
	for sx in [-1.0, 1.0]:
		var ko: String = "x+" if sx > 0.0 else "x-"
		var ki: String = "x-" if sx > 0.0 else "x+"
		_bbox(Vector3(sx * (0.57 + XF) * 0.5, (YB + YR0) * 0.5, 0), Vector3((XF - 0.57) * 0.5, (YR0 - YB) * 0.5, 0.44), b,
			{ko: _tr(R_T3, 0.88, 140.0), "y+": _tr(R_T4, 0.88, 140.0), "y-": _tr(R_T4, 0.88), ki: _tr(R_T4, 0.88), "ch": R_T5},
			["z-", "z+"])
		_bbox(Vector3(sx * (0.59 + XF) * 0.5, (YR1 + YT) * 0.5, 0), Vector3((XF - 0.59) * 0.5, (YT - YR1) * 0.5, 0.44), b,
			{ko: _tr(R_T1, 0.88), "y+": _tr(R_T4, 0.88, 300.0), "y-": _tr(R_T4, 0.88), ki: _tr(R_T4, 0.88, 120.0), "ch": R_T5},
			["z-", "z+"])
		# aba de dentro (a tampa encosta em cima dela; por dentro é a faixa de cima das paredes)
		_bbox(Vector3(sx * 0.58, (YR1 + YL) * 0.5, 0), Vector3(0.015, (YL - YR1) * 0.5, 0.445), 0.0,
			{"*": _tr(R_T4, 0.89, 60.0)}, ["z-", "z+"])

## painéis estampados (azul-marinho), recuados da moldura, com 2 nervuras de reforço
func _paineis() -> void:
	for sz in [-1.0, 1.0]:
		var n := Vector3(0, 0, sz)
		var uvf := func(p: Vector3) -> Vector2: return _uv(R_LONG, (sz * p.x + 0.60) / 1.20, (0.87 - p.y) / 0.69)
		var z: float = sz * ZP
		_poly([Vector3(-0.59, YR0, z), Vector3(0.59, YR0, z), Vector3(0.59, YR1, z), Vector3(-0.59, YR1, z)], n, uvf)
		for yc in RIB:
			_nervura(yc, 2, sz, 0.59, uvf)
	for sx in [-1.0, 1.0]:
		var n := Vector3(sx, 0, 0)
		var uvf := func(p: Vector3) -> Vector2: return _uv(R_END, (0.45 - sx * p.z) / 0.90, (0.87 - p.y) / 0.69)
		var x: float = sx * XP
		_poly([Vector3(x, YR0, -0.44), Vector3(x, YR0, 0.44), Vector3(x, YR1, 0.44), Vector3(x, YR1, -0.44)], n, uvf)
		for yc in RIB:
			_nervura(yc, 0, sx, 0.44, uvf)

## nervura estampada (perfil trapézio, 12 mm de alto) no painel: eixo 2 = painel da lateral maior (corre em x), 0 =
## painel da cabeceira (corre em z); s = lado; hl = meio comprimento
func _nervura(yc: float, eixo: int, s: float, hl: float, uvf: Callable) -> void:
	var w0 := (ZP if eixo == 2 else XP) * s
	var w1 := w0 + 0.012 * s
	var A := 0.025
	var T := 0.014
	var rows := [[yc - A, w0], [yc - T, w1], [yc + T, w1], [yc + A, w0]]
	var P := func(l: float, y: float, w: float) -> Vector3:
		return Vector3(l, y, w) if eixo == 2 else Vector3(w, y, l)
	for i in 3:
		var ya: float = rows[i][0]
		var wa: float = rows[i][1]
		var yb: float = rows[i + 1][0]
		var wb: float = rows[i + 1][1]
		var dy := yb - ya
		var dw := wb - wa
		var nw := dy * s
		var ny := -dw * s
		var nl := Vector2(nw, ny).normalized()
		if nl.x * s < 0.0:
			nl = -nl
		var n: Vector3 = P.call(0.0, nl.y, nl.x)
		var q := [P.call(-hl, ya, wa), P.call(hl, ya, wa), P.call(hl, yb, wb), P.call(-hl, yb, wb)]
		_quad(q, [n, n, n, n], [uvf.call(q[0]), uvf.call(q[1]), uvf.call(q[2]), uvf.call(q[3])], n)

## cantoneiras de reforço nos 8 cantos (amarelas, mais grossas que a moldura) com chapas em esquadro sobre as travessas
func _cantoneiras() -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for top in [false, true]:
				_cantoneira(sx, sz, top)

func _cantoneira(sx: float, sz: float, top: bool) -> void:
	var y0 := 0.86 if top else YB
	var y1 := YT if top else 0.22
	var c := Vector3(sx * (0.59 + XC) * 0.5, (y0 + y1) * 0.5, sz * (0.425 + ZC) * 0.5)
	var h := Vector3((XC - 0.59) * 0.5, (y1 - y0) * 0.5, (ZC - 0.425) * 0.5)
	_bbox(c, h, 0.008, {"x-": C_FX, "x+": C_FX, "z-": C_FZ, "z+": C_FZ, "y+": C_TOP, "y-": C_TOP, "ch": C_CH}, ["y-"], 0.12)
	# chapa em esquadro na lateral maior (sobre a travessa; em cima não passa de y = 0,94, onde a tampa gira)
	var gl: Array
	if top:
		gl = [Vector2(0.59, 0.86), Vector2(0.59, YL), Vector2(0.47, YL), Vector2(0.47, 0.925)]
	else:
		gl = [Vector2(0.59, 0.22), Vector2(0.59, YB), Vector2(0.47, YB), Vector2(0.47, 0.115)]
	var glx := []
	for v in gl:
		glx.append(Vector2(sx * v.x, v.y))
	var gy0 := 0.86 if top else YB
	var gy1 := YL if top else 0.22
	_chapa(glx, 2, sz * (ZF - 0.002), sz * ZC, sz,
		func(v: Vector2) -> Vector2: return _uv(C_GL, (0.59 - absf(v.x)) / 0.12, (gy1 - v.y) / (gy1 - gy0)),
		C_CH, [0])
	# chapa em esquadro na cabeceira
	var ge: Array
	if top:
		ge = [Vector2(0.425, 0.86), Vector2(0.425, YT), Vector2(0.30, YT), Vector2(0.30, 0.945)]
	else:
		ge = [Vector2(0.425, 0.22), Vector2(0.425, YB), Vector2(0.30, YB), Vector2(0.30, 0.135)]
	var gez := []
	for v in ge:
		gez.append(Vector2(sz * v.x, v.y))
	_chapa(gez, 0, sx * (XF - 0.002), sx * XC, sx,
		func(v: Vector2) -> Vector2: return _uv(C_GE, (0.425 - absf(v.x)) / 0.125, (YT - v.y) / 0.12 if top else (0.22 - v.y) / 0.12),
		C_CH, [0])
	# parafusos: um em cada chapa e dois em cada face de fora da cantoneira
	var yb := 0.915 if top else 0.145
	_parafuso(Vector3(sx * 0.535, yb + (0.008 if top else -0.004), sz * ZC), Vector3(0, 0, sz), 0.0065, 0.0042)
	_parafuso(Vector3(sx * XC, (0.95 if top else 0.15), sz * 0.36), Vector3(sx, 0, 0), 0.0065, 0.0042)
	var yy := 0.925 if top else 0.155
	_parafuso(Vector3(sx * XC, yy, sz * 0.4625), Vector3(sx, 0, 0), 0.0065, 0.0042)
	_parafuso(Vector3(sx * 0.62, yy, sz * ZC), Vector3(0, 0, sz), 0.0065, 0.0042)

## alças de dobrar nas cabeceiras: suportes parafusados e o arco de aço pendurado rente ao painel, com punho de borracha
func _alcas() -> void:
	for sx in [-1.0, 1.0]:
		for zz in [-0.15, 0.15]:
			_bbox(Vector3(sx * (XP + 0.011), 0.64, zz), Vector3(0.011, 0.028, 0.022), 0.003, {"*": M_PLATE})
			_parafuso(Vector3(sx * (XP + 0.022), 0.655, zz), Vector3(sx, 0, 0), 0.005, 0.0025)
		var xa: float = sx * (XP + 0.0135)
		var R := 0.03
		var P := [Vector3(xa, 0.64, -0.15)]
		for i in 5:
			var a := PI + (PI * 0.5) * i / 4.0
			P.append(Vector3(xa, 0.525 + R + sin(a) * R, -0.15 + R + cos(a) * R))
		for i in 5:
			var a := PI * 1.5 + (PI * 0.5) * i / 4.0
			P.append(Vector3(xa, 0.525 + R + sin(a) * R, 0.15 - R + cos(a) * R))
		P.append(Vector3(xa, 0.64, 0.15))
		_tube(P, 0.0085, 8, M_ZINCT)
		_tube([Vector3(xa, 0.525, -0.09), Vector3(xa, 0.525, 0.09)], 0.0125, 8, M_GRIP)

## cintas de carga laranja nas laterais maiores: presilhas parafusadas nas travessas e catraca
func _cintas() -> void:
	for sz in [-1.0, 1.0]:
		for xc in STRAP:
			_cinta(xc, sz)

func _cinta(xc: float, sz: float) -> void:
	var z0 := sz * 0.483
	var z1 := sz * 0.486
	var w := 0.025
	var n := Vector3(0, 0, sz)
	var u_of := func(y: float) -> float: return (y - YR0) / (YR1 - YR0)
	_poly([Vector3(xc - w, YR0, z1), Vector3(xc + w, YR0, z1), Vector3(xc + w, YR1, z1), Vector3(xc - w, YR1, z1)], n,
		func(p: Vector3) -> Vector2: return _uv(R_STRAP, u_of.call(p.y), (sz * (p.x - xc) + w) / (2.0 * w)))
	for s in [-1.0, 1.0]:
		var x: float = xc + s * w
		_poly([Vector3(x, YR0, z0), Vector3(x, YR0, z1), Vector3(x, YR1, z1), Vector3(x, YR1, z0)], Vector3(s, 0, 0),
			func(p: Vector3) -> Vector2: return _uv(R_STRAP, u_of.call(p.y), 0.04))
	for yy in [[0.868, 0.926], [0.122, 0.18]]:
		var yc: float = (yy[0] + yy[1]) * 0.5
		_bbox(Vector3(xc, yc, sz * (ZF + 0.0015)), Vector3(0.036, (yy[1] - yy[0]) * 0.5, 0.0035), 0.0, {"*": M_PLATE}, ["z-" if sz > 0.0 else "z+"])
		for s in [-1.0, 1.0]:
			_parafuso(Vector3(xc + s * 0.022, yc, sz * (ZF + 0.005)), Vector3(0, 0, sz), 0.0055, 0.0025)
	# catraca: chapa de base, laterais, carretel e alavanca com punho
	var kz: String = "z-" if sz > 0.0 else "z+"
	_bbox(Vector3(xc, 0.415, sz * 0.4875), Vector3(0.028, 0.05, 0.0015), 0.0, {"*": M_DARK}, [kz])
	for s in [-1.0, 1.0]:
		_bbox(Vector3(xc + s * 0.03, 0.415, sz * 0.4925), Vector3(0.0018, 0.056, 0.0055), 0.0, {"*": M_ZINC}, [kz])
	_tube([Vector3(xc - 0.03, 0.38, sz * 0.4925), Vector3(xc + 0.03, 0.38, sz * 0.4925)], 0.0065, 6, M_ZINCT)
	_bbox(Vector3(xc, 0.43, sz * 0.4955), Vector3(0.026, 0.04, 0.0018), 0.0, {"*": M_DARK}, [kz])
	_tube([Vector3(xc - 0.028, 0.468, sz * 0.4955), Vector3(xc + 0.028, 0.468, sz * 0.4955)], 0.004, 6, M_GRIP)

## nós das dobradiças presos no corpo (dos dois lados de cada nó da tampa), com a aba descendo pela travessa
func _dobradicas_corpo() -> void:
	for sz in [-1.0, 1.0]:
		for c in HINGE:
			for s in [-1.0, 1.0]:
				var xa: float = c + s * 0.052
				var xb: float = c + s * 0.098
				var x0 := minf(xa, xb)
				var x1 := maxf(xa, xb)
				_tube([Vector3(x0, HY, sz * HZ), Vector3(x1, HY, sz * HZ)], KR, 10, M_ZINCT)
				# aba com degrau de 3 mm: embaixo na face da travessa, acima do chanfro dela entra para dentro do raio do nó
				# (assim a chapa da tampa aberta até -180 graus passa por fora)
				_bbox(Vector3((x0 + x1) * 0.5, 0.9055, sz * (ZF - 0.0005)), Vector3((x1 - x0) * 0.5, 0.0275, 0.003), 0.0012, {"*": M_ZINC})
				_bbox(Vector3((x0 + x1) * 0.5, 0.9475, sz * (HZ + 0.0155)), Vector3((x1 - x0) * 0.5, 0.0145, 0.003), 0.0012, {"*": M_ZINC})
				_parafuso(Vector3((x0 + x1) * 0.5, 0.898, sz * (ZF + 0.0025)), Vector3(0, 0, sz), 0.0055, 0.0025)

## manilhas de içamento (onde as fitas do paraquedas prendem): olhal soldado na cantoneira de cima, pino com cabeça e
## porca, e o arco; o ponto de engate (dentro do arco, em cima) fica em (±0,60, 1,02, ±0,45)
func _manilhas() -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x: float = sx * 0.60
			var z: float = sz * 0.45
			_bbox(Vector3(sx * 0.612, 0.99, z), Vector3(0.02, 0.012, 0.0058), 0.0, {"*": M_ZINC}, ["y-"])
			_tube([Vector3(x, 0.99, z - 0.034), Vector3(x, 0.99, z + 0.034)], 0.0058, 6, M_ZINCT)
			var P := [Vector3(x, 0.99, z - 0.022)]
			for i in 9:
				var a := PI - PI * i / 8.0
				P.append(Vector3(x, 1.004 + sin(a) * 0.022, z + cos(a) * 0.022))
			P.append(Vector3(x, 0.99, z + 0.022))
			_tube(P, 0.0065, 6, M_ZINCT)

## luz sinalizadora: chapa parafusada na travessa de cima da cabeceira +x, poste curto, corpo de plástico preto,
## lente (surface "luz") e grade de proteção com 3 hastes e tampa; tudo do lado de fora da tampa (x >= 0,595)
func _luz() -> void:
	var c := Vector3(LUZ.x, 0, LUZ.y)
	_bbox(c + Vector3(0, 0.9835, 0), Vector3(0.021, 0.0035, 0.026), 0.0015, {"*": M_PLATE})
	for dz in [-0.017, 0.017]:
		_parafuso(c + Vector3(0, 0.987, dz), Vector3.UP, 0.0045, 0.0022)
	_tube([c + Vector3(0, 0.987, 0), c + Vector3(0, 1.037, 0)], 0.009, 8, M_ZINCT, false)
	_lathe(c, [[0.0, 1.036, true], [0.024, 1.036, true], [0.024, 1.046, true], [0.0205, 1.0495, true],
		[0.0205, 1.053, true], [0.0, 1.053, true]], 12, M_BLACK)
	_lathe(c, [[0.0, 1.104, true], [0.0215, 1.104, true], [0.025, 1.1075, true], [0.025, 1.113, true],
		[0.017, 1.116, true], [0.006, 1.117, true], [0.006, 1.12, true], [0.0, 1.12, true]], 12, M_BLACK)
	for k in 3:
		var a := TAU * k / 3.0
		var p := c + Vector3(cos(a) * 0.0255, 0, sin(a) * 0.0255)
		_tube([p + Vector3(0, 1.047, 0), p + Vector3(0, 1.1095, 0)], 0.0022, 6, M_ZINCT)
	st = st_luz
	_lathe(c, [[0.0195, 1.053, true], [0.0195, 1.09, false], [0.0172, 1.0985, false], [0.0105, 1.1028, false],
		[0.0, 1.104, false]], 16, Rect2(-1.5, -1.5, PX + 3.0, PX + 3.0))
	st = st_corpo
	lente_c = c + Vector3(0, (1.053 + 1.104) * 0.5, 0)

## por dentro: fundo falso e paredes de espuma (do fundo falso até a aba da borda) e 3 maletas rígidas presas com cinta
func _interior() -> void:
	var yt := 0.86
	for sx in [-1.0, 1.0]:
		var x: float = sx * XI
		_poly([Vector3(x, YF, -ZI), Vector3(x, YF, ZI), Vector3(x, yt, ZI), Vector3(x, yt, -ZI)], Vector3(-sx, 0, 0),
			func(p: Vector3) -> Vector2: return _uv(R_FOAMW, (p.z + ZI) / (2.0 * ZI), (yt - p.y) / (yt - YF)))
	for sz in [-1.0, 1.0]:
		var z: float = sz * ZI
		_poly([Vector3(-XI, YF, z), Vector3(XI, YF, z), Vector3(XI, yt, z), Vector3(-XI, yt, z)], Vector3(0, 0, -sz),
			func(p: Vector3) -> Vector2: return _uv(R_FOAMW, (p.x + XI) / (2.0 * XI), (yt - p.y) / (yt - YF)))
	_poly([Vector3(-XI, YF, -ZI), Vector3(XI, YF, -ZI), Vector3(XI, YF, ZI), Vector3(-XI, YF, ZI)], Vector3.UP,
		func(p: Vector3) -> Vector2: return _uv(R_FOAMF, (p.x + XI) / (2.0 * XI), (p.z + ZI) / (2.0 * ZI)))
	# (os mesmos números estão em make_airdrop_tex.py, MALETAS, para a sombra de contato no fundo)
	for m in MALETAS:
		_maleta(Vector3(m[0], YF, m[1]), Vector3(m[2], m[3], m[4]), m[5], R_CASE_B if m[6] == 1 else R_CASE_A)

## maleta rígida genérica (base no chão em "base", meias-medidas h, girada rot graus em y): fechos na frente (+z),
## alça deitada em cima e duas cintas cinza-claro presas no fundo
func _maleta(base: Vector3, h: Vector3, rot: float, reg: Rect2) -> void:
	xf = Transform3D(Basis(Vector3.UP, deg_to_rad(rot)), base)
	var top := Rect2(reg.position, Vector2(reg.size.x, reg.size.y * 0.55))
	var side := Rect2(reg.position + Vector2(0, reg.size.y * 0.55), Vector2(reg.size.x, reg.size.y * 0.45))
	_bbox(Vector3(0, h.y, 0), h, 0.014, {"y+": top, "*": side, "ch": side}, ["y-"], 1.0)
	var hy := 2.0 * h.y
	for s in [-1.0, 1.0]:
		_bbox(Vector3(s * h.x * 0.78, hy * 0.72, h.z + 0.004), Vector3(0.018, 0.016, 0.006), 0.0, {"*": M_DARK}, ["z-"])
	# alça deitada (dobrada sobre o tampo): baixa, para a maleta caber embaixo da tampa fechada
	_tube([Vector3(-0.06, hy + 0.001, 0), Vector3(-0.052, hy + 0.0055, 0), Vector3(0.052, hy + 0.0055, 0),
		Vector3(0.06, hy + 0.001, 0)], 0.0055, 6, M_GRIP)
	for s in [-1.0, 1.0]:
		var xs: float = s * h.x * 0.5
		var w := 0.0175
		var e := 0.003
		var zf := h.z + e
		var yt := hy + e
		var pts := [Vector3(0, 0, -zf), Vector3(0, yt, -zf), Vector3(0, yt, zf), Vector3(0, 0, zf)]
		var ln := [0.0, yt, yt + 2.0 * zf, 2.0 * yt + 2.0 * zf]
		var tot: float = ln[3]
		var nrs := [Vector3(0, 0, -1), Vector3.UP, Vector3(0, 0, 1)]
		for i in 3:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var n: Vector3 = nrs[i]
			var ua: float = float(ln[i]) / tot
			var ub: float = float(ln[i + 1]) / tot
			_quad([a + Vector3(xs - w, 0, 0), a + Vector3(xs + w, 0, 0), b + Vector3(xs + w, 0, 0), b + Vector3(xs - w, 0, 0)],
				[n, n, n, n], [_uv(R_WEB, ua, 0.0), _uv(R_WEB, ua, 1.0), _uv(R_WEB, ub, 1.0), _uv(R_WEB, ub, 0.0)], n)
		for zz in [-1.0, 1.0]:
			_bbox(Vector3(xs, 0.004, zz * (h.z + 0.02)), Vector3(0.022, 0.004, 0.012), 0.0, {"*": M_PLATE}, ["y-"])
	xf = Transform3D.IDENTITY

# ================================================================ meia-tampa

## meia-tampa: chapa de 4 cm com borda pintada e miolo estampado (rebaixado 5 mm), forro de espuma por baixo, dois nós
## de dobradiça no eixo (com a aba parafusada por cima), o fecho de alavanca em x = +0,30 e o batente em x = -0,30
func _tampa() -> void:
	var b := 0.004
	var z0 := 0.02            # a chapa começa aqui (o nó da dobradiça ocupa o resto até o eixo)
	var z1 := 0.47
	_bbox(Vector3(0, 0, (z0 + z1) * 0.5), Vector3(LX, LT, (z1 - z0) * 0.5), b,
		{"x-": _tr(R_T4, 0.45, 560.0), "x+": _tr(R_T4, 0.45, 560.0), "z-": _tr(R_T4, 1.18), "z+": _tr(R_T4, 1.18, 200.0),
		"y-": R_LIDB, "ch": R_T5}, ["y+"])
	var y1 := LT
	var y0 := LT - 0.005
	var uvf := func(p: Vector3) -> Vector2: return _uv(R_LID, (0.59 - p.x) / 1.18, (0.47 - p.z) / 0.45)
	var o := [Vector2(-LX + b, z0 + b), Vector2(LX - b, z0 + b), Vector2(LX - b, z1 - b), Vector2(-LX + b, z1 - b)]
	var i1 := [Vector2(-0.54, 0.075), Vector2(0.54, 0.075), Vector2(0.54, 0.415), Vector2(-0.54, 0.415)]
	var i0 := [Vector2(-0.535, 0.08), Vector2(0.535, 0.08), Vector2(0.535, 0.41), Vector2(-0.535, 0.41)]
	var V := func(v: Vector2, y: float) -> Vector3: return Vector3(v.x, y, v.y)
	var cen := Vector2(0.0, (0.075 + 0.415) * 0.5)
	for k in 4:
		var k2 := (k + 1) % 4
		_poly([V.call(o[k], y1), V.call(o[k2], y1), V.call(i1[k2], y1), V.call(i1[k], y1)], Vector3.UP, uvf)
		var a: Vector2 = i1[k]
		var bb: Vector2 = i1[k2]
		var mid := (a + bb) * 0.5
		var dh := Vector2(0, signf(cen.y - mid.y)) if absf(a.y - bb.y) < 1e-6 else Vector2(signf(cen.x - mid.x), 0)
		var wn := Vector3(dh.x, 1.0, dh.y).normalized()
		_poly([V.call(i1[k], y1), V.call(i1[k2], y1), V.call(i0[k2], y0), V.call(i0[k], y0)], wn, uvf)
	_poly([V.call(i0[0], y0), V.call(i0[1], y0), V.call(i0[2], y0), V.call(i0[3], y0)], Vector3.UP, uvf)
	# dobradiças: nó no eixo (soldado na beirada da chapa) e aba parafusada em cima, começando na borda da chapa: nada
	# da tampa passa do raio do nó perto do eixo, e ela abre até -180 graus sem raspar na travessa
	for c in HINGE:
		_tube([Vector3(c - 0.05, 0, 0), Vector3(c + 0.05, 0, 0)], KR, 12, M_ZINCT)
		_bbox(Vector3(c, 0.0225, 0.048), Vector3(0.05, 0.003, 0.027), 0.0012, {"*": M_ZINC})
		for s in [-1.0, 1.0]:
			_parafuso(Vector3(c + s * 0.027, 0.0255, 0.047), Vector3.UP, 0.0055, 0.0025)
	# fecho de alavanca (x = +0,30) perto da borda livre: base, pino, alavanca e a lingueta que desce na emenda
	_bbox(Vector3(0.30, 0.0232, 0.435), Vector3(0.035, 0.0037, 0.017), 0.0015, {"*": M_DARK}, ["y-"])
	_tube([Vector3(0.262, 0.0265, 0.425), Vector3(0.338, 0.0265, 0.425)], 0.0035, 8, M_ZINCT)
	_bbox(Vector3(0.30, 0.0295, 0.4435), Vector3(0.028, 0.002, 0.0235), 0.0012, {"*": M_ZINC})
	_bbox(Vector3(0.30, 0.0257, 0.4635), Vector3(0.028, 0.0058, 0.003), 0.001, {"*": M_ZINC})
	# batente (x = -0,30): onde a lingueta da outra tampa (girada 180°) encosta
	_bbox(Vector3(-0.30, 0.0235, 0.455), Vector3(0.03, 0.004, 0.0135), 0.0015, {"*": M_PLATE})
	_bbox(Vector3(-0.30, 0.029, 0.4645), Vector3(0.03, 0.003, 0.0035), 0.001, {"*": M_PLATE})
