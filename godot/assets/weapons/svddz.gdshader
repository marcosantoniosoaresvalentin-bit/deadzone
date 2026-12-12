// Material único da SVD do Deadzone (montada por tools/build_svd.gd). Cada vértice traz:
//  COLOR.r = peça: 0 aço oxidado azulado (caixa, tampa, blocos), 1 madeira laminada, 2 laminada pontilhada,
//            3 aço fosfatizado, 4 aço polido, 5 borracha, 6 ponto amarelo da massa, 7 furo escuro,
//            8 polímero cinza-chumbo do pente, 9 alumínio anodizado preto, 10 latão, 11 cobre das balas,
//            12 aço do cano, 13 tinta branca, 14 transportador do pente, 15 polímero áspero (grade do pente e bochecha)
//  COLOR.g = quina (ali o acabamento gasta); COLOR.b = oclusão dos cantos (feita no computador)
//  COLOR.a = 0 no ferrolho (anda para trás com "ferrolho", m: a cada tiro e quando a mão puxa a manivela);
//            1/3 na manivela (anda com "manivela", só quando a mão puxa); 2/3 no pente (some com "pente" = 0,
//            quando o pente sai da arma); 1 no resto
//  UV2.x = posição dentro do pente (1 = cartucho de cima ... 10 = de baixo, 15 = transportador): com "cartuchos"
//          menor que 10 os de baixo somem e o transportador sobe junto (a pilha fica sempre encostada em cima)
// Madeira laminada: lâminas finas paralelas ao lado da arma (verde-musgo, marrom, areia e quase preto) que aparecem
// como faixas onde a superfície faz curva e como manchas onde a lixa passou de uma lâmina para a outra; a fibra de cada
// lâmina corre ao longo da peça (tex_w). Metal: relevo fino, manchas, desgaste e riscos (tex_n e tex_v, a cada 5 cm).
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
#include "res://assets/weapons/skins/arma_skin.gdshaderinc"
// papel de cada peça na skin (0 não muda, 1 corpo, 2 guarnição, 3 detalhe)
const int SK_PAPEL[16] = int[16](1, 2, 2, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 3);
uniform sampler2D tex_w : filter_linear_mipmap, repeat_enable;
uniform float clarear : hint_range(0.5, 4.0) = 1.35;
uniform float ferrolho = 0.0;
uniform float manivela = 0.0;
uniform float pente = 1.0;
uniform float cartuchos = 10.0;
uniform vec3 eixo_pente = vec3(0.0, 0.99027, 0.13917);   // para cima ao longo do pente (modelo; inclinado 8 graus)
const float PASSO = 0.0075;                               // entre dois cartuchos da pilha (m, ao longo do pente)

varying vec3 op;

const vec3 COR[16] = vec3[16](
	vec3(0.044, 0.048, 0.058),
	vec3(0.0),
	vec3(0.0),
	vec3(0.050, 0.051, 0.053),
	vec3(0.48, 0.49, 0.51),
	vec3(0.024, 0.024, 0.025),
	vec3(1.0, 0.80, 0.10),
	vec3(0.005, 0.005, 0.005),
	vec3(0.046, 0.050, 0.052),
	vec3(0.030, 0.031, 0.034),
	vec3(0.50, 0.36, 0.13),
	vec3(0.46, 0.20, 0.09),
	vec3(0.055, 0.056, 0.058),
	vec3(0.62, 0.62, 0.58),
	vec3(0.30, 0.07, 0.035),
	vec3(0.040, 0.043, 0.045)
);
// rugosidade, metal, quanto a quina gasta
const vec3 PAR[16] = vec3[16](
	vec3(0.36, 0.85, 0.60),
	vec3(0.45, 0.0, 0.45),
	vec3(0.80, 0.0, 0.30),
	vec3(0.45, 0.70, 0.70),
	vec3(0.22, 1.0, 0.0),
	vec3(0.88, 0.0, 0.0),
	vec3(0.50, 0.0, 0.0),
	vec3(0.95, 0.0, 0.0),
	vec3(0.50, 0.0, 0.20),
	vec3(0.50, 0.35, 0.60),
	vec3(0.30, 1.0, 0.0),
	vec3(0.32, 1.0, 0.0),
	vec3(0.45, 0.65, 0.50),
	vec3(0.70, 0.0, 0.0),
	vec3(0.50, 0.0, 0.10),
	vec3(0.82, 0.0, 0.10)
);
// cor da quina gasta (rgb) e se ali aparece metal (a)
const vec4 GASTO[16] = vec4[16](
	vec4(0.30, 0.31, 0.33, 1.0),
	vec4(0.30, 0.25, 0.16, 0.0),
	vec4(0.25, 0.21, 0.14, 0.0),
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.48, 0.49, 0.51, 1.0),
	vec4(0.03, 0.03, 0.03, 0.0),
	vec4(1.0, 0.80, 0.10, 0.0),
	vec4(0.005, 0.005, 0.005, 0.0),
	vec4(0.11, 0.115, 0.12, 0.0),
	vec4(0.40, 0.40, 0.42, 1.0),
	vec4(0.50, 0.36, 0.13, 1.0),
	vec4(0.46, 0.20, 0.09, 1.0),
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.62, 0.62, 0.58, 0.0),
	vec4(0.40, 0.12, 0.06, 0.0),
	vec4(0.10, 0.10, 0.11, 0.0)
);
// lâminas: verde-musgo, marrom escuro, areia e quase preto; LAMM = a média (de longe as faixas somem nela)
const vec3 LAMC[4] = vec3[4](
	vec3(0.105, 0.115, 0.055),
	vec3(0.060, 0.042, 0.026),
	vec3(0.200, 0.165, 0.100),
	vec3(0.042, 0.040, 0.030)
);
const vec3 LAMM = vec3(0.097, 0.089, 0.049);

void vertex() {
	sk_p = VERTEX;
	sk_n = NORMAL;
	op = VERTEX;
	float a = COLOR.a;
	if (a < 0.17) {
		VERTEX.z += ferrolho;
	} else if (a < 0.5) {
		VERTEX.z += manivela;
	} else if (a < 0.83) {
		float sl = UV2.x;
		if (pente < 0.5 || (sl > 0.5 && sl < 14.5 && sl > cartuchos + 0.5)) {
			VERTEX = vec3(0.0);
		} else if (sl > 14.5) {
			VERTEX += eixo_pente * (10.0 - clamp(cartuchos, 0.0, 10.0)) * PASSO;
		}
	}
}

void fragment() {
	int id = clamp(int(COLOR.r * 15.0 + 0.5), 0, 15);
	vec4 dn = texture(tex_n, UV);
	vec4 dv = texture(tex_v, UV);
	vec3 par = PAR[id];
	vec4 gw = GASTO[id];
	float icon = smoothstep(2.0, 3.0, clarear);
	// ---- laminada (calculada sempre: as derivadas precisam valer em todos os pixels) ----
	// q.x = lado (cm): as lâminas são fatias em s; o ruído mexe na profundidade (a lixa passou de uma lâmina para outra)
	vec3 q = op * 100.0;
	float wa = texture(tex_w, vec2(q.z * 0.011, q.y * 0.035)).b - 0.5;
	float wb = texture(tex_w, vec2(q.z * 0.043 + 0.37, q.y * 0.11 + 0.61)).b - 0.5;
	float lay = q.x / 0.17 + wa * 6.0 + wb * 1.6;
	float li = floor(lay);
	float hs = fract(sin(li * 12.9898 + 4.1) * 43758.5453);
	vec3 lc = hs < 0.40 ? LAMC[0] : (hs < 0.72 ? LAMC[1] : (hs < 0.90 ? LAMC[2] : LAMC[3]));
	float fl = fract(lay);
	lc *= 0.8 + 0.2 * smoothstep(0.0, 0.1, fl) * smoothstep(1.0, 0.9, fl);
	vec4 tw = texture(tex_w, vec2(q.z * 0.05, q.y * 0.4 + li * 0.173));
	lc *= 0.86 + 0.28 * tw.r;
	lc = mix(lc, LAMM, smoothstep(0.25, 0.7, fwidth(lay)));
	float ww = COLOR.g * par.z * smoothstep(0.45, 0.65, dv.g);
	lc = mix(lc, gw.rgb, ww * 0.5);
	// ---- metal e plásticos ----
	// ícone do inventário (clarear alto): o aço e o preto viram um cinza que lê no fundo escuro; o latão, o cobre, o
	// ponto e a tinta quase não clareiam (senão estouram)
	bool warm = id == 6 || id == 10 || id == 11 || id == 13 || id == 14;
	float cl = warm ? mix(clarear, 1.35 + (clarear - 1.35) * 0.3, icon) : clarear * (1.0 + 0.45 * icon);
	vec3 c = COR[id] * cl * (1.0 + (dv.r - 0.5) * 0.22);
	float w = COLOR.g * par.z * smoothstep(0.40, 0.62, dv.g);
	float k = max(w, dv.a * par.z * 0.35);
	c = mix(c, gw.rgb * cl, k);
	if (id == 1 || id == 2) {
		float wk = 1.0 + (clarear - 1.35) * (0.25 + 0.2 * icon);
		ALBEDO = lc * wk;
		ROUGHNESS = clamp((id == 2 ? 0.82 : 0.5) + (dv.b - 0.5) * 0.12 + ww * 0.2, 0.2, 1.0);
		METALLIC = 0.0;
		vec2 g = id == 2 ? dn.ba : dn.rg;
		NORMAL_MAP = vec3((g - 0.5) * (id == 2 ? 0.75 : 0.15) + 0.5, 1.0);
	} else {
		ALBEDO = c;
		ROUGHNESS = clamp(mix(par.x + (dv.b - 0.5) * 0.18, 0.35, k * gw.a), 0.12, 1.0);
		METALLIC = mix(par.y, gw.a, k);
		bool rough = id == 15;
		vec2 g = rough ? dn.ba : dn.rg;
		NORMAL_MAP = vec3((g - 0.5) * (rough ? 0.75 : 0.4) + 0.5, 1.0);
	}
	SPECULAR = 0.5;
	AO = COLOR.b;
	AO_LIGHT_AFFECT = 0.3;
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
