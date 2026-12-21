## Ferramenta (roda no computador, não vai no jogo): ADRENALINA, caneta autoinjetora feita do zero em código no
## desenho da foto de referência do dono do jogo. Da ponta para a tampa: ponta de plástico transparente (com o
## protetor laranja da agulha e o mecanismo escuro aparecendo dentro), anel preto com ressaltos, janela transparente
## (o cartucho do remédio aparece), rótulo (textura de tools/make_adrenalina_tex.py), anel cinza com ressaltos, colar
## e a tampa laranja (a trava de segurança) com ressaltos e a ponta arredondada.
## As medidas são as da foto (px), passadas para metros: raio do corpo 12,2 mm e 17 cm de comprimento.
## Grava (eixo da caneta no +Y, ponta da agulha em y = 0, a frente do rótulo virada para +Z):
##   adrenalina_corpo.res     corpo sem a tampa e sem o protetor da agulha
##   adrenalina_tampa.res     tampa laranja (no lugar dela no corpo)
##   adrenalina_protetor.res  protetor laranja da agulha (no lugar, dentro da ponta; depois do uso desce PROT_OUT)
##   adrenalina_usada.res     corpo + protetor esticado (a caneta usada jogada no chão)
##   adrenalina.res           a caneta inteira deitada (eixo no +X, rótulo para cima), centrada e 20% maior: o item
##                            do chão e da mochila
## uso:
##  1. python3 tools/make_adrenalina_tex.py
##  2. godot --headless --path . --import
##  3. godot --headless --path . -s res://tools/build_adrenalina.gd
extends SceneTree

const OUT := "res://assets/items/adrenalina"
const S := 0.0122 / 150.5         # metros por px da foto
const XT := 42.0                  # x da foto da ponta transparente (y = 0)
const SEG := 36                   # divisões na volta
const LABEL_V := 0.8125           # o rótulo ocupa v de 0 a 0,8125 da textura; embaixo, 8 quadradinhos de cor
const MARG := 0.014               # margem dentro de cada quadradinho
const PROT_OUT := 170.0           # quanto o protetor da agulha desce depois do uso (px)
const LIE_SCALE := 1.2            # o item do chão é um pouco maior (acha melhor)

# peças: cada uma tem os triângulos opacos (posição, normal, uv) e os transparentes (posição, normal)
var parts := {}
var cur: Dictionary

func _init() -> void:
	_build()
	var mo := _mat_opaco()
	var mc := _mat_vidro()
	var corpo := ["ponta", "anel_preto", "janela", "rotulo", "anel_cinza", "colar"]
	_save(OUT + "_corpo.res", [[corpo, Transform3D.IDENTITY]], mo, mc, true)
	_save(OUT + "_tampa.res", [[["tampa"], Transform3D.IDENTITY]], mo, mc, false)
	_save(OUT + "_protetor.res", [[["protetor"], Transform3D.IDENTITY]], mo, mc, false)
	var down := Transform3D(Basis.IDENTITY, Vector3(0, -PROT_OUT * S, 0))
	_save(OUT + "_usada.res", [[corpo, Transform3D.IDENTITY], [["protetor"], down]], mo, mc, true)
	# deitada: eixo +Y vira +X, a frente (+Z) vira para cima (+Y); centrada no meio do comprimento
	var lie := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)).scaled(Vector3.ONE * LIE_SCALE)
	var mid := (2135.0 - XT) * S * 0.5
	var tl := Transform3D(lie, Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, -mid, 0))
	_save(OUT + ".res", [[corpo + ["tampa", "protetor"], tl]], mo, mc, true)
	print("medidas (m): comprimento ", (2135.0 - XT) * S, ", sem tampa ", (1952.0 - XT) * S, ", encaixe da tampa ",
		(1934.0 - XT) * S, ", meio do rótulo ", (1218.0 - XT) * S, ", raio ", 150.0 * S, ", protetor desce ", PROT_OUT * S)
	quit()

# ---------------- peças ----------------
func _build() -> void:
	# ponta transparente: bico redondo (furo do protetor na frente), corpo facetado com dois frisos e a aba grossa
	_part("ponta")
	_lathe([Vector2(44, 33), Vector2(46, 42), Vector2(48, 48.5), Vector2(50, 53), Vector2(52, 58), Vector2(54, 62),
		Vector2(56, 65.5), Vector2(58, 68.5), Vector2(60, 71.5), Vector2(64, 77), Vector2(68, 81.5), Vector2(74, 87),
		Vector2(80, 93), Vector2(90, 100), Vector2(100, 106.5), Vector2(110, 111), Vector2(120, 115), Vector2(130, 118),
		Vector2(140, 120), Vector2(150, 122)], SEG, -1)
	_lathe([Vector2(150, 122), Vector2(170, 125), Vector2(200, 130), Vector2(240, 136.5), Vector2(274, 142),
		Vector2(276, 146), Vector2(284, 146), Vector2(286, 143.5), Vector2(320, 149), Vector2(325, 149.5),
		Vector2(327, 153), Vector2(334, 153), Vector2(336, 150.5), Vector2(360, 156.5), Vector2(380, 160)], 16, -1, true)
	_lathe([Vector2(380, 160), Vector2(386, 161.8), Vector2(395, 162), Vector2(405, 159.5), Vector2(420, 158),
		Vector2(445, 157.5), Vector2(452, 155.5), Vector2(455, 152)], SEG, -1)
	# dentro da ponta: mecanismo escuro (aparece pela aba) e o tubo claro da agulha
	_lathe([Vector2(378, 0), Vector2(378, 104), Vector2(381, 110), Vector2(458, 110)], 24, 6)
	_lathe([Vector2(162, 22), Vector2(378, 22)], 12, 1)
	# anel preto com o sulco e 8 ressaltos
	_part("anel_preto")
	_lathe([Vector2(455, 152), Vector2(457, 153), Vector2(556, 153.5), Vector2(559, 152), Vector2(561, 149.5),
		Vector2(566, 149.5), Vector2(568, 152)], SEG, 0)
	_pads(8, 480.0, 536.0, func(_a): return 153.3, 6.0, 24.0, -16.0, 0)
	# janela transparente (dois aros) com o cartucho do remédio dentro
	_part("janela")
	_lathe([Vector2(568, 152), Vector2(572, 153), Vector2(577, 157.5), Vector2(585, 158), Vector2(620, 158),
		Vector2(625, 156), Vector2(630, 152), Vector2(636, 150.5), Vector2(641, 150.5)], SEG, -1)
	_lathe([Vector2(560, 141), Vector2(644, 141)], 24, 4)
	# rótulo (a textura)
	_part("rotulo")
	_lathe([Vector2(640, 150.5), Vector2(1797, 150.5)], SEG + 12, "rotulo")
	# anel cinza de pegada com 8 ressaltos
	_part("anel_cinza")
	_lathe([Vector2(1797, 150.5), Vector2(1799, 153.5), Vector2(1803, 154.5), Vector2(1866, 156), Vector2(1868, 158)], SEG, 1)
	_pads(8, 1808.0, 1858.0, func(a): return lerpf(154.6, 155.9, (a - 1808.0) / 50.0), 6.0, 24.0, -22.0, 1)
	# colar e a ponta que fica sem a tampa (furo escuro no meio)
	_part("colar")
	_lathe([Vector2(1868, 158), Vector2(1872, 166), Vector2(1878, 172), Vector2(1885, 175.5), Vector2(1910, 175.5),
		Vector2(1916, 173), Vector2(1922, 166), Vector2(1928, 159), Vector2(1932, 158.5), Vector2(1932, 121),
		Vector2(1934, 120), Vector2(1950, 120), Vector2(1952, 116), Vector2(1952, 40)], SEG, 2)
	_lathe([Vector2(1952, 40), Vector2(1947, 37), Vector2(1947, 0)], 16, 6)
	# tampa laranja: faixa grossa junto do colar, sulco, corpo com 10 ressaltos e a ponta arredondada; por dentro, oca
	_part("tampa")
	_lathe([Vector2(1934, 125), Vector2(1934, 150), Vector2(1935, 159), Vector2(1937, 160.5), Vector2(1953, 161),
		Vector2(1955, 158), Vector2(1959, 156), Vector2(1962, 158.5), Vector2(1965, 159.5), Vector2(1985, 158),
		Vector2(2000, 157), Vector2(2020, 155.5), Vector2(2040, 154), Vector2(2050, 150.5), Vector2(2060, 149),
		Vector2(2070, 147.5), Vector2(2075, 145.5), Vector2(2080, 142.5), Vector2(2085, 138.5), Vector2(2090, 133.5),
		Vector2(2095, 127), Vector2(2100, 119.5), Vector2(2105, 114), Vector2(2110, 107.5), Vector2(2115, 101.5),
		Vector2(2120, 93), Vector2(2125, 80.5), Vector2(2128, 68), Vector2(2130, 57), Vector2(2132, 40),
		Vector2(2134, 20), Vector2(2135, 0)], SEG, 3)
	_lathe([Vector2(1960, 0), Vector2(1960, 124), Vector2(1934, 125)], SEG, 3, false, true)
	_pads(10, 1985.0, 2066.0, func(a): return _interp(a, [Vector2(1985, 158), Vector2(2000, 157), Vector2(2020, 155.5),
		Vector2(2040, 154), Vector2(2050, 150.5), Vector2(2060, 149), Vector2(2070, 147.5)]), 5.0, 19.0, 0.0, 3)
	# protetor laranja da agulha (dentro da ponta) com a haste cinza
	_part("protetor")
	_lathe([Vector2(101, 0), Vector2(101, 20), Vector2(102, 27), Vector2(104, 30), Vector2(160, 30), Vector2(160, 18)], 20, 5)
	_lathe([Vector2(160, 18), Vector2(300, 18), Vector2(300, 0)], 12, 1)

func _part(n: String) -> void:
	cur = {"op_p": PackedVector3Array(), "op_n": PackedVector3Array(), "op_uv": PackedVector2Array(),
		"cl_p": PackedVector3Array(), "cl_n": PackedVector3Array()}
	parts[n] = cur

## raio no x da foto a por uma lista de pontos do perfil
func _interp(a: float, prof: Array) -> float:
	if a <= prof[0].x:
		return prof[0].y
	for i in prof.size() - 1:
		if a <= prof[i + 1].x:
			return lerpf(prof[i].y, prof[i + 1].y, (a - prof[i].x) / maxf(0.001, prof[i + 1].x - prof[i].x))
	return prof[prof.size() - 1].y

## ponto da volta: x da foto -> altura no eixo (y), raio em px, ângulo t (0 = frente +Z, + = para +X)
func _pt(a: float, r: float, t: float) -> Vector3:
	return Vector3(r * S * sin(t), (a - XT) * S, r * S * cos(t))

func _uv(k, a: float, t: float, a0: float, a1: float) -> Vector2:
	if typeof(k) == TYPE_STRING:
		return Vector2(clampf((a - 640.0) / (1797.0 - 640.0), 0.0, 1.0), LABEL_V * 0.5 + t / TAU * LABEL_V)
	if int(k) < 0:
		return Vector2.ZERO
	var u0 := float(k) / 8.0 + MARG
	var u1 := float(k + 1) / 8.0 - MARG
	var v0 := LABEL_V + MARG
	var v1 := 1.0 - MARG
	# quadradinho de cor lisa: qualquer ponto dentro serve (os ressaltos passam de 180 graus; sem o clamp iam no rótulo)
	return Vector2(lerpf(u0, u1, clampf((a - a0) / maxf(0.001, a1 - a0), 0.0, 1.0)), lerpf(v0, v1, clampf((t + PI) / TAU, 0.0, 1.0)))

## triângulo com a frente para "out" (o Godot desenha a face da frente no sentido horário)
func _tri(p: Array, n: Array, uv: Array, clear: bool, out: Vector3) -> void:
	var o := [0, 1, 2]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(out) > 0.0:
		o = [0, 2, 1]
	for k in o:
		if clear:
			cur.cl_p.append(p[k])
			cur.cl_n.append(n[k])
		else:
			cur.op_p.append(p[k])
			cur.op_n.append(n[k])
			cur.op_uv.append(uv[k])

## superfície de revolução: perfil [Vector2(x da foto, raio px)]; uvk = "rotulo", quadradinho (0-7) ou -1
## (transparente); flat = facetada (normal de cada face); inside = a frente para dentro (o oco da tampa).
## Cantos com mais de 45 graus ficam vivos (normais separadas)
func _lathe(prof: Array, seg: int, uvk, flat := false, inside := false) -> void:
	var clear: bool = typeof(uvk) != TYPE_STRING and int(uvk) < 0
	var a0: float = prof[0].x
	var a1: float = prof[0].x
	for q in prof:
		a0 = minf(a0, q.x)
		a1 = maxf(a1, q.x)
	# normal (no plano eixo/raio) de cada trecho do perfil
	var sn: Array = []
	for i in prof.size() - 1:
		var d: Vector2 = prof[i + 1] - prof[i]
		var nn := Vector2(-d.y, d.x)
		if inside:
			nn = -nn
		sn.append(nn.normalized() if nn.length() > 0.0001 else Vector2.ZERO)
	for i in prof.size() - 1:
		if sn[i] == Vector2.ZERO:
			continue
		var n_a: Vector2 = sn[i]
		var n_b: Vector2 = sn[i]
		if i > 0 and sn[i - 1] != Vector2.ZERO and (sn[i - 1] as Vector2).dot(sn[i]) > 0.707:
			n_a = ((sn[i - 1] as Vector2) + sn[i]).normalized()
		if i < sn.size() - 1 and sn[i + 1] != Vector2.ZERO and (sn[i + 1] as Vector2).dot(sn[i]) > 0.707:
			n_b = ((sn[i + 1] as Vector2) + sn[i]).normalized()
		var pa: Vector2 = prof[i]
		var pb: Vector2 = prof[i + 1]
		for j in seg:
			var t0 := -PI + TAU * float(j) / seg
			var t1 := -PI + TAU * float(j + 1) / seg
			var P := [_pt(pa.x, pa.y, t0), _pt(pb.x, pb.y, t0), _pt(pb.x, pb.y, t1), _pt(pa.x, pa.y, t1)]
			var Nn := [_rn(n_a, t0), _rn(n_b, t0), _rn(n_b, t1), _rn(n_a, t1)]
			var tm := (t0 + t1) * 0.5
			if flat:
				var fn := _rn(sn[i], tm)
				Nn = [fn, fn, fn, fn]
			var UV := [_uv(uvk, pa.x, t0, a0, a1), _uv(uvk, pb.x, t0, a0, a1), _uv(uvk, pb.x, t1, a0, a1), _uv(uvk, pa.x, t1, a0, a1)]
			var out := _rn(sn[i], tm)
			if (P[0] as Vector3).distance_to(P[3]) > 1e-7:
				_tri([P[0], P[1], P[2]], [Nn[0], Nn[1], Nn[2]], [UV[0], UV[1], UV[2]], clear, out)
			if (P[1] as Vector3).distance_to(P[2]) > 1e-7:
				_tri([P[0], P[2], P[3]], [Nn[0], Nn[2], Nn[3]], [UV[0], UV[2], UV[3]], clear, out)

## normal do perfil (eixo, raio) girada para o ângulo t
func _rn(n2: Vector2, t: float) -> Vector3:
	return Vector3(n2.y * sin(t), n2.x, n2.y * cos(t)).normalized()

## ressaltos retangulares em volta: n peças entre a0 e a1 (x da foto), base no raio rb(a), altura h (px),
## largura w e começo ph (graus)
func _pads(n: int, a0: float, a1: float, rb: Callable, h: float, w: float, ph: float, uvk: int) -> void:
	for k in n:
		var c := deg_to_rad(ph + 360.0 * k / n)
		var t0 := c - deg_to_rad(w) * 0.5
		var t1 := c + deg_to_rad(w) * 0.5
		var r0: float = rb.call(a0)
		var r1: float = rb.call(a1)
		var st := 4
		# em cima (curvo)
		for j in st:
			var ta := lerpf(t0, t1, float(j) / st)
			var tb := lerpf(t0, t1, float(j + 1) / st)
			var P := [_pt(a0, r0 + h, ta), _pt(a1, r1 + h, ta), _pt(a1, r1 + h, tb), _pt(a0, r0 + h, tb)]
			var sl := Vector2(-(r1 - r0), a1 - a0).normalized()
			var Nn := [_rn(sl, ta), _rn(sl, ta), _rn(sl, tb), _rn(sl, tb)]
			var UV := [_uv(uvk, a0, ta, a0, a1), _uv(uvk, a1, ta, a0, a1), _uv(uvk, a1, tb, a0, a1), _uv(uvk, a0, tb, a0, a1)]
			var out := _rn(sl, (ta + tb) * 0.5)
			_tri([P[0], P[1], P[2]], [Nn[0], Nn[1], Nn[2]], [UV[0], UV[1], UV[2]], false, out)
			_tri([P[0], P[2], P[3]], [Nn[0], Nn[2], Nn[3]], [UV[0], UV[2], UV[3]], false, out)
			# pontas (lado da ponta e lado da tampa)
			for e in 2:
				var aa := a0 if e == 0 else a1
				var rr := r0 if e == 0 else r1
				var Q := [_pt(aa, rr, ta), _pt(aa, rr + h, ta), _pt(aa, rr + h, tb), _pt(aa, rr, tb)]
				var en := Vector3(0, -1 if e == 0 else 1, 0)
				var UVe := [_uv(uvk, aa, ta, a0, a1), _uv(uvk, aa, ta, a0, a1), _uv(uvk, aa, tb, a0, a1), _uv(uvk, aa, tb, a0, a1)]
				_tri([Q[0], Q[1], Q[2]], [en, en, en], [UVe[0], UVe[1], UVe[2]], false, en)
				_tri([Q[0], Q[2], Q[3]], [en, en, en], [UVe[0], UVe[2], UVe[3]], false, en)
		# lados
		for e in 2:
			var tt := t0 if e == 0 else t1
			var Q := [_pt(a0, r0, tt), _pt(a1, r1, tt), _pt(a1, r1 + h, tt), _pt(a0, r0 + h, tt)]
			var sgn := -1.0 if e == 0 else 1.0
			var sn := Vector3(cos(tt), 0, -sin(tt)) * sgn
			var UVs := [_uv(uvk, a0, tt, a0, a1), _uv(uvk, a1, tt, a0, a1), _uv(uvk, a1, tt, a0, a1), _uv(uvk, a0, tt, a0, a1)]
			_tri([Q[0], Q[1], Q[2]], [sn, sn, sn], [UVs[0], UVs[1], UVs[2]], false, sn)
			_tri([Q[0], Q[2], Q[3]], [sn, sn, sn], [UVs[0], UVs[2], UVs[3]], false, sn)

# ---------------- materiais e gravação ----------------
func _mat_opaco() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = "adrenalina"
	m.albedo_texture = load(OUT + "_cor.png")
	m.metallic = 0.0
	m.roughness = 1.0
	m.roughness_texture = load(OUT + "_orm.png")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	return m

func _mat_vidro() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = "adrenalina_plastico"
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.88, 0.94, 1.0, 0.2)
	m.roughness = 0.07
	m.metallic = 0.0
	m.metallic_specular = 0.8
	return m

## junta as peças (cada uma com a sua posição) numa malha: parte opaca e parte transparente
func _save(path: String, groups: Array, mo: Material, mc: Material, lods: bool) -> void:
	var sto := SurfaceTool.new()
	var stc := SurfaceTool.new()
	sto.begin(Mesh.PRIMITIVE_TRIANGLES)
	stc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nop := 0
	var ncl := 0
	for g in groups:
		var tr: Transform3D = g[1]
		var nb := tr.basis.inverse().transposed()
		for pn in g[0]:
			var P: Dictionary = parts[pn]
			for i in P.op_p.size():
				sto.set_normal((nb * P.op_n[i]).normalized())
				sto.set_uv(P.op_uv[i])
				sto.add_vertex(tr * P.op_p[i])
				nop += 1
			for i in P.cl_p.size():
				stc.set_normal((nb * P.cl_n[i]).normalized())
				stc.set_uv(Vector2.ZERO)
				stc.add_vertex(tr * P.cl_p[i])
				ncl += 1
	var im := ImporterMesh.new()
	sto.index()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, sto.commit_to_arrays(), [], {}, mo, "adrenalina")
	if ncl > 0:
		stc.index()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, stc.commit_to_arrays(), [], {}, mc, "plastico")
	if lods:
		im.generate_lods(25.0, 60.0, [])
	var am := im.get_mesh()
	var tris := 0
	for s in am.get_surface_count():
		tris += (am.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	print(path, " ", ResourceSaver.save(am, path, ResourceSaver.FLAG_COMPRESS), " — ", tris, " triângulos, caixa ", am.get_aabb())
