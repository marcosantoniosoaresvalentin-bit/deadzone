// Galáxia espiral: disco de luz somada com dois braços girando, poeira em ruído que gira junto, estrelas no disco
// piscando, um bojo quente no meio e estrelinhas soltas pelo globo que cintilam.
// UV = posição no disco (-1..1); UV2.x: 0 disco, 1 bojo, 2 estrelinha (UV2.y = fase).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float vel = 0.32;
uniform vec3 cor_miolo : source_color = vec3(1.0, 0.84, 0.6);
uniform vec3 cor_braco : source_color = vec3(0.75, 0.3, 1.0);
uniform vec3 cor_fora : source_color = vec3(0.2, 0.62, 1.0);

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float g = UV2.x;
	float t = TIME;
	if (g < 0.5) {
		vec2 p = UV;
		float r = length(p);
		float rot = t * vel;
		float cr = cos(rot);
		float sr = sin(rot);
		vec2 q = vec2(p.x * cr - p.y * sr, p.x * sr + p.y * cr);
		float a = atan(q.y, q.x);
		// braços: espiral logarítmica (gira junto com a poeira)
		float fase = a - log(r + 0.05) * 2.4;
		float braco = pow(0.5 + 0.5 * cos(2.0 * fase), 2.2);
		float n = vnoise(q * 6.5) * 0.6 + vnoise(q * 14.0 + 3.0) * 0.4;
		float miolo = exp(-r * r / 0.03);
		float borda = 1.0 - smoothstep(0.5, 1.0, r);
		vec3 cb = mix(cor_braco, cor_fora, smoothstep(0.2, 0.8, r));
		vec3 col = cb * braco * (0.35 + 1.0 * n) * borda * 1.35;
		col += cb * 0.1 * borda;
		col += cor_miolo * miolo * 1.7;
		// estrelas do disco
		vec2 sc = q * 26.0;
		vec2 i = floor(sc);
		vec2 f = fract(sc) - 0.5;
		float h = h21(i);
		float st = step(0.8, h) * (1.0 - smoothstep(0.0, 0.26, length(f))) * (0.45 + 0.55 * sin(t * (3.0 + h * 4.0) + h * 30.0));
		col += vec3(1.0) * max(st, 0.0) * borda * (0.6 + braco);
		ALBEDO = col;
		ALPHA = 1.0;
	} else if (g < 1.5) {
		float fr = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		ALBEDO = cor_miolo * 1.3;
		ALPHA = pow(fr, 1.6) * (0.85 + 0.15 * sin(t * 2.0));
	} else {
		float h = UV2.y;
		ALBEDO = vec3(0.9, 0.95, 1.0) * 1.6;
		ALPHA = 0.25 + 0.75 * pow(0.5 + 0.5 * sin(t * (2.0 + h * 5.0) + h * 40.0), 3.0);
	}
}
