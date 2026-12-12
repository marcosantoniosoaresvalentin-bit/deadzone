// Material único da CZ 75 do Deadzone (montada por tools/build_cz75.gd). Cada vértice traz:
//  COLOR.r = peça: 0 ferrolho de aço oxidado azulado polido, 1 armação de aço preto fosco, 2 nogueira quadriculada das
//            placas, 3 aço fosfatizado (pinos, alavancas, cão), 4 aço polido, 5 base do pente (aço preto), 6 ponto
//            laranja aceso da massa, 7 furo escuro, 8 cobre da ponta dos cartuchos, 9 aço preto (gatilho, botão do
//            pente), 10 latão, 11 cano de aço escuro, 12 corpo do pente (aço azulado), 13 tinta branca (pontos da alça),
//            14 armação quadriculada (frente e costas do punho), 15 nogueira lisa (borda das placas)
//  COLOR.g = quina (ali o acabamento gasta); COLOR.b = oclusão dos cantos (feita no computador)
//  COLOR.a = 0 no ferrolho e nas miras (anda para trás com "ferrolho", m: a cada tiro, e fica aberto com o pente vazio);
//            2/3 no pente (some com "pente" = 0, quando ele sai da arma); 1 no resto
//  UV2.x = posição do cartucho no pente (1 = o de cima; 4, 8, 12 e 16 = os que aparecem nos furos de conferência):
//          com "cartuchos" menor que a posição ele some
// Metal: relevo fino, manchas, desgaste e riscos (tex_n e tex_v, os da M4, repetem a cada 5 cm). Madeira em 3D como na
// Serrada (tex_w): anéis em volta de um eixo paralelo ao punho, fibras, poros e tom; o quadriculado em losangos é
// desenhado aqui (na madeira e, mais fino, no aço da frente e das costas do punho).
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
#include "res://assets/weapons/skins/arma_skin.gdshaderinc"
// papel de cada peça na skin (0 não muda, 1 corpo, 2 guarnição, 3 detalhe)
const int SK_PAPEL[16] = int[16](1, 2, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 3);
uniform sampler2D tex_w : filter_linear_mipmap, repeat_enable;
uniform float clarear : hint_range(0.5, 4.0) = 1.35;
uniform float ferrolho = 0.0;
uniform float manivela = 0.0;
uniform float pente = 1.0;
uniform float cartuchos = 16.0;

varying vec3 op;

const vec3 COR[16] = vec3[16](
	vec3(0.072, 0.076, 0.088),
	vec3(0.046, 0.046, 0.048),
	vec3(0.0),
	vec3(0.075, 0.076, 0.080),
	vec3(0.48, 0.49, 0.51),
	vec3(0.050, 0.050, 0.053),
	vec3(1.0, 0.40, 0.05),
	vec3(0.005, 0.005, 0.005),
	vec3(0.52, 0.25, 0.13),
	vec3(0.030, 0.031, 0.034),
	vec3(0.50, 0.36, 0.13),
	vec3(0.068, 0.070, 0.074),
	vec3(0.064, 0.068, 0.080),
	vec3(0.75, 0.75, 0.72),
	vec3(0.046, 0.046, 0.048),
	vec3(0.0)
);
// rugosidade, metal, quanto a quina gasta
const vec3 PAR[16] = vec3[16](
	vec3(0.30, 0.90, 0.70),
	vec3(0.58, 0.40, 0.60),
	vec3(0.6, 0.0, 0.3),
	vec3(0.38, 0.75, 0.85),
	vec3(0.22, 1.0, 0.0),
	vec3(0.45, 0.60, 0.60),
	vec3(0.50, 0.0, 0.0),
	vec3(0.95, 0.0, 0.0),
	vec3(0.32, 1.0, 0.0),
	vec3(0.48, 0.55, 0.6),
	vec3(0.30, 1.0, 0.0),
	vec3(0.32, 0.90, 0.30),
	vec3(0.36, 0.75, 0.6),
	vec3(0.60, 0.0, 0.0),
	vec3(0.66, 0.38, 0.45),
	vec3(0.6, 0.0, 0.3)
);
// cor da quina gasta (rgb) e se ali aparece metal (a)
const vec4 GASTO[16] = vec4[16](
	vec4(0.34, 0.36, 0.40, 1.0),
	vec4(0.32, 0.33, 0.35, 1.0),
	vec4(0.0),
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.48, 0.49, 0.51, 1.0),
	vec4(0.33, 0.34, 0.36, 1.0),
	vec4(1.0, 0.40, 0.05, 0.0),
	vec4(0.005, 0.005, 0.005, 0.0),
	vec4(0.52, 0.25, 0.13, 1.0),
	vec4(0.40, 0.40, 0.42, 1.0),
	vec4(0.50, 0.36, 0.13, 1.0),
	vec4(0.42, 0.43, 0.45, 1.0),
	vec4(0.32, 0.33, 0.36, 1.0),
	vec4(0.75, 0.75, 0.72, 0.0),
	vec4(0.32, 0.33, 0.35, 1.0),
	vec4(0.0)
);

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
		if (pente < 0.5 || (sl > 0.5 && sl > cartuchos + 0.5)) {
			VERTEX = vec3(0.0);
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
	vec4 dn = texture(tex_n, UV);
	vec4 dv = texture(tex_v, UV);
	bool wood = id == 2 || id == 15;
	// ---- madeira e quadriculado (calculados sempre: as derivadas precisam valer em todos os pixels) ----
	// eixo do veio: ao longo do punho (modelo: cano para -Z, punho inclinado 17 graus)
	vec3 g = vec3(0.0, -0.956, 0.292);
	vec3 by = normalize(cross(g, vec3(1.0, 0.0, 0.0)));
	vec3 q = op * 100.0;
	float al = dot(q, g);
	float ua = q.x;
	float ub = dot(q, by);
	float ac = ua + ub;
	float warp = texture(tex_w, vec2(al * 0.018, ac * 0.045)).b - 0.5;
	float ring = fract(length(vec2(ua, ub) - vec2(-15.0, 9.0)) * 1.7 + warp * 2.8 + al * 0.03);
	float late = smoothstep(0.35, 0.96, ring);
	vec4 tw = texture(tex_w, vec2(al * 0.045, ac * 0.2));
	vec4 tp = texture(tex_w, vec2(al * 0.07 + 0.31, ac * 0.29 + 0.57));
	// ícone do inventário (clarear alto): madeira um pouco mais clara, metal claro sem estourar
	float icon = smoothstep(2.0, 3.0, clarear);
	float wk = 1.0 + (clarear - 1.35) * 0.16;
	// nogueira média: castanho avermelhado com os anéis tardios escuros
	vec3 wc = mix(vec3(0.25, 0.115, 0.048), vec3(0.085, 0.036, 0.014), late * 0.8);
	wc *= (0.88 + 0.24 * tw.r) * (0.82 + 0.36 * tw.a) * (1.0 - 0.4 * tp.g);
	float ww = COLOR.g * 0.5 * smoothstep(0.45, 0.65, dv.g);
	wc = mix(wc, vec3(0.34, 0.18, 0.08), ww * 0.6);
	float wr = 0.36 + tp.g * 0.25 + (dv.b - 0.5) * 0.12 + ww * 0.25;
	float h = tw.r * 0.002 - tp.g * 0.004;
	// quadriculado em losangos (some de longe, sem chuviscar): na madeira 0,28 cm, no aço do punho 0,16 cm
	float pitch = id == 14 ? 0.16 : 0.28;
	float f1 = (al * 0.866 + ac * 0.5) / pitch;
	float f2 = (al * 0.866 - ac * 0.5) / pitch;
	float fade = 1.0 - smoothstep(0.3, 0.7, max(fwidth(f1), fwidth(f2)));
	float pyr = min(1.0 - abs(fract(f1) * 2.0 - 1.0), 1.0 - abs(fract(f2) * 2.0 - 1.0));
	if (id == 2) {
		h = pyr * 0.06 * fade;
		wc *= mix(0.78, 0.6 + 0.5 * pyr, fade);
		wr = mix(wr, 0.5 + (1.0 - pyr) * 0.25, fade);
	}
	if (id == 14) {
		h = pyr * 0.035 * fade;
	}
	vec3 nb = bump(NORMAL, VERTEX, h * 0.01);
	// ---- metal ----
	vec3 par = PAR[id];
	vec4 gw = GASTO[id];
	// o latão, o cobre, o aço polido, o ponto aceso e a tinta quase não clareiam no ícone (senão estouram)
	bool keep = id == 4 || id == 6 || id == 8 || id == 10 || id == 13;
	float cl = keep ? mix(clarear, 1.35 + (clarear - 1.35) * 0.3, icon) : clarear * (1.0 + 0.45 * icon);
	vec3 c = COR[id] * cl * (1.0 + (dv.r - 0.5) * 0.22);
	float w = COLOR.g * par.z * smoothstep(0.40, 0.62, dv.g);
	float k = max(w, dv.a * par.z * 0.35);
	c = mix(c, gw.rgb * cl, k);
	if (wood) {
		ALBEDO = mix(wc, vec3(dot(wc, vec3(0.299, 0.587, 0.114))), 0.15 * icon) * wk;
		ROUGHNESS = clamp(wr, 0.2, 1.0);
		METALLIC = 0.0;
		NORMAL = nb;
	} else if (id == 14) {
		ALBEDO = c * mix(1.0, 0.75 + 0.4 * pyr, fade);
		ROUGHNESS = clamp(par.x + (dv.b - 0.5) * 0.18 + (1.0 - pyr) * 0.15 * fade, 0.12, 1.0);
		METALLIC = par.y;
		NORMAL = nb;
	} else {
		ALBEDO = c;
		ROUGHNESS = clamp(mix(par.x + (dv.b - 0.5) * 0.18, 0.35, k * gw.a), 0.12, 1.0);
		METALLIC = mix(par.y, gw.a, k);
		NORMAL_MAP = vec3((dn.rg - 0.5) * (id == 13 || id == 6 ? 0.0 : 0.4) + 0.5, 1.0);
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
