shader_type spatial;
// Chamas Azuis (raro): preto brilhante com chamas de hot-rod em azul e ciano (branco-azulado na frente, azul fundo
// nas pontas) e friso claro em volta, saindo da carenagem do farol e correndo pelo tanque e laterais; aros azuis
#include "res://assets/vehicles/skins/moto_base.gdshaderinc"

const vec3 PRETO = vec3(0.008, 0.010, 0.016);
const vec3 BRANCO_AZ = vec3(0.78, 0.94, 1.0);
const vec3 CEU = vec3(0.36, 0.82, 1.0);
const vec3 CIANO = vec3(0.04, 0.66, 1.0);
const vec3 AZUL = vec3(0.015, 0.20, 1.0);
const vec3 FUNDO = vec3(0.012, 0.035, 0.42);
const vec3 FRISO = vec3(0.5, 0.86, 1.0);

// línguas de fogo: (altura v0 na base, comprimento L, meia largura w0) e (quanto sobe até a ponta, curva em S,
// meias-ondas). 0..5 tanque e laterais, 6..9 carenagem do farol, 10..12 para-lama dianteiro
const vec3 TA[13] = vec3[](
	vec3(1.120, 0.500, 0.056),
	vec3(1.000, 0.700, 0.064),
	vec3(0.890, 0.980, 0.068),
	vec3(0.780, 0.600, 0.062),
	vec3(0.690, 1.600, 0.066),
	vec3(0.610, 0.560, 0.056),
	vec3(1.150, 0.270, 0.048),
	vec3(1.030, 0.310, 0.052),
	vec3(0.920, 0.260, 0.048),
	vec3(0.830, 0.210, 0.042),
	vec3(0.800, 0.340, 0.040),
	vec3(0.730, 0.440, 0.045),
	vec3(0.660, 0.280, 0.040));
const vec3 TB[13] = vec3[](
	vec3(-0.020, 0.030, 2.0),
	vec3(0.030, -0.045, 2.0),
	vec3(-0.070, 0.050, 2.5),
	vec3(0.050, -0.045, 2.0),
	vec3(0.150, 0.050, 3.0),
	vec3(-0.020, -0.030, 2.0),
	vec3(0.060, 0.015, 2.0),
	vec3(0.070, -0.020, 2.0),
	vec3(0.060, 0.015, 2.0),
	vec3(0.050, -0.015, 2.0),
	vec3(-0.010, 0.015, 2.0),
	vec3(0.010, -0.020, 2.0),
	vec3(-0.010, 0.015, 2.0));

// distância (m) até a borda da língua i (negativa dentro) e a posição de 0 no meio a 1 na borda
vec2 lingua(vec2 q, int i) {
	vec3 a = TA[i];
	vec3 b = TB[i];
	float L = a.y;
	float u = clamp(q.x, 0.0, L);
	float t = u / L;
	float wv = b.z * 3.14159;
	float c = a.x + b.x * (3.0 * t * t - 2.0 * t * t * t) + b.y * sin(wv * t) * (1.0 - t);
	float dc = (b.x * 6.0 * t * (1.0 - t) + b.y * (wv * cos(wv * t) * (1.0 - t) - sin(wv * t))) / L;
	float w = a.z * pow(max(1.0 - t, 0.0), 1.15);
	float d = (abs(q.y - c) - w) / sqrt(1.0 + dc * dc);
	if (q.x > L) d = length(vec2(q.x - L, q.y - c));
	return vec2(d, clamp(abs(q.y - c) / max(w, 1e-3), 0.0, 1.0));
}

// as chamas de um conjunto: base cheia até u = base e as línguas i0..i1-1 saindo dela
vec2 chamas(vec2 q, int i0, int i1, float base) {
	vec2 m = vec2(q.x - base, 0.3);
	for (int i = i0; i < i1; i++) {
		vec2 l = lingua(q, i);
		if (l.x < m.x) m = l;
	}
	return m;
}

void fragment() {
	vec3 a = texture(base_tex, UV).rgb;
	vec3 o = texture(orm_tex, UV).rgb;
	float mp = m_carenagem(a, o, P);
	float ma = m_aro(o, length(P.yz));
	// três conjuntos de chamas (u para trás a partir de onde cada um nasce, v altura; no tanque o tampo desenrolado em cima):
	// tanque e laterais saindo da frente do tanque, carenagem do farol saindo da ponta dela e para-lama dianteiro
	vec2 q;
	vec2 ch;
	if (part < 0.5) {
		q = vec2(0.52 - P.z, P.y + max(0.0, 0.12 - abs(P.x)));
		ch = chamas(q, 0, 6, 0.025);
	} else if (P.y > 0.78) {
		q = vec2(0.68 - P.z, P.y);
		ch = chamas(q, 6, 10, 0.02);
	} else {
		q = vec2(0.97 - P.z, P.y + 0.06 + max(0.0, 0.075 - abs(P.x)) * 0.6);
		ch = chamas(q, 10, 13, 0.03);
	}
	float d = ch.x;
	float fw = max(fwidth(d), 1e-4);
	float dentro = 1.0 - smoothstep(-fw, fw, d);
	float friso = linha(d - 0.0075, 0.0026) * (1.0 - dentro);
	vec3 fogo = mix(CEU, CIANO, smoothstep(0.0, 0.2, q.x));
	fogo = mix(fogo, AZUL, smoothstep(0.18, 0.5, q.x));
	fogo = mix(fogo, FUNDO, smoothstep(0.6, 1.2, q.x));
	fogo = mix(fogo, BRANCO_AZ, (1.0 - ch.y) * (1.0 - ch.y) * 0.4);   // miolo mais claro em cada língua
	fogo *= mix(1.0, 0.6, smoothstep(0.6, 1.0, ch.y));                  // borda de dentro mais escura (volume)
	vec3 pint = mix(PRETO, fogo, dentro);
	pint = mix(pint, FRISO, friso);
	vec3 col = mix(a, pint, mp);
	col = mix(col, AZUL * 0.85, ma);
	ALBEDO = col;
	ROUGHNESS = mix(mix(o.g, 0.2, mp), 0.3, ma);
	METALLIC = mix(mix(o.b, 0.05, mp), 0.8, ma);
	NORMAL_MAP = texture(nmap, UV).rgb;
}
