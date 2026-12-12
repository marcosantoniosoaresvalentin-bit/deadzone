// Avião "Tormenta" (lendário): casco de nuvem de tempestade que corre para trás, raios que acendem de verdade (cada
// grupo no seu tempo, o clarão correndo da origem até as pontas e piscando duas ou três vezes), o halo do raio
// acendendo a nuvem em volta, relâmpago de fundo de vez em quando, bordos de ataque cromados, faíscas nas pontas das
// asas, hélices com as pontas elétricas e anel ciano na boca dos motores.
// Texturas de dados (tools/make_aviao_lote3.py): raios_* = (miolo, halo, fase do grupo); nuvem = (densidade, luz de
// cima, detalhe), emenda nos quatro lados.
shader_type spatial;
#include "res://assets/vehicles/skins/aviao_base.gdshaderinc"

uniform sampler2D raios_lado : filter_linear_mipmap, repeat_disable;
uniform sampler2D raios_asa : filter_linear_mipmap, repeat_disable;
uniform sampler2D raios_topo : filter_linear_mipmap, repeat_disable;
uniform sampler2D nuvem : filter_linear_mipmap, repeat_enable;
uniform float icone = 0.0;     // ícone da loja (tools/render_veh_icons.gd): raios acesos e faíscas ligadas

const vec3 FUNDO = vec3(0.014, 0.016, 0.042);
const vec3 NUV = vec3(0.065, 0.075, 0.135);
const vec3 NUV_LUZ = vec3(0.25, 0.27, 0.44);
const vec3 CIANO = vec3(0.15, 0.6, 1.0);
const vec3 BRANCO_QUENTE = vec3(2.5, 2.7, 3.2);
const vec3 HALO_FLASH = vec3(0.5, 0.65, 1.85);
const vec3 VIOLETA = vec3(0.3, 0.2, 0.7);
const vec3 CROMO = vec3(0.78, 0.8, 0.84);

float hash1(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

// pisca de relâmpago: um estalo forte e mais dois logo depois (t = segundos desde o começo do ciclo)
float estalo(float t) {
	float a = exp(-t * 14.0);
	float b = t > 0.16 ? exp(-(t - 0.16) * 16.0) * 0.8 : 0.0;
	float c = t > 0.42 ? exp(-(t - 0.42) * 10.0) * 0.55 : 0.0;
	return max(a, max(b, c));
}

// clarão de um ponto do raio: a fase (canal B) diz o grupo (g/6) e quanto o ponto está longe da origem do raio
float clarao(float ph) {
	float g = floor(ph * 6.0 + 0.001);
	float r = ph * 6.0 - g;
	float per = 3.3 + g * 0.61;
	return estalo(fract((TIME - r * 0.45) / per + g * 0.371) * per);
}

// nuvem em metros (q.x ao longo do avião, corre para trás): duas camadas em velocidades diferentes -> (densidade, luz)
vec2 nuvem_em(vec2 q) {
	vec3 a = texture(nuvem, vec2(q.x - TIME * 2.2, q.y) / 20.0).rgb;
	vec3 b = texture(nuvem, vec2(q.x - TIME * 3.8, q.y * 1.15 + 5.3) / 10.0 + vec2(0.31, 0.57)).rgb;
	float w = smoothstep(-0.12, 0.12, a.r - b.r * 0.75);
	return vec2(max(a.r, b.r * 0.75), mix(b.g, a.g, w));
}

vec3 cor_nuvem(vec2 dl, float alto) {
	vec3 c = mix(FUNDO, NUV, dl.x);
	c = mix(c, NUV_LUZ, clamp((dl.y - 0.5) * 2.2, 0.0, 1.0) * dl.x);
	c *= 1.0 - clamp((0.5 - dl.y) * 1.4, 0.0, 1.0) * 0.6 * dl.x;
	return c * alto;
}

// relâmpago de fundo: de vez em quando a nuvem inteira acende por dentro
vec3 fundo_relampago(vec2 dl) {
	float f = estalo(fract(TIME / 7.3 + 0.45) * 7.3);
	return VIOLETA * 0.5 * f * dl.x * (0.35 + clamp((dl.y - 0.35) * 1.6, 0.0, 1.0));
}

// luz dos raios de uma textura (w = peso da projeção, d = densidade da nuvem no ponto)
vec3 raio_em(sampler2D tx, vec2 uv, float w, float d) {
	vec3 r = texture(tx, uv).rgb;
	float dentro = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	float fl = max(clarao(r.b), icone * 0.6);
	vec3 e = r.r * mix(CIANO * 0.75, BRANCO_QUENTE, fl);
	e += r.g * mix(CIANO * 0.14, HALO_FLASH, fl);
	e += r.g * d * VIOLETA * 1.2 * fl;
	return e * w * dentro;
}

// faísca: linha quebrada de a até b (metros) que muda de forma 15 vezes por segundo e às vezes some
float arco(vec2 q, vec2 a, vec2 b, float seed, float amp) {
	vec2 ab = b - a;
	float L = length(ab);
	vec2 d = ab / L;
	vec2 n = vec2(-d.y, d.x);
	float t = dot(q - a, d) / L;
	float s = floor(TIME * 15.0) + seed;
	float x = clamp(t, 0.0, 1.0) * 9.0;
	float i = floor(x);
	float o = mix(hash1(i + s * 17.31), hash1(i + 1.0 + s * 17.31), fract(x)) - 0.5;
	float dist = abs(dot(q - a, n) - o * amp * sin(clamp(t, 0.0, 1.0) * 3.14159));
	float fw = fwidth(dist) + 0.004;
	float on = max(step(0.45, hash1(s * 3.7 + 1.3)), icone) * step(0.0, t) * step(t, 1.0);
	return (1.0 - smoothstep(0.012, 0.042 + fw, dist)) * on;
}

void fragment() {
	float ax = abs(P.x);
	vec3 col = FUNDO;
	vec3 em = vec3(0.0);
	float met = 0.25;
	float rou = 0.32;
	if (prop > 0.5) {
		// pá grafite, ponta elétrica (vira um anel ciano girando) e cubo cromado
		float rp = length(P.xy - prop_c.xy);
		col = vec3(0.05, 0.055, 0.07);
		met = 0.6;
		rou = 0.3;
		float ponta = smoothstep(1.28, 1.4, rp);
		col = mix(col, vec3(0.05, 0.3, 0.5), ponta);
		em = CIANO * 1.7 * ponta;
		float cubo = 1.0 - step(0.36, rp);
		col = mix(col, CROMO, cubo);
		met = mix(met, 1.0, cubo);
		rou = mix(rou, 0.12, cubo);
	} else if (na_fus(P)) {
		float yb = fus_bot(P.z);
		float yt = fus_top(P.z);
		float f = (P.y - yb) / max(yt - yb, 0.3);
		float wt = smoothstep(0.55, 0.85, abs(N.y));
		vec2 dl = mix(nuvem_em(vec2(P.z, P.y)), nuvem_em(vec2(P.z, P.x * 1.3 + 7.0)), wt);
		col = cor_nuvem(dl, mix(0.5, 1.05, smoothstep(0.05, 0.6, f)));
		float side = smoothstep(0.3, 0.45, abs(N.x)) * (1.0 - smoothstep(0.6, 0.8, N.y));
		float top = smoothstep(0.35, 0.6, N.y);
		em += raio_em(raios_lado, vec2((P.z + 11.2) / 29.0, (11.82 - P.y) / 11.82), side, dl.x);
		em += raio_em(raios_topo, vec2((P.x + 2.4) / 4.8, (P.z + 11.2) / 29.0), top, dl.x);
		em += fundo_relampago(dl);
		// filete de energia na linha da barriga, com o pulso correndo para trás
		float e = abs(f - 0.2);
		float fil = (1.0 - smoothstep(0.008, 0.008 + fwidth(e) * 1.5 + 1e-4, e)) * side * step(-9.6, P.z) * step(P.z, 9.6);
		col = mix(col, vec3(0.05, 0.25, 0.45), fil);
		em += CIANO * fil * (0.45 + 0.9 * pow(0.5 + 0.5 * sin(P.z * 0.9 - TIME * 7.0), 6.0));
	} else if (na_cauda(P)) {
		if (ax < 0.8 && P.y > 4.6) {
			// leme: nuvem, a descarga caindo do topo, bordo de ataque cromado e o topo cromado com o filete ciano
			vec2 dl = nuvem_em(vec2(P.z, P.y));
			col = cor_nuvem(dl, 1.0);
			float side = smoothstep(0.2, 0.42, abs(N.x));
			em += raio_em(raios_lado, vec2((P.z + 11.2) / 29.0, (11.82 - P.y) / 11.82), side, dl.x);
			em += fundo_relampago(dl);
			float le = (1.0 - smoothstep(-0.55, -0.32, N.z)) * (1.0 - side * 0.7);
			float cap = step(11.2, P.y);
			float cr = max(le, cap);
			col = mix(col, CROMO, cr);
			met = mix(met, 1.0, cr);
			rou = mix(rou, 0.12, cr);
			float fil = step(11.04, P.y) * (1.0 - step(11.2, P.y));
			col = mix(col, vec3(0.05, 0.25, 0.45), fil);
			em += CIANO * 1.6 * fil;
		} else {
			// estabilizadores: nuvem vista de cima, bordo de ataque cromado e a ponta ciano
			vec2 dl = nuvem_em(vec2(P.z, P.x * 1.3 + 7.0));
			col = cor_nuvem(dl, N.y > 0.0 ? 1.0 : 0.6);
			em += fundo_relampago(dl);
			float le = 1.0 - smoothstep(-0.6, -0.4, N.z);
			col = mix(col, CROMO, le);
			met = mix(met, 1.0, le);
			rou = mix(rou, 0.12, le);
			float ponta = step(7.4, ax);
			col = mix(col, vec3(0.05, 0.25, 0.45), ponta);
			em += CIANO * 1.3 * ponta;
		}
	} else {
		if (na_nacela(P)) {
			// motor: nuvem escura, boca cromada e anel ciano logo atrás
			vec2 dl = nuvem_em(vec2(P.z, P.y + P.x * 0.5));
			col = cor_nuvem(dl, 0.8);
			em += fundo_relampago(dl) * 0.6;
			float boca = 1.0 - step(-2.45, P.z);
			col = mix(col, CROMO, boca);
			met = mix(met, 1.0, boca);
			rou = mix(rou, 0.12, boca);
			float anel = 1.0 - smoothstep(0.05, 0.08, abs(P.z + 2.3));
			col = mix(col, vec3(0.05, 0.25, 0.45), anel);
			em += CIANO * 1.5 * anel;
		} else {
			// asa: nuvem vista de cima, os raios correndo da raiz até as pontas, bordo de ataque cromado e as faíscas
			// nas pontas
			vec2 dl = nuvem_em(vec2(P.z, P.x));
			float cima = smoothstep(0.2, 0.5, N.y);
			col = cor_nuvem(dl, mix(0.55, 1.0, cima));
			em += raio_em(raios_asa, vec2((P.x + 20.0) / 40.0, (4.5 - P.z) / 7.8), cima, dl.x);
			em += fundo_relampago(dl);
			float le = 1.0 - smoothstep(-0.6, -0.4, N.z);
			col = mix(col, CROMO, le);
			met = mix(met, 1.0, le);
			rou = mix(rou, 0.12, le);
			float s = P.x < 0.0 ? -1.0 : 1.0;
			float ponta = smoothstep(18.9, 19.75, ax);
			float crep = max(step(0.35, hash1(floor(TIME * 13.0) + s * 7.0)), icone);
			col = mix(col, vec3(0.05, 0.25, 0.45), ponta);
			em += CIANO * ponta * (0.5 + 1.1 * crep);
			vec2 q = vec2(ax, P.z);
			float ar = arco(q, vec2(19.25, -0.25), vec2(19.25, 2.35), s * 3.1, 0.5) + arco(q, vec2(17.3, 1.3), vec2(19.7, 0.9), s * 5.7 + 11.0, 0.7);
			em += BRANCO_QUENTE * 0.6 * clamp(ar, 0.0, 1.0);
		}
	}
	float vg = vidro(P);
	ALBEDO = mix(col, vec3(0.03, 0.05, 0.08), vg);
	METALLIC = mix(met, 0.9, vg);
	ROUGHNESS = mix(rou, 0.08, vg);
	SPECULAR = 0.6;
	EMISSION = em * (1.0 - vg);
}
