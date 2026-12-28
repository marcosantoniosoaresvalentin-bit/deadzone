## Roupas do personagem. A camiseta é feita a partir da própria pele do tronco e dos braços do boneco (mesmos ossos e pesos),
## afastada do corpo e um pouco mais solta na barriga e na barra, então dobra junto em qualquer animação sem atravessar.
## O pano balança de verdade: barra e mangas da camiseta, canelas da calça e barra da bermuda têm ossos de pano com mola,
## inércia e colisão no corpo (scripts/pano.gd, montado com os dados que vêm em cada malha pronta).
extends RefCounted

## Roupa de iniciante ("base": de todos, de graça, fora da loja e sempre no APK): é o que fica vestido quando não há
## outra peça em cima ou embaixo. Ninguém fica só de cueca: sem camiseta/calça/conjunto escolhido, peça que saiu do jogo
## ou ainda não baixada, outro jogador que mandou vazio (versão antiga) e os bots (DZChar.make já veste) ficam com elas.
const BASE_SHIRT := "camiseta_basica"
const BASE_PANTS := "bermuda_basica"
## a da personagem feminina: blusa de manga comprida e calça comprida (mesma cor e mesmo tecido das do masculino)
const BASE_SHIRT_F := "blusa_basica_f"
const BASE_PANTS_F := "calca_basica_f"
## só para as fotos dos ícones (tools/fotos_roupas.gd): tira a peça de verdade, sem pôr a de iniciante no lugar
const NU := "-"

## "price" = vendida na loja por dinheiro (fica em Game.profile.clothes); "set" = parte de um conjunto (não aparece sozinha).
## "g" = personagem em que a peça serve: "f" = feminina (malha feita no corpo dela, assets/outfit/malhas_f); sem "g" é do
## masculino. Camisa, calça, conjunto e calçado de um não vestem no outro (serve()); acessórios e mochilas servem nos dois.
## Parâmetros do pano: cor (linear), fr/br (área da estampa na frente/costas: centro x, topo z, tamanho em cm), faixa, sleeve, brilho,
## padrao + pesc (estampa corrida na camiseta inteira, repete a cada pesc cm; "cor" = a média dela, para o lado de dentro),
## manga (mangas de outra cor), recorte (true: arco no meio da barra de trás; sem ele a barra é reta), cintila (paetê, 0..1),
## cetim (brilho de cetim, 0..1), costura (padrão corrido no tronco: 1 = frente e costas enroladas no corpo com a emenda
## na lateral, sem o desenho em dobro nas quinas; sem = as projeções misturadas de sempre).
## "corte" (peças da personagem feminina) = sufixo da malha pronta (camiseta_<corte>.res, ver corte_cam): manga, barra,
## decote e ajuste saem dele (no lugar de sleeve e recorte); sem "corte" fica a malha de sempre (manga e recorte)
const SHIRTS := {
	# roupa de iniciante (BASE_SHIRT): não sai do corpo; sem outra camiseta fica esta
	"camiseta_basica": {"name": "Camiseta Básica", "desc": "Roupa de iniciante: camiseta lisa de algodão. Fica no corpo sempre que você não usa outra camiseta",
		"rar": "comum", "base": true, "cor": Color(0.56, 0.57, 0.58)},
	# roupa de iniciante da personagem feminina (BASE_SHIRT_F): blusa de manga comprida, mesma cor da camiseta básica
	"blusa_basica_f": {"name": "Blusa Básica", "desc": "Roupa de iniciante: blusa lisa de algodão de manga comprida. Fica no corpo sempre que você não usa outra blusa",
		"rar": "comum", "base": true, "g": "f", "cor": Color(0.56, 0.57, 0.58), "sleeve": 50.0},
	"camiseta_deadzone":{"name": "Camiseta Mira Mortal", "desc": "Preta, caveira na mira na frente e DEADZONE nas costas", "print": "res://assets/outfit/camiseta_estampa.png", "rar": "epico", "bp": "s1_cm_caveira"},
	"camiseta_zona_vermelha": {"name": "Camiseta Corte Rubro", "recorte": true, "desc": "Preta com faixa diagonal vermelha, DZ no peito e 00 nas costas",
		"print": "res://assets/outfit/zona_vermelha_estampa.png", "rar": "epico", "price": 1500,
		"faixa": Color(0.62, 0.04, 0.05, 4.5), "fr": Vector3(0.0, 143.0, 29.0), "br": Vector3(0.0, 150.0, 34.0)},
	"camiseta_coroa": {"name": "Camiseta Rei Partido", "desc": "Branca gelo, coroa no peito e a coroa partida REI DA ZONA nas costas",
		"print": "res://assets/outfit/coroa_estampa.png", "rar": "raro", "price": 1100, "cor": Color(0.8, 0.79, 0.75),
		"fr": Vector3(0.0, 147.0, 30.0), "br": Vector3(0.0, 151.0, 36.0)},
	# lote comum
	"camiseta_neblina": {"name": "Camiseta Neblina", "desc": "Cinza mescla, DZ pequeno no peito e DEAD ZONE nas costas",
		"print": "res://assets/outfit/neblina_estampa.png", "rar": "comum", "price": 700, "cor": Color(0.4, 0.41, 0.43),
		"fr": Vector3(0.0, 146.0, 29.0), "br": Vector3(0.0, 152.0, 34.0)},
	"camiseta_mare": {"name": "Camiseta Maré Alta", "desc": "Listrada azul-marinho e branco, escudo das ondas no peito e 17 nas costas",
		"print": "res://assets/outfit/mare_estampa.png", "rar": "comum", "price": 750, "cor": Color(0.06, 0.1, 0.22),
		"listras": Color(0.82, 0.82, 0.8, 2.6), "fr": Vector3(0.0, 147.0, 29.0), "br": Vector3(0.0, 150.0, 34.0)},
	"camiseta_tinta": {"name": "Camiseta Tinta Fresca", "desc": "Branca com respingos de tinta colorida na frente e um nas costas",
		"print": "res://assets/outfit/tinta_estampa.png", "rar": "comum", "price": 800, "cor": Color(0.84, 0.84, 0.82),
		"fr": Vector3(0.0, 147.0, 32.0), "br": Vector3(0.0, 152.0, 34.0)},
	# lote 2 comum (tools/make_roupas_lote2.py)
	"camiseta_spray_neon": {"name": "Camiseta Spray Neon", "recorte": true, "desc": "Preta, ZONA em letras gordas de grafite verde-limão escorrendo, coroa e respingos neon",
		"print": "res://assets/outfit/spray_neon_estampa.png", "rar": "comum", "price": 850,
		"fr": Vector3(0.0, 146.5, 31.0), "br": Vector3(0.0, 148.0, 30.0)},
	"camiseta_gato_espaco": {"name": "Camiseta Gato Astronauta", "desc": "Azul-marinho, gatinho laranja de capacete flutuando entre estrelas e um planeta",
		"print": "res://assets/outfit/gato_espaco_estampa.png", "rar": "comum", "price": 800, "cor": Color(0.012, 0.018, 0.076),
		"fr": Vector3(0.0, 146.0, 30.0), "br": Vector3(0.0, 148.0, 30.0)},
	"camiseta_por_do_sol": {"name": "Camiseta Verão Eterno", "desc": "Verde-mar, sol listrado de pôr do sol entre dois coqueiros e VERÃO ETERNO",
		"print": "res://assets/outfit/por_do_sol_estampa.png", "rar": "comum", "price": 750, "cor": Color(0.051, 0.305, 0.305),
		"fr": Vector3(0.0, 146.0, 30.0), "br": Vector3(0.0, 148.0, 30.0)},
	"camiseta_pizza": {"name": "Camiseta Pizza Voadora", "desc": "Azul-céu, fatia de pizza com asas e queijo derretendo",
		"print": "res://assets/outfit/pizza_estampa.png", "rar": "comum", "price": 750, "cor": Color(0.223, 0.515, 0.871),
		"fr": Vector3(0.0, 146.0, 30.0), "br": Vector3(0.0, 148.0, 30.0)},
	"camiseta_dino": {"name": "Camiseta Dino Skatista", "desc": "Laranja, dinossauro de boné virado andando de skate",
		"print": "res://assets/outfit/dino_estampa.png", "rar": "comum", "price": 800, "cor": Color(0.913, 0.262, 0.021),
		"fr": Vector3(0.0, 146.0, 30.0), "br": Vector3(0.0, 148.0, 30.0)},
	"camiseta_raio": {"name": "Camiseta Raio", "desc": "Grafite, raio amarelo enorme soltando faíscas",
		"print": "res://assets/outfit/raio_estampa.png", "rar": "comum", "price": 700, "cor": Color(0.16, 0.165, 0.19),
		"fr": Vector3(0.0, 146.0, 30.0), "br": Vector3(0.0, 148.0, 30.0)},
	"camiseta_olho": {"name": "Camiseta Olho que Pinga", "desc": "Branca, olho roxo de grafite com névoa verde e tinta escorrendo",
		"print": "res://assets/outfit/olho_estampa.png", "rar": "comum", "price": 800, "cor": Color(0.776, 0.776, 0.745),
		"fr": Vector3(0.0, 146.0, 30.0), "br": Vector3(0.0, 148.0, 30.0)},
	"camiseta_k7": {"name": "Camiseta Fita K7", "desc": "Vinho, fita cassete MIXTAPE com a fita solta e LADO B nas costas",
		"print": "res://assets/outfit/k7_estampa.png", "rar": "comum", "price": 750, "cor": Color(0.262, 0.018, 0.042),
		"fr": Vector3(0.0, 146.0, 30.0), "br": Vector3(0.0, 148.0, 30.0)},
	"camiseta_bora": {"name": "Camiseta Bora!", "desc": "Turquesa de mangas amarelas, balão de fala BORA! com estrelas",
		"print": "res://assets/outfit/bora_estampa.png", "rar": "comum", "price": 700, "cor": Color(0.021, 0.515, 0.515),
		"manga": Color(0.956, 0.617, 0.021), "fr": Vector3(0.0, 146.0, 30.0)},
	"camiseta_pichada": {"name": "Camiseta Muro Pichado", "desc": "Inteira pichada: letras, assinaturas, respingos e rabiscos coloridos",
		"rar": "comum", "price": 900, "padrao": "res://assets/outfit/padrao_pichado.png", "pesc": 55.0, "cor": Color(0.743, 0.673, 0.621)},
	"camiseta_tiedye": {"name": "Camiseta Tie-Dye Doce", "desc": "Tingida à mão nas cores do arco-íris, com veias brancas das amarrações",
		"rar": "comum", "price": 850, "padrao": "res://assets/outfit/padrao_tiedye.png", "pesc": 45.0, "cor": Color(0.654, 0.487, 0.42)},
	"camiseta_xadrez": {"name": "Camisa Xadrez Lenhador", "desc": "Manga comprida, flanela xadrez vermelha e preta",
		"rar": "comum", "price": 900, "padrao": "res://assets/outfit/padrao_xadrez.png", "pesc": 16.0, "cor": Color(0.176, 0.007, 0.01), "sleeve": 51.0},
	"camiseta_camo_rosa": {"name": "Camiseta Camuflada Chiclete", "desc": "Camuflado rosa-chiclete, lilás e roxo",
		"rar": "comum", "price": 850, "padrao": "res://assets/outfit/padrao_camo_rosa.png", "pesc": 40.0, "cor": Color(0.642, 0.207, 0.489)},
	# lote 3 (estampas e tecidos: tools/make_roupas_lote3.py; as lendárias são desenhadas no próprio shader)
	"camiseta_marinheiro": {"name": "Camiseta Marinheiro", "desc": "Branca com gola de marinheiro azul-marinho de frisos brancos, lenço vermelho com nó na frente e estrelas na gola das costas",
		"print": "res://assets/outfit/marinheiro_estampa.png", "rar": "comum", "price": 800, "cor": Color(0.8, 0.8, 0.77),
		"fr": Vector3(0.0, 158.0, 56.0), "br": Vector3(0.0, 151.0, 40.0)},
	"camiseta_tigre_bordado": {"name": "Camiseta Tigre Bordado", "desc": "Preta com a cabeça de um tigre bordada em linha dourada, creme e preta: grande nas costas e pequena no peito",
		"print": "res://assets/outfit/tigre_estampa.png", "rar": "raro", "price": 1300, "cor": Color(0.016, 0.016, 0.019),
		"fr": Vector3(0.0, 150.0, 50.0), "br": Vector3(0.0, 150.0, 40.0), "icone_costas": true},
	"camiseta_batida_neon": {"name": "Camiseta Batida Neon", "desc": "Lendária: preta com tubos de neon que acendem no ritmo da batida, equalizador na frente, alto-falante soltando ondas de som nas costas e anéis nas mangas",
		"rar": "lendario", "dz": 800, "cor": Color(0.012, 0.012, 0.015), "shader": "res://assets/outfit/camiseta_neon.gdshader"},
	"oficina_top": {"name": "Oficina", "desc": "", "rar": "comum", "set": "conjunto_oficina", "sleeve": 51.0,
		"padrao": "res://assets/outfit/tecido_oficina.png", "pesc": 45.0, "cor": Color(0.022, 0.048, 0.146),
		"print": "res://assets/outfit/oficina_estampa.png", "fr": Vector3(0.0, 152.0, 60.0), "br": Vector3(0.0, 152.0, 54.0)},
	"arte_rua_top": {"name": "Arte de Rua", "desc": "", "rar": "raro", "set": "conjunto_arte_rua", "sleeve": 51.0,
		"padrao": "res://assets/outfit/tecido_arte_rua.png", "pesc": 50.0, "cor": Color(0.124, 0.168, 0.275),
		"print": "res://assets/outfit/arte_rua_estampa.png", "fr": Vector3(0.0, 152.0, 60.0), "br": Vector3(0.0, 153.0, 56.0)},
	"supernova_top": {"name": "Supernova", "desc": "", "rar": "lendario", "set": "conjunto_supernova", "sleeve": 51.0,
		"shader": "res://assets/outfit/supernova.gdshader"},
	# personagem feminina (malhas em assets/outfit/malhas_f, corte = sufixo da malha pronta: camiseta_<corte>.res)
	"cropped_morangos_f": {"name": "Cropped Morangos",
		"desc": "Cropped justinho de manga curta, rosa-claro com morangos vermelhos espalhados e florzinhas brancas",
		"padrao": "res://assets/outfit/cropped_morangos_f_padrao.png", "pesc": 37.699, "cor": Color(0.7004, 0.5478, 0.5766), "costura": 1.0, "rar": "comum",
		"price": 750, "g": "f", "corte": "19_b118_j"},
	"cropped_canelado_lilas_f": {"name": "Cropped Canelado Lilás", "desc": "Cropped de manga comprida em tricô canelado lilás, justinho no corpo",
		"padrao": "res://assets/outfit/cropped_canelado_lilas_f_padrao.png", "pesc": 18.85, "cor": Color(0.534, 0.4379, 0.6301), "costura": 1.0,
		"rar": "comum", "price": 800, "g": "f", "corte": "50_b120_j"},
	"cropped_vichy_cereja_f": {"name": "Cropped Vichy Cereja", "desc": "Cropped regata de decote redondo em xadrez vichy vermelho-cereja e branco",
		"padrao": "res://assets/outfit/cropped_vichy_cereja_f_padrao.png", "pesc": 43.2, "cor": Color(0.6343, 0.3963, 0.4274), "costura": 1.0,
		"rar": "comum", "price": 750, "g": "f", "corte": "0_b118_gu145_j"},
	"blusa_esportiva_turquesa_f": {"name": "Blusa Esportiva Turquesa",
		"desc": "Blusa esportiva justa turquesa de tecido furadinho com recortes laterais brancos",
		"padrao": "res://assets/outfit/blusa_esportiva_turquesa_f_padrao.png", "pesc": 150.0, "cor": Color(0.0045, 0.3027, 0.2637),
		"print": "res://assets/outfit/blusa_esportiva_turquesa_f_estampa.png", "fr": Vector3(0.0, 157.0, 66.0), "br": Vector3(0.0, 157.0, 66.0),
		"rar": "comum", "price": 700, "g": "f", "corte": "9_gu140_j"},
	"regata_listras_coral_f": {"name": "Regata Listras Coral", "desc": "Regata de decote redondo com listrinhas finas coral e creme",
		"cor": Color(0.7141, 0.6951, 0.6492), "listras": Color(0.6924, 0.3517, 0.2976, 0.75), "rar": "comum", "price": 700, "g": "f", "corte": "0_gu143"},
	"regata_folhagem_f": {"name": "Regata Folhagem Tropical",
		"desc": "Regata soltinha de decote V com folhas grandes de costela-de-adão e bananeira em verde sobre creme",
		"padrao": "res://assets/outfit/regata_folhagem_f_padrao.png", "pesc": 52.0, "cor": Color(0.389, 0.5121, 0.4086), "costura": 1.0, "rar": "comum",
		"price": 800, "g": "f", "corte": "0_b90_gv139_x"},
	"baby_look_borboletas_f": {"name": "Baby Look Borboletas",
		"desc": "Baby look preta justinha com borboletas neon rosa, azul e amarelo voando no peito e nas costas",
		"print": "res://assets/outfit/baby_look_borboletas_f_estampa.png", "fr": Vector3(0.0, 152.0, 30.0), "br": Vector3(0.0, 152.0, 38.0),
		"cor": Color(0.03, 0.03, 0.034), "rar": "comum", "price": 850, "g": "f", "corte": "15_b98_j"},
	"camiseta_fases_lua_f": {"name": "Camiseta Fases da Lua",
		"desc": "Camiseta oversized preta com as fases da lua prateadas na frente e um céu estrelado nas costas",
		"print": "res://assets/outfit/camiseta_fases_lua_f_estampa.png", "fr": Vector3(0.0, 152.0, 30.0), "br": Vector3(0.0, 152.0, 34.0),
		"cor": Color(0.03, 0.03, 0.034), "rar": "comum", "price": 850, "g": "f", "corte": "28_b86_x"},
	"blusa_poa_marinho_f": {"name": "Blusa Poá Marinho", "desc": "Blusa de decote V e manga três-quartos azul-marinho com bolinhas brancas",
		"padrao": "res://assets/outfit/blusa_poa_marinho_f_padrao.png", "pesc": 12.5664, "cor": Color(0.1124, 0.122, 0.1688), "costura": 1.0, "rar": "comum",
		"price": 800, "g": "f", "corte": "40_gv141"},
	"blusa_trico_creme_f": {"name": "Blusa Gola Alta Tricô", "desc": "Blusa de gola alta em tricô trançado cor de creme, quentinha e justa no corpo",
		"padrao": "res://assets/outfit/blusa_trico_creme_f_padrao.png", "pesc": 18.8496, "cor": Color(0.3968, 0.3538, 0.2738), "costura": 1.0,
		"rar": "comum", "price": 900, "g": "f", "corte": "50_ga5_j"},
	"blusa_hibisco_f": {"name": "Blusa Hibisco", "desc": "Blusa de decote quadrado com hibiscos vermelhos e folhas verdes sobre fundo creme",
		"padrao": "res://assets/outfit/blusa_hibisco_f_padrao.png", "pesc": 37.6991, "cor": Color(0.3673, 0.2713, 0.2099), "costura": 1.0, "rar": "comum",
		"price": 750, "g": "f", "corte": "19_gq141"},
	"bata_bordada_f": {"name": "Bata Bordada", "desc": "Bata branca de manga três-quartos com bordado colorido de flores em volta do decote",
		"print": "res://assets/outfit/bata_bordada_f_estampa.png", "fr": Vector3(0.0, 157.0, 30.0), "br": Vector3(0.0, 157.0, 30.0),
		"cor": Color(0.9047, 0.8879, 0.8388), "rar": "comum", "price": 900, "g": "f", "corte": "40_gu143"},
	"blusa_joaninhas_f": {"name": "Blusa Joaninhas", "desc": "Blusinha de manguinha verde-menta com joaninhas e trevos espalhados",
		"padrao": "res://assets/outfit/blusa_joaninhas_f_padrao.png", "pesc": 37.699, "cor": Color(0.4807, 0.624, 0.5528), "costura": 1.0, "rar": "comum",
		"price": 700, "g": "f", "corte": "7_b100"},
	"tunica_ondas_retro_f": {"name": "Túnica Ondas Retrô", "desc": "Túnica longa e soltinha com ondas e sol em laranja, mostarda e azul no estilo retrô",
		"padrao": "res://assets/outfit/tunica_ondas_retro_f_padrao.png", "pesc": 37.6991, "cor": Color(0.3991, 0.2857, 0.2), "costura": 1.0, "rar": "comum",
		"price": 800, "g": "f", "corte": "50_b84_gv141_x"},
	"blusa_coracoes_pixel_f": {"name": "Blusa Corações Pixel", "desc": "Blusa soltinha branca com corações de pixel vermelhos, rosas e roxos",
		"padrao": "res://assets/outfit/blusa_coracoes_pixel_f_padrao.png", "pesc": 37.6991, "cor": Color(0.4575, 0.3805, 0.4062), "costura": 1.0,
		"rar": "comum", "price": 750, "g": "f", "corte": "19_b96_x"},
	"blusa_margaridas_f": {"name": "Blusa Margaridas", "desc": "Blusa de meia manga amarelo-manteiga com margaridas brancas de miolo dourado",
		"padrao": "res://assets/outfit/blusa_margaridas_f_padrao.png", "pesc": 18.8496, "cor": Color(0.5091, 0.4261, 0.2452), "costura": 1.0, "rar": "comum",
		"price": 800, "g": "f", "corte": "28_gu146"},
	"moletom_cropped_nuvem_f": {"name": "Moletom Cropped Nuvem", "desc": "Moletom cropped azul-céu com nuvens brancas fofinhas e punhos canelados",
		"padrao": "res://assets/outfit/moletom_cropped_nuvem_f_padrao.png", "pesc": 96.0, "cor": Color(0.2012, 0.4107, 0.7688), "rar": "comum", "price": 850,
		"g": "f", "corte": "50_b116_x"},
	"blusa_cetim_vinho_f": {"name": "Blusa Cetim Vinho", "desc": "Blusa de cetim vinho com brilho suave, decote V profundo e bordado dourado nas costas",
		"cor": Color(0.305, 0.0091, 0.0395), "print": "res://assets/outfit/blusa_cetim_vinho_f_estampa.png", "fr": Vector3(0.0, 152.0, 17.0),
		"br": Vector3(0.0, 151.0, 42.0), "cetim": 0.8, "rar": "raro", "price": 1100, "g": "f", "corte": "40_b104_gv137"},
	"cropped_paete_prata_f": {"name": "Cropped Paetê Prata", "desc": "Cropped de decote quadrado todo de paetês prateados que brilham a cada movimento",
		"padrao": "res://assets/outfit/cropped_paete_prata_f_padrao.png", "pesc": 45.4545, "cor": Color(0.4853, 0.502, 0.5421), "cintila": 0.6,
		"rar": "raro", "price": 1300, "g": "f", "corte": "19_b119_gq141"},
	"top_tatico_esmeralda_f": {"name": "Top Tático Esmeralda",
		"desc": "Top tático verde-esmeralda com tiras cruzadas, fivelas metálicas, emblema DZ no peito e mira nas costas",
		"print": "res://assets/outfit/top_tatico_esmeralda_f_estampa.png", "fr": Vector3(0.0, 154.0, 30.0), "br": Vector3(0.0, 152.0, 30.0),
		"cor": Color(0.0006, 0.1221, 0.0545), "brilho": 0.9, "padrao": "res://assets/outfit/top_tatico_esmeralda_f_padrao.png", "pesc": 6.4, "costura": 1.0,
		"rar": "epico", "price": 1500, "g": "f", "corte": "0_b124_gu140_j"},
	"regata_caveira_florida_f": {"name": "Regata Caveira Florida",
		"desc": "Regata alongada preta com uma caveira cercada de rosas vermelhas no peito e DEADZONE nas costas",
		"print": "res://assets/outfit/regata_caveira_florida_f_estampa.png", "fr": Vector3(0.0, 150.0, 30.0), "br": Vector3(0.0, 152.0, 32.0),
		"cor": Color(0.03, 0.03, 0.034), "rar": "epico", "bp": "s1_cm_caveira", "g": "f", "corte": "0_b88_gv142"},
	"blusa_aurora_boreal_f": {"name": "Blusa Aurora Boreal",
		"desc": "Lendária: noite estrelada onde faixas de aurora verde, azul e rosa dançam pelo pano e estrelinhas piscam",
		"shader": "res://assets/outfit/aurora.gdshader", "cor": Color(0.012, 0.022, 0.075), "rar": "lendario", "dz": 800, "g": "f",
		"corte": "19_b113_gv140_x"},
	# personagem feminina: partes de cima dos conjuntos
	"macaquinho_jeans_top_f": {"name": "Macaquinho Jeans", "desc": "", "rar": "comum", "set": "conjunto_macaquinho_jeans_f",
		"print": "res://assets/outfit/macaquinho_jeans_top_f_estampa.png", "fr": Vector3(0.0, 146.0, 40.0), "br": Vector3(0.0, 146.0, 40.0),
		"padrao": "res://assets/outfit/tecido_conjunto_macaquinho_jeans_f.png", "pesc": 108.0, "cor": Color(0.1887, 0.2839, 0.4785), "costura": 1.0,
		"g": "f", "corte": "7_b112_gq141"},
	"macacao_noite_top_f": {"name": "Macacão Noite Dourada", "desc": "", "rar": "raro", "set": "conjunto_macacao_noite_f",
		"print": "res://assets/outfit/macacao_noite_top_f_estampa.png", "fr": Vector3(0.0, 146.0, 40.0), "br": Vector3(0.0, 146.0, 40.0),
		"padrao": "res://assets/outfit/tecido_conjunto_macacao_noite_f.png", "pesc": 108.0, "cor": Color(0.0148, 0.0099, 0.0069), "cetim": 0.76,
		# sem "costura": o cinto dourado do tecido (z 112-114,6) foi desenhado nas projeções de frente/costas e de lado (as
		# mesmas da calça); enrolado no tronco ele só aparecia na frente e numa ponta da lateral, e nas costas sumia
		"g": "f", "corte": "0_b112_gv141"},
	"sereia_top_f": {"name": "Sereia Abissal", "desc": "", "rar": "lendario", "set": "conjunto_sereia_abissal_f",
		"shader": "res://assets/outfit/sereia_top.gdshader", "cor": Color(0.006, 0.009, 0.03), "g": "f", "corte": "19_b82_gu143"},
}
## conjuntos: uma peça só com parte de cima e de baixo; vestido, ocupa a camisa e a calça (não dá para separar)
const SETS := {
	"conjunto_oficina": {"name": "Conjunto Oficina", "desc": "Macacão azul de mecânico: zíper na frente, bolso com caneta, emblema da oficina bordado, joelhos reforçados e manchas de graxa",
		"rar": "comum", "price": 1400, "top": "oficina_top", "bottom": "oficina_calca"},
	"conjunto_arte_rua": {"name": "Conjunto Arte de Rua", "desc": "Jaqueta e calça jeans pintadas de grafite: estrelas, raios, coroas e respingos de spray, botões de cobre e RUA em letras gordas nas costas",
		"rar": "raro", "price": 2400, "top": "arte_rua_top", "bottom": "arte_rua_calca"},
	# Dead Pass da Temporada 1 (nível 195; quem pegou o antigo Vórtice Zero, que tinha o mesmo prêmio, já tem este) e na loja
	"conjunto_supernova": {"name": "Conjunto Supernova", "desc": "Traje preto com uma estrela explodindo no peito: anéis de luz correm pelo corpo até os pés, filamentos levam a luz aos braços e às pernas e estrelinhas piscam no pano. Também no Dead Pass da Temporada 1 (nível 195)",
		"rar": "lendario", "dz": 1500, "bp": "s1_cj_vortice", "top": "supernova_top", "bottom": "supernova_calca"},
	# personagem feminina
	"conjunto_macaquinho_jeans_f": {"name": "Macaquinho Jeans", "desc": "Macaquinho de jeans claro com decote quadrado, botões de metal na frente, cinto de tecido e barra dobrada",
		"rar": "comum", "price": 1400, "g": "f", "top": "macaquinho_jeans_top_f", "bottom": "macaquinho_jeans_calca_f"},
	"conjunto_macacao_noite_f": {"name": "Macacão Noite Dourada", "desc": "Macacão pantalona de cetim preto com decote V, cinto dourado e estrelinhas douradas bordadas que brilham",
		"rar": "raro", "price": 2400, "g": "f", "top": "macacao_noite_top_f", "bottom": "macacao_noite_calca_f"},
	"conjunto_sereia_abissal_f": {"name": "Conjunto Sereia Abissal", "desc": "Vestido-túnica de escamas que mudam de cor do azul ao violeta, com pontos de luz subindo como bolhas e ciclista por baixo. Também no Dead Pass da Temporada 1 (nível 195)",
		"rar": "lendario", "dz": 1500, "bp": "s1_cj_vortice", "g": "f", "top": "sereia_top_f", "bottom": "sereia_calca_f"},
}
## calçados: modelo próprio feito em código (não sai da pele do pé): "mesh" = as duas botas já com os ossos do pé e
## da canela (tools/build_coturno.gd), "tex" = começo do nome das texturas (_cor, _relevo, _orm)
const SHOES := {
	"coturno_mata_fechada": {"name": "Coturno Mata Fechada", "desc": "Coturno militar de cano médio: nylon verde-oliva, biqueira e calcanhar de couro, costura dupla cor de areia, sola de cravos e a calça por dentro do cano",
		"rar": "comum", "price": 900, "mesh": "res://assets/outfit/coturno.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/coturno"},
	"bota_duna": {"name": "Bota Duna", "desc": "Bota de couro cor de areia para o calor do deserto: biqueira e calcanhar de couro mais escuro, ilhoses dourados, costura clara e cadarço vermelho",
		"rar": "raro", "price": 1300, "mesh": "res://assets/outfit/coturno.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/bota_duna"},
	"bota_lunar": {"name": "Bota Lunar", "desc": "Bota branca de astronauta: frisos da sola, emblema e costuras acendem em azul e uma onda de luz corre em volta da bota",
		"rar": "lendario", "dz": 900, "mesh": "res://assets/outfit/coturno.res", "shader": "res://assets/outfit/coturno_lunar.gdshader",
		"tex": "res://assets/outfit/bota_lunar"},
	# lote 4: tênis ("cano": "baixo" = a calça fica por fora; "alto" = entra no cano, como na bota) e chinelos (o pé
	# aparece e sobe para ficar em cima da sola: "pele_ergue" na malha)
	"tenis_classico_branco": {"name": "Tênis Clássico Branco", "desc": "Tênis de cano baixo de couro branco com biqueira furadinha, sola cor de mel e meia branca",
		"rar": "comum", "price": 900, "mesh": "res://assets/outfit/tenis_baixo.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/tenis_branco", "cano": "baixo"},
	"tenis_grafite": {"name": "Tênis Grafite", "desc": "Tênis de cano baixo preto respingado de tinta neon, cadarço colorido, sola branca e meia preta",
		"rar": "raro", "price": 1300, "mesh": "res://assets/outfit/tenis_baixo.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/tenis_grafite", "cano": "baixo"},
	"tenis_cano_alto_rubro": {"name": "Tênis Cano Alto Rubro", "desc": "Tênis de cano alto de basquete: couro vermelho com biqueira branca, cano e calcanhar pretos, tira no tornozelo e a calça por dentro do cano",
		"rar": "raro", "price": 1500, "mesh": "res://assets/outfit/tenis_alto.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/tenis_rubro", "cano": "alto"},
	"tenis_pulso_neon": {"name": "Tênis Pulso Neon", "desc": "Lendário de cano alto: preto fosco com linhas de luz que pulsam e uma onda de energia correndo pela sola",
		"rar": "lendario", "dz": 900, "mesh": "res://assets/outfit/tenis_alto.res", "shader": "res://assets/outfit/tenis_neon.gdshader",
		"tex": "res://assets/outfit/tenis_neon", "cano": "alto", "cor_luz": Color(1.0, 0.05, 0.5), "forca": 2.4,
		"cor_faixa": Color(0.45, 0.1, 1.0), "cor_onda": Color(0.1, 0.9, 1.0)},
	"chinelo_de_dedo": {"name": "Chinelo de Dedo", "desc": "O clássico de borracha: sola de duas camadas, verde em cima e amarela embaixo, palmilha de bolinhas e tiras azuis entre os dedos",
		"rar": "comum", "price": 600, "mesh": "res://assets/outfit/chinelo_dedo.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/chinelo_dedo", "cano": "baixo"},
	"slide_esportivo": {"name": "Slide Esportivo", "desc": "Slide de sola grossa e macia: palmilha preta com pontinhos de massagem, lateral branca e faixa larga acolchoada preta com costuras e friso branco",
		"rar": "comum", "price": 800, "mesh": "res://assets/outfit/slide.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/slide_esportivo", "cano": "baixo"},
	"slide_com_meia": {"name": "Slide com Meia", "desc": "O estilo de quem não liga: slide vermelho de faixa acolchoada com friso branco e meia branca canelada com listras vermelha e azul-marinho",
		"rar": "raro", "price": 1200, "mesh": "res://assets/outfit/slide_meia.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/slide_meia", "cano": "baixo"},

	# personagem feminina: calçados feitos no pé dela
	"botinha_caramelo_f": {"name": "Botinha Caramelo", "desc": "Botinha de camurça caramelo com elástico nas laterais, bico amendoado e salto bloco baixinho de madeira empilhada",
		"rar": "comum", "price": 900, "g": "f", "mesh": "res://assets/outfit/botinha_salto_f.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/botinha_caramelo_f", "cano": "alto"},
	"coturno_verniz_vinho_f": {"name": "Coturno Verniz Vinho", "desc": "Coturno de verniz vinho com sola tratorada alta, zíper lateral prateado, cadarço preto e a calça por dentro do cano",
		"rar": "raro", "price": 1300, "g": "f", "mesh": "res://assets/outfit/coturno_plataforma_f.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/coturno_verniz_vinho_f", "cano": "alto"},
	"bota_gelo_eterno_f": {"name": "Bota Gelo Eterno", "desc": "Lendária: coturno esculpido em gelo azul, com rachaduras que brilham, cristais cintilando e uma onda de luz gelada pela sola",
		"rar": "lendario", "dz": 900, "g": "f", "mesh": "res://assets/outfit/coturno_plataforma_f.res", "shader": "res://assets/outfit/bota_gelo.gdshader",
		"tex": "res://assets/outfit/bota_gelo_eterno_f", "cano": "alto"},
	"tenis_casual_branco_f": {"name": "Tênis Casual Branco", "desc": "Tênis baixinho de couro branco em recortes costurados, sola de copo fina off-white, aba rosê no calcanhar, forro rosê e meia soquete branca",
		"rar": "comum", "price": 900, "g": "f", "mesh": "res://assets/outfit/tenis_baixo_f.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/tenis_casual_branco_f", "cano": "baixo"},
	"tenis_plataforma_rose_f": {"name": "Tênis Plataforma Rosê", "desc": "Tênis de sola plataforma alta e costurada, cabedal de camurça rosê com recortes creme em ondas, cadarço grosso creme e ilhoses ouro rosê",
		"rar": "raro", "price": 1300, "g": "f", "mesh": "res://assets/outfit/tenis_plataforma_f.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/tenis_plataforma_rose_f", "cano": "baixo"},
	"tenis_cano_alto_lavanda_f": {"name": "Tênis Cano Alto Lavanda", "desc": "Tênis de lona lavanda de cano alto, biqueira e faixa de borracha brancas, cadarço até em cima, gola acolchoada e a calça por dentro do cano",
		"rar": "raro", "price": 1500, "g": "f", "mesh": "res://assets/outfit/tenis_alto_f.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/tenis_cano_alto_lavanda_f", "cano": "alto"},
	"tenis_cristal_holografico_f": {"name": "Tênis Cristal Holográfico", "desc": "Lendária: tênis plataforma de cristal facetado que muda de cor com a luz, com reflexos de arco-íris correndo pela sola e brilhinhos piscando",
		"rar": "lendario", "dz": 900, "g": "f", "mesh": "res://assets/outfit/tenis_plataforma_f.res", "shader": "res://assets/outfit/tenis_cristal.gdshader",
		"tex": "res://assets/outfit/tenis_cristal_holografico_f", "cano": "baixo"},
	"chinelo_fininho_f": {"name": "Chinelo Fininho", "desc": "Chinelo de dedo de sola fina e tiras delicadas cor de pérola, com uma florzinha no meio",
		"rar": "comum", "price": 600, "g": "f", "mesh": "res://assets/outfit/chinelo_fino_f.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/chinelo_fininho_f", "cano": "baixo"},
	"slide_nuvem_f": {"name": "Slide Nuvem", "desc": "Slide de tira larga e fofinha, acolchoada como nuvem, azul-bebê com sola branca macia",
		"rar": "comum", "price": 800, "g": "f", "mesh": "res://assets/outfit/slide_nuvem_f.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/slide_nuvem_f", "cano": "baixo"},
	"rasteirinha_trancada_f": {"name": "Rasteirinha Trançada", "desc": "Rasteirinha de tiras trançadas caramelo, tira no tornozelo e fivelinha dourada",
		"rar": "raro", "price": 1200, "g": "f", "mesh": "res://assets/outfit/rasteirinha_f.res", "shader": "res://assets/outfit/coturno.gdshader",
		"tex": "res://assets/outfit/rasteirinha_trancada_f", "cano": "baixo"},
}
## calças: "bp" = só tem quem pegou no passe (fica em Game.profile.bp_items)
## skins de mochila (só a aparência; o nível da mochila continua vindo do jogo). Servem nos 3 níveis (uma vestida por vez);
## "lv" = nível mostrado no vestuário, "skin" = mochila.gd SKINS
const BAGS := {
	"mochila1_pixel_rubro": {"name": "Mochila Pixel Rubro", "desc": "Serve nas mochilas nível 1, 2 e 3: camuflagem digital vermelha, preta e grafite, fitas vermelhas e detalhes dourados",
		"rar": "epico", "price": 1200, "lv": 1, "skin": "pixel_rubro"},
	"mochila2_magma": {"name": "Mochila Magma", "desc": "Serve nas mochilas nível 1, 2 e 3: lona preta como rocha vulcânica, com rachaduras de lava que brilham e pulsam",
		"rar": "epico", "price": 1500, "lv": 2, "skin": "magma"},
	"mochila_nebulosa": {"name": "Mochila Nebulosa Imperial", "desc": "Lendária, serve nas mochilas nível 1, 2 e 3: um pedaço do espaço em movimento, onda de energia dourada, ferragens de ouro e estrelas soltando pelo caminho",
		"rar": "lendario", "dz": 1000, "lv": 2, "skin": "nebulosa"},
	# lote 3
	"mochila_trilha": {"name": "Mochila Trilha", "desc": "Serve nas mochilas nível 1, 2 e 3: lona verde-mata de quem faz trilha, fitas e cordões laranja e fivelas pretas",
		"rar": "comum", "price": 700, "lv": 3, "skin": "trilha"},
	"mochila_muro": {"name": "Mochila Muro", "desc": "Serve nas mochilas nível 1, 2 e 3: um muro de tijolo todo grafitado, com estrela, raio, coração, seta e coroa de spray",
		"rar": "raro", "price": 1300, "lv": 2, "skin": "muro"},
	"mochila_reator": {"name": "Mochila Reator", "desc": "Lendária, serve nas mochilas nível 1, 2 e 3: blindagem de placas hexagonais, núcleo de energia que gira e pulsa, ondas de luz correndo pelas juntas e faíscas soltando",
		"rar": "lendario", "dz": 1000, "lv": 2, "skin": "reator"},
}
## acessórios do rosto (tools/make_acessorios.py + tools/build_acessorios.gd): óculos e máscaras feitos sob medida para
## cada personagem, presos no osso da cabeça (somem com ela na 1ª pessoa). Um de cada lugar ("slot": "oculos" ou
## "mascara") por vez; com os dois, os óculos ficam apoiados por cima da máscara. "modelo" = malha em
## assets/outfit/acess/<modelo>_<m|f>.res; "mat" = cada superfície da malha (cores em sRGB):
##   peças opacas (acess.gdshader): cor, rug, metal, spec, tex + tex_cm (estampa), malha_cm (trama), borda (cor + largura
##   em cm, na beira de baixo), borda_pt (pontinhos na barra: cor + distância em cm), brilho (neon), pano (1 = tecido);
##   lente (lente.gdshader): cima e baixo (cor + opacidade), esp_ceu e esp_chao (reflexo), espelho, reflexo
const ACESS := {
	# lote comum
	"oculos_redondo_cobre": {"name": "Óculos Redondo Cobre", "desc": "Armação fina de metal cor de cobre, lentes redondas cor de âmbar e plaquetas no nariz",
		"rar": "comum", "price": 550, "slot": "oculos", "modelo": "oculos_redondo",
		"mat": {"armacao": {"cor": Color(0.8, 0.47, 0.31), "metal": 1.0, "rug": 0.3},
			"ponteira": {"cor": Color(0.55, 0.47, 0.4), "rug": 0.25},
			"lente": {"cima": Color(0.78, 0.42, 0.06, 0.6), "baixo": Color(0.9, 0.64, 0.22, 0.38), "reflexo": 0.3}}},
	"oculos_quadrado_grosso": {"name": "Óculos Quadrado Grosso", "desc": "Armação quadrada de acetato preto bem grossa e lentes transparentes",
		"rar": "comum", "price": 500, "slot": "oculos", "modelo": "oculos_quadrado",
		"mat": {"armacao": {"cor": Color(0.03, 0.03, 0.035), "rug": 0.16, "spec": 0.65},
			"lente": {"cima": Color(0.85, 0.9, 0.95, 0.08), "baixo": Color(0.85, 0.9, 0.95, 0.06), "reflexo": 0.4}}},
	"oculos_esportivo_espelhado": {"name": "Óculos Esportivo Espelhado", "desc": "Lente única que abraça o rosto, espelhada de azul para roxo, com barra e hastes brancas",
		"rar": "comum", "price": 700, "slot": "oculos", "modelo": "oculos_esportivo",
		"mat": {"armacao": {"cor": Color(0.93, 0.93, 0.91), "rug": 0.3, "spec": 0.55},
			"ponteira": {"cor": Color(0.16, 0.16, 0.17), "rug": 0.8},
			"lente": {"cima": Color(0.08, 0.16, 0.36, 0.92), "baixo": Color(0.24, 0.07, 0.32, 0.9), "espelho": 1.0,
				"esp_ceu": Color(0.45, 0.78, 1.0), "esp_chao": Color(0.42, 0.12, 0.62)}}},
	"oculos_hexagonal_dourado": {"name": "Óculos Hexagonal Dourado", "desc": "Armação fina dourada de seis lados, ponte dupla e lentes verde-escuras",
		"rar": "comum", "price": 650, "slot": "oculos", "modelo": "oculos_hexagonal",
		"mat": {"armacao": {"cor": Color(0.96, 0.77, 0.38), "metal": 1.0, "rug": 0.25},
			"ponteira": {"cor": Color(0.6, 0.53, 0.4), "rug": 0.25},
			"lente": {"cima": Color(0.06, 0.2, 0.11, 0.84), "baixo": Color(0.1, 0.28, 0.15, 0.7), "reflexo": 0.3}}},
	"oculos_neon_festa": {"name": "Óculos Neon Festa", "desc": "Armação rosa-neon que acende, cantos puxados para cima e lentes escuras que clareiam embaixo",
		"rar": "comum", "price": 600, "slot": "oculos", "modelo": "oculos_festa",
		"mat": {"armacao": {"cor": Color(1.0, 0.18, 0.62), "rug": 0.35, "brilho": 0.3},
			"lente": {"cima": Color(0.05, 0.04, 0.06, 0.9), "baixo": Color(0.42, 0.14, 0.32, 0.45), "reflexo": 0.3}}},
	"oculos_tartaruga_oval": {"name": "Óculos Tartaruga Oval", "desc": "Acetato casco de tartaruga mel e marrom, lentes ovais cor de caramelo",
		"rar": "comum", "price": 600, "slot": "oculos", "modelo": "oculos_oval",
		"mat": {"armacao": {"cor": Color(1, 1, 1), "tex": "res://assets/outfit/acess/tartaruga.png", "tex_cm": 3.5, "rug": 0.18, "spec": 0.6},
			"lente": {"cima": Color(0.34, 0.18, 0.07, 0.78), "baixo": Color(0.62, 0.4, 0.15, 0.5), "reflexo": 0.3}}},
	"mascara_pano_preta": {"name": "Máscara de Pano Preta", "desc": "Algodão preto com costura no meio, arame no nariz e elástico nas orelhas",
		"rar": "comum", "price": 450, "slot": "mascara", "modelo": "mascara_pano",
		"mat": {"pano": {"cor": Color(0.07, 0.07, 0.08), "malha_cm": 1.1, "pano": 1.0, "rug": 0.92, "spec": 0.3},
			"elastico": {"cor": Color(0.05, 0.05, 0.055), "rug": 0.75}}},
	"mascara_camuflada_selva": {"name": "Máscara Camuflada Selva", "desc": "Algodão com listras de camuflagem verde, marrom e preta, elástico verde-oliva",
		"rar": "comum", "price": 550, "slot": "mascara", "modelo": "mascara_pano",
		"mat": {"pano": {"cor": Color(1, 1, 1), "tex": "res://assets/outfit/acess/camo_tigre.png", "tex_cm": 20.0, "malha_cm": 1.1, "pano": 1.0, "rug": 0.92, "spec": 0.3},
			"elastico": {"cor": Color(0.24, 0.26, 0.15), "rug": 0.75}}},
	"bandana_rubra": {"name": "Bandana Rubra", "desc": "Lenço vermelho amarrado atrás da cabeça: losangos de pontinhos brancos, estrelas e barra preta",
		"rar": "comum", "price": 500, "slot": "mascara", "modelo": "bandana",
		"mat": {"pano": {"cor": Color(1, 1, 1), "tex": "res://assets/outfit/acess/bandana_rubra.png", "tex_cm": 12.0, "malha_cm": 1.3, "pano": 1.0,
			"rug": 0.9, "spec": 0.3, "borda": Color(0.05, 0.045, 0.045, 1.5), "borda_pt": Color(0.95, 0.93, 0.88, 0.9)}}},
	"bandana_grafite": {"name": "Bandana Grafite", "desc": "Lenço preto todo pichado de tinta neon e branca, amarrado atrás da cabeça",
		"rar": "comum", "price": 600, "slot": "mascara", "modelo": "bandana",
		"mat": {"pano": {"cor": Color(1, 1, 1), "tex": "res://assets/outfit/acess/bandana_grafite.png", "tex_cm": 32.0, "malha_cm": 1.3, "pano": 1.0,
			"rug": 0.9, "spec": 0.3, "borda": Color(1.0, 0.26, 0.67, 0.45)}}},
	"respirador_tatico": {"name": "Respirador Tático", "desc": "Meia máscara de borracha com dois filtros verde-oliva, válvula na frente e duas tiras atrás da cabeça",
		"rar": "comum", "price": 750, "slot": "mascara", "modelo": "respirador",
		"mat": {"borracha": {"cor": Color(0.1, 0.105, 0.11), "rug": 0.72, "spec": 0.35},
			"filtro": {"cor": Color(0.36, 0.39, 0.24), "rug": 0.55},
			"detalhe": {"cor": Color(0.07, 0.07, 0.07), "metal": 0.6, "rug": 0.4},
			"tira": {"cor": Color(0.09, 0.09, 0.09), "malha_cm": 0.8, "pano": 1.0, "rug": 0.85}}},
	# lote 3: um de cada raridade (comum = cores, raro = desenho, lendário = efeito animado)
	"oculos_aviador": {"name": "Óculos Aviador", "desc": "Armação fina prateada em gota, ponte dupla e lentes fumê que clareiam embaixo",
		"rar": "comum", "price": 650, "slot": "oculos", "modelo": "oculos_aviador",
		"mat": {"armacao": {"cor": Color(0.84, 0.85, 0.87), "metal": 1.0, "rug": 0.2},
			"ponteira": {"cor": Color(0.62, 0.6, 0.56), "rug": 0.25},
			"lente": {"cima": Color(0.16, 0.18, 0.2, 0.88), "baixo": Color(0.46, 0.48, 0.5, 0.42), "reflexo": 0.35}}},
	"oculos_olho_gato": {"name": "Óculos Olho de Gato", "desc": "Acetato vinho com purpurina que brilha, ponta bem puxada para cima com três pedrinhas e lentes rosadas",
		"rar": "raro", "price": 1200, "slot": "oculos", "modelo": "oculos_gatinho",
		"mat": {"armacao": {"shader": "res://assets/outfit/acess_fx.gdshader", "cor": Color(0.5, 0.05, 0.2), "rug": 0.22, "spec": 0.65,
				"glitter": 0.8, "glitter_cor": Color(1.0, 0.72, 0.88), "glitter_cm": 0.05},
			"strass": {"shader": "res://assets/outfit/acess_fx.gdshader", "cor": Color(0.95, 0.96, 1.0), "rug": 0.05, "spec": 0.9,
				"glitter": 1.0, "glitter_cor": Color(1.0, 1.0, 1.0), "glitter_cm": 0.04},
			"lente": {"cima": Color(0.36, 0.08, 0.22, 0.78), "baixo": Color(0.92, 0.56, 0.72, 0.36), "reflexo": 0.3}}},
	"oculos_visor_holograma": {"name": "Visor Holograma", "desc": "Viseira que abraça o rosto: a lente muda de cor como holograma, com linhas de luz descendo e um clarão que cruza de tempos em tempos",
		"rar": "lendario", "dz": 700, "slot": "oculos", "modelo": "oculos_visor",
		"mat": {"armacao": {"cor": Color(0.07, 0.07, 0.09), "metal": 0.5, "rug": 0.28},
			"ponteira": {"cor": Color(0.05, 0.05, 0.06), "rug": 0.7},
			"lente": {"shader": "res://assets/outfit/lente_holo.gdshader", "cima": Color(0.04, 0.06, 0.12, 0.86), "baixo": Color(0.08, 0.04, 0.14, 0.78), "forca": 1.0}}},
	"mascara_tatica_areia": {"name": "Máscara Tática Areia", "desc": "Algodão grosso cor de areia, costura no meio, arame no nariz e elástico marrom",
		"rar": "comum", "price": 500, "slot": "mascara", "modelo": "mascara_pano",
		"mat": {"pano": {"cor": Color(0.78, 0.7, 0.55), "malha_cm": 0.8, "pano": 1.0, "rug": 0.92, "spec": 0.3},
			"elastico": {"cor": Color(0.25, 0.17, 0.1), "rug": 0.75}}},
	"mascara_demonio_rubro": {"name": "Máscara Demônio Rubro", "desc": "Meia máscara de laca vermelha com chamas pretas e filete de ouro, rosnado com presas de marfim e chifres que saem dos lados do queixo",
		"rar": "raro", "price": 1600, "slot": "mascara", "modelo": "mascara_demonio",
		"mat": {"casco": {"cor": Color(1, 1, 1), "tex": "res://assets/outfit/acess/demonio.png", "tex_cm": 24.0, "rug": 0.22, "spec": 0.65},
			"borda": {"cor": Color(0.88, 0.68, 0.3), "metal": 1.0, "rug": 0.3},
			"boca": {"cor": Color(0.03, 0.02, 0.02), "rug": 0.9},
			"dente": {"cor": Color(0.93, 0.89, 0.78), "rug": 0.35, "spec": 0.5},
			"chifre": {"shader": "res://assets/outfit/acess_fx.gdshader", "cor": Color(0.08, 0.05, 0.05), "rug": 0.25, "spec": 0.6,
				"ponta": Color(0.86, 0.66, 0.28, 0.45)},
			"tira": {"cor": Color(0.05, 0.04, 0.04), "rug": 0.8}}},
	"mascara_ciborgue": {"name": "Máscara Ciborgue", "desc": "Placa de cromo do nariz ao queixo com emendas de luz, grades de ar e pistões, e uma faixa de luz na boca que varre de um lado ao outro",
		"rar": "lendario", "dz": 1000, "slot": "mascara", "modelo": "mascara_ciborgue",
		"mat": {"casco": {"shader": "res://assets/outfit/acess_fx.gdshader", "cor": Color(0.9, 0.91, 0.94), "metal": 1.0, "rug": 0.14, "cromo": 1.0,
				"esp_ceu": Color(0.95, 0.97, 1.0), "esp_chao": Color(0.7, 0.68, 0.67)},
			"placa": {"cor": Color(0.09, 0.09, 0.11), "metal": 0.8, "rug": 0.35},
			"linha": {"cor": Color(0.3, 0.9, 1.0), "brilho": 1.4, "rug": 0.4},
			"led": {"shader": "res://assets/outfit/acess_fx.gdshader", "cor": Color(0.0, 0.8, 1.0), "led": 1.0, "led_cor": Color(0.25, 0.95, 1.0), "led_vel": 1.8},
			"detalhe": {"cor": Color(0.34, 0.34, 0.37), "metal": 1.0, "rug": 0.3},
			"tira": {"cor": Color(0.05, 0.05, 0.06), "malha_cm": 0.8, "pano": 1.0, "rug": 0.85}}},
	# lote 5: máscaras de rosto inteiro ("rosto": true = não dá para usar óculos junto) e de bichos (as orelhas ficam na
	# superfície "orelha", que some com capacete). Bichos lisos e pintados (tools/make_mascaras_bicho.py): a pintura vem
	# da textura <modelo>_pintura.png (acess_pintada); a lendária brilha pela <modelo>_luz.png
	"mascara_raposa": {"name": "Máscara Raposa", "desc": "Cobre o rosto todo: raposa pintada à mão, focinho fino com nariz preto e um sorriso, bochechas brancas em coração com tufos de pelo e orelhas grandes de ponta preta",
		"rar": "comum", "price": 900, "slot": "mascara", "modelo": "mascara_raposa", "rosto": true,
		"mat": {"casco": {"shader": "res://assets/outfit/acess_pintada.gdshader", "tex": "res://assets/outfit/acess/mascara_raposa_pintura.png", "rug": 0.7, "spec": 0.2},
			"orelha": {"shader": "res://assets/outfit/acess_pintada.gdshader", "tex": "res://assets/outfit/acess/mascara_raposa_pintura.png", "rug": 0.7, "spec": 0.2},
			"tira": {"cor": Color(0.06, 0.05, 0.05), "rug": 0.8}}},
	"mascara_lobo": {"name": "Máscara Lobo", "desc": "Cobre o rosto todo: lobo cinzento pintado à mão, focinho longo com a ponta bege, boca e bochechas brancas, juba em tufos dos lados e orelhas em pé",
		"rar": "comum", "price": 900, "slot": "mascara", "modelo": "mascara_lobo", "rosto": true,
		"mat": {"casco": {"shader": "res://assets/outfit/acess_pintada.gdshader", "tex": "res://assets/outfit/acess/mascara_lobo_pintura.png", "rug": 0.62, "spec": 0.3},
			"orelha": {"shader": "res://assets/outfit/acess_pintada.gdshader", "tex": "res://assets/outfit/acess/mascara_lobo_pintura.png", "rug": 0.62, "spec": 0.3},
			"tira": {"cor": Color(0.06, 0.06, 0.06), "rug": 0.8}}},
	"mascara_panda": {"name": "Máscara Panda", "desc": "Cobre o rosto todo: panda branco-marfim pintado à mão, manchas pretas em gota, olhos castanhos brilhantes, focinho fofo com nariz preto e orelhas redondas de pelúcia",
		"rar": "comum", "price": 850, "slot": "mascara", "modelo": "mascara_panda", "rosto": true,
		"mat": {"casco": {"shader": "res://assets/outfit/acess_pintada.gdshader", "tex": "res://assets/outfit/acess/mascara_panda_pintura.png", "rug": 0.6, "spec": 0.3},
			"orelha": {"shader": "res://assets/outfit/acess_pintada.gdshader", "tex": "res://assets/outfit/acess/mascara_panda_pintura.png", "rug": 0.75, "spec": 0.15},
			"tira": {"cor": Color(0.05, 0.05, 0.05), "rug": 0.8}}},
	"mascara_onca": {"name": "Máscara Onça-Pintada", "desc": "Cobre o rosto todo: onça-pintada dourada pintada à mão, rosetas pretas, focinho branco e orelhas redondas",
		"rar": "raro", "price": 1700, "slot": "mascara", "modelo": "mascara_onca", "rosto": true,
		"mat": {"casco": {"shader": "res://assets/outfit/acess_pintada.gdshader", "tex": "res://assets/outfit/acess/mascara_onca_pintura.png", "rug": 0.6, "spec": 0.3},
			"orelha": {"shader": "res://assets/outfit/acess_pintada.gdshader", "tex": "res://assets/outfit/acess/mascara_onca_pintura.png", "rug": 0.6, "spec": 0.3},
			"tira": {"cor": Color(0.06, 0.05, 0.04), "rug": 0.8}}},
	"mascara_coruja": {"name": "Máscara Coruja", "desc": "Cobre o rosto todo: coruja pintada à mão, disco do rosto em coração com gola de penas escuras, olhos cor de âmbar, bico curvo e tufos de pena em cima",
		"rar": "raro", "price": 1700, "slot": "mascara", "modelo": "mascara_coruja", "rosto": true,
		"mat": {"casco": {"shader": "res://assets/outfit/acess_pintada.gdshader", "tex": "res://assets/outfit/acess/mascara_coruja_pintura.png", "rug": 0.55, "spec": 0.4},
			"orelha": {"shader": "res://assets/outfit/acess_pintada.gdshader", "tex": "res://assets/outfit/acess/mascara_coruja_pintura.png", "rug": 0.55, "spec": 0.4},
			"tira": {"cor": Color(0.07, 0.05, 0.04), "rug": 0.8}}},
	"mascara_tigre_neon": {"name": "Máscara Tigre Neon", "desc": "Lendária de rosto inteiro: tigre de obsidiana polida com listras de luz âmbar que pulsam, olhos e nariz acesos e filete de ouro",
		"rar": "lendario", "dz": 1200, "slot": "mascara", "modelo": "mascara_tigre", "rosto": true,
		"mat": {"casco": {"shader": "res://assets/outfit/acess_pintada.gdshader", "tex": "res://assets/outfit/acess/mascara_tigre_pintura.png", "rug": 0.32, "spec": 0.6, "tex_luz": "res://assets/outfit/acess/mascara_tigre_luz.png", "luz": 2.6, "pulso": 2.2},
			"orelha": {"shader": "res://assets/outfit/acess_pintada.gdshader", "tex": "res://assets/outfit/acess/mascara_tigre_pintura.png", "rug": 0.32, "spec": 0.6, "tex_luz": "res://assets/outfit/acess/mascara_tigre_luz.png", "luz": 2.6, "pulso": 2.2},
			"tira": {"cor": Color(0.04, 0.04, 0.05), "rug": 0.8}}},
	"mascara_gas_total": {"name": "Máscara de Gás Total", "desc": "Cobre o rosto todo: borracha preta com visor panorâmico, filtro rosqueado no queixo e cinco tiras atrás da cabeça",
		"rar": "comum", "price": 950, "slot": "mascara", "modelo": "mascara_gas", "rosto": true,
		"mat": {"borracha": {"cor": Color(0.15, 0.155, 0.16), "rug": 0.5, "spec": 0.45},
			"lente": {"cima": Color(0.75, 0.82, 0.85, 0.16), "baixo": Color(0.75, 0.82, 0.85, 0.1), "reflexo": 0.45},
			"aro": {"cor": Color(0.07, 0.07, 0.075), "rug": 0.32, "metal": 0.4, "spec": 0.6},
			"filtro": {"cor": Color(0.36, 0.39, 0.25), "rug": 0.5},
			"detalhe": {"cor": Color(0.6, 0.61, 0.63), "metal": 1.0, "rug": 0.35},
			"tira": {"cor": Color(0.11, 0.11, 0.11), "malha_cm": 0.8, "pano": 1.0, "rug": 0.85},
			"orelha": {"cor": Color(0.11, 0.11, 0.11), "malha_cm": 0.8, "pano": 1.0, "rug": 0.85}}},
	"mascara_porcelana": {"name": "Máscara de Porcelana", "desc": "Cobre o rosto todo: rosto de porcelana branca rachado e consertado com veios de ouro",
		"rar": "raro", "price": 1800, "slot": "mascara", "modelo": "mascara_porcelana", "rosto": true,
		"mat": {"casco": {"cor": Color(0.93, 0.92, 0.89), "rug": 0.12, "spec": 0.7},
			"veio": {"shader": "res://assets/outfit/acess_fx.gdshader", "cor": Color(1.0, 0.82, 0.42), "metal": 0.9, "rug": 0.26, "cromo": 0.6, "brilho": 0.2,
				"esp_ceu": Color(1.0, 0.97, 0.88), "esp_chao": Color(0.75, 0.6, 0.38)},
			"tira": {"cor": Color(0.08, 0.06, 0.05), "rug": 0.6}}},
	"mascara_grafite_neon": {"name": "Máscara Grafite Neon", "desc": "Cobre o rosto todo: rosto preto brilhante pichado de tinta neon com respingos e escorridos",
		"rar": "raro", "price": 1600, "slot": "mascara", "modelo": "mascara_grafite", "rosto": true,
		"mat": {"casco": {"shader": "res://assets/outfit/acess_fx.gdshader", "cor": Color(1.0, 1.0, 1.0), "rug": 0.2, "spec": 0.65, "brilho": 0.35,
				"tex": "res://assets/outfit/acess/grafite_neon.png", "tex_cm": 29.0},
			"tira": {"cor": Color(0.06, 0.06, 0.06), "rug": 0.6}}},
	"mascara_robo": {"name": "Máscara Robô Sentinela", "desc": "Lendária de rosto inteiro: placas brancas de androide com fendas escuras, faixa de visor preta com uma luz que varre de um lado ao outro, módulos redondos com anel de luz nas têmporas, respiros nas bochechas e grade na boca",
		"rar": "lendario", "dz": 1200, "slot": "mascara", "modelo": "mascara_robo", "rosto": true,
		"mat": {"casco": {"cor": Color(0.86, 0.87, 0.88), "rug": 0.32, "spec": 0.5},
			"placa": {"cor": Color(0.09, 0.09, 0.11), "metal": 0.8, "rug": 0.35},
			"visor": {"cor": Color(0.02, 0.02, 0.025), "rug": 0.08, "spec": 0.9, "metal": 0.2},
			"led": {"shader": "res://assets/outfit/acess_fx.gdshader", "cor": Color(0.2, 0.8, 1.0), "led": 1.0, "led_cor": Color(0.25, 0.85, 1.0), "led_vel": 1.6, "brilho": 0.9},
			"detalhe": {"cor": Color(0.62, 0.63, 0.66), "metal": 0.85, "rug": 0.28},
			"tira": {"cor": Color(0.05, 0.05, 0.06), "malha_cm": 0.8, "pano": 1.0, "rug": 0.85}}},
}
## Parâmetros: tex (tecido), esc, sat, dark, joelho, cargo, cinto (1 tático, 0 elástico com cordão, 2 cós de jeans com
## pesponto e botão de metal), vivo (cor + largura), punho, cuff (barra, cm), solta (folga embaixo),
## bolsos (bolsos da frente e braguilha), bolso_tras, cordao (cordão do cós de elástico) — 1 = tem (o padrão), 0 = sem —,
## brilho (cetim, couro, veludo: 0..1), cintila (paetê, 0..1), cinto_cor (cinto fino: cor linear + largura em cm, Color ou
## lista de 4; no lugar do tático), botoes (quantos botões de metal sobem pela braguilha), desfiado (barra desfiada, 0..1).
## "corte" (peças da personagem feminina) = sufixo da malha pronta (calca_<corte>.res, ver corte_cal): barra, folga, cós e
## modelo saem dele (no lugar de cuff e solta)
const PANTS := {
	# roupa de iniciante (BASE_PANTS): não sai do corpo; sem outra calça fica esta
	"bermuda_basica": {"name": "Bermuda Básica", "desc": "Roupa de iniciante: bermuda lisa de sarja, cós de elástico com cordão. Fica no corpo sempre que você não usa outra calça",
		"rar": "comum", "base": true, "tex": "res://assets/outfit/tecido_basico.png", "esc": 30.0, "sat": 1.0, "dark": 1.0,
		"joelho": 0.0, "cargo": 0.0, "cinto": 0.0, "cuff": 52.0},
	# roupa de iniciante da personagem feminina (BASE_PANTS_F): calça comprida do mesmo tecido e cós da bermuda básica
	"calca_basica_f": {"name": "Calça Básica", "desc": "Roupa de iniciante: calça lisa de sarja, cós de elástico com cordão. Fica no corpo sempre que você não usa outra calça",
		"rar": "comum", "base": true, "g": "f", "tex": "res://assets/outfit/tecido_basico.png", "esc": 30.0, "sat": 1.0, "dark": 1.0,
		"joelho": 0.0, "cargo": 0.0, "cinto": 0.0},
	"calca_exercito":{"name": "Calça Mata Fechada", "desc": "Camuflada de mata, cinto tático, bolsos laterais e joelho reforçado", "rar": "epico", "bp": "s1_ca_exercito"},
	"short_cargo_areia": {"name": "Bermuda Duna Seca", "desc": "Cor de areia, acima do joelho, bolsos laterais e cinto tático", "rar": "raro", "price": 1000,
		"tex": "res://assets/outfit/tecido_areia.png", "esc": 30.0, "sat": 1.0, "dark": 0.95, "joelho": 0.0, "cuff": 54.0},
	"calca_jogger_preta": {"name": "Calça Sombra Veloz", "desc": "Preta, cós de elástico com cordão, filete vermelho na lateral e punho canelado",
		"rar": "raro", "price": 1300, "tex": "res://assets/outfit/tecido_preto.png", "esc": 30.0, "sat": 1.0, "dark": 1.0,
		"joelho": 0.0, "cargo": 0.0, "cinto": 0.0, "punho": 1.0, "vivo": Color(0.78, 0.06, 0.06, 0.6), "solta": 0.25},
	# lote comum
	"bermuda_asfalto": {"name": "Bermuda Asfalto", "desc": "Cinza-chumbo, cós de elástico com cordão, acima do joelho", "rar": "comum", "price": 600,
		"tex": "res://assets/outfit/tecido_asfalto.png", "esc": 30.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 0.0, "cuff": 52.0},
	"calca_trilha": {"name": "Calça Trilha", "desc": "Lona verde-oliva, bolsos laterais e cinto", "rar": "comum", "price": 800,
		"tex": "res://assets/outfit/tecido_oliva.png", "esc": 30.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0},
	"calca_indigo": {"name": "Calça Índigo", "desc": "Azul índigo de sarja grossa, cinto preto e costura reforçada", "rar": "comum", "price": 850,
		"tex": "res://assets/outfit/tecido_jeans.png", "esc": 24.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0},
	# lote 2 comum (tools/make_roupas_lote2.py)
	"bermuda_respingo": {"name": "Bermuda Respingada", "desc": "Jeans claro acima do joelho, cheio de respingos de tinta colorida", "rar": "comum", "price": 650,
		"tex": "res://assets/outfit/tecido_respingo.png", "esc": 34.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cuff": 52.0},
	"calca_camo_urbana": {"name": "Calça Camuflada Urbana", "desc": "Camuflado cinza da cidade, bolsos laterais e cinto", "rar": "comum", "price": 850,
		"tex": "res://assets/outfit/tecido_camo_urbano.png", "esc": 40.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0},
	"bermuda_xadrez": {"name": "Bermuda Xadrez", "desc": "Xadrez colorido de azul, vermelho, verde e amarelo, cós de elástico", "rar": "comum", "price": 650,
		"tex": "res://assets/outfit/tecido_xadrez_madras.png", "esc": 26.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 0.0, "cuff": 52.0},
	"calca_agasalho_vermelha": {"name": "Calça Agasalho Vermelha", "desc": "Moletom vermelho, filete branco na lateral, cós de elástico e punho", "rar": "comum", "price": 750,
		"tex": "res://assets/outfit/tecido_vermelho.png", "esc": 30.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 0.0,
		"punho": 1.0, "vivo": Color(0.86, 0.86, 0.84, 0.9), "solta": 0.25},
	"bermuda_tiedye": {"name": "Bermuda Tie-Dye", "desc": "Tie-dye azul, roxo e turquesa, cós de elástico com cordão", "rar": "comum", "price": 700,
		"tex": "res://assets/outfit/tecido_tiedye_azul.png", "esc": 40.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 0.0, "cuff": 54.0},
	"calca_jeans_clara": {"name": "Calça Jeans Lavada", "desc": "Jeans azul-claro desbotado e cinto", "rar": "comum", "price": 800,
		"tex": "res://assets/outfit/tecido_jeans_claro.png", "esc": 24.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0},
	"calca_pichada": {"name": "Calça Pichada", "desc": "Jeans preto todo pichado de branco, com respingos neon", "rar": "comum", "price": 900,
		"tex": "res://assets/outfit/tecido_pichado.png", "esc": 55.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0},
	"bermuda_limao": {"name": "Bermuda Limão", "desc": "Verde-limão, filete preto na lateral e cós de elástico", "rar": "comum", "price": 600,
		"tex": "res://assets/outfit/tecido_limao.png", "esc": 30.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 0.0,
		"vivo": Color(0.02, 0.02, 0.025, 0.7), "cuff": 52.0},
	# lote 3
	"calca_cargo_chumbo": {"name": "Calça Cargo Chumbo", "desc": "Ripstop cinza-chumbo, bolsos cargo nas coxas e cinto tático", "rar": "comum", "price": 800,
		"tex": "res://assets/outfit/tecido_chumbo.png", "esc": 30.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0},
	"calca_camuflada_artica": {"name": "Calça Camuflada Ártica", "desc": "Camuflado do gelo em branco, cinza e azul-gelo, joelho reforçado, bolsos cargo e cinto tático", "rar": "raro", "price": 1200,
		"tex": "res://assets/outfit/tecido_artico.png", "esc": 40.0, "sat": 1.0, "dark": 1.0},
	"calca_aquarela_viva": {"name": "Calça Aquarela Viva", "desc": "Lendária: branca pintada de aquarela, a tinta escorre devagar e muda de cor o tempo todo, com pingos molhados descendo até a barra",
		"rar": "lendario", "dz": 800, "shader": "res://assets/outfit/calca_aquarela.gdshader", "joelho": 0.0, "cargo": 0.0, "cinto": 0.0},
	"oficina_calca": {"name": "Oficina", "desc": "", "rar": "comum", "set": "conjunto_oficina",
		"tex": "res://assets/outfit/tecido_oficina.png", "esc": 45.0, "sat": 1.0, "dark": 1.0, "cinto": 0.0},
	"arte_rua_calca": {"name": "Arte de Rua", "desc": "", "rar": "raro", "set": "conjunto_arte_rua",
		"tex": "res://assets/outfit/tecido_arte_rua.png", "esc": 50.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0},
	"supernova_calca": {"name": "Supernova", "desc": "", "rar": "lendario", "set": "conjunto_supernova", "solta": 0.6,
		"shader": "res://assets/outfit/supernova.gdshader"},
	# personagem feminina (malhas em assets/outfit/malhas_f, corte = sufixo da malha pronta: calca_<corte>.res)
	"legging_grafite_f": {"name": "Legging Esportiva Grafite",
		"desc": "Legging grafite de academia com filete rosa-neon na lateral e cós alto de elástico",
		"tex": "res://assets/outfit/tecido_legging_grafite_f.png", "esc": 20.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 0.0,
		"cordao": 0.0, "bolsos": 0.0, "bolso_tras": 0.0, "vivo": Color(1.0, 0.0212, 0.3916, 0.6), "brilho": 0.2, "rar": "comum", "price": 700, "g": "f",
		"corte": "9.5_1.00_0_j"},
	"legging_lava_viva_f": {"name": "Legging Lava Viva", "desc": "Lendária: rocha negra rachada por onde a lava corre devagar, brilha e esfria em brasas",
		"tex": "res://assets/outfit/tecido_legging_lava_viva_f.png", "esc": 40.0, "shader": "res://assets/outfit/lava.gdshader", "joelho": 0.0, "cargo": 0.0,
		"cinto": 0.0, "bolsos": 0.0, "bolso_tras": 0.0, "cordao": 0.0, "rar": "lendario", "dz": 800, "g": "f", "corte": "9.5_1.00_0_w117_j"},
	"corsario_oncinha_f": {"name": "Corsário Oncinha", "desc": "Legging corsário até o meio da canela com estampa de onça caramelo e preta",
		"tex": "res://assets/outfit/tecido_corsario_oncinha_f.png", "esc": 36.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 0.0,
		"cordao": 0.0, "bolsos": 0.0, "bolso_tras": 0.0, "brilho": 0.12, "rar": "comum", "price": 800, "g": "f", "corte": "32.0_1.00_0_w114_j"},
	"ciclista_lilas_f": {"name": "Bermuda Ciclista Lilás", "desc": "Bermuda ciclista lilás justinha com filete branco na lateral",
		"tex": "res://assets/outfit/tecido_ciclista_lilas_f.png", "esc": 20.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 0.0,
		"cordao": 0.0, "bolsos": 0.0, "bolso_tras": 0.0, "vivo": Color(0.9216, 0.9216, 0.9216, 0.55), "brilho": 0.1, "rar": "comum", "price": 600, "g": "f",
		"corte": "64.0_1.00_0_w114_j"},
	"short_jeans_alto_f": {"name": "Short Jeans Cintura Alta", "desc": "Short de jeans médio de cintura alta com botões de metal e barra desfiada",
		"tex": "res://assets/outfit/tecido_short_jeans_alto_f.png", "esc": 24.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 2.0,
		"botoes": 4.0, "desfiado": 1.0, "rar": "comum", "price": 650, "g": "f", "corte": "78.0_1.00_0_w116"},
	"short_floral_f": {"name": "Short Soltinho Floral", "desc": "Short soltinho azul-claro com florzinhas brancas e amarelas e cós de elástico",
		"tex": "res://assets/outfit/tecido_short_floral_f.png", "esc": 20.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 0.0,
		"cordao": 0.0, "bolsos": 0.0, "bolso_tras": 0.0, "rar": "comum", "price": 600, "g": "f", "corte": "74.0_1.00_0_f3"},
	"short_sarja_caramelo_f": {"name": "Short Sarja Caramelo", "desc": "Short de sarja caramelo até o meio da coxa com cinto fino marrom",
		"tex": "res://assets/outfit/tecido_short_sarja_caramelo_f.png", "esc": 24.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 1.0,
		"cinto_cor": Color(0.16, 0.075, 0.03, 2.0), "rar": "comum", "price": 750, "g": "f", "corte": "70.0_1.00_0"},
	"bermuda_tiedye_rosa_f": {"name": "Bermuda Tie-Dye Rosa", "desc": "Bermuda de moletom tie-dye rosa, lilás e azul com cós de elástico e cordão",
		"tex": "res://assets/outfit/tecido_bermuda_tiedye_rosa_f.png", "esc": 44.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 0.0,
		"cordao": 1.0, "bolsos": 0.0, "bolso_tras": 0.0, "rar": "comum", "price": 650, "g": "f", "corte": "58.0_1.00_0_w112"},
	"pantalona_terracota_f": {"name": "Pantalona Terracota", "desc": "Pantalona de linho terracota de cintura alta, larguinha e fresca",
		"tex": "res://assets/outfit/tecido_pantalona_terracota_f.png", "esc": 20.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 2.0,
		"bolsos": 1.0, "bolso_tras": 0.0, "rar": "comum", "price": 850, "g": "f", "corte": "8.0_1.00_0_w117_l"},
	"flare_jeans_escuro_f": {"name": "Calça Flare Jeans Escuro", "desc": "Calça flare de jeans escuro, justa até o joelho e abrindo até o pé",
		"tex": "res://assets/outfit/tecido_flare_jeans_escuro_f.png", "esc": 20.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 2.0,
		"bolsos": 1.0, "bolso_tras": 1.0, "rar": "comum", "price": 850, "g": "f", "corte": "8.0_1.00_0_w112_f8"},
	"skinny_jeans_clara_f": {"name": "Calça Skinny Jeans Clara", "desc": "Calça skinny de jeans azul-claro desbotado de cintura baixa",
		"tex": "res://assets/outfit/tecido_skinny_jeans_clara_f.png", "esc": 22.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 2.0,
		"bolsos": 1.0, "bolso_tras": 1.0, "rar": "comum", "price": 800, "g": "f", "corte": "12.0_1.00_0_w106_j"},
	"mom_xadrez_f": {"name": "Calça Mom Xadrez", "desc": "Calça mom de cintura alta em xadrez vermelho, verde e amarelo",
		"tex": "res://assets/outfit/tecido_mom_xadrez_f.png", "esc": 17.0, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 2.0, "bolsos": 1.0,
		"bolso_tras": 0.0, "rar": "comum", "price": 900, "g": "f", "corte": "13.0_1.00_0_w117"},
	"cargo_camuflada_f": {"name": "Calça Cargo Camuflada", "desc": "Calça cargo camuflada de mata com bolsos laterais, cinto tático e punho na barra",
		"tex": "res://assets/outfit/tecido_cargo_camuflada_f.png", "esc": 40.0, "sat": 1.0, "dark": 1.0, "joelho": 1.0, "cargo": 1.0, "cinto": 1.0,
		"punho": 1.0, "bolsos": 1.0, "bolso_tras": 1.0, "rar": "epico", "bp": "s1_ca_exercito", "g": "f", "corte": "9.5_0.25_0_w106"},
	"couro_ecologico_f": {"name": "Calça Couro Ecológico", "desc": "Calça de couro ecológico preta com brilho, cintura alta franzida e cinto fino",
		"sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "tex": "res://assets/outfit/tecido_couro_ecologico_f.png", "esc": 20.0, "cinto": 0.0,
		"cordao": 0.0, "cinto_cor": Color(0.2, 0.075, 0.028, 1.6), "bolsos": 1.0, "bolso_tras": 0.0, "brilho": 0.9, "rar": "raro", "price": 1300, "g": "f",
		"corte": "12.0_0.60_0_w118"},
	"pescador_listrada_f": {"name": "Calça Pescador Listrada", "desc": "Calça pescador até a canela com listras marinhas azul e branco",
		"tex": "res://assets/outfit/tecido_pescador_listrada_f.png", "esc": 14.4, "sat": 1.0, "dark": 1.0, "joelho": 0.0, "cargo": 0.0, "cinto": 2.0,
		"bolsos": 1.0, "bolso_tras": 0.0, "rar": "comum", "price": 800, "g": "f", "corte": "35.0_1.00_0_w112"},
	"short_paete_dourado_f": {"name": "Short Paetê Dourado", "desc": "Short de cintura baixa coberto de paetês dourados que cintilam", "sat": 1.0,
		"dark": 1.0, "joelho": 0.0, "cargo": 0.0, "tex": "res://assets/outfit/tecido_short_paete_dourado_f.png", "esc": 14.55, "cinto": 2.0, "cordao": 0.0,
		"bolsos": 0.0, "bolso_tras": 0.0, "cintila": 1.0, "rar": "raro", "price": 1200, "g": "f", "corte": "76.0_1.00_0_w106"},
	"pantacourt_veludo_f": {"name": "Pantacourt Veludo Verde",
		"desc": "Pantacourt de veludo verde-garrafa com brilho aveludado e barra larga no meio da canela", "sat": 1.0, "dark": 1.0, "joelho": 0.0,
		"cargo": 0.0, "tex": "res://assets/outfit/tecido_pantacourt_veludo_f.png", "esc": 40.0, "cinto": 2.0, "bolsos": 1.0, "bolso_tras": 0.0,
		"brilho": 0.45, "rar": "raro", "price": 1000, "g": "f", "corte": "26.0_1.00_0_w116_l"},
	# personagem feminina: partes de baixo dos conjuntos
	"macaquinho_jeans_calca_f": {"name": "Macaquinho Jeans", "desc": "", "rar": "comum", "set": "conjunto_macaquinho_jeans_f", "sat": 1.0, "dark": 1.0,
		"joelho": 0.0, "cargo": 0.0, "tex": "res://assets/outfit/tecido_conjunto_macaquinho_jeans_f.png", "esc": 108.0, "cinto": 0.0, "cordao": 0.0,
		"bolsos": 1.0, "bolso_tras": 1.0, "botoes": 5.0, "g": "f", "corte": "74.0_1.00_0_w117"},
	"macacao_noite_calca_f": {"name": "Macacão Noite Dourada", "desc": "", "rar": "raro", "set": "conjunto_macacao_noite_f", "sat": 1.0, "dark": 1.0,
		"joelho": 0.0, "cargo": 0.0, "tex": "res://assets/outfit/tecido_conjunto_macacao_noite_f.png", "esc": 108.0, "cinto": 0.0, "cordao": 0.0,
		"bolsos": 0.0, "bolso_tras": 0.0, "brilho": 0.7, "g": "f", "corte": "8.0_1.00_0_w117_l"},
	"sereia_calca_f": {"name": "Sereia Abissal", "desc": "", "rar": "lendario", "set": "conjunto_sereia_abissal_f",
		"shader": "res://assets/outfit/sereia_calca.gdshader", "joelho": 0.0, "cargo": 0.0, "cinto": 0.0, "bolsos": 0.0, "bolso_tras": 0.0, "cordao": 0.0,
		"tex": "res://assets/outfit/tecido_basico.png", "esc": 30.0, "g": "f", "corte": "64.0_1.00_0_w114_j"},
}
const WAIST := 110.0       # altura do cós da calça (cm, medidas de referência): cobre a cueca do personagem
const CUFF := 9.5          # barra da calça (logo acima do tornozelo)
const HEM := 93.0          # altura da barra (cm, pose de descanso; tools/make_roupas.py e os shaders usam a mesma)
const SLEEVE := 19.0       # comprimento da manga a partir do ombro (cm)
## personagem feminina: o corpo dela é levado para as mesmas medidas de referência (osso por osso), então barra, gola,
## manga e barra da calça caem no mesmo lugar do corpo; o cós cobre a calcinha
const WAIST_F := 110.0
## calça com a barra acima disso (cm) é curta (short/bermuda: a barra abre um pouco); tools/make_roupas.py e
## tools/pano_rig.gd usam o mesmo limite. As do masculino (9,5, 17, 52, 54) ficam do mesmo lado de sempre
const CURTA := 45.0
## regata (manga 0): o pano fica até |x| = CAVA_X no alto do ombro (cobre a alça do sutiã da personagem feminina) e abre
## 0,3 cm por cm para baixo; debaixo do braço a cava desce até CAVA_Z
const CAVA_X := 14.5
const CAVA_Z := 140.5
## o fundo de um decote nunca fica abaixo disso (cm): o bojo do sutiã dela começa logo embaixo
const GOLA_MIN := 137.0
## decotes do corte (corte_cam "gola"): o índice vai para o shader da camiseta (uniform gola.x)
const GOLAS := ["", "v", "u", "q", "a"]
## ossos de cada peça: a pele presa neles entra no corte, a dos outros fica de fora. Na camiseta as coxas entram também:
## a barra é que corta (sem elas a camiseta descia em "V" no meio do quadril)
const OSSOS_CAMISA := {"Hips": true, "Spine": true, "Spine1": true, "Spine2": true, "Neck": true, "LeftShoulder": true,
	"RightShoulder": true, "LeftArm": true, "RightArm": true, "LeftUpLeg": true, "RightUpLeg": true}
const OSSOS_CALCA := {"Hips": true, "Spine": true, "Spine1": true, "LeftUpLeg": true, "RightUpLeg": true, "LeftLeg": true,
	"RightLeg": true}

## Corte das peças da personagem feminina ("corte" no catálogo = sufixo da malha pronta; tools/make_roupas.py tem a mesma
## conta em Python). Camisa: <manga>[_b<barra>][_g<v|u|q|a><n>][_j|_x]
##   manga: cm a partir do ombro (0 = regata: cava no ombro); b: altura da barra (cm; sem = HEM; 112-124 cropped, 82-90
##   túnica); g: decote em V, U (redondo) ou quadrado com o fundo em z = n, ou gola alta n cm acima da careca (sem = gola
##   careca); j = justa, x = oversized. Também lê o "_recorte" das chaves do masculino
static func corte_cam(s: String) -> Dictionary:
	var p := s.split("_", false)
	var c := {"slv": p[0].to_float() if p.size() > 0 else SLEEVE, "barra": HEM, "gola": "", "gola_n": 0.0, "ajuste": "",
		"recorte": false}
	for i in range(1, p.size()):
		var k := p[i]
		if k == "recorte":
			c["recorte"] = true
		elif k == "j" or k == "x":
			c["ajuste"] = k
		elif k.begins_with("b") and k.length() > 1:
			c["barra"] = k.substr(1).to_float()
		elif k.begins_with("g") and k.length() > 2:
			c["gola"] = k.substr(1, 1)
			c["gola_n"] = k.substr(2).to_float()
	return c

## Calça: <barra %.1f>_<solta %.2f>_<dentro 0|1>[_w<cós>][_j|_l][_f<flare>]
##   barra, folga embaixo e por dentro do cano como sempre; w: altura do cós (cm; sem = WAIST_F; mínimo 106 por causa da
##   calcinha); j = legging/skinny (justa do cós ao tornozelo), l = pantalona (larga do quadril para baixo); f: flare (abre n
##   cm do joelho para baixo)
static func corte_cal(s: String) -> Dictionary:
	var p := s.split("_", false)
	var c := {"cuff": p[0].to_float() if p.size() > 0 else CUFF, "solta": p[1].to_float() if p.size() > 1 else 1.0,
		"dentro": p.size() > 2 and p[2] == "1", "cos": WAIST_F, "tipo": "", "flare": 0.0}
	for i in range(3, p.size()):
		var k := p[i]
		if k == "j" or k == "l":
			c["tipo"] = k
		elif k.begins_with("w") and k.length() > 1:
			c["cos"] = k.substr(1).to_float()
		elif k.begins_with("f") and k.length() > 1:
			c["flare"] = k.substr(1).to_float()
	return c

## função de corte de uma malha pronta pelo nome dela ("camiseta_<...>" ou "calca_<...>", sem ".res"): a mesma que
## shirt_mesh/vestir_calca usam quando falta a malha pronta; tools/build_roupas.gd corta as malhas prontas com ela
static func corte_fn(chave: String, ch := "m") -> Callable:
	if chave.begins_with("camiseta_"):
		var c := corte_cam(chave.substr(9))
		return _shirt_fn.bind(OSSOS_CAMISA, float(c.slv), bool(c.recorte), ch, c)
	var k := corte_cal(chave.substr(6))
	return _pants_fn.bind(OSSOS_CALCA, float(k.cuff), float(k.solta), bool(k.dentro), ch, k)

## Medidas de referência (cm, posição de descanso): as roupas (cortes, estampas, bolsos, joelheiras) foram desenhadas nelas.
## O corpo do personagem é levado para essas medidas osso por osso (a junta no lugar da de referência e o osso na mesma
## direção) só para calcular onde ficam os cortes e os desenhos; a malha da roupa continua em cima do corpo de verdade.
const REF_J := {
	"Hips": Vector3(0.0, 0.0, 89.52), "Spine": Vector3(0.0, 0.16, 101.54), "Spine1": Vector3(0.0, 0.86, 116.85),
	"Spine2": Vector3(0.0, 1.97, 132.12), "Neck": Vector3(0.0, 1.22, 152.08), "Head": Vector3(0.0, -0.81, 158.71),
	"LeftShoulder": Vector3(7.28, 2.36, 145.94), "LeftArm": Vector3(21.04, 2.54, 142.81), "LeftForeArm": Vector3(41.61, 1.92, 122.99),
	"LeftHand": Vector3(58.76, -8.09, 104.56), "LeftHandMiddle1": Vector3(64.64, -11.12, 97.65),
	"LeftUpLeg": Vector3(8.84, 0.0, 89.52), "LeftLeg": Vector3(10.95, -1.63, 49.7), "LeftFoot": Vector3(11.7, 1.45, 10.16),
	"LeftToeBase": Vector3(15.11, -11.93, 0.24),
	"RightShoulder": Vector3(-7.28, 2.36, 145.94), "RightArm": Vector3(-21.04, 2.54, 142.81), "RightForeArm": Vector3(-41.61, 1.92, 122.99),
	"RightHand": Vector3(-58.76, -8.09, 104.56), "RightHandMiddle1": Vector3(-64.64, -11.12, 97.65),
	"RightUpLeg": Vector3(-8.84, 0.0, 89.52), "RightLeg": Vector3(-10.95, -1.63, 49.7), "RightFoot": Vector3(-11.7, 1.45, 10.16),
	"RightToeBase": Vector3(-15.11, -11.93, 0.24),
}
## osso -> filho que dá a direção do osso
const REF_CHILD := {
	"Hips": "Spine", "Spine": "Spine1", "Spine1": "Spine2", "Spine2": "Neck", "Neck": "Head",
	"LeftShoulder": "LeftArm", "LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "LeftHand": "LeftHandMiddle1",
	"LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "LeftFoot": "LeftToeBase",
	"RightShoulder": "RightArm", "RightArm": "RightForeArm", "RightForeArm": "RightHand", "RightHand": "RightHandMiddle1",
	"RightUpLeg": "RightLeg", "RightLeg": "RightFoot", "RightFoot": "RightToeBase",
}

static var _mesh := {}            # "manga[_recorte]" -> malha da camiseta
static var _shader: Shader = null

static var _pants_mesh := {}      # corte -> malha da calça
static var _pants_shader: Shader = null
static var _shoe_mat := {}        # calçado -> material
static var _sem_pe := {}          # malha do corpo sem a pele que fica dentro das peças vestidas
static var _sem_orelha := {}      # malha da máscara sem as orelhas (com capacete)
static var _adiar := false        # apply_all: corta a pele uma vez só, no fim
## malhas prontas das roupas (tools/make_roupas.py + tools/build_roupas.gd): as do masculino em MALHAS, as da personagem
## feminina em MALHAS_F (mesmos nomes; guardam índices de vértices e ossos do corpo de cada um)
const MALHAS := "res://assets/outfit/malhas"
const MALHAS_F := "res://assets/outfit/malhas_f"
const PANO := preload("res://scripts/pano.gd")
## peça com arquivo próprio que o jogador ainda não baixou (scripts/baixar.gd): fica o visual padrão (sem a peça)
const Baixar = preload("res://scripts/baixar.gd")
const TS = preload("res://scripts/tempo_skin.gd")

## arquivos que a peça pede (estampa, padrão, tecido, shader, malha do calçado): no jogo são sempre res:// e vêm pelo
## load() de sempre; um caminho do disco (o kit de fotos testa peças com arquivos ainda fora do projeto) é lido do
## arquivo, uma vez só
static var _disco := {}           # caminho do disco -> textura ou shader

static func _tex(path: String) -> Texture2D:
	if path.begins_with("res://"):
		return load(path)
	if not _disco.has(path):
		var img := Image.load_from_file(path)
		var tx: Texture2D = null
		if img != null:
			img.generate_mipmaps()
			tx = ImageTexture.create_from_image(img)
		_disco[path] = tx
	return _disco[path]

static func _shader_de(path: String) -> Shader:
	if path.begins_with("res://"):
		return load(path)
	if not _disco.has(path):
		var sh := Shader.new()
		sh.code = FileAccess.get_file_as_string(path)
		_disco[path] = sh
	return _disco[path]

## malha pronta (.res/.tres): o load() aceita também caminho do disco
static func _malha(path: String) -> Mesh:
	return load(path) as Mesh

## roupa que é prêmio do passe só vale depois de coletada; a da loja, depois de comprada; a ganha por tempo no
## DZ ROYALE (scripts/dz_royale), enquanto o tempo não acabar (vencida, sai sozinha do corpo: equipped() volta ao padrão)
static func has(id: String) -> bool:
	var it := info(id)
	if it.is_empty():
		return false
	if it.has("set"):
		return has(String(it.set))
	if temp_ate(id) > TS.now():
		return true
	return permanente(id)

## até quando vale a roupa ganha por tempo (Game.profile.roupa_temp = {id: até quando}; 0 = não tem por tempo)
static func temp_ate(id: String) -> int:
	var T = Game.profile.get("roupa_temp")
	return int((T as Dictionary).get(id, 0)) if T is Dictionary else 0

## é do jogador para sempre (comprada, coletada no passe ou de graça), sem contar a ganha por tempo
static func permanente(id: String) -> bool:
	var it := info(id)
	if it.is_empty():
		return false
	if it.has("set"):
		return permanente(String(it.set))
	if it.has("price") or it.has("dz"):
		var C = Game.profile.get("clothes", [])
		if C is Array and (C as Array).has(id):
			return true
		if not it.has("bp"):          # só da loja; o que é da loja e do passe também vale coletado no passe
			return false
	if not it.has("bp"):
		return true
	var B = Game.profile.get("bp_items", [])
	if B is Array:
		for x in B:
			if x is Dictionary and String((x as Dictionary).get("id", "")) == String(it.bp):
				return true
	return false

## o que o jogador tem (sem as partes de conjunto). ch: só o que serve nesse personagem ("" = o escolhido no perfil);
## "*" = de todos, com a roupa de iniciante contada uma vez só (a da personagem feminina não soma: a conquista
## Colecionador continua igual para todo mundo)
static func owned(ch := "*") -> Array:
	var todos := ch == "*"
	if not todos:
		ch = _ch(ch)
	var out := []
	for id in SETS.keys() + SHIRTS.keys() + PANTS.keys() + SHOES.keys() + BAGS.keys() + ACESS.keys():
		var sid := String(id)
		if not has(sid) or info(sid).has("set"):
			continue
		if todos and is_base(sid) and genero(sid) != "m":
			continue
		if not todos and not serve(sid, ch):
			continue
		out.append(sid)
	return out

## personagem em que a peça serve: "m", "f" ou "" (nos dois: acessórios do rosto e mochilas, feitos para cada corpo).
## Camisa, calça, conjunto (e as partes dele) e calçado sem "g" no catálogo são do masculino
static func genero(id: String) -> String:
	if ACESS.has(id) or BAGS.has(id):
		return ""
	var it := info(id)
	if it.is_empty():
		return ""
	return String(it.get("g", "m"))

## a peça veste nesse personagem? ("" = o escolhido no perfil). Peça desconhecida também passa: quem decide o que fazer
## com ela é quem chama (_vai põe a roupa de iniciante)
static func serve(id: String, ch := "") -> bool:
	var g := genero(id)
	return g == "" or g == _ch(ch)

## "" = o personagem escolhido no perfil
static func _ch(ch: String) -> String:
	if ch == "":
		return DZChar.mine()
	return "f" if ch == "f" else "m"

## personagem de um boneco feito por DZChar.make ("m" ou "f")
static func _kind(root: Node) -> String:
	return "f" if String(root.get_meta("ch", "m")) == "f" else "m"

## roupa de iniciante de cada personagem ("shirt" ou "pants")
static func base(slot: String, ch := "m") -> String:
	if ch == "f":
		return BASE_SHIRT_F if slot == "shirt" else BASE_PANTS_F
	return BASE_SHIRT if slot == "shirt" else BASE_PANTS

## partes que dependem do corpo: cada personagem guarda as suas (a feminina em "outfit_f"); óculos, máscara e mochila
## servem nos dois e ficam em "outfit"
const POR_CORPO := ["shirt", "pants", "set", "shoes"]
static func _chave(slot: String, ch: String) -> String:
	return "outfit_f" if ch == "f" and slot in POR_CORPO else "outfit"

## à venda na loja (conjuntos primeiro)
static func for_sale() -> Array:
	var out := []
	for D in [SETS, SHIRTS, PANTS, SHOES, BAGS, ACESS]:
		for id in D:
			if (D[id] as Dictionary).has("price") or (D[id] as Dictionary).has("dz"):
				out.append(String(id))
	return out

## compra: com dinheiro (as notas, "price") ou com Moedas DZ ("dz", as lendárias); false se não der ou já tiver
static func buy(id: String) -> bool:
	var it := info(id)
	if permanente(id):            # a ganha por tempo pode ser comprada (fica para sempre)
		return false
	if it.has("dz"):
		if int(Game.profile.get("dz", 0)) < int(it.dz):
			return false
		Game.profile["dz"] = int(Game.profile.get("dz", 0)) - int(it.dz)
	elif it.has("price"):
		if int(Game.profile.coins) < int(it.price):
			return false
		Game.profile.coins = int(Game.profile.coins) - int(it.price)
	else:
		return false
	var C = Game.profile.get("clothes", [])
	if not (C is Array):
		C = []
	(C as Array).append(id)
	Game.profile["clothes"] = C
	Game.save()
	return true

static func slot_of(id: String) -> String:
	if ACESS.has(id):
		return String(ACESS[id].slot)
	if BAGS.has(id):
		return "bag"
	if SETS.has(id):
		return "set"
	if SHOES.has(id):
		return "shoes"
	return "pants" if PANTS.has(id) else "shirt"

static func info(id: String) -> Dictionary:
	if ACESS.has(id):
		return ACESS[id]
	if BAGS.has(id):
		return BAGS[id]
	if SETS.has(id):
		return SETS[id]
	if SHOES.has(id):
		return SHOES[id]
	if PANTS.has(id):
		return PANTS[id]
	return SHIRTS.get(id, {})

## roupa do passe pelo id do prêmio ("" se não for roupa). Com uma versão de cada personagem para o mesmo prêmio, a que
## serve no personagem ch ("" = o escolhido no perfil); sem nenhuma que sirva, a primeira
static func by_bp(bp_id: String, ch := "") -> String:
	var primeira := ""
	for D in [SETS, SHIRTS, PANTS, SHOES]:
		for id in D:
			if String((D[id] as Dictionary).get("bp", "")) == bp_id:
				if serve(String(id), ch):
					return String(id)
				if primeira == "":
					primeira = String(id)
	return primeira

## o que está vestido em cada parte ("shirt", "pants", "shoes", "set"). Com um conjunto vestido, a camisa e a calça
## são as partes dele (assim a rede, o pódio e o espectador já mostram o conjunto sem nada a mais).
## ch: de qual personagem ("" = o escolhido no perfil; camisa, calça, conjunto e calçado são de cada um)
static func equipped(slot := "shirt", ch := "") -> String:
	ch = _ch(ch)
	var o = Game.profile.get(_chave(slot, ch), {})
	if not (o is Dictionary):
		o = {}
	if slot == "shirt" or slot == "pants":
		var st := String(o.get("set", ""))
		if st != "" and SETS.has(st) and has(st) and serve(st, ch):
			return String(SETS[st].top if slot == "shirt" else SETS[st].bottom)
	# antes cada nível tinha a sua skin ("bag1"/"bag2"/"bag3"): fica a primeira que estava vestida
	if slot == "bag" and not o.has("bag"):
		for k in ["bag1", "bag2", "bag3"]:
			if String(o.get(k, "")) != "" and has(String(o[k])):
				return String(o[k])
	# roupa que saiu do jogo (ou do passe e ainda não coletada) não fica vestida; nem a do outro personagem (perfil velho)
	var id := String(o.get(slot, ""))
	if id != "" and (not has(id) or not serve(id, ch)):
		id = ""
	# em cima e embaixo nunca fica vazio: sem outra peça vai a de iniciante (também na rede, no pódio e no fim da partida)
	if id == "" and (slot == "shirt" or slot == "pants"):
		return base(slot, ch)
	return id

## é peça da roupa de iniciante de algum personagem (não sai do corpo: no vestuário fica EQUIPADO, sem REMOVER)
static func is_base(id: String) -> bool:
	return id == BASE_SHIRT or id == BASE_PANTS or id == BASE_SHIRT_F or id == BASE_PANTS_F

## a peça que vai mesmo para o corpo: a de iniciante no lugar de nada, de peça que este jogo não conhece (saiu do jogo,
## ou é de uma versão mais nova), de peça ainda não baixada e de peça do outro personagem (rede, perfil velho: a malha
## é feita no corpo de um só); NU tira de verdade (só as fotos dos ícones)
static func _vai(id: String, D: Dictionary, inic: String, ch := "m") -> String:
	if id == NU:
		return ""
	if id == "" or not D.has(id) or not Baixar.roupa(id) or not serve(id, ch):
		return inic
	return id

## veste a roupa de iniciante (DZChar.make: todo personagem já nasce com ela; a escolhida entra por cima depois)
static func vestir_base(root: Node3D) -> void:
	if _body(root) == null:
		return
	var ch := _kind(root)
	_adiar = true
	apply(root, base("shirt", ch))
	apply_pants(root, base("pants", ch))
	_adiar = false
	_pele(_body(root))

## ch: de qual personagem ("" = o escolhido no perfil); peça que não serve nele não é gravada
static func set_equipped(id: String, slot := "", ch := "") -> void:
	ch = _ch(ch)
	if id != "" and not serve(id, ch):
		return
	var sl := slot if slot != "" else slot_of(id)
	var k := _chave(sl, ch)
	var o = Game.profile.get(k, {})
	if not (o is Dictionary):
		o = {}
	o[sl] = id
	if id != "" and (sl == "shirt" or sl == "pants"):
		o["set"] = ""                 # vestir camisa ou calça avulsa tira o conjunto
	# máscara que cobre o rosto todo não deixa lugar para óculos: vestir uma tira a outra
	if id != "" and sl == "mascara" and cobre_rosto(id):
		o["oculos"] = ""
	elif id != "" and sl == "oculos" and cobre_rosto(String(o.get("mascara", ""))):
		o["mascara"] = ""
	Game.profile[k] = o
	Game.save()

## skin de mochila que o jogador vestiu ("" = original); vale para qualquer nível
static func bag_skin(_lv := 0) -> String:
	var id := equipped("bag")
	return String(BAGS[id].skin) if BAGS.has(id) else ""

## veste tudo o que está no perfil para o personagem desse boneco (o calçado antes da calça: com coturno a calça vai
## por dentro do cano)
static func apply_all(root: Node3D) -> void:
	var ch := _kind(root)
	_adiar = true
	apply(root, equipped("shirt", ch))
	apply_shoes(root, equipped("shoes", ch))
	apply_pants(root, equipped("pants", ch))
	_adiar = false
	var body := _body(root)
	if body:
		_pele(body)
	apply_acc_code(root, acc_code())

# ---------------- acessórios do rosto (óculos e máscara) ----------------
static var _acc_mats := {}        # "id/superfície" -> material (um só para todos que usam)

## o que está no rosto, para mandar pela rede: "óculos|máscara" (ids; vazio = nada)
static func acc_code() -> String:
	var m := equipped("mascara")
	return ("" if cobre_rosto(m) else equipped("oculos")) + "|" + m

## máscara que cobre o rosto todo ("rosto" no catálogo): não dá para usar óculos com ela
static func cobre_rosto(id: String) -> bool:
	return ACESS.has(id) and bool((ACESS[id] as Dictionary).get("rosto", false))

## veste os acessórios de um código de acc_code() (de outro jogador); só troca o que mudou
static func apply_acc_code(root: Node3D, code: String) -> void:
	var p := code.split("|")
	var masc := p[1] if p.size() > 1 else ""
	for i in 2:
		var slot := "oculos" if i == 0 else "mascara"
		var id := p[i] if i < p.size() else ""
		if not Baixar.roupa(id):
			id = ""
		# óculos não vão com máscara de rosto inteiro (a máscara ganha)
		if i == 0 and cobre_rosto(masc) and Baixar.roupa(masc):
			id = ""
		if String(root.get_meta("ac_" + slot, "-")) != id:
			apply_acc(root, slot, id)

## acessório no lugar dele ("oculos" ou "mascara"; id "" tira). Malha própria presa só no osso da cabeça: vira com
## ela e some junto na 1ª pessoa. Sem sombra (peça pequena: o celular desenha menos)
static func apply_acc(root: Node3D, slot: String, id: String) -> void:
	var body := _corpo(root)
	if body == null:
		return
	var nm := "Oculos" if slot == "oculos" else "Mascara"
	var old: Node = body.get_parent().get_node_or_null(nm)
	if old:
		old.get_parent().remove_child(old)
		old.queue_free()
	var on := id != "" and ACESS.has(id) and String(ACESS[id].slot) == slot and Baixar.roupa(id)
	# malha que ainda não foi feita para esse personagem (máscara só com a do masculino): fica sem a peça
	var malha: Mesh = null
	if on:
		var arq := "res://assets/outfit/acess/%s_%s.res" % [ACESS[id].modelo, "f" if _kind(root) == "f" else "m"]
		if ResourceLoader.exists(arq):
			malha = load(arq) as Mesh
		on = malha != null
	root.set_meta("ac_" + slot, id if on else "")
	# máscara de rosto inteiro e óculos não vão juntos: o que entra tira o outro (no vestuário mostra o que vai ficar)
	if on:
		var outro := ""
		if slot == "mascara" and cobre_rosto(id):
			outro = "Oculos"
		elif slot == "oculos" and cobre_rosto(String(root.get_meta("ac_mascara", ""))):
			outro = "Mascara"
		var o2: Node = body.get_parent().get_node_or_null(outro) if outro != "" else null
		if o2:
			o2.get_parent().remove_child(o2)
			o2.queue_free()
			root.set_meta("ac_oculos" if outro == "Oculos" else "ac_mascara", "")
	if on:
		var it: Dictionary = ACESS[id]
		var mi := MeshInstance3D.new()
		mi.name = nm
		mi.mesh = malha
		mi.set_meta("modelo", String(it.modelo))
		mi.set_meta("acess", id)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# de longe o Godot troca para a versão simplificada da malha: a da máscara afundava no rosto (a pele aparecia
		# por cima na boca e no queixo, pior na qualidade Baixa) e a armação fina dos óculos sumia. Peça pequena: só
		# simplifica quando o erro fica 6x menor que o limite da qualidade (na Baixa, 1 pixel)
		mi.lod_bias = 6.0
		mi.skin = _skin_cabeca(body, Vector3.ZERO)
		body.get_parent().add_child(mi)
		mi.skeleton = mi.get_path_to(skel(body))
		for si in mi.mesh.get_surface_count():
			mi.set_surface_override_material(si, _acc_mat(id, mi.mesh.surface_get_name(si)))
		if slot == "mascara":
			acc_capacete(root)
	_assenta(body)

## com capacete a máscara fica sem as partes que passam por cima da cabeça (superfícies "orelha": orelhas de bicho), que
## atravessariam o casco; sem capacete elas voltam. scripts/equip.gd chama quando o capacete entra ou sai
static func acc_capacete(root: Node3D) -> void:
	var body := _corpo(root)
	if body == null:
		return
	var ms := body.get_parent().get_node_or_null("Mascara") as MeshInstance3D
	if ms == null or ms.mesh == null:
		return
	var cheia: ArrayMesh = ms.get_meta("malha_cheia", ms.mesh)
	var alvo: ArrayMesh = cheia
	if int(root.get_meta("capacete", 0)) > 0:
		var k := cheia.resource_path if cheia.resource_path != "" else str(cheia.get_instance_id())
		if not _sem_orelha.has(k):
			_sem_orelha[k] = _sem_superficies(cheia, ["orelha"])
		alvo = _sem_orelha[k]
	if ms.mesh == alvo:
		return
	ms.set_meta("malha_cheia", cheia)
	ms.mesh = alvo
	var id := String(ms.get_meta("acess", ""))
	for si in alvo.get_surface_count():
		ms.set_surface_override_material(si, _acc_mat(id, alvo.surface_get_name(si)) if ACESS.has(id) else null)

## cópia da malha sem as superfícies desses nomes (com os níveis de detalhe); sem nenhuma delas devolve a mesma malha
static func _sem_superficies(m: ArrayMesh, nomes: Array) -> ArrayMesh:
	var tem := false
	for si in m.get_surface_count():
		tem = tem or nomes.has(m.surface_get_name(si))
	if not tem:
		return m
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		if nomes.has(m.surface_get_name(si)):
			continue
		var a: Array = m.surface_get_arrays(si)
		var nv: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var lods := {}
		for l in RenderingServer.mesh_get_surface(m.get_rid(), si).get("lods", []):
			var raw: PackedByteArray = l.get("index_data", PackedByteArray())
			var idx := PackedInt32Array()
			if nv <= 65536:
				idx.resize(raw.size() / 2)
				for k in idx.size():
					idx[k] = raw.decode_u16(k * 2)
			else:
				idx = raw.to_int32_array()
			lods[float(l.get("edge_length", 0.0))] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, m.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_name(out.get_surface_count() - 1, m.surface_get_name(si))
	for k in m.get_meta_list():
		out.set_meta(k, m.get_meta(k))
	return out

## óculos com máscara: anda o quanto a máscara pede para esse óculos (fica apoiado por cima do pano); sem máscara volta
static func _assenta(body: MeshInstance3D) -> void:
	var oc := body.get_parent().get_node_or_null("Oculos") as MeshInstance3D
	if oc == null:
		return
	var off := Vector3.ZERO
	var ms := body.get_parent().get_node_or_null("Mascara") as MeshInstance3D
	if ms and ms.mesh and ms.mesh.has_meta("sobre"):
		off = (ms.mesh.get_meta("sobre") as Dictionary).get(String(oc.get_meta("modelo", "")), Vector3.ZERO)
	if not oc.has_meta("off") or Vector3(oc.get_meta("off")) != off:
		oc.set_meta("off", off)
		oc.skin = _skin_cabeca(body, off)

## Skin do acessório: um osso só, o da cabeça, com a mesma pose de ligação do corpo (e o deslocamento off, cm no espaço
## da malha, antes de ir para o osso)
static func _skin_cabeca(body: MeshInstance3D, off: Vector3) -> Skin:
	var bs: Skin = body.skin
	var s3 := skel(body)
	var hi := s3.find_bone("Head") if s3 else -1
	var pose := Transform3D()
	if bs:
		for i in bs.get_bind_count():
			var bn := String(bs.get_bind_name(i))
			if (bn != "" and bn == "Head") or (bn == "" and bs.get_bind_bone(i) == hi):
				pose = bs.get_bind_pose(i)
				break
	var sk := Skin.new()
	sk.add_bind(hi, pose * Transform3D(Basis(), off))
	return sk

## material de uma superfície do acessório (cores do catálogo em sRGB; o shader recebe linear)
static func _acc_mat(id: String, sname: String) -> Material:
	var key := id + "/" + sname
	if _acc_mats.has(key):
		return _acc_mats[key]
	var M: Dictionary = (ACESS[id].mat as Dictionary).get(sname, {})
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/outfit/lente.gdshader" if sname == "lente" else "res://assets/outfit/acess.gdshader")
	if M.has("shader"):                        # peças especiais (raras e lendárias): acess_fx, lente_holo
		mat.shader = load(String(M.shader))
	for k in M:
		if k == "shader":
			continue
		var v = M[k]
		if v is Color:
			var c: Color = v
			var l := c.srgb_to_linear()
			if k in ["cima", "baixo"]:
				v = Vector4(l.r, l.g, l.b, c.a)              # opacidade da lente
			elif k in ["borda", "borda_pt", "ponta"]:
				v = Vector4(l.r, l.g, l.b, c.a)              # largura ou distância (cm)
			else:
				v = Vector3(l.r, l.g, l.b)
		elif k in ["tex", "tex_luz"]:
			v = load(String(v))
		mat.set_shader_parameter(k, v)
	if M.has("malha_cm"):
		mat.set_shader_parameter("malha", load("res://assets/outfit/malha.png"))
	_acc_mats[key] = mat
	return mat

## começo da partida: desenha os dois shaders dos acessórios (armação/pano e lente) uma vez, minúsculos, na frente da
## câmera (meio segundo). Assim o celular monta os shaders no carregamento, e não na hora em que aparece alguém de
## óculos ou máscara no meio de uma briga. Os materiais ficam guardados em _acc_mats (o shader montado não se perde)
static func warm_acc(host: Node) -> void:
	if not host.is_inside_tree():
		return
	var cam := host.get_viewport().get_camera_3d()
	if cam == null:
		return
	# os dois shaders de sempre e cada shader especial (raros e lendários) uma vez
	var pares := [["oculos_esportivo_espelhado", "armacao"], ["oculos_esportivo_espelhado", "lente"]]
	var vistos := {}
	for aid in ACESS:
		if not Baixar.roupa(String(aid)):
			continue
		var mats: Dictionary = ACESS[aid].get("mat", {})
		for sn in mats:
			var sh := String((mats[sn] as Dictionary).get("shader", ""))
			if sh != "" and not vistos.has(sh):
				vistos[sh] = true
				pares.append([String(aid), String(sn)])
	for par in pares:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 0.0004
		var mi := MeshInstance3D.new()
		mi.name = "AquecerAcess_" + String(par[1])
		mi.mesh = q
		mi.material_override = _acc_mat(String(par[0]), String(par[1]))
		mi.position = Vector3(0, 0, -0.6)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(mi)
		cam.get_tree().create_timer(0.5).timeout.connect(mi.queue_free)

## malha do corpo de qualquer personagem (para os acessórios: a personagem feminina também usa)
static func _corpo(root: Node) -> MeshInstance3D:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if n.name == "RB_Body":
			return n
	return null

## calça (id "" = a de iniciante; NU tira de verdade, só nas fotos dos ícones)
static func apply_pants(root: Node3D, id: String) -> void:
	var ch := _kind(root)
	id = _vai(id, PANTS, base("pants", ch), ch)
	vestir_calca(root, id, PANTS.get(id, {}))

## veste a calça descrita por it (uma peça de PANTS; o kit de fotos manda peças que ainda não estão no catálogo, com
## caminhos do disco); it vazio = sem calça
static func vestir_calca(root: Node3D, id: String, it: Dictionary) -> void:
	var ch := _kind(root)
	var body: MeshInstance3D = _body(root)
	if body == null:
		return
	var old: Node = body.get_parent().get_node_or_null("Calca")
	if old:
		old.get_parent().remove_child(old)
		old.queue_free()
	PANO.tirar(root, "cal")
	root.set_meta("calca", id if PANTS.has(id) else "")
	if it.is_empty():
		_pele(body)
		return
	# corte da personagem feminina (barra, folga, cós e modelo saem dele); sem corte, cuff e solta do catálogo
	var cc := corte_cal(String(it.corte)) if it.has("corte") else {}
	var cuff := float(cc.cuff) if it.has("corte") else float(it.get("cuff", CUFF))
	var solta := float(cc.solta) if it.has("corte") else float(it.get("solta", 1.0))
	# com bota (cano alto) a calça comprida entra no cano (a bermuda fica como está); com tênis de cano baixo e chinelo
	# ela fica por fora, como sempre
	var dentro := _dentro_do_cano(root) and cuff < 30.0
	if dentro:
		cuff = 17.0
	var key := "%.1f|%.2f|%d" % [cuff, solta, int(dentro)]
	var suf := "%.1f_%.2f_%d" % [cuff, solta, int(dentro)]       # malha pronta: calca_<suf>.res
	if it.has("corte"):
		# o corte da peça; por dentro do cano, barra 17 e dentro 1 com o resto do corte igual (9.5_1.00_0_w117_j ->
		# 17.0_1.00_1_w117_j)
		var tk := String(it.corte).split("_")
		if dentro and tk.size() >= 3:
			tk[0] = "17.0"
			tk[2] = "1"
		suf = "_".join(tk)
		key = suf
		cc = corte_cal(suf)
	if ch != "m":
		key = ch + "|" + key            # cada personagem tem as suas malhas (feitas no corpo dele)
	var pronta := "%s/calca_%s.res" % [malhas(ch), suf]
	if not _pants_mesh.has(key) and ResourceLoader.exists(pronta):
		_pants_mesh[key] = load(pronta)
	if not _pants_mesh.has(key):
		_pants_mesh[key] = _cut_mesh(body, _pants_fn.bind(OSSOS_CALCA, cuff, solta, dentro, ch, cc))
	var cos := float(cc.cos) if it.has("corte") else waist(ch)
	var mi := MeshInstance3D.new()
	mi.name = "Calca"
	mi.set_meta("cos", cos)             # _sob: a barra da camiseta fica abaixo do cós?
	mi.mesh = _pants_mesh[key]
	mi.skin = body.skin
	body.get_parent().add_child(mi)
	mi.skeleton = mi.get_path_to(skel(body))
	var mat := ShaderMaterial.new()
	if _pants_shader == null:
		_pants_shader = load("res://assets/outfit/calca.gdshader")
	mat.shader = _shader_de(String(it.shader)) if it.has("shader") else _pants_shader
	mat.set_shader_parameter("parte", 1.0)
	mat.set_shader_parameter("camo", _tex(String(it.get("tex", "res://assets/outfit/camuflado.png"))))
	mat.set_shader_parameter("malha", load("res://assets/outfit/malha.png"))
	mat.set_shader_parameter("cuff", cuff)
	mat.set_shader_parameter("waist", cos)
	if ch == "f":
		mat.set_shader_parameter("acabamento", 1.0)     # borda do cós sem degrau, vivo só do lado de fora
	for k in ["esc", "sat", "dark", "joelho", "cargo", "cinto", "punho", "bolsos", "bolso_tras", "cordao", "brilho", "cintila",
			"botoes", "desfiado"]:
		if it.has(k):
			mat.set_shader_parameter(k, float(it[k]))
	if it.has("cinto_cor"):
		# cinto fino: cor linear + largura (cm) no 4º número (Color ou lista de 4)
		var cc4 = it.cinto_cor
		if cc4 is Array:
			cc4 = Vector4(float(cc4[0]), float(cc4[1]), float(cc4[2]), float(cc4[3]))
		elif cc4 is Color:
			cc4 = Vector4(cc4.r, cc4.g, cc4.b, cc4.a)
		mat.set_shader_parameter("cinto_cor", cc4)
	if it.has("vivo"):
		var v: Color = it.vivo
		mat.set_shader_parameter("vivo", Vector4(v.r, v.g, v.b, v.a))
	mi.material_override = mat
	PANO.vestir(root, mi, "cal", mat)
	_sob(body)
	_pele(body)

## calça por baixo da camiseta: perde dela na profundidade da barra da camiseta para cima ("sob" e "sob_z" em
## calca.gdshader, calca_aquarela.gdshader e supernova.gdshader); sem camiseta, ou com a barra dela acima do cós (cropped:
## nada cobre o cós e a pele da barriga aparecia por ele), fica como é
static func _sob(body: MeshInstance3D) -> void:
	var cal := body.get_parent().get_node_or_null("Calca") as MeshInstance3D
	if cal == null or not (cal.material_override is ShaderMaterial):
		return
	var cam := body.get_parent().get_node_or_null("Camiseta")
	var bz := float(cam.get_meta("barra", HEM)) if cam != null else HEM
	var sob := cam != null and bz < float(cal.get_meta("cos", WAIST)) + 1.0
	var m := cal.material_override as ShaderMaterial
	m.set_shader_parameter("sob", 1.0 if sob else 0.0)
	m.set_shader_parameter("sob_z", bz)

## pasta das malhas prontas de cada personagem
static func malhas(ch := "m") -> String:
	return MALHAS_F if ch == "f" else MALHAS

## cós da calça de cada personagem (cm, medidas de referência)
static func waist(ch := "m") -> float:
	return WAIST_F if ch == "f" else WAIST

## calça: do cós (WAIST) até a barra (CUFF); fica mais solta da coxa para baixo e abre um pouco na barra
## c: corte da personagem feminina (corte_cal: cós, legging/skinny, pantalona, flare); vazio = o de sempre
static func _pants_fn(p: Vector3, bname: String, legs: Dictionary, cuff := CUFF, solta := 1.0, dentro := false, ch := "m", c := {}) -> PackedFloat32Array:
	if not legs.has(bname):
		return PackedFloat32Array()
	# o cós sobe um pouco atrás (cobre a cueca nas costas)
	var f := minf(float(c.get("cos", waist(ch))) + 2.5 * smoothstep(0.0, 8.0, p.y) - p.z, p.z - cuff)
	# calça larga de combate: justa no cós, solta na coxa, mais ainda do joelho para baixo (jogger: fecha no tornozelo)
	var off := 0.7 + 1.5 * smoothstep(96.0, 84.0, p.z) + 0.4 * solta * smoothstep(52.0, 44.0, p.z) + 0.9 * solta * smoothstep(32.0, cuff, p.z)
	if cuff > CURTA:
		off += 0.5 * smoothstep(cuff + 10.0, cuff, p.z)      # short: a barra abre um pouco
	var tipo := String(c.get("tipo", ""))
	if tipo == "j":
		off = 0.3                       # legging/skinny: rente do cós ao tornozelo
	elif tipo == "l":
		off += 2.5 * smoothstep(92.0, 60.0, p.z)              # pantalona: larga do quadril para baixo
	if float(c.get("flare", 0.0)) > 0.0:
		off += float(c.flare) * smoothstep(50.0, cuff, p.z)   # flare: abre do joelho até a barra
	if dentro:
		# por dentro do coturno: justa no cano e um pouco estufada logo acima do colarinho
		off = lerpf(off + 0.6 * smoothstep(31.0, 24.0, p.z), 0.3, smoothstep(23.5, 20.5, p.z))
	if absf(p.x) < 5.0 and p.z < 88.0 and p.z > 60.0:
		off *= 0.6                      # entreperna: menos solta para uma perna não entrar na outra
	return PackedFloat32Array([f, off, 0.0, 0.0])

## calçado (id "" tira): malha própria presa nos ossos da canela, do pé e dos dedos. A pele que fica dentro dele
## sai da malha do corpo (nada atravessa a bota e o celular desenha menos), e a calça comprida vai por dentro do cano.
static func apply_shoes(root: Node3D, id: String) -> void:
	# ainda não baixado, ou do outro personagem (o calçado é feito no pé de um corpo só: no outro furava a pele)
	if not Baixar.roupa(id) or not serve(id, _kind(root)):
		id = ""
	vestir_calcado(root, id, SHOES.get(id, {}))

## veste o calçado descrito por it (uma peça de SHOES; o kit de fotos manda peças que ainda não estão no catálogo, com
## caminhos do disco); it vazio = sem calçado
static func vestir_calcado(root: Node3D, id: String, it: Dictionary) -> void:
	var body: MeshInstance3D = _body(root)
	if body == null:
		return
	for nm in ["Tenis", "Calcado"]:
		var old: Node = body.get_parent().get_node_or_null(nm)
		if old:
			old.get_parent().remove_child(old)
			old.queue_free()
	var on := not it.is_empty()
	var was := _dentro_do_cano(root)
	root.set_meta("calcado", id if on else "")
	root.set_meta("calcado_cano", String(it.get("cano", "alto")) if on else "")
	var m: Mesh = _malha(String(it.mesh)) if on else null
	if on:
		var mi := MeshInstance3D.new()
		mi.name = "Calcado"
		mi.mesh = m
		mi.skin = body.skin
		body.get_parent().add_child(mi)
		mi.skeleton = mi.get_path_to(skel(body))
		mi.material_override = _shoe_material(id, it)
	if _dentro_do_cano(root) != was and String(root.get_meta("calca", "")) != "":
		apply_pants(root, String(root.get_meta("calca")))
	else:
		_pele(body)

## a calça comprida vai por dentro do cano do calçado vestido? (botas e tênis de cano alto: "cano" = "alto", o padrão)
static func _dentro_do_cano(root: Node) -> bool:
	return String(root.get_meta("calcado", "")) != "" and String(root.get_meta("calcado_cano", "alto")) == "alto"

static func _shoe_material(id: String, it: Dictionary) -> Material:
	# o do catálogo fica guardado pelo id; peça de fora (kit de fotos) pelo conteúdo
	var ck := id if SHOES.has(id) and SHOES[id] == it else "%s#%d" % [id, it.hash()]
	if _shoe_mat.has(ck):
		return _shoe_mat[ck]
	var mat := ShaderMaterial.new()
	mat.shader = _shader_de(String(it.shader))
	var t := String(it.tex)
	mat.set_shader_parameter("tex_cor", _tex(t + "_cor.png"))
	mat.set_shader_parameter("tex_relevo", _tex(t + "_relevo.png"))
	mat.set_shader_parameter("tex_orm", _tex(t + "_orm.png"))
	# lendários (coturno_lunar.gdshader e tenis_neon.gdshader): cor e força da luz; no tênis neon também a faixa e a onda
	for k in ["cor_luz", "forca", "cor_faixa", "cor_onda", "forca_faixa", "forca_onda", "vel_onda"]:
		if it.has(k):
			mat.set_shader_parameter(k, it[k])
	_shoe_mat[ck] = mat
	return mat

## troca a malha do corpo pela mesma sem a pele que fica escondida dentro das peças vestidas (camiseta, calça e calçado:
## nada atravessa o pano quando o corpo dobra e o celular desenha menos); sem nenhuma volta a original
static func _pele(body: MeshInstance3D) -> void:
	if _adiar:
		return
	var orig: Mesh = body.get_meta("malha_orig", body.mesh)
	var masks := []
	var ergue := []
	var key := str(orig.get_instance_id())
	for nm in ["Camiseta", "Calca", "Calcado"]:
		var n := body.get_parent().get_node_or_null(nm) as MeshInstance3D
		if n == null or n.mesh == null or not (n.mesh.has_meta("pele_dentro") or n.mesh.has_meta("pele_ergue")):
			continue
		# malha feita para outra versão do corpo (vértices em outra ordem): esconder pelos índices dela abria buracos
		# no lugar errado; fica a pele inteira
		if n.mesh.has_meta("corpo_nv") and not _mesmo_corpo(orig, n.mesh.get_meta("corpo_nv")):
			continue
		if n.mesh.has_meta("pele_dentro"):
			masks.append(n.mesh.get_meta("pele_dentro"))
		if n.mesh.has_meta("pele_ergue"):
			ergue = n.mesh.get_meta("pele_ergue")
		key += "|" + (n.mesh.resource_path if n.mesh.resource_path != "" else str(n.mesh.get_instance_id()))
	if masks.is_empty() and ergue.is_empty():
		if body.mesh != orig:
			body.mesh = orig
		return
	body.set_meta("malha_orig", orig)
	if not _sem_pe.has(key):
		_sem_pe[key] = _cut_feet(orig, masks, ergue)
	body.mesh = _sem_pe[key]

## a malha do corpo tem as superfícies com o número de vértices que a peça pronta guardou (tools/build_roupas.gd)?
static func _mesmo_corpo(orig: Mesh, nvs) -> bool:
	if not (nvs is Array) or (nvs as Array).size() != orig.get_surface_count():
		push_warning("roupa pronta feita para outro corpo: refazer (feminina: tools/refazer_roupas_f.sh)")
		return false
	for si in orig.get_surface_count():
		if orig.surface_get_array_len(si) != int(nvs[si]):
			push_warning("roupa pronta feita para outro corpo: refazer (feminina: tools/refazer_roupas_f.sh)")
			return false
	return true

## cópia da malha do corpo sem os triângulos que têm dois ou três vértices dentro de alguma peça (também nos níveis de
## detalhe); masks = uma lista por peça, cada uma com os vértices escondidos de cada superfície. ergue (chinelo): por
## superfície [vértices, deslocamentos] (cm, espaço da malha): o pé sobe para ficar em cima da sola (os níveis de
## detalhe usam os mesmos vértices, então sobem juntos)
static func _cut_feet(orig: ArrayMesh, masks: Array, ergue := []) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in orig.get_surface_count():
		var a: Array = orig.surface_get_arrays(si)
		if si < ergue.size() and ergue[si] is Array and (ergue[si] as Array).size() == 2:
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = ergue[si][0]
			var dv: PackedVector3Array = ergue[si][1]
			for k in mini(ix.size(), dv.size()):
				if ix[k] >= 0 and ix[k] < V.size():
					V[ix[k]] += dv[k]
			a[Mesh.ARRAY_VERTEX] = V
		var esc := {}
		for mk in masks:
			if si < (mk as Array).size():
				for v in (mk[si] as PackedInt32Array):
					esc[v] = true
		# sai o triângulo com dois ou três cantos escondidos (a malha do corpo tem triângulos compridos: um canto de fora
		# deixava uma lasca de pele lá dentro da roupa, que aparecia quando o pano balança)
		var fica := func(I: PackedInt32Array) -> PackedInt32Array:
			var o := PackedInt32Array()
			for f in range(0, I.size(), 3):
				if int(esc.has(I[f])) + int(esc.has(I[f + 1])) + int(esc.has(I[f + 2])) >= 2:
					continue
				o.append(I[f]); o.append(I[f + 1]); o.append(I[f + 2])
			return o
		a[Mesh.ARRAY_INDEX] = fica.call(a[Mesh.ARRAY_INDEX])
		var nv: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var lods := {}
		for l in RenderingServer.mesh_get_surface(orig.get_rid(), si).get("lods", []):
			var raw: PackedByteArray = l.get("index_data", PackedByteArray())
			var idx := PackedInt32Array()
			if nv <= 65536:
				idx.resize(raw.size() / 2)
				for k in idx.size():
					idx[k] = raw.decode_u16(k * 2)
			else:
				idx = raw.to_int32_array()
			lods[float(l.get("edge_length", 0.0))] = fica.call(idx)
		var fmt: int = orig.surface_get_format(si)
		var fl: int = fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		for sh in [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT]:
			fl |= fmt & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << sh)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, fl)
		out.surface_set_material(si, orig.surface_get_material(si))
		out.surface_set_name(si, orig.surface_get_name(si))
	return out

## veste a camiseta (id "" = a de iniciante; NU tira de verdade, só nas fotos dos ícones) — root é o nó que
## DZChar.make() devolve
static func apply(root: Node3D, id: String) -> void:
	var ch := _kind(root)
	id = _vai(id, SHIRTS, base("shirt", ch), ch)
	vestir_camisa(root, id, SHIRTS.get(id, {}))

## veste a camiseta descrita por it (uma peça de SHIRTS; o kit de fotos manda peças que ainda não estão no catálogo, com
## caminhos do disco); it vazio = sem camiseta
static func vestir_camisa(root: Node3D, id: String, it: Dictionary) -> void:
	var ch := _kind(root)
	var body: MeshInstance3D = _body(root)
	if body == null:
		return
	var old: Node = body.get_parent().get_node_or_null("Camiseta")
	if old:
		old.get_parent().remove_child(old)
		old.queue_free()
	PANO.tirar(root, "cam")
	if it.is_empty():
		_sob(body)
		_pele(body)
		return
	# corte da personagem feminina (manga, barra, decote e ajuste saem dele); sem corte, manga e recorte do catálogo
	var cc := corte_cam(String(it.corte)) if it.has("corte") else {}
	var slv := float(cc.slv) if it.has("corte") else float(it.get("sleeve", SLEEVE))
	var mi := MeshInstance3D.new()
	mi.name = "Camiseta"
	mi.set_meta("peca", id)
	mi.set_meta("barra", float(cc.get("barra", HEM)))         # _sob: a barra fica abaixo do cós da calça?
	mi.mesh = shirt_mesh(body, slv, bool(it.get("recorte", false)), ch, String(it.get("corte", "")))
	mi.skin = body.skin
	body.get_parent().add_child(mi)
	mi.skeleton = mi.get_path_to(skel(body))
	var mat := ShaderMaterial.new()
	if _shader == null:
		_shader = load("res://assets/outfit/camiseta.gdshader")
	mat.shader = _shader_de(String(it.shader)) if it.has("shader") else _shader
	if it.has("print"):
		mat.set_shader_parameter("estampa", _tex(String(it.print)))
	mat.set_shader_parameter("malha", load("res://assets/outfit/malha.png"))
	mat.set_shader_parameter("sleeve", slv)
	if it.has("corte"):
		# barra, decote (tipo, fundo ou altura) e cava da regata (largura no alto do ombro, fundo debaixo do braço)
		mat.set_shader_parameter("barra", float(cc.barra))
		mat.set_shader_parameter("gola", Vector2(maxi(GOLAS.find(String(cc.gola)), 0), float(cc.gola_n)))
		mat.set_shader_parameter("cava", Vector2(CAVA_X, CAVA_Z) if slv <= 0.0 else Vector2.ZERO)
	for k in ["cintila", "cetim", "costura"]:
		if it.has(k):
			mat.set_shader_parameter(k, float(it[k]))
	if it.has("cor"):
		var c: Color = it.cor
		mat.set_shader_parameter("cor", Vector3(c.r, c.g, c.b))
	for k in ["fr", "br"]:
		if it.has(k):
			mat.set_shader_parameter(k, it[k])
	if it.has("listras"):
		var ls: Color = it.listras
		mat.set_shader_parameter("listras", Vector4(ls.r, ls.g, ls.b, ls.a))
	if it.has("faixa"):
		var fx: Color = it.faixa
		mat.set_shader_parameter("faixa", Vector4(fx.r, fx.g, fx.b, fx.a))
	if it.has("padrao"):
		mat.set_shader_parameter("padrao", _tex(String(it.padrao)))
		mat.set_shader_parameter("pesc", float(it.get("pesc", 40.0)))
	if it.has("manga"):
		var mg: Color = it.manga
		mat.set_shader_parameter("manga", Vector4(mg.r, mg.g, mg.b, 1.0))
	mat.set_shader_parameter("brilho", float(it.get("brilho", 0.0)))
	mi.material_override = mat
	PANO.vestir(root, mi, "cam", mat)
	_sob(body)
	_pele(body)

static func _body(root: Node) -> MeshInstance3D:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if n.name == "RB_Body":
			return n
	return null

## malha da camiseta (feita uma vez e reaproveitada por todos os bonecos do mesmo personagem)
## recorte: com o arco no meio da barra de trás (só as camisetas com "recorte" no catálogo; as outras têm a barra reta)
## corte (peças da personagem feminina): o sufixo da malha pronta (corte_cam), no lugar de manga e recorte
static func shirt_mesh(body: MeshInstance3D, sleeve := SLEEVE, recorte := false, ch := "m", corte := "") -> ArrayMesh:
	var key := corte if corte != "" else "%d%s" % [int(sleeve), "_recorte" if recorte else ""]
	var ck := key if ch == "m" else ch + "|" + key       # cada personagem tem as suas (feitas no corpo dele)
	if _mesh.has(ck):
		return _mesh[ck]
	var pronta := "%s/camiseta_%s.res" % [malhas(ch), key]
	if ResourceLoader.exists(pronta):
		_mesh[ck] = load(pronta)
		return _mesh[ck]
	# sem a malha pronta: corta aqui (sem caimento, sem esconder a pele e sem ossos de pano)
	var fn := corte_fn("camiseta_" + corte, ch) if corte != "" else _shirt_fn.bind(OSSOS_CAMISA, sleeve, recorte, ch)
	_mesh[ck] = _cut_mesh(body, fn)
	return _mesh[ck]

## recorta a pele do boneco (as duas malhas: o peito de cima e o pescoço estão na da cabeça) com a função fn
## (posição de descanso, osso) -> [dentro (> 0), afastamento, balanço, aux] e devolve a malha da roupa
## pano (opcional, por superfície [deslocamento, normal] de cada vértice): o caimento já calculado por tools/make_roupas.py
## em vez do afastamento simples pela normal
static func _cut_mesh(body: MeshInstance3D, fn: Callable, pano: Array = []) -> ArrayMesh:
	var o := {"V": PackedVector3Array(), "N": PackedVector3Array(), "B": PackedInt32Array(), "W": PackedFloat32Array(),
		"UV": PackedVector2Array(), "UV2": PackedVector2Array(), "C": PackedColorArray(), "I": PackedInt32Array()}
	var nb := 4
	var src: Mesh = body.get_meta("malha_orig", body.mesh)       # sempre a malha inteira (com calçado ela vem sem os pés)
	for si in src.get_surface_count():
		var a: Array = src.surface_get_arrays(si)
		nb = _part(a, body, o, fn, pano[si] if si < pano.size() else [])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = o.V
	arr[Mesh.ARRAY_NORMAL] = o.N
	arr[Mesh.ARRAY_BONES] = o.B
	arr[Mesh.ARRAY_WEIGHTS] = o.W
	arr[Mesh.ARRAY_TEX_UV] = o.UV
	arr[Mesh.ARRAY_TEX_UV2] = o.UV2
	arr[Mesh.ARRAY_COLOR] = o.C
	arr[Mesh.ARRAY_INDEX] = o.I
	var m := ArrayMesh.new()
	var fl := 0
	if nb == 8:
		fl = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fl)
	return m

## camiseta: [dentro (> 0), afastamento do corpo, balanço, posição na manga, quanto cai reto]; vazio = osso fora da camiseta
## quem: personagem (a malha pronta da feminina vem do caimento dela; aqui fica a mesma conta de cortes, nas medidas de
## referência)
## c: corte da personagem feminina (corte_cam: barra, decote, justa/oversized; manga 0 = regata); vazio = o de sempre
static func _shirt_fn(p: Vector3, bname: String, torso: Dictionary, slv := SLEEVE, recorte := false, quem := "m", c := {}) -> PackedFloat32Array:
	var sem := slv <= 0.0                # regata: só o osso do braço (o comecinho dele entra na cava)
	# o antebraço entra quando a manga chega perto do cotovelo (a divisa dos pesos do braço e do antebraço fica entre 26 e
	# 34 cm; sem ele a barra da manga de 28 saía serrilhada); as do masculino (19 e 51) ficam como sempre
	var is_arm := bname.ends_with("Arm") and (slv > 22.0 or not bname.ends_with("ForeArm"))
	# feminina, manga comprida: a mão também entra na conta do corte (o punho dela fica logo antes da mão; sem ela o
	# corte entre o antebraço e a mão saía serrilhado). Só o corte: no caimento (tools/make_roupas.py) a mão fica de
	# fora e não se mexe
	if quem == "f" and slv > 30.0 and bname.ends_with("Hand"):
		is_arm = true
	if not is_arm and not torso.has(bname):
		return PackedFloat32Array()
	var barra := float(c.get("barra", HEM))
	var sgn := signf(p.x) if p.x != 0.0 else 1.0
	# manga: distância ao longo do braço a partir do ombro
	var t := (p - Vector3(19.0 * sgn, 1.0, 141.0)).dot(Vector3(21.0 * sgn, -1.0, -20.0).normalized())
	var sleeve := is_arm or (absf(p.x) > 17.0 and p.z > 128.0)
	var collar := _gola_z(p, c)
	var f := minf(p.z - barra - (_hem_rego(p) if recorte else 0.0), collar - p.z)
	var t2 := 0.0
	if sem:
		f = minf(f, _cava_f(p, t, bname.ends_with("Arm")))
	elif sleeve:
		# na manga a barra não corta: no cropped de manga comprida o braço desce abaixo dela e a manga parava antes, com a
		# ponta aberta (tools/make_roupas.py usa a mesma regra)
		f = minf(collar - p.z, slv - t) if t > 0.0 else minf(f, slv - t)
		t2 = clampf(t / slv, 0.0, 1.0)
	var manga := sleeve and t > 0.0 and not sem
	var off: float
	var sway: float
	if manga:
		off = 0.9 + (1.0 if slv < 30.0 else 0.35) * smoothstep(0.3, 1.0, t2)   # manga abre na ponta (a comprida, pouco)
		sway = 0.45 * smoothstep(0.35, 1.0, t2)
	else:
		off = 0.85 + 1.5 * smoothstep(128.0, 100.0, p.z) + 0.9 * smoothstep(barra + 9.0, barra, p.z)
		# o balanço cresce para a barra (no cropped, pelo menos nos 8 cm de cima dela)
		sway = smoothstep(maxf(126.0, barra + 8.0), barra, p.z)
		sway *= sway
	# perto da barra o pano cai reto: não entra por baixo da barriga nem acompanha o volume da cueca
	var cai := 0.0 if manga else smoothstep(barra + 18.0, barra + 6.0, p.z)
	var aj := String(c.get("ajuste", ""))
	if aj == "j":
		# justa: rente ao corpo, sem cair reto e balançando menos
		off = 0.5 + 0.3 * (off - 0.85)
		cai = 0.0
		sway *= 0.5
	elif aj == "x":
		off = off * 1.5 + 0.3           # oversized: mais solta
	return PackedFloat32Array([f, off, sway, t2, cai])

## altura da gola (cm, medidas de referência) no ponto p. Careca (a de sempre): mais baixa na frente, sobe rápido para os
## ombros. Decote (c.gola "v", "u" redondo, "q" quadrado; só na frente, dentro de |x| < 7,5, porque a alça do sutiã da
## personagem feminina fica em |x| 8..14 no alto do ombro) com o fundo em c.gola_n (nunca abaixo de GOLA_MIN); "a" = gola
## alta, c.gola_n cm acima da careca. assets/outfit/camiseta.gdshader desenha a gola canelada com a mesma conta
static func _gola_z(p: Vector3, c := {}) -> float:
	var crew := 150.2 + 0.085 * p.x * p.x - 2.6 * smoothstep(-2.0, -9.0, p.y)
	var g := String(c.get("gola", ""))
	if g == "":
		return crew
	var n := float(c.get("gola_n", 0.0))
	if g == "a":
		return crew + n
	var z0 := maxf(n, GOLA_MIN)
	var ax := absf(p.x)
	var linha := crew
	if g == "v":
		linha = z0 + (153.5 - z0) * ax / 7.5
	elif g == "u":
		linha = z0 + (153.5 - z0) * (ax / 7.5) * (ax / 7.5)
	elif g == "q":
		linha = z0 if ax < 6.5 else z0 + (ax - 6.5) * 12.0
	return crew - smoothstep(-1.0, -6.0, p.y) * maxf(0.0, crew - linha)

## regata (sem manga): campo da cava (> 0 dentro). No tronco o pano fica até |x| = CAVA_X + 0,3 por cm abaixo do alto do
## ombro (z 151) ou abaixo do sovaco (CAVA_Z), com o canto arredondado; no osso do braço só o comecinho (t < 1)
static func _cava_f(p: Vector3, t: float, braco: bool) -> float:
	var xc := CAVA_X + 0.3 * maxf(0.0, 151.0 - p.z)
	if braco:
		return minf(xc - absf(p.x), 1.0 - t)
	return _smax(xc - absf(p.x), CAVA_Z - p.z, 1.5)

## máximo com o canto arredondado (k cm)
static func _smax(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (a - b) / k, 0.0, 1.0)
	return b + (a - b) * h + k * h * (1.0 - h)

## recorte (só nas camisetas com "recorte"): a barra sobe num arco no meio das costas (tools/make_roupas.py usa a mesma
## conta)
static func _hem_rego(p: Vector3) -> float:
	return 2.5 * smoothstep(-1.0, 3.0, p.y) * exp(-pow(p.x / 3.0, 2.0))

## por índice da pele: [giro, junta do corpo, junta de referência] (osso sem medida própria usa a do primeiro pai que tem)
static func _ref_xf(body: MeshInstance3D) -> Array:
	var sk: Skin = body.skin
	var sk3: Skeleton3D = skel(body)
	var jn := {}
	var names := []
	for i in sk.get_bind_count():
		var nm := String(sk.get_bind_name(i))
		if nm == "":
			nm = sk3.get_bone_name(sk.get_bind_bone(i))
		names.append(nm)
		jn[nm] = sk.get_bind_pose(i).affine_inverse().origin
	var out := []
	for nm in names:
		var b: String = nm
		var bi := sk3.find_bone(b)
		while not REF_J.has(b) and bi >= 0:
			bi = sk3.get_bone_parent(bi)
			b = sk3.get_bone_name(bi) if bi >= 0 else ""
		if not REF_J.has(b) or not jn.has(b):
			out.append([Basis(), Vector3.ZERO, Vector3.ZERO])
			continue
		var R := Basis()
		var c: String = REF_CHILD.get(b, "")
		if c != "" and jn.has(c):
			var d0: Vector3 = ((jn[c] as Vector3) - (jn[b] as Vector3)).normalized()
			var d1: Vector3 = ((REF_J[c] as Vector3) - (REF_J[b] as Vector3)).normalized()
			if d0.dot(d1) > -0.999:
				R = Basis(Quaternion(d0, d1))
		out.append([R, jn[b], REF_J[b]])
	return out

static func _part(a: Array, body: MeshInstance3D, o: Dictionary, fn: Callable, pano: Array = []) -> int:
	var oV: PackedVector3Array = o.V
	var oN: PackedVector3Array = o.N
	var oB: PackedInt32Array = o.B
	var oW: PackedFloat32Array = o.W
	var oUV: PackedVector2Array = o.UV
	var oUV2: PackedVector2Array = o.UV2
	var oC: PackedColorArray = o.C
	var oI: PackedInt32Array = o.I
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var B = a[Mesh.ARRAY_BONES]
	var W = a[Mesh.ARRAY_WEIGHTS]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var nb: int = B.size() / V.size()
	var sk: Skin = body.skin
	var sk3: Skeleton3D = skel(body)
	var pd: PackedVector3Array = pano[0] if pano.size() == 2 else PackedVector3Array()
	var pn: PackedVector3Array = pano[1] if pano.size() == 2 else PackedVector3Array()
	var pronto := pd.size() == V.size() and pn.size() == V.size()
	# normal média por posição (vértices repetidos nas costuras da textura recebem o mesmo deslocamento: sem rasgos)
	var nsum := {}
	for i in V.size():
		var k: Vector3i = Vector3i((V[i] * 20.0).round())
		nsum[k] = nsum.get(k, Vector3.ZERO) + N[i]
	# posição e normal nas medidas de referência (mistura dos ossos com os pesos da pele)
	var xf := _ref_xf(body)
	var PR := PackedVector3Array()
	PR.resize(V.size())
	var NR := PackedVector3Array()
	NR.resize(V.size())
	for i in V.size():
		var pr := Vector3.ZERO
		var nr := Vector3.ZERO
		var ws := 0.0
		var n0: Vector3 = (nsum[Vector3i((V[i] * 20.0).round())] as Vector3).normalized()
		# com o caimento pronto, cortes e desenho do pano (dobras, trama, barra, costuras, bolsos, estampa, frente/lado)
		# seguem a posição e a normal do próprio pano, que são lisas. Pela pele, onde o pano passa por cima de um vinco
		# (cós e frente da cueca do modelo, umbigo) vários pontos da pele caem quase no mesmo lugar do pano: o desenho se
		# espremia ali e o contorno do corpo aparecia pela roupa, como um risco transparente
		var vv: Vector3 = V[i]
		if pronto:
			n0 = pn[i]
			vv = V[i] + pd[i]
		for k in nb:
			var w := float(W[i * nb + k])
			if w <= 0.0:
				continue
			var x: Array = xf[int(B[i * nb + k])]
			var rb: Basis = x[0]
			pr += w * (rb * (vv - (x[1] as Vector3)) + (x[2] as Vector3))
			nr += w * (rb * n0)
			ws += w
		PR[i] = pr / ws if ws > 0.0 else vv
		NR[i] = nr.normalized() if ws > 0.0 else n0
	# campo "dentro da camiseta" (> 0 dentro): barra, gola e ponta da manga. Os triângulos que cruzam a costura são cortados
	# exatamente em f = 0, então as bordas saem lisas mesmo com a malha do corpo sendo grossa.
	var F := PackedFloat32Array()
	F.resize(V.size())
	var P := PackedVector3Array()        # posição já afastada do corpo
	P.resize(V.size())
	var NN := PackedVector3Array()
	NN.resize(V.size())
	var U1 := PackedVector2Array()
	U1.resize(V.size())
	var U2 := PackedVector2Array()
	U2.resize(V.size())
	var CC := PackedColorArray()
	CC.resize(V.size())
	for i in V.size():
		var bi := 0
		var bw := -1.0
		for k in nb:
			if float(W[i * nb + k]) > bw:
				bw = W[i * nb + k]
				bi = B[i * nb + k]
		var bname: String = sk.get_bind_name(bi)
		if bname == "":
			bname = sk3.get_bone_name(sk.get_bind_bone(bi))
		var p: Vector3 = V[i]
		var q: Vector3 = PR[i]
		var r: PackedFloat32Array = fn.call(q, bname)
		if r.is_empty():
			F[i] = -4.0
			continue
		F[i] = r[0]
		var n: Vector3 = (nsum[Vector3i((p * 20.0).round())] as Vector3).normalized()
		var d := n
		if r.size() > 4 and r[4] > 0.0 and n.z < 0.0:
			# pano que cai reto: a parte da normal que aponta para baixo vira para fora (a partir do eixo do corpo)
			var hz := minf(-n.z, 1.0) * r[4]
			var rad := Vector3(p.x, p.y, 0.0)
			rad = rad.normalized() if rad.length() > 0.01 else Vector3(n.x, n.y, 0.0).normalized()
			d = Vector3(n.x, n.y, n.z * (1.0 - hz)).lerp(rad, hz * hz).normalized()
		if pronto:
			P[i] = p + pd[i]
			NN[i] = pn[i]
		else:
			P[i] = p + d * r[1]
			NN[i] = n
		U1[i] = Vector2(q.y, r[3])
		U2[i] = Vector2(q.x, q.z)
		var nq: Vector3 = NR[i]
		CC[i] = Color(r[2], nq.y * 0.5 + 0.5, absf(nq.x), 1.0)
	var vid := {}         # vértice de origem -> índice novo
	var eid := {}         # aresta cortada -> índice novo
	var put := func(i: int) -> int:
		if vid.has(i):
			return vid[i]
		var ni := oV.size()
		vid[i] = ni
		oV.append(P[i]); oN.append(NN[i]); oUV.append(U1[i]); oUV2.append(U2[i]); oC.append(CC[i])
		for k in nb:
			oB.append(B[i * nb + k]); oW.append(W[i * nb + k])
		return ni
	var cut := func(i: int, j: int) -> int:      # i dentro, j fora
		var key := Vector2i(i, j)
		if eid.has(key):
			return eid[key]
		var s := F[i] / (F[i] - F[j])
		var ni := oV.size()
		eid[key] = ni
		# o vértice de fora pode não ter atributos (osso fora da camiseta): leva o mesmo afastamento do de dentro
		var pj: Vector3 = P[j] if F[j] > -4.0 else V[j] + (P[i] - V[i])
		var nj: Vector3 = NN[j] if F[j] > -4.0 else NN[i]
		var vj := PR[j]
		oV.append(P[i].lerp(pj, s)); oN.append(NN[i].lerp(nj, s).normalized())
		oUV.append(Vector2(lerpf(U1[i].x, vj.y, s), U1[i].y if F[j] <= -4.0 else lerpf(U1[i].y, U1[j].y, s)))
		oUV2.append(U2[i].lerp(Vector2(vj.x, vj.z), s))
		oC.append(CC[i] if F[j] <= -4.0 else CC[i].lerp(CC[j], s))
		for k in nb:
			oB.append(B[i * nb + k]); oW.append(W[i * nb + k])
		return ni
	for f in range(0, I.size(), 3):
		var tri := [I[f], I[f + 1], I[f + 2]]
		var ins := 0
		for i in tri:
			if F[i] > 0.0:
				ins += 1
		if ins == 0:
			continue
		if ins == 3:
			for i in tri:
				oI.append(put.call(i))
			continue
		# gira o triângulo (mantendo o sentido) para o caso ficar sempre no mesmo lugar
		for r in 3:
			var a0: int = tri[0]
			var a1: int = tri[1]
			var a2: int = tri[2]
			if ins == 1 and F[a0] > 0.0:
				var x0: int = put.call(a0)
				oI.append(x0); oI.append(cut.call(a0, a1)); oI.append(cut.call(a0, a2))
				break
			if ins == 2 and F[a2] <= 0.0:
				var y0: int = put.call(a0)
				var y1: int = put.call(a1)
				var e12: int = cut.call(a1, a2)
				var e02: int = cut.call(a0, a2)
				oI.append(y0); oI.append(y1); oI.append(e12)
				oI.append(y0); oI.append(e12); oI.append(e02)
				break
			tri = [a1, a2, a0]
	o.V = oV; o.N = oN; o.B = oB; o.W = oW; o.UV = oUV; o.UV2 = oUV2; o.C = oC; o.I = oI
	return nb

## esqueleto de uma malha com ossos. No Godot 4.7 o caminho "skeleton" dos modelos importados vem vazio
## (vale o Skeleton3D pai); no 4.3 vinha preenchido. Funciona nos dois casos.
static func skel(mi: MeshInstance3D) -> Skeleton3D:
	if not mi.skeleton.is_empty() and mi.has_node(mi.skeleton):
		var s = mi.get_node(mi.skeleton)
		if s is Skeleton3D:
			return s
	var n: Node = mi.get_parent()
	while n != null and not (n is Skeleton3D):
		n = n.get_parent()
	return n as Skeleton3D
