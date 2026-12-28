// Conjunto Sereia Abissal, parte de cima (lendária; também no Dead Pass da Temporada 1, nível 195): vestido-túnica de
// escamas em meia-lua que mudam do azul-petróleo ao violeta com o ângulo de visão e devagar com o tempo, brilho de
// nácar na borda de cada escama, pontos de luz azul-claros subindo como bolhas e acabamento azul-marinho com fio de
// pérola na gola, nas mangas e na barra (a última fileira de escamas termina em meia-lua por cima da faixa da barra).
// É a camiseta.gdshader (mesmo corte, pano, caps e costuras) com a cor desenhada aqui, em centímetros do corpo.
// Posição de descanso (cm) vem em UV2 (x, z) e UV.x (y); COLOR.r = quanto o pano balança, COLOR.g = normal y de
// descanso (frente/costas), COLOR.b = lado; UV.y = posição na manga (0 no ombro, 1 no punho).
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
// corte da personagem feminina (scripts/outfit.gd corte_cam; os padrões são o corte de sempre): altura da barra (cm);
// decote (x: 0 careca, 1 V, 2 U, 3 quadrado, 4 gola alta; y: fundo do decote em z, ou cm acima da careca na gola alta);
// cava da regata (x: meia largura do pano no alto do ombro, y: fundo debaixo do braço; 0 = tem manga)
uniform float barra = 93.0;
uniform vec2 gola = vec2(0.0);
uniform vec2 cava = vec2(0.0);
uniform float cintila = 0.0;         // paetê: brilhinhos que acendem com o movimento (0..1)
uniform float cetim = 0.0;           // cetim: pano liso que brilha (0..1)
// padrão corrido no tronco: 0 = projeções misturadas pela normal (as de sempre); 1 = frente e costas enroladas no tronco
// que se encontram na lateral, como as costuras de uma blusa (desenho regular, como poá, sem sair em dobro nas quinas)
uniform float costura = 0.0;

// membros que empurram o pano para fora (scripts/pano.gd põe a cada quadro; espaço do modelo, cm): cilindro de a até b
// (pontas retas; a.w negativo: meia esfera em a; a = b: esfera) com raio de |a.w| até b.w. Cada vértice traz a distância dele até cada
// cilindro parado (CUSTOM0, CUSTOM1) e o raio nunca passa disso: parado nada se mexe; a pele que vem por dentro (coxa que
// sobe, braço, canela) não atravessa a roupa
uniform vec4 cap_a[8];
uniform vec4 cap_b[8];
uniform int ncap = 0;

// ---- Sereia Abissal (lendária): cores lineares; as duas peças usam os mesmos valores ----
uniform vec3 cor_a = vec3(0.0, 0.19, 0.31);          // azul-petróleo
uniform vec3 cor_b = vec3(0.02, 0.08, 0.5);        // azul do fundo do mar
uniform vec3 cor_c = vec3(0.24, 0.035, 0.5);         // violeta
uniform vec3 cor_nacar = vec3(0.75, 0.86, 1.0);      // nácar das escamas e o fio de pérola dos acabamentos
uniform vec3 cor_bolha = vec3(0.42, 0.82, 1.0);      // pontos de luz que sobem
uniform vec3 cor_noite = vec3(0.006, 0.009, 0.03);   // azul-marinho quase preto (faixas e ciclista)
uniform float forca = 1.0;                           // intensidade das luzes (bolhas, nácar)
const float SER_NVOLTA = 60.0;    // escamas numa volta do corpo (inteiro: a volta fecha sem emenda nas costas)
const float SER_NBRACO = 19.0;    // escamas numa volta do braço (inteiro)
const float SER_H = 0.95;         // altura de uma fileira (cm); a escama mostra duas: ~1,9 x 1,9 cm
const float SER_YC = -1.5;        // meio do tronco (y, cm) para o ângulo em volta do corpo

vec3 empurra(vec3 v, vec4 l0, vec4 l1) {
	float lim[8] = float[8](l0.x, l0.y, l0.z, l0.w, l1.x, l1.y, l1.z, l1.w);
	// as duas coxas da camiseta (a.w negativo: meia esfera no quadril; a esquerda vem antes): a linha de um quadril ao outro
	// dá a frente de cada coxa nesta pose
	vec3 lr = vec3(0.0);
	int nq = 0;
	for (int i = 0; i < 8; i++) {
		if (i >= ncap) {
			break;
		}
		if (cap_a[i].w < 0.0) {
			lr = nq == 0 ? cap_a[i].xyz : lr - cap_a[i].xyz;
			nq++;
		}
	}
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
		float r = min(mix(ra, cap_b[i].w, t), abs(lim[i]));
		float l = length(d);
		// distância negativa (tools/pano_rig.gd, malhas da personagem feminina): o vértice fica na frente da coxa parado e
		// ela não o empurra para trás dela. Agachada, a coxa sobe e passa pela barra da frente, que ia para baixo da coxa e
		// aparecia por trás como uma faixa sob o bumbum: fica por dentro da coxa (escondida na calça)
		if (lim[i] < 0.0 && nq == 2 && l > 1e-3) {
			vec3 fc = cross(ab, lr);
			r *= smoothstep(-0.25, 0.0, dot(d, fc) / (l * max(length(fc), 1e-4)));
		}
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

// dobras do pano (cm): horizontais na barriga e na barra, diagonais nos lados, anéis nas mangas; mexem com o balanço.
// As faixas andam com a barra (túnica: descem; cropped: sobem e quase somem, o pano é curto)
float folds(vec3 p, float side, float t2) {
	float z = p.z;
	float bz = barra - 93.0;
	float fc = 1.0 - smoothstep(4.0, 20.0, bz);
	float wb = smoothstep(124.0 + bz, 100.0 + bz, z) * fc;
	float h = wb * sin(z * 0.62 + 1.4 * sin(p.x * 0.17 + 0.8) + sway.y * 0.25) * 0.32;
	h += side * smoothstep(132.0 + bz, 96.0 + bz, z) * fc * sin((z + p.y * 0.9) * 0.48 + sway.x * 0.3) * 0.28;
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
float cava_manga(vec3 p) {
	return abs(p.x) - (20.5 + 0.114 * (p.z - 147.0));
}

// máximo com o canto arredondado (k cm)
float smax(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (a - b) / k, 0.0, 1.0);
	return b + (a - b) * h + k * h * (1.0 - h);
}

// altura da gola (cm) em p, a mesma conta de scripts/outfit.gd _gola_z: careca de sempre; decote em V, U ou quadrado só
// na frente (|x| < 7,5) com o fundo em gola.y (nunca abaixo de 137); gola alta gola.y cm acima. inc = inclinação da
// borda do decote (a gola canelada fica com a mesma largura de pano nas laterais do V)
float gola_z(vec3 p, out float inc) {
	float crew = 150.2 + 0.085 * p.x * p.x - 2.6 * smoothstep(-2.0, -9.0, p.y);
	inc = 0.0;
	if (gola.x < 0.5) {
		return crew;
	}
	if (gola.x > 3.5) {
		return crew + gola.y;
	}
	float z0 = max(gola.y, 137.0);
	float ax = abs(p.x);
	float linha;
	float d;
	if (gola.x < 1.5) {
		linha = z0 + (153.5 - z0) * ax / 7.5;
		d = (153.5 - z0) / 7.5;
	} else if (gola.x < 2.5) {
		linha = z0 + (153.5 - z0) * (ax / 7.5) * (ax / 7.5);
		d = 2.0 * (153.5 - z0) * ax / 56.25;
	} else {
		linha = ax < 6.5 ? z0 : z0 + (ax - 6.5) * 12.0;
		d = ax < 6.5 ? 0.0 : 12.0;
	}
	float fw = smoothstep(-1.0, -6.0, p.y);
	inc = d * fw * step(linha, crew);
	return crew - fw * max(0.0, crew - linha);
}

// número pseudoaleatório por célula (sem seno: dá o mesmo na precisão menor do celular)
vec3 hash33(vec3 p3) {
	p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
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

// ---- Sereia Abissal: desenho (cm do corpo parado) ----
const float SER_PI = 3.14159265;

// número pseudoaleatório por escama (sem seno: dá o mesmo na precisão menor do celular)
float ser_h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// escamas em meia-lua: fileiras sobrepostas como telhas (a de cima por cima da de baixo), cada uma meia escama ao
// lado da outra. p em unidades da escama (x: 2 por escama, y: 1 por fileira; a escama é um círculo de raio 1 que
// mostra a borda redonda embaixo). nx = escamas numa volta: o índice dá a volta sem emenda.
// Devolve (posição dentro da escama, coluna, fileira)
vec4 ser_escama(vec2 p, float nx) {
	float j = floor(p.y) + 1.0;
	float o = mod(j, 2.0);
	float i = floor((p.x - o) * 0.5 + 0.5);
	vec2 q = p - vec2(2.0 * i + o, j);
	if (dot(q, q) > 1.0) {
		j -= 1.0;
		o = 1.0 - o;
		i = floor((p.x - o) * 0.5 + 0.5);
		q = p - vec2(2.0 * i + o, j);
	}
	return vec4(q, mod(i, nx), j);
}

// do azul-petróleo ao violeta passando pelo azul do fundo (t de 0 a 1)
vec3 ser_paleta(float t) {
	return mix(mix(cor_a, cor_b, smoothstep(0.0, 0.55, t)), cor_c, smoothstep(0.45, 1.0, t));
}

// nácar: branco-água que vira lilás
vec3 ser_nacar(float f) {
	return cor_nacar * mix(vec3(0.82, 1.0, 0.98), vec3(1.0, 0.86, 1.0), 0.5 + 0.5 * sin(f));
}

// fase da cor iridescente: muda com o ângulo de visão (nv = N.V) e devagar com o tempo, numa onda que sobe pelo corpo
float ser_fase(float nv, float z) {
	return 4.3 * (1.0 - nv) + TIME * 0.21 - z * 0.022;
}

// uma escama pintada. q, id = ser_escama; pxn = pixel em unidades da escama; fase = ser_fase. Devolve a cor;
// nac = quanto de nácar (brilho), hs = relevo (cm)
vec3 ser_pinta(vec2 q, vec2 id, float nv, float pxn, float fase, out float nac, out float hs) {
	float det = 1.0 - smoothstep(0.22, 0.55, pxn);          // de longe o desenho vira a média (sem cintilar)
	float rnd = ser_h21(id);
	float rnd2 = ser_h21(id + vec2(5.3, 9.1));
	float e = 1.0 - length(q);                                // até a borda redonda (0 nela)
	float dup = length(vec2(abs(q.x) - 1.0, q.y - 1.0)) - 1.0;   // até as escamas de cima (0 na borda delas)
	float ew = 0.05 + pxn;
	float ao = mix(0.45, 1.0, smoothstep(0.0, 0.13 + pxn, dup));                // risco fino de sombra embaixo da de cima
	float grad = mix(0.9, 1.14, smoothstep(0.7, -0.9, q.y));                    // mais clara na borda solta
	float rim = smoothstep(0.0, ew, e) * (1.0 - smoothstep(0.06, 0.22 + pxn, e));   // a borda pega a luz
	float lum = mix(1.0, ao * grad * (0.9 + 0.2 * rnd2), det);
	float f = fase + det * ((rnd - 0.5) * 1.4 + q.y * 0.5);
	vec3 c = ser_paleta(0.5 + 0.5 * sin(f)) * lum;
	// mancha de nácar: corre pela escama quando o ângulo muda
	vec2 hc = vec2((rnd - 0.5) * 0.7, mix(-0.62, 0.1, nv));
	float spot = exp(-dot(q - hc, q - hc) * 4.5) * ao;
	nac = det * (spot * 0.5 + rim * ao * 0.8);
	c += ser_nacar(f * 1.7 + 1.0) * nac * 0.32;
	hs = det * 0.1 * smoothstep(0.0, 0.45, e) * smoothstep(0.0, 0.5, dup);
	return c;
}

// bolhas de luz: colunas em volta (nc inteiro, sem emenda); em cada coluna bolhas espaçadas sobem devagar balançando.
// ang = ângulo em volta (rad), rr = cm por radiano, vv = altura (cm), sid = semente. Devolve (núcleo, halo)
vec2 ser_bolha(float ang, float rr, float vv, float nc, float sid, float px) {
	float cw = 2.0 * SER_PI / nc;
	float ci = floor(ang / cw);
	float cid = mod(ci, nc) + sid;
	float vel = 2.0 + 1.6 * ser_h21(vec2(cid, 3.7));                  // cm/s
	float per = 24.0 + 18.0 * ser_h21(vec2(cid, 8.1));                 // distância entre bolhas da coluna (cm)
	float y = vv - TIME * vel + per * ser_h21(vec2(cid, 1.9));
	float kb = floor(y / per);
	float hb = ser_h21(vec2(cid, kb));
	float fy = y - (kb + 0.5) * per;
	// a bolha e o halo (1,4 cm) cabem sempre dentro da coluna: nada é cortado na divisa entre colunas
	float dx = (ang - (ci + 0.5) * cw) * rr + (ser_h21(vec2(kb, cid + 7.0)) - 0.5) * max(cw * rr - 3.8, 0.0)
		+ 0.4 * sin(TIME * (1.1 + hb) + hb * 20.0);
	float d = length(vec2(dx, fy));
	float rb = 0.2 + 0.12 * ser_h21(vec2(kb + 3.0, cid));
	float on = step(0.4, hb) * (0.6 + 0.4 * sin(TIME * 1.7 + hb * 30.0));
	float nuc = (1.0 - smoothstep(rb * 0.35, rb + px, d)) * clamp(2.0 * rb / max(px, 1e-3), 0.0, 1.0);
	float hal = max(0.0, 1.0 - d / 1.4);
	return on * vec2(nuc, hal * hal);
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
	// 1 = manga (a barriga e o quadril nunca entram, só a manga comprida desce tanto); a regata não tem
	float msl = (cava.x <= 0.0 && (rp.z > 120.0 || t2v > 0.3)) ? smoothstep(-px, px, cava_manga(rp)) : 0.0;
	if (pesc > 0.0) {
		// corpo: projeção de frente (de trás sem espelhar), de lado (dos dois lados sem espelhar) e de cima, misturadas
		// pela normal de descanso; as costuras entre elas ficam nas quinas do corpo. As leituras ficam fora de "if" que
		// muda de pixel para pixel: o nível do mipmap sai das derivadas, que em GPU de celular vêm erradas dentro deles
		float nz = sqrt(max(0.0, 1.0 - ny * ny - sd * sd));
		vec3 wv = pow(vec3(abs(ny), sd, nz), vec3(4.0));
		wv /= max(wv.x + wv.y + wv.z, 1e-4);
		vec2 u1 = vec2(ny > 0.0 ? -rp.x : rp.x, -rp.z) / pesc;
		vec2 u2 = vec2(rp.x < 0.0 ? -rp.y : rp.y, -rp.z) / pesc + vec2(0.37, 0.11);
		// misturadas, as projeções ficam meio transparentes e desencontradas entre 35 e 55 graus (desenho regular, como
		// poá, aparece em dobro nas quinas)
		if (costura > 0.5) {
			// frente e costas: o pano enrolado num cilindro em volta do eixo do tronco (raio 17,5 cm: a frente e as costas
			// ficam a 15-16 cm dele, a lateral a 19-20), sem esticar nas quinas; as duas se encontram na lateral de verdade
			// (y = -1 cm, onde a normal de descanso fica de lado), como as costuras de uma blusa. Em cima dos ombros, a
			// projeção de cima. Trocas duras (um pixel): nada de duas imagens transparentes uma sobre a outra
			float yl = rp.y + 1.0;
			u1 = vec2(17.5 * atan(rp.x, -yl), -rp.z) / pesc;
			// costas na mesma altura da frente: listras deitadas se encontram na emenda lateral
			u2 = vec2(17.5 * atan(-rp.x, yl), -rp.z) / pesc + vec2(0.37, 0.0);
			float eb = max(fwidth(yl), 1e-3);
			float wb = smoothstep(-eb, eb, yl);
			float et = max(fwidth(nz), 1e-3);
			float wt = smoothstep(0.78 - et, 0.78 + et, nz);
			wv = vec3((1.0 - wb) * (1.0 - wt), wb * (1.0 - wt), wt);
		}
		vec3 a = wv.x * texture(padrao, u1).rgb
			+ wv.y * texture(padrao, u2).rgb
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
	float inc;
	float dcol = gola_z(rp, inc) - rp.z;
	dcol /= sqrt(1.0 + inc * inc);      // decote inclinado: a distância de verdade até a borda
	// abaixo do fundo do decote a borda inteira fica acima: sem isso o canelado descia em cunha por baixo dos cantos do
	// quadrado (e um pouco abaixo da ponta do V)
	if (gola.x > 0.5 && gola.x < 3.5) {
		dcol = max(dcol, max(gola.y, 137.0) - rp.z);
	}
	float dhem = rp.z - barra;  // barra (scripts/outfit.gd HEM, ou a do corte)
	float dslv = t2v > 0.01 ? (1.0 - t2v) * sleeve : 99.0;
	// regata: distância até a cava (a mesma conta de scripts/outfit.gd _cava_f no tronco); acabamento como o da barra
	float dcv = cava.x > 0.0 ? smax(cava.x + 0.3 * max(0.0, 151.0 - rp.z) - abs(rp.x), cava.y - rp.z, 1.5) : 99.0;
	// faixa diagonal (frente e costas, passa pelo ombro direito até o quadril esquerdo)
	if (faixa.a > 0.0) {
		float dd = abs(rp.x * 0.8 + (rp.z - 118.0) * (ny < 0.0 ? 1.0 : -1.0));
		float fb = 1.0 - smoothstep(faixa.a - 0.25, faixa.a + 0.25, dd);
		base = mix(base, faixa.rgb * (0.82 + 0.3 * k), fb * step(t2v, 0.01));
	}
	float ra = gola.x > 3.5 ? gola.y : 0.0;      // gola alta: canelada inteira
	float rib = 1.0 - smoothstep(1.7 + ra, 2.1 + ra, dcol);
	float band = max(rib, max(1.0 - smoothstep(2.2, 2.5, dhem), 1.0 - smoothstep(2.0, 2.3, dslv)));
	band = max(band, 1.0 - smoothstep(2.2, 2.5, dcv));
	float edge = min(dcol, min(dhem, min(dslv, dcv)));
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
	// ---- Sereia Abissal ----
	float sbarra = rp.z - dhem;     // altura da barra aqui (cm)
	float sbd = min(dcol, min(dslv, dcv));              // até a gola ou o punho (cm)
	float nvw = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	// desenho: no tronco a volta em volta do corpo (frente = 0) e a altura; na manga a volta do braço (emenda embaixo,
	// virada para o corpo) e a distância desde o ombro (as escamas apontam para a mão)
	vec2 smu = manga_uv(rp);
	float sth = atan(rp.x, -(rp.y - SER_YC));
	bool sman = msl > 0.5;
	float sang = sman ? smu.x / 6.0 : sth;
	// fileiras: retas (altura) do peito para baixo; em cima viram anéis em volta do pescoço (distância até um ponto acima
	// dele), assim a escama não estica no alto do ombro, onde a altura quase não muda
	vec2 sxy = vec2(rp.x, rp.y - 1.0);
	float sesf = 170.6 - sqrt(dot(sxy, sxy) + (166.0 - rp.z) * (166.0 - rp.z));
	float svv = sman ? -smu.y : mix(rp.z, sesf, smoothstep(132.0, 146.0, rp.z));
	float snx = sman ? SER_NBRACO : SER_NVOLTA;
	vec4 ses = ser_escama(vec2(sang / SER_PI * snx, svv / SER_H), snx);
	float spxn = px / SER_H;
	float snac;
	float shs;
	float sfase = ser_fase(nvw, rp.z);
	vec3 scol = ser_pinta(ses.xy, ses.zw + (sman ? vec2(0.0, 300.0) : vec2(0.0)), nvw, spxn, sfase, snac, shs);
	// fundo do mar: mais escuro perto da barra, claro no peito e nos ombros
	scol *= mix(0.72, 1.1, smoothstep(sbarra + 3.0, 146.0, rp.z));
	// faixa da barra: azul-marinho liso por baixo da última fileira, que termina em meia-lua por cima dela
	float sjc = floor((sbarra + 2.2) / SER_H) + 1.0;
	float sfb = 0.0;
	if (!sman) {
		float sew = 0.05 + spxn;
		float sdup = length(vec2(abs(ses.x) - 1.0, ses.y - 1.0)) - 1.0;
		sfb = ses.w < sjc ? 1.0 - 0.5 * (1.0 - smoothstep(0.0, sew, sdup)) * step(sjc - 1.5, ses.w)
			: 0.5 * (1.0 - smoothstep(0.0, sew, 1.0 - length(ses.xy))) * step(ses.w, sjc + 0.5);
	}
	// gola e punhos: faixa lisa com fio de pérola na beira das escamas
	float sfg = 1.0 - smoothstep(1.25 - px, 1.25 + px, sbd);
	float sfaixa = max(sfb, sfg);
	scol = mix(scol, cor_noite * (0.85 + 0.3 * k), sfaixa);
	shs *= 1.0 - sfaixa;
	snac *= 1.0 - sfaixa;
	// fio de pérola: na beira da gola e dos punhos, embaixo na barra e na cava da manga (a costura esconde a troca do
	// desenho entre o tronco e a manga)
	float sfio = linha_aa(sbd - 1.3, 0.22, px) + linha_aa(dhem - 0.55, 0.2, px);
	sfio += (cava.x <= 0.0 && (rp.z > 120.0 || t2v > 0.3)) ? linha_aa(cava_manga(rp), 0.3, px) * 0.8 : 0.0;
	sfio = clamp(sfio, 0.0, 1.0);
	vec3 sperola = ser_nacar(nvw * 5.0 + TIME * 0.3) * (0.55 + 0.45 * nvw);
	scol = mix(scol, sperola, sfio * 0.85);
	shs = mix(shs, 0.06, sfio);
	// pontos de luz subindo como bolhas (somem perto da gola, dos punhos e da barra)
	vec2 sbo = sman ? ser_bolha(sang, 6.0, svv, 4.0, 50.0, px) : ser_bolha(sang, 17.0, svv, 13.0, 0.0, px);
	sbo *= smoothstep(1.5, 5.0, sbd) * smoothstep(3.0, 8.0, dhem);
	scol = mix(scol, mix(cor_bolha, vec3(1.0), 0.45), clamp(sbo.x, 0.0, 1.0) * 0.7) + cor_bolha * sbo.y * 0.04;
	vec3 sem = cor_bolha * (sbo.x * 2.2 + sbo.y * 0.35) * forca + scol * 0.1 * (1.0 - sfaixa)
		+ cor_nacar * snac * 0.06 * forca;
	col = mix(scol, col, pa);
	// paetê (0,45 cm): cada um virado para um lado; acende quando reflete a luz (de cima, um pouco da frente) para a
	// câmera, então muda a cada movimento. De longe (paetê menor que um pixel) vira um brilho fraco por igual, sem piscar
	vec3 glint = vec3(0.0);
	if (cintila > 0.0) {
		// células de paetê no plano sem o eixo da normal de descanso (frente e costas: xz; lados: yz; em cima: xy), do
		// mesmo tamanho. Numa célula 3D, onde o pano corta os planos das células em profundidade (busto, costas), os
		// discos sumiam em faixas e ficavam anéis escuros
		float nzc = sqrt(max(0.0, 1.0 - ny * ny - sd * sd));
		bool cfr = abs(ny) >= max(sd, nzc);
		bool cla = !cfr && sd >= nzc;
		vec2 cq = cfr ? rp.xz : (cla ? rp.yz : rp.xy);
		vec3 hs = hash33(vec3(floor(cq * 2.2), cfr ? 7.0 * sign(ny) : (cla ? 20.0 + 7.0 * sign(rp.x) : 40.0)));
		// paetê redondo no meio da célula (uns maiores, outros menores); entre eles o pano, mais escuro
		float lt = 1.0 - smoothstep(0.36, 0.46, length(fract(cq * 2.2) - 0.5));
		lt = mix(lt, 0.7, smoothstep(0.2, 0.45, px));
		col *= mix(1.0, mix(0.7, 0.82 + 0.36 * hs.x, lt), cintila);
		vec3 nc = normalize(NORMAL + (hs - 0.5) * 1.1);
		float g = pow(max(dot(nc, normalize(VIEW + vec3(0.25, 0.75, 0.35))), 0.0), 40.0) * (0.75 + 0.25 * sin(TIME * 2.5 + hs.z * 40.0));
		glint = mix(col, vec3(1.0), 0.6) * mix(g * 2.2 * lt, 0.1, smoothstep(0.25, 0.7, px)) * cintila;
	}
	if (dentro) {
		col = cor * 0.55;
		sem = vec3(0.0);
		sfaixa = 1.0;
		pa = 0.0;
		glint = vec3(0.0);
	}
	// relevo: dobras + trama, transformados em normal pelas derivadas da tela
	float h = (folds(rp, side, t2v) * 0.7 + (k - 0.5) * 0.012 * sfaixa + shs) * 0.01;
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
	EMISSION = sem;
	// escama lisa e brilhante; faixa de cetim
	float rough = mix(0.46, 0.6, sfaixa);
	ROUGHNESS = rough;
	METALLIC = 0.08 * (1.0 - sfaixa);
	SPECULAR = mix(0.5, 0.4, sfaixa);
	// brilho de borda com a cor da escama (luz rasante)
	RIM = 0.4 * rim_pano(dot(NORMAL, VIEW), rough);
	RIM_TINT = 0.75;
}
