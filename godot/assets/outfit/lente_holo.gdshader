// Lente do Visor Holograma (lendário; tools/make_acessorios.py: UV = (0..1 de lado a lado, 0 no topo .. 1 embaixo)).
// Vidro escuro com película furta-cor: as cores correm pela lente com o tempo e mudam com o ângulo de quem olha,
// linhas finas de varredura descem devagar e um clarão diagonal atravessa a lente de tempos em tempos
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque, specular_schlick_ggx;

uniform vec4 cima = vec4(0.01, 0.015, 0.03, 0.88);
uniform vec4 baixo = vec4(0.02, 0.03, 0.06, 0.8);
uniform float forca = 1.0;

vec3 matiz(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	float t = clamp(UV.y, 0.0, 1.0);
	vec4 c = mix(cima, baixo, t);
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = 0.04 + 0.96 * pow(1.0 - nv, 5.0);
	vec3 rv = reflect(-VIEW, NORMAL);
	// película: a cor depende do ângulo (vetor refletido) e anda com o tempo
	float h = UV.x * 0.55 + rv.x * 0.35 + rv.y * 0.5 + TIME * 0.07;
	vec3 iri = matiz(h) * 0.75 + matiz(h + 0.33) * 0.25;
	float faixa = 0.55 + 0.45 * sin(UV.x * 9.0 - UV.y * 4.0 + TIME * 0.9);
	// varredura: linhas finas que descem
	float lin = pow(0.5 + 0.5 * sin((UV.y - TIME * 0.12) * 110.0), 16.0);
	// clarão diagonal a cada 4 s
	float ciclo = fract(TIME * 0.25);
	float diag = UV.x + UV.y * 0.6 - (ciclo * 3.2 - 0.6);
	float clarao = exp(-diag * diag / 0.004) * step(ciclo, 0.6);
	vec3 em = iri * (0.35 * faixa + 0.25 * fr) + vec3(0.55, 0.9, 1.0) * lin * 0.25 + vec3(1.0) * clarao * 0.9;
	ALBEDO = c.rgb;
	EMISSION = em * forca;
	ALPHA = clamp(c.a + fr * 0.4, 0.0, 1.0);
	ROUGHNESS = 0.05;
	METALLIC = 0.0;
	SPECULAR = 0.8;
}
