// Camada de skin das armas (skins de material do lote 3, scripts/gun_skin.gd): tinta por cima do acabamento de
// cada arma, no mesmo modelo (as animações do ferrolho, da telha, do pente etc. continuam iguais).
// Cada shader de arma diz o papel de cada peça pelo COLOR.r (const SK_PAPEL): 0 = não muda (aço polido, borracha,
// miras, furos, latão, cobre, tinta branca, vidro), 1 = corpo (caixa, ferrolho da pistola), 2 = guarnição (coronha,
// punho, guarda-mão, armação), 3 = detalhe (pente, tambor, placas do punho).
// Comum: só cores (sk_a corpo, sk_b guarnição, sk_c detalhe). Rara: estampa (sk_tex: RGB = cor, A = quanto pinta),
// projetada pelo lado da peça em metros do modelo (sk_escala repetições por metro; sk_est = quanto de estampa em
// cada papel). Nas quinas e nos riscos a tinta gasta e aparece o acabamento original de baixo (sk_gasto).
// Lendária (etapa 4): brilho animado por cima da tinta (sk_brilho), lido de sk_tex2 na mesma projeção da estampa.
// sk_on: 0 = arma normal, 1 = skin, 2 = depuração (uma cor por peça), 3 = depuração (uma cor por papel).
// Precisa vir depois do "uniform sampler2D tex_v" da arma (manchas, desgaste, rugosidade e riscos).
uniform float sk_on = 0.0;
uniform vec3 sk_a = vec3(0.5);
uniform vec3 sk_b = vec3(0.5);
uniform vec3 sk_c = vec3(0.5);
uniform vec3 sk_rug = vec3(0.42, 0.5, 0.45);
uniform vec3 sk_met = vec3(0.0);
uniform vec3 sk_est = vec3(0.0);
uniform sampler2D sk_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float sk_escala = 5.0;
uniform vec2 sk_desloc = vec2(0.0);
uniform float sk_gasto = 0.5;
// brilho da lendária. sk_tex2 (dados, sem cor): R = onde brilha, G = fase (o caminho por onde o brilho corre: distância
// ao longo do traço, raio da onda, altura na barra), B = sorteio de cada pedaço (0..1).
// sk_lz_a: x = modo (0 = sem brilho, 1 = pulsos correndo, 2 = cometa com rastro, 3 = cintila, 4 = faixa varrendo a arma,
// 5 = barras de equalizador), y = velocidade, z = repetições, w = largura do pulso.
// sk_lz_b: x = brilho parado (0..1), y = força, z = desencontro (sorteio somado na fase), w = cor (0 pelo pulso, 1 pelo
// sorteio, 2 pela fase, 3 a cor da estampa vezes sk_emi1 parado e sk_emi2 no pulso). sk_lz_c: xyz = o desenho do brilho
// anda pela arma (m/s no modelo), w = arco-íris. sk_lz_p = quanto brilha em cada papel (corpo, guarnição, detalhe);
// sk_lz_t = quanto o brilho também tinge a tinta (cor que muda até sem luz); sk_escala2 = escala do brilho (0 = a da
// estampa).
uniform vec4 sk_lz_a = vec4(0.0);
uniform vec4 sk_lz_b = vec4(0.0);
uniform vec4 sk_lz_c = vec4(0.0);
uniform vec3 sk_lz_p = vec3(1.0);
uniform vec3 sk_emi1 = vec3(1.0);
uniform vec3 sk_emi2 = vec3(1.0);
uniform sampler2D sk_tex2 : filter_linear_mipmap, repeat_enable;
uniform float sk_escala2 = 0.0;
uniform float sk_lz_t = 0.0;
varying vec3 sk_p;      // posição e normal no modelo (paradas: a estampa anda junto com a peça)
varying vec3 sk_n;

const vec3 SK_DBG[16] = vec3[16](vec3(1.0, 0.1, 0.1), vec3(0.1, 0.9, 0.1), vec3(0.15, 0.3, 1.0), vec3(1.0, 0.95, 0.1),
	vec3(1.0, 0.1, 1.0), vec3(0.1, 1.0, 1.0), vec3(1.0, 0.5, 0.0), vec3(0.55, 0.1, 1.0), vec3(0.0, 0.45, 0.2),
	vec3(1.0, 1.0, 1.0), vec3(0.5, 0.25, 0.05), vec3(0.55, 0.55, 0.55), vec3(1.0, 0.6, 0.75), vec3(0.15, 0.15, 0.15),
	vec3(0.65, 1.0, 0.55), vec3(0.3, 0.3, 0.75));

// estampa vista pelo lado de onde a peça está virada (lados, cima/baixo, frente/trás); de lado, a direita da imagem
// vai para a boca do cano e o de cima da imagem para cima
vec2 sk_q(vec3 p, vec3 n) {
	vec3 a = abs(n);
	return (a.x >= a.y && a.x >= a.z) ? vec2(-p.z, -p.y) : ((a.y >= a.z) ? vec2(p.x, -p.z) : vec2(p.x, -p.y));
}

vec4 sk_estampa(vec3 p, vec3 n) {
	return texture(sk_tex, sk_q(p, n) * sk_escala + sk_desloc);
}

// brilho animado da lendária: rgb = cor, a = quanto brilha (te = cor da estampa ali)
vec4 sk_brilho(vec3 p, vec3 n, vec3 te) {
	float t = TIME;
	vec2 q = sk_q(p - sk_lz_c.xyz * t, n);
	vec3 d = texture(sk_tex2, q * (sk_escala2 > 0.0 ? sk_escala2 : sk_escala) + sk_desloc).rgb;
	float md = sk_lz_a.x;
	float w = max(sk_lz_a.w, 0.005);
	float x = fract(d.g * sk_lz_a.z + d.b * sk_lz_b.z - t * sk_lz_a.y);
	float y;
	if (md < 1.5) {
		float u = (x - 0.5) / w;
		y = exp(-u * u);
	} else if (md < 2.5) {
		y = pow(x, 1.0 / w);
	} else if (md < 3.5) {
		y = pow(0.5 + 0.5 * sin(t * sk_lz_a.y * (0.6 + 0.8 * d.b) * 6.2832 + d.b * 61.0), 1.0 / w);
	} else if (md < 4.5) {
		float u = (fract((p.z + p.y * 0.5) * sk_lz_a.z + t * sk_lz_a.y) - 0.5) / w;
		y = exp(-u * u);
	} else {
		float v = t * sk_lz_a.y;
		float h = 0.1 + 0.85 * (0.5 + 0.5 * sin(v * (2.0 + 3.0 * d.b) + d.b * 40.0)) * (0.7 + 0.3 * sin(v * 1.3 + d.b * 13.0));
		y = smoothstep(h + 0.025, h - 0.025, d.g);
	}
	float cm = sk_lz_b.w < 0.5 ? y : (sk_lz_b.w < 1.5 ? d.b : d.g);
	vec3 c = sk_lz_b.w > 2.5 ? te * mix(sk_emi1, sk_emi2, y) : mix(sk_emi1, sk_emi2, cm);
	if (sk_lz_c.w > 0.0) {
		vec3 ai = 0.5 + 0.5 * cos(6.2832 * (d.g + d.b * 0.3 + p.z * 1.5 + t * 0.12 + vec3(0.0, 0.33, 0.67)));
		c = mix(c, ai * max(max(c.r, c.g), c.b) * 1.2, sk_lz_c.w);
	}
	return vec4(c, d.r * mix(sk_lz_b.x, 1.0, y));
}

void sk_pinta(int id, int papel, vec4 cor, vec2 uv, vec3 p, vec3 n, inout vec3 alb, inout float rug, inout float met,
		inout vec3 emi) {
	if (sk_on < 0.5) {
		return;
	}
	if (sk_on > 1.5) {
		vec3 pc = papel == 0 ? vec3(0.06) : (papel == 1 ? vec3(0.9, 0.12, 0.08) : (papel == 2 ? vec3(0.1, 0.8, 0.2) : vec3(0.15, 0.35, 1.0)));
		alb = sk_on > 2.5 ? pc : SK_DBG[id];
		rug = 0.7;
		met = 0.0;
		emi = vec3(0.0);
		return;
	}
	if (papel == 0) {
		return;
	}
	vec3 cb = papel == 1 ? sk_a : (papel == 2 ? sk_b : sk_c);
	float r = papel == 1 ? sk_rug.x : (papel == 2 ? sk_rug.y : sk_rug.z);
	float m = papel == 1 ? sk_met.x : (papel == 2 ? sk_met.y : sk_met.z);
	float e = papel == 1 ? sk_est.x : (papel == 2 ? sk_est.y : sk_est.z);
	bool lz = sk_lz_a.x > 0.5;
	vec4 t = vec4(0.0);
	if (e > 0.0 || lz) {
		t = sk_estampa(p, n);
	}
	if (e > 0.0) {
		cb = mix(cb, t.rgb, t.a * e);
	}
	vec4 dv = texture(tex_v, uv);
	cb *= 0.95 + 0.1 * dv.r;
	float gw = clamp(max(cor.g * smoothstep(0.42, 0.66, dv.g), dv.a * 0.3), 0.0, 1.0) * sk_gasto;
	vec3 el = vec3(0.0);
	if (lz) {
		float pz = papel == 1 ? sk_lz_p.x : (papel == 2 ? sk_lz_p.y : sk_lz_p.z);
		if (pz > 0.0) {
			vec4 bl = sk_brilho(p, n, t.rgb);
			el = bl.rgb * bl.a * sk_lz_b.y * pz;
			cb = mix(cb, bl.rgb, clamp(bl.a * sk_lz_t * pz, 0.0, 1.0));
		}
	}
	alb = mix(cb, alb, gw);
	rug = mix(clamp(r + (dv.b - 0.5) * 0.12, 0.08, 1.0), rug, gw);
	met = mix(m, met, gw);
	emi = emi * gw + el * (1.0 - gw);
}
