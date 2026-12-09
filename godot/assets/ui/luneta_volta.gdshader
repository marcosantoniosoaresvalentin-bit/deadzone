shader_type canvas_item;
render_mode unshaded;
// Volta da luneta (hud_combat.gd), por cima do 3D e por baixo do HUD. Nada de tela preta: fora da ocular o mundo
// continua aparecendo, desfocado (o olho está focado pela luneta) e escurecendo devagar para os cantos; dentro da
// lente só a sombra na borda, como o fim do campo de visão de uma luneta de verdade. Entre a lente e a borda de fora
// fica a própria ocular em 3D (não mexe).
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;
uniform vec2 tam = vec2(1280.0, 720.0);     // tamanho da tela (px)
uniform vec2 centro = vec2(640.0, 360.0);   // centro da lente (px)
uniform float r_lente = 300.0;              // raio da lente (px)
uniform float r_ocular = 420.0;             // raio de fora da ocular (px)
uniform float forca = 1.0;                  // 0..1 enquanto a luneta sobe
uniform float borrao = 2.6;                 // desfoque fora da ocular (nível da cópia da tela)
uniform float sombra = 0.16;                // largura da sombra na borda da lente (fração do raio)

void fragment() {
	vec2 px = UV * tam;
	float d = length(px - centro);
	if (d < r_lente) {
		float b = smoothstep(r_lente * (1.0 - sombra), r_lente, d);
		COLOR = vec4(0.0, 0.0, 0.0, b * b * 0.92 * forca);
	} else {
		float fora = smoothstep(r_ocular * 0.965, r_ocular * 1.04, d);
		vec3 c = textureLod(tela, SCREEN_UV, borrao).rgb;
		float esc = mix(0.86, 0.5, smoothstep(r_ocular, r_ocular + tam.y * 0.85, d));
		COLOR = vec4(c * esc, fora * forca);
	}
}
