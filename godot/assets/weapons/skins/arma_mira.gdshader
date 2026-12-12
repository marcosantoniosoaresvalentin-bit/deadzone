// Mira especial das lendárias de pintura (lote 3, etapa 4; scripts/gun_skin.gd "mira": "lend"): holografia na linha de
// mira, em cima da massa, quando mira sem luneta. tex (dados, tools/make_armas_lendarias.py): R = parte parada, G = parte
// que gira, B = parte que pulsa, cada uma com a sua cor (c1, c2, c3).
// giro = voltas por segundo da parte que gira (negativo = ao contrário); pulso = batidas por segundo; onda = a parte que
// pulsa cresce e some como uma onda (1) ou só respira (0); arco = arco-íris na parte que gira; sombra = borda escura em
// volta dos traços (a mira aparece até em fundo claro e em arma branca).
shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D tex : filter_linear_mipmap;
uniform vec3 c1 = vec3(1.0);
uniform vec3 c2 = vec3(1.0);
uniform vec3 c3 = vec3(1.0);
uniform float giro = 0.1;
uniform float pulso = 1.0;
uniform float onda = 0.0;
uniform float arco = 0.0;
uniform float alpha = 1.0;
uniform float sombra = 1.0;

void fragment() {
	vec2 d = UV - 0.5;
	float a = TIME * giro * 6.2832;
	float ca = cos(a);
	float sa = sin(a);
	vec2 dr = vec2(d.x * ca - d.y * sa, d.x * sa + d.y * ca);
	float ph = fract(TIME * pulso);
	float sc = mix(1.0, mix(0.7, 1.2, ph), onda);
	// as leituras antes de qualquer ramo (derivadas certas)
	vec2 u1 = dr + 0.5;
	vec2 u2 = d / sc + 0.5;
	float f = texture(tex, UV).r;
	float g = texture(tex, u1).g;
	float h = texture(tex, u2).b;
	float hb = mix(0.6 + 0.4 * sin(TIME * pulso * 6.2832), (1.0 - ph) * 1.4, onda);
	// borda: a mesma mira borrada (mipmap), um pouco mais larga que os traços
	float s = textureLod(tex, UV, 2.5).r + textureLod(tex, u1, 2.5).g + textureLod(tex, u2, 2.5).b * min(hb, 1.0);
	vec3 cg = c2;
	if (arco > 0.0) {
		float an = atan(d.y, d.x) / 6.2832;
		cg = mix(c2, (0.5 + 0.5 * cos(6.2832 * (an + TIME * 0.25 + vec3(0.0, 0.33, 0.67)))) * 1.1, arco);
	}
	vec3 col = (c1 * f + cg * g + c3 * h * hb) * 1.25;
	float m = max(max(col.r, col.g), col.b);
	float al = clamp(m, 0.0, 1.0);
	// traço com a cor cheia (o miolo clareia quando passa de 1) por cima da borda escura
	vec3 lc = mix(col / max(m, 0.001), vec3(1.0), clamp((m - 1.0) * 0.5, 0.0, 0.6));
	float hal = clamp(s * 2.5, 0.0, 1.0) * 0.55 * sombra;
	float at = al + hal * (1.0 - al);
	ALBEDO = lc * al / max(at, 0.001);
	ALPHA = clamp(at * alpha, 0.0, 1.0);
}
