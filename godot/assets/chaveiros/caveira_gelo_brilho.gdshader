// Brilhos da caveira de gelo: quadradinhos virados para a câmera (abertos aqui). COLOR.b = tipo (0 = estrelinha de
// geada que acende e some, 1 = luz fria que sai dos olhos e pulsa junto com o núcleo), COLOR.r = fase,
// COLOR.g = tamanho relativo, UV = canto (-1..1).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 cor : source_color = vec3(0.85, 0.96, 1.0);
uniform vec3 cor_olho : source_color = vec3(0.35, 0.85, 1.0);
uniform float tam_estrela = 0.0045;
uniform float tam_halo = 0.0042;
uniform float frente = 0.003;    // quanto a luz dos olhos vem para a frente

varying vec2 q;
varying float k;
varying float tipo;

void vertex() {
	vec3 cen = VERTEX - vec3(UV, 0.0) * 0.001;
	float fase = COLOR.r;
	tipo = COLOR.b;
	vec3 rx = normalize((vec4(1.0, 0.0, 0.0, 0.0) * MODELVIEW_MATRIX).xyz);
	vec3 ry = normalize((vec4(0.0, 1.0, 0.0, 0.0) * MODELVIEW_MATRIX).xyz);
	vec3 rz = normalize((vec4(0.0, 0.0, 1.0, 0.0) * MODELVIEW_MATRIX).xyz);
	if (tipo > 0.5) {
		k = 0.65 + 0.35 * sin(TIME * 1.3);
		VERTEX = cen + rz * frente + (rx * UV.x + ry * UV.y) * tam_halo * COLOR.g;
	} else {
		float n = floor(TIME * 0.45 + fase);
		float vida = fract(TIME * 0.45 + fase);
		float acende = step(0.35, fract(sin(n * 12.9898 + fase * 78.233) * 43758.5453));
		k = sin(vida * 3.14159);
		k = k * k * acende;
		float a = fase * 6.2832 + vida * 1.2;
		vec3 ux = rx * cos(a) + ry * sin(a);
		vec3 uy = ry * cos(a) - rx * sin(a);
		VERTEX = cen + rz * 0.003 + (ux * UV.x + uy * UV.y) * tam_estrela * COLOR.g * (0.3 + 0.7 * k);
	}
	NORMAL = rz;
	q = UV;
}

void fragment() {
	float r = length(q);
	float i;
	if (tipo > 0.5) {
		i = (exp(-r * r * 5.0) * 0.45 + exp(-r * r * 40.0) * 0.6) * max(0.0, 1.0 - r) * k;
	} else {
		float fim = max(0.0, 1.0 - r);
		float h = exp(-q.y * q.y / 0.004) * (1.0 - abs(q.x));
		float v = exp(-q.x * q.x / 0.004) * (1.0 - abs(q.y));
		float miolo = exp(-r * r * 30.0);
		i = (miolo * 1.3 + (h + v) * fim) * k;
	}
	ALBEDO = mix(cor, cor_olho, step(0.5, tipo)) * i * 2.2;
	ALPHA = clamp(i * 1.6, 0.0, 1.0);
}
