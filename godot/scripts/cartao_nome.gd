extends RefCounted
## CARTÃO DE TROCA DE NOME: o cartão 3D (um ingresso de metal escuro com moldura prateada e vermelha), feito todo em
## código, no estilo da referência do usuário (sem usar a imagem dele): à esquerda um documento com uma pessoa e duas
## setas girando em volta (vermelha em cima, prateada embaixo); no meio "CARTÃO DE / TROCA DE NOME" e "ALTERE SEU NOME
## NO JOGO" na língua do jogo; à direita o canhoto vermelho com código de barras, separado por um picote.
## A frente é desenhada uma vez numa SubViewport 2D (no dobro do tamanho e reduzida: bordas lisas) e vira textura; outra
## passada desenha a máscara do material (R metal, G aspereza, B onde o brilho passa). A malha é o contorno do ingresso
## extrudado com chanfro (bordas de metal prateado); o verso tem o logo do jogo.
## Ícones (inventário, loja, presentes): res://assets/ui/cartao_nome_<língua>.png, feitos por tools/icone_cartao.gd.

const LG := preload("res://scripts/lang.gd")

const W := 1.6               # largura do cartão (m); o desenho tem 1024 x 512 unidades (1 unidade = 1,5625 mm)
const H := 0.8
const T := 0.034             # espessura
const BEV := 0.0055          # chanfro das bordas (m)
const DW := 1024.0
const DH := 512.0
const PICOTE := 800.0        # x do picote que separa o canhoto
const NOME := "CARTÃO DE TROCA DE NOME"
const FRENTE := "CARTÃO DE\nTROCA DE NOME"      # as duas linhas grandes da frente (uma chave só na tradução)
const FRASE := "ALTERE SEU NOME NO JOGO"

# classes de material da máscara: R metal, G aspereza, B quanto o brilho que passa acende
const ESCURO := 0
const PRATA := 1
const VERMELHO := 2
const SULCO := 3
const MASC := [Color(0.34, 0.5, 0.16), Color(1.0, 0.22, 1.0), Color(0.4, 0.3, 0.75), Color(0.1, 0.75, 0.0)]

const SHADER_FRENTE := """
shader_type spatial;
uniform sampler2D cor : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D masc : filter_linear_mipmap, repeat_disable;
uniform float pronto = 0.0;
uniform float vel = 0.25;
void fragment() {
	vec3 c = mix(vec3(0.07, 0.07, 0.08), texture(cor, UV).rgb, pronto);
	vec3 m = mix(vec3(0.34, 0.5, 0.0), texture(masc, UV).rgb, pronto);
	ALBEDO = c;
	METALLIC = m.r;
	ROUGHNESS = max(m.g, 0.08);
	// faixa de brilho passando na diagonal (de cima à esquerda para baixo à direita) a cada 4 s
	float d = UV.x * 0.8 + UV.y * 0.35;
	float s = fract(TIME * vel) * 2.4 - 0.6;
	float b = smoothstep(0.11, 0.0, abs(d - s)) * m.b * pronto;
	EMISSION = (c + vec3(0.35)) * b * 0.85;
}
"""

static var _malha: ArrayMesh
static var _tex := {}        # língua -> {"cor", "masc", "verso"}
static var _fazendo := {}
static var _gp: Gradient
static var _sf: Shader
static var _m := false       # desenhando a máscara (não a cor)
static var _s := 1.0         # escala do desenho (2 = o dobro, reduzido depois)

## nome do item na língua do jogo
static func nome() -> String:
	return Game.t(NOME)

## ícone do cartão na língua do jogo (sem o da língua: o em inglês; sem nenhum: o português)
static func icone() -> String:
	for c in [LG.atual, "en", "pt"]:
		var p := "res://assets/ui/cartao_nome_%s.png" % c
		if ResourceLoader.exists(p):
			return p
	return "res://assets/icons/card.svg"

# ---------------- o modelo ----------------
## o cartão pronto para a cena (frente, bordas e verso), deitado no plano XY com a frente para +Z; as texturas da
## frente e do verso chegam um ou dois quadros depois (host: um nó na árvore, só para achar a árvore)
static func modelo(host: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malha()
	if _sf == null:
		_sf = Shader.new()
		_sf.code = SHADER_FRENTE
	var fm := ShaderMaterial.new()
	fm.shader = _sf
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.8, 0.81, 0.84)
	bm.metallic = 1.0
	bm.roughness = 0.26
	var vm := StandardMaterial3D.new()
	vm.albedo_color = Color(0.08, 0.08, 0.09)
	vm.metallic = 0.45
	vm.roughness = 0.42
	vm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mi.set_surface_override_material(0, fm)
	mi.set_surface_override_material(1, bm)
	mi.set_surface_override_material(2, vm)
	_preenche(host, fm, vm)
	return mi

static func _preenche(host: Node, fm: ShaderMaterial, vm: StandardMaterial3D) -> void:
	var t: Dictionary = await texturas(host)
	if t.is_empty():
		return
	fm.set_shader_parameter("cor", t.cor)
	fm.set_shader_parameter("masc", t.masc)
	fm.set_shader_parameter("pronto", 1.0)
	vm.albedo_texture = t.verso
	vm.albedo_color = Color.WHITE

## texturas da frente (cor e máscara) e do verso na língua do jogo: desenhadas uma vez (a primeira leva 2 quadros)
static func texturas(host: Node) -> Dictionary:
	var k := LG.atual
	while _fazendo.get(k, false):
		await host.get_tree().process_frame
	if _tex.has(k):
		return _tex[k]
	if not host.is_inside_tree():
		return {}
	_fazendo[k] = true
	var passes := [["cor", 2048, 0], ["masc", 1024, 1], ["verso", 1024, 2]]
	var vps: Array[SubViewport] = []
	for p in passes:
		var vp := SubViewport.new()
		vp.size = Vector2i(int(p[1]), int(p[1]) >> 1)
		vp.disable_3d = true
		vp.transparent_bg = false
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var n := Node2D.new()
		var modo: int = p[2]
		var esc := float(p[1]) / DW
		n.draw.connect(func(): _desenha(n, modo, esc))
		vp.add_child(n)
		# na raiz da árvore: dentro de um SubViewportContainer (a vitrine do inventário) a SubViewport seria esticada
		# para o tamanho dele e o desenho sairia ampliado e cortado
		host.get_tree().root.add_child.call_deferred(vp)
		vps.append(vp)
	await RenderingServer.frame_post_draw
	await host.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var out := {}
	for i in passes.size():
		var img: Image = vps[i].get_texture().get_image()
		vps[i].queue_free()
		if img == null or img.is_empty():
			continue
		img.convert(Image.FORMAT_RGB8)
		img.shrink_x2()                       # desenhado no dobro: bordas lisas
		img.generate_mipmaps()
		out[passes[i][0]] = ImageTexture.create_from_image(img)
	_fazendo.erase(k)
	if out.size() == passes.size():
		_tex[k] = out
	return out

## a malha (frente, bordas de metal e verso), feita uma vez
static func malha() -> ArrayMesh:
	if _malha:
		return _malha
	var e := W / DW
	var fora := PackedVector2Array()
	for p in contorno():
		fora.append(Vector2((p.x - DW * 0.5) * e, (DH * 0.5 - p.y) * e))
	var ccw := _area(fora) > 0.0
	var dentro := _miter(fora, BEV)
	var n := fora.size()
	var nb: Array[Vector2] = []           # normal para fora em cada ponto (média das duas arestas)
	for i in n:
		nb.append(-(_ndentro(fora[(i - 1 + n) % n], fora[i], ccw) + _ndentro(fora[i], fora[(i + 1) % n], ccw)).normalized())
	var zf := T * 0.5
	var zb := zf - BEV
	var m := ArrayMesh.new()
	var tri := Geometry2D.triangulate_polygon(dentro)
	# 0: frente
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, tri.size(), 3):
		var ps: Array = []
		var uv: Array = []
		for j in 3:
			var v := dentro[tri[i + j]]
			ps.append(Vector3(v.x, v.y, zf))
			uv.append(Vector2(v.x / W + 0.5, 0.5 - v.y / H))
		_tri(st, ps, [Vector3.BACK, Vector3.BACK, Vector3.BACK], uv, Vector3.BACK)
	st.commit(m)
	# 1: chanfros e lados (metal)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z0 := Vector2.ZERO
	for i in n:
		var j := (i + 1) % n
		for lado in [1.0, -1.0]:
			var ni := Vector3(nb[i].x, nb[i].y, lado).normalized()
			var nj := Vector3(nb[j].x, nb[j].y, lado).normalized()
			var di := Vector3(dentro[i].x, dentro[i].y, zf * lado)
			var dj := Vector3(dentro[j].x, dentro[j].y, zf * lado)
			var fi := Vector3(fora[i].x, fora[i].y, zb * lado)
			var fj := Vector3(fora[j].x, fora[j].y, zb * lado)
			var face := (ni + nj).normalized()
			_tri(st, [di, dj, fj], [ni, nj, nj], [z0, z0, z0], face)
			_tri(st, [di, fj, fi], [ni, nj, ni], [z0, z0, z0], face)
		var ed := -_ndentro(fora[i], fora[j], ccw)
		var en := Vector3(ed.x, ed.y, 0.0)
		var a := Vector3(fora[i].x, fora[i].y, zb)
		var b := Vector3(fora[j].x, fora[j].y, zb)
		var c := Vector3(fora[j].x, fora[j].y, -zb)
		var d := Vector3(fora[i].x, fora[i].y, -zb)
		_tri(st, [a, b, c], [en, en, en], [z0, z0, z0], en)
		_tri(st, [a, c, d], [en, en, en], [z0, z0, z0], en)
	st.commit(m)
	# 2: verso (a textura lida certa por quem olha de trás)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, tri.size(), 3):
		var ps: Array = []
		var uv: Array = []
		for j in 3:
			var v := dentro[tri[i + j]]
			ps.append(Vector3(v.x, v.y, -zf))
			uv.append(Vector2(0.5 - v.x / W, 0.5 - v.y / H))
		_tri(st, ps, [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD], uv, Vector3.FORWARD)
	st.commit(m)
	_malha = m
	return m

## triângulo com a frente virada para "face" (o Godot desenha a frente no sentido horário)
static func _tri(st: SurfaceTool, p: Array, nr: Array, uv: Array, face: Vector3) -> void:
	var ordem := [0, 1, 2]
	if ((p[1] as Vector3) - (p[0] as Vector3)).cross((p[2] as Vector3) - (p[0] as Vector3)).dot(face) > 0.0:
		ordem = [0, 2, 1]
	for i in ordem:
		st.set_normal(nr[i])
		st.set_uv(uv[i])
		st.add_vertex(p[i])

# ---------------- o contorno ----------------
## contorno do ingresso nas unidades do desenho (1024 x 512, y para baixo), no sentido horário da tela: cantos cortados
## (grandes em cima à esquerda e embaixo à direita), meia-lua do picote em cima e embaixo, dentes nos dois lados
static func contorno() -> PackedVector2Array:
	var p := PackedVector2Array()
	var g := 58.0
	var s := 22.0
	p.append(Vector2(g, 0))
	_meia_lua(p, Vector2(PICOTE, 0), 15.0, PI, 0.0)
	p.append(Vector2(DW - s, 0))
	p.append(Vector2(DW, s))
	for i in 5:
		var y0 := 176.0 + i * 34.0
		p.append(Vector2(DW, y0))
		p.append(Vector2(DW - 9.0, y0 + 6.0))
		p.append(Vector2(DW - 9.0, y0 + 16.0))
		p.append(Vector2(DW, y0 + 22.0))
	p.append(Vector2(DW, DH - g))
	p.append(Vector2(DW - g, DH))
	_meia_lua(p, Vector2(PICOTE, DH), 15.0, 0.0, -PI)
	p.append(Vector2(s, DH))
	p.append(Vector2(0, DH - s))
	for i in 3:
		var y1 := 318.0 - i * 40.0
		p.append(Vector2(0, y1))
		p.append(Vector2(9.0, y1 - 7.0))
		p.append(Vector2(9.0, y1 - 21.0))
		p.append(Vector2(0, y1 - 28.0))
	p.append(Vector2(0, g))
	return p

static func _meia_lua(p: PackedVector2Array, c: Vector2, r: float, a0: float, a1: float) -> void:
	for i in 13:
		var a := lerpf(a0, a1, i / 12.0)
		p.append(c + Vector2(cos(a), sin(a)) * r)

static func _espelha(p: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in range(p.size() - 1, -1, -1):
		o.append(Vector2(DW - p[i].x, p[i].y))
	return o

static func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		s += a.x * b.y - b.x * a.y
	return s * 0.5

## normal para dentro da aresta a -> b (ccw: o contorno gira no sentido anti-horário da conta)
static func _ndentro(a: Vector2, b: Vector2, ccw: bool) -> Vector2:
	var e := (b - a).normalized()
	return Vector2(-e.y, e.x) if ccw else Vector2(e.y, -e.x)

## contorno para dentro d, um ponto para cada ponto (os chanfros da malha)
static func _miter(p: PackedVector2Array, d: float) -> PackedVector2Array:
	var ccw := _area(p) > 0.0
	var n := p.size()
	var o := PackedVector2Array()
	for i in n:
		var n1 := _ndentro(p[(i - 1 + n) % n], p[i], ccw)
		var n2 := _ndentro(p[i], p[(i + 1) % n], ccw)
		o.append(p[i] + (n1 + n2) * (d / maxf(1.0 + n1.dot(n2), 0.2)))
	return o

## contorno para dentro d (pode juntar ou sumir dentes pequenos): o maior pedaço que sobra
static func _encolhe(p: PackedVector2Array, d: float) -> PackedVector2Array:
	var best := PackedVector2Array()
	var ba := 0.0
	for q in Geometry2D.offset_polygon(p, -d, Geometry2D.JOIN_MITER):
		var a := absf(_area(q))
		if a > ba:
			ba = a
			best = q
	return best

## mais pontos nas arestas compridas (o degradê de cor por ponto fica certo)
static func _sub(p: PackedVector2Array, maxl: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	var n := p.size()
	for i in n:
		var a := p[i]
		var b := p[(i + 1) % n]
		var k := maxi(1, ceili(a.distance_to(b) / maxl))
		for j in k:
			o.append(a.lerp(b, float(j) / k))
	return o

static func _ret(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])

static func _arred(r: Rect2, rad: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	var cs := [Vector2(r.end.x - rad, r.position.y + rad), r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad), r.position + Vector2(rad, rad)]
	for i in 4:
		for j in 7:
			var a: float = -PI * 0.5 + PI * 0.5 * i + PI * 0.5 * j / 6.0
			p.append((cs[i] as Vector2) + Vector2(cos(a), sin(a)) * rad)
	return p

static func _move(p: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var o := PackedVector2Array()
	for v in p:
		o.append(v + d)
	return o

# ---------------- cores ----------------
## cor na passada da cor, ou a da classe de material na da máscara (mesma transparência)
static func _k(c: Color, cls: int) -> Color:
	if not _m:
		return c
	var k: Color = MASC[cls]
	return Color(k.r, k.g, k.b, c.a)

## prata escovada: faixas claras e escuras na diagonal (r: o retângulo da peça)
static func _prata(v: Vector2, r := Rect2(0, 0, DW, DH)) -> Color:
	if _gp == null:
		_gp = Gradient.new()
		_gp.offsets = PackedFloat32Array([0.0, 0.2, 0.42, 0.6, 0.8, 1.0])
		_gp.colors = PackedColorArray([Color(0.97, 0.98, 1.0), Color(0.76, 0.78, 0.82), Color(0.5, 0.52, 0.57),
			Color(0.9, 0.91, 0.94), Color(0.6, 0.62, 0.67), Color(0.82, 0.83, 0.86)])
	var q := (v - r.position) / r.size
	return _gp.sample(clampf(q.y * 0.88 + q.x * 0.14, 0.0, 1.0))

static func _painel(v: Vector2) -> Color:
	return Color(0.118, 0.12, 0.135).lerp(Color(0.045, 0.045, 0.055), clampf(v.y / DH, 0.0, 1.0))

static func _vermelho(v: Vector2, x0: float, x1: float) -> Color:
	var t := clampf((v.x - x0) / maxf(1.0, x1 - x0) * 0.35 + v.y / DH * 0.65, 0.0, 1.0)
	return Color(0.84, 0.07, 0.08).lerp(Color(0.4, 0.015, 0.025), t)

# ---------------- desenho ----------------
static func _poly(ci: CanvasItem, p: PackedVector2Array, f: Callable, cls: int) -> void:
	if p.size() < 3:
		return
	var cs := PackedColorArray()
	for v in p:
		cs.append(_k(f.call(v), cls))
	ci.draw_polygon(p, cs)

static func _cheio(ci: CanvasItem, p: PackedVector2Array, c: Color, cls: int) -> void:
	if p.size() >= 3 and absf(_area(p)) > 0.25:      # lasca fina demais não vira triângulo
		ci.draw_colored_polygon(p, _k(c, cls))

## polígono cortado pelo contorno "clip" (só a parte de dentro)
static func _dentro(ci: CanvasItem, p: PackedVector2Array, clip: PackedVector2Array, c: Color, cls: int) -> void:
	for q in Geometry2D.intersect_polygons(p, clip):
		_cheio(ci, q, c, cls)

## texto em pixels de verdade (sem a escala do desenho: a letra sai nítida)
static func _texto(ci: CanvasItem, f: Font, pos: Vector2, txt: String, w: float, tam: int, c: Color, cls: int, contorno := 0, cc := Color.BLACK) -> void:
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var p := pos * _s
	if contorno > 0:
		ci.draw_string_outline(f, p, txt, HORIZONTAL_ALIGNMENT_CENTER, w * _s, int(tam * _s), int(contorno * _s), _k(cc, cls))
	ci.draw_string(f, p, txt, HORIZONTAL_ALIGNMENT_CENTER, w * _s, int(tam * _s), _k(c, cls))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(_s, _s))

## largura do texto nas unidades do desenho (medida no tamanho em que ele é desenhado)
static func _larg(f: Font, txt: String, tam: int) -> float:
	return f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tam * _s)).x / _s

## tamanho da letra para o texto caber na largura w
static func _cabe(f: Font, txt: String, tam: int, w: float) -> int:
	var lw := _larg(f, txt, tam)
	return tam if lw <= w else maxi(10, int(tam * w / lw))

## letras do cartão (guardadas: uma fonte criada só durante o desenho some antes do quadro sair e as letras viram
## blocos); a negrita espaçada tem uma por escala do desenho
static var _fts: Font
static var _fneg := {}
static var _logo: Texture2D

static func _fontes() -> Array:
	if _fts == null:
		_fts = Game.font_title
		if _fts == null:
			var anton: FontFile = load("res://assets/fonts/Anton-Regular.ttf")
			var fv := FontVariation.new()
			fv.base_font = anton
			fv.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.22, 1), Vector2.ZERO)
			var fbs: Array[Font] = [load("res://assets/fonts/Roboto.ttf")]
			anton.fallbacks = fbs
			_fts = fv
	var sp := roundi(3.0 * _s)
	if not _fneg.has(sp):
		var neg := FontVariation.new()
		neg.base_font = Game.font_body if Game.font_body else load("res://assets/fonts/Roboto.ttf")
		neg.variation_opentype = {"wght": 760}
		neg.spacing_glyph = sp
		_fneg[sp] = neg
	return [_fts, _fneg[sp]]

static func _desenha(ci: CanvasItem, modo: int, esc: float) -> void:
	_m = modo == 1
	_s = esc
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(esc, esc))
	if modo == 2:
		_verso(ci)
	else:
		_frente(ci)
	_m = false

## moldura (prata, sulco escuro, filete prateado) e o painel escuro com riscos; devolve o contorno do painel
static func _moldura(ci: CanvasItem, cont: PackedVector2Array, semente: int) -> PackedVector2Array:
	ci.draw_rect(Rect2(-4, -4, DW + 8, DH + 8), _k(Color(0.7, 0.71, 0.74), PRATA))    # fora do cartão: a cor da borda
	_poly(ci, _sub(cont, 18.0), func(v): return _prata(v), PRATA)
	_cheio(ci, _encolhe(cont, 10.0), Color(0.02, 0.02, 0.025), SULCO)
	_poly(ci, _sub(_encolhe(cont, 13.0), 18.0), func(v): return _prata(v).darkened(0.1), PRATA)
	var pain := _encolhe(cont, 15.5)
	_poly(ci, _sub(pain, 18.0), func(v): return _painel(v), ESCURO)
	if not _m:
		# riscos largos na diagonal e escovado fino
		var rng := RandomNumberGenerator.new()
		rng.seed = semente
		for i in 30:
			var x := rng.randf_range(-260.0, DW)
			var w := rng.randf_range(4.0, 52.0)
			var q := PackedVector2Array([Vector2(x + 250.0, 0), Vector2(x + 250.0 + w, 0), Vector2(x + w, DH), Vector2(x, DH)])
			var a := rng.randf_range(0.012, 0.045)
			_dentro(ci, q, pain, Color(1, 1, 1, a) if rng.randf() < 0.6 else Color(0, 0, 0, a * 2.2), ESCURO)
		for i in 140:
			var y := rng.randf_range(0.0, DH)
			var x0 := rng.randf_range(0.0, DW * 0.8)
			var q := _ret(Rect2(x0, y, rng.randf_range(60.0, 400.0), rng.randf_range(0.6, 1.6)))
			_dentro(ci, q, pain, Color(1, 1, 1, rng.randf_range(0.015, 0.04)), ESCURO)
	return pain

## faixas inclinadas (/) lado a lado
static func _listras(ci: CanvasItem, pos: Vector2, n: int, alto: float, larg: float, passo: float, c: Color, cls: int) -> void:
	for i in n:
		var x := pos.x + i * passo
		var q := PackedVector2Array([Vector2(x, pos.y + alto), Vector2(x + alto * 0.8, pos.y), Vector2(x + alto * 0.8 + larg, pos.y), Vector2(x + larg, pos.y + alto)])
		_cheio(ci, q, c, cls)

## divisa vermelha no canto cortado de cima à esquerda (sx = -1: espelhada, canto de cima à direita)
static func _divisa(ci: CanvasItem, espelho: bool) -> void:
	var pts := [Vector2(22, 156), Vector2(22, 66), Vector2(66, 22), Vector2(178, 22), Vector2(168, 32), Vector2(70, 32), Vector2(32, 70), Vector2(32, 146)]
	var q := PackedVector2Array()
	for v in pts:
		q.append(Vector2(DW - v.x, v.y) if espelho else v)
	_poly(ci, q, func(v): return Color(1.0, 0.22, 0.16).lerp(Color(0.62, 0.03, 0.03), clampf(v.y / 160.0, 0.0, 1.0)), VERMELHO)

static func _canhoto(ci: CanvasItem, pain: PackedVector2Array, x0: float, x1: float, semente: int) -> void:
	for q in Geometry2D.intersect_polygons(pain, _ret(Rect2(x0, -20.0, x1 - x0, DH + 40.0))):
		_poly(ci, _sub(q, 22.0), func(v): return _vermelho(v, x0, x1), VERMELHO)
		if not _m:
			# trama fina na diagonal (as duas direções)
			var k := -DH
			while k < DW:
				_dentro(ci, PackedVector2Array([Vector2(k, 0), Vector2(k + 1.4, 0), Vector2(k + 1.4 + DH, DH), Vector2(k + DH, DH)]), q, Color(0, 0, 0, 0.2), VERMELHO)
				_dentro(ci, PackedVector2Array([Vector2(k + DH, 0), Vector2(k + DH + 1.4, 0), Vector2(k + 1.4, DH), Vector2(k, DH)]), q, Color(0, 0, 0, 0.14), VERMELHO)
				k += 7.0
			var rng := RandomNumberGenerator.new()
			rng.seed = semente
			for i in 18:
				var c := Vector2(rng.randf_range(x0, x1), rng.randf_range(0.0, DH))
				_dentro(ci, _ret(Rect2(c, Vector2(rng.randf_range(10.0, 60.0), rng.randf_range(1.0, 3.0)))), q, Color(1, 0.6, 0.55, 0.08), VERMELHO)
		var fil := _encolhe(q, 9.0)
		if fil.size() > 2:
			fil.append(fil[0])
			ci.draw_polyline(fil, _k(Color(0.28, 0.0, 0.02, 0.9), VERMELHO), 2.0, true)

static func _picote(ci: CanvasItem, x: float) -> void:
	var y := 36.0
	while y < DH - 40.0:
		ci.draw_rect(Rect2(x - 2.5, y, 5.0, 10.0), _k(Color(0.015, 0.015, 0.02), SULCO))
		ci.draw_rect(Rect2(x + 2.5, y + 1.0, 1.0, 8.0), _k(Color(0.6, 0.61, 0.65, 0.5), PRATA))
		y += 17.0

## seta curva em volta de c (raio r), de a0 até a ponta em a1 (radianos; crescendo = sentido horário na tela)
static func _seta(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, w0: float, w1: float, cab: float, cabw: float,
		cf: Color, cd: Color, cc: Color, cls: int) -> void:
	var ah := a1 - cab / r
	var n := 28
	var pf := PackedVector2Array()
	var kf := PackedColorArray()
	var pd := PackedVector2Array()
	var kd := PackedColorArray()
	for i in n + 1:
		var t := float(i) / n
		var a := lerpf(a0, ah, t)
		var w := lerpf(w0, w1, smoothstep(0.0, 1.0, t))
		var d := Vector2(cos(a), sin(a))
		pf.append(c + d * (r + w * 0.5))
		kf.append(cc.lerp(cf, minf(1.0, t * 1.5)))
		pd.append(c + d * (r - w * 0.5))
		kd.append(cc.lerp(cd, minf(1.0, t * 1.5)))
	var p := PackedVector2Array(pf)
	var ks := PackedColorArray(kf)
	var dh := Vector2(cos(ah), sin(ah))
	p.append(c + dh * (r + cabw * 0.5))
	ks.append(cf)
	p.append(c + Vector2(cos(a1), sin(a1)) * r)
	ks.append(cf.lerp(Color.WHITE, 0.2))
	p.append(c + dh * (r - cabw * 0.5))
	ks.append(cd)
	pd.reverse()
	kd.reverse()
	p.append_array(pd)
	ks.append_array(kd)
	if not _m:
		ci.draw_colored_polygon(_move(p, Vector2(5, 7)), Color(0, 0, 0, 0.55))
	for i in ks.size():
		ks[i] = _k(ks[i], cls)
	ci.draw_polygon(p, ks)

## documento com a pessoa e as duas setas girando em volta (centro c)
static func _emblema(ci: CanvasItem, c: Vector2) -> void:
	if not _m:
		for i in 12:
			ci.draw_circle(c, 158.0 - i * 9.0, Color(0.9, 0.04, 0.04, 0.016))
	ci.draw_circle(c, 124.0, _k(Color(0.035, 0.035, 0.042), ESCURO))
	var vm := Color(0.78, 0.06, 0.07)
	ci.draw_arc(c, 129.0, deg_to_rad(148.0), deg_to_rad(196.0), 24, _k(vm, VERMELHO), 3.0, true)
	ci.draw_arc(c, 129.0, deg_to_rad(328.0), deg_to_rad(376.0), 24, _k(vm, VERMELHO), 3.0, true)
	ci.draw_arc(c, 136.0, deg_to_rad(160.0), deg_to_rad(184.0), 12, _k(Color(0.6, 0.61, 0.65, 0.7), PRATA), 2.0, true)
	ci.draw_arc(c, 136.0, deg_to_rad(340.0), deg_to_rad(364.0), 12, _k(Color(0.6, 0.61, 0.65, 0.7), PRATA), 2.0, true)
	# seta vermelha por cima (da esquerda para a direita), atrás do documento
	_seta(ci, c, 110.0, deg_to_rad(192.0), deg_to_rad(322.0), 4.0, 25.0, 44.0, 58.0,
		Color(1.0, 0.27, 0.22), Color(0.72, 0.04, 0.05), Color(0.34, 0.02, 0.02), VERMELHO)
	# documento
	var rc := Rect2(c - Vector2(92, 62), Vector2(184, 124))
	if not _m:
		ci.draw_colored_polygon(_move(_arred(rc, 16.0), Vector2(6, 9)), Color(0, 0, 0, 0.6))
	_poly(ci, _arred(rc, 16.0), func(v): return _prata(v, rc), PRATA)
	var ri := rc.grow(-9.0)
	_poly(ci, _arred(ri, 9.0), func(v): return Color(0.1, 0.105, 0.12).lerp(Color(0.03, 0.03, 0.036), (v.y - ri.position.y) / ri.size.y), ESCURO)
	var pc := Vector2(ri.position.x + 44.0, ri.position.y + 44.0)
	var pr := Rect2(ri.position, Vector2(90, ri.size.y))
	_poly(ci, _circ(pc, 18.0, 24), func(v): return _prata(v, pr), PRATA)
	var bust := PackedVector2Array()
	var bc := Vector2(pc.x, ri.end.y - 3.0)
	for i in 17:
		var a := PI + PI * i / 16.0
		bust.append(bc + Vector2(cos(a) * 33.0, sin(a) * 36.0))
	_poly(ci, bust, func(v): return _prata(v, pr), PRATA)
	var lx := ri.position.x + 84.0
	for i in 3:
		var lr := Rect2(lx, ri.position.y + 26.0 + i * 20.0, [64.0, 56.0, 40.0][i], 10.0)
		_poly(ci, _arred(lr, 5.0), func(v): return _prata(v, Rect2(lx, ri.position.y + 20.0, 64.0, 66.0)), PRATA)
	# seta prateada por baixo (da direita para a esquerda), na frente do documento
	_seta(ci, c, 110.0, deg_to_rad(12.0), deg_to_rad(142.0), 4.0, 25.0, 44.0, 58.0,
		Color(0.98, 0.99, 1.0), Color(0.55, 0.57, 0.62), Color(0.3, 0.31, 0.34), PRATA)

static func _circ(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p

static func _frente(ci: CanvasItem) -> void:
	var fs := _fontes()
	var ft: Font = fs[0]
	var fb: Font = fs[1]
	var pain := _moldura(ci, contorno(), 41)
	# brilho de cima
	if not _m:
		for q in Geometry2D.intersect_polygons(pain, _ret(Rect2(0, 0, DW, DH * 0.45))):
			var cs := PackedColorArray()
			for v in q:
				cs.append(Color(1, 1, 1, 0.07 * (1.0 - clampf(v.y / (DH * 0.45), 0.0, 1.0))))
			ci.draw_polygon(q, cs)
	_canhoto(ci, pain, PICOTE + 6.0, DW, 5)
	_picote(ci, PICOTE)
	# código de barras deitado no canhoto
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var y := 128.0
	while y < 382.0:
		var h: float = [2.0, 3.0, 5.0, 8.0][rng.randi() % 4]
		if not _m:
			ci.draw_rect(Rect2(874.0, y + 2.0, 92.0, h), Color(0, 0, 0, 0.5))
		ci.draw_rect(Rect2(872.0, y, 92.0, h), _k(Color(0.93, 0.94, 0.96), PRATA))
		y += h + [2.0, 3.0, 5.0][rng.randi() % 3]
	if not _m:
		var tw := _larg(fb, "DEADZONE", 20) * _s
		ci.draw_set_transform(Vector2(840.0, 256.0) * _s, -PI * 0.5, Vector2.ONE)
		ci.draw_string(fb, Vector2(-tw * 0.5, 7.0 * _s), "DEADZONE", HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * _s), Color(0.12, 0.0, 0.0, 0.55))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(_s, _s))
	# detalhes da moldura: divisa vermelha, listras, filetes
	_divisa(ci, false)
	var vm := Color(0.92, 0.1, 0.1)
	_listras(ci, Vector2(648, 24), 6, 13.0, 10.0, 18.0, vm, VERMELHO)
	_listras(ci, Vector2(46, 475), 6, 13.0, 10.0, 18.0, vm, VERMELHO)
	_poly(ci, PackedVector2Array([Vector2(330, 16), Vector2(612, 16), Vector2(600, 27), Vector2(342, 27)]), func(v): return _prata(v, Rect2(330, 14, 282, 14)), PRATA)
	_poly(ci, PackedVector2Array([Vector2(250, 496), Vector2(540, 496), Vector2(528, 485), Vector2(262, 485)]), func(v): return _prata(v, Rect2(250, 484, 290, 14)), PRATA)
	ci.draw_polyline(PackedVector2Array([Vector2(626, 44), Vector2(770, 44), Vector2(784, 58), Vector2(784, 454), Vector2(770, 468), Vector2(570, 468)]), _k(Color(0.9, 0.08, 0.08), VERMELHO), 3.0, true)
	ci.draw_polyline(PackedVector2Array([Vector2(230, 468), Vector2(58, 468), Vector2(40, 450), Vector2(40, 352)]), _k(Color(0.62, 0.63, 0.67), PRATA), 2.5, true)
	_emblema(ci, Vector2(190, 258))
	# textos
	var linhas := Game.t(FRENTE).split("\n")
	var l1 := linhas[0].strip_edges()
	var l2 := linhas[1].strip_edges() if linhas.size() > 1 else ""
	var x0 := 336.0
	var lw := 432.0
	var s1 := _cabe(ft, l1, 62, lw)
	var s2 := _cabe(ft, l2, 100, lw)
	if not _m:
		_texto(ci, ft, Vector2(x0 + 3.0, 196.0 + 4.0), l1, lw, s1, Color(0, 0, 0, 0.75), ESCURO, 4, Color(0, 0, 0, 0.75))
		for i in range(6, 0, -1):
			_texto(ci, ft, Vector2(x0 + i * 0.8, 306.0 + i * 0.95), l2, lw, s2, Color(0.3, 0.01, 0.02).lerp(Color(0.12, 0.0, 0.0), i / 6.0), VERMELHO)
	_texto(ci, ft, Vector2(x0, 196.0), l1, lw, s1, Color(0.9, 0.91, 0.94), PRATA, 3, Color(0.3, 0.31, 0.35))
	_texto(ci, ft, Vector2(x0, 306.0), l2, lw, s2, Color(0.97, 0.13, 0.11), VERMELHO, 3, Color(0.24, 0.0, 0.01))
	var fr := Game.t(FRASE)
	var s3 := _cabe(fb, fr, 22, lw - 90.0)
	var fw := _larg(fb, fr, s3)
	var cx := x0 + lw * 0.5
	var ly := 345.0
	var lc := _k(Color(0.72, 0.73, 0.77, 0.85), PRATA)
	ci.draw_line(Vector2(x0 + 8.0, ly - 7.0), Vector2(cx - fw * 0.5 - 14.0, ly - 7.0), lc, 2.0, true)
	ci.draw_line(Vector2(cx + fw * 0.5 + 14.0, ly - 7.0), Vector2(x0 + lw - 8.0, ly - 7.0), lc, 2.0, true)
	_texto(ci, fb, Vector2(x0, ly), fr, lw, s3, Color(0.86, 0.87, 0.9), PRATA)

static func _verso(ci: CanvasItem) -> void:
	var fs := _fontes()
	var fb: Font = fs[1]
	var pain := _moldura(ci, _espelha(contorno()), 77)
	var px := DW - PICOTE
	_canhoto(ci, pain, 0.0, px - 6.0, 13)
	_picote(ci, px)
	_divisa(ci, true)
	var vm := Color(0.92, 0.1, 0.1)
	_listras(ci, Vector2(830, 475), 6, 13.0, 10.0, 18.0, vm, VERMELHO)
	var cx := (px + DW - 16.0) * 0.5
	if _logo == null and ResourceLoader.exists(DZUI.LOGO):
		_logo = load(DZUI.LOGO)         # guardado: solto, sumiria antes do quadro sair (vira um retângulo branco)
	if _logo:
		var lg := _logo
		var w := 430.0
		var h := w * lg.get_height() / maxf(1.0, lg.get_width())
		ci.draw_texture_rect(lg, Rect2(cx - w * 0.5, 228.0 - h * 0.5 - 20.0, w, h), false)
	_poly(ci, PackedVector2Array([Vector2(cx - 190, 300), Vector2(cx + 200, 300), Vector2(cx + 190, 310), Vector2(cx - 200, 310)]), func(v): return Color(0.95, 0.12, 0.1).lerp(Color(0.6, 0.03, 0.03), (v.x - cx + 200.0) / 400.0), VERMELHO)
	var nm := Game.t(NOME)
	_texto(ci, fb, Vector2(cx - 220.0, 350.0), nm, 440.0, _cabe(fb, nm, 22, 430.0), Color(0.8, 0.81, 0.85), PRATA)
