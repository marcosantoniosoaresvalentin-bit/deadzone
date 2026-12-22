## Ferramenta (roda no computador, não vai no jogo): biblioteca para modelar os chaveiros em código.
## Usada por tools/build_chaveiros.gd e pelas partes tools/chav_*.gd (cada parte tem funções m_<id>(L)).
##
## Espaço do pingente (metros):
##  - origem no centro do olhal de cima (o furinho por onde a argola da corrente passa);
##  - o pingente fica pendurado para -Y (tudo embaixo da origem);
##  - a frente fica para +Z (é a face que aparece, virada para fora da mochila); +X = direita de quem olha a frente.
## Tamanho: até 6,5 cm do olhal até embaixo, até 5 cm de largura e até 3 cm de espessura (os 3D redondos até 3,5 cm).
##
## Cada acabamento vira uma superfície da malha e usa um material compartilhado (assets/chaveiros/mat_<nome>.tres);
## a cor é do vértice (passe a cor em cada peça). Efeitos animados dos chaveiros top: L.fx(nome, shader, parametros)
## cria um material de shader (assets/chaveiros/<shader>.gdshader) e "acab" = esse nome nas peças.
## Todas as peças têm normais certas (curvas lisas, quinas vivas onde a forma quebra).
extends RefCounted

const DIR := "res://assets/chaveiros/"
## acabamentos comuns: [aspereza, metal]
const ACAB := {
	"fosco": [0.8, 0.0],          # plástico fosco, borracha, tecido, madeira
	"plastico": [0.42, 0.0],      # plástico liso, vinil
	"esmalte": [0.16, 0.0],       # esmalte/verniz brilhante
	"metal": [0.24, 1.0],         # metal polido (a cor é o tom do metal)
	"metal_fosco": [0.55, 0.85],  # metal escovado/gasto
}
## acabamentos especiais
## "vidro": transparente (alfa da cor), "brilho": acende sem sombra (cor cheia), "brilho_add": brilho somado (aura)

static var _mats := {}

var sts := {}                 # acabamento -> SurfaceTool
var ordem: Array = []
var xf := Transform3D.IDENTITY
var _pilha: Array = []
var uv2 := Vector2.ZERO       # etiqueta da peça: os shaders dos efeitos leem UV2 para saber de que peça é o vértice
var tris := 0

# ---------------------------------------------------------------- materiais

static func material(nome: String) -> Material:
	if _mats.has(nome):
		return _mats[nome]
	var path := DIR + "mat_%s.tres" % nome
	var s := StandardMaterial3D.new()
	s.vertex_color_use_as_albedo = true
	s.vertex_color_is_srgb = true
	s.resource_name = nome
	if ACAB.has(nome):
		s.roughness = float(ACAB[nome][0])
		s.metallic = float(ACAB[nome][1])
		s.metallic_specular = 0.6
	elif nome == "vidro":
		s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		s.roughness = 0.05
		s.metallic = 0.15
		s.metallic_specular = 0.9
		s.rim_enabled = true
		s.rim = 0.6
		s.rim_tint = 0.3
	elif nome == "brilho":
		s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	elif nome == "brilho_add":
		s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		s.cull_mode = BaseMaterial3D.CULL_DISABLED
		s.no_depth_test = false
	else:
		push_error("chav_lib: acabamento desconhecido " + nome)
	ResourceSaver.save(s, path, ResourceSaver.FLAG_CHANGE_PATH)
	_mats[nome] = s
	return s

## material de efeito animado (chaveiros top): shader = arquivo em assets/chaveiros (ex.: "cristal.gdshader");
## o material fica em assets/chaveiros/mat_<nome>.tres e é usado pelas peças com acab = nome
static func fx(nome: String, shader: String, params := {}) -> Material:
	var path := DIR + "mat_%s.tres" % nome
	var m := ShaderMaterial.new()
	m.shader = load(DIR + shader)
	m.resource_name = nome
	for k in params:
		m.set_shader_parameter(k, params[k])
	ResourceSaver.save(m, path, ResourceSaver.FLAG_CHANGE_PATH)
	_mats[nome] = m
	return m

func _st(acab: String) -> SurfaceTool:
	if not sts.has(acab):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(material(acab))
		sts[acab] = st
		ordem.append(acab)
	return sts[acab]

# ---------------------------------------------------------------- transformação

## tudo o que vier depois é colocado por t (em cima da transformação atual) até o pop()
func push(t: Transform3D) -> void:
	_pilha.append(xf)
	xf = xf * t

func pop() -> void:
	xf = _pilha.pop_back()

## atalhos de transformação
static func em(pos: Vector3, rot_graus := Vector3.ZERO, esc := Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(rot_graus * (PI / 180.0)) * Basis.from_scale(esc)
	return Transform3D(b, pos)

# ---------------------------------------------------------------- triângulos

## triângulo com normais por vértice; a ordem é corrigida sozinha pela normal (frente horária, como o Godot quer)
func tri(acab: String, cor: Variant, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
	var A := xf * a
	var B := xf * b
	var C := xf * c
	var nm := xf.basis.inverse().transposed()
	var NA := (nm * na).normalized()
	var NB := (nm * nb).normalized()
	var NC := (nm * nc).normalized()
	var cr := (B - A).cross(C - A)
	if cr.length_squared() < 1e-18:
		return
	var ca: Color = _cor(cor, a)
	var cb: Color = _cor(cor, b)
	var cc: Color = _cor(cor, c)
	if cr.dot(NA + NB + NC) > 0.0:
		var t := B; B = C; C = t
		var tn := NB; NB = NC; NC = tn
		var tc := cb; cb = cc; cc = tc
		var tu := ub; ub = uc; uc = tu
	var st := _st(acab)
	_v(st, A, NA, ca, ua)
	_v(st, B, NB, cb, ub)
	_v(st, C, NC, cc, uc)
	tris += 1

func _v(st: SurfaceTool, p: Vector3, n: Vector3, c: Color, uv: Vector2) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.set_uv(uv)
	st.set_uv2(uv2)
	st.add_vertex(p)

## cor fixa ou função da posição (Callable(p: Vector3) -> Color, no espaço da peça antes da transformação)
static func _cor(cor: Variant, p: Vector3) -> Color:
	if cor is Callable:
		return (cor as Callable).call(p)
	return cor

func quad(acab: String, cor: Variant, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void:
	tri(acab, cor, a, b, c, na, nb, nc)
	tri(acab, cor, a, c, d, na, nc, nd)

# ---------------------------------------------------------------- superfície genérica

## superfície por parâmetros: f(u, v) -> ponto, u e v de 0 a 1 (nu x nv quadradinhos). Normais pela média das faces
## vizinhas (lisa); fecha_u = a volta em u fecha (u = 1 é o mesmo que u = 0). Polos (linha toda no mesmo ponto) ficam
## com a normal média da linha. cor: Color ou Callable(p) -> Color.
func superficie(acab: String, cor: Variant, f: Callable, nu: int, nv: int, fecha_u := true, fecha_v := false) -> void:
	var P := []
	for j in nv + 1:
		var row := []
		for i in nu + 1:
			row.append(f.call(float(i) / nu, float(j) / nv))
		P.append(row)
	# normais: soma das normais das faces vizinhas (com área)
	var N := []
	for j in nv + 1:
		var row := []
		row.resize(nu + 1)
		row.fill(Vector3.ZERO)
		N.append(row)
	var cen := Vector3.ZERO
	for j in nv + 1:
		for i in nu + 1:
			cen += P[j][i]
	cen /= float((nv + 1) * (nu + 1))
	var fora := 0.0
	for j in nv:
		for i in nu:
			var a: Vector3 = P[j][i]
			var b: Vector3 = P[j][i + 1]
			var c: Vector3 = P[j + 1][i + 1]
			var d: Vector3 = P[j + 1][i]
			var n1 := (b - a).cross(c - a)
			var n2 := (c - a).cross(d - a)
			var fn := n1 + n2
			fora += fn.dot((a + b + c + d) * 0.25 - cen)
			N[j][i] += fn
			N[j][i + 1] += fn
			N[j + 1][i + 1] += fn
			N[j + 1][i] += fn
	if fecha_u:
		for j in nv + 1:
			var s: Vector3 = N[j][0] + N[j][nu]
			N[j][0] = s
			N[j][nu] = s
	if fecha_v:
		for i in nu + 1:
			var s: Vector3 = N[0][i] + N[nv][i]
			N[0][i] = s
			N[nv][i] = s
	# normais para fora (a ordem de u e v pode ter dado a superfície "do avesso")
	if fora < 0.0:
		for j in nv + 1:
			for i in nu + 1:
				N[j][i] = -(N[j][i] as Vector3)
	for j in [0, nv]:
		var p0: Vector3 = P[j][0]
		var polo := true
		for i in nu + 1:
			if (P[j][i] as Vector3).distance_to(p0) > 1e-7:
				polo = false
				break
		if polo:
			var s := Vector3.ZERO
			for i in nu + 1:
				s += N[j][i]
			for i in nu + 1:
				N[j][i] = s
	# a ordem dos vértices não importa: tri() vira o triângulo pela normal
	for j in nv:
		for i in nu:
			var a: Vector3 = P[j][i]
			var b: Vector3 = P[j][i + 1]
			var c: Vector3 = P[j + 1][i + 1]
			var d: Vector3 = P[j + 1][i]
			var na: Vector3 = (N[j][i] as Vector3).normalized()
			var nb: Vector3 = (N[j][i + 1] as Vector3).normalized()
			var nc: Vector3 = (N[j + 1][i + 1] as Vector3).normalized()
			var nd: Vector3 = (N[j + 1][i] as Vector3).normalized()
			var ua := Vector2(float(i) / nu, float(j) / nv)
			var ub := Vector2(float(i + 1) / nu, float(j) / nv)
			var uc := Vector2(float(i + 1) / nu, float(j + 1) / nv)
			var ud := Vector2(float(i) / nu, float(j + 1) / nv)
			var sg := -1.0 if fora < 0.0 else 1.0
			if na == Vector3.ZERO or nb == Vector3.ZERO or nc == Vector3.ZERO:
				na = (b - a).cross(c - a).normalized() * sg; nb = na; nc = na
			tri(acab, cor, a, b, c, na, nb, nc, ua, ub, uc)
			if nd == Vector3.ZERO:
				nd = (c - a).cross(d - a).normalized() * sg
			tri(acab, cor, a, c, d, na, nc, nd, ua, uc, ud)

# ---------------------------------------------------------------- primitivas

## esfera/elipsoide: centro c, raios r (x, y, z)
func esfera(acab: String, cor: Variant, c: Vector3, r: Vector3, seg := 20, an := 12) -> void:
	superficie(acab, cor, func(u: float, v: float) -> Vector3:
		var th := u * TAU
		var ph := -PI * 0.5 + v * PI
		return c + Vector3(cos(ph) * cos(th) * r.x, sin(ph) * r.y, cos(ph) * sin(th) * r.z), seg, an)

static func sp(w: float, e: float) -> float:
	return signf(w) * pow(absf(w), e)

## bloco arredondado (superelipsoide): centro c, meias-medidas h, e = arredondamento (1 = esfera, 0.2 = quase caixa)
func bloco(acab: String, cor: Variant, c: Vector3, h: Vector3, e := 0.3, seg := 24, an := 14) -> void:
	superficie(acab, cor, func(u: float, v: float) -> Vector3:
		var th := u * TAU
		var ph := -PI * 0.5 + v * PI
		return c + Vector3(sp(cos(ph), e) * sp(cos(th), e) * h.x, sp(sin(ph), e) * h.y, sp(cos(ph), e) * sp(sin(th), e) * h.z), seg, an)

## toro (argola): centro c, eixo (normal do plano do anel), raio da volta R, raio do arame r; arco em graus (360 = fechado)
func toro(acab: String, cor: Variant, c: Vector3, eixo: Vector3, R: float, r: float, seg := 28, seg2 := 10, arco := 360.0, a0 := 0.0) -> void:
	var z := eixo.normalized()
	var x := (Vector3.UP if absf(z.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).cross(z).normalized()
	var y := z.cross(x)
	var fecha := arco >= 359.99
	superficie(acab, cor, func(u: float, v: float) -> Vector3:
		var a := deg_to_rad(a0 + v * arco)
		var b := u * TAU
		var d := x * cos(a) + y * sin(a)
		return c + d * (R + r * cos(b)) + z * (r * sin(b)), seg2, seg, true, fecha)
	if not fecha:
		# pontas do arco fechadas com bolinhas
		for a in [a0, a0 + arco]:
			var d := x * cos(deg_to_rad(a)) + y * sin(deg_to_rad(a))
			esfera(acab, cor, c + d * R, Vector3.ONE * r, seg2, maxi(seg2 / 2, 4))

## torno: revolve o perfil (x = raio, y = altura) em volta do eixo Y local, no centro c. Pontos repetidos no perfil
## = quina viva ali. Perfil de baixo para cima; começar/terminar com raio 0 fecha a peça.
func torno(acab: String, cor: Variant, c: Vector3, perfil: Array, seg := 24) -> void:
	# normais 2D do perfil: média dos dois segmentos (lisa), a não ser em ponto repetido (quina)
	var n := perfil.size()
	var segs := []          # [p0, p1, n0, n1]
	var k := 0
	while k < n - 1:
		var p0: Vector2 = perfil[k]
		var p1: Vector2 = perfil[k + 1]
		if p0.distance_to(p1) < 1e-7:
			k += 1
			continue
		segs.append([p0, p1, k, k + 1])
		k += 1
	# perfil dado de cima para baixo: as normais viram (área do perfil fechado pelo eixo)
	var area := 0.0
	for i in n:
		var p0: Vector2 = perfil[i]
		var p1: Vector2 = perfil[(i + 1) % n]
		area += p0.x * p1.y - p1.x * p0.y
	var sgn := 1.0 if area >= 0.0 else -1.0
	var sn := []
	for s in segs:
		var d: Vector2 = (s[1] as Vector2) - (s[0] as Vector2)
		sn.append(Vector2(d.y, -d.x).normalized() * sgn)    # para fora
	for i in segs.size():
		var s: Array = segs[i]
		var n0: Vector2 = sn[i]
		var n1: Vector2 = sn[i]
		if i > 0 and int(segs[i - 1][3]) == int(s[2]) and (sn[i - 1] as Vector2).dot(sn[i]) > 0.6:
			n0 = ((sn[i - 1] as Vector2) + (sn[i] as Vector2)).normalized()
		if i < segs.size() - 1 and int(segs[i + 1][2]) == int(s[3]) and (sn[i + 1] as Vector2).dot(sn[i]) > 0.6:
			n1 = ((sn[i + 1] as Vector2) + (sn[i] as Vector2)).normalized()
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		for j in seg:
			var t0 := TAU * j / seg
			var t1 := TAU * (j + 1) / seg
			var d0 := Vector3(cos(t0), 0, sin(t0))
			var d1 := Vector3(cos(t1), 0, sin(t1))
			var A := c + d0 * a.x + Vector3(0, a.y, 0)
			var B := c + d1 * a.x + Vector3(0, a.y, 0)
			var C := c + d1 * b.x + Vector3(0, b.y, 0)
			var D := c + d0 * b.x + Vector3(0, b.y, 0)
			var nA := (d0 * n0.x + Vector3(0, n0.y, 0)).normalized()
			var nB := (d1 * n0.x + Vector3(0, n0.y, 0)).normalized()
			var nC := (d1 * n1.x + Vector3(0, n1.y, 0)).normalized()
			var nD := (d0 * n1.x + Vector3(0, n1.y, 0)).normalized()
			var ua := Vector2(float(j) / seg, a.y)
			var ub := Vector2(float(j + 1) / seg, a.y)
			var uc := Vector2(float(j + 1) / seg, b.y)
			var ud := Vector2(float(j) / seg, b.y)
			tri(acab, cor, A, B, C, nA, nB, nC, ua, ub, uc)
			tri(acab, cor, A, C, D, nA, nC, nD, ua, uc, ud)

## cilindro de a até b, raio r, com tampas retas (quinas vivas); chanfro = borda arredondada (m)
func cilindro(acab: String, cor: Variant, a: Vector3, b: Vector3, r: float, seg := 20, tampas := true, chanfro := 0.0) -> void:
	var L := a.distance_to(b)
	var ch := minf(chanfro, minf(r * 0.45, L * 0.45))
	var pf := []
	if tampas and ch > 0.0:
		pf = [Vector2(0, 0), Vector2(r - ch, 0), Vector2(r - ch * 0.29, ch * 0.29), Vector2(r, ch), Vector2(r, L - ch),
			Vector2(r - ch * 0.29, L - ch * 0.29), Vector2(r - ch, L), Vector2(0, L)]
	elif tampas:
		pf = [Vector2(0, 0), Vector2(r, 0), Vector2(r, L), Vector2(0, L)]
	else:
		pf = [Vector2(r, 0), Vector2(r, L)]
	push(_alinha(a, b))
	torno(acab, cor, Vector3.ZERO, pf, seg)
	pop()

## cone/tronco de cone de a (raio ra) até b (raio rb)
func cone(acab: String, cor: Variant, a: Vector3, b: Vector3, ra: float, rb: float, seg := 20, tampas := true) -> void:
	var L := a.distance_to(b)
	var pf := []
	if tampas and ra > 0.0:
		pf.append(Vector2(0, 0))
	pf.append(Vector2(ra, 0))
	pf.append(Vector2(rb, L))
	if tampas and rb > 0.0:
		pf.append(Vector2(0, L))
	push(_alinha(a, b))
	torno(acab, cor, Vector3.ZERO, pf, seg)
	pop()

## transformação que leva o eixo Y local (0 a L) para o segmento a -> b
static func _alinha(a: Vector3, b: Vector3) -> Transform3D:
	var y := (b - a).normalized()
	var x := (Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).cross(y).normalized()
	var z := x.cross(y)
	return Transform3D(Basis(x, y, z), a)

## caixa de quinas vivas: centro c, meias-medidas h, base b (rotação)
func caixa(acab: String, cor: Variant, c: Vector3, h: Vector3, b := Basis()) -> void:
	var F := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD], [Vector3.UP, Vector3.BACK, Vector3.RIGHT],
		[Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT], [Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for f in F:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var o := n * (h * n).abs().length()
		var hu := (h * u).abs().length()
		var hv := (h * v).abs().length()
		var p := [o - u * hu - v * hv, o + u * hu - v * hv, o + u * hu + v * hv, o - u * hu + v * hv]
		var nn := b * n
		quad(acab, cor, c + b * p[0], c + b * p[1], c + b * p[2], c + b * p[3], nn, nn, nn, nn)

## tubo (arame, cordão, alça): passa um círculo de raio r pelos pontos (suavizados); r pode ser Callable(t 0..1)->raio
func tubo(acab: String, cor: Variant, pts: Array, r: Variant, seg := 10, suave := 4, tampas := true) -> void:
	var path := _spline(pts, suave)
	if path.size() < 2:
		return
	var n := path.size()
	var T := []
	for i in n:
		T.append(((path[mini(i + 1, n - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized())
	# moldura que acompanha o caminho sem torcer (transporte paralelo)
	var t0: Vector3 = T[0]
	var u0 := (Vector3.UP if absf(t0.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).cross(t0).normalized()
	var U := [u0]
	for i in range(1, n):
		var a: Vector3 = T[i - 1]
		var b: Vector3 = T[i]
		var u: Vector3 = U[i - 1]
		var ax := a.cross(b)
		if ax.length() > 1e-6:
			u = u.rotated(ax.normalized(), a.angle_to(b))
		u = (u - b * u.dot(b)).normalized()
		U.append(u)
	var R := []
	for i in n:
		var t := float(i) / (n - 1)
		R.append(float((r as Callable).call(t)) if r is Callable else float(r))
	superficie(acab, cor, func(uu: float, vv: float) -> Vector3:
		var i := clampi(int(round(vv * (n - 1))), 0, n - 1)
		var a := uu * TAU
		var tt: Vector3 = T[i]
		var w: Vector3 = U[i]
		var bn := tt.cross(w)
		return (path[i] as Vector3) + (w * cos(a) + bn * sin(a)) * float(R[i]), seg, n - 1)
	if tampas:
		for e in [0, n - 1]:
			var c: Vector3 = path[e]
			var nn: Vector3 = -(T[0] as Vector3) if e == 0 else T[n - 1]
			var w: Vector3 = U[e]
			var bn := (T[e] as Vector3).cross(w)
			for j in seg:
				var a0 := TAU * j / seg
				var a1 := TAU * (j + 1) / seg
				tri(acab, cor, c, c + (w * cos(a0) + bn * sin(a0)) * float(R[e]), c + (w * cos(a1) + bn * sin(a1)) * float(R[e]), nn, nn, nn)

static func _spline(pts: Array, sub: int) -> Array:
	if pts.size() < 3 or sub <= 1:
		return pts
	var out := []
	for i in pts.size() - 1:
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for s in sub:
			var t := float(s) / sub
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	out.append(pts[-1])
	return out

# ---------------------------------------------------------------- formas chapadas (perfil 2D no plano XY)

## sentido anti-horário (visto da frente)
static func ccw(pol: PackedVector2Array) -> PackedVector2Array:
	var a := 0.0
	for i in pol.size():
		var p := pol[i]
		var q := pol[(i + 1) % pol.size()]
		a += p.x * q.y - q.x * p.y
	if a < 0.0:
		pol.reverse()
	return pol

## contorno puxado para dentro d metros (cada vértice anda pela bissetriz; serve para bordas pequenas)
static func encolher(pol: PackedVector2Array, d: float) -> PackedVector2Array:
	var n := pol.size()
	var out := PackedVector2Array()
	for i in n:
		var p := pol[i]
		var a := pol[(i - 1 + n) % n]
		var b := pol[(i + 1) % n]
		var e0 := (p - a).normalized()
		var e1 := (b - p).normalized()
		var n0 := Vector2(-e0.y, e0.x)        # para dentro (polígono anti-horário)
		var n1 := Vector2(-e1.y, e1.x)
		var bis := n0 + n1
		if bis.length() < 1e-5:
			bis = n0
		bis = bis.normalized()
		var k := 1.0 / maxf(bis.dot(n0), 0.35)
		out.append(p + bis * d * minf(k, 2.5))
	return out

## peça chapada: contorno 2D (metros, plano XY) extrudado na espessura esp (centrada em z = c.z) com borda chanfrada
## arredondada; cor_borda = cor da lateral (null = a mesma). frente/tras: desenhar as faces.
func chapa(acab: String, cor: Variant, contorno: PackedVector2Array, esp: float, c := Vector3.ZERO, chanfro := 0.0,
		cor_borda: Variant = null, frente := true, tras := true) -> void:
	var out := ccw(contorno.duplicate())
	var n := out.size()
	var ch := minf(chanfro, esp * 0.45)
	var inn := encolher(out, ch) if ch > 0.0 else out
	var cb: Variant = cor if cor_borda == null else cor_borda
	var hz := esp * 0.5
	# normais 2D da lateral por vértice (lisa quando a quina é suave)
	var en := []
	for i in n:
		var e := out[(i + 1) % n] - out[i]
		en.append(Vector2(e.y, -e.x).normalized())          # para fora
	var vn := []
	var viva := []
	for i in n:
		var a: Vector2 = en[(i - 1 + n) % n]
		var b: Vector2 = en[i]
		vn.append((a + b).normalized() if a.dot(b) > 0.7 else Vector2.ZERO)
		viva.append(a.dot(b) <= 0.7)
	for i in n:
		var j := (i + 1) % n
		var na2: Vector2 = vn[i] if not viva[i] else en[i]
		var nb2: Vector2 = vn[j] if not viva[j] else en[i]
		var na := Vector3(na2.x, na2.y, 0)
		var nb := Vector3(nb2.x, nb2.y, 0)
		var z0 := hz - ch
		var A := Vector3(out[i].x, out[i].y, -z0) + c
		var B := Vector3(out[j].x, out[j].y, -z0) + c
		var C := Vector3(out[j].x, out[j].y, z0) + c
		var D := Vector3(out[i].x, out[i].y, z0) + c
		quad(acab, cb, A, B, C, D, na, nb, nb, na)
		if ch > 0.0:
			for sz in [1.0, -1.0]:
				var P := Vector3(out[i].x, out[i].y, sz * z0) + c
				var Q := Vector3(out[j].x, out[j].y, sz * z0) + c
				var R := Vector3(inn[j].x, inn[j].y, sz * hz) + c
				var S := Vector3(inn[i].x, inn[i].y, sz * hz) + c
				var zn := Vector3(0, 0, sz)
				quad(acab, cb, P, Q, R, S, (na + zn * 0.6).normalized(), (nb + zn * 0.6).normalized(), (nb * 0.25 + zn).normalized(), (na * 0.25 + zn).normalized())
	var idx := Geometry2D.triangulate_polygon(inn)
	if idx.is_empty():
		push_warning("chav_lib: contorno não triangulou")
		return
	for sz in [1.0, -1.0]:
		if (sz > 0.0 and not frente) or (sz < 0.0 and not tras):
			continue
		var zn := Vector3(0, 0, sz)
		for t in range(0, idx.size(), 3):
			var p0 := inn[idx[t]]
			var p1 := inn[idx[t + 1]]
			var p2 := inn[idx[t + 2]]
			tri(acab, cor, Vector3(p0.x, p0.y, sz * hz) + c, Vector3(p1.x, p1.y, sz * hz) + c, Vector3(p2.x, p2.y, sz * hz) + c, zn, zn, zn,
				p0 * 10.0, p1 * 10.0, p2 * 10.0)

## peça estufada (almofadinha, vinil): o contorno vira uma forma cheia e arredondada, espessura esp no meio.
## Serve para contornos "estrelados" (cada ponto do contorno visto do centro sem cruzar a borda): coração, estrela,
## gota, nuvem, escudo... (lua minguante e raio não: use chapa). c = centro do volume.
func almofada(acab: String, cor: Variant, contorno: PackedVector2Array, esp: float, c := Vector3.ZERO, aneis := 7, centro := Vector2.INF) -> void:
	var out := ccw(contorno.duplicate())
	var m := centro
	if m == Vector2.INF:
		m = Vector2.ZERO
		for p in out:
			m += p
		m /= out.size()
	var n := out.size()
	var hz := esp * 0.5
	superficie(acab, cor, func(u: float, v: float) -> Vector3:
		# v: 0 = meio de trás, 0.5 = borda, 1 = meio da frente
		var i := int(round(u * n)) % n
		var a := (v - 0.5) * PI                  # -90..90 graus
		var s := cos(a)                          # 1 na borda, 0 no meio
		var p: Vector2 = m + (out[i] - m) * s
		return c + Vector3(p.x, p.y, sin(a) * hz), n, aneis * 2, true)

# ---------------------------------------------------------------- contornos prontos (metros)

static func circulo2d(r: float, seg := 32, c := Vector2.ZERO) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in seg:
		var a := TAU * i / seg
		o.append(c + Vector2(cos(a), sin(a)) * r)
	return o

static func elipse2d(rx: float, ry: float, seg := 32, c := Vector2.ZERO) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in seg:
		var a := TAU * i / seg
		o.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return o

## estrela de n pontas (ponta de cima em +Y)
static func estrela2d(n: int, r_ext: float, r_int: float, c := Vector2.ZERO) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n * 2:
		var a := PI * 0.5 + PI * i / n
		var r := r_ext if i % 2 == 0 else r_int
		o.append(c + Vector2(cos(a), sin(a)) * r)
	return o

## coração (ponta para baixo), largura total ~ 2 * tam
static func coracao2d(tam: float, seg := 48, c := Vector2.ZERO) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in seg:
		var t := TAU * i / seg
		var x := 16.0 * pow(sin(t), 3)
		var y := 13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t)
		o.append(c + Vector2(x, y) * (tam / 16.0))
	return o

## polígono com os cantos arredondados (raio r, k pontos por canto)
static func arredondar(pol: PackedVector2Array, r: float, k := 5) -> PackedVector2Array:
	var p := ccw(pol.duplicate())
	var n := p.size()
	var o := PackedVector2Array()
	for i in n:
		var a := p[(i - 1 + n) % n]
		var b := p[i]
		var c := p[(i + 1) % n]
		var da := (a - b)
		var dc := (c - b)
		var rr := minf(r, minf(da.length(), dc.length()) * 0.45)
		var p0 := b + da.normalized() * rr
		var p1 := b + dc.normalized() * rr
		for s in k + 1:
			var t := float(s) / k
			# curva de Bézier quadrática com o canto como controle
			o.append(p0.lerp(b, t).lerp(b.lerp(p1, t), t))
	return o

## setor de anel (arco grosso): centro c, raios, ângulos em graus (0 = +X, anti-horário)
static func arco2d(c: Vector2, r_ext: float, r_int: float, a0: float, a1: float, seg := 24) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in seg + 1:
		var a := deg_to_rad(lerpf(a0, a1, float(i) / seg))
		o.append(c + Vector2(cos(a), sin(a)) * r_ext)
	for i in seg + 1:
		var a := deg_to_rad(lerpf(a1, a0, float(i) / seg))
		o.append(c + Vector2(cos(a), sin(a)) * r_int)
	return o

## letras de bloco "D" e "Z" (logo do jogo): lista de contornos (a letra pode ter mais de um pedaço) na altura h,
## com o canto de baixo-esquerdo em o
static func letra2d(ch: String, h: float, o := Vector2.ZERO) -> Array:
	var w := h * 0.78
	var t := h * 0.24
	match ch:
		"D":
			var r := h * 0.5
			return [PackedVector2Array([o, o + Vector2(t, 0), o + Vector2(t, h), o + Vector2(0, h)]),
				PackedVector2Array([o + Vector2(t * 0.9, 0), o + Vector2(w - r, 0), o + Vector2(w - r, t), o + Vector2(t * 0.9, t)]),
				PackedVector2Array([o + Vector2(t * 0.9, h - t), o + Vector2(w - r, h - t), o + Vector2(w - r, h), o + Vector2(t * 0.9, h)]),
				arco2d(o + Vector2(w - r, r), r, r - t, -90.0, 90.0, 20)]
		"Z":
			return [PackedVector2Array([o + Vector2(0, h), o + Vector2(w, h), o + Vector2(w, h - t), o + Vector2(t * 1.3, t),
				o + Vector2(w, t), o + Vector2(w, 0), o + Vector2(0, 0), o + Vector2(0, t), o + Vector2(w - t * 1.3, h - t), o + Vector2(0, h - t)])]
	return []

# ---------------------------------------------------------------- peças de chaveiro

## olhal: argolinha de metal na origem (por onde a argola da corrente passa), com o plano de frente (eixo Z)
func olhal(cor := Color(0.78, 0.78, 0.8), R := 0.0034, r := 0.0011, acab := "metal") -> void:
	toro(acab, cor, Vector3.ZERO, Vector3.BACK, R, r, 18, 8)

# ---------------------------------------------------------------- gravar

## grava assets/chaveiros/<id>.res (superfícies com o nome do acabamento). meta: altura e caixa
func salvar(id: String, meta := {}) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for nm in ordem:
		var st: SurfaceTool = sts[nm]
		st.index()
		st.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, nm)
	var bb := mesh.get_aabb()
	mesh.set_meta("altura", -bb.position.y)
	for k in meta:
		mesh.set_meta(k, meta[k])
	var e := ResourceSaver.save(mesh, DIR + id + ".res", ResourceSaver.FLAG_COMPRESS)
	print("chaveiro %s -> %d  triângulos %d  superfícies %s  caixa %s" % [id, e, tris, str(ordem), str(bb)])
	return mesh
