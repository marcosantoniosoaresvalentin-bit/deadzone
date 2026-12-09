// Camiseta de algodão preta com estampa de silk. Posição de descanso (cm) vem em UV2 (x, z) e UV.x (y);
// COLOR.r = quanto o pano balança, COLOR.g = normal y de descanso (frente/costas), COLOR.b = lado.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D estampa : source_color, filter_linear_mipmap;
uniform sampler2D malha : filter_linear_mipmap, repeat_enable;
uniform vec3 sway = vec3(0.0);       // deslocamento da barra (espaço do modelo, cm)
uniform float flutter = 0.0;         // vento: 0 parado, 1 correndo, mais na queda livre
uniform vec3 cor = vec3(0.03, 0.03, 0.034);
// área da estampa (cm): centro x, topo z, tamanho, frente/costas
uniform vec3 fr = vec3(0.0, 144.0, 29.0);
uniform vec3 br = vec3(0.0, 145.0, 32.0);
uniform vec4 faixa = vec4(0.0);      // faixa diagonal: cor + largura (cm); 0 = sem
uniform float sleeve = 19.0;         // comprimento da manga (cm)
uniform float brilho = 0.0;
uniform vec4 listras = vec4(0.0);    // listras horizontais: cor + altura de cada faixa (cm); 0 = sem          // o vermelho da estampa acende (conjunto Ceifador)

// membros que empurram o pano para fora (scripts/pano.gd põe a cada quadro; espaço do modelo, cm): cilindro de a até b
// (pontas retas; a.w negativo: meia esfera em a; a = b: esfera) com raio de |a.w| até b.w. Cada vértice traz a distância dele até cada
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

void fragment() {
	float side = clamp(sd * 1.4 - 0.2, 0.0, 1.0);
	float k = knit(rp, side);
	vec3 base = cor * (0.78 + 0.45 * k);
	if (listras.a > 0.0) {
		float lf = smoothstep(0.46, 0.54, abs(fract(rp.z / (listras.a * 2.0)) - 0.5) * 2.0);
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
	float dhem = rp.z - 88.0;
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
	float stitch = (1.0 - smoothstep(0.08, 0.16, abs(edge - 2.35))) + (1.0 - smoothstep(0.06, 0.13, abs(edge - 2.75))) * (1.0 - rib);
	stitch *= step(0.5, fract((rp.x + rp.y + rp.z) * 1.6));
	float ribs = rib * (0.5 + 0.5 * sin((rp.x * 1.0 + rp.y * 0.6) * 9.0));
	base *= 1.0 + 0.35 * ribs - 0.25 * band * (1.0 - rib) + 0.9 * stitch;
	// tinta de silk segue a trama do tecido
	pa *= smoothstep(0.05, 0.35, k + 0.25);
	vec3 col = mix(base, pc * (0.86 + 0.16 * k), pa);
	if (!FRONT_FACING) {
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
	NORMAL = normalize(abs(det) * NORMAL - grad * 1.6);
	ALBEDO = col;
	EMISSION = brilho * pa * max(pc.r - pc.g * 1.5, 0.0) * vec3(1.0, 0.08, 0.04);
	ROUGHNESS = mix(0.93, 0.62, pa);
	SPECULAR = mix(0.25, 0.4, pa);
	// brilho de algodão na borda (luz rasante)
	RIM = 0.35 * (1.0 - pa);
	RIM_TINT = 0.7;
}
