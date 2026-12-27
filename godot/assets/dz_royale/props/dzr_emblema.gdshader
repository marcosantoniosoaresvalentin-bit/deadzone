// EMBLEMA DOS BAÚS DO DZ ROYALE (dzr_bau.gd): a face de um medalhão (a moldura de ouro é uma peça à parte). Fundo de
// metal escuro com sulcos finos em volta (como mostrador de relógio), o símbolo da categoria aceso (traço de neon com
// recheio mais fraco) e, em volta dele, o anel de travas: n segmentos que acendem um por um com "travas" (fechado =
// vermelho fraco; ao abrir, um estalo de luz e a cor da categoria).
//  - simbolo 0: jaqueta (roupas) | 1: mira (armas) | 2: roda com rastro de velocidade (veículos)
// UV de 0 a 1 na face (o meio da face em 0.5), "cima" do símbolo = V menor.
shader_type spatial;
render_mode cull_back;

uniform int simbolo = 0;
uniform vec3 fundo : source_color = vec3(0.035, 0.034, 0.045);
uniform vec3 cor_energia : source_color = vec3(0.76, 0.17, 1.0);
uniform vec3 cor_trava : source_color = vec3(1.0, 0.2, 0.31);
uniform float energia = 0.0;
uniform float travas = 0.0;
uniform float n_travas = 6.0;
uniform float tamanho = 1.0;                   // escala do desenho (hexágono: 0.87 para caber)

const vec2 JAQUETA[15] = vec2[](vec2(0.0, 0.25), vec2(0.13, 0.45), vec2(0.33, 0.37), vec2(0.5, 0.03), vec2(0.53, -0.3),
	vec2(0.38, -0.34), vec2(0.32, 0.06), vec2(0.3, -0.42), vec2(-0.3, -0.42), vec2(-0.32, 0.06), vec2(-0.38, -0.34),
	vec2(-0.53, -0.3), vec2(-0.5, 0.03), vec2(-0.33, 0.37), vec2(-0.13, 0.45));

float sd_poligono(vec2 p) {
	float d = dot(p - JAQUETA[0], p - JAQUETA[0]);
	float s = 1.0;
	int j = 14;
	for (int i = 0; i < 15; i++) {
		vec2 e = JAQUETA[j] - JAQUETA[i];
		vec2 w = p - JAQUETA[i];
		vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
		d = min(d, dot(b, b));
		bool c1 = p.y >= JAQUETA[i].y;
		bool c2 = p.y < JAQUETA[j].y;
		bool c3 = e.x * w.y > e.y * w.x;
		if ((c1 && c2 && c3) || (!c1 && !c2 && !c3)) {
			s *= -1.0;
		}
		j = i;
	}
	return s * sqrt(d);
}

float sd_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

// x = traço (distância até a linha do desenho), y = recheio (distância com sinal: < 0 dentro)
vec2 desenho(vec2 p) {
	float tr = 1e3;
	float re = 1e3;
	if (simbolo == 0) {
		float d = sd_poligono(p);
		re = d;
		tr = abs(d);
		tr = min(tr, max(sd_seg(p, vec2(0.0, 0.22), vec2(0.0, -0.4)), 0.0));        // zíper
		tr = min(tr, sd_seg(p, vec2(0.12, -0.12), vec2(0.21, -0.2)));               // bolsos
		tr = min(tr, sd_seg(p, vec2(-0.12, -0.12), vec2(-0.21, -0.2)));
		tr = min(tr, sd_seg(p, vec2(0.32, 0.06), vec2(0.3, 0.3)));                  // costura do ombro
		tr = min(tr, sd_seg(p, vec2(-0.32, 0.06), vec2(-0.3, 0.3)));
	} else if (simbolo == 1) {
		float r = length(p);
		float ang = abs(fract(atan(p.y, p.x) / 1.5708 + 0.5) - 0.5);           // 0 nos eixos
		float arco = abs(r - 0.42);
		arco = ang < 0.12 ? 1e3 : arco;                                         // o anel quebrado nos eixos
		tr = arco;
		tr = min(tr, abs(r - 0.2));
		vec2 q = abs(p);
		tr = min(tr, sd_seg(q, vec2(0.0, 0.28), vec2(0.0, 0.58)));
		tr = min(tr, sd_seg(q, vec2(0.28, 0.0), vec2(0.58, 0.0)));
		re = r - 0.06;
		tr = min(tr, abs(re));
	} else {
		vec2 c = p - vec2(0.12, 0.0);
		float r = length(c);
		tr = min(abs(r - 0.36), abs(r - 0.25));
		tr = min(tr, abs(r - 0.08));
		for (int i = 0; i < 5; i++) {
			float a = float(i) * 1.2566 + 0.3;
			tr = min(tr, sd_seg(c, vec2(cos(a), sin(a)) * 0.08, vec2(cos(a), sin(a)) * 0.25));
		}
		re = min(abs(r - 0.305) - 0.055, r - 0.08);
		tr = min(tr, sd_seg(p, vec2(-0.6, 0.17), vec2(-0.34, 0.17)));
		tr = min(tr, sd_seg(p, vec2(-0.68, 0.0), vec2(-0.32, 0.0)));
		tr = min(tr, sd_seg(p, vec2(-0.6, -0.17), vec2(-0.34, -0.17)));
	}
	return vec2(tr, re);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.y = -p.y;
	float r = length(p);
	float aa = fwidth(r) * 1.2 + 0.0005;
	// fundo: metal escuro com sulcos finos em volta e um degradê do meio para a borda
	float sulco = 0.5 + 0.5 * sin(r * 260.0);
	vec3 alb = fundo * (1.15 - 0.35 * r);
	float rug = 0.34 + 0.12 * sulco;
	float met = 0.55;
	vec3 e = vec3(0.0);
	// anel de travas
	float ang = fract(atan(p.x, p.y) / 6.2832);
	float seg = ang * n_travas;
	float i = floor(seg);
	float fs = fract(seg);
	float banda = (1.0 - smoothstep(0.075 - aa, 0.075 + aa, abs(r - 0.76))) * smoothstep(0.06, 0.1, fs) * (1.0 - smoothstep(0.9, 0.94, fs));
	float k = clamp(travas * n_travas - i, 0.0, 1.0);
	float aceso = smoothstep(0.0, 0.18, k);
	float estalo = exp(-pow((k - 0.2) / 0.13, 2.0)) * step(0.001, k);
	vec3 ct = mix(cor_trava * 0.45, cor_energia * 1.9, aceso) + vec3(1.0) * estalo * 1.5;
	e += ct * banda;
	alb = mix(alb, vec3(0.02), banda);
	// fio de ouro entre o anel e o desenho
	float fio = 1.0 - smoothstep(0.008 - aa, 0.008 + aa, abs(r - 0.645));
	alb = mix(alb, vec3(0.75, 0.55, 0.16), fio);
	met = mix(met, 1.0, fio);
	rug = mix(rug, 0.25, fio);
	// o símbolo
	vec2 d = desenho(p / tamanho);
	float w = 0.034;
	float traco = 1.0 - smoothstep(w - aa, w + aa, d.x);
	float recheio = 1.0 - smoothstep(-aa, aa, d.y);
	float brilho = exp(-max(min(d.x, d.y), 0.0) * 22.0);
	float intens = 0.75 + 1.9 * energia;
	e += cor_energia * intens * (traco * 1.25 + recheio * 0.32 + brilho * 0.22 * (1.0 - traco));
	e += vec3(1.0) * traco * energia * 0.35;
	alb = mix(alb, vec3(0.01), max(traco, recheio));
	ALBEDO = alb;
	METALLIC = met;
	ROUGHNESS = rug;
	EMISSION = e;
}
