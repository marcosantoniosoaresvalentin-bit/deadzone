// metal anodizado fosco das armas com modelo próprio: usa as texturas do modelo (cor, rugosidade/metal,
// relevo) e acrescenta um granulado fino de metal preso na própria arma (não "anda" quando ela se mexe)
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rel : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float fosco : hint_range(0.0, 1.0) = 0.62;
uniform float metal_k : hint_range(0.0, 1.0) = 0.45;
uniform float relevo : hint_range(0.0, 3.0) = 1.7;
uniform float grao : hint_range(0.0, 1.0) = 0.3;
uniform float quinas : hint_range(0.0, 40.0) = 14.0;

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x);
	float b = mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x);
	float c = mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x);
	float d = mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

void fragment() {
	vec3 c = texture(tex_cor, UV).rgb;
	vec3 o = texture(tex_orm, UV).rgb;
	float g = noise3(lpos * 1400.0) * 0.55 + noise3(lpos * 380.0) * 0.3 + noise3(lpos * 90.0) * 0.15;
	// cor um pouco mais neutra (sem o azul do céu refletido) com variação fina
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(lum), c, 0.25) * 1.12;
	ALBEDO = c * (1.0 + (g - 0.5) * grao * 1.6);
	METALLIC = clamp(o.b * metal_k, 0.0, 1.0);
	ROUGHNESS = clamp(mix(o.g, 1.0, fosco) + (g - 0.5) * grao, 0.3, 0.95);
	// quinas: onde a superfície dobra rápido o metal fica gasto (mais claro e liso), o que marca as arestas
	float q = smoothstep(0.15, 0.7, length(fwidth(NORMAL)) * quinas);
	q *= smoothstep(0.35, 0.75, g + 0.25);
	ALBEDO = mix(ALBEDO, vec3(0.36, 0.365, 0.37), q * 0.65);
	METALLIC = mix(METALLIC, 0.95, q);
	ROUGHNESS = mix(ROUGHNESS, 0.32, q);
	SPECULAR = 0.45;
	NORMAL_MAP = texture(tex_rel, UV).rgb;
	NORMAL_MAP_DEPTH = relevo;
}
