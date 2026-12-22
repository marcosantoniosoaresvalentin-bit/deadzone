// Aura do cristal de neon: casca de luz somada em volta da gema (ciano em cima, magenta embaixo) que some na borda
// e pulsa junto com o núcleo, dando o brilho de neon em volta.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 cor_topo : source_color = vec3(0.0, 0.92, 1.0);
uniform vec3 cor_base : source_color = vec3(1.0, 0.04, 0.7);
uniform float y_topo = -0.011;
uniform float y_base = -0.0605;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float k = clamp((lp.y - y_base) / (y_topo - y_base), 0.0, 1.0);
	float fr = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float pulso = 0.6 + 0.4 * sin(TIME * 2.6);
	ALBEDO = mix(cor_base, cor_topo, smoothstep(0.2, 0.8, k));
	ALPHA = pow(fr, 1.6) * (1.0 - 0.7 * pow(fr, 5.0)) * 0.42 * pulso * smoothstep(1.0, 0.85, k);
}
