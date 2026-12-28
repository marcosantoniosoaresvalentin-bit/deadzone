// ÁGUIA DE FOGO (scripts/aguia_fogo.gd): a pele da águia com esqueleto (assets/pet/aguia_rig.glb) virada brasa. As
// texturas da águia de sempre dão o desenho das penas, o bico/pés (rugosidade do ORM) e o relevo; a máscara
// (assets/pet/aguia_fogo_mascara.png, tools/make_aguia_fogo.py) diz onde é ponta (e o degradê do bico), o desenho das
// penas sem o claro/escuro de cada ilha (G: traço da pena e sulco entre as penas; na cabeça e no papo, penas em
// escama), um ruído e o campo de distância dos olhos; os ossos (pesos da pele) dizem o que é cabeça/pescoço, asa/rabo e
// perna.
//  - penas: carvão neutro (quase cinza) com o desenho das penas; a brasa só nos veios entre as penas (lidos borrados:
//    veios mais grossos, que não serrilham) e nas bordas; acesa pousada também, pulsando em ondas do corpo para as
//    pontas (mais viva voando: `calor`; a batida forte da asa dá um pulso: `pulso`); pontas das asas e do rabo em brasa;
//  - contorno dourado fino (fresnel) na cabeça, no pescoço e na borda das asas: separa a silhueta de qualquer fundo;
//  - cabeça e pescoço (o branco da águia de sempre) em ouro com penas em escama (traço dourado-escuro, ponta clara),
//    brilhando da própria cor (pega pouca luz e nenhum brilho especular: as faces grandes não marcam facetas);
//  - bico dourado: base mais escura, uma faixa de brilho no alto e a ponta do gancho escura; olho: íris âmbar com
//    pupila escura, aro aceso e pálpebra escura em volta (bordas nítidas pelo campo de distância).
// A luz do lugar tinge pouco (light(): metade da cor da luz vira cinza; o ambiente entra pela metade): a luz de pôr do
// sol do saguão não deixa o carvão vermelho-marrom.
// O relevo usa a mesma conta da pele de sempre (aguia_pele.gdshader): normal refeita, espelhada para o lado da câmera e
// nunca rasante — sem isso as dobras e o avesso pegam a luz de trás e aparecem faixas claras nas penas.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_mascara : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float brilho = 1.0;      // força da brasa (emissão)
uniform float calor = 0.0;       // 0 pousada (brasa calma) .. 1 voando ou no gesto
uniform float pulso = 0.0;       // batida forte da asa (0..1, cai rápido)
uniform float saguao = 0.0;      // 1 = saguão/vestiário: veios mais acesos e contorno quente mais forte (chamar atenção)

varying float v_cab;             // cabeça e pescoço (pesos dos ossos)
varying float v_asa;             // asas e rabo
varying float v_perna;           // pernas e pés
varying float v_peito;           // peito (o tronco virado para a frente): penas com ponta dourada
varying float v_ny;              // a normal para cima (no modelo): a faixa de brilho no alto do bico
varying float v_rabo;            // rabo (o leque acende nas pontas, não inteiro)
varying float v_costas;          // costas (o tronco virado para cima): contorno quente no saguão

void vertex() {
	float cab = 0.0;
	float asa = 0.0;
	float perna = 0.0;
	float tronco = 0.0;
	float rabo = 0.0;
	for (int i = 0; i < 4; i++) {
		uint b = BONE_INDICES[i];
		float w = BONE_WEIGHTS[i];
		// ossos na ordem da pele: 2 neck1, 3 neck2, 4 head, 5..7 rabo, 8..15 asas, 16.. pernas
		cab += b == 4u ? w : (b == 3u ? w * 0.8 : (b == 2u ? w * 0.45 : 0.0));
		asa += (b >= 5u && b <= 15u) ? w : 0.0;
		perna += b >= 16u ? w : 0.0;
		tronco += b <= 1u ? w : 0.0;
		rabo += (b >= 5u && b <= 7u) ? w : 0.0;
	}
	v_cab = cab;
	v_asa = asa;
	v_perna = perna;
	// (a pele chega aqui já dobrada pelos ossos: NORMAL é a da pose, no espaço do modelo, com a frente em +x)
	vec3 nm = normalize(NORMAL);
	v_peito = tronco * smoothstep(0.1, 0.7, nm.x);
	v_ny = nm.y;
	v_rabo = rabo;
	v_costas = tronco * smoothstep(0.1, 0.7, nm.y);
}

void fragment() {
	vec3 alb = texture(tex_albedo, UV).rgb;
	vec3 alb_m = texture(tex_albedo, UV, 2.5).rgb;           // borrada: onde é branco (sem pontinhos pretos no papo)
	vec3 orm = texture(tex_orm, UV).rgb;
	vec4 mk = texture(tex_mascara, UV);
	float g_m = texture(tex_mascara, UV, 1.5).g;             // o desenho das penas borrado: veios mais grossos e menos
	float cab = smoothstep(0.35, 0.75, v_cab);
	float ponta = mk.r * (1.0 - cab);                        // (na cabeça o R é o degradê do bico)
	// no rabo só as pontas das penas acendem (o leque não vira um abajur chapado)
	ponta = mix(ponta, smoothstep(0.5, 1.0, ponta), v_rabo);
	float hp = clamp(mk.g * 2.0 - 1.0, -0.45, 0.45);         // desenho das penas: + traço da pena, - sulco
	float hpm = clamp(g_m * 2.0 - 1.0, -0.45, 0.45);
	float rs = mk.b;
	float od = mk.a;                                         // olho: 1 no centro -> 0 a 9 mm
	float lum = sqrt(dot(alb, vec3(0.3, 0.59, 0.11)));       // ~ em sRGB: penas marrons ~0,17, brancas ~0,9
	float lum_m = sqrt(dot(alb_m, vec3(0.3, 0.59, 0.11)));
	// penas brancas (cabeça e rabo da águia de sempre); a cabeça inteira é ouro (sem os pontinhos escuros da textura)
	float branco = max(smoothstep(0.4, 0.66, lum_m), smoothstep(0.8, 0.95, v_cab));
	float pele = smoothstep(0.86, 0.68, orm.g);              // bico e pés (no ORM menos ásperos que as penas)
	float bico = pele * smoothstep(0.5, 0.8, v_cab);
	float pe = pele * smoothstep(0.3, 0.6, v_perna) * (1.0 - bico);
	float ouro = branco * cab * (1.0 - bico);                // a cabeça e o pescoço (o branco da águia de sempre)
	// (só os sulcos mais fundos: menos veios, e borrados ficam mais grossos)
	float sulco = smoothstep(0.06, 0.22, -hpm);
	float traco = smoothstep(0.05, 0.22, hpm);
	float det = clamp(lum / 0.17, 0.6, 1.5);                 // claro/escuro do marrom (a textura de sempre)
	float t = TIME;

	// ---- cor das penas: carvão neutro (um tico frio: a luz quente não o deixa vermelho) com o desenho das penas
	vec3 carvao = vec3(0.034, 0.035, 0.039) * mix(0.8, 1.15, rs);
	vec3 base = carvao * det * (1.0 + 0.9 * hp);
	float kd = clamp(det - 0.4, 0.0, 1.0);
	base = mix(base, vec3(0.3, 0.035, 0.01) * mix(0.75, 1.15, kd) * (1.0 + 0.8 * hp), smoothstep(0.3, 0.7, ponta));
	base = mix(base, vec3(0.7, 0.28, 0.05) * mix(0.8, 1.05, kd) * (1.0 + 0.6 * hp), smoothstep(0.72, 1.0, ponta));
	// cabeça: ouro, mais fundo para o pescoço, com as penas em escama (traço dourado-escuro, ponta clara)
	// (no linear: o dourado vivo é bem saturado; escurecer um amarelo claro daria verde-oliva)
	vec3 c_ouro = mix(vec3(0.7, 0.19, 0.018), vec3(0.98, 0.48, 0.08), smoothstep(0.55, 0.98, v_cab));
	c_ouro *= clamp(0.92 + 0.4 * hp, 0.75, 1.12);
	c_ouro = mix(c_ouro, vec3(0.5, 0.16, 0.018), smoothstep(-0.15, -0.42, hp) * 0.85);  // traço fino dourado-escuro
	c_ouro = mix(c_ouro, vec3(1.0, 0.66, 0.22), smoothstep(0.08, 0.4, hp) * 0.55);      // ponta clara da escama
	base = mix(base, c_ouro * 0.42, ouro);
	// peito: as penas com a ponta dourada (o traço da pena acende)
	float dour = v_peito * traco * (1.0 - ouro) * (1.0 - pe);
	base = mix(base, vec3(0.42, 0.2, 0.05), dour * 0.4);
	// bico: base mais escura, dourado no meio, ponta do gancho escura
	float gb = mk.r;
	vec3 c_bico = mix(vec3(0.42, 0.15, 0.03), vec3(0.95, 0.62, 0.16), smoothstep(0.12, 0.42, gb));
	c_bico = mix(c_bico, vec3(0.3, 0.1, 0.02), smoothstep(0.62, 1.0, gb));
	c_bico *= mix(0.8, 1.05, smoothstep(0.35, 0.8, lum));
	base = mix(base, c_bico, bico);
	base = mix(base, vec3(0.13, 0.06, 0.024), pe);           // pés de bronze escuro
	// olho (bordas nítidas no campo de distância): pálpebra escura, íris âmbar, pupila escura
	float aa = max(fwidth(od), 0.01);
	float palp = smoothstep(0.38 - aa, 0.38 + aa, od);       // ~5,6 mm
	float iris = smoothstep(0.5 - aa, 0.5 + aa, od);         // ~4,5 mm
	float pupila = smoothstep(0.8 - aa, 0.8 + aa, od);       // ~1,8 mm
	base = mix(base, vec3(0.1, 0.035, 0.015), palp);
	base = mix(base, vec3(0.8, 0.42, 0.08) * (0.85 + 0.3 * smoothstep(0.5, 0.78, od)), iris);
	base = mix(base, vec3(0.012, 0.006, 0.005), pupila);
	ALBEDO = base;

	// ---- brasa (EMISSION)
	// nos veios entre as penas: acesa pousada também, em ondas que correm do corpo para as pontas
	float vel_onda = mix(0.22, 0.6, calor);
	float onda = 0.5 + 0.5 * sin(6.2832 * (ponta * 1.1 + rs * 0.7 - t * vel_onda));
	float trem = 0.85 + 0.15 * sin(t * (2.1 + 1.7 * calor) + rs * 9.0);
	float k_b = (0.6 + 0.55 * onda) * (1.0 + 0.9 * calor) * (0.65 + 0.9 * ponta) * trem + 0.7 * pulso;
	vec3 c_b = mix(vec3(1.0, 0.2, 0.02), vec3(1.0, 0.5, 0.1), smoothstep(0.25, 0.9, ponta));
	float fora = (1.0 - ouro) * (1.0 - bico) * (1.0 - pe) * (1.0 - palp);
	// (no peito, de frente, poucos veios: as penas do peito da textura são faixas e virariam listras)
	vec3 em = c_b * sulco * k_b * fora * 1.5 * (1.0 - 0.7 * v_peito) * mix(1.0, 1.4, saguao);
	// pontas das asas e do rabo
	// (voando, a borda acesa engrossa: as chamas da asa saem de uma borda de fogo contínua)
	em += vec3(1.0, 0.42, 0.07) * ponta * ponta * (0.3 + 0.2 * onda + 0.45 * pulso) * (1.0 + 0.6 * calor);
	// peito: as pontas douradas das penas brilham um pouco
	em += vec3(1.0, 0.55, 0.15) * dour * (0.1 + 0.06 * onda);
	// o carvão tem luz própria neutra (a cor dele não depende da luz do lugar; nunca preto chapado)
	em += vec3(0.03, 0.031, 0.034) * mix(0.8, 1.15, rs) * det * fora;
	// voando, o lado de baixo das asas e a barriga acendem pelo desenho das penas (borrado: manchas grandes de brasa,
	// sem pontilhado): vista de baixo ela é uma asa de fogo, não uma silhueta escura com chamas em cima
	float baixo = smoothstep(0.15, -0.75, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	em += vec3(1.0, 0.34, 0.05) * calor * baixo * (0.06 + 0.16 * traco + 0.2 * ponta) * (0.8 + 0.4 * onda) * fora * (1.0 - 0.6 * v_rabo);
	// cabeça incandescente (a ponta clara das escamas mais acesa) e bico com a faixa de brilho no alto
	float clara = smoothstep(0.05, 0.35, hp);
	em += c_ouro * ouro * (0.36 + 0.2 * clara) * (0.92 + 0.08 * sin(t * 1.7 + rs * 7.0));
	float banda = smoothstep(0.45, 0.85, v_ny) * (1.0 - smoothstep(0.7, 0.95, gb));
	em += vec3(1.0, 0.58, 0.15) * bico * (0.12 + 0.1 * smoothstep(0.12, 0.42, gb) * (1.0 - smoothstep(0.62, 1.0, gb)));
	em += vec3(1.0, 0.8, 0.42) * bico * banda * 0.45;
	// olho: a íris âmbar acesa, o aro dela mais forte, a pupila apagada
	float aro = iris * (1.0 - smoothstep(0.56 - aa, 0.56 + aa, od));
	em += vec3(1.0, 0.5, 0.08) * iris * (1.0 - pupila) * 0.55 + vec3(1.0, 0.78, 0.35) * aro * 0.9;
	// contorno dourado fino: cabeça e pescoço (mais claro) e as penas das asas e do rabo; no resto, laranja fraco
	float fr = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	float fr2 = fr * fr;
	float fr4 = fr2 * fr2;
	em += vec3(1.0, 0.74, 0.32) * fr4 * fr * cab * (1.0 - bico) * 1.6 * mix(1.0, 1.6, saguao);
	em += vec3(1.0, 0.45, 0.08) * fr4 * (cab * (1.0 - bico) + v_costas) * saguao * 0.9;
	em += vec3(1.0, 0.6, 0.16) * fr4 * v_asa * (1.0 + 0.4 * calor) * (1.0 - pe);
	em += vec3(1.0, 0.36, 0.06) * fr2 * fr * (0.08 + 0.2 * calor) * (1.0 - pe) * (1.0 - cab);
	EMISSION = em * brilho;

	// ---- superfície (penas foscas, o avesso sem brilho; cabeça e bico sem brilho especular: nada de facetas)
	ROUGHNESS = FRONT_FACING ? mix(orm.g, 0.95, cab) : 1.0;
	METALLIC = 0.0;
	SPECULAR = mix(0.2, 0.0, cab);
	AO = 0.55;                   // o ambiente (quente no saguão) entra pela metade
	AO_LIGHT_AFFECT = 0.0;
	vec2 nxy = texture(tex_normal, UV).xy * 2.0 - 1.0;
	nxy *= 1.0 - 0.85 * cab;     // na cabeça quase só a normal da malha (o relevo marcava as facetas do rosto)
	vec3 n = normalize(TANGENT * nxy.x + BINORMAL * nxy.y + NORMAL * sqrt(max(0.0, 1.0 - dot(nxy, nxy))));
	float nv = dot(n, VIEW);
	n = normalize(n - nv * VIEW + VIEW * max(abs(nv), 0.5));
	NORMAL = n;
}

// a luz do lugar tinge pouco: metade da cor dela vira cinza (o pôr do sol do saguão é bem laranja); só difusa (as
// penas são foscas e a cabeça não marca facetas com brilho)
void light() {
	float y = dot(LIGHT_COLOR, vec3(0.3, 0.59, 0.11));
	vec3 lc = mix(vec3(y), LIGHT_COLOR, 0.45);
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * lc / PI;
}
