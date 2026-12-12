shader_type spatial;
// Tangerina (comum): laranja tangerina brilhante nos painéis escuros, branco nos painéis claros (caixas de trás,
// chapas da frente e frisos), faixa branca com friso preto no capô e na tampa, gaiola preta acetinada, molas laranja
// e rodas brancas. Só cores.
#include "res://assets/vehicles/skins/carro_base.gdshaderinc"
const vec3 LARANJA = vec3(0.98, 0.36, 0.02);
const vec3 BRANCO = vec3(0.86, 0.86, 0.84);
const vec3 PRETO = vec3(0.025, 0.025, 0.028);
void fragment() {
	vec3 a = texture(base_tex, UV).rgb; vec3 o = texture(orm_tex, UV).rgb;
	float rel = relevo_c(UV);
	vec3 col = a;
	float rough = o.g, metal = o.b;
	if (part < 0.5) {
		float fa = z_farol(P), it = z_interior(P), su = z_suspensao(P);
		float fora = (1.0 - fa) * (1.0 - it);
		float lat = z_lataria(P, N) * fora;
		// faixa branca no meio do capô e da tampa de trás, com friso preto dos dois lados
		float topo = max(z_capo(P, N), z_tampa(P, N));
		float ax = abs(P.x);
		float faixa = topo * (1.0 - passo(0.165, ax));
		float friso = topo * linha(ax - 0.19, 0.009);
		float cl = max(m_clara(UV, P), faixa) * (1.0 - friso);
		float gai = z_gaiola(P) * fora * (1.0 - lat);
		float mola = su * smoothstep(0.35, 0.5, lum(a)) * fora * (1.0 - lat);
		float braco = su * fora * (1.0 - lat) * (1.0 - mola);
		vec3 pint = mix(mix(LARANJA, BRANCO, cl), PRETO, friso) * rel;
		col = mix(col, pint, lat);
		col = mix(col, PRETO * (0.6 + 0.8 * rel), max(gai, braco));
		col = mix(col, LARANJA * rel, mola);
		rough = mix(rough, mix(0.22, 0.3, cl), lat);
		rough = mix(rough, 0.45, max(gai, braco));
		metal = mix(metal, mix(0.25, 0.05, cl), lat);
		metal = mix(metal, 0.3, max(gai, braco));
		metal = mix(metal, 0.4, mola);
	} else {
		float ar = m_aro(P) * smoothstep(0.15, 0.3, o.b);
		col = mix(col, BRANCO * rel, ar);
		rough = mix(rough, 0.3, ar);
		metal = mix(metal, 0.3, ar);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	NORMAL_MAP = texture(nmap, UV).rgb;
}
