// Brilho de dentro do tubo de plasma: um volume de luz violeta/ciano no miolo (cilindro, UV2.x = 1) com ondas que
// descem e cintilação junto com os arcos, e os halos dos eletrodos (quadradinhos virados para a câmera, UV2.x = 2;
// UV = canto -1..1, COLOR.g = tamanho relativo).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec3 cor_a : source_color = vec3(0.55, 0.1, 1.0);
uniform vec3 cor_b : source_color = vec3(0.05, 0.75, 1.0);
uniform vec2 alturas = vec2(-0.047, -0.015);   // de onde a onde vai o volume (y, m)
uniform float tam = 0.0055;                     // meia-largura do halo (m)

varying vec2 q;
varying float tipo;
varying float yy;

float h11(float x) {
	return fract(sin(x * 127.1 + 31.7) * 43758.5453);
}

void vertex() {
	tipo = UV2.x;
	yy = VERTEX.y;
	q = vec2(0.0);
	if (UV2.x > 1.5) {
		vec3 cen = VERTEX - vec3(UV, 0.0) * 0.001;
		vec3 rx = normalize((vec4(1.0, 0.0, 0.0, 0.0) * MODELVIEW_MATRIX).xyz);
		vec3 ry = normalize((vec4(0.0, 1.0, 0.0, 0.0) * MODELVIEW_MATRIX).xyz);
		vec3 rz = normalize((vec4(0.0, 0.0, 1.0, 0.0) * MODELVIEW_MATRIX).xyz);
		VERTEX = cen + rz * 0.002 + (rx * UV.x + ry * UV.y) * tam * COLOR.g;
		NORMAL = rz;
		q = UV;
	}
}

void fragment() {
	float fl = 0.75 + 0.25 * h11(floor(TIME * 18.0));
	if (tipo > 1.5) {
		float r = length(q);
		float i = exp(-r * r * 5.0) * max(0.0, 1.0 - r) * (0.8 + 0.2 * sin(TIME * 9.0));
		ALBEDO = mix(cor_a, vec3(1.0), 0.25) * i * 2.0 * fl;
		ALPHA = clamp(i * 1.5, 0.0, 1.0);
	} else {
		float ndv = abs(dot(NORMAL, VIEW));
		float t = (yy - alturas.x) / (alturas.y - alturas.x);
		float fim = smoothstep(0.0, 0.2, t) * smoothstep(1.0, 0.8, t);
		float onda = 0.5 + 0.5 * sin(t * 14.0 + TIME * 3.2);
		vec3 c = mix(cor_a, cor_b, 0.5 + 0.5 * sin(t * 5.0 - TIME * 1.1));
		float i = pow(ndv, 1.6) * fim * (0.55 + 0.35 * onda) * fl;
		ALBEDO = c * i * 1.5;
		ALPHA = clamp(i * 1.5, 0.0, 1.0);
	}
}
