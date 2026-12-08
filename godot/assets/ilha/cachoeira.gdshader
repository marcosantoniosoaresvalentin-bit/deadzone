// Cachoeira e riacho: faixa de água correndo (UV.x atravessa, UV.y anda com a água), espuma descendo
// rápido, bordas transparentes. COLOR.a = quanto aquela camada aparece (a de trás é mais firme).
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_lambert, specular_schlick_ggx, shadows_disabled;
uniform sampler2D t_foam : filter_linear_mipmap, repeat_enable;
uniform float speed = 1.3;
void fragment() {
	vec2 uv = UV;
	float t = TIME;
	float f1 = texture(t_foam, vec2(uv.x * 1.3, uv.y * 1.6 - t * speed)).r;
	float f2 = texture(t_foam, vec2(uv.x * 2.4 + 0.37, uv.y * 2.9 - t * speed * 1.45)).r;
	float f = clamp(f1 * 0.75 + f2 * 0.65 + 0.12, 0.0, 1.0);
	float edge = smoothstep(0.0, 0.16, uv.x) * (1.0 - smoothstep(0.84, 1.0, uv.x));
	ALBEDO = mix(vec3(0.36, 0.62, 0.68), vec3(0.97, 0.99, 1.0), smoothstep(0.2, 0.8, f));
	ROUGHNESS = 0.15;
	SPECULAR = 0.6;
	EMISSION = vec3(0.07) * f;
	ALPHA = edge * clamp(0.45 + f * 0.65, 0.0, 0.95) * COLOR.a;
}
