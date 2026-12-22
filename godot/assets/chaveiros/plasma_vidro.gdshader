// Vidro do tubo de plasma: quase transparente no meio e mais forte nas bordas (fresnel), com duas faixas de reflexo
// em pé (como num tubo de vidro de verdade) e as bordas tingidas de violeta pela luz que pisca lá dentro.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform vec3 tinta : source_color = vec3(0.78, 0.84, 1.0);
uniform vec3 luz : source_color = vec3(0.62, 0.35, 1.0);

float h11(float x) {
	return fract(sin(x * 127.1 + 31.7) * 43758.5453);
}

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = pow(1.0 - ndv, 3.0);
	float nx = NORMAL.x;
	float s1 = exp(-pow((nx + 0.52) / 0.09, 2.0));
	float s2 = exp(-pow((nx - 0.74) / 0.05, 2.0)) * 0.6;
	float fl = 0.8 + 0.2 * h11(floor(TIME * 16.0));
	ALBEDO = tinta;
	ALPHA = clamp(0.07 + fr * 0.6 + s1 * 0.5 + s2 * 0.5, 0.0, 0.92);
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	METALLIC = 0.0;
	EMISSION = vec3(1.0) * (s1 * 0.8 + s2 * 0.7) + luz * (0.05 + fr * 0.6) * fl;
}
