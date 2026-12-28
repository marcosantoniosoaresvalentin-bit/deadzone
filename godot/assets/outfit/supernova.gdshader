// Conjunto Supernova (lendário; também no Dead Pass da Temporada 1, nível 195): traje preto fosco com uma nebulosa
// escura andando no pano e estrelinhas que piscam. No peito uma estrela explode sem parar (núcleo branco dourado,
// raios girando e coroa) e solta anéis de luz que correm pelo corpo inteiro até os pés, de laranja para magenta e
// violeta; filamentos de luz levam pulsos do peito para os ombros, braços e pernas, e os joelhos batem junto.
// Acabamento ouro rosé na gola, nos punhos, na barra e na fivela. Tudo desenhado aqui, em centímetros do corpo:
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
uniform vec3 cor_nucleo = vec3(1.0, 0.9, 0.62);   // branco dourado do núcleo
uniform vec3 cor_a = vec3(1.0, 0.52, 0.1);         // laranja (perto do peito)
uniform vec3 cor_b = vec3(0.98, 0.16, 0.6);        // magenta
uniform vec3 cor_c = vec3(0.42, 0.28, 1.0);        // violeta (a onda chegando nos pés)
uniform vec3 ouro = vec3(0.96, 0.64, 0.42);        // ouro rosé dos acabamentos
uniform float forca = 3.0;                         // intensidade do brilho
uniform float sob = 0.0;                      // calça por baixo de uma camiseta (scripts/outfit.gd)
uniform float sob_z = 93.0;                   // barra da camiseta (cm): a calça perde dela na profundidade daí para cima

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
		float kb = sob * smoothstep(sob_z - 1.0, sob_z + 1.5, rp.z) * step(0.5, abs(PROJECTION_MATRIX[2][3]));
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

// linha fina (d = distância em cm): 1 no meio, some em w. px = tamanho de um pixel da tela no pano (cm): com o pixel
// maior que a linha ela fica mais larga e mais fraca (a mesma quantidade de luz) em vez de virar pontinhos que piscam
float line(float d, float w, float px) {
	float e = max(px, 1e-3);
	return (1.0 - smoothstep(w * 0.5, w + e, d)) * clamp(1.5 * w / e, 0.0, 1.0);
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// manga: volta em volta do braço (cm, 0 em cima) e distância desde o ombro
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

// estrela que explode: núcleo, 8 raios finos girando e a coroa; r e a = polar em cm em volta do centro
float estouro(vec2 c, float tam, float px, float bat) {
	float r = length(c);
	float a = atan(c.y, c.x);
	float core = 1.0 - smoothstep(0.25 * tam, 0.55 * tam + 0.15 * bat * tam, r);
	float ang = mod(a + TIME * 0.25, 0.7853982) - 0.3926991;
	float dl = r * abs(sin(ang));
	float fade = 1.0 - smoothstep(0.3 * tam, (2.6 + 0.6 * bat) * tam, r);
	float rays = (1.0 - smoothstep(0.0, mix(0.16, 0.02, clamp(r / (2.6 * tam), 0.0, 1.0)) * tam + px * 0.5, dl)) * fade;
	float ang2 = mod(a - TIME * 0.18 + 0.3926991, 0.7853982) - 0.3926991;
	float rays2 = (1.0 - smoothstep(0.0, 0.06 * tam + px * 0.5, r * abs(sin(ang2)))) * (1.0 - smoothstep(0.3 * tam, 1.4 * tam, r));
	float coroa = line(abs(r - (0.85 + 0.12 * bat) * tam), 0.06 * tam, px);
	return core * 3.5 + rays * 1.8 + rays2 * 0.9 + coroa * 0.9;
}

// brilho de borda do pano. A Godot soma RIM * (1 - N.V)^((1 - aspereza) * 16) * luz, sem sombra e sem N.L: com o pano
// quase de frente para a câmera cada curva pequena clareava ou escurecia. Aqui todo o pano de frente recebe o mesmo
// tanto (a média) e só a borda cresce. Devolve o fator do RIM
float rim_pano(float nv, float rough) {
	nv = clamp(nv, 1e-4, 1.0);
	float e = max(0.0, (1.0 - rough) * 16.0);
	float rl = pow(max(1e-4, 1.0 - nv), e);
	float alvo = mix(pow(0.25, e) / (e + 1.0), rl, smoothstep(0.75, 0.45, nv));
	return e > 2.5 ? 1.0 : alvo / max(rl, 1e-12);
}

void fragment() {
	float px = max(length(dFdx(rp)), length(dFdy(rp)));
	float side = clamp(sd * 1.4 - 0.2, 0.0, 1.0);
	float front = smoothstep(-0.2, -0.45, ny);
	float back = smoothstep(0.2, 0.45, ny);
	float ax = abs(rp.x);
	bool slv = parte < 0.5 && t2v > 0.01;
	vec2 tp = mix(vec2(rp.x, rp.z), vec2(rp.y, rp.z), side);

	// ---- tecido: preto azulado fosco com uma nebulosa escura que anda devagar ----
	float neb = vnoise(tp * 0.06 + vec2(0.0, TIME * 0.03)) * 0.6 + vnoise(tp * 0.15 - vec2(TIME * 0.02, 0.0)) * 0.4;
	vec3 col = mix(vec3(0.01, 0.01, 0.018), vec3(0.06, 0.018, 0.08), smoothstep(0.5, 0.9, neb));
	float rough = 0.72;
	float metal = 0.05;
	float h = 0.0;
	float gold = 0.0;
	vec3 em = vec3(0.0);

	// estrelinhas que piscam no pano (de longe somem: menores que um pixel elas piscariam)
	vec2 sg = tp * 0.8;
	vec2 si = floor(sg);
	float sh = h21(si);
	vec2 so = fract(sg) - 0.5 - (vec2(h21(si + 3.1), h21(si + 7.7)) - 0.5) * 0.6;
	float tw = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(TIME * (1.5 + sh * 4.0) + sh * 40.0), 4.0);
	float star = step(0.9, sh) * (1.0 - smoothstep(0.02, 0.07 + px * 0.5, length(so))) * tw * (1.0 - smoothstep(0.2, 0.5, px));
	em += mix(vec3(1.0, 0.85, 0.7), vec3(0.75, 0.8, 1.0), h21(si + 1.3)) * star * 1.2;

	// ---- a onda: anéis de luz saindo do peito e correndo pelo corpo inteiro (distância no corpo parado) ----
	float d3 = length(rp - vec3(0.0, -11.0, 132.0));
	vec3 wc = mix(cor_a, cor_b, smoothstep(12.0, 55.0, d3));
	wc = mix(wc, cor_c, smoothstep(55.0, 115.0, d3));
	float ring = 0.0;
	for (int i = 0; i < 2; i++) {
		float ph = fract(TIME * 0.38 + float(i) * 0.5);
		float R = ph * 125.0;
		float w = 1.0 + 3.0 * ph;
		ring += (1.0 - smoothstep(0.0, w + px, abs(d3 - R))) * (1.0 - ph) * (1.0 - ph) * 1.4;
		// rastro fraco atrás da onda
		ring += (1.0 - smoothstep(0.0, 14.0, R - d3)) * step(d3, R) * (1.0 - ph) * 0.12;
	}
	em += wc * ring;
	// pulso que anda para fora pelos filamentos
	float flow = pow(fract(d3 * 0.045 - TIME * 0.9), 5.0);
	float fil = 0.0;      // filamentos de luz (multiplica a cor da onda)
	float bat = pow(0.5 + 0.5 * sin(TIME * 3.4), 3.0);

	if (parte < 0.5) {
		if (!slv) {
			vec2 q = vec2(rp.x, rp.z);
			if (front > 0.0) {
				vec2 c = q - vec2(0.0, 132.0);
				float st = estouro(c, 4.6, px, bat);
				em += front * mix(cor_nucleo, cor_a, smoothstep(1.0, 9.0, length(c))) * st;
				col = mix(col, vec3(0.9, 0.8, 0.6), front * clamp(st * 0.25, 0.0, 0.8));
				for (int s = -1; s <= 1; s += 2) {
					float fs = float(s);
					float v = min(seg(q, vec2(fs * 4.0, 135.5), vec2(fs * 9.5, 140.5)), seg(q, vec2(fs * 9.5, 140.5), vec2(fs * 17.5, 143.5)));
					v = min(v, min(seg(q, vec2(fs * 3.6, 128.5), vec2(fs * 9.0, 119.0)), seg(q, vec2(fs * 9.0, 119.0), vec2(fs * 11.5, 96.0))));
					v = min(v, seg(q, vec2(fs * 5.0, 131.0), vec2(fs * 15.0, 126.0)));
					fil += front * line(v, 0.35, px) * (0.5 + 2.6 * flow);
					fil += front * line(length(q - vec2(fs * 9.5, 140.5)), 0.7, px) * 1.2;
					fil += front * line(length(q - vec2(fs * 9.0, 119.0)), 0.7, px) * 1.2;
				}
			}
			if (back > 0.0) {
				float sp = seg(q, vec2(0.0, 147.0), vec2(0.0, 96.0));
				fil += back * line(sp, 0.4, px) * (0.5 + 2.6 * flow);
				for (int s = -1; s <= 1; s += 2) {
					float fs = float(s);
					float v = min(seg(q, vec2(0.0, 138.0), vec2(fs * 9.0, 141.0)), seg(q, vec2(fs * 9.0, 141.0), vec2(fs * 18.0, 143.0)));
					v = min(v, min(seg(q, vec2(0.0, 118.0), vec2(fs * 8.0, 112.0)), seg(q, vec2(fs * 8.0, 112.0), vec2(fs * 14.0, 97.0))));
					fil += back * line(v, 0.35, px) * (0.5 + 2.6 * flow);
				}
				// estrela pequena no meio das costas
				em += back * cor_a * estouro(q - vec2(0.0, 132.0), 2.0, px, bat) * 0.8;
			}
			// gola, barra: acabamento ouro rosé
			float dcol = 150.2 + 0.085 * rp.x * rp.x - 2.6 * smoothstep(-2.0, -9.0, rp.y) - rp.z;
			gold += 1.0 - smoothstep(1.0, 1.3, dcol);
			float dh = rp.z - 93.0;
			gold += 1.0 - smoothstep(1.3, 1.6, dh);
			fil += line(abs(dh - 2.3), 0.3, px) * 0.9;
			fil += smoothstep(0.65, 0.85, sd) * line(abs(rp.y + 0.5), 0.35, px) * step(95.0, rp.z) * step(rp.z, 128.0) * (0.5 + 2.4 * flow);
		} else {
			// mangas: filamento por cima do braço até o punho, punho de ouro rosé
			vec2 mu = manga_uv(rp);
			float L = t2v * sleeve;
			fil += line(abs(mu.x), 0.4, px) * (0.5 + 2.6 * flow);
			fil += line(abs(abs(mu.x) - 9.0), 0.3, px) * step(L, sleeve - 3.0) * (0.3 + 1.6 * flow);
			gold += 1.0 - smoothstep(1.3, 1.6, sleeve - L);
			fil += line(abs(sleeve - L - 2.3), 0.3, px) * 1.0;
		}
	} else {
		float wz = waist + 2.5 * smoothstep(0.0, 8.0, rp.y);
		float lc = mix(11.0, 9.0, smoothstep(48.0, 85.0, rp.z));
		float lx = ax - lc;
		if (rp.z > wz - 4.0) {
			// cinto: faixa escura com fivela de ouro rosé e o filete de luz
			col = vec3(0.015, 0.014, 0.02);
			fil += line(abs(rp.z - (wz - 2.0)), 0.3, px) * 1.0;
			float bk = length(max(abs(vec2(rp.x, rp.z - (wz - 2.0))) - vec2(2.6, 1.4), 0.0));
			gold += front * (1.0 - smoothstep(0.0, 0.3, bk));
			em += front * cor_nucleo * (1.0 - smoothstep(0.3, 0.8, length(vec2(rp.x, rp.z - (wz - 2.0))))) * (1.0 + 2.0 * bat);
			h += 0.3;
		} else {
			if (front > 0.0) {
				// joelho: estrelinha que bate junto com o peito; filamentos na coxa e na canela
				vec2 kq = vec2(lx, rp.z - 49.0);
				em += front * mix(cor_nucleo, cor_b, 0.4) * estouro(kq, 1.8, px, bat) * 0.9;
				fil += front * line(seg(vec2(lx, rp.z), vec2(0.0, 53.5), vec2(0.0, 84.0)), 0.35, px) * (0.5 + 2.6 * flow);
				fil += front * line(seg(vec2(lx, rp.z), vec2(0.0, 44.5), vec2(0.0, 16.0)), 0.35, px) * (0.5 + 2.6 * flow);
			}
			float out_ = smoothstep(0.65, 0.85, sd) * step(9.0, ax);
			fil += out_ * line(abs(rp.y + 0.5), 0.35, px) * step(cuff + 3.0, rp.z) * (0.5 + 2.6 * flow);
			fil += back * line(seg(vec2(lx, rp.z), vec2(0.0, 88.0), vec2(0.0, 16.0)), 0.3, px) * (0.3 + 1.8 * flow);
			h += back * smoothstep(5.0, 0.0, abs(rp.z - 48.0)) * sin(rp.z * 1.9 + rp.x * 0.3) * 0.25;
		}
		gold += 1.0 - smoothstep(1.4, 1.7, rp.z - cuff);
		fil += line(abs(rp.z - cuff - 2.4), 0.3, px) * 0.9;
	}

	gold = clamp(gold, 0.0, 1.0);
	fil = clamp(fil, 0.0, 4.0);
	em += wc * fil;
	col = mix(col, wc * 0.5, clamp(fil, 0.0, 1.0) * 0.6);
	col = mix(col, ouro * (0.8 + 0.25 * sin(rp.x * 2.0 + rp.z * 3.0) * (1.0 - smoothstep(0.4, 0.9, px))), gold);
	metal = mix(metal, 0.9, gold);
	rough = mix(rough, 0.32, gold);
	h += gold * 0.2;
	if (!FRONT_FACING) {
		col = vec3(0.015);
		em = vec3(0.0);
	}
	// dobras do pano (relevo pelas derivadas da tela, como nas outras roupas)
	h += sin(rp.z * 0.45 + rp.x * 0.2) * 0.05 + smoothstep(124.0, 100.0, rp.z) * sin(rp.z * 0.62 + 1.4 * sin(rp.x * 0.17 + 0.8)) * 0.25 * (1.0 - parte);
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	float hh = h * 0.01;
	float dhx = dFdx(hh);
	float dhy = dFdy(hh);
	vec3 r1 = cross(dpy, NORMAL);
	vec3 r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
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
	EMISSION = em * forca * 0.5;
	RIM = 0.3 * rim_pano(dot(NORMAL, VIEW), rough);
	RIM_TINT = 0.5;
}
