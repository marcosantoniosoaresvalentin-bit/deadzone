// Mar e lagoa da ilha de espera (água opaca: barato no celular). A profundidade de cada ponto vem de um mapa
// feito junto com o terreno (R = fundura, G = fundo de pedra): no raso aparece a areia do fundo, torta pelas
// ondinhas e com os desenhos de luz do sol (cáusticas), indo para o turquesa e depois o azul fundo; espuma
// na beira (e em volta das pedras) com ondas chegando; brilho do sol e reflexo do céu de longe; espuma e
// ondinhas onde a cachoeira cai. Vista de baixo (mergulhando) é a superfície escura.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
uniform sampler2D n_wave : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_foam : filter_linear_mipmap, repeat_enable;
uniform sampler2D t_sand : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_caus : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform vec3 c_shallow : source_color = vec3(0.22, 0.80, 0.78);
uniform vec3 c_mid : source_color = vec3(0.04, 0.55, 0.66);
uniform vec3 c_deep : source_color = vec3(0.02, 0.22, 0.42);
uniform vec3 c_sky : source_color = vec3(0.72, 0.84, 0.95);
uniform vec3 c_rock : source_color = vec3(0.34, 0.33, 0.30);
uniform float half_size = 128.0;
uniform float max_depth = 8.0;
uniform vec4 fall = vec4(0.0, 0.0, 0.0, 0.0);
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wp.xz;
	float t = TIME;
	vec2 uvm = p / (2.0 * half_size) + 0.5;
	vec2 dm = vec2(1.0, 0.0);
	if (uvm.x > 0.002 && uvm.y > 0.002 && uvm.x < 0.998 && uvm.y < 0.998) {
		dm = texture(depth_map, uvm).rg;
	}
	float depth = dm.r * max_depth;
	vec2 n1 = texture(n_wave, p * 0.045 + vec2(t * 0.011, t * 0.007)).rg * 2.0 - 1.0;
	vec2 n2 = texture(n_wave, p * 0.13 - vec2(t * 0.016, -t * 0.012)).rg * 2.0 - 1.0;
	vec2 nxy = (n1 + n2) * 0.5;
	float fd = 99.0;
	if (fall.w > 0.0) {
		fd = distance(p, fall.xz) / fall.w;
		// ondinhas saindo de onde a água cai
		nxy += vec2(sin(fd * 9.0 - t * 7.0)) * 0.35 * (1.0 - smoothstep(0.3, 2.2, fd)) * normalize(p - fall.xz + 0.001);
	}
	vec3 col;
	float k2 = smoothstep(1.4, 7.5, depth);
	if (depth < 6.0) {
		// o fundo visto através da água
		vec2 bp = p + nxy * min(depth, 3.0) * 0.16;
		vec3 bottom = mix(texture(t_sand, bp * 0.25).rgb, c_rock, dm.g);
		float ca = texture(t_caus, bp * 0.17 + vec2(t * 0.021, t * 0.013)).r;
		ca = min(ca, texture(t_caus, bp * 0.21 - vec2(t * 0.017, -t * 0.019)).r);
		bottom *= 0.82 + ca * 1.5 * exp(-depth * 0.35);
		float k1 = smoothstep(0.0, 1.8, depth);
		vec3 water = mix(c_shallow, c_mid, smoothstep(0.8, 4.5, depth));
		water = mix(water, c_deep, k2);
		col = mix(bottom * vec3(0.78, 0.95, 0.93), water * (0.8 + 0.4 * dot(bottom, vec3(0.33))), k1 * 0.82 + k2 * 0.18);
	} else {
		col = c_deep;
	}
	// espuma: na beira, em volta das pedras e em faixas de onda chegando
	float fo = texture(t_foam, p * 0.11 + vec2(t * 0.02, t * 0.012)).r;
	float fo2 = texture(t_foam, p * 0.27 - vec2(t * 0.028, 0.0)).r;
	float shore = 1.0 - smoothstep(0.0, 0.42, depth);
	float wave = pow(0.5 + 0.5 * sin(t * 1.15 + depth * 5.0 + fo2 * 1.5), 7.0) * (1.0 - smoothstep(0.25, 1.5, depth));
	float foam = clamp(shore * 1.3 + wave, 0.0, 1.0) * smoothstep(0.25, 0.7, fo * 0.65 + fo2 * 0.55 + shore * 0.3);
	if (fall.w > 0.0) {
		foam = max(foam, (1.0 - smoothstep(0.2, 1.6, fd)) * smoothstep(0.15, 0.6, fo + fo2 * 0.6));
	}
	// reflexo do céu (mais forte olhando de longe, rasante)
	vec3 nv = normalize(NORMAL + (TANGENT * nxy.x + BINORMAL * nxy.y) * 0.35);
	float fres = pow(1.0 - clamp(dot(nv, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(col * (1.0 - fres * 0.75), vec3(0.95, 0.97, 1.0), foam);
	EMISSION = c_sky * fres * 0.38 * (1.0 - foam);
	NORMAL_MAP = vec3(nxy * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = mix(0.25, 0.75, smoothstep(0.2, 3.0, depth)) * (1.0 - foam);
	ROUGHNESS = mix(0.06, 0.6, foam);
	SPECULAR = 0.6;
	if (!FRONT_FACING) {
		ALBEDO = c_deep * 0.5;
		EMISSION = vec3(0.02, 0.14, 0.18);
		NORMAL = -NORMAL;
		NORMAL_MAP_DEPTH = 0.2;
	}
}
