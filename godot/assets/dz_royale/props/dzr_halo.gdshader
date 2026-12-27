// HALO DOS BAÚS DO DZ ROYALE (dzr_bau.gd): o "brilho de câmera" das luzes fortes (a boca do baú aberta, o núcleo de
// energia, o prêmio chegando). Um quadrado virado para a câmera, desenhado por cima de tudo (sem teste de
// profundidade, como o brilho de uma lente), com luz somada (alfa 0): degradê redondo com miolo e uma estrela fina
// de raios.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform vec3 cor : source_color = vec3(0.76, 0.17, 1.0);
uniform float forca = 1.0;
uniform float raios = 0.35;                    // a estrela de raios finos (0 = sem)
uniform float giro = 0.15;                     // a estrela gira devagar

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float d = max(1.0 - r, 0.0);
	float g = d * d * 0.55 + pow(d, 6.0) * 0.9;
	float ang = atan(p.y, p.x) + TIME * giro;
	float st = pow(abs(cos(ang * 2.0)), 40.0) * pow(d, 2.5) + pow(abs(cos(ang * 2.0 + 0.785)), 60.0) * pow(d, 3.5) * 0.5;
	ALBEDO = cor * (g + st * raios) * forca;
	ALPHA = 0.0;
}
