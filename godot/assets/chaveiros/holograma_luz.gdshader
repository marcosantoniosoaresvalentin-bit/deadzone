// Luzes do emissor de holograma: anel ciano aceso com um trecho mais claro girando, lente que pulsa e três leds
// que acendem em sequência. UV2.x: 1 anel, 2 lente, 3 leds (UV2.y = ordem do led).
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

uniform vec3 ciano : source_color = vec3(0.25, 0.92, 1.0);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float t = TIME;
	float g = UV2.x;
	vec3 c;
	if (g < 1.5) {
		float ang = atan(lp.x, lp.z);
		float gira = pow(0.5 + 0.5 * cos(ang - t * 3.0), 6.0);
		c = ciano * (0.85 + 0.2 * sin(t * 4.0) + 1.6 * gira);
	} else if (g < 2.5) {
		c = mix(ciano, vec3(1.0), 0.45) * (1.1 + 0.45 * sin(t * 4.0));
	} else {
		float on = step(0.5, fract(t * 1.2 - UV2.y * 0.33));
		vec3 led = UV2.y > 1.5 ? vec3(0.35, 1.0, 0.55) : ciano;
		c = mix(vec3(0.02, 0.08, 0.1), led * 1.6, on);
	}
	ALBEDO = c;
}
