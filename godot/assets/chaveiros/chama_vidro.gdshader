// Vidro da cápsula: quase transparente, borda mais forte (fresnel), dois reflexos verticais de janela e o brilho
// quente da chama refletido no vidro, tremulando junto com ela.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx, shadows_disabled;

uniform vec3 tinta : source_color = vec3(0.9, 0.95, 1.0);
uniform vec3 quente : source_color = vec3(1.0, 0.5, 0.12);
uniform float y_chama = -0.030;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float t = TIME;
	vec3 n = normalize(NORMAL);
	float fr = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 2.2);
	// reflexos: faixas verticais paradas em relação à câmera (normal no espaço da vista)
	float r1 = 1.0 - smoothstep(0.0, 0.08, abs(n.x + 0.52));
	float r2 = 1.0 - smoothstep(0.0, 0.04, abs(n.x - 0.62));
	float reflexo = r1 * 0.7 + r2 * 0.45;
	float trem = 0.8 + 0.2 * sin(t * 12.0) * sin(t * 5.3 + 1.0);
	float calor = exp(-pow((lp.y - y_chama) / 0.013, 2.0)) * trem;
	ALBEDO = tinta;
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	ALPHA = clamp(0.07 + fr * 0.65 + reflexo * 0.55 + calor * 0.16, 0.0, 0.95);
	EMISSION = quente * calor * (0.3 + fr * 1.2) + vec3(1.0) * reflexo * 0.45;
}
