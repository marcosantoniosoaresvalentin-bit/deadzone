// Pedras e rochedos da ilha: rocha projetada dos três lados no espaço do mundo (nenhuma pedra fica igual à
// outra), musgo/grama em cima das faces viradas para o céu e rocha molhada e escura perto da linha d'água.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D t_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D n_rock : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_moss : source_color, filter_linear_mipmap, repeat_enable;
uniform float k = 0.2;
uniform float moss = 0.75;
uniform vec3 tint : source_color = vec3(1.0);
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 n0 = normalize(wn);
	vec3 an = pow(abs(n0), vec3(4.0));
	an /= (an.x + an.y + an.z);
	vec2 ux = wp.zy * k;
	vec2 uy = wp.xz * k;
	vec2 uz = wp.xy * k;
	vec3 col = texture(t_rock, ux).rgb * an.x + texture(t_rock, uy).rgb * an.y + texture(t_rock, uz).rgb * an.z;
	vec2 tx = texture(n_rock, ux).rg * 2.0 - 1.0;
	vec2 ty = texture(n_rock, uy).rg * 2.0 - 1.0;
	vec2 tz = texture(n_rock, uz).rg * 2.0 - 1.0;
	vec3 nw = normalize(n0 + vec3(0.0, tx.y, tx.x) * an.x + vec3(ty.x, 0.0, -ty.y) * an.y + vec3(tz.x, tz.y, 0.0) * an.z);
	col *= tint;
	// musgo em cima
	float m = 0.0;
	if (moss > 0.0 && nw.y > 0.45) {
		vec3 mc = texture(t_moss, wp.xz * 0.3).rgb;
		float nn = dot(col, vec3(0.33));
		m = smoothstep(0.55, 0.85, nw.y + (nn - 0.45) * 0.9) * moss * smoothstep(0.6, 1.4, wp.y);
		col = mix(col, mc * 0.85, m);
	}
	// molhada perto da água
	float wet = 1.0 - smoothstep(0.05, 0.9, wp.y);
	col *= mix(1.0, 0.55, wet);
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ROUGHNESS = mix(0.86, 0.3, wet) + m * 0.08;
	SPECULAR = mix(0.3, 0.55, wet);
}
