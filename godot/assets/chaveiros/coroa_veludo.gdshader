// Veludo carmim dentro da coroa: tecido fosco escuro, o brilho aveludado que acende nas bordas (como o pelo do veludo
// pega a luz) e os gomos que os arcos apertam (mais escuros perto das linhas x = 0 e z = 0).
shader_type spatial;
render_mode cull_back;

uniform vec3 cor : source_color = vec3(0.42, 0.015, 0.05);
uniform vec3 brilho : source_color = vec3(1.0, 0.3, 0.38);

varying vec3 lp;

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float sheen = pow(1.0 - ndv, 1.8);
	float r = length(lp.xz) + 0.002;
	float g = min(abs(lp.x), abs(lp.z) * 1.33) / r;
	float gomo = smoothstep(0.0, 0.45, g);
	float fio = h21(floor(lp.xz * 12000.0) + floor(lp.y * 12000.0)) * 0.15;
	vec3 c = cor * (0.35 + 0.65 * gomo) * (0.92 + fio);
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	EMISSION = brilho * sheen * 0.32 * (0.3 + 0.7 * gomo) + cor * 0.08 * gomo;
}
