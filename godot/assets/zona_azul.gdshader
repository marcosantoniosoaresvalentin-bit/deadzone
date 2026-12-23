// Zona azul (zona_azul.gd): parede azul clara em volta da área de loot bom, mais forte embaixo e sumindo para cima,
// com faixas subindo devagar; o facho do meio é uma coluna de luz fina, mais clara no miolo. Os dois somem perto da
// câmera (não tampam a tela de quem está dentro) e continuam bem visíveis do avião. A zona vermelha (bombardeio.gd)
// usa o mesmo desenho na cor dela.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

uniform vec3 cam = vec3(0.0);
uniform float base_y = 0.0;
uniform float alto = 80.0;
uniform bool facho = false;
uniform vec3 cor = vec3(0.25, 0.62, 1.0);
uniform vec3 claro = vec3(0.78, 0.93, 1.0);
uniform float forca = 1.0;      // 0..1: aparece e some aos poucos

varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float hy = clamp((w.y - base_y) / alto, 0.0, 1.0);
	float d = distance(w, cam);
	// visto do alto (avião, queda livre): mais forte e mais claro, para chamar a atenção de quem vai saltar
	float ceu = smoothstep(120.0, 450.0, cam.y - base_y);
	float a;
	vec3 c;
	if (facho) {
		float miolo = abs(dot(normalize(NORMAL), vec3(0.0, 0.0, 1.0)));
		a = (0.55 * (1.0 - hy) + 0.15) * pow(miolo, 1.5) * (1.0 + 0.7 * ceu);
		a *= smoothstep(40.0, 170.0, d);
		c = mix(cor, claro, 0.55 * miolo);
	} else {
		float h = 1.0 - smoothstep(0.0, 1.0, hy);
		float f = fract(w.y * 0.07 - TIME * 0.3);
		float band = smoothstep(0.0, 0.07, f) * smoothstep(0.26, 0.1, f);
		a = 0.07 + 0.34 * h * h + 0.14 * band * h;
		a *= smoothstep(4.0, 26.0, d) * (1.0 + 1.1 * ceu);
		c = mix(cor, claro, band * 0.6 + 0.2 * ceu);
	}
	ALBEDO = c;
	ALPHA = clamp(a * forca, 0.0, 0.7 + 0.15 * ceu);
}
