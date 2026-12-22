// Areia dourada que brilha na ampulheta: o monte de cima encolhe em volta do gargalo, o de baixo cresce a partir
// do fundo e um fio de areia cai no meio com grãos descendo; o ciclo leva 6 s e no fim tudo volta depressa ao
// começo. Grãos cintilam. UV2.x: 1 monte de cima, 2 monte de baixo, 3 fio caindo.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform float ciclo = 6.0;
uniform vec3 bico = vec3(0.0, -0.0282, 0.0);
uniform float y_fundo = -0.0464;
uniform vec3 ouro : source_color = vec3(1.0, 0.56, 0.1);

varying vec3 lp;

float h31(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

// quanto da areia já caiu (0..1): cai em 88% do ciclo e volta depressa no resto
float caiu(float t) {
	float p = fract(t / ciclo);
	return p < 0.88 ? p / 0.88 : 1.0 - smoothstep(0.88, 1.0, p);
}

void vertex() {
	float g = UV2.x;
	float f = caiu(TIME);
	vec3 p = VERTEX;
	if (g < 1.5) {
		// monte de cima: encolhe por igual em volta do gargalo (volume ~ escala^3)
		p = bico + (p - bico) * pow(max(1.0 - f, 0.0), 0.3333);
	} else if (g < 2.5) {
		// monte de baixo: cresce na altura a partir do fundo
		float k = mix(0.06, 1.0, f);
		p.y = y_fundo + (p.y - y_fundo) * k;
		NORMAL = normalize(vec3(NORMAL.x, NORMAL.y / k, NORMAL.z));
	} else {
		// fio: só existe enquanto a areia cai
		float on = step(0.01, f) * (1.0 - step(0.875, fract(TIME / ciclo)));
		p.xz *= on;
	}
	VERTEX = p;
	lp = p;
}

void fragment() {
	float t = TIME;
	float g = UV2.x;
	vec3 cel = floor(lp * 2600.0);
	float h = h31(cel);
	float cint = step(0.9, h) * pow(0.5 + 0.5 * sin(t * (4.0 + h * 6.0) + h * 60.0), 4.0);
	// brilho que respira devagar e grãos claros
	float e = 0.8 + 0.12 * sin(t * 2.2) + 0.35 * step(0.6, h);
	if (g > 2.5) {
		// grãos descendo pelo fio
		e = 1.1 + 0.9 * step(0.55, fract(lp.y * 700.0 + t * 7.0));
	}
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = ouro * 0.4;
	METALLIC = 0.3;
	ROUGHNESS = 0.4;
	EMISSION = ouro * e + vec3(1.0, 0.8, 0.4) * fr * 0.45 + vec3(1.0, 0.95, 0.8) * cint * 2.5;
}
