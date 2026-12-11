// Mira especial da KAR98 GLACIAL ("Floco Polar", tools/make_kar98_gelo.py): o floco aparece em cima da coroa de gelo
// da massa quando mira sem luneta. Um brilho sai do meio e corre até a ponta dos braços, cada braço cintila no seu
// tempo e o ponto sextavado do meio fica firme.
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D tex_t : filter_linear, repeat_enable;
uniform float alpha = 1.0;

void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d) * 2.0;                       // 0 no meio, 1 na borda do quadrado
	float a = atan(d.y, d.x);
	vec3 c = texture(tex, UV).rgb;
	float n = texture(tex_t, UV * 0.8 + vec2(TIME * 0.03, 0.0)).a;
	// brilho correndo pelos braços: sai do meio e vai até a ponta (pouco mais de uma vez por segundo)
	float onda = fract(TIME * 0.75);
	float corre = exp(-pow((r - mix(0.12, 0.7, onda)) / 0.07, 2.0)) * (1.0 - onda * 0.6);
	// cintilar: cada um dos seis braços no seu tempo (e o sextavado de fora bem devagar)
	float braco = floor((a + 3.14159) / 1.0472 + 0.5);
	float cint = 0.78 + 0.22 * sin(TIME * 2.6 + braco * 1.9 + n * 2.0);
	float meio = 1.0 - smoothstep(0.06, 0.14, r);
	vec3 col = c * mix(cint, 1.0, meio) * (1.0 + corre * 1.4 * (1.0 - meio)) * 1.3;
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
