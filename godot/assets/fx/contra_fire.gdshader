// Contra Squad: chamas saindo do chão na borda do quadrado de cada equipe (cor da equipe, sobe e tremula)
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 cor : source_color = vec4(0.93, 0.2, 0.16, 1.0);
uniform float alto = 1.0;        // 0 apagado (no chão) .. 1 chama alta (sobe quando a luta é liberada)

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float h = (1.0 - UV.y) / max(alto, 0.02);   // 0 no chão, 1 no alto da chama de agora
	float n = noise2(vec2(UV.x * 16.0, h * 3.0 - TIME * 2.4)) * 0.6 + noise2(vec2(UV.x * 34.0, h * 7.0 - TIME * 4.0)) * 0.4;
	float flame = clamp((n - h * 1.1 + 0.3) * 2.4, 0.0, 1.0);
	flame *= smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x) * smoothstep(0.0, 0.25, alto);
	// cor da equipe bem viva; o miolo da chama só um pouco mais claro (continua vermelho/amarelo)
	vec3 hot = mix(cor.rgb, vec3(1.0, 0.86, 0.55), 0.5);
	vec3 c = mix(cor.rgb * 0.85, hot, smoothstep(0.45, 1.0, flame) * clamp(1.0 - h, 0.0, 1.0) * 0.9);
	ALBEDO = c * (1.0 + 0.15 * sin(TIME * 9.0 + UV.x * 40.0));
	ALPHA = flame * 0.92;
}
