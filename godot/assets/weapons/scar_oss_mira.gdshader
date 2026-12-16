// Mira especial da SCAR OSSUÁRIO ("Olho do Ossuário", tools/make_scar_ossuario.py): aparece em cima da coroa de ossos
// da massa quando mira sem luneta. As presas e os arcos de chifre respiram devagar como um coração batendo; o ponto em
// losango do meio fica firme (é ele que marca o tiro).
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D tex_t : filter_linear, repeat_enable;
uniform float alpha = 1.0;

void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d) * 2.0;                       // 0 no meio, 1 na borda do quadrado
	vec3 c = texture(tex, UV).rgb;
	float n = texture(tex_t, UV * 0.7 + vec2(0.0, TIME * 0.05)).a;
	// batida dupla (tum-tum) a cada 1,3 s
	float b = fract(TIME / 1.3);
	float b1 = (b - 0.08) / 0.05;
	float b2 = (b - 0.28) / 0.05;
	float bat = exp(-b1 * b1) + 0.6 * exp(-b2 * b2);
	float meio = 1.0 - smoothstep(0.04, 0.1, r);
	float fora = (0.78 + 0.32 * bat) * (0.92 + 0.16 * n);
	ALBEDO = c * mix(fora, 1.0, meio) * 1.3;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
