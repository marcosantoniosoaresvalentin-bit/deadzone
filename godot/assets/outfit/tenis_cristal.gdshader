shader_type spatial;
// Tênis Cristal Holográfico (lendário): o tênis plataforma dela (tenis_plataforma_f.res) feito de cristal facetado, opaco
// (sem transparência, sem ler a tela nem a profundidade: nada de ordem de desenho no celular). Cor, relevo e luz como no
// coturno.gdshader; o resto é luz própria barata, toda por pixel e presa ao tempo (nada pisca de um quadro para o outro):
//  - película fina (arco-íris que muda com o ângulo de quem olha): cada faceta do relevo vira para um lado, então cada uma
//    mostra uma cor, e a cor anda quando o pé ou a câmera se mexem. Tinge a cor, o reflexo das luzes e a borda;
//  - reflexo de arco-íris que corre devagar pela sola, do calcanhar à ponta (os dois lados juntos);
//  - brilhinhos que piscam (cada faceta no seu tempo) e um brilho de dentro fraquinho nas arestas das facetas.
// Folha aspereza/metal (_orm), como no tenis_neon.gdshader (o metal fica em zero):
//  R = luz: até 0,5 = brilho de dentro (arestas, miolo da sola; na sola é também onde o reflexo corre);
//      de 0,6 a 1 = brilhinho (miolo da estrela);
//  G = aspereza;
//  B = até 0,45: espessura da película de cada faceta (troca a cor e a hora do brilhinho);
//      de 0,55 a 1: na sola, posição do calcanhar (0,55) à ponta (1), por onde o reflexo corre.
// Como na pele do personagem (assets/pele.gdshader): a tangente do relevo vem da pose de descanso (CUSTOM0/CUSTOM1) e
// gira junto com a normal animada, porque no modo compatibilidade o Godot não anima a tangente de malha com esqueleto.
// CUSTOM1.z = sinal da bitangente (o tênis do pé esquerdo é o espelho do direito).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_cor : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_relevo : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_orm : hint_roughness_g, filter_linear_mipmap, repeat_disable;
uniform vec3 cor_luz : source_color = vec3(0.72, 0.6, 1.0);    // brilho de dentro (lilás)
uniform float forca = 1.0;          // força da película (cor na borda e no reflexo) e do brilho de dentro
uniform vec3 cor_faixa : source_color = vec3(1.0, 0.96, 1.0);  // brilhinhos
uniform float forca_faixa = 2.6;    // brilhinho no auge
uniform vec3 cor_onda : source_color = vec3(1.0, 1.0, 1.0);    // tinta do reflexo de arco-íris da sola (branco = puro)
uniform float forca_onda = 1.5;     // reflexo da sola no meio da faixa
uniform float vel_onda = 0.12;      // passadas do reflexo por segundo (calcanhar -> ponta)

varying vec3 n_malha;   // normal da malha, sem o relevo (para a luz de trás)
varying vec3 tinta;     // cor da película no reflexo das luzes
varying float brilho;   // 1 no cristal: lampejo largo das facetas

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

// arco-íris barato (matiz -> cor, sem seno): 0..1 dá a volta nas cores
vec3 matiz(float h) {
	return clamp(abs(fract(h + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	vec3 orm = texture(tex_orm, UV).rgb;
	vec3 cor = texture(tex_cor, UV).rgb;
	// relevo à mão (a mesma conta do NORMAL_MAP do Godot), porque a película precisa da normal de cada faceta
	vec2 nxy = texture(tex_relevo, UV).rg * 2.0 - 1.0;
	vec3 n = normalize(TANGENT * nxy.x + BINORMAL * nxy.y + NORMAL * sqrt(max(0.0, 1.0 - dot(nxy, nxy))));
	n_malha = NORMAL;
	NORMAL = n;
	float nv = clamp(dot(n, VIEW), 0.0, 1.0);
	float borda = 1.0 - nv;
	borda *= borda;
	float sola = step(0.5, orm.b);
	float d = sola > 0.5 ? (orm.b - 0.55) * 2.2222 : orm.b * 2.2222;   // espessura (0..1) ou posição na sola (0..1)
	// película fina: a cor gira com a inclinação de quem olha (cada faceta vira para um lado) e anda devagar
	vec3 arco = matiz(d * 0.5 + nv * 1.3 + TIME * 0.035);
	tinta = mix(vec3(1.0), arco, 0.75);
	ALBEDO = cor * mix(vec3(1.0), arco, 0.22);
	ROUGHNESS = orm.g;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	float cristal = 1.0 - smoothstep(0.3, 0.5, orm.g);   // cristal (liso) acende a película; tecido quase nada
	float luz = min(orm.r, 0.5) * 2.0;
	// reflexo da sola: faixa larga e macia que corre do calcanhar à ponta, com o arco-íris andando junto
	float p = fract(TIME * vel_onda - d * 0.85);
	float faixa = smoothstep(0.55, 1.0, 1.0 - abs(p - 0.5) * 2.0);
	vec3 onda = matiz(p * 2.0 + d * 0.6) * cor_onda * (forca_onda * faixa * luz * sola);
	// brilhinho: estrela pintada na folha que acende de vez em quando, cada faceta no seu tempo (fase pela espessura)
	float ph = fract(TIME * (0.21 + 0.27 * d) + d * 7.31);
	float pisca = smoothstep(0.0, 1.0, 1.0 - abs(ph - 0.5) * 7.0);
	float estrela = smoothstep(0.6, 0.95, orm.r);
	brilho = cristal;
	EMISSION = arco * (forca * cristal * (0.025 + 0.4 * borda))
		+ cor_luz * (forca * 0.2 * luz * (1.0 - sola * 0.5))
		+ onda
		+ cor_faixa * (forca_faixa * estrela * pisca);
}

// A mesma luz da pele (difusa Burley + especular GGX): a luz que vem de trás da superfície da malha não acende o relevo.
// O reflexo das luzes leva a cor da película, e o cristal ganha um lampejo largo por faceta.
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
	vec3 f0 = vec3(0.06);
	vec3 F = f0 + (1.0 - f0) * pow(1.0 - cLdotH, 5.0);
	// lampejo: um lobo largo a mais, só no cristal, que acende a faceta inteira quando ela vira para a luz
	float lampejo = cNdotH * cNdotH;
	lampejo *= lampejo;
	lampejo *= lampejo;
	vec3 especular = (cNdotL * D * G * F + vec3(0.35 * brilho * lampejo * lampejo * cNdotL)) * tinta;
	float frente = smoothstep(-0.05, 0.2, dot(normalize(n_malha), LIGHT));
	DIFFUSE_LIGHT += LIGHT_COLOR * difusa * ATTENUATION * frente;
	SPECULAR_LIGHT += LIGHT_COLOR * especular * ATTENUATION * SPECULAR_AMOUNT * frente;
}
