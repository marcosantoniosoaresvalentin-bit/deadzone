// Material único da Serrada do Deadzone (montada por tools/build_serrada.gd). Cada vértice traz:
//  COLOR.r = peça: 0 caixa niquelada acetinada, 1 nogueira da telha, 2 nogueira do punho, 3 aço fosfatizado,
//            4 aço polido, 5 borracha, 6 ponto vermelho da massa, 7 furo escuro, 8 plástico vermelho dos cartuchos,
//            9 aço preto fosco, 10 latão (base dos cartuchos e gatilhos), 11 aço oxidado azulado (canos),
//            12 nogueira quadriculada do punho, 13 nogueira quadriculada da telha, 14 fundo da gravação,
//            15 bases dos cartuchos nas câmaras (latão; a espoleta no meio) — com "carga" 0 viram o furo escuro
//  COLOR.g = quina (ali o acabamento gasta); COLOR.b = oclusão dos cantos (feita no computador)
//  COLOR.a = 0 no monobloco, nos canos, na telha e no que vai junto: giram em volta do pino da dobradiça ("eixo": y e z
//            do modelo, m) quando a arma abre ("abre", radianos; a boca desce e a culatra sobe)
// Madeira em 3D como na AK (tex_w): anéis em volta de um eixo paralelo ao veio de cada peça, fibras, poros e tom;
// o quadriculado em losangos é desenhado aqui. Metal: relevo fino, manchas, desgaste e riscos (tex_n e tex_v).
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
#include "res://assets/weapons/skins/arma_skin.gdshaderinc"
// papel de cada peça na skin (0 não muda, 1 corpo, 2 guarnição, 3 detalhe)
const int SK_PAPEL[16] = int[16](1, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 3, 2, 2, 0, 0);
uniform sampler2D tex_w : filter_linear_mipmap, repeat_enable;
uniform float clarear : hint_range(0.5, 4.0) = 1.35;
uniform float abre = 0.0;
uniform vec2 eixo = vec2(-0.023, -0.046);
uniform float carga = 1.0;      // 1 = cartuchos nas câmaras; 0 = vazias (o extrator tirou, os novos ainda não entraram)

varying vec3 op;

const vec3 COR[16] = vec3[16](
	vec3(0.46, 0.455, 0.44),
	vec3(0.0),
	vec3(0.0),
	vec3(0.050, 0.051, 0.053),
	vec3(0.48, 0.49, 0.51),
	vec3(0.024, 0.024, 0.025),
	vec3(1.0, 0.20, 0.05),
	vec3(0.005, 0.005, 0.005),
	vec3(0.30, 0.026, 0.020),
	vec3(0.028, 0.029, 0.031),
	vec3(0.50, 0.36, 0.13),
	vec3(0.036, 0.041, 0.054),
	vec3(0.0),
	vec3(0.0),
	vec3(0.15, 0.147, 0.14),
	vec3(0.50, 0.36, 0.13)
);
// rugosidade, metal, quanto a quina gasta
const vec3 PAR[16] = vec3[16](
	vec3(0.30, 1.0, 0.14),
	vec3(0.42, 0.0, 0.5),
	vec3(0.45, 0.0, 0.5),
	vec3(0.38, 0.75, 0.85),
	vec3(0.22, 1.0, 0.0),
	vec3(0.88, 0.0, 0.0),
	vec3(0.50, 0.0, 0.0),
	vec3(0.95, 0.0, 0.0),
	vec3(0.42, 0.0, 0.25),
	vec3(0.55, 0.5, 0.6),
	vec3(0.28, 1.0, 0.0),
	vec3(0.28, 0.9, 0.55),
	vec3(0.6, 0.0, 0.3),
	vec3(0.6, 0.0, 0.3),
	vec3(0.72, 0.7, 0.0),
	vec3(0.28, 1.0, 0.0)
);
// cor da quina gasta (rgb) e se ali aparece metal (a)
const vec4 GASTO[16] = vec4[16](
	vec4(0.56, 0.56, 0.54, 1.0),
	vec4(0.0),
	vec4(0.0),
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.48, 0.49, 0.51, 1.0),
	vec4(0.03, 0.03, 0.03, 0.0),
	vec4(1.0, 0.20, 0.05, 0.0),
	vec4(0.005, 0.005, 0.005, 0.0),
	vec4(0.48, 0.07, 0.055, 0.0),
	vec4(0.36, 0.37, 0.39, 1.0),
	vec4(0.50, 0.36, 0.13, 1.0),
	vec4(0.38, 0.39, 0.41, 1.0),
	vec4(0.0),
	vec4(0.0),
	vec4(0.15, 0.147, 0.14, 1.0),
	vec4(0.50, 0.36, 0.13, 1.0)
);

void vertex() {
	sk_p = VERTEX;
	sk_n = NORMAL;
	op = VERTEX;
	if (COLOR.a < 0.5 && abre != 0.0) {
		float c = cos(abre);
		float s = sin(abre);
		vec2 p = VERTEX.yz - eixo;
		VERTEX.yz = eixo + vec2(c * p.x + s * p.y, -s * p.x + c * p.y);
		NORMAL.yz = vec2(c * NORMAL.y + s * NORMAL.z, -s * NORMAL.y + c * NORMAL.z);
		TANGENT.yz = vec2(c * TANGENT.y + s * TANGENT.z, -s * TANGENT.y + c * TANGENT.z);
		BINORMAL.yz = vec2(c * BINORMAL.y + s * BINORMAL.z, -s * BINORMAL.y + c * BINORMAL.z);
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
	// base do cartucho na câmara: a espoleta (aço polido) no meio de cada cano (eixos em x = ±1,2 cm, y = 0)
	bool vazia = false;
	if (id == 15) {
		if (length(vec2(abs(op.x) - 0.012, op.y)) < 0.0028) {
			id = 4;
		}
		vazia = carga < 0.5;
	}
	vec4 dv = texture(tex_v, UV);
	vec4 dn = texture(tex_n, UV);
	bool wood = id == 1 || id == 2 || id == 12 || id == 13;
	bool gr = id == 2 || id == 12;
	// ---- madeira (calculada sempre: as derivadas precisam valer em todos os pixels) ----
	// eixo do veio (modelo: cano para -Z): telha ao longo dos canos, punho inclinado
	vec3 g = gr ? vec3(0.0, -0.922, 0.387) : vec3(0.0, 0.0, 1.0);
	vec3 by = normalize(cross(g, vec3(1.0, 0.0, 0.0)));
	vec3 q = op * 100.0;
	float al = dot(q, g);
	float ua = q.x;
	float ub = dot(q, by);
	float ac = ua + ub;
	vec2 c0 = gr ? vec2(-19.0, 11.0) : vec2(-21.0, 2.0);
	float warp = texture(tex_w, vec2(al * 0.018, ac * 0.045)).b - 0.5;
	float ring = fract(length(vec2(ua, ub) - c0) * 1.7 + warp * 2.8 + al * 0.03);
	float late = smoothstep(0.35, 0.96, ring);
	vec4 tw = texture(tex_w, vec2(al * 0.045, ac * 0.2));
	vec4 tp = texture(tex_w, vec2(al * 0.07 + 0.31, ac * 0.29 + 0.57));
	// ícone do inventário (clarear alto): madeira um pouco mais clara e menos alaranjada, metal claro sem estourar
	float icon = smoothstep(2.0, 3.0, clarear);
	float wk = 1.0 + (clarear - 1.35) * 0.16;
	// nogueira escura: tom de chocolate com os anéis tardios quase pretos
	vec3 wc = mix(vec3(0.20, 0.098, 0.044), vec3(0.068, 0.031, 0.013), late * 0.8);
	wc *= (0.88 + 0.24 * tw.r) * (0.82 + 0.36 * tw.a) * (1.0 - 0.4 * tp.g);
	float ww = COLOR.g * 0.5 * smoothstep(0.45, 0.65, dv.g);
	wc = mix(wc, vec3(0.30, 0.16, 0.07), ww * 0.6);
	float wr = 0.38 + tp.g * 0.25 + (dv.b - 0.5) * 0.12 + ww * 0.25;
	float h = tw.r * 0.002 - tp.g * 0.004;
	// quadriculado em losangos (some de longe, sem chuviscar)
	float f1 = (al * 0.866 + ac * 0.5) / 0.28;
	float f2 = (al * 0.866 - ac * 0.5) / 0.28;
	float fade = 1.0 - smoothstep(0.3, 0.7, max(fwidth(f1), fwidth(f2)));
	float pyr = min(1.0 - abs(fract(f1) * 2.0 - 1.0), 1.0 - abs(fract(f2) * 2.0 - 1.0));
	if (id == 12 || id == 13) {
		h = pyr * 0.06 * fade;
		wc *= mix(0.78, 0.6 + 0.5 * pyr, fade);
		wr = mix(wr, 0.5 + (1.0 - pyr) * 0.25, fade);
	}
	vec3 nb = bump(NORMAL, VERTEX, h * 0.01);
	// ---- metal ----
	vec3 par = PAR[id];
	vec4 gw = GASTO[id];
	// o níquel e o aço polido já são claros (no ícone clareiam pouco); latão e plástico quase nada (senão estouram)
	bool light = id == 0 || id == 4;
	bool warm = id == 6 || id == 8 || id == 10;
	float cl = warm ? mix(clarear, 1.35 + (clarear - 1.35) * 0.3, icon)
		: (light ? mix(clarear, 1.35 + (clarear - 1.35) * 0.45, icon) : clarear * (1.0 + 0.45 * icon));
	// o níquel é uniforme (pouca mancha e relevo fino)
	bool nik = id == 0;
	vec3 mc = COR[id] * cl * (1.0 + (dv.r - 0.5) * (nik ? 0.08 : 0.22));
	float w = COLOR.g * par.z * smoothstep(0.40, 0.62, dv.g);
	float k = max(w, dv.a * par.z * 0.35);
	mc = mix(mc, gw.rgb * cl, k);
	if (wood) {
		ALBEDO = mix(wc, vec3(dot(wc, vec3(0.299, 0.587, 0.114))), 0.18 * icon) * wk;
		ROUGHNESS = clamp(wr, 0.2, 1.0);
		METALLIC = 0.0;
		NORMAL = nb;
	} else {
		ALBEDO = mc;
		ROUGHNESS = clamp(mix(par.x + (dv.b - 0.5) * (nik ? 0.05 : 0.18), 0.35, k * gw.a), 0.12, 1.0);
		METALLIC = mix(par.y, gw.a, k);
		NORMAL_MAP = vec3((dn.rg - 0.5) * (nik ? mix(0.16, 0.05, icon) : 0.4) + 0.5, 1.0);
	}
	SPECULAR = 0.5;
	AO = COLOR.b;
	AO_LIGHT_AFFECT = 0.3;
	if (id == 6) {
		ALBEDO = COR[6] * 0.25;
		EMISSION = COR[6] * 0.9;
	}
	if (vazia) {
		// câmara vazia: o furo escuro do cano
		ALBEDO = vec3(0.006);
		ROUGHNESS = 0.9;
		METALLIC = 0.0;
		AO = 0.2;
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
