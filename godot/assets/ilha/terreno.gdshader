// Ilha de espera: chão de areia, grama, rocha e terra batida. COLOR = peso de cada um (r areia, g grama,
// b rocha, a terra). Texturas em metros do mundo; a rocha é projetada dos três lados (paredões não esticam).
// A mistura segue o "relevo" de cada textura (a grama aparece entre os grãos de areia, a terra entre as
// pedrinhas) e só lê a textura que aparece ali (no celular cada leitura custa). Areia perto da água fica
// molhada (mais escura e brilhando).
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D t_sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n_sand : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n_grass : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n_rock : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n_dirt : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float k_sand = 0.25;
uniform float k_grass = 0.34;
uniform float k_rock = 0.16;
uniform float k_dirt = 0.33;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 p = wp.xz;
	vec3 n0 = normalize(wn);
	// variação grande de tom (quebra a repetição da textura)
	float mv = sin(p.x * 0.043 + sin(p.y * 0.031) * 2.1) * 0.5 + sin(p.y * 0.052 + sin(p.x * 0.027) * 1.7) * 0.5;
	mv = mv * 0.7 + sin(p.x * 0.11 + p.y * 0.07 + sin(p.y * 0.09) * 1.3) * 0.3;
	vec4 w = COLOR;
	// paredões e barrancos íngremes são sempre rocha (areia/grama esticadas na parede viram listras)
	// (usa também a normal da própria face: na quina da parede a normal suavizada ainda aponta para cima)
	vec3 fn = normalize(cross(dFdx(wp), dFdy(wp)));
	float up = min(n0.y, abs(fn.y));
	w = mix(w, vec4(0.0, 0.0, 1.0, 0.0), 1.0 - smoothstep(0.42, 0.7, up));
	vec3 cs = vec3(0.8, 0.72, 0.55);
	vec3 cg = vec3(0.3, 0.42, 0.15);
	vec3 cr = vec3(0.45, 0.43, 0.4);
	vec3 cd = vec3(0.4, 0.3, 0.2);
	vec2 ns = vec2(0.0);
	vec2 ng = vec2(0.0);
	vec2 nd = vec2(0.0);
	vec3 nr = vec3(0.0);
	// duas escalas da mesma textura misturadas: a repetição some
	if (w.r > 0.003) {
		cs = mix(texture(t_sand, p * k_sand).rgb, texture(t_sand, p * k_sand * 0.31 + vec2(0.41, 0.17)).rgb, 0.4) * 0.9;
		ns = texture(n_sand, p * k_sand).rg * 2.0 - 1.0;
	}
	if (w.g > 0.003) {
		vec3 g1 = texture(t_grass, p * k_grass).rgb;
		vec3 g2 = texture(t_grass, p * k_grass * 0.27 + vec2(0.37, 0.71)).rgb;
		cg = mix(g1, g2, 0.45);
		float gl = dot(cg, vec3(0.33));
		cg = mix(vec3(gl), cg, 0.82) * vec3(0.96, 0.95, 0.82);
		ng = texture(n_grass, p * k_grass).rg * 2.0 - 1.0;
	}
	if (w.a > 0.003) {
		cd = texture(t_dirt, p * k_dirt).rgb;
		nd = texture(n_dirt, p * k_dirt).rg * 2.0 - 1.0;
	}
	if (w.b > 0.003) {
		vec3 an = pow(abs(n0), vec3(4.0));
		an /= (an.x + an.y + an.z);
		vec2 ux = wp.zy * k_rock;
		vec2 uy = p * k_rock;
		vec2 uz = wp.xy * k_rock;
		cr = (texture(t_rock, ux).rgb * an.x + texture(t_rock, uy).rgb * an.y + texture(t_rock, uz).rgb * an.z) * vec3(0.72, 0.68, 0.62);
		vec2 tx = texture(n_rock, ux).rg * 2.0 - 1.0;
		vec2 ty = texture(n_rock, uy).rg * 2.0 - 1.0;
		vec2 tz = texture(n_rock, uz).rg * 2.0 - 1.0;
		nr = vec3(0.0, tx.y, tx.x) * an.x + vec3(ty.x, 0.0, -ty.y) * an.y + vec3(tz.x, tz.y, 0.0) * an.z;
	}
	// mistura pelo relevo: cada camada "sobe" onde a textura dela é mais clara
	vec4 hgt = vec4(dot(cs, vec3(0.33)), dot(cg, vec3(0.33)) * 1.3, dot(cr, vec3(0.33)), dot(cd, vec3(0.33)));
	vec4 b = w * (hgt + 0.35);
	b = max(b - (max(max(b.r, b.g), max(b.b, b.a)) - 0.22), vec4(0.0));
	b /= max(b.r + b.g + b.b + b.a, 0.0001);
	cg *= mix(vec3(1.1, 0.98, 0.76), vec3(0.8, 0.98, 0.9), 0.5 + 0.5 * mv);
	cs *= 1.0 + mv * 0.04;
	// areia molhada na beira da água
	float wet = (1.0 - smoothstep(0.12, 0.75, wp.y)) * b.r;
	cs *= mix(1.0, 0.68, wet);
	vec3 col = cs * b.r + cg * b.g + cr * b.b + cd * b.a;
	ALBEDO = col;
	// relevo no espaço do mundo (chão: textura u = +x, "para cima" da imagem = -z)
	vec2 ngr = ns * (b.r * 0.75) + ng * (b.g * 0.6) + nd * (b.a * 0.85);
	vec3 nw = normalize(n0 + vec3(ngr.x, 0.0, -ngr.y) + nr * b.b);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ROUGHNESS = mix(0.93, 0.35, wet) - b.b * 0.08;
	SPECULAR = mix(0.25, 0.5, wet);
}
