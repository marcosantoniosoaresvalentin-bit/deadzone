// Chama (fogueira e tochas): placa que sempre olha para a câmera, labaredas subindo feitas com o ruído da
// espuma, núcleo amarelo e pontas alaranjadas. UV.y = 0 em cima, 1 embaixo.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, shadows_disabled, fog_disabled;
uniform sampler2D t_noise : filter_linear_mipmap, repeat_enable;
uniform float speed = 1.0;
uniform float power = 1.4;
void vertex() {
	// olha para a câmera girando só em volta do eixo vertical
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - o;
	to_cam.y = 0.0;
	vec3 fwd = normalize(to_cam + vec3(0.0001));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 wv = o + right * VERTEX.x * sx + vec3(0.0, 1.0, 0.0) * VERTEX.y * sy;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wv, 1.0);
}
void fragment() {
	vec2 uv = UV;
	float t = TIME * speed;
	float up = 1.0 - uv.y;
	float n1 = texture(t_noise, vec2(uv.x * 0.9 + 0.13 * sin(t * 1.7), uv.y * 0.7 + t * 0.9)).r;
	float n2 = texture(t_noise, vec2(uv.x * 1.7 - 0.31, uv.y * 1.3 + t * 1.6)).r;
	float shape = 1.0 - smoothstep(0.0, 0.5, abs(uv.x - 0.5) * (1.0 + up * 2.4));
	float f = shape * (1.0 - up * 0.95) + (n1 * 0.7 + n2 * 0.5 - 0.35) * (0.4 + up * 0.8);
	f = clamp(f * smoothstep(0.0, 0.12, uv.y) * (1.0 - smoothstep(0.75, 1.0, up)), 0.0, 1.0);
	float core = smoothstep(0.55, 0.95, f);
	vec3 c = mix(vec3(0.85, 0.22, 0.03), vec3(1.0, 0.62, 0.15), smoothstep(0.2, 0.6, f));
	c = mix(c, vec3(1.0, 0.92, 0.62), core);
	// de dia a chama somada some no fundo claro: aqui ela cobre o fundo (laranja de verdade) e o núcleo brilha
	ALBEDO = c * (0.9 + 0.5 * core) * power * 0.72;
	ALPHA = smoothstep(0.06, 0.42, f) * 0.92;
}
