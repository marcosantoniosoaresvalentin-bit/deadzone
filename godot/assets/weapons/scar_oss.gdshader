// SCAR OSSUÁRIO (skin lendária exclusiva do 1º passe de batalha, montada por tools/build_scar_ossuario.gd): a SCAR de
// sempre em metal preto envelhecido (as quinas gastas mostram o aço) com as peças de osso esculpidas por cima
// (tools/make_scar_ossuario.py): marfim velho com manchas amareladas, poros e trincas em relevo, sujo nos vincos e
// claro nas quinas gastas; olhos em brasa, rachaduras acesas e o vermelho subindo do fundo das cavidades.
// Cada vértice traz COLOR.r = peça, COLOR.g = quina (metal) ou convexidade do osso (0,5 = plano), COLOR.b = oclusão.
// Peças da SCAR (scardz.gdshader): 0 caixa de cima, 1 polímero, 2 pontilhado, 3 aço, 4 aço polido, 5 borracha,
// 7 furo, 8 pente, 9 latão; da skin: 6 chapa escura embaixo do relevo, 10 osso, 11 osso com rachaduras acesas,
// 12 brasa, 13 fundo das cavidades, 14 dente/presa, 15 chifre.
// tex_t (repete; tools/make_scar_ossuario.py texturas): R poros (claro = alto), G trincas finas, B veios, A manchas.
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_t : filter_linear_mipmap, repeat_enable;
uniform float brilho : hint_range(0.0, 3.0) = 1.0;
// inspeção na tela ARMAS (showroom.gd): força da onda de energia (0..1) e onde está a frente dela (cm do desenho, da
// coronha para a boca)
uniform float surto : hint_range(0.0, 1.0) = 0.0;
uniform float surto_x = -30.0;

const vec3 RUBRO = vec3(1.0, 0.07, 0.025);
const vec3 MARFIM = vec3(0.42, 0.33, 0.2);
const vec3 MARFIM_CLARO = vec3(0.6, 0.51, 0.35);
const vec3 AMARELADO = vec3(0.36, 0.24, 0.09);
const vec3 SEPIA = vec3(0.085, 0.047, 0.022);
const vec3 SUJO = vec3(0.028, 0.017, 0.011);

varying vec3 mp;
varying vec3 mn;

void vertex() {
	mp = VERTEX;
	mn = NORMAL;
}

// dois números de 0 a 1 por célula (sem seno: não varia entre celulares)
vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.103, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

vec4 tri(sampler2D t, vec3 p, vec3 n, float esc) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(t, p.zy * esc) * w.x + texture(t, p.xz * esc) * w.y + texture(t, p.xy * esc) * w.z;
}

// relevo sem tangente: desvia a normal pela variação da altura h entre pixels vizinhos (h e pos na mesma unidade).
// Cada triângulo tem uma peça só, então o if por peça nunca divide um bloco de 2x2 pixels e as derivadas valem.
vec3 relevo(vec3 n, vec3 pos, float h) {
	vec3 sx = dFdx(pos);
	vec3 sy = dFdy(pos);
	vec3 r1 = cross(sy, n);
	vec3 r2 = cross(n, sx);
	float det = dot(sx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	vec3 r = abs(det) * n - g;
	float l = length(r);
	return l > 1e-12 ? r / l : n;
}

void fragment() {
	int id = clamp(int(COLOR.r * 15.0 + 0.5), 0, 15);
	float x = 16.0 - mp.z * 100.0;          // cm do desenho (0 = traseira da caixa de cima)
	float pulso = (0.8 + 0.2 * sin(TIME * 1.7 - x * 0.21)) * brilho;
	float od = (x - surto_x) / 7.0;
	float onda = surto * exp(-od * od);
	float viva = pulso * (1.0 + onda * 2.4) + surto * 0.3;
	float ao = COLOR.b;
	float fundo = clamp(1.0 - ao, 0.0, 1.0);
	float esc = length(MODEL_MATRIX[0].xyz);
	if (id >= 10 || id == 6) {
		// ---------------- osso (e a chapa embaixo dele) ----------------
		vec3 pc = mp * 100.0;                                        // cm do modelo
		vec4 tb = tri(tex_t, pc, mn, 0.17);                          // ~6 cm: manchas, veios
		vec4 tf = tri(tex_t, pc + vec3(3.1, 1.7, 0.6), mn, 0.62);    // ~1,6 cm: poros e trincas
		float conv = COLOR.g * 2.0 - 1.0;                            // + quina, - vinco
		float quina = clamp(conv * 1.5, 0.0, 1.0);
		float vinco = clamp(-conv * 1.5, 0.0, 1.0);
		// marfim velho: manchas amareladas grandes, clareando nas quinas gastas
		float mancha = smoothstep(0.3, 0.85, tb.a);
		vec3 c = mix(MARFIM, AMARELADO, mancha * 0.7);
		c = mix(c, MARFIM_CLARO, quina * 0.75);
		c *= 0.88 + 0.24 * tf.a;
		// poros: as covinhas ficam escuras
		float poro = smoothstep(0.42, 0.12, tf.r);
		c *= 1.0 - 0.3 * poro;
		// sujeira nos vincos e no fundo, sem chegar nas quinas
		float sujo = clamp(fundo * 1.5 + vinco * 0.9 - quina * 0.45, 0.0, 1.0);
		c = mix(c, SEPIA, sujo * 0.85);
		c = mix(c, SUJO, sujo * sujo * 0.5);
		// trincas finas escuras
		float trinca = tf.g * (1.0 - quina * 0.6);
		c = mix(c, SEPIA * 0.6, trinca * 0.55);
		float rug = mix(0.62, 0.44, quina) + sujo * 0.22 + poro * 0.08;
		float h = (tf.r - 0.5) * 0.006 - tf.g * 0.012 + (tb.r - 0.5) * 0.04 - tb.g * 0.01;   // cm
		vec3 em = vec3(0.0);
		if (id == 14) {
			// presa: mais clara e lisa, ainda suja na raiz
			c = mix(c, MARFIM_CLARO * 1.05, 0.4 * (1.0 - sujo));
			rug -= 0.14;
			h *= 0.5;
		}
		if (id == 15) {
			// chifre: queratina escura e polida, clareando um pouco nas quinas
			c = mix(vec3(0.05, 0.035, 0.025), vec3(0.24, 0.18, 0.12), quina * 0.55 + tb.a * 0.25);
			c *= 1.0 - 0.35 * sujo;
			rug = 0.34 + sujo * 0.2;
			h = (tb.a - 0.5) * 0.02;
		}
		if (id == 11) {
			// rachaduras acesas: brasa no meio do veio, chamuscado em volta
			float v = tb.b;
			c = mix(c, vec3(0.035, 0.014, 0.01), smoothstep(0.12, 0.55, v) * 0.9);
			em += RUBRO * smoothstep(0.5, 0.95, v) * 2.4 * viva;
			h -= v * 0.03;
		}
		if (id == 12) {
			// brasa: núcleo laranja no olho (convexo), vermelho mais fraco na rachadura (vinco)
			float f = 0.85 + 0.15 * sin(TIME * 7.3 + x * 3.1) * sin(TIME * 4.1 + mp.y * 300.0);
			c = vec3(0.12, 0.008, 0.0);
			em = mix(RUBRO * 1.5, vec3(1.0, 0.42, 0.1) * 3.4, quina) * viva * f;
			rug = 0.4;
			h = 0.0;
		}
		if (id == 13) {
			// fundo da cavidade: escuro, com o vermelho subindo de dentro
			c = mix(SEPIA * 0.4, vec3(0.025, 0.006, 0.005), fundo);
			em = RUBRO * (0.03 + 1.3 * fundo * fundo * fundo) * viva;
			rug = 0.85;
			h *= 0.3;
		}
		if (id == 6) {
			// chapa embaixo do relevo: ferro preto fosco; o vermelho sai só de debaixo dos ossos (a oclusão da chapa vem
			// só dos ossos em cima dela, tools/build_scar_ossuario.gd)
			c = vec3(0.02, 0.012, 0.01) * (0.75 + 0.5 * tf.a);
			em = RUBRO * smoothstep(0.25, 0.8, fundo) * 1.2 * viva;
			rug = 0.78;
			h = (tf.r - 0.5) * 0.004;
		}
		ALBEDO = c;
		ROUGHNESS = clamp(rug, 0.12, 1.0);
		METALLIC = 0.0;
		SPECULAR = 0.4;
		AO = ao;
		AO_LIGHT_AFFECT = 0.4;
		EMISSION = em;
		NORMAL = relevo(NORMAL, VERTEX * 100.0, h * esc);
	} else {
		// ---------------- metal preto envelhecido (as peças da SCAR) ----------------
		vec4 dn = texture(tex_n, UV);
		vec4 dv = texture(tex_v, UV);
		bool poli = id == 1 || id == 2 || id == 5 || id == 8;
		vec3 c = vec3(0.03, 0.029, 0.031) * (0.85 + 0.3 * dv.r);
		float rug = poli ? 0.55 : 0.4;
		float met = poli ? 0.25 : 0.78;
		if (id == 5) {
			rug = 0.85;
			met = 0.0;
		}
		// quinas gastas: só a beirada mostra o aço
		float w = COLOR.g * smoothstep(0.5, 0.72, dv.g);
		float k = max(w, dv.a * 0.1);
		vec3 gasto = poli ? vec3(0.075, 0.072, 0.07) : vec3(0.3, 0.29, 0.29);
		c = mix(c, gasto, k * (poli ? 0.5 : 0.85));
		// sangue velho nos cantos fundos
		c = mix(c, vec3(0.035, 0.009, 0.007), clamp(fundo * 0.7, 0.0, 0.55));
		vec3 em = vec3(0.0);
		float yd = mp.y * 100.0;
		float sd = mp.x * 100.0;
		// peças pequenas em vermelho rubi: gatilho e botão do pente
		bool rubi = (id == 3 && abs(sd) < 0.3 && x > 5.3 && x < 6.7 && yd < -4.1 && yd > -6.0)
			|| (id == 3 && x > 10.3 && x < 11.2 && yd > -4.1 && yd < -3.2);
		if (rubi) {
			c = mix(vec3(0.3, 0.016, 0.012), vec3(0.62, 0.07, 0.045), k);
			rug = 0.3;
			met = 0.9;
		}
		// rachaduras acesas no metal em volta da caveira do encaixe (lados de baixo da caixa e do encaixe do pente)
		float lado = smoothstep(0.7, 0.92, abs(mn.x));
		float rq = length(vec2(x - 15.25, yd + 4.05));
		float zona = lado * (1.0 - smoothstep(2.4, 4.8, rq)) * step(abs(sd), 2.6);
		if (zona > 0.01) {
			float v = texture(tex_t, vec2(x, yd) * 0.19 + vec2(0.37, 0.11)).b;
			c = mix(c, vec3(0.012, 0.004, 0.003), smoothstep(0.12, 0.5, v) * zona);
			em += RUBRO * (smoothstep(0.5, 0.92, v) * 2.4 + smoothstep(0.12, 0.5, v) * 0.3) * zona * viva;
		}
		if (id == 4) {
			c = vec3(0.36, 0.36, 0.38);
			rug = 0.26;
			met = 1.0;
		}
		if (id == 7) {
			// furos: escuros; nos respiros do guarda-mão, carvão em brasa lá no fundo: pedaços escuros com as frestas
			// acesas (laranja no meio da fresta, vermelho em volta), o calor andando devagar por baixo e tremendo
			float hg = step(21.5, x) * step(x, 43.8);
			float dp = smoothstep(1.9, 1.3, abs(sd));
			vec2 cq = vec2(x, yd) * 1.9;
			vec2 ci = floor(cq);
			vec2 cf = fract(cq);
			float d1 = 8.0;
			float d2 = 8.0;
			vec2 id1 = vec2(0.0);
			vec2 id2 = vec2(0.0);
			for (int j = -1; j <= 1; j++) {
				for (int i = -1; i <= 1; i++) {
					vec2 g = vec2(float(i), float(j));
					vec2 r = g + hash22(ci + g) * 0.85 + 0.075 - cf;
					float d = dot(r, r);
					if (d < d1) {
						d2 = d1;
						id2 = id1;
						d1 = d;
						id1 = ci + g;
					} else if (d < d2) {
						d2 = d;
						id2 = ci + g;
					}
				}
			}
			float e = sqrt(d2) - sqrt(d1);
			float fresta = 1.0 - smoothstep(0.0, 0.13, e);
			float halo = 1.0 - smoothstep(0.0, 0.38, e);
			// cada fresta com a sua força (umas quase apagadas), e o calor do pedaço vazando em volta dela
			float forca = 0.25 + 0.75 * hash22(id1 + id2 * 1.37).x;
			float pedra = hash22(id1).y;
			float calor = smoothstep(0.25, 0.85, texture(tex_t, vec2(x, yd) * 0.09 + vec2(TIME * 0.02, -TIME * 0.045)).a);
			float tremor = 0.8 + 0.2 * sin(TIME * 5.3 + x * 1.7) * sin(TIME * 3.1 + yd * 2.3);
			float quente = (fresta * fresta * forca + halo * halo * (0.12 + 0.3 * pedra)) * (0.3 + 0.7 * calor) * tremor;
			c = vec3(0.012, 0.007, 0.006) * (0.5 + pedra);
			em = (RUBRO * (0.012 + 0.05 * calor) + mix(RUBRO, vec3(1.0, 0.42, 0.08), quente) * quente * 2.6) * dp * hg * viva;
			rug = 0.95;
			met = 0.0;
		}
		if (id == 9) {
			c = vec3(0.42, 0.29, 0.10);
			rug = 0.36;
			met = 1.0;
		}
		ALBEDO = c;
		ROUGHNESS = clamp(mix(rug + (dv.b - 0.5) * 0.16, 0.32, k), 0.12, 1.0);
		METALLIC = mix(met, 1.0, k * 0.8);
		SPECULAR = 0.5;
		AO = ao;
		AO_LIGHT_AFFECT = 0.3;
		vec2 g = id == 2 ? dn.ba : dn.rg;
		NORMAL_MAP = vec3((g - 0.5) * (id == 2 ? 1.0 : 0.3) + 0.5, 1.0);
		EMISSION = em;
	}
}
