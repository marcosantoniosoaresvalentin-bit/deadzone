// Material único da Saiga do Deadzone (montada por tools/build_saiga.gd). Cada vértice traz:
//  COLOR.r = peça: 0 caixa em cerakote grafite, 1 polímero verde-oliva, 2 polímero verde-oliva áspero,
//            3 aço fosfatizado, 4 aço polido, 5 borracha, 6 ponto verde-limão da massa, 7 furo escuro,
//            8 plástico vermelho dos cartuchos, 9 alumínio anodizado preto, 10 latão, 11 polímero fumê do pente,
//            12 polímero fumê áspero, 13 tinta branca, 14 transportador laranja do pente
//  COLOR.g = quina (ali o acabamento gasta); COLOR.b = oclusão dos cantos (feita no computador)
//  COLOR.a = 0 no ferrolho (anda para trás com "ferrolho", m: a cada tiro e quando a mão puxa a manivela);
//            1/3 na manivela (anda com "manivela", só quando a mão puxa); 2/3 no pente (some com "pente" = 0,
//            quando o pente sai da arma); 1 no resto
//  UV2.x = posição dentro do pente (1 = cartucho de cima ... 8 = de baixo, 15 = transportador): com "cartuchos"
//          menor que 8 os de baixo somem e o transportador sobe junto (a pilha fica sempre encostada em cima)
// Texturas de detalhe (as da M4, repetem a cada 5 cm): tex_n = relevo fino (RG) e pontilhado (BA);
// tex_v = manchas (R), desgaste (G), variação da rugosidade (B) e riscos finos (A).
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
#include "res://assets/weapons/skins/arma_skin.gdshaderinc"
// papel de cada peça na skin (0 não muda, 1 corpo, 2 guarnição, 3 detalhe)
const int SK_PAPEL[16] = int[16](1, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 3, 3, 0, 0, 0);
uniform float clarear : hint_range(0.5, 4.0) = 1.35;
uniform float ferrolho = 0.0;
uniform float manivela = 0.0;
uniform float pente = 1.0;
uniform float cartuchos = 8.0;
uniform vec3 eixo_pente = vec3(0.0, 0.99452, 0.10453);   // para cima ao longo do pente (modelo; inclinado 6 graus)
const float PASSO = 0.0102;                               // entre dois cartuchos da pilha (m, ao longo do pente)

const vec3 COR[16] = vec3[16](
	vec3(0.082, 0.085, 0.090),
	vec3(0.074, 0.082, 0.050),
	vec3(0.066, 0.073, 0.045),
	vec3(0.050, 0.051, 0.053),
	vec3(0.48, 0.49, 0.51),
	vec3(0.024, 0.024, 0.025),
	vec3(0.55, 1.0, 0.12),
	vec3(0.005, 0.005, 0.005),
	vec3(0.30, 0.026, 0.020),
	vec3(0.030, 0.031, 0.034),
	vec3(0.50, 0.36, 0.13),
	vec3(0.058, 0.053, 0.048),
	vec3(0.050, 0.046, 0.042),
	vec3(0.62, 0.62, 0.58),
	vec3(0.55, 0.16, 0.02),
	vec3(0.005, 0.005, 0.005)
);
// rugosidade, metal, quanto a quina gasta
const vec3 PAR[16] = vec3[16](
	vec3(0.56, 0.22, 0.70),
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
	vec3(0.30, 0.0, 0.15),
	vec3(0.74, 0.0, 0.1),
	vec3(0.70, 0.0, 0.0),
	vec3(0.45, 0.0, 0.1),
	vec3(0.95, 0.0, 0.0)
);
// cor da quina gasta (rgb) e se ali aparece metal (a)
const vec4 GASTO[16] = vec4[16](
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.15, 0.16, 0.11, 0.0),
	vec4(0.14, 0.15, 0.10, 0.0),
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.48, 0.49, 0.51, 1.0),
	vec4(0.03, 0.03, 0.03, 0.0),
	vec4(0.55, 1.0, 0.12, 0.0),
	vec4(0.005, 0.005, 0.005, 0.0),
	vec4(0.48, 0.07, 0.055, 0.0),
	vec4(0.40, 0.40, 0.42, 1.0),
	vec4(0.50, 0.36, 0.13, 1.0),
	vec4(0.10, 0.095, 0.09, 0.0),
	vec4(0.09, 0.085, 0.08, 0.0),
	vec4(0.62, 0.62, 0.58, 0.0),
	vec4(0.62, 0.24, 0.06, 0.0),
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
		if (pente < 0.5 || (sl > 0.5 && sl < 14.5 && sl > cartuchos + 0.5)) {
			VERTEX = vec3(0.0);
		} else if (sl > 14.5) {
			VERTEX += eixo_pente * (8.0 - clamp(cartuchos, 0.0, 8.0)) * PASSO;
		}
	}
}

void fragment() {
	int id = clamp(int(COLOR.r * 15.0 + 0.5), 0, 15);
	vec4 dn = texture(tex_n, UV);
	vec4 dv = texture(tex_v, UV);
	vec3 par = PAR[id];
	vec4 gw = GASTO[id];
	// ícone do inventário (clarear alto): o grafite e o preto viram um cinza que lê no fundo escuro; o verde clareia
	// menos e o cartucho, o latão, o laranja e a tinta quase não clareiam (senão estouram)
	float icon = smoothstep(2.0, 3.0, clarear);
	bool light = id == 1 || id == 2;
	bool warm = id == 6 || id == 8 || id == 10 || id == 13 || id == 14;
	float cl = warm ? mix(clarear, 1.35 + (clarear - 1.35) * 0.3, icon) : clarear * (1.0 + (light ? 0.15 : 0.45) * icon);
	vec3 c = COR[id] * cl * (1.0 + (dv.r - 0.5) * 0.22);
	float w = COLOR.g * par.z * smoothstep(0.40, 0.62, dv.g);
	float k = max(w, dv.a * par.z * 0.35);
	c = mix(c, gw.rgb * cl, k);
	ALBEDO = c;
	ROUGHNESS = clamp(mix(par.x + (dv.b - 0.5) * 0.18, 0.35, k * gw.a), 0.12, 1.0);
	METALLIC = mix(par.y, gw.a, k);
	SPECULAR = id == 11 ? 0.6 : 0.5;
	AO = COLOR.b;
	AO_LIGHT_AFFECT = 0.3;
	bool rough = id == 2 || id == 12;
	vec2 g = rough ? dn.ba : dn.rg;
	NORMAL_MAP = vec3((g - 0.5) * (rough ? 0.75 : (id == 11 ? 0.12 : 0.4)) + 0.5, 1.0);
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
