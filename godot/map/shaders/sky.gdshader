// Céu do jogo: degradê da atmosfera, sol com brilho e nuvens.
// "nuvens" escolhe o detalhe conforme a qualidade: 0 = sem nuvens (Baixa), 1 = nuvens simples (Média),
// 2 = nuvens com várias camadas de detalhe, sombra embaixo e borda iluminada pelo sol (Alta).
// Não usa TIME: assim o céu não precisa ser recalculado a cada quadro (a luz ambiente vem dele).
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.24, 0.45, 0.8);
uniform vec3 horizon_color : source_color = vec3(0.7, 0.8, 0.9);
uniform vec3 ground_horizon : source_color = vec3(0.62, 0.74, 0.84);
uniform vec3 ground_bottom : source_color = vec3(0.11, 0.3, 0.45);
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform int nuvens = 2;
uniform float cobertura = 0.44;   // quanto do céu fica coberto
uniform vec2 vento = vec2(0.0);  // desloca as nuvens (o jogo muda devagar)

float fbm(vec2 p, int oct) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 6; i++) {
		if (i >= oct) break;
		v += a * texture(noise, p).r;
		p = p * 2.03 + vec2(0.37, 0.71);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	vec3 sd = LIGHT0_DIRECTION;
	float sun_dot = max(dot(d, sd), 0.0);
	vec3 col;
	float cover = 0.0;
	if (d.y >= 0.0) {
		float h = pow(1.0 - d.y, 4.0);
		col = mix(top_color, horizon_color, h);
		// céu mais claro e quente perto do sol
		col += vec3(1.0, 0.85, 0.6) * pow(sun_dot, 6.0) * 0.18;
		col += vec3(1.0, 0.9, 0.7) * pow(sun_dot, 64.0) * 0.5;
		// a luz ambiente (passada do cubemap) usa o céu sem nuvens: senão a cena toda fica esbranquiçada
		if (nuvens > 0 && !AT_CUBEMAP_PASS) {
			// projeta a direção num "teto" de nuvens
			vec2 uv = d.xz / (d.y + 0.08) * 0.11 + vento;
			int oct = nuvens >= 2 ? 6 : 3;
			float n = fbm(uv, oct);
			// a cobertura muda devagar pelo céu (partes mais abertas e partes mais fechadas)
			float cov = cobertura + (texture(noise, uv * 0.13 + vec2(0.5)).r - 0.5) * 0.5;
			float dens = smoothstep(1.0 - cov, 1.0 - cov + 0.28, n);
			// some perto do horizonte (as nuvens de longe viram névoa)
			dens *= smoothstep(0.0, 0.18, d.y);
			vec3 lit = vec3(1.0, 0.98, 0.95);
			vec3 shade = mix(horizon_color, vec3(0.55, 0.6, 0.68), 0.6);
			float l = 0.75;
			if (nuvens >= 2) {
				// mede a espessura um pouco na direção do sol: grossa = barriga cinza, fina = borda clara
				vec2 to_sun = normalize(sd.xz + vec2(0.0001)) * 0.02;
				float n2 = fbm(uv + to_sun, 4);
				l = clamp(0.55 + (n - n2) * 4.0, 0.0, 1.0);
				l = mix(l, 1.0, 1.0 - dens);
				// borda brilhando quando a nuvem está na frente do sol
				lit += vec3(1.0, 0.85, 0.6) * pow(sun_dot, 12.0) * (1.0 - dens) * 0.8;
			}
			vec3 cc = mix(shade, lit, l);
			col = mix(col, cc, dens * 0.95);
			cover = dens;
		}
		// disco do sol (escondido pelas nuvens mais grossas fica só o brilho)
		col += vec3(1.0, 0.95, 0.85) * smoothstep(0.9994, 0.9998, sun_dot) * 6.0 * (1.0 - cover);
	} else {
		float g = clamp(-d.y / 0.08, 0.0, 1.0);
		col = mix(ground_horizon, ground_bottom, g);
	}
	COLOR = col;
}
