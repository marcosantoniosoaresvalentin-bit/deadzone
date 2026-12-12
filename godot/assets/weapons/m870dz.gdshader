// Material único da M870 do Deadzone (montada por tools/build_m870.gd). Cada vértice traz:
//  COLOR.r = peça: 0 caixa em cerakote bronze queimado, 1 polímero cinza-lobo, 2 polímero cinza-lobo áspero,
//            3 aço fosfatizado, 4 aço polido, 5 borracha, 6 ponto amarelo da massa, 7 furo escuro,
//            8 plástico vermelho dos cartuchos, 9 alumínio anodizado preto, 10 latão, 11 tinta branca
//  COLOR.g = quina (ali o acabamento gasta: aço claro debaixo do bronze e do preto, polímero desbotado)
//  COLOR.b = oclusão dos cantos (feita no computador)
//  COLOR.a = 0 na telha, nas barras de ação e no ferrolho: andam juntos para trás (+Z) com "bomba" (m) ao bombear
// Texturas de detalhe (as da M4, repetem a cada 5 cm): tex_n = relevo fino (RG) e pontilhado (BA);
// tex_v = manchas (R), desgaste (G), variação da rugosidade (B) e riscos finos (A).
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
#include "res://assets/weapons/skins/arma_skin.gdshaderinc"
// papel de cada peça na skin (0 não muda, 1 corpo, 2 guarnição, 3 detalhe)
const int SK_PAPEL[16] = int[16](1, 2, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
uniform float clarear : hint_range(0.5, 4.0) = 1.35;
uniform float bomba = 0.0;

const vec3 COR[12] = vec3[12](
	vec3(0.105, 0.072, 0.040),
	vec3(0.070, 0.073, 0.076),
	vec3(0.062, 0.065, 0.068),
	vec3(0.050, 0.051, 0.053),
	vec3(0.48, 0.49, 0.51),
	vec3(0.024, 0.024, 0.025),
	vec3(1.0, 0.86, 0.08),
	vec3(0.005, 0.005, 0.005),
	vec3(0.30, 0.026, 0.020),
	vec3(0.030, 0.031, 0.034),
	vec3(0.50, 0.36, 0.13),
	vec3(0.62, 0.62, 0.58)
);
// rugosidade, metal, quanto a quina gasta
const vec3 PAR[12] = vec3[12](
	vec3(0.48, 0.3, 0.75),
	vec3(0.62, 0.0, 0.22),
	vec3(0.86, 0.0, 0.1),
	vec3(0.38, 0.75, 0.85),
	vec3(0.22, 1.0, 0.0),
	vec3(0.88, 0.0, 0.0),
	vec3(0.50, 0.0, 0.0),
	vec3(0.95, 0.0, 0.0),
	vec3(0.42, 0.0, 0.25),
	vec3(0.50, 0.35, 0.6),
	vec3(0.30, 1.0, 0.0),
	vec3(0.70, 0.0, 0.0)
);
// cor da quina gasta (rgb) e se ali aparece metal (a)
const vec4 GASTO[12] = vec4[12](
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.13, 0.135, 0.14, 0.0),
	vec4(0.12, 0.125, 0.13, 0.0),
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.48, 0.49, 0.51, 1.0),
	vec4(0.03, 0.03, 0.03, 0.0),
	vec4(1.0, 0.86, 0.08, 0.0),
	vec4(0.005, 0.005, 0.005, 0.0),
	vec4(0.48, 0.07, 0.055, 0.0),
	vec4(0.40, 0.40, 0.42, 1.0),
	vec4(0.50, 0.36, 0.13, 1.0),
	vec4(0.62, 0.62, 0.58, 0.0)
);

void vertex() {
	sk_p = VERTEX;
	sk_n = NORMAL;
	VERTEX.z += bomba * (1.0 - COLOR.a);
}

void fragment() {
	int id = clamp(int(COLOR.r * 15.0 + 0.5), 0, 11);
	vec4 dn = texture(tex_n, UV);
	vec4 dv = texture(tex_v, UV);
	vec3 par = PAR[id];
	vec4 gw = GASTO[id];
	// ícone do inventário (clarear alto): o preto vira um cinza que lê no fundo escuro; o bronze e o polímero
	// cinza já são claros (clareiam menos) e o cartucho, o latão e a tinta quase não clareiam (senão estouram)
	float icon = smoothstep(2.0, 3.0, clarear);
	bool light = id <= 2;
	bool warm = id == 8 || id >= 10;
	float cl = warm ? mix(clarear, 1.35 + (clarear - 1.35) * 0.3, icon) : clarear * (1.0 + (light ? 0.0 : 0.45) * icon);
	vec3 c = COR[id] * cl * (1.0 + (dv.r - 0.5) * 0.22);
	float w = COLOR.g * par.z * smoothstep(0.40, 0.62, dv.g);
	float k = max(w, dv.a * par.z * 0.35);
	c = mix(c, gw.rgb * cl, k);
	ALBEDO = c;
	ROUGHNESS = clamp(mix(par.x + (dv.b - 0.5) * 0.18, 0.35, k * gw.a), 0.12, 1.0);
	METALLIC = mix(par.y, gw.a, k);
	SPECULAR = 0.5;
	AO = COLOR.b;
	AO_LIGHT_AFFECT = 0.3;
	vec2 g = id == 2 ? dn.ba : dn.rg;
	NORMAL_MAP = vec3((g - 0.5) * (id == 2 ? 0.75 : 0.4) + 0.5, 1.0);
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
