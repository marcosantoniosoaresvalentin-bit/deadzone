// Terreno do Deadzone: mistura grama / terra / rocha / areia pelo peso de cada vértice (COLOR = pesos),
// texturas em coordenadas do mundo, fundo do mar escurecendo e espuma na beira (igual ao jogo antigo).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D t_grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_dirt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_sand : source_color, filter_linear_mipmap, repeat_enable;
uniform bool lite = false;     // qualidade Baixa: 4 leituras de textura por pixel em vez de 10
uniform bool hi = false;       // qualidade Alta: detalhe fino extra no chão perto da câmera
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// 1 passo do buffer de profundidade para trás: estrada, calçada e piso que encostam no chão ficam
	// sempre na frente (sem piscar). A imagem não muda, só a profundidade (camada.gdshaderinc).
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (PROJECTION_MATRIX[3][3] < 0.5) {
		float n = abs(PROJECTION_MATRIX[3][2]) / (abs(PROJECTION_MATRIX[2][2]) + 1.0);
		v.xyz *= 1.0 + min(max(-v.z, 0.001) / (max(n, 0.001) * 16777216.0), 0.02);
	}
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	// fundo do mar abaixo de 11 m: as contas de baixo dão exatamente este azul (o escurecimento do fundo chega a 100% e
	// a espuma a 0); sai direto, sem as 10 leituras de textura (o fundo aparece por baixo do mar do avião e da costa)
	if (wp.y < -11.0) {
		ALBEDO = vec3(0.051, 0.208, 0.314);
		ROUGHNESS = 0.97;
	} else {
	vec2 p = wp.xz;
	float mn = sin(p.x * 0.021 + sin(p.y * 0.017) * 1.7) * 0.5 + sin(p.y * 0.026 + sin(p.x * 0.013) * 2.0) * 0.5;
	vec3 grass, dirt, sand, rock;
	float nz = 0.0;
	if (lite) {
		grass = texture(t_grass, p * 0.10).rgb * mix(vec3(0.98, 0.92, 0.7), vec3(0.72, 0.84, 0.66), 0.5 + 0.5 * mn);
		dirt = texture(t_dirt, p * 0.11).rgb;
		sand = texture(t_sand, p * 0.09).rgb * 0.86;
		rock = texture(t_rock, p * 0.06).rgb * 0.78;
	} else {
		vec3 g1 = texture(t_grass, p * 0.10).rgb, g2 = texture(t_grass, p * 0.031 + vec2(0.37, 0.11)).rgb;
		grass = mix(g1, g2, 0.5 + 0.25 * mn) * mix(vec3(0.98, 0.92, 0.7), vec3(0.72, 0.84, 0.66), 0.5 + 0.5 * mn);
		dirt = mix(texture(t_dirt, p * 0.11).rgb, texture(t_dirt, p * 0.037 + 0.3).rgb, 0.4);
		sand = mix(texture(t_sand, p * 0.09).rgb, texture(t_sand, p * 0.029 + 0.6).rgb, 0.35) * 0.86;
		vec3 an = abs(wn); an /= (an.x + an.y + an.z);
		rock = (texture(t_rock, wp.zy * 0.06).rgb * an.x + texture(t_rock, wp.xy * 0.06).rgb * an.z + texture(t_rock, p * 0.06).rgb * an.y) * 0.78;
		nz = texture(t_dirt, p * 0.017).r - 0.4;
		if (hi) {
			// perto da câmera: grão miúdo da grama e da terra por cima (o chão não fica borrado de perto)
			float fade = 1.0 - smoothstep(8.0, 40.0, distance(wp, CAMERA_POSITION_WORLD));
			if (fade > 0.0) {
				float d1 = dot(texture(t_grass, p * 0.43 + vec2(0.13, 0.71)).rgb, vec3(0.33));
				float l1 = dot(g1, vec3(0.33)) + 0.02;
				grass *= mix(1.0, clamp(d1 / l1, 0.6, 1.5), fade * 0.45);
				float d2 = dot(texture(t_dirt, p * 0.47 + vec2(0.5, 0.2)).rgb, vec3(0.33));
				dirt *= mix(1.0, clamp(d2 / (dot(dirt, vec3(0.33)) + 0.02), 0.6, 1.5), fade * 0.4);
			}
		}
	}
	float gl = dot(grass, vec3(0.33));
	grass = mix(vec3(gl), grass, hi ? 0.86 : 0.82);   // (0,95 na Alta deixava a grama verde neon)
	vec4 w = COLOR;
	w.y = clamp(w.y + nz * 0.6 * w.y * (1.0 - w.y) * 4.0, 0.0, 1.0);
	w.z = clamp(w.z + nz * 0.5 * w.z * (1.0 - w.z) * 4.0, 0.0, 1.0);
	w /= max(0.001, w.x + w.y + w.z + w.w);
	float wet = 1.0 - smoothstep(0.15, 0.9, wp.y);
	sand *= mix(1.0, 0.62, wet);
	vec3 col = grass * w.x + dirt * w.y + rock * w.z + sand * w.w;
	col = mix(col, col * vec3(0.55, 0.7, 0.72), 1.0 - smoothstep(-2.5, 0.0, wp.y));
	col = mix(col, vec3(0.051, 0.208, 0.314), smoothstep(-1.5, -11.0, wp.y));
	col = mix(col, vec3(0.93, 0.95, 0.95), 0.45 * smoothstep(0.22, 0.02, abs(wp.y - 0.12)));
	ALBEDO = col;
	ROUGHNESS = 0.97;
	}
}
