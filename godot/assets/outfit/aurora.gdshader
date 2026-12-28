// Blusa Aurora Boreal (lendária): noite estrelada azul-escura com cortinas de aurora verde, azul e rosa que
// ondulam devagar pelo pano, raios de luz subindo de cada cortina e estrelinhas que piscam. É a camiseta.gdshader
// (mesmo pano, corte, costuras, dobras e balanço) com a cor e a luz trocadas, tudo desenhado em centímetros do corpo
// parado (sem emenda nas costuras da malha). Posição de descanso (cm) vem em UV2 (x, z) e UV.x (y);
// COLOR.r = quanto o pano balança, COLOR.g = normal y de descanso (frente/costas), COLOR.b = lado.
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

// ---- aurora (os valores daqui são os da peça; o catálogo só passa cor = o forro, lado de dentro) ----
uniform vec3 ceu_alto = vec3(0.011, 0.018, 0.075);   // céu nos ombros (linear): azul-noite fundo
uniform vec3 ceu_baixo = vec3(0.028, 0.06, 0.2);    // céu na barra (o horizonte, mais claro)
uniform float ceu_luz = 0.35;                         // luz própria do céu (fração da cor dele)
uniform vec3 verde = vec3(0.3, 1.0, 0.45);           // borda acesa de cada cortina
uniform vec3 azul = vec3(0.2, 0.55, 1.0);
uniform vec3 rosa = vec3(1.0, 0.4, 0.72);
uniform float forca = 1.45;                           // brilho da aurora
uniform float estrelas = 1.6;                        // brilho das estrelinhas

// membros que empurram o pano para fora (scripts/pano.gd põe a cada quadro; espaço do modelo, cm): cilindro de a até b
// (pontas retas; a.w negativo: meia esfera em a; a = b: esfera) com raio de |a.w| até b.w. Cada vértice traz a distância dele até cada
// cilindro parado (CUSTOM0, CUSTOM1) e o raio nunca passa disso: parado nada se mexe; a pele que vem por dentro (coxa que
// sobe, braço, canela) não atravessa a roupa
uniform vec4 cap_a[8];
uniform vec4 cap_b[8];
uniform int ncap = 0;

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

// ---- aurora ----
// velocidades: múltiplos de 2pi/3600 (o TIME da Godot volta a 0 a cada 3600 s; assim nada pula quando ele volta)
const float VOLTA = 0.0017453293;

// sorteio sem seno (exato em float de 32 bits; o de seno erra a conta em GPU de celular)
float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

// ruído suave numa linha (os raios das cortinas)
float ruido1(float u) {
	float i = floor(u);
	float f = fract(u);
	return mix(h11(i), h11(i + 1.0), f * f * (3.0 - 2.0 * f));
}

// uma cortina de aurora. sc = seno e cosseno do ângulo em volta do tronco (0 = frente); wb = 0 na frente, 1 nas costas
// (só muda nos lados: o busto e as omoplatas não entortam o desenho); z0 = altura média da borda de
// baixo (cm); a1 = quanto ela sobe de um lado do corpo e desce do outro; hr = altura dos raios (cm); k = velocidades
// (múltiplos de VOLTA) e f = fases de: inclinação, onda larga, onda curta, raios; ro = deslocamento dos raios;
// fino = 0..1: a oitava fina dos raios some (pano longe da câmera); px = um pixel da tela no pano (cm).
// Devolve (intensidade, altura acima da borda em cm)
vec2 cortina(vec3 p, vec2 sc, float wb, float z0, float a1, float hr, vec4 k, vec4 f, float ro, float fino, float px) {
	vec4 ph = TIME * VOLTA * k + f;
	// borda de baixo: inclinada em volta do corpo e com duas ondas que correm devagar
	float e = z0 + a1 * (sc.x * cos(ph.x) + sc.y * sin(ph.x))
		+ 1.9 * sin(p.x * 0.21 + wb * 2.7 + ph.y) + 0.9 * sin(p.x * 0.47 - wb * 4.1 + ph.z);
	// raios: ruído numa linha que dá a volta no corpo (x na frente e nas costas, wb nos lados: em pé mesmo sobre o
	// busto), andando para os lados; o brilho deles corre ao contrário
	float dr = 6.0 * sin(ph.w);
	float u = p.x * 0.62 + wb * 6.0 + ro + dr;
	float r1 = ruido1(u);
	float ray = r1 * 0.62 + mix(ruido1(u * 2.31 + 7.7), 0.5, fino) * 0.38;
	ray = mix(smoothstep(0.18, 0.82, ray), 0.5, smoothstep(0.4, 1.0, px));
	float sh = ruido1(p.x * 0.23 + wb * 2.0 + ro * 1.7 - 1.4 * dr);
	float d = p.z - e;
	// cada raio sobe até uma altura; a borda de baixo é nítida (mais larga só quando o pixel é maior que ela)
	float hh = hr * (0.35 + 0.95 * ray) * (0.75 + 0.5 * sh);
	float i = exp(-max(d, 0.0) / hh) * exp(min(d, 0.0) / max(0.6, px * 1.2)) * (0.5 + 0.5 * ray) * (0.55 + 0.45 * sh);
	// véu: o céu em volta da cortina clareia um pouco
	i += 0.1 * exp(-abs(d) * 0.22);
	// brilho que anda em volta do corpo: duas partes acesas (uma na frente, outra nas costas) que giram devagar
	float m = 0.5 + 0.45 * (2.0 * sc.x * sc.y * cos(ph.y) + (sc.y * sc.y - sc.x * sc.x) * sin(ph.y))
		+ 0.2 * sin(p.x * 0.29 + wb * 3.3 - ph.z);
	return vec2(i * smoothstep(0.2, 0.75, m), d);
}

// cor da cortina pela altura d acima da borda: borda acesa, raios que esfriam para cima, franja embaixo da borda
vec3 cor_cortina(vec3 borda, vec3 topo, vec3 franja, float d, float hr) {
	return mix(mix(borda, topo, smoothstep(0.0, hr * 1.1, d)), franja, smoothstep(0.2, -1.2, d));
}

// estrelinhas: uma por célula de 2,4 cm do corpo parado, só onde o pano passa perto do centro dela (sem emenda em
// lugar nenhum); piscam devagar, cada uma no seu tempo; de longe somem (menores que um pixel elas chuviscariam)
vec3 estrela(vec3 p, float px) {
	vec3 g = p / 2.4;
	vec3 gi = floor(g);
	vec3 h = hash33(gi + 0.5);
	float hk = fract(h.x * 7.13 + h.z * 3.7);
	float dd = length(g - (gi + 0.25 + 0.5 * h)) * 2.4;
	float rad = 0.19 * (0.7 + 0.6 * hk);
	float pe = max(rad, px * 0.6);
	float tw = 0.5 + 0.5 * sin(TIME * VOLTA * floor(500.0 + 1300.0 * h.y) + h.z * 40.0);
	// as maiores ganham um halo (que acaba antes da borda da célula: nunca corta reto)
	float gr = step(hk, 0.09);
	float ha = max(0.0, 1.0 - dd * 1.7);
	float st = (exp(-dd * dd / (pe * pe)) * rad * rad / (pe * pe) * (1.0 + 1.2 * gr) + gr * 0.25 * ha * ha)
		* (0.3 + 0.7 * tw * tw * tw);
	st *= step(hk, 0.55) * (1.0 - smoothstep(0.2, 0.55, px));
	return mix(vec3(1.0, 0.95, 0.88), vec3(0.78, 0.86, 1.0), h.y) * st;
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
	vec3 ceu = mix(ceu_baixo, ceu_alto, smoothstep(112.0, 152.0, rp.z));
	vec3 pano = ceu;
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
	// ---- aurora: cortinas verde, azul e rosa e estrelinhas (luz própria); um véu da cor delas tinge o pano ----
	// em volta do corpo: cst = 0 na frente e 1 nas costas (troca só nos lados, y entre -8 e 6); sc = seno e cosseno de
	// um ângulo que dá a volta (0 = frente) feito de x e cst, sem atan
	float cst = smoothstep(-8.0, 6.0, rp.y);
	float sx = clamp(rp.x / 16.0, -1.0, 1.0);
	vec2 sc = vec2(sx, (1.0 - 2.0 * cst) * sqrt(1.0 - sx * sx));
	sc /= max(length(sc), 0.2);
	float rf = smoothstep(0.17, 0.42, px);
	vec2 cv = cortina(rp, sc, cst, 126.0, 8.0, 5.0, vec4(9.0, 47.0, -79.0, 23.0), vec4(0.0, 0.5, 1.0, 0.0), 0.0, rf, px);
	vec2 cz = cortina(rp, sc, cst, 121.0, 5.0, 4.0, vec4(-7.0, -37.0, 61.0, -19.0), vec4(2.6, 2.0, 3.0, 1.3), 13.0, rf, px);
	vec2 cr = cortina(rp, sc, cst, 138.0, 6.0, 4.0, vec4(8.0, 41.0, -57.0, 29.0), vec4(3.6, 4.0, 5.0, 2.6), 29.0, rf, px);
	// cada cortina: borda acesa, pontas dos raios esfriando para o violeta e uma franja embaixo da borda
	vec3 aur = cv.x * cor_cortina(verde, vec3(0.12, 0.3, 0.95), vec3(1.0, 0.22, 0.6), cv.y, 5.0)
		+ 0.8 * cz.x * cor_cortina(azul, vec3(0.45, 0.18, 0.95), vec3(0.2, 0.45, 1.0), cz.y, 4.0)
		+ 0.85 * cr.x * cor_cortina(rosa, vec3(0.42, 0.14, 0.95), vec3(1.0, 0.25, 0.6), cr.y, 4.0);
	// onde as cortinas se cruzam a luz não estoura no branco
	aur *= forca / (1.0 + 0.35 * forca * dot(aur, vec3(0.3, 0.59, 0.11)));
	// segue a trama; gola, barra e punho ficam mais escuros (acabamento)
	aur *= (0.9 + 0.2 * k) * (1.0 - 0.6 * band);
	aur += estrelas * estrela(rp, px) * (1.0 - 0.7 * clamp(cv.x + cz.x + cr.x, 0.0, 1.0)) * (1.0 - band);
	col += aur * 0.06;
	aur += ceu * ceu_luz;                 // o céu tem luz própria (azul-noite até no escuro, nunca preto)
	if (dentro) {
		aur = vec3(0.0);
		col = cor * 0.55;
		pa = 0.0;
		glint = vec3(0.0);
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
	ALBEDO = col;
	EMISSION = brilho * pa * max(pc.r - pc.g * 1.5, 0.0) * vec3(1.0, 0.08, 0.04) + aur;
	float rough = mix(0.93, 0.62, pa);
	float spec = mix(0.25, 0.4, pa);
	if (cetim > 0.0 || cintila > 0.0) {
		// cetim e paetê: pano liso que reflete (menos áspero, mais brilho)
		float lis = max(cetim, cintila * 0.8) * (1.0 - pa);
		rough = mix(rough, 0.36, lis);
		spec = mix(spec, 0.6, lis);
		EMISSION += glint;
	}
	ROUGHNESS = rough;
	SPECULAR = spec;
	// brilho de algodão na borda (luz rasante)
	RIM = 0.35 * (1.0 - pa) * rim_pano(dot(NORMAL, VIEW), rough);
	RIM_TINT = 0.7;
}
