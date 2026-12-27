// CÉU DO PALCO DO DZ ROYALE (dzr_palco.gd): não aparece (o fundo do palco é transparente); serve só para o reflexo do
// metal (ouro, prata, grafite envernizado). Um estúdio escuro e arroxeado com painéis de luz (softboxes): um largo
// atrás e em cima (o brilho que corre no topo das peças), um baixo na frente (as frentes), duas faixas altas dos lados
// (a esquerda fria, a direita violeta) e um chão quase preto. Sem TIME: a luz refletida é calculada uma vez só.
shader_type sky;

uniform vec3 topo : source_color = vec3(0.025, 0.022, 0.045);
uniform vec3 meio : source_color = vec3(0.065, 0.038, 0.11);
uniform vec3 chao : source_color = vec3(0.012, 0.01, 0.018);
uniform vec3 luz_tras : source_color = vec3(1.0, 0.97, 0.93);
uniform vec3 luz_frente : source_color = vec3(0.86, 0.84, 1.0);
uniform vec3 luz_esq : source_color = vec3(0.72, 0.86, 1.0);
uniform vec3 luz_dir : source_color = vec3(0.86, 0.5, 1.0);

// retângulo suave em (azimute, elevação): centro c, meia-largura m, borda suave s
float painel(vec2 p, vec2 c, vec2 m, float s) {
	vec2 d = abs(p - c) - m;
	return 1.0 - smoothstep(0.0, s, max(d.x, d.y));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float el = asin(clamp(d.y, -1.0, 1.0));
	float az = atan(d.x, d.z);                     // 0 = para +Z (o lado da câmera); +-PI = atrás
	vec3 c = mix(meio, topo, smoothstep(0.1, 1.3, el));
	c = mix(c, chao, smoothstep(0.02, -0.3, el));
	vec2 p = vec2(az, el);
	vec2 pt = vec2(az - sign(az) * 3.14159, el);   // atrás: azimute em volta de 0
	c += luz_tras * 3.2 * painel(pt, vec2(0.0, 0.6), vec2(0.8, 0.2), 0.12);
	c += luz_frente * 1.1 * painel(p, vec2(0.0, -0.1), vec2(0.9, 0.1), 0.14);
	c += luz_esq * 2.4 * painel(p, vec2(-1.5, 0.3), vec2(0.12, 0.45), 0.08);
	c += luz_dir * 2.0 * painel(p, vec2(1.55, 0.25), vec2(0.1, 0.42), 0.08);
	c += vec3(1.0) * 0.35 * painel(p, vec2(0.0, 1.35), vec2(3.2, 0.12), 0.25);  // zênite suave
	COLOR = c;
}
