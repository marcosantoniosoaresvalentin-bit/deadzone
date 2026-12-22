// Faíscas das asas: estrelinhas de luz que acendem, sobem flutuando devagar como pó de fada e somem em volta das penas,
// sempre viradas para a câmera (o quadradinho é aberto aqui). UV = canto (-1..1), COLOR.r = fase, COLOR.g = tamanho.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 cor : source_color = vec3(1.0, 0.92, 0.78);
uniform float tam = 0.0055;      // meia-largura máxima (m)
uniform float ritmo = 0.5;       // acendidas por segundo
uniform float sobe = 0.005;      // quanto a faísca sobe enquanto vive (m)
uniform float frente = 0.003;    // quanto a estrela vem para a frente da peça (m)

varying vec2 q;
varying float k;

void vertex() {
	vec3 cen = VERTEX - vec3(UV, 0.0) * 0.001;
	float fase = COLOR.r;
	float n = floor(TIME * ritmo + fase);
	float vida = fract(TIME * ritmo + fase);
	float acende = step(0.3, fract(sin(n * 12.9898 + fase * 78.233) * 43758.5453));
	k = sin(vida * 3.14159);
	k = k * k * acende;
	vec3 rx = normalize((vec4(1.0, 0.0, 0.0, 0.0) * MODELVIEW_MATRIX).xyz);
	vec3 ry = normalize((vec4(0.0, 1.0, 0.0, 0.0) * MODELVIEW_MATRIX).xyz);
	vec3 rz = normalize((vec4(0.0, 0.0, 1.0, 0.0) * MODELVIEW_MATRIX).xyz);
	float a = fase * 6.2832 + vida * 1.2;
	vec3 ux = rx * cos(a) + ry * sin(a);
	vec3 uy = ry * cos(a) - rx * sin(a);
	cen.y += sobe * vida;
	VERTEX = cen + rz * frente + (ux * UV.x + uy * UV.y) * tam * COLOR.g * (0.3 + 0.7 * k);
	NORMAL = rz;
	q = UV;
}

void fragment() {
	float r = length(q);
	float fim = max(0.0, 1.0 - r);
	float h = exp(-q.y * q.y / 0.004) * (1.0 - abs(q.x));
	float v = exp(-q.x * q.x / 0.004) * (1.0 - abs(q.y));
	vec2 d = vec2(q.x + q.y, q.x - q.y) * 0.7071;
	float diag = (exp(-d.y * d.y / 0.003) + exp(-d.x * d.x / 0.003)) * max(0.0, 1.0 - r * 2.2);
	float miolo = exp(-r * r * 30.0);
	float i = (miolo * 1.3 + (h + v) * fim + diag * 0.45) * k;
	ALBEDO = cor * i * 2.0;
	ALPHA = clamp(i, 0.0, 1.0);
}
