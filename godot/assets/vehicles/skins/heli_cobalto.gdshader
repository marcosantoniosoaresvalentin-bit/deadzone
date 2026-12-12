shader_type spatial;
// Cobalto (comum): azul-cobalto metálico em cima e barriga branco-pérola, separados pela faixa laranja que corre
// do bico e sobe em diagonal atrás da cabine até o cone de cauda, com friso branco em cima e friso cobalto embaixo.
// Deriva com a ponta laranja, estabilizador com pontas laranja, aro do rotor de cauda laranja, trem grafite e pás
// com as pontas laranja e branca.
#include "res://assets/vehicles/skins/heli_base.gdshaderinc"

const vec3 COBALTO = vec3(0.012, 0.062, 0.40);
const vec3 PEROLA = vec3(0.78, 0.79, 0.80);
const vec3 LARANJA = vec3(0.95, 0.235, 0.008);
const vec3 BRANCO = vec3(0.86, 0.87, 0.88);
const vec3 GRAFITE = vec3(0.03, 0.032, 0.036);

// altura do meio da faixa em cada z: baixa no bico, reta embaixo das janelas, sobe atrás da cabine até o meio do
// cone de cauda
float faixa_y(float z) {
	float y = 1.2 - smoothstep(4.6, 6.8, z) * 0.13;
	y += smoothstep(1.1, -1.8, z) * 0.6;
	y += clamp(-3.0 - z, 0.0, 2.0) * 0.06;
	return y;
}

void fragment() {
	vec3 t = texture(base_tex, UV).rgb;
	float sh = relevo(UV);
	float ax = abs(P.x);
	vec3 col = COBALTO;
	float met = 0.5;
	float rou = 0.3;
	if (part > 1.5) {
		// rotor de cauda: pás grafite com a ponta laranja
		col = mix(GRAFITE, LARANJA, passo(0.36, r_fan()));
		met = 0.6;
	} else if (part > 0.5) {
		// rotor principal: pás grafite, faixa laranja e ponta branca
		float r = r_rotor();
		col = GRAFITE;
		col = mix(col, LARANJA, passo(5.12, r));
		col = mix(col, BRANCO, passo(5.55, r));
		met = mix(0.6, 0.2, passo(5.12, r));
		rou = 0.4;
	} else {
		float d = P.y - faixa_y(P.z);
		float hw = 0.11;
		// a faixa acaba antes do rotor de cauda num corte inclinado (paralelo à frente da carenagem)
		float corte = 1.0 - passo(0.0, -4.72 + (P.y - 1.9) * 0.45 - P.z);
		// barriga pérola embaixo da faixa (continua reta pela carenagem do rotor de cauda)
		col = mix(PEROLA, COBALTO, passo(-hw, d));
		col = mix(col, COBALTO, linha(d + hw + 0.075, 0.016) * corte);
		col = mix(col, LARANJA, linha(d, hw) * corte);
		col = mix(col, BRANCO, linha(d - hw - 0.06, 0.018) * corte);
		met = mix(0.12, 0.5, passo(-hw, d));
		// deriva: ponta laranja com friso branco
		if (P.z < -5.3) {
			float dy = P.y - (3.62 + (-5.3 - P.z) * 0.12);
			col = mix(col, LARANJA, passo(0.0, dy));
			col = mix(col, BRANCO, linha(dy + 0.06, 0.016));
		}
		// aro de dentro da carenagem do rotor de cauda: laranja
		float rr = r_fan();
		col = mix(col, LARANJA, (1.0 - passo(0.585, rr)) * step(P.z, -5.0) * step(ax, 0.3));
		// estabilizador: cobalto com as pontas laranja e friso branco
		if (no_estab(P)) {
			col = mix(COBALTO, LARANJA, passo(1.0, ax));
			col = mix(col, BRANCO, linha(ax - 0.955, 0.015));
			met = 0.5;
		}
		if (no_trem(P)) {
			col = GRAFITE;
			met = 0.55;
			rou = 0.4;
		}
		if (no_escape(P)) {
			col = t * 1.3;
			met = 0.7;
			rou = 0.45;
		}
	}
	col *= sh;
	if (part < 0.5) {
		float gl = vidro(t);
		col = mix(col, t, gl);
		met = mix(met, 0.3, gl);
		rou = mix(rou, 0.12, gl);
	}
	ALBEDO = col;
	METALLIC = met;
	ROUGHNESS = rou;
	SPECULAR = 0.6;
}
