// M4 LABAREDA (skin lendária de fogo da M4, montada por tools/build_m4.gd --skin=labareda): obsidiana preta com
// quinas de ouro, chamas pintadas com contorno de ouro, rachaduras de lava acesas e o cano em brasa perto da boca.
// Mesmas peças da M4 (COLOR.r = peça, COLOR.g = quina, COLOR.b = oclusão) e mais: 9 ouro polido, 10 brasa viva,
// 11 lente acesa. tex_d = vista de lado da arma (tools/make_m4_labareda.py): R borda das chamas, G calor, B/A rachaduras;
// tex_t = repete a cada 5 cm (faces de cima e de baixo): R/G rachaduras, B/A ruídos do tremor do fogo.
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_d : filter_linear_mipmap;
uniform sampler2D tex_t : filter_linear_mipmap, repeat_enable;
uniform float clarear : hint_range(0.5, 3.0) = 1.35;
uniform float brilho : hint_range(0.0, 3.0) = 1.0;

const vec3 OURO = vec3(1.0, 0.68, 0.26);

varying vec3 mp;
varying vec3 mn;

void vertex() {
	mp = VERTEX;
	mn = NORMAL;
}

vec3 fogo(float h) {
	vec3 ponta = vec3(0.55, 0.035, 0.015);
	vec3 meio = vec3(1.0, 0.34, 0.04);
	vec3 base = vec3(1.0, 0.80, 0.30);
	return h < 0.5 ? mix(ponta, meio, h * 2.0) : mix(meio, base, h * 2.0 - 1.0);
}

void fragment() {
	int id = clamp(int(COLOR.r * 15.0 + 0.5), 0, 15);
	float x = 14.0 - mp.z * 100.0;          // cm do desenho (0 = traseira do receptor)
	float y = mp.y * 100.0;
	vec4 dn = texture(tex_n, UV);
	vec4 dv = texture(tex_v, UV);
	vec4 dd = texture(tex_d, vec2((x + 27.0) / 86.0, (8.5 - y) / 31.0));
	vec4 tt = texture(tex_t, UV);
	float lado = smoothstep(0.3, 0.55, abs(mn.x));
	float fl = texture(tex_t, vec2(x * 0.021 + TIME * 0.045, y * 0.023 - TIME * 0.12)).b;
	float pulso = (0.8 + 0.2 * sin(TIME * 3.1 - x * 0.33)) * (0.7 + 0.6 * fl) * brilho;

	bool pinta = id == 0 || id == 1 || id == 2 || id == 8;
	vec3 alb = vec3(0.016, 0.012, 0.013);
	float rug = 0.26;
	float met = 0.7;
	float nf = 0.35;
	if (id == 1 || id == 2 || id == 8) {
		alb = vec3(0.021, 0.016, 0.016);
		rug = id == 2 ? 0.72 : 0.42;
		met = 0.0;
		nf = id == 2 ? 1.0 : 0.35;
	} else if (id == 3) {
		alb = vec3(0.034, 0.030, 0.032);
		rug = 0.3;
		met = 0.85;
	} else if (id == 5) {
		alb = vec3(0.018, 0.016, 0.016);
		rug = 0.85;
		met = 0.0;
	} else if (id == 4 || id == 9) {
		alb = OURO * 0.85 / clarear;
		rug = 0.2;
		met = 1.0;
		nf = 0.15;
	}
	alb *= clarear * (0.9 + 0.2 * dv.r);
	rug = clamp(rug + (dv.b - 0.5) * 0.12, 0.08, 1.0);
	vec3 emi = vec3(0.0);

	// chamas pintadas (faces de lado) com o contorno de ouro
	float fd = (dd.r - 0.5) * 2.0;
	float aa = max(fwidth(fd), 0.004);
	float tinta = pinta ? smoothstep(-aa, aa, fd) * lado : 0.0;
	float linha = pinta ? (1.0 - smoothstep(0.045, 0.045 + aa * 1.5, abs(fd))) * lado : 0.0;
	vec3 pc = fogo(dd.g);
	alb = mix(alb, pc * 0.75, tinta);
	rug = mix(rug, 0.24, tinta);
	met = mix(met, 0.3, tinta);
	nf = mix(nf, 0.12, tinta);
	emi += pc * tinta * (0.16 + 0.8 * dd.g * dd.g) * pulso;

	// rachaduras de lava (só no preto)
	float cb = mix(tt.r, dd.b, lado);
	float ca = mix(tt.g, dd.a, lado);
	float cd = (1.0 - cb) * 0.6;
	float cw = ca * 0.075;
	float aac = max(fwidth(cd), 0.004);
	float tem = step(0.03, ca) * ((pinta || id == 3 || id == 5) ? 1.0 : 0.0) * (1.0 - tinta);
	float nucleo = (1.0 - smoothstep(cw * 0.5, cw * 0.5 + aac, cd)) * tem;
	float halo = exp(-cd / 0.12) * tem * 0.3;
	vec3 lava = mix(vec3(1.0, 0.3, 0.035), vec3(1.0, 0.78, 0.3), nucleo);
	alb = mix(alb, vec3(0.9, 0.33, 0.05), nucleo * 0.8);
	rug = mix(rug, 0.6, nucleo);
	met = mix(met, 0.0, nucleo);
	emi += lava * (nucleo * 1.6 + halo) * pulso;

	// quinas de ouro
	float q = (id == 0 || id == 1 || id == 3 || id == 8) ? COLOR.g : 0.0;
	q = max(q, linha);
	alb = mix(alb, OURO * 0.85, q);
	rug = mix(rug, 0.22, q);
	met = mix(met, 1.0, q);
	nf = mix(nf, 0.15, q);

	if (id == 3) {
		// cano em brasa: esquenta perto da boca; dentro do guarda-mão é a fornalha que aparece pelos vãos
		float hb = smoothstep(43.0, 56.5, x);
		float forno = step(19.6, x) * (1.0 - step(47.6, x)) * step(abs(y), 1.75);
		vec3 hc = mix(vec3(0.6, 0.06, 0.012), vec3(1.0, 0.5, 0.08), hb);
		emi += hc * (hb * 1.5 + forno * 0.9) * pulso;
		alb = mix(alb, hc * 0.3, hb);
	} else if (id == 7) {
		emi += vec3(1.0, 0.55, 0.12) * 1.7 * pulso;
	} else if (id == 6) {
		emi += vec3(1.0, 0.45, 0.08) * 2.4;
	} else if (id == 10) {
		alb = vec3(0.9, 0.3, 0.05);
		rug = 0.55;
		met = 0.0;
		nf = 0.0;
		emi = mix(vec3(1.0, 0.28, 0.03), vec3(1.0, 0.82, 0.38), fl) * 2.3 * pulso;
	} else if (id == 11) {
		alb = vec3(0.3, 0.08, 0.0);
		rug = 0.05;
		met = 0.2;
		nf = 0.0;
		emi = vec3(1.0, 0.5, 0.1) * (1.6 + 0.3 * sin(TIME * 5.0));
	}

	ALBEDO = alb;
	ROUGHNESS = rug;
	METALLIC = met;
	SPECULAR = 0.5;
	AO = COLOR.b;
	AO_LIGHT_AFFECT = 0.3;
	vec2 g = id == 2 ? dn.ba : dn.rg;
	NORMAL_MAP = vec3((g - 0.5) * nf + 0.5, 1.0);
	EMISSION = emi;
}
