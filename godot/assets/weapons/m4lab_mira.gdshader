// Mira especial da M4 LABAREDA ("Coroa de Brasa", tools/make_m4_labareda.py): holografia que aparece em cima do
// braseiro quando mira sem luneta. As labaredas do anel tremem; o losango do centro fica firme.
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D tex_t : filter_linear, repeat_enable;
uniform float alpha = 1.0;

void fragment() {
	vec2 uv = UV;
	float r = length(uv - 0.5);
	float n = texture(tex_t, vec2(uv.x * 0.6, uv.y * 0.6 + TIME * 0.25)).a;
	uv.x += (n - 0.5) * 0.014 * smoothstep(0.17, 0.3, r);
	vec3 c = texture(tex, uv).rgb;
	float p = 0.86 + 0.14 * sin(TIME * 6.0 + n * 6.0);
	ALBEDO = c * mix(1.0, p, smoothstep(0.1, 0.25, r)) * 1.35;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
