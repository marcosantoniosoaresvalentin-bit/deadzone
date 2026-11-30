// Parede da zona: azul transparente, mais forte embaixo e sumindo para cima, com faixas subindo devagar.
// Some com a distância (antes do limite da câmera) e quase some vista do alto (avião/paraquedas).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

uniform vec3 cam = vec3(0.0);
uniform float far = 900.0;
uniform vec3 cor = vec3(0.184, 0.549, 1.0);

varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = distance(w.xz, cam.xz);
	float hy = w.y - max(cam.y * 0.25, 0.0);
	float h = 1.0 - smoothstep(0.0, 95.0, hy);
	float f = fract(w.y * 0.09 - TIME * 0.25);
	float band = smoothstep(0.0, 0.06, f) * smoothstep(0.22, 0.1, f) * (1.0 - smoothstep(50.0, 150.0, d));
	float a = (0.16 + 0.30 * h + 0.22 * band * h) * (1.0 - smoothstep(far * 0.55, far * 0.92, d));
	a += 0.22 * h * (1.0 - smoothstep(0.0, 45.0, d));
	a *= 1.0 - smoothstep(50.0, 170.0, w.y);
	a *= mix(1.0, 0.12, smoothstep(40.0, 160.0, cam.y));
	ALBEDO = mix(cor, vec3(0.8, 0.93, 1.0), band * 0.55);
	ALPHA = clamp(a, 0.0, 0.72);
}
