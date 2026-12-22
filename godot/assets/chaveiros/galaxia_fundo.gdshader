// Fundo do globo da galáxia: o lado de dentro da esfera (faces de trás) vira céu escuro com nuvens de nebulosa
// roxa e azul andando devagar e estrelas piscando, cada uma no seu ritmo.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

uniform vec3 centro = vec3(0.0, -0.0345, 0.0);
uniform vec3 fundo : source_color = vec3(0.012, 0.01, 0.045);
uniform vec3 neb_a : source_color = vec3(0.36, 0.08, 0.6);
uniform vec3 neb_b : source_color = vec3(0.04, 0.32, 0.72);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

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

void fragment() {
	float t = TIME;
	vec3 d = normalize(lp - centro);
	float n = vn3(d * 2.6 + vec3(t * 0.05, 0.0, -t * 0.03)) * 0.65 + vn3(d * 6.0 - vec3(0.0, t * 0.07, 0.0)) * 0.35;
	vec3 c = fundo;
	c = mix(c, neb_a, smoothstep(0.42, 0.85, n) * 0.75);
	c = mix(c, neb_b, smoothstep(0.55, 0.9, vn3(d * 3.5 + vec3(7.0, 3.0, 1.0) + vec3(0.0, 0.0, t * 0.04))) * 0.6);
	// estrelas: uma por célula, piscando
	vec3 s = d * 20.0;
	vec3 i = floor(s);
	vec3 f = fract(s) - 0.5;
	float h = h31(i);
	vec3 o = vec3(h31(i + 3.1), h31(i + 7.7), h31(i + 1.3)) - 0.5;
	float st = step(0.74, h) * (1.0 - smoothstep(0.0, 0.17, length(f - o * 0.6)));
	st *= 0.45 + 0.55 * sin(t * (2.0 + h * 5.0) + h * 50.0);
	ALBEDO = c + vec3(0.85, 0.9, 1.0) * max(st, 0.0) * 1.7;
}
