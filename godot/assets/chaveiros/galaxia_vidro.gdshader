// Vidro do globo da galáxia: quase transparente, borda arroxeada mais forte (fresnel), um reflexo de janela
// parado em relação à câmera e um brilho que passa devagar pela esfera.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx, shadows_disabled;

uniform vec3 centro = vec3(0.0, -0.0345, 0.0);
uniform vec3 tinta : source_color = vec3(0.85, 0.9, 1.0);
uniform vec3 borda : source_color = vec3(0.55, 0.45, 1.0);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float t = TIME;
	vec3 n = normalize(NORMAL);
	float fr = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 2.4);
	// reflexo de janela (mancha em cima à esquerda) e um risco fino do outro lado
	float r1 = pow(max(dot(n, normalize(vec3(-0.45, 0.5, 0.74))), 0.0), 40.0);
	float r2 = (1.0 - smoothstep(0.0, 0.05, abs(length(n.xy - vec2(0.15, -0.1)) - 0.82))) * smoothstep(0.1, 0.5, n.x - n.y * 0.3);
	// brilho que passa: faixa que gira em volta do globo
	vec3 d = normalize(lp - centro);
	float ang = atan(d.x, d.z);
	float passa = pow(0.5 + 0.5 * cos(ang - t * 0.9 + d.y * 1.5), 24.0);
	ALBEDO = tinta;
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	ALPHA = clamp(0.04 + fr * 0.6 + r1 * 0.8 + r2 * 0.35 + passa * 0.12, 0.0, 0.95);
	EMISSION = borda * fr * 0.55 + vec3(1.0) * (r1 * 0.9 + r2 * 0.3) + vec3(0.8, 0.85, 1.0) * passa * 0.18;
}
