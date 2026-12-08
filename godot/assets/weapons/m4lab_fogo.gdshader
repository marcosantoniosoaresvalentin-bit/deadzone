// Chamas da M4 LABAREDA (scripts/gun_skin.gd monta a malha): cada chama é um quadrado preso num ponto da arma.
// O shader vira o quadrado para a câmera (de pé: o fogo sobe para cima do mundo, não da arma), desenha a língua de
// fogo tremendo com o ruído da textura e faz as brasas subirem e sumirem. Tudo somado à cena (sem sombra).
//  COLOR.r = fase (cada chama tremendo diferente); COLOR.g = tipo (0 chama, 0,5 chama do braseiro, 1 brasa);
//  COLOR.b = quanto a brasa sobe; UV2 = largura e altura (m).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords, fog_disabled;

uniform sampler2D tex_t : filter_linear, repeat_enable;
uniform float forca = 1.0;       // brilho geral (0 = apagado)
uniform float altura = 1.0;      // tamanho das chamas (mirando: menores)
uniform float brasa = 1.0;       // chamas do braseiro da mira (0 = arma sem o braseiro, com luneta)

varying vec2 q;
varying float vida;
varying float tipo;
varying float fase;

void vertex() {
	vec3 ancora = VERTEX;
	fase = COLOR.r;
	tipo = COLOR.g;
	float esc = length(MODEL_MATRIX[0].xyz);
	vec3 cima = vec3(0.0, 1.0, 0.0);
	if (tipo > 0.75) {
		vida = fract(TIME * (0.42 + fase * 0.35) + fase * 7.13);
		ancora += (cima * COLOR.b * 0.14 * vida + vec3(sin(TIME * 1.3 + fase * 20.0), 0.0, cos(TIME * 1.1 + fase * 13.0)) * 0.012 * vida) * esc;
		VERTEX = ancora + (INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) + INV_VIEW_MATRIX[1].xyz * (UV.y - 0.5)) * UV2.x * esc * altura;
	} else {
		vida = 0.0;
		vec3 vd = CAMERA_POSITION_WORLD - ancora;
		vec3 lado = cross(cima, vd);
		lado = length(lado) > 0.0001 ? normalize(lado) : INV_VIEW_MATRIX[0].xyz;
		float h = UV2.y * altura * (tipo > 0.25 ? brasa : 1.0) * (0.85 + 0.2 * sin(TIME * 8.0 + fase * 40.0) * sin(TIME * 3.3 + fase * 11.0));
		VERTEX = ancora + (lado * (UV.x - 0.5) * UV2.x * (tipo > 0.25 ? brasa : 1.0) + cima * (UV.y - 0.1) * h) * esc;
	}
	q = UV;
}

void fragment() {
	if (tipo > 0.75) {
		float d = length(q - 0.5) * 2.0;
		float a = 1.0 - smoothstep(0.1, 1.0, d);
		float some = smoothstep(0.0, 0.12, vida) * (1.0 - smoothstep(0.55, 1.0, vida));
		ALBEDO = mix(vec3(1.0, 0.32, 0.04), vec3(1.0, 0.85, 0.45), a * a) * 1.8;
		ALPHA = clamp(a * some * forca, 0.0, 1.0);
	} else {
		// fogo: intensidade = calor que cai com a altura e para os lados + turbulência subindo (as pontas soltam)
		float t = TIME * (1.0 + fase * 0.5) + fase * 10.0;
		float n1 = texture(tex_t, vec2(q.x * 0.8 + fase * 3.7, q.y * 0.6 - t * 0.45)).a;
		float n2 = texture(tex_t, vec2(q.x * 1.9 + fase * 1.3, q.y * 1.4 - t * 0.95)).a;
		float tb = n1 * 0.65 + n2 * 0.35;
		float y = q.y;
		float xs = (q.x - 0.5) + (tb - 0.5) * 0.5 * y;
		float ex = abs(xs) * 2.0;
		float I = (1.0 - y) * 1.15 - ex * ex * 0.95 + (tb - 0.5) * 1.1 * (0.25 + y);
		I *= smoothstep(-0.02, 0.12, y);
		float corpo = smoothstep(0.04, 0.3, I);
		vec3 c = mix(vec3(0.85, 0.1, 0.02), vec3(1.0, 0.45, 0.05), smoothstep(0.2, 0.5, I));
		c = mix(c, vec3(1.0, 0.85, 0.45), smoothstep(0.6, 0.95, I));
		ALBEDO = c * 1.3;
		ALPHA = clamp(corpo * forca, 0.0, 1.0);
	}
}
