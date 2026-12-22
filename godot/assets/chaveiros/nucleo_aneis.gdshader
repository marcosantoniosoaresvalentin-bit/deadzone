// Anéis do giroscópio: três anéis de metal escuro presos uns nos outros por pinos (cardã), girando em volta do
// núcleo: o de fora em Y, o do meio em X dentro dele e o de dentro em Z dentro do meio. Um friso azul aceso corre
// por fora de cada anel com pulsos de luz viajando. UV2.x = anel (1, 2, 3); UV2.y: 0 anel, 1 pino, 2 luz.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec3 centro = vec3(0.0, -0.03, 0.0);
uniform vec3 vel = vec3(0.75, 1.2, 1.7);
uniform vec3 metal : source_color = vec3(0.2, 0.21, 0.25);
uniform vec3 azul : source_color = vec3(0.15, 0.55, 1.0);

mat3 rx(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c));
}

mat3 ry(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
}

mat3 rz(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0));
}

void vertex() {
	float g = UV2.x;
	if (g > 0.5) {
		float t = TIME;
		mat3 m = ry(t * vel.x);
		if (g > 1.5) {
			m = m * rx(t * vel.y);
		}
		if (g > 2.5) {
			m = m * rz(t * vel.z);
		}
		VERTEX = centro + m * (VERTEX - centro);
		NORMAL = m * NORMAL;
	}
}

void fragment() {
	float t = TIME;
	float tipo = UV2.y;
	float pulso = 0.7 + 0.3 * sin(t * 3.0);
	ALBEDO = metal;
	METALLIC = 0.9;
	ROUGHNESS = 0.26;
	vec3 e = vec3(0.0);
	if (tipo < 0.5) {
		// friso no lado de fora do tubo (UV.x = volta do tubo, 0 = fora) e pulsos correndo (UV.y = volta do anel)
		float d = min(UV.x, 1.0 - UV.x);
		float friso = 1.0 - smoothstep(0.08, 0.13, d);
		float corre = exp(-pow(fract(UV.y * 2.0 - t * (0.3 + UV2.x * 0.12)) - 0.5, 2.0) / 0.004);
		e = azul * friso * (0.7 * pulso + 2.4 * corre);
	} else if (tipo > 1.5) {
		ALBEDO = vec3(0.0);
		e = azul * (1.0 + 1.2 * pulso);
	}
	EMISSION = e;
}
