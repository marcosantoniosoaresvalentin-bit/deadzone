// Material único da AK do Deadzone (montada por tools/build_ak.gd). Cada vértice traz:
//  COLOR.r = peça: 0 aço oxidado, 1 madeira dos guarda-mãos, 2 madeira do punho, 3 aço fosfatizado, 4 aço polido,
//            5 borracha, 6 ponto laranja da massa, 7 furo escuro, 8 aço do pente, 9 pontos verdes da alça,
//            10 madeira quadriculada do punho, 11 trilho, 12 madeira da coronha
//  COLOR.g = quina (ali o acabamento gasta); COLOR.b = oclusão dos cantos (feita no computador)
// Madeira em 3D: anéis em volta de um eixo paralelo ao veio de cada peça (ondulados por ruído), fibras, poros e tom
// (tex_w, eixo x ao longo do veio). Metal: relevo fino, manchas, desgaste e riscos (tex_n e tex_v, a cada 5 cm).
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
#include "res://assets/weapons/skins/arma_skin.gdshaderinc"
// papel de cada peça na skin (0 não muda, 1 corpo, 2 guarnição, 3 detalhe)
const int SK_PAPEL[16] = int[16](1, 2, 2, 0, 0, 0, 0, 0, 3, 0, 2, 0, 2, 0, 0, 0);
uniform sampler2D tex_w : filter_linear_mipmap, repeat_enable;
uniform float clarear : hint_range(0.5, 4.0) = 1.35;

varying vec3 op;

const vec3 COR[13] = vec3[13](
	vec3(0.030, 0.034, 0.045),
	vec3(0.0),
	vec3(0.0),
	vec3(0.045, 0.046, 0.048),
	vec3(0.50, 0.50, 0.52),
	vec3(0.024, 0.024, 0.025),
	vec3(1.0, 0.42, 0.06),
	vec3(0.005, 0.005, 0.005),
	vec3(0.055, 0.057, 0.062),
	vec3(0.35, 1.0, 0.22),
	vec3(0.0),
	vec3(0.030, 0.031, 0.033),
	vec3(0.0)
);
// rugosidade, metal, quanto a quina gasta
const vec3 PAR[13] = vec3[13](
	vec3(0.38, 0.85, 0.55),
	vec3(0.42, 0.0, 0.5),
	vec3(0.45, 0.0, 0.5),
	vec3(0.5, 0.6, 0.6),
	vec3(0.22, 1.0, 0.0),
	vec3(0.88, 0.0, 0.0),
	vec3(0.5, 0.0, 0.0),
	vec3(0.95, 0.0, 0.0),
	vec3(0.5, 0.7, 0.45),
	vec3(0.5, 0.0, 0.0),
	vec3(0.6, 0.0, 0.3),
	vec3(0.55, 0.35, 0.25),
	vec3(0.42, 0.0, 0.5)
);
// cor da quina gasta (metal)
const vec3 GASTO[13] = vec3[13](
	vec3(0.30, 0.31, 0.33),
	vec3(0.0),
	vec3(0.0),
	vec3(0.36, 0.37, 0.39),
	vec3(0.50, 0.50, 0.52),
	vec3(0.03, 0.03, 0.03),
	vec3(1.0, 0.42, 0.06),
	vec3(0.005, 0.005, 0.005),
	vec3(0.30, 0.31, 0.33),
	vec3(0.35, 1.0, 0.22),
	vec3(0.0),
	vec3(0.30, 0.31, 0.33),
	vec3(0.0)
);

void vertex() {
	sk_p = VERTEX;
	sk_n = NORMAL;
	op = VERTEX;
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
	int id = clamp(int(COLOR.r * 15.0 + 0.5), 0, 12);
	vec4 dv = texture(tex_v, UV);
	vec4 dn = texture(tex_n, UV);
	bool wood = id == 1 || id == 2 || id == 10 || id == 12;
	// ---- madeira (calculada sempre: as derivadas precisam valer em todos os pixels) ----
	// eixo do veio (modelo: cano para -Z): guarda-mãos ao longo do cano, coronha inclinada, punho inclinado
	vec3 g = id == 12 ? vec3(0.0, -0.301, 0.954) : ((id == 2 || id == 10) ? vec3(0.0, -0.941, 0.338) : vec3(0.0, 0.0, 1.0));
	vec3 by = normalize(cross(g, vec3(1.0, 0.0, 0.0)));
	vec3 q = op * 100.0;
	float al = dot(q, g);
	float ua = q.x;
	float ub = dot(q, by);
	float ac = ua + ub;
	vec2 c0 = id == 12 ? vec2(-25.0, 4.5) : ((id == 2 || id == 10) ? vec2(-20.0, 12.0) : vec2(-22.0, 1.0));
	float warp = texture(tex_w, vec2(al * 0.018, ac * 0.045)).b - 0.5;
	float ring = fract(length(vec2(ua, ub) - c0) * 1.6 + warp * 2.6 + al * 0.035);
	float late = smoothstep(0.35, 0.96, ring);
	vec4 tw = texture(tex_w, vec2(al * 0.045, ac * 0.2));
	vec4 tp = texture(tex_w, vec2(al * 0.07 + 0.31, ac * 0.29 + 0.57));
	// ícone do inventário (clarear alto): madeira menos alaranjada e metal mais claro, para ler no fundo escuro
	float icon = smoothstep(2.0, 3.0, clarear);
	float wk = 1.0 + (clarear - 1.35) * 0.1;
	vec3 wc = mix(vec3(0.30, 0.13, 0.05), vec3(0.13, 0.05, 0.018), late * 0.75);
	wc *= (0.88 + 0.24 * tw.r) * (0.82 + 0.36 * tw.a) * (1.0 - 0.4 * tp.g);
	float ww = COLOR.g * 0.5 * smoothstep(0.45, 0.65, dv.g);
	wc = mix(wc, vec3(0.42, 0.21, 0.08), ww * 0.6);
	float wr = 0.4 + tp.g * 0.25 + (dv.b - 0.5) * 0.12 + ww * 0.25;
	float h = tw.r * 0.002 - tp.g * 0.004;
	// quadriculado em losangos no punho (some de longe, sem chuviscar)
	float f1 = (al * 0.866 + ac * 0.5) / 0.3;
	float f2 = (al * 0.866 - ac * 0.5) / 0.3;
	float fade = 1.0 - smoothstep(0.3, 0.7, max(fwidth(f1), fwidth(f2)));
	float pyr = min(1.0 - abs(fract(f1) * 2.0 - 1.0), 1.0 - abs(fract(f2) * 2.0 - 1.0));
	if (id == 10) {
		h = pyr * 0.06 * fade;
		wc *= mix(0.78, 0.6 + 0.5 * pyr, fade);
		wr = mix(wr, 0.5 + (1.0 - pyr) * 0.25, fade);
	}
	vec3 nb = bump(NORMAL, VERTEX, h * 0.01);
	// ---- metal ----
	vec3 par = PAR[id];
	float metal = step(0.3, par.y);
	vec3 mc = COR[id] * clarear * (1.0 + 0.9 * icon) * (0.88 + 0.24 * dv.r);
	mc = mix(mc, vec3(dot(mc, vec3(0.299, 0.587, 0.114))), 0.75 * icon);
	float w = COLOR.g * par.z * smoothstep(0.40, 0.62, dv.g);
	float k = max(w, dv.a * par.z * 0.3);
	mc = mix(mc, GASTO[id] * clarear, k);
	if (wood) {
		ALBEDO = mix(wc, vec3(dot(wc, vec3(0.299, 0.587, 0.114))), 0.22 * icon) * wk;
		ROUGHNESS = clamp(wr, 0.2, 1.0);
		METALLIC = 0.0;
		NORMAL = nb;
	} else {
		ALBEDO = mc;
		ROUGHNESS = clamp(mix(par.x + (dv.b - 0.5) * 0.18, 0.3, k), 0.12, 1.0);
		METALLIC = mix(par.y, 1.0, k * metal);
		NORMAL_MAP = vec3((dn.rg - 0.5) * 0.4 + 0.5, 1.0);
	}
	SPECULAR = 0.5;
	AO = COLOR.b;
	AO_LIGHT_AFFECT = 0.3;
	if (id == 6 || id == 9) {
		ALBEDO = COR[id] * 0.25;
		EMISSION = COR[id] * 0.9;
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
