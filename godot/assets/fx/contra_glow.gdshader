// Contra Squad: faixa brilhando no chão ao longo da borda do quadrado (pulsa devagar)
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 cor : source_color = vec4(0.93, 0.2, 0.16, 1.0);

void fragment() {
	float v = 1.0 - abs(UV.y - 0.5) * 2.0;
	float k = smoothstep(0.0, 1.0, v) * (0.75 + 0.25 * sin(TIME * 3.0));
	ALBEDO = cor.rgb;
	ALPHA = k * 0.85;
}
