shader_type spatial;
// Pop Art (raro): o helicóptero vira uma página de história em quadrinhos, sem letras. Bico ciano, cabine amarela e
// cone de cauda vermelho, separados por contornos pretos grossos inclinados; retícula de pontos em cada cor
// crescendo para baixo como sombra de quadrinho; explosão de quadrinho atrás das janelas, linhas de velocidade no
// cone de cauda (heli_pop_lado.png, tools/make_heli_lote3.py), deriva amarela e contorno preto na silhueta.
#include "res://assets/vehicles/skins/heli_base.gdshaderinc"
uniform sampler2D lado : source_color, filter_linear_mipmap, repeat_disable;

const vec3 PRETO = vec3(0.004);
const vec3 BRANCO = vec3(0.92, 0.91, 0.86);
const vec3 AMARELO = vec3(1.0, 0.70, 0.012);
const vec3 VERMELHO = vec3(0.84, 0.012, 0.09);
const vec3 CIANO = vec3(0.0, 0.39, 0.82);
const vec3 AZUL_PONTO = vec3(0.0, 0.06, 0.32);
const vec3 LARANJA_PONTO = vec3(0.9, 0.08, 0.02);

// retícula: pontos redondos numa grade a 45°, raio r (fração da célula); some em média de longe
float pontos(vec2 q, float cel, float r) {
	vec2 g = vec2(q.x + q.y, q.x - q.y) * 0.7071 / cel;
	vec2 f = fract(g) - 0.5;
	float d = length(f);
	float fw = max(fwidth(d), 1e-4);
	float a = 1.0 - smoothstep(r - fw, r + fw, d);
	// de longe (célula menor que ~2 px) vira a cor média, sem chuvisco
	float media = clamp(3.1416 * r * r, 0.0, 1.0);
	return mix(a, media, smoothstep(0.25, 0.6, fw));
}

void fragment() {
	vec3 t = texture(base_tex, UV).rgb;
	float ax = abs(P.x);
	vec3 col = AMARELO;
	float met = 0.0;
	float rou = 0.5;
	// plano da retícula pelo eixo mais de frente para a superfície
	vec3 an = abs(N);
	vec2 q = an.x > max(an.y, an.z) ? P.zy : (an.y > an.z ? P.xz : P.xy);
	float sombra_q = smoothstep(2.7, 0.6, P.y);       // pontos maiores embaixo
	if (part > 1.5) {
		// rotor de cauda: pás pretas com a ponta ciano
		col = mix(PRETO, CIANO, passo(0.36, r_fan()));
	} else if (part > 0.5) {
		// rotor principal: pás pretas, faixa amarela e ponta vermelha
		float r = r_rotor();
		col = PRETO;
		col = mix(col, AMARELO, passo(5.05, r));
		col = mix(col, PRETO, linha(r - 5.47, 0.03));
		col = mix(col, VERMELHO, passo(5.5, r));
		rou = 0.45;
	} else {
		// zonas: bico (ciano) | cabine (amarela) | cauda (vermelha), divisas inclinadas com contorno preto
		float s1 = P.z - (3.68 - (P.y - 0.5) * 0.1);
		float s2 = P.z - (-0.75 - (P.y - 0.8) * 0.35);
		float s3 = P.y - (2.95 + (-5.3 - P.z) * 0.1);     // deriva (em cima da carenagem do rotor de cauda)
		bool deriva = P.z < -5.2 && s3 > 0.0;
		if (s1 > 0.0) {
			col = mix(CIANO, AZUL_PONTO, pontos(q, 0.075, mix(0.1, 0.36, sombra_q)));
		} else if (s2 > 0.0 || deriva) {
			col = mix(AMARELO, LARANJA_PONTO, pontos(q, 0.075, mix(0.08, 0.38, sombra_q)));
		} else {
			col = mix(VERMELHO, BRANCO, pontos(q, 0.075, mix(0.07, 0.2, sombra_q)) * 0.85);
		}
		float tinta = max(linha(s1, 0.032), linha(s2, 0.032));
		tinta = max(tinta, linha(s3, 0.03) * step(P.z, -5.2));
		// aro de dentro da carenagem do rotor de cauda: amarelo com contorno
		float rr = r_fan();
		float aro = (1.0 - passo(0.585, rr)) * step(P.z, -5.0) * step(ax, 0.3);
		col = mix(col, AMARELO, aro);
		tinta = max(tinta, linha(rr - 0.6, 0.025) * step(P.z, -5.0));
		// estabilizador: amarelo com a ponta preta
		if (no_estab(P)) {
			col = mix(AMARELO, PRETO, passo(1.02, ax));
		}
		// arte da lateral (explosão, estrelinhas, linhas de velocidade)
		float lat = smoothstep(0.35, 0.55, an.x);
		vec2 uv = vec2((6.83 - P.z) / 13.653, (4.267 - P.y) / 4.267);
		vec4 g = texture(lado, uv) * lat;
		col = mix(col, g.rgb, g.a);
		// emendas da chapa viram traço de nanquim
		float l = sqrt(dot(t, vec3(0.3, 0.59, 0.11)));
		float lb = sqrt(dot(textureLod(base_tex, UV, 5.0).rgb, vec3(0.3, 0.59, 0.11)));
		tinta = max(tinta, smoothstep(-0.09, -0.18, l - lb) * 0.75);
		col = mix(col, PRETO, tinta);
		if (no_trem(P)) {
			col = PRETO;
			rou = 0.4;
		}
		if (no_escape(P)) {
			col = t * 1.2;
			met = 0.6;
			rou = 0.45;
		}
	}
	// contorno preto na borda da silhueta
	float borda = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	col = mix(col, PRETO, smoothstep(0.78, 0.9, borda));
	if (part < 0.5) {
		float gl = vidro(t);
		col = mix(col, t, gl);
		met = mix(met, 0.3, gl);
		rou = mix(rou, 0.12, gl);
	}
	ALBEDO = col;
	METALLIC = met;
	ROUGHNESS = rou;
	SPECULAR = 0.45;
}
