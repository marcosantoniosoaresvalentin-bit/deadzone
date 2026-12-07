// Vidro do frasco de remédio (parede de trás, desenhada antes da da frente): quase transparente no meio e mais forte nas
// beiradas (fresnel), com o brilho da luz. O alfa da cor do vértice diz onde o vidro é grosso (fundo,
// borda da boca, rosca do gargalo).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_front, specular_schlick_ggx;
uniform vec3 cor : source_color = vec3(0.78, 0.88, 0.9);
uniform float a_meio = 0.045;
uniform float a_borda = 0.5;
void fragment() {
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	f = f * f * f;
	ALPHA = clamp(mix(a_meio, a_borda, f) + COLOR.a * 0.3, 0.0, 0.92);
	ALBEDO = cor;
	ROUGHNESS = 0.05;
	SPECULAR = 0.9;
	METALLIC = 0.0;
}
