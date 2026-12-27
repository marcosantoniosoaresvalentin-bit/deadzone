// Mar: azul do jogo, levemente transparente, com ondinhas e brilho do sol.
// Níveis da qualidade gráfica (graficos.gd aplicar_agua troca para uma cópia com estes #define no começo):
//   sem nada (Baixa e Média): como sempre foi;
//   AGUA_ALTA (Alta para cima): 3ª camada de ondinhas, fina, e o reflexo do céu pelo ângulo (olhando rasante o mar
//     espelha o céu e fica fechado; olhando de cima é mais fundo e transparente);
//   AGUA_ULTRA (Ultra e Extrema): também a água rasa clara (turquesa) e a espuma na beira, pela distância até o que
//     está embaixo da água (textura de profundidade: medido, funciona no modo de compatibilidade).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform vec3 col = vec3(0.184, 0.435, 0.604);
#ifdef AGUA_ALTA
uniform vec3 ceu_cor = vec3(0.56, 0.7, 0.84);
#endif
#ifdef AGUA_ULTRA
uniform sampler2D prof : hint_depth_texture, filter_linear;
uniform vec3 raso = vec3(0.12, 0.55, 0.56);
#endif
varying vec3 wp;
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// ruído com a inclinação dele (x = valor, yz = derivada em x e em y): a normal das ondinhas sai da
// inclinação de 2 ruídos, em vez da diferença de 6 (era 24 senos por pixel no mar, que cobre a tela no avião)
vec3 nd(vec2 p){ vec2 i = floor(p), f = fract(p);
	vec2 u = f*f*(3.0-2.0*f), du = 6.0*f*(1.0-f);
	float a = h(i), b = h(i+vec2(1,0)), c = h(i+vec2(0,1)), d = h(i+vec2(1,1));
	float k = a - b - c + d;
	return vec3(a + (b-a)*u.x + (c-a)*u.y + k*u.x*u.y, du.x*((b-a) + k*u.y), du.y*((c-a) + k*u.x)); }
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 p = wp.xz * 0.12;
	float t = TIME * 0.35;
	// (a - b) * 0.35 com b a 0,07 de distância era -0,07 * 0,35 * inclinação; a 2ª camada (2,7x mais fina, metade da
	// altura) entra com 0,5 * 2,7
	vec2 g = nd(p + vec2(t, t * 0.7)).yz + 1.35 * nd(p * 2.7 - vec2(t, -t)).yz;
#ifdef AGUA_ALTA
	g += 0.9 * nd(p * 7.1 + vec2(t * 1.6, -t * 0.5)).yz;
#endif
	vec3 nw = normalize(vec3(-0.0245 * g.x, 1.0, -0.0245 * g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 0.12;
	METALLIC = 0.3;
	ALPHA = 0.82;
	// olhando rasante (perto do horizonte) a água quase só reflete: a cor própria some e ela fica fechada. Sem isto o
	// reflexo do céu + a cor + o sol somavam mais que o próprio céu e o mar do horizonte virava uma faixa clara (todos os
	// níveis; pelo ângulo e não pela distância, para valer tanto na praia quanto no alto do morro)
	float ras = 1.0 - smoothstep(0.02, 0.25, abs(normalize(CAMERA_POSITION_WORLD - wp).y));
#ifdef AGUA_ALTA
	// fresnel (de baixo d'água vale o mesmo: olhando reto para cima continua transparente)
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float fres = 0.04 + 0.96 * pow(1.0 - clamp(abs(dot(nw, V)), 0.0, 1.0), 5.0);
	ALBEDO = mix(col, ceu_cor, fres * 0.38);      // mais que isso o mar de longe ficava mais claro que o céu
	ALPHA = mix(0.78, 0.97, fres);
#endif
#ifdef AGUA_ULTRA
	// quanto de água há entre a superfície e o fundo, ao longo da visão (compatibilidade: profundidade 0..1 -> -1..1)
	float zc = texture(prof, SCREEN_UV).r;
	vec4 fv = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, zc) * 2.0 - 1.0, 1.0);
	float esp = max(-fv.z / fv.w - -VERTEX.z, 0.0);
	// de longe a profundidade perde precisão (fileiras de pontinhos no mar): água rasa e espuma só até ~90 m
	float perto = 1.0 - smoothstep(40.0, 90.0, -VERTEX.z);
	float rk = (1.0 - smoothstep(0.0, 3.5, esp)) * (1.0 - fres) * perto;
	ALBEDO = mix(ALBEDO, raso, rk * 0.8);
	ALPHA = mix(ALPHA, 0.6, rk);
	// espuma: faixa fina na beira, quebrada por um ruído que anda devagar
	float fo = nd(wp.xz * 0.7 + vec2(t * 0.9, -t * 0.4)).x * 0.6 + nd(wp.xz * 2.3 - vec2(t * 0.5, t)).x * 0.4;
	float espuma = (1.0 - smoothstep(0.05, 0.9, esp)) * smoothstep(0.3, 0.62, fo) * perto;
	ALBEDO = mix(ALBEDO, vec3(0.8, 0.84, 0.85), espuma * 0.85);  // mais clara estourava no sol
	ALPHA = mix(ALPHA, 0.95, espuma);
	ROUGHNESS = mix(ROUGHNESS, 0.75, espuma);
	METALLIC = mix(METALLIC, 0.0, espuma);
#endif
	ALBEDO *= 1.0 - 0.55 * ras;
	METALLIC = mix(METALLIC, 0.0, ras);
	ROUGHNESS = mix(ROUGHNESS, 0.22, ras);     // reflexo rasante um pouco mais fosco (como as ondinhas vistas de longe)
	ALPHA = mix(ALPHA, 1.0, ras);
}
