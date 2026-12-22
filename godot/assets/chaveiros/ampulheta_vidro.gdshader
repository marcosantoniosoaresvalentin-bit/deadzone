// Vidro da ampulheta: quase transparente, borda mais forte (fresnel), reflexos verticais de janela e um leve
// brilho dourado vindo da areia acesa.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx, shadows_disabled;

uniform vec3 tinta : source_color = vec3(0.92, 0.95, 1.0);
uniform vec3 dourado : source_color = vec3(1.0, 0.72, 0.3);

void fragment() {
	vec3 n = normalize(NORMAL);
	float fr = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 2.2);
	float r1 = 1.0 - smoothstep(0.0, 0.08, abs(n.x + 0.5));
	float r2 = 1.0 - smoothstep(0.0, 0.04, abs(n.x - 0.62));
	float reflexo = r1 * 0.65 + r2 * 0.4;
	ALBEDO = tinta;
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	ALPHA = clamp(0.08 + fr * 0.8 + reflexo * 0.55, 0.0, 0.95);
	EMISSION = dourado * fr * 0.35 + vec3(1.0) * reflexo * 0.45;
}
