shader_type canvas_item;
render_mode unshaded;
// Volta da luneta no gráfico Baixo (hud_combat.gd): igual à volta normal (luneta_volta.gdshader), mas sem copiar a
// tela, que no celular fraco custa caro (cópia da tela inteira com desfoque a cada quadro). Fora da ocular o mundo
// continua aparecendo, só escurece (um pouco mais que na normal, já que não desfoca); dentro da lente a sombra na borda.
uniform vec2 tam = vec2(1280.0, 720.0);     // tamanho da tela (px)
uniform vec2 centro = vec2(640.0, 360.0);   // centro da lente (px)
uniform float r_lente = 300.0;              // raio da lente (px)
uniform float r_ocular = 420.0;             // raio de fora da ocular (px)
uniform float forca = 1.0;                  // 0..1 enquanto a luneta sobe
uniform float sombra = 0.16;                // largura da sombra na borda da lente (fração do raio)

void fragment() {
	vec2 px = UV * tam;
	float d = length(px - centro);
	if (d < r_lente) {
		float b = smoothstep(r_lente * (1.0 - sombra), r_lente, d);
		COLOR = vec4(0.0, 0.0, 0.0, b * b * 0.92 * forca);
	} else {
		float fora = smoothstep(r_ocular * 0.965, r_ocular * 1.04, d);
		float esc = mix(0.3, 0.62, smoothstep(r_ocular, r_ocular + tam.y * 0.85, d));
		COLOR = vec4(0.0, 0.0, 0.0, esc * fora * forca);
	}
}
