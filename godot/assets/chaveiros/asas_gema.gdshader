// Coração de pedra lapidada das asas e a gota de cristal pendurada nele: facetas lisas e espelhadas com tons
// diferentes, um brilho de dentro que bate como um coração, faíscas brancas numa faceta de cada vez e a gota
// balançando de leve (UV2.x = 2, gira em volta do pivô). COLOR = cor da pedra, UV2.y = sorteio da pedra.
shader_type spatial;
render_mode cull_back;

uniform vec3 pivo = vec3(0.0, -0.0252, 0.0);

varying vec3 ln;

float h31(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	ln = NORMAL;
	if (UV2.x > 1.5) {
		float a = sin(TIME * 1.9) * 0.14;
		float c = cos(a);
		float s = sin(a);
		mat3 R = mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0));
		VERTEX = R * (VERTEX - pivo) + pivo;
		NORMAL = R * NORMAL;
	}
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	vec3 c = COLOR.rgb;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = pow(1.0 - ndv, 3.0);
	float h = h31(floor(ln * 5.0 + 0.5) + UV2.y * 13.0);
	float tom = mix(0.3, 1.4, h);
	float f = pow(max(0.0, sin(TIME * 1.3 + h * 47.0)), 30.0);
	float bat = fract(TIME * 0.8);
	float pulso = exp(-bat * 9.0) + 0.6 * exp(-max(bat - 0.18, 0.0) * 9.0) * step(0.18, bat);
	vec3 R = reflect(-VIEW, NORMAL);
	float spot = pow(max(dot(R, normalize(vec3(-0.5, 0.55, 0.65))), 0.0), 40.0);
	vec3 fogo = 0.5 + 0.5 * cos(6.2832 * (h * 2.0 + vec3(0.0, 0.33, 0.67)));
	// a gota é um cristal claro: mais luz branca e as cores do arco-íris nas facetas
	float cristal = step(1.5, UV2.x);
	c = mix(c, c * mix(vec3(1.0), fogo * 1.4, 0.45), cristal);
	ALBEDO = c * 0.35 * tom;
	METALLIC = 0.1;
	ROUGHNESS = 0.03;
	SPECULAR = 0.9;
	EMISSION = c * (0.45 + 0.6 * pulso) * tom * (0.4 + ndv) + mix(c, vec3(1.0), 0.6) * fr * 0.7
		+ mix(vec3(1.0, 0.97, 0.92), fogo, 0.4) * (f * 2.2 + spot * 1.5) + vec3(0.9, 0.95, 1.0) * cristal * (0.25 + 0.35 * fr);
}
