// Folhas dos coqueiros, moitas, capim e flores: recorte pelo alfa, os dois lados, balanço do vento.
// COLOR.r = quanto aquele ponto balança (0 no pé, 1 na ponta); COLOR.g = tom (escurece/clareia um pouco);
// COLOR.b = folha seca (marrom). INSTANCE_CUSTOM.r (flores): qual flor do atlas 2 x 2 (0..3).
// "fade_far" > 0: a planta encolhe e some chegando nessa distância (capim e flores de longe nem aparecem).
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, world_vertex_coords;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float sway = 0.12;
uniform float freq = 1.6;
uniform bool atlas = false;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 dry : source_color = vec3(0.66, 0.5, 0.3);
uniform float fade_far = 0.0;
uniform float cut = 0.42;
uniform float up_bias = 0.3;
uniform float back = 0.22;
varying float shade;
varying float dryw;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float ph = dot(o.xz + VERTEX.xz * 0.15, vec2(0.21, 0.17));
	float w = sin(TIME * freq + ph) * 0.65 + sin(TIME * freq * 1.9 + ph * 1.7) * 0.35;
	float k = COLOR.r * COLOR.r * sway;
	VERTEX += vec3(w, -abs(w) * 0.25, w * 0.55) * k;
	if (fade_far > 0.0) {
		float d = distance(o, CAMERA_POSITION_WORLD);
		VERTEX = mix(o, VERTEX, 1.0 - smoothstep(fade_far * 0.72, fade_far, d));
	}
	shade = mix(0.8, 1.12, COLOR.g) * (1.0 + INSTANCE_CUSTOM.g);
	dryw = max(COLOR.b, INSTANCE_CUSTOM.b);
	if (atlas) {
		float c = floor(INSTANCE_CUSTOM.r + 0.5);
		UV = UV * 0.5 + vec2(mod(c, 2.0), floor(c / 2.0)) * 0.5;
	}
}
void fragment() {
	vec4 c = texture(tex, UV, -0.6);
	if (c.a < cut) {
		discard;
	}
	vec3 col = c.rgb * tint * shade;
	col = mix(col, dot(c.rgb, vec3(0.33)) * dry * 1.7, dryw);
	ALBEDO = col;
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.2, 0.25, 0.1) * back * (1.0 - dryw) * 4.0;
	vec3 nrm = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(nrm, up, up_bias));
}
