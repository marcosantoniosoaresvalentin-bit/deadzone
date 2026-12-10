// Conjunto Vórtice Zero (lendário do Dead Pass, Marco Zero): traje tático de fibra de carbono com placas de armadura,
// veias de energia que correm pelo corpo (ciano que vira violeta), núcleo no peito que bate como um coração e
// acabamento dourado na gola, nos punhos, no cinto e nas barras. Tudo desenhado aqui, em centímetros do corpo:
// posição de descanso em UV2 (x, z) e UV.x (y); COLOR.r = balanço do pano, COLOR.g = normal y (frente < 0,5 < costas),
// COLOR.b = quanto aponta para o lado; UV.y = posição na manga (0 no ombro, 1 no punho).
shader_type spatial;
render_mode cull_disabled;

uniform float parte = 0.0;               // 0 = parte de cima, 1 = calça
uniform vec3 sway = vec3(0.0);           // balanço da barra (sem uso: o pano balança com os ossos de pano)
uniform float flutter = 0.0;
uniform float sleeve = 51.0;
uniform float waist = 101.0;
uniform float cuff = 9.5;
uniform vec3 cor_a = vec3(0.1, 0.92, 1.0);    // ciano
uniform vec3 cor_b = vec3(0.62, 0.25, 1.0);   // violeta
uniform vec3 ouro = vec3(0.95, 0.68, 0.22);
uniform float forca = 3.2;                    // intensidade do brilho
uniform float sob = 0.0;                      // calça por baixo de uma camiseta (scripts/outfit.gd)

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
varying float sw;
varying float t2v;

void vertex() {
	rp = vec3(UV2.x, UV.x, UV2.y);
	ny = COLOR.g * 2.0 - 1.0;
	sd = COLOR.b;
	sw = COLOR.r;
	t2v = UV.y;
	if (parte < 0.5) {
		vec3 d = sway * sw;
		float ph = TIME * (7.0 + 5.0 * flutter) - rp.z * 0.32 + rp.x * 0.21 + rp.y * 0.17;
		d += NORMAL * (sin(ph) * 0.65 + sin(ph * 1.9 + 1.3) * 0.35) * flutter * sw * 0.5;
		float inw = dot(d, NORMAL);
		if (inw < 0.0) {
			d -= NORMAL * inw * 0.9;
		}
		VERTEX = empurra(VERTEX + d, CUSTOM0, CUSTOM1);
		// da cintura para baixo a parte de cima ganha da calça por 1 cm na profundidade (como na camiseta); só na câmera
		vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		float k = smoothstep(124.0, 116.0, rp.z) * step(0.5, abs(PROJECTION_MATRIX[2][3]));
		vp.xyz -= normalize(vp.xyz) * (k * length(MODELVIEW_MATRIX[0].xyz));
		POSITION = PROJECTION_MATRIX * vp;
	} else {
		VERTEX = empurra(VERTEX, CUSTOM0, CUSTOM1);
		// por baixo da parte de cima a calça perde por mais 1,2 cm na profundidade (como em calca.gdshader); só na câmera
		vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		float kb = sob * smoothstep(92.0, 94.5, rp.z) * step(0.5, abs(PROJECTION_MATRIX[2][3]));
		vp.xyz += normalize(vp.xyz) * (kb * 1.2 * length(MODELVIEW_MATRIX[0].xyz));
		POSITION = PROJECTION_MATRIX * vp;
	}
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

float boxd(vec2 p, vec2 a, vec2 b, float r) {
	vec2 c = (a + b) * 0.5;
	vec2 h = abs(b - a) * 0.5 - r;
	vec2 d = abs(p - c) - h;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

// linha fina (d = distância em cm): 1 no meio, some em w. px = tamanho de um pixel da tela no pano (cm): com o pixel
// maior que a linha ela fica mais larga e mais fraca (a mesma quantidade de cor) em vez de virar pontinhos que piscam
float line(float d, float w, float px) {
	float e = max(px, 1e-3);
	return (1.0 - smoothstep(w * 0.5, w + e, d)) * clamp(1.5 * w / e, 0.0, 1.0);
}

// trama de carbono em hexágonos (p em cm): 0 no meio da célula, 1 na borda
float hexw(vec2 p) {
	p /= 1.15;
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	g = abs(g);
	float e = max(dot(g, normalize(vec2(1.0, 1.7320508))), g.x);
	return smoothstep(0.36, 0.5, e);
}

// hexágono (para o núcleo): distância até a borda
float hexd(vec2 p, float r) {
	p = abs(p);
	return max(dot(p, vec2(0.8660254, 0.5)), p.y) - r;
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

void fragment() {
	float px = max(length(dFdx(rp)), length(dFdy(rp)));
	float side = clamp(sd * 1.4 - 0.2, 0.0, 1.0);
	float front = smoothstep(-0.2, -0.45, ny);
	float back = smoothstep(0.2, 0.45, ny);
	float ax = abs(rp.x);
	bool slv = parte < 0.5 && t2v > 0.01;

	// ---- tecido: carbono escuro com a trama aparecendo na luz ----
	vec2 tp = mix(vec2(rp.x, rp.z), vec2(rp.y, rp.z), side);
	// de longe os hexágonos (1,15 cm) ficam menores que um pixel e piscam: vira a média da trama
	float hw = mix(hexw(tp), 0.3, smoothstep(0.12, 0.4, px));
	vec3 col = vec3(0.035, 0.038, 0.048) * (0.85 + 0.5 * hw);
	float h = hw * 0.04;
	float rough = 0.62 + 0.2 * hw;
	float metal = 0.12;

	float glow = 0.0;      // veias de energia (multiplica a cor da energia)
	float gold = 0.0;      // acabamento dourado
	float seam = 0.0;      // vincos entre placas
	float plate = 0.0;     // placa levantada (fica mais clara e mais lisa)
	// pulso de energia descendo pelo corpo
	float flow = pow(fract(-rp.z * 0.022 + TIME * 0.55), 6.0);
	float beat = pow(0.5 + 0.5 * sin(TIME * 5.2), 8.0) + 0.6 * pow(0.5 + 0.5 * sin(TIME * 5.2 - 1.2), 10.0);

	if (parte < 0.5) {
		if (!slv) {
			if (front > 0.0) {
				vec2 q = vec2(rp.x, rp.z);
				// placa do peito e placas do abdômen
				float pc = boxd(q, vec2(-15.0, 118.0), vec2(15.0, 147.0), 3.0);
				plate += front * step(pc, 0.0);
				seam += front * line(abs(pc), 0.45, px);
				gold += front * line(abs(pc + 0.6), 0.35, px);
				for (int i = 0; i < 3; i++) {
					float z0 = 112.5 - float(i) * 7.0;
					float pa = boxd(q, vec2(-10.5, z0 - 6.0), vec2(10.5, z0), 1.2);
					plate += front * step(pa, 0.0) * 0.7;
					seam += front * line(abs(pa), 0.4, px);
				}
				// núcleo (o vórtice): moldura hexagonal dourada, três braços de energia girando e o centro que bate
				vec2 c = q - vec2(0.0, 134.0);
				float rr = length(c);
				float frame = abs(hexd(c, 5.6));
				gold += front * line(frame, 0.8, px);
				plate += front * step(hexd(c, 5.6), 0.0);
				float ang = atan(c.y, c.x);
				float spiral = sin(ang * 3.0 + rr * 0.9 - TIME * 3.0);
				float arms = smoothstep(0.55, 0.95, spiral) * smoothstep(1.6, 2.4, rr) * (1.0 - smoothstep(4.3, 4.9, rr));
				glow += front * arms * (1.4 + 1.2 * beat);
				glow += front * (1.0 - smoothstep(-0.3, 0.25, hexd(c, 1.7))) * (1.6 + 2.6 * beat);
				col = mix(col, vec3(0.01), front * step(hexd(c, 5.2), 0.0) * 0.8);
				// veias: do núcleo para os ombros e para os lados da cintura
				for (int s = -1; s <= 1; s += 2) {
					float fs = float(s);
					float v = min(seg(q, vec2(fs * 5.6, 136.5), vec2(fs * 9.5, 141.0)), seg(q, vec2(fs * 9.5, 141.0), vec2(fs * 17.0, 145.5)));
					v = min(v, min(seg(q, vec2(fs * 4.6, 130.0), vec2(fs * 11.5, 121.0)), seg(q, vec2(fs * 11.5, 121.0), vec2(fs * 12.5, 93.0))));
					glow += front * line(v, 0.5, px) * (0.8 + 2.4 * flow);
					// nós nas curvas das veias
					glow += front * (line(length(q - vec2(fs * 9.5, 141.0)), 0.9, px) + line(length(q - vec2(fs * 11.5, 121.0)), 0.9, px)) * 1.2;
				}
			}
			if (back > 0.0) {
				vec2 q = vec2(rp.x, rp.z);
				// coluna de energia com vértebras e duas saídas de ar nas omoplatas
				float sp = seg(q, vec2(0.0, 150.0), vec2(0.0, 96.0));
				glow += back * line(sp, 0.55, px) * (0.8 + 2.4 * flow);
				float vt = abs(fract(rp.z / 7.0) - 0.5) * 7.0;
				glow += back * line(max(abs(rp.x) - 1.4, vt - 0.6), 0.5, px) * step(96.0, rp.z) * step(rp.z, 150.0) * 1.4;
				for (int s = -1; s <= 1; s += 2) {
					float fs = float(s);
					float vb = boxd(vec2(q.x - fs * (q.y - 124.0) * 0.18, q.y), vec2(fs * 7.5 - 3.0, 124.0), vec2(fs * 7.5 + 3.0, 143.0), 1.5);
					plate += back * step(vb, 0.0);
					seam += back * line(abs(vb), 0.45, px);
					float slats = line(abs(fract(rp.z / 2.2) - 0.5) * 2.2, 0.5, px) * step(vb, -0.6);
					glow += back * slats * (0.6 + 1.2 * beat);
				}
			}
			// gola: faixa dourada
			float dcol = 150.2 + 0.085 * rp.x * rp.x - 2.6 * smoothstep(-2.0, -9.0, rp.y) - rp.z;
			gold += 1.0 - smoothstep(1.2, 1.5, dcol);
			// barra: faixa escura com filete de energia
			float dh = rp.z - 93.0;   // barra (scripts/outfit.gd HEM)
			col *= 0.7 + 0.3 * smoothstep(2.0, 2.4, dh);
			glow += line(abs(dh - 2.9), 0.35, px) * 0.9;
			// lateral: veia que desce da axila
			glow += smoothstep(0.65, 0.85, sd) * line(abs(rp.y + 0.5), 0.45, px) * step(95.0, rp.z) * step(rp.z, 128.0) * (0.6 + 2.0 * flow);
		} else {
			// mangas: ombreira (placa), dois anéis de energia, punho dourado
			float L = t2v * sleeve;
			plate += 1.0 - smoothstep(13.0, 13.4, L);
			seam += line(abs(L - 13.2), 0.45, px);
			gold += line(abs(L - 12.5), 0.35, px);
			glow += (line(abs(L - 20.0), 0.45, px) + line(abs(L - 36.0), 0.45, px)) * (0.9 + 1.6 * beat);
			gold += 1.0 - smoothstep(1.4, 1.7, sleeve - L);
			glow += line(abs(sleeve - L - 2.4), 0.35, px) * 1.2;
		}
	} else {
		float wz = waist + 2.5 * smoothstep(0.0, 8.0, rp.y);
		float lc = mix(11.0, 9.0, smoothstep(48.0, 85.0, rp.z));
		float lx = ax - lc;
		// cinto: carbono com fivela dourada e filete de energia
		if (rp.z > wz - 4.0) {
			col = vec3(0.02, 0.02, 0.025);
			glow += line(abs(rp.z - (wz - 2.0)), 0.35, px) * 1.1;
			float bk = boxd(vec2(rp.x, rp.z), vec2(-3.2, wz - 3.8), vec2(3.2, wz - 0.2), 0.6);
			gold += front * step(bk, 0.0);
			glow += front * (1.0 - smoothstep(-0.2, 0.3, hexd(vec2(rp.x, rp.z - (wz - 2.0)), 0.9))) * (1.5 + 2.0 * beat);
			h += 0.3;
		} else {
			if (front > 0.0) {
				// coxa: placa; joelho: anel de energia; canela: placa com veia no meio
				float th = boxd(vec2(lx, rp.z), vec2(-5.0, 60.0), vec2(5.0, 84.0), 2.0);
				plate += front * step(th, 0.0);
				seam += front * line(abs(th), 0.45, px);
				float kn = length(vec2(lx, rp.z - 49.0));
				plate += front * step(kn, 4.2);
				gold += front * line(abs(kn - 5.0), 0.35, px);
				glow += front * line(abs(kn - 4.2), 0.6, px) * (1.0 + 2.0 * beat);
				glow += front * (1.0 - smoothstep(1.0, 1.6, kn)) * 1.6;
				float sh = boxd(vec2(lx, rp.z), vec2(-4.0, 16.0), vec2(4.0, 42.0), 2.0);
				plate += front * step(sh, 0.0);
				seam += front * line(abs(sh), 0.45, px);
				glow += front * line(seg(vec2(lx, rp.z), vec2(0.0, 19.0), vec2(0.0, 40.0)), 0.5, px) * (0.8 + 2.4 * flow);
				glow += front * line(seg(vec2(lx, rp.z), vec2(0.0, 63.0), vec2(0.0, 81.0)), 0.5, px) * (0.8 + 2.4 * flow);
			}
			// veia na lateral, do cinto até a barra, com nós
			float out_ = smoothstep(0.65, 0.85, sd) * step(9.0, ax);
			glow += out_ * line(abs(rp.y + 0.5), 0.45, px) * step(cuff + 3.0, rp.z) * (0.7 + 2.4 * flow);
			glow += out_ * line(length(vec2(rp.y + 0.5, mod(rp.z, 16.0) - 8.0)), 0.9, px) * 1.1;
			// atrás do joelho e da panturrilha: vincos
			seam += back * line(abs(rp.z - 48.0), 0.4, px);
		}
		// barra dourada
		gold += 1.0 - smoothstep(1.6, 1.9, rp.z - cuff);
		glow += line(abs(rp.z - cuff - 2.6), 0.35, px) * 1.0;
	}

	plate = clamp(plate, 0.0, 1.0);
	seam = clamp(seam, 0.0, 1.0);
	gold = clamp(gold, 0.0, 1.0);
	glow = clamp(glow, 0.0, 4.0);
	// placas: um pouco mais claras e lisas, com vinco escuro em volta
	col = mix(col, vec3(0.11, 0.115, 0.13) * (0.92 + 0.12 * hw), plate * 0.9);
	rough = mix(rough, 0.4, plate);
	metal = mix(metal, 0.45, plate);
	h += plate * 0.25 - seam * 0.35;
	col *= 1.0 - seam * 0.6;
	// dourado escovado
	col = mix(col, ouro * (0.75 + 0.35 * sin(rp.x * 2.0 + rp.z * 3.0) * 0.5 * (1.0 - smoothstep(0.4, 0.9, px)) + 0.2 * hw), gold);
	metal = mix(metal, 0.9, gold);
	rough = mix(rough, 0.3, gold);
	// energia: ciano que vira violeta, a cor anda pelo corpo
	vec3 en = mix(cor_a, cor_b, 0.5 + 0.5 * sin(TIME * 0.7 + rp.z * 0.045 + rp.x * 0.03));
	col = mix(col, en * 0.6, clamp(glow, 0.0, 1.0) * 0.8);
	if (!FRONT_FACING) {
		col = vec3(0.02);
		glow = 0.0;
	}
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	float hh = h * 0.01;
	float dhx = dFdx(hh);
	float dhy = dFdy(hh);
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
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = en * glow * forca * 0.5;
	RIM = 0.3 * rim_pano(dot(NORMAL, VIEW), rough);
	RIM_TINT = 0.5;
}
