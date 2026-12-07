// Skin lendária de mochila "Nebulosa Imperial": a lona vira um pedaço do espaço. Nuvens de nebulosa (roxo, magenta e
// turquesa) que se movem devagar, estrelas piscando, uma onda de energia dourada em hexágonos que sobe pela mochila
// e um contorno brilhante nas bordas. Projeção pelas três direções no espaço do modelo; "esc" acompanha o tamanho.
shader_type spatial;

uniform sampler2D tecido : source_color, filter_linear_mipmap, repeat_enable;
uniform float esc = 1.0;
uniform vec3 fundo_c = vec3(0.012, 0.008, 0.03);
uniform vec3 neb_a = vec3(0.45, 0.06, 0.65);
uniform vec3 neb_b = vec3(0.95, 0.12, 0.5);
uniform vec3 neb_c = vec3(0.05, 0.75, 0.85);
uniform vec3 ouro = vec3(1.0, 0.74, 0.22);

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

// nebulosa com distorção (as nuvens "escorrem" devagar)
vec3 nebula(vec2 p, float t) {
	vec2 q = vec2(fbm(p + vec2(0.0, t * 0.08)), fbm(p + vec2(5.2, 1.3) - vec2(t * 0.06, 0.0)));
	float n = fbm(p + 2.2 * q);
	float m = fbm(p * 1.6 - 1.5 * q + vec2(t * 0.05));
	vec3 c = fundo_c;
	c = mix(c, neb_a, smoothstep(0.35, 0.75, n));
	c = mix(c, neb_b, smoothstep(0.55, 0.85, n * m * 1.7));
	c = mix(c, neb_c, smoothstep(0.6, 0.9, q.x * m * 1.6) * 0.8);
	return c;
}

// estrelas: um ponto por célula, piscando cada uma no seu ritmo
float stars(vec2 p, float t) {
	vec2 i = floor(p);
	vec2 f = fract(p) - 0.5;
	float h = h21(i);
	vec2 o = vec2(h21(i + 3.1), h21(i + 7.7)) - 0.5;
	float d = length(f - o * 0.7);
	float tw = 0.5 + 0.5 * sin(t * (2.0 + h * 4.0) + h * 40.0);
	return step(0.72, h) * (1.0 - smoothstep(0.0, 0.09, d)) * tw;
}

// borda de hexágono (0 em cima da borda)
float hexedge(vec2 p) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	g = abs(g);
	return 0.5 - max(dot(g, normalize(r)), g.x);
}

void fragment() {
	vec3 w = pow(abs(ln), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 q = lp / esc;
	float t = TIME;
	vec3 neb = nebula(q.zy * 9.0, t) * w.x + nebula(q.xy * 9.0 + 4.0, t) * w.z + nebula(q.xz * 9.0 + 8.0, t) * w.y;
	float st = stars(q.zy * 70.0, t) * w.x + stars(q.xy * 70.0 + 13.0, t) * w.z + stars(q.xz * 70.0 + 29.0, t) * w.y;
	float hx = hexedge(q.zy * 32.0) * w.x + hexedge(q.xy * 32.0) * w.z + hexedge(q.xz * 32.0) * w.y;
	float line = 1.0 - smoothstep(0.0, 0.06, hx);
	// onda dourada que sobe pela mochila a cada ~3 s
	float band = fract(q.y * 2.2 - t * 0.33);
	float wave = smoothstep(0.0, 0.08, band) * (1.0 - smoothstep(0.08, 0.3, band));
	float tx = texture(tecido, lp.xy * 16.0).r * w.z + texture(tecido, lp.zy * 16.0).r * w.x + texture(tecido, lp.xz * 16.0).r * w.y;
	vec3 col = neb * (0.8 + 0.4 * tx);
	col += vec3(st);
	col = mix(col, ouro, line * (0.12 + 0.88 * wave));
	// contorno brilhante (fresnel)
	float fr = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = col;
	EMISSION = neb * 0.55 + vec3(st) * 2.5 + ouro * line * wave * 2.2 + mix(neb_c, neb_b, 0.5 + 0.5 * sin(t * 0.7)) * fr * 0.9;
	ROUGHNESS = mix(0.6, 0.3, line * wave);
	METALLIC = line * 0.6;
}
