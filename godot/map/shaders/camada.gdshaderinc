// Superfícies deitadas por cima de outras: asfalto e terra batida sobre o terreno, faixas pintadas sobre o asfalto.
// No jogo antigo elas tinham "polygon offset". Aqui o vértice anda um pouquinho na direção da câmera (a imagem não
// muda, só a profundidade): "degraus" = quantos passos do buffer de profundidade (24 bits) ela fica na frente.
// O passo cresce com a distância ao quadrado e diminui com o plano próximo da câmera (mira de ferro usa 2 cm).
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_vcol = false;
uniform float roughness = 1.0;
uniform float degraus = 2.0;
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (PROJECTION_MATRIX[3][3] < 0.5) {      // só na câmera em perspectiva (a sombra do sol é ortográfica)
		// plano próximo tirado da projeção (vale para profundidade normal ou invertida, [-1,1] ou [0,1])
		float n = abs(PROJECTION_MATRIX[3][2]) / (abs(PROJECTION_MATRIX[2][2]) + 1.0);
		float z = max(-v.z, 0.001);
		float s = degraus * (z / (max(n, 0.001) * 16777216.0) + 0.00001);   // + um tiquinho fixo (GPU de celular)
		v.xyz *= 1.0 - min(s, 0.02);
	}
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	vec4 c = albedo * texture(tex, UV);
	if (use_vcol) {
		c *= COLOR;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = roughness;
}
