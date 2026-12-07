// Skin de mochila "Magma": lona preta como rocha vulcânica, com rachaduras de lava que brilham e pulsam devagar.
// Rachaduras = bordas de células (Voronoi) no espaço do modelo (metros), projetadas pelas três direções.
shader_type spatial;

uniform sampler2D tecido : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 rocha = vec3(0.045, 0.04, 0.04);
uniform vec3 lava_a = vec3(1.0, 0.32, 0.03);
uniform vec3 lava_b = vec3(1.0, 0.78, 0.2);
uniform float cel = 0.05;            // tamanho das placas de rocha (m)
uniform float esc = 1.0;           // tamanho desta mochila / tamanho da mochila em que a estampa foi desenhada

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

vec2 h22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// distância até a borda mais perto entre duas células (0 = em cima da rachadura) e um valor por célula
vec2 voro(vec2 p) {
	p /= cel;
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = h22(i + g);
			float d = length(g + o - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = o.x;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec2((d2 - d1) * cel, id);
}

void fragment() {
	vec3 w = pow(abs(ln), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 q = lp / esc;                   // a estampa acompanha o tamanho da mochila (cabe igual nos 3 níveis)
	vec2 vx = voro(q.zy);
	vec2 vy = voro(q.xz + 7.0);
	vec2 vz = voro(q.xy + 3.0);
	float e = vx.x * w.x + vy.x * w.y + vz.x * w.z;          // distância até a rachadura (m)
	float id = vx.y * w.x + vy.y * w.y + vz.y * w.z;
	float t = texture(tecido, lp.xy * 16.0).r * w.z + texture(tecido, lp.zy * 16.0).r * w.x + texture(tecido, lp.xz * 16.0).r * w.y;
	float crack = 1.0 - smoothstep(0.0015, 0.004, e);
	float halo = 1.0 - smoothstep(0.003, 0.012, e);
	// pulso lento que corre pela mochila de baixo para cima
	float pulse = 0.65 + 0.35 * sin(TIME * 1.6 - q.y * 18.0 + id * 6.0);
	vec3 lava = mix(lava_a, lava_b, crack * pulse);
	vec3 col = rocha * (0.7 + 0.6 * t) * (0.85 + 0.3 * id);
	col = mix(col, lava_a * 0.35, halo * 0.5);
	col = mix(col, lava, crack);
	ALBEDO = col;
	EMISSION = lava * (crack * 2.2 + halo * 0.35) * pulse;
	ROUGHNESS = mix(0.9, 0.5, crack);
}
