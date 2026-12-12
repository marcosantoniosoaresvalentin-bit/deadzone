// Partículas das lendárias de pintura (lote 3, etapa 4; scripts/gun_skin.gd _aura_build monta a malha): cada uma é um
// quadrado preso num ponto da superfície da arma (os quatro cantos no mesmo ponto; o shader abre virado para a câmera).
//  COLOR.r = fase; COLOR.g = sorteio (desenho e cor); COLOR.b = sorteio do jeito de andar; NORMAL = para fora da arma;
//  UV2.x = tamanho (m), UV2.y = velocidade (vezes a do material)
// modo: 0 = sobe e some, 1 = cai, 2 = gira em volta do ponto, 3 = cintila parada, 4 = faísca (pisca e pula),
//       5 = anel que cresce e some
// tex: 4 x 4 desenhos (tons no R, tools/make_armas_lendarias.py); spr = os dois desenhos desta skin (cada partícula
// sorteia um). Mirando, ficam menores e mais fracas (fx_aim: tam e forca).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords, fog_disabled;

uniform sampler2D tex : filter_linear_mipmap;
uniform vec3 c1 = vec3(1.0);
uniform vec3 c2 = vec3(1.0);
uniform vec2 spr = vec2(0.0);
uniform float modo = 0.0;
uniform float vel = 1.0;
uniform float dist = 0.05;
uniform float tam = 1.0;
uniform float forca = 1.0;
uniform float arco = 0.0;

varying vec2 q;
varying float vida;
varying float sorte;
varying float cel;
varying float perto;

void vertex() {
	float esc = length(MODEL_MATRIX[0].xyz);
	vec3 ancora = VERTEX;
	vec3 nrm = normalize(NORMAL);
	float fase = COLOR.r;
	sorte = COLOR.g;
	float jeito = COLOR.b;
	vec3 up = vec3(0.0, 1.0, 0.0);
	vida = fract(TIME * vel * UV2.y + fase);
	float s = UV2.x * tam;
	vec3 off = nrm * 0.008;
	if (modo < 0.5) {
		off += up * dist * vida + nrm * dist * 0.25 * sqrt(vida)
			+ vec3(sin(TIME * 1.7 + fase * 20.0), 0.0, cos(TIME * 1.3 + fase * 17.0)) * 0.005;
		s *= 0.4 + 0.6 * sin(vida * 3.14159);
	} else if (modo < 1.5) {
		off += nrm * dist * 0.35 * vida - up * dist * vida * vida;
		s *= 1.0 - vida * 0.4;
	} else if (modo < 2.5) {
		float a = (TIME * vel * UV2.y * 0.5 + fase) * 6.2832 * (jeito > 0.5 ? 1.0 : -1.0);
		vec3 t1 = normalize(cross(nrm, vec3(0.31, 0.83, 0.47)));
		vec3 t2 = cross(nrm, t1);
		off += nrm * dist * 0.3 + (t1 * cos(a) + t2 * sin(a)) * dist * (0.6 + 0.4 * jeito);
		s *= 0.5 + 0.5 * sin(vida * 3.14159);
	} else if (modo < 3.5) {
		off += nrm * dist * (0.15 + 0.2 * jeito);
		float k = sin(vida * 3.14159);
		s *= k * k;
	} else if (modo < 4.5) {
		float salto = floor(TIME * vel * UV2.y * 3.0 + fase * 7.0);
		vec3 rd = fract(vec3(sin(salto * 12.9898 + fase * 78.233), sin(salto * 39.346 + fase * 11.135), sin(salto * 73.156 + fase * 52.235)) * 43758.5453) - 0.5;
		off += nrm * dist * 0.3 + rd * dist;
		vida = fract(TIME * vel * UV2.y * 3.0 + fase * 7.0);
		s *= step(0.55, fract(sin(salto * 4.13 + fase * 9.7) * 917.3)) * (1.0 - vida);
	} else {
		off += nrm * 0.004;
		s *= mix(0.25, 1.8, vida);
	}
	float ang = fase * 6.2832 + TIME * (jeito - 0.5) * 1.6;
	vec3 rx = INV_VIEW_MATRIX[0].xyz;
	vec3 ry = INV_VIEW_MATRIX[1].xyz;
	vec3 ux = rx * cos(ang) + ry * sin(ang);
	vec3 uy = ry * cos(ang) - rx * sin(ang);
	VERTEX = ancora + off * esc + (ux * (UV.x - 0.5) + uy * (UV.y - 0.5)) * s * esc;
	// colada no olho (mirando, a parte de trás da arma) ela ficaria enorme na tela: some antes
	perto = smoothstep(0.14, 0.32, length(ancora + off * esc - INV_VIEW_MATRIX[3].xyz) / max(esc, 0.0001));
	q = UV;
	cel = sorte < 0.5 ? spr.x : spr.y;
}

void fragment() {
	vec2 c = vec2(mod(floor(cel + 0.5), 4.0), floor((cel + 0.5) / 4.0));
	float f = texture(tex, (c + q) * 0.25).r;
	float fade = smoothstep(0.0, 0.12, vida) * (1.0 - smoothstep(0.65, 1.0, vida));
	vec3 col = mix(c1, c2, step(0.5, fract(sorte * 7.31)));
	if (arco > 0.0) {
		col = mix(col, 0.5 + 0.5 * cos(6.2832 * (sorte * 3.0 + TIME * 0.3 + vec3(0.0, 0.33, 0.67))), arco);
	}
	ALBEDO = col * f * 1.4;
	ALPHA = clamp(fade * forca * perto, 0.0, 1.0);
}
