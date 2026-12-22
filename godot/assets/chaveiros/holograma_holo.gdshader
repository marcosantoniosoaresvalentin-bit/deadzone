// Holograma "DZ": letras e moldura em ciano somados (luz), com linhas de varredura descendo, uma faixa clara que
// passa, tremulação com quedas rápidas ao acaso e o conjunto flutuando para cima e para baixo e virando um pouco;
// os arcos da moldura giram e uma névoa de luz fica atrás das letras. Alfa pré-multiplicado: a luz soma como
// aditivo e ALPHA é só a cobertura (assim o brilho também aparece em fotos com fundo transparente).
// UV2.x: 1 letras, 2 contorno das letras, 3 arcos (giram), 4 círculo fino, 5 névoa (UV = posição no disco).
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 ciano : source_color = vec3(0.25, 0.9, 1.0);
uniform vec3 centro = vec3(0.0, -0.0335, 0.0);
uniform float raio = 0.0165;

varying vec3 lp;

float h11(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void vertex() {
	float g = UV2.x;
	float t = TIME;
	vec3 p = VERTEX - centro;
	if (g > 2.5 && g < 3.5) {
		float a = t * 0.8;
		float c = cos(a);
		float s = sin(a);
		p.xy = vec2(p.x * c - p.y * s, p.x * s + p.y * c);
	}
	lp = p;
	// vira um pouco para os lados e flutua
	float yaw = 0.2 * sin(t * 0.9);
	float cy = cos(yaw);
	float sy = sin(yaw);
	p.xz = vec2(p.x * cy + p.z * sy, -p.x * sy + p.z * cy);
	p.y += 0.0009 * sin(t * 1.7);
	VERTEX = centro + p;
}

void fragment() {
	float g = UV2.x;
	float t = TIME;
	// tremulação: leve sempre e quedas rápidas ao acaso
	float queda = step(0.88, h11(floor(t * 14.0))) * 0.65;
	float trem = (0.88 + 0.12 * sin(t * 47.0)) * (1.0 - queda);
	// linhas de varredura descendo e uma faixa clara passando de cima para baixo
	float lin = 0.55 + 0.45 * sin(lp.y * 4200.0 + t * 22.0);
	float u = 0.5 - lp.y / (2.0 * raio);
	float faixa = exp(-pow((u - (fract(t * 0.45) * 1.6 - 0.3)) / 0.07, 2.0));
	float fr = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	// a = quanta luz soma, cob = quanto cobre o fundo
	float a;
	float cob;
	if (g < 1.5) {
		a = 0.32 * lin + 0.26 + 0.35 * fr;
		cob = 0.2 + 0.3 * lin;
	} else if (g < 2.5) {
		a = 1.0;
		cob = 0.75;
	} else if (g < 3.5) {
		a = 0.6 + 0.3 * lin;
		cob = 0.55;
	} else if (g < 4.5) {
		a = 0.55;
		cob = 0.45;
	} else {
		float rr = length(UV);
		float f = pow(max(1.0 - rr, 0.0), 1.4);
		a = 0.3 * f * (0.65 + 0.35 * lin);
		cob = 0.12 * f;
	}
	a = (a + faixa * 0.55) * trem;
	ALBEDO = ciano * (1.0 + faixa * 0.7) * clamp(a, 0.0, 1.0);
	ALPHA = clamp((cob + faixa * 0.25) * trem, 0.0, 1.0);
}
