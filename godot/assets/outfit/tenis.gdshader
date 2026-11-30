// Tênis DZ Low: tênis de quadra de cano baixo em couro preto/branco/vermelho.
// Marcas próprias do jogo: raio vermelho na lateral, mira vermelha na língua e no calcanhar.
// Coordenadas da forma do tênis (cm): UV2 = (y ao longo do pé: ponta -22 .. calcanhar +10, z altura), UV.x = distância ao meio do pé.
// COLOR: r = quanto aponta para fora (lateral), g = normal para cima, b = normal para trás.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D malha : filter_linear_mipmap, repeat_enable;
uniform vec3 c_preto = vec3(0.028, 0.028, 0.03);
uniform vec3 c_branco = vec3(0.78, 0.78, 0.77);
uniform vec3 c_verm = vec3(0.62, 0.03, 0.05);
uniform vec3 c_sola = vec3(0.8, 0.8, 0.78);

varying vec3 fp;     // (x ao meio, y, z)
varying vec3 fn;     // (fora, cima, trás)

float collar(float y) {
	return 8.0 + 1.7 * smoothstep(2.0, 7.0, y) + 4.6 * smoothstep(-0.5, -4.5, y) - 2.0 * smoothstep(-9.0, -14.0, y);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

// mira do jogo (anel + cruz), em coordenadas locais (cm)
float mira(vec2 p, float r) {
	float d = abs(length(p) - r);
	float ring = 1.0 - smoothstep(0.1, 0.17, d);
	float cx = (1.0 - smoothstep(0.06, 0.12, abs(p.x))) * step(abs(p.y), r * 1.35) * step(r * 0.45, abs(p.y));
	float cy = (1.0 - smoothstep(0.06, 0.12, abs(p.y))) * step(abs(p.x), r * 1.35) * step(r * 0.45, abs(p.x));
	float dot0 = 1.0 - smoothstep(0.1, 0.16, length(p));
	return max(max(ring, dot0), max(cx, cy));
}

void vertex() {
	fp = vec3(UV.x, UV2.x, UV2.y);
	fn = COLOR.rgb * 2.0 - 1.0;
}

void fragment() {
	float y = fp.y;
	float z = fp.z;
	float xr = fp.x;
	float up = fn.y;
	float outw = fn.x;
	float cz = collar(y);
	// textura do couro (granulado) e relevo
	float grain = texture(malha, vec2(y, z + xr) * 0.16).r;
	float fine = texture(malha, vec2(y * 0.9 + xr, z) * 0.5).r;
	float h = (grain - 0.5) * 0.012;
	// ---------- painéis do cabedal ----------
	// fronteiras (vista de lado): ponta branca | painel preto do cadarço | lateral branca | calcanhar preto
	float yToe = -13.2 - 0.35 * (z - 5.0);
	float yLace = -6.8 + 0.85 * (z - 5.0);
	float yHeel = 3.2 - 0.55 * (z - 5.0);
	float mud = 5.0 + 0.5 * smoothstep(-2.0, 6.0, y);          // faixa preta da base, sobe um pouco atrás
	float isMud = 1.0 - smoothstep(mud - 0.06, mud + 0.06, z);
	float isToe = 1.0 - smoothstep(yToe - 0.06, yToe + 0.06, y);
	float isFront = smoothstep(yToe - 0.06, yToe + 0.06, y) * (1.0 - smoothstep(yLace - 0.06, yLace + 0.06, y));
	float isHeel = smoothstep(yHeel - 0.06, yHeel + 0.06, y);
	// em cima do pé (perto do cadarço) é sempre o painel preto
	float lacePanel = (1.0 - smoothstep(3.3, 3.6, abs(xr))) * smoothstep(0.25, 0.45, up) * step(-14.0, y) * step(y, -1.0);
	float black = max(max(isMud, isFront), max(isHeel, lacePanel));
	black *= 1.0 - isToe * (1.0 - isMud) * (1.0 - lacePanel);
	vec3 col = mix(c_branco * (0.95 + 0.08 * grain), c_preto * (0.85 + 0.4 * grain), black);
	float rough = mix(0.5, 0.42, black);
	// furinhos da ponta
	vec2 g = fract(vec2(y * 1.05, xr * 1.05 + 0.5 * floor(y * 1.05))) - 0.5;
	float holes = (1.0 - smoothstep(0.1, 0.15, length(g))) * isToe * (1.0 - isMud) * smoothstep(0.35, 0.6, up) * step(y, -15.0);
	col *= 1.0 - 0.75 * holes;
	h -= holes * 0.08;
	// costuras ao longo das bordas dos painéis (pontinhos claros no preto, escuros no branco)
	float e1 = abs(y - yToe);
	float e2 = abs(y - yLace);
	float e3 = abs(y - yHeel);
	float e4 = abs(z - mud);
	float ed = min(min(e1, e2), min(e3, e4));
	float stitch = (1.0 - smoothstep(0.04, 0.09, abs(ed - 0.3))) * step(3.6, z) * step(z, cz - 0.4);
	stitch *= step(0.5, fract((y + z * 0.7) * 2.8));
	col = mix(col, mix(vec3(0.18), vec3(0.75), black), stitch * 0.9);
	h += (1.0 - smoothstep(0.0, 0.2, ed)) * 0.03;           // borda da peça sobreposta
	// ---------- raio vermelho na lateral (marca DZ) ----------
	vec2 q = vec2(y, z);
	float d = min(min(seg(q, vec2(-5.6, 5.5), vec2(-1.2, 7.7)), seg(q, vec2(-1.2, 7.7), vec2(-1.9, 6.1))), seg(q, vec2(-1.9, 6.1), vec2(2.6, 8.1)));
	float side = smoothstep(0.35, 0.6, abs(outw)) * step(z, cz - 0.7);
	float bolt = (1.0 - smoothstep(0.5, 0.58, d)) * side;
	col = mix(col, c_verm * (0.9 + 0.15 * grain), bolt);
	rough = mix(rough, 0.38, bolt);
	h += bolt * 0.07;
	float bst = (1.0 - smoothstep(0.03, 0.07, abs(d - 0.38))) * side * step(0.5, fract((y + z) * 3.0));
	col = mix(col, vec3(0.85, 0.75, 0.75), bst * 0.6);
	// ---------- cadarço preto em X, ilhoses ----------
	float lz = step(-12.6, y) * step(y, -2.4) * smoothstep(0.25, 0.45, up);
	float u = abs(xr);
	float k1 = fract((y + xr * 0.6) / 1.45);
	float k2 = fract((y - xr * 0.6) / 1.45 + 0.5);
	float l1 = 1.0 - smoothstep(0.2, 0.3, abs(k1 - 0.5));
	float l2 = 1.0 - smoothstep(0.2, 0.3, abs(k2 - 0.5));
	float lace = max(l1, l2) * (1.0 - smoothstep(1.7, 1.85, u)) * lz;
	float rung = l1 > 0.5 ? k1 : k2;
	col = mix(col, vec3(0.05, 0.05, 0.055), lace);
	rough = mix(rough, 0.75, lace);
	h += lace * 0.06 * (0.55 + 0.45 * sin(rung * 6.283));
	col *= 1.0 - (1.0 - lace) * (1.0 - smoothstep(1.7, 1.9, u)) * lz * 0.5;     // vão entre as tiras (sombra)
	float ey = fract((y + 12.6) / 1.45) - 0.5;
	float eyelet = (1.0 - smoothstep(0.13, 0.2, length(vec2(ey * 1.45, u - 2.3)))) * lz;
	col = mix(col, vec3(0.0), eyelet);
	h -= eyelet * 0.03;
	// ---------- língua preta com a mira vermelha ----------
	float tg = smoothstep(-2.2, -3.0, y) * step(cz - 3.4, z) * (1.0 - smoothstep(2.1, 2.4, u));
	col = mix(col, c_preto * (0.9 + 0.3 * fine), tg);
	float tm = mira(vec2(xr, z - (cz - 1.6)), 0.62) * tg;
	col = mix(col, c_verm, tm);
	h += tm * 0.03;
	// ---------- gola acolchoada: preta, com a parte de trás vermelha ----------
	float pad = smoothstep(cz - 2.1, cz - 1.8, z) * step(-2.2, y);
	col = mix(col, c_preto * 1.2, pad);
	h += pad * 0.06 * sin((cz - z) * 3.2);
	float redc = pad * smoothstep(2.0, 3.5, y);
	col = mix(col, c_verm * (0.85 + 0.2 * grain), redc);
	// ---------- calcanhar: mira vermelha em relevo ----------
	float hm = mira(vec2(xr, z - 6.4), 0.95) * step(6.5, y) * smoothstep(0.3, 0.6, fn.z) * (1.0 - pad);
	col = mix(col, c_verm, hm);
	h += hm * 0.05;
	// ---------- solado: entressola branca com costura, sola de borracha vermelha com frisos ----------
	col *= mix(0.78, 1.0, smoothstep(3.4, 4.3, z));            // sombra onde o couro encontra a sola
	float mid = 1.0 - smoothstep(3.25, 3.45, z);
	vec3 midc = c_sola * (0.93 + 0.1 * fine);
	float tex = step(0.5, fract(y * 1.6 + z * 0.4)) * (1.0 - smoothstep(1.6, 1.8, z)) * step(1.2, z);
	midc *= 1.0 - tex * 0.06;
	col = mix(col, midc, mid);
	rough = mix(rough, 0.7, mid);
	float mst = (1.0 - smoothstep(0.04, 0.08, abs(z - 2.85))) * step(0.5, fract(y * 2.6)) * mid;
	col = mix(col, vec3(0.45), mst);
	h -= mst * 0.03;
	float rub = 1.0 - smoothstep(1.05, 1.2, z);
	float rib = 1.0 - smoothstep(0.18, 0.28, abs(fract(y * 1.25) - 0.5));
	col = mix(col, c_verm * (0.75 + 0.25 * rib), rub);
	rough = mix(rough, 0.85, rub);
	h += rub * rib * 0.08 * smoothstep(0.3, 0.7, abs(outw) + abs(fn.z));
	// embaixo: anéis concêntricos (sola de quadra)
	float bottom = smoothstep(-0.5, -0.8, up);
	float rings = 1.0 - smoothstep(0.15, 0.3, abs(fract(length(vec2(xr, y + 13.0)) * 0.9) - 0.5));
	col = mix(col, c_verm * (0.7 + 0.3 * rings), bottom);
	h += bottom * rings * 0.1;
	// por dentro: forro preto
	if (!FRONT_FACING) {
		col = vec3(0.04);
		rough = 0.9;
		h = 0.0;
	}
	// relevo pelas derivadas da tela
	float hh = h * 0.01;
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 r1 = cross(dpy, NORMAL);
	vec3 r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	vec3 grad = sign(det) * (dFdx(hh) * r1 + dFdy(hh) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * 1.1);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
