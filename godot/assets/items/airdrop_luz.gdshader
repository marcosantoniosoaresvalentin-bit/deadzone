// LENTE DA LUZ DA CAIXA DO AIRDROP (scripts/airdrop_caixa.gd): acende num clarão curto e apaga, sozinha pelo relógio
// (TIME), sem script rodando por quadro. Sem luz de verdade (leve no celular): a lente só fica clara.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform vec3 cor : source_color = vec3(1.0, 0.36, 0.08);
uniform float ritmo = 1.1;          // piscadas por segundo

void fragment() {
	float t = fract(TIME * ritmo);
	float flash = smoothstep(0.0, 0.035, t) * (1.0 - smoothstep(0.14, 0.32, t));
	float meio = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.7);     // miolo da cúpula mais claro
	vec3 apagada = cor * (0.16 + 0.08 * meio);
	vec3 acesa = mix(cor, vec3(1.0, 0.9, 0.7), 0.35 * meio) * 1.25;
	ALBEDO = mix(apagada, acesa, flash);
}
