## SKINS DE ARMA: visual novo de uma arma. A arma continua a mesma (dano, recuo, pente e miras na mesma linha).
##  - Loja (aba ARMAS): compra com Moedas DZ e fica para sempre (Game.profile.gun_skins).
##  - Passe de batalha (tipo "arma"): vai para Game.profile.bp_items com "exp" = até quando vale (some uns dias
##    depois de coletar). Comprar na loja depois deixa para sempre. Sem "days" a do passe é para sempre: coletada, entra
##    em Game.profile.gun_skins como as compradas (on_claim).
##  - "excl": exclusiva de um passe ("passe1" = Dead Pass da Temporada 1): não tem preço (não aparece na loja), compra
##    recusa e nenhuma caixa, presente ou sorteio de lendária dá ela (caixas.gd); só sai coletando o nível do passe.
##  - Equipada por arma em Game.profile.gun_skin {arma: skin}; vencida, a arma volta ao normal sozinha.
##  - O relógio não anda para trás: guarda a maior hora já vista (Game.profile.clk), então atrasar a hora do celular
##    não estica a skin temporária.
##  - "fx": efeito preso na arma (FX: "fogo" = chamas da M4 LABAREDA, "neve" = flocos e névoa fria da KAR98 GLACIAL,
##    "almas" = brasas e fumaça vermelha da SCAR OSSUÁRIO);
##    "mira": mira especial (MIRAS) quando mira sem luneta, no ponto mira_pos do modelo.
##  - Skins de pintura (lote 3, "pinta"): o mesmo modelo da arma com tinta por cima do acabamento (a camada de skin de
##    cada shader de arma, assets/weapons/skins/arma_skin.gdshaderinc). Comum = só cores; rara = estampa. Vendidas na
##    loja com dinheiro ("price"; ficam em Game.profile.gun_skins como as outras).
##    "pinta": {"a" corpo, "b" guarnição, "c" detalhe (Color); "rug"/"met" (Vector3: corpo, guarnição, detalhe);
##    "tex" estampa (png: RGB = cor, A = quanto pinta); "est" (Vector3) quanto de estampa em cada papel; "escala"
##    repetições da estampa por metro; "desloc" (Vector2); "gasto" quanto a tinta gasta nas quinas e nos riscos}
##  - Lendárias de pintura (lote 3, etapa 4): "pinta" com "lz" (brilho animado por cima da tinta: arma_skin.gdshaderinc
##    sk_brilho) + "dz" (Moedas DZ) + "fx": "aura" (partículas da skin, "aura") + "mira": "lend" (mira especial com a
##    textura "mira_tex" e as cores "mira_cor"; sem "mira_pos"/"mira_size" fica em cima da massa da arma). As das
##    pistolas não têm "mira": só a skin, e a pistola continua com a alça e a massa.
##    "lz": {"tex" dados (R onde brilha, G fase, B sorteio), "modo" (1 pulsos, 2 cometa, 3 cintila, 4 faixa, 5 barras),
##    "vel", "rep", "larg", "base" brilho parado, "forca", "desenc", "cor" (0 pulso, 1 sorteio, 2 fase), "flui" (Vector3,
##    m/s), "arco", "e1"/"e2" (Color), "papel" (Vector3), "escala" (0 = a da estampa), "tinta" (o brilho tinge a tinta)}
##    "aura": {"spr" (Vector2: dois desenhos de aura_atlas.png), "c1"/"c2", "modo" (0 sobe, 1 cai, 2 gira, 3 cintila,
##    4 faísca, 5 anel), "vel", "dist", "tam" (m), "n", "arco"}
extends RefCounted

const DZModels = preload("res://scripts/models.gd")
const DZItems = preload("res://scripts/items.gd")
const TS = preload("res://scripts/tempo_skin.gd")
const AuraPts = preload("res://scripts/gun_aura_pts.gd")
## skin com arquivo próprio que o jogador ainda não baixou (scripts/baixar.gd): a arma aparece com o visual normal
const Baixar = preload("res://scripts/baixar.gd")

## efeitos das skins: shader, texturas e o que muda mirando (uniforme: [sem mirar, mirando])
const FX := {
	"fogo": {"shader": preload("res://assets/weapons/m4lab_fogo.gdshader"), "tex": {"tex_t": "res://assets/weapons/m4lab_t.png"},
		"aim": {"altura": [1.0, 0.8], "largura": [1.0, 0.42], "abre": [0.0, 0.4], "forca": [1.0, 0.65]}},
	"neve": {"shader": preload("res://assets/weapons/kar98gelo_neve.gdshader"),
		"tex": {"tex": "res://assets/weapons/kar98gelo_neve.png", "tex_t": "res://assets/weapons/kar98gelo_t.png"},
		"aim": {"forca": [1.0, 0.6], "tam": [1.0, 0.7], "nevoa": [1.0, 0.2]}},
	"aura": {"shader": preload("res://assets/weapons/skins/arma_aura.gdshader"), "tex": {"tex": "res://assets/weapons/skins/aura_atlas.png"},
		"aim": {"forca": [1.0, 0.3], "tam": [1.0, 0.75]}},
	# brasas e fumaça (sem textura): mirando ficam fracas e as da coroa da mira somem ("mira")
	"almas": {"shader": preload("res://assets/weapons/scar_oss_almas.gdshader"), "tex": {},
		"aim": {"forca": [1.0, 0.45], "tam": [1.0, 0.8], "mira": [0.0, 1.0]}},
}
## miras especiais: shader e texturas
const MIRAS := {
	"brasa": {"shader": preload("res://assets/weapons/m4lab_mira.gdshader"), "tex": "res://assets/weapons/m4lab_mira.png",
		"tex_t": "res://assets/weapons/m4lab_t.png"},
	"floco": {"shader": preload("res://assets/weapons/kar98gelo_mira.gdshader"), "tex": "res://assets/weapons/kar98gelo_mira.png",
		"tex_t": "res://assets/weapons/kar98gelo_t.png"},
	"lend": {"shader": preload("res://assets/weapons/skins/arma_mira.gdshader")},
	"olho": {"shader": preload("res://assets/weapons/scar_oss_mira.gdshader"), "tex": "res://assets/weapons/scar_oss_mira.png",
		"tex_t": "res://assets/weapons/scar_oss_t.png"},
}
## faixa das exclusivas ("excl"): o texto que aparece no cartão, no rodapé da tela ARMAS, no passe e no VOCÊ GANHOU
const EXCL := {"passe1": "EXCLUSIVO • 1º PASSE"}

const SKINS := {
	"m4_labareda": {"w": "rifle_assault_west", "name": "M4 LABAREDA", "rar": "lendario", "dz": 1800, "bp": "s1_ar_m4_labareda",
		"days": 10, "mesh": "res://assets/weapons/m4lab.res", "mesh_f": "res://assets/weapons/m4lab_f.res",
		"icon": "res://assets/ui/armas/m4_labareda.png", "fx": "fogo", "mira": "brasa",
		"mira_pos": Vector3(0.0, 0.066, -0.282), "mira_size": 0.09,
		"desc": "M4 forjada no fogo: obsidiana com ouro, chamas pintadas e rachaduras de lava acesas. Solta fogo pelos vãos e pela coroa do cano. Mirando sem luneta, aparece a mira especial Coroa de Brasa."},
	"kar98_glacial": {"w": "sniper_bolt_west", "name": "KAR98 GLACIAL", "rar": "lendario", "dz": 1800,
		"mesh": "res://assets/weapons/kar98gelo.res", "mesh_f": "res://assets/weapons/kar98gelo_f.res",
		"icon": "res://assets/ui/armas/kar98_glacial.png", "fx": "neve", "mira": "floco",
		"mira_pos": Vector3(0.0, 0.0336, -0.5445), "mira_size": 0.076,
		"desc": "Kar98 talhada no gelo eterno: coronha de gelo com veios de água que correm acesos por dentro, espinhos de cristal e o aço coberto de geada. Solta flocos de neve e névoa fria. Mirando sem luneta, aparece a mira especial Floco Polar em cima da coroa de gelo do cano."},
	# exclusiva do 1º passe (Dead Pass da Temporada 1, nível 197) e para sempre: sem preço e sem "days"
	"scar_ossuario": {"w": "rifle_battle_west", "name": "SCAR OSSUÁRIO", "rar": "lendario", "bp": "s1_ar_scar_ossuario", "excl": "passe1",
		"mesh": "res://assets/weapons/scar_oss.res", "mesh_f": "res://assets/weapons/scar_oss_f.res",
		"icon": "res://assets/ui/armas/scar_ossuario.png", "fx": "almas", "mira": "olho",
		"mira_pos": Vector3(0.0, 0.064, -0.259), "mira_size": 0.065, "insp": true,
		"desc": "SCAR do ossuário: metal preto envelhecido com ossos esculpidos por cima. Caveira com ossos cruzados no encaixe e a coluna descendo pelo pente até uma caveira pequena, vértebras na caixa e na coronha, fêmur na coronha, costelas com esterno no guarda-mão e brasas vivas no fundo dos respiros, presas em volta da frente. Olhos e frestas acesos em vermelho e brasas subindo. Mirando sem luneta, aparece a mira especial Olho do Ossuário entre os chifres da caveira da mira."},
	# --- pinturas (lote 3) ---
	"m4_menta_cacau": {"w": "rifle_assault_west", "name": "M4 MENTA COM CACAU", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/m4_menta_cacau.png",
		"pinta": {"a": Color(0.561, 0.863, 0.753), "b": Color(0.290, 0.173, 0.114), "c": Color(0.361, 0.227, 0.149), "rug": Vector3(0.42, 0.55, 0.5), "met": Vector3(0, 0, 0), "gasto": 0.35},
		"desc": "Caixa e guarda-mão verde-menta acetinado, coronha, punho e pente cor de cacau."},
	"ak_vinho": {"w": "rifle_assault_east", "name": "AK VINHO", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/ak_vinho.png",
		"pinta": {"a": Color(0.420, 0.059, 0.133), "b": Color(0.863, 0.784, 0.627), "c": Color(0.851, 0.659, 0.247), "rug": Vector3(0.3, 0.42, 0.3), "met": Vector3(0.55, 0, 0.6), "gasto": 0.35},
		"desc": "Aço cor de vinho com brilho de metal, madeira laqueada cor de creme e pente dourado."},
	"scar_champanhe": {"w": "rifle_battle_west", "name": "SCAR CHAMPANHE", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/scar_champanhe.png",
		"pinta": {"a": Color(0.847, 0.753, 0.557), "b": Color(0.090, 0.090, 0.102), "c": Color(0.937, 0.914, 0.863), "rug": Vector3(0.32, 0.45, 0.4), "met": Vector3(0.85, 0, 0), "gasto": 0.35},
		"desc": "Alumínio champanhe com brilho de metal, polímero preto e pente marfim."},
	"galil_por_do_sol": {"w": "rifle_battle_east", "name": "GALIL PÔR DO SOL", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/galil_por_do_sol.png",
		"pinta": {"a": Color(0.949, 0.420, 0.165), "b": Color(0.239, 0.102, 0.290), "c": Color(0.941, 0.310, 0.494), "rug": Vector3(0.42, 0.5, 0.45), "met": Vector3(0, 0, 0), "gasto": 0.35},
		"desc": "As cores do fim de tarde: caixa laranja, guarnição ameixa e pente rosa-choque."},
	"mpx_algodao_doce": {"w": "smg_full_west", "name": "MPX ALGODÃO-DOCE", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/mpx_algodao_doce.png",
		"pinta": {"a": Color(0.957, 0.549, 0.714), "b": Color(0.557, 0.773, 0.957), "c": Color(0.984, 0.984, 0.984), "rug": Vector3(0.45, 0.5, 0.5), "met": Vector3(0, 0, 0), "gasto": 0.35},
		"desc": "Rosa e azul de algodão-doce com punho branco."},
	"pp19_safira": {"w": "smg_full_east", "name": "PP-19 SAFIRA", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/pp19_safira.png",
		"pinta": {"a": Color(0.106, 0.239, 0.651), "b": Color(0.773, 0.792, 0.827), "c": Color(0.071, 0.075, 0.094), "rug": Vector3(0.3, 0.35, 0.5), "met": Vector3(0.75, 0.9, 0), "gasto": 0.35},
		"desc": "Aço azul-safira com brilho de metal, pente e coronha prateados e punho preto."},
	"uzi_cereja": {"w": "smg_compact_east", "name": "UZI CEREJA", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/uzi_cereja.png",
		"pinta": {"a": Color(0.702, 0.071, 0.122), "b": Color(0.078, 0.078, 0.086), "c": Color(0.949, 0.949, 0.937), "rug": Vector3(0.22, 0.35, 0.4), "met": Vector3(0.2, 0, 0), "gasto": 0.35},
		"desc": "Vermelho-cereja brilhante com guarnição preta e pente branco."},
	"mp9_limonada": {"w": "smg_compact_west", "name": "MP9 LIMONADA", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/mp9_limonada.png",
		"pinta": {"a": Color(0.965, 0.851, 0.227), "b": Color(0.957, 0.949, 0.918), "c": Color(0.498, 0.851, 0.706), "rug": Vector3(0.4, 0.5, 0.45), "met": Vector3(0, 0, 0), "gasto": 0.35},
		"desc": "Amarelo-limão com guarnição branca e pente verde-água: refrescante."},
	"m110_nuvem": {"w": "sniper_rifle_west", "name": "M110 NUVEM", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/m110_nuvem.png",
		"pinta": {"a": Color(0.933, 0.945, 0.965), "b": Color(0.561, 0.725, 0.918), "c": Color(0.663, 0.690, 0.733), "rug": Vector3(0.4, 0.5, 0.45), "met": Vector3(0, 0, 0), "gasto": 0.35},
		"desc": "Branco de nuvem com coronha e punho azul-céu e pente cinza-claro."},
	"svd_esmeralda": {"w": "sniper_rifle_east", "name": "SVD ESMERALDA", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/svd_esmeralda.png",
		"pinta": {"a": Color(0.051, 0.478, 0.314), "b": Color(0.082, 0.086, 0.102), "c": Color(0.824, 0.651, 0.306), "rug": Vector3(0.3, 0.45, 0.32), "met": Vector3(0.7, 0, 0.85), "gasto": 0.35},
		"desc": "Aço verde-esmeralda com brilho de metal, coronha e guarda-mão pretos e detalhes dourados."},
	"m82_titanio": {"w": "sniper_material_west", "name": "M82 TITÂNIO", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/m82_titanio.png",
		"pinta": {"a": Color(0.604, 0.627, 0.659), "b": Color(0.094, 0.098, 0.110), "c": Color(0.165, 0.333, 0.831), "rug": Vector3(0.34, 0.5, 0.35), "met": Vector3(0.85, 0, 0.7), "gasto": 0.35},
		"desc": "Titânio escovado, polímero preto e pente azul anodizado."},
	"ksvk_vulcao": {"w": "sniper_material_east", "name": "KSVK VULCÃO", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/ksvk_vulcao.png",
		"pinta": {"a": Color(0.110, 0.102, 0.102), "b": Color(0.910, 0.282, 0.102), "c": Color(1.000, 0.698, 0.122), "rug": Vector3(0.5, 0.4, 0.4), "met": Vector3(0, 0, 0), "gasto": 0.35},
		"desc": "Preto de rocha vulcânica com punho e bochecha cor de lava e pente amarelo-brasa."},
	"kar98_caramelo": {"w": "sniper_bolt_west", "name": "KAR98 CARAMELO", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/kar98_caramelo.png",
		"pinta": {"a": Color(0.357, 0.231, 0.133), "b": Color(0.561, 0.325, 0.137), "c": Color(0.561, 0.325, 0.137), "rug": Vector3(0.35, 0.26, 0.3), "met": Vector3(0.7, 0, 0), "gasto": 0.35},
		"desc": "Coronha laqueada cor de caramelo e aço bronzeado escuro."},
	"m870_mostarda": {"w": "shotgun_pump_east", "name": "M870 MOSTARDA", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/m870_mostarda.png",
		"pinta": {"a": Color(0.851, 0.651, 0.165), "b": Color(0.106, 0.145, 0.278), "c": Color(0.949, 0.937, 0.902), "rug": Vector3(0.42, 0.5, 0.5), "met": Vector3(0, 0, 0), "gasto": 0.35},
		"desc": "Caixa amarelo-mostarda, coronha e telha azul-marinho e punho branco."},
	"serrada_onix": {"w": "shotgun_pump_west", "name": "SERRADA ÔNIX", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/serrada_onix.png",
		"pinta": {"a": Color(0.047, 0.047, 0.055), "b": Color(0.416, 0.078, 0.125), "c": Color(0.780, 0.800, 0.831), "rug": Vector3(0.18, 0.3, 0.3), "met": Vector3(0.3, 0, 0.9), "gasto": 0.35},
		"desc": "Preto-ônix polido com a gravação à mostra, madeira laqueada vermelho-escuro e canos prateados."},
	"saiga_trovao": {"w": "shotgun_auto_east", "name": "SAIGA TROVÃO", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/saiga_trovao.png",
		"pinta": {"a": Color(0.290, 0.318, 0.361), "b": Color(1.000, 0.831, 0.000), "c": Color(0.086, 0.090, 0.102), "rug": Vector3(0.4, 0.45, 0.5), "met": Vector3(0.3, 0, 0), "gasto": 0.35},
		"desc": "Cinza de nuvem carregada com guarnição amarelo-raio e pente preto."},
	"aa12_oceano": {"w": "shotgun_auto_west", "name": "AA-12 OCEANO", "rar": "comum", "price": 1500,
		"icon": "res://assets/ui/armas/aa12_oceano.png",
		"pinta": {"a": Color(0.043, 0.204, 0.400), "b": Color(0.153, 0.722, 0.698), "c": Color(0.941, 0.957, 0.965), "rug": Vector3(0.4, 0.45, 0.45), "met": Vector3(0, 0, 0), "gasto": 0.35},
		"desc": "Azul de mar profundo com guarnição turquesa e tambor branco."},
	"m9_perola": {"w": "pistol_full_west", "name": "M9 PÉROLA", "rar": "comum", "price": 1200,
		"icon": "res://assets/ui/armas/m9_perola.png",
		"pinta": {"a": Color(0.933, 0.918, 0.890), "b": Color(0.824, 0.725, 0.541), "c": Color(0.094, 0.094, 0.106), "rug": Vector3(0.25, 0.32, 0.5), "met": Vector3(0.35, 0.8, 0), "gasto": 0.35},
		"desc": "Ferrolho branco-pérola, armação champanhe e placas pretas."},
	"cz75_rubi": {"w": "pistol_full_east", "name": "CZ 75 RUBI", "rar": "comum", "price": 1200,
		"icon": "res://assets/ui/armas/cz75_rubi.png",
		"pinta": {"a": Color(0.549, 0.047, 0.133), "b": Color(0.094, 0.094, 0.110), "c": Color(0.824, 0.651, 0.306), "rug": Vector3(0.25, 0.4, 0.35), "met": Vector3(0.75, 0, 0.8), "gasto": 0.35},
		"desc": "Ferrolho vermelho-rubi com brilho de metal, armação preta e placas douradas."},
	"p320_chiclete": {"w": "pistol_compact_west", "name": "P320 CHICLETE", "rar": "comum", "price": 1200,
		"icon": "res://assets/ui/armas/p320_chiclete.png",
		"pinta": {"a": Color(1.000, 0.435, 0.690), "b": Color(0.965, 0.957, 0.941), "c": Color(0.478, 0.271, 0.839), "rug": Vector3(0.4, 0.5, 0.5), "met": Vector3(0, 0, 0), "gasto": 0.35},
		"desc": "Rosa-chiclete, armação branca e punho roxo."},
	"makarov_ametista": {"w": "pistol_compact_east", "name": "MAKAROV AMETISTA", "rar": "comum", "price": 1200,
		"icon": "res://assets/ui/armas/makarov_ametista.png",
		"pinta": {"a": Color(0.416, 0.200, 0.600), "b": Color(0.773, 0.792, 0.827), "c": Color(0.078, 0.078, 0.094), "rug": Vector3(0.28, 0.35, 0.45), "met": Vector3(0.7, 0.85, 0), "gasto": 0.35},
		"desc": "Ferrolho roxo-ametista com brilho de metal, armação prateada e placas pretas."},
	"m4_azulejo": {"w": "rifle_assault_west", "name": "M4 AZULEJO", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/m4_azulejo.png",
		"pinta": {"a": Color(0.949, 0.937, 0.902), "b": Color(0.106, 0.227, 0.549), "c": Color(0.949, 0.937, 0.902), "rug": Vector3(0.3, 0.45, 0.35), "met": Vector3(0, 0, 0), "tex": "res://assets/weapons/skins/estampa_azulejo.png", "est": Vector3(1, 0, 0), "escala": 7, "gasto": 0.35},
		"desc": "Azulejos de louça azul-cobalto e branco, com estrelas de oito pontas, na caixa e no guarda-mão."},
	"ak_grafite": {"w": "rifle_assault_east", "name": "AK GRAFITE", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/ak_grafite.png",
		"pinta": {"a": Color(0.114, 0.114, 0.133), "b": Color(0.114, 0.114, 0.133), "c": Color(1.000, 0.239, 0.545), "rug": Vector3(0.45, 0.45, 0.4), "met": Vector3(0, 0, 0), "tex": "res://assets/weapons/skins/estampa_grafite.png", "est": Vector3(1, 1, 0), "escala": 4.5, "desloc": Vector2(0.5, 0.5), "gasto": 0.35},
		"desc": "Muro pintado com spray: bolhas coloridas com contorno, escorridos, setas e respingos."},
	"scar_art_deco": {"w": "rifle_battle_west", "name": "SCAR ART DÉCO", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/scar_art_deco.png",
		"pinta": {"a": Color(0.043, 0.047, 0.063), "b": Color(0.078, 0.078, 0.090), "c": Color(0.851, 0.698, 0.361), "rug": Vector3(0.35, 0.45, 0.3), "met": Vector3(0, 0, 0.85), "tex": "res://assets/weapons/skins/estampa_art_deco.png", "est": Vector3(1, 0, 0), "escala": 4.5, "gasto": 0.35},
		"desc": "Leques dourados dos anos 20 sobre preto e verde-petróleo, com pente dourado."},
	"galil_tie_dye": {"w": "rifle_battle_east", "name": "GALIL TIE-DYE", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/galil_tie_dye.png",
		"pinta": {"a": Color(1.000, 1.000, 1.000), "b": Color(1.000, 1.000, 1.000), "c": Color(0.090, 0.090, 0.102), "rug": Vector3(0.5, 0.55, 0.5), "met": Vector3(0, 0, 0), "tex": "res://assets/weapons/skins/estampa_tie_dye.png", "est": Vector3(1, 1, 0), "escala": 3.2, "gasto": 0.35},
		"desc": "Redemoinhos de tingimento com todas as cores do arco-íris e vincos brancos."},
	"mpx_circuito": {"w": "smg_full_west", "name": "MPX CIRCUITO", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/mpx_circuito.png",
		"pinta": {"a": Color(0.043, 0.114, 0.149), "b": Color(0.043, 0.114, 0.149), "c": Color(0.082, 0.086, 0.102), "rug": Vector3(0.35, 0.4, 0.45), "met": Vector3(0, 0, 0), "tex": "res://assets/weapons/skins/estampa_circuito.png", "est": Vector3(1, 1, 0), "escala": 6, "gasto": 0.35},
		"desc": "Placa de circuito: trilhas cobreadas, ilhas e chips sobre verniz azul-petróleo."},
	"pp19_origami": {"w": "smg_full_east", "name": "PP-19 ORIGAMI", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/pp19_origami.png",
		"pinta": {"a": Color(0.118, 0.165, 0.471), "b": Color(0.933, 0.957, 1.000), "c": Color(0.118, 0.165, 0.471), "rug": Vector3(0.4, 0.45, 0.4), "met": Vector3(0, 0, 0), "tex": "res://assets/weapons/skins/estampa_origami.png", "est": Vector3(1, 0, 1), "escala": 4, "gasto": 0.35},
		"desc": "Papel dobrado em facetas do azul-noite ao turquesa, com coronha e punho brancos."},
	"uzi_confete": {"w": "smg_compact_east", "name": "UZI CONFETE", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/uzi_confete.png",
		"pinta": {"a": Color(0.114, 0.071, 0.220), "b": Color(0.114, 0.071, 0.220), "c": Color(0.114, 0.071, 0.220), "rug": Vector3(0.4, 0.45, 0.45), "met": Vector3(0, 0, 0), "tex": "res://assets/weapons/skins/estampa_confete.png", "est": Vector3(1, 1, 1), "escala": 3.2, "gasto": 0.35},
		"desc": "Roxo de festa coberto de confete, bolinhas e serpentinas."},
	"mp9_pixel": {"w": "smg_compact_west", "name": "MP9 PIXEL", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/mp9_pixel.png",
		"pinta": {"a": Color(0.169, 0.063, 0.333), "b": Color(0.082, 0.082, 0.098), "c": Color(1.000, 0.361, 0.541), "rug": Vector3(0.45, 0.45, 0.45), "met": Vector3(0, 0, 0), "tex": "res://assets/weapons/skins/estampa_pixel.png", "est": Vector3(1, 0, 0), "escala": 4, "gasto": 0.35},
		"desc": "Blocos de 8 bits num degradê de pôr do sol retrô."},
	"m110_topografia": {"w": "sniper_rifle_west", "name": "M110 TOPOGRAFIA", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/m110_topografia.png",
		"pinta": {"a": Color(0.043, 0.086, 0.133), "b": Color(0.043, 0.086, 0.133), "c": Color(0.247, 0.714, 0.784), "rug": Vector3(0.4, 0.45, 0.4), "met": Vector3(0, 0, 0), "tex": "res://assets/weapons/skins/estampa_topografia.png", "est": Vector3(1, 1, 0), "escala": 3.5, "gasto": 0.35},
		"desc": "Curvas de nível de um mapa em azul-noite e verde-água."},
	"svd_marmore": {"w": "sniper_rifle_east", "name": "SVD MÁRMORE", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/svd_marmore.png",
		"pinta": {"a": Color(0.078, 0.078, 0.090), "b": Color(0.945, 0.937, 0.918), "c": Color(0.824, 0.651, 0.306), "rug": Vector3(0.3, 0.2, 0.3), "met": Vector3(0.4, 0, 0.85), "tex": "res://assets/weapons/skins/estampa_marmore.png", "est": Vector3(0, 1, 0), "escala": 2, "gasto": 0.35},
		"desc": "Coronha e guarda-mão de mármore branco com veios cinza e dourados, aço preto e detalhes dourados."},
	"m82_carbono": {"w": "sniper_material_west", "name": "M82 CARBONO", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/m82_carbono.png",
		"pinta": {"a": Color(0.125, 0.133, 0.149), "b": Color(0.090, 0.094, 0.106), "c": Color(0.769, 0.086, 0.110), "rug": Vector3(0.25, 0.5, 0.3), "met": Vector3(0, 0, 0.3), "tex": "res://assets/weapons/skins/estampa_carbono.png", "est": Vector3(1, 0, 0), "escala": 9, "gasto": 0.35},
		"desc": "Fibra de carbono preta trançada com fios vermelhos e pente vermelho."},
	"ksvk_caleidoscopio": {"w": "sniper_material_east", "name": "KSVK CALEIDOSCÓPIO", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/ksvk_caleidoscopio.png",
		"pinta": {"a": Color(0.043, 0.102, 0.290), "b": Color(0.043, 0.102, 0.290), "c": Color(0.965, 0.769, 0.271), "rug": Vector3(0.35, 0.45, 0.35), "met": Vector3(0, 0, 0.6), "tex": "res://assets/weapons/skins/estampa_caleidoscopio.png", "est": Vector3(1, 0, 0), "escala": 3, "gasto": 0.35},
		"desc": "Desenho espelhado de caleidoscópio em cores de joia."},
	"kar98_kintsugi": {"w": "sniper_bolt_west", "name": "KAR98 KINTSUGI", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/kar98_kintsugi.png",
		"pinta": {"a": Color(0.078, 0.086, 0.110), "b": Color(0.078, 0.086, 0.110), "c": Color(0.910, 0.725, 0.310), "rug": Vector3(0.4, 0.5, 0.35), "met": Vector3(0.2, 0, 0.9), "tex": "res://assets/weapons/skins/estampa_kintsugi.png", "est": Vector3(0, 1, 0), "escala": 3, "gasto": 0.35},
		"desc": "Cerâmica preta rachada e emendada com ouro na coronha inteira."},
	"m870_xadrez": {"w": "shotgun_pump_east", "name": "M870 XADREZ", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/m870_xadrez.png",
		"pinta": {"a": Color(0.106, 0.137, 0.251), "b": Color(0.106, 0.137, 0.251), "c": Color(0.949, 0.761, 0.188), "rug": Vector3(0.4, 0.6, 0.5), "met": Vector3(0.3, 0, 0), "tex": "res://assets/weapons/skins/estampa_xadrez.png", "est": Vector3(0, 1, 0), "escala": 5, "gasto": 0.35},
		"desc": "Coronha e telha de xadrez escocês azul com fios amarelo, branco e vermelho."},
	"serrada_ondas": {"w": "shotgun_pump_west", "name": "SERRADA ONDAS", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/serrada_ondas.png",
		"pinta": {"a": Color(0.875, 0.902, 0.933), "b": Color(0.043, 0.129, 0.278), "c": Color(0.043, 0.129, 0.278), "rug": Vector3(0.25, 0.4, 0.3), "met": Vector3(0.6, 0, 0.5), "tex": "res://assets/weapons/skins/estampa_ondas.png", "est": Vector3(0, 1, 0), "escala": 5, "gasto": 0.35},
		"desc": "Madeira pintada com ondas de arcos em azuis e branco, caixa prateada clara e canos azul-marinho."},
	"saiga_glitch": {"w": "shotgun_auto_east", "name": "SAIGA GLITCH", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/saiga_glitch.png",
		"pinta": {"a": Color(0.027, 0.031, 0.051), "b": Color(0.027, 0.031, 0.051), "c": Color(0.098, 0.949, 1.000), "rug": Vector3(0.4, 0.45, 0.4), "met": Vector3(0, 0, 0), "tex": "res://assets/weapons/skins/estampa_glitch.png", "est": Vector3(1, 1, 0), "escala": 4, "gasto": 0.35},
		"desc": "Falha digital: faixas deslocadas, cores separadas e linhas de varredura."},
	"aa12_respingos": {"w": "shotgun_auto_west", "name": "AA-12 RESPINGOS", "rar": "raro", "price": 2600,
		"icon": "res://assets/ui/armas/aa12_respingos.png",
		"pinta": {"a": Color(0.945, 0.937, 0.914), "b": Color(0.945, 0.937, 0.914), "c": Color(0.945, 0.937, 0.914), "rug": Vector3(0.45, 0.5, 0.45), "met": Vector3(0, 0, 0), "tex": "res://assets/weapons/skins/estampa_respingos.png", "est": Vector3(1, 1, 1), "escala": 4, "gasto": 0.35},
		"desc": "Tinta jogada e pingada em todas as cores sobre branco."},
	"m9_terrazzo": {"w": "pistol_full_west", "name": "M9 TERRAZZO", "rar": "raro", "price": 2200,
		"icon": "res://assets/ui/armas/m9_terrazzo.png",
		"pinta": {"a": Color(0.925, 0.890, 0.824), "b": Color(0.925, 0.890, 0.824), "c": Color(0.784, 0.333, 0.239), "rug": Vector3(0.35, 0.45, 0.45), "met": Vector3(0, 0, 0), "tex": "res://assets/weapons/skins/estampa_terrazzo.png", "est": Vector3(1, 1, 0), "escala": 7, "gasto": 0.35},
		"desc": "Granilite creme com lascas coloridas e placas terracota."},
	"cz75_galaxia": {"w": "pistol_full_east", "name": "CZ 75 GALÁXIA", "rar": "raro", "price": 2200,
		"icon": "res://assets/ui/armas/cz75_galaxia.png",
		"pinta": {"a": Color(0.020, 0.016, 0.047), "b": Color(0.020, 0.016, 0.047), "c": Color(0.773, 0.792, 0.827), "rug": Vector3(0.3, 0.4, 0.3), "met": Vector3(0, 0, 0.85), "tex": "res://assets/weapons/skins/estampa_galaxia.png", "est": Vector3(1, 1, 1), "escala": 6, "gasto": 0.35},
		"desc": "Nebulosas roxas e magenta cheias de estrelas na pistola inteira."},
	"p320_aquarela": {"w": "pistol_compact_west", "name": "P320 AQUARELA", "rar": "raro", "price": 2200,
		"icon": "res://assets/ui/armas/p320_aquarela.png",
		"pinta": {"a": Color(0.965, 0.953, 0.925), "b": Color(0.965, 0.953, 0.925), "c": Color(0.165, 0.165, 0.188), "rug": Vector3(0.45, 0.5, 0.5), "met": Vector3(0, 0, 0), "tex": "res://assets/weapons/skins/estampa_aquarela.png", "est": Vector3(1, 1, 0), "escala": 4, "gasto": 0.35},
		"desc": "Manchas de aquarela que se misturam sobre papel claro, com punho grafite."},
	"makarov_op_art": {"w": "pistol_compact_east", "name": "MAKAROV OP ART", "rar": "raro", "price": 2200,
		"icon": "res://assets/ui/armas/makarov_op_art.png",
		"pinta": {"a": Color(0.051, 0.051, 0.063), "b": Color(0.051, 0.051, 0.063), "c": Color(0.067, 0.067, 0.078), "rug": Vector3(0.35, 0.4, 0.4), "met": Vector3(0, 0, 0), "tex": "res://assets/weapons/skins/estampa_op_art.png", "est": Vector3(1, 1, 0), "escala": 6, "desloc": Vector2(0.07, 0.213), "gasto": 0.35},
		"desc": "Xadrez preto e branco que incha em bolhas vermelhas e azuis, com placas pretas: ilusão de ótica."},
	# --- fim das pinturas ---
	# --- lendárias de pintura (lote 3, etapa 4) ---
	"ak_eclipse": {"w": "rifle_assault_east", "name": "AK ECLIPSE", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/ak_eclipse.png",
		"pinta": {"a": Color(0.039, 0.039, 0.051), "b": Color(0.071, 0.067, 0.086), "c": Color(0.788, 0.604, 0.243), "rug": Vector3(0.2, 0.3, 0.28), "met": Vector3(0.75, 0.35, 0.9), "tex": "res://assets/weapons/skins/lend_eclipse.png", "est": Vector3(1, 1, 0), "escala": 3.4, "gasto": 0.25, "lz": {"tex": "res://assets/weapons/skins/lend_eclipse_b.png", "modo": 1, "vel": 0.35, "rep": 1, "larg": 0.09, "base": 0.35, "forca": 1.8, "e1": Color(1.000, 0.604, 0.180), "e2": Color(1.000, 0.941, 0.753), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(1, 0), "c1": Color(1.000, 0.769, 0.353), "c2": Color(1.000, 0.949, 0.816), "modo": 2, "vel": 0.35, "dist": 0.03, "tam": 0.016, "n": 18},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_eclipse.png", "mira_cor": [Color(1.000, 0.945, 0.816), Color(1.000, 0.702, 0.278), Color(1.000, 0.478, 0.102)], "giro": 0.04, "pulso": 0.5, "onda": 0,
		"desc": "Aço preto espelhado com eclipses de ouro: a luz dá a volta em cada coroa e acende os raios por onde passa, e faíscas douradas giram em volta da arma. Mirando sem luneta, aparece a mira especial Coroa Negra."},
	"scar_prisma": {"w": "rifle_battle_west", "name": "SCAR PRISMA", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/scar_prisma.png",
		"pinta": {"a": Color(0.949, 0.945, 0.961), "b": Color(0.851, 0.859, 0.890), "c": Color(0.769, 0.784, 0.816), "rug": Vector3(0.18, 0.3, 0.22), "met": Vector3(0.25, 0.1, 0.85), "tex": "res://assets/weapons/skins/lend_prisma.png", "est": Vector3(1, 1, 0.6), "escala": 4, "gasto": 0.2, "lz": {"tex": "res://assets/weapons/skins/lend_prisma_b.png", "modo": 4, "vel": 0.3, "rep": 1.3, "larg": 0.12, "base": 0.45, "forca": 0.7, "arco": 1, "tinta": 0.55, "e1": Color(1.000, 1.000, 1.000), "e2": Color(1.000, 1.000, 1.000), "papel": Vector3(1, 1, 0.6)}},
		"fx": "aura", "aura": {"spr": Vector2(1, 8), "c1": Color(1.000, 1.000, 1.000), "c2": Color(0.910, 0.941, 1.000), "modo": 3, "vel": 0.5, "dist": 0.02, "tam": 0.016, "n": 18, "arco": 1},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_prisma.png", "mira_cor": [Color(1.000, 1.000, 1.000), Color(1.000, 1.000, 1.000), Color(0.725, 0.784, 1.000)], "giro": 0.08, "pulso": 0.7, "onda": 0, "arco": 1,
		"desc": "Cristal perolado lapidado em facetas, cada uma com um reflexo de cor; um arco-íris corre pela arma e uma faixa de luz varre o cristal. Mirando sem luneta, aparece a mira especial Prisma."},
	"galil_magnetica": {"w": "rifle_battle_east", "name": "GALIL MAGNÉTICA", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/galil_magnetica.png",
		"pinta": {"a": Color(0.047, 0.063, 0.094), "b": Color(0.082, 0.106, 0.149), "c": Color(0.561, 0.639, 0.769), "rug": Vector3(0.3, 0.4, 0.25), "met": Vector3(0.6, 0.3, 0.9), "tex": "res://assets/weapons/skins/lend_magnetica.png", "est": Vector3(1, 1, 0), "escala": 2.3, "gasto": 0.3, "lz": {"tex": "res://assets/weapons/skins/lend_magnetica_b.png", "modo": 1, "vel": 0.5, "rep": 4, "larg": 0.1, "base": 0.4, "forca": 2.2, "e1": Color(0.247, 0.549, 1.000), "e2": Color(0.847, 0.925, 1.000), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(4, 0), "c1": Color(0.612, 0.769, 1.000), "c2": Color(1.000, 1.000, 1.000), "modo": 2, "vel": 0.4, "dist": 0.025, "tam": 0.014, "n": 18},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_magnetica.png", "mira_cor": [Color(0.902, 0.941, 1.000), Color(0.435, 0.702, 1.000), Color(0.247, 0.490, 1.000)], "giro": 0.06, "pulso": 0.6, "onda": 1,
		"desc": "Aço azul-noite com linhas de campo magnético de prata entre polos brilhantes; pulsos de luz azul correm de um polo ao outro e limalhas giram em volta da arma. Mirando sem luneta, aparece a mira especial Dipolo."},
	"mpx_sintonia": {"w": "smg_full_west", "name": "MPX SINTONIA", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/mpx_sintonia.png",
		"pinta": {"a": Color(0.071, 0.020, 0.165), "b": Color(0.110, 0.031, 0.220), "c": Color(1.000, 0.239, 0.784), "rug": Vector3(0.3, 0.35, 0.25), "met": Vector3(0.3, 0.2, 0.7), "tex": "res://assets/weapons/skins/lend_sintonia.png", "est": Vector3(1, 1, 0), "escala": 3, "desloc": Vector2(0.2, 0.53), "gasto": 0.25, "lz": {"tex": "res://assets/weapons/skins/lend_sintonia_b.png", "modo": 1, "vel": 0.45, "rep": 2, "larg": 0.14, "base": 0.45, "forca": 1.5, "cor": 3, "e1": Color(1, 1, 1), "e2": Color(1.8, 1.8, 1.8), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(7, 8), "c1": Color(1.000, 0.310, 0.847), "c2": Color(0.310, 0.890, 1.000), "modo": 0, "vel": 0.45, "dist": 0.06, "tam": 0.012, "n": 18},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_sintonia.png", "mira_cor": [Color(1.000, 0.765, 0.353), Color(0.310, 0.890, 1.000), Color(1.000, 0.239, 0.784)], "giro": 0.06, "pulso": 0.8, "onda": 1,
		"desc": "Pôr do sol de neon: sol listrado laranja e rosa, céu roxo estrelado e grade rosa no chão. Pulsos correm pela grade como se a arma andasse para dentro dela. Mirando sem luneta, aparece a mira especial Horizonte de Neon."},
	"pp19_mercurio": {"w": "smg_full_east", "name": "PP-19 MERCÚRIO", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/pp19_mercurio.png",
		"pinta": {"a": Color(0.839, 0.859, 0.894), "b": Color(0.561, 0.588, 0.639), "c": Color(0.902, 0.914, 0.933), "rug": Vector3(0.16, 0.22, 0.16), "met": Vector3(0.85, 0.8, 0.85), "tex": "res://assets/weapons/skins/lend_mercurio.png", "est": Vector3(1, 1, 0.5), "escala": 4, "gasto": 0.15, "lz": {"tex": "res://assets/weapons/skins/lend_mercurio_b.png", "modo": 1, "vel": 0.35, "rep": 3, "larg": 0.1, "base": 0, "forca": 1, "desenc": 1, "tinta": 0.35, "e1": Color(0.812, 0.878, 1.000), "e2": Color(1.000, 1.000, 1.000), "papel": Vector3(1, 1, 0.5)}},
		"fx": "aura", "aura": {"spr": Vector2(12, 0), "c1": Color(0.875, 0.910, 1.000), "c2": Color(1.000, 1.000, 1.000), "modo": 1, "vel": 0.5, "dist": 0.07, "tam": 0.011, "n": 16},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_mercurio.png", "mira_cor": [Color(1.000, 1.000, 1.000), Color(0.812, 0.878, 1.000), Color(0.659, 0.784, 1.000)], "giro": 0.15, "pulso": 0.8, "onda": 1,
		"desc": "Metal líquido espelhado com ondas de gotas que caíram; anéis de luz se abrem de cada gota e pingos de mercúrio escorrem da arma. Mirando sem luneta, aparece a mira especial Gota."},
	"uzi_voltagem": {"w": "smg_compact_east", "name": "UZI VOLTAGEM", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/uzi_voltagem.png",
		"pinta": {"a": Color(0.043, 0.055, 0.094), "b": Color(0.075, 0.102, 0.173), "c": Color(0.118, 0.247, 0.659), "rug": Vector3(0.35, 0.4, 0.3), "met": Vector3(0.5, 0.2, 0.7), "tex": "res://assets/weapons/skins/lend_voltagem.png", "est": Vector3(1, 1, 0.7), "escala": 4.5, "gasto": 0.3, "lz": {"tex": "res://assets/weapons/skins/lend_voltagem_b.png", "modo": 2, "vel": 1.4, "rep": 1, "larg": 0.3, "base": 0.2, "forca": 2.2, "desenc": 1, "e1": Color(0.231, 0.427, 1.000), "e2": Color(0.910, 0.941, 1.000), "papel": Vector3(1, 1, 0.7)}},
		"fx": "aura", "aura": {"spr": Vector2(5, 4), "c1": Color(0.498, 0.690, 1.000), "c2": Color(1.000, 1.000, 1.000), "modo": 4, "vel": 0.9, "dist": 0.035, "tam": 0.018, "n": 16},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_voltagem.png", "mira_cor": [Color(1.000, 1.000, 1.000), Color(0.373, 0.659, 1.000), Color(0.659, 0.800, 1.000)], "giro": 0.5, "pulso": 5, "onda": 0,
		"desc": "Aço escuro cortado por arcos elétricos que estalam pela arma, cada um no seu tempo, soltando faíscas azuis. Mirando sem luneta, aparece a mira especial Alta Tensão."},
	"mp9_reveillon": {"w": "smg_compact_west", "name": "MP9 RÉVEILLON", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/mp9_reveillon.png",
		"pinta": {"a": Color(0.039, 0.059, 0.149), "b": Color(0.071, 0.102, 0.227), "c": Color(0.851, 0.651, 0.251), "rug": Vector3(0.25, 0.3, 0.3), "met": Vector3(0.4, 0.2, 0.9), "tex": "res://assets/weapons/skins/lend_reveillon.png", "est": Vector3(1, 1, 0), "escala": 3, "gasto": 0.2, "lz": {"tex": "res://assets/weapons/skins/lend_reveillon_b.png", "modo": 2, "vel": 0.45, "rep": 1, "larg": 0.22, "base": 0.15, "forca": 2, "desenc": 1, "cor": 3, "e1": Color(1.2, 1.2, 1.2), "e2": Color(3, 3, 3), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(2, 1), "c1": Color(1.000, 0.824, 0.478), "c2": Color(1.000, 0.416, 0.835), "modo": 4, "vel": 0.6, "dist": 0.04, "tam": 0.016, "n": 18, "arco": 1},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_reveillon.png", "mira_cor": [Color(1.000, 0.957, 0.878), Color(1.000, 0.761, 0.290), Color(1.000, 0.353, 0.784)], "giro": 0.05, "pulso": 0.7, "onda": 1,
		"desc": "Laca azul-meia-noite coberta de fogos de artifício em ouro, rosa, ciano e violeta; cada fogo estoura no seu tempo e a luz corre do miolo até as pontas. Mirando sem luneta, aparece a mira especial Estouro."},
	"m110_constelacao": {"w": "sniper_rifle_west", "name": "M110 CONSTELAÇÃO", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/m110_constelacao.png",
		"pinta": {"a": Color(0.039, 0.078, 0.188), "b": Color(0.063, 0.110, 0.243), "c": Color(0.788, 0.643, 0.353), "rug": Vector3(0.3, 0.35, 0.3), "met": Vector3(0.3, 0.2, 0.9), "tex": "res://assets/weapons/skins/lend_constelacao.png", "est": Vector3(1, 1, 0), "escala": 2.6, "gasto": 0.2, "lz": {"tex": "res://assets/weapons/skins/lend_constelacao_b.png", "modo": 1, "vel": 0.3, "rep": 1, "larg": 0.07, "base": 0.3, "forca": 1.8, "desenc": 1, "e1": Color(0.561, 0.706, 1.000), "e2": Color(1.000, 1.000, 1.000), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(1, 11), "c1": Color(1.000, 1.000, 1.000), "c2": Color(0.659, 0.784, 1.000), "modo": 3, "vel": 0.5, "dist": 0.02, "tam": 0.015, "n": 18},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_constelacao.png", "mira_cor": [Color(1.000, 1.000, 1.000), Color(0.788, 0.847, 1.000), Color(1.000, 0.902, 0.659)], "giro": 0.03, "pulso": 0.5, "onda": 0,
		"desc": "Carta celeste azul-marinho com poeira de estrelas, grade de coordenadas em ouro e constelações inventadas; a luz corre de estrela em estrela e as estrelas piscam. Mirando sem luneta, aparece a mira especial Astrolábio."},
	"svd_reliquia": {"w": "sniper_rifle_east", "name": "SVD RELÍQUIA", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/svd_reliquia.png",
		"pinta": {"a": Color(0.478, 0.353, 0.180), "b": Color(0.369, 0.271, 0.141), "c": Color(0.247, 0.620, 0.549), "rug": Vector3(0.45, 0.5, 0.55), "met": Vector3(0.85, 0.7, 0.3), "tex": "res://assets/weapons/skins/lend_reliquia.png", "est": Vector3(1, 1, 0), "escala": 2.8, "gasto": 0.3, "lz": {"tex": "res://assets/weapons/skins/lend_reliquia_b.png", "modo": 1, "vel": 0.22, "rep": 2, "larg": 0.1, "base": 0.25, "forca": 1.8, "desenc": 1, "e1": Color(0.184, 0.847, 0.753), "e2": Color(0.784, 1.000, 0.949), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(8, 14), "c1": Color(0.310, 0.878, 0.784), "c2": Color(0.784, 1.000, 0.949), "modo": 0, "vel": 0.3, "dist": 0.06, "tam": 0.014, "n": 16},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_reliquia.png", "mira_cor": [Color(0.910, 0.831, 0.627), Color(0.373, 0.878, 0.784), Color(0.184, 0.847, 0.753)], "giro": 0.04, "pulso": 0.4, "onda": 0,
		"desc": "Bronze antigo com pátina turquesa e faixas de sinais gravados que não existem em nenhuma língua; a luz turquesa corre pelas inscrições como se a arma acordasse. Mirando sem luneta, aparece a mira especial Selo Antigo."},
	"m82_nucleo": {"w": "sniper_material_west", "name": "M82 NÚCLEO", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/m82_nucleo.png",
		"pinta": {"a": Color(0.110, 0.122, 0.145), "b": Color(0.082, 0.090, 0.110), "c": Color(0.659, 0.157, 0.110), "rug": Vector3(0.4, 0.45, 0.35), "met": Vector3(0.7, 0.4, 0.3), "tex": "res://assets/weapons/skins/lend_nucleo.png", "est": Vector3(1, 1, 0), "escala": 2.4, "gasto": 0.25, "lz": {"tex": "res://assets/weapons/skins/lend_nucleo_b.png", "modo": 1, "vel": 0.5, "rep": 2, "larg": 0.1, "base": 0.3, "forca": 2.2, "desenc": 0, "e1": Color(1.000, 0.165, 0.102), "e2": Color(1.000, 0.753, 0.502), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(10, 0), "c1": Color(1.000, 0.227, 0.133), "c2": Color(1.000, 0.690, 0.439), "modo": 0, "vel": 0.35, "dist": 0.05, "tam": 0.016, "n": 18},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_nucleo.png", "mira_cor": [Color(1.000, 0.847, 0.784), Color(1.000, 0.353, 0.227), Color(1.000, 0.165, 0.102)], "giro": 0.12, "pulso": 0.8, "onda": 1,
		"desc": "Blindagem sextavada de grafite com juntas de energia vermelha e núcleos de reator; a energia sai dos núcleos em ondas pelas juntas. Mirando sem luneta, aparece a mira especial Reator."},
	"ksvk_singularidade": {"w": "sniper_material_east", "name": "KSVK SINGULARIDADE", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/ksvk_singularidade.png",
		"pinta": {"a": Color(0.016, 0.012, 0.031), "b": Color(0.039, 0.024, 0.071), "c": Color(1.000, 0.541, 0.165), "rug": Vector3(0.25, 0.3, 0.3), "met": Vector3(0.3, 0.2, 0.8), "tex": "res://assets/weapons/skins/lend_singularidade.png", "est": Vector3(1, 1, 0), "escala": 2.2, "gasto": 0.2, "lz": {"tex": "res://assets/weapons/skins/lend_singularidade_b.png", "modo": 1, "vel": 0.25, "rep": 2, "larg": 0.18, "base": 0.45, "forca": 1.8, "desenc": 0, "cor": 3, "tinta": 0.2, "e1": Color(1, 1, 1), "e2": Color(2.2, 2.2, 2.2), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(0, 4), "c1": Color(1.000, 0.604, 0.235), "c2": Color(1.000, 0.941, 0.847), "modo": 2, "vel": 0.3, "dist": 0.04, "tam": 0.014, "n": 18},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_singularidade.png", "mira_cor": [Color(1.000, 0.941, 0.847), Color(1.000, 0.604, 0.235), Color(1.000, 0.353, 0.165)], "giro": -0.1, "pulso": 0.5, "onda": 0,
		"desc": "Espaço negro com buracos negros cercados de gás quente em espiral, do branco ao violeta, e o anel de luz em volta do horizonte; o gás gira sem parar. Mirando sem luneta, aparece a mira especial Horizonte de Eventos."},
	"m870_frequencia": {"w": "shotgun_pump_east", "name": "M870 FREQUÊNCIA", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/m870_frequencia.png",
		"pinta": {"a": Color(0.063, 0.063, 0.078), "b": Color(0.094, 0.094, 0.118), "c": Color(0.604, 0.361, 1.000), "rug": Vector3(0.6, 0.5, 0.4), "met": Vector3(0.1, 0.4, 0.5), "tex": "res://assets/weapons/skins/lend_frequencia.png", "est": Vector3(1, 1, 0), "escala": 3.2, "gasto": 0.25, "lz": {"tex": "res://assets/weapons/skins/lend_frequencia_b.png", "modo": 5, "vel": 0.9, "rep": 1, "larg": 0.1, "base": 0, "forca": 1.6, "cor": 3, "e1": Color(4, 4, 4), "e2": Color(4, 4, 4), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(3, 7), "c1": Color(0.310, 0.890, 1.000), "c2": Color(1.000, 0.310, 0.847), "modo": 5, "vel": 0.5, "dist": 0.03, "tam": 0.02, "n": 14},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_frequencia.png", "mira_cor": [Color(1.000, 1.000, 1.000), Color(0.310, 0.890, 1.000), Color(1.000, 0.239, 0.784)], "giro": 0.08, "pulso": 1.2, "onda": 1,
		"desc": "Preto fosco de caixa de som com faixas de equalizador de LEDs, do ciano ao magenta, e uma onda sonora brilhando; as barras sobem e descem como se a arma tocasse música. Mirando sem luneta, aparece a mira especial Onda."},
	"serrada_labirinto": {"w": "shotgun_pump_west", "name": "SERRADA LABIRINTO", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/serrada_labirinto.png",
		"pinta": {"a": Color(0.047, 0.043, 0.063), "b": Color(0.078, 0.071, 0.102), "c": Color(0.788, 0.604, 0.243), "rug": Vector3(0.15, 0.3, 0.3), "met": Vector3(0.3, 0.2, 0.95), "tex": "res://assets/weapons/skins/lend_labirinto.png", "est": Vector3(1, 1, 0), "escala": 3, "gasto": 0.2, "lz": {"tex": "res://assets/weapons/skins/lend_labirinto_b.png", "modo": 2, "vel": 0.3, "rep": 4, "larg": 0.25, "base": 0.25, "forca": 2, "desenc": 0, "e1": Color(1.000, 0.722, 0.290), "e2": Color(1.000, 0.941, 0.784), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(7, 14), "c1": Color(1.000, 0.769, 0.353), "c2": Color(1.000, 0.949, 0.816), "modo": 0, "vel": 0.3, "dist": 0.05, "tam": 0.013, "n": 16},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_labirinto.png", "mira_cor": [Color(1.000, 0.945, 0.816), Color(1.000, 0.769, 0.353), Color(1.000, 0.604, 0.180)], "giro": 0.05, "pulso": 0.5, "onda": 0,
		"desc": "Obsidiana polida com um labirinto de ouro incrustado que nunca termina; a luz entra pelo labirinto e corre por todos os caminhos ao mesmo tempo. Mirando sem luneta, aparece a mira especial Labirinto."},
	"saiga_engrenagem": {"w": "shotgun_auto_east", "name": "SAIGA ENGRENAGEM", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/saiga_engrenagem.png",
		"pinta": {"a": Color(0.078, 0.094, 0.125), "b": Color(0.102, 0.122, 0.157), "c": Color(0.722, 0.565, 0.243), "rug": Vector3(0.3, 0.35, 0.3), "met": Vector3(0.85, 0.7, 0.9), "tex": "res://assets/weapons/skins/lend_engrenagem.png", "est": Vector3(1, 1, 0), "escala": 2.2, "gasto": 0.25, "lz": {"tex": "res://assets/weapons/skins/lend_engrenagem_b.png", "modo": 1, "vel": 0.35, "rep": 1, "larg": 0.12, "base": 0.2, "forca": 1.8, "desenc": 0, "e1": Color(1.000, 0.667, 0.227), "e2": Color(1.000, 0.941, 0.784), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(4, 0), "c1": Color(1.000, 0.722, 0.290), "c2": Color(1.000, 0.941, 0.784), "modo": 4, "vel": 0.8, "dist": 0.035, "tam": 0.014, "n": 16},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_engrenagem.png", "mira_cor": [Color(1.000, 0.945, 0.816), Color(1.000, 0.722, 0.290), Color(1.000, 0.541, 0.165)], "giro": 0.12, "pulso": 1, "onda": 0,
		"desc": "Aço azulado escovado com engrenagens de latão, cobre e aço que se encaixam dente com dente; a luz âmbar corre pelos dentes, umas para um lado e outras para o outro, como se girassem. Mirando sem luneta, aparece a mira especial Catraca."},
	"aa12_radioativa": {"w": "shotgun_auto_west", "name": "AA-12 RADIOATIVA", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/aa12_radioativa.png",
		"pinta": {"a": Color(0.102, 0.114, 0.102), "b": Color(0.133, 0.149, 0.133), "c": Color(0.353, 0.604, 0.071), "rug": Vector3(0.45, 0.5, 0.35), "met": Vector3(0.6, 0.4, 0.3), "tex": "res://assets/weapons/skins/lend_radioativa.png", "est": Vector3(1, 1, 0), "escala": 3, "gasto": 0.3, "lz": {"tex": "res://assets/weapons/skins/lend_radioativa_b.png", "modo": 1, "vel": 0.5, "rep": 1, "larg": 0.12, "base": 0.5, "forca": 1.6, "desenc": 1, "e1": Color(0.478, 1.000, 0.102), "e2": Color(0.910, 1.000, 0.627), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(6, 0), "c1": Color(0.659, 1.000, 0.165), "c2": Color(0.910, 1.000, 0.690), "modo": 0, "vel": 0.35, "dist": 0.05, "tam": 0.016, "n": 18},
		"mira": "lend", "mira_tex": "res://assets/weapons/skins/mira_radioativa.png", "mira_cor": [Color(0.918, 1.000, 0.753), Color(0.561, 1.000, 0.165), Color(0.784, 1.000, 0.353)], "giro": 0.15, "pulso": 1, "onda": 0,
		"desc": "Metal escuro coberto de gosma verde-limão que escorre em gotas grossas, cheia de bolhas; a gosma brilha e a luz desce pelas gotas. Mirando sem luneta, aparece a mira especial Átomo."},
	"m9_diamante": {"w": "pistol_full_west", "name": "M9 DIAMANTE ROSA", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/m9_diamante.png",
		"pinta": {"a": Color(0.784, 0.565, 0.416), "b": Color(0.831, 0.627, 0.478), "c": Color(0.722, 0.376, 0.478), "rug": Vector3(0.12, 0.2, 0.15), "met": Vector3(0.35, 0.9, 0.3), "tex": "res://assets/weapons/skins/lend_diamante.png", "est": Vector3(1, 1, 0), "escala": 5, "gasto": 0.15, "lz": {"tex": "res://assets/weapons/skins/lend_diamante_b.png", "modo": 3, "vel": 0.9, "rep": 1, "larg": 0.12, "base": 0.12, "forca": 2.4, "e1": Color(1.000, 0.604, 0.816), "e2": Color(1.000, 1.000, 1.000), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(11, 1), "c1": Color(1.000, 1.000, 1.000), "c2": Color(1.000, 0.690, 0.847), "modo": 3, "vel": 0.7, "dist": 0.02, "tam": 0.014, "n": 16},
		"desc": "Pavê de pedras cor-de-rosa lapidadas, presas em ouro rosé; cada pedra tem facetas e reflexo, e as pedras faíscam cada uma no seu tempo."},
	"cz75_fractal": {"w": "pistol_full_east", "name": "CZ 75 FRACTAL", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/cz75_fractal.png",
		"pinta": {"a": Color(0.051, 0.231, 0.243), "b": Color(0.039, 0.188, 0.200), "c": Color(0.722, 0.565, 0.243), "rug": Vector3(0.25, 0.3, 0.3), "met": Vector3(0.3, 0.2, 0.95), "tex": "res://assets/weapons/skins/lend_fractal.png", "est": Vector3(1, 1, 0), "escala": 3.6, "gasto": 0.2, "lz": {"tex": "res://assets/weapons/skins/lend_fractal_b.png", "modo": 1, "vel": 0.45, "rep": 1, "larg": 0.1, "base": 0.3, "forca": 1.8, "desenc": 1, "e1": Color(1.000, 0.769, 0.353), "e2": Color(1.000, 0.957, 0.816), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(9, 8), "c1": Color(1.000, 0.824, 0.478), "c2": Color(0.373, 0.878, 0.816), "modo": 2, "vel": 0.35, "dist": 0.03, "tam": 0.012, "n": 16},
		"desc": "Laca verde-petróleo com triângulos de ouro que se repetem dentro de si mesmos, cada um guardando três menores; a luz entra do triângulo maior para os menores."},
	"p320_opala": {"w": "pistol_compact_west", "name": "P320 OPALA", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/p320_opala.png",
		"pinta": {"a": Color(0.027, 0.039, 0.071), "b": Color(0.051, 0.063, 0.094), "c": Color(0.114, 0.416, 0.541), "rug": Vector3(0.1, 0.2, 0.2), "met": Vector3(0.2, 0.3, 0.6), "tex": "res://assets/weapons/skins/lend_opala.png", "est": Vector3(1, 1, 0), "escala": 3.4, "gasto": 0.15, "lz": {"tex": "res://assets/weapons/skins/lend_opala_b.png", "modo": 3, "vel": 0.4, "rep": 1, "larg": 0.5, "base": 0.35, "forca": 1.4, "cor": 3, "arco": 0.6, "tinta": 0.35, "e1": Color(1.2, 1.2, 1.2), "e2": Color(2.4, 2.4, 2.4), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(0, 1), "c1": Color(0.561, 0.878, 1.000), "c2": Color(1.000, 0.604, 0.816), "modo": 3, "vel": 0.5, "dist": 0.02, "tam": 0.013, "n": 16, "arco": 1},
		"desc": "Opala negra com manchas de fogo colorido em listras finas, do azul ao laranja; as cores mudam e faíscam como na pedra de verdade."},
	"makarov_radar": {"w": "pistol_compact_east", "name": "MAKAROV RADAR", "rar": "lendario", "dz": 1800,
		"icon": "res://assets/ui/armas/makarov_radar.png",
		"pinta": {"a": Color(0.016, 0.067, 0.039), "b": Color(0.031, 0.125, 0.078), "c": Color(0.122, 0.541, 0.290), "rug": Vector3(0.35, 0.4, 0.35), "met": Vector3(0.3, 0.3, 0.5), "tex": "res://assets/weapons/skins/lend_radar.png", "est": Vector3(1, 1, 0), "escala": 3.4, "gasto": 0.25, "lz": {"tex": "res://assets/weapons/skins/lend_radar_b.png", "modo": 2, "vel": 0.5, "rep": 1, "larg": 0.2, "base": 0.15, "forca": 2, "desenc": 1, "e1": Color(0.102, 1.000, 0.416), "e2": Color(0.784, 1.000, 0.847), "papel": Vector3(1, 1, 0)}},
		"fx": "aura", "aura": {"spr": Vector2(3, 0), "c1": Color(0.227, 1.000, 0.541), "c2": Color(0.784, 1.000, 0.847), "modo": 5, "vel": 0.5, "dist": 0.03, "tam": 0.018, "n": 14},
		"desc": "Tela verde de radar com escopos redondos, anéis, cruz e alvos sobre grade fina; o feixe gira em cada escopo deixando rastro."},
	# --- fim das lendárias de pintura ---
}

static var _meshes := {}
static var _fx_mesh := {}
static var _fx_mats := {}
static var _pmats := {}         # material pintado por arma + skin + modelo (irons ou com luneta)

# ---------------- posse ----------------
## hora atual que nunca volta (atrasar o relógio do celular não devolve tempo de skin)
static func now() -> int:
	return TS.now()

static func info(id: String) -> Dictionary:
	return SKINS.get(id, {})

## exclusiva de um passe ("excl"): não se compra e não sai de caixa, presente nem sorteio; só do nível do passe
static func exclusiva(id: String) -> bool:
	return String(info(id).get("excl", "")) != ""

## texto da faixa da exclusiva ("" = não é)
static func excl_tag(id: String) -> String:
	return String(EXCL.get(String(info(id).get("excl", "")), ""))

## skin com INSPECIONAR na tela ARMAS ("insp": a arma gira e corre o surto de energia dela; showroom.gd inspect)
static func inspecao(id: String) -> bool:
	return bool(info(id).get("insp", false)) and Baixar.arma(id)

static func bought(id: String) -> bool:
	var L = Game.profile.get("gun_skins", [])
	return L is Array and (L as Array).has(id)

## até quando vale a skin temporária (0 = não tem): ganha no passe (bp_items) ou de presente
## (Game.profile.gun_temp = {skin: até quando}, presentes.gd)
static func temp_until(id: String) -> int:
	var best := 0
	var G = Game.profile.get("gun_temp", {})
	if G is Dictionary:
		best = int((G as Dictionary).get(id, 0))
	var bp := String(info(id).get("bp", ""))
	if bp == "":
		return best
	var B = Game.profile.get("bp_items", [])
	if B is Array:
		for b in B:
			if b is Dictionary and String((b as Dictionary).get("id", "")) == bp:
				best = maxi(best, int((b as Dictionary).get("exp", 0)))
	return best

static func owned(id: String) -> bool:
	return SKINS.has(id) and (bought(id) or temp_until(id) > now())

## segundos até a skin temporária sumir (0 = para sempre, ou não tem)
static func left(id: String) -> int:
	if bought(id):
		return 0
	return maxi(0, temp_until(id) - now())

## tempo que falta com dias, horas e minutos (nas telas, conta ao vivo com TS.live)
static func left_text(id: String) -> String:
	return TS.fmt(left(id))

## skins da arma w
static func for_weapon(w: String) -> Array:
	var out := []
	for k in SKINS:
		if String(SKINS[k].w) == w:
			out.append(k)
	return out

## skin equipada na arma w ("" = a normal); se venceu, sai sozinha
static func equipped(w: String) -> String:
	var E = Game.profile.get("gun_skin", {})
	if not (E is Dictionary):
		return ""
	var id := String((E as Dictionary).get(w, ""))
	if id == "":
		return ""
	if not owned(id) or String(SKINS[id].w) != w:
		(E as Dictionary).erase(w)
		Game.save()
		return ""
	return id

static func equip(w: String, id: String) -> void:
	var E = Game.profile.get("gun_skin", {})
	if not (E is Dictionary):
		E = {}
	if id == "":
		(E as Dictionary).erase(w)
	else:
		(E as Dictionary)[w] = id
	Game.profile["gun_skin"] = E
	Game.save()

## compra na loja (para sempre) e já equipa: lendárias com Moedas DZ, pinturas com dinheiro
static func buy(id: String) -> bool:
	var it := info(id)
	if it.is_empty() or bought(id) or exclusiva(id) or not (it.has("price") or it.has("dz")):
		return false          # exclusiva do passe (ou sem preço): não se compra
	var P: Dictionary = Game.profile
	if it.has("price"):
		# skin de pintura: dinheiro
		if int(P.coins) < int(it.price):
			return false
		P.coins = int(P.coins) - int(it.price)
	else:
		if int(P.get("dz", 0)) < int(it.dz):
			return false
		P["dz"] = int(P.get("dz", 0)) - int(it.dz)
	var L = P.get("gun_skins", [])
	if not (L is Array):
		L = []
	(L as Array).append(id)
	P["gun_skins"] = L
	equip(String(it.w), id)
	return true

## item "arma" coletado no passe (battle_pass.gd): marca até quando vale (com "days") ou guarda para sempre (sem
## "days": entra em gun_skins como comprada) e equipa se a arma estiver sem skin
static func on_claim(entry: Dictionary) -> void:
	for k in SKINS:
		if String(SKINS[k].get("bp", "")) != String(entry.get("id", "")):
			continue
		if SKINS[k].has("days"):
			entry["exp"] = now() + int(SKINS[k].days) * 86400
		else:
			entry["perm"] = true
			var L = Game.profile.get("gun_skins", [])
			if not (L is Array):
				L = []
			if not (L as Array).has(k):
				(L as Array).append(k)
			Game.profile["gun_skins"] = L
		var E = Game.profile.get("gun_skin", {})
		if not (E is Dictionary):
			E = {}
		var w := String(SKINS[k].w)
		if String((E as Dictionary).get(w, "")) == "" or not owned(String((E as Dictionary).get(w, ""))):
			(E as Dictionary)[w] = k
		Game.profile["gun_skin"] = E

## skin ligada a um item do passe ("" = nenhuma) e o ícone dela
static func by_bp(bp: String) -> String:
	for k in SKINS:
		if String(SKINS[k].get("bp", "")) == bp:
			return k
	return ""

static func bp_icon(bp: String) -> String:
	var k := by_bp(bp)
	return String(SKINS[k].icon) if k != "" else ""

# ---------------- visual ----------------
## modelo da arma com a skin (irons = sem luneta: com o braseiro da mira especial)
static func mesh(id: String, irons := true) -> Mesh:
	var it := info(id)
	if not Baixar.arma(id):
		return DZModels.weapon(String(it.get("w", "")), irons)
	var path := String(it.mesh if irons else it.mesh_f)
	if not _meshes.has(path):
		_meshes[path] = load(path)
	return _meshes[path]

## modelo da arma w para mostrar (skin se for dela, senão a normal; a de pintura usa o modelo normal com material())
static func weapon_mesh(w: String, id: String, irons := true) -> Mesh:
	if id != "" and SKINS.has(id) and String(SKINS[id].w) == w and Baixar.arma(id):
		if not is_paint(id):
			return mesh(id, irons)
		if no_irons(id):
			return DZModels.weapon_bare(w, irons)
	return DZModels.weapon(w, irons)

## lendária de pintura com mira especial: a arma não tem mira de ferro (nem deitada, nem com luneta), só a mira especial
static func no_irons(id: String) -> bool:
	return is_paint(id) and (SKINS[id] as Dictionary).has("mira")

## skin de pintura (o mesmo modelo da arma com tinta por cima). Não baixada: sem tinta (visual normal, com mira de ferro)
static func is_paint(id: String) -> bool:
	return id != "" and SKINS.has(id) and (SKINS[id] as Dictionary).has("pinta") and Baixar.arma(id)

## põe a tinta da skin id num material de arma (cópia própria: a da mão, com a telha e o ferrolho andando, e a dos
## pentes da recarga); id sem pintura tira a tinta
static func paint(m: Material, id: String) -> void:
	if not (m is ShaderMaterial):
		return
	var sm := m as ShaderMaterial
	if not is_paint(id):
		if sm.get_shader_parameter("sk_on") != null and float(sm.get_shader_parameter("sk_on")) > 0.0:
			sm.set_shader_parameter("sk_on", 0.0)
		return
	var P: Dictionary = SKINS[id].pinta
	sm.set_shader_parameter("sk_on", 1.0)
	for k in ["a", "b", "c"]:
		var c: Color = P.get(k, Color(0.5, 0.5, 0.5))
		sm.set_shader_parameter("sk_" + k, Vector3(c.r, c.g, c.b))
	sm.set_shader_parameter("sk_rug", P.get("rug", Vector3(0.42, 0.5, 0.45)))
	sm.set_shader_parameter("sk_met", P.get("met", Vector3.ZERO))
	sm.set_shader_parameter("sk_est", P.get("est", Vector3.ZERO) if P.has("tex") else Vector3.ZERO)
	sm.set_shader_parameter("sk_tex", load(String(P.tex)) if P.has("tex") else null)
	sm.set_shader_parameter("sk_escala", float(P.get("escala", 5.0)))
	sm.set_shader_parameter("sk_desloc", P.get("desloc", Vector2.ZERO))
	sm.set_shader_parameter("sk_gasto", float(P.get("gasto", 0.5)))
	var L: Dictionary = P.get("lz", {})
	if L.is_empty():
		sm.set_shader_parameter("sk_lz_a", Vector4.ZERO)
		return
	sm.set_shader_parameter("sk_tex2", load(String(L.tex)))
	sm.set_shader_parameter("sk_lz_a", Vector4(float(L.modo), float(L.get("vel", 1.0)), float(L.get("rep", 1.0)), float(L.get("larg", 0.15))))
	sm.set_shader_parameter("sk_lz_b", Vector4(float(L.get("base", 0.25)), float(L.get("forca", 1.5)), float(L.get("desenc", 0.0)), float(L.get("cor", 0.0))))
	var fl: Vector3 = L.get("flui", Vector3.ZERO)
	sm.set_shader_parameter("sk_lz_c", Vector4(fl.x, fl.y, fl.z, float(L.get("arco", 0.0))))
	sm.set_shader_parameter("sk_lz_p", L.get("papel", Vector3.ONE))
	for k in ["e1", "e2"]:
		var c: Color = L.get(k, Color.WHITE)
		sm.set_shader_parameter("sk_emi" + k.substr(1), Vector3(c.r, c.g, c.b))
	sm.set_shader_parameter("sk_escala2", float(L.get("escala", 0.0)))
	sm.set_shader_parameter("sk_lz_t", float(L.get("tinta", 0.0)))

## material pintado da arma w com a skin id para o material_override (null = sem pintura: fica o do modelo). Um por
## arma, skin e modelo, dividido por todo mundo que mostra (mão sem peça andando, costas, outros jogadores, vitrine)
static func material(w: String, id: String, irons := true) -> Material:
	if not is_paint(id) or String(SKINS[id].w) != w:
		return null
	var key := "%s|%s|%d" % [w, id, int(irons)]
	if _pmats.has(key):
		return _pmats[key]
	var ms: Mesh = DZModels.weapon_bare(w, irons) if no_irons(id) else DZModels.weapon(w, irons)
	var base: Material = ms.surface_get_material(0) if ms else null
	if not (base is ShaderMaterial):
		return null
	var m := (base as ShaderMaterial).duplicate() as ShaderMaterial
	paint(m, id)
	_pmats[key] = m
	return m

## arma sozinha na vitrine (tela ARMAS, ícone): material próprio com os cristais da soleira à mostra. Na mão o shader
## recolhe eles para dentro da coronha (a soleira entra no peito; kar98gelo.gdshader, "coronha"). Shader com "surto"
## (SCAR OSSUÁRIO): material próprio também, para a inspeção da tela ARMAS acender só esta
static func showcase(mi: MeshInstance3D, w := "", id := "") -> void:
	var m: Material = mi.mesh.surface_get_material(0) if mi.mesh else null
	mi.material_override = material(w, id, true)
	if mi.material_override:
		return
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		for u in (m as ShaderMaterial).shader.get_shader_uniform_list():
			if String(u.name) == "coronha" or String(u.name) == "surto":
				var d := (m as ShaderMaterial).duplicate() as ShaderMaterial
				if String(u.name) == "coronha":
					d.set_shader_parameter("coronha", 1.0)
				mi.material_override = d
				return

## efeito preso na arma (filho do modelo: chamas e brasas, ou flocos de neve e névoa); local = do jogador desta tela
## (material próprio: o efeito diminui quando ele mira e o da mira especial some com luneta, "brasa"); vitrine = a arma
## sozinha (a neve sai também dos cristais da soleira, que na mão ficam recolhidos)
static func fx(id: String, local := false, vitrine := false) -> MeshInstance3D:
	var it := info(id)
	var k := String(it.get("fx", ""))
	if not FX.has(k) or not Baixar.arma(id):
		return null
	var mk := id if k == "aura" else k          # partículas: material por skin (cores e desenhos dela)
	if not _fx_mats.has(mk):
		var m := ShaderMaterial.new()
		m.shader = FX[k].shader
		for u in FX[k].tex:
			m.set_shader_parameter(u, load(String(FX[k].tex[u])))
		if k == "aura":
			var A: Dictionary = it.aura
			for u in ["c1", "c2"]:
				var c: Color = A.get(u, Color.WHITE)
				m.set_shader_parameter(u, Vector3(c.r, c.g, c.b))
			m.set_shader_parameter("spr", A.get("spr", Vector2.ZERO))
			m.set_shader_parameter("modo", float(A.get("modo", 0)))
			m.set_shader_parameter("vel", float(A.get("vel", 0.5)))
			m.set_shader_parameter("dist", float(A.get("dist", 0.05)))
			m.set_shader_parameter("arco", float(A.get("arco", 0.0)))
		_fx_mats[mk] = m
	var mi := MeshInstance3D.new()
	mi.name = "EfeitoSkin"
	match k:
		"neve":
			mi.mesh = _neve_build(id, vitrine)
		"aura":
			mi.mesh = _aura_build(id)
		"almas":
			mi.mesh = _almas_build(id)
		_:
			mi.mesh = _fx_build(id)
	mi.set_meta("fx", k)
	mi.extra_cull_margin = 0.3
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = (_fx_mats[mk] as ShaderMaterial).duplicate() if local else _fx_mats[mk]
	return mi

## efeito mirando (s: 0 = sem mirar, 1 = mirando; só no material próprio do jogador desta tela). Fogo: as chamas ficam
## línguas finas de pé (largura cai mais que a altura) e mais fracas, para não tapar a mira nem virar faixa deitada.
## Neve: flocos menores e mais fracos, quase sem névoa
static func fx_aim(mi: MeshInstance3D, s: float) -> void:
	var m := mi.material_override as ShaderMaterial
	var A: Dictionary = (FX.get(String(mi.get_meta("fx", "")), {}) as Dictionary).get("aim", {})
	for u in A:
		m.set_shader_parameter(u, lerpf(float(A[u][0]), float(A[u][1]), s))

## mira especial: holografia na linha de mira, em cima do braseiro ou da coroa de gelo (só do jogador desta tela)
static func reticle(id: String) -> MeshInstance3D:
	var it := info(id)
	var k := String(it.get("mira", ""))
	if not MIRAS.has(k) or not Baixar.arma(id):
		return null
	var mi := MeshInstance3D.new()
	mi.name = "MiraSkin"
	var auto := _mira_auto(String(it.w))
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * float(it.get("mira_size", auto[1]))
	mi.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = MIRAS[k].shader
	if k == "lend":
		m.set_shader_parameter("tex", load(String(it.mira_tex)))
		var mc: Array = it.get("mira_cor", [Color.WHITE, Color.WHITE, Color.WHITE])
		for i in 3:
			var c: Color = mc[i]
			m.set_shader_parameter("c%d" % (i + 1), Vector3(c.r, c.g, c.b))
		for u in ["giro", "pulso", "onda", "arco"]:
			if it.has(u):
				m.set_shader_parameter(u, float(it[u]))
	else:
		m.set_shader_parameter("tex", load(String(MIRAS[k].tex)))
		m.set_shader_parameter("tex_t", load(String(MIRAS[k].tex_t)))
	m.render_priority = 10
	mi.material_override = m
	mi.position = it.get("mira_pos", auto[0])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi

## lugar e tamanho da mira especial sem "mira_pos"/"mira_size": em cima da massa (3 cm atrás da ponta, na altura da linha
## de mira) e do mesmo tamanho visto do olho em todas as armas (0,25 da distância até o olho na mira de ferro, gun.gd
## _iron_pose)
static func _mira_auto(w: String) -> Array:
	var W: Dictionary = DZItems.WEAPONS.get(w, {})
	if not W.has("SF"):
		return [Vector3.ZERO, 0.08]
	var pistol := String(W.get("kind", "")) == "pistol"
	var z := -(float(W.SF[0]) - 3.0) / 100.0
	var eye := -float(W.SR[0]) / 100.0 + float(W.get("ER", 44.0 if pistol else 17.0)) / 100.0
	return [Vector3(0.0, float(W.SF[1]) / 100.0, z), (eye - z) * 0.25]

## começo da partida: desenha cada skin (e a holográfica) uma vez, minúscula, na frente da câmera (meio segundo). Assim o
## celular monta os shaders no carregamento, e não na hora em que alguém aparece com ela no meio de uma briga.
static func warm(host: Node) -> void:
	# pinturas equipadas pelo jogador: as texturas da tinta eram lidas só na hora de pegar a arma (fica o mesmo material)
	for w in DZItems.WEAPONS:
		var sk := equipped(String(w))
		if sk != "" and is_paint(sk):
			material(String(w), sk)
	if not host.is_inside_tree():
		return
	var cam := host.get_viewport().get_camera_3d()
	if cam == null:
		return
	var lend := false
	for id in SKINS:
		if not Baixar.arma(id):
			continue          # não baixada: ninguém aparece com ela (fica com o visual normal)
		var pt := is_paint(id)
		if pt and (lend or not SKINS[id].has("fx")):
			continue          # pintura: o shader é o da arma normal (só muda o valor dos uniformes)
		lend = lend or pt     # lendária de pintura: as partículas e a mira são os mesmos shaders em todas (uma basta)
		var n := Node3D.new()
		n.name = "AquecerSkin"
		n.position = Vector3(0, 0, -0.6)
		n.scale = Vector3.ONE * 0.0004
		var a := MeshInstance3D.new()
		a.mesh = weapon_mesh(String(SKINS[id].w), id) if pt else mesh(id, true)
		a.material_override = material(String(SKINS[id].w), id) if pt else null
		a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(a)
		var f := fx(id)
		if f:
			a.add_child(f)
		var r := reticle(id)
		if r:
			r.visible = true
			a.add_child(r)
		cam.add_child(n)
		cam.get_tree().create_timer(0.5).timeout.connect(n.queue_free)
	# holográfica 1x: o vidro e o retículo têm shaders próprios (montados aqui, não na primeira vez que alguém mira)
	var h := MeshInstance3D.new()
	h.name = "AquecerHolo"
	h.mesh = DZModels.item("holo")
	h.position = Vector3(0, 0, -0.6)
	h.scale = Vector3.ONE * 0.0004
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(h)
	cam.get_tree().create_timer(0.5).timeout.connect(h.queue_free)

## arma na mão de outro jogador: modelo da skin (se for daquela arma) e o efeito dela
static func apply_remote(hand: MeshInstance3D, w: String, id: String) -> void:
	var ok := id != "" and SKINS.has(id) and String(SKINS[id].w) == w and Baixar.arma(id)
	hand.mesh = weapon_mesh(w, id if ok else "") if DZItems.WEAPONS.has(w) else null
	hand.material_override = material(w, id) if ok and hand.mesh != null else null
	var old := hand.get_node_or_null("EfeitoSkin")
	if old:
		old.name = "EfeitoVelho"
		old.queue_free()
	if ok and hand.mesh != null:
		var f := fx(id)
		if f:
			f.layers = hand.layers
			hand.add_child(f)

static func _d2m(x: float, y: float, s: float) -> Vector3:
	return Vector3(s, y, -(x - 14.0)) * 0.01

## malha das chamas: um quadrado por chama (todos os cantos no ponto da arma; o shader abre virado para a câmera)
static func _fx_build(id: String) -> ArrayMesh:
	if _fx_mesh.has(id):
		return _fx_mesh[id]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	var L := []          # [ponto, largura, altura, fase, tipo, subida]
	# saindo dos lados do guarda-mão, uma encostada na outra (mais altas perto do cano)
	for sd in [-1.0, 1.0]:
		for k in 6:
			var f := float(k) / 5.0
			L.append([_d2m(22.5 + float(k) * 4.5 + rng.randf_range(-0.6, 0.6), 0.1, 2.2 * sd), (4.0 + 1.2 * f) * 0.01,
				(2.6 + 2.2 * f) * 0.01 * rng.randf_range(0.85, 1.15), rng.randf(), 0.0, 0.0])
	# coroa do cano
	L.append([_d2m(57.3, 0.9, 0.0), 0.03, 0.042, rng.randf(), 0.0, 0.0])
	L.append([_d2m(56.6, 0.0, 1.0), 0.026, 0.034, rng.randf(), 0.0, 0.0])
	L.append([_d2m(56.6, 0.0, -1.0), 0.026, 0.034, rng.randf(), 0.0, 0.0])
	# brasas do braseiro da mira
	L.append([_d2m(41.95, 4.3, 0.25), 0.02, 0.026, rng.randf(), 0.5, 0.0])
	L.append([_d2m(42.45, 4.3, -0.2), 0.018, 0.022, rng.randf(), 0.5, 0.0])
	# fagulhas subindo
	for k in 16:
		var x := rng.randf_range(20.0, 48.0) if k < 12 else rng.randf_range(53.0, 58.0)
		L.append([_d2m(x, rng.randf_range(-0.5, 2.0), rng.randf_range(-2.0, 2.0)), rng.randf_range(0.0035, 0.0055), 0.0, rng.randf(), 1.0, rng.randf_range(0.5, 1.0)])
	var V := PackedVector3Array()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var C := PackedColorArray()
	var I := PackedInt32Array()
	for e in L:
		var b := V.size()
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			V.append(e[0])
			U.append(c)
			U2.append(Vector2(float(e[1]), float(e[2])))
			# alfa = lado da arma (0 esquerda, 0,5 meio, 1 direita): mirando, a chama abre para o lado dela
			C.append(Color(float(e[3]), float(e[4]), float(e[5]), clampf(0.5 + (e[0] as Vector3).x / 0.044, 0.0, 1.0)))
		I.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = U2
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = I
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_fx_mesh[id] = am
	return am

## ponto do desenho da Kar98 (cm: x da soleira para a frente, y para cima, s para a direita) no modelo (tools/build_kar98.gd)
static func _k2m(x: float, y: float, s: float) -> Vector3:
	return Vector3(s, y, -(x - 54.0)) * 0.01

## malha da neve da KAR98 GLACIAL: um quadrado por floco (todos os cantos no ponto da arma; o shader solta o floco para
## fora e para baixo, girando, e faz a névoa fria escorrer). COLOR = fase, tipo (floco 0..0,75 ou névoa 1), quanto sai
## para fora, lado da arma; UV2 = tamanho e queda (m), queda negativa = da coroa da mira (some com luneta).
## vitrine = a arma sozinha: também dos cristais da soleira (na mão ela fica no peito e eles recolhidos)
static func _neve_build(id: String, vitrine := false) -> ArrayMesh:
	var ck := id + ("|v" if vitrine else "")
	if _fx_mesh.has(ck):
		return _fx_mesh[ck]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9811
	var L := []          # [ponto, tamanho, queda, fase, tipo, para fora, lado]
	# regiões dos espinhos: [x0, x1, y0, y1, s, flocos, coroa]
	var R := [[66.0, 81.0, -7.0, -4.5, 1.0, 5, false], [64.0, 80.0, -3.2, -1.2, 2.7, 4, false], [82.5, 93.0, -5.0, -2.5, 2.2, 3, false],
		[108.0, 109.2, 2.4, 3.4, 1.0, 3, true]]
	if vitrine:
		R.append_array([[1.0, 12.0, -0.5, 3.5, 1.3, 6, false], [5.0, 16.0, -17.5, -13.5, 1.0, 4, false], [3.0, 15.0, -12.0, -5.0, 2.7, 4, false]])
	for r in R:
		for k in int(r[5]):
			var sd := 1.0 if k % 2 == 0 else -1.0
			var s := float(r[4]) * rng.randf_range(0.6, 1.0) * sd
			var crown := bool(r[6])
			var fall := rng.randf_range(0.08, 0.15) * (0.6 if crown else 1.0)
			L.append([_k2m(rng.randf_range(float(r[0]), float(r[1])), rng.randf_range(float(r[2]), float(r[3])), s),
				rng.randf_range(0.011, 0.017) * (0.8 if crown else 1.0), -fall if crown else fall, rng.randf(), float(rng.randi_range(0, 3)) * 0.25,
				rng.randf_range(0.35, 1.0), 0.5 + 0.5 * sd])
	# névoa fria escorrendo embaixo dos espinhos e da coroa
	for e in [[70.0, -5.2, 0.065, 0.09, false], [77.5, -4.8, 0.055, 0.08, false], [10.5, -15.8, 0.07, 0.1, false], [4.0, 1.8, 0.06, 0.07, false],
			[88.5, -4.2, 0.05, 0.07, false], [108.6, 2.0, 0.035, 0.05, true]]:
		if float(e[0]) < 22.0 and not vitrine:
			continue
		var fall := float(e[3])
		L.append([_k2m(float(e[0]), float(e[1]), 0.0), float(e[2]), -fall if bool(e[4]) else fall, rng.randf(), 1.0, 0.0, 0.5])
	var V := PackedVector3Array()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var C := PackedColorArray()
	var I := PackedInt32Array()
	for e in L:
		var b := V.size()
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			V.append(e[0])
			U.append(c)
			U2.append(Vector2(float(e[1]), float(e[2])))
			C.append(Color(float(e[3]), float(e[4]), float(e[5]), float(e[6])))
		I.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = U2
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = I
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_fx_mesh[ck] = am
	return am

## malha das partículas da lendária de pintura: um quadrado por partícula, preso num ponto da superfície da arma
## (gun_aura_pts.gd; o shader arma_aura.gdshader solta, gira ou faz cintilar). COLOR = fase, sorteio, jeito;
## NORMAL = para fora da arma; UV2 = tamanho (m) e velocidade
static func _aura_build(id: String) -> ArrayMesh:
	if _fx_mesh.has(id):
		return _fx_mesh[id]
	var it := info(id)
	var A: Dictionary = it.aura
	var pts: Array = AuraPts.P.get(String(it.w), [])
	var n := mini(int(A.get("n", 20)), pts.size() / 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id) & 0x7fffffff
	var V := PackedVector3Array()
	var NR := PackedVector3Array()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var C := PackedColorArray()
	var I := PackedInt32Array()
	for k in n:
		var b := V.size()
		var sz := float(A.get("tam", 0.012)) * rng.randf_range(0.7, 1.25)
		var sp := rng.randf_range(0.75, 1.3)
		var col := Color(rng.randf(), rng.randf(), rng.randf(), 1.0)
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			V.append(pts[k * 2])
			NR.append(pts[k * 2 + 1])
			U.append(c)
			U2.append(Vector2(sz, sp))
			C.append(col)
		I.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = NR
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = U2
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = I
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_fx_mesh[id] = am
	return am

## ponto do desenho da SCAR (cm: x da soleira da caixa para a frente, y para cima, s para a direita) no modelo
## (tools/build_scar.gd model())
static func _s2m(x: float, y: float, s: float) -> Vector3:
	return Vector3(s, y, -(x - 16.0)) * 0.01

## malha das brasas da SCAR OSSUÁRIO: um quadrado por partícula (os cantos no ponto da arma; scar_oss_almas.gdshader
## abre virado para a câmera e faz subir). 25 ao todo: olhos das caveiras do encaixe do pente (brasa e fumaça), da
## caveira pequena do pente, frestas das colunas de vértebras, rachaduras em volta do encaixe, respiros acesos atrás das
## costelas e os olhos da caveira da mira (tipo 0,5: some com luneta e mirando).
## COLOR = fase, tipo, quanto sobe, sorteio; UV2 = tamanho (m) e velocidade
static func _almas_build(id: String) -> ArrayMesh:
	if _fx_mesh.has(id):
		return _fx_mesh[id]
	var rng := RandomNumberGenerator.new()
	rng.seed = 6197
	var L := []          # [ponto, tipo, tamanho, velocidade, subida]
	for sd in [-1.0, 1.0]:
		# caveiras do encaixe do pente (tools/make_scar_ossuario.py peca_caveira_encaixe): uma brasa saindo de cada
		# órbita e um fio de fumaça (a alma) do nariz
		for ex in [-0.5, 0.5]:
			L.append([_s2m(15.25 + ex, -4.24, 3.0 * sd), 0.0, rng.randf_range(0.007, 0.009), rng.randf_range(0.35, 0.5), rng.randf_range(0.6, 1.0)])
		L.append([_s2m(15.25, -4.75, 3.05 * sd), 1.0, rng.randf_range(0.013, 0.016), rng.randf_range(0.18, 0.24), rng.randf_range(0.7, 1.0)])
		# caveira da mira (peca_mira): uma brasa em cada órbita, olhando para quem mira
		L.append([_s2m(41.2, 4.67, 0.28 * sd), 0.5, rng.randf_range(0.005, 0.007), rng.randf_range(0.4, 0.6), rng.randf_range(0.4, 0.7)])
	# frestas das colunas de vértebras (caixa, coronha e pente), rachaduras em volta do encaixe, veios das costelas e o
	# fundo dos respiros
	var R := [[8.0, -1.0, -2.3], [12.6, -1.0, -2.3], [3.4, -1.0, 2.3], [-6.5, 0.86, 1.85], [-12.0, 0.86, -1.85],
		[16.2, -9.1, 1.65], [16.3, -10.3, -1.65], [12.4, -3.3, 1.98], [17.9, -5.4, -1.98], [36.5, 0.5, 2.3], [39.6, -0.5, -2.3]]
	for e in R:
		L.append([_s2m(float(e[0]), float(e[1]), float(e[2])), 0.0, rng.randf_range(0.005, 0.0075), rng.randf_range(0.35, 0.6), rng.randf_range(0.5, 1.0)])
	for e in [[34.0, -0.8, 1.35], [39.2, -0.8, -1.35], [34.0, -0.8, -1.35], [39.2, -0.8, 1.35]]:
		L.append([_s2m(float(e[0]), float(e[1]), float(e[2])), 0.0, rng.randf_range(0.0055, 0.007), rng.randf_range(0.3, 0.45), rng.randf_range(0.7, 1.0)])
	# caveira pequena do pente (peca_pente): brasa na órbita da direita, fumaça na da esquerda
	L.append([_s2m(16.6, -13.59, 2.05), 0.0, 0.007, 0.42, 0.8])
	L.append([_s2m(16.15, -13.59, -2.05), 1.0, 0.012, 0.2, 0.8])
	var V := PackedVector3Array()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var C := PackedColorArray()
	var I := PackedInt32Array()
	for e in L:
		var b := V.size()
		var col := Color(rng.randf(), float(e[1]), float(e[4]), rng.randf())
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			V.append(e[0])
			U.append(c)
			U2.append(Vector2(float(e[2]), float(e[3])))
			C.append(col)
		I.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = U2
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = I
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_fx_mesh[id] = am
	return am
