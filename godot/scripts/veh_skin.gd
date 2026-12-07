## Skins de veículo. "inferno": pintura do buggy (candy vermelho que vira roxo/magenta para trás, com brilho
## metálico), duas faixas douradas no capô/teto e o grafite DEADZONE nas duas laterais. A textura original do
## buggy é um atlas picado (fotogrametria), então a pintura é feita pela posição na carroceria (espaço do
## modelo) e não pelo UV; a luminância da textura original é mantida para não perder os detalhes.
extends RefCounted

const GRAF := "res://assets/vehicles/skins/buggy_grafite.png"
const SHADER := """
shader_type spatial;
uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform sampler2D graf : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 decal = vec4(-0.6, 0.52, 0.7, 0.875);
varying vec3 P;
varying vec3 N;
void vertex() { P = VERTEX; N = NORMAL; }
void fragment() {
	vec3 t = texture(base_tex, UV).rgb;
	float l = dot(t, vec3(0.3, 0.59, 0.11));
	float zf = clamp((P.z + 1.95) / 3.9, 0.0, 1.0);
	vec3 front = vec3(0.78, 0.03, 0.10);
	vec3 mid = vec3(0.62, 0.02, 0.42);
	vec3 rear = vec3(0.30, 0.04, 0.70);
	vec3 paint = zf > 0.5 ? mix(mid, front, smoothstep(0.5, 0.9, zf)) : mix(rear, mid, smoothstep(0.1, 0.5, zf));
	float pm = smoothstep(0.09, 0.17, l) * (1.0 - smoothstep(0.75, 0.9, l));
	vec3 col = mix(t * 0.55, paint * (0.35 + l * 2.1), pm);
	float ax = abs(P.x);
	float st = (step(0.07, ax) - step(0.15, ax)) * smoothstep(0.55, 0.75, N.y);
	col = mix(col, vec3(1.0, 0.72, 0.16) * (0.55 + l * 1.1), st * pm);
	float side = N.x * sign(P.x);
	float len = decal.z - decal.x;
	float u = P.x > 0.0 ? (decal.z - P.z) / len : (P.z - decal.x) / len;
	float v = 1.0 - (P.y - decal.y) / (decal.w - decal.y);
	vec4 g = vec4(0.0);
	if (side > 0.2 && ax > 0.38 && u > 0.0 && u < 1.0 && v > 0.0 && v < 1.0) g = texture(graf, vec2(u, v));
	col = mix(col, g.rgb * (0.75 + l * 0.5), g.a);
	ALBEDO = col;
	METALLIC = mix(0.25, 0.75, pm * (1.0 - g.a));
	ROUGHNESS = mix(0.65, 0.3, pm);
	SPECULAR = 0.6;
}
"""

## avião "aurora": fuselagem em degradê (violeta no nariz, azul no meio, turquesa na cauda), barriga escura,
## asas com faixas neon nas pontas e friso dourado, leme em degradê magenta para dourado com faixas, e o
## grafite (boca de tubarão, faixas de tinta neon, estrelas) nas duas laterais. Posições em metros no espaço
## do modelo plane.glb: nariz em z -11,2, cauda em z 17,8, asa em x -19,8..19,9, leme de y 5,5 a 11,6.
const PLANE_GRAF := "res://assets/vehicles/skins/aviao_grafite.png"
const PLANE_FRONT := "res://assets/vehicles/skins/aviao_boca_frente.png"
const PLANE_DEFAULT := "aurora"
const PLANE_SHADER := """
shader_type spatial;
uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform sampler2D graf : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D graf_front : source_color, filter_linear_mipmap, repeat_disable;
uniform mat4 xf;
uniform float body = 1.0;
uniform float glass = 0.0;
varying vec3 P;
varying vec3 N;
void vertex() { P = (xf * vec4(VERTEX, 1.0)).xyz; N = normalize(mat3(xf) * NORMAL); }
void fragment() {
	// detalhe da textura original bem borrado (some com letras e insígnias, ficam só as manchas)
	float l = dot(textureLod(base_tex, UV, 4.0).rgb, vec3(0.3, 0.59, 0.11));
	float sh = 0.82 + (l - 0.4) * 0.6;
	float zf = clamp((P.z + 11.2) / 29.0, 0.0, 1.0);
	vec3 c_nose = vec3(0.34, 0.05, 0.62);
	vec3 c_mid = vec3(0.04, 0.10, 0.48);
	vec3 c_tail = vec3(0.0, 0.48, 0.58);
	vec3 paint = zf < 0.45 ? mix(c_nose, c_mid, smoothstep(0.0, 0.45, zf)) : mix(c_mid, c_tail, smoothstep(0.45, 1.0, zf));
	float fus0 = body > 0.5 || glass > 0.5 || (abs(P.x) < 3.2 && P.y < 2.8) ? 1.0 : 0.0;
	paint = mix(paint, vec3(0.03, 0.03, 0.07), smoothstep(-0.1, -0.6, N.y) * fus0);
	float ax = abs(P.x);
	float gold = 0.0;
	// carenagens do trem de pouso (peças de asa coladas na fuselagem, embaixo) seguem a pintura da fuselagem
	float fus = body > 0.5 || glass > 0.5 || (ax < 3.2 && P.y < 2.8) ? 1.0 : 0.0;
	if (fus < 0.5) {
		// asa: degradê até a ponta, faixas neon em V perto da ponta e friso dourado na borda da frente
		float wf = clamp((ax - 2.5) / 12.0, 0.0, 1.0);
		paint = mix(vec3(0.0, 0.38, 0.52), vec3(0.42, 0.05, 0.66), smoothstep(0.0, 1.0, wf));
		// friso magenta na borda de trás da asa
		if (P.y > 1.5 && P.y < 5.0 && ax > 3.4 && P.z > 2.6 && P.z < 3.3) paint = vec3(1.0, 0.16, 0.74);
		float k = ax - 14.0 + (P.z + 3.0) * 0.45;
		if (ax > 13.0 && P.y > 1.5 && P.y < 5.0) {
			float band = fract(k / 1.6);
			if (band < 0.34) paint = vec3(0.0, 0.88, 1.0);
			else if (band > 0.5 && band < 0.84) paint = vec3(1.0, 0.16, 0.74);
		}
		if (ax > 3.5 && P.z < -2.6 && P.z > -4.6 && P.y > 1.5 && P.y < 5.0 && N.z < -0.3) gold = 1.0;
		// leme e estabilizadores
		if (P.z > 12.0 && P.y > 3.8) {
			float hf = clamp((P.y - 5.0) / 6.6, 0.0, 1.0);
			paint = mix(vec3(0.55, 0.04, 0.62), vec3(1.0, 0.2, 0.55), smoothstep(0.0, 0.5, hf));
			paint = mix(paint, vec3(1.0, 0.72, 0.12), smoothstep(0.5, 1.0, hf));
			float st = fract((P.y + P.z * 0.6) / 1.4);
			if (P.y > 5.4 && st < 0.12) paint = vec3(0.02);
			if (P.y < 5.4 && ax > 1.0) {
				float sb = fract((ax + P.z * 0.5) / 1.8);
				paint = sb < 0.4 ? vec3(0.0, 0.88, 1.0) : vec3(0.30, 0.05, 0.62);
			}
		}
	}
	// céu estrelado pintado por cima (pontinhos neon espalhados)
	vec2 cell = floor(vec2(P.x + P.y * 0.7, P.z) / 0.55);
	float h = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 f = fract(vec2(P.x + P.y * 0.7, P.z) / 0.55) - 0.5;
	float dotm = (h > 0.93 && length(f) < 0.05 + (h - 0.93) * 2.5) ? 1.0 : 0.0;
	vec3 dc = h > 0.98 ? vec3(1.0, 0.8, 0.2) : (h > 0.955 ? vec3(0.0, 0.9, 1.0) : vec3(1.0, 0.3, 0.8));
	paint = mix(paint, dc, dotm * (1.0 - smoothstep(-0.1, -0.5, N.y)));
	vec3 col = mix(paint * sh, vec3(1.0, 0.75, 0.2) * sh, gold);
	vec4 g = vec4(0.0);
	// lateral (projeção de lado) e bico (projeção de frente: a boca fecha de um lado ao outro)
	float ws = smoothstep(0.25, 0.5, abs(N.x));
	float wf = smoothstep(0.15, 0.45, -N.z) * (1.0 - step(-8.8, P.z));
	if (fus > 0.5 && P.y < 4.7) {
		if (ws >= wf && abs(N.x) > 0.3) {
			float u = (17.6 - P.z) / 28.8;
			float v = (6.0 - P.y) / 5.8;
			if (u > 0.0 && u < 1.0 && v > 0.0 && v < 1.0) g = texture(graf, vec2(u, v));
		} else if (wf > 0.0) {
			vec2 fu = vec2((2.2 - P.x) / 4.4, (2.8 - P.y) / 2.6);
			if (fu.x > 0.0 && fu.x < 1.0 && fu.y > 0.0 && fu.y < 1.0) g = texture(graf_front, fu);
		}
	}
	col = mix(col, g.rgb * (0.85 + (l - 0.4) * 0.3), g.a);
	// vidros: as duas janelinhas de baixo do bico (dentro da boca) viram pintura; o resto é vidro escuro
	float is_glass = glass * (P.y < 2.5 && P.z < -9.5 ? 0.0 : 1.0);
	ALBEDO = mix(col, vec3(0.03, 0.05, 0.08), is_glass);
	METALLIC = mix(mix(0.55, 0.15, g.a), 0.9, is_glass);
	ROUGHNESS = mix(mix(0.32, 0.5, g.a), 0.08, is_glass);
	SPECULAR = 0.6;
}
"""

static var _mats := {}
static var _plane_sh: Shader

## material da carroceria do buggy com a skin (base = material original, para reaproveitar a textura)
static func buggy_mat(base: Material, skin := "inferno") -> Material:
	if _mats.has(skin):
		return _mats[skin]
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	sm.shader = sh
	if base is BaseMaterial3D:
		sm.set_shader_parameter("base_tex", (base as BaseMaterial3D).albedo_texture)
	sm.set_shader_parameter("graf", load(GRAF))
	_mats[skin] = sm
	return sm

## aplica a skin no modelo do buggy (nó com o filho "corpo")
static func apply_buggy(model: Node, skin := "inferno") -> void:
	var c: MeshInstance3D = model.find_child("corpo", true, false) as MeshInstance3D
	if c == null or c.mesh == null:
		return
	c.material_override = buggy_mat(c.mesh.surface_get_material(0), skin)

## aplica a skin no avião (raiz do plane.glb instanciado), antes das hélices ganharem pivô. Cada peça do
## modelo tem escala própria; o material recebe a transformação da peça até a raiz para pintar em metros.
static func apply_plane(model: Node3D, skin := PLANE_DEFAULT) -> void:
	if skin != "aurora":
		return
	if _plane_sh == null:
		_plane_sh = Shader.new()
		_plane_sh.code = PLANE_SHADER
	var gtex: Texture2D = load(PLANE_GRAF)
	var ftex: Texture2D = load(PLANE_FRONT)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var base := m.mesh.surface_get_material(0)
		var nm := base.resource_name if base else ""
		if nm == "Interior":
			continue
		var tr := Transform3D()
		var n: Node = m
		while n != null and n != model:
			tr = (n as Node3D).transform * tr
			n = n.get_parent()
		var sm := ShaderMaterial.new()
		sm.shader = _plane_sh
		if base is BaseMaterial3D:
			sm.set_shader_parameter("base_tex", (base as BaseMaterial3D).albedo_texture)
		sm.set_shader_parameter("graf", gtex)
		sm.set_shader_parameter("graf_front", ftex)
		sm.set_shader_parameter("glass", 1.0 if nm == "Glass" else 0.0)
		sm.set_shader_parameter("xf", Projection(tr))
		sm.set_shader_parameter("body", 1.0 if nm == "Main" else 0.0)
		m.material_override = sm
