// Material único da Kar98 do Deadzone (montada por tools/build_kar98.gd) e do carregador, do cartucho e do estojo dela.
// Cada vértice traz:
//  COLOR.r = peça: 0 aço gasto (caixa, capa, guarda-mato, miras, cintas, ponteira, soleira), 1 nogueira da coronha,
//            2 nogueira do guarda-mão, 3 aço escuro (gatilho, parafusos, vareta), 4 aço polido (ferrolho), 5 bola
//            lisa da alavanca, 6 ponto âmbar da massa, 7 furo escuro, 9 aço enegrecido (montagem da luneta),
//            10 latão, 11 cobre das balas, 12 aço do cano, 13 tinta branca da escala, 14 transportador, 15 aço do
//            carregador
//  COLOR.g = quina (ali a oxidação gasta e aparece o aço claro); COLOR.b = oclusão dos cantos (feita no computador)
//  COLOR.a = 0 no ferrolho e na alavanca (giram em volta do eixo do cano com "giro" e andam para trás com "ferrolho");
//            1/3 na capa e na peça de armar (só andam com "ferrolho"); 2/3 nos cartuchos do depósito e no
//            transportador; 1 no resto
//  UV2.x = posição na pilha. Depósito (COLOR.a = 2/3): 1 = cartucho de cima ... 5, 15 = transportador; com
//          "cartuchos" menor que 5 os de baixo somem e o transportador sobe junto. Carregador (COLOR.a = 0): 1 = o de
//          baixo ... 5; "desce" (m) empurra a pilha para baixo e cada um some quando o meio dele passa da boca;
//          "cartuchos" = quantos o carregador tem (os de cima faltam)
// Madeira em 3D: anéis em volta de um eixo quase ao longo do cano e um pouco torto (os lados cortam os anéis e aparecem
// os arcos), ondulados por ruído, com fibras, poros, manchas compridas e tom (tex_w).
// Metal: relevo fino, manchas, desgaste e riscos (tex_n e tex_v, as texturas da M4, a cada 5 cm).
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
#include "res://assets/weapons/skins/arma_skin.gdshaderinc"
// papel de cada peça na skin (0 não muda, 1 corpo, 2 guarnição, 3 detalhe)
const int SK_PAPEL[16] = int[16](1, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
uniform sampler2D tex_w : filter_linear_mipmap, repeat_enable;
uniform float clarear : hint_range(0.5, 4.0) = 1.35;
uniform float ferrolho = 0.0;          // quanto o ferrolho está para trás (m)
uniform float giro = 0.0;              // quanto a alavanca girou (rad; negativo = a bola sobe pela direita)
uniform float cartuchos = 5.0;
uniform float desce = 0.0;             // carregador: quanto a pilha já desceu (m)
const float PASSO = 0.0058;            // depósito: entre dois cartuchos da pilha (m, na vertical)
const float CHEIO = 5.0;
const float CLIP_Y1 = 0.0072;          // carregador: eixo do cartucho de baixo acima da base (m)
const float CLIP_P = 0.012;            // carregador: entre um cartucho e o próximo (m)
const float CLIP_BOCA = -0.004;        // carregador: o cartucho some quando o eixo passa daqui (m)

varying vec3 op;

const vec3 COR[16] = vec3[16](
	vec3(0.26, 0.26, 0.265),
	vec3(0.0),
	vec3(0.0),
	vec3(0.2, 0.2, 0.205),
	vec3(0.42, 0.43, 0.45),
	vec3(0.17, 0.17, 0.18),
	vec3(1.0, 0.62, 0.16),
	vec3(0.005, 0.005, 0.005),
	vec3(0.05, 0.052, 0.056),
	vec3(0.19, 0.19, 0.195),
	vec3(0.50, 0.36, 0.13),
	vec3(0.48, 0.24, 0.11),
	vec3(0.22, 0.22, 0.225),
	vec3(0.62, 0.62, 0.58),
	vec3(0.05, 0.05, 0.052),
	vec3(0.075, 0.072, 0.064)
);
// rugosidade, metal, quanto a quina gasta
const vec3 PAR[16] = vec3[16](
	vec3(0.5, 0.5, 0.9),
	vec3(0.42, 0.0, 0.5),
	vec3(0.42, 0.0, 0.5),
	vec3(0.45, 0.55, 0.6),
	vec3(0.3, 0.8, 0.0),
	vec3(0.36, 0.6, 0.5),
	vec3(0.5, 0.0, 0.0),
	vec3(0.95, 0.0, 0.0),
	vec3(0.5, 0.7, 0.4),
	vec3(0.42, 0.6, 0.7),
	vec3(0.3, 1.0, 0.0),
	vec3(0.32, 1.0, 0.0),
	vec3(0.42, 0.55, 0.8),
	vec3(0.7, 0.0, 0.0),
	vec3(0.5, 0.6, 0.2),
	vec3(0.55, 0.7, 0.5)
);
// cor da quina gasta (rgb) e se ali aparece metal (a)
const vec4 GASTO[16] = vec4[16](
	vec4(0.40, 0.41, 0.43, 1.0),
	vec4(0.0),
	vec4(0.0),
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.47, 0.48, 0.50, 1.0),
	vec4(0.40, 0.41, 0.43, 1.0),
	vec4(1.0, 0.62, 0.16, 0.0),
	vec4(0.005, 0.005, 0.005, 0.0),
	vec4(0.34, 0.35, 0.37, 1.0),
	vec4(0.33, 0.34, 0.36, 1.0),
	vec4(0.50, 0.36, 0.13, 1.0),
	vec4(0.48, 0.24, 0.11, 1.0),
	vec4(0.40, 0.41, 0.43, 1.0),
	vec4(0.62, 0.62, 0.58, 0.0),
	vec4(0.30, 0.31, 0.33, 1.0),
	vec4(0.30, 0.30, 0.29, 1.0)
);
vec2 rot(vec2 p, float c, float s) {
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void vertex() {
	sk_p = VERTEX;
	sk_n = NORMAL;
	op = VERTEX;
	float a = COLOR.a;
	float sl = UV2.x;
	if (a < 0.17) {
		// ferrolho e alavanca: giram em volta do eixo do cano e andam para trás
		float c = cos(-giro);
		float s = sin(-giro);
		VERTEX.xy = rot(VERTEX.xy, c, s);
		NORMAL.xy = rot(NORMAL.xy, c, s);
		TANGENT.xy = rot(TANGENT.xy, c, s);
		BINORMAL.xy = rot(BINORMAL.xy, c, s);
		VERTEX.z += ferrolho;
		if (sl > 0.5) {
			// cartucho do carregador: desce com a pilha e some quando passa da boca (ou quando falta)
			float cy = CLIP_Y1 + (sl - 1.0) * CLIP_P - desce;
			if (sl > cartuchos + 0.5 || cy < CLIP_BOCA) {
				VERTEX = vec3(0.0);
			} else {
				VERTEX.y -= desce;
			}
		}
	} else if (a < 0.5) {
		VERTEX.z += ferrolho;
	} else if (a < 0.83) {
		if (sl > 0.5 && sl < 14.5 && sl > cartuchos + 0.5) {
			VERTEX = vec3(0.0);
		} else if (sl > 14.5) {
			VERTEX.y += (CHEIO - clamp(cartuchos, 0.0, CHEIO)) * PASSO;
		}
	}
}

// relevo a partir de uma altura h (metros) sem tangentes: usa as derivadas da tela
vec3 bump(vec3 n, vec3 pos, float h) {
	vec3 dpx = dFdx(pos);
	vec3 dpy = dFdy(pos);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpy, n);
	vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dhx * r1 + dhy * r2);
	return normalize(abs(det) * n - g);
}

void fragment() {
	int id = clamp(int(COLOR.r * 15.0 + 0.5), 0, 15);
	vec4 dv = texture(tex_v, UV);
	vec4 dn = texture(tex_n, UV);
	bool wood = id == 1 || id == 2;
	// ---- madeira (calculada sempre: as derivadas precisam valer em todos os pixels) ----
	// veio quase ao longo do cano (modelo: cano para -Z); o eixo dos anéis anda devagar para o lado e para cima ao
	// longo da peça, então as faces cortam os anéis e aparecem os arcos; o guarda-mão de cima é outra tábua
	vec3 q = op * 100.0;
	float al = q.z;
	float ua = q.x;
	float ub = q.y;
	float ac = ua + ub;
	// os dois lados iguais (espelhados): cada lado mostra os arcos da tábua; o eixo dos anéis da coronha sai pela face
	// perto da soleira (ponta das catedrais lá, abrindo para a frente) e sobe junto com a linha da coronha
	float uam = abs(ua);
	vec2 axs = id == 2 ? vec2(-4.5 + 0.05 * al, -6.0 + 0.03 * al) : vec2(2.45 + 0.2 * (al - 47.5), -9.8 + (47.5 - al) * 0.12);
	vec2 rel = vec2(uam, ub) - axs;
	float warp = texture(tex_w, vec2(al * 0.01, ub * 0.02 + 0.3)).b - 0.5;
	float warp2 = texture(tex_w, vec2(al * 0.035 + 0.4, ub * 0.06 + 0.2)).r - 0.5;
	vec4 tw = texture(tex_w, vec2(al * 0.045, ac * 0.2));
	vec4 tp = texture(tex_w, vec2(al * 0.07 + 0.31, ac * 0.29 + 0.57));
	vec4 ts = texture(tex_w, vec2(al * 0.008 + 0.13, ac * 0.06 + 0.71));
	float rr = length(rel * vec2(1.0, 0.8));
	// anéis finos (uns 3 por cm) com o lenho tardio em linha estreita; somem de longe (sem chiar na tela)
	float rf = rr * (3.0 + ts.r * 1.2) + warp * 4.0 + warp2 * 0.5;
	float ring = fract(rf);
	float late = smoothstep(0.55, 0.88, ring) * (1.0 - smoothstep(0.92, 1.0, ring)) * (0.55 + 0.45 * tw.g);
	late *= 1.0 - smoothstep(0.25, 0.7, fwidth(rf));
	// faixas largas mais escuras (figura) por cima dos anéis
	float band = smoothstep(0.2, 0.95, sin(rr * 1.3 + warp * 2.5) * 0.5 + 0.5);
	// ícone do inventário (clarear alto): madeira menos alaranjada e metal mais claro, para ler no fundo escuro
	float icon = smoothstep(2.0, 3.0, clarear);
	float wk = 1.0 + (clarear - 1.35) * 0.1;
	vec3 e0 = id == 2 ? vec3(0.48, 0.27, 0.13) : vec3(0.47, 0.265, 0.125);
	vec3 wc = mix(e0, vec3(0.12, 0.05, 0.028), late * 0.55) * (1.0 - band * 0.3);
	// manchas compridas escuras e claras ao longo do veio, fibras e poros
	wc *= (0.8 + 0.4 * ts.g) * (0.9 + 0.2 * tw.r) * (0.88 + 0.24 * tw.a) * (1.0 - 0.15 * tp.g);
	float ww = COLOR.g * 0.5 * smoothstep(0.45, 0.65, dv.g);
	wc = mix(wc, vec3(0.25, 0.14, 0.07), ww * 0.5);
	float wr = 0.48 + tp.g * 0.22 + (dv.b - 0.5) * 0.12 + ww * 0.2 - late * 0.06;
	float h = tw.r * 0.002 - tp.g * 0.004 - late * 0.0015;
	vec3 nb = bump(NORMAL, VERTEX, h * 0.01);
	// ---- metal ----
	vec3 par = PAR[id];
	vec4 gw = GASTO[id];
	bool warm = id == 6 || id == 10 || id == 11 || id == 13;
	float cl = warm ? mix(clarear, 1.35 + (clarear - 1.35) * 0.32, icon) : clarear * (1.0 + 0.45 * icon);
	vec3 mc = COR[id] * cl * (1.0 + (dv.r - 0.5) * 0.22);
	float w = COLOR.g * par.z * smoothstep(0.40, 0.62, dv.g);
	float k = max(w, dv.a * par.z * 0.35);
	mc = mix(mc, gw.rgb * cl, k);
	mc = id == 10 ? mix(mc, vec3(dot(mc, vec3(0.299, 0.587, 0.114))), 0.25 * icon) : mc;
	if (wood) {
		ALBEDO = mix(wc, vec3(dot(wc, vec3(0.299, 0.587, 0.114))), 0.22 * icon) * wk;
		ROUGHNESS = clamp(wr, 0.2, 1.0);
		METALLIC = 0.0;
		NORMAL = nb;
	} else {
		ALBEDO = mc;
		ROUGHNESS = clamp(mix(par.x + (dv.b - 0.5) * 0.18, 0.32, k * gw.a), 0.12, 1.0);
		METALLIC = mix(par.y, gw.a, k);
		NORMAL_MAP = vec3((dn.rg - 0.5) * 0.4 + 0.5, 1.0);
	}
	SPECULAR = 0.5;
	AO = COLOR.b;
	AO_LIGHT_AFFECT = 0.3;
	if (id == 6) {
		ALBEDO = COR[6] * 0.25;
		EMISSION = COR[6] * 0.55;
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
