// Máscaras de bicho pintadas (tools/make_mascaras_bicho.py): a pintura vem da textura pelo UV (casco em cima, orelhas
// na faixa de baixo); a cor dos vértices escurece a beira dobrada e a parede e o fundo dos olhos; o lado de dentro da
// máscara fica escuro. Brilho (lendária): segunda textura, pulsando devagar. As leituras de textura ficam fora do "if"
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap, hint_default_white;
uniform sampler2D tex_luz : source_color, filter_linear_mipmap, hint_default_black;
uniform vec3 cor = vec3(1.0);                 // cores lineares (scripts/outfit.gd converte do catálogo)
uniform vec3 dentro = vec3(0.06, 0.055, 0.05);
uniform float rug = 0.6;
uniform float spec = 0.35;
uniform float metal = 0.0;
uniform float luz = 0.0;                      // força do brilho (tex_luz)
uniform float pulso = 0.0;                    // velocidade do pulso do brilho; 0 = fixo

void fragment() {
	vec3 t = texture(tex, UV).rgb;
	vec3 e = texture(tex_luz, UV).rgb;
	vec3 c = cor * t * COLOR.rgb;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		c = dentro;
		e = vec3(0.0);
	}
	ALBEDO = c;
	ROUGHNESS = rug;
	SPECULAR = spec;
	METALLIC = metal;
	float p = mix(1.0, 0.62 + 0.38 * sin(TIME * pulso - UV.y * 9.0), step(0.001, pulso));
	EMISSION = e * luz * p * COLOR.rgb;
}
