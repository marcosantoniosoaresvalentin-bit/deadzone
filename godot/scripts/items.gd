## Catálogo de armas e itens do Deadzone (dados; nada aqui desenha nada).
## Armas: 20 modelos reais "Flat Guns West/East" (OpenGameArt, CC0), cada uma com o seu calibre, pente,
## dano, cadência, alcance, tempo de recarga e recuo. Os pontos de encaixe (empunhadura G, mão de apoio F,
## mira S, trilho R e boca do cano M) foram medidos no próprio modelo (cm; z para a frente do cano).
## Itens: munição por calibre, kits de cura, bebidas, granadas, capacete, colete, mochila e acessórios.
## "size" = espaço que ocupa na mochila (por unidade).
extends RefCounted

const WEAPONS := {
	"rifle_assault_west": {"kind": "rifle", "name": "M4A1", "snd": "ar", "pitch": 1.0, "cal": "a556", "mag": 30, "dmg": 22.0, "rate": 0.11, "range": 160.0, "reload": 2.2, "auto": true, "recoil": 0.55,
		"G": [-13.7, -7.0], "F": [12.0, -2.5], "S": [-11.88, 6.6], "R": [-4.0, 3.05], "M": [42.55, 0.0],
		# miras de ferro (modelo próprio): centro do anel da alça SR e ponta da massa SF na mesma altura; RT topo do trilho;
		# ER olho atrás da alça (cm) e IF campo de visão mirando pelas miras de ferro
		"SR": [-11.88, 6.6], "SF": [32.2, 6.6], "RT": 3.05, "ER": 6.0, "IF": 46.0,
		# pegada (hold.gd): GA eixo do punho [x, y em cima, x, y embaixo], GW semi-eixos do punho [frente, lado],
		# GC altura dos nós da mão direita, GK onde ficam os nós [frente, lado direito] a partir do eixo, GP para onde a
		# mão aponta (graus para a direita), GI ponta do indicador no gatilho e GT ponta do polegar [x, y, lado]
		# (GS: indicador reto apontando para GI, com GS graus de curva natural);
		# HG guarda-mão [x início, x fim, y do eixo, raio], HK nós da esquerda [para cima, para a direita] a partir do
		# eixo, HP dedos da esquerda subindo e HF virados para a frente (graus), HT ponta do polegar esquerdo
		# [frente, cima, lado] a partir do eixo em F. Tudo em cm
		"GA": [-12.9, -5.0, -15.38, -12.6], "GW": [2.0, 1.45], "GC": -7.6, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-7.0, -5.0, -0.8], "GT": [-11.0, -4.3, -2.3],
		"HG": [3.85, 33.75, -0.1, 2.12], "HK": [-3.2, 1.6], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.5, -2.9]},
	"rifle_assault_east": {"kind": "rifle", "name": "AK-47", "snd": "ak", "pitch": 1.0, "cal": "a545", "mag": 30, "dmg": 26.0, "rate": 0.125, "range": 160.0, "reload": 2.3, "auto": true, "recoil": 0.75,
		"G": [-15.42, -7.0], "F": [14.0, -2.6], "S": [6.15, 5.3], "R": [-12.7, 3.85], "M": [47.1, 0.0],
		# modelo próprio (tools/build_ak.gd): pontos verdes da alça SR e ponto laranja da massa SF na mesma altura;
		# MS silenciador por cima do freio de boca (cm)
		"SR": [6.15, 5.3], "SF": [40.85, 5.3], "RT": 3.85, "ER": 19.0, "IF": 37.0, "MS": 4.65,
		"GA": [-14.62, -5.0, -17.4, -12.6], "GW": [2.15, 1.5], "GC": -7.4, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-8.77, -4.7, -0.8], "GT": [-12.75, -4.3, -2.3],
		"HG": [5.62, 27.15, -0.55, 2.2], "HK": [-3.3, 1.5], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.3, -2.9]},
	"rifle_battle_west": {"kind": "rifle", "name": "SCAR-H", "snd": "sks", "pitch": 1.0, "cal": "a762", "mag": 20, "dmg": 30.0, "rate": 0.15, "range": 180.0, "reload": 2.5, "auto": true, "recoil": 0.95,
		"G": [-15.79, -7.0], "F": [14.5, -2.9], "S": [-13.29, 6.4], "R": [-7.0, 3.47], "M": [48.6, 0.0],
		# modelo próprio (tools/build_scar.gd): centro da abertura sextavada da alça SR e ponto amarelo da massa SF
		"SR": [-13.29, 6.4], "SF": [25.9, 6.4], "RT": 3.47, "ER": 7.0, "IF": 44.0, "MS": 6.0,
		"GA": [-15.3, -5.0, -17.15, -12.6], "GW": [2.18, 1.5], "GC": -7.6, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-9.7, -5.0, -0.8], "GT": [-13.1, -4.3, -2.3],
		"HG": [5.2, 24.4, -0.45, 2.3], "HK": [-3.15, 1.6], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.3, -2.75]},
	"rifle_battle_east": {"kind": "rifle", "name": "Galil ACE", "snd": "ak", "pitch": 0.9, "cal": "a556", "mag": 35, "dmg": 24.0, "rate": 0.115, "range": 160.0, "reload": 2.4, "auto": true, "recoil": 0.65,
		"G": [-16.36, -7.0], "F": [14.2, -3.0], "S": [-14.85, 6.6], "R": [-8.5, 3.87], "M": [43.6, 0.0],
		# modelo próprio (tools/build_galil.gd): centro do anel da alça SR e ponto vermelho da massa SF
		"SR": [-14.85, 6.6], "SF": [27.4, 6.6], "RT": 3.87, "ER": 6.5, "IF": 44.0, "MS": 6.0,
		"GA": [-15.76, -5.0, -18.09, -12.6], "GW": [2.3, 1.5], "GC": -7.6, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-10.24, -5.0, -0.8], "GT": [-13.6, -4.3, -2.35],
		"HG": [6.2, 22.2, -0.35, 2.45], "HK": [-3.15, 1.6], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.3, -2.75]},
	"smg_full_west": {"kind": "smg", "name": "MPX", "snd": "smg9", "pitch": 1.0, "cal": "a9", "mag": 30, "dmg": 18.0, "rate": 0.085, "range": 100.0, "reload": 1.9, "auto": true, "recoil": 0.35,
		"G": [-12.36, -7.0], "F": [13.0, -2.55], "S": [-11.4, 6.0], "R": [-5.0, 3.45], "M": [29.2, 0.0],
		# modelo próprio (tools/build_mpx.gd): centro do furo da alça de losango SR e ponto verde da massa SF
		"SR": [-11.4, 6.0], "SF": [17.85, 6.0], "RT": 3.45, "ER": 6.5, "IF": 44.0, "MS": 4.8,
		"GA": [-11.76, -5.0, -14.02, -12.6], "GW": [2.3, 1.5], "GC": -7.6, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-6.24, -5.0, -0.8], "GT": [-9.6, -4.3, -2.35],
		"HG": [7.1, 17.6, -0.05, 2.2], "HK": [-2.9, 1.45], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.3, -2.5]},
	"smg_full_east": {"kind": "smg", "name": "PP-19", "snd": "smg762", "pitch": 1.0, "cal": "a9", "mag": 53, "dmg": 17.0, "rate": 0.08, "range": 90.0, "reload": 2.1, "auto": true, "recoil": 0.35,
		"G": [-12.36, -7.0], "F": [14.5, -7.7], "S": [-11.3, 6.0], "R": [-5.0, 3.5], "M": [30.0, 0.0],
		# modelo próprio (tools/build_pp19.gd): centro do furo da alça sextavada SR e ponto ciano da massa de aro SF;
		# a mão esquerda segura o carregador helicoidal embaixo do cano (HG: eixo e raio dele)
		"SR": [-11.3, 6.0], "SF": [22.7, 6.0], "RT": 3.5, "ER": 6.5, "IF": 44.0, "MS": 5.5,
		"GA": [-11.76, -5.0, -14.02, -12.6], "GW": [2.3, 1.5], "GC": -7.6, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-6.24, -5.0, -0.8], "GT": [-9.6, -4.3, -2.35],
		"HG": [6.0, 21.0, -5.0, 2.85], "HK": [-3.5, 1.75], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.6, -3.2]},
	"smg_compact_east": {"kind": "smg", "name": "Micro UZI", "snd": "smg9", "pitch": 1.12, "cal": "a45", "mag": 25, "dmg": 14.0, "rate": 0.06, "range": 70.0, "reload": 1.7, "auto": true, "recoil": 0.3,
		"G": [1.39, -5.9], "F": [14.2, -4.55], "S": [-2.7, 5.5], "R": [3.6, 3.4], "M": [26.4, 0.0],
		# modelo próprio (tools/build_uzi.gd): centro do furo da alça em arco SR e ponto magenta da massa de ferradura SF;
		# o pente fica dentro do punho e a mão esquerda segura o guarda-mão curto embaixo da caixa (HG: eixo e raio dele)
		"SR": [-2.7, 5.5], "SF": [16.7, 5.5], "RT": 3.4, "ER": 6.5, "IF": 44.0, "MS": 4.0,
		"GA": [1.74, -3.9, 0.4, -11.5], "GW": [2.3, 1.5], "GC": -6.5, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [7.01, -3.9, -0.8], "GT": [3.8, -3.2, -2.4],
		"HG": [9.9, 18.2, -2.5, 1.86], "HK": [-2.55, 1.2], "HP": 20.0, "HF": 25.0, "HT": [3.8, 0.3, -2.2]},
	"smg_compact_west": {"kind": "smg", "name": "MP9", "snd": "smg9", "pitch": 1.06, "cal": "a9", "mag": 30, "dmg": 15.0, "rate": 0.07, "range": 80.0, "reload": 1.8, "auto": true, "recoil": 0.3,
		"G": [0.875, -6.2], "F": [13.4, -6.8], "S": [-2.8, 5.4], "R": [3.5, 3.3], "M": [25.4, 0.0],
		# modelo próprio (tools/build_mp9.gd): centro do furo da alça trapezoidal SR e ponto violeta da massa em tenda SF;
		# o pente fica dentro do punho e a mão esquerda segura o punho vertical da frente (VG: eixo dele, VW: semi-eixos
		# [frente, lado], VC altura dos nós, VK nós [frente, lado esquerdo], VP giro da mão e VT ponta do polegar)
		"SR": [-2.8, 5.4], "SF": [18.8, 5.4], "RT": 3.3, "ER": 6.5, "IF": 44.0, "MS": 4.0,
		"GA": [1.375, -4.2, -0.525, -11.8], "GW": [2.3, 1.5], "GC": -6.8, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [6.36, -4.2, -0.8], "GT": [3.435, -3.5, -2.3],
		"VG": [13.4, -3.3, 13.4, -10.8], "VW": [1.62, 1.37], "VC": -6.8, "VK": [0.6, 2.85], "VP": 0.0, "VT": [15.3, -2.7, -2.25]},
	"shotgun_pump_east": {"kind": "shotgun", "name": "M870", "snd": "pump", "pitch": 1.0, "cal": "a12", "mag": 5, "dmg": 80.0, "rate": 0.95, "range": 35.0, "reload": 3.0, "auto": false, "recoil": 3.2, "pellets": 9,
		"G": [-20.18, -7.0], "F": [18.2, -5.0], "S": [-19.35, 4.7], "R": [-9.5, 3.0], "M": [47.0, 0.0],
		# modelo próprio (tools/build_m870.gd): centro do anel da alça SR e ponto amarelo da massa SF; a mão esquerda
		# segura a telha (HG: eixo do tubo e meia largura dela), que anda PU cm para trás na bombada
		"SR": [-19.35, 4.7], "SF": [41.3, 4.7], "RT": 3.0, "ER": 10.0, "IF": 46.0, "PU": 8.2,
		"GA": [-19.53, -5.0, -21.8, -12.0], "GW": [2.2, 1.45], "GC": -7.6, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-12.95, -5.8, -0.8], "GT": [-17.2, -4.3, -2.35],
		"HG": [9.9, 26.4, -2.75, 2.4], "HK": [-3.3, 1.65], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.3, -2.9]},
	"shotgun_pump_west": {"kind": "shotgun", "name": "Serrada", "snd": "nova", "pitch": 1.0, "cal": "a12", "mag": 2, "dmg": 90.0, "rate": 0.35, "range": 22.0, "reload": 2.4, "auto": false, "recoil": 3.8, "pellets": 9,
		"G": [-9.45, -7.0], "F": [12.5, -1.6], "S": [-10.55, 3.1], "R": [-4.6, 2.35], "M": [31.0, 0.0],
		# modelo próprio (tools/build_serrada.gd): dois canos lado a lado que abrem na dobradiça para recarregar (AH:
		# pino [x, y], AB: ângulo aberto em graus, CT: cartucho na mão esquerda); entalhe da alça SR e ponto vermelho
		# da massa SF; a mão esquerda segura a telha (HG: eixo e meia largura dela)
		"SR": [-10.55, 3.1], "SF": [28.75, 3.1], "RT": 2.35, "ER": 26.0, "IF": 46.0, "AB": 38.0, "AH": [4.6, -2.3],
		"CT": "res://assets/weapons/serradadz_cart.res",
		"GA": [-8.36, -4.4, -11.13, -11.0], "GW": [2.15, 1.45], "GC": -6.9, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-2.55, -4.8, -0.7], "GT": [-6.3, -2.6, -2.75],
		"HG": [7.3, 17.7, -1.1, 2.35], "HK": [-3.0, 1.9], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.3, -2.95]},
	"shotgun_auto_east": {"kind": "shotgun", "name": "Saiga-12", "snd": "auto12", "pitch": 1.0, "cal": "a12", "mag": 8, "dmg": 60.0, "rate": 0.45, "range": 30.0, "reload": 2.3, "auto": false, "recoil": 2.6, "pellets": 9,
		"G": [-21.59, -7.0], "F": [15.0, -2.0], "S": [-23.4, 5.4], "R": [-13.0, 3.95], "M": [45.6, 0.0],
		# modelo próprio (tools/build_saiga.gd): janela redonda da alça SR e ponto verde da massa SF; a mão esquerda segura
		# o guarda-mão (HG: eixo e meia largura). Pente separado (MP, boca em MG inclinada MK graus): na recarga a mão
		# pega o pente (MH), ele bascula em volta da quina da frente e sai (MR) e entra outro; vazio, cai no chão e a mão
		# puxa a manivela (CH). Ferrolho anda BO cm a cada tiro e o cartucho vazio (CT) sai pela janela EJ
		"SR": [-23.4, 5.4], "SF": [24.15, 5.4], "RT": 3.95, "ER": 12.0, "IF": 46.0, "MS": 4.5,
		"MP": "res://assets/weapons/saigadz_pente.res", "MG": [-7.5, -2.4], "MK": 6.0, "MR": [3.7, -2.85, 12.0, 7.0],
		"MH": [-0.6, -6.5, -2.3], "BO": 8.0, "CH": [-1.5, 0.68, -3.5], "EJ": [-8.0, 0.2, 1.9],
		"CT": "res://assets/weapons/serradadz_cart.res",
		"GA": [-20.81, -4.4, -23.03, -11.8], "GW": [2.15, 1.45], "GC": -7.0, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-14.75, -4.75, -0.8], "GT": [-18.6, -4.1, -2.35],
		"HG": [1.2, 20.3, 0.5, 2.35], "HK": [-3.4, 1.8], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.3, -2.95]},
	"shotgun_auto_west": {"kind": "shotgun", "name": "AA-12", "snd": "cd12", "pitch": 1.0, "cal": "a12", "mag": 20, "dmg": 48.0, "rate": 0.3, "range": 26.0, "reload": 3.0, "auto": true, "recoil": 2.2, "pellets": 9,
		"G": [-29.49, -7.7], "F": [12.0, -2.6], "S": [-30.9, 6.3], "R": [-20.0, 4.6], "M": [37.6, 0.0],
		# modelo próprio (tools/build_aa12.gd): anel da alça SR e fibra laranja da massa SF; a mão esquerda segura o
		# guarda-mão (HG). Tambor separado (MP, boca em MG): na recarga a mão pega o tambor pelo lado esquerdo (MH), ele
		# bascula um pouco em volta da frente da boca e sai para baixo (MR) e cai no chão mesmo com munição (MX; deita
		# com a face de trás no chão: ML, pontas MB); outro vem da frente da cintura (MQ) e entra; vazio, a mão ainda
		# puxa a manivela (CH). Tudo 30% mais devagar que a Saiga (MT) e os sons são os aa12_* (SN). Ferrolho anda BO
		# cm a cada tiro e o cartucho vazio (CT) sai pela janela EJ
		"SR": [-30.9, 6.3], "SF": [21.8, 6.3], "RT": 4.6, "ER": 10.0, "IF": 46.0,
		"MP": "res://assets/weapons/aa12dz_tambor.res", "MG": [-13.5, -1.9], "MK": 0.0, "MR": [4.2, 0.0, 5.0, 6.5],
		"MH": [0.0, -13.2, -9.9], "MT": 1.3, "SN": "aa12", "MX": true, "MQ": [0.19, 0.08, 0.0], "ML": [2, 4.65],
		"MB": [[0, 0, 0], [0, -22.1, 0], [8.9, -13.2, 0], [-8.9, -13.2, 0], [0, -13.2, 4.65], [0, -13.2, -5.9],
			[6.3, -19.5, 4.3], [-6.3, -19.5, 4.3], [6.3, -19.5, -4.3], [-6.3, -19.5, -4.3]],
		"BO": 9.0, "CH": [-4.55, 2.3, -3.7], "EJ": [-17.2, 0.4, 2.15],
		"CT": "res://assets/weapons/serradadz_cart.res",
		"GA": [-28.68, -5.0, -30.96, -12.6], "GW": [2.2, 1.5], "GC": -7.6, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-22.45, -5.5, -0.8], "GT": [-26.13, -3.5, -2.55],
		"HG": [1.2, 18.1, 0.15, 2.45], "HK": [-3.6, 1.85], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.3, -3.05]},
	"pistol_compact_east": {"kind": "pistol", "name": "Makarov", "snd": "ppq", "pitch": 1.05, "cal": "a9", "mag": 8, "dmg": 16.0, "rate": 0.28, "range": 60.0, "reload": 1.6, "auto": true, "recoil": 1.0,
		"G": [-1.22, -4.0], "F": null, "S": [-4.4, 3.55], "R": [-0.62, 2.9], "M": [11.05, 1.5],
		# modelo próprio (tools/build_makarov.gd, origem na boca do pente; o punho tem a inclinação e a grossura do da
		# M9, só que mais curto, então a pegada das duas mãos é a mesma): traço branco da alça SR e tinta vermelha da massa SF
		"SR": [-4.4, 3.55], "SF": [9.45, 3.55], "ER": 44.0, "IF": 46.0, "MS": -0.4,
		"GA": [-0.35, -1.15, -3.36, -11.0], "GW": [2.7, 1.68], "GC": -5.5, "GK": [0.9, 3.2], "GP": 0.0,
		"GI": [8.4, -2.4, 1.9], "GS": 8.0, "GT": [0.5, -2.4, -4.0], "GL": 25.0,
		"VG": [3.6, -1.87, -4.15, -12.2], "VS": 0.5, "VW": [3.4, 2.7], "VC": -8.0, "VK": [1.0, 4.2], "VP": 0.0, "VL": 55.0, "VLC": 0.5,
		"VT": [8.5, -1.6, -1.95],
		# pente de 8 em uma fileira (MP) que cai solto do punho; ferrolho trava aberto vazio (SL)
		"MP": "res://assets/weapons/mkdz_pente.res", "MG": [0.0, 0.0], "MK": -17.0, "MR": [0.0, 0.0, 0.0, 10.45],
		"MH": [-0.8, -10.2, 0.0], "MO": true, "MD": true, "MX": true, "SL": true, "SN": "pistola",
		"MQ": [0.08, 0.1, 0.09], "MRB": [0.95, -2.5, -1.95], "ML": [0, 0.76],
		"MB": [[0.76, -10.23, 1.09], [-0.76, -10.23, 1.09], [0.76, -9.1, 4.77], [-0.76, -9.1, 4.77], [0.62, -0.42, -1.39],
			[-0.62, -0.42, -1.39], [0.62, 0.14, 1.47], [-0.62, 0.14, 1.47], [0.0, 0.43, -1.62]],
		"BO": 3.0, "CH": [-1.5, 3.05, 0.0], "EJ": [3.25, 2.1, 1.25],
		"CT": "res://assets/weapons/estojo9dz.res"},
	"pistol_compact_west": {"kind": "pistol", "name": "P320", "snd": "bersa", "pitch": 1.0, "cal": "a45", "mag": 10, "dmg": 19.0, "rate": 0.3, "range": 65.0, "reload": 1.7, "auto": true, "recoil": 1.2,
		"G": [-1.22, -4.0], "F": null, "S": [-4.15, 3.7], "R": [0.12, 3.33], "M": [13.05, 1.5],
		# modelo próprio (tools/build_p320.gd, origem na boca do pente; o punho tem a inclinação e a grossura do da M9,
		# só que mais curto, então a pegada das duas mãos é a mesma): pontos verdes da alça SR e da massa SF
		"SR": [-4.15, 3.7], "SF": [12.0, 3.7], "ER": 44.0, "IF": 46.0, "MS": -0.4,
		"GA": [-0.35, -1.15, -3.36, -11.0], "GW": [2.7, 1.68], "GC": -5.5, "GK": [0.9, 3.2], "GP": 0.0,
		"GI": [8.4, -2.4, 1.9], "GS": 8.0, "GT": [0.5, -2.4, -4.0], "GL": 25.0,
		"VG": [3.6, -1.87, -4.15, -12.2], "VS": 0.5, "VW": [3.4, 2.7], "VC": -8.0, "VK": [1.0, 4.2], "VP": 0.0, "VL": 55.0, "VLC": 0.5,
		"VT": [8.5, -1.6, -1.95],
		# pente de 10 de .45 (MP) com base de polímero, cai solto do punho; ferrolho trava aberto vazio (SL)
		"MP": "res://assets/weapons/p320dz_pente.res", "MG": [0.0, 0.0], "MK": -17.0, "MR": [0.0, 0.0, 0.0, 11.3],
		"MH": [-0.8, -11.05, 0.0], "MO": true, "MD": true, "MX": true, "SL": true, "SN": "pistola",
		"MQ": [0.08, 0.1, 0.09], "MRB": [0.95, -2.5, -1.95], "ML": [0, 1.34],
		"MB": [[1.34, -11.2, 0.81], [-1.34, -11.2, 0.81], [1.34, -9.83, 5.31], [-1.34, -9.83, 5.31], [1.15, -0.5, -1.64],
			[-1.15, -0.5, -1.64], [1.15, 0.16, 1.73], [-1.15, 0.16, 1.73], [0.0, 0.57, -1.78]],
		"BO": 3.4, "CH": [-1.2, 3.25, 0.0], "EJ": [4.65, 2.1, 1.48],
		"CT": "res://assets/weapons/estojo45dz.res"},
	"pistol_full_east": {"kind": "pistol", "name": "CZ 75", "snd": "m1911", "pitch": 1.04, "cal": "a9", "mag": 16, "dmg": 20.0, "rate": 0.28, "range": 70.0, "reload": 1.7, "auto": true, "recoil": 1.1,
		"G": [-1.22, -4.0], "F": null, "S": [-4.15, 3.45], "R": [-0.08, 2.95], "M": [14.52, 1.5],
		# modelo próprio (tools/build_cz75.gd, origem na boca do pente; o punho tem as medidas do da M9, então a pegada
		# das duas mãos é a mesma): pontos brancos da alça SR e ponto laranja da massa SF
		"SR": [-4.15, 3.45], "SF": [13.45, 3.45], "ER": 44.0, "IF": 46.0, "MS": -0.4,
		"GA": [-0.35, -1.15, -3.36, -11.0], "GW": [2.7, 1.68], "GC": -5.5, "GK": [0.9, 3.2], "GP": 0.0,
		"GI": [8.4, -2.4, 1.9], "GS": 8.0, "GT": [0.5, -2.4, -4.0], "GL": 25.0,
		"VG": [3.6, -1.87, -4.15, -12.2], "VS": 0.5, "VW": [3.4, 2.7], "VC": -8.0, "VK": [1.0, 4.2], "VP": 0.0, "VL": 55.0, "VLC": 0.5,
		"VT": [8.5, -1.6, -1.95],
		# pente de 16 (MP) que cai solto do punho, troca como a da M9; ferrolho trava aberto vazio (SL)
		"MP": "res://assets/weapons/cz75dz_pente.res", "MG": [0.0, 0.0], "MK": -17.0, "MR": [0.0, 0.0, 0.0, 13.0],
		"MH": [-0.8, -12.75, 0.0], "MO": true, "MD": true, "MX": true, "SL": true, "SN": "pistola",
		"MQ": [0.08, 0.1, 0.09], "MRB": [0.95, -2.5, -1.95], "ML": [0, 1.22],
		"MB": [[1.2, -12.73, 1.64], [-1.2, -12.73, 1.64], [1.2, -11.57, 5.42], [-1.2, -11.57, 5.42], [1.12, -0.47, -1.55],
			[-1.12, -0.47, -1.55], [1.12, 0.13, 1.63], [-1.12, 0.13, 1.63], [0.0, 0.42, -1.7]],
		"BO": 3.6, "CH": [-1.2, 3.0, 0.0], "EJ": [3.85, 2.1, 1.2],
		"CT": "res://assets/weapons/estojo9dz.res"},
	"pistol_full_west": {"kind": "pistol", "name": "M9", "snd": "ppq", "pitch": 0.94, "cal": "a9", "mag": 15, "dmg": 18.0, "rate": 0.27, "range": 70.0, "reload": 1.7, "auto": true, "recoil": 1.0,
		"G": [-1.22, -4.0], "F": null, "S": [-3.95, 3.65], "R": [0.22, 3.15], "M": [15.05, 1.5],
		# modelo próprio (tools/build_m9.gd, origem na boca do pente): pontos brancos da alça SR e ponto verde da massa SF
		"SR": [-3.95, 3.65], "SF": [13.75, 3.65], "ER": 44.0, "IF": 46.0, "MS": -0.4,
		"GA": [-0.35, -1.15, -3.36, -11.0], "GW": [2.7, 1.68], "GC": -5.5, "GK": [0.9, 3.2], "GP": 0.0,
		"GI": [8.4, -2.4, 1.9], "GS": 8.0, "GT": [0.5, -2.4, -4.0], "GL": 25.0,
		# indicador reto do tamanho dele (GS: só uma curvinha natural), deitado do lado direito da armação na altura do
		# gatilho e apontando para a frente (GI), sem dobrar até o gatilho; polegar direito por cima do esquerdo, do lado
		# esquerdo da arma (GT). A mão levanta 25 graus (GL): o pulso fica atrás da empunhadura e o antebraço sai reto
		# na linha da mão
		# mão esquerda abraçando a direita (VG: eixo do "punho" que a mão direita fechada forma; VS: deslocado para a
		# direita), nós baixos (VC) para o indicador esquerdo passar embaixo do guarda-mato, polegar esquerdo para a
		# frente pela armação (VT); o punho de apoio virado para baixo (VL, metade do giro no eixo dos dedos, VLC): os
		# dedos cruzam os da direita e o pulso fica reto
		"VG": [3.6, -1.87, -4.15, -12.2], "VS": 0.5, "VW": [3.4, 2.7], "VC": -8.0, "VK": [1.0, 4.2], "VP": 0.0, "VL": 55.0, "VLC": 0.5,
		"VT": [8.5, -1.6, -1.95],
		# pente separado (MP, boca na origem): o polegar direito aperta o botão (MRB) e ele cai sozinho (MD, MX); a mão
		# esquerda pega outro no porta-pentes de cabeça para baixo (MQ) com a palma embaixo da base (MO, MH), traz por
		# baixo (MR: [0, 0, 0, cm abaixo da boca]) e bate com a palma. Vazia, o ferrolho fica travado atrás (SL) até a
		# palma pegar em cima dele (CH) e soltar. Cai no chão de lado (ML, pontas MB). Estojo de 9 mm (CT) pela janela EJ
		"MP": "res://assets/weapons/m9dz_pente.res", "MG": [0.0, 0.0], "MK": -17.0, "MR": [0.0, 0.0, 0.0, 13.0],
		"MH": [-0.8, -12.75, 0.0], "MO": true, "MD": true, "MX": true, "SL": true, "SN": "pistola",
		"MQ": [0.08, 0.1, 0.09], "MRB": [0.95, -2.5, -1.95], "ML": [0, 1.3],
		"MB": [[1.3, -12.76, 1.55], [-1.3, -12.76, 1.55], [1.3, -11.56, 5.47], [-1.3, -11.56, 5.47], [1.12, 0.47, 1.53],
			[-1.12, 0.47, 1.53], [1.12, -0.81, -1.45], [-1.12, -0.81, -1.45], [0.0, 0.42, -1.7]],
		"BO": 3.8, "CH": [-1.2, 3.2, 0.0], "EJ": [4.3, 2.1, 1.42],
		"CT": "res://assets/weapons/estojo9dz.res"},
	"sniper_rifle_west": {"kind": "sniper", "name": "M110", "snd": "tikka", "pitch": 0.96, "cal": "a762", "mag": 10, "dmg": 62.0, "rate": 0.45, "range": 380.0, "VEL": 800.0, "reload": 2.9, "auto": false, "recoil": 2.6,
		"G": [-18.5, -7.0], "F": [12.5, -3.0], "S": [-17.7, 6.3], "R": [-7.5, 3.5], "M": [58.2, 0.0],
		# modelo próprio (tools/build_m110.gd): centro do furo da alça dióptrica SR e ponto âmbar da massa de túnel SF
		"SR": [-17.7, 6.3], "SF": [32.9, 6.3], "RT": 3.5, "ER": 7.0, "IF": 36.0, "MS": 6.8,
		"GA": [-17.93, -5.0, -20.03, -12.0], "GW": [2.2, 1.5], "GC": -7.6, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-10.45, -4.8, -0.8], "GT": [-15.6, -4.3, -2.35],
		"HG": [2.7, 35.0, -0.1, 2.35], "HK": [-3.3, 1.65], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.3, -2.9]},
	"sniper_rifle_east": {"kind": "sniper", "name": "SVD", "snd": "mosin", "pitch": 1.0, "cal": "a762", "mag": 10, "dmg": 66.0, "rate": 0.5, "range": 380.0, "VEL": 820.0, "reload": 3.0, "auto": false, "recoil": 2.8,
		"G": [-27.12, -7.0], "F": [14.5, -2.0], "S": [-3.3, 5.8], "R": [-15.1, 4.05], "M": [60.7, 0.0],
		# modelo próprio (tools/build_svd.gd): entalhe em U da alça SR (na frente da caixa) e ponto âmbar da massa de
		# anel SF; o punho fica dentro da coronha esqueleto (GA) e a mão esquerda segura o guarda-mão laminado (HG).
		# Pente de 10 separado (MP, boca em MG inclinada MK graus): bascula em volta da quina da frente do poço e sai
		# (MR) como o da Saiga, 30% mais devagar (MT); vazio, cai deitado de lado (ML, pontas MB) e a mão puxa a
		# manivela do lado esquerdo (CH). Ferrolho anda BO cm a cada tiro e o estojo de aro (CT) sai pela janela EJ
		"SR": [-3.3, 5.8], "SF": [51.1, 5.8], "RT": 4.05, "ER": 19.0, "IF": 36.0, "MS": 7.0,
		"MP": "res://assets/weapons/svddz_pente.res", "MG": [-10.6, -1.25], "MK": 8.0, "MR": [4.5, -2.27, 13.0, 9.0],
		"MH": [-0.4, -6.0, -1.47], "MT": 1.3, "ML": [0, 1.48],
		"MB": [[1.48, -10.57, -6.33], [-1.48, -10.57, -6.33], [1.48, -11.9, 3.09], [-1.48, -11.9, 3.09], [0.7, 0.64, -4.88],
			[-0.7, 0.64, -4.88], [1.32, -0.63, 4.46], [-1.32, -0.63, 4.46], [0.0, -0.4, -3.94]],
		"BO": 9.0, "CH": [-2.95, 0.45, -3.25], "EJ": [-10.3, 0.2, 1.85],
		"CT": "res://assets/weapons/estojo762dz.res",
		"GA": [-26.18, -4.4, -28.87, -11.8], "GW": [2.05, 1.4], "GC": -7.0, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-19.25, -4.75, -0.8], "GT": [-26.27, -4.1, -2.35],
		"HG": [3.5, 23.8, 0.65, 2.15], "HK": [-3.4, 1.7], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.3, -2.75]},
	"sniper_material_west": {"kind": "sniper", "name": "M82", "snd": "savage", "pitch": 1.0, "cal": "a50", "mag": 5, "dmg": 120.0, "rate": 1.25, "range": 500.0, "VEL": 880.0, "reload": 3.6, "auto": false, "recoil": 4.5,
		"G": [-31.28, -8.0], "F": [9.0, -2.85], "S": [-33.2, 6.55], "R": [-18.5, 3.95], "M": [60.0, 0.0],
		# modelo próprio (tools/build_m82.gd): centro do losango da alça SR (perto do olho) e ponto âmbar da massa SF;
		# a mão esquerda segura o guarda-mão de treliça (HG). Pente de 5 separado (MP, boca em MG inclinada MK graus):
		# bascula um pouco em volta da quina da frente do poço e sai (MR), 57% mais devagar que a Saiga (MT); vazio, cai
		# deitado de lado (ML, pontas MB) e a mão puxa a pá da manivela do lado esquerdo (CH). Ferrolho anda BO cm a
		# cada tiro e o estojo de .50 (CT) sai pela janela EJ
		"SR": [-33.2, 6.55], "SF": [25.4, 6.55], "RT": 3.95, "ER": 9.0, "IF": 36.0, "MS": 1.0,
		"MP": "res://assets/weapons/m82dz_pente.res", "MG": [-10.8, -1.7], "MK": 2.0, "MR": [7.3, -4.7, 4.0, 10.0],
		"MH": [-0.4, -7.5, -2.01], "MT": 1.57, "ML": [0, 2.06],
		"MB": [[2.06, -12.56, -8.49], [-2.06, -12.56, -8.49], [2.06, -13.11, 7.1], [-2.06, -13.11, 7.1], [1.86, 0.25, -7.3],
			[-1.86, 0.25, -7.3], [0.6, -1.97, 7.59], [-0.6, -1.97, 7.59], [0.0, -0.96, -6.94]],
		"BO": 12.0, "CH": [-4.5, 0.8, -3.75], "EJ": [-16.8, 0.4, 2.55],
		"CT": "res://assets/weapons/estojo50dz.res",
		"GA": [-30.7, -5.0, -32.63, -12.4], "GW": [2.2, 1.5], "GC": -8.4, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-25.58, -6.0, -0.8], "GT": [-28.16, -5.2, -2.35],
		"HG": [2.5, 23.5, 0.07, 2.7], "HK": [-3.5, 1.7], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.3, -2.85]},
	"sniper_material_east": {"kind": "sniper", "name": "KSVK", "snd": "tikka", "pitch": 0.9, "cal": "a50", "mag": 5, "dmg": 110.0, "rate": 1.3, "range": 480.0, "VEL": 860.0, "reload": 3.5, "auto": false, "recoil": 4.2,
		"G": [-11.86, -8.0], "F": [19.0, -4.2], "S": [-20.4, 9.0], "R": [-10.0, 6.4], "M": [78.0, 0.0],
		# modelo próprio (tools/build_ksvk.gd): bullpup, o pente fica atrás do punho. Alça de abertura quadrada com
		# capuz SR e massa de anel SF; a mão esquerda segura o guarda-mão (HG). Ferrolho de manejo: a cada tiro a mão
		# esquerda levanta a alavanca BA graus em volta da haste (BH = [y, lado] cm), puxa o ferrolho BO cm e o estojo de
		# .50 (CT) sai pela janela EJ; CH é a bola da alavanca abaixada. Pente de 5 (MP) como o da M82 (vazio, cai no
		# chão e a mão maneja o ferrolho no fim)
		"SR": [-20.4, 9.0], "SF": [28.4, 9.0], "RT": 6.4, "ER": 8.5, "IF": 36.0, "MS": 1.0, "MZ": 1.3,
		"MP": "res://assets/weapons/ksvkdz_pente.res", "MG": [-27.0, -1.6], "MK": 0.0, "MR": [7.2, -4.6, 4.0, 10.0],
		"MH": [-0.4, -7.5, -2.01], "MT": 1.57, "ML": [0, 2.06],
		"MB": [[2.06, -12.85, -7.5], [-2.06, -12.85, -7.5], [0.85, -12.75, 8.3], [-0.85, -12.75, 8.3], [1.86, 0.0, -7.2],
			[-1.86, 0.0, -7.2], [0.6, -1.7, -7.55], [-0.6, -1.7, -7.55], [0.0, -1.2, -6.9]],
		"BO": 15.0, "BA": 65.0, "BH": [1.4, -2.3], "CH": [-4.0, -0.35, -4.75], "EJ": [-29.0, 0.3, 2.8],
		"CT": "res://assets/weapons/estojo50dz.res",
		"GA": [-11.39, -4.7, -12.92, -12.0], "GW": [2.2, 1.5], "GC": -8.1, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-5.38, -5.7, -0.8], "GT": [-8.84, -4.9, -2.35],
		"HG": [0.5, 25.4, -1.9, 2.45], "HK": [-3.3, 1.7], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.3, -2.8]},
	"sniper_bolt_west": {"kind": "sniper", "name": "Kar98", "snd": "mosin", "pitch": 0.94, "cal": "a762", "mag": 5, "dmg": 88.0, "rate": 1.15, "range": 420.0, "VEL": 760.0, "reload": 2.8, "auto": false, "recoil": 3.4,
		"G": [-27.6, -7.5], "F": [1.0, -2.5], "S": [6.35, 3.36], "R": [-8.2, 4.4], "M": [57.0, 0.0],
		# modelo próprio (tools/build_kar98.gd): fuzil antigo de ferrolho com coronha inteiriça de nogueira. Alça de folha
		# com o entalhe em U (SR) no meio do cano e o poste da massa dentro do capuz (SF); o olho fica longe da alça (ER).
		# Ferrolho de manejo pela mão direita (BR): a cada tiro a mão sai do punho, levanta a alavanca BA graus em volta
		# do eixo do cano (BH), puxa o ferrolho BO cm (o estojo CT sai pela janela EJ), empurra, abaixa e volta; CH é a
		# bola da alavanca abaixada. Recarga com o carregador de 5 (CM) encaixado na guia (CL): o polegar empurra os
		# cartuchos para o depósito e o carregador vazio (CV) pula fora quando o ferrolho fecha; com luneta os cartuchos
		# (CR) entram um por um pela janela (CB)
		"SR": [6.35, 3.36], "SF": [54.45, 3.36], "RT": 4.4, "ER": 28.0, "IF": 30.0, "MS": 0.0,
		"BO": 9.0, "BA": -90.0, "BH": [0.0, 0.0], "BR": true, "CH": [-17.67, -3.1, 4.95], "EJ": [-9.0, 1.3, 0.9],
		"CT": "res://assets/weapons/kar98dz_estojo.res",
		"CL": [-13.45, 1.55], "CB": [-8.65, -1.98], "CM": "res://assets/weapons/kar98dz_clip.res",
		"CV": "res://assets/weapons/kar98dz_clipv.res", "CR": "res://assets/weapons/kar98dz_bala.res",
		"GA": [-24.4, -3.5, -30.4, -11.0], "GW": [2.0, 2.3], "GC": -7.5, "GK": [0.8, 3.0], "GP": 0.0,
		"GI": [-19.3, -7.3, -0.8], "GT": [-24.0, -2.2, -2.4],
		"HG": [-6.0, 26.0, -1.8, 2.5], "HK": [-3.3, 1.7], "HP": 20.0, "HF": 25.0, "HT": [4.0, 0.3, -2.9]},
}

## calibres: nome e quantas balas vêm numa caixa
const CAL := {
	"a556": {"name": "5,56 mm", "box": 30, "model": "ammo_machinegun"},
	"a545": {"name": "5,45 mm", "box": 30, "model": "ammo_machinegun"},
	"a762": {"name": "7,62 mm", "box": 30, "model": "ammo_sniper"},
	"a9": {"name": "9 mm", "box": 30, "model": "ammo_uzi"},
	"a45": {"name": ".45 ACP", "box": 25, "model": "ammo_uzi"},
	"a12": {"name": "Calibre 12", "box": 10, "model": "ammo_shotgun"},
	"a50": {"name": ".50 BMG", "box": 10, "model": "ammo_sniper"},
}
const AMMO_SIZE := 0.5      # espaço de cada bala na mochila

## itens: tipo (cura, bebida, granada, capacete, colete, mochila, acessório), nome e números
const ITEMS := {
	"bandagem": {"type": "heal", "name": "Bandagem", "size": 2.0, "stack": 5, "time": 4.0, "hp": 10.0, "cap": 75.0},
	"socorros": {"type": "heal", "name": "Primeiro Socorros", "size": 10.0, "stack": 1, "time": 6.0, "hp": 75.0, "cap": 75.0},
	"energetico": {"type": "boost", "name": "Energético", "size": 4.0, "stack": 1, "time": 4.0, "boost": 40.0},
	"analgesico": {"type": "boost", "name": "Analgésicos", "size": 10.0, "stack": 1, "time": 6.0, "boost": 60.0},
	# adrenalina (caneta autoinjetora, tools/build_adrenalina.gd): só se usa caído; o jogador se levanta sozinho no
	# mesmo tempo da reanimação do companheiro. Uma por jogador; nunca no treinamento
	"adrenalina": {"type": "adren", "name": "Adrenalina", "size": 6.0, "stack": 1, "max": 1, "time": 6.0},
	# galão de combustível (modelo do dono do jogo, tools/build_galao.gd): abastece o veículo perto (ou o que você
	# dirige, parado) com 20 litros; um galão não enche o tanque de nenhum veículo e fica vazio (é largado no chão)
	"galao": {"type": "fuel", "name": "Galão de combustível", "size": 20.0, "stack": 1, "time": 5.0, "liters": 20.0},
	# pneu do buggy (tools/veiculos_lod.gd --pneus): troca o pneu furado (fica só o aro) chegando perto da roda
	"pneu": {"type": "tire", "name": "Pneu", "size": 30.0, "stack": 1, "time": 7.0},
	"granada": {"type": "throw", "name": "Granada de fragmentação", "size": 18.0, "stack": 1, "model": "grenade"},
	"fumaca": {"type": "throw", "name": "Granada de fumaça", "size": 14.0, "stack": 1, "model": "grenadesmoke"},
	"atordoante": {"type": "throw", "name": "Granada atordoante", "size": 12.0, "stack": 1, "model": "grenadeflash"},
	"molotov": {"type": "throw", "name": "Coquetel molotov", "size": 16.0, "stack": 1, "model": "molotov"},
	# escudo de campo (shield.gd): pesado, um por jogador; sempre nas lojinhas do mapa do Battle Royale e às vezes no chão
	"escudo": {"type": "shield", "name": "Escudo de campo", "size": 60.0, "stack": 1, "max": 1},
	"capacete1": {"type": "helmet", "name": "Capacete nível 1", "lv": 1, "hp": 80.0},
	"capacete2": {"type": "helmet", "name": "Capacete nível 2", "lv": 2, "hp": 150.0},
	"capacete3": {"type": "helmet", "name": "Capacete nível 3", "lv": 3, "hp": 230.0},
	"colete1": {"type": "vest", "name": "Colete nível 1", "lv": 1, "hp": 200.0},
	"colete2": {"type": "vest", "name": "Colete nível 2", "lv": 2, "hp": 220.0},
	"colete3": {"type": "vest", "name": "Colete nível 3", "lv": 3, "hp": 250.0},
	"mochila1": {"type": "bag", "name": "Mochila nível 1", "lv": 1},
	"mochila2": {"type": "bag", "name": "Mochila nível 2", "lv": 2},
	"mochila3": {"type": "bag", "name": "Mochila nível 3", "lv": 3},
	"holo": {"type": "att", "name": "Mira holográfica", "size": 5.0, "slot": "scope", "zoom": 1.25},
	"luneta2": {"type": "att", "name": "Luneta 2x", "size": 5.0, "slot": "scope", "zoom": 2.0},
	"luneta3": {"type": "att", "name": "Luneta 3x", "size": 5.0, "slot": "scope", "zoom": 3.0},
	"luneta4": {"type": "att", "name": "Luneta 4x", "size": 5.0, "slot": "scope", "zoom": 4.0},
	"luneta6": {"type": "att", "name": "Luneta 6x", "size": 5.0, "slot": "scope", "zoom": 6.0},
	"luneta8": {"type": "att", "name": "Luneta 8x", "size": 5.0, "slot": "scope", "zoom": 8.0},
	# luneta tática: aproximação variável de "zmin" a "zoom" (roda do lado da luneta) e telêmetro com a distância na
	# telinha em cima da ocular (gun.gd/hud_combat.gd); só em sniper (att_fits) e só no Clássico/Ranqueada: quase
	# impossível no chão (LOOT), mais fácil no airdrop do pager (supply.gd) e às vezes na lojinha (map_shops.gd)
	"luneta_tat": {"type": "att", "name": "Luneta tática", "size": 5.0, "slot": "scope", "zoom": 10.0, "zmin": 2.0},
	"silenciador": {"type": "att", "name": "Silenciador", "size": 5.0, "slot": "muzzle"},
	# dinheiro do jogo (Moedas DZ): saco no chão com quantidades diferentes; não ocupa espaço na mochila
	"moedas": {"type": "money", "name": "Moedas DZ", "size": 0.0, "stack": 999999},
}
## sacos de moedas no chão: chance em cada ponto de loot e quantidades (sorteio com peso: saco pequeno é comum)
const MONEY_CHANCE := 0.25
const MONEY_BAGS := [[30, 70, 6.0], [70, 150, 4.0], [150, 260, 2.0], [260, 450, 0.7]]
const ARMOR_CUT := [0.0, 0.3, 0.4, 0.55]     # quanto do dano o capacete/colete segura, por nível
const BAG_CAP := [150.0, 300.0, 350.0, 400.0] # espaço da mochila (sem mochila, nível 1, 2, 3)

## adrenalina no chão: rara (o mapa tem ~4800 pontos de loot e ~6600 sorteios; peso 0,15 dá umas 7 no mapa todo)
const ADREN_W := 0.15
## luneta tática no chão: quase impossível, mas possível (peso 0,04 dá umas 2 no mapa todo; na zona azul ~0,3)
const TAT_W := 0.04
const TAT_W_AZUL := 0.12
## snipers .50 (M82 e KSVK, as que alcançam mais longe): só no airdrop do pager (supply.gd), e nem todo airdrop tem.
## Não saem no chão, na lojinha do mapa nem na caixa dos bots
const SNIPER_DROP := ["sniper_material_west", "sniper_material_east"]
## o que aparece no chão (peso de cada sorteio)
const LOOT := [
	["w:rifle", 15], ["w:smg", 9], ["w:shotgun", 8], ["w:pistol", 9], ["w:sniper", 4],
	["ammo", 16], ["bandagem", 10], ["socorros", 7], ["energetico", 5], ["analgesico", 3], ["adrenalina", ADREN_W],
	["galao", 0.7], ["pneu", 0.25], ["escudo", 1.6],
	["granada", 5], ["fumaca", 4], ["atordoante", 3], ["molotov", 3.5],
	["capacete1", 4], ["capacete2", 2], ["capacete3", 0.5], ["colete1", 4], ["colete2", 2], ["colete3", 0.5],
	["mochila1", 4], ["mochila2", 2], ["mochila3", 0.6],
	["holo", 3], ["luneta2", 2], ["luneta3", 1.6], ["luneta4", 1.2], ["luneta6", 0.8], ["luneta8", 0.5],
	["luneta_tat", TAT_W],
	["silenciador", 2],
]

## ZONA AZUL (zona_azul.gd): o que aparece no chão dentro dela. Todo ponto tem item e vem mais coisa por ponto; nada
## de nível 1 (capacete, colete e mochila são de nível 2 e 3, com o 3 mais comum), mais fuzis e snipers, lunetas,
## silenciador e kits. Sem galão e pneu (o posto continua sendo o lugar deles)
const LOOT_AZUL := [
	["w:rifle", 22], ["w:smg", 8], ["w:shotgun", 5], ["w:pistol", 2], ["w:sniper", 9],
	["ammo", 14], ["bandagem", 6], ["socorros", 9], ["energetico", 6], ["analgesico", 5], ["adrenalina", 0.8],
	["escudo", 2.5],
	["granada", 6], ["fumaca", 4], ["atordoante", 2.5], ["molotov", 3],
	["capacete2", 5], ["capacete3", 6], ["colete2", 5], ["colete3", 6],
	["mochila2", 4], ["mochila3", 7],
	["holo", 3], ["luneta2", 2.5], ["luneta3", 2.5], ["luneta4", 2.5], ["luneta6", 1.8], ["luneta8", 1.2],
	["luneta_tat", TAT_W_AZUL],
	["silenciador", 3.5],
]
const MONEY_CHANCE_AZUL := 0.4

## até onde a bala de tiro reto vai (m). Escopeta: o "range" dela (os chumbos abrem). Fuzil, submetralhadora e pistola:
## 400 m, o mesmo alcance da mira e do desenho dos jogadores (antes a bala sumia no "range", 60 a 180 m, e passava
## direto por quem estava mais longe). O "range" continua sendo onde o dano chega no mínimo (55%, gun.gd).
## Sniper (VEL): a bala voa e cai (gun.gd); quem usa isto para ela é só o dano.
const ALCANCE_BALA := 400.0
static func alcance_bala(W: Dictionary) -> float:
	if W.is_empty():
		return 0.0
	if String(W.get("kind", "")) == "shotgun":
		return float(W.get("range", 0.0))
	return maxf(float(W.get("range", 0.0)), ALCANCE_BALA)

## o acessório serve nessa arma? (silenciador: tudo menos escopeta; mira e lunetas: fuzil, submetralhadora e
## sniper, menos a luneta tática, que é só de sniper; na escopeta e na pistola só a mira holográfica 1x — na
## pistola ela é a compacta, presa no ferrolho: models.gd scope_mesh)
static func att_fits(weapon_id: String, key: String) -> bool:
	if not WEAPONS.has(weapon_id) or not ITEMS.has(key) or String(ITEMS[key].get("type", "")) != "att":
		return false
	var kind: String = WEAPONS[weapon_id].kind
	if String(ITEMS[key].slot) == "muzzle":
		return kind != "shotgun"
	if key == "luneta_tat":
		return kind == "sniper"
	return kind in ["rifle", "smg", "sniper"] or (kind in ["shotgun", "pistol"] and key == "holo")

## encaixes que a arma tem (na ordem da tela): "scope" (mira/luneta) e "muzzle" (boca do cano)
static func att_slots(weapon_id: String) -> Array:
	if not WEAPONS.has(weapon_id):
		return []
	var kind: String = WEAPONS[weapon_id].kind
	match kind:
		"shotgun": return ["scope"]
	return ["scope", "muzzle"]

static func weapons_of(kind: String) -> Array:
	var out := []
	for k in WEAPONS:
		if WEAPONS[k].kind == kind:
			out.append(k)
	return out

## armas daquele tipo que saem no chão e com os bots do Battle Royale (sem as snipers .50, que são só do airdrop)
static func weapons_loot(kind: String) -> Array:
	return weapons_of(kind).filter(func(k): return not SNIPER_DROP.has(k))

## nome que aparece na lista do chão / mochila
static func label(key: String, n := 1) -> String:
	if WEAPONS.has(key):
		return WEAPONS[key].name
	if key.begins_with("ammo:"):
		return CAL[key.substr(5)].name
	if ITEMS.has(key):
		return ITEMS[key].name
	return key

## espaço que um item ocupa (armas e equipamento vestido não ocupam)
static func size_of(key: String) -> float:
	if key.begins_with("ammo:"):
		return AMMO_SIZE
	if ITEMS.has(key):
		return float(ITEMS[key].get("size", 0.0))
	return 0.0
