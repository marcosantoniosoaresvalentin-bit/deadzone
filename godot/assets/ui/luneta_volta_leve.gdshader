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
uniform float forma = 0.0;                  // 0 = lente redonda; 1 = janela de retângulo chanfrado (tática)
uniform vec2 meia = vec2(300.0, 210.0);     // janela: meia largura e meia altura (px)
uniform vec2 chanfro = vec2(90.0, 45.0);    // janela: chanfro dos cantos de cima e de baixo (px)
uniform float canto = 14.0;                 // janela: raio das quinas (px)
uniform float borda = 60.0;                 // janela: grossura do aro da ocular (px)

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
	vec2 px = UV * tam;
	if (forma > 0.5) {
		// janela da tática: r_lente = meia altura; a sombra entra pela borda e o aro tem a grossura "borda"
		float e = janela(px - centro);
		if (e < 0.0) {
			float b = smoothstep(-r_lente * sombra, 0.0, e);
			COLOR = vec4(0.0, 0.0, 0.0, b * b * 0.92 * forca);
		} else {
			float fora = smoothstep(borda - r_lente * 0.035, borda + r_lente * 0.04, e);
			float esc = mix(0.3, 0.62, smoothstep(borda, borda + tam.y * 0.85, e));
			COLOR = vec4(0.0, 0.0, 0.0, esc * fora * forca);
		}
	} else {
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
}
