shader_type spatial;
// Holograma (lendário): o helicóptero vira uma projeção holográfica. Casco quase preto azulado com a grade ciano
// acesa em volta da carcaça, as emendas de verdade da chapa acesas como desenho técnico, borda da silhueta
// brilhando, uma faixa de varredura subindo pelo casco, linhas finas de tela e falhas de sinal de vez em quando
// (uma fatia escorrega para o lado, as cores se separam em ciano e magenta e o brilho pisca). Rotores com a grade
// e as pontas acesas.
uniform float icone = 0.0;      // ícone da loja: varredura parada no meio e sem falha

float h1(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

// falha de sinal: a cada 1,9 s sorteia se acontece (55%), quando, onde (fatia em y) e quanto escorrega; dura 0,13 s
// (às vezes com um repique logo depois). x = força (0..1), y = meio da fatia, z = deslocamento
vec3 falha(float t) {
	float per = 1.9;
	float k = floor(t / per);
	float f = t - k * per - h1(k + 0.5) * 1.2;
	float on = step(h1(k), 0.55) * step(0.0, f) * (1.0 - step(0.13, f));
	on = max(on, step(h1(k), 0.25) * step(0.2, f) * (1.0 - step(0.27, f)));
	return vec3(on * (1.0 - icone), 0.7 + h1(k + 7.3) * 2.6, (h1(k + 3.1) - 0.5) * 0.36);
}

#define DESLOCA
vec3 desloca(vec3 v) {
	vec3 g = falha(TIME);
	float fatia = 1.0 - smoothstep(0.16, 0.2, abs(v.y - g.y));
	v.z += g.z * g.x * fatia;
	v.x += g.z * 0.4 * g.x * fatia;
	return v;
}
#include "res://assets/vehicles/skins/heli_base.gdshaderinc"

const vec3 CASCO = vec3(0.004, 0.012, 0.03);
const vec3 CIANO = vec3(0.12, 0.85, 1.0);
const vec3 MAGENTA = vec3(1.0, 0.12, 0.72);

// grade: linhas onde a superfície corta os planos x, y e z a cada "per" metros (só de lado para cada plano, para
// não acender a chapa inteira que fica paralela a ele), sumindo de longe
float grade(vec3 p, vec3 n, float per, float larg) {
	vec3 d = (fract(p / per + 0.5) - 0.5) * per;
	vec3 fw = max(fwidth(p), vec3(1e-4));
	vec3 a = 1.0 - smoothstep(vec3(larg) - fw * 0.75, vec3(larg) + fw * 0.75, abs(d));
	// de longe (linhas mais finas que o pixel) vira o brilho médio delas, sem chuvisco e sem apagar
	a = mix(a, vec3(2.4 * larg / per), smoothstep(vec3(0.03), vec3(0.09), fw));
	a *= 1.0 - smoothstep(vec3(0.55), vec3(0.85), abs(n));
	return max(max(a.x, a.y), a.z);
}

void fragment() {
	vec3 t = texture(base_tex, UV).rgb;
	vec3 g = falha(TIME);
	float fatia = (1.0 - smoothstep(0.16, 0.2, abs(P.y - g.y))) * g.x;
	vec3 n = normalize(N);
	// grade grossa a cada 0,5 m e fina a cada 0,125 m
	float lin = grade(P, n, 0.5, 0.011);
	float fina = grade(P, n, 0.125, 0.004) * 0.35;
	// emendas e rebites da chapa acesos (detalhe fino da textura original)
	float l = sqrt(dot(t, vec3(0.3, 0.59, 0.11)));
	float lb = sqrt(dot(textureLod(base_tex, UV, 5.0).rgb, vec3(0.3, 0.59, 0.11)));
	float emenda = smoothstep(-0.05, -0.14, l - lb) * 0.7;
	// borda da silhueta
	float borda = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.2);
	// faixa de varredura subindo (a cada 2,6 s) e linhas finas de tela
	float yv = mix(fract(TIME / 2.6) * 6.0 - 1.0, 2.1, icone);
	float var = exp(-pow((P.y - yv) / 0.16, 2.0));
	float rastro = smoothstep(-1.2, 0.0, P.y - yv) * (1.0 - step(yv, P.y)) * 0.35;
	float tela = 0.75 + 0.25 * sin(P.y * 125.0 - TIME * 6.0) * (1.0 - smoothstep(0.004, 0.012, fwidth(P.y)));
	// cintilação leve o tempo todo e forte na falha
	float pisca = 0.9 + 0.1 * sin(TIME * 41.0) * sin(TIME * 13.0);
	pisca *= mix(1.0, 0.35 + h1(floor(TIME * 30.0)) * 1.6, g.x);
	float acesa = max(max(lin, fina), emenda);
	// frente da varredura: linha fina bem acesa em cima da faixa
	float frente = exp(-pow((P.y - yv - 0.1) / 0.025, 2.0));
	vec3 em = CIANO * (acesa * (0.9 + var * 2.2 + rastro) + borda * 0.9 + var * 0.6 + frente * 1.4 + rastro * 0.14 + 0.03);
	// separação de cores na fatia que falhou: a grade em magenta deslocada
	if (fatia > 0.0) {
		float lm = grade(P + vec3(0.0, 0.0, 0.06), n, 0.5, 0.013);
		em = mix(em, em * vec3(0.3, 1.0, 1.0) + MAGENTA * lm * 1.4, fatia);
	}
	vec3 col = CASCO;
	float met = 0.6;
	float rou = 0.25;
	if (part > 1.5) {
		// rotor de cauda: pontas acesas
		em += CIANO * smoothstep(0.38, 0.44, r_fan()) * 1.2;
	} else if (part > 0.5) {
		// rotor principal: pontas acesas e um anel a cada metro
		float r = r_rotor();
		em += CIANO * (smoothstep(5.8, 5.95, r) * 1.6 + linha(fract(r + 0.5) - 0.5, 0.02) * 0.6);
	} else {
		float gl = vidro(t);
		// vidro: projeção mais clara, como luz atravessando
		col = mix(col, vec3(0.01, 0.05, 0.08), gl);
		em += CIANO * gl * 0.22;
		rou = mix(rou, 0.08, gl);
		if (no_escape(P)) {
			em += CIANO * 0.25;
		}
	}
	em *= tela * pisca;
	ALBEDO = col;
	METALLIC = met;
	ROUGHNESS = rou;
	SPECULAR = 0.5;
	EMISSION = em;
}
