shader_type canvas_item;
render_mode unshaded;
// Quadro da arma com a luneta montada (gun.gd, scope_vp), desenhado no HUD por cima do mundo desfocado e por baixo do
// retículo: na lente abre um furo redondo (ali aparece o mundo aproximado da câmera do jogo), com a borda suave.
uniform vec2 tam = vec2(1280.0, 720.0);     // tamanho da tela (px)
uniform vec2 centro = vec2(640.0, 360.0);   // centro da lente (px)
uniform float r_lente = 200.0;              // raio da lente (px)
uniform float forca = 1.0;                  // 0..1 enquanto a luneta sobe

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float d = length(UV * tam - centro);
	COLOR = vec4(c.rgb, c.a * forca * smoothstep(r_lente - 1.0, r_lente + 1.0, d));
}
