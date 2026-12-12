shader_type spatial;
// Clássica (comum): carenagem vermelho-cereja metálico, painéis brancos em creme marfim e aros dourados, só cores
#include "res://assets/vehicles/skins/moto_base.gdshaderinc"

const vec3 CEREJA = vec3(0.46, 0.012, 0.02);
const vec3 CREME = vec3(0.80, 0.70, 0.50);
const vec3 OURO = vec3(0.95, 0.66, 0.26);

void fragment() {
	vec3 a = texture(base_tex, UV).rgb;
	vec3 o = texture(orm_tex, UV).rgb;
	float mb = m_branca(a, o, P);
	float mp = m_preta(a, o, P);
	float ma = m_aro(o, length(P.yz));
	float rel = relevo_m(UV);
	vec3 col = mix(a, CEREJA * rel, mp);
	col = mix(col, CREME * rel, mb);
	col = mix(col, OURO * (0.75 + 0.25 * rel), ma);
	ALBEDO = col;
	ROUGHNESS = mix(mix(mix(o.g, 0.3, mp), 0.34, mb), 0.28, ma);
	METALLIC = mix(mix(mix(o.b, 0.35, mp), 0.15, mb), 0.85, ma);
	NORMAL_MAP = texture(nmap, UV).rgb;
}
