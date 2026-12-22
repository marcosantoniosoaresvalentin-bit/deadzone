// Asas de penas brancas com borda de ouro: haste e barbas desenhadas em cada pena, um brilho perolado nas bordas, uma
// onda de luz suave que corre da raiz até a ponta das penas (uma pena depois da outra) e as duas asas batendo devagar
// (giro de cada asa na raiz). UV2.x: 1 = asa esquerda, 2 = asa direita, 3 = ouro parado (moldura, alça).
// COLOR (dados, não é cor): r = ao longo da pena (0 raiz, 1 ponta), g = de lado (0.5 = haste, 1 = sem haste),
// b = 1 na borda de ouro, a = fase da pena.
shader_type spatial;
render_mode cull_back;

uniform vec3 raiz = vec3(0.0045, -0.0135, -0.0020);   // pivô da asa direita (a esquerda é o espelho)
uniform float bate = 0.2;                              // quanto as pontas vão para trás (rad)
uniform float ritmo = 2.0;
uniform vec3 ouro : source_color = vec3(1.0, 0.76, 0.33);

mat3 rot_y(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
}

mat3 rot_z(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0));
}

void vertex() {
	if (UV2.x > 0.5 && UV2.x < 2.5) {
		float lado = UV2.x < 1.5 ? -1.0 : 1.0;
		vec3 piv = vec3(raiz.x * lado, raiz.y, raiz.z);
		float t = TIME * ritmo;
		float a = (0.5 + 0.5 * sin(t)) * bate * lado;
		float b = sin(t + 0.7) * 0.06 * lado;
		mat3 R = rot_z(b) * rot_y(a);
		VERTEX = R * (VERTEX - piv) + piv;
		NORMAL = R * NORMAL;
	}
}

vec3 estudio(vec3 N, vec3 V, vec3 base) {
	vec3 R = reflect(-V, N);
	float ceu = smoothstep(-0.1, 0.7, R.y);
	float horiz = exp(-pow((R.y + 0.12) / 0.12, 2.0));
	vec3 c = base * (0.3 + 1.25 * ceu) * (1.0 - 0.65 * horiz);
	float spot = pow(max(dot(R, normalize(vec3(-0.5, 0.55, 0.65))), 0.0), 18.0);
	return c + vec3(1.0, 0.92, 0.75) * spot * 1.3;
}

void fragment() {
	float along = COLOR.r;
	float across = COLOR.g * 2.0 - 1.0;
	float fase = COLOR.a;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = pow(1.0 - ndv, 3.0);
	float w = fract(TIME * 0.32 + fase * 0.6) * 1.9 - 0.45;
	float onda = exp(-pow((along - w) / 0.14, 2.0));
	if (UV2.x > 2.5 || COLOR.b > 0.5) {
		float anda = UV2.x > 2.5 ? 0.0 : 1.0;
		ALBEDO = ouro;
		METALLIC = 1.0;
		ROUGHNESS = 0.24;
		SPECULAR = 0.6;
		EMISSION = estudio(NORMAL, VIEW, ouro) * 0.55 + ouro * onda * 0.9 * anda;
	} else {
		float haste = (1.0 - smoothstep(0.035, 0.08, abs(across))) * step(along, 0.96) * step(COLOR.g, 0.98);
		float barba = 0.5 + 0.5 * cos((along * 24.0 - abs(across) * 6.0) * 6.2832);
		vec3 branco = mix(vec3(0.95, 0.9, 0.82), vec3(0.98, 0.98, 1.0), smoothstep(0.0, 0.6, along));
		branco *= 0.94 + 0.06 * fract(fase * 7.13);
		vec3 c = branco * (0.94 + 0.06 * barba) * (0.9 + 0.1 * (1.0 - abs(across)));
		c = mix(c, ouro, haste * 0.75);
		vec3 iris = 0.5 + 0.5 * cos(6.2832 * (fr * 1.3 + along * 0.5 + vec3(0.0, 0.33, 0.67)));
		ALBEDO = c;
		ROUGHNESS = 0.4;
		SPECULAR = 0.45;
		EMISSION = c * 0.1 + iris * fr * 0.3 + vec3(1.0, 0.96, 0.88) * onda * 0.5 + ouro * haste * 0.2;
	}
}
