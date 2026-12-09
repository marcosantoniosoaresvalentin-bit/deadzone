// Vidros da mira holográfica (montada por tools/build_holo.gd). Visto de trás (de quem mira) é quase limpo, com um azul
// de leve e o reflexo do céu na beirada; visto da frente tem o reflexo cor de cobre da película do holograma.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx, shadows_disabled;

uniform vec3 tras : source_color = vec3(0.62, 0.78, 1.0);
uniform vec3 frente : source_color = vec3(1.0, 0.52, 0.28);

void fragment() {
	vec3 fwd = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
	float de_frente = smoothstep(-0.05, 0.3, dot(fwd, VIEW));
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 4.0);
	ALBEDO = mix(tras, frente, de_frente) * mix(0.05, 0.4, de_frente);
	ROUGHNESS = 0.05;
	METALLIC = 0.0;
	SPECULAR = 0.8;
	ALPHA = clamp(mix(0.05, 0.34, de_frente) + fres * 0.45, 0.0, 0.85);
}
