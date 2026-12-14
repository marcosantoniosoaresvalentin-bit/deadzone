// FORRO DA CAIXA (caixa_tela.gd): espuma escura por dentro do corpo e da tampa (na tampa, espuma de caixa de ovo, como
// nas caixas de transporte). A cor do vértice R é a fundura (0 na borda, 1 no fundo). Quando a caixa abre, o fundo
// brilha na cor da caixa (brilho 0 a 1).
shader_type spatial;
render_mode cull_back;

uniform vec3 luz : source_color = vec3(1.0, 0.8, 0.3);
uniform float brilho = 0.0;
uniform float ovo = 0.0;             // 1 = espuma de caixa de ovo (tampa)
uniform float emite = 1.0;           // quanto o forro brilha sozinho (o fundo do corpo brilha; a tampa só recebe a luz)

void fragment() {
	float fundo = COLOR.r;
	vec2 p = UV * 30.0 * 6.2832;
	float h = sin(p.x) * sin(p.y);
	vec2 g = vec2(cos(p.x) * sin(p.y), sin(p.x) * cos(p.y)) * 0.55 * ovo;
	NORMAL_MAP = normalize(vec3(-g.x, -g.y, 1.0)) * 0.5 + 0.5;
	float poro = fract(sin(dot(floor(UV * 260.0), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 base = vec3(0.05, 0.05, 0.056) * (1.0 + 0.3 * h * ovo) * (0.9 + 0.2 * poro);
	ALBEDO = base * mix(1.0, 0.6, fundo);
	ROUGHNESS = 0.96;
	EMISSION = luz * brilho * emite * (0.06 + 0.94 * fundo * fundo) * 1.1;
}
