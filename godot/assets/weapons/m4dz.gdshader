// Material único da M4 do Deadzone (montada por tools/build_m4.gd). Cada vértice traz:
//  COLOR.r = peça: 0 alumínio anodizado, 1 polímero, 2 polímero pontilhado, 3 aço fosfatizado, 4 aço polido,
//            5 borracha, 6 ponto luminoso da massa, 7 furo escuro, 8 polímero do pente
//  COLOR.g = quina (ali o anodizado gasta e o metal aparece); COLOR.b = oclusão dos cantos (feita no computador)
// Texturas de detalhe (repetem a cada 5 cm): tex_n = relevo fino do metal (RG) e pontilhado (BA);
// tex_v = manchas (R), desgaste (G), variação da rugosidade (B) e riscos finos (A).
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
#include "res://assets/weapons/skins/arma_skin.gdshaderinc"
// papel de cada peça na skin (0 não muda, 1 corpo, 2 guarnição, 3 detalhe)
const int SK_PAPEL[16] = int[16](1, 2, 2, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0);
uniform float clarear : hint_range(0.5, 3.0) = 1.35;

const vec3 COR[9] = vec3[9](
	vec3(0.036, 0.037, 0.040),
	vec3(0.042, 0.043, 0.045),
	vec3(0.040, 0.041, 0.043),
	vec3(0.050, 0.051, 0.053),
	vec3(0.48, 0.49, 0.51),
	vec3(0.024, 0.024, 0.025),
	vec3(0.55, 0.95, 0.20),
	vec3(0.005, 0.005, 0.005),
	vec3(0.038, 0.039, 0.041)
);
// rugosidade, metal, quanto a quina gasta
const vec3 PAR[9] = vec3[9](
	vec3(0.44, 0.45, 1.0),
	vec3(0.60, 0.0, 0.35),
	vec3(0.80, 0.0, 0.15),
	vec3(0.38, 0.75, 0.85),
	vec3(0.22, 1.0, 0.0),
	vec3(0.88, 0.0, 0.0),
	vec3(0.50, 0.0, 0.0),
	vec3(0.95, 0.0, 0.0),
	vec3(0.64, 0.0, 0.3)
);
// cor da quina gasta
const vec3 GASTO[9] = vec3[9](
	vec3(0.40, 0.41, 0.43),
	vec3(0.075, 0.076, 0.08),
	vec3(0.075, 0.076, 0.08),
	vec3(0.38, 0.39, 0.41),
	vec3(0.48, 0.49, 0.51),
	vec3(0.03, 0.03, 0.03),
	vec3(0.55, 0.95, 0.20),
	vec3(0.005, 0.005, 0.005),
	vec3(0.07, 0.071, 0.075)
);

void vertex() {
	sk_p = VERTEX;
	sk_n = NORMAL;
}

void fragment() {
	int id = clamp(int(COLOR.r * 15.0 + 0.5), 0, 8);
	vec4 dn = texture(tex_n, UV);
	vec4 dv = texture(tex_v, UV);
	vec3 par = PAR[id];
	float metal = step(0.3, par.y);
	vec3 c = COR[id] * clarear * (0.88 + 0.24 * dv.r);
	float w = COLOR.g * par.z * smoothstep(0.40, 0.62, dv.g);
	float sc = dv.a * par.z * 0.5;
	float k = max(w, sc);
	c = mix(c, GASTO[id] * clarear, k);
	ALBEDO = c;
	ROUGHNESS = clamp(mix(par.x + (dv.b - 0.5) * 0.18, 0.3, k), 0.12, 1.0);
	METALLIC = mix(par.y, 1.0, k * metal);
	SPECULAR = 0.5;
	AO = COLOR.b;
	AO_LIGHT_AFFECT = 0.3;
	vec2 g = id == 2 ? dn.ba : dn.rg;
	NORMAL_MAP = vec3((g - 0.5) * (id == 2 ? 1.0 : 0.4) + 0.5, 1.0);
	if (id == 6) {
		EMISSION = COR[6] * 2.4;
	}
	// skin de material por cima (arma_skin.gdshaderinc)
	vec3 sk_al = ALBEDO;
	float sk_ru = ROUGHNESS;
	float sk_me = METALLIC;
	vec3 sk_em = EMISSION;
	sk_pinta(id, SK_PAPEL[id], COLOR, UV, sk_p, sk_n, sk_al, sk_ru, sk_me, sk_em);
	ALBEDO = sk_al;
	ROUGHNESS = sk_ru;
	METALLIC = sk_me;
	EMISSION = sk_em;
}
