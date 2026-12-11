// Neve da KAR98 GLACIAL (scripts/gun_skin.gd _neve_build monta a malha): cada floco é um quadrado preso num ponto da
// arma. O shader solta o floco: sai para fora do lado da arma, cai para baixo do mundo balançando e girando, aparece e
// some; a névoa fria (tipo 1) escorre devagar para baixo crescendo. Mirando, tudo fica menor e mais fraco (fx_aim).
//  COLOR.r = fase; COLOR.g = tipo (0, 0,25, 0,5, 0,75 = um dos quatro flocos de kar98gelo_neve.png; 1 = névoa);
//  COLOR.b = quanto sai para fora; COLOR.a = lado da arma (0 esquerda, 0,5 meio, 1 direita);
//  UV2 = tamanho e queda (m); queda negativa = sai da coroa da mira especial (some com luneta: brasa = 0).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords, fog_disabled;

uniform sampler2D tex : filter_linear_mipmap;
uniform sampler2D tex_t : filter_linear, repeat_enable;
uniform float forca = 1.0;      // quanto aparece (mirando: menos)
uniform float tam = 1.0;        // tamanho dos flocos (mirando: menores)
uniform float nevoa = 1.0;      // névoa fria (mirando: quase nada)
uniform float brasa = 1.0;      // a coroa da mira especial está na arma (0 = com luneta)

varying vec2 q;
varying float vida;
varying float tipo;
varying float fase;

void vertex() {
	vec3 ancora = VERTEX;
	fase = COLOR.r;
	tipo = COLOR.g;
	float esc = length(MODEL_MATRIX[0].xyz);
	float coroa = UV2.y < 0.0 ? 1.0 : 0.0;
	float queda = abs(UV2.y);
	float nev = step(0.9, tipo);
	float dur = mix(1.7 + fase * 1.3, 2.6 + fase * 1.2, nev);
	vida = fract(TIME / dur + fase * 7.31);
	vec3 fora = normalize(MODEL_MATRIX[0].xyz) * (COLOR.a * 2.0 - 1.0);
	vec3 balanco = vec3(sin(TIME * 2.1 + fase * 23.0), 0.0, cos(TIME * 1.7 + fase * 17.0));
	vec3 pos = ancora + (fora * COLOR.b * 0.05 * sqrt(vida) - vec3(0.0, queda, 0.0) * vida * (0.55 + 0.45 * vida)
		+ balanco * 0.012 * vida * (1.0 - nev)) * esc;
	float s = UV2.x * esc * mix(tam * (0.75 + 0.25 * sin(vida * 3.14159)), 0.6 + 0.8 * vida, nev);
	s *= mix(1.0, brasa, coroa);
	float gira = fase > 0.5 ? 1.0 : -1.0;
	float ang = fase * 6.2832 + TIME * (0.7 + fase * 1.3) * gira * (1.0 - nev);
	vec3 rx = INV_VIEW_MATRIX[0].xyz;
	vec3 ry = INV_VIEW_MATRIX[1].xyz;
	vec3 ux = rx * cos(ang) + ry * sin(ang);
	vec3 uy = ry * cos(ang) - rx * sin(ang);
	VERTEX = pos + (ux * (UV.x - 0.5) + uy * (UV.y - 0.5)) * s;
	q = UV;
}

void fragment() {
	float some = smoothstep(0.0, 0.14, vida) * (1.0 - smoothstep(0.6, 1.0, vida));
	// as duas leituras antes dos ramos (derivadas certas)
	float i = floor(tipo * 4.0 + 0.5);
	vec2 cel = vec2(mod(i, 2.0), floor(i / 2.0));
	float f = texture(tex, (cel + q) * 0.5).r;
	float n = texture(tex_t, q * 0.7 + vec2(fase * 3.1, TIME * 0.05)).a;
	if (tipo > 0.9) {
		float d = length(q - 0.5) * 2.0;
		float a = (1.0 - smoothstep(0.15, 1.0, d)) * (0.5 + 0.5 * n);
		ALBEDO = vec3(0.8, 0.93, 1.0);
		ALPHA = clamp(a * some * 0.24 * nevoa * forca, 0.0, 1.0);
	} else {
		ALBEDO = mix(vec3(0.62, 0.88, 1.0), vec3(1.0), f) * 1.2;
		ALPHA = clamp(f * 1.25 * some * forca, 0.0, 1.0);
	}
}
