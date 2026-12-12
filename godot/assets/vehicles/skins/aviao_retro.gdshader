// Avião "Retrô" (comum, só cores): creme com as três faixas dos anos 70 (mostarda, laranja e chocolate) que nascem no
// nariz embaixo da cabine, correm pela fuselagem e sobem numa curva até o topo do leme; barriga caramelo com filete
// chocolate, radome chocolate, pontas das asas e dos estabilizadores nas três cores, motores creme com a boca
// chocolate e anel laranja, hélices chocolate com a ponta mostarda.
shader_type spatial;
#include "res://assets/vehicles/skins/aviao_base.gdshaderinc"

const vec3 CREME = vec3(0.86, 0.78, 0.6);
const vec3 MOSTARDA = vec3(0.79, 0.40, 0.012);
const vec3 LARANJA = vec3(0.80, 0.145, 0.009);
const vec3 CHOCOLATE = vec3(0.107, 0.034, 0.012);
const vec3 CARAMELO = vec3(0.55, 0.40, 0.23);

// linha central das faixas na lateral (y em cada z) e a inclinação dela
vec2 faixa_c(float z) {
	float s = clamp((-6.0 - z) / 4.8, 0.0, 1.0);
	float y = 3.0 - 1.05 * s * s;
	float dy = 2.1 * s / 4.8;
	if (z > 5.0) {
		y = 3.0 + 0.08 * (z - 5.0) * (z - 5.0);
		dy = 0.16 * (z - 5.0);
	}
	return vec2(y, dy);
}

// cor das faixas (a = quanto pinta): d = distância à linha central (metros, + para cima)
vec4 faixas(float d) {
	float fw = max(fwidth(d), 1e-4);
	float m = smoothstep(0.26 - fw, 0.26 + fw, d) * (1.0 - smoothstep(0.56 - fw, 0.56 + fw, d));
	float l = smoothstep(-0.08 - fw, -0.08 + fw, d) * (1.0 - smoothstep(0.22 - fw, 0.22 + fw, d));
	float c = smoothstep(-0.42 - fw, -0.42 + fw, d) * (1.0 - smoothstep(-0.12 - fw, -0.12 + fw, d));
	vec3 col = MOSTARDA * m + LARANJA * l + CHOCOLATE * c;
	return vec4(col, clamp(m + l + c, 0.0, 1.0));
}

// pontas em três faixas: mostarda, laranja e chocolate (u = distância do centro do avião)
vec3 ponta3(vec3 col, float u, float u0, float w) {
	col = mix(col, MOSTARDA, step(u0, u));
	col = mix(col, LARANJA, step(u0 + w, u));
	return mix(col, CHOCOLATE, step(u0 + 2.0 * w, u));
}

void fragment() {
	vec3 t = textureLod(base_tex, UV, 4.0).rgb;
	float sh = sombra(t);
	float ax = abs(P.x);
	vec3 col = CREME;
	float met = 0.12;
	float rou = 0.4;
	if (prop > 0.5) {
		float rp = length(P.xy - prop_c.xy);
		col = CHOCOLATE;
		col = mix(col, MOSTARDA, step(1.3, rp));
		col = mix(col, LARANJA, 1.0 - step(0.36, rp));
		met = 0.35;
		rou = 0.35;
	} else if (na_fus(P)) {
		float yb = fus_bot(P.z);
		float yt = fus_top(P.z);
		float f = (P.y - yb) / max(yt - yb, 0.3);
		// barriga caramelo com filete chocolate
		col = mix(CREME, CARAMELO, 1.0 - smoothstep(0.205, 0.215, f));
		col = mix(col, CHOCOLATE, step(0.215, f) * (1.0 - step(0.245, f)));
		// as três faixas (some no teto, onde a superfície fica de frente para cima)
		vec2 fc = faixa_c(P.z);
		vec4 fx = faixas((P.y - fc.x) / sqrt(1.0 + fc.y * fc.y));
		col = mix(col, fx.rgb, fx.a * (1.0 - smoothstep(0.75, 0.92, N.y)) * step(-10.9, P.z));
		// radome chocolate
		col = mix(col, CHOCOLATE, 1.0 - step(-10.35, P.z));
		col *= 1.0 - 0.14 * emenda(P.z, 1.6, 0.012) * step(0.25, f);
	} else if (na_cauda(P)) {
		if (ax < 0.8 && P.y > 4.6) {
			// leme: as faixas chegam em curva até o topo, que é chocolate
			vec2 fc = faixa_c(P.z);
			vec4 fx = faixas((P.y - fc.x) / sqrt(1.0 + fc.y * fc.y));
			col = mix(CREME, fx.rgb, fx.a);
			col = mix(col, CHOCOLATE, step(11.15, P.y));
		} else {
			col = N.y > 0.0 ? CREME : vec3(0.62, 0.6, 0.55);
			col = ponta3(col, ax, 6.0, 0.42);
		}
	} else {
		if (na_nacela(P)) {
			col = CREME;
			col = mix(col, LARANJA, 1.0 - step(-2.05, P.z));
			col = mix(col, CHOCOLATE, 1.0 - step(-2.4, P.z));
			col = mix(col, MOSTARDA, step(abs(P.z + 0.6), 0.1));
			met = 0.3;
			rou = 0.35;
		} else {
			col = N.y > -0.2 ? CREME : vec3(0.62, 0.6, 0.55);
			col = ponta3(col, ax, 17.1, 0.62);
			col *= 1.0 - 0.12 * emenda(P.x, 2.2, 0.012) * step(0.3, N.y);
		}
	}
	float vg = vidro(P);
	ALBEDO = mix(col * sh, vec3(0.03, 0.05, 0.08), vg);
	METALLIC = mix(met, 0.9, vg);
	ROUGHNESS = mix(rou, 0.08, vg);
	SPECULAR = 0.6;
}
