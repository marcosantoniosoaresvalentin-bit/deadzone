// Avião "Grafite Voador" (raro): branco com grafite nas laterais (bolhas com volume, flechas de velocidade, estrelas e a
// tinta soprada para trás pelo vento), o avião de papel com o rastro em laço no leme, faixa em zigue-zague e flechas
// para as pontas em cima das asas, cada motor de uma cor e respingos de tinta espalhados pelo resto.
shader_type spatial;
#include "res://assets/vehicles/skins/aviao_base.gdshaderinc"

uniform sampler2D lado : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D asa : source_color, filter_linear_mipmap, repeat_disable;

const vec3 BRANCO = vec3(0.9, 0.9, 0.88);
const vec3 PRETO = vec3(0.012, 0.01, 0.015);

vec4 dec(sampler2D tx, vec2 uv) {
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec4(0.0);
	return texture(tx, uv);
}

// respingos de tinta procedurais (células com uma gota de cor em algumas)
vec4 respingo(vec2 q, float tam) {
	vec2 c = floor(q / tam);
	vec2 f = fract(q / tam) - 0.5;
	float h = fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
	float h2 = fract(h * 37.17);
	float r = 0.08 + h2 * 0.22;
	vec2 o = vec2(fract(h * 13.7), fract(h * 7.3)) - 0.5;
	float a = (h > 0.82 && length(f - o * 0.4) < r) ? 1.0 : 0.0;
	vec3 cor = h2 < 0.25 ? vec3(1.0, 0.18, 0.53) : (h2 < 0.5 ? vec3(1.0, 0.83, 0.0) : (h2 < 0.75 ? vec3(0.0, 0.76, 0.94) : vec3(0.55, 0.88, 0.12)));
	return vec4(cor, a);
}

// degradê do mural (roxo no nariz, rosa no meio, laranja na cauda), em cor linear
vec3 degr(float t) {
	vec3 c0 = vec3(0.068, 0.010, 0.392);
	vec3 c1 = vec3(0.305, 0.018, 0.515);
	vec3 c2 = vec3(0.760, 0.019, 0.262);
	vec3 c3 = vec3(1.0, 0.122, 0.034);
	vec3 c4 = vec3(1.0, 0.305, 0.013);
	if (t < 0.35) return mix(c0, c1, t / 0.35);
	if (t < 0.6) return mix(c1, c2, (t - 0.35) / 0.25);
	if (t < 0.85) return mix(c2, c3, (t - 0.6) / 0.25);
	return mix(c3, c4, (t - 0.85) / 0.15);
}

void fragment() {
	vec3 t = textureLod(base_tex, UV, 4.0).rgb;
	float sh = sombra(t);
	float ax = abs(P.x);
	vec3 col = BRANCO;
	float met = 0.1;
	float rou = 0.45;
	vec4 g = vec4(0.0);
	if (prop > 0.5) {
		float rp = length(P.xy - prop_c.xy);
		col = PRETO + 0.06;
		col = mix(col, vec3(1.0, 0.83, 0.0), step(1.36, rp));
		col = mix(col, vec3(1.0, 0.18, 0.53), 1.0 - step(0.36, rp));
		met = 0.3;
		rou = 0.4;
	} else if (na_fus(P)) {
		float yb = fus_bot(P.z);
		float yt = fus_top(P.z);
		float f = (P.y - yb) / max(yt - yb, 0.3);
		// barriga grafite escuro com filete amarelo
		col = mix(BRANCO, vec3(0.13, 0.13, 0.15), 1.0 - smoothstep(0.16, 0.175, f));
		col = mix(col, vec3(1.0, 0.83, 0.0), step(0.175, f) * (1.0 - step(0.2, f)));
		vec4 rs = respingo(vec2(P.z, P.x * 1.6 + P.y), 0.32);
		col = mix(col, rs.rgb, rs.a * smoothstep(0.55, 0.8, N.y));
		// faixa de spray no dorso, com contorno escuro e névoa nas bordas (é o que se vê de cima)
		float wl = (0.5 + 0.12 * sin(P.z * 1.9) + 0.06 * sin(P.z * 4.7 + 1.3)) * smoothstep(-9.4, -7.9, P.z) * (1.0 - smoothstep(13.6, 15.2, P.z));
		float e = ax - wl;
		float fw = fwidth(e) + 0.004;
		float dentro = 1.0 - smoothstep(-fw, fw, e);
		float contorno = (1.0 - smoothstep(-fw, fw, e - 0.055)) - dentro;
		float nh = fract(sin(dot(floor(vec2(P.x, P.z) * 30.0), vec2(12.9898, 78.233))) * 43758.5453);
		float nevoa = step(0.055, e) * (1.0 - smoothstep(0.0, 0.32, e - 0.055)) * step(0.84, nh);
		float topo = smoothstep(0.35, 0.6, N.y);
		vec3 cg = degr(clamp((P.z + 9.0) / 24.0, 0.0, 1.0)) * (1.0 + 0.25 * (1.0 - smoothstep(0.0, wl + 0.01, ax)));
		col = mix(col, vec3(0.03, 0.01, 0.06), contorno * topo);
		col = mix(col, cg, max(dentro, nevoa * 0.9) * topo);
		float side = smoothstep(0.3, 0.45, abs(N.x)) * (1.0 - smoothstep(0.6, 0.8, N.y));
		g = dec(lado, vec2((P.z + 11.2) / 29.0, (11.82 - P.y) / 11.82)) * side;
		col *= 1.0 - 0.12 * emenda(P.z, 1.6, 0.012) * step(0.2, f);
	} else if (na_cauda(P)) {
		if (ax < 0.8 && P.y > 4.6) {
			col = BRANCO;
			col = mix(col, PRETO, step(11.0, P.y));
			col = mix(col, vec3(1.0, 0.18, 0.53), step(10.75, P.y) * (1.0 - step(11.0, P.y)));
			g = dec(lado, vec2((P.z + 11.2) / 29.0, (11.82 - P.y) / 11.82)) * smoothstep(0.2, 0.42, abs(N.x));
		} else {
			// estabilizadores: brancos com listras pretas e a ponta ciano
			col = BRANCO;
			float st = fract((ax + P.z * 0.6) / 1.3);
			col = mix(col, PRETO, step(st, 0.18) * step(1.4, ax) * step(0.0, N.y));
			col = mix(col, vec3(0.0, 0.76, 0.94), step(6.4, ax));
		}
	} else {
		if (na_nacela(P)) {
			// cada motor de uma cor, com dois anéis pretos e a boca preta
			float id = (P.x < -7.65 ? 0.0 : (P.x < 0.0 ? 1.0 : (P.x < 7.65 ? 2.0 : 3.0)));
			col = id < 0.5 ? vec3(1.0, 0.18, 0.53) : (id < 1.5 ? vec3(1.0, 0.83, 0.0) : (id < 2.5 ? vec3(0.0, 0.76, 0.94) : vec3(0.55, 0.88, 0.12)));
			float anel = step(abs(P.z + 0.6), 0.12) + step(abs(P.z - 0.4), 0.06);
			col = mix(col, PRETO, clamp(anel, 0.0, 1.0));
			col = mix(col, PRETO, 1.0 - step(-2.45, P.z));
			met = 0.25;
			rou = 0.35;
		} else {
			col = N.y > -0.2 ? BRANCO : vec3(0.78, 0.79, 0.8);
			g = dec(asa, vec2((P.x + 20.0) / 40.0, (4.5 - P.z) / 7.8)) * smoothstep(0.2, 0.5, N.y);
			vec4 rs = respingo(vec2(P.x, P.z), 0.45);
			col = mix(col, rs.rgb, rs.a * (1.0 - step(0.0, N.y)) * 0.85);
			col = mix(col, PRETO, step(19.2, ax));
		}
	}
	col = mix(col, g.rgb, g.a);
	met = mix(met, 0.05, g.a);
	rou = mix(rou, 0.38, g.a);
	float vg = vidro(P);
	ALBEDO = mix(col * sh, vec3(0.03, 0.05, 0.08), vg);
	METALLIC = mix(met, 0.9, vg);
	ROUGHNESS = mix(rou, 0.08, vg);
	SPECULAR = 0.6;
}
