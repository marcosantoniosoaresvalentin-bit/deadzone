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
uniform vec4 decal = vec4(-0.95, 0.46, 0.85, 1.06);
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

static var _mats := {}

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
