// Metais do tubo de plasma (aço escuro das tampas e o ouro): reflexo de estúdio para o metal ficar polido em qualquer
// cenário e a luz violeta/ciano do plasma batendo nas tampas perto do vidro, piscando junto com os arcos.
shader_type spatial;
render_mode cull_back;

uniform vec3 luz_a : source_color = vec3(0.55, 0.15, 1.0);
uniform vec3 luz_b : source_color = vec3(0.1, 0.75, 1.0);
uniform vec2 pontas = vec2(-0.0130, -0.0490);   // y das bocas do vidro (onde a luz bate)

varying vec3 lp;

float h11(float x) {
	return fract(sin(x * 127.1 + 31.7) * 43758.5453);
}

void vertex() {
	lp = VERTEX;
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

vec3 estudio(vec3 N, vec3 V, vec3 base) {
	vec3 R = reflect(-V, N);
	float ceu = smoothstep(-0.1, 0.7, R.y);
	float horiz = exp(-pow((R.y + 0.12) / 0.12, 2.0));
	vec3 c = base * (0.3 + 1.25 * ceu) * (1.0 - 0.65 * horiz);
	float spot = pow(max(dot(R, normalize(vec3(-0.5, 0.55, 0.65))), 0.0), 18.0);
	float spot2 = pow(max(dot(R, normalize(vec3(0.7, 0.2, 0.6))), 0.0), 10.0);
	return c + mix(vec3(1.0), base, 0.4) * (spot * 1.3 + spot2 * 0.35);
}

void fragment() {
	vec3 base = COLOR.rgb;
	float escuro = 1.0 - smoothstep(0.1, 0.3, base.r);
	vec3 env = estudio(NORMAL, VIEW, mix(base, vec3(0.32, 0.34, 0.42), escuro));
	float fl = 0.75 + 0.25 * h11(floor(TIME * 18.0));
	float r = length(lp.xz);
	float d = min(abs(lp.y - pontas.x), abs(lp.y - pontas.y));
	float perto = exp(-d * d / 0.000008) * exp(-r * r / 0.000016);
	vec3 luz = mix(luz_a, luz_b, 0.5 + 0.5 * sin(TIME * 1.3 + lp.y * 300.0));
	// aço torneado: aneizinhos finos (torno: UV.y = altura no perfil)
	float anel = 1.0 - 0.12 * escuro * (0.5 + 0.5 * sin(UV.y * 9000.0));
	ALBEDO = base * anel;
	METALLIC = 1.0;
	ROUGHNESS = mix(0.28, 0.2, escuro);
	SPECULAR = 0.6;
	EMISSION = env * mix(0.5, 0.38, escuro) * anel + luz * perto * 0.7 * fl;
}
