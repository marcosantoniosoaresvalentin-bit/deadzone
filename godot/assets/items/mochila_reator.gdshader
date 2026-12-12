// Skin lendária de mochila "Reator": blindagem de placas hexagonais cor de grafite com a beira chanfrada, um núcleo de
// energia em volta da etiqueta da frente (anéis que giram e pulsam) e ondas de energia turquesa que saem dele e correm
// pelas juntas das placas. Projeção pelas três direções no espaço do modelo; "esc" acompanha o tamanho (cabe igual
// nos 3 níveis: a etiqueta fica sempre no mesmo ponto da estampa). Faíscas soltando da mochila ("fx" em mochila.gd).
shader_type spatial;

uniform sampler2D tecido : source_color, filter_linear_mipmap, repeat_enable;
uniform float esc = 1.0;
uniform vec3 placa = vec3(0.03, 0.034, 0.042);
uniform vec3 energia = vec3(0.08, 0.8, 1.0);
uniform vec2 nucleo = vec2(0.0, 0.111);       // centro do núcleo na frente (m, no tamanho da mochila nível 2)
uniform float hex = 0.03;                     // tamanho das placas (m)

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// placa hexagonal: distância até a junta (m) e o centro da placa (para sortear o tom)
vec3 hexa(vec2 p) {
	p /= hex;
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 c = p - g;
	vec2 ag = abs(g);
	float e = 0.5 - max(dot(ag, normalize(r)), ag.x);
	return vec3(e * hex, c);
}

void fragment() {
	vec3 w = pow(abs(ln), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 q = lp / esc;
	vec3 hx = hexa(q.zy);
	vec3 hy = hexa(q.xz + 0.5);
	vec3 hz = hexa(q.xy);
	float e = hx.x * w.x + hy.x * w.y + hz.x * w.z;
	float id = h21(hx.yz) * w.x + h21(hy.yz) * w.y + h21(hz.yz) * w.z;
	float t = texture(tecido, lp.xy * 16.0).r * w.z + texture(tecido, lp.zy * 16.0).r * w.x + texture(tecido, lp.xz * 16.0).r * w.y;
	// placas: tom sorteado, a beira chanfrada pega luz, a junta funda
	float junta = 1.0 - smoothstep(0.0007, 0.0018, e);
	float chanfro = (1.0 - smoothstep(0.0018, 0.0045, e)) * (1.0 - junta);
	vec3 col = placa * (0.75 + 0.5 * id) * (0.85 + 0.3 * t) + vec3(0.06, 0.07, 0.08) * chanfro;
	col *= 1.0 - 0.7 * junta;
	// ondas saindo do núcleo (distância na mochila, para trás conta menos), pelas juntas
	vec2 dn = q.xy - nucleo;
	float r = length(vec3(dn, (q.z - 0.2) * 0.5));
	float onda = pow(0.5 + 0.5 * cos((r * 9.0 - TIME * 1.1) * 6.2832), 10.0);
	float longe = 1.0 - smoothstep(0.15, 0.42, r);
	vec3 em = energia * junta * (0.12 + 1.9 * onda * (0.35 + 0.65 * longe));
	// núcleo na frente: vidro escuro, anel de fora, anel do meio em segmentos que giram e o brilho da borda
	float frente = w.z * step(0.0, ln.z);
	float rc = length(dn * vec2(1.0, 1.15));
	float ang = atan(dn.y, dn.x);
	float pul = 0.7 + 0.3 * sin(TIME * 3.2);
	float disco = 1.0 - smoothstep(0.068, 0.071, rc);
	float anel = smoothstep(0.06, 0.063, rc) * (1.0 - smoothstep(0.066, 0.069, rc));
	float seg = step(0.42, fract(ang / 6.2832 * 10.0 - TIME * 0.35));
	float anel2 = smoothstep(0.072, 0.075, rc) * (1.0 - smoothstep(0.08, 0.083, rc)) * seg;
	float halo = exp(-(rc - 0.07) * (rc - 0.07) / 0.0004) * 0.5;
	col = mix(col, vec3(0.01, 0.02, 0.03), disco * frente);
	em = mix(em, vec3(0.0), disco * frente);
	em += energia * (anel * 2.4 * pul + anel2 * 1.5 + halo * pul + disco * 0.25 * pul) * frente;
	ALBEDO = col;
	METALLIC = mix(0.55, 0.0, junta);
	ROUGHNESS = mix(0.38, 0.9, junta);
	EMISSION = em;
}
