// Base das skins da moto (moto_body.res, moto_steer.res e as rodas), pintadas pela posição na moto em metros:
// frente em +z (farol em z 0,65, para-lama dianteiro até z 0,91), rabeta em z -1,1, rodas com eixo em z ±0,76 e
// y 0,32, tanque em y 0,74..1,0. A textura é um atlas picado, então a pintura nova vai por posição e só entra onde a
// textura original diz que é carenagem: a pintura branca (metal alto e clara) e o plástico preto liso das peças de
// carenagem (tanque, farol, para-lamas, laterais e rabeta). Motor, quadro, banco, pneus e cromados ficam como são.
uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;    // G aspereza, B metal
uniform sampler2D nmap : hint_normal, filter_linear_mipmap;
uniform float part = 0.0;       // 0 corpo, 1 frente que vira (garfo, farol, guidão, para-lama), 2 roda da frente, 3 de trás
uniform vec3 xo = vec3(0.0);    // onde a peça fica na moto (a frente fica no eixo da direção)
varying vec3 P;
varying vec3 N;

// a skin pode mexer na malha (P continua a posição original): #define DESLOCA e vec3 desloca(vec3 v) antes do include
void vertex() {
	P = VERTEX + xo;
	N = NORMAL;
#ifdef DESLOCA
	VERTEX = desloca(VERTEX);
#endif
}

// linha antisserrilhada: 1 onde |d| < larg
float linha(float d, float larg) {
	float fw = max(fwidth(d), 1e-4);
	return 1.0 - smoothstep(larg - fw * 0.75, larg + fw * 0.75, abs(d));
}

// degrau antisserrilhado: 0 antes de a, 1 depois
float passo(float a, float v) {
	float fw = max(fwidth(v), 1e-4);
	return smoothstep(a - fw * 0.75, a + fw * 0.75, v);
}

float lum(vec3 c) {
	return dot(c, vec3(0.3, 0.59, 0.11));
}

// escapamento (lado esquerdo, embaixo da lateral): fica sempre como é
float no_escape(vec3 p) {
	return step(p.x, -0.1) * step(-0.86, p.z) * step(p.z, -0.42) * step(p.y, 0.67);
}

// zonas das peças de carenagem: tampa do tanque e carenagens dele, laterais embaixo do banco, rabeta atrás do banco,
// carenagem do farol e para-lama dianteiro, e o protetor do motor embaixo. O banco, o quadro, o motor e os pneus ficam
// fora
float protetor(vec3 p) {
	return step(p.y, 0.385) * step(-0.06, p.z) * step(p.z, 0.3) * step(abs(p.x), 0.17) * (1.0 - step(0.5, part));
}

float zona_car(vec3 p) {
	float ax = abs(p.x);
	float zona = 0.0;
	if (part < 0.5) {
		// tanque e carenagens dele (até onde começa o banco)
		zona = max(zona, step(-0.12, p.z) * step(p.z, 0.52) * step(0.72, p.y));
		// parte de baixo das carenagens do radiador (por fora do quadro, que fica em |x| < 0,15)
		zona = max(zona, step(0.18, p.z) * step(p.z, 0.52) * step(0.56, p.y) * step(0.155, ax));
		// laterais embaixo da linha do banco (abaixo do tanque só por fora: a caixa do filtro fica por dentro)
		zona = max(zona, step(-0.74, p.z) * step(p.z, -0.12) * step(0.6, p.y) * step(p.y, 0.835) * max(step(0.72, p.y), step(0.105, ax)));
		// e o painel de trás da lateral, que sobe ao lado do banco (por fora dele)
		zona = max(zona, step(-0.74, p.z) * step(p.z, -0.45) * step(0.6, p.y) * step(p.y, 0.9) * step(0.115, ax));
		// rabeta atrás do banco
		zona = max(zona, step(p.z, -0.74) * step(0.6, p.y));
		// protetor do motor (só a pintura branca dele: o cárter preto em volta fica fora, veja m_preta)
		zona = max(zona, protetor(p));
	} else if (part < 1.5) {
		// carenagem do farol (o guidão e os espelhos ficam fora)
		zona = max(zona, step(0.78, p.y) * step(p.y, 1.18) * step(0.44, p.z) * step(ax, 0.17));
		// para-lama dianteiro (estreito: as bengalas do garfo ficam fora)
		zona = max(zona, step(0.42, p.y) * step(p.y, 0.76) * step(0.4, p.z) * step(ax, 0.075));
	}
	return zona * (1.0 - no_escape(p));
}

// pintura branca original (painéis do tanque, laterais, rabeta e protetor do motor): metal alto e clara, só no corpo
// (na frente e nas rodas o que é claro e metálico é cromado) e só nas peças de carenagem
float m_branca(vec3 a, vec3 o, vec3 p) {
	return smoothstep(0.35, 0.6, o.b) * smoothstep(0.2, 0.4, lum(a)) * (1.0 - step(0.5, part)) * zona_car(p);
}

// plástico preto (sem metal, escuro) dentro das peças de carenagem
float m_preta(vec3 a, vec3 o, vec3 p) {
	float sem_metal = 1.0 - smoothstep(0.2, 0.35, o.b);
	float escuro = 1.0 - smoothstep(0.12, 0.3, lum(a));
	return sem_metal * escuro * zona_car(p) * (1.0 - protetor(p));
}

// toda a carenagem do corpo (plástico preto, pintura branca e as bordas cinza entre os dois), para as skins que
// cobrem tudo com um desenho só
float m_carenagem(vec3 a, vec3 o, vec3 p) {
	float larga = smoothstep(0.1, 0.25, o.b) * smoothstep(0.03, 0.08, lum(a)) * (1.0 - step(0.5, part)) * zona_car(p);
	return max(m_preta(a, o, p), larga);
}

// borda cinza em volta da pintura branca original (o contorno dos painéis)
float m_borda(vec3 a, vec3 o, vec3 p) {
	return m_carenagem(a, o, p) * (1.0 - m_preta(a, o, p)) * (1.0 - m_branca(a, o, p));
}

// aro da roda (entre os raios e o pneu, raio medido na roda): frente 0,207..0,241 e trás 0,193..0,237
float m_aro(vec3 o, float r) {
	if (part < 1.5) return 0.0;
	float r0 = part < 2.5 ? 0.2065 : 0.1925;
	float r1 = part < 2.5 ? 0.2415 : 0.2375;
	return passo(r0, r) * (1.0 - passo(r1, r)) * (1.0 - smoothstep(0.2, 0.35, o.b));
}

// detalhe fino da textura original (vincos e emendas) para sombrear a pintura nova
float relevo_m(vec2 uv) {
	float l = sqrt(lum(texture(base_tex, uv).rgb));
	float lb = sqrt(lum(textureLod(base_tex, uv, 4.0).rgb));
	return clamp(1.0 + (l - lb) * 1.2, 0.7, 1.2);
}
