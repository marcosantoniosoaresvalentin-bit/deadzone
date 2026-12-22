// Ouro polido da coroa: reflexo de estúdio (céu claro, horizonte escuro, ponto de luz) para o ouro ficar rico em
// qualquer cenário, uma faixa de brilho que atravessa a peça na diagonal de tempos em tempos, as contas nos aros e o
// arabesco gravado no meio da faixa (UV2.x = 1: faixa; torno: UV.x = volta, UV.y = altura no perfil) e as contas
// dos arcos (UV2.x = 4: tubo, UV.y = ao longo).
shader_type spatial;
render_mode cull_back;

uniform float periodo = 3.4;     // segundos entre uma passada do brilho e outra
uniform float largura = 0.16;    // largura da faixa (na escala -1..1 da peça)
uniform vec2 centro = vec2(0.0, -0.022);
uniform float meio = 0.028;      // meia-diagonal da peça (m)

varying vec3 lp;

void vertex() {
	lp = VERTEX;
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

// reflexo de estúdio no espaço da câmera
vec3 estudio(vec3 N, vec3 V, vec3 base) {
	vec3 R = reflect(-V, N);
	float ceu = smoothstep(-0.1, 0.7, R.y);
	float horiz = exp(-pow((R.y + 0.12) / 0.12, 2.0));
	vec3 c = base * (0.3 + 1.25 * ceu) * (1.0 - 0.65 * horiz);
	float spot = pow(max(dot(R, normalize(vec3(-0.5, 0.55, 0.65))), 0.0), 18.0);
	float spot2 = pow(max(dot(R, normalize(vec3(0.7, 0.2, 0.6))), 0.0), 10.0);
	return c + vec3(1.0, 0.92, 0.75) * (spot * 1.4 + spot2 * 0.35);
}

void fragment() {
	vec3 base = COLOR.rgb;
	float ao = 1.0;
	if (UV2.x > 0.5 && UV2.x < 1.5) {
		// contas nos aros
		float aro = 1.0 - step(0.0021, UV.y) * step(UV.y, 0.0119);
		float conta = abs(fract(UV.x * 60.0) - 0.5) * 2.0;
		ao = mix(1.0, 1.0 - 0.6 * conta * conta * conta, aro);
		// arabesco: onda gravada com voltinhas
		float y = (UV.y - 0.007) / 0.0035;
		float x = UV.x * 6.2832 * 16.0;
		float onda = abs(y - 0.55 * sin(x));
		float volta = abs(length(vec2(fract(UV.x * 32.0 + 0.25) - 0.5, (y + 0.45 * sign(sin(x))) * 0.25)) - 0.16);
		float risco = min(onda, volta * 6.0);
		float g = 1.0 - smoothstep(0.05, 0.13, risco);
		ao *= 1.0 - 0.55 * g * (1.0 - aro);
	}
	if (UV2.x > 3.5 && UV2.x < 4.5) {
		// contas dos arcos (tubo: UV.y = ao longo)
		float conta = abs(fract(UV.y * 26.0) - 0.5) * 2.0;
		ao = 1.0 - 0.55 * conta * conta * conta;
	}
	// passada do brilho
	float s = ((lp.x - centro.x) * 0.74 - (lp.y - centro.y) * 0.67) / meio;
	float fase = fract(TIME / periodo);
	float c = mix(-1.7, 1.7, smoothstep(0.0, 0.4, fase));
	float d = (s - c) / largura;
	float faixa = exp(-d * d);
	vec3 env = estudio(NORMAL, VIEW, base);
	ALBEDO = base * ao;
	METALLIC = 1.0;
	ROUGHNESS = mix(0.28, 0.08, faixa);
	SPECULAR = 0.6;
	EMISSION = (env * 0.55 + base * faixa * 1.3 + vec3(1.0, 0.95, 0.82) * pow(faixa, 5.0) * 0.8) * ao;
}
