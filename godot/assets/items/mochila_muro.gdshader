// Skin rara de mochila "Muro": a lona vira um muro de tijolo grafitado. Tijolos assentados em fiadas desencontradas
// (cada um com o seu tom) e o reboco das juntas, projetados pelas três direções no espaço do modelo; por cima, o grafite
// (assets/items/mochila_muro_grafite.png, que repete; alfa = tinta), mais fraco dentro das juntas. "esc" acompanha o
// tamanho da mochila (cabe igual nos 3 níveis).
shader_type spatial;

uniform sampler2D tecido : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grafite : source_color, filter_linear_mipmap, repeat_enable, hint_default_transparent;
uniform float esc = 1.0;
uniform vec3 tijolo_a = vec3(0.4, 0.11, 0.065);    // cores lineares
uniform vec3 tijolo_b = vec3(0.2, 0.05, 0.03);
uniform vec3 junta = vec3(0.42, 0.4, 0.36);
uniform vec2 tam = vec2(0.056, 0.024);             // tijolo (m): comprimento e altura
uniform float grafite_m = 0.42;                    // o desenho repete a cada (m)

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// tijolo no plano: distância até a junta mais perto (m) e um valor por tijolo
vec2 tij(vec2 p) {
	float fila = floor(p.y / tam.y);
	p.x += mod(fila, 2.0) * tam.x * 0.5;
	vec2 c = vec2(floor(p.x / tam.x), fila);
	vec2 f = vec2(fract(p.x / tam.x) * tam.x, fract(p.y / tam.y) * tam.y);
	float d = min(min(f.x, tam.x - f.x), min(f.y, tam.y - f.y));
	return vec2(d, h21(c));
}

void fragment() {
	vec3 w = pow(abs(ln), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 q = lp / esc;
	vec2 bx = tij(q.zy);
	vec2 by = tij(q.xz + 0.31);
	vec2 bz = tij(q.xy);
	float d = bx.x * w.x + by.x * w.y + bz.x * w.z;
	float id = bx.y * w.x + by.y * w.y + bz.y * w.z;
	float t = texture(tecido, lp.xy * 16.0).r * w.z + texture(tecido, lp.zy * 16.0).r * w.x + texture(tecido, lp.xz * 16.0).r * w.y;
	float j = 1.0 - smoothstep(0.0016, 0.003, d);                     // junta
	float borda = smoothstep(0.003, 0.006, d);                         // a beira do tijolo um pouco mais escura
	vec3 tc = mix(tijolo_b, tijolo_a, id) * (0.7 + 0.55 * t) * (0.8 + 0.2 * borda);
	vec3 col = mix(tc, junta * (0.8 + 0.35 * t), j);
	vec4 gx = texture(grafite, q.zy / grafite_m * vec2(1.0, -1.0) + vec2(0.37, 0.0));
	vec4 gy = texture(grafite, q.xz / grafite_m + vec2(0.11, 0.53));
	vec4 gz = texture(grafite, q.xy / grafite_m * vec2(1.0, -1.0));
	vec4 g = gx * w.x + gy * w.y + gz * w.z;
	float a = g.a * (1.0 - 0.45 * j) * (0.82 + 0.18 * t);
	col = mix(col, g.rgb, a);
	ALBEDO = col;
	ROUGHNESS = mix(0.93, 0.62, a);
}
