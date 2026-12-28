// EFEITOS DE LUZ DOS BAÚS DO DZ ROYALE (dzr_bau.gd): luz somada com alfa pré-multiplicado (alfa 0 = soma pura, o
// fundo transparente do palco continua transparente e a luz clareia a interface; cor 0 com alfa = sombra).
//  - modo 0 feixe: coluna de luz (cilindro aberto) mais forte embaixo e no meio, com riscos subindo.
//  - modo 1 holograma: cone de projeção (cilindro aberto mais largo em cima) com linhas de varredura e bordas acesas.
//  - modo 2 chão: sombra de contato redonda + anel de luz no chão (quadrado deitado, UV de 0 a 1).
//  - modo 3 faísca: partícula (CPUParticles3D) virada para a câmera, a cor e o alfa vêm da partícula.
// y0/y1: altura (no espaço do objeto) do começo e do fim do feixe/cone.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform int modo = 0;
uniform vec3 cor : source_color = vec3(0.76, 0.17, 1.0);
uniform float forca = 1.0;
uniform float y0 = 0.0;
uniform float y1 = 1.0;
uniform float sombra = 0.55;                   // modo 2: quanto escurece no meio
uniform float r_sombra = 0.42;                 // modo 2: raio da sombra (UV, 0.5 = borda do quadrado)
uniform float r_anel = 0.43;                   // modo 2: raio do anel de luz
uniform float anel = 0.0;                      // modo 2: brilho do anel

varying vec3 op;

void vertex() {
	op = VERTEX;
	if (modo == 3) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec3 c = vec3(0.0);
	float a = 0.0;
	if (modo == 0) {
		float k = clamp((op.y - y0) / (y1 - y0), 0.0, 1.0);
		float fr = abs(dot(normalize(NORMAL), normalize(VIEW)));
		float ang = atan(op.x, op.z);
		float riscos = 0.0;
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float r = 0.5 + 0.5 * sin(ang * (5.0 + fi * 4.0) + hash11(fi + 1.0) * 30.0);
			riscos += pow(r, 6.0) * (0.5 + 0.5 * sin(k * (9.0 + fi * 5.0) - TIME * (2.4 + fi * 0.9) + fi * 2.0));
		}
		float corpo = pow(fr, 1.6) * (0.68 + 0.32 * riscos);
		float sobe = (1.0 - k) * (1.0 - k) * smoothstep(0.0, 0.06, k);
		c = cor * corpo * sobe * forca;
	} else if (modo == 1) {
		float k = clamp((op.y - y0) / (y1 - y0), 0.0, 1.0);
		float fr = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
		float varre = 0.8 + 0.2 * sin(op.y * 300.0 - TIME * 5.0);
		float onda = exp(-pow(fract(k - TIME * 0.45) - 0.5, 2.0) / 0.003);
		float borda = smoothstep(0.72, 0.9, k) * (1.0 - smoothstep(0.9, 1.0, k)) * 0.16;
		float corpo = (0.07 + 0.5 * pow(fr, 2.5)) * varre + onda * 0.22 + borda;
		corpo *= smoothstep(0.0, 0.12, k) * (1.0 - 0.85 * smoothstep(0.84, 1.0, k)) * (0.93 + 0.07 * sin(TIME * 37.0));
		c = cor * corpo * forca;
	} else if (modo == 2) {
		vec2 p = UV - 0.5;
		float r = length(p);
		float s = 1.0 - smoothstep(0.0, r_sombra, r);
		a = sombra * s * s * (3.0 - 2.0 * s);
		float an = exp(-pow((r - r_anel) / 0.008, 2.0)) + 0.22 * exp(-pow((r - r_anel) / 0.03, 2.0));
		float corre = 0.7 + 0.3 * sin(atan(p.x, p.y) * 3.0 - TIME * 1.8);
		c = cor * an * anel * corre * forca;
	} else {
		float r = length(UV - 0.5) * 2.0;
		float d = max(1.0 - r, 0.0);
		c = cor * COLOR.rgb * (d * d * 1.4 + pow(d, 8.0) * 2.0) * COLOR.a * forca;
	}
	ALBEDO = c;
	ALPHA = a;
}
