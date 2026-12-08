// Facho de luz do farol: cone que gira, mais forte perto da lâmpada e sumindo na ponta e nas bordas (somado
// à imagem, bem fraco de dia). Planos vistos de lado somem para não aparecer a borda reta.
shader_type spatial;
render_mode blend_add, cull_disabled, depth_draw_never, unshaded, shadows_disabled, fog_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.92, 0.7, 1.0);
uniform float power = 0.16;
void fragment() {
	float along = UV.y;                         // 0 na lâmpada, 1 na ponta
	float across = abs(UV.x - 0.5) * 2.0;
	float side = 1.0 - across * across;
	float a = pow(1.0 - along, 2.2) * side * side * side * smoothstep(0.0, 0.05, along);
	float fres = abs(dot(NORMAL, VIEW));
	ALBEDO = color.rgb * a * power * fres * fres;
}
