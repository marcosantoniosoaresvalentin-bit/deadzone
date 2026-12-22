// Caveira de gelo: gelo azul que parece translúcido (claro onde é fino, azul fundo onde o olho atravessa mais gelo),
// uma luz fria lá dentro que pulsa devagar e acende o fundo dos olhos, contorno brilhante (fresnel), geada nas partes
// de cima com faíscas piscando, rachaduras claras por dentro e uma gota que se forma na ponta do pingente de gelo maior
// e cai. UV2.x: 1 = caveira, 2 = pingentes, 3 = gota, 4 = tampa de prata.
// COLOR (dados) na caveira: r = fundo do olho, g = sulco (nariz e boca), b = faixa dos dentes.
shader_type spatial;
render_mode cull_back;

uniform vec3 nucleo = vec3(0.0, -0.026, 0.0005);   // centro da luz de dentro (m)
uniform float raio = 0.0135;                       // raio do "bloco" de gelo para a espessura (m)
uniform float gota = 0.0011;                       // raio da gota (m)
uniform vec3 orig = vec3(0.0, -0.0242, 0.0);       // origem do espaço da caveira (m)
uniform float escala = 0.0105;                     // 1 unidade da caveira (as medidas abaixo) em m
uniform vec3 fundo_c : source_color = vec3(0.03, 0.16, 0.48);
uniform vec3 meio_c : source_color = vec3(0.16, 0.55, 0.95);
uniform vec3 fino_c : source_color = vec3(0.62, 0.9, 1.0);
uniform vec3 luz_c : source_color = vec3(0.25, 0.8, 1.0);

varying vec3 lp;
varying vec3 ln;
varying vec3 nuc_v;
varying float esc;

float h31(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float vn3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(h31(i), h31(i + vec3(1.0, 0.0, 0.0)), f.x);
	float b = mix(h31(i + vec3(0.0, 1.0, 0.0)), h31(i + vec3(1.0, 1.0, 0.0)), f.x);
	float c = mix(h31(i + vec3(0.0, 0.0, 1.0)), h31(i + vec3(1.0, 0.0, 1.0)), f.x);
	float d = mix(h31(i + vec3(0.0, 1.0, 1.0)), h31(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

void vertex() {
	if (UV2.x > 2.5 && UV2.x < 3.5) {
		// gota: cresce presa na ponta, estica, cai e some
		vec3 c0 = VERTEX - NORMAL * gota;
		vec3 ancora = c0 + vec3(0.0, gota, 0.0);
		float vida = fract(TIME * 0.21);
		float s = mix(0.15, 1.0, smoothstep(0.0, 0.72, vida));
		float cai = smoothstep(0.74, 1.0, vida);
		s *= 1.0 - smoothstep(0.9, 1.0, vida);
		vec3 c = ancora - vec3(0.0, gota * s * 1.2 + cai * cai * 0.004, 0.0);
		VERTEX = c + vec3(NORMAL.x, NORMAL.y * (1.2 + 0.2 * cai), NORMAL.z) * gota * s;
	}
	lp = VERTEX;
	ln = NORMAL;
	nuc_v = (MODELVIEW_MATRIX * vec4(nucleo, 1.0)).xyz;
	esc = length(MODEL_MATRIX[0].xyz);
}

vec3 estudio(vec3 N, vec3 V, vec3 base) {
	vec3 R = reflect(-V, N);
	float ceu = smoothstep(-0.1, 0.7, R.y);
	float horiz = exp(-pow((R.y + 0.12) / 0.12, 2.0));
	vec3 c = base * (0.3 + 1.25 * ceu) * (1.0 - 0.65 * horiz);
	float spot = pow(max(dot(R, normalize(vec3(-0.5, 0.55, 0.65))), 0.0), 18.0);
	return c + vec3(0.95, 0.97, 1.0) * spot * 1.3;
}

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = pow(1.0 - ndv, 3.0);
	vec3 R = reflect(-VIEW, NORMAL);
	float spot = pow(max(dot(R, normalize(vec3(-0.5, 0.55, 0.65))), 0.0), 60.0);
	float pulso = 0.65 + 0.35 * sin(TIME * 1.3);
	// faíscas de geada: um ponto por célula, cada um pisca no seu ritmo
	vec3 cel = floor(lp * 1100.0);
	float hs = h31(cel);
	vec3 pt = (cel + 0.3 + 0.4 * vec3(h31(cel + 1.7), h31(cel + 3.1), h31(cel + 5.3))) / 1100.0;
	float dd = length(lp - pt) * 1100.0;
	float tw = pow(0.5 + 0.5 * sin(TIME * (1.5 + hs * 3.0) + hs * 60.0), 16.0);
	float faisca = step(0.86, hs) * (1.0 - smoothstep(0.06, 0.18, dd)) * tw;
	float geada = smoothstep(0.3, 0.85, ln.y) * smoothstep(0.35, 0.65, vn3(lp * 900.0));
	if (UV2.x > 3.5) {
		vec3 base = vec3(0.8, 0.86, 0.94);
		ALBEDO = base;
		METALLIC = 1.0;
		ROUGHNESS = 0.22;
		SPECULAR = 0.6;
		EMISSION = estudio(NORMAL, VIEW, base) * 0.5 + vec3(0.9, 0.97, 1.0) * faisca * 3.0;
	} else {
		float caveira = step(UV2.x, 1.5);
		// espessura: o raio de visão atravessa um bloco de gelo (mais alto que largo) em volta do núcleo
		vec3 P = VERTEX;
		vec3 D = -VIEW;
		float t = max(dot(nuc_v - P, D), 0.0);
		vec3 off = (P + D * t - nuc_v) / esc;
		off.y *= 0.8;
		float dist = length(off);
		float corda = mix(ndv * 0.7, clamp(1.0 - pow(dist / raio, 2.0), 0.0, 1.0), caveira);
		vec3 gelo = mix(fino_c, meio_c, smoothstep(0.0, 0.5, corda));
		gelo = mix(gelo, fundo_c, smoothstep(0.5, 1.0, corda));
		float luz = exp(-pow(dist / (raio * 0.45), 2.0)) * pulso * caveira;
		// rosto desenhado por pixel no espaço da caveira (as mesmas medidas da malha): órbitas, nariz e dentes
		vec3 c = (lp - orig) / escala;
		vec3 m = vec3(abs(c.x), c.y, c.z);
		float qo = length((m - vec3(0.41, -0.28, 1.0)) / vec3(0.36, 0.33, 0.42));
		float orbita = (1.0 - smoothstep(1.0, 1.07, qo)) * caveira;
		vec2 d2 = (m.xy - vec2(0.41, -0.3)) / vec2(0.36, 0.33);
		float pupila = exp(-dot(d2, d2) * 6.0) * orbita;
		float nx = m.x - (0.07 - 0.2 * (c.y + 0.78));
		float qn = length(vec3(nx, c.y + 0.78, c.z - 1.12) / vec3(0.12, 0.2, 0.3));
		float nariz = (1.0 - smoothstep(1.0, 1.1, qn)) * caveira;
		float faixa = smoothstep(-1.4, -1.36, c.y) * (1.0 - smoothstep(-0.98, -0.94, c.y)) * smoothstep(0.55, 0.75, c.z)
			* (1.0 - smoothstep(0.5, 0.58, m.x)) * caveira;
		float u = fract(c.x / 0.25) - 0.5;
		float v = abs(c.y + 1.17) / 0.19;
		float dd = length(max(vec2(abs(u) - 0.2, abs(v - 0.52) - 0.18), 0.0)) - 0.26;
		float dente = (1.0 - smoothstep(-0.04, 0.03, dd)) * faixa;
		float vao = faixa * (1.0 - dente);
		float geada = smoothstep(0.45, 0.9, ln.y) * smoothstep(0.55, 0.8, vn3(lp * 2600.0)) * 0.6 * (1.0 - orbita);
		float rach = (1.0 - smoothstep(0.0, 0.02, abs(vn3(lp * 380.0 + 3.0) - 0.5))) * (1.0 - geada) * caveira;
		vec3 cor = mix(gelo, fundo_c * 0.55, max(orbita, nariz) * 0.85);
		cor = mix(cor, fino_c, dente * 0.75);
		cor *= 1.0 - 0.8 * vao;
		cor = mix(cor, vec3(0.9, 0.96, 1.0), geada);
		ALBEDO = cor * 0.65;
		ROUGHNESS = mix(0.2, 0.45, geada);
		SPECULAR = 0.6;
		EMISSION = cor * 0.4 + luz_c * (luz * 0.45 + orbita * (0.12 + 0.2 * pulso) + pupila * (0.55 + 0.9 * pulso)
			+ nariz * 0.1 * pulso + dente * 0.12) + fino_c * (fr * 0.7 + rach * 0.2)
			+ vec3(1.0) * (spot * 1.4 + faisca * 4.0 * (0.25 + geada));
	}
}
