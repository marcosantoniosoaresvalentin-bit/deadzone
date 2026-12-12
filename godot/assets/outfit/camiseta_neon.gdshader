// Camiseta Batida Neon (lendária): camiseta preta de algodão com tubos de neon que acendem no ritmo de uma batida
// (120 por minuto). Na frente, um equalizador de sete barras dentro de uma moldura rosa; nas costas, um alto-falante
// ciano que solta ondas de som em arcos a cada batida; anéis de neon nas mangas piscam junto. É a camiseta.gdshader
// (mesmo pano, costuras e dobras) com os tubos desenhados por cima, em centímetros do corpo.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D estampa : source_color, filter_linear_mipmap, hint_default_transparent;   // sem estampa: nada
uniform sampler2D malha : filter_linear_mipmap, repeat_enable;
uniform vec3 sway = vec3(0.0);       // deslocamento da barra (espaço do modelo, cm)
uniform float flutter = 0.0;         // vento: 0 parado, 1 correndo, mais na queda livre
uniform vec3 cor = vec3(0.03, 0.03, 0.034);
// área da estampa (cm): centro x, topo z, tamanho, frente/costas
uniform vec3 fr = vec3(0.0, 144.0, 29.0);
uniform vec3 br = vec3(0.0, 145.0, 32.0);
uniform vec4 faixa = vec4(0.0);      // faixa diagonal: cor + largura (cm); 0 = sem
uniform float sleeve = 19.0;         // comprimento da manga (cm)
uniform float brilho = 0.0;          // o vermelho da estampa acende
uniform vec4 listras = vec4(0.0);    // listras horizontais: cor + altura de cada faixa (cm); 0 = sem
// estampa corrida (o pano inteiro: tie-dye, xadrez, camuflado, pichação): imagem que se repete a cada pesc cm, vista de
// frente/de trás, de lado e de cima (no lugar da cor lisa); 0 = sem
uniform sampler2D padrao : source_color, filter_linear_mipmap, repeat_enable;
uniform float pesc = 0.0;
uniform vec4 manga = vec4(0.0);      // mangas de outra cor: cor + 1; 0 = da cor do resto

// membros que empurram o pano para fora (scripts/pano.gd põe a cada quadro; espaço do modelo, cm): cilindro de a até b
// (pontas retas; a.w negativo: meia esfera em a; a = b: esfera) com raio de |a.w| até b.w. Cada vértice traz a distância dele até cada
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

// da cintura para baixo o pano ganha da calça por 1 cm na profundidade (a mesma posição na tela, só mais perto da
// câmera): a calça que encosta por dentro quando a coxa sobe ou o tronco gira não aparece em pintas pela camiseta.
// Só na câmera: a sombra do sol é ortogonal e lá nada muda (senão a camiseta se sombrearia)
vec4 sobre_calca(mat4 mv, mat4 pr, vec3 v, float z) {
	vec4 vp = mv * vec4(v, 1.0);
	float k = smoothstep(124.0, 116.0, z) * step(0.5, abs(pr[2][3]));
	vp.xyz -= normalize(vp.xyz) * (k * length(mv[0].xyz));
	return pr * vp;
}

varying vec3 rp;
varying float ny;
varying float sd;
varying float sw;
varying float t2v;

void vertex() {
	rp = vec3(UV2.x, UV.x, UV2.y);
	ny = COLOR.g * 2.0 - 1.0;
	sd = COLOR.b;
	sw = COLOR.r;
	t2v = UV.y;
	vec3 d = sway * sw;
	// ondas que correm pelo pano com o vento
	float ph = TIME * (7.0 + 5.0 * flutter) - rp.z * 0.32 + rp.x * 0.21 + rp.y * 0.17;
	float rip = (sin(ph) * 0.65 + sin(ph * 1.9 + 1.3) * 0.35) * flutter * sw * 0.9;
	d += NORMAL * rip;
	// nunca entra no corpo: o que apontar para dentro é quase todo cancelado
	float inw = dot(d, NORMAL);
	if (inw < 0.0) {
		d -= NORMAL * inw * 0.9;
	}
	VERTEX = empurra(VERTEX + d, CUSTOM0, CUSTOM1);
	// dobra o sombreado junto com a onda
	NORMAL = normalize(NORMAL + (TANGENT * cos(ph)) * flutter * sw * 0.35);
	POSITION = sobre_calca(MODELVIEW_MATRIX, PROJECTION_MATRIX, VERTEX, rp.z);
}

// dobras do pano (cm): horizontais na barriga e na barra, diagonais nos lados, anéis nas mangas; mexem com o balanço
float folds(vec3 p, float side, float t2) {
	float z = p.z;
	float wb = smoothstep(124.0, 100.0, z);
	float h = wb * sin(z * 0.62 + 1.4 * sin(p.x * 0.17 + 0.8) + sway.y * 0.25) * 0.32;
	h += side * smoothstep(132.0, 96.0, z) * sin((z + p.y * 0.9) * 0.48 + sway.x * 0.3) * 0.28;
	h += step(0.01, t2) * sin(t2 * 13.0 + p.y * 0.4) * 0.22 * smoothstep(0.1, 0.6, t2);
	h += (1.0 - wb) * sin(p.x * 0.35 + z * 0.12) * 0.06;
	return h;
}

float knit(vec3 p, float side) {
	float a = texture(malha, vec2(p.x, p.z) * 0.085).r;
	float b = texture(malha, vec2(p.y, p.z) * 0.085).r;
	return mix(a, b, side);
}

// linha de largura w (cm) a d cm do meio dela, sem serrilhado (px = tamanho de um pixel da tela no pano, cm): com o
// pixel maior que a linha ela fica mais larga e mais fraca (a mesma quantidade de cor). Sem isso a costura e a gola
// viram pontinhos claros que piscam e parecem furos no pano
float linha_aa(float d, float w, float px) {
	float e = max(px, 1e-3);
	return (1.0 - smoothstep(0.5 * (w - e), 0.5 * (w + e), abs(d))) * clamp(w / e, 0.0, 1.0);
}

// pontos da costura (tracejado de período 1 em s; ps = um pixel na mesma medida): de longe vira a média
float pontos(float s, float ps) {
	return mix(step(0.5, fract(s)), 0.5, smoothstep(0.3, 0.6, ps));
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

// cava da manga (cm, > 0 = manga): linha limpa do alto do ombro até o sovaco, como a costura de verdade (a marca de
// manga que vem da malha, t2v, nasce no meio dos triângulos e deixava a borda serrilhada)
float cava(vec3 p) {
	return abs(p.x) - (20.5 + 0.114 * (p.z - 147.0));
}

// padrão corrido na manga: o tubo do braço desenrolado (braço e antebraço, medidas de referência), a emenda embaixo,
// virada para o corpo; desenho em pé ao longo do braço e sem espelhar nos dois lados
vec2 manga_uv(vec3 p) {
	float s = p.x < 0.0 ? -1.0 : 1.0;
	vec3 omb = vec3(19.0 * s, 1.0, 141.0);
	vec3 cot = vec3(41.61 * s, 1.92, 122.99);
	vec3 eixo = normalize(cot - omb);
	float l1 = length(cot - omb);
	vec3 o = omb;
	float al = dot(p - omb, eixo);
	if (al > l1) {
		eixo = normalize(vec3(58.76 * s, -8.09, 104.56) - cot);
		o = cot;
		al = l1 + dot(p - cot, eixo);
	}
	vec3 r = (p - o) - dot(p - o, eixo) * eixo;
	vec3 b1 = normalize(vec3(0.0, 1.0, 0.0) - eixo.y * eixo);
	vec3 b2 = cross(eixo, b1) * s;
	return vec2(atan(dot(r, b1), dot(r, b2)) * 6.0 * s, al);
}

// neon: d = distância até o meio do tubo (cm); devolve (núcleo, halo). O núcleo é o vidro aceso, o halo a luz no pano
vec2 tubo(float d, float px) {
	float rt = 0.3;
	float core = (1.0 - smoothstep(rt * 0.35, rt + px, d)) * clamp(2.0 * rt / max(px, 1e-3), 0.0, 1.0);
	float halo = exp(-d / 0.8) * 0.45 + exp(-d / 2.5) * 0.12;
	return vec2(core, halo);
}

float caixa_r(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	// dobra do pano virada de costas para a câmera no meio do pano de fora (o rego no meio da barra de trás, sovaco): a
	// Godot vira a normal das faces de trás e o sol acendia essa lasca como um risco claro. Se a normal virada aponta para
	// longe da câmera é dobra (o lado de dentro de verdade, visto pela gola, pela manga ou por baixo da barra, aponta para
	// ela): volta a ser pano de fora, com a mesma luz do pano em volta
	bool dentro = !FRONT_FACING && dot(NORMAL, VIEW) > 0.0;
	if (!FRONT_FACING && !dentro) {
		NORMAL = -NORMAL;
	}
	float px = max(length(dFdx(rp)), length(dFdy(rp)));
	float side = clamp(sd * 1.4 - 0.2, 0.0, 1.0);
	float k = knit(rp, side);
	vec3 pano = cor;
	// 1 = manga (a barriga e o quadril nunca entram, só a manga comprida desce tanto)
	float msl = (rp.z > 120.0 || t2v > 0.3) ? smoothstep(-px, px, cava(rp)) : 0.0;
	if (pesc > 0.0) {
		// corpo: projeção de frente (de trás sem espelhar), de lado (dos dois lados sem espelhar) e de cima, misturadas
		// pela normal de descanso; as costuras entre elas ficam nas quinas do corpo. As leituras ficam fora de "if" que
		// muda de pixel para pixel: o nível do mipmap sai das derivadas, que em GPU de celular vêm erradas dentro deles
		float nz = sqrt(max(0.0, 1.0 - ny * ny - sd * sd));
		vec3 wv = pow(vec3(abs(ny), sd, nz), vec3(4.0));
		wv /= max(wv.x + wv.y + wv.z, 1e-4);
		vec3 a = wv.x * texture(padrao, vec2(ny > 0.0 ? -rp.x : rp.x, -rp.z) / pesc).rgb
			+ wv.y * texture(padrao, vec2(rp.x < 0.0 ? -rp.y : rp.y, -rp.z) / pesc + vec2(0.37, 0.11)).rgb
			+ wv.z * texture(padrao, rp.xy / pesc + vec2(0.61, 0.23)).rgb;
		pano = mix(a, texture(padrao, manga_uv(rp) / pesc + vec2(0.13, 0.71)).rgb, msl);
	}
	if (manga.a > 0.0) {
		pano = mix(pano, manga.rgb, msl);
	}
	vec3 base = pano * (0.78 + 0.45 * k);
	if (listras.a > 0.0) {
		// borda da listra com um pixel de largura; com a listra mais fina que uns dois pixels (personagem longe) vira a
		// mistura das duas cores (antes as listras piscavam em faixas tortas)
		float per = listras.a * 2.0;
		float lw = max(0.04, px / per);
		float lf = smoothstep(0.5 - lw, 0.5 + lw, abs(fract(rp.z / per) - 0.5) * 2.0);
		lf = mix(lf, 0.5, smoothstep(0.25, 0.5, px / per));
		base = mix(base, listras.rgb * (0.78 + 0.45 * k), lf);
	}
	// estampa: frente (caveira, 29 cm) e costas (DEADZONE, 32 cm)
	float pa = 0.0;
	vec3 pc = vec3(0.0);
	if (ny < -0.2) {
		vec2 u = vec2((rp.x - fr.x) / fr.z + 0.5, (fr.y - rp.z) / fr.z);
		if (u.x > 0.0 && u.x < 1.0 && u.y > 0.0 && u.y < 1.0) {
			vec4 s = texture(estampa, vec2(u.x * 0.5, u.y));
			pa = s.a * smoothstep(-0.2, -0.45, ny);
			pc = s.rgb;
		}
	} else if (ny > 0.2) {
		vec2 u = vec2((br.x - rp.x) / br.z + 0.5, (br.y - rp.z) / br.z);
		if (u.x > 0.0 && u.x < 1.0 && u.y > 0.0 && u.y < 1.0) {
			vec4 s = texture(estampa, vec2(0.5 + u.x * 0.5, u.y));
			pa = s.a * smoothstep(0.2, 0.45, ny);
			pc = s.rgb;
		}
	}
	// gola canelada, barra e mangas com costura dupla (distâncias em cm até cada borda)
	float dcol = 150.2 + 0.085 * rp.x * rp.x - 2.6 * smoothstep(-2.0, -9.0, rp.y) - rp.z;
	float dhem = rp.z - 93.0;   // barra (scripts/outfit.gd HEM)
	float dslv = t2v > 0.01 ? (1.0 - t2v) * sleeve : 99.0;
	// faixa diagonal (frente e costas, passa pelo ombro direito até o quadril esquerdo)
	if (faixa.a > 0.0) {
		float dd = abs(rp.x * 0.8 + (rp.z - 118.0) * (ny < 0.0 ? 1.0 : -1.0));
		float fb = 1.0 - smoothstep(faixa.a - 0.25, faixa.a + 0.25, dd);
		base = mix(base, faixa.rgb * (0.82 + 0.3 * k), fb * step(t2v, 0.01));
	}
	float rib = 1.0 - smoothstep(1.7, 2.1, dcol);
	float band = max(rib, max(1.0 - smoothstep(2.2, 2.5, dhem), 1.0 - smoothstep(2.0, 2.3, dslv)));
	float edge = min(dcol, min(dhem, dslv));
	float stitch = linha_aa(edge - 2.35, 0.24, px) + linha_aa(edge - 2.75, 0.19, px) * (1.0 - rib);
	stitch *= pontos((rp.x + rp.y + rp.z) * 1.6, px * 2.2);
	// canelado da gola: as listras somem quando ficam mais finas que dois pixels
	float ribs = rib * (0.5 + 0.5 * sin((rp.x * 1.0 + rp.y * 0.6) * 9.0) * (1.0 - smoothstep(0.25, 0.5, px * 1.7)));
	base *= 1.0 + 0.35 * ribs - 0.12 * band * (1.0 - rib);
	// fio da costura: um tom mais claro no pano escuro e mais escuro no pano claro (nunca brilha como um furo)
	vec3 fio = mix(base * 1.8 + vec3(0.015), base * 0.7, smoothstep(0.15, 0.45, dot(base, vec3(0.3, 0.59, 0.11))));
	base = mix(base, fio, clamp(stitch, 0.0, 1.0) * 0.75);
	// tinta de silk segue a trama do tecido
	pa *= smoothstep(0.05, 0.35, k + 0.25);
	vec3 col = mix(base, pc * (0.86 + 0.16 * k), pa);
	if (dentro) {
		col = cor * 0.55;
		pa = 0.0;
	}
	// relevo: dobras + trama, transformados em normal pelas derivadas da tela
	float h = (folds(rp, side, t2v) + (k - 0.5) * 0.035 + ribs * 0.05 - stitch * 0.03) * 0.01;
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
	// ---- neon ----
	vec3 ROSA = vec3(1.0, 0.12, 0.5);
	vec3 CIANO = vec3(0.1, 0.85, 1.0);
	vec3 AMAR = vec3(1.0, 0.82, 0.12);
	float bt = TIME * 2.0;                       // batidas
	float fb = fract(bt);
	float kick = exp(-fb * 5.0);
	vec3 em = vec3(0.0);
	vec3 vidro = vec3(0.0);
	float vid = 0.0;
	float frontn = smoothstep(-0.2, -0.45, ny);
	float backn = smoothstep(0.2, 0.45, ny);
	if (t2v <= 0.01) {
		vec2 q = vec2(rp.x, rp.z);
		if (frontn > 0.0) {
			// moldura
			vec2 t = tubo(abs(caixa_r(q - vec2(0.0, 123.5), vec2(10.0, 10.5), 2.6)), px);
			em += frontn * ROSA * (t.x * 2.6 + t.y) * (0.75 + 0.25 * kick);
			vid += frontn * t.x;
			vidro += frontn * t.x * ROSA;
			// equalizador: 7 barras que pulam na batida, com o pico amarelo em cima
			for (int i = 0; i < 7; i++) {
				float fi = float(i);
				float x = -6.9 + fi * 2.3;
				float b0 = floor(bt);
				float alto = mix(h21(vec2(b0 - 1.0, fi)), h21(vec2(b0, fi)), smoothstep(0.0, 0.12, fb));
				alto = 0.25 + 0.75 * alto * (0.55 + 0.45 * kick) * (1.0 - 0.25 * abs(fi - 3.0) / 3.0);
				float z0 = 115.5;
				float z1 = z0 + 15.0 * alto;
				vec2 tb = tubo(length(vec2(q.x - x, q.y - clamp(q.y, z0, z1))), px);
				vec3 cb = mix(CIANO, vec3(0.45, 0.3, 1.0), smoothstep(z0, z0 + 15.0, q.y));
				em += frontn * cb * (tb.x * 2.4 + tb.y * 0.8);
				vid += frontn * tb.x;
				vidro += frontn * tb.x * cb;
				// vidro apagado da barra (de cima do aceso até o topo)
				float off = (1.0 - smoothstep(0.1, 0.3 + px, length(vec2(q.x - x, q.y - clamp(q.y, z1, z0 + 15.0))))) * step(z1 + 0.4, q.y);
				vidro += frontn * off * vec3(0.12, 0.14, 0.16);
				vid += frontn * off * 0.6;
				vec2 tp2 = tubo(length(q - vec2(x, z0 + 15.0 * min(1.0, alto + 0.08) + 0.9)), px);
				em += frontn * AMAR * (tp2.x * 2.4 + tp2.y * 0.6);
				vid += frontn * tp2.x;
				vidro += frontn * tp2.x * AMAR;
			}
		}
		if (backn > 0.0) {
			// alto-falante: anel ciano com o miolo que pula, ondas em arcos que saem a cada batida
			vec2 c = q - vec2(0.0, 124.0);
			float r = length(c);
			vec2 t1 = tubo(abs(r - 4.2), px);
			em += backn * CIANO * (t1.x * 2.4 + t1.y) * (0.7 + 0.3 * kick);
			vid += backn * t1.x;
			vidro += backn * t1.x * CIANO;
			vec2 t2 = tubo(max(r - (1.0 + 0.9 * kick), 0.0), px);
			em += backn * ROSA * (t2.x * 2.6 + t2.y * 0.8);
			vid += backn * t2.x;
			vidro += backn * t2.x * ROSA;
			float ang = abs(atan(c.y, abs(c.x)));
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				float R = 7.5 + fk * 3.4;
				float lit = smoothstep(fk * 0.18, fk * 0.18 + 0.06, fb) * (1.0 - smoothstep(fk * 0.18 + 0.3, fk * 0.18 + 0.55, fb));
				float arc = step(ang, 0.85);
				vec2 ta = tubo(abs(r - R) + max(ang - 0.85, 0.0) * R, px);
				vec3 ca = k == 0 ? ROSA : (k == 1 ? AMAR : CIANO);
				em += backn * ca * (ta.x * 2.4 + ta.y) * (0.15 + 0.85 * lit) * arc;
				vid += backn * ta.x * arc;
				vidro += backn * ta.x * arc * mix(vec3(0.15), ca, 0.25 + 0.75 * lit);
			}
		}
	} else {
		// anéis nas mangas
		float L = t2v * sleeve;
		vec2 tr = tubo(abs(L - (sleeve - 3.6)), px);
		em += CIANO * (tr.x * 2.2 + tr.y * 0.7) * (0.35 + 0.65 * kick);
		vid += tr.x;
		vidro += tr.x * CIANO;
	}
	if (dentro) {
		em = vec3(0.0);
		vid = 0.0;
	}
	vid = clamp(vid, 0.0, 1.0);
	col = mix(col, clamp(vidro, 0.0, 1.0) * 0.8 + vec3(0.05), vid);
	ALBEDO = col;
	EMISSION = em * 1.6;
	float rough = mix(mix(0.93, 0.62, pa), 0.25, vid);
	ROUGHNESS = rough;
	SPECULAR = mix(0.25, 0.4, pa);
	// brilho de algodão na borda (luz rasante)
	RIM = 0.35 * (1.0 - pa) * rim_pano(dot(NORMAL, VIEW), rough);
	RIM_TINT = 0.7;
}
