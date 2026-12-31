// Material único da M110 do Deadzone (montada por tools/build_m110.gd). Cada vértice traz:
//  COLOR.r = peça: 0 cerâmica cinza-azulada, 1 polímero verde-oliva, 2 polímero verde-oliva áspero, 3 aço fosfatizado,
//            4 aço polido, 5 borracha, 6 ponto âmbar da massa, 7 furo escuro, 8 polímero preto do pente,
//            9 alumínio anodizado preto, 10 tinta branca das marcações, 11 vidro de lente (lunetas),
//            12 cerâmica clara, 13 vidro azulado da objetiva, 14 vidro âmbar, 15 vidro da telinha (luneta tática)
//  COLOR.g = quina (ali o acabamento gasta: alumínio claro debaixo da cerâmica e do preto, polímero desbotado)
//  COLOR.b = oclusão dos cantos (feita no computador)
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
// quanto do relevo fino e das manchas aparece (1 = como nas armas; a luneta tática usa menos)
uniform float ruido : hint_range(0.0, 1.0) = 1.0;
// fundo escuro (furos, túnel da ocular) sem brilho nenhum: visto de raspão ele refletia claro (luneta tática)
uniform float escuro_fosco : hint_range(0.0, 1.0) = 0.0;

const vec3 COR[16] = vec3[16](
	vec3(0.060, 0.068, 0.080),
	vec3(0.052, 0.066, 0.038),
	vec3(0.046, 0.059, 0.034),
	vec3(0.050, 0.051, 0.053),
	vec3(0.48, 0.49, 0.51),
	vec3(0.024, 0.024, 0.025),
	vec3(1.0, 0.5, 0.06),
	vec3(0.005, 0.005, 0.005),
	vec3(0.028, 0.029, 0.031),
	vec3(0.030, 0.031, 0.034),
	vec3(0.62, 0.62, 0.58),
	vec3(0.006, 0.010, 0.012),
	vec3(0.150, 0.160, 0.178),
	vec3(0.007, 0.007, 0.016),
	vec3(0.016, 0.010, 0.004),
	vec3(0.004, 0.008, 0.010)
);
// rugosidade, metal, quanto a quina gasta
const vec3 PAR[16] = vec3[16](
	vec3(0.52, 0.2, 0.3),
	vec3(0.62, 0.0, 0.22),
	vec3(0.86, 0.0, 0.1),
	vec3(0.38, 0.75, 0.85),
	vec3(0.22, 1.0, 0.0),
	vec3(0.88, 0.0, 0.0),
	vec3(0.50, 0.0, 0.0),
	vec3(0.95, 0.0, 0.0),
	vec3(0.62, 0.0, 0.15),
	vec3(0.50, 0.35, 0.6),
	vec3(0.70, 0.0, 0.0),
	vec3(0.04, 0.0, 0.0),
	vec3(0.60, 0.1, 0.35),
	vec3(0.04, 0.0, 0.0),
	vec3(0.04, 0.0, 0.0),
	vec3(0.10, 0.0, 0.0)
);
// cor da quina gasta (rgb) e se ali aparece metal (a)
const vec4 GASTO[16] = vec4[16](
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.09, 0.105, 0.07, 0.0),
	vec4(0.08, 0.095, 0.062, 0.0),
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.48, 0.49, 0.51, 1.0),
	vec4(0.03, 0.03, 0.03, 0.0),
	vec4(1.0, 0.5, 0.06, 0.0),
	vec4(0.005, 0.005, 0.005, 0.0),
	vec4(0.06, 0.06, 0.065, 0.0),
	vec4(0.40, 0.40, 0.42, 1.0),
	vec4(0.62, 0.62, 0.58, 0.0),
	vec4(0.006, 0.010, 0.012, 0.0),
	vec4(0.44, 0.45, 0.47, 1.0),
	vec4(0.007, 0.007, 0.016, 0.0),
	vec4(0.016, 0.010, 0.004, 0.0),
	vec4(0.004, 0.008, 0.010, 0.0)
);

void vertex() {
	sk_p = VERTEX;
	sk_n = NORMAL;
}

void fragment() {
	int id = clamp(int(COLOR.r * 15.0 + 0.5), 0, 15);
	vec4 dn = texture(tex_n, UV);
	vec4 dv = texture(tex_v, UV);
	vec3 par = PAR[id];
	vec4 gw = GASTO[id];
	// ícone do inventário (clarear alto): o preto vira um cinza que lê no fundo escuro; o verde-oliva clareia menos e
	// perde um pouco da cor (clareado inteiro fica verde de brinquedo)
	float icon = smoothstep(2.0, 3.0, clarear);
	bool verde = id == 1 || id == 2;
	// a cerâmica da luneta tática já é clara: no ícone clareia menos, como o verde (clareada inteira estourava em branco)
	bool claro = id == 12;
	float cl = verde || claro ? mix(clarear, 1.35 + (clarear - 1.35) * (claro ? 0.5 : 0.42), icon) : clarear * (1.0 + 0.45 * icon);
	vec3 c = COR[id] * cl * (1.0 + (dv.r - 0.5) * 0.22 * ruido);
	if (verde) {
		c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), 0.38 * icon);
	}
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
	NORMAL_MAP = vec3((g - 0.5) * (id == 2 ? 0.75 : 0.4) * ruido + 0.5, 1.0);
	if (id == 7) {
		SPECULAR = mix(SPECULAR, 0.0, escuro_fosco);
		ROUGHNESS = mix(ROUGHNESS, 1.0, escuro_fosco);
	}
	if (id == 6) {
		ALBEDO = COR[6] * 0.25;
		EMISSION = COR[6] * 0.9;
	}
	if (id == 11) {
		// vidro da lente: liso (sem o relevo fino), quase preto, com o reflexo do tratamento esverdeado nas bordas
		NORMAL_MAP = vec3(0.5, 0.5, 1.0);
		METALLIC = 0.0;
		SPECULAR = 0.9;
		float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		EMISSION = vec3(0.012, 0.035, 0.028) * (0.35 + fr * 1.6) * cl;
	}
	if (id >= 13) {
		// vidros coloridos da luneta tática: 13 a objetiva (tratamento azul-violeta), 14 as janelas do medidor (âmbar),
		// 15 a telinha (acesa de leve, na cor dos números que o HUD desenha nela)
		NORMAL_MAP = vec3(0.5, 0.5, 1.0);
		METALLIC = 0.0;
		SPECULAR = 0.9;
		float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		vec3 tinta = id == 13 ? vec3(0.030, 0.022, 0.085) : (id == 14 ? vec3(0.085, 0.042, 0.006) : vec3(0.010, 0.040, 0.050));
		EMISSION = tinta * (id == 15 ? 1.0 + fr * 0.6 : (id == 13 ? 0.9 + fr * 3.0 : 0.35 + fr * 1.8)) * cl;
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
