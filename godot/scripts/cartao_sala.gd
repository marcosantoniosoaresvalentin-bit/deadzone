extends RefCounted
## CARTÃO CRIAR SALA: o cartão 3D (um ingresso preto de fibra de carbono com moldura de ouro e detalhes vermelhos),
## feito todo em código, no estilo da referência do usuário (sem usar a imagem dele): à esquerda uma casinha de ouro
## com três pessoas dentro e um anel de ouro em órbita (um cometa de luz corre pelo anel e some atrás da casa); em
## cima do título uma coroa; "CARTÃO" prateado e "CRIAR SALA" dourado numa caixa com borda de ouro; a frase embaixo
## entre traços vermelhos; a engrenagem num recorte no canto de cima, "+" e pessoas num recorte vermelho embaixo e o
## canhoto com código de barras, separado por um picote. Os textos vêm da tradução (Game.t).
## Mesma API de cartao_nome.gd (nome(), icone(), modelo(host), texturas(host), malha(), contorno(), W, H...): a
## integração troca um pelo outro conforme o tipo do cartão.
## A frente é desenhada uma vez numa SubViewport 2D (no dobro do tamanho e reduzida: bordas lisas) e vira textura;
## outras passadas desenham a máscara do material (R metal, G aspereza, B onde o brilho passa), o relevo (vira mapa de
## normais: o ouro tem bisel de verdade e brilha conforme o cartão gira) e os efeitos (R o anel que aparece, G o halo
## que pulsa). A malha é o contorno do ingresso extrudado com chanfro (bordas de ouro); o verso tem o logo do jogo.
## Ícones (inventário, loja, presentes): res://assets/ui/cartao_sala_<língua>.png, feitos por
## tools/icone_cartao.gd --tipo=sala.

const LG := preload("res://scripts/lang.gd")

const W := 1.6               # largura do cartão (m); o desenho tem 1024 x 512 unidades (1 unidade = 1,5625 mm)
const H := 0.8
const T := 0.034             # espessura
const BEV := 0.0055          # chanfro das bordas (m)
const DW := 1024.0
const DH := 512.0
const PICOTE := 896.0        # x do picote que separa o canhoto
const NOME := "CARTÃO CRIAR SALA"
const LINHA1 := "CARTÃO"                    # a linha prateada de cima
const LINHA2 := "CRIAR SALA"                # a linha dourada grande, dentro da caixa
const FRENTE := "CARTÃO\nCRIAR SALA"        # (as duas linhas, só para ler: a tradução é de LINHA1 e LINHA2)
const FRASE := "CRIE SUA SALA PERSONALIZADA\nE JOGUE DO SEU JEITO!"

# classes de material da máscara: R metal, G aspereza, B quanto o brilho que passa acende
const ESCURO := 0
const OURO := 1
const PRATA := 2
const VERMELHO := 3
const SULCO := 4
const BRANCO := 5
const MASC := [Color(0.0, 0.36, 0.28), Color(1.0, 0.17, 1.0), Color(1.0, 0.2, 0.9), Color(0.55, 0.24, 0.65),
	Color(0.1, 0.75, 0.0), Color(0.0, 0.32, 0.5)]
# altura de cada classe no relevo (o relevo vira o mapa de normais)
const ALT := [0.4, 0.62, 0.6, 0.5, 0.3, 0.56]
const LUZ := Vector2(-0.42, -0.91)          # de onde vem a luz pintada nos biséis (em cima, um pouco à esquerda)

# o anel em órbita da casa (unidades do desenho): centro, raios e giro (o shader usa os mesmos números)
const ANEL_C := Vector2(212, 318)
const ANEL_R := Vector2(172, 50)
const ANEL_A := -0.2

const SHADER_FRENTE := """
shader_type spatial;
uniform sampler2D cor : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D masc : filter_linear_mipmap, repeat_disable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D fx : filter_linear_mipmap, repeat_disable;
uniform float pronto = 0.0;
uniform float vel = 0.22;
uniform float t_fixo = -1.0;       // >= 0: tempo parado (ícones)
varying vec3 vt;
varying vec3 vb;
void vertex() {
	// eixos do desenho na vista: x do cartão (u) e y do cartão (v para cima)
	vt = (MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
	vb = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}
float estrela(vec2 d, float r) {
	d = abs(d);
	float x = smoothstep(r, 0.0, d.x) * smoothstep(r * 0.07, 0.0, d.y);
	float y = smoothstep(r, 0.0, d.y) * smoothstep(r * 0.07, 0.0, d.x);
	return x + y + smoothstep(r * 0.3, 0.0, length(d)) * 1.5;
}
void fragment() {
	float tm = t_fixo >= 0.0 ? t_fixo : TIME;
	vec3 c = mix(vec3(0.06, 0.06, 0.065), texture(cor, UV).rgb, pronto);
	vec3 m = mix(vec3(0.3, 0.45, 0.0), texture(masc, UV).rgb, pronto);
	vec3 f = texture(fx, UV).rgb * pronto;
	ALBEDO = c;
	METALLIC = m.r;
	ROUGHNESS = max(m.g, 0.06);
	SPECULAR = mix(0.26, 0.5, clamp(m.r * 2.0, 0.0, 1.0));   // o preto reflete pouco (não fica cinza com o céu)
	vec3 n = texture(nrm, UV).rgb * 2.0 - 1.0;
	n = normalize(mix(vec3(0.0, 0.0, 1.0), n, pronto));
	NORMAL = normalize(normalize(vt) * n.x + normalize(vb) * n.y + NORMAL * n.z);
	// faixa de brilho passando na diagonal (de cima à esquerda para baixo à direita)
	float d = UV.x * 0.8 + UV.y * 0.35;
	float s = fract(tm * vel) * 2.4 - 0.6;
	float b = smoothstep(0.11, 0.0, abs(d - s)) * m.b * pronto;
	vec3 e = (c + vec3(0.35)) * b * 0.85;
	// anel em órbita: um cometa de luz corre pelo anel (f.r: só onde o anel aparece, então some atrás da casa)
	vec2 p = UV * vec2(1024.0, 512.0) - vec2(212.0, 318.0);
	float ca = cos(0.2);
	float sa = sin(0.2);
	p = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca) / vec2(172.0, 50.0);
	float ang = atan(p.y, p.x) / 6.2831853;
	float k = fract(ang + tm * 0.3);       // 0 na cabeça do cometa, que anda para t menor (na frente: para a direita)
	float cometa = pow(1.0 - k, 9.0) * 3.0 + pow(1.0 - k, 2.5) * 0.5;
	e += vec3(1.0, 0.78, 0.32) * f.r * (0.5 + cometa);
	// halo dourado que pulsa devagar
	e += vec3(1.0, 0.6, 0.14) * f.g * (0.24 + 0.12 * sin(tm * 2.2));
	// estrelinhas que piscam (ponta da coroa, telhado, canto da caixa, ponta do anel)
	vec2 q = UV * vec2(1024.0, 512.0);
	float st = estrela(q - vec2(600.0, 46.0), 26.0) * pow(max(0.0, sin(tm * 1.1)), 6.0);
	st += estrela(q - vec2(212.0, 124.0), 30.0) * pow(max(0.0, sin(tm * 1.1 + 2.1)), 6.0);
	st += estrela(q - vec2(830.0, 176.0), 24.0) * pow(max(0.0, sin(tm * 1.1 + 4.2)), 6.0);
	st += estrela(q - vec2(52.0, 352.0), 22.0) * pow(max(0.0, sin(tm * 0.9 + 1.0)), 6.0);
	e += vec3(1.0, 0.92, 0.7) * st * pronto;
	EMISSION = e;
}
"""

static var _malha: ArrayMesh
static var _tex := {}        # língua -> {"cor", "masc", "nrm", "fx", "verso"}
static var _fazendo := {}
static var _sf: Shader
static var _modo := 0        # passada: 0 cor, 1 máscara, 2 relevo, 3 verso, 4 efeitos
static var _s := 1.0         # escala do desenho (2 = o dobro, reduzido depois)
static var _go: Gradient     # ouro
static var _gp: Gradient     # prata (cromo)
static var _carbono: ImageTexture

## nome do item na língua do jogo
static func nome() -> String:
	return Game.t(NOME)

## ícone do cartão na língua do jogo (sem o da língua: o em inglês; sem nenhum: o português)
static func icone() -> String:
	for c in [LG.atual, "en", "pt"]:
		var p := "res://assets/ui/cartao_sala_%s.png" % c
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
	var bm := StandardMaterial3D.new()          # bordas e chanfros: ouro de verdade
	bm.albedo_color = Color(1.0, 0.77, 0.34)
	bm.metallic = 1.0
	bm.roughness = 0.2
	var vm := StandardMaterial3D.new()
	vm.albedo_color = Color(0.08, 0.08, 0.09)
	vm.metallic = 0.5
	vm.roughness = 0.38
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
	fm.set_shader_parameter("cor", t.get("cor"))
	fm.set_shader_parameter("masc", t.get("masc"))
	fm.set_shader_parameter("nrm", t.get("nrm"))
	fm.set_shader_parameter("fx", t.get("fx"))
	fm.set_shader_parameter("pronto", 1.0)
	vm.albedo_texture = t.get("verso")
	vm.albedo_color = Color.WHITE

## texturas da frente (cor, máscara, normais e efeitos) e do verso na língua do jogo: desenhadas uma vez (a primeira
## leva 2 quadros)
static func texturas(host: Node) -> Dictionary:
	var k := LG.atual
	while _fazendo.get(k, false):
		if not is_instance_valid(host) or not host.is_inside_tree():
			return {}
		await host.get_tree().process_frame
	if _tex.has(k):
		return _tex[k]
	if not is_instance_valid(host) or not host.is_inside_tree():
		return {}
	var tree := host.get_tree()
	_fazendo[k] = true
	# [nome, largura da SubViewport, passada]
	var passes := [["cor", 2048, 0], ["masc", 1024, 1], ["nrm", 2048, 2], ["fx", 1024, 4], ["verso", 1024, 3]]
	var vps: Array[SubViewport] = []
	for p in passes:
		var vp := SubViewport.new()
		vp.size = Vector2i(int(p[1]), int(p[1]) >> 1)
		vp.disable_3d = true
		vp.transparent_bg = false
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var modo: int = p[2]
		var esc := float(p[1]) / DW
		var n := Node2D.new()
		n.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED       # a trama do carbono se repete
		n.draw.connect(func(): _desenha(n, modo, esc))
		vp.add_child(n)
		if modo == 0 or modo == 3:
			_textos_degrade(vp, modo, esc)
		# na raiz da árvore: dentro de um SubViewportContainer (a vitrine do inventário) a SubViewport seria esticada
		# para o tamanho dele e o desenho sairia ampliado e cortado
		tree.root.add_child.call_deferred(vp)
		vps.append(vp)
	await RenderingServer.frame_post_draw
	await tree.process_frame
	await RenderingServer.frame_post_draw
	var out := {}
	for i in passes.size():
		if not is_instance_valid(vps[i]):
			continue
		var img: Image = vps[i].get_texture().get_image()
		vps[i].queue_free()
		if img == null or img.is_empty():
			continue
		img.convert(Image.FORMAT_RGB8)
		img.shrink_x2()                       # desenhado no dobro: bordas lisas
		if String(passes[i][0]) == "nrm":
			img.bump_map_to_normal_map(9.0)   # relevo (cinza) -> normais (RGBA8)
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
	# 1: chanfros e lados (ouro)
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
## (grandes em cima à esquerda e embaixo à direita), meia-lua do picote em cima e embaixo, dentes redondos no canhoto
## (em cima, à direita) e no meio do lado esquerdo
static func contorno() -> PackedVector2Array:
	var p := PackedVector2Array()
	var g := 56.0
	var s := 20.0
	p.append(Vector2(g, 0))
	_meia_lua(p, Vector2(PICOTE, 0), 13.0, PI, 0.0)
	p.append(Vector2(DW - s, 0))
	p.append(Vector2(DW, s))
	for i in 4:
		_dente(p, Vector2(DW, 74.0 + i * 44.0), 11.0, false)
	p.append(Vector2(DW, DH - g))
	p.append(Vector2(DW - g, DH))
	_meia_lua(p, Vector2(PICOTE, DH), 13.0, 0.0, -PI)
	p.append(Vector2(s, DH))
	p.append(Vector2(0, DH - s))
	for i in 3:
		_dente(p, Vector2(0, 318.0 - i * 44.0), 11.0, true)
	p.append(Vector2(0, g))
	return p

static func _meia_lua(p: PackedVector2Array, c: Vector2, r: float, a0: float, a1: float) -> void:
	for i in 13:
		var a := lerpf(a0, a1, i / 12.0)
		p.append(c + Vector2(cos(a), sin(a)) * r)

## dente redondo (meia-lua para dentro) na borda: no lado esquerdo o contorno sobe, no direito desce
static func _dente(p: PackedVector2Array, c: Vector2, r: float, esquerdo: bool) -> void:
	var a0 := PI * 0.5 if esquerdo else -PI * 0.5
	for i in 11:
		var a := a0 - PI * i / 10.0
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

## contorno para dentro d (d < 0: para fora), um ponto para cada ponto (os chanfros da malha e os biséis)
static func _miter(p: PackedVector2Array, d: float) -> PackedVector2Array:
	var ccw := _area(p) > 0.0
	var n := p.size()
	var o := PackedVector2Array()
	for i in n:
		var n1 := _ndentro(p[(i - 1 + n) % n], p[i], ccw)
		var n2 := _ndentro(p[i], p[(i + 1) % n], ccw)
		o.append(p[i] + (n1 + n2) * (d / maxf(1.0 + n1.dot(n2), 0.2)))
	return o

## contorno para dentro d (d < 0: para fora; pode juntar ou sumir dentes pequenos): o maior pedaço que sobra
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

static func _move(p: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var o := PackedVector2Array()
	for v in p:
		o.append(v + d)
	return o

static func _circ(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p

# ---------------- cores ----------------
## cor na passada da cor; na da máscara a da classe de material; no relevo a altura da classe (mesma transparência);
## nos efeitos, nada (preto)
static func _k(c: Color, cls: int) -> Color:
	match _modo:
		1:
			var m: Color = MASC[cls]
			return Color(m.r, m.g, m.b, c.a)
		2:
			var h: float = ALT[cls]
			return Color(h, h, h, c.a)
		4:
			return Color(0, 0, 0, c.a)
	return c

static func _cor() -> bool:
	return _modo == 0 or _modo == 3

## ouro polido: faixas claras e escuras quase na horizontal (r: o retângulo da peça)
static func _ouro(v: Vector2, r := Rect2(0, 0, DW, DH)) -> Color:
	if _go == null:
		_go = Gradient.new()
		_go.offsets = PackedFloat32Array([0.0, 0.2, 0.44, 0.53, 0.64, 0.86, 1.0])
		_go.colors = PackedColorArray([Color(1.0, 0.97, 0.76), Color(1.0, 0.86, 0.38), Color(0.98, 0.68, 0.14),
			Color(0.8, 0.47, 0.05), Color(0.95, 0.64, 0.13), Color(1.0, 0.81, 0.31), Color(0.86, 0.55, 0.09)])
	var q := (v - r.position) / r.size
	return _go.sample(clampf(q.y * 0.86 + q.x * 0.14, 0.0, 1.0))

## prata cromada (o "CARTÃO"): branco em cima, uma linha escura no meio (o horizonte refletido) e clara embaixo
static func _prata(v: Vector2, r := Rect2(0, 0, DW, DH)) -> Color:
	if _gp == null:
		_gp = Gradient.new()
		_gp.offsets = PackedFloat32Array([0.0, 0.38, 0.5, 0.57, 0.8, 1.0])
		_gp.colors = PackedColorArray([Color(1.0, 1.0, 1.0), Color(0.86, 0.87, 0.9), Color(0.47, 0.49, 0.55),
			Color(0.66, 0.68, 0.73), Color(0.9, 0.91, 0.94), Color(0.78, 0.79, 0.83)])
	var q := (v - r.position) / r.size
	return _gp.sample(clampf(q.y * 0.9 + q.x * 0.1, 0.0, 1.0))

static func _vermelho(v: Vector2, r: Rect2) -> Color:
	var q := (v - r.position) / r.size
	return Color(1.0, 0.17, 0.13).lerp(Color(0.52, 0.01, 0.03), clampf(q.y * 0.7 + q.x * 0.3, 0.0, 1.0))

static func _branco(v: Vector2, r: Rect2) -> Color:
	var q := (v - r.position) / r.size
	return Color(1.0, 1.0, 1.0).lerp(Color(0.74, 0.75, 0.8), clampf(q.y, 0.0, 1.0))

# ---------------- desenho ----------------
static func _poly(ci: CanvasItem, p: PackedVector2Array, f: Callable, cls: int) -> void:
	if p.size() < 3 or absf(_area(p)) < 0.25:
		return
	var cs := PackedColorArray()
	for v in p:
		var c: Color = f.call(v)
		cs.append(_k(c, cls))
	ci.draw_polygon(p, cs)

static func _cheio(ci: CanvasItem, p: PackedVector2Array, c: Color, cls: int) -> void:
	if p.size() >= 3 and absf(_area(p)) > 0.25:      # lasca fina demais não vira triângulo
		ci.draw_colored_polygon(p, _k(c, cls))

## polígono cortado pelo contorno "clip" (só a parte de dentro)
static func _dentro(ci: CanvasItem, p: PackedVector2Array, clip: PackedVector2Array, c: Color, cls: int) -> void:
	for q in Geometry2D.intersect_polygons(p, clip):
		_cheio(ci, q, c, cls)

## quadrilátero com uma cor por ponto (pula os que viraram lasca)
static func _quad(ci: CanvasItem, q: PackedVector2Array, cs: PackedColorArray) -> void:
	if absf(_area(q)) > 0.05:
		ci.draw_primitive(q, cs, PackedVector2Array())   # dois triângulos, sem triangular (não falha se cruzar)

## bisel por dentro do contorno p (fechado), largura larg: cada aresta vira um quadrilátero, claro onde ela olha para a
## luz e escuro do outro lado; no relevo, uma rampa de h0 (na borda) até h1. buraco: p é o contorno de um buraco (o
## bisel fica do lado de fora dele e desce para dentro do buraco)
static func _bisel(ci: CanvasItem, p: PackedVector2Array, larg: float, claro: Color, escuro: Color, h0: float, h1: float, buraco := false) -> void:
	if p.size() < 3 or _modo == 1 or _modo == 4:
		return
	var ccw := _area(p) > 0.0
	var q := _miter(p, -larg if buraco else larg)
	var n := p.size()
	for i in n:
		var j := (i + 1) % n
		var no := _ndentro(p[i], p[j], ccw)          # o bisel do buraco olha para dentro dele
		if not buraco:
			no = -no                                # o da peça olha para fora
		var quad := PackedVector2Array([p[i], p[j], q[j], q[i]])
		if _modo == 2:
			var a := Color(h0, h0, h0)
			var b := Color(h1, h1, h1)
			_quad(ci, quad, PackedColorArray([a, a, b, b]))
		else:
			var f := smoothstep(0.08, 0.92, no.dot(LUZ) * 0.5 + 0.5)
			var c := escuro.lerp(claro, f)
			var c2 := c.lerp(escuro, 0.18)
			_quad(ci, quad, PackedColorArray([c, c, c2, c2]))

## peça de ouro com bisel: degradê de ouro, bisel em volta e (no relevo) rampa até o alto
static func _peca_ouro(ci: CanvasItem, p: PackedVector2Array, r: Rect2, larg := 3.5, cls := OURO) -> void:
	_poly(ci, _sub(p, 16.0), func(v: Vector2) -> Color: return _ouro(v, r), cls)
	if _modo == 2:
		_cheio(ci, _encolhe(p, larg), Color(0.86, 0.86, 0.86), cls)
		_bisel(ci, p, larg, Color.WHITE, Color.BLACK, ALT[cls], 0.86)
	else:
		_bisel(ci, p, larg, Color(1.0, 0.98, 0.82), Color(0.42, 0.21, 0.02), 0.0, 0.0)

## linha (aberta) de largura w com a cor da classe; f dá a cor de cada ponto na passada da cor
static func _linha(ci: CanvasItem, pts: PackedVector2Array, w: float, f: Callable, cls: int) -> void:
	var cs := PackedColorArray()
	for v in pts:
		var c: Color = f.call(v)
		cs.append(_k(c, cls))
	ci.draw_polyline_colors(pts, cs, w, true)

## faixas inclinadas (/) lado a lado
static func _listras(ci: CanvasItem, pos: Vector2, n: int, alto: float, larg: float, passo: float, c: Color, cls: int) -> void:
	for i in n:
		var x := pos.x + i * passo
		var q := PackedVector2Array([Vector2(x, pos.y + alto), Vector2(x + alto * 0.8, pos.y), Vector2(x + alto * 0.8 + larg, pos.y), Vector2(x + larg, pos.y + alto)])
		_cheio(ci, q, c, cls)

# ---------------- letras ----------------
## letras do cartão (guardadas: uma fonte criada só durante o desenho some antes do quadro sair e as letras viram
## blocos): Roboto bem negrita (900) nos títulos e 800 com espaço entre as letras na frase (uma por escala do desenho)
static var _ftit: Font
static var _ffra := {}
static var _logo: Texture2D

static func _fontes() -> Array:
	var rob: Font = Game.font_body if Game.font_body else load("res://assets/fonts/Roboto.ttf")
	var wght := TextServerManager.get_primary_interface().name_to_tag("wght")
	if _ftit == null:
		var ft := FontVariation.new()
		ft.base_font = rob
		ft.variation_opentype = {wght: 900}
		_ftit = ft
	var sp := roundi(1.6 * _s)
	if not _ffra.has(sp):
		var fr := FontVariation.new()
		fr.base_font = rob
		fr.variation_opentype = {wght: 800}
		fr.spacing_glyph = sp
		_ffra[sp] = fr
	return [_ftit, _ffra[sp]]

## largura do texto nas unidades do desenho (medida no tamanho em que ele é desenhado)
static func _larg(f: Font, txt: String, tam: int) -> float:
	return f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tam * _s)).x / _s

## tamanho da letra para o texto caber na largura w
static func _cabe(f: Font, txt: String, tam: int, w: float) -> int:
	var lw := _larg(f, txt, tam)
	return tam if lw <= w else maxi(10, int(tam * w / lw))

## texto centrado em cx na linha de base y, inclinado (itálico) e em pixels de verdade (a letra sai nítida); contorno:
## [largura, cor] desenhados antes (por baixo)
static func _texto(ci: CanvasItem, f: Font, cx: float, y: float, txt: String, tam: int, c: Color, inclina := 0.2, contorno := 0.0, cc := Color.BLACK) -> void:
	var w := _larg(f, txt, tam)
	var cap := tam * 0.71
	var o := Vector2(cx - w * 0.5 - inclina * cap * 0.5, y) * _s
	ci.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-inclina, 1), o))
	if contorno > 0.0:
		ci.draw_string_outline(f, Vector2.ZERO, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tam * _s), int(contorno * _s), cc)
	if c.a > 0.0:
		ci.draw_string(f, Vector2.ZERO, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tam * _s), c)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(_s, _s))

## posição e tamanho dos títulos da frente (iguais em todas as passadas)
static func _titulos() -> Dictionary:
	var ft: Font = _fontes()[0]
	var l1 := Game.t(LINHA1)
	var l2 := Game.t(LINHA2)
	return {"l1": l1, "s1": _cabe(ft, l1, 74, 330.0), "y1": 166.0, "l2": l2, "s2": _cabe(ft, l2, 80, 404.0), "y2": 258.0}

## textos com degradê (prata no "CARTÃO", ouro no "CRIAR SALA"): uma máscara com as letras e, dentro dela, o degradê
## (clip_children). Só na passada da cor (as outras usam a cor da classe)
static func _textos_degrade(vp: SubViewport, modo: int, esc: float) -> void:
	var qtd := 2 if modo == 0 else 1
	for i in qtd:
		var mk := Node2D.new()
		mk.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		var g := Node2D.new()
		mk.add_child(g)
		mk.draw.connect(func(): _mascara_texto(mk, modo, i, esc))
		g.draw.connect(func(): _degrade_texto(g, modo, i, esc))
		vp.add_child(mk)

static func _mascara_texto(ci: CanvasItem, modo: int, i: int, esc: float) -> void:
	_modo = modo
	_s = esc
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(esc, esc))
	var ft: Font = _fontes()[0]
	if modo == 3:
		var nm := Game.t(NOME)
		var cx := (DW - PICOTE + DW) * 0.5 - 8.0
		_texto(ci, ft, cx, 352.0, nm, _cabe(ft, nm, 36, 560.0), Color.WHITE, 0.18)
	else:
		var t := _titulos()
		if i == 0:
			_texto(ci, ft, 600.0, float(t.y1), String(t.l1), int(t.s1), Color.WHITE)
		else:
			_texto(ci, ft, 600.0, float(t.y2), String(t.l2), int(t.s2), Color.WHITE)
	_modo = 0

static func _degrade_texto(ci: CanvasItem, modo: int, i: int, esc: float) -> void:
	_modo = modo
	_s = esc
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(esc, esc))
	var t := _titulos()
	var y := 352.0 if modo == 3 else (float(t.y1) if i == 0 else float(t.y2))
	var tam := 36.0 if modo == 3 else (float(t.s1) if i == 0 else float(t.s2))
	var r := Rect2(0.0, y - tam * 0.74, DW, tam * 0.74)        # da altura das maiúsculas até a linha de base
	var q := _sub(_ret(Rect2(0.0, y - tam * 1.1, DW, tam * 1.4)), 8.0)
	if i == 0 and modo == 0:
		_poly(ci, q, func(v: Vector2) -> Color: return _prata(v, r), PRATA)
	else:
		_poly(ci, q, func(v: Vector2) -> Color: return _ouro(v, r), OURO)
	_modo = 0

# ---------------- carbono ----------------
## trama de fibra de carbono (sarja 2x2) num ladrilho de 16 x 16 pixels, repetido no painel
static func _tex_carbono() -> ImageTexture:
	if _carbono:
		return _carbono
	var img := Image.create(16, 16, false, Image.FORMAT_RGB8)
	for y in 16:
		for x in 16:
			var bx := x >> 2
			var by := y >> 2
			var deitado := (bx + by) % 4 < 2
			var t := float(y & 3) if deitado else float(x & 3)
			var v := sin((t + 0.5) / 4.0 * PI)          # fio arredondado: claro no meio
			var g := lerpf(0.022, 0.072, v)
			img.set_pixel(x, y, Color(g, g, g * 1.08))
	_carbono = ImageTexture.create_from_image(img)
	return _carbono

static func _desenha(ci: CanvasItem, modo: int, esc: float) -> void:
	_modo = modo
	_s = esc
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(esc, esc))
	if modo == 3:
		_verso(ci)
	elif modo == 4:
		_efeitos(ci)
	else:
		_frente(ci)
	_modo = 0

## moldura de ouro (faixa com bisel, sulco escuro e filete de ouro) e o painel de carbono com riscos; devolve o
## contorno do painel
static func _moldura(ci: CanvasItem, cont: PackedVector2Array, semente: int) -> PackedVector2Array:
	var r := Rect2(0, 0, DW, DH)
	ci.draw_rect(Rect2(-4, -4, DW + 8, DH + 8), _k(Color(0.9, 0.62, 0.14), OURO))    # fora do cartão: a cor da borda
	_poly(ci, _sub(cont, 18.0), func(v: Vector2) -> Color: return _ouro(v, r), OURO)
	if _modo == 2:
		_cheio(ci, _encolhe(cont, 5.0), Color(0.84, 0.84, 0.84), OURO)
	_bisel(ci, cont, 5.0, Color(1.0, 0.98, 0.84), Color(0.45, 0.24, 0.02), 0.5, 0.84)
	var sulco := _encolhe(cont, 11.0)
	if _modo == 2:
		var sb := _encolhe(cont, 8.5)
		_cheio(ci, sb, Color(0.84, 0.84, 0.84), OURO)
		_bisel(ci, sulco, 2.5, Color.WHITE, Color.BLACK, 0.3, 0.84, true)
	else:
		_bisel(ci, sulco, 2.5, Color(1.0, 0.95, 0.7), Color(0.4, 0.2, 0.02), 0.0, 0.0, true)
	_cheio(ci, sulco, Color(0.02, 0.015, 0.01), SULCO)
	var fil := _encolhe(cont, 13.5)
	_poly(ci, _sub(fil, 18.0), func(v: Vector2) -> Color: return _ouro(v, r).darkened(0.12), OURO)
	var pain := _encolhe(cont, 16.0)
	if _cor():
		ci.draw_colored_polygon(pain, Color.WHITE, _uv(pain, 16.0), _tex_carbono())
		# luz de cima à esquerda e sombra embaixo à direita
		_poly(ci, _sub(pain, 40.0), func(v: Vector2) -> Color:
			var t := clampf(v.x / DW * 0.45 + v.y / DH * 0.55, 0.0, 1.0)
			return Color(1, 1, 1, 0.06).lerp(Color(0, 0, 0, 0.35), t), ESCURO)
		# riscos largos na diagonal e escovado fino
		var rng := RandomNumberGenerator.new()
		rng.seed = semente
		for i in 26:
			var x := rng.randf_range(-260.0, DW)
			var w := rng.randf_range(6.0, 60.0)
			var q := PackedVector2Array([Vector2(x + 250.0, 0), Vector2(x + 250.0 + w, 0), Vector2(x + w, DH), Vector2(x, DH)])
			var a := rng.randf_range(0.015, 0.05)
			_dentro(ci, q, pain, Color(1, 1, 1, a) if rng.randf() < 0.65 else Color(0, 0, 0, a * 2.4), ESCURO)
	else:
		_cheio(ci, pain, Color.WHITE, ESCURO)
	return pain

## coordenadas de textura de um polígono (um ladrilho a cada "passo" unidades)
static func _uv(p: PackedVector2Array, passo: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	for v in p:
		o.append(v / passo)
	return o

## faixas vermelhas: o "L" do canto de cima à esquerda, o rasgo inclinado embaixo da casa e as listras do canto
static func _vermelhos(ci: CanvasItem, pain: PackedVector2Array) -> void:
	var a := PackedVector2Array([Vector2(22, 66), Vector2(66, 22), Vector2(322, 22), Vector2(304, 39), Vector2(73, 39),
		Vector2(39, 73), Vector2(39, 178), Vector2(22, 196)])
	_poly(ci, a, func(v: Vector2) -> Color: return _vermelho(v, Rect2(22, 22, 300, 200)), VERMELHO)
	_bisel(ci, a, 2.0, Color(1.0, 0.55, 0.45), Color(0.3, 0.0, 0.01), 0.42, 0.56)
	var b := PackedVector2Array([Vector2(330, 494), Vector2(372, 494), Vector2(448, 380), Vector2(406, 380)])
	for q in Geometry2D.intersect_polygons(b, pain):
		_poly(ci, q, func(v: Vector2) -> Color: return _vermelho(v, Rect2(330, 380, 118, 114)), VERMELHO)
	var c := PackedVector2Array([Vector2(392, 494), Vector2(408, 494), Vector2(484, 380), Vector2(468, 380)])
	for q in Geometry2D.intersect_polygons(c, pain):
		_poly(ci, q, func(v: Vector2) -> Color: return _vermelho(v, Rect2(392, 380, 92, 114)).darkened(0.25), VERMELHO)
	_listras(ci, Vector2(70, 470), 5, 14.0, 9.0, 17.0, Color(0.9, 0.08, 0.08), VERMELHO)

## pontinhos (meio-tom) no canto de baixo à esquerda, sumindo para cima e para a direita
static func _meio_tom(ci: CanvasItem) -> void:
	if not _cor():
		return
	var y := 392.0
	while y < 476.0:
		var x := 44.0 + fmod(y, 20.0) * 0.5
		while x < 250.0:
			var t := clampf((x - 44.0) / 206.0 * 0.6 + (476.0 - y) / 84.0 * 0.4, 0.0, 1.0)
			ci.draw_circle(Vector2(x, y), lerpf(2.6, 0.8, t), Color(1, 1, 1, lerpf(0.11, 0.02, t)))
			x += 10.0
		y += 10.0

## peças de ouro da moldura: barra em cima e embaixo, a divisa antes do picote e os traços finos
static func _frisos(ci: CanvasItem) -> void:
	var top := PackedVector2Array([Vector2(352, 16), Vector2(700, 16), Vector2(688, 28), Vector2(364, 28)])
	_peca_ouro(ci, top, Rect2(352, 16, 348, 12), 2.5)
	var bot := PackedVector2Array([Vector2(170, 496), Vector2(316, 496), Vector2(304, 484), Vector2(182, 484)])
	_peca_ouro(ci, bot, Rect2(170, 484, 146, 12), 2.5)
	var div := PackedVector2Array([Vector2(880, 16), Vector2(888, 16), Vector2(888, 496), Vector2(880, 496)])
	_peca_ouro(ci, div, Rect2(880, 16, 8, 480), 2.0)
	var oc := func(v: Vector2) -> Color: return _ouro(v, Rect2(v.x - 2.0, v.y - 2.0, 4.0, 4.0)).lerp(Color(1.0, 0.78, 0.28), 0.6)
	_linha(ci, PackedVector2Array([Vector2(46, 352), Vector2(46, 444), Vector2(62, 460), Vector2(160, 460)]), 3.0, oc, OURO)

## picote: furos escuros com um fio de luz de ouro do lado
static func _picote(ci: CanvasItem, x: float) -> void:
	var y := 34.0
	while y < DH - 34.0:
		ci.draw_rect(Rect2(x - 2.5, y, 5.0, 9.0), _k(Color(0.015, 0.012, 0.01), SULCO))
		ci.draw_rect(Rect2(x + 2.5, y + 1.0, 1.0, 7.0), _k(Color(1.0, 0.8, 0.35, 0.5), OURO))
		y += 16.0

## engrenagem (centro c, raio r, dentes n) como polígono com o furo no meio desenhado por cima
static func _engrenagem(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	var ri := r * 0.76
	for i in n:
		var a0 := TAU * i / n
		var dt := TAU / n
		for k in [[0.0, ri], [0.12, ri], [0.2, r], [0.45, r], [0.53, ri], [1.0, ri]]:
			var a: float = a0 + dt * float(k[0])
			p.append(c + Vector2(cos(a), sin(a)) * float(k[1]))
	return p

## ícone de pessoa: cabeça redonda e o corpo com os ombros arredondados (base: onde o corpo acaba)
static func _pessoa(c: Vector2, rc: float, larg: float, alt: float, base: float) -> Array:
	var cab := _circ(c, rc, 28)
	var corpo := PackedVector2Array()
	var y0 := base - alt
	var ry := minf(alt, larg * 0.5) * 0.85
	for i in 17:
		var a := PI + PI * i / 16.0
		corpo.append(Vector2(c.x + cos(a) * larg * 0.5, y0 + ry + sin(a) * ry))
	corpo.append(Vector2(c.x + larg * 0.5, base))
	corpo.append(Vector2(c.x - larg * 0.5, base))
	return [cab, corpo]

## desenha as partes de um ícone em branco (com degradê e sombra) ou na classe
static func _icone_branco(ci: CanvasItem, partes: Array, r: Rect2, sombra := true) -> void:
	if sombra and _cor():
		for p in partes:
			ci.draw_colored_polygon(_move(p, Vector2(2.5, 3.5)), Color(0, 0, 0, 0.55))
	for p in partes:
		var pp: PackedVector2Array = p
		_poly(ci, pp, func(v: Vector2) -> Color: return _branco(v, r), BRANCO)
		if _modo == 2:
			_bisel(ci, pp, 2.0, Color.WHITE, Color.BLACK, ALT[BRANCO], 0.68)

## recorte da engrenagem (em cima, antes do picote) e o vermelho do "+ pessoas" (embaixo)
static func _recortes(ci: CanvasItem) -> void:
	# engrenagem: recorte preto com a faixa vermelha inclinada do lado
	var rv := PackedVector2Array([Vector2(700, 16), Vector2(734, 16), Vector2(806, 112), Vector2(772, 112)])
	_poly(ci, rv, func(v: Vector2) -> Color: return _vermelho(v, Rect2(700, 16, 106, 96)), VERMELHO)
	_bisel(ci, rv, 2.0, Color(1.0, 0.55, 0.45), Color(0.3, 0.0, 0.01), 0.42, 0.56)
	var tab := PackedVector2Array([Vector2(744, 16), Vector2(880, 16), Vector2(880, 112), Vector2(816, 112)])
	if _cor():
		ci.draw_colored_polygon(_move(tab, Vector2(0, 4)), Color(0, 0, 0, 0.5))
	_poly(ci, tab, func(v: Vector2) -> Color: return Color(0.075, 0.075, 0.085).lerp(Color(0.02, 0.02, 0.025), (v.y - 16.0) / 96.0), ESCURO)
	_bisel(ci, tab, 3.0, Color(1.0, 0.92, 0.6), Color(0.45, 0.25, 0.03), 0.62, 0.8)
	var eng := _engrenagem(Vector2(838, 63), 30.0, 8)
	_icone_branco(ci, [eng], Rect2(808, 33, 60, 60))
	_cheio(ci, _circ(Vector2(838, 63), 11.0, 24), Color(0.04, 0.04, 0.05), ESCURO)
	# "+ pessoas": moldura vermelha com o fundo preto
	var fora := PackedVector2Array([Vector2(626, 496), Vector2(680, 404), Vector2(880, 404), Vector2(880, 496)])
	if _cor():
		ci.draw_colored_polygon(_move(fora, Vector2(-4, 4)), Color(0, 0, 0, 0.45))
	_poly(ci, fora, func(v: Vector2) -> Color: return _vermelho(v, Rect2(626, 404, 254, 92)), VERMELHO)
	_bisel(ci, fora, 2.5, Color(1.0, 0.6, 0.5), Color(0.3, 0.0, 0.01), 0.42, 0.58)
	var den := PackedVector2Array([Vector2(658, 488), Vector2(696, 418), Vector2(870, 418), Vector2(870, 488)])
	_poly(ci, den, func(v: Vector2) -> Color: return Color(0.08, 0.08, 0.09).lerp(Color(0.025, 0.025, 0.03), (v.y - 418.0) / 70.0), ESCURO)
	_bisel(ci, den, 2.0, Color(0.6, 0.06, 0.06), Color(0.15, 0.0, 0.0), 0.5, 0.4, false)
	var mais := [_ret(Rect2(728, 441, 36, 10)), _ret(Rect2(741, 428, 10, 36))]
	_icone_branco(ci, mais, Rect2(728, 428, 36, 36))
	var gp := _grupo(Vector2(822, 474), 0.58)
	_icone_branco(ci, gp, Rect2(790, 426, 64, 40))

## três pessoas (a do meio na frente, maior); base: o pé do grupo; e: escala
static func _grupo(base: Vector2, e: float) -> Array:
	var o: Array = []
	for lado in [-1.0, 1.0]:
		var ps := _pessoa(base + Vector2(lado * 40.0, -58.0) * e, 13.0 * e, 44.0 * e, 38.0 * e, base.y)
		o.append_array(ps)
	o.append_array(_pessoa(base + Vector2(0.0, -66.0) * e, 16.0 * e, 60.0 * e, 45.0 * e, base.y))
	return o

# ---------------- a casa e o anel ----------------
## silhueta da casa (telhado com beiral, chaminé, paredes e a base) e o vão de dentro
static func _casa_fora() -> PackedVector2Array:
	return PackedVector2Array([Vector2(212, 126), Vector2(286, 190.5), Vector2(286, 150), Vector2(310, 150),
		Vector2(310, 211.4), Vector2(348, 244.5), Vector2(348, 281.5), Vector2(326, 262.3), Vector2(326, 398),
		Vector2(98, 398), Vector2(98, 262.3), Vector2(76, 281.5), Vector2(76, 244.5)])

static func _casa_dentro() -> PackedVector2Array:
	return PackedVector2Array([Vector2(212, 163), Vector2(300, 239.6), Vector2(300, 374), Vector2(124, 374), Vector2(124, 239.6)])

## ponto do anel (t em radianos; seno positivo: a metade da frente)
static func _anel_pt(t: float, dr := 0.0) -> Vector2:
	return ANEL_C + Vector2(cos(t) * (ANEL_R.x + dr), sin(t) * (ANEL_R.y + dr)).rotated(ANEL_A)

## faixa do anel de t0 a t1 com meia largura d0 atrás e d1 na frente (perspectiva), cor por ponto
static func _faixa_anel(ci: CanvasItem, t0: float, t1: float, esp: float, cor_f: Callable) -> void:
	var n := 48
	var fora := PackedVector2Array()
	var dentro := PackedVector2Array()
	var cf := PackedColorArray()
	var cd := PackedColorArray()
	for i in n + 1:
		var t := lerpf(t0, t1, float(i) / n)
		var fr := (sin(t) + 1.0) * 0.5                   # 0 atrás, 1 na frente
		var d := esp * lerpf(0.55, 1.15, fr)
		fora.append(_anel_pt(t, d))
		dentro.append(_anel_pt(t, -d))
		var c: Color = cor_f.call(t)
		cf.append(c)
		cd.append(c)
	dentro.reverse()
	cd.reverse()
	fora.append_array(dentro)
	cf.append_array(cd)
	ci.draw_polygon(fora, cf)

## o anel (metade de trás ou da frente) com o brilho em volta
static func _anel(ci: CanvasItem, frente: bool) -> void:
	var t0 := 0.0 if frente else PI
	var t1 := PI if frente else TAU
	var fx := _modo == 4
	if _cor() or fx:
		# brilho largo (halo)
		for k in [[15.0, 0.045], [9.5, 0.075], [6.0, 0.15]]:
			var a: float = k[1]
			var cc := Color(0.0, 1.0, 0.0, a * 2.0) if fx else Color(1.0, 0.62, 0.12, a)
			_faixa_anel(ci, t0, t1, float(k[0]), func(_t: float) -> Color: return cc)
	if _modo == 1 or _modo == 2:
		var cls := Color(1, 1, 1)
		_faixa_anel(ci, t0, t1, 3.3, func(_t: float) -> Color: return _k(cls, OURO) if _modo == 1 else Color(0.74, 0.74, 0.74))
		return
	if fx:
		_faixa_anel(ci, t0, t1, 3.1, func(_t: float) -> Color: return Color(1.0, 0.6, 0.0))
		return
	# corpo de ouro e o fio quente no meio (mais claro na frente à esquerda, onde a luz bate)
	_faixa_anel(ci, t0, t1, 3.3, func(t: float) -> Color:
		var luz := clampf(0.5 + 0.5 * sin(t) - 0.35 * cos(t), 0.0, 1.0)
		return Color(0.95, 0.6, 0.12).lerp(Color(1.0, 0.86, 0.4), luz))
	_faixa_anel(ci, t0, t1, 1.2, func(t: float) -> Color:
		var luz := clampf(0.5 + 0.5 * sin(t) - 0.4 * cos(t), 0.0, 1.0)
		return Color(1.0, 0.9, 0.55).lerp(Color(1.0, 1.0, 0.92), luz))

## rastros finos do anel girando (fora do anel, à esquerda e à direita)
static func _rastros(ci: CanvasItem) -> void:
	if not _cor():
		return
	for k in [[0.62 * PI, 1.12 * PI, 12.0, 0.5], [0.7 * PI, 1.05 * PI, 22.0, 0.32], [-0.12 * PI, 0.28 * PI, 11.0, 0.42]]:
		var t0: float = k[0]
		var t1: float = k[1]
		var dr: float = k[2]
		var al: float = k[3]
		var pts := PackedVector2Array()
		var cs := PackedColorArray()
		for i in 25:
			var t := lerpf(t0, t1, i / 24.0)
			pts.append(_anel_pt(t, dr))
			cs.append(Color(1.0, 0.82, 0.4, al * sin(PI * i / 24.0)))
		ci.draw_polyline_colors(pts, cs, 1.6, true)

## a casa de ouro com as pessoas e o anel em órbita (o de trás antes da casa, o da frente depois)
static func _emblema(ci: CanvasItem, pain: PackedVector2Array) -> void:
	var cf := _casa_fora()
	var cd := _casa_dentro()
	var rc := Rect2(76, 126, 272, 272)
	if _cor():
		# brilho dourado atrás da casa (só dentro do painel)
		for i in 16:
			_dentro(ci, _circ(Vector2(212, 272), 210.0 - i * 11.0, 48), pain, Color(1.0, 0.62, 0.12, 0.018), ESCURO)
	_anel(ci, false)
	# sombra e espessura (a casa é um bloco de ouro)
	if _cor():
		ci.draw_colored_polygon(_move(cf, Vector2(10, 12)), Color(0, 0, 0, 0.55))
		ci.draw_colored_polygon(_move(cf, Vector2(5, 6)), Color(0.36, 0.17, 0.01))
	_poly(ci, _sub(cf, 14.0), func(v: Vector2) -> Color: return _ouro(v, rc), OURO)
	if _modo == 2:
		_cheio(ci, _encolhe(cf, 6.0), Color(0.88, 0.88, 0.88), OURO)
		_bisel(ci, cf, 6.0, Color.WHITE, Color.BLACK, ALT[OURO], 0.88)
		_bisel(ci, cd, 5.0, Color.WHITE, Color.BLACK, 0.4, 0.88, true)
	else:
		_bisel(ci, cf, 5.0, Color(1.0, 0.98, 0.84), Color(0.42, 0.2, 0.01), 0.0, 0.0)
		_bisel(ci, cd, 4.0, Color(1.0, 0.95, 0.72), Color(0.38, 0.18, 0.01), 0.0, 0.0, true)
	# o vão escuro com um filete de ouro por dentro
	_poly(ci, cd, func(v: Vector2) -> Color: return Color(0.13, 0.12, 0.12).lerp(Color(0.03, 0.03, 0.035), clampf((v.y - 163.0) / 211.0, 0.0, 1.0)), ESCURO)
	var fil := _encolhe(cd, 7.0)
	if fil.size() > 2:
		fil.append(fil[0])
		_linha(ci, fil, 2.0, func(v: Vector2) -> Color: return _ouro(v, rc).darkened(0.25), OURO)
	# as pessoas: as dos lados atrás, a do meio na frente (com um recorte escuro em volta)
	var lados: Array = []
	for lado in [-1.0, 1.0]:
		lados.append_array(_pessoa(Vector2(212.0 + lado * 52.0, 294.0), 18.0, 66.0, 56.0, 374.0))
	_icone_branco(ci, lados, Rect2(130, 270, 164, 104))
	var meio := _pessoa(Vector2(212, 270), 23.0, 90.0, 74.0, 374.0)
	if _cor() or _modo == 2:
		for p in meio:
			var g := _encolhe(p, -4.0)
			_cheio(ci, g, Color(0.05, 0.05, 0.06), ESCURO)
	_icone_branco(ci, meio, Rect2(166, 247, 92, 127), false)
	_rastros(ci)
	_anel(ci, true)
	# estrelinha no telhado (as que piscam ficam no shader)
	if _cor():
		_brilho(ci, Vector2(212, 126), 18.0, 0.8)

## estrela de quatro pontas pintada (brilho de luz no ouro)
static func _brilho(ci: CanvasItem, c: Vector2, r: float, a: float) -> void:
	var cs := Color(1.0, 0.97, 0.85, a)
	var t := Color(1.0, 0.95, 0.8, 0.0)
	for d in [Vector2(1, 0), Vector2(0, 1)]:
		var dv: Vector2 = d
		var nv := Vector2(-dv.y, dv.x) * r * 0.08
		ci.draw_polygon(PackedVector2Array([c - dv * r, c + nv, c + dv * r, c - nv]), PackedColorArray([t, cs, t, cs]))
	for i in 5:
		ci.draw_circle(c, r * 0.28 - i * r * 0.05, Color(1.0, 0.96, 0.8, a * 0.25))

## coroa de ouro (centro da base c, largura w)
static func _coroa(ci: CanvasItem, c: Vector2, w: float) -> void:
	var e := w / 84.0
	var p := PackedVector2Array()
	for v in [Vector2(-38, 0), Vector2(-44, -36), Vector2(-20, -16), Vector2(0, -44), Vector2(20, -16), Vector2(44, -36), Vector2(38, 0)]:
		p.append(c + (v as Vector2) * e)
	var r := Rect2(c + Vector2(-44, -50) * e, Vector2(88, 62) * e)
	if _cor():
		ci.draw_colored_polygon(_move(p, Vector2(3, 4)), Color(0, 0, 0, 0.55))
	_peca_ouro(ci, p, r, 3.0)
	var base := _ret(Rect2(c + Vector2(-38, 2) * e, Vector2(76, 10) * e))
	_peca_ouro(ci, base, r, 2.0)
	for v in [Vector2(-44, -40), Vector2(0, -49), Vector2(44, -40)]:
		var b := _circ(c + (v as Vector2) * e, 5.2 * e, 16)
		_peca_ouro(ci, b, Rect2(c + (v as Vector2) * e - Vector2(6, 6), Vector2(12, 12)), 1.6)
	_cheio(ci, _circ(c + Vector2(0, 7) * e, 3.0 * e, 12), Color(0.85, 0.06, 0.05), VERMELHO)

## caixa de borda de ouro do "CRIAR SALA" (cantos cortados em cima à esquerda e embaixo à direita)
static func _caixa(ci: CanvasItem) -> void:
	var cx := PackedVector2Array([Vector2(394, 178), Vector2(828, 178), Vector2(828, 262), Vector2(806, 284),
		Vector2(372, 284), Vector2(372, 200)])
	var fora := _miter(cx, -8.0)
	if _cor():
		ci.draw_colored_polygon(_move(fora, Vector2(7, 9)), Color(0, 0, 0, 0.6))
	_peca_ouro(ci, fora, Rect2(364, 170, 472, 122), 3.0)
	if _modo == 2:
		_bisel(ci, cx, 3.0, Color.WHITE, Color.BLACK, 0.4, 0.86, true)
	else:
		_bisel(ci, cx, 2.5, Color(1.0, 0.95, 0.72), Color(0.4, 0.2, 0.02), 0.0, 0.0, true)
	_poly(ci, _sub(cx, 30.0), func(v: Vector2) -> Color:
		var t := clampf((v.y - 178.0) / 106.0, 0.0, 1.0)
		return Color(0.075, 0.035, 0.025).lerp(Color(0.012, 0.01, 0.012), t), ESCURO)
	if _cor():
		# reflexo leve na metade de cima do vidro escuro
		_poly(ci, PackedVector2Array([Vector2(394, 182), Vector2(824, 182), Vector2(824, 214), Vector2(376, 214), Vector2(376, 200)]),
			func(v: Vector2) -> Color: return Color(1, 0.8, 0.5, 0.07 * (1.0 - (v.y - 182.0) / 32.0)), ESCURO)

## textos da frente: sombra, contornos e (fora da passada da cor) o preenchimento; na passada da cor o preenchimento
## é o degradê desenhado depois (clip_children)
static func _textos(ci: CanvasItem) -> void:
	var fs := _fontes()
	var ft: Font = fs[0]
	var fb: Font = fs[1]
	var t := _titulos()
	var l1 := String(t.l1)
	var l2 := String(t.l2)
	var s1 := int(t.s1)
	var s2 := int(t.s2)
	var y1 := float(t.y1)
	var y2 := float(t.y2)
	if _modo == 2:
		# relevo: as letras sobem do fundo com um bisel (contornos cada vez mais altos e mais finos)
		for k in [[9.0, 0.47], [6.0, 0.54], [3.5, 0.6], [1.5, 0.66]]:
			var h: float = k[1]
			_texto(ci, ft, 600.0, y1, l1, s1, Color(0, 0, 0, 0), 0.2, float(k[0]), Color(h, h, h))
			_texto(ci, ft, 600.0, y2, l2, s2, Color(0, 0, 0, 0), 0.2, float(k[0]), Color(h, h, h))
		_texto(ci, ft, 600.0, y1, l1, s1, Color(0.72, 0.72, 0.72))
		_texto(ci, ft, 600.0, y2, l2, s2, Color(0.74, 0.74, 0.74))
	elif _modo == 1:
		_texto(ci, ft, 600.0, y1, l1, s1, _k(Color.WHITE, PRATA), 0.2, 6.0, _k(Color.WHITE, ESCURO))
		_texto(ci, ft, 600.0, y2, l2, s2, _k(Color.WHITE, OURO), 0.2, 6.0, _k(Color.WHITE, ESCURO))
	else:
		# sombra, contorno escuro e o fio claro em volta (o preenchimento é o degradê)
		_texto(ci, ft, 604.0, y1 + 6.0, l1, s1, Color(0, 0, 0, 0.7), 0.2, 8.0, Color(0, 0, 0, 0.6))
		_texto(ci, ft, 600.0, y1, l1, s1, Color(0, 0, 0, 0), 0.2, 7.0, Color(0.1, 0.11, 0.14))
		_texto(ci, ft, 600.0, y1, l1, s1, Color(0, 0, 0, 0), 0.2, 2.5, Color(0.92, 0.93, 0.96))
		_texto(ci, ft, 605.0, y2 + 7.0, l2, s2, Color(0, 0, 0, 0.7), 0.2, 9.0, Color(0, 0, 0, 0.6))
		_texto(ci, ft, 600.0, y2, l2, s2, Color(0, 0, 0, 0), 0.2, 8.0, Color(0.22, 0.08, 0.0))
		_texto(ci, ft, 600.0, y2, l2, s2, Color(0, 0, 0, 0), 0.2, 3.0, Color(1.0, 0.92, 0.55))
	# a frase em branco, entre traços vermelhos
	var fr := Game.t(FRASE).split("\n")
	var la := fr[0].strip_edges()
	var lb := fr[1].strip_edges() if fr.size() > 1 else ""
	var sa := _cabe(fb, la, 21, 400.0)
	var sb := _cabe(fb, lb, 21, 400.0)
	var tf := mini(sa, sb) if lb != "" else sa
	var ya := 322.0 if lb != "" else 334.0
	var yb := ya + tf * 1.28
	var wa := _larg(fb, la, tf)
	var wb := _larg(fb, lb, tf)
	var vm := func(_v: Vector2) -> Color: return Color(0.95, 0.1, 0.08)
	var la0 := 600.0 - wa * 0.5 - 16.0
	if la0 > 392.0:
		_linha(ci, PackedVector2Array([Vector2(384, ya - tf * 0.36), Vector2(la0, ya - tf * 0.36)]), 3.0, vm, VERMELHO)
	if lb != "":
		var lb0 := 600.0 + wb * 0.5 + 16.0
		if lb0 < 808.0:
			_linha(ci, PackedVector2Array([Vector2(lb0, yb - tf * 0.36), Vector2(816, yb - tf * 0.36)]), 3.0, vm, VERMELHO)
	for k in [[la, ya], [lb, yb]]:
		var tx: String = k[0]
		if tx == "":
			continue
		var y: float = k[1]
		if _modo == 2:
			_texto(ci, fb, 600.0, y, tx, tf, Color(0.6, 0.6, 0.6), 0.16, 2.0, Color(0.5, 0.5, 0.5))
		elif _modo == 1:
			_texto(ci, fb, 600.0, y, tx, tf, _k(Color.WHITE, BRANCO), 0.16)
		else:
			_texto(ci, fb, 602.0, y + 2.5, tx, tf, Color(0, 0, 0, 0.75), 0.16, 4.0, Color(0, 0, 0, 0.5))
			_texto(ci, fb, 600.0, y, tx, tf, Color(0.97, 0.97, 1.0), 0.16)

## canhoto: código de barras em pé e o nome do jogo deitado
static func _canhoto(ci: CanvasItem) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var y := 236.0
	while y < 430.0:
		var h: float = [2.0, 3.0, 4.0, 7.0][rng.randi() % 4]
		if _cor():
			ci.draw_rect(Rect2(936.0, y + 2.0, 62.0, h), Color(0, 0, 0, 0.5))
		ci.draw_rect(Rect2(934.0, y, 62.0, h), _k(Color(0.95, 0.95, 0.97), BRANCO))
		y += h + [2.0, 3.0, 4.0][rng.randi() % 3]
	if _cor():
		var fb: Font = _fontes()[1]
		var tw := _larg(fb, "DEADZONE", 15) * _s
		ci.draw_set_transform(Vector2(916.0, 334.0) * _s, -PI * 0.5, Vector2.ONE)
		ci.draw_string(fb, Vector2(-tw * 0.5, 5.0 * _s), "DEADZONE", HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * _s), Color(1.0, 0.78, 0.3, 0.55))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(_s, _s))
	# coroa pequena embaixo do código e listras em cima
	_coroa(ci, Vector2(958, 452), 46.0)
	_listras(ci, Vector2(920, 30), 4, 12.0, 8.0, 15.0, Color(0.9, 0.08, 0.08), VERMELHO)

static func _frente(ci: CanvasItem) -> void:
	var pain := _moldura(ci, contorno(), 41)
	_meio_tom(ci)
	_vermelhos(ci, pain)
	_frisos(ci)
	_picote(ci, PICOTE)
	_canhoto(ci)
	_recortes(ci)
	_emblema(ci, pain)
	_coroa(ci, Vector2(600, 94), 80.0)
	_caixa(ci)
	_textos(ci)

## passada dos efeitos: R onde o anel aparece (a casa tapa a metade de trás), G o halo que pulsa
static func _efeitos(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(-4, -4, DW + 8, DH + 8), Color.BLACK)
	var pain := _encolhe(contorno(), 16.0)
	for i in 12:
		for q in Geometry2D.intersect_polygons(_circ(Vector2(212, 272), 200.0 - i * 12.0, 48), pain):
			ci.draw_colored_polygon(q, Color(0, 1, 0, 0.03))
	_anel(ci, false)
	ci.draw_colored_polygon(_casa_fora(), Color.BLACK)
	_anel(ci, true)
	# brilho da coroa e da caixa
	for i in 6:
		ci.draw_circle(Vector2(600, 72), 46.0 - i * 7.0, Color(0, 1, 0, 0.04))

static func _verso(ci: CanvasItem) -> void:
	_moldura(ci, _espelha(contorno()), 77)
	var px := DW - PICOTE
	# canhoto à esquerda: código de barras e listras
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var y := 140.0
	while y < 372.0:
		var h: float = [2.0, 3.0, 4.0, 7.0][rng.randi() % 4]
		ci.draw_rect(Rect2(30.0, y, 62.0, h), Color(0.93, 0.93, 0.95))
		y += h + [2.0, 3.0, 4.0][rng.randi() % 3]
	_picote(ci, px)
	var div := PackedVector2Array([Vector2(DW - 888, 16), Vector2(DW - 880, 16), Vector2(DW - 880, 496), Vector2(DW - 888, 496)])
	_peca_ouro(ci, div, Rect2(DW - 888, 16, 8, 480), 2.0)
	var a := PackedVector2Array([Vector2(DW - 22, 66), Vector2(DW - 66, 22), Vector2(DW - 318, 22), Vector2(DW - 302, 35),
		Vector2(DW - 71, 35), Vector2(DW - 35, 71), Vector2(DW - 35, 180), Vector2(DW - 22, 196)])
	_poly(ci, a, func(v: Vector2) -> Color: return _vermelho(v, Rect2(DW - 322, 22, 300, 200)), VERMELHO)
	_listras(ci, Vector2(DW - 140, 470), 5, 14.0, 9.0, 17.0, Color(0.9, 0.08, 0.08), VERMELHO)
	var cx := (px + DW) * 0.5 - 8.0
	if _logo == null and ResourceLoader.exists(DZUI.LOGO):
		_logo = load(DZUI.LOGO)         # guardado: solto, sumiria antes do quadro sair (vira um retângulo branco)
	if _logo:
		var lg := _logo
		var w := 420.0
		var h := w * lg.get_height() / maxf(1.0, lg.get_width())
		ci.draw_texture_rect(lg, Rect2(cx - w * 0.5, 200.0 - h * 0.5, w, h), false)
	var bar := PackedVector2Array([Vector2(cx - 200, 296), Vector2(cx + 210, 296), Vector2(cx + 200, 306), Vector2(cx - 210, 306)])
	_peca_ouro(ci, bar, Rect2(cx - 210, 296, 420, 10), 2.0)
	var nm := Game.t(NOME)
	var fb: Font = _fontes()[0]
	var tam := _cabe(fb, nm, 36, 560.0)
	_texto(ci, fb, cx + 3.0, 356.0, nm, tam, Color(0, 0, 0, 0.6), 0.18, 6.0, Color(0, 0, 0, 0.5))
	_texto(ci, fb, cx, 352.0, nm, tam, Color(0, 0, 0, 0), 0.18, 5.0, Color(0.22, 0.08, 0.0))
	_coroa(ci, Vector2(cx, 420), 60.0)
