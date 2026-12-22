// Aura do núcleo de energia: casca de luz azul somada que some na borda e pulsa junto com o núcleo.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 azul : source_color = vec3(0.15, 0.5, 1.0);

void fragment() {
	float fr = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float pulso = 0.7 + 0.3 * sin(TIME * 3.0);
	ALBEDO = azul;
	ALPHA = pow(fr, 1.4) * (1.0 - 0.55 * pow(fr, 6.0)) * 1.1 * pulso;
}
