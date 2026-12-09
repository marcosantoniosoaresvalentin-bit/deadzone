// Calça do Exército: sarja camuflada (woodland), cinto tático preto com fivela, bolsos cargo nas laterais das coxas,
// joelho reforçado, bolsos de trás com lapela e barra com costura dupla. Posição de descanso (cm) vem em UV2 (x, z)
// e UV.x (y); COLOR.g = normal y de descanso (frente < 0,5 < costas), COLOR.b = quanto aponta para o lado.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D camo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D malha : filter_linear_mipmap, repeat_enable;
uniform float waist = 101.0;
uniform float cuff = 9.5;
uniform float esc = 40.0;            // tamanho da repetição do tecido (cm)
uniform float sat = 0.72;            // sarja lavada: saturação e escurecimento
uniform float dark = 0.72;
uniform float joelho = 1.0;          // joelho reforçado
uniform float cargo = 1.0;           // bolsos cargo nas coxas
uniform float cinto = 1.0;           // 1 = cinto tático; 0 = cós de elástico com cordão
uniform vec4 vivo = vec4(0.0);       // filete na lateral: cor + largura (cm)
uniform float punho = 0.0;           // barra de elástico canelado (jogger)
uniform sampler2D ossos : source_color, filter_linear_mipmap;
uniform float usa_ossos = 0.0;       // ossos das pernas na frente (conjunto Ceifador)
uniform float brilho = 0.0;

// membros que empurram o pano para fora (scripts/pano.gd põe a cada quadro; espaço do modelo, cm): cilindro de a até b
// (pontas retas; a.w negativo: meia esfera em a) com raio de |a.w| até b.w. Cada vértice traz a distância dele até cada
// cilindro parado (CUSTOM0, CUSTOM1) e o raio nunca passa disso: parado nada se mexe; a pele que vem por dentro (coxa que
// sobe, braço, canela) não atravessa a roupa
uniform vec4 cap_a[8];
uniform vec4 cap_b[8];
uniform int ncap = 0;

vec3 empurra(vec3 v, vec4 l0, vec4 l1) {
	float lim[8] = float[8](l0.x, l0.y, l0.z, l0.w, l1.x, l1.y, l1.z, l1.w);
	for (int i = 0; i < ncap; i++) {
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
}

// distância de um ponto até a borda de uma caixa (negativo dentro)
float box(vec2 p, vec2 a, vec2 b) {
	vec2 c = (a + b) * 0.5;
	vec2 h = abs(b - a) * 0.5;
	vec2 d = abs(p - c) - h;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// costura pontilhada a "at" cm de uma borda (d = distância até a borda, negativa dentro)
float stitch(float d, float at, vec3 p) {
	return (1.0 - smoothstep(0.05, 0.12, abs(d + at))) * step(0.45, fract((p.x + p.y + p.z) * 1.5));
}

void fragment() {
	float side = smoothstep(0.6, 0.7, sd);
	float wz = waist + 2.5 * smoothstep(0.0, 8.0, rp.y);     // cós (mais alto atrás)
	// tecido: estampa projetada de frente/de trás e de lado (40 cm por repetição)
	vec3 cf = texture(camo, vec2(rp.x, -rp.z) / esc).rgb;
	vec3 cs = texture(camo, vec2(rp.y, -rp.z) / esc + vec2(0.37, 0.11)).rgb;
	vec3 col = mix(cf, cs, side);
	// partes viradas para cima/baixo (virilha, dobra do bumbum): projeção de cima, sem esticar a estampa
	float nz = sqrt(max(0.0, 1.0 - ny * ny - sd * sd));
	col = mix(col, texture(camo, rp.xy / esc + vec2(0.61, 0.23)).rgb, smoothstep(0.62, 0.72, nz));
	// sarja lavada: menos saturada e mais escura que a estampa
	col = mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))), col, sat) * dark;
	float k = mix(texture(malha, vec2(rp.x + rp.z * 0.5, rp.z) * 0.11).r, texture(malha, vec2(rp.y + rp.z * 0.5, rp.z) * 0.11).r, side);
	col *= 0.86 + 0.24 * k;
	float ax = abs(rp.x);
	float front = smoothstep(-0.2, -0.45, ny);
	float back = smoothstep(0.2, 0.45, ny);
	float outer = smoothstep(0.5, 0.75, sd) * step(10.5, ax);
	float h = 0.0;           // relevo (cm)
	float sti = 0.0;         // costuras
	float shade = 1.0;       // sombra de dobra e de borda
	// joelho reforçado (frente): pano dobrado, um pouco mais escuro, costura em volta
	float dk = box(vec2(ax, rp.z), vec2(6.0, 41.0), vec2(15.0, 55.0));
	if (joelho > 0.5 && front > 0.0 && dk < 0.0) {
		shade *= mix(1.0, 0.86, front);
		h += 0.12 * front;
	}
	sti += stitch(dk, 0.45, rp) * front * joelho;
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
		sti += (stitch(dp, 0.4, rp) + stitch(dfl, 0.4, rp)) * outer;
		// botão de pressão da lapela
		float bt = length(vec2(rp.y + 1.0, rp.z - 67.2));
		if (bt < 0.55) {
			col = mix(col, vec3(0.12, 0.12, 0.1), outer);
			h += 0.2 * outer;
		}
	}
	// bolsos da frente (corte inclinado) e braguilha
	float lp = dot(vec2(ax - 9.0, rp.z - 96.0), normalize(vec2(10.0, 5.0)));
	if (front > 0.0 && rp.z > 85.0 && rp.z < wz - 3.6 && ax > 8.0 && ax < 15.5) {
		shade *= 1.0 - 0.22 * front * (1.0 - smoothstep(0.0, 0.25, abs(lp)));
		sti += stitch(-abs(lp), 0.5, rp) * front;
	}
	if (rp.z > 81.0 && rp.z < wz - 3.6) {
		sti += (1.0 - smoothstep(0.05, 0.12, abs(rp.x - 2.9))) * step(0.45, fract(rp.z * 1.5)) * front * step(rp.z, 96.0);
		shade *= 1.0 - 0.25 * front * (1.0 - smoothstep(0.0, 0.2, abs(rp.x))) ;
	}
	// bolsos de trás com lapela
	float db = box(vec2(ax, rp.z), vec2(4.0, 81.0), vec2(13.5, 92.0));
	float dbf = box(vec2(ax, rp.z), vec2(3.6, 89.0), vec2(13.9, 93.0));
	if (back > 0.0) {
		if (db < 0.0) h += 0.25 * back;
		if (dbf < 0.0) {
			h += 0.2 * back;
			shade *= 1.0 - 0.28 * back * smoothstep(-1.0, 0.0, -abs(rp.z - 89.0) + 0.6);
		}
		sti += (stitch(db, 0.4, rp) + stitch(dbf, 0.4, rp)) * back;
	}
	// barra: costura dupla
	float dh = rp.z - cuff;
	sti += (1.0 - smoothstep(0.05, 0.12, abs(dh - 1.6))) * step(0.45, fract((rp.x + rp.y) * 1.5));
	sti += (1.0 - smoothstep(0.05, 0.12, abs(dh - 2.1))) * step(0.45, fract((rp.x + rp.y) * 1.5));
	shade *= 0.8 + 0.2 * smoothstep(0.0, 0.8, dh);
	// dobras: pano amontoado na barra, atrás do joelho, na virilha e no quadril
	h += smoothstep(cuff + 17.0, cuff + 2.0, rp.z) * sin(rp.z * 1.25 + sin(rp.x * 0.5 + rp.y * 0.4) * 1.6) * 0.35;
	h += back * smoothstep(5.0, 0.0, abs(rp.z - 48.0)) * sin(rp.z * 1.9 + rp.x * 0.3) * 0.3;
	h += front * smoothstep(9.0, 0.0, abs(rp.z - 83.0)) * smoothstep(12.0, 3.0, ax) * sin((rp.z + ax * 1.3) * 0.9) * 0.3;
	h += sin(rp.z * 0.45 + rp.x * 0.2) * 0.05;
	col *= shade;
	// cinto tático: fita preta com fivela de metal na frente e passadores camuflados por cima
	if (cinto > 0.5 && rp.z > wz - 3.7) {
		vec3 web = vec3(0.05, 0.05, 0.05) * (0.8 + 0.5 * texture(malha, vec2(rp.x * 2.0, rp.z) * 0.2).r);
		float loop = (1.0 - step(0.6, abs(ax - 8.5))) + (1.0 - step(0.6, abs(ax - 15.0))) + back * (1.0 - step(0.6, ax));
		col = mix(web, col, clamp(loop, 0.0, 1.0));
		h += 0.25 + 0.15 * clamp(loop, 0.0, 1.0);
		float bk = box(vec2(rp.x, rp.z), vec2(-3.3, wz - 3.9), vec2(3.3, wz + 0.2));
		if (front > 0.3 && bk < 0.0) {
			col = vec3(0.32, 0.32, 0.3) * (0.7 + 0.6 * smoothstep(-0.8, 0.0, bk));
			h += 0.4;
		}
	}
	// cós de elástico (sem cinto): faixa canelada com cordão na frente
	if (cinto < 0.5 && rp.z > wz - 4.0) {
		col *= 0.8 + 0.25 * (0.5 + 0.5 * sin(rp.x * 5.0 + rp.y * 5.0));
		h += 0.2;
		float cd = front * (1.0 - smoothstep(0.25, 0.45, abs(rp.z - (wz - 2.0) + 0.0) + max(0.0, ax - 2.5) * 0.8));
		col = mix(col, vec3(0.85, 0.83, 0.8), cd * step(ax, 4.5));
		col = mix(col, vec3(0.85, 0.83, 0.8), front * step(ax, 2.8) * step(abs(ax - 1.8), 0.35) * step(wz - 10.0, rp.z) * step(rp.z, wz - 2.0));
	}
	// barra de elástico canelado (jogger)
	if (punho > 0.0 && rp.z < cuff + 5.0) {
		col *= 0.78 + 0.3 * (0.5 + 0.5 * sin((rp.x + rp.y) * 4.5));
		h += 0.15;
	}
	// filete na lateral (do cós até a barra)
	if (vivo.a > 0.0) {
		float vb = smoothstep(0.75, 0.85, sd) * step(cuff + (punho > 0.0 ? 5.0 : 0.0), rp.z) * step(rp.z, wz - 4.0);
		float vy = abs(rp.y + 0.5);
		col = mix(col, vivo.rgb, vb * (1.0 - smoothstep(vivo.a - 0.2, vivo.a + 0.2, vy)));
	}
	// ossos das pernas (frente): fêmur, patela, tíbia; o contorno vermelho acende
	vec3 em = vec3(0.0);
	if (usa_ossos > 0.5 && front > 0.0) {
		float lc = mix(11.0, 9.0, smoothstep(48.0, 85.0, rp.z));
		vec2 u = vec2((ax - lc) / 32.0 + 0.5, (100.0 - rp.z) / 100.0);
		if (u.x > 0.0 && u.x < 1.0 && u.y > 0.0 && u.y < 1.0) {
			vec4 o = texture(ossos, u);
			float oa = o.a * front;
			col = mix(col, o.rgb, oa);
			em = brilho * oa * max(o.r - o.g * 1.5, 0.0) * vec3(1.0, 0.08, 0.04);
		}
	}
	col = mix(col, col * 0.55 + vec3(0.02), clamp(sti, 0.0, 1.0) * 0.6);
	if (!FRONT_FACING) {
		col *= 0.45;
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
	NORMAL = normalize(abs(det) * NORMAL - grad * 1.6);
	ALBEDO = col;
	EMISSION = em;
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
