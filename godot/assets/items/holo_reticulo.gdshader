// Retículo da mira holográfica (montada por tools/build_holo.gd): anel grande com o ponto no meio, desenhado no infinito.
// Cada ponto da placa calcula o ângulo entre o olho e o eixo da mira (a frente da mira é -Z): o desenho fica em cima do
// alvo mesmo com o olho fora do centro da janela (como numa holográfica de verdade), mexe junto com o coice da arma e
// só aparece para quem olha por trás, alinhado com a mira (de longe e de lado não aparece nada).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 cor : source_color = vec3(1.0, 0.11, 0.05);
uniform float anel = 0.029;     // raio do anel (tangente do ângulo: 1,66 grau)
uniform float traco = 0.003;    // grossura da linha do anel
uniform float ponto = 0.0031;   // raio do ponto do meio
uniform float brilho = 1.0;

varying vec3 olho;

void vertex() {
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[3].xyz, 1.0)).xyz;
	olho = VERTEX - cam;
}

void fragment() {
	if (olho.z >= -1e-5) {
		discard;
	}
	vec2 a = olho.xy / -olho.z;
	float r = length(a);
	float px = max(fwidth(r), 1e-6);
	float d_anel = abs(r - anel) - traco * 0.5;
	float k_anel = 1.0 - smoothstep(-px * 0.5, px * 0.8, d_anel);
	float k_ponto = 1.0 - smoothstep(ponto - px * 0.5, ponto + px * 0.8, r);
	float nucleo = max(k_anel, k_ponto);
	// o holograma acende um pouco em volta do traço
	float halo = exp(-max(d_anel, 0.0) / (traco * 1.6)) * 0.2 + exp(-max(r - ponto, 0.0) / (ponto * 1.1)) * 0.26;
	float k = clamp(nucleo + halo * (1.0 - nucleo), 0.0, 1.0);
	if (k < 0.004) {
		discard;
	}
	ALBEDO = mix(cor, vec3(1.0, 0.6, 0.5), nucleo * 0.22) * brilho;
	ALPHA = k;
}
