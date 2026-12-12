// Acessórios do rosto especiais (raros e lendários; tools/make_acessorios.py): o acess.gdshader mais três efeitos, cada
// um ligado pelo catálogo (scripts/outfit.gd, ACESS "mat" -> "shader"):
//   glitter: purpurina que pisca quando a cabeça (ou a câmera) mexe: cada grão (célula de glitter_cm) tem uma
//            direção própria e acende quando ela aponta para quem olha, e todos cintilam devagar com o tempo
//   cromo:   metal espelhado com o reflexo de céu e chão feito aqui (no saguão não há reflexo de ambiente de verdade)
//   led:     faixa de luz (UV.x de 0 a 1 ao longo dela) com um ponto forte que corre de um lado ao outro e deixa
//            rastro, por cima de um brilho fraco
// e o degradê "ponta" (chifre escuro na base e dourado na ponta)
shader_type spatial;
render_mode cull_disabled;

uniform vec3 cor = vec3(0.1);
uniform float rug = 0.6;
uniform float metal = 0.0;
uniform float spec = 0.5;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float tex_cm = 0.0;
uniform float brilho = 0.0;
uniform float glitter = 0.0;
uniform vec3 glitter_cor = vec3(1.0, 0.85, 0.9);
uniform float glitter_cm = 0.06;
uniform float cromo = 0.0;
uniform vec3 esp_ceu = vec3(0.62, 0.74, 0.92);
uniform vec3 esp_chao = vec3(0.05, 0.045, 0.04);
uniform float led = 0.0;
uniform vec3 led_cor = vec3(0.2, 0.85, 1.0);
uniform float led_vel = 1.6;
uniform vec4 ponta = vec4(0.0);         // degradê para a ponta (UV.x de 0 na base a 1 na ponta: chifre): cor + onde começa; 0 = sem

float h31(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec2 p = UV2 * 10.0;
	vec3 est = texture(tex, p / max(tex_cm, 0.01)).rgb;
	vec3 c = cor * mix(vec3(1.0), est, step(0.001, tex_cm));
	c = mix(c, ponta.rgb, smoothstep(ponta.a, 1.0, UV.x) * step(0.001, ponta.a));
	vec3 em = c * brilho;
	// purpurina: grão com direção sorteada; acende quando ela fica de frente para quem olha
	vec2 g = floor(p / glitter_cm);
	vec3 d = normalize(vec3(h31(vec3(g, 1.0)) - 0.5, h31(vec3(g, 2.0)) - 0.5, 0.35 + h31(vec3(g, 3.0))));
	vec3 dv = normalize(NORMAL * d.z + TANGENT * d.x + BINORMAL * d.y);
	float pis = 0.5 + 0.5 * sin(TIME * (1.5 + 3.0 * h31(vec3(g, 4.0))) + h31(vec3(g, 5.0)) * 6.28);
	float gl = pow(max(dot(dv, VIEW), 0.0), 60.0) * 3.0 + step(0.93, h31(vec3(g, 6.0))) * pis * 0.8;
	em += glitter_cor * gl * glitter;
	c = mix(c, c * 0.8 + glitter_cor * 0.15 * h31(vec3(g, 7.0)), glitter);
	// cromo: estúdio de foto refletido (vetor refletido): claro em cima, chão cinza, a linha escura do horizonte, uma
	// faixa de luz forte acima dela e outra em pé de um lado; mais claro de raspão
	vec3 rv = reflect(-VIEW, NORMAL);
	float hz = rv.y;
	vec3 ref = mix(esp_chao, esp_ceu, smoothstep(-0.35, 0.35, hz));
	ref *= 1.0 - 0.6 * exp(-(hz + 0.03) * (hz + 0.03) / 0.003);
	ref += vec3(0.9) * exp(-(hz - 0.32) * (hz - 0.32) / 0.004);
	ref += vec3(0.55) * exp(-(rv.x - 0.5) * (rv.x - 0.5) / 0.008) * smoothstep(-0.3, 0.2, hz);
	float fr = 0.7 + 0.3 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	em += ref * cor * cromo * fr;
	c *= 1.0 - 0.85 * cromo;
	// led: ponto que corre ida e volta com rastro
	float pos = 0.5 + 0.47 * sin(TIME * led_vel);
	float dir = cos(TIME * led_vel);
	float x = UV.x - pos;
	float rastro = exp(-max(-x * sign(dir), 0.0) * 9.0) * step(0.0, -x * sign(dir)) * 0.5;
	float ponto = exp(-x * x / 0.0016);
	float faixa = 0.22 + 0.06 * sin(UV.x * 40.0 - TIME * 6.0);
	em += led_cor * (ponto * 3.0 + rastro + faixa) * led;
	c = mix(c, led_cor * 0.3, led);
	ALBEDO = c;
	ROUGHNESS = rug;
	METALLIC = metal;
	SPECULAR = spec;
	EMISSION = em;
}
