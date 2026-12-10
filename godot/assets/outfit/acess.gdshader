// Acessórios do rosto (óculos e máscaras: tools/make_acessorios.py + tools/build_acessorios.gd): as peças opacas.
// Cor lisa ou estampa que repete a cada tex_cm cm (UV2 = posição na peça em cm/10), trama de malha, barra na beira de
// baixo da bandana (UV.y = distância até a beira em cm/10) e cor que acende (armação neon). Um shader só para todas
// as peças (o celular compila uma vez); as leituras de textura ficam fora de "if" (o mipmap sai das derivadas)
shader_type spatial;
render_mode cull_disabled;

uniform vec3 cor = vec3(0.1);           // cores lineares (scripts/outfit.gd converte do catálogo)
uniform float rug = 0.6;
uniform float metal = 0.0;
uniform float spec = 0.5;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float tex_cm = 0.0;          // tamanho da estampa (cm); 0 = cor lisa
uniform sampler2D malha : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float malha_cm = 0.0;        // trama do pano (cm); 0 = sem
uniform vec4 borda = vec4(0.0);      // barra na beira de baixo: cor + largura (cm); 0 = sem
uniform vec4 borda_pt = vec4(0.0);   // pontinhos no meio da barra: cor + distância entre eles (cm); 0 = sem
uniform float brilho = 0.0;          // a cor acende (neon)
uniform float pano = 0.0;            // 1 = tecido (brilho de algodão na borda, aspereza da trama)

void fragment() {
	// lado de dentro do pano (visto por baixo da máscara): a normal vira para quem olha
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec2 p = UV2 * 10.0;                                  // cm na peça
	vec3 est = texture(tex, p / max(tex_cm, 0.01)).rgb;
	float tr = texture(malha, p / max(malha_cm, 0.01)).r;
	vec3 c = cor * mix(vec3(1.0), est, step(0.001, tex_cm));
	// barra da bandana: faixa de cor na beira de baixo e uma fila de pontinhos no meio dela
	float b = UV.y * 10.0;
	float px = max(fwidth(b), 1e-3);
	float fx = 1.0 - smoothstep(borda.a - px, borda.a + px, b);
	c = mix(c, borda.rgb, fx * step(0.001, borda.a));
	vec2 q = vec2((fract(p.x / max(borda_pt.a, 0.01)) - 0.5) * borda_pt.a, b - borda.a * 0.5);
	float dot_r = borda.a * 0.22;
	float pt = 1.0 - smoothstep(dot_r - px, dot_r + px, length(q));
	c = mix(c, borda_pt.rgb, pt * fx * step(0.001, borda_pt.a));
	// trama: o fio claro e o vão escuro; de longe vira a média (a textura tem mipmap)
	float k = mix(1.0, 0.78 + 0.44 * tr, step(0.001, malha_cm));
	ALBEDO = c * k;
	ROUGHNESS = clamp(rug + (1.0 - k) * 0.3 * pano, 0.0, 1.0);
	METALLIC = metal;
	SPECULAR = spec;
	EMISSION = cor * brilho;
	RIM = 0.3 * pano;
	RIM_TINT = 0.7;
}
