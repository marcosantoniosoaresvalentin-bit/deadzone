// KAR98 GLACIAL (skin lendária de gelo da Kar98, montada por tools/build_kar98.gd --skin=gelo): coronha e guarda-mão
// de gelo facetado com veios de água gelada acesos e a água correndo por dentro deles, espinhos de cristal e o metal
// frio coberto de geada que brilha conforme a câmera mexe.
// Mesmas peças e o mesmo movimento da Kar98 (o vertex é igual ao de assets/weapons/kar98dz.gdshader: COLOR.r = peça,
// COLOR.g = quina, COLOR.b = oclusão, COLOR.a = grupo que anda, UV2.x = posição na pilha). Aqui a nogueira (1 e 2)
// vira gelo, 8 = cristal dos espinhos e da base da mira especial, 6 = brilho ciano.
// tex_d = vista de lado (tools/make_kar98_gelo.py): R perto do veio, G/B fase da água, A grossura do veio;
// tex_t = repete a cada 5 cm: R/G inclinação das facetas, B trincas, A ruído.
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_v : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_d : filter_linear_mipmap;
uniform sampler2D tex_t : filter_linear_mipmap, repeat_enable;
uniform float clarear : hint_range(0.5, 4.0) = 1.35;
uniform float brilho : hint_range(0.0, 3.0) = 1.0;
uniform float ferrolho = 0.0;          // quanto o ferrolho está para trás (m)
uniform float giro = 0.0;              // quanto a alavanca girou (rad; negativo = a bola sobe pela direita)
uniform float cartuchos = 5.0;
uniform float desce = 0.0;             // carregador: quanto a pilha já desceu (m)
// cristais da soleira: 1 = à mostra (vitrine e ícone: gun_skin.gd showcase), 0 = recolhidos para dentro da coronha (na
// mão a soleira entra no peito e eles sairiam pelo corpo)
uniform float coronha = 0.0;
const float PASSO = 0.0058;
const float CHEIO = 5.0;
const float CLIP_Y1 = 0.0072;
const float CLIP_P = 0.012;
const float CLIP_BOCA = -0.004;

const vec3 FUNDO = vec3(0.055, 0.22, 0.38);      // gelo grosso (azul fundo)
const vec3 MEIO = vec3(0.36, 0.64, 0.82);        // gelo claro
const vec3 GEADA = vec3(0.86, 0.93, 1.0);
const vec3 VEIO = vec3(0.22, 0.9, 1.0);

// aço da Kar98 (mesma ordem de kar98dz.gdshader), já esfriado: cinza azulado mais claro
const vec3 COR[16] = vec3[16](
	vec3(0.34, 0.37, 0.41),
	vec3(0.0),
	vec3(0.0),
	vec3(0.27, 0.3, 0.34),
	vec3(0.55, 0.6, 0.66),
	vec3(0.3, 0.33, 0.37),
	vec3(0.25, 0.85, 1.0),
	vec3(0.005, 0.006, 0.008),
	vec3(0.0),
	vec3(0.23, 0.26, 0.3),
	vec3(0.50, 0.36, 0.13),
	vec3(0.48, 0.24, 0.11),
	vec3(0.31, 0.34, 0.38),
	vec3(0.75, 0.85, 0.92),
	vec3(0.06, 0.065, 0.07),
	vec3(0.1, 0.11, 0.12)
);
// rugosidade, metal
const vec2 PAR[16] = vec2[16](
	vec2(0.38, 0.75), vec2(0.1, 0.0), vec2(0.1, 0.0), vec2(0.4, 0.7), vec2(0.18, 0.9), vec2(0.3, 0.8), vec2(0.4, 0.0), vec2(0.95, 0.0),
	vec2(0.05, 0.0), vec2(0.36, 0.7), vec2(0.3, 1.0), vec2(0.32, 1.0), vec2(0.36, 0.75), vec2(0.6, 0.0), vec2(0.5, 0.6), vec2(0.5, 0.7)
);

varying vec3 op;
varying vec3 on;
varying vec3 vcam;

vec2 rot(vec2 p, float c, float s) {
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void vertex() {
	float a = COLOR.a;
	float sl = UV2.x;
	if (a < 0.17) {
		// ferrolho e alavanca: giram em volta do eixo do cano e andam para trás
		float c = cos(-giro);
		float s = sin(-giro);
		VERTEX.xy = rot(VERTEX.xy, c, s);
		NORMAL.xy = rot(NORMAL.xy, c, s);
		TANGENT.xy = rot(TANGENT.xy, c, s);
		BINORMAL.xy = rot(BINORMAL.xy, c, s);
		VERTEX.z += ferrolho;
		if (sl > 0.5) {
			float cy = CLIP_Y1 + (sl - 1.0) * CLIP_P - desce;
			if (sl > cartuchos + 0.5 || cy < CLIP_BOCA) {
				VERTEX = vec3(0.0);
			} else {
				VERTEX.y -= desce;
			}
		}
	} else if (a < 0.5) {
		VERTEX.z += ferrolho;
	} else if (a < 0.83) {
		if (sl > 0.5 && sl < 14.5 && sl > cartuchos + 0.5) {
			VERTEX = vec3(0.0);
		} else if (sl > 14.5) {
			VERTEX.y += (CHEIO - clamp(cartuchos, 0.0, CHEIO)) * PASSO;
		}
	}
	// cristal (8) da soleira (x < 22 cm): vai para a linha do meio da coronha (triângulos sem área, somem)
	if (coronha < 0.999 && int(COLOR.r * 15.0 + 0.5) == 8 && VERTEX.z > 0.32) {
		float xc = 54.0 - VERTEX.z * 100.0;
		VERTEX.xy = mix(vec2(0.0, (-10.0 + 0.2 * xc) * 0.01), VERTEX.xy, coronha);
	}
	op = VERTEX;
	on = NORMAL;
	// direção da superfície para a câmera, no espaço do modelo (para o veio parecer fundo dentro do gelo)
	vec3 dw = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vcam = transpose(mat3(MODEL_MATRIX)) * dw;
}

void fragment() {
	int id = clamp(int(COLOR.r * 15.0 + 0.5), 0, 15);
	bool ice = id == 1 || id == 2;
	bool cris = id == 8;
	vec3 q = op * 100.0;                             // cm (modelo)
	vec2 sd = vec2(54.0 - q.z, q.y);                 // cm do desenho (x da soleira para a frente, y)
	vec3 vd = normalize(vcam);
	vec3 nm = normalize(on);
	float lado = smoothstep(0.3, 0.6, abs(nm.x));    // face de lado: os veios da vista de lado valem
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	// ---- veios (calculados sempre: as derivadas precisam valer em todos os pixels) ----
	// o veio fica uns 4 mm para dentro do gelo: anda um pouco em relação à superfície quando a câmera mexe
	float kx = max(abs(vd.x), 0.4);
	vec2 xin = sd + vec2(vd.z, -vd.y) * (0.4 / kx);
	vec4 dd = texture(tex_d, vec2((xin.x + 1.0) / 100.0, (3.0 - xin.y) / 21.5));
	float dist = (1.0 - dd.r) * 0.4;                 // cm até o meio do veio
	float rc = 0.045 + 0.075 * dd.a;                 // raio do veio (cm): tronco grosso, pontas finas
	float aa = max(fwidth(dist), 0.003);
	float tem = step(0.004, dd.r) * lado;
	float core = (1.0 - smoothstep(rc - aa, rc + aa, dist)) * tem;
	float halo = exp(-max(dist - rc, 0.0) / 0.12) * (1.0 - smoothstep(0.28, 0.4, dist)) * tem;
	// água correndo: a fase do veio (G/B) anda com o tempo da soleira para o cano; duas ondas de passo diferente
	float sp = dd.g * 2.0 - 1.0;
	float cp = dd.b * 2.0 - 1.0;
	float t1 = TIME * 4.2;
	float w1 = sp * cos(t1) - cp * sin(t1);
	float w2 = sin(3.0 * atan(sp, cp) - TIME * 6.3 + 1.3);
	float fl = clamp(0.5 + 0.5 * (0.62 * w1 + 0.38 * w2), 0.0, 1.0);
	float agua = 0.42 + 1.1 * fl * fl * fl;

	// ---- gelo: facetas, trincas, geada (todas as texturas lidas antes dos ramos: derivadas certas) ----
	vec4 tf = texture(tex_t, UV * 0.55);
	vec4 tc = texture(tex_t, UV * 1.35 + vec2(0.31, 0.17));
	float nuvem = smoothstep(0.2, 0.85, texture(tex_t, UV * 0.21 + vec2(0.4, 0.7)).a);
	float g1 = texture(tex_t, UV * 3.1).a;
	vec4 dv = texture(tex_v, UV);
	vec4 dn = texture(tex_n, UV);
	// brilhinho da geada: cada grão acende quando a câmera passa pelo ângulo dele
	float tw = fract(g1 * 31.0 + dot(VIEW, vec3(2.3, 1.7, 3.1)) * 2.2);
	float spark = smoothstep(0.945, 0.985, tw) * smoothstep(0.5, 0.72, g1);

	vec3 alb;
	float rug;
	float met;
	vec3 emi = vec3(0.0);
	vec2 nmap = vec2(0.5);
	float cimav = clamp(nm.y, 0.0, 1.0);
	if (ice) {
		vec2 tilt = (tf.rg - 0.5) * 2.0;
		// gelo fundo (azul) com nuvens claras por dentro e geada por fora; em volta dos veios a geada derrete e o gelo fica
		// limpo e escuro (o veio aceso aparece fundo); trinca só em algumas células
		float limpo = clamp(halo * 1.5 + core, 0.0, 1.0);
		float trinca = tf.b * smoothstep(0.45, 0.7, tc.a);
		float geada = clamp(0.22 + COLOR.g * 1.5 + trinca * 0.55 + (1.0 - COLOR.b) * 0.6 + cimav * 0.3 + (nuvem - 0.5) * 0.8, 0.0, 1.0);
		geada *= 1.0 - limpo * 0.85;
		vec3 c = mix(FUNDO, MEIO, 0.18 + 0.55 * nuvem);
		c = mix(c, GEADA * 0.95, fres * 0.4);
		c = mix(c, GEADA, geada * 0.8);
		alb = mix(c, VEIO * 0.6, core);
		rug = mix(0.06, 0.62, geada);
		met = 0.0;
		nmap = 0.5 + tilt * 0.3 * (1.0 - geada * 0.6);
		// o gelo grosso brilha um pouco por dentro; os veios acendem com a água passando (tronco mais que galho)
		float forte = 0.4 + 0.6 * dd.a;
		emi += FUNDO * 0.25 * (1.0 - geada);
		emi += VEIO * (core * 1.35 + halo * 0.45) * agua * forte;
		emi += GEADA * spark * geada * 0.9;
	} else if (cris) {
		// cristal dos espinhos: vidro de gelo de corpo azul fundo, borda clara, aceso por dentro perto da base (oclusão)
		vec2 tilt = (tc.rg - 0.5) * 2.0;
		float base = 1.0 - COLOR.b;
		alb = mix(FUNDO * 1.4 + vec3(0.02, 0.08, 0.1), GEADA * 0.9, 0.12 + fres * 0.7);
		rug = 0.04 + tc.b * 0.12;
		met = 0.0;
		nmap = 0.5 + tilt * 0.12;
		emi += VEIO * (0.16 + base * 0.75 + fres * 0.35) * (0.8 + 0.2 * sin(TIME * 2.1 + q.z * 0.4));
		emi += GEADA * spark * 0.6;
	} else {
		// metal frio: cinza azulado com geada nos cantos, nas quinas e por cima (neve assentada) e um vidrado de gelo
		vec3 mc = COR[id] * clarear * 0.74 * (1.0 + (dv.r - 0.5) * 0.22);
		vec2 pr = PAR[id];
		float geada = clamp((1.0 - COLOR.b) * 1.05 + COLOR.g * 1.1 + cimav * 0.55 - 0.3 + (tc.a - 0.5) * 0.9, 0.0, 1.0);
		geada *= id == 6 || id == 7 || id == 10 || id == 11 ? 0.0 : 1.0;
		float vidro = smoothstep(0.55, 0.75, nuvem) * (1.0 - geada);
		alb = mix(mc, GEADA * 0.92, geada * 0.85);
		alb = mix(alb, alb * vec3(0.8, 0.95, 1.1), vidro);
		rug = mix(mix(pr.x, 0.08, vidro), 0.7, geada);
		met = mix(pr.y, 0.0, geada);
		nmap = mix(dn.rg, vec2(0.5) + (tc.rg - 0.5) * 0.3, geada);
		nmap = (nmap - 0.5) * 0.4 + 0.5;
		emi += GEADA * spark * geada * 1.1;
		if (id == 6) {
			alb = VEIO * 0.25;
			emi = VEIO * 1.3 * (0.85 + 0.15 * sin(TIME * 3.0));
		}
	}
	ALBEDO = alb;
	ROUGHNESS = clamp(rug, 0.03, 1.0);
	METALLIC = met;
	SPECULAR = 0.5;
	AO = COLOR.b;
	AO_LIGHT_AFFECT = 0.3;
	NORMAL_MAP = vec3(nmap, 1.0);
	EMISSION = emi * brilho;
}
