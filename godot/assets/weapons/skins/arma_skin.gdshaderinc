// Camada de skin das armas (skins de material do lote 3, scripts/gun_skin.gd): tinta por cima do acabamento de
// cada arma, no mesmo modelo (as animações do ferrolho, da telha, do pente etc. continuam iguais).
// Cada shader de arma diz o papel de cada peça pelo COLOR.r (const SK_PAPEL): 0 = não muda (aço polido, borracha,
// miras, furos, latão, cobre, tinta branca, vidro), 1 = corpo (caixa, ferrolho da pistola), 2 = guarnição (coronha,
// punho, guarda-mão, armação), 3 = detalhe (pente, tambor, placas do punho).
// Comum: só cores (sk_a corpo, sk_b guarnição, sk_c detalhe). Rara: estampa (sk_tex: RGB = cor, A = quanto pinta),
// projetada pelo lado da peça em metros do modelo (sk_escala repetições por metro; sk_est = quanto de estampa em
// cada papel). Nas quinas e nos riscos a tinta gasta e aparece o acabamento original de baixo (sk_gasto).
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
varying vec3 sk_p;      // posição e normal no modelo (paradas: a estampa anda junto com a peça)
varying vec3 sk_n;

const vec3 SK_DBG[16] = vec3[16](vec3(1.0, 0.1, 0.1), vec3(0.1, 0.9, 0.1), vec3(0.15, 0.3, 1.0), vec3(1.0, 0.95, 0.1),
	vec3(1.0, 0.1, 1.0), vec3(0.1, 1.0, 1.0), vec3(1.0, 0.5, 0.0), vec3(0.55, 0.1, 1.0), vec3(0.0, 0.45, 0.2),
	vec3(1.0, 1.0, 1.0), vec3(0.5, 0.25, 0.05), vec3(0.55, 0.55, 0.55), vec3(1.0, 0.6, 0.75), vec3(0.15, 0.15, 0.15),
	vec3(0.65, 1.0, 0.55), vec3(0.3, 0.3, 0.75));

// estampa vista pelo lado de onde a peça está virada (lados, cima/baixo, frente/trás); de lado, a direita da imagem
// vai para a boca do cano e o de cima da imagem para cima
vec4 sk_estampa(vec3 p, vec3 n) {
	vec3 a = abs(n);
	vec2 q = (a.x >= a.y && a.x >= a.z) ? vec2(-p.z, -p.y) : ((a.y >= a.z) ? vec2(p.x, -p.z) : vec2(p.x, -p.y));
	return texture(sk_tex, q * sk_escala + sk_desloc);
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
	if (e > 0.0) {
		vec4 t = sk_estampa(p, n);
		cb = mix(cb, t.rgb, t.a * e);
	}
	vec4 dv = texture(tex_v, uv);
	cb *= 0.95 + 0.1 * dv.r;
	float gw = clamp(max(cor.g * smoothstep(0.42, 0.66, dv.g), dv.a * 0.3), 0.0, 1.0) * sk_gasto;
	alb = mix(cb, alb, gw);
	rug = mix(clamp(r + (dv.b - 0.5) * 0.12, 0.08, 1.0), rug, gw);
	met = mix(m, met, gw);
	emi *= gw;
}
