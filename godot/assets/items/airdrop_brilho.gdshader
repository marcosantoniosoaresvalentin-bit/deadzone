// CLARÃO DA LUZ DA CAIXA DO AIRDROP (scripts/airdrop_caixa.gd): um quadrado sempre de frente para a câmera, somando
// luz (sem escurecer nada), que acende junto com a lente (mesmo relógio). De longe ele cresce um pouco para a piscada
// ainda aparecer no meio do mapa.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 cor : source_color = vec3(1.0, 0.42, 0.12);
uniform float ritmo = 1.1;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float d = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	VERTEX *= clamp(d / 45.0, 1.0, 5.0);
}

void fragment() {
	float t = fract(TIME * ritmo);
	float flash = smoothstep(0.0, 0.035, t) * (1.0 - smoothstep(0.14, 0.32, t));
	vec2 c = UV * 2.0 - 1.0;
	float r2 = dot(c, c);
	float g = exp(-r2 * 7.0) + 0.35 * exp(-abs(c.y) * 26.0) * max(0.0, 1.0 - abs(c.x));
	ALBEDO = cor * g * flash * 1.5;
}
