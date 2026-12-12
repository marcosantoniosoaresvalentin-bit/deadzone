// Planador lendário (Arcanjo): a mesma pintura das outras skins (cor e aspereza/metal da skin, relevo da textura
// original) e, onde o alfa da cor manda (bordas das penas, ornamento, tanques e o anel da hélice), uma luz dourada
// que nasce no meio da asa, corre para as pontas e pulsa devagar.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D cor : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm : filter_linear_mipmap, repeat_enable;
uniform sampler2D nmap : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 luz : source_color = vec3(1.0, 0.78, 0.35);
uniform float forca = 1.8;

varying vec3 P;

void vertex() {
	P = VERTEX;
}

void fragment() {
	vec4 c = texture(cor, UV);
	vec3 o = texture(orm, UV).rgb;
	ALBEDO = c.rgb;
	ROUGHNESS = o.g;
	METALLIC = o.b;
	NORMAL_MAP = texture(nmap, UV).rgb;
	float onda = pow(0.5 + 0.5 * sin(abs(P.x) * 2.2 - TIME * 2.4), 4.0);
	float pulso = 0.7 + 0.3 * sin(TIME * 1.3);
	EMISSION = luz * c.a * (0.25 + 0.75 * onda) * pulso * forca;
}
