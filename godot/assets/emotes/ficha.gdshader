// Ficha do Deadzone: metal escovado escuro, borda serrilhada clara e a mira-caveira gravada em dourado nas
// duas faces (desenho próprio, feito aqui). Coordenadas da malha: faces em ±Y, raio 1 (escala no nó).
shader_type spatial;

uniform vec3 metal = vec3(0.62, 0.63, 0.66);
uniform vec3 ouro = vec3(0.95, 0.72, 0.28);

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

float ring(vec2 p, float r, float w) {
	return 1.0 - smoothstep(w * 0.6, w, abs(length(p) - r));
}

void fragment() {
	vec2 p = lp.xz;                       // raio 1
	float r = length(p);
	float face = step(0.7, abs(ln.y));
	// escovado em círculos
	float brush = 0.5 + 0.5 * sin(r * 160.0 + sin(atan(p.y, p.x) * 3.0) * 2.0);
	vec3 col = metal * (0.85 + 0.25 * brush);
	float mark = 0.0;
	if (face > 0.5) {
		// aro, mira (4 traços), caveira simples no meio
		mark = max(mark, ring(p, 0.86, 0.05));
		mark = max(mark, ring(p, 0.62, 0.035));
		float cx = (1.0 - smoothstep(0.03, 0.05, abs(p.x))) * step(0.62, abs(p.y)) * step(abs(p.y), 0.86);
		float cy = (1.0 - smoothstep(0.03, 0.05, abs(p.y))) * step(0.62, abs(p.x)) * step(abs(p.x), 0.86);
		mark = max(mark, max(cx, cy));
		vec2 q = p * vec2(1.0, -1.0);     // caveira de cabeça para cima
		float skull = 1.0 - smoothstep(0.34, 0.37, length((q - vec2(0.0, 0.06)) * vec2(1.0, 1.1)));
		skull = max(skull, (1.0 - smoothstep(0.17, 0.2, abs(q.x))) * step(-0.32, q.y) * step(q.y, -0.1));
		float eyes = (1.0 - smoothstep(0.08, 0.1, length(q - vec2(0.13, 0.08)))) + (1.0 - smoothstep(0.08, 0.1, length(q - vec2(-0.13, 0.08))));
		float teeth = step(-0.3, q.y) * step(q.y, -0.16) * step(0.5, fract(q.x * 14.0 + 0.5)) * step(abs(q.x), 0.15);
		skull *= 1.0 - clamp(eyes + teeth * 0.8, 0.0, 1.0);
		mark = max(mark, skull);
	} else {
		// borda serrilhada
		col = metal * 1.25 * (0.75 + 0.25 * step(0.5, fract(atan(p.y, p.x) * 18.0)));
	}
	ALBEDO = mix(col, ouro, mark);
	METALLIC = 0.7;
	ROUGHNESS = mix(0.32, 0.2, mark);
	EMISSION = mix(col * 0.12, ouro * 0.35, mark);     // brilho leve: o símbolo aparece até na sombra
}
