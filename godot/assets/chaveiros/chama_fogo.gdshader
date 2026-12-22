// Chama viva: camadas de fogo somadas (luz) que tremulam, balançam e sobem, com línguas de fogo em ruído subindo,
// base azulada, um brilho quente em volta que respira e brasas que sobem e se apagam.
// UV2.x: 1 chama de fora, 2 miolo, 3 brilho em volta, 4 brasa (UV2.y = fase da brasa).
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 base = vec3(0.0, -0.0404, 0.0);
uniform float altura = 0.0245;

varying vec3 lp;
varying float vh;
varying float va;

float h11(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	float g = UV2.x;
	float t = TIME;
	vec3 p = VERTEX - base;
	va = 1.0;
	vh = clamp(p.y / altura, 0.0, 1.0);
	if (g < 2.5) {
		float ph = g * 1.7;
		// tremula: a altura pulsa rápido e irregular
		float fl = 1.0 + 0.09 * sin(t * 13.0 + ph) * sin(t * 7.3 + 1.0) + 0.05 * sin(t * 21.0 + ph * 2.0);
		p.y *= fl;
		float h = clamp(p.y / altura, 0.0, 1.2);
		// línguas: o raio ondula subindo
		p.xz *= 1.0 + 0.17 * sin(p.y * 700.0 - t * 15.0 + ph) * h;
		// balança mais em cima
		float sw = h * h;
		p.x += sw * (0.0012 * sin(t * 3.3 + ph) + 0.0005 * sin(t * 8.9 + p.y * 400.0));
		p.z += sw * (0.0009 * sin(t * 2.6 + 1.3 + ph) + 0.0004 * sin(t * 7.7 + p.y * 350.0));
	} else if (g < 3.5) {
		// brilho: respira junto com a chama
		vec3 cc = vec3(0.0, altura * 0.42, 0.0);
		p = cc + (p - cc) * (1.0 + 0.05 * sin(t * 9.0) + 0.04 * sin(t * 14.3));
	} else {
		// brasa: sobe do alto da chama balançando e some
		float fase = UV2.y;
		float vida = fract(t * (0.45 + 0.25 * h11(fase * 13.0 + 1.0)) + fase);
		p.y += vida * 0.0105;
		p.x += sin(vida * 9.0 + fase * 20.0) * 0.0013 * vida;
		p.z += cos(vida * 7.0 + fase * 31.0) * 0.0013 * vida;
		va = smoothstep(0.0, 0.12, vida) * (1.0 - smoothstep(0.5, 1.0, vida));
	}
	VERTEX = p + base;
	lp = p;
}

void fragment() {
	float g = UV2.x;
	float t = TIME;
	float fr = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 col;
	float a;
	if (g < 1.5) {
		// chama de fora: laranja que vira vermelho nas pontas, línguas de ruído subindo
		float ang = atan(lp.x, lp.z);
		float n = vnoise(vec2(ang * 1.6, lp.y * 520.0 - t * 9.0)) * 0.6 + vnoise(vec2(ang * 3.1 + 5.0, lp.y * 1100.0 - t * 15.0)) * 0.4;
		float lingua = smoothstep(vh * 0.85 - 0.2, vh * 0.85 + 0.25, n);
		col = mix(vec3(1.0, 0.55, 0.1), vec3(0.95, 0.14, 0.02), smoothstep(0.2, 0.85, vh));
		col = mix(vec3(0.3, 0.45, 1.0), col, smoothstep(0.02, 0.14, vh));
		a = pow(fr, 1.0) * lingua * (1.0 - smoothstep(0.8, 1.0, vh)) * 1.1;
	} else if (g < 2.5) {
		// miolo: amarelo quase branco
		col = mix(vec3(1.0, 0.96, 0.78), vec3(1.0, 0.75, 0.22), smoothstep(0.1, 0.6, vh));
		a = pow(fr, 1.1) * 0.9;
	} else if (g < 3.5) {
		float pu = 0.8 + 0.2 * sin(t * 11.0) * sin(t * 4.7);
		col = vec3(1.0, 0.4, 0.07);
		a = pow(fr, 1.8) * 0.6 * pu;
	} else {
		col = vec3(1.0, 0.68, 0.22);
		a = va;
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
