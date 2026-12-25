shader_type spatial;
// Tênis Pulso Neon (lendário): o tênis de cano alto (tools/make_tenis.py, cor "neon" + tools/build_tenis.gd) com luz
// própria. Cor, relevo e luz iguais ao coturno.gdshader; a folha aspereza/metal (_orm) leva a luz (o metal fica em zero):
//  R = o que acende (linhas de neon das peças com o halo em volta, ilhoses, emblemas e a faixa da sola);
//  B = posição ao longo do pé, do calcanhar (0) à ponta (1): até 0,45 no cabedal e nas peças (as linhas pulsam junto
//      com a onda); de 0,55 a 1 na faixa da sola, por onde uma onda de luz corre do calcanhar à ponta sem parar (a faixa
//      nunca apaga: parada, como no ícone, já brilha).
// Como na pele do personagem (assets/pele.gdshader): a tangente do relevo vem da pose de descanso (CUSTOM0/CUSTOM1) e
// gira junto com a normal animada, porque no modo compatibilidade o Godot não anima a tangente de malha com esqueleto.
// CUSTOM1.z = sinal da bitangente (o tênis do pé esquerdo é o espelho do direito).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_cor : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_relevo : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_orm : hint_roughness_g, filter_linear_mipmap, repeat_disable;
uniform vec3 cor_luz : source_color = vec3(1.0, 0.05, 0.5);    // linhas do cabedal (magenta)
uniform vec3 cor_faixa : source_color = vec3(0.45, 0.1, 1.0);  // faixa da sola parada (roxo)
uniform vec3 cor_onda : source_color = vec3(0.1, 0.9, 1.0);    // a onda (ciano)
uniform float forca = 2.4;          // linhas (no alto do pulso)
uniform float forca_faixa = 0.9;    // faixa da sola sem a onda
uniform float forca_onda = 2.6;     // cabeça da onda
uniform float vel_onda = 0.55;      // passadas da onda por segundo (calcanhar -> ponta)

varying vec3 n_malha;   // normal da malha, sem o relevo (para a luz de trás)

void vertex() {
	vec3 tb = CUSTOM0.xyz;                  // tangente em descanso
	vec3 nb = vec3(CUSTOM0.w, CUSTOM1.xy);  // normal em descanso
	vec3 n = normalize(NORMAL);             // normal já animada
	// menor rotação que leva a normal de descanso até a animada, aplicada à tangente
	float c = dot(nb, n);
	vec3 v = cross(nb, n);
	vec3 t = tb * c + cross(v, tb) + v * (dot(v, tb) / max(1.0 + c, 0.0001));
	t = normalize(t - n * dot(n, t));
	TANGENT = t;
	BINORMAL = cross(n, t) * (CUSTOM1.z < 0.0 ? -1.0 : 1.0);
}

void fragment() {
	vec3 orm = texture(tex_orm, UV).rgb;
	ALBEDO = texture(tex_cor, UV).rgb;
	ROUGHNESS = orm.g;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	n_malha = NORMAL;
	NORMAL_MAP = texture(tex_relevo, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	float sola = step(0.5, orm.b);
	float d = sola > 0.5 ? (orm.b - 0.55) / 0.45 : orm.b / 0.45;
	// p = 0 na cabeça da onda, que anda do calcanhar à ponta (vel_onda passadas por segundo)
	float p = fract(TIME * vel_onda - d);
	// linhas: pulsam entre 45% e 100% no mesmo ritmo, mais fortes onde a onda passa (sempre há um trecho no alto)
	float pulso = 0.725 + 0.275 * cos(6.2831853 * p);
	// onda da sola: cabeça forte com a frente curta e um rastro para trás, por cima da faixa roxa (que não apaga)
	float frente = exp((p - 1.0) * 60.0);
	float onda = max(exp(-p * 4.0), frente);
	float cabeca = max(exp(-p * 20.0), frente);
	vec3 linha = cor_luz * (forca * pulso);
	vec3 faixa = mix(cor_faixa * forca_faixa, cor_onda * forca_onda, onda) + vec3(0.12 * forca_onda * cabeca);
	EMISSION = orm.r * mix(linha, faixa, sola);
}

// A mesma luz da pele (difusa Burley + especular GGX): a luz que vem de trás da superfície da malha não acende o relevo.
void light() {
	float NdotL = min(dot(NORMAL, LIGHT), 1.0);
	float cNdotL = max(NdotL, 0.0);
	float cNdotV = max(dot(NORMAL, VIEW), 1e-4);
	vec3 H = normalize(VIEW + LIGHT);
	float cNdotH = clamp(dot(NORMAL, H), 0.0, 1.0);
	float cLdotH = clamp(dot(LIGHT, H), 0.0, 1.0);
	float r = ROUGHNESS;
	float fd90 = 2.0 * cLdotH * cLdotH * r - 0.5;
	float difusa = (1.0 / PI) * (1.0 + fd90 * pow(1.0 - cNdotV, 5.0)) * (1.0 + fd90 * pow(1.0 - cNdotL, 5.0)) * cNdotL;
	float a = r * r;
	float k = a / (1.0 - cNdotH * cNdotH + cNdotH * a * cNdotH * a);
	float D = k * k / PI;
	float G = 0.5 / mix(2.0 * cNdotL * cNdotV, cNdotL + cNdotV, a);
	vec3 f0 = mix(vec3(0.04), ALBEDO, METALLIC);
	vec3 F = f0 + (1.0 - f0) * pow(1.0 - cLdotH, 5.0);
	vec3 especular = cNdotL * D * G * F;
	float frente = smoothstep(-0.05, 0.2, dot(normalize(n_malha), LIGHT));
	DIFFUSE_LIGHT += LIGHT_COLOR * difusa * ATTENUATION * frente;
	SPECULAR_LIGHT += LIGHT_COLOR * especular * ATTENUATION * SPECULAR_AMOUNT * frente;
}
