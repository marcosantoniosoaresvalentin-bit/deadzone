// Base das skins do carro (buggy.glb) feitas por posição. A textura é um atlas picado de fotogrametria, então pinta
// pela posição em metros no espaço do modelo: nariz em +z (para-choque em z 1,95), traseira em z -1,95, largura
// |x| até 0,86, chão do corpo em y 0,29, gaiola até y 1,6 e faróis de teto até y 1,78. Rodas em peças separadas
// (origem no eixo, giram em x, raio do pneu 0,426).
uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform sampler2D nmap : hint_normal, filter_linear_mipmap;
uniform float part = 0.0;     // 0 corpo, 1 roda
varying vec3 P;
varying vec3 N;

// a skin pode mexer na malha (P continua a posição original): #define DESLOCA e vec3 desloca(vec3 v) antes do include
void vertex() {
	P = VERTEX;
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

// caixa: 1 dentro de [a, b] nos três eixos
float caixa(vec3 p, vec3 a, vec3 b) {
	vec3 s = step(a, p) * step(p, b);
	return s.x * s.y * s.z;
}

// sombreado vindo da textura original: só o detalhe fino (emendas, rebites, grades), sem as manchas grandes
float relevo_c(vec2 uv) {
	float l = sqrt(lum(texture(base_tex, uv).rgb));
	float lb = sqrt(lum(textureLod(base_tex, uv, 5.0).rgb));
	return clamp(1.0 + (l - lb) * 1.3, 0.65, 1.2);
}

// ---------------- zonas do corpo (part 0), medidas nas fotos ortográficas ----------------
// faróis da frente, faróis do teto (barra de 4 em cima da gaiola) e lanternas de trás: não pintam
float z_farol(vec3 p) {
	float f = caixa(vec3(abs(p.x), p.y, p.z), vec3(0.4, 0.8, 1.66), vec3(0.66, 0.97, 2.0));
	f = max(f, caixa(vec3(abs(p.x), p.y, p.z), vec3(0.0, 1.6, 0.15), vec3(0.56, 1.9, 0.6)));
	f = max(f, caixa(vec3(abs(p.x), p.y, p.z), vec3(0.3, 0.8, -2.0), vec3(0.75, 1.02, -1.45)));
	return f;
}
// bancos e encostos, volante e painel por dentro
float z_interior(vec3 p) {
	float f = caixa(vec3(abs(p.x), p.y, p.z), vec3(0.0, 0.3, -0.7), vec3(0.6, 1.34, -0.12));
	f = max(f, caixa(vec3(abs(p.x), p.y, p.z), vec3(0.0, 0.3, -0.12), vec3(0.6, 0.62, 0.95)));
	f = max(f, caixa(vec3(abs(p.x), p.y, p.z), vec3(0.12, 0.85, 0.12), vec3(0.55, 1.32, 0.62)));
	return f;
}
// amortecedores (molas claras) e braços da suspensão perto das rodas
float z_suspensao(vec3 p) {
	float f = caixa(vec3(abs(p.x), p.y, p.z), vec3(0.4, 0.3, 1.0), vec3(0.95, 0.95, 1.6));
	f = max(f, caixa(vec3(abs(p.x), p.y, p.z), vec3(0.4, 0.3, -1.65), vec3(0.95, 0.95, -1.0)));
	return f;
}
// painéis de fora: lateral (porta, soleira e chapa atrás da roda da frente), caixas de trás com grelha,
// para-lamas e capô na frente, para-lamas e tampa atrás
float z_lataria(vec3 p, vec3 n) {
	float ax = abs(p.x);
	float fora = smoothstep(0.15, 0.4, n.x * sign(p.x));
	float cima = smoothstep(0.3, 0.6, n.y);
	float lado = caixa(vec3(ax, p.y, p.z), vec3(0.6, 0.48, -0.98), vec3(0.9, 1.14, 0.98)) * fora;
	float capo = caixa(vec3(ax, p.y, p.z), vec3(0.0, 0.88, 0.9), vec3(0.8, 1.15, 1.68)) * max(cima, fora);
	float tras = caixa(vec3(ax, p.y, p.z), vec3(0.0, 0.82, -1.85), vec3(0.85, 1.14, -0.95)) * max(cima, fora);
	return max(lado, max(capo, tras));
}
// gaiola e tubos (para-choque, barras): o que sobra acima da lataria e o para-choque da frente
float z_gaiola(vec3 p) {
	float g = step(1.12, p.y);
	g = max(g, step(1.62, p.z) * step(0.45, p.y));
	return g;
}

// ---------------- rodas (part 1): origem no eixo, raio no plano yz ----------------
// aro com o anel de parafusos (raio 0,195..0,25), raios e cubo por dentro; o pneu começa em 0,25
float m_aro(vec3 p) {
	return 1.0 - passo(0.251, length(p.yz));
}
// anel de parafusos (beadlock) por fora do aro
float m_anel(vec3 p) {
	float r = length(p.yz);
	return passo(0.196, r) * (1.0 - passo(0.251, r));
}

// onde a lataria original tem painéis claros nas laterais: chapa inclinada atrás da roda da frente, caixa de trás
// com grelha e friso de baixo da porta (o meio do capô e a tampa de trás são manchados: cada skin desenha os dela)
float z_clara(vec3 p) {
	vec3 q = vec3(abs(p.x), p.y, p.z);
	float f = caixa(q, vec3(0.55, 0.55, 0.55), vec3(0.95, 1.03, 1.02));
	f = max(f, caixa(q, vec3(0.55, 0.58, -1.0), vec3(0.95, 1.16, -0.18)));
	f = max(f, caixa(q, vec3(0.55, 0.47, 0.05), vec3(0.95, 0.6, 0.6)));
	return f;
}
// capô (frente, por cima) e tampa de trás (por cima), onde cabem as faixas
float z_capo(vec3 p, vec3 n) {
	return caixa(vec3(abs(p.x), p.y, p.z), vec3(0.0, 0.88, 0.88), vec3(0.62, 1.2, 1.78)) * smoothstep(0.35, 0.6, n.y);
}
float z_tampa(vec3 p, vec3 n) {
	return caixa(vec3(abs(p.x), p.y, p.z), vec3(0.0, 0.85, -1.9), vec3(0.62, 1.2, -0.92)) * smoothstep(0.35, 0.6, n.y);
}
// painéis claros: dentro dessas zonas, onde a textura é clara (um pouco borrada, para as manchinhas de sujeira
// não virarem pintas)
float m_clara(vec2 uv, vec3 p) {
	return z_clara(p) * smoothstep(0.17, 0.26, lum(textureLod(base_tex, uv, 1.5).rgb));
}
