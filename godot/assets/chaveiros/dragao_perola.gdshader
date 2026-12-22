// Pérola do dragão: nácar branco-creme com o furta-cor (rosa, verde, azul) que muda com o ângulo, uma luz de dentro
// que pulsa devagar e um redemoinho dourado girando por dentro dela.
shader_type spatial;
render_mode cull_back;

uniform vec3 centro = vec3(0.0, -0.034, 0.0);
uniform float raio = 0.0085;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec3 p = (lp - centro) / raio;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = pow(1.0 - ndv, 2.5);
	vec3 iris = 0.5 + 0.5 * cos(6.2832 * (fr * 1.4 + p.y * 0.25 + vec3(0.0, 0.33, 0.67)));
	float ang = atan(p.z, p.x);
	float giro = 0.5 + 0.5 * sin(ang * 2.0 + p.y * 3.5 - TIME * 1.3);
	float giro2 = 0.5 + 0.5 * sin(ang * 3.0 - p.y * 5.0 + TIME * 0.9);
	float pulso = 0.6 + 0.4 * sin(TIME * 1.5);
	vec3 base = vec3(0.97, 0.9, 0.86);
	vec3 R = reflect(-VIEW, NORMAL);
	float spot = pow(max(dot(R, normalize(vec3(-0.5, 0.55, 0.65))), 0.0), 30.0);
	float miolo = pow(ndv, 1.5);
	ALBEDO = base * 0.5;
	ROUGHNESS = 0.18;
	SPECULAR = 0.65;
	EMISSION = mix(vec3(0.75, 0.62, 0.7), vec3(1.0, 0.95, 0.85), miolo) * (0.35 + 0.3 * pulso)
		+ vec3(1.0, 0.72, 0.3) * (giro * giro2) * 0.6 * pulso * miolo + iris * fr * 0.9 + vec3(1.0) * spot * 1.2;
}
