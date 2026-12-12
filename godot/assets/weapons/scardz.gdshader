// Material único da SCAR do Deadzone (montada por tools/build_scar.gd). Cada vértice traz:
//  COLOR.r = peça: 0 alumínio pintado cor de areia, 1 polímero grafite, 2 polímero pontilhado, 3 aço fosfatizado,
//            4 aço polido, 5 borracha, 6 ponto amarelo da massa, 7 furo escuro, 8 polímero do pente, 9 latão (cartuchos)
//  COLOR.g = quina (ali a pintura gasta e o alumínio aparece); COLOR.b = oclusão dos cantos (feita no computador)
// Texturas de detalhe (as da M4, repetem a cada 5 cm): tex_n = relevo fino (RG) e pontilhado (BA);
// tex_v = manchas (R), desgaste (G), variação da rugosidade (B) e riscos finos (A).
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
#include "res://assets/weapons/skins/arma_skin.gdshaderinc"
// papel de cada peça na skin (0 não muda, 1 corpo, 2 guarnição, 3 detalhe)
const int SK_PAPEL[16] = int[16](1, 2, 2, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0);
uniform float clarear : hint_range(0.5, 4.0) = 1.35;

const vec3 COR[10] = vec3[10](
	vec3(0.25, 0.188, 0.112),
	vec3(0.040, 0.042, 0.045),
	vec3(0.036, 0.038, 0.040),
	vec3(0.050, 0.051, 0.053),
	vec3(0.48, 0.49, 0.51),
	vec3(0.024, 0.024, 0.025),
	vec3(1.0, 0.78, 0.10),
	vec3(0.005, 0.005, 0.005),
	vec3(0.034, 0.035, 0.038),
	vec3(0.42, 0.29, 0.10)
);
// rugosidade, metal, quanto a quina gasta
const vec3 PAR[10] = vec3[10](
	vec3(0.56, 0.0, 0.5),
	vec3(0.62, 0.0, 0.3),
	vec3(0.82, 0.0, 0.12),
	vec3(0.38, 0.75, 0.85),
	vec3(0.22, 1.0, 0.0),
	vec3(0.88, 0.0, 0.0),
	vec3(0.50, 0.0, 0.0),
	vec3(0.95, 0.0, 0.0),
	vec3(0.64, 0.0, 0.3),
	vec3(0.36, 1.0, 0.0)
);
// cor da quina gasta (rgb) e se ali aparece metal (a)
const vec4 GASTO[10] = vec4[10](
	vec4(0.40, 0.40, 0.41, 1.0),
	vec4(0.075, 0.077, 0.08, 0.0),
	vec4(0.07, 0.072, 0.075, 0.0),
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.48, 0.49, 0.51, 1.0),
	vec4(0.03, 0.03, 0.03, 0.0),
	vec4(1.0, 0.78, 0.10, 0.0),
	vec4(0.005, 0.005, 0.005, 0.0),
	vec4(0.07, 0.071, 0.075, 0.0),
	vec4(0.42, 0.29, 0.10, 1.0)
);

void vertex() {
	sk_p = VERTEX;
	sk_n = NORMAL;
}

void fragment() {
	int id = clamp(int(COLOR.r * 15.0 + 0.5), 0, 9);
	vec4 dn = texture(tex_n, UV);
	vec4 dv = texture(tex_v, UV);
	vec3 par = PAR[id];
	vec4 gw = GASTO[id];
	// ícone do inventário (clarear alto): a areia clareia menos e o grafite vira um cinza que lê no fundo escuro
	float icon = smoothstep(2.0, 3.0, clarear);
	bool warm = id == 0 || id == 9;
	float cl = warm ? mix(clarear, 1.35 + (clarear - 1.35) * 0.3, icon) : clarear * (1.0 + 0.45 * icon);
	// a pintura areia é lisa: mancha, riscos e relevo bem mais fracos que no polímero e no aço
	float sand = id == 0 ? 1.0 : 0.0;
	vec3 c = COR[id] * cl * (1.0 + (dv.r - 0.5) * mix(0.24, 0.1, sand));
	float w = COLOR.g * par.z * smoothstep(0.40, 0.62, dv.g);
	float k = max(w, dv.a * par.z * mix(0.35, 0.16, sand));
	c = mix(c, gw.rgb * cl, k);
	// no ícone a areia e o latão perdem um pouco da saturação (senão viram amarelo-ouro no fundo escuro)
	c = warm ? mix(c, vec3(dot(c, vec3(0.299, 0.587, 0.114))), 0.3 * icon) : c;
	ALBEDO = c;
	ROUGHNESS = clamp(mix(par.x + (dv.b - 0.5) * 0.18, 0.35, k), 0.12, 1.0);
	METALLIC = mix(par.y, gw.a, k);
	SPECULAR = 0.5;
	AO = COLOR.b;
	AO_LIGHT_AFFECT = 0.3;
	vec2 g = id == 2 ? dn.ba : dn.rg;
	NORMAL_MAP = vec3((g - 0.5) * (id == 2 ? 1.0 : mix(0.4, 0.14, sand)) + 0.5, 1.0);
	if (id == 6) {
		ALBEDO = COR[6] * 0.25;
		EMISSION = COR[6] * 0.9;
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
