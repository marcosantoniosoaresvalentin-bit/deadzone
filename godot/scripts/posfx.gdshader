shader_type canvas_item;
render_mode unshaded, blend_disabled;
// PÓS-PROCESSAMENTO dos gráficos Ultra e Extrema (scripts/posfx.gd). Um retângulo do tamanho da tela numa CanvasLayer
// que fica por cima só do 3D e por baixo de toda a interface: lê a imagem pronta do 3D (cópia da tela) e devolve
//  1. NITIDEZ ADAPTATIVA (5 amostras, do jeito do CAS): realça o detalhe fino onde o contraste é baixo e quase não
//     mexe nas bordas fortes nem no que já está perto do branco (não cria auréola, não estoura). Só a luz é realçada,
//     a cor fica (sem franja colorida nas bordas); o ruído miúdo (JPEG do fundo, pontilhado) fica de fora. Ajuda muito
//     com a resolução 3D reduzida;
//  2. CURVA DE CONTRASTE SUAVE (S) só na luz, aplicada como ganho (a cor não muda): meios-tons mais firmes sem cortar
//     o preto nem o branco; o ganho nunca passa o canal mais forte do branco (mar azul, camiseta vermelha e areia não
//     estouram) e perto do branco não clareia mais; abaixo do meio-tom a curva é mais fraca (a sombra continua à vista);
//  3. VIBRAÇÃO (saturação seletiva): satura o que tem pouca cor (capim, céu lavado, concreto, areia) e quase nada o
//     que já é forte (marcadores, sangue, roupas vivas, pele no pôr do sol);
//  4. VINHETA LEVE só nos cantos (o meio da tela, onde fica a mira, nunca escurece; o meio das laterais quase nada).
// No fim um ruído de meio tom (8 bits) contra os degraus no céu e na vinheta. Os valores padrão abaixo são os do Ultra.

uniform sampler2D tela : hint_screen_texture, filter_linear, repeat_disable;
uniform float nitidez : hint_range(0.0, 2.0) = 0.5;           // realce máximo do detalhe fino (0 = sem, 1 = dobra)
uniform float limiar : hint_range(0.0, 0.05) = 0.008;         // detalhe menor que isso não é realçado (ruído)
uniform float raio : hint_range(0.5, 2.0) = 1.0;              // distância das 4 amostras vizinhas (px da tela)
uniform float contraste : hint_range(0.0, 1.5) = 0.35;        // 0 = reto, 1 = curva S inteira (smoothstep)
uniform float contraste_sombra : hint_range(0.0, 1.0) = 0.2;  // quanto da curva vale abaixo do meio-tom (mais = preto esmagado)
uniform float vibracao : hint_range(0.0, 1.0) = 0.1;          // saturação a mais no que tem pouca cor
uniform float vinheta : hint_range(0.0, 0.5) = 0.08;          // quanto os cantos escurecem
uniform float vinheta_raio : hint_range(0.0, 1.0) = 0.6;      // onde a vinheta começa (0 = meio, 1 = canto)

const vec3 LUMA = vec3(0.299, 0.587, 0.114);

void fragment() {
	// (highp: no celular a precisão média não acerta o pixel vizinho nas telas largas)
	highp vec2 uv = SCREEN_UV;
	highp vec2 px = SCREEN_PIXEL_SIZE * raio;
	vec4 c = texture(tela, uv);
	vec3 e = c.rgb;
	float eL = dot(e, LUMA);
	float bL = dot(texture(tela, uv - vec2(0.0, px.y)).rgb, LUMA);
	float dL = dot(texture(tela, uv - vec2(px.x, 0.0)).rgb, LUMA);
	float fL = dot(texture(tela, uv + vec2(px.x, 0.0)).rgb, LUMA);
	float hL = dot(texture(tela, uv + vec2(0.0, px.y)).rgb, LUMA);
	float mn = min(eL, min(min(bL, dL), min(fL, hL)));
	float mx = max(eL, max(max(bL, dL), max(fL, hL)));
	// 1. CAS: quanto falta para o sinal bater no preto ou no branco, sobre o máximo da vizinhança. Borda forte (preto
	// junto de claro) ou quase branco = pouco realce; textura suave = realce cheio
	float amp = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, 0.0001), 0.0, 1.0));
	float det = eL - 0.25 * (bL + dL + fL + hL);                 // o pixel menos a média das 4 vizinhas
	det = sign(det) * max(abs(det) - limiar, 0.0);
	vec3 cor = clamp(e + amp * nitidez * det, 0.0, 1.0);
	// 2. curva S na luz em volta do meio-tom, como ganho; mais fraca nas sombras. Somada igual nos 3 canais (antes) o
	// canal mais forte estourava: o mar de longe ficava todo azul chapado e a camiseta vermelha sem dobras
	float l = max(dot(cor, LUMA), 0.0001);
	float s = l * (1.0 - l) * (2.0 * l - 1.0);
	float hi0 = max(cor.r, max(cor.g, cor.b));
	float dl = contraste * mix(contraste_sombra, 1.0, smoothstep(0.25, 0.6, l)) * s;
	dl *= 1.0 - smoothstep(0.8, 1.0, hi0) * step(0.0, dl);     // perto do branco não clareia mais
	cor *= clamp((l + dl) / l, 0.0, 1.0 / max(hi0, 0.0001));
	// 3. vibração: quanto menos cor (saturação do HSV), mais ganha
	float hi = max(cor.r, max(cor.g, cor.b));
	float lo = min(cor.r, min(cor.g, cor.b));
	float pouca = 1.0 - (hi - lo) / max(hi, 0.001);
	l = dot(cor, LUMA);
	cor = mix(vec3(l), cor, 1.0 + vibracao * pouca * pouca);
	cor /= max(1.0, max(cor.r, max(cor.g, cor.b)));              // saturar não estoura o canal mais forte
	// 4. vinheta: elipse do formato da tela (0 no meio, 1 nos cantos)
	float d = length(uv - 0.5) * 1.41421356;
	cor *= 1.0 - vinheta * smoothstep(vinheta_raio, 1.0, d);
	// ruído de meio tom (8 bits): sem degraus no degradê do céu e da vinheta
	float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	COLOR = vec4(clamp(cor + (n - 0.5) / 255.0, 0.0, 1.0), c.a);
}
