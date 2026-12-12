shader_type spatial;
// Fliperama (raro): estampa geométrica dos anos 80 (tools/make_carro_lote3.py) no creme dos painéis escuros, turquesa
// nos painéis claros, gaiola preta, molas coral e rodas amarelas. A estampa é projetada de lado, de cima ou de frente,
// conforme o lado para onde o painel olha (cortada nas dobras, como adesivo).
#include "res://assets/vehicles/skins/carro_base.gdshaderinc"
uniform sampler2D estampa : source_color, filter_linear_mipmap, repeat_enable;
const float LADO = 1.35;    // metros por repetição da estampa
const vec3 CREME = vec3(0.92, 0.89, 0.82);
const vec3 TURQUESA = vec3(0.0, 0.62, 0.62);
const vec3 CORAL = vec3(1.0, 0.33, 0.38);
const vec3 AMARELO = vec3(1.0, 0.76, 0.08);
const vec3 PRETO = vec3(0.03, 0.028, 0.035);
void fragment() {
	vec3 a = texture(base_tex, UV).rgb; vec3 o = texture(orm_tex, UV).rgb;
	float rel = relevo_c(UV);
	vec3 col = a;
	float rough = o.g, metal = o.b;
	if (part < 0.5) {
		float fa = z_farol(P), it = z_interior(P), su = z_suspensao(P);
		float fora = (1.0 - fa) * (1.0 - it);
		float lat = z_lataria(P, N) * fora;
		float cl = m_clara(UV, P);
		float gai = z_gaiola(P) * fora * (1.0 - lat);
		float mola = su * smoothstep(0.35, 0.5, lum(a)) * fora * (1.0 - lat);
		float braco = su * fora * (1.0 - lat) * (1.0 - mola);
		// projeção da estampa pelo lado dominante da normal
		vec3 an = abs(N);
		vec2 q = an.x > an.y && an.x > an.z ? vec2(P.z, P.y) : (an.y > an.z ? P.xz : P.xy);
		vec4 e = texture(estampa, q / LADO + vec2(0.37, 0.11));
		vec3 pint = mix(CREME, e.rgb, e.a);
		pint = mix(pint, TURQUESA, cl);
		col = mix(col, pint * rel, lat);
		col = mix(col, PRETO * (0.6 + 0.8 * rel), max(gai, braco));
		col = mix(col, CORAL * rel, mola);
		rough = mix(rough, mix(0.32, 0.26, cl), lat);
		rough = mix(rough, 0.35, max(gai, braco));
		metal = mix(metal, 0.05, lat);
		metal = mix(metal, 0.2, max(max(gai, braco), mola));
	} else {
		float ar = m_aro(P) * smoothstep(0.15, 0.3, o.b);
		col = mix(col, AMARELO * rel, ar);
		rough = mix(rough, 0.3, ar);
		metal = mix(metal, 0.3, ar);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	NORMAL_MAP = texture(nmap, UV).rgb;
}
