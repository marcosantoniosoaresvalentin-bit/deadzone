// Lentes dos óculos (tools/make_acessorios.py: UV.y = 0 no topo da lente, 1 embaixo). Vidro colorido que degradê de
// cima para baixo, com o reflexo do céu e do chão (vetor refletido na vista: mexe quando a cabeça vira) e, nas
// espelhadas, quase sem ver o olho por trás. Sem luz de ambiente de verdade no saguão, o reflexo é feito aqui mesmo
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque, specular_schlick_ggx;

uniform vec4 cima = vec4(0.012, 0.012, 0.012, 0.7);    // cor (linear) e opacidade no topo da lente
uniform vec4 baixo = vec4(0.03, 0.03, 0.03, 0.45);     // e embaixo
uniform vec3 esp_ceu = vec3(0.32, 0.45, 0.68);         // reflexo de cima (céu)
uniform vec3 esp_chao = vec3(0.008, 0.006, 0.005);     // reflexo de baixo (chão)
uniform float espelho = 0.0;          // 0 = vidro colorido, 1 = espelhado
uniform float reflexo = 0.25;         // quanto do céu aparece no vidro

void fragment() {
	float t = clamp(UV.y, 0.0, 1.0);
	vec4 c = mix(cima, baixo, t);
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = 0.04 + 0.96 * pow(1.0 - nv, 5.0);
	vec3 rv = reflect(-VIEW, NORMAL);
	// céu claro em cima, horizonte com uma faixa clara e o chão escuro embaixo. De frente o vetor refletido volta
	// quase reto para a câmera (horizonte no meio): o topo da lente pega o céu e o pé dela o chão, e a cabeça virando
	// faz o horizonte correr pela lente
	float h = (0.42 - t) * 0.55 + rv.y * 0.9;
	vec3 ref = mix(esp_chao, esp_ceu, smoothstep(-0.12, 0.1, h));
	ref += vec3(0.45) * (1.0 - smoothstep(0.0, 0.045, abs(h - 0.03)));
	float k = mix(reflexo * (0.35 + 0.65 * fr), 0.85, espelho);
	ALBEDO = c.rgb * (1.0 - k);
	EMISSION = ref * k;
	ALPHA = clamp(mix(c.a, 0.96, espelho) + fr * 0.5, 0.0, 1.0);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.7;
}
