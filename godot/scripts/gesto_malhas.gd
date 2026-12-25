## OBJETOS DOS GESTOS (scripts/gesto_obj.gd): as malhas, feitas aqui em código (nenhum arquivo de modelo), e os
## materiais. Holograma: luz própria (sem sombra), borda mais forte (fresnel), linhas correndo, um tremido leve e a
## "materialização" (revela de uma ponta à outra com uma faixa clara na frente). A bandeira é de pano de verdade
## (textura com o logo, ondulando no vento) e aparece do mesmo jeito, com a haste de metal.
## Medidas em metros. Cada objeto tem a origem onde a mão segura (ou no meio das duas mãos, no troféu; no meio do
## corpo, na guitarra) e os eixos: Y = para cima (para o lado do polegar, com a mão fechada), Z = para a frente.
extends RefCounted

const SH_HOLO := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform vec4 cor : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float forca = 1.0;
uniform float opaco = 0.45;
uniform float revela = 1.0;
uniform vec3 eixo = vec3(0.0, 1.0, 0.0);
uniform float a0 = -0.2;
uniform float a1 = 0.2;
varying vec3 lp;
void vertex() {
	lp = VERTEX;
}
void fragment() {
	float h = (dot(lp, eixo) - a0) / max(0.0001, a1 - a0);
	float fr = revela * 1.12;
	if (h > fr) {
		discard;
	}
	float borda = (1.0 - smoothstep(0.0, 0.07, fr - h)) * (1.0 - step(0.999, revela));
	float fres = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	fres = fres * fres;
	float scan = 0.5 + 0.5 * sin(lp.y * 240.0 - TIME * 5.0);
	float pisca = 0.93 + 0.07 * sin(TIME * 37.0) * sin(TIME * 5.3);
	vec3 c = cor.rgb * forca * (0.6 + 1.2 * fres + 0.2 * scan) * pisca;
	c = mix(c, vec3(1.0), clamp(borda, 0.0, 1.0) * 0.85);
	ALBEDO = c;
	ALPHA = clamp((opaco + 0.55 * fres + 0.08 * scan) * pisca + borda, 0.0, 1.0);
}
"""

const SH_SOLIDO := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 cor : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float usa_tex = 0.0;
uniform float metal = 0.0;
uniform float aspero = 0.8;
uniform float onda = 0.0;
uniform float x0 = 0.0;
uniform float larg = 1.0;
uniform float revela = 1.0;
uniform float verso_x0 = -1.0;
uniform vec3 eixo = vec3(0.0, 1.0, 0.0);
uniform float a0 = -0.2;
uniform float a1 = 0.2;
uniform vec4 cor_borda : source_color = vec4(0.5, 0.9, 1.0, 1.0);
varying vec3 lp;
void vertex() {
	lp = VERTEX;
	if (onda > 0.0) {
		float k = clamp((VERTEX.x - x0) / larg, 0.0, 1.0);
		float ph = VERTEX.x * 8.0 - TIME * 7.5;
		float ph2 = VERTEX.x * 13.0 + VERTEX.y * 5.0 - TIME * 10.5;
		float z = (sin(ph) * 0.055 + sin(ph2) * 0.018) * k * onda;
		float dz = (cos(ph) * 8.0 * 0.055 + cos(ph2) * 13.0 * 0.018) * k * onda;
		VERTEX.z += z;
		VERTEX.y -= (k * k * 0.035 + sin(ph * 0.5) * 0.01 * k) * onda;
		NORMAL = normalize(vec3(-dz, 0.0, 1.0));
	}
}
void fragment() {
	float h = (dot(lp, eixo) - a0) / max(0.0001, a1 - a0);
	float fr = revela * 1.12;
	if (h > fr) {
		discard;
	}
	float borda = (1.0 - smoothstep(0.0, 0.07, fr - h)) * (1.0 - step(0.999, revela));
	vec3 base = cor.rgb;
	if (usa_tex > 0.5) {
		vec2 uv = UV;
		if (!FRONT_FACING && verso_x0 >= 0.0 && uv.x > verso_x0) {
			uv.x = verso_x0 + 1.0 - uv.x;
		}
		base *= texture(tex, uv).rgb;
	}
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = aspero;
	EMISSION = cor_borda.rgb * borda * 3.0;
}
"""

const SH_RASTRO := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
"""

const TEX_BANDEIRA := "res://assets/emotes/obj/bandeira.png"

## cor de cada objeto (o holograma); a bandeira usa a textura
const CORES := {
	"pistola": Color(0.3, 0.9, 1.0),
	"katana": Color(1.0, 0.25, 0.4),
	"trofeu": Color(1.0, 0.76, 0.22),
	"guitarra": Color(0.82, 0.38, 1.0),
	"bandeira": Color(0.55, 0.9, 1.0),
}

static var _sh := {}
static var _cache := {}

static func _shader(nome: String) -> Shader:
	if not _sh.has(nome):
		var s := Shader.new()
		s.code = {"holo": SH_HOLO, "solido": SH_SOLIDO, "rastro": SH_RASTRO}[nome]
		_sh[nome] = s
	return _sh[nome]

## material novo (cada objeto na tela tem os seus: a materialização é de cada um)
## papel: "corpo" (holograma), "brilho" (parte de energia: mais forte), "escuro" (cabo: mais fraco),
## "metal" (haste de verdade), "pano" (bandeira com textura, ondulando)
static func material(papel: String, cor: Color, eixo: Vector3, a0: float, a1: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if papel == "metal" or papel == "pano":
		m.shader = _shader("solido")
		if papel == "pano":
			m.set_shader_parameter("tex", load(TEX_BANDEIRA))
			m.set_shader_parameter("usa_tex", 1.0)
			m.set_shader_parameter("onda", 1.0)
			m.set_shader_parameter("x0", 0.0)
			m.set_shader_parameter("larg", 0.82)
			m.set_shader_parameter("aspero", 0.9)
			m.set_shader_parameter("verso_x0", 109.0 / 512.0)   # no verso o campo vermelho espelha (DEADZONE lê certo; a faixa preta fica na haste)
		else:
			m.set_shader_parameter("cor", Color(0.22, 0.23, 0.26))
			m.set_shader_parameter("metal", 0.75)
			m.set_shader_parameter("aspero", 0.35)
		m.set_shader_parameter("cor_borda", cor)
	else:
		m.shader = _shader("holo")
		m.set_shader_parameter("cor", cor)
		match papel:
			"brilho":
				m.set_shader_parameter("forca", 1.5)
				m.set_shader_parameter("opaco", 0.7)
			"escuro":
				m.set_shader_parameter("forca", 0.55)
				m.set_shader_parameter("opaco", 0.55)
	m.set_shader_parameter("eixo", eixo)
	m.set_shader_parameter("a0", a0)
	m.set_shader_parameter("a1", a1)
	m.render_priority = 1
	return m

static func material_rastro() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("rastro")
	return m

## os materiais para montar os shaders antes da primeira vez (saguão e carregamento da partida)
static func aquecer_mats() -> Array:
	return [material("corpo", Color.WHITE, Vector3.UP, 0.0, 1.0), material("pano", Color.WHITE, Vector3.UP, 0.0, 1.0),
		material_rastro()]

## peças do objeto: [[malha, papel], ...] e a faixa da materialização {eixo, a0, a1} (guardadas: todos usam as mesmas)
static func pecas(tipo: String) -> Dictionary:
	if not _cache.has(tipo):
		match tipo:
			"pistola":
				_cache[tipo] = _pistola()
			"katana":
				_cache[tipo] = _katana()
			"trofeu":
				_cache[tipo] = _trofeu()
			"bandeira":
				_cache[tipo] = _bandeira()
			"guitarra":
				_cache[tipo] = _guitarra()
			_:
				return {}
	return _cache[tipo]

# ---------------- malhas ----------------
static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
	st.set_normal(na)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_normal(nb)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_normal(nc)
	st.set_uv(uc)
	st.add_vertex(c)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_tri(st, a, b, c, n, n, n)
	_tri(st, a, c, d, n, n, n)

## caixa (tamanho, transformação)
static func _caixa(st: SurfaceTool, sz: Vector3, xf: Transform3D) -> void:
	var h := sz * 0.5
	var nb := xf.basis.orthonormalized()
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = 1.0
			var c := n * h
			var du := u * h
			var dv := v * h
			_quad(st, xf * (c - du - dv), xf * (c + du - dv), xf * (c + du + dv), xf * (c - du + dv), (nb * n).normalized())

## sólido de revolução em volta de Y: perfil [Vector2(raio, altura), ...] de baixo para cima
static func _torno(st: SurfaceTool, perfil: Array, seg: int, xf: Transform3D) -> void:
	var nb := xf.basis.orthonormalized()
	var nrm := []
	for i in perfil.size():
		var a: Vector2 = perfil[maxi(i - 1, 0)]
		var b: Vector2 = perfil[mini(i + 1, perfil.size() - 1)]
		var tg := (b - a).normalized()
		nrm.append(Vector2(tg.y, -tg.x))          # para fora (perfil subindo)
	for i in perfil.size() - 1:
		var p0: Vector2 = perfil[i]
		var p1: Vector2 = perfil[i + 1]
		var n0: Vector2 = nrm[i]
		var n1: Vector2 = nrm[i + 1]
		for s in seg:
			var a0 := TAU * s / seg
			var a1 := TAU * (s + 1) / seg
			var c0 := Vector3(cos(a0), 0, sin(a0))
			var c1 := Vector3(cos(a1), 0, sin(a1))
			var v00 := xf * (c0 * p0.x + Vector3.UP * p0.y)
			var v01 := xf * (c1 * p0.x + Vector3.UP * p0.y)
			var v10 := xf * (c0 * p1.x + Vector3.UP * p1.y)
			var v11 := xf * (c1 * p1.x + Vector3.UP * p1.y)
			var m00 := (nb * (c0 * n0.x + Vector3.UP * n0.y)).normalized()
			var m01 := (nb * (c1 * n0.x + Vector3.UP * n0.y)).normalized()
			var m10 := (nb * (c0 * n1.x + Vector3.UP * n1.y)).normalized()
			var m11 := (nb * (c1 * n1.x + Vector3.UP * n1.y)).normalized()
			_tri(st, v00, v10, v11, m00, m10, m11)
			_tri(st, v00, v11, v01, m00, m11, m01)

static func _cilindro(st: SurfaceTool, r: float, y0: float, y1: float, seg: int, xf: Transform3D, tampas := true) -> void:
	var pf := [Vector2(r, y0), Vector2(r, y1)]
	if tampas:
		pf = [Vector2(0.0, y0), Vector2(r * 0.999, y0), Vector2(r, y0 + 0.0005), Vector2(r, y1 - 0.0005),
			Vector2(r * 0.999, y1), Vector2(0.0, y1)]
	_torno(st, pf, seg, xf)

static func _esfera(st: SurfaceTool, r: float, c: Vector3, seg: int, xf: Transform3D) -> void:
	var pf := []
	var n := maxi(4, seg / 2)
	for i in n + 1:
		var a := -PI * 0.5 + PI * i / n
		pf.append(Vector2(cos(a) * r, sin(a) * r))
	_torno(st, pf, seg, xf * Transform3D(Basis(), c))

## anel (toro) em volta de Y: raio do anel, raio do tubo
static func _anel(st: SurfaceTool, R: float, r: float, seg: int, xf: Transform3D, tubo := 8) -> void:
	var pf := []
	for i in tubo + 1:
		var a := -PI * 0.5 + TAU * i / tubo
		pf.append(Vector2(R + cos(a) * r, sin(a) * r))
	_torno(st, pf, seg, xf)

## polígono (no plano XY) com espessura em Z (de z0 a z1)
static func _extrusao(st: SurfaceTool, poly: PackedVector2Array, z0: float, z1: float, xf: Transform3D) -> void:
	var nb := xf.basis.orthonormalized()
	var idx := Geometry2D.triangulate_polygon(poly)
	if idx.is_empty():
		poly.reverse()
		idx = Geometry2D.triangulate_polygon(poly)
	var nf := (nb * Vector3(0, 0, 1)).normalized()
	for i in range(0, idx.size(), 3):
		var a := poly[idx[i]]
		var b := poly[idx[i + 1]]
		var c := poly[idx[i + 2]]
		_tri(st, xf * Vector3(a.x, a.y, z1), xf * Vector3(b.x, b.y, z1), xf * Vector3(c.x, c.y, z1), nf, nf, nf)
		_tri(st, xf * Vector3(a.x, a.y, z0), xf * Vector3(c.x, c.y, z0), xf * Vector3(b.x, b.y, z0), -nf, -nf, -nf)
	# lados: normal de cada canto = média das duas arestas (fica liso nas curvas)
	var n := poly.size()
	var en := []
	for i in n:
		var e := poly[(i + 1) % n] - poly[i]
		en.append(Vector2(e.y, -e.x).normalized())
	var area := 0.0
	for i in n:
		area += poly[i].x * poly[(i + 1) % n].y - poly[(i + 1) % n].x * poly[i].y
	var sg := 1.0 if area < 0.0 else -1.0     # para fora do polígono
	for i in n:
		var j := (i + 1) % n
		var na2: Vector2 = ((en[(i - 1 + n) % n] as Vector2) + (en[i] as Vector2)).normalized() * sg
		var nb2: Vector2 = ((en[i] as Vector2) + (en[j] as Vector2)).normalized() * sg
		var ma := (nb * Vector3(na2.x, na2.y, 0)).normalized()
		var mb := (nb * Vector3(nb2.x, nb2.y, 0)).normalized()
		var a0 := xf * Vector3(poly[i].x, poly[i].y, z0)
		var a1 := xf * Vector3(poly[i].x, poly[i].y, z1)
		var b0 := xf * Vector3(poly[j].x, poly[j].y, z0)
		var b1 := xf * Vector3(poly[j].x, poly[j].y, z1)
		_tri(st, a0, b0, b1, ma, mb, mb)
		_tri(st, a0, b1, a1, ma, mb, ma)

static func _xf(pos: Vector3, rot_graus := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot_graus * (PI / 180.0)), pos)

static func _fim(st: SurfaceTool) -> ArrayMesh:
	return st.commit()

## pistola holográfica (desenho próprio): ferrolho largo com faixa de energia dos dois lados, cano com anel emissor,
## guarda-mato aberto, punho inclinado com faixa de energia atrás. Origem no meio do punho; cano para +Z.
static func _pistola() -> Dictionary:
	var c := _st()
	_caixa(c, Vector3(0.032, 0.04, 0.19), _xf(Vector3(0, 0.046, 0.047)))           # ferrolho
	_caixa(c, Vector3(0.026, 0.012, 0.05), _xf(Vector3(0, 0.072, 0.0)))             # topo traseiro (alça)
	_caixa(c, Vector3(0.006, 0.01, 0.012), _xf(Vector3(0, 0.07, 0.13)))             # massa
	_caixa(c, Vector3(0.028, 0.022, 0.1), _xf(Vector3(0, 0.017, 0.078)))            # armação da frente
	_cilindro(c, 0.0085, 0.0, 0.04, 12, _xf(Vector3(0, 0.046, 0.14), Vector3(90, 0, 0)))   # cano
	_caixa(c, Vector3(0.03, 0.106, 0.044), _xf(Vector3(0, -0.022, -0.012), Vector3(16, 0, 0)))   # punho
	_caixa(c, Vector3(0.034, 0.012, 0.05), _xf(Vector3(0, -0.075, -0.027), Vector3(16, 0, 0)))   # base do punho
	_caixa(c, Vector3(0.011, 0.006, 0.052), _xf(Vector3(0, -0.012, 0.042)))         # guarda-mato (baixo)
	_caixa(c, Vector3(0.011, 0.03, 0.006), _xf(Vector3(0, 0.002, 0.066)))           # guarda-mato (frente)
	_caixa(c, Vector3(0.006, 0.02, 0.007), _xf(Vector3(0, 0.004, 0.034), Vector3(12, 0, 0)))   # gatilho
	var b := _st()
	_caixa(b, Vector3(0.036, 0.009, 0.15), _xf(Vector3(0, 0.046, 0.05)))            # faixa de energia no ferrolho
	_anel(b, 0.0125, 0.0035, 14, _xf(Vector3(0, 0.046, 0.177), Vector3(90, 0, 0)))   # anel emissor
	_caixa(b, Vector3(0.022, 0.07, 0.006), _xf(Vector3(0, -0.018, -0.037), Vector3(16, 0, 0)))  # faixa atrás do punho
	return {"pecas": [[_fim(c), "corpo"], [_fim(b), "brilho"]], "eixo": Vector3.UP, "a0": -0.09, "a1": 0.085}

## katana de energia: cabo com anéis, guarda redonda e lâmina curva (o fio para +Z). Origem onde a mão de cima
## segura (perto da guarda); lâmina para +Y
static func _katana() -> Dictionary:
	var e := _st()
	_cilindro(e, 0.0155, -0.135, 0.125, 12, Transform3D())                          # cabo
	for i in 6:
		_anel(e, 0.0158, 0.0022, 12, _xf(Vector3(0, -0.11 + i * 0.042, 0)), 6)     # amarração do cabo
	_cilindro(e, 0.018, -0.15, -0.135, 12, Transform3D())                           # ponta do cabo
	var c := _st()
	_cilindro(c, 0.043, 0.125, 0.137, 20, Transform3D())                            # guarda
	_caixa(c, Vector3(0.012, 0.028, 0.032), _xf(Vector3(0, 0.152, 0)))             # colar da lâmina
	var b := _st()
	var poly := PackedVector2Array()
	var y0 := 0.137
	var y1 := 0.9
	var n := 14
	for i in n + 1:                                  # costas, subindo (z negativo)
		var y := lerpf(y0, y1, float(i) / n)
		var k := (y - y0) / (y1 - y0)
		var w := lerpf(0.031, 0.024, k)
		poly.append(Vector2(-w * 0.5 - 0.04 * k * k, y))
	poly.append(Vector2(-0.012 - 0.042, 0.955))      # ponta
	for i in range(n, -1, -1):                       # fio, descendo
		var y := lerpf(y0, y1, float(i) / n)
		var k := (y - y0) / (y1 - y0)
		var w := lerpf(0.031, 0.024, k)
		var bico := 0.0
		if i == n:
			bico = -0.006
		poly.append(Vector2(w * 0.5 - 0.04 * k * k + bico, y))
	# o polígono está em (z, y): passa para o plano YZ com a espessura em X
	var xf := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3.ZERO)
	_extrusao(b, poly, -0.0032, 0.0032, xf)
	return {"pecas": [[_fim(e), "escuro"], [_fim(c), "corpo"], [_fim(b), "brilho"]], "eixo": Vector3.UP,
		"a0": -0.16, "a1": 0.96, "rastro": [Vector3(0, 0.2, 0), Vector3(0, 0.92, -0.04)]}

## troféu: base em degrau, haste com nó, taça larga com alças e uma estrela por cima. Origem na altura das alças
## (onde as mãos seguram, erguendo); para cima +Y
static func _trofeu() -> Dictionary:
	var c := _st()
	_caixa(c, Vector3(0.15, 0.045, 0.15), _xf(Vector3(0, -0.268, 0)))
	_caixa(c, Vector3(0.115, 0.03, 0.115), _xf(Vector3(0, -0.231, 0)))
	_torno(c, [Vector2(0.0, -0.216), Vector2(0.03, -0.216), Vector2(0.022, -0.2), Vector2(0.015, -0.17),
		Vector2(0.015, -0.135), Vector2(0.026, -0.122), Vector2(0.026, -0.108), Vector2(0.015, -0.096),
		Vector2(0.018, -0.085), Vector2(0.03, -0.075)], 16, Transform3D())
	_torno(c, [Vector2(0.03, -0.075), Vector2(0.058, -0.062), Vector2(0.082, -0.035), Vector2(0.096, 0.0),
		Vector2(0.103, 0.045), Vector2(0.11, 0.08), Vector2(0.118, 0.098), Vector2(0.11, 0.1),
		Vector2(0.1, 0.07), Vector2(0.09, 0.02), Vector2(0.07, -0.025), Vector2(0.0, -0.05)], 24, Transform3D())
	for sg in [-1.0, 1.0]:
		_anel(c, 0.045, 0.008, 16, _xf(Vector3(sg * 0.105, 0.012, 0), Vector3(90, 0, 0)))
	var b := _st()
	var est := PackedVector2Array()
	for i in 10:
		var a := PI * 0.5 + TAU * i / 10.0
		var r := 0.05 if i % 2 == 0 else 0.021
		est.append(Vector2(cos(a) * r, sin(a) * r))
	_extrusao(b, est, -0.008, 0.008, _xf(Vector3(0, 0.175, 0)))
	_anel(b, 0.112, 0.004, 24, _xf(Vector3(0, 0.099, 0)))                       # borda da taça
	return {"pecas": [[_fim(c), "corpo"], [_fim(b), "brilho"]], "eixo": Vector3.UP, "a0": -0.295, "a1": 0.23}

## bandeira: haste de metal com ponteira e o pano (0,82 x 0,52 m) preso no alto, ondulando. Origem onde a mão
## segura a haste (mais para baixo); haste para +Y, o pano para +X, a frente da estampa para +Z
static func _bandeira() -> Dictionary:
	var h := _st()
	_cilindro(h, 0.013, -0.55, 1.15, 10, Transform3D())
	_esfera(h, 0.026, Vector3(0, 1.175, 0), 12, Transform3D())
	var p := _st()
	var nx := 18
	var ny := 9
	var x0 := 0.012
	var w := 0.82
	var yb := 0.61
	var hh := 0.52
	for j in ny:
		for i in nx:
			var xa := x0 + w * i / nx
			var xb := x0 + w * (i + 1) / nx
			var ya := yb + hh * j / ny
			var yc := yb + hh * (j + 1) / ny
			var ua := float(i) / nx
			var ub := float(i + 1) / nx
			var va := 1.0 - float(j) / ny
			var vc := 1.0 - float(j + 1) / ny
			var nz := Vector3(0, 0, 1)
			# ordem horária vista de +Z: a frente da estampa é a face da frente (luz certa e verso espelhado no shader)
			_tri(p, Vector3(xa, ya, 0), Vector3(xb, yc, 0), Vector3(xb, ya, 0), nz, nz, nz, Vector2(ua, va), Vector2(ub, vc), Vector2(ub, va))
			_tri(p, Vector3(xa, ya, 0), Vector3(xa, yc, 0), Vector3(xb, yc, 0), nz, nz, nz, Vector2(ua, va), Vector2(ua, vc), Vector2(ub, vc))
	return {"pecas": [[_fim(h), "metal"], [_fim(p), "pano"]], "eixo": Vector3.UP, "a0": -0.57, "a1": 1.21}

## guitarra holográfica (desenho próprio, corpo com dois chifres desencontrados): origem no meio do corpo, braço
## para +X, cordas para +Z (a frente), espessura em Z
static func _guitarra() -> Dictionary:
	var c := _st()
	var corpo := PackedVector2Array([Vector2(-0.25, 0.0), Vector2(-0.236, 0.09), Vector2(-0.19, 0.145),
		Vector2(-0.12, 0.165), Vector2(-0.05, 0.15), Vector2(0.0, 0.115), Vector2(0.04, 0.1), Vector2(0.09, 0.115),
		Vector2(0.15, 0.135), Vector2(0.19, 0.12), Vector2(0.17, 0.08), Vector2(0.11, 0.055), Vector2(0.08, 0.03),
		Vector2(0.08, -0.035), Vector2(0.1, -0.06), Vector2(0.14, -0.085), Vector2(0.15, -0.11), Vector2(0.11, -0.125),
		Vector2(0.05, -0.115), Vector2(0.0, -0.125), Vector2(-0.06, -0.155), Vector2(-0.13, -0.165),
		Vector2(-0.2, -0.14), Vector2(-0.24, -0.085)])
	_extrusao(c, corpo, -0.022, 0.022, Transform3D())
	_caixa(c, Vector3(0.5, 0.046, 0.02), _xf(Vector3(0.31, 0.0, 0.012)))           # braço
	var cab := PackedVector2Array([Vector2(0.0, -0.026), Vector2(0.17, -0.034), Vector2(0.19, 0.0),
		Vector2(0.175, 0.045), Vector2(0.06, 0.05), Vector2(0.0, 0.026)])
	_extrusao(c, cab, -0.008, 0.008, _xf(Vector3(0.555, 0.0, 0.008), Vector3(0, 0, 4)))   # cabeça
	_caixa(c, Vector3(0.022, 0.075, 0.012), _xf(Vector3(-0.15, 0.0, 0.026)))       # ponte
	var b := _st()
	for i in 6:
		var y := -0.0175 + 0.007 * i
		_caixa(b, Vector3(0.71, 0.0019, 0.0019), _xf(Vector3(0.205, y, 0.029)))    # cordas
	for x in [-0.07, 0.01]:
		_caixa(b, Vector3(0.026, 0.078, 0.008), _xf(Vector3(x, 0.0, 0.025)))       # captadores
	for i in range(1, 15):
		var fx := 0.56 - 0.62 * (1.0 - pow(2.0, -i / 12.0))
		_caixa(b, Vector3(0.0025, 0.046, 0.003), _xf(Vector3(fx, 0.0, 0.0235)))    # trastes
	return {"pecas": [[_fim(c), "corpo"], [_fim(b), "brilho"]], "eixo": Vector3.RIGHT, "a0": -0.26, "a1": 0.76}
