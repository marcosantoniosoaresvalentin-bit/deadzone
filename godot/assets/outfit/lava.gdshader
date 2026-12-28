// Legging Lava Viva (lendária): rocha vulcânica negra e fosca, rachada; pelas rachaduras a lava pulsa e escorre devagar
// para baixo (miolo amarelo, borda laranja e vermelha), algumas placas esquentam e esfriam (vermelho escuro até o
// preto) e brasas pequenas acendem e apagam perto das rachaduras. É a calca.gdshader (mesmos cós, barra, dobras,
// empurrões e "sob") com o tecido trocado: "camo" é o mapa de rachaduras (tecido_legging_lava_viva_f.png: R =
// profundidade da rachadura, G = placa, B = relevo, A = ruído liso), projetado de frente/de trás, de lado e de cima.
// Posição de descanso (cm) vem em UV2 (x, z) e UV.x (y); COLOR.g = normal y de descanso (frente < 0,5 < costas),
// COLOR.b = quanto aponta para o lado.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D camo : filter_linear_mipmap, repeat_enable;     // dados, não cor (sem source_color)
uniform sampler2D malha : filter_linear_mipmap, repeat_enable;
uniform float waist = 101.0;
uniform float cuff = 9.5;
uniform float esc = 40.0;            // tamanho da repetição do tecido (cm)
uniform float sat = 0.72;            // sarja lavada: saturação e escurecimento
uniform float dark = 0.72;
uniform float joelho = 1.0;          // joelho reforçado
uniform float cargo = 1.0;           // bolsos cargo nas coxas
uniform float cinto = 1.0;           // 1 = cinto tático; 0 = cós de elástico com cordão; 2 = cós de jeans (pesponto e botão)
uniform vec4 vivo = vec4(0.0);       // filete na lateral: cor + largura (cm)
uniform float punho = 0.0;           // barra de elástico canelado (jogger)
uniform float sob = 0.0;             // 1 = está por baixo de uma camiseta (scripts/outfit.gd)
uniform float sob_z = 93.0;          // barra da camiseta (cm): a calça perde dela na profundidade daí para cima
uniform float bolsos = 1.0;          // bolsos da frente e braguilha (0 = sem: legging)
uniform float bolso_tras = 1.0;      // bolsos de trás com lapela
uniform float cordao = 1.0;          // cordão do cós de elástico
uniform float brilho = 0.0;          // cetim, couro, veludo: pano liso que reflete (0..1)
uniform float cintila = 0.0;         // paetê: brilhinhos que acendem com o movimento (0..1)
uniform vec4 cinto_cor = vec4(0.0);  // cinto fino: cor + largura (cm), fivelinha de metal e passadores; 0 = o de "cinto"
uniform float botoes = 0.0;          // botões de metal subindo pela braguilha (quantos)
uniform float desfiado = 0.0;        // barra desfiada: franja de fios claros no lugar da costura dupla (0..1)
// acabamento das peças da personagem feminina (scripts/outfit.gd põe 1 nelas; 0 = como sempre): a borda de baixo do cós
// sobe numa rampa (o degrau do relevo acendia um tracejado claro, mais ainda com brilho) e o vivo fica só do lado de fora
uniform float acabamento = 0.0;
uniform float forca = 1.0;           // força da luz da lava

// membros que empurram o pano para fora (scripts/pano.gd põe a cada quadro; espaço do modelo, cm): cilindro de a até b
// (pontas retas; a.w negativo: meia esfera em a) com raio de |a.w| até b.w. Cada vértice traz a distância dele até cada
// cilindro parado (CUSTOM0, CUSTOM1) e o raio nunca passa disso: parado nada se mexe; a pele que vem por dentro (coxa que
// sobe, braço, canela) não atravessa a roupa
uniform vec4 cap_a[8];
uniform vec4 cap_b[8];
uniform int ncap = 0;

vec3 empurra(vec3 v, vec4 l0, vec4 l1) {
	float lim[8] = float[8](l0.x, l0.y, l0.z, l0.w, l1.x, l1.y, l1.z, l1.w);
	for (int i = 0; i < 8; i++) {      // limite fixo (o compilador do celular desenrola); para em ncap
		if (i >= ncap) {
			break;
		}
		vec3 a = cap_a[i].xyz;
		vec3 ab = cap_b[i].xyz - a;
		float ra = abs(cap_a[i].w);
		float t = dot(v - a, ab) / max(dot(ab, ab), 1e-4);
		if (t > 1.0 || (t < 0.0 && cap_a[i].w > 0.0)) {
			continue;
		}
		t = max(t, 0.0);
		vec3 q = a + ab * t;
		vec3 d = v - q;
		float r = min(mix(ra, cap_b[i].w, t), lim[i]);
		float l = length(d);
		if (l < r && l > 1e-3) {
			v = q + d * (r / l);
		}
	}
	return v;
}

varying vec3 rp;
varying float ny;
varying float sd;

void vertex() {
	rp = vec3(UV2.x, UV.x, UV2.y);
	ny = COLOR.g * 2.0 - 1.0;
	sd = COLOR.b;
	VERTEX = empurra(VERTEX, CUSTOM0, CUSTOM1);
	// por baixo da camiseta (da barra dela para cima) a calça perde por mais 1,2 cm na profundidade: a mesma posição
	// na tela, só mais longe da câmera. O quadril da bermuda passa até 1,6 cm para fora do pano da camiseta, e o cós e
	// o cinto apareciam em riscos escuros por ela. Só na câmera (na sombra do sol nada muda)
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float kb = sob * smoothstep(sob_z - 1.0, sob_z + 1.5, rp.z) * step(0.5, abs(PROJECTION_MATRIX[2][3]));
	vp.xyz += normalize(vp.xyz) * (kb * 1.2 * length(MODELVIEW_MATRIX[0].xyz));
	POSITION = PROJECTION_MATRIX * vp;
}

// número pseudoaleatório por célula (sem seno: dá o mesmo na precisão menor do celular)
vec3 hash33(vec3 p3) {
	p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
}

// botão de metal (latão envelhecido) de raio r, a d cm do centro: aro claro, miolo com o brilho
vec3 botao(float d, float r) {
	float t = d / r;
	return mix(vec3(0.42, 0.33, 0.17), vec3(0.2, 0.15, 0.08), smoothstep(0.55, 0.7, t) * (1.0 - smoothstep(0.75, 0.9, t)))
		* (1.0 + 0.6 * smoothstep(0.45, 0.0, length(vec2(t - 0.25, 0.0))));
}

// relevo que começa numa borda: sobe numa rampa de meio cm (ou dois pixels, de longe) em vez de um degrau (d = distância
// acima da borda)
float rampa(float d, float px) {
	return smoothstep(0.0, max(0.5, 2.0 * px), d);
}

// distância de um ponto até a borda de uma caixa (negativo dentro)
float box(vec2 p, vec2 a, vec2 b) {
	vec2 c = (a + b) * 0.5;
	vec2 h = abs(b - a) * 0.5;
	vec2 d = abs(p - c) - h;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// linha de largura w (cm) a d cm do meio dela, sem serrilhado (px = tamanho de um pixel da tela no pano, cm): com o
// pixel maior que a linha ela fica mais larga e mais fraca (a mesma quantidade de cor), em vez de virar pontinhos
// que piscam
float linha_aa(float d, float w, float px) {
	float e = max(px, 1e-3);
	return (1.0 - smoothstep(0.5 * (w - e), 0.5 * (w + e), abs(d))) * clamp(w / e, 0.0, 1.0);
}

// pontos da costura (tracejado de período 1 em s; ps = um pixel na mesma medida): de longe vira a média
float pontos(float s, float ps) {
	return mix(step(0.45, fract(s)), 0.55, smoothstep(0.3, 0.6, ps));
}

// costura pontilhada a "at" cm de uma borda (d = distância até a borda, negativa dentro)
float stitch(float d, float at, vec3 p, float px) {
	return linha_aa(d + at, 0.17, px) * pontos((p.x + p.y + p.z) * 1.5, px * 2.1);
}

// brilho de borda do pano. A Godot soma RIM * (1 - N.V)^((1 - aspereza) * 16) * luz, sem sombra e sem N.L: com o pano
// quase de frente para a câmera cada curva pequena (dobras, barriga, cós e frente da cueca do modelo por baixo) clareava
// ou escurecia, e o contorno do corpo e as dobras viravam riscos claros. Aqui todo o pano de frente recebe o mesmo tanto
// (a média de antes) e só a borda cresce como antes. Devolve o fator do RIM
float rim_pano(float nv, float rough) {
	nv = clamp(nv, 1e-4, 1.0);
	float e = max(0.0, (1.0 - rough) * 16.0);
	float rl = pow(max(1e-4, 1.0 - nv), e);
	// média do que a Godot daria de N.V = 0,75 até 1
	float alvo = mix(pow(0.25, e) / (e + 1.0), rl, smoothstep(0.75, 0.45, nv));
	// a conta é a mesma da Godot, então a divisão é exata (rl nunca fica abaixo de 1e-4^e). Pano liso (metal): a borda da
	// Godot já é estreita e fica como está
	return e > 2.5 ? 1.0 : alvo / max(rl, 1e-12);
}

// número pseudoaleatório (sem seno: dá o mesmo na precisão menor do celular)
float h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// cor da lava (linear, acima de 1 brilha): t 0 = borda da rachadura (vermelho escuro), 1 = miolo (amarelo)
vec3 lava_cor(float t) {
	t = clamp(t, 0.0, 1.0);
	vec3 c = mix(vec3(0.40, 0.025, 0.004), vec3(1.30, 0.20, 0.018), smoothstep(0.0, 0.34, t));
	c = mix(c, vec3(2.30, 0.72, 0.07), smoothstep(0.30, 0.68, t));
	return mix(c, vec3(3.10, 1.80, 0.45), smoothstep(0.62, 1.0, t));
}

// calor de uma placa (0..1): esquenta em um segundo e meio e esfria devagar; cada placa no seu tempo
float calor(float id) {
	float f = fract(TIME * 0.06 + id * 7.13);
	return smoothstep(0.0, 0.07, f) * exp(-max(f - 0.035, 0.0) * 9.0) * step(0.45, fract(id * 5.31));
}

// brasas pequenas que acendem e apagam (q = cm no plano da projeção); de longe somem (menores que um pixel piscariam)
float brasa(vec2 q, float px) {
	vec2 g = q * 0.85;
	vec2 i = floor(g);
	float h = h21(i);
	vec2 o = fract(g) - 0.5 - (vec2(h21(i + 3.1), h21(i + 7.7)) - 0.5) * 0.55;
	float f = fract(TIME * (0.1 + 0.16 * h) + h * 17.0);
	float pisca = smoothstep(0.0, 0.05, f) * (1.0 - smoothstep(0.05, 0.42, f));
	return step(0.8, h) * (1.0 - smoothstep(0.05, 0.16 + px * 0.4, length(o))) * pisca;
}

void fragment() {
	float px = max(length(dFdx(rp)), length(dFdy(rp)));
	float side = smoothstep(0.6, 0.7, sd);
	float wz = waist + 2.5 * smoothstep(0.0, 8.0, rp.y);     // cós (mais alto atrás)
	// ---- lava: o mapa de rachaduras projetado de frente/de trás, de lado e de cima. Na passagem de uma projeção para a
	// outra cada rachadura afina até sumir (termina em ponta, como rachadura de verdade) em vez de as duas se misturarem
	// pela metade, e a borda segue o ruído liso (não é uma linha reta)
	vec4 tf = texture(camo, vec2(rp.x, -rp.z) / esc);
	vec4 ts = texture(camo, vec2(rp.y, -rp.z) / esc + vec2(0.37, 0.11));
	vec4 tt = texture(camo, rp.xy / esc + vec2(0.61, 0.23));
	float nz = sqrt(max(0.0, 1.0 - ny * ny - sd * sd));
	float nb = (tf.a + ts.a) * 0.5;
	float wt = smoothstep(0.62, 0.78, nz);
	float ws = smoothstep(0.5, 0.8, sd + (nb - 0.5) * 0.5) * (1.0 - wt);
	float wf = 1.0 - ws - wt;
	float ks = 0.1 * esc;                                   // R: 0,5 + s / (0,1 ladrilho)
	vec3 sp = (vec3(tf.r, ts.r, tt.r) - 0.5) * ks;
	vec3 wv = vec3(wf, ws, wt);
	vec3 af = 1.0 - wv;
	sp -= af * 0.25 + af * af * af * af * af * af * 4.0;   // afina e some (de longe nem o halo aparece)
	// cm: > 0 dentro da rachadura, < 0 = distância até ela. De longe a rachadura engrossa um pouco (a textura já vem
	// borrada, e a linha fina sumia): a rede de lava continua aparecendo
	float s = max(max(sp.x, sp.y), sp.z) + 0.3 * px;
	float d = max(-s, 0.0);
	float rel = dot(wv, vec3(tf.b, ts.b, tt.b));            // relevo da rocha
	float rough_l = mix(0.93, 0.84, smoothstep(0.5, 0.8, rel));
	float heat = dot(wv, vec3(calor(tf.g), calor(ts.g), calor(tt.g)));
	float tom = dot(wv, fract(vec3(tf.g, ts.g, tt.g) * 3.7));
	// a lava escorre: ondas que descem pela perna (1,5 cm/s), com a fase embaralhada pelo ruído liso, e pulsam
	float ph = nb * 19.0;
	float flui = 0.6 * sin(TIME * 0.8 + rp.z * 0.55 + ph) + 0.4 * sin(TIME * 0.5 + rp.z * 0.33 + ph * 1.5 + 1.7);
	flui = 0.62 + 0.38 * flui + 0.08 * sin(TIME * 2.3 + ph * 2.0);
	// rocha: preta fosca, placa a placa um pouco diferente, borda perto da lava queimada (marrom avermelhado)
	vec3 col = mix(vec3(0.046, 0.042, 0.040), vec3(0.050, 0.052, 0.060), tom) * (0.45 + 1.1 * rel);
	col = mix(col, vec3(0.075, 0.08, 0.092), smoothstep(0.55, 0.8, rel) * 0.3);     // alto das placas: cinza azulado
	col = mix(col, vec3(0.06, 0.026, 0.014), exp(-d / 0.45) * 0.6);
	// placa quente: o calor volta para as rachaduras conforme ela esfria (vermelho escuro até o preto)
	float hl = heat * exp(-d / (0.35 + 1.25 * heat)) * clamp(1.7 - 2.0 * rel, 0.25, 1.0);
	vec3 em = mix(vec3(0.24, 0.022, 0.003), vec3(0.62, 0.1, 0.012), hl) * hl;
	// halo da lava na beira da rocha
	em += vec3(0.75, 0.072, 0.0105) * exp(-d / 0.22) * flui * 0.35;
	// brasas perto das rachaduras
	float br = wf * brasa(vec2(rp.x, rp.z), px) + ws * brasa(vec2(rp.y + 0.5, rp.z + 0.3), px);
	em += vec3(2.2, 0.75, 0.12) * br * exp(-d / 0.6) * (1.0 - smoothstep(0.25, 0.6, px));
	// a lava: miolo mais quente nas rachaduras largas e nas poças; a borda sem serrilhado (1 px)
	float lm = clamp(s / max(px, 0.03) + 0.5, 0.0, 1.0);
	// dentro da rachadura a lava corre para baixo (manchas mais claras e mais escuras descendo)
	float corre = vnoise(vec2(mix(rp.x, rp.y, ws) * 1.1, (rp.z + TIME * 1.3) * 0.9));
	float tl = smoothstep(-0.02, 0.24, s) * flui * (0.72 + 0.56 * corre);
	// onde a onda enfraquece a lava esfria: escurece em crosta, com uns pontos ainda acesos
	float frio = smoothstep(0.6, 0.3, flui);
	em = mix(em, lava_cor(tl) * (0.35 + 0.65 * tl) * mix(1.0, 0.2 + 2.2 * corre * corre * corre, frio), lm);
	col = mix(col, vec3(0.02, 0.006, 0.002), lm);
	float k = rel;
	float ax = abs(rp.x);
	float front = smoothstep(-0.2, -0.45, ny);
	float back = smoothstep(0.2, 0.45, ny);
	float outer = smoothstep(0.5, 0.75, sd) * step(10.5, ax);
	float h = (rel - 0.5) * 0.45 * (1.0 - lm) - lm * 0.12;  // relevo (cm): placas abauladas, rachadura funda
	float sti = 0.0;         // costuras
	float shade = 1.0;       // sombra de dobra e de borda
	// joelho reforçado (frente): pano dobrado, um pouco mais escuro, costura em volta
	float dk = box(vec2(ax, rp.z), vec2(6.0, 41.0), vec2(15.0, 55.0));
	if (joelho > 0.5 && front > 0.0 && dk < 0.0) {
		shade *= mix(1.0, 0.86, front);
		h += 0.12 * front;
	}
	sti += stitch(dk, 0.45, rp, px) * front * joelho;
	// bolso cargo na lateral da coxa: caixa com lapela por cima
	float dp = box(vec2(rp.y, rp.z), vec2(-6.5, 54.0), vec2(4.5, 70.0));
	float dfl = box(vec2(rp.y, rp.z), vec2(-7.0, 66.0), vec2(5.0, 71.0));
	if (cargo > 0.5 && outer > 0.0) {
		if (dp < 0.0) {
			h += 0.35 * outer;
			shade *= 1.0 - 0.18 * outer * (1.0 - smoothstep(0.0, 1.2, -dp));   // borda do bolso
		}
		if (dfl < 0.0) {
			h += 0.25 * outer;
			shade *= 1.0 - 0.3 * outer * smoothstep(-1.0, 0.0, -abs(rp.z - 66.0) + 0.6);  // sombra embaixo da lapela
		}
		sti += (stitch(dp, 0.4, rp, px) + stitch(dfl, 0.4, rp, px)) * outer;
		// botão de pressão da lapela
		float bt = length(vec2(rp.y + 1.0, rp.z - 67.2));
		if (bt < 0.55) {
			col = mix(col, vec3(0.12, 0.12, 0.1), outer);
			h += 0.2 * outer;
		}
	}
	// bolsos da frente (corte inclinado) e braguilha
	float lp = dot(vec2(ax - 9.0, rp.z - 96.0), normalize(vec2(10.0, 5.0)));
	if (bolsos > 0.5 && front > 0.0 && rp.z > 85.0 && rp.z < wz - 3.6 && ax > 8.0 && ax < 15.5) {
		shade *= 1.0 - 0.22 * front * (1.0 - smoothstep(0.0, 0.25, abs(lp)));
		sti += stitch(-abs(lp), 0.5, rp, px) * front;
	}
	if (bolsos > 0.5 && rp.z > 81.0 && rp.z < wz - 3.6) {
		sti += linha_aa(rp.x - 2.9, 0.17, px) * pontos(rp.z * 1.5, px * 1.5) * front * step(rp.z, 96.0);
		shade *= 1.0 - 0.25 * front * (1.0 - smoothstep(0.0, 0.2, abs(rp.x))) ;
	}
	// bolsos de trás com lapela
	float db = box(vec2(ax, rp.z), vec2(4.0, 81.0), vec2(13.5, 92.0));
	float dbf = box(vec2(ax, rp.z), vec2(3.6, 89.0), vec2(13.9, 93.0));
	if (bolso_tras > 0.5 && back > 0.0) {
		if (db < 0.0) h += 0.25 * back;
		if (dbf < 0.0) {
			h += 0.2 * back;
			shade *= 1.0 - 0.28 * back * smoothstep(-1.0, 0.0, -abs(rp.z - 89.0) + 0.6);
		}
		sti += (stitch(db, 0.4, rp, px) + stitch(dbf, 0.4, rp, px)) * back;
	}
	// barra: costura dupla
	float dh = rp.z - cuff;
	if (desfiado > 0.0) {
		// desfiada: sem a costura; fios soltos (0,14 cm) da trama clara, cada um com um comprimento (0,35 a 1,45 cm), metade
		// deles aparecendo, e a beirada gasta embaixo; de longe vira a média (senão pisca)
		vec3 hf = hash33(vec3(floor((rp.x + rp.y * 0.7) * 7.0), floor(rp.y * 2.0 - rp.x * 0.5), 3.0));
		float lf = 0.35 + 1.1 * hf.y;
		float fl = (1.0 - smoothstep(lf - 0.2, lf, dh)) * step(0.5, hf.x) * (0.45 + 0.4 * hf.z);
		float fi = max(fl, 0.55 * (1.0 - smoothstep(0.0, 0.35, dh)));
		fi = mix(fi, 0.3 * (1.0 - smoothstep(0.3, 1.4, dh)), smoothstep(0.15, 0.4, px));
		col = mix(col, vec3(0.62, 0.62, 0.58), fi * desfiado);
		sti += (linha_aa(dh - 1.6, 0.17, px) + linha_aa(dh - 2.1, 0.17, px)) * pontos((rp.x + rp.y) * 1.5, px * 2.1) * (1.0 - desfiado);
	} else {
		sti += (linha_aa(dh - 1.6, 0.17, px) + linha_aa(dh - 2.1, 0.17, px)) * pontos((rp.x + rp.y) * 1.5, px * 2.1);
	}
	shade *= 0.8 + 0.2 * smoothstep(0.0, 0.8, dh);
	// dobras: pano amontoado na barra (calça comprida; na bermuda a barra fica solta e quase lisa: as dobras viravam
	// listras claras atravessadas na perna), atrás do joelho, na virilha e no quadril
	h += smoothstep(cuff + 17.0, cuff + 2.0, rp.z) * sin(rp.z * 1.25 + sin(rp.x * 0.5 + rp.y * 0.4) * 1.6) * mix(0.3, 0.06, smoothstep(20.0, 35.0, cuff));
	h += back * smoothstep(5.0, 0.0, abs(rp.z - 48.0)) * sin(rp.z * 1.9 + rp.x * 0.3) * 0.3;
	h += front * smoothstep(9.0, 0.0, abs(rp.z - 83.0)) * smoothstep(12.0, 3.0, ax) * sin((rp.z + ax * 1.3) * 0.9) * 0.14;
	h += sin(rp.z * 0.45 + rp.x * 0.2) * 0.05;
	col *= shade;
	// cinto tático: fita preta com fivela de metal na frente e passadores camuflados por cima
	if (cinto > 0.5 && cinto < 1.5 && cinto_cor.a <= 0.0 && rp.z > wz - 3.7) {
		vec3 web = vec3(0.05, 0.05, 0.05) * (0.8 + 0.5 * texture(malha, vec2(rp.x * 2.0, rp.z) * 0.2).r);
		float loop = linha_aa(ax - 8.5, 1.2, px) + linha_aa(ax - 15.0, 1.2, px) + back * linha_aa(ax, 1.2, px);
		col = mix(web, col, clamp(loop, 0.0, 1.0));
		h += (0.25 + 0.15 * clamp(loop, 0.0, 1.0)) * (acabamento > 0.5 ? rampa(rp.z - (wz - 3.7), px) : 1.0);
		float bk = box(vec2(rp.x, rp.z), vec2(-3.3, wz - 3.9), vec2(3.3, wz + 0.2));
		if (front > 0.3 && bk < 0.0) {
			col = vec3(0.32, 0.32, 0.3) * (0.7 + 0.6 * smoothstep(-0.8, 0.0, bk));
			h += 0.4;
		}
	}
	// cós de elástico (sem cinto): faixa lisa de rocha preta, sem rachaduras, com um fio de lava na borda de baixo
	if (cinto < 0.5 && rp.z > wz - 4.3) {
		float fb = smoothstep(wz - 4.3, wz - 3.9, rp.z);
		col = mix(col, vec3(0.022, 0.021, 0.024) * (0.9 + 0.2 * rel), fb);
		em *= 1.0 - fb;
		rough_l = mix(rough_l, 0.62, fb);
		h = mix(h, 0.2 + (rel - 0.5) * 0.04, fb);
		em += vec3(2.0, 0.55, 0.05) * linha_aa(rp.z - (wz - 4.0), 0.22, px) * (0.55 + 0.45 * flui);
		if (cordao > 0.5) {
			float ec = max(px, 0.2);
			float cd = front * (1.0 - smoothstep(0.35 - 0.5 * ec, 0.35 + 0.5 * ec, abs(rp.z - (wz - 2.0) + 0.0) + max(0.0, ax - 2.5) * 0.8))
				* clamp(0.7 / ec, 0.0, 1.0);
			col = mix(col, vec3(0.85, 0.83, 0.8), cd * step(ax, 4.5));
			col = mix(col, vec3(0.85, 0.83, 0.8), front * linha_aa(ax - 1.8, 0.7, px) * step(wz - 10.0, rp.z) * step(rp.z, wz - 2.0));
		}
	}
	// cós de jeans (cinto 2, e por baixo do cinto fino): faixa do próprio tecido com pesponto em cima e embaixo, passadores
	// e botão de metal na frente
	if ((cinto > 1.5 || (cinto > 0.5 && cinto_cor.a > 0.0)) && rp.z > wz - 3.8) {
		float dcs = rp.z - (wz - 3.6);
		sti += (linha_aa(dcs - 0.35, 0.15, px) + linha_aa(wz - rp.z - 0.35, 0.15, px)) * pontos((rp.x + rp.y) * 1.6, px * 2.1);
		col *= 0.9 + 0.1 * smoothstep(0.0, 0.5, dcs);     // sombrinha embaixo do cós
		h += 0.15 * rampa(rp.z - (wz - 3.8), px);
		float loop = linha_aa(ax - 8.5, 1.0, px) + linha_aa(ax - 15.0, 1.0, px) + back * linha_aa(ax, 1.0, px);
		h += 0.12 * clamp(loop, 0.0, 1.0);
		float bt = length(vec2(rp.x - 0.4, rp.z - (wz - 1.8)));
		if (front > 0.3 && bt < 0.75 && cinto_cor.a <= 0.0) {
			col = botao(bt, 0.75);
			h += 0.3;
		}
	}
	// botões de metal subindo pela braguilha
	if (botoes > 0.5 && front > 0.3) {
		float z0 = 86.0;
		float z1 = wz - 4.6;
		float passo = (z1 - z0) / max(botoes - 1.0, 1.0);
		float i = clamp(floor((rp.z - z0) / passo + 0.5), 0.0, botoes - 1.0);
		float bt = length(vec2(rp.x - 0.4, rp.z - (z0 + i * passo)));
		if (bt < 0.6) {
			col = botao(bt, 0.6);
			h += 0.25;
		}
	}
	// cinto fino colorido: couro com fivelinha de metal na frente; os passadores do tecido passam por cima
	if (cinto_cor.a > 0.0) {
		float c1 = wz - 0.6;
		float c0 = c1 - cinto_cor.a;
		if (rp.z > c0 && rp.z < c1) {
			float couro = 0.85 + 0.3 * texture(malha, vec2(rp.x * 1.5 + rp.y, rp.z) * 0.25).r;
			float bd = min(rp.z - c0, c1 - rp.z);
			vec3 cc = cinto_cor.rgb * couro * (0.75 + 0.25 * smoothstep(0.0, 0.25, bd));
			float loop = linha_aa(ax - 8.5, 1.0, px) + linha_aa(ax - 15.0, 1.0, px) + back * linha_aa(ax, 1.0, px);
			col = mix(cc, col, clamp(loop, 0.0, 1.0));
			h += 0.2 * rampa(rp.z - c0, px) * rampa(c1 - rp.z, px);
		}
		// fivela: aro de metal em volta da ponta do cinto, com o pino no meio
		float fb = box(vec2(rp.x, rp.z), vec2(-1.3, c0 - 0.35), vec2(1.3, c1 + 0.35));
		if (front > 0.3 && fb < 0.0 && (fb > -0.4 || abs(rp.x) < 0.15)) {
			col = vec3(0.78, 0.74, 0.66) * (0.7 + 0.5 * smoothstep(-0.4, 0.0, fb));
			h += 0.3;
		}
	}
	// barra de elástico canelado (jogger)
	if (punho > 0.0 && rp.z < cuff + 5.0) {
		col *= 0.78 + 0.3 * (0.5 + 0.5 * sin((rp.x + rp.y) * 4.5) * (1.0 - smoothstep(0.22, 0.45, px)));
		h += 0.15;
	}
	// filete na lateral (do cós até a barra)
	if (vivo.a > 0.0) {
		float vb = smoothstep(0.75, 0.85, sd) * step(cuff + (punho > 0.0 ? 5.0 : 0.0), rp.z) * step(rp.z, wz - 4.0);
		if (acabamento > 0.5) {
			// só do lado de fora: a lateral de dentro da perna também fica de lado. Eixo da perna nas medidas de referência
			// (quadril, joelho, tornozelo: |x| 8,8 / 11 / 11,7)
			float ex = rp.z > 49.7 ? mix(10.95, 8.84, (rp.z - 49.7) / 39.82) : mix(11.7, 10.95, (rp.z - 10.16) / 39.54);
			vb *= smoothstep(ex - 0.5, ex + 1.5, ax);
		}
		float vy = abs(rp.y + 0.5);
		// mais fino que um pixel: fica mais largo e mais fraco (a mesma quantidade de cor), sem virar pontinhos
		float ev = max(px, 0.4);
		col = mix(col, vivo.rgb, vb * (1.0 - smoothstep(vivo.a - 0.5 * ev, vivo.a + 0.5 * ev, vy)) * clamp(2.0 * vivo.a / ev, 0.0, 1.0));
	}
	col = mix(col, col * 0.55 + vec3(0.02), clamp(sti, 0.0, 1.0) * 0.6);
	// paetê (0,45 cm): cada um virado para um lado; acende quando reflete a luz (de cima, um pouco da frente) para a
	// câmera, então muda a cada movimento. De longe (paetê menor que um pixel) vira um brilho fraco por igual, sem piscar
	vec3 glint = vec3(0.0);
	if (cintila > 0.0) {
		vec3 hs = hash33(floor(rp * 2.2));
		// paetê redondo no meio da célula (uns maiores, outros menores); entre eles o pano, mais escuro
		float lt = 1.0 - smoothstep(0.36, 0.46, length(fract(rp * 2.2) - 0.5));
		lt = mix(lt, 0.7, smoothstep(0.2, 0.45, px));
		col *= mix(1.0, mix(0.7, 0.82 + 0.36 * hs.x, lt), cintila);
		vec3 nc = normalize(NORMAL + (hs - 0.5) * 1.1);
		float g = pow(max(dot(nc, normalize(VIEW + vec3(0.25, 0.75, 0.35))), 0.0), 40.0) * (0.75 + 0.25 * sin(TIME * 2.5 + hs.z * 40.0));
		glint = mix(col, vec3(1.0), 0.6) * mix(g * 2.2 * lt, 0.1, smoothstep(0.25, 0.7, px)) * cintila;
	}
	if (!FRONT_FACING) {
		col *= 0.45;
		em = vec3(0.0);
		glint = vec3(0.0);
	}
	h = (h + (k - 0.5) * 0.04 - sti * 0.02) * 0.01;
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpy, NORMAL);
	vec3 r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	// pano quase de lado para a câmera (borda da silhueta): o relevo pela tela vira ruído claro, então some. Também numa
	// quina da malha (pano passando por cima do cós, barra dobrada): lá a face de verdade do triângulo fica longe da normal
	// lisa, a conta acima dividia por quase zero e acendia pontinhos claros ao longo da quina. A inclinação do relevo
	// nunca passa de uns 30 graus
	vec3 fn = cross(dpx, dpy);
	float fl = length(fn);
	fn = fl > 1e-14 ? fn / fl : NORMAL;
	grad *= smoothstep(0.08, 0.35, abs(dot(NORMAL, VIEW))) * smoothstep(0.08, 0.35, abs(dot(fn, VIEW)))
		* smoothstep(0.55, 0.85, abs(dot(fn, NORMAL)));
	vec3 tilt = grad * 1.6 / max(abs(det), 1e-14);
	tilt *= min(1.0, 0.6 / max(length(tilt), 1e-6));
	NORMAL = normalize(NORMAL - tilt);
	ALBEDO = col;
	float rough = rough_l;
	float spec = 0.3;
	if (brilho > 0.0 || cintila > 0.0) {
		// cetim, couro, veludo e paetê: menos áspero e mais reflexo
		float lis = max(brilho, cintila * 0.8);
		rough = mix(rough_l, 0.32, lis);
		spec = mix(0.25, 0.6, lis);
	}
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = em * forca + glint;
	RIM = 0.25 * rim_pano(dot(NORMAL, VIEW), rough);
	RIM_TINT = 0.6;
}
