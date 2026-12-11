// Prédios do mapa com os materiais juntos numa malha só (tools/predios_leves.gd): uma chamada de desenho por pedaço
// em vez de uma por material. As texturas (todas pequenas) estão numa Texture2DArray e cada vértice diz:
//   COLOR   = cor do material x cor do vértice, guardada em sRGB (8 bits sem perder os tons escuros)
//   UV2     = (camada da textura + degraus x 64, aspereza x 255 + metal x 255 / 256)
//             (não é CUSTOM0: o CUSTOM0 de 8 bits chega errado no modo de compatibilidade)
// "degraus" > 0 = superfície deitada por cima de outra (asfalto, faixas, terra batida): o vértice anda um pouquinho
// na direção da câmera, igual a camada.gdshaderinc (a imagem não muda, só a profundidade). Prédios usam 0.
uniform sampler2DArray tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying float camada;
varying vec2 aspereza_metal;
void vertex() {
	vec3 c = COLOR.rgb;
	COLOR.rgb = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	float cd = floor(UV2.x + 0.5);
	float degraus = floor(cd / 64.0);
	camada = cd - degraus * 64.0;
	float r = floor(UV2.y);
	aspereza_metal = vec2(r / 255.0, (UV2.y - r) * (256.0 / 255.0));
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (degraus > 0.5 && PROJECTION_MATRIX[3][3] < 0.5) {
		float n = abs(PROJECTION_MATRIX[3][2]) / (abs(PROJECTION_MATRIX[2][2]) + 1.0);
		float z = max(-v.z, 0.001);
		float s = degraus * (z / (max(n, 0.001) * 16777216.0) + 0.00001);
		v.xyz *= 1.0 - min(s, 0.02);
	}
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	vec4 t = texture(tex, vec3(UV, camada), -0.5);   // mipmap meio nível mais nítido (de lado fica igual ao de antes)
	ALBEDO = COLOR.rgb * t.rgb;
	ROUGHNESS = aspereza_metal.x;
	METALLIC = aspereza_metal.y;
#ifdef RECORTE
	ALPHA = COLOR.a * t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
#endif
}
