// Feixe do emissor de holograma: cone de luz ciano somada, mais forte perto do emissor e nas bordas, com anéis
// de varredura descendo e riscos verticais que tremem (alfa pré-multiplicado: luz somada + pouca cobertura).
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 ciano : source_color = vec3(0.2, 0.85, 1.0);
uniform float y0 = -0.013;
uniform float y1 = -0.0525;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float t = TIME;
	float k = clamp((lp.y - y0) / (y1 - y0), 0.0, 1.0);
	float fr = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float ang = atan(lp.x, lp.z);
	float risco = 0.6 + 0.4 * sin(ang * 9.0 + sin(t * 3.0 + ang * 3.0) * 1.5);
	float anel = exp(-pow(fract(k * 2.0 - t * 0.7) - 0.5, 2.0) / 0.008);
	float a = (0.16 + 0.45 * pow(fr, 2.0)) * risco + anel * 0.3;
	a *= (1.0 - k) * (1.0 - k) * (0.9 + 0.1 * sin(t * 40.0));
	a = clamp(a, 0.0, 1.0);
	ALBEDO = ciano * a;
	ALPHA = a * 0.5;
}
