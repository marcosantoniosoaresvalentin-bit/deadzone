// Arcos de plasma do tubo: fitas finas entre os dois eletrodos, sempre viradas para a câmera, que serpenteiam, ficam
// quebradas como raio e dão pulos de forma várias vezes por segundo (deslocadas aqui), com o fio claro no meio, o halo
// violeta/ciano em volta e cintilação. UV.x = lado da fita (-1..1), UV.y = ao longo (0 em cima), UV2.y = sorteio.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 cor_a : source_color = vec3(0.6, 0.12, 1.0);
uniform vec3 cor_b : source_color = vec3(0.05, 0.8, 1.0);
uniform float amp = 0.0048;      // quanto o arco se afasta do eixo (m)
uniform float largura = 0.0016;  // meia-largura da fita com o halo (m)

varying float lado;
varying float forca;
varying float tom;

float h11(float x) {
	return fract(sin(x * 127.1 + 31.7) * 43758.5453);
}

// ruído liso (curvas) e ruído quebrado (pontas de raio)
float vn(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h11(i), h11(i + 1.0), f) * 2.0 - 1.0;
}

float vq(float x) {
	float i = floor(x);
	return mix(h11(i), h11(i + 1.0), fract(x)) * 2.0 - 1.0;
}

vec2 desvio(float t, float sd, float salto, float lento) {
	float env = sqrt(max(sin(t * 3.14159), 0.0));
	float ox = vn(t * 2.4 + lento + sd * 7.0) * 0.6 + vq(t * 11.0 + salto * 1.7 + sd * 3.0) * 0.4;
	float oz = vn(t * 2.4 - lento * 0.8 + sd * 13.0) * 0.6 + vq(t * 11.0 + salto * 2.3 + 5.0) * 0.4;
	return vec2(ox, oz) * amp * env;
}

void vertex() {
	float t = UV.y;
	float sd = UV2.y;
	float salto = floor(TIME * 9.0 + sd * 3.3);
	float lento = TIME * 1.5 + sd * 10.0;
	vec3 cen = VERTEX - vec3(UV.x * 0.0001, 0.0, 0.0);
	vec2 d0 = desvio(t, sd, salto, lento);
	vec2 d1 = desvio(t + 0.02, sd, salto, lento);
	vec3 tg = normalize(vec3(d1.x - d0.x, -0.00056, d1.y - d0.y));
	vec3 rz = normalize((vec4(0.0, 0.0, 1.0, 0.0) * MODELVIEW_MATRIX).xyz);
	vec3 w = normalize(cross(rz, tg));
	VERTEX = cen + vec3(d0.x, 0.0, d0.y) + w * UV.x * largura;
	NORMAL = rz;
	lado = UV.x;
	float pisca = h11(floor(TIME * 18.0) + sd * 31.0);
	forca = (0.5 + 0.5 * pisca) * step(0.15, h11(floor(TIME * 6.0) + sd * 17.0));
	tom = 0.5 + 0.5 * vn(t * 3.0 + TIME * 1.1 + sd * 5.0);
}

void fragment() {
	float q = lado;
	float fio = exp(-q * q * 60.0);
	float halo = exp(-q * q * 2.6);
	vec3 c = mix(cor_a, cor_b, tom);
	vec3 col = c * (halo * 1.3 + fio * 2.2) + vec3(0.85, 0.85, 1.0) * fio * 0.9;
	ALBEDO = col * forca;
	ALPHA = clamp((halo * 0.8 + fio) * forca, 0.0, 1.0);
}
