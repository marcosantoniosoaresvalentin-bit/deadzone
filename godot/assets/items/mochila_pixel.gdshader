// Skin de mochila "Pixel Rubro": camuflagem digital (quadradinhos) vermelha, preta e grafite sobre a lona,
// mantendo a trama do tecido original. Projeção pelas três direções no espaço do modelo (metros).
shader_type spatial;

uniform sampler2D tecido : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 c0 = vec3(0.05, 0.05, 0.055);
uniform vec3 c1 = vec3(0.55, 0.05, 0.06);
uniform vec3 c2 = vec3(0.2, 0.2, 0.22);
uniform vec3 c3 = vec3(0.85, 0.12, 0.1);
uniform float px = 0.009;          // tamanho do quadradinho (m)
uniform float esc = 1.0;           // tamanho desta mochila / tamanho da mochila em que a estampa foi desenhada

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// mancha em blocos: ruído grosso quantizado em quadradinhos
float blob(vec2 p, float s) {
	vec2 q = floor(p / px) * px;
	vec2 i = floor(q / s);
	vec2 f = fract(q / s);
	f = f * f * (3.0 - 2.0 * f);
	float a = h21(i), b = h21(i + vec2(1, 0)), c = h21(i + vec2(0, 1)), d = h21(i + vec2(1, 1));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec3 camo(vec2 p) {
	float n1 = blob(p, 0.045);
	float n2 = blob(p + 3.7, 0.028);
	float n3 = blob(p - 1.3, 0.022);
	vec3 col = c0;
	col = mix(col, c2, step(0.5, n1));
	col = mix(col, c1, step(0.64, n2));
	col = mix(col, c3, step(0.84, n3));
	return col;
}

void fragment() {
	vec3 w = pow(abs(ln), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 q = lp / esc;                 // a estampa acompanha o tamanho da mochila (cabe igual nos 3 níveis)
	vec3 col = camo(q.zy) * w.x + camo(q.xy) * w.z + camo(q.xz) * w.y;
	float t = texture(tecido, lp.xy * 16.0).r * w.z + texture(tecido, lp.zy * 16.0).r * w.x + texture(tecido, lp.xz * 16.0).r * w.y;
	ALBEDO = col * (0.75 + 0.5 * t);
	ROUGHNESS = 0.85;
}
