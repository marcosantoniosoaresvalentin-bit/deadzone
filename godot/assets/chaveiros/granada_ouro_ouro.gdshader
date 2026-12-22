// Granada de ouro: ouro polido com reflexo de estúdio, o quadriculado de gomos gravado no corpo (sulcos escuros e
// gomos chanfrados que pegam a luz, UV2.x = 1), a rosca da espoleta (UV2.x = 2) e uma faixa de brilho que passa na
// diagonal de tempos em tempos.
shader_type spatial;
render_mode cull_back;

uniform float periodo = 3.0;
uniform float largura = 0.17;
uniform vec2 centro = vec2(0.0, -0.030);
uniform float meio = 0.032;
uniform vec4 corpo = vec4(-0.0540, -0.0240, 8.0, 5.0);   // y de baixo e de cima dos gomos, colunas, linhas

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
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
	return c + vec3(1.0, 0.92, 0.75) * (spot * 1.4 + spot2 * 0.35);
}

void fragment() {
	vec3 base = COLOR.rgb;
	vec3 N = NORMAL;
	float sulco = 0.0;
	if (UV2.x > 0.5 && UV2.x < 1.5) {
		float th = atan(lp.z, lp.x);
		float a = th / 6.28318 * corpo.z + 0.5;
		float s = (lp.y - corpo.x) / (corpo.y - corpo.x) * corpo.w;
		if (s > 0.0 && s < corpo.w) {
			vec2 cel = vec2(fract(a) - 0.5, fract(s) - 0.5) * 2.0;
			float r = length(lp.xz);
			float da = (1.0 - abs(cel.x)) * 3.14159 * r / corpo.z;
			float db = (1.0 - abs(cel.y)) * (corpo.y - corpo.x) / corpo.w * 0.5;
			float d = min(da, db);
			sulco = 1.0 - smoothstep(0.0002, 0.00045, d);
			float bisel = 1.0 - smoothstep(0.00045, 0.0017, d);
			vec3 nm = normalize(ln);
			vec3 t_th = normalize(vec3(-sin(th), 0.0, cos(th)));
			vec3 t_up = normalize(vec3(0.0, 1.0, 0.0) - nm * nm.y);
			vec3 tilt = da < db ? t_th * sign(cel.x) : t_up * sign(cel.y);
			vec3 n2 = normalize(nm + tilt * bisel * 0.9);
			N = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n2, 0.0)).xyz);
		}
	} else if (UV2.x > 1.5 && UV2.x < 2.5) {
		sulco = smoothstep(0.55, 0.9, sin(lp.y * 7000.0)) * 0.7;
	}
	NORMAL = N;
	float s2 = ((lp.x - centro.x) * 0.74 - (lp.y - centro.y) * 0.67) / meio;
	float fase = fract(TIME / periodo);
	float c = mix(-1.7, 1.7, smoothstep(0.0, 0.4, fase));
	float dd = (s2 - c) / largura;
	float faixa = exp(-dd * dd);
	vec3 env = estudio(N, VIEW, base);
	float limpo = 1.0 - sulco;
	ALBEDO = base * mix(1.0, 0.22, sulco);
	METALLIC = 1.0;
	ROUGHNESS = mix(mix(0.26, 0.07, faixa), 0.6, sulco);
	SPECULAR = 0.6;
	EMISSION = (env * 0.55 + base * faixa * 1.3 + vec3(1.0, 0.95, 0.82) * pow(faixa, 5.0) * 0.8) * mix(1.0, 0.12, sulco);
}
