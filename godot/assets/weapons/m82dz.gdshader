// Material único da M82 do Deadzone (montada por tools/build_m82.gd). Cada vértice traz:
//  COLOR.r = peça: 0 cerâmica coiote (caixas, guarda-mão, coronha, base do pente), 1 polímero preto,
//            2 polímero preto pontilhado, 3 aço fosfatizado, 4 aço polido, 5 borracha, 6 ponto âmbar da massa,
//            7 furo escuro, 8 aço oxidado do pente, 9 alumínio anodizado preto, 10 latão, 11 cobre das balas,
//            12 aço nitretado do cano, 13 tinta branca, 14 transportador do pente, 15 polímero áspero (bochecha)
//  COLOR.g = quina (ali a pintura gasta e o metal aparece); COLOR.b = oclusão dos cantos (feita no computador)
//  COLOR.a = 0 no ferrolho (anda para trás com "ferrolho", m: a cada tiro e quando a mão puxa a manivela);
//            1/3 na manivela (anda com "manivela", só quando a mão puxa); 2/3 no pente (some com "pente" = 0,
//            quando o pente sai da arma); 1 no resto
//  UV2.x = posição dentro do pente (1 = cartucho de cima ... 5 = de baixo, 15 = transportador): com "cartuchos"
//          menor que 5 os de baixo somem e o transportador sobe junto (a pilha fica sempre encostada em cima)
// Texturas de detalhe (as da M4, repetem a cada 5 cm): tex_n = relevo fino (RG) e pontilhado (BA);
// tex_v = manchas (R), desgaste (G), variação da rugosidade (B) e riscos finos (A).
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
#include "res://assets/weapons/skins/arma_skin.gdshaderinc"
// papel de cada peça na skin (0 não muda, 1 corpo, 2 guarnição, 3 detalhe)
const int SK_PAPEL[16] = int[16](1, 2, 2, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 2);
uniform float clarear : hint_range(0.5, 4.0) = 1.35;
uniform float ferrolho = 0.0;
uniform float manivela = 0.0;
uniform float pente = 1.0;
uniform float cartuchos = 5.0;
uniform vec3 eixo_pente = vec3(0.0, 0.99939, 0.03490);   // para cima ao longo do pente (modelo; inclinado 2 graus)
const float PASSO = 0.0162;                               // entre dois cartuchos da pilha (m, ao longo do pente)
const float CHEIO = 5.0;

const vec3 COR[16] = vec3[16](
	vec3(0.125, 0.094, 0.063),
	vec3(0.034, 0.035, 0.037),
	vec3(0.031, 0.032, 0.034),
	vec3(0.050, 0.051, 0.053),
	vec3(0.48, 0.49, 0.51),
	vec3(0.024, 0.024, 0.025),
	vec3(1.0, 0.62, 0.08),
	vec3(0.005, 0.005, 0.005),
	vec3(0.056, 0.058, 0.062),
	vec3(0.030, 0.031, 0.034),
	vec3(0.50, 0.36, 0.13),
	vec3(0.46, 0.20, 0.09),
	vec3(0.040, 0.041, 0.044),
	vec3(0.62, 0.62, 0.58),
	vec3(0.30, 0.07, 0.035),
	vec3(0.036, 0.037, 0.039)
);
// rugosidade, metal, quanto a quina gasta
const vec3 PAR[16] = vec3[16](
	vec3(0.56, 0.12, 0.45),
	vec3(0.55, 0.0, 0.22),
	vec3(0.85, 0.0, 0.15),
	vec3(0.45, 0.70, 0.70),
	vec3(0.22, 1.0, 0.0),
	vec3(0.88, 0.0, 0.0),
	vec3(0.50, 0.0, 0.0),
	vec3(0.95, 0.0, 0.0),
	vec3(0.48, 0.70, 0.65),
	vec3(0.50, 0.35, 0.60),
	vec3(0.30, 1.0, 0.0),
	vec3(0.32, 1.0, 0.0),
	vec3(0.40, 0.70, 0.45),
	vec3(0.70, 0.0, 0.0),
	vec3(0.50, 0.0, 0.10),
	vec3(0.84, 0.0, 0.10)
);
// cor da quina gasta (rgb) e se ali aparece metal (a)
const vec4 GASTO[16] = vec4[16](
	vec4(0.34, 0.34, 0.35, 1.0),
	vec4(0.075, 0.077, 0.08, 0.0),
	vec4(0.07, 0.072, 0.075, 0.0),
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.48, 0.49, 0.51, 1.0),
	vec4(0.03, 0.03, 0.03, 0.0),
	vec4(1.0, 0.62, 0.08, 0.0),
	vec4(0.005, 0.005, 0.005, 0.0),
	vec4(0.34, 0.35, 0.37, 1.0),
	vec4(0.40, 0.40, 0.42, 1.0),
	vec4(0.50, 0.36, 0.13, 1.0),
	vec4(0.46, 0.20, 0.09, 1.0),
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.62, 0.62, 0.58, 0.0),
	vec4(0.40, 0.12, 0.06, 0.0),
	vec4(0.08, 0.08, 0.085, 0.0)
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
		if (pente < 0.5 || (sl > 0.5 && sl < 14.5 && sl > cartuchos + 0.5)) {
			VERTEX = vec3(0.0);
		} else if (sl > 14.5) {
			VERTEX += eixo_pente * (CHEIO - clamp(cartuchos, 0.0, CHEIO)) * PASSO;
		}
	}
}

void fragment() {
	int id = clamp(int(COLOR.r * 15.0 + 0.5), 0, 15);
	vec4 dn = texture(tex_n, UV);
	vec4 dv = texture(tex_v, UV);
	vec3 par = PAR[id];
	vec4 gw = GASTO[id];
	// ícone do inventário (clarear alto): o coiote, o latão, o cobre, o ponto e a tinta clareiam menos (senão estouram)
	// e o aço e o preto viram um cinza que lê no fundo escuro
	float icon = smoothstep(2.0, 3.0, clarear);
	bool warm = id == 0 || id == 6 || id == 10 || id == 11 || id == 13 || id == 14;
	float cl = warm ? mix(clarear, 1.35 + (clarear - 1.35) * 0.32, icon) : clarear * (1.0 + 0.45 * icon);
	// a cerâmica coiote é lisa: mancha, riscos e relevo bem mais fracos que no polímero e no aço
	float paint = id == 0 ? 1.0 : 0.0;
	vec3 c = COR[id] * cl * (1.0 + (dv.r - 0.5) * mix(0.22, 0.12, paint));
	float w = COLOR.g * par.z * smoothstep(0.40, 0.62, dv.g);
	float k = max(w, dv.a * par.z * mix(0.35, 0.18, paint));
	c = mix(c, gw.rgb * cl, k);
	// no ícone o coiote e o latão perdem um pouco da saturação (senão viram laranja no fundo escuro)
	c = (id == 0 || id == 10) ? mix(c, vec3(dot(c, vec3(0.299, 0.587, 0.114))), 0.25 * icon) : c;
	ALBEDO = c;
	ROUGHNESS = clamp(mix(par.x + (dv.b - 0.5) * 0.18, 0.35, k * gw.a), 0.12, 1.0);
	METALLIC = mix(par.y, gw.a, k);
	bool rough = id == 2 || id == 15;
	vec2 g = rough ? dn.ba : dn.rg;
	NORMAL_MAP = vec3((g - 0.5) * (rough ? 0.8 : mix(0.4, 0.15, paint)) + 0.5, 1.0);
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
