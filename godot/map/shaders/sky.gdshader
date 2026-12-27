// Céu do jogo: degradê da atmosfera, sol com brilho e nuvens.
// "nuvens" escolhe o detalhe conforme a qualidade (scripts/graficos.gd NUVENS): 0 = sem nuvens (Baixa), 1 = nuvens
// simples (Média), 2 = nuvens com várias camadas de detalhe, sombra embaixo e borda iluminada pelo sol (Alta),
// 3 = nuvens com forma (domínio torcido), luz medida na direção do sol, névoa clara no horizonte e brilho do sol em
// duas camadas (Ultra), 4 = o mesmo com mais um passo de luz e fiapos altos (cirros) (Extrema).
// Não usa TIME: assim o céu não precisa ser recalculado a cada quadro (a luz ambiente vem dele). O que os níveis
// mudam fica fora do passe da luz ambiente (AT_CUBEMAP_PASS): a luz da cena é a mesma em todos os níveis.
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
		if (nuvens >= 3 && !AT_CUBEMAP_PASS) {
			// Ultra/Extrema: faixa de névoa clara no horizonte, horizonte mais quente do lado do sol e o brilho do sol
			// em duas camadas (halo largo + coroa apertada)
			float haze = exp(-d.y * 16.0);
			col = mix(col, horizon_color * 1.06 + vec3(0.025), haze * 0.55);
			col += vec3(1.0, 0.84, 0.6) * pow(sun_dot, 7.0) * 0.2;
			col += vec3(1.0, 0.92, 0.76) * pow(sun_dot, 160.0) * 0.85;
			col += vec3(0.3, 0.18, 0.05) * pow(sun_dot, 3.0) * haze * 0.7;
		} else {
			// céu mais claro e quente perto do sol
			col += vec3(1.0, 0.85, 0.6) * pow(sun_dot, 6.0) * 0.18;
			col += vec3(1.0, 0.9, 0.7) * pow(sun_dot, 64.0) * 0.5;
		}
		// a luz ambiente (passada do cubemap) usa o céu sem nuvens: senão a cena toda fica esbranquiçada
		if (nuvens >= 3 && !AT_CUBEMAP_PASS) {
			vec2 uv = d.xz / (d.y + 0.08) * 0.11 + vento;
			// domínio torcido: as nuvens ganham forma (bolos e fiapos) em vez de manchas de ruído
			vec2 q = vec2(fbm(uv * 0.5 + vec2(1.7, 9.2), 3), fbm(uv * 0.5 + vec2(8.3, 2.8), 3));
			vec2 uw = uv + (q - 0.5) * 0.4;
			float n = fbm(uw, 6);
			float cov = cobertura + (texture(noise, uv * 0.13 + vec2(0.5)).r - 0.5) * 0.5;
			float lo = 1.0 - cov;
			float dens = smoothstep(lo, lo + 0.22, n);
			dens *= smoothstep(0.0, 0.16, d.y);
			// luz: espessura medida em passos na direção do sol (2 na Ultra, 3 na Extrema) e borda fina mais escura
			vec2 ts = normalize(sd.xz + vec2(0.0001)) * 0.018;
			int passos = nuvens >= 4 ? 3 : 2;
			float od = 0.0;
			for (int i = 1; i <= 3; i++) {
				if (i > passos) break;
				od += smoothstep(lo, lo + 0.22, fbm(uw + ts * float(i), 4));
			}
			od *= 3.0 / float(passos);
			float beer = exp(-od * 0.85);
			float po = 1.0 - exp(-dens * 3.0);
			float l = clamp(beer * mix(1.0, po, 0.45) * 1.2, 0.0, 1.0);
			vec3 lit = vec3(1.0, 0.98, 0.95);
			vec3 shade = mix(horizon_color, vec3(0.48, 0.54, 0.64), 0.65);
			vec3 cc = mix(shade, lit, l);
			cc += vec3(1.0, 0.85, 0.6) * pow(sun_dot, 10.0) * (1.0 - dens) * 1.1;
			if (nuvens >= 4) {
				// cirros: fiapos altos, finos e espaçados (esticados num sentido). Fracos: largos e fortes viravam um véu
				// leitoso que apagava o azul
				vec2 u2 = d.xz / (d.y + 0.03) * 0.1 + vento * 0.5;
				float ci = texture(noise, vec2(u2.x * 0.3, u2.y * 3.0)).r * texture(noise, u2 * 1.7 + 0.3).r;
				float cid = smoothstep(0.45, 0.66, ci) * 0.2 * smoothstep(0.04, 0.3, d.y) * (1.0 - dens);
				col = mix(col, vec3(1.0, 0.99, 0.97), cid);
			}
			col = mix(col, cc, dens * 0.96);
			cover = dens;
		} else if (nuvens > 0 && !AT_CUBEMAP_PASS) {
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
