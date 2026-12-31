shader_type canvas_item;
render_mode unshaded;
// Quadro da arma com a luneta montada (gun.gd, scope_vp), desenhado no HUD por cima do mundo desfocado e por baixo do
// retículo: na lente abre um furo redondo (ali aparece o mundo aproximado da câmera do jogo), com a borda suave; na
// luneta tática o furo tem o formato da janela dela.
uniform vec2 tam = vec2(1280.0, 720.0);     // tamanho da tela (px)
uniform vec2 centro = vec2(640.0, 360.0);   // centro da lente (px)
uniform float r_lente = 200.0;              // raio da lente (px)
uniform float forca = 1.0;                  // 0..1 enquanto a luneta sobe
uniform float forma = 0.0;                  // 0 = lente redonda; 1 = janela de retângulo chanfrado (tática)
uniform vec2 meia = vec2(300.0, 210.0);     // janela: meia largura e meia altura (px)
uniform vec2 chanfro = vec2(90.0, 45.0);    // janela: chanfro dos cantos de cima e de baixo (px)
uniform float canto = 14.0;                 // janela: raio das quinas (px)

// janela de retângulo chanfrado (forma = 1, a luneta tática): distância em px até a borda (negativa dentro). meia =
// meias medidas, chanfro = cantos de cima (x) e de baixo (y; na tela o y cresce para baixo), canto = raio das quinas;
// a mesma forma do modelo 3D (tools/build_lunetas.gd, _tv_poly)
float janela(vec2 p) {
	float ch = (p.y < 0.0 ? chanfro.x : chanfro.y) - 0.5858 * canto;
	vec2 q = abs(p);
	vec2 b = meia - vec2(canto);
	vec2 d = q - b;
	float caixa = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
	float cham = (q.x + q.y - (b.x + b.y - ch)) * 0.70710678;
	return max(caixa, cham) - canto;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (forma > 0.5) {
		// o quadro entra 1,5 px na janela: na borda (nos chanfros) não sobra o fio claro de 1 px do mundo
		COLOR = vec4(c.rgb, c.a * forca * smoothstep(-2.5, -0.5, janela(UV * tam - centro)));
	} else {
		float d = length(UV * tam - centro);
		COLOR = vec4(c.rgb, c.a * forca * smoothstep(r_lente - 1.0, r_lente + 1.0, d));
	}
}
