// Partículas da SCAR OSSUÁRIO (scripts/gun_skin.gd _almas_build monta a malha): cada uma é um quadrado preso num
// ponto da arma (os quatro cantos no mesmo ponto; o shader abre virado para a câmera). Brasas vermelhas pequenas sobem
// das rachaduras, dos olhos das caveiras e da coroa da mira e somem; dos olhos sai às vezes um fio de fumaça
// vermelha (a alma). Leve: poucas, somadas à cena, sem sombra e sem textura.
//  COLOR.r = fase; COLOR.g = tipo (0 brasa, 0,5 brasa da coroa da mira, 1 fumaça); COLOR.b = quanto sobe;
//  COLOR.a = sorteio (jeito de balançar); UV2.x = tamanho (m), UV2.y = velocidade.
// Mirando (gun_skin.gd fx_aim) ficam menores e mais fracas e as da coroa somem (não passam na frente da mira).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords, fog_disabled;

uniform float forca = 1.0;
uniform float tam = 1.0;
uniform float brasa = 1.0;       // coroa da mira na arma (0 = com luneta: sem a coroa, as dela somem)
uniform float mira = 0.0;        // mirando: as da coroa somem
uniform float surto = 0.0;       // inspeção na tela ARMAS: mais fortes e mais rápidas

varying vec2 q;
varying float vida;
varying float tipo;
varying float perto;
varying float liga;

void vertex() {
	float esc = length(MODEL_MATRIX[0].xyz);
	vec3 ancora = VERTEX;
	float fase = COLOR.r;
	tipo = COLOR.g;
	float jeito = COLOR.a;
	vec3 up = vec3(0.0, 1.0, 0.0);
	float vel = UV2.y * (1.0 + surto * 1.5);
	vida = fract(TIME * vel + fase);
	float s = UV2.x * tam;
	vec3 off;
	if (tipo > 0.75) {
		// fumaça: sobe devagar, abre e balança
		off = up * 0.035 * COLOR.b * vida + vec3(sin(TIME * 0.9 + fase * 17.0), 0.0, cos(TIME * 0.7 + fase * 11.0)) * 0.006 * vida;
		s *= 0.5 + 0.9 * vida;
	} else {
		off = up * 0.05 * COLOR.b * vida * (1.0 + surto)
			+ vec3(sin(TIME * 1.9 + fase * 23.0 + jeito * 6.0), 0.0, cos(TIME * 1.5 + fase * 13.0)) * 0.004 * vida;
		s *= 0.45 + 0.55 * sin(vida * 3.14159);
	}
	liga = 1.0;
	if (tipo > 0.25 && tipo < 0.75) {
		liga = brasa * (1.0 - mira);
	}
	vec3 rx = INV_VIEW_MATRIX[0].xyz;
	vec3 ry = INV_VIEW_MATRIX[1].xyz;
	float alto = tipo > 0.75 ? 1.6 : 1.0;          // a fumaça é comprida em pé
	VERTEX = ancora + off * esc + (rx * (UV.x - 0.5) + ry * (UV.y - 0.5) * alto) * s * esc * liga;
	// colada no olho (mirando, a parte de trás da arma) ficaria enorme na tela: some antes
	perto = smoothstep(0.12, 0.3, length(ancora + off * esc - INV_VIEW_MATRIX[3].xyz) / max(esc, 0.0001));
	q = UV;
}

void fragment() {
	vec2 d = (q - 0.5) * 2.0;
	float r = length(d);
	float fade = smoothstep(0.0, 0.12, vida) * (1.0 - smoothstep(0.6, 1.0, vida));
	vec3 col;
	float a;
	if (tipo > 0.75) {
		float k = 1.0 - smoothstep(0.2, 1.0, r);
		a = k * k * 0.45;
		col = vec3(0.85, 0.05, 0.03);
	} else {
		float k = 1.0 - smoothstep(0.0, 1.0, r);
		a = k * k;
		col = mix(vec3(1.0, 0.08, 0.03), vec3(1.0, 0.55, 0.35), smoothstep(0.55, 0.95, k));
	}
	ALBEDO = col * 1.6;
	ALPHA = clamp(a * fade * forca * perto * liga * (1.0 + surto * 0.8), 0.0, 1.0);
}
