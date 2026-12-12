## SKINS DE ARMA: visual novo de uma arma. A arma continua a mesma (dano, recuo, pente e miras na mesma linha).
##  - Loja (aba ARMAS): compra com Moedas DZ e fica para sempre (Game.profile.gun_skins).
##  - Passe de batalha (tipo "arma"): vai para Game.profile.bp_items com "exp" = até quando vale (some uns dias
##    depois de coletar). Comprar na loja depois deixa para sempre.
##  - Equipada por arma em Game.profile.gun_skin {arma: skin}; vencida, a arma volta ao normal sozinha.
##  - O relógio não anda para trás: guarda a maior hora já vista (Game.profile.clk), então atrasar a hora do celular
##    não estica a skin temporária.
##  - "fx": efeito preso na arma (FX: "fogo" = chamas da M4 LABAREDA, "neve" = flocos e névoa fria da KAR98 GLACIAL);
##    "mira": mira especial (MIRAS) quando mira sem luneta, no ponto mira_pos do modelo.
##  - Skins de pintura (lote 3, "pinta"): o mesmo modelo da arma com tinta por cima do acabamento (a camada de skin de
##    cada shader de arma, assets/weapons/skins/arma_skin.gdshaderinc). Comum = só cores; rara = estampa. Vendidas na
##    loja com dinheiro ("price"; ficam em Game.profile.gun_skins como as outras).
##    "pinta": {"a" corpo, "b" guarnição, "c" detalhe (Color); "rug"/"met" (Vector3: corpo, guarnição, detalhe);
##    "tex" estampa (png: RGB = cor, A = quanto pinta); "est" (Vector3) quanto de estampa em cada papel; "escala"
##    repetições da estampa por metro; "desloc" (Vector2); "gasto" quanto a tinta gasta nas quinas e nos riscos}
extends RefCounted

const DZModels = preload("res://scripts/models.gd")
const DZItems = preload("res://scripts/items.gd")
const TS = preload("res://scripts/tempo_skin.gd")

## efeitos das skins: shader, texturas e o que muda mirando (uniforme: [sem mirar, mirando])
const FX := {
	"fogo": {"shader": preload("res://assets/weapons/m4lab_fogo.gdshader"), "tex": {"tex_t": "res://assets/weapons/m4lab_t.png"},
		"aim": {"altura": [1.0, 0.8], "largura": [1.0, 0.42], "abre": [0.0, 0.4], "forca": [1.0, 0.65]}},
	"neve": {"shader": preload("res://assets/weapons/kar98gelo_neve.gdshader"),
		"tex": {"tex": "res://assets/weapons/kar98gelo_neve.png", "tex_t": "res://assets/weapons/kar98gelo_t.png"},
		"aim": {"forca": [1.0, 0.6], "tam": [1.0, 0.7], "nevoa": [1.0, 0.2]}},
}
## miras especiais: shader e texturas
const MIRAS := {
	"brasa": {"shader": preload("res://assets/weapons/m4lab_mira.gdshader"), "tex": "res://assets/weapons/m4lab_mira.png",
		"tex_t": "res://assets/weapons/m4lab_t.png"},
	"floco": {"shader": preload("res://assets/weapons/kar98gelo_mira.gdshader"), "tex": "res://assets/weapons/kar98gelo_mira.png",
		"tex_t": "res://assets/weapons/kar98gelo_t.png"},
}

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

static func bought(id: String) -> bool:
	var L = Game.profile.get("gun_skins", [])
	return L is Array and (L as Array).has(id)

## até quando vale a skin ganha no passe (0 = não tem)
static func temp_until(id: String) -> int:
	var bp := String(info(id).get("bp", ""))
	if bp == "":
		return 0
	var best := 0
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
	if it.is_empty() or bought(id):
		return false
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

## item "arma" coletado no passe (battle_pass.gd): marca até quando vale e equipa se a arma estiver sem skin
static func on_claim(entry: Dictionary) -> void:
	for k in SKINS:
		if String(SKINS[k].get("bp", "")) != String(entry.get("id", "")):
			continue
		entry["exp"] = now() + int(SKINS[k].get("days", 10)) * 86400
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
	var path := String(it.mesh if irons else it.mesh_f)
	if not _meshes.has(path):
		_meshes[path] = load(path)
	return _meshes[path]

## modelo da arma w para mostrar (skin se for dela, senão a normal; a de pintura usa o modelo normal com material())
static func weapon_mesh(w: String, id: String, irons := true) -> Mesh:
	if id != "" and SKINS.has(id) and String(SKINS[id].w) == w and not is_paint(id):
		return mesh(id, irons)
	return DZModels.weapon(w, irons)

## skin de pintura (o mesmo modelo da arma com tinta por cima)
static func is_paint(id: String) -> bool:
	return id != "" and SKINS.has(id) and (SKINS[id] as Dictionary).has("pinta")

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

## material pintado da arma w com a skin id para o material_override (null = sem pintura: fica o do modelo). Um por
## arma, skin e modelo, dividido por todo mundo que mostra (mão sem peça andando, costas, outros jogadores, vitrine)
static func material(w: String, id: String, irons := true) -> Material:
	if not is_paint(id) or String(SKINS[id].w) != w:
		return null
	var key := "%s|%s|%d" % [w, id, int(irons)]
	if _pmats.has(key):
		return _pmats[key]
	var ms: Mesh = DZModels.weapon(w, irons)
	var base: Material = ms.surface_get_material(0) if ms else null
	if not (base is ShaderMaterial):
		return null
	var m := (base as ShaderMaterial).duplicate() as ShaderMaterial
	paint(m, id)
	_pmats[key] = m
	return m

## arma sozinha na vitrine (tela ARMAS, ícone): material próprio com os cristais da soleira à mostra. Na mão o shader
## recolhe eles para dentro da coronha (a soleira entra no peito; kar98gelo.gdshader, "coronha")
static func showcase(mi: MeshInstance3D, w := "", id := "") -> void:
	var m: Material = mi.mesh.surface_get_material(0) if mi.mesh else null
	mi.material_override = material(w, id, true)
	if mi.material_override:
		return
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		for u in (m as ShaderMaterial).shader.get_shader_uniform_list():
			if String(u.name) == "coronha":
				var d := (m as ShaderMaterial).duplicate() as ShaderMaterial
				d.set_shader_parameter("coronha", 1.0)
				mi.material_override = d
				return

## efeito preso na arma (filho do modelo: chamas e brasas, ou flocos de neve e névoa); local = do jogador desta tela
## (material próprio: o efeito diminui quando ele mira e o da mira especial some com luneta, "brasa"); vitrine = a arma
## sozinha (a neve sai também dos cristais da soleira, que na mão ficam recolhidos)
static func fx(id: String, local := false, vitrine := false) -> MeshInstance3D:
	var k := String(info(id).get("fx", ""))
	if not FX.has(k):
		return null
	if not _fx_mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = FX[k].shader
		for u in FX[k].tex:
			m.set_shader_parameter(u, load(String(FX[k].tex[u])))
		_fx_mats[k] = m
	var mi := MeshInstance3D.new()
	mi.name = "EfeitoSkin"
	mi.mesh = _neve_build(id, vitrine) if k == "neve" else _fx_build(id)
	mi.set_meta("fx", k)
	mi.extra_cull_margin = 0.3
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = (_fx_mats[k] as ShaderMaterial).duplicate() if local else _fx_mats[k]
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
	if not MIRAS.has(k):
		return null
	var mi := MeshInstance3D.new()
	mi.name = "MiraSkin"
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * float(it.get("mira_size", 0.09))
	mi.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = MIRAS[k].shader
	m.set_shader_parameter("tex", load(String(MIRAS[k].tex)))
	m.set_shader_parameter("tex_t", load(String(MIRAS[k].tex_t)))
	m.render_priority = 10
	mi.material_override = m
	mi.position = it.get("mira_pos", Vector3.ZERO)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi

## começo da partida: desenha cada skin (e a holográfica) uma vez, minúscula, na frente da câmera (meio segundo). Assim o
## celular monta os shaders no carregamento, e não na hora em que alguém aparece com ela no meio de uma briga.
static func warm(host: Node) -> void:
	if not host.is_inside_tree():
		return
	var cam := host.get_viewport().get_camera_3d()
	if cam == null:
		return
	for id in SKINS:
		if is_paint(id):
			continue          # pintura: o shader é o da arma normal (só muda o valor dos uniformes)
		var n := Node3D.new()
		n.name = "AquecerSkin"
		n.position = Vector3(0, 0, -0.6)
		n.scale = Vector3.ONE * 0.0004
		var a := MeshInstance3D.new()
		a.mesh = mesh(id, true)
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
	var ok := id != "" and SKINS.has(id) and String(SKINS[id].w) == w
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
