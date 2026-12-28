// LUZES SÓLIDAS DOS BAÚS DO DZ ROYALE (dzr_bau.gd): faixas de luz, travas, o núcleo de energia e os anéis. Sem luz
// da cena e sem mistura (desenha com profundidade, como uma peça comum): barato e sem problema de ordem.
//  - modo 0 faixa: brilho parado (base) que sobe com a energia, com pulsos correndo ao longo de eixo.
//  - modo 1 travas: cada trava é uma peça com o índice na cor do vértice (R = (i + 0.5) / n_travas). Fechada fica
//    vermelha e fraca; quando "travas" passa por ela, dá um estalo de luz e fica acesa na cor.
//  - modo 2 núcleo: esfera de energia (miolo quase branco, borda na cor), pulsando.
//  - modo 3 anel: anel de energia com traços que correm em volta (eixo Y do anel).
//  - modo 4 interior: lado de dentro (forro escuro) com faixas de luz que acendem com "abrir".
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform int modo = 0;
uniform vec3 cor : source_color = vec3(0.76, 0.17, 1.0);
uniform vec3 miolo : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cor_trava : source_color = vec3(1.0, 0.2, 0.31);
uniform float base = 0.35;
uniform float forca = 1.6;
uniform float energia = 0.0;
uniform float travas = 0.0;
uniform float n_travas = 3.0;
uniform float abrir = 0.0;
uniform vec3 eixo = vec3(0.0, 1.0, 0.0);
uniform float vel = 1.4;
uniform float periodo = 0.5;                  // distância entre pulsos (m)
uniform float brilho = 1.0;                   // núcleo: força da luz (o projetor das armas falhando apaga até 0.4)

varying vec3 op;

void vertex() {
	op = VERTEX;
}

void fragment() {
	vec3 c = vec3(0.0);
	if (modo == 0) {
		float s = dot(op, normalize(eixo)) / periodo - TIME * vel;
		float p = pow(0.5 + 0.5 * sin(s * 6.2832), 8.0);
		c = cor * (base + energia * forca * (0.55 + 0.9 * p));
	} else if (modo == 1) {
		float i = floor(COLOR.r * n_travas);
		float k = clamp(travas * n_travas - i, 0.0, 1.0);
		float aceso = smoothstep(0.0, 0.18, k);
		float estalo = exp(-pow((k - 0.2) / 0.13, 2.0)) * step(0.001, k);
		c = mix(cor_trava * 0.5, cor * forca, aceso) + miolo * estalo * 1.4;
	} else if (modo == 2) {
		float fr = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float pulso = 0.9 + 0.1 * sin(TIME * 9.0);
		c = mix(miolo * 1.6, cor * 1.4, smoothstep(0.15, 0.85, fr)) * (0.35 + 0.95 * energia) * pulso * brilho;
	} else if (modo == 3) {
		float a = atan(op.x, op.z);
		float tr = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(a * 3.0 - TIME * vel * 3.0), 3.0);
		c = mix(cor, miolo, 0.25 * tr) * (base + energia * forca) * tr;
	} else {
		c = cor * (base + abrir * forca);
	}
	ALBEDO = c;
}
