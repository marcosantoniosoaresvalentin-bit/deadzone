// Material único da M9 do Deadzone (montada por tools/build_m9.gd). Cada vértice traz:
//  COLOR.r = peça: 0 ferrolho de aço preto nitretado, 1 armação de alumínio cinza azulado, 2 placas do punho
//            (polímero áspero), 3 aço fosfatizado (pinos, alavancas, cão), 4 aço polido, 5 base do pente (polímero),
//            6 ponto aceso da massa (verde), 7 furo escuro, 8 cobre da ponta dos cartuchos, 9 alumínio anodizado preto
//            (gatilho, botão do pente), 10 latão, 11 cano inox, 12 corpo do pente (aço azulado), 13 tinta branca (pontos
//            da alça), 14 armação áspera (frente e costas do punho)
//  COLOR.g = quina (ali o acabamento gasta); COLOR.b = oclusão dos cantos (feita no computador)
//  COLOR.a = 0 no ferrolho e nas miras (anda para trás com "ferrolho", m: a cada tiro, e fica aberto com o pente vazio);
//            2/3 no pente (some com "pente" = 0, quando ele sai da arma); 1 no resto
//  UV2.x = posição do cartucho no pente (1 = o de cima; 5, 10 e 15 = os que aparecem nos furos de conferência):
//          com "cartuchos" menor que a posição ele some
// Texturas de detalhe (as da M4, repetem a cada 5 cm): tex_n = relevo fino (RG) e pontilhado (BA);
// tex_v = manchas (R), desgaste (G), variação da rugosidade (B) e riscos finos (A).
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
#include "res://assets/weapons/skins/arma_skin.gdshaderinc"
// papel de cada peça na skin (0 não muda, 1 corpo, 2 guarnição, 3 detalhe)
const int SK_PAPEL[16] = int[16](1, 2, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0);
uniform float clarear : hint_range(0.5, 4.0) = 1.35;
uniform float ferrolho = 0.0;
uniform float manivela = 0.0;
uniform float pente = 1.0;
uniform float cartuchos = 15.0;

const vec3 COR[16] = vec3[16](
	vec3(0.034, 0.035, 0.037),
	vec3(0.105, 0.118, 0.135),
	vec3(0.028, 0.028, 0.030),
	vec3(0.050, 0.051, 0.053),
	vec3(0.48, 0.49, 0.51),
	vec3(0.030, 0.030, 0.032),
	vec3(0.45, 1.0, 0.30),
	vec3(0.005, 0.005, 0.005),
	vec3(0.52, 0.25, 0.13),
	vec3(0.030, 0.031, 0.034),
	vec3(0.50, 0.36, 0.13),
	vec3(0.36, 0.365, 0.37),
	vec3(0.038, 0.040, 0.046),
	vec3(0.75, 0.75, 0.72),
	vec3(0.100, 0.112, 0.128),
	vec3(0.005, 0.005, 0.005)
);
// rugosidade, metal, quanto a quina gasta
const vec3 PAR[16] = vec3[16](
	vec3(0.42, 0.60, 0.75),
	vec3(0.62, 0.10, 0.40),
	vec3(0.86, 0.0, 0.08),
	vec3(0.38, 0.75, 0.85),
	vec3(0.22, 1.0, 0.0),
	vec3(0.70, 0.0, 0.15),
	vec3(0.50, 0.0, 0.0),
	vec3(0.95, 0.0, 0.0),
	vec3(0.32, 1.0, 0.0),
	vec3(0.50, 0.35, 0.6),
	vec3(0.30, 1.0, 0.0),
	vec3(0.34, 1.0, 0.2),
	vec3(0.40, 0.70, 0.6),
	vec3(0.60, 0.0, 0.0),
	vec3(0.80, 0.05, 0.25),
	vec3(0.95, 0.0, 0.0)
);
// cor da quina gasta (rgb) e se ali aparece metal (a)
const vec4 GASTO[16] = vec4[16](
	vec4(0.30, 0.31, 0.33, 1.0),
	vec4(0.42, 0.43, 0.45, 1.0),
	vec4(0.06, 0.06, 0.06, 0.0),
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.48, 0.49, 0.51, 1.0),
	vec4(0.08, 0.08, 0.08, 0.0),
	vec4(0.45, 1.0, 0.30, 0.0),
	vec4(0.005, 0.005, 0.005, 0.0),
	vec4(0.52, 0.25, 0.13, 1.0),
	vec4(0.40, 0.40, 0.42, 1.0),
	vec4(0.50, 0.36, 0.13, 1.0),
	vec4(0.50, 0.50, 0.51, 1.0),
	vec4(0.32, 0.33, 0.36, 1.0),
	vec4(0.75, 0.75, 0.72, 0.0),
	vec4(0.42, 0.43, 0.45, 1.0),
	vec4(0.005, 0.005, 0.005, 0.0)
);

void vertex() {
	sk_p = VERTEX;
	sk_n = NORMAL;
	float a = COLOR.a;
	if (a < 0.17) {
		VERTEX.z += ferrolho;
	} else if (a < 0.5) {
		VERTEX.z += manivela;
	} else if (a < 0.83) {
		float sl = UV2.x;
		if (pente < 0.5 || (sl > 0.5 && sl > cartuchos + 0.5)) {
			VERTEX = vec3(0.0);
		}
	}
}

void fragment() {
	int id = clamp(int(COLOR.r * 15.0 + 0.5), 0, 15);
	vec4 dn = texture(tex_n, UV);
	vec4 dv = texture(tex_v, UV);
	vec3 par = PAR[id];
	vec4 gw = GASTO[id];
	// ícone do inventário (clarear alto): o preto vira um cinza que lê no fundo escuro e a armação cinza azulada clareia
	// pouco; o latão, o cobre, o inox, o aço polido, o ponto aceso e a tinta quase não clareiam (senão estouram)
	float icon = smoothstep(2.0, 3.0, clarear);
	bool keep = id == 4 || id == 6 || id == 8 || id == 10 || id == 11 || id == 13;
	float cl = keep ? mix(clarear, 1.35 + (clarear - 1.35) * 0.3, icon) : clarear * (1.0 + (id == 1 || id == 14 ? 0.12 : 0.45) * icon);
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
	bool rough = id == 2 || id == 14;
	vec2 g = rough ? dn.ba : dn.rg;
	NORMAL_MAP = vec3((g - 0.5) * (rough ? 0.75 : (id == 13 || id == 6 ? 0.0 : 0.4)) + 0.5, 1.0);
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
