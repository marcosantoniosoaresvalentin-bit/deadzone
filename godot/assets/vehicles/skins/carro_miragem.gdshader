shader_type spatial;
// Miragem (lendária): pintura furta-cor que escorre pela lataria com o tempo e muda com o ângulo de quem olha (dourado,
// magenta, violeta, azul e turquesa), ondas de calor subindo pela lataria, brilhos que piscam na tinta, gaiola cromada preta com a
// borda furta-cor e rodas cromadas. Os painéis claros da lataria original vão meio ciclo na frente (dois tons).
#include "res://assets/vehicles/skins/carro_base.gdshaderinc"
uniform float icone = 0.0;    // 1 = foto do ícone (tempo parado num quadro bonito)
const vec3 DOURADO = vec3(1.0, 0.62, 0.06);
const vec3 MAGENTA = vec3(0.95, 0.06, 0.48);
const vec3 VIOLETA = vec3(0.46, 0.04, 0.86);
const vec3 AZUL = vec3(0.05, 0.22, 1.0);
const vec3 TURQUESA = vec3(0.0, 0.72, 0.70);

// tinta furta-cor: vai e volta pelo degradê dourado - magenta - violeta - azul - turquesa (sem passar por tons
// barrentos entre cores opostas)
vec3 furta(float t) {
	float k = abs(fract(t * 0.5) * 2.0 - 1.0) * 4.0;
	float f = smoothstep(0.0, 1.0, fract(k));
	if (k < 1.0) return mix(DOURADO, MAGENTA, f);
	if (k < 2.0) return mix(MAGENTA, VIOLETA, f);
	if (k < 3.0) return mix(VIOLETA, AZUL, f);
	return mix(AZUL, TURQUESA, f);
}

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void fragment() {
	vec3 a = texture(base_tex, UV).rgb; vec3 o = texture(orm_tex, UV).rgb;
	float rel = relevo_c(UV);
	float tm = mix(TIME, 1.3, icone);
	float fr = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// ondas de calor: faixas onduladas subindo pela lataria
	float calor = sin(P.y * 10.0 - tm * 2.6 + 2.0 * sin(P.z * 2.3 - tm * 0.7));
	// cor de frente e cor de quina (tinta de efeito: o painel de frente para quem olha tem uma cor e vira outra
	// quando fica de lado); as duas andam juntas pelo ciclo com o tempo
	float t = (1.95 - P.z) * 0.16 + tm * 0.08 + calor * 0.04;
	float qn = smoothstep(0.08, 0.85, fr);
	vec3 col = a;
	float rough = o.g, metal = o.b;
	vec3 emis = vec3(0.0);
	if (part < 0.5) {
		float fa = z_farol(P), it = z_interior(P), su = z_suspensao(P);
		float fora = (1.0 - fa) * (1.0 - it);
		float lat = z_lataria(P, N) * fora;
		float cl = m_clara(UV, P);
		float gai = z_gaiola(P) * fora * (1.0 - lat);
		float mola = su * smoothstep(0.35, 0.5, lum(a)) * fora * (1.0 - lat);
		float braco = su * fora * (1.0 - lat) * (1.0 - mola);
		// painéis claros da lataria original com o ciclo adiantado (a pintura continua em dois tons)
		float tp = t + cl * 0.45;
		vec3 cor = mix(furta(tp) * 0.7, furta(tp + 0.2) * 1.05, qn * 0.7);
		vec3 pint = cor;
		// brilho da onda de calor passando (mais claro na crista)
		float crista = smoothstep(0.75, 1.0, calor);
		pint *= 0.85 + 0.3 * crista;
		col = mix(col, pint * rel, lat);
		emis += (cor * 0.16 + furta(tp + 0.15) * crista * 0.22) * lat;
		// brilhos na tinta: pontinhos que acendem e apagam (somem quando ficam menores que um pixel)
		vec3 cel = floor(P * 70.0);
		float h = hash3(cel);
		vec3 fp = fract(P * 70.0) - 0.5;
		float pisca = pow(max(0.0, sin(tm * 3.1 + h * 60.0)), 10.0);
		float px = length(fwidth(P)) * 70.0;
		float brilho = step(0.975, h) * (1.0 - smoothstep(0.18, 0.32, length(fp))) * pisca * (1.0 - smoothstep(0.6, 1.2, px));
		emis += vec3(1.0, 0.92, 0.75) * brilho * 2.2 * lat;
		// gaiola e suspensão: cromado preto com a borda furta-cor
		float cro = max(gai, braco);
		vec3 crom = mix(vec3(0.02, 0.02, 0.026), furta(t) * 0.6, pow(fr, 3.0));
		col = mix(col, crom * (0.7 + 0.6 * rel), cro);
		col = mix(col, DOURADO * rel, mola);
		rough = mix(rough, 0.16, lat);
		rough = mix(rough, 0.18, cro);
		metal = mix(metal, 0.7, lat);
		metal = mix(metal, 0.85, max(cro, mola));
	} else {
		float ar = m_aro(P) * smoothstep(0.15, 0.3, o.b);
		vec3 crom = mix(vec3(0.16, 0.16, 0.19), furta(t + 0.2), 0.2 + 0.5 * fr);
		col = mix(col, crom * rel, ar);
		rough = mix(rough, 0.15, ar);
		metal = mix(metal, 0.9, ar);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emis;
	NORMAL_MAP = texture(nmap, UV).rgb;
}
