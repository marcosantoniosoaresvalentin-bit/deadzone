// CHAMAS PRESAS NA ÁGUIA DE FOGO (scripts/aguia_fogo.gd monta a malha com assets/pet/aguia_fogo_chamas.json): cada
// chama é um quadrado com os quatro cantos no mesmo ponto da pele da águia. A malha tem a mesma pele da águia (ossos,
// pesos e a forma "dobrada"), então o ponto anda junto com a pena onde a chama nasce. Aqui o quadrado abre em volta da
// direção da chama e virado para a câmera: de nenhum ângulo vira tábua. Olhando bem na direção dela, a chama da asa
// dobrada vista de cima ou de lado vai ficando de pé na tela (subindo como fogo); voando (o vento a deita para trás)
// ela só encurta e alarga, como uma chama de verdade vista pela ponta (nunca espeto em pé). A juba e o rabo vistos pela
// ponta somem (de frente a juba fica escondida atrás da cabeça: nunca crista; o rabo nunca sobe); as da asa vistas de
// baixo encurtam e apagam um pouco (nunca uma serra de dentes iguais) e nenhuma chama fica pendurada para baixo.
// A direção mistura a do osso (NORMAL, que a pele gira junto: a juba deitada para trás e para baixo pela nuca e pelo
// pescoço, a borda das penas para trás e para fora), o "subir" do fogo, o vento do voo (voando, as chamas escorrem para
// trás) e um desvio sorteado por chama (nenhuma paralela à vizinha).
// Cores no espaço linear (o que sai na tela é mais claro): miolo dourado, corpo laranja, ponta vermelha; a juba tem a
// base dourado-clara e o vermelho só nas pontas.
// Desenho: língua de fogo com ruído subindo (miolo amarelo-claro embaixo, corpo laranja, ponta vermelha que se desfaz
// em fiapos). Mistura pré-multiplicada: no escuro soma luz e no fundo claro (o saguão) ainda aparece, porque tapa um
// pouco o que está atrás.
//  COLOR.r = fase (cada chama treme no seu tempo); COLOR.g = grupo / 4 (0 juba, 1 asa, 2 rabo, 3 costas);
//  COLOR.b = posição na borda (0 perto do corpo .. 1 na ponta); UV2 = largura e altura (unidades do modelo).
// FITA (fita = 1): o rastro de fogo do voo, uma faixa contínua atrás das pontas das asas e do rabo, aditiva (só soma
// luz: nunca tapa o fundo) e que some vista de quina ou com o caminho de pé (uma malha fixa;
// os pontos do caminho chegam em `pts`, no mundo: em cada fita o 1º é a ponta agora e os outros um anel com o caminho,
// w = o tempo em que o ponto foi guardado; `cabeca` diz onde o anel de cada fita começa e `agora` dá a idade).
// UV.x = índice do ponto em pts, UV.y = lado (-1/+1), UV2 = (índice na fita, último índice da fita), COLOR.r =
// semente, COLOR.g = largura (relativa), COLOR.b = fita / 4.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords, fog_disabled;

uniform sampler2D tex_ruido : filter_linear_mipmap, repeat_enable;
uniform float forca = 1.0;        // brilho geral (0 = apagada)
uniform float calor = 0.0;        // 0 pousada (calma) .. 1 voando ou no gesto
uniform float asas = 0.0;         // 0 asas dobradas .. 1 abertas
uniform vec3 vento = vec3(0.0);   // para onde o voo leva as chamas (mundo; comprimento 0..1,6, já no tamanho dela)
uniform float pulso = 0.0;        // lufada da batida da asa (0..1)
uniform float tapa = 0.8;         // quanto a borda da chama tapa o fundo (0 = só soma luz)
uniform float fita = 0.0;         // 1 = o rastro (fita)
uniform float largura_fita = 0.1; // largura da fita junto da asa (m)
uniform vec4 pts[30];             // pontos das fitas (mundo; w = tempo em que foi guardado)
uniform vec4 cabeca = vec4(0.0);  // onde começa o anel de cada fita (x, y, z = fitas 0, 1, 2)
uniform float agora = 0.0;        // o relógio de quem guardou os pontos (s)
uniform float vida_fita = 0.34;   // s que o caminho fica no ar
uniform float chao_fita = -1e6;   // altura do chão embaixo dela (partida): a fita some abaixo de ~1,5 m dele
uniform float saguao = 0.0;       // 1 = saguão/vestiário (pousada: juba e línguas do rabo maiores, para chamar atenção)

varying vec2 q;
varying float fase;
varying float tam;
varying float pela_ponta;         // 0 = vista de lado (inteira) .. ~0,8 = vista pela ponta (encurtada)
varying float v_some;             // 1 = inteira .. 0 = apagada (juba/rabo vistos pela ponta, asa vista de baixo, fita de quina)
varying float v_ouro;             // 1 = juba (base dourada, vermelho só na ponta)
varying float v_rabo;             // 1 = língua do rabo (ondula e treme mais, ponta fina)

// a vaga em pts do ponto j da fita que começa em b (0 = a ponta agora; 1.. = o caminho, do mais novo ao mais velho)
int vaga(int b, int j, int h, int L) {
	return j == 0 ? b : b + 1 + (h + j - 1) % L;
}

void vertex() {
	if (fita > 0.5) {
		int li = int(UV2.x + 0.5);
		int ln = max(int(UV2.y + 0.5), 1);
		int b = int(UV.x + 0.5) - li;
		int f = int(COLOR.b * 4.0 + 0.5);
		int h = int((f == 0 ? cabeca.x : (f == 1 ? cabeca.y : cabeca.z)) + 0.5);
		vec4 p = pts[vaga(b, li, h, ln)];
		vec4 pa = pts[vaga(b, max(li - 1, 0), h, ln)];
		vec4 pb = pts[vaga(b, min(li + 1, ln), h, ln)];
		vec3 tg = pa.xyz - pb.xyz;
		vec3 vd = normalize(CAMERA_POSITION_WORLD - p.xyz);
		vec3 lado = cross(tg, vd);
		float ll = length(lado);
		lado = ll > 1e-6 ? lado / ll : vec3(0.0);
		float idade = li == 0 ? 0.0 : clamp((agora - p.w) / vida_fita, 0.0, 1.0);
		// vista de quina (o caminho apontando para a câmera) a faixa vira um borrão: afina e some
		float lt = length(tg);
		v_some = lt > 1e-6 ? smoothstep(0.45, 0.85, ll / lt) : 0.0;
		// o caminho de pé (subindo ou descendo reto, como no Voo Real do saguão) não vira uma coluna de fogo
		v_some *= lt > 1e-6 ? 1.0 - smoothstep(0.6, 0.9, abs(tg.y) / lt) : 1.0;
		// perto do chão (abaixo de ~1,5 m) não tem fita
		v_some *= smoothstep(chao_fita + 1.2, chao_fita + 1.8, p.y);
		float larg = largura_fita * COLOR.g * (0.2 + 0.8 * smoothstep(0.0, 0.16, idade)) * pow(1.0 - idade, 0.7);
		larg *= 0.35 + 0.65 * v_some;
		VERTEX = p.xyz + lado * UV.y * larg;
		q = vec2(idade, UV.y * 0.5 + 0.5);
		fase = COLOR.r;
		tam = 1.0;
		pela_ponta = 0.0;
		v_ouro = 0.0;
		v_rabo = 0.0;
	} else {
		vec3 ancora = VERTEX;
		fase = COLOR.r;
		float g = COLOR.g;
		float a = COLOR.b;
		float esc = length(MODEL_MATRIX[0].xyz);
		vec3 eixo = normalize(NORMAL);
		float vv = length(vento);
		float k_tam;
		float k_osso;
		float k_sobe;
		float k_fica;             // quanto ela fica de pé quando aponta para a câmera
		float k_larg = 1.0;
		float k_vento = 1.1;
		float k_some = 0.0;           // juba e rabo: vistos pela ponta somem
		float k_baixo = 0.0;          // asas: vistas de baixo encurtam e apagam um pouco
		float y_min = -0.35;          // a direção nunca desce mais que isto (chama pendurada não existe)
		float y_max = 1.0;
		float rnd = fract(fase * 7.31);
		if (g < 0.125) {              // juba: colada na nuca, escorrendo para trás e para baixo; voando encurta (a cabeça aparece)
			k_tam = (1.0 - 0.35 * calor) * mix(1.0, 1.3, saguao * (1.0 - calor));
			k_osso = 1.0;
			k_sobe = 0.0;
			k_fica = 0.0;
			k_some = 1.0;
			k_vento = 0.8;
			y_max = 0.12;
		} else if (g < 0.375) {       // asas: menores dobradas (as de perto do corpo bem pequenas) e mais largas
			// abertas: as de perto do ombro mais curtas (de lado a cabeça não some no fogo), cada uma com altura própria
			k_tam = mix(0.12 + 0.3 * a * a, 1.15, asas) * (1.0 + 0.45 * calor * asas);
			k_tam *= mix(1.0, 0.65 + 0.35 * smoothstep(0.0, 0.35, a), asas) * (0.72 + 0.56 * rnd);
			k_baixo = 1.0;
			y_min = -0.3;
			k_osso = mix(0.8, 1.0, asas);
			// pousada (asa dobrada) as chamas deitam pela asa para trás, subindo pouco: as da ponta da asa (em cima do
			// rabo) não viram um tufo em pé
			k_sobe = mix(0.3, 0.35, asas) * (1.0 - 0.6 * calor);
			// voando, o vento deita a chama para trás: vista pela ponta (de trás ou de baixo) ela encurta e alarga,
			// não fica de pé como espinho
			k_fica = mix(0.3, 0.1, calor * asas);
			k_larg = mix(1.3, 1.0, asas);
			// o vento deita menos as da asa: cada uma guarda a sua inclinação (não ficam todas paralelas, como pente)
			k_vento = 0.5;
		} else if (g < 0.625) {       // rabo: línguas finas para trás ou um pouco para baixo (pousada mais curtas), nunca para cima
			k_tam = mix(0.6 * mix(1.0, 1.3, saguao), 0.7, calor);
			k_osso = 1.0;
			k_sobe = -0.12;
			k_fica = 0.0;
			k_some = 1.0;
			k_baixo = 1.0;            // vistas de baixo (a decolagem perto da câmera) não viram vassoura
			k_vento = 0.8;
			y_min = -0.25;
			y_max = 0.1;
		} else {                      // costas: só voando, baixas (de perto da câmera não viram um tapete laranja)
			k_tam = 0.55 * calor;
			k_osso = 0.6;
			k_sobe = 0.6;
			k_fica = 1.0;
		}
		// um desvio sorteado por chama (as da asa não ficam paralelas como dentes de pente)
		vec3 desvio = vec3(sin(fase * 41.0), 0.0, cos(fase * 41.0)) * (g >= 0.125 && g < 0.375 ? 0.28 : 0.08);
		vec3 dir = normalize(eixo * k_osso + vec3(0.0, k_sobe + 0.001, 0.0) + vento * k_vento + desvio);
		// nunca pendurada para baixo (nem a juba/o rabo subindo como crista)
		float lxz = length(dir.xz);
		float yy = clamp(dir.y, y_min, y_max);
		if (yy != dir.y && lxz > 1e-4) {
			dir = vec3(dir.x / lxz * sqrt(1.0 - yy * yy), yy, dir.z / lxz * sqrt(1.0 - yy * yy));
		}
		float tremor = 0.86 + 0.14 * sin(TIME * (6.0 + 3.0 * fase) + fase * 37.0) * sin(TIME * (2.3 + fase) + fase * 11.0);
		float h = UV2.y * esc * k_tam * tremor * (0.9 + 0.2 * rnd) * (1.0 + 0.5 * vv * calor + 0.3 * pulso);
		// as línguas do rabo tremem mais no comprimento (vivas, não canudos)
		bool e_rabo = g >= 0.375 && g < 0.625;
		h *= e_rabo ? 0.86 + 0.14 * sin(TIME * (5.0 + 2.0 * rnd) + fase * 23.0) : 1.0;
		float w = UV2.x * esc * k_tam * k_larg * (1.0 - 0.18 * min(vv, 1.0) * calor);
		vec3 vd = normalize(CAMERA_POSITION_WORLD - ancora);
		vec3 up = dir - vd * dot(dir, vd);
		float lu = length(up);
		float kf = smoothstep(0.15, 0.7, lu);
		// asa e rabo vistos de baixo (a câmera embaixo dela): mais curtos e mais fracos
		float de_baixo = k_baixo * smoothstep(-0.25, -0.7, vd.y);
		h *= 1.0 - 0.45 * de_baixo;
		v_some = mix(1.0, smoothstep(0.3, 0.72, lu), k_some) * (1.0 - 0.4 * de_baixo);
		// juba e rabo apontando para longe da câmera (de frente para ela, com a câmera do saguão no alto) subiriam na
		// tela atrás da cabeça: somem antes
		v_some *= 1.0 - k_some * smoothstep(-0.3, -0.7, dot(dir, vd));
		v_ouro = g < 0.125 ? 1.0 : 0.0;
		v_rabo = e_rabo ? 1.0 : 0.0;
		// apontando para a câmera (ou para longe dela): de cima ou de lado a chama da asa vai ficando de pé na tela; vista
		// de baixo (a câmera embaixo dela) e na juba só encurta e alarga
		vec3 sobe = vec3(0.0, 1.0, 0.0) - vd * vd.y;
		float ls = length(sobe);
		vec3 sobe_n = ls > 0.2 ? sobe / ls : INV_VIEW_MATRIX[1].xyz;
		float k_pe = k_fica * smoothstep(-0.45, -0.05, vd.y);
		vec3 upv = up + sobe_n * (1.0 - kf) * 0.75 * k_pe;
		float lv = length(upv);
		vec3 upn = lv > 0.03 ? upv / lv : sobe_n;
		vec3 lado = normalize(cross(upn, vd));
		// encurta como uma chama de verdade vista pela ponta (a juba sempre: deitada para trás, vista de frente ou de
		// trás quase some atrás da cabeça; a da asa voando, deitada pelo vento); a que fica de pé encurta menos
		float esco_fis = clamp(lu * 1.15, 0.28, 1.0);
		float esco = g < 0.125 ? clamp(lu * 1.15, 0.16, 1.0) : mix(esco_fis, mix(mix(0.45, 0.75, k_pe), 1.0, kf), k_fica);
		// encurtada, alarga e emenda nas vizinhas (uma borda de fogo, não uma fila de bolinhas)
		w *= 1.0 + 0.7 * (1.0 - kf) * (1.0 - k_pe);
		VERTEX = ancora + lado * (UV.x - 0.5) * w + upn * (UV.y - 0.12) * h * esco + vd * w * 0.3;
		q = UV;
		tam = k_tam;
		// apontando para longe da câmera ela estaria atrás da pena de onde nasce: quase some
		pela_ponta = clamp((1.0 - esco) * (1.0 + 0.9 * smoothstep(0.0, -0.6, dot(dir, vd))), 0.0, 1.0);
	}
}

void fragment() {
	if (tam < 0.03) {
		discard;
	}
	if (fita > 0.5) {
		// faixa de fogo: amarela junto da asa, laranja, vermelha e se desfazendo no fim; bordas lambendo
		float u = q.x;
		float v = q.y * 2.0 - 1.0;
		float tt = TIME * 1.6 + fase * 7.0;
		float n1 = texture(tex_ruido, vec2(u * 1.7 - tt * 0.55, v * 0.35 + fase * 3.1)).r;
		float n2 = texture(tex_ruido, vec2(u * 3.6 - tt * 1.15, v * 0.7 + fase * 1.7)).g;
		float tb = n1 * 0.6 + n2 * 0.4;
		float borda = 1.0 - smoothstep(0.3 + 0.4 * tb, 1.0, abs(v));
		float fim = 1.0 - smoothstep(0.4, 1.0, u + (tb - 0.5) * 0.55);
		// nasce suave na ponta da asa (sem borda reta) e some vista de quina
		float k = borda * fim * smoothstep(0.0, 0.1, u) * v_some * forca;
		// aditiva (ALPHA 0: só soma luz, nunca tapa o fundo, então nunca fica bege sobre o chão claro), no degradê
		// laranja -> vermelho -> transparente, sem nenhum tom claro
		float hh = clamp(u * 1.1 + abs(v) * 0.45 + (tb - 0.5) * 0.35, 0.0, 1.0);
		vec3 c = mix(vec3(1.0, 0.3, 0.02), vec3(0.75, 0.06, 0.004), smoothstep(0.1, 0.5, hh));
		c = mix(c, vec3(0.2, 0.008, 0.0), smoothstep(0.5, 0.95, hh));
		ALBEDO = c * k;
		ALPHA = 0.0;
	} else {
		float t = TIME * (0.9 + 0.5 * fase + 0.6 * calor) + fase * 10.0;
		float n1 = texture(tex_ruido, vec2(q.x * 0.7 + fase * 3.7, q.y * 0.55 - t * 0.42)).r;
		float n2 = texture(tex_ruido, vec2(q.x * 1.6 + fase * 1.3, q.y * 1.2 - t * 0.9)).g;
		float tb = n1 * 0.62 + n2 * 0.38;
		float y = q.y;
		// língua: redonda embaixo, afinando e balançando para cima (o balanço cresce com a altura)
		float sway = (tb - 0.5) * 0.6 * y * y + sin(t * 2.3 + y * 5.0 + fase * 6.0) * 0.05 * y;
		// línguas do rabo: ondulam como fita ao vento (não um risco reto)
		sway += v_rabo * sin(t * 3.1 + y * 7.0 + fase * 9.0) * 0.1 * y;
		float x = q.x - 0.5 - sway;
		float hw = 0.46 * sqrt(clamp((y + 0.03) / 0.28, 0.0, 1.0)) * pow(clamp(1.0 - y, 0.0, 1.0), mix(0.75, 1.3, v_rabo));
		float e = 1.0 - abs(x) / max(hw, 0.001);
		float I = e * (1.0 - 0.35 * y) + (tb - 0.5) * (0.3 + y);
		I = hw > 0.001 ? I : -1.0;
		// a ponta se desfaz em fiapos; o miolo amarelo-claro fica embaixo, perto da pena
		float some = 1.0 - smoothstep(0.5, 1.0, y + (tb - 0.5) * 0.6);
		// o pé da chama nasce suave na pena (sem um disco claro grudado nela) e o miolo mais claro fica um pouco acima
		float pe = smoothstep(0.0, 0.16, y);
		float corpo = smoothstep(0.0, 0.28, I) * some * smoothstep(0.03, 0.12, tam) * (0.35 + 0.65 * pe);
		float miolo = smoothstep(0.35, 0.9, I) * (1.0 - smoothstep(0.2, 0.75, y)) * pe;
		// vista pela ponta a chama encurtada não vira uma lâmpada: o miolo claro some, ela fica mais laranja e mais fraca
		miolo *= 1.0 - 0.85 * pela_ponta;
		float h = clamp(y * 1.1 + (1.0 - clamp(I, 0.0, 1.0)) * 0.45 + (tb - 0.5) * 0.3 + 0.3 * pela_ponta, 0.0, 1.0);
		// a juba: dourado-clara até perto da ponta, o vermelho só na ponta
		h = mix(h, h * h * 0.9, v_ouro);
		vec3 c = mix(vec3(1.0, 0.72, 0.26), vec3(1.0, 0.34, 0.03), smoothstep(0.05, 0.5, h));
		c = mix(c, vec3(0.62, 0.045, 0.009), smoothstep(0.5, 0.95, h));
		float k = corpo * forca * (1.0 - 0.55 * pela_ponta) * v_some;
		// línguas do rabo: o pé (junto da pena) fraco e alaranjado, a cor fica na ponta (o leque não acende inteiro)
		k *= mix(1.0, 0.3 + 0.7 * smoothstep(0.08, 0.5, y), v_rabo);
		miolo *= 1.0 - 0.8 * v_rabo;
		ALBEDO = c * (1.0 + 0.45 * miolo) * k;
		// pré-multiplicada: a cor soma; ALPHA = quanto tapa o fundo (o corpo e a borda tapam, o miolo quase só soma luz)
		ALPHA = clamp(k * tapa * (1.0 - 0.6 * miolo), 0.0, 1.0);
	}
}
