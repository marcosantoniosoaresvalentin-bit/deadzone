// Cristal de neon: facetas lisas em degradê ciano→violeta→magenta que cintilam conforme o ângulo; por dentro, um
// núcleo de luz que pulsa e corre para cima (visto através das facetas, com refração de mentira: cada faceta desvia o
// núcleo de um jeito); uma faixa de luz inclinada sobe pelas facetas a cada 4 s e algumas facetas faíscam.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec3 cor_topo : source_color = vec3(0.0, 0.92, 1.0);
uniform vec3 cor_meio : source_color = vec3(0.4, 0.22, 1.0);
uniform vec3 cor_base : source_color = vec3(1.0, 0.04, 0.7);
uniform float y_topo = -0.011;
uniform float y_base = -0.0605;
uniform float raio_nucleo = 0.0042;

varying vec3 lp;
varying vec3 ln;
varying vec3 lv;

float h31(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	// direção da câmera no espaço do modelo (ortográfica ou perspectiva)
	vec3 pv = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 vv = PROJECTION_MATRIX[3][3] > 0.5 ? vec3(0.0, 0.0, 1.0) : normalize(-pv);
	lv = normalize(transpose(mat3(MODELVIEW_MATRIX)) * vv);
}

void fragment() {
	float t = TIME;
	float H = y_topo - y_base;
	float k = clamp((lp.y - y_base) / H, 0.0, 1.0);
	vec3 n = normalize(ln);
	float hf = h31(floor(n * 37.0 + 0.5));
	vec3 cor = k > 0.5 ? mix(cor_meio, cor_topo, smoothstep(0.5, 0.9, k)) : mix(cor_base, cor_meio, smoothstep(0.1, 0.5, k));
	// núcleo: o raio de visão entra pela faceta (desviado para dentro) e passa perto do eixo da gema
	vec3 d = normalize(-normalize(lv) - n * 0.6);
	vec2 q = lp.xz;
	vec2 dd = d.xz;
	float s = max(0.0, -dot(q, dd) / max(dot(dd, dd), 0.0001));
	float dist = length(q + dd * s);
	float yc = lp.y + d.y * s;
	float kc = clamp((yc - y_base) / H, 0.0, 1.0);
	float rc = raio_nucleo * pow(sin(3.14159 * kc), 0.7) + 0.0004;
	float pulso = 0.6 + 0.4 * sin(t * 2.6);
	float corre = 0.65 + 0.35 * sin(yc * 480.0 - t * 5.5);
	float nuc = exp(-(dist * dist) / (rc * rc)) * pulso * corre;
	// faixa de luz que sobe inclinada (uma passada a cada 4 s)
	float yb = mix(y_base - 0.01, y_topo + 0.01, fract(t * 0.25));
	float faixa = exp(-pow((lp.y + lp.x * 0.45 - yb) / 0.0034, 2.0));
	// faíscas: algumas facetas piscam forte de vez em quando
	float fa = pow(max(0.0, sin(t * (1.1 + hf * 1.7) + hf * 40.0)), 30.0) * step(0.45, hf);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	// cintilação: cada faceta acende conforme a direção dela na vista (muda quando o pingente gira) e devagar no tempo
	float cint = pow(0.5 + 0.5 * sin(dot(normalize(NORMAL), vec3(9.0, 6.0, 4.0)) + hf * 6.2831 + t * 0.3), 3.0);
	ALBEDO = cor * 0.06;
	METALLIC = 0.2;
	ROUGHNESS = 0.08;
	SPECULAR = 1.0;
	vec3 e = cor * (0.14 + 0.62 * cint + 0.1 * hf);
	e += mix(cor, vec3(1.0), 0.22) * nuc * 1.25;
	e += mix(cor, vec3(1.0), 0.4) * faixa * 1.2;
	e += vec3(1.0) * fa * 1.4;
	e += mix(cor_topo, cor_base, k) * fr * 1.0;
	EMISSION = e;
}
