// Núcleo de energia: esfera de plasma branca e quente no meio e azul elétrica na borda, com células de plasma
// girando e um pulso forte e lento. Peças com UV2.x = 1 (frisos acesos das tampas) acendem no mesmo pulso.
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

uniform vec3 centro = vec3(0.0, -0.03, 0.0);
uniform vec3 azul : source_color = vec3(0.12, 0.5, 1.0);
uniform vec3 azul_escuro : source_color = vec3(0.03, 0.1, 0.5);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float t = TIME;
	float pulso = 0.7 + 0.3 * sin(t * 3.0);
	if (UV2.x > 0.5) {
		ALBEDO = azul * (0.7 + 1.3 * pulso);
	} else {
		vec3 n = normalize(lp - centro);
		float fr = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		float pl = sin(n.x * 6.0 + t * 2.1 + sin(n.y * 5.0 - t * 1.3) * 1.5)
			+ sin(n.y * 7.0 - t * 1.7 + n.z * 3.0)
			+ sin(n.z * 8.0 + t * 2.6 + n.x * 4.0);
		pl = 0.5 + 0.5 * sin(pl * 2.2 + t * 1.5);
		float quente = pow(fr, 2.2) * (0.7 + 0.3 * pl) * (0.72 + 0.28 * pulso);
		vec3 c = mix(azul_escuro, azul, smoothstep(0.0, 0.25, quente + pl * 0.15));
		c = mix(c, vec3(0.75, 0.92, 1.0), smoothstep(0.35, 0.7, quente));
		c = mix(c, vec3(1.0), smoothstep(0.6, 0.95, quente));
		ALBEDO = c * (0.95 + 0.6 * pulso);
	}
}
