// CASCA DOS BAÚS DO DZ ROYALE (dzr_bau.gd): o metal das peças, com luz da cena.
//  - modo 0: cor lisa (as malhas feitas em código): grafite envernizado, ouro, prata... com uma variação leve de
//    aspereza (metal escovado) para não ficar com cara de plástico.
//  - modo 1: a textura da caixa do jogo (caixa3d.gd, mesma conta do casca.gdshader): a pintura vira grafite (a sombra,
//    o desgaste e os riscos de origem ficam) e o metal vira ouro.
//  - Energia (0 a 1): linhas acesas que correm pela pintura (padrao: 0 colmeia, 1 circuito, 2 faixas em volta do eixo
//    Y, 3 anéis em volta do eixo Y, para tampos redondos), com pulsos subindo (no 3, se abrindo do meio para fora); a costura (uma faixa fina na altura costura_y, no espaço do objeto) brilha sempre um pouco
//    e acende com a energia; o contorno (fresnel) na cor de borda separa a peça escura do fundo escuro.
shader_type spatial;
render_mode cull_back;

uniform int modo = 0;
uniform vec3 cor : source_color = vec3(0.07, 0.072, 0.09);
uniform float metalico = 0.4;
uniform float aspereza = 0.38;
uniform float escovado = 0.08;                 // variação de aspereza (riscos finos do metal)
uniform sampler2D tex_cor : filter_linear_mipmap, repeat_disable;     // modo 1 (sem source_color: a conta é no sRGB)
uniform sampler2D tex_relevo : hint_normal, filter_linear_mipmap, repeat_disable;
uniform vec3 pintura = vec3(0.075, 0.075, 0.095);   // modo 1: a pintura (sRGB)
uniform float ouro_met = 0.75;                 // modo 1: o metal (ouro)
uniform float ouro_rug = 0.3;

uniform vec3 cor_energia : source_color = vec3(0.76, 0.17, 1.0);
uniform float energia = 0.0;
uniform int padrao = -1;                       // -1 sem linhas, 0 colmeia, 1 circuito, 2 faixas (cilíndrico), 3 anéis
uniform float escala_padrao = 12.0;            // células por metro (padrao 2: faixas na volta inteira)
uniform float linha_base = 0.0;                // quanto as linhas aparecem com energia 0
uniform float costura_y = -99.0;
uniform float costura_larg = 0.006;
uniform float costura_base = 0.3;
uniform vec3 cor_borda : source_color = vec3(0.55, 0.3, 1.0);
uniform float borda = 0.25;

varying vec3 op;
varying vec3 on;

void vertex() {
	op = VERTEX;
	on = NORMAL;
}

vec3 linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

// coordenadas no plano da face (as peças são quase todas de faces retas)
vec2 plano(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.x > a.y && a.x > a.z) {
		return p.zy;
	}
	if (a.y > a.z) {
		return p.xz;
	}
	return p.xy;
}

// colmeia: x = distância até a borda do hexágono (0 na borda, 0.5 no meio), yz = célula
vec3 colmeia(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 hc = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - hc.xy * s, p - (hc.zw + 0.5) * s);
	vec4 r = dot(h.xy, h.xy) < dot(h.zw, h.zw) ? vec4(h.xy, hc.xy) : vec4(h.zw, hc.zw + 0.5);
	vec2 a = abs(r.xy);
	return vec3(0.5 - max(dot(a, s * 0.5), a.x), r.zw);
}

// linhas de energia: x = linha (0 a 1), y = fase do pulso, z = célula acesa por inteiro
vec3 linhas(vec2 p, float y) {
	float l = 0.0;
	float fase = 0.0;
	float cel = 0.0;
	if (padrao == 0) {
		vec3 h = colmeia(p);
		float w = fwidth(h.x) + 0.0001;
		l = 1.0 - smoothstep(0.025 - w, 0.025 + w, h.x);
		float k = hash12(h.yz);
		fase = k;
		cel = step(0.86, k) * (0.5 + 0.5 * sin(TIME * 2.3 + k * 40.0)) * smoothstep(0.08, 0.2, h.x);
	} else if (padrao == 1) {
		vec2 g = floor(p);
		vec2 f = fract(p);
		float w = fwidth(p.x) + fwidth(p.y) + 0.0001;
		float hx = step(0.55, hash12(g));
		float hy = step(0.6, hash12(g + 17.3));
		float dx = min(f.y, 1.0 - f.y);
		float dy = min(f.x, 1.0 - f.x);
		l = max(hx * (1.0 - smoothstep(0.05 - w, 0.05 + w, dx)), hy * (1.0 - smoothstep(0.05 - w, 0.05 + w, dy)));
		// pontinhos (vias) em alguns cruzamentos
		float via = step(0.7, hash12(floor(p + 0.5) + 3.1)) * (1.0 - smoothstep(0.1 - w, 0.1 + w, length(fract(p + 0.5) - 0.5)));
		l = max(l, via);
		fase = hash12(g + 5.0);
	} else {
		float a = p.x;
		float f = fract(a);
		float w = fwidth(a) + 0.0001;
		l = 1.0 - smoothstep(0.04 - w, 0.04 + w, min(f, 1.0 - f));
		fase = hash12(vec2(floor(a + 0.5), 1.0));
	}
	// longe (células menores que poucos pixels): some, para não tremer
	l *= 1.0 - smoothstep(0.12, 0.3, fwidth(p.x) + fwidth(p.y));
	return vec3(l, fase, cel);
}

void fragment() {
	float pint = 1.0;                // quanto é pintura (as linhas de energia só correm nela)
	if (modo == 1) {
		vec3 c = texture(tex_cor, UV).rgb;
		vec3 cb = textureLod(tex_cor, UV, 1.6).rgb;          // borrada: os riscos finos de desgaste somem
		float mx = max(c.r, max(c.g, c.b));
		float mn = min(c.r, min(c.g, c.b));
		float sat = (mx - mn) / (mx + 1e-4);
		float satb = (max(cb.r, max(cb.g, cb.b)) - min(cb.r, min(cb.g, cb.b))) / (max(cb.r, max(cb.g, cb.b)) + 1e-4);
		pint = max(smoothstep(0.16, 0.38, sat), smoothstep(0.3, 0.46, satb) * smoothstep(0.12, 0.3, max(c.r, max(c.g, c.b))));
		float lum = dot(c, vec3(0.299, 0.587, 0.114));
		vec3 tinta = clamp(pintura * (0.6 + 0.4 * mx / 0.451) * 1.3, 0.0, 1.0);
		float lm = clamp((lum - 0.2) / 0.55, 0.0, 1.0);
		vec3 met = clamp(vec3(1.0, 0.79, 0.36) * (0.72 + 0.36 * lm), 0.0, 1.0);    // ouro limpo, com um pouco do relevo
		ALBEDO = linear(mix(met, tinta, pint));
		METALLIC = mix(ouro_met, metalico, pint);
		ROUGHNESS = mix(ouro_rug, aspereza, pint);
		NORMAL_MAP = texture(tex_relevo, UV).rgb;
		NORMAL_MAP_DEPTH = 0.55;                             // amassados mais suaves (peça nova, não gasta)
	} else {
		ALBEDO = cor;
		METALLIC = metalico;
		vec2 q = plano(op, on);
		float r = ruido(q * vec2(220.0, 9.0)) * 0.6 + ruido(q * 31.0) * 0.4;
		ROUGHNESS = clamp(aspereza + (r - 0.5) * escovado * 2.0, 0.05, 1.0);
	}
	vec3 e = vec3(0.0);
	if (padrao >= 0) {
		vec2 q = plano(op, on) * escala_padrao;
		float ep = op.y;                                     // eixo por onde os pulsos correm
		if (padrao == 2) {
			q = vec2(atan(op.x, op.z) * 0.159155 * escala_padrao, op.y);
		} else if (padrao == 3) {
			float r = length(op.xz);
			q = vec2(r * escala_padrao, 0.0);
			ep = r * 0.8;
		}
		vec3 ln = linhas(q, op.y);
		float pulso = pow(0.5 + 0.5 * sin(ep * 11.0 - TIME * 4.2 + ln.y * 6.2832), 6.0);
		float onda = 0.55 + 0.45 * sin(ep * 3.0 - TIME * 1.7);
		e += cor_energia * pint * (ln.x * (linha_base + energia * (0.35 + 2.2 * pulso) * onda) + ln.z * energia * 0.22);
	}
	float cs = 1.0 - smoothstep(costura_larg * 0.5, costura_larg, abs(op.y - costura_y));
	float corre = 0.75 + 0.25 * sin(atan(op.x, op.z) * 2.0 - TIME * 2.6);
	e += cor_energia * cs * (costura_base + 2.4 * energia) * corre;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	e += cor_borda * fr * borda * (0.55 + 0.9 * energia);
	EMISSION = e;
}
