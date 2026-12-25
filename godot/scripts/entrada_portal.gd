extends Node3D
## Entrada "Portal": um rasgo de luz corta o ar atrás do lugar do personagem e abre num portal oval com um redemoinho
## roxo girando (o miolo é opaco: o que está atrás dele some), aro elétrico, faíscas puxadas em espiral e brilho no
## chão. O personagem sai andando de dentro dele: a parte do corpo que ainda não passou fica escondida atrás do
## redemoinho e uma faixa de energia acende onde o corpo atravessa. Depois o portal fecha numa linha, vira um ponto e
## estoura (clarão, onda no chão e faíscas). Tudo feito em código.
## Uso igual ao da entrada_tele.gd: var fx = load("res://scripts/entrada_portal.gd").new(); pai.add_child(fx); fx.tocar(personagem)
## O personagem precisa estar parado no lugar final, virado para onde vai andar (o portal abre atrás dele). Ele some no
## mesmo quadro e só volta a ser desenhado com o portal aberto, então pode chamar logo depois de criar o boneco.

signal terminou

# linha do tempo (segundos)
const T_RASGO := 0.04      # o rasgo começa a crescer para cima e para baixo
const T_RASGADO := 0.28    # rasgo inteiro: uma linha de luz em pé
const T_ABERTO := 0.74     # portal aberto (passa um pouquinho do tamanho e volta)
const T_VISIVEL := 0.6     # o personagem volta a ser desenhado (atrás do redemoinho, ainda escondido)
const T_ANDA := 0.78       # começa a andar para fora
const T_TOCA := 0.92       # a frente do corpo encosta na superfície do portal (onda no redemoinho)
const T_CHEGA := 1.83      # chegou no lugar
const T_FECHA := 1.95      # o portal começa a fechar (vira uma linha)
const T_LINHA := 2.23      # a linha encolhe até virar um ponto
const T_ESTOURO := 2.38    # estoura
const T_FIM := 3.1

const LONGE := 0.8         # o portal fica esta distância atrás do lugar final (m)
const ATRAS := 0.35        # o personagem começa esta distância atrás do portal (m)
const CY := 0.95           # altura do meio do portal (m)
const RX := 0.72           # meia largura (m)
const RY := 1.12           # meia altura (m): a parte de baixo fica cortada no chão
const LINHA := 0.035       # largura do rasgo (fração da largura)
const ACEL := 0.08         # fração da caminhada acelerando
const FREIO := 0.3         # fração da caminhada freando
const VEL_ANDAR := 1.6     # a animação "Walk" a 1,0 anda 1,6 m/s (poses.gd)
const SOM := "res://assets/sfx/entradas/portal.ogg"

const RUIDO := """
float h21(vec2 q) {
	vec3 p3 = fract(vec3(q.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
// ruído suave que se repete a cada "per" em x (dá a volta no círculo sem emenda)
float vn(vec2 x, float per) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float i0 = mod(i.x, per);
	float i1 = mod(i.x + 1.0, per);
	return mix(mix(h21(vec2(i0, i.y)), h21(vec2(i1, i.y)), u.x),
		mix(h21(vec2(i0, i.y + 1.0)), h21(vec2(i1, i.y + 1.0)), u.x), u.y);
}
"""

# redemoinho: opaco (esconde o que está atrás dele, inclusive o personagem que ainda não saiu)
const SH_VORTICE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float tempo = 0.0;
uniform float forca = 1.0;
uniform float branco = 0.0;
uniform float chao = -100.0;
uniform float onda_t = -1.0;
uniform vec2 onda_c = vec2(0.0, 0.1);
uniform vec4 cor_fundo : source_color = vec4(0.07, 0.0, 0.18, 1.0);
uniform vec4 cor_braco : source_color = vec4(0.54, 0.17, 1.0, 1.0);
uniform vec4 cor_borda : source_color = vec4(1.0, 0.42, 0.94, 1.0);
uniform vec4 cor_miolo : source_color = vec4(0.78, 0.96, 1.0, 1.0);
varying vec2 p;
varying float wy;
""" + RUIDO + """
void vertex() {
	p = VERTEX.xy;
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	if (wy < chao) { discard; }
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001) * 0.15915494 + 0.5;
	float borda = 1.0 - 0.04 * vn(vec2(a * 24.0, tempo * 3.0), 24.0);
	if (r > borda) { discard; }
	float rr = r;
	if (onda_t >= 0.0) {
		float dc = length(p - onda_c);
		float frente = onda_t * 1.5;
		rr += 0.07 * sin((dc - frente) * 24.0) * exp(-abs(dc - frente) * 5.0) * exp(-onda_t * 2.0);
	}
	float lr = log(max(rr, 0.015));
	float sx = a * 5.0 + lr * 1.7 - tempo * 0.85;
	float sy = lr * 2.3 + tempo * 1.9;
	float nb = vn(vec2(sx, sy), 5.0) * 0.55 + vn(vec2(sx * 2.0 + 0.37, sy * 2.0 - tempo * 0.7), 10.0) * 0.3
		+ vn(vec2(sx * 4.0 + 0.71, sy * 4.0 + tempo * 1.3), 20.0) * 0.15;
	float bracos = smoothstep(0.38, 0.86, nb);
	float prof = smoothstep(0.04, 0.95, r);
	vec3 c = mix(cor_fundo.rgb, cor_braco.rgb * 0.35, prof);
	c += cor_braco.rgb * bracos * (0.2 + prof);
	c += cor_borda.rgb * bracos * bracos * bracos * prof * 0.9;
	float riscos = smoothstep(0.8, 1.0, vn(vec2(a * 64.0, lr * 0.7 + tempo * 3.2), 64.0));
	c += cor_borda.rgb * riscos * (0.15 + 0.85 * prof) * 0.7;
	c += cor_miolo.rgb * exp(-r * r * 60.0) * (1.5 + 0.35 * sin(tempo * 17.0));
	c += cor_braco.rgb * exp(-r * r * 10.0) * 0.3;
	c += cor_borda.rgb * smoothstep(borda - 0.14, borda, r) * 1.1;
	c = mix(c, vec3(1.0, 0.9, 1.0) * 1.5, branco);
	ALBEDO = c * forca;
}
"""

# aro de energia: linha quente na borda, brilho para fora, arcos elétricos correndo junto da borda e faíscas saindo
const SH_ARO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float tempo = 0.0;
uniform float forca = 1.0;
uniform float chao = -100.0;
uniform vec4 cor : source_color = vec4(0.76, 0.36, 1.0, 1.0);
uniform vec4 cor_quente : source_color = vec4(1.0, 0.88, 1.0, 1.0);
varying vec2 p;
varying float wy;
""" + RUIDO + """
void vertex() {
	p = VERTEX.xy;
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	if (wy < chao) { discard; }
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001) * 0.15915494 + 0.5;
	float borda = 1.0 - 0.04 * vn(vec2(a * 24.0, tempo * 3.0), 24.0);
	float d = r - borda;
	float linha = exp(-abs(d) * 75.0);
	float fora = exp(-max(d, 0.0) * 9.0) * smoothstep(-0.05, 0.0, d);
	float fluxo = vn(vec2(a * 32.0 - tempo * 7.0, tempo * 2.0), 32.0);
	float q = floor(tempo * 15.0);
	float liga = step(0.55, vn(vec2(a * 7.0 + q * 0.37, q), 7.0));
	float desvio = (vn(vec2(a * 90.0, q * 1.7), 90.0) - 0.5) * 0.09 + (vn(vec2(a * 23.0, q * 2.3 + 5.0), 23.0) - 0.5) * 0.12;
	float arco = liga * exp(-abs(d - 0.04 - desvio) * 160.0);
	float fat = floor(a * 56.0);
	float sai = step(0.88, h21(vec2(fat, q)));
	float x = fract(a * 56.0) - 0.5 - (vn(vec2(d * 30.0, q * 3.1 + fat), 1000.0) - 0.5) * 0.6;
	float raio = sai * (1.0 - smoothstep(0.03, 0.09, abs(x))) * step(0.0, d) * (1.0 - smoothstep(0.0, 0.22, d));
	vec3 c = cor_quente.rgb * linha * 2.0;
	c += cor.rgb * fora * (0.55 + 0.9 * fluxo);
	c += cor_quente.rgb * (arco * 1.4 + raio * 1.2);
	ALBEDO = c * forca;
}
"""

# brilho em volta do portal (atrás do redemoinho)
const SH_HALO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float tempo = 0.0;
uniform float forca = 1.0;
uniform float chao = -100.0;
uniform vec4 cor : source_color = vec4(0.6, 0.25, 1.0, 1.0);
varying vec2 p;
varying float wy;
void vertex() {
	p = VERTEX.xy;
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	if (wy < chao) { discard; }
	float r = length(p);
	float g = exp(-max(r - 1.0, 0.0) * 2.6) * smoothstep(0.8, 1.0, r);
	g *= 0.85 + 0.15 * sin(tempo * 7.0 + r * 9.0);
	ALBEDO = cor.rgb * g * 0.55 * forca;
}
"""

# luz no chão: poça de luz na frente do portal, anéis saindo, a linha onde o portal entra no chão e a onda do estouro
const SH_CHAO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float tempo = 0.0;
uniform float forca = 0.0;
uniform float base_meia = 0.0;
uniform float base_forca = 0.0;
uniform float onda = 0.0;
uniform float onda_forca = 0.0;
uniform vec4 cor : source_color = vec4(0.6, 0.25, 1.0, 1.0);
uniform vec4 cor_quente : source_color = vec4(1.0, 0.8, 1.0, 1.0);
varying vec2 q;
void vertex() {
	q = VERTEX.xz;
}
void fragment() {
	float e = length((q - vec2(0.0, 0.32)) / vec2(1.05, 0.78));
	float poca = exp(-e * e * 2.4);
	float aneis = pow(max(sin(e * 10.0 - tempo * 6.0), 0.0), 8.0) * exp(-e * 1.6) * 0.55;
	float base = exp(-abs(q.y) * 26.0) * (1.0 - smoothstep(base_meia * 0.75, base_meia + 0.06, abs(q.x))) * base_forca;
	float o = exp(-abs(length(q) - onda) * 11.0) * onda_forca * (1.0 - smoothstep(1.6, 2.3, onda));
	vec3 c = cor.rgb * (poca * 0.55 + aneis) * forca + cor_quente.rgb * (base * 1.6 + o);
	c *= 1.0 - smoothstep(2.0, 2.4, max(abs(q.x), abs(q.y)));
	ALBEDO = c;
}
"""

# faíscas puxadas em espiral para dentro do portal: tudo calculado na placa de vídeo (uma malha só, sem custo por quadro)
const SH_ESPIRAL := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float tempo = 0.0;
uniform float forca = 0.0;
uniform float chao = -100.0;
uniform vec4 cor_a : source_color = vec4(0.82, 0.49, 1.0, 1.0);
uniform vec4 cor_b : source_color = vec4(0.5, 0.91, 1.0, 1.0);
varying float brilho;
varying vec3 tinta;
varying float wy;
void vertex() {
	vec4 s = COLOR;
	float fase = fract(tempo * (0.38 + 0.5 * s.y) + s.x);
	float r = mix(1.45 + 0.75 * s.z, 0.05, pow(fase, 1.4));
	float ang = s.w * 6.2831853 + fase * (2.2 + 1.8 * s.z);
	vec3 c = vec3(cos(ang) * r, sin(ang) * r, 0.03 + 0.12 * (1.0 - fase));
	wy = (MODEL_MATRIX * vec4(c, 1.0)).y;
	brilho = smoothstep(0.0, 0.15, fase) * (1.0 - smoothstep(0.78, 1.0, fase)) * forca;
	tinta = mix(cor_a.rgb, cor_b.rgb, step(0.72, s.y));
	float tam = (0.014 + 0.022 * s.z) * (0.45 + 0.55 * (1.0 - fase));
	vec4 vc = MODELVIEW_MATRIX * vec4(c, 1.0);
	vc.xy += VERTEX.xy * tam;
	POSITION = PROJECTION_MATRIX * vc;
}
void fragment() {
	if (wy < chao) { discard; }
	vec2 d = UV * 2.0 - 1.0;
	ALBEDO = tinta * exp(-dot(d, d) * 4.5) * brilho * 2.0;
}
"""

# clarão virado para a câmera (o rasgo começando e o estouro), com anel de choque; o personagem na frente tampa
const SH_CLARAO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float forca = 0.0;
uniform float tam = 1.0;
uniform float anel = -1.0;
uniform float anel_forca = 0.0;
uniform vec4 cor : source_color = vec4(0.9, 0.72, 1.0, 1.0);
void vertex() {
	VERTEX *= tam;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float v = pow(max(1.0 - r, 0.0), 2.6);
	float raios = pow(abs(sin(atan(p.y, p.x + 0.00001) * 4.0)), 14.0) * pow(max(1.0 - r, 0.0), 1.3);
	float an = exp(-abs(r - anel) * 28.0) * anel_forca * (1.0 - smoothstep(0.85, 1.0, r));
	ALBEDO = cor.rgb * ((v * 1.6 + raios * 0.6) * forca + an);
}
"""

# por cima do personagem (material_overlay): brilho nas bordas do corpo e a faixa onde ele atravessa o portal
const SH_ENERGIA := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec4 plano = vec4(0.0, 0.0, 1.0, -1000.0);
uniform float forca = 0.0;
uniform float fatia = 0.0;
uniform float tempo = 0.0;
uniform vec4 cor : source_color = vec4(0.72, 0.38, 1.0, 1.0);
uniform vec4 cor_fatia : source_color = vec4(1.0, 0.5, 1.0, 1.0);
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vp.xyz -= normalize(vp.xyz) * 0.008;
	POSITION = PROJECTION_MATRIX * vp;
}
void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float d = dot(plano.xyz, wp) - plano.w;
	// só um fio de luz onde o corpo corta o portal: o que já saiu aparece com as cores dele (uma faixa larga
	// deixava os pedaços que saem todos brancos, parecendo soltos)
	float banda = exp(-abs(d) * 110.0) * fatia;
	float perto = exp(-max(d, 0.0) * 3.5) * step(-0.02, d);
	float linhas = 0.75 + 0.25 * sin(wp.y * 60.0 - tempo * 9.0);
	ALBEDO = cor.rgb * fres * (0.4 + 0.7 * perto) * linhas * forca + cor_fatia.rgb * banda * 1.1;
}
"""

# personagem escondido antes do portal abrir: nada é desenhado (nem sombra)
const SH_OCULTO := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
void vertex() {
	POSITION = vec4(0.0, 0.0, 2.0, 1.0);
}
void fragment() {
	ALBEDO = vec3(0.0);
}
"""

var alvo: Node3D
var t := -1.0
var som_plano := false       # vitrine do inventário (outro mundo 3D, sem ouvinte): som sem posição
var som: Node
var _anim := 0.0             # relógio dos desenhos que giram (redemoinho, aro, chão)
var _anim_esp := 0.0         # relógio das faíscas em espiral (corre mais rápido quando o portal fecha)
var _mats := {}              # MeshInstance3D -> [material_override, material_overlay] de verdade
var _modo := ""              # "oculto", "energia" ou "real"
var _p_fim := Vector3.ZERO   # lugar final do personagem (no espaço do pai dele)
var _p_ini := Vector3.ZERO   # onde ele começa (atrás do portal)
var _vel_passo := 1.0
var _andando := false
var _parou := false
var _chegou := false
var _estourou := false
var porta: Node3D
var mat_vortice: ShaderMaterial
var mat_aro: ShaderMaterial
var mat_halo: ShaderMaterial
var mat_chao: ShaderMaterial
var mat_espiral: ShaderMaterial
var mat_clarao: ShaderMaterial
var mat_energia: ShaderMaterial
var mat_oculto: ShaderMaterial
var clarao: MeshInstance3D
var faisca_aro: CPUParticles3D
var faisca_cruza: CPUParticles3D
var estouro: CPUParticles3D

static var _shaders := {}
static var _faisca: StandardMaterial3D
static var _m_disco: ArrayMesh
static var _m_aro: ArrayMesh
static var _m_espiral: ArrayMesh


## um Shader por tipo, dividido por todos os materiais: o celular monta cada programa uma vez só
static func _mat(code: String) -> ShaderMaterial:
	var sh: Shader = _shaders.get(code)
	if sh == null:
		sh = Shader.new()
		sh.code = code
		_shaders[code] = sh
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


## materiais para o aquecer do saguão (o celular monta os shaders antes da primeira entrada)
static func materiais_aquecer() -> Array:
	return [_mat(SH_VORTICE), _mat(SH_ARO), _mat(SH_HALO), _mat(SH_CHAO), _mat(SH_ESPIRAL), _mat(SH_CLARAO),
		_mat(SH_ENERGIA), _mat(SH_OCULTO), _mat_faisca()]


## faísca: pontinho redondo e suave, o mesmo material para todas
static func _mat_faisca() -> StandardMaterial3D:
	if _faisca:
		return _faisca
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.3, Color(1, 1, 1, 0.85))
	var tx := GradientTexture2D.new()
	tx.gradient = g
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(1.0, 0.5)
	tx.width = 32
	tx.height = 32
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.billboard_keep_scale = true
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = tx
	_faisca = sm
	return sm


## disco de raio 1 no plano XY (o redemoinho): o nó "porta" estica na largura e na altura do portal
static func _malha_disco() -> ArrayMesh:
	if _m_disco:
		return _m_disco
	var seg := 72
	var v := PackedVector3Array([Vector3.ZERO])
	var nr := PackedVector3Array([Vector3.BACK])
	var idx := PackedInt32Array()
	for i in seg:
		var a := TAU * float(i) / float(seg)
		v.append(Vector3(cos(a), sin(a), 0.0))
		nr.append(Vector3.BACK)
	for i in seg:
		idx.append_array([0, 1 + i, 1 + (i + 1) % seg])
	_m_disco = _malha(v, nr, idx)
	return _m_disco


## anel do raio r0 ao r1 no plano XY (o aro de energia)
static func _malha_aro() -> ArrayMesh:
	if _m_aro:
		return _m_aro
	var seg := 96
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in seg:
		var a := TAU * float(i) / float(seg)
		var d := Vector3(cos(a), sin(a), 0.0)
		v.append(d * 0.86)
		v.append(d * 1.32)
		nr.append(Vector3.BACK)
		nr.append(Vector3.BACK)
	for i in seg:
		var j := (i + 1) % seg
		idx.append_array([2 * i, 2 * i + 1, 2 * j + 1, 2 * i, 2 * j + 1, 2 * j])
	_m_aro = _malha(v, nr, idx)
	return _m_aro


static func _malha(v: PackedVector3Array, nr: PackedVector3Array, idx: PackedInt32Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## faíscas da espiral: quadradinhos com o sorteio de cada uma na cor do vértice (o shader faz o caminho)
static func _malha_espiral() -> ArrayMesh:
	if _m_espiral:
		return _m_espiral
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var cor := PackedColorArray()
	var idx := PackedInt32Array()
	var r := RandomNumberGenerator.new()
	r.seed = 5710
	var cantos := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in 96:
		var s := Color(r.randf(), r.randf(), r.randf(), r.randf())
		var b := v.size()
		for c in cantos:
			v.append(Vector3(c.x, c.y, 0.0))
			uv.append(c * 0.5 + Vector2(0.5, 0.5))
			cor.append(s)
		idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = cor
	arr[Mesh.ARRAY_INDEX] = idx
	_m_espiral = ArrayMesh.new()
	_m_espiral.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _m_espiral


func tocar(personagem: Node3D) -> void:
	alvo = personagem
	# o efeito fica no lugar final, de frente para onde o personagem olha; o portal abre atrás (-Z)
	var g := personagem.global_transform
	var fg := Vector3(g.basis.z.x, 0.0, g.basis.z.z)
	fg = fg.normalized() if fg.length() > 0.0001 else Vector3.BACK
	global_transform = Transform3D(Basis.looking_at(-fg, Vector3.UP), g.origin)
	# a caminhada no espaço do pai do personagem (a vitrine gira com o pai)
	_p_fim = personagem.position
	var fl := Vector3(personagem.transform.basis.z.x, 0.0, personagem.transform.basis.z.z)
	fl = fl.normalized() if fl.length() > 0.0001 else Vector3.BACK
	var esc := 1.0
	var pa := personagem.get_parent() as Node3D
	if pa:
		esc = maxf(pa.global_transform.basis.get_scale().x, 0.0001)
	_p_ini = _p_fim - fl * ((LONGE + ATRAS) / esc)
	var pico := 1.0 / (1.0 - (ACEL + FREIO) * 0.5)
	_vel_passo = pico * (LONGE + ATRAS) / (T_CHEGA - T_ANDA) / VEL_ANDAR
	mat_oculto = _mat(SH_OCULTO)
	mat_energia = _mat(SH_ENERGIA)
	mat_energia.render_priority = 1
	_aplica("oculto")
	personagem.position = _p_ini
	_monta_cena()
	t = 0.0
	_atualiza(0.0)
	if ResourceLoader.exists(SOM):
		if som_plano:
			var a2 := AudioStreamPlayer.new()
			a2.stream = load(SOM)
			a2.volume_db = -2.0
			som = a2
			add_child(a2)
			a2.play()
		else:
			var a3 := AudioStreamPlayer3D.new()
			a3.stream = load(SOM)
			a3.unit_size = 6.0
			a3.max_db = 3.0
			a3.volume_db = 0.0
			a3.position = Vector3(0, CY, -LONGE * 0.5)
			som = a3
			add_child(a3)
			a3.play()
	if Game.music:
		Game.music.duck(T_FIM + 0.3)


func _monta_cena() -> void:
	var chao := global_position.y
	porta = Node3D.new()
	porta.position = Vector3(0, CY, -LONGE)
	add_child(porta)
	mat_vortice = _mat(SH_VORTICE)
	mat_vortice.set_shader_parameter("chao", chao)
	_malha_em(porta, _malha_disco(), mat_vortice, Vector3.ZERO)
	mat_aro = _mat(SH_ARO)
	mat_aro.set_shader_parameter("chao", chao)
	_malha_em(porta, _malha_aro(), mat_aro, Vector3(0, 0, 0.004))
	mat_halo = _mat(SH_HALO)
	mat_halo.set_shader_parameter("chao", chao)
	var qh := QuadMesh.new()
	qh.size = Vector2(4.0, 4.0)
	_malha_em(porta, qh, mat_halo, Vector3(0, 0, -0.02))
	mat_espiral = _mat(SH_ESPIRAL)
	mat_espiral.set_shader_parameter("chao", chao)
	var esp := _malha_em(porta, _malha_espiral(), mat_espiral, Vector3.ZERO)
	esp.custom_aabb = AABB(Vector3(-2.4, -2.4, -0.1), Vector3(4.8, 4.8, 0.4))
	mat_chao = _mat(SH_CHAO)
	var pm := PlaneMesh.new()
	pm.size = Vector2(4.8, 4.8)
	_malha_em(self, pm, mat_chao, Vector3(0, 0.012, -LONGE))
	mat_clarao = _mat(SH_CLARAO)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	clarao = _malha_em(self, q, mat_clarao, Vector3(0, CY, -LONGE + 0.06))
	clarao.visible = false
	# faíscas soltando do aro e caindo (pontos em volta da borda do portal aberto)
	faisca_aro = _particulas(34, 0.75, false, Color(1.0, 0.85, 1.0), Color(0.55, 0.2, 1.0))
	var pts := PackedVector3Array()
	for i in 48:
		var a := TAU * float(i) / 48.0
		var pt := Vector3(cos(a) * RX, CY + sin(a) * RY, -LONGE + 0.02)
		if pt.y > 0.05:
			pts.append(pt)
	faisca_aro.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	faisca_aro.emission_points = pts
	faisca_aro.direction = Vector3(0, 0.3, 1)
	faisca_aro.spread = 55.0
	faisca_aro.gravity = Vector3(0, -3.2, 0)
	faisca_aro.initial_velocity_min = 0.25
	faisca_aro.initial_velocity_max = 0.9
	faisca_aro.damping_min = 0.6
	faisca_aro.damping_max = 1.2
	# faíscas saindo da superfície do portal enquanto o corpo atravessa
	faisca_cruza = _particulas(40, 0.6, false, Color(1.0, 0.92, 1.0), Color(0.6, 0.25, 1.0))
	faisca_cruza.position = Vector3(0, CY, -LONGE + 0.03)
	faisca_cruza.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	faisca_cruza.emission_box_extents = Vector3(0.26, 0.75, 0.02)
	faisca_cruza.direction = Vector3(0, 0.15, 1)
	faisca_cruza.spread = 70.0
	faisca_cruza.gravity = Vector3(0, -2.0, 0)
	faisca_cruza.initial_velocity_min = 0.6
	faisca_cruza.initial_velocity_max = 1.8
	faisca_cruza.damping_min = 1.0
	faisca_cruza.damping_max = 2.0
	# estouro no fim
	estouro = _particulas(36, 0.75, true, Color(1.0, 0.95, 1.0), Color(0.5, 0.2, 1.0))
	estouro.position = Vector3(0, CY, -LONGE + 0.05)
	estouro.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	estouro.emission_sphere_radius = 0.06
	estouro.direction = Vector3(0, 0.2, 1)
	estouro.spread = 180.0
	estouro.gravity = Vector3(0, -6.0, 0)
	estouro.initial_velocity_min = 1.4
	estouro.initial_velocity_max = 3.8
	estouro.damping_min = 0.8
	estouro.damping_max = 1.6


func _particulas(qtd: int, vida: float, uma_vez: bool, c0: Color, c1: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = qtd
	p.lifetime = vida
	p.one_shot = uma_vez
	p.explosiveness = 1.0 if uma_vez else 0.0
	p.emitting = false
	p.local_coords = false
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var rampa := Gradient.new()
	rampa.set_color(0, Color(c0.r, c0.g, c0.b, 1.0))
	rampa.set_color(1, Color(c1.r, c1.g, c1.b, 0.0))
	p.color_ramp = rampa
	var q := QuadMesh.new()
	q.size = Vector2(0.075, 0.075)
	q.material = _mat_faisca()
	p.mesh = q
	add_child(p)
	return p


func _malha_em(pai: Node3D, m: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	pai.add_child(mi)
	return mi


func _malhas() -> Array:
	var r: Array = []
	if not is_instance_valid(alvo):
		return r
	for n in alvo.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.is_visible_in_tree():
			r.append(m)
	return r


## guarda o material de verdade de cada peça (roupa que troca no meio do efeito também conta) e aplica o modo
func _aplica(modo: String) -> void:
	for m in _malhas():
		var ov = m.material_override
		var ol = m.material_overlay
		if not _mats.has(m):
			_mats[m] = [ov, ol]
		else:
			if ov != mat_oculto:
				_mats[m][0] = ov
			if ol != mat_energia:
				_mats[m][1] = ol
	for m in _mats.keys():
		if not is_instance_valid(m):
			_mats.erase(m)
			continue
		var orig: Array = _mats[m]
		var quer_ov = orig[0]
		var quer_ol = orig[1]
		if modo == "oculto":
			quer_ov = mat_oculto
			quer_ol = null
		elif modo == "energia":
			quer_ol = mat_energia
		if m.material_override != quer_ov:
			m.material_override = quer_ov
		if m.material_overlay != quer_ol:
			m.material_overlay = quer_ol
	_modo = modo


## 0..1 passando um pouco de 1 e voltando (abrir com força)
static func _volta(k: float) -> float:
	var c1 := 1.4
	return 1.0 + (c1 + 1.0) * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0)


## posição da caminhada (0..1): acelera um pouquinho, anda reto e freia no fim
static func _caminho(k: float) -> float:
	var pico := 1.0 / (1.0 - (ACEL + FREIO) * 0.5)
	if k < ACEL:
		return pico * k * k / (2.0 * ACEL)
	if k > 1.0 - FREIO:
		var u := 1.0 - k
		return 1.0 - pico * u * u / (2.0 * FREIO)
	return pico * (k - ACEL * 0.5)


func _ap() -> AnimationPlayer:
	if not is_instance_valid(alvo):
		return null
	return alvo.get_node_or_null("DZAnim") as AnimationPlayer


func _process(delta: float) -> void:
	if t < 0.0:
		return
	t += delta
	_atualiza(delta)


func _atualiza(delta: float) -> void:
	_anim += delta
	if not is_instance_valid(alvo):
		_fim()
		return
	if _modo != "real":
		_aplica(_modo)
	# ---- tamanho do portal: rasgo crescendo em pé, abrindo, aberto respirando, fechando numa linha e num ponto
	var sx := 0.0
	var sy := 0.0
	var branco := 0.0
	if t >= T_RASGO and t < T_RASGADO:
		var k := (t - T_RASGO) / (T_RASGADO - T_RASGO)
		sy = 1.0 - pow(1.0 - k, 3.0)
		sx = LINHA
		branco = 1.0
	elif t >= T_RASGADO and t < T_ABERTO:
		var k := (t - T_RASGADO) / (T_ABERTO - T_RASGADO)
		sy = 1.0
		sx = lerpf(LINHA, 1.0, _volta(k))
		branco = 1.0 - clampf(k / 0.45, 0.0, 1.0)
	elif t >= T_ABERTO and t < T_FECHA:
		sy = 1.0
		sx = 1.0
	elif t >= T_FECHA and t < T_LINHA:
		var k := (t - T_FECHA) / (T_LINHA - T_FECHA)
		sy = 1.0 + 0.04 * k
		sx = lerpf(1.0, LINHA, k * k)
		branco = clampf((k - 0.5) / 0.5, 0.0, 1.0) * 0.9
	elif t >= T_LINHA and t < T_ESTOURO:
		var k := (t - T_LINHA) / (T_ESTOURO - T_LINHA)
		sy = lerpf(1.04, 0.0, k * k)
		sx = LINHA
		branco = 1.0
	if t > T_ABERTO - 0.12 and t < T_FECHA:
		sx *= 1.0 + 0.012 * sin(_anim * 8.0)
		sy *= 1.0 + 0.008 * sin(_anim * 8.0 + 1.3)
	porta.visible = sy > 0.002 and sx > 0.002
	porta.scale = Vector3(RX * maxf(sx, 0.002), RY * maxf(sy, 0.002), 1.0)
	var aberto := clampf(sx, 0.0, 1.0)
	mat_vortice.set_shader_parameter("tempo", _anim)
	mat_vortice.set_shader_parameter("branco", branco)
	mat_aro.set_shader_parameter("tempo", _anim)
	var f_aro := 1.0 + 0.4 * branco
	mat_aro.set_shader_parameter("forca", f_aro * (0.92 + 0.08 * sin(_anim * 23.0)))
	var f_halo := 0.6 + 0.6 * aberto
	if t > T_TOCA and t < T_FECHA:
		f_halo += 0.7 * exp(-(t - T_TOCA) * 4.0)
	mat_halo.set_shader_parameter("tempo", _anim)
	mat_halo.set_shader_parameter("forca", f_halo)
	# onda no redemoinho quando o corpo encosta
	mat_vortice.set_shader_parameter("onda_t", (t - T_TOCA) if t >= T_TOCA else -1.0)
	# faíscas em espiral: aparecem com o portal aberto e são sugadas mais rápido quando ele fecha
	var puxa := 1.0
	if t > T_FECHA:
		puxa = 1.0 + 2.5 * clampf((t - T_FECHA) / (T_LINHA - T_FECHA), 0.0, 1.0)
	_anim_esp += delta * puxa
	var f_esp := 0.0
	if t > T_RASGADO + 0.1 and t < T_LINHA:
		f_esp = clampf((t - T_RASGADO - 0.1) / 0.35, 0.0, 1.0)
	mat_espiral.set_shader_parameter("tempo", _anim_esp)
	mat_espiral.set_shader_parameter("forca", f_esp)
	# chão: poça de luz e a linha onde o portal entra no chão; onda do estouro
	var f_chao := 0.0
	if t > T_RASGADO and t < T_ESTOURO:
		f_chao = clampf((t - T_RASGADO) / (T_ABERTO - T_RASGADO), 0.0, 1.0)
		if t > T_FECHA:
			f_chao *= lerpf(1.0, 0.35, clampf((t - T_FECHA) / (T_ESTOURO - T_FECHA), 0.0, 1.0))
	elif t >= T_ESTOURO:
		f_chao = 0.35 * (1.0 - clampf((t - T_ESTOURO) / 0.5, 0.0, 1.0))
	var meia := 0.0
	var ry := RY * sy
	if ry > CY and porta.visible:
		var dy := CY / ry
		meia = RX * maxf(sx, 0.0) * sqrt(maxf(1.0 - dy * dy, 0.0))
	mat_chao.set_shader_parameter("tempo", _anim)
	mat_chao.set_shader_parameter("forca", f_chao)
	mat_chao.set_shader_parameter("base_meia", meia)
	mat_chao.set_shader_parameter("base_forca", 1.0 if meia > 0.0 else 0.0)
	if t >= T_ESTOURO:
		var k := clampf((t - T_ESTOURO) / 0.6, 0.0, 1.0)
		mat_chao.set_shader_parameter("onda", 0.1 + 2.2 * sqrt(k))
		mat_chao.set_shader_parameter("onda_forca", 1.6 * (1.0 - k))
	# faíscas do aro e da travessia
	faisca_aro.emitting = t > T_ABERTO - 0.05 and t < T_FECHA
	faisca_cruza.emitting = t > T_TOCA and t < T_TOCA + 0.5
	# clarões: o começo do rasgo e o estouro
	var fc := 0.0
	var tam := 1.0
	var an := -1.0
	var an_f := 0.0
	if t < 0.32:
		var k := t / 0.32
		fc = (k / 0.15) if k < 0.15 else pow(1.0 - (k - 0.15) / 0.85, 2.0)
		fc *= 0.8
		tam = 0.55 + 0.4 * k
	elif t >= T_ESTOURO and t < T_ESTOURO + 0.55:
		var k := (t - T_ESTOURO) / 0.55
		fc = (k / 0.08) if k < 0.08 else pow(1.0 - (k - 0.08) / 0.92, 2.2)
		fc *= 1.3
		tam = 1.5 + 1.1 * k
		an = 0.12 + 0.85 * sqrt(k)
		an_f = 1.1 * (1.0 - k)
	clarao.visible = fc > 0.001 or an_f > 0.001
	mat_clarao.set_shader_parameter("forca", fc)
	mat_clarao.set_shader_parameter("tam", tam)
	mat_clarao.set_shader_parameter("anel", an)
	mat_clarao.set_shader_parameter("anel_forca", an_f)
	if t >= T_ESTOURO and not _estourou:
		_estourou = true
		estouro.restart()
		estouro.emitting = true
	# ---- personagem: escondido até o portal abrir; anda para fora; brilho de energia apagando
	if t >= T_VISIVEL and _modo == "oculto":
		_aplica("energia")
	if t >= T_CHEGA + 0.4 and _modo == "energia":
		_aplica("real")
	if t < T_CHEGA:
		var k := clampf((t - T_ANDA) / (T_CHEGA - T_ANDA), 0.0, 1.0)
		alvo.position = _p_ini.lerp(_p_fim, _caminho(k))
	elif not _chegou:
		_chegou = true
		alvo.position = _p_fim
	# anda (a animação na velocidade do caminho, sem patinar) e no fim do caminho volta para o parado do saguão
	var ap := _ap()
	if ap and t >= T_ANDA and not _parou:
		if t >= T_CHEGA - 0.28:
			_parou = true
			if ap.has_animation("IdleLobby"):
				ap.play("IdleLobby", 0.4)
		elif not _andando or String(ap.current_animation) != "Walk":
			_andando = true
			if ap.has_animation("Walk"):
				ap.play("Walk", 0.12, _vel_passo)
	if _modo == "energia":
		var n := global_transform.basis.z.normalized()
		var centro := porta.global_position
		mat_energia.set_shader_parameter("plano", Vector4(n.x, n.y, n.z, n.dot(centro)))
		mat_energia.set_shader_parameter("tempo", _anim)
		mat_energia.set_shader_parameter("fatia", 1.0 if (t > T_ANDA and t < T_CHEGA) else 0.0)
		var fe := 1.0
		if t > T_ANDA + 0.55:
			fe = 1.0 - clampf((t - T_ANDA - 0.55) / (T_CHEGA + 0.35 - T_ANDA - 0.55), 0.0, 1.0)
		mat_energia.set_shader_parameter("forca", fe)
	if t >= T_FIM:
		_fim()


func _fim() -> void:
	t = -1.0
	_aplica("real")
	_solta_personagem()
	terminou.emit()
	queue_free()


## devolve o personagem parado no lugar final (fim normal ou efeito apagado no meio)
func _solta_personagem() -> void:
	if not is_instance_valid(alvo):
		return
	alvo.position = _p_fim
	var ap := _ap()
	if ap and ap.is_inside_tree() and String(ap.current_animation) == "Walk" and ap.has_animation("IdleLobby"):
		ap.play("IdleLobby", 0.2)


func _exit_tree() -> void:
	if _modo != "real" and _modo != "":
		_aplica("real")
	if t >= 0.0:
		t = -1.0
		_solta_personagem()
