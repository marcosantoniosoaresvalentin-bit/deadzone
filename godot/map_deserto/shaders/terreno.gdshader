// Terreno do Cânion Rubro (deserto): mistura chão seco / areia / rocha / barro rachado pelo peso de cada vértice
// (COLOR = pesos), a terra batida das estradas de terra e da vila (UV2.x) e o escurecido úmido em volta do lago do
// oásis (UV2.y). Rocha nas 3 direções (paredes do cânion sem esticar) tingida pelas camadas coloridas da pedra, lidas
// pela altura. Texturas em coordenadas do mundo (tools/deserto/texturas.py).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D t_seco : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_areia : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_rocha : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_barro : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_terra : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_camadas : source_color, filter_linear, repeat_enable;
uniform bool lite = false;     // qualidade Baixa: 1 leitura por solo
uniform bool hi = false;       // qualidade Alta: grão fino extra perto da câmera
varying vec3 wp;
varying vec3 wn;
varying vec2 ex;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ex = UV2;
	// 1 passo do buffer de profundidade para trás: asfalto, trilhos e pisos que encostam no chão ficam sempre na
	// frente (sem piscar). A imagem não muda, só a profundidade.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (PROJECTION_MATRIX[3][3] < 0.5) {
		float n = abs(PROJECTION_MATRIX[3][2]) / (abs(PROJECTION_MATRIX[2][2]) + 1.0);
		v.xyz *= 1.0 + min(max(-v.z, 0.001) / (max(n, 0.001) * 16777216.0), 0.02);
	}
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	vec2 p = wp.xz;
	// variação grande (manchas de 60-120 m): o chão não fica repetido visto do avião
	float mn = sin(p.x * 0.013 + sin(p.y * 0.011) * 1.7) * 0.5 + sin(p.y * 0.017 + sin(p.x * 0.009) * 2.0) * 0.5;
	vec3 seco, areia, rocha, barro, terra;
	float nz = 0.0;
	if (lite) {
		seco = texture(t_seco, p * 0.10).rgb;
		areia = texture(t_areia, p * 0.08).rgb;
		rocha = texture(t_rocha, p * 0.05).rgb;
		barro = texture(t_barro, p * 0.07).rgb * 0.85;
		terra = texture(t_terra, p * 0.12).rgb;
	} else {
		vec3 s1 = texture(t_seco, p * 0.10).rgb;
		seco = mix(s1, texture(t_seco, p * 0.031 + vec2(0.37, 0.11)).rgb, 0.4);
		areia = mix(texture(t_areia, p * 0.08).rgb, texture(t_areia, p * 0.027 + vec2(0.6, 0.2)).rgb, 0.35);
		vec3 an = abs(wn);
		an = an * an * an * an;
		an /= (an.x + an.y + an.z);
		rocha = texture(t_rocha, wp.zy * 0.05).rgb * an.x + texture(t_rocha, wp.xy * 0.05).rgb * an.z + texture(t_rocha, p * 0.05).rgb * an.y;
		barro = texture(t_barro, p * 0.07).rgb * 0.85;    // chão de argila clara: sem estourar no sol
		terra = mix(texture(t_terra, p * 0.12).rgb, texture(t_terra, p * 0.041 + vec2(0.3, 0.5)).rgb, 0.35);
		nz = texture(t_seco, p * 0.0131).r - 0.3;
		if (hi) {
			// perto da câmera: grão miúdo por cima (o chão não fica borrado de perto)
			float fade = 1.0 - smoothstep(8.0, 40.0, distance(wp, CAMERA_POSITION_WORLD));
			if (fade > 0.0) {
				float d1 = dot(texture(t_seco, p * 0.43 + vec2(0.13, 0.71)).rgb, vec3(0.33));
				seco *= mix(1.0, clamp(d1 / (dot(s1, vec3(0.33)) + 0.02), 0.6, 1.5), fade * 0.4);
				float d2 = dot(texture(t_areia, p * 0.39 + vec2(0.5, 0.2)).rgb, vec3(0.33));
				areia *= mix(1.0, clamp(d2 / (dot(areia, vec3(0.33)) + 0.02), 0.7, 1.4), fade * 0.35);
			}
		}
	}
	// camadas da pedra: faixa pela altura, levemente ondulada (as paredes do cânion ficam listradas)
	float vb = wp.y * 0.0125 + mn * 0.01 + sin(p.x * 0.047 + p.y * 0.029) * 0.004;
	vec3 tinta = clamp(texture(t_camadas, vec2(0.5, vb)).rgb / vec3(0.561, 0.224, 0.096), vec3(0.45), vec3(1.7));
	rocha *= mix(vec3(1.0), tinta, 0.3 + 0.3 * (1.0 - abs(wn.y)));
	vec4 w = COLOR;
	w.y = clamp(w.y + nz * 0.6 * w.y * (1.0 - w.y) * 4.0, 0.0, 1.0);
	w.z = clamp(w.z + nz * 0.5 * w.z * (1.0 - w.z) * 4.0, 0.0, 1.0);
	w /= max(0.001, w.x + w.y + w.z + w.w);
	vec3 col = seco * w.x + areia * w.y + rocha * w.z + barro * w.w;
	// terra batida (estradas de terra, beira do asfalto, ruas da vila)
	float tb = clamp(ex.x + nz * 0.35 * ex.x * (1.0 - ex.x) * 4.0, 0.0, 1.0);
	col = mix(col, terra, tb);
	// úmido em volta do lago
	col = mix(col, col * vec3(0.6, 0.6, 0.5), ex.y * 0.75);
	col *= 1.0 + mn * 0.05;
	ALBEDO = col;
	ROUGHNESS = 0.96;
	// sem reflexo do céu: em ângulo rasante o chão claro virava um espelho azulado
	SPECULAR = 0.0;
}
