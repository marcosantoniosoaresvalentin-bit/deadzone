// Tênis DZ Strike: couro branco, camurça preta na biqueira/calcanhar/ilhoses, raio amarelo na lateral, cadarço preto,
// solado branco com filete amarelo, sola de borracha com cravos, gola acolchoada preta e forro ciano.
// Posição de descanso do pé (cm): UV2 = (y ao longo do pé: dedos -20 .. calcanhar +9, z altura), UV.x = distância ao meio do pé.
// COLOR: r = quanto aponta para fora (lateral), g = normal para cima, b = normal para trás.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D malha : filter_linear_mipmap, repeat_enable;
uniform vec3 c_couro = vec3(0.68, 0.67, 0.64);
uniform vec3 c_camurca = vec3(0.045, 0.045, 0.05);
uniform vec3 c_raio = vec3(0.95, 0.66, 0.06);
uniform vec3 c_forro = vec3(0.08, 0.75, 0.78);
uniform vec3 c_sola = vec3(0.76, 0.76, 0.74);
uniform vec3 c_borracha = vec3(0.07, 0.065, 0.06);

varying vec3 fp;     // (x ao meio, y, z)
varying vec3 fn;     // (fora, cima, trás)

float collar(float y) {
	return 8.4 + 1.6 * smoothstep(2.0, 7.0, y) + 5.4 * smoothstep(-0.5, -4.5, y) - 2.0 * smoothstep(-9.0, -14.0, y);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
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
	float grain = texture(malha, vec2(y, z + xr) * 0.11).r;
	float fine = texture(malha, vec2(y * 0.9 + xr, z) * 0.45).r;
	vec3 col = c_couro * (0.94 + 0.1 * grain);
	float rough = 0.62;
	float h = (grain - 0.5) * 0.02;            // relevo (cm)
	float cz = collar(y);
	// --- camurça: biqueira, contraforte do calcanhar, ilhoses ---
	float toe = smoothstep(-12.6, -13.2, y + 0.35 * (z - 3.0));
	float heel = smoothstep(4.0, 4.6, y - 0.45 * (z - 3.5)) * (1.0 - smoothstep(cz - 1.3, cz - 1.0, z));
	float eye = (smoothstep(1.4, 1.7, abs(xr)) - smoothstep(3.2, 3.5, abs(xr))) * step(-12.8, y) * step(y, -0.8) * smoothstep(0.15, 0.35, up);
	float suede = max(heel, eye) * step(4.0, z);
	col = mix(col, c_camurca * (0.85 + 0.35 * fine), suede);
	rough = mix(rough, 0.97, suede);
	// furinhos de ventilação na biqueira de couro
	vec2 g = fract(vec2(y, z + xr * 0.5) * 1.45) - 0.5;
	float holes = (1.0 - smoothstep(0.1, 0.16, length(g))) * smoothstep(-15.5, -16.5, y) * step(4.2, z) * step(z, 6.0) * smoothstep(0.2, 0.5, up);
	holes = 0.0;
	// costura em volta das peças de camurça
	float edgeTo = abs(y + 0.35 * (z - 3.0) + 12.9);
	float edgeHe = abs(y - 0.45 * (z - 2.5) - 4.3);
	float st = (1.0 - smoothstep(0.05, 0.11, abs(min(edgeTo, edgeHe) - 0.32))) * step(3.4, z);
	st *= step(0.45, fract((y + z) * 2.6));
	col = mix(col, vec3(0.75, 0.74, 0.7), st * 0.85);
	h -= st * 0.02;
	// --- raio amarelo na lateral (marca DZ), com borda preta ---
	vec2 q = vec2(y, z);
	float d = min(min(seg(q, vec2(-12.0, 5.0), vec2(-4.6, 8.0)), seg(q, vec2(-4.6, 8.0), vec2(-3.0, 5.6))), seg(q, vec2(-3.0, 5.6), vec2(4.4, 8.4)));
	float side = smoothstep(0.3, 0.55, abs(outw)) * step(4.2, z) * step(z, cz - 0.6);
	float bolt = (1.0 - smoothstep(0.55, 0.66, d)) * side;
	float bord = (1.0 - smoothstep(0.78, 0.9, d)) * side;
	col = mix(col, c_camurca, bord);
	col = mix(col, c_raio * (0.92 + 0.12 * grain), bolt);
	rough = mix(rough, 0.42, bolt);
	h += bord * 0.05;
	// --- cadarço: tiras cruzadas sobre a língua ---
	float lz = step(-12.4, y) * step(y, -2.6) * smoothstep(0.2, 0.4, up);
	float u = abs(xr);
	// cadarço cruzado em X: duas tiras diagonais, uma por cima da outra
	float k1 = fract((y + xr * 0.6) / 1.5);
	float k2 = fract((y - xr * 0.6) / 1.5 + 0.5);
	float l1 = 1.0 - smoothstep(0.2, 0.3, abs(k1 - 0.5));
	float l2 = 1.0 - smoothstep(0.2, 0.3, abs(k2 - 0.5));
	float rung = l1 > 0.5 ? k1 : k2;
	float lace = max(l1, l2) * (1.0 - smoothstep(1.45, 1.6, u)) * lz;
	float tongue = (1.0 - smoothstep(1.4, 1.6, u)) * lz;
	col = mix(col, c_camurca * 1.6, tongue * 0.9);
	col = mix(col, vec3(0.86, 0.85, 0.82) * (0.9 + 0.1 * fine), lace);
	h += lace * 0.16 * (0.6 + 0.4 * sin(rung * 6.283));
	col *= 1.0 - (max(l1, l2) - lace) * 0.0;
	// ilhós (argolinhas metálicas)
	float ey = fract((y + 12.4) / 1.5) - 0.5;
	float eyelet = (1.0 - smoothstep(0.16, 0.24, length(vec2(ey * 1.5, abs(xr) - 2.1)))) * lz;
	col = mix(col, vec3(0.55, 0.56, 0.58), eyelet);
	rough = mix(rough, 0.3, eyelet);
	// --- língua (sobe acima do cadarço) com etiqueta amarela ---
	float tg = smoothstep(-2.2, -3.0, y) * step(cz - 3.6, z) * (1.0 - smoothstep(2.0, 2.4, abs(xr)));
	col = mix(col, c_camurca * 1.5, tg);
	float lbl = tg * step(cz - 2.4, z) * step(z, cz - 1.0) * (1.0 - smoothstep(0.7, 0.85, abs(xr)));
	col = mix(col, c_raio, lbl);
	// --- gola acolchoada preta e alça amarela no calcanhar ---
	float pad = smoothstep(cz - 2.2, cz - 1.9, z) * step(-2.2, y);
	col = mix(col, c_camurca * 1.3, pad);
	h += pad * 0.06 * sin((cz - z) * 3.0);
	float tab = step(6.6, y) * smoothstep(cz - 2.6, cz - 2.3, z) * (1.0 - smoothstep(0.9, 1.1, abs(xr)));
	col = mix(col, c_raio, tab);
	// vincos de dobra na biqueira (tênis usado) e sombra onde o cabedal encontra o solado
	float crease = smoothstep(-8.0, -9.5, y) * smoothstep(-12.5, -11.0, y) * smoothstep(0.1, 0.4, up) * (1.0 - lz);
	float cw = sin(y * 6.0 + xr * 1.3) * 0.5 + 0.5;
	col *= 1.0 - crease * 0.18 * cw;
	h -= crease * cw * 0.05;
	col *= mix(0.72, 1.0, smoothstep(4.1, 5.4, z));
	// --- solado ---
	float mid = 1.0 - smoothstep(3.9, 4.15, z);
	col = mix(col, c_sola * (0.95 + 0.06 * fine), mid);
	rough = mix(rough, 0.7, mid);
	float pin = (1.0 - smoothstep(0.06, 0.12, abs(z - 3.3))) * mid;
	col = mix(col, c_raio, pin);
	float ribs = mid * step(1.0, z) * (1.0 - smoothstep(0.15, 0.25, abs(fract(z * 1.8) - 0.5))) * 0.3;
	col *= 1.0 - ribs * 0.25;
	h -= ribs * 0.04;
	float rub = 1.0 - smoothstep(1.0, 1.2, z);
	vec2 tr = fract(vec2(y * 0.9 + xr * 0.6, xr * 0.9 - y * 0.4) * 1.1) - 0.5;
	float lug = smoothstep(0.32, 0.22, max(abs(tr.x), abs(tr.y)));
	col = mix(col, c_borracha * (0.9 + 0.2 * lug), rub);
	rough = mix(rough, 0.9, rub);
	h += rub * lug * 0.15 * smoothstep(-0.3, -0.7, up);
	// por dentro: forro ciano
	if (!FRONT_FACING) {
		col = c_forro * 0.6;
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
	NORMAL = normalize(abs(det) * NORMAL - grad * 1.6);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
