shader_type spatial;
// Neon Noturno (lendário): preto fosco com o contorno dos painéis em neon (magenta na frente, violeta no meio e ciano
// atrás) e pulsos de luz correndo da frente para trás; painéis em preto fumê brilhante, friso de neon no meio do
// para-lama, do tanque e da rabeta, sobrancelhas de neon na carenagem do farol e aros com anel de neon tracejado
// (gira com a roda)
#include "res://assets/vehicles/skins/moto_base.gdshaderinc"

uniform float icone = 0.0;   // 1 = foto do ícone (pulsos parados num ponto bonito)

const vec3 FOSCO = vec3(0.011, 0.011, 0.015);
const vec3 FUME = vec3(0.018, 0.008, 0.032);
const vec3 MAGENTA = vec3(1.0, 0.05, 0.6);
const vec3 VIOLETA = vec3(0.5, 0.1, 1.0);
const vec3 CIANO = vec3(0.04, 0.82, 1.0);

// cor do neon pela posição: magenta na frente, violeta no meio, ciano atrás
vec3 neon_cor(float z) {
	vec3 c = mix(MAGENTA, VIOLETA, smoothstep(0.55, 0.0, z));
	return mix(c, CIANO, smoothstep(-0.05, -0.75, z));
}

// pulsos de luz correndo para trás (um a cada 1,1 m, a 2 m/s)
float pulsos(float z) {
	float t = mix(TIME, 0.42, icone);
	float f = fract((0.7 - z) / 1.1 - t * 1.8);
	return exp(-pow((f - 0.5) / 0.075, 2.0));
}

void fragment() {
	vec3 a = texture(base_tex, UV).rgb;
	vec3 o = texture(orm_tex, UV).rgb;
	float mc = m_carenagem(a, o, P);
	float mb = m_branca(a, o, P);
	float neon = m_borda(a, o, P) * step(-0.76, P.z);   // na rabeta e no suporte da placa a borda cinza é sujeira
	float r = length(P.yz);
	float ma = m_aro(o, r);
	vec3 cor = neon_cor(P.z);
	float pl = pulsos(P.z);
	// frisos de neon desenhados: meio do para-lama, do tampo do tanque e da rabeta; duas sobrancelhas na carenagem do farol
	float friso = 0.0;
	if (part > 0.5 && part < 1.5) {
		if (P.y < 0.78) {
			friso = linha(P.x, 0.0042);
		} else {
			float yl = 0.97 + (0.66 - P.z) * 0.55;
			friso = max(linha(P.y - yl, 0.0045), linha(P.y - yl - 0.055, 0.003));
		}
	} else if (part < 0.5) {
		float tampo = step(0.93, P.y) * step(-0.1, P.z) * step(P.z, 0.46);
		float rabeta = step(0.84, P.y) * step(P.z, -0.8);
		friso = linha(P.x, 0.0042) * max(tampo, rabeta);
	}
	friso *= mc;
	neon = max(neon, friso);
	vec3 pint = mix(FOSCO, FUME, mb);
	pint = mix(pint, cor, neon);
	vec3 col = mix(a, pint, mc);
	// aro: corpo preto brilhante e um anel de neon tracejado na borda de fora
	float lab = (part < 2.5 ? 0.2355 : 0.2315);
	float ang = atan(P.y, P.z) / 6.28318;
	float anel = linha(r - lab, 0.0032) * step(0.3, fract(ang * 18.0)) * ma;
	col = mix(col, vec3(0.02, 0.02, 0.03), ma);
	col = mix(col, CIANO, anel);
	ALBEDO = col;
	float resp = 0.8 + 0.2 * sin(mix(TIME, 0.0, icone) * 3.0);
	EMISSION = cor * neon * mc * (1.7 + 3.0 * pl) + CIANO * anel * 2.4 * resp;
	ROUGHNESS = mix(mix(o.g, mix(0.72, 0.16, mb), mc), 0.25, ma);
	METALLIC = mix(mix(o.b, 0.0, mc), 0.6, ma);
	NORMAL_MAP = texture(nmap, UV).rgb;
}
