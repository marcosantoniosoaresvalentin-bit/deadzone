// Jade do dragão: pedra verde lisa e brilhante com nuvens mais claras e mais escuras, a luz atravessando as bordas
// finas e veios de ouro por dentro que acendem com ondas de luz correndo da cabeça até a ponta do rabo.
// UV2.x: 1 = corpo (UV.y = ao longo), 2 = cabeça e barbatanas, 3 = ouro, 4 = bigodes de ouro (balançam), 5 = olhos.
// COLOR.r = o quanto a peça é clara (0.5 = normal).
shader_type spatial;
render_mode cull_back;

uniform vec3 jade_a : source_color = vec3(0.0, 0.17, 0.08);
uniform vec3 jade_b : source_color = vec3(0.28, 0.74, 0.42);
uniform vec3 ouro : source_color = vec3(1.0, 0.76, 0.33);
uniform vec3 cabeca = vec3(0.0, -0.015, 0.001);   // de onde a onda sai nas peças fora do corpo

varying vec3 lp;
varying vec3 ln;

float h31(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float vn3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(h31(i), h31(i + vec3(1.0, 0.0, 0.0)), f.x);
	float b = mix(h31(i + vec3(0.0, 1.0, 0.0)), h31(i + vec3(1.0, 1.0, 0.0)), f.x);
	float c = mix(h31(i + vec3(0.0, 0.0, 1.0)), h31(i + vec3(1.0, 0.0, 1.0)), f.x);
	float d = mix(h31(i + vec3(0.0, 1.0, 1.0)), h31(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

void vertex() {
	if (UV2.x > 3.5 && UV2.x < 4.5) {
		float s = UV.y;
		VERTEX.y += sin(TIME * 2.4 + s * 5.0) * 0.0008 * s;
		VERTEX.x += cos(TIME * 1.9 + s * 4.0) * 0.0005 * s;
	}
	lp = VERTEX;
	ln = NORMAL;
}

vec3 estudio(vec3 N, vec3 V, vec3 base) {
	vec3 R = reflect(-V, N);
	float ceu = smoothstep(-0.1, 0.7, R.y);
	float horiz = exp(-pow((R.y + 0.12) / 0.12, 2.0));
	vec3 c = base * (0.3 + 1.25 * ceu) * (1.0 - 0.65 * horiz);
	float spot = pow(max(dot(R, normalize(vec3(-0.5, 0.55, 0.65))), 0.0), 18.0);
	return c + vec3(1.0, 0.92, 0.75) * spot * 1.3;
}

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 R = reflect(-VIEW, NORMAL);
	float spot = pow(max(dot(R, normalize(vec3(-0.5, 0.55, 0.65))), 0.0), 50.0);
	if (UV2.x > 2.5 && UV2.x < 4.5) {
		ALBEDO = ouro;
		METALLIC = 1.0;
		ROUGHNESS = 0.24;
		SPECULAR = 0.6;
		EMISSION = estudio(NORMAL, VIEW, ouro) * 0.55;
	} else if (UV2.x > 4.5) {
		float p = 0.7 + 0.3 * sin(TIME * 2.6);
		ALBEDO = vec3(1.0, 0.6, 0.1);
		ROUGHNESS = 0.1;
		EMISSION = mix(vec3(1.0, 0.55, 0.05), vec3(1.0, 0.9, 0.5), pow(ndv, 4.0)) * (1.2 + 0.8 * p) + vec3(1.0) * spot * 2.0;
	} else {
		float nuvem = vn3(lp * 420.0);
		float torce = vn3(lp * 160.0 + 5.0);
		float up = clamp(ln.y * 0.5 + 0.5, 0.0, 1.0);
		float claro = clamp(nuvem * 1.1 + up * 0.3 + (COLOR.r - 0.5) * 0.8 - 0.3, 0.0, 1.0);
		vec3 jade = mix(jade_a, jade_b, claro);
		// escamas entalhadas no corpo (tubo: UV.x = volta, UV.y = ao longo)
		float esc = 0.0;
		if (UV2.x < 1.5) {
			vec2 e = vec2(UV.x * 12.0, UV.y * 46.0);
			e.x += 0.5 * mod(floor(e.y), 2.0);
			vec2 f = fract(e) - vec2(0.5, 0.0);
			esc = smoothstep(0.38, 0.5, length(vec2(f.x, f.y * 0.9)));
			jade *= 1.0 - 0.28 * esc;
		}
		// veios de ouro: rachaduras finas e quebradas (só aparecem em parte da pedra)
		vec3 w = lp * 420.0 + vec3(torce, 1.0 - torce, torce * 0.5) * 1.6;
		float v1 = vn3(w);
		float v2 = vn3(w * 2.3 + 7.0);
		float veio = 1.0 - smoothstep(0.0, 0.022, abs(v1 - 0.5));
		veio = max(veio, (1.0 - smoothstep(0.0, 0.018, abs(v2 - 0.5))) * 0.75);
		veio *= smoothstep(0.3, 0.55, torce);
		float s = UV2.x < 1.5 ? UV.y : clamp(length(lp - cabeca) / 0.03, 0.0, 1.0) * 0.25;
		float onda = fract(s * 1.6 - TIME * 0.32);
		float luz = exp(-pow((onda - 0.5) / 0.1, 2.0));
		float borda = pow(1.0 - ndv, 2.0);
		ALBEDO = mix(jade, ouro * 0.85, veio * 0.6);
		METALLIC = veio * 0.5;
		ROUGHNESS = mix(0.14, 0.3, veio);
		SPECULAR = 0.65;
		EMISSION = jade_b * borda * 0.4 + jade * 0.1 + ouro * veio * (0.3 + 4.0 * luz) + jade_b * luz * 0.1
			+ vec3(0.9, 1.0, 0.92) * spot * 0.7;
	}
}
