// Miolo da nuvem da granada de fumaça (scripts/nade.gd _smoke).
// A malha é uma esfera que envolve a nuvem inteira, desenhada pela face de dentro (a de trás): assim ela aparece igual
// com a câmera fora, perto ou dentro da nuvem. Em cada ponto da tela o shader mede quanta fumaça o raio de visão
// atravessa dentro das bolhas da nuvem (cada bolha é mais densa no meio e some na borda: 1 - r²/R²) e transforma isso
// em opacidade, 1 - e^(-fumaça no caminho): o meio fica fechado (não dá para ver através, nem quem está lá dentro) e a
// borda fica macia. A profundidade escrita é a do ponto em que o raio ENTRA na fumaça: o que está na frente da nuvem
// aparece por cima dela e o que está dentro ou atrás fica coberto. Com a câmera dentro, conta a partir de "perto"
// metros do olho (a arma e quem está colado ficam na neblina, scripts/nade.gd).
// Sombreado: em cima branco, embaixo e do lado contrário ao sol um cinza claro; um ruído rolando devagar quebra a borda.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, blend_mix, shadows_disabled;

const int MAXB = 8;
uniform vec4 bolhas[MAXB];                 // centro (no mundo) e raio de cada bolha
uniform int n_bolhas = 8;
uniform float dens = 3.2;                  // fumaça por metro no meio de cada bolha
uniform float perto = 0.0;                 // câmera dentro da nuvem: a fumaça cobre só a partir daqui (m)
uniform float chao = 0.0;                  // altura do chão embaixo da nuvem
uniform float altura = 5.0;                // altura da nuvem (para o sombreado)
uniform float sumir = 1.0;                 // 1 cheia, 0 desfeita (o fim da fumaça)
uniform vec3 sol = vec3(0.45, 0.75, 0.35); // para onde fica o sol
uniform vec3 cor_luz : source_color = vec3(0.97, 0.97, 0.96);
uniform vec3 cor_sombra : source_color = vec3(0.6, 0.62, 0.67);
uniform float brilho = 1.8;                // a tela escurece o branco puro (filtro de cor do jogo): a nuvem no sol passa de 1
uniform sampler2D ruido : filter_linear, repeat_enable;

varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ro = CAMERA_POSITION_WORLD;
	vec3 rd = normalize(w - ro);
	float tau = 0.0;          // fumaça no caminho
	float ym = 0.0;           // altura média do caminho (pesada pela fumaça)
	vec3 nm = vec3(0.0);      // de que lado o raio entra nas bolhas (pesado pela fumaça)
	float tin = 1e6;          // onde o raio entra na fumaça
	for (int i = 0; i < MAXB; i++) {
		if (i >= n_bolhas) {
			break;
		}
		vec4 b = bolhas[i];
		vec3 oc = ro - b.xyz;
		float tc = -dot(oc, rd);               // ponto do raio mais perto do centro da bolha
		float r2 = b.w * b.w;
		float l2 = r2 - (dot(oc, oc) - tc * tc);
		if (l2 <= 0.0) {
			continue;
		}
		float l = sqrt(l2);
		float s0 = max(-l, -tc);               // só o que está na frente do olho
		if (l <= s0) {
			continue;
		}
		// integral de dens * (1 - r²/R²) no trecho [s0, l] do raio
		float f = dens * (l2 * (l - s0) - (l2 * l - s0 * s0 * s0) / 3.0) / r2;
		tau += f;
		ym += f * (ro.y + rd.y * (tc + 0.5 * (s0 + l)));
		nm += f * (oc + rd * (tc + s0)) / b.w;
		tin = min(tin, tc + s0);
	}
	if (tau < 0.003) {
		discard;
	}
	ym /= tau;
	nm = normalize(nm + vec3(0.0, 0.001, 0.0));
	// ruído rolando devagar na casca (projetado pelos três lados conforme a direção da casca): rolos de luz e sombra e
	// a borda recortada
	vec3 aw = abs(nm);
	aw /= aw.x + aw.y + aw.z;
	vec2 dr = vec2(TIME * 0.006, -TIME * 0.014);
	float nz = texture(ruido, nm.zy * 0.9 + dr).r * aw.x + texture(ruido, nm.xz * 0.9 + dr.yx).r * aw.y
		+ texture(ruido, nm.xy * 0.9 - dr).r * aw.z;
	tau *= mix(0.7, 1.3, nz) * sumir;
	float hy = clamp((ym - chao) / altura, 0.0, 1.0);
	float lam = dot(nm, normalize(sol)) * 0.5 + 0.5;
	float k = 0.25 + 0.55 * hy + 0.4 * (lam - 0.5) + 0.5 * (nz - 0.5);
	ALBEDO = mix(cor_sombra, cor_luz, clamp(k, 0.0, 1.0)) * brilho;
	ALPHA = 1.0 - exp(-tau);
	// profundidade do ponto em que o raio entra na fumaça
	vec3 pe = ro + rd * max(tin, perto);
	vec4 cp = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(pe, 1.0));
	DEPTH = cp.z / cp.w * 0.5 + 0.5;
}
