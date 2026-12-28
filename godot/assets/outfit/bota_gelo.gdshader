shader_type spatial;
// Bota Gelo Eterno (lendária): o coturno plataforma dela (coturno_plataforma_f.res) esculpido em gelo azul. Opaco (sem
// transparência, sem ler a tela nem a profundidade: nada de ordem de desenho no celular); a profundidade é de mentira:
//  - camada de dentro: as rachaduras são lidas de novo um pouco deslocadas na direção de quem olha (paralaxe), mais
//    borradas e mais fundas, então parecem entrar no gelo e andam por dentro quando a câmera ou o pé se mexem;
//  - "luz que atravessa": borda clara no contorno (fresnel), brilho azul de dentro onde se olha de frente para o gelo e a
//    luz que vem de trás da bota acende o gelo como se passasse por ele;
//  - rachaduras ciano que pulsam devagar (cada trecho no seu tempo), cristais de geada que cintilam e, de tempos em
//    tempos, uma onda de luz gelada que dá a volta na sola.
// Tudo preso ao tempo (nada pisca de um quadro para o outro). Cor, relevo e luz como no coturno.gdshader. Folha
// aspereza/metal (_orm), como no tenis_neon.gdshader (o metal fica em zero):
//  R = luz: até 0,5 = rachadura (o miolo vale 0,5); de 0,6 a 1 = cristal de geada que cintila (miolo da estrela);
//  G = aspereza;
//  B = até 0,45: fase do pulso das rachaduras e do cintilar (muda devagar pela bota; cada cristal tem a sua);
//      de 0,55 a 1: na sola, volta em torno da bota (0,55 no meio de trás, pelo lado de fora até a ponta e voltando
//      pelo de dentro até 1), por onde a onda corre.
// Como na pele do personagem (assets/pele.gdshader): a tangente do relevo vem da pose de descanso (CUSTOM0/CUSTOM1) e
// gira junto com a normal animada, porque no modo compatibilidade o Godot não anima a tangente de malha com esqueleto.
// CUSTOM1.z = sinal da bitangente (a bota do pé esquerdo é o espelho da direita).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_cor : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_relevo : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_orm : hint_roughness_g, filter_linear_mipmap, repeat_disable;
uniform vec3 cor_luz : source_color = vec3(0.3, 0.85, 1.0);    // rachaduras (ciano)
uniform float forca = 1.8;          // rachadura no alto do pulso
uniform vec3 cor_faixa : source_color = vec3(0.16, 0.42, 0.95); // gelo por dentro (azul fundo)
uniform float forca_faixa = 0.4;    // brilho de dentro e luz que atravessa
uniform vec3 cor_onda : source_color = vec3(0.4, 0.88, 1.0);   // onda da sola (ciano gelado)
uniform float forca_onda = 2.0;     // cabeça da onda
uniform float vel_onda = 0.15;      // ondas por segundo (uma a cada ~6,7 s; anda só no começo de cada volta)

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
	vec3 cor = texture(tex_cor, UV).rgb;
	vec2 nxy = texture(tex_relevo, UV).rg * 2.0 - 1.0;
	vec3 n = normalize(TANGENT * nxy.x + BINORMAL * nxy.y + NORMAL * sqrt(max(0.0, 1.0 - dot(nxy, nxy))));
	// camada de dentro: a folha vista "por baixo" da superfície (x da folha = tangente, y da folha = -bitangente)
	vec2 desl = vec2(dot(VIEW, TANGENT), -dot(VIEW, BINORMAL)) * 0.0055;
	float funda = min(texture(tex_orm, UV - desl, 1.5).r, 0.5) * 2.0;
	n_malha = NORMAL;
	NORMAL = n;
	ALBEDO = cor;
	ROUGHNESS = orm.g;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	float nv = clamp(dot(n, VIEW), 0.0, 1.0);
	float borda = 1.0 - nv;
	borda = borda * borda * borda;
	float sola = step(0.5, orm.b);
	float d = sola > 0.5 ? (orm.b - 0.55) * 2.2222 : orm.b * 2.2222;
	float liso = 1.0 - smoothstep(0.35, 0.6, orm.g);     // gelo liso (a geada e o cadarço quase não têm fundo)
	// pulso lento das rachaduras: cada trecho no seu tempo (fase em B), entre 45% e 100%
	float pulso = 0.725 + 0.275 * sin(TIME * 1.3 - d * 9.0);
	float racha = min(orm.r, 0.5) * 2.0;
	// geada: estrela pintada na folha que acende de vez em quando (fase em B)
	float ph = fract(TIME * (0.19 + 0.25 * d) + d * 5.77);
	float pisca = smoothstep(0.0, 1.0, 1.0 - abs(ph - 0.5) * 7.0);
	float estrela = smoothstep(0.6, 0.95, orm.r);
	// onda da sola: corre a volta inteira no começo de cada ciclo e some (fica escura até a próxima)
	float cab = fract(TIME * vel_onda) * 2.6 - 0.15;             // posição da cabeça (0..1 = uma volta)
	float atras = cab - d;
	float onda = atras > 0.0 ? exp(-atras * 13.0) : exp(atras * 60.0);
	onda *= sola * smoothstep(-0.15, 0.0, cab) * (1.0 - smoothstep(1.0, 1.25, cab));
	EMISSION = cor_luz * (racha * pulso * forca)
		+ cor_luz * (funda * (0.25 + 0.3 * pulso) * forca * 0.35 * liso)
		+ cor_faixa * (forca_faixa * liso * (0.12 + 0.38 * nv * nv))
		+ mix(cor_faixa, vec3(0.85, 0.97, 1.0), 0.5) * (borda * forca_faixa * 0.9)
		+ cor_onda * (onda * forca_onda)
		+ vec3(0.85, 0.95, 1.0) * (estrela * pisca * 2.4);
}

// A mesma luz da pele (difusa Burley + especular GGX): a luz que vem de trás da superfície da malha não acende o relevo.
// Mais a luz que atravessa o gelo: a luz que vem de trás da bota (contra quem olha) acende o azul de dentro.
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
	vec3 f0 = vec3(0.04);
	vec3 F = f0 + (1.0 - f0) * pow(1.0 - cLdotH, 5.0);
	vec3 especular = cNdotL * D * G * F;
	float frente = smoothstep(-0.05, 0.2, dot(normalize(n_malha), LIGHT));
	float atravessa = clamp(dot(VIEW, -LIGHT), 0.0, 1.0);
	atravessa *= atravessa;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (difusa * frente + atravessa * forca_faixa * (1.0 - 0.6 * frente));
	SPECULAR_LIGHT += LIGHT_COLOR * especular * ATTENUATION * SPECULAR_AMOUNT * frente;
}
