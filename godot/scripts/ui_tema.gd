## UI_TEMA — visual novo do saguão e das telas que ele abre: militar moderno, grafite e chumbo, verde militar e
## oliva nos destaques, filetes metálicos, branco suave nos textos, âmbar só nas ações importantes e vermelho só nos
## alertas. Sem class_name (vem por preload, como os outros scripts das atualizações):
##     const TEMA = preload("res://scripts/ui_tema.gd")
## Tudo é estático. As caixas (StyleBox) são do scripts/ui_caixa.gd: forma chanfrada desenhada em código, com
## degradê, borda metálica, filete de luz, faixa, cantoneiras, hachura e sombra (um comando de desenho por caixa,
## geometria guardada por tamanho). Os textos chegam já traduzidos por quem chama (este arquivo não cria texto).
##
## TOKENS: cores (GRAFITE, CHUMBO, VERDE, OLIVA, METAL, TEXTO, AMBAR, VERMELHO...), RARIDADE, FS_* (tamanhos de letra),
##   ESP_* (espaços), CHANFRO*, TOQUE_MIN (alvo mínimo de toque), ALT_* (alturas), T_* (durações).
## FONTES: fonte_titulo(espaco) = Anton reta com espaço entre letras (russo cai na Roboto forte);
##   fonte_corpo(peso, espaco) = Roboto 400/500/700/800; aplicar_nivel(ctl, "titulo_tela" | "titulo_secao" | "botao" |
##   "aba" | "corpo" | "corpo_forte" | "legenda" | "mini" | "numero").
## CAIXAS (compartilhadas: não altere a que voltar; passe "extra" ou use .duplicate()):
##   caixa(op), caixa_painel(tipo), caixa_painel_lateral(lado), caixa_cabecalho(), caixa_cabecalho_titulo(),
##   caixa_botao(tipo, estado), caixa_aba(estado, vertical), caixa_card(estado, raridade), caixa_chip(),
##   caixa_badge(cor), caixa_tag(cor), caixa_janela(alerta), caixa_campo(estado), caixa_barra_fundo(),
##   caixa_barra_cheia(cor), caixa_marca(cor), caixa_rolagem(parte).
## COMPONENTES: rotulo, botao, botao_icone, estilizar_botao, aba, marcar_aba, barra_abas, cabecalho, card, estado_card,
##   selo_equipado, chip_moeda, badge, badge_valor, tag, janela, confirmar, estilizar_campo, barra, estilizar_barra,
##   painel, tema().
## ANIMAÇÕES (create_tween, nada roda quando está parado): animar_toque, estados_hit, entrar, entrar_lista, sair,
##   pulso, brilho_corrida, marca_selecao.
## TELA: area_util, area_central, recuos_seguros, fator_largo, margem_segura.
##
## Exemplos:
##   var b := TEMA.botao(hbox, Game.t("INICIAR"), _start, "principal", "", "")    # som "" = quem decide é a ação
##   TEMA.brilho_corrida(b)
##   var v := TEMA.botao(hbox, Game.t("VOLTAR"), _fechar, "secundario", "back", "fechar")
##   var x := TEMA.botao_icone(topo, "gear", _settings, "config")
##   var cab := TEMA.cabecalho(root, Game.t("LOJA"), _fechar)       # cab.direita recebe as moedas
##   TEMA.chip_moeda(cab.direita, load("res://assets/ui/moeda_dz_loja.png"), "8.000", func(): _shop("dz"))
##   var c := TEMA.card(grade, nome, "lendario", foto, func(): _escolher(id))
##   TEMA.estado_card(c, "selecionado"); TEMA.selo_equipado(c, true)    # selecionado e equipado juntos
##   var bd := TEMA.badge(botao_mail); TEMA.badge_valor(bd, 3)
##   painel.add_theme_stylebox_override("panel", TEMA.caixa_painel())
##   TEMA.entrar(self)        # numa tela que é CanvasLayer: desliza e aparece
## Guia completo e como converter as telas: ver o API.md entregue junto.
extends RefCounted

const CAIXA = preload("res://scripts/ui_caixa.gd")
const TAG_WGHT := 0x77676874            # eixo de peso da Roboto variável ("wght" como número OpenType)

# =====================================================================================================
# PALETA
# =====================================================================================================
const GRAFITE := Color("0d1012")        # preto grafite (fundos)
const GRAFITE_2 := Color("14181b")
const CHUMBO := Color("1d2226")         # cinza chumbo (painéis)
const CHUMBO_2 := Color("283035")       # painel elevado
const CHUMBO_3 := Color("373f45")       # realce
const VERDE_ESC := Color("2a3520")
const VERDE := Color("4b5b30")          # verde militar (selecionado)
const OLIVA := Color("6e7c3f")          # verde oliva
const VERDE_CLARO := Color("a9bd70")    # luz verde (texto/ícone/filete de selecionado)
const METAL_ESC := Color("4a5358")
const METAL := Color("8e989e")          # borda metálica
const METAL_CLARO := Color("d0d6d9")    # filete de luz
const TEXTO := Color("eceee8")          # branco suave
const TEXTO_2 := Color("b2b9b2")        # texto secundário
const TEXTO_3 := Color("858e88")        # só desabilitado (e dica de campo vazio); legenda é TEXTO_2
const TINTA := Color("1a1308")          # texto sobre o âmbar
const AMBAR_CLARO := Color("f5c96a")
const AMBAR := Color("e0a33c")          # âmbar / dourado queimado: só ações importantes
const AMBAR_ESC := Color("a66b1c")
const VERMELHO := Color("c03a30")       # vermelho discreto: alertas e avisos
const VERMELHO_CLARO := Color("e2685d")
const VERMELHO_ESC := Color("6e1e17")
const VEU := Color(0.02, 0.025, 0.03, 0.74)    # fundo escurecido atrás das janelas

## raridades (as mesmas do jogo, um pouco menos neon para combinar com a paleta)
const RARIDADE := {
	"comum": Color("8e9aa1"),
	"raro": Color("3f8ce0"),
	"epico": Color("9d5ee8"),
	"lendario": Color("ef9b2f"),
}

# =====================================================================================================
# MEDIDAS (canvas de 720 de altura; a largura vai de 1280 a ~1680)
# =====================================================================================================
const FS_TITULO_TELA := 40
const FS_TITULO_SECAO := 24
const FS_BOTAO_PRINCIPAL := 36
const FS_BOTAO := 22
const FS_ABA := 20
const FS_CORPO := 18
const FS_LEGENDA := 16
const FS_MINI := 14
const FS_NUMERO := 19

const ESP_1 := 4
const ESP_2 := 8
const ESP_3 := 12
const ESP_4 := 16
const ESP_5 := 24
const ESP_6 := 32
const MARGEM_TELA := 20.0              # margem das bordas da tela (fora a área segura)
const LARG_CONTEUDO_MAX := 1560.0      # conteúdo central não estica além disso (21:9)

const CHANFRO_P := 6.0
const CHANFRO := 10.0
const CHANFRO_G := 16.0

const TOQUE_MIN := 48.0                # nenhum alvo de toque menor que isso
const ALT_BOTAO := 56.0
const ALT_BOTAO_P := 48.0
const ALT_PRINCIPAL := 76.0
const ALT_ABA := 50.0
const ALT_ABA_V := 56.0
const ALT_CABECALHO := 70.0
const ALT_CHIP := 48.0                 # é tocável: nunca abaixo do TOQUE_MIN

const T_TOQUE := 0.06
const T_SOLTA := 0.11
const T_ENTRA := 0.18
const T_SAI := 0.14
const ESCALA_TOQUE := 0.96

# =====================================================================================================
# FONTES
# =====================================================================================================
static var _fontes := {}
static var _icones := {}
static var _caixas := {}
static var _tema: Theme = null
static var _sh_brilho: Shader = null
static var _recuo_teste := -2.0
static var _recuo_sim := Vector4(-1, 0, -1, 0)   # teste: recuos simulados (esq, cima, dir, baixo); x < 0 = desligado
static var _recortes_sim: Array = []              # teste: retângulos do recorte no canvas (simular_recortes, --recorte=)
static var _recortes_on := -1                     # -1 ainda não leu a linha de comando · 0 desligado · 1 simulando

static func _anton() -> Font:
	if Game.font_title and Game.font_title.base_font:
		return Game.font_title.base_font
	var f: FontFile = load("res://assets/fonts/Anton-Regular.ttf")
	if f.fallbacks.is_empty():
		var fb: Array[Font] = [load("res://assets/fonts/Roboto.ttf")]
		f.fallbacks = fb
	return f

static func _roboto() -> Font:
	if Game.font_body:
		return Game.font_body
	return load("res://assets/fonts/Roboto.ttf")

## título: Anton reta (sem o itálico do jogo) com espaço entre letras; as letras que ela não tem (russo) vêm da
## Roboto forte (800), que acompanha melhor o peso da Anton
static func fonte_titulo(espaco := 1) -> Font:
	var k := "t%d" % espaco
	if _fontes.has(k):
		return _fontes[k]
	var fv := FontVariation.new()
	fv.base_font = _anton()
	fv.spacing_glyph = espaco
	var fb: Array[Font] = [fonte_corpo(800, espaco)]
	fv.fallbacks = fb
	_fontes[k] = fv
	return fv

## corpo: Roboto (variável) no peso pedido (400, 500, 700 ou 800)
static func fonte_corpo(peso := 400, espaco := 0) -> Font:
	var k := "c%d_%d" % [peso, espaco]
	if _fontes.has(k):
		return _fontes[k]
	var fv := FontVariation.new()
	fv.base_font = _roboto()
	fv.variation_opentype = {TAG_WGHT: peso}      # a tag em número: com a chave "wght" em texto o peso não vale
	fv.spacing_glyph = espaco
	_fontes[k] = fv
	return fv

## [fonte, tamanho] de cada nível de texto
static func nivel(n: String) -> Array:
	match n:
		"titulo_tela":
			return [fonte_titulo(2), FS_TITULO_TELA]
		"titulo_secao":
			return [fonte_titulo(1), FS_TITULO_SECAO]
		"botao":
			return [fonte_titulo(1), FS_BOTAO]
		"botao_principal":
			return [fonte_titulo(2), FS_BOTAO_PRINCIPAL]
		"aba":
			return [fonte_titulo(1), FS_ABA]
		"corpo_forte":
			return [fonte_corpo(700), FS_CORPO]
		"corpo_medio":
			return [fonte_corpo(500), FS_CORPO]
		"legenda":
			return [fonte_corpo(500), FS_LEGENDA]
		"mini":
			return [fonte_corpo(700, 1), FS_MINI]
		"numero":
			return [fonte_corpo(800), FS_NUMERO]
		"nome_card":
			return [fonte_corpo(700), 15]
	return [fonte_corpo(400), FS_CORPO]

static func aplicar_nivel(c: Control, n: String, tam := -1) -> void:
	var nv := nivel(n)
	c.add_theme_font_override("font", nv[0])
	c.add_theme_font_size_override("font_size", int(nv[1]) if tam <= 0 else tam)

static func icone_tex(nome: String) -> Texture2D:
	if _icones.has(nome):
		return _icones[nome]
	var p := "res://assets/icons/" + nome + ".svg"
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_icones[nome] = t
	return t

static func cor_raridade(r: Variant) -> Color:
	if r is Color:
		return r
	return RARIDADE.get(String(r), RARIDADE.comum)

# =====================================================================================================
# CAIXAS (StyleBox)
# =====================================================================================================
## caixa nova (não compartilhada) com as propriedades do dicionário (os nomes do ui_caixa.gd; "margens" = [h, v],
## "chanfros" = [te, td, bd, be])
static func caixa(op := {}) -> StyleBox:
	var sb = CAIXA.new()
	for k in op:
		match String(k):
			"margens":
				var m: Array = op[k]
				sb.margens(float(m[0]), float(m[1]))
			"chanfros":
				var c: Array = op[k]
				sb.chanfros(float(c[0]), float(c[1]), float(c[2]), float(c[3]))
			_:
				sb.set(String(k), op[k])
	return sb

static func _guardada(chave: String, op: Dictionary, extra: Dictionary) -> StyleBox:
	var k := chave if extra.is_empty() else chave + "|" + str(extra)
	if _caixas.has(k):
		return _caixas[k]
	var o := op.duplicate()
	o.merge(extra, true)
	var sb := caixa(o)
	_caixas[k] = sb
	return sb

## painel: "normal" | "elevado" | "vidro" (mais transparente, por cima do cenário) | "destaque" | "escuro" (poço de lista)
static func caixa_painel(tipo := "normal", extra := {}) -> StyleBox:
	var op := {"cor_topo": Color(CHUMBO, 0.92), "cor_base": Color(GRAFITE_2, 0.93), "borda": 1.0,
		"cor_borda": Color(METAL, 0.34), "cor_borda_base": Color(METAL, 0.1), "cor_filete": Color(METAL_CLARO, 0.16),
		"chanfros": [CHANFRO_G, 0, CHANFRO_G, 0], "sombra": 10.0, "cor_sombra": Color(0, 0, 0, 0.32),
		"sombra_desloc": Vector2(0, 3), "margens": [16, 14], "riscos": 3, "riscos_lado": SIDE_BOTTOM, "riscos_pos": 0.0,
		"cor_riscos": Color(METAL, 0.32), "riscos_tam": Vector2(1, 7), "riscos_passo": 3.0}
	match tipo:
		"elevado":
			op.merge({"cor_topo": Color("343d44", 0.96), "cor_base": Color("242a2f", 0.96), "cor_borda": Color(METAL_CLARO, 0.4),
				"cor_filete": Color(METAL_CLARO, 0.32), "sombra": 16.0, "cor_sombra": Color(0, 0, 0, 0.45),
				"sombra_desloc": Vector2(0, 6)}, true)
		"vidro":
			op.merge({"cor_topo": Color(CHUMBO, 0.9), "cor_base": Color(GRAFITE_2, 0.92), "sombra": 0.0,
				"cor_borda": Color(METAL, 0.3), "brilho_cor": Color(1, 1, 1, 0.05), "brilho_alt": -0.45}, true)
		"destaque":
			op.merge({"cor_topo": Color(CHUMBO_2, 0.95), "cor_base": Color(GRAFITE_2, 0.95), "faixa_lado": SIDE_LEFT,
				"faixa": 4.0, "cor_faixa": Color("929d6f"), "cantoneira": 10.0, "cantoneira_dist": -5.0, "cantoneira_larg": 1.5,
				"cor_cantoneira": Color(METAL_CLARO, 0.35), "cantoneiras": 10, "brilho_cor": Color(OLIVA, 0.2),
				"brilho_alt": 0.6, "riscos": 0}, true)
		"escuro":
			op.merge({"cor_topo": Color(GRAFITE, 0.9), "cor_base": Color(GRAFITE_2, 0.9), "sombra": 0.0, "filete": 0.0,
				"cor_borda": Color(METAL, 0.16), "cor_borda_base": Color(METAL, 0.08), "riscos": 0,
				"chanfros": [CHANFRO, 0, CHANFRO, 0]}, true)
	return _guardada("painel_" + tipo, op, extra)

## painel colado numa borda da tela (lado = a borda onde ele encosta): linha metálica e chanfros do lado de dentro
static func caixa_painel_lateral(lado := SIDE_LEFT, extra := {}) -> StyleBox:
	var dentro := SIDE_RIGHT if lado == SIDE_LEFT else SIDE_LEFT
	var ch := [0, CHANFRO_G, CHANFRO_G, 0] if lado == SIDE_LEFT else [CHANFRO_G, 0, 0, CHANFRO_G]
	var op := {"cor_topo": Color(GRAFITE_2, 0.9), "cor_base": Color(GRAFITE, 0.8), "borda": 0.0, "filete": 0.0,
		"faixa_lado": dentro, "faixa": 1.0, "cor_faixa": Color(METAL, 0.4), "chanfros": ch, "margens": [12, 16],
		"hachura": 7.0, "cor_hachura": Color(METAL, 0.07), "hachura_area": Rect2(0, 0.9, 1, 0.1)}
	return _guardada("lateral_%d" % lado, op, extra)

## faixa de cima das telas (a largura toda): grafite com a linha metálica embaixo
static func caixa_cabecalho(extra := {}) -> StyleBox:
	var op := {"cor_topo": Color(GRAFITE, 0.94), "cor_base": Color(GRAFITE_2, 0.78), "borda": 0.0, "filete": 0.0,
		"faixa_lado": SIDE_BOTTOM, "faixa": 1.0, "cor_faixa": Color(METAL, 0.38), "margens": [0, 0]}
	return _guardada("cabecalho", op, extra)

## bloco do título no cabeçalho: mais escuro, ponta cortada e o filete verde embaixo
static func caixa_cabecalho_titulo(extra := {}) -> StyleBox:
	var op := {"cor_topo": Color(GRAFITE, 0.98), "cor_base": Color(GRAFITE_2, 0.97), "borda": 0.0, "filete": 0.0,
		"chanfros": [0, 0, 34, 0], "faixa_lado": SIDE_BOTTOM, "faixa": 3.0, "cor_faixa": VERDE_CLARO,
		"margens": [0, 0], "hachura": 6.0, "cor_hachura": Color(METAL, 0.08), "hachura_area": Rect2(0.82, 0, 0.18, 1),
		"hachura_ang": 60.0}
	op["content_margin_right"] = 52.0
	op["content_margin_bottom"] = 3.0
	return _guardada("cab_titulo", op, extra)

## botão: tipo "principal" (âmbar), "secundario", "icone", "perigo" (contorno vermelho), "perigo_cheio" (vermelho
## cheio: só a confirmação de alerta), "verde"; estado "normal", "hover", "pressed", "disabled", "focus"
static func caixa_botao(tipo := "secundario", estado := "normal", extra := {}) -> StyleBox:
	var op := {}
	if estado == "focus":
		var cf := AMBAR_CLARO if tipo == "principal" else VERDE_CLARO
		op = {"cor_topo": Color(0, 0, 0, 0), "cor_base": Color(0, 0, 0, 0), "borda": 0.0, "filete": 0.0, "aa": 1.0,
			"chanfros": [14, 0, 14, 0] if tipo == "principal" else [10, 0, 10, 0], "cantoneira": 10.0, "cantoneira_larg": 2.0,
			"cantoneira_dist": 4.0, "cor_cantoneira": cf}
		return _guardada("btn_%s_focus" % tipo, op, extra)
	match tipo:
		"principal":
			op = {"cor_topo": Color("f2bd52"), "cor_base": Color("b9781f"), "borda": 1.0,
				"cor_borda": Color("ffe4a3", 0.8), "cor_borda_base": Color("5e3a0c", 0.9), "filete": 1.0,
				"cor_filete": Color(1, 0.98, 0.9, 0.7), "filete_brilho": 7.0, "chanfros": [14, 0, 14, 0],
				"hachura": 6.0, "hachura_larg": 1.4, "hachura_ang": 60.0, "cor_hachura": Color(TINTA, 0.13),
				"hachura_area": Rect2(0.84, 0, 0.16, 1), "riscos": 4, "riscos_lado": SIDE_BOTTOM, "riscos_pos": 0.0,
				"cor_riscos": Color(TINTA, 0.4), "riscos_tam": Vector2(1, 7), "riscos_passo": 3.0,
				"sombra": 9.0, "cor_sombra": Color(0, 0, 0, 0.45), "sombra_desloc": Vector2(0, 3), "margens": [26, 8]}
			match estado:
				"hover":
					op.merge({"cor_topo": Color("f7c862"), "cor_base": Color("c5852a")}, true)
				"pressed":
					op.merge({"cor_topo": Color("cf952f"), "cor_base": Color("a06616"), "cor_filete": Color(1, 0.95, 0.8, 0.3),
						"filete_brilho": 0.0, "sombra": 4.0, "sombra_desloc": Vector2(0, 1),
						"content_margin_top": 10.0, "content_margin_bottom": 6.0}, true)
				"disabled":
					op.merge({"cor_topo": Color("3a362e", 0.94), "cor_base": Color("292620", 0.94),
						"cor_borda": Color(AMBAR, 0.3), "cor_borda_base": Color(AMBAR, 0.12), "cor_filete": Color(1, 1, 1, 0.07),
						"filete_brilho": 0.0, "hachura": 7.0, "hachura_area": Rect2(0, 0, 1, 1), "cor_hachura": Color(1, 1, 1, 0.035),
						"cor_riscos": Color(AMBAR, 0.25), "sombra": 4.0}, true)
		"perigo":
			# contorno: escuro com a borda vermelha (letra e ícone VERMELHO_CLARO); o cheio é o "perigo_cheio"
			op = {"cor_topo": Color("2a1d1c", 0.95), "cor_base": Color("1a1414", 0.95), "borda": 1.0,
				"cor_borda": Color(VERMELHO, 0.7), "cor_borda_base": Color(VERMELHO, 0.45),
				"cor_filete": Color(VERMELHO_CLARO, 0.16), "chanfros": [CHANFRO, 0, CHANFRO, 0], "sombra": 6.0,
				"cor_sombra": Color(0, 0, 0, 0.35), "margens": [20, 8]}
			match estado:
				"hover":
					op.merge({"cor_topo": Color("33221f", 0.96), "cor_borda": Color(VERMELHO_CLARO, 0.75)}, true)
				"pressed":
					op.merge({"cor_topo": Color("1a1414", 0.97), "cor_base": Color("2a1d1c", 0.97),
						"cor_borda": Color(VERMELHO_CLARO, 0.85), "cor_borda_base": Color(VERMELHO, 0.5),
						"cor_filete": Color(0, 0, 0, 0), "brilho_cor": Color(VERMELHO, 0.14), "brilho_alt": 0.5,
						"sombra": 2.0, "content_margin_top": 10.0, "content_margin_bottom": 6.0}, true)
				"disabled":
					op.merge({"cor_topo": Color("221b1b", 0.94), "cor_base": Color("171313", 0.94),
						"cor_borda": Color(VERMELHO, 0.22), "cor_borda_base": Color(VERMELHO, 0.1), "cor_filete": Color(0, 0, 0, 0),
						"sombra": 0.0}, true)
		"perigo_cheio":
			op = {"cor_topo": Color("8c2c24"), "cor_base": Color("571812"), "borda": 1.0,
				"cor_borda": Color(VERMELHO_CLARO, 0.6), "cor_borda_base": Color(VERMELHO_ESC, 0.8),
				"cor_filete": Color(1, 0.85, 0.8, 0.26), "chanfros": [CHANFRO, 0, CHANFRO, 0], "sombra": 6.0,
				"cor_sombra": Color(0, 0, 0, 0.35), "margens": [20, 8]}
			match estado:
				"hover":
					op.merge({"cor_topo": Color("9a332a")}, true)
				"pressed":
					op.merge({"cor_topo": Color("561812"), "cor_base": Color("74221a"), "cor_filete": Color(0, 0, 0, 0),
						"sombra": 2.0, "content_margin_top": 10.0, "content_margin_bottom": 6.0}, true)
				"disabled":
					op.merge({"cor_topo": Color("2a2020", 0.94), "cor_base": Color("1c1717", 0.94),
						"cor_borda": Color(VERMELHO, 0.22), "cor_borda_base": Color(VERMELHO, 0.1), "cor_filete": Color(0, 0, 0, 0),
						"sombra": 0.0}, true)
		"verde":
			op = {"cor_topo": Color("586b39"), "cor_base": Color("35431f"), "borda": 1.0,
				"cor_borda": Color(VERDE_CLARO, 0.7), "cor_borda_base": Color(VERDE_ESC, 0.9),
				"cor_filete": Color(0.95, 1, 0.85, 0.3), "chanfros": [CHANFRO, 0, CHANFRO, 0], "sombra": 6.0,
				"cor_sombra": Color(0, 0, 0, 0.35), "margens": [20, 8]}
			match estado:
				"hover":
					op.merge({"cor_topo": Color("637843")}, true)
				"pressed":
					op.merge({"cor_topo": Color("33411e"), "cor_base": Color("47582b"), "cor_filete": Color(0, 0, 0, 0),
						"sombra": 2.0, "content_margin_top": 10.0, "content_margin_bottom": 6.0}, true)
				"disabled":
					op.merge({"cor_topo": Color("222820", 0.94), "cor_base": Color("181c16", 0.94),
						"cor_borda": Color(VERDE_CLARO, 0.16), "cor_borda_base": Color(VERDE_CLARO, 0.06),
						"cor_filete": Color(0, 0, 0, 0), "sombra": 0.0}, true)
		_:   # secundario e icone
			var ch := 10.0
			op = {"cor_topo": Color("2c3338", 0.95), "cor_base": Color("191d20", 0.95), "borda": 1.0,
				"cor_borda": Color(METAL, 0.55), "cor_borda_base": Color("07090a", 0.75), "cor_filete": Color(METAL_CLARO, 0.24),
				"chanfros": [ch, 0, ch, 0], "sombra": 6.0, "cor_sombra": Color(0, 0, 0, 0.35),
				"entalhe": Vector2(14, 2), "entalhe_lado": SIDE_TOP, "entalhe_pos": 0.0, "cor_entalhe": Color(METAL_CLARO, 0.7),
				"hachura": 6.0, "hachura_larg": 1.4, "hachura_ang": 60.0, "cor_hachura": Color(1, 1, 1, 0.035),
				"hachura_area": Rect2(0.86, 0, 0.14, 1), "riscos": 0,
				"margens": [12, 12] if tipo == "icone" else [18, 8]}
			match estado:
				"hover":
					op.merge({"cor_topo": Color("353d43", 0.96), "cor_borda": Color(METAL_CLARO, 0.6)}, true)
				"pressed":
					op.merge({"cor_topo": Color("161a1c", 0.97), "cor_base": Color("22292d", 0.97),
						"cor_borda": Color(VERDE_CLARO, 0.75), "cor_borda_base": Color(VERDE_CLARO, 0.3),
						"cor_filete": Color(0, 0, 0, 0), "sombra": 2.0, "sombra_desloc": Vector2(0, 1),
						"brilho_cor": Color(VERDE_CLARO, 0.12), "brilho_alt": 0.5, "cor_entalhe": VERDE_CLARO}, true)
					if tipo != "icone":
						op.merge({"content_margin_top": 10.0, "content_margin_bottom": 6.0}, true)
				"disabled":
					op.merge({"cor_topo": Color("1e2225", 0.94), "cor_base": Color("15181a", 0.94),
						"cor_borda": Color(METAL, 0.16), "cor_borda_base": Color("07090a", 0.6), "cor_filete": Color(0, 0, 0, 0),
						"sombra": 0.0, "hachura": 7.0, "hachura_area": Rect2(0, 0, 1, 1), "cor_hachura": Color(1, 1, 1, 0.03),
						"cor_entalhe": Color(METAL, 0.25)}, true)
	return _guardada("btn_%s_%s" % [tipo, estado], op, extra)

## aba: estado "normal", "hover", "selecionada", "pressionada"; vertical = item de lista lateral (categorias)
static func caixa_aba(estado := "normal", vertical := false, extra := {}) -> StyleBox:
	var op := {}
	if not vertical:
		op = {"cor_topo": Color(GRAFITE_2, 0.78), "cor_base": Color(GRAFITE, 0.78), "borda": 0.0, "filete": 0.0,
			"chanfros": [0, CHANFRO, 0, 0], "faixa_lado": SIDE_BOTTOM, "faixa": 1.0, "cor_faixa": Color(METAL, 0.3),
			"margens": [18, 6]}
		match estado:
			"hover":
				op.merge({"cor_topo": Color(CHUMBO_2, 0.82), "cor_base": Color(CHUMBO, 0.82)}, true)
			"selecionada":
				op.merge({"cor_topo": Color("5b6e3b"), "cor_base": Color("323f1e"), "borda": 1.0,
					"cor_borda": Color(VERDE_CLARO, 0.5), "cor_borda_base": Color(VERDE_CLARO, 0.12), "filete": 1.0,
					"cor_filete": Color(0.95, 1, 0.85, 0.3), "faixa": 3.0, "cor_faixa": VERDE_CLARO,
					"brilho_cor": Color(VERDE_CLARO, 0.16), "brilho_alt": 0.55}, true)
			"pressionada":
				op.merge({"cor_topo": Color("2c391b"), "cor_base": Color("3c4b25"), "faixa": 3.0, "cor_faixa": OLIVA}, true)
	else:
		op = {"cor_topo": Color(CHUMBO, 0.82), "cor_base": Color(GRAFITE_2, 0.82), "borda": 1.0,
			"cor_borda": Color(METAL, 0.22), "cor_borda_base": Color(METAL, 0.06), "filete": 0.0,
			"chanfros": [0, 0, CHANFRO, 0], "margens": [16, 6]}
		op["content_margin_left"] = 18.0
		match estado:
			"hover":
				op.merge({"cor_topo": Color(CHUMBO_2, 0.86), "cor_borda": Color(METAL, 0.32)}, true)
			"selecionada":
				op.merge({"cor_topo": Color("566937"), "cor_base": Color("2f3b1d"), "cor_borda": Color(VERDE_CLARO, 0.55),
					"cor_borda_base": Color(VERDE_CLARO, 0.15), "filete": 1.0, "cor_filete": Color(0.95, 1, 0.85, 0.28),
					"faixa_lado": SIDE_LEFT, "faixa": 4.0, "cor_faixa": VERDE_CLARO, "riscos": 0}, true)
			"pressionada":
				op.merge({"cor_topo": Color("28331a"), "cor_base": Color("394826"), "faixa_lado": SIDE_LEFT, "faixa": 4.0,
					"cor_faixa": OLIVA}, true)
	return _guardada("aba_%s_%s" % [estado, "v" if vertical else "h"], op, extra)

## card de item: estado "normal", "hover", "pressionado", "selecionado", "equipado", "bloqueado", "desabilitado";
## raridade: "comum" | "raro" | "epico" | "lendario" (ou uma Color)
static func caixa_card(estado := "normal", raridade: Variant = "comum", extra := {}) -> StyleBox:
	var rc := cor_raridade(raridade)
	var op := {"cor_topo": Color(CHUMBO_2.lerp(rc, 0.07), 0.96), "cor_base": Color(GRAFITE.lerp(rc, 0.08), 0.96),
		"brilho_cor": Color(rc, 0.36), "brilho_alt": 0.42, "borda": 1.0, "cor_borda": Color(METAL, 0.3),
		"cor_borda_base": Color(rc, 0.55), "cor_filete": Color(1, 1, 1, 0.1), "chanfros": [12, 0, 12, 0],
		"faixa_lado": SIDE_BOTTOM, "faixa": 4.0, "cor_faixa": rc, "hachura": 5.0, "cor_hachura": Color(1, 1, 1, 0.05),
		"hachura_area": Rect2(0.72, 0, 0.28, 0.2), "sombra": 6.0, "cor_sombra": Color(0, 0, 0, 0.35), "margens": [8, 8]}
	match estado:
		"hover":
			op.merge({"cor_borda": Color(METAL_CLARO, 0.45)}, true)
		"pressionado":
			op.merge({"cor_topo": Color(GRAFITE_2.lerp(rc, 0.08), 0.97), "brilho_cor": Color(rc, 0.44), "sombra": 2.0}, true)
		"selecionado":
			op.merge({"borda": 2.0, "cor_borda": VERDE_CLARO, "cor_borda_base": Color(VERDE_CLARO, 0.75),
				"cor_filete": Color(0.95, 1, 0.85, 0.3), "brilho_cor": Color(rc, 0.42), "interno": 4.0,
				"cor_interno": Color(VERDE_CLARO, 0.22), "cantoneira": 12.0, "cantoneira_larg": 2.0, "cantoneira_dist": 4.0,
				"cor_cantoneira": VERDE_CLARO}, true)
		"equipado":
			# borda igual à do normal (borda verde é só do selecionado); o selo vem de selo_equipado. Quem usa a caixa
			# sozinha (sem o selo) ainda vê a marca verde no alto, à direita
			op.merge({"entalhe": Vector2(30, 3), "entalhe_lado": SIDE_TOP, "entalhe_pos": 1.0, "cor_entalhe": VERDE_CLARO}, true)
		"bloqueado":
			op.merge({"cor_topo": Color(GRAFITE_2, 0.96), "cor_base": Color(GRAFITE, 0.96), "brilho_cor": Color(rc, 0.1),
				"cor_borda": Color(METAL, 0.18), "cor_borda_base": Color(rc, 0.22), "cor_faixa": Color(rc, 0.45),
				"hachura": 7.0, "hachura_area": Rect2(0, 0, 1, 1), "cor_hachura": Color(1, 1, 1, 0.035),
				"cor_filete": Color(1, 1, 1, 0.04)}, true)
		"desabilitado":
			op.merge({"cor_topo": Color(GRAFITE_2, 0.94), "cor_base": Color(GRAFITE, 0.94), "brilho_cor": Color(rc, 0.0),
				"cor_borda": Color(METAL, 0.1), "cor_borda_base": Color(METAL, 0.06), "cor_faixa": Color(rc, 0.2),
				"cor_filete": Color(0, 0, 0, 0), "hachura": 0.0, "sombra": 0.0}, true)
	return _guardada("card_%s_%s" % [estado, rc.to_html()], op, extra)

## pílula de moeda e contadores (pontas cortadas); margens deixam lugar para o ícone e o "+"
static func caixa_chip(extra := {}) -> StyleBox:
	var op := {"cor_topo": Color(GRAFITE_2, 0.9), "cor_base": Color(GRAFITE, 0.9), "borda": 1.0,
		"cor_borda": Color(METAL, 0.42), "cor_borda_base": Color(METAL, 0.14), "cor_filete": Color(METAL_CLARO, 0.14),
		"chanfros": [12, 12, 12, 12], "margens": [12, 2]}
	op["content_margin_left"] = 46.0
	op["content_margin_right"] = 46.0
	return _guardada("chip", op, extra)

## bolinha de aviso (octógono): número ou NOVO
static func caixa_badge(cor := VERMELHO, extra := {}) -> StyleBox:
	var op := {"cor_topo": cor.lightened(0.14), "cor_base": cor.darkened(0.22), "borda": 1.0,
		"cor_borda": Color(1, 1, 1, 0.9), "cor_borda_base": Color(1, 1, 1, 0.65), "filete": 0.0,
		"chanfros": [6, 6, 6, 6], "sombra": 3.0, "cor_sombra": Color(0, 0, 0, 0.45), "sombra_desloc": Vector2(0, 1),
		"margens": [6, 1]}
	return _guardada("badge_" + cor.to_html(), op, extra)

## etiqueta pequena (raridade, NOVO, tempo): cor cheia com a ponta cortada
static func caixa_tag(cor := OLIVA, extra := {}) -> StyleBox:
	var op := {"cor_topo": Color(cor, 0.95), "cor_base": Color(cor.darkened(0.25), 0.95), "borda": 0.0, "filete": 0.0,
		"chanfros": [0, 0, 6, 0], "margens": [8, 2]}
	return _guardada("tag_" + cor.to_html(), op, extra)

## janela de confirmação/aviso: grafite, moldura metálica com cantoneiras e o filete verde em cima
## (alerta = filete vermelho)
static func caixa_janela(alerta := false, extra := {}) -> StyleBox:
	var op := {"cor_topo": Color("1f2529", 0.985), "cor_base": Color("111417", 0.985), "borda": 1.0,
		"cor_borda": Color(METAL, 0.6), "cor_borda_base": Color(METAL_ESC, 0.55), "cor_filete": Color(METAL_CLARO, 0.28),
		"filete_brilho": 10.0, "chanfros": [20, 0, 20, 0], "faixa_lado": SIDE_TOP, "faixa": 3.0,
		"cor_faixa": VERMELHO if alerta else VERDE_CLARO, "cantoneira": 16.0, "cantoneira_larg": 2.0,
		"cantoneira_dist": 5.0, "cor_cantoneira": Color(METAL_CLARO, 0.55), "cantoneiras": 10,
		"sombra": 26.0, "cor_sombra": Color(0, 0, 0, 0.55), "sombra_desloc": Vector2(0, 8), "margens": [28, 22],
		"riscos": 5, "riscos_lado": SIDE_BOTTOM, "riscos_pos": 0.0, "cor_riscos": Color(METAL, 0.35),
		"riscos_tam": Vector2(1, 7), "riscos_passo": 3.0}
	return _guardada("janela_%s" % alerta, op, extra)

## campo de texto: "normal", "focus", "read_only"
static func caixa_campo(estado := "normal", extra := {}) -> StyleBox:
	var op := {"cor_topo": Color(GRAFITE, 0.94), "cor_base": Color(GRAFITE_2, 0.94), "borda": 1.0,
		"cor_borda": Color(METAL, 0.32), "cor_borda_base": Color(METAL, 0.18), "filete": 0.0,
		"chanfros": [CHANFRO_P, 0, CHANFRO_P, 0], "faixa_lado": SIDE_BOTTOM, "faixa": 2.0, "cor_faixa": Color(METAL, 0.55),
		"margens": [14, 10]}
	match estado:
		"focus":
			op.merge({"cor_borda": Color(VERDE_CLARO, 0.75), "cor_borda_base": Color(VERDE_CLARO, 0.35),
				"cor_faixa": VERDE_CLARO, "brilho_cor": Color(VERDE_CLARO, 0.07), "brilho_alt": 0.5}, true)
		"read_only":
			op.merge({"cor_topo": Color(GRAFITE, 0.7), "cor_base": Color(GRAFITE, 0.7), "cor_borda": Color(METAL, 0.12),
				"cor_borda_base": Color(METAL, 0.08), "cor_faixa": Color(METAL, 0.2)}, true)
	return _guardada("campo_" + estado, op, extra)

static func caixa_barra_fundo(extra := {}) -> StyleBox:
	var op := {"cor_topo": Color(GRAFITE, 0.9), "cor_base": Color(GRAFITE_2, 0.9), "borda": 1.0,
		"cor_borda": Color(METAL, 0.28), "cor_borda_base": Color(METAL, 0.12), "filete": 0.0,
		"chanfros": [3, 0, 3, 0], "margens": [0, 0]}
	return _guardada("barra_fundo", op, extra)

## parte cheia da barra: degradê da cor, filete e marcas de segmento (riscos em pé)
static func caixa_barra_cheia(cor := VERDE_CLARO, extra := {}) -> StyleBox:
	var op := {"cor_topo": cor.lightened(0.16), "cor_base": cor.darkened(0.2), "borda": 0.0,
		"cor_filete": Color(1, 1, 1, 0.38), "chanfros": [3, 0, 3, 0], "hachura": 9.0, "hachura_ang": 90.0,
		"hachura_larg": 1.0, "cor_hachura": Color(0, 0, 0, 0.2), "margens": [0, 0]}
	return _guardada("barra_" + cor.to_html(), op, extra)

## só as cantoneiras (indicador de seleção por cima de qualquer coisa)
static func caixa_marca(cor := VERDE_CLARO, extra := {}) -> StyleBox:
	var op := {"cor_topo": Color(0, 0, 0, 0), "cor_base": Color(0, 0, 0, 0), "borda": 0.0, "filete": 0.0,
		"cantoneira": 12.0, "cantoneira_larg": 2.0, "cantoneira_dist": 4.0, "cor_cantoneira": cor, "margens": [0, 0]}
	return _guardada("marca_" + cor.to_html(), op, extra)

## barras de rolagem finas: parte "trilho", "pegador", "pegador_luz", "pegador_apertado"
static func caixa_rolagem(parte := "pegador", extra := {}) -> StyleBox:
	var c := Color(METAL, 0.6)
	match parte:
		"trilho":
			c = Color(GRAFITE, 0.55)
		"pegador_luz":
			c = Color(METAL_CLARO, 0.75)
		"pegador_apertado":
			c = Color(VERDE_CLARO, 0.85)
	var op := {"cor_topo": c, "cor_base": c, "borda": 0.0, "filete": 0.0, "chanfros": [3, 3, 3, 3], "redondo": true,
		"margens": [3, 3]}
	return _guardada("rol_" + parte, op, extra)

# =====================================================================================================
# COMPONENTES
# =====================================================================================================
## texto: nivel = titulo_tela, titulo_secao, botao, aba, corpo, corpo_medio, corpo_forte, legenda, mini, numero, nome_card
static func rotulo(parent: Node, texto: String, n := "corpo", cor := TEXTO) -> Label:
	var l := Label.new()
	l.text = ""
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aplicar_nivel(l, n)
	l.add_theme_color_override("font_color", cor)
	if parent:
		parent.add_child(l)
	l.text = texto
	return l

## painel (Panel) com a caixa do tipo pedido, já no lugar (como o DZUI.panel)
static func painel(parent: Control, pos: Vector2, tam: Vector2, tipo := "normal") -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = tam
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", caixa_painel(tipo))
	if parent:
		parent.add_child(p)
	return p

static func _no_celular() -> bool:
	return OS.has_feature("mobile")

## veste um Button já feito com o visual novo (as caixas dos estados, letra, cores, toque animado); não mexe nos
## sinais nem no texto. tipo: principal, secundario, icone, perigo (contorno), perigo_cheio, verde
static func estilizar_botao(b: Button, tipo := "secundario", tam_letra := -1) -> Button:
	b.flat = false
	var nrm := caixa_botao(tipo, "normal")
	# no celular o "hover" fica preso depois do toque: lá ele é igual ao normal
	var hov := nrm if _no_celular() else caixa_botao(tipo, "hover")
	var prs := caixa_botao(tipo, "pressed")
	b.add_theme_stylebox_override("normal", nrm)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", prs)
	b.add_theme_stylebox_override("hover_pressed", prs)
	b.add_theme_stylebox_override("disabled", caixa_botao(tipo, "disabled"))
	b.add_theme_stylebox_override("focus", caixa_botao(tipo, "focus"))
	var n := "botao_principal" if tipo == "principal" else "botao"
	aplicar_nivel(b, n, tam_letra)
	# letra: tinta no âmbar, vermelho claro no perigo de contorno, branco suave no resto
	var cn := TINTA if tipo == "principal" else (VERMELHO_CLARO if tipo == "perigo" else TEXTO)
	var cd := TEXTO_3
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(k, cn)
	# apertado: verde claro só no secundário e no ícone; perigo, perigo_cheio e verde ficam no branco suave
	if tipo == "secundario" or tipo == "icone":
		b.add_theme_color_override("font_pressed_color", VERDE_CLARO.lightened(0.25))
		b.add_theme_color_override("icon_pressed_color", VERDE_CLARO.lightened(0.25))
	elif tipo != "principal":
		for k in ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"]:
			b.add_theme_color_override(k, TEXTO)
	b.add_theme_color_override("font_disabled_color", cd)
	b.add_theme_color_override("icon_disabled_color", Color(cd, 0.7))
	b.add_theme_constant_override("h_separation", 10)
	b.add_theme_constant_override("icon_max_width", 30 if tipo != "icone" else 32)
	var alt := ALT_PRINCIPAL if tipo == "principal" else ALT_BOTAO
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, alt)
	if tipo == "icone":
		b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, ALT_BOTAO)
	animar_toque(b)
	return b

## botão completo: texto (já traduzido), ação, tipo, ícone de assets/icons (nome sem .svg) e som (som_ui.gd)
static func botao(parent: Node, texto: String, cb := Callable(), tipo := "secundario", icone := "", som := "toque") -> Button:
	var b := Button.new()
	b.text = ""
	b.focus_mode = Control.FOCUS_NONE
	estilizar_botao(b, tipo)
	if icone != "":
		b.icon = icone_tex(icone)
	DZUI.com_som(b, som)                # o som sai antes da ação
	if cb.is_valid():
		b.pressed.connect(cb)
	if parent:
		parent.add_child(b)
	b.text = texto
	return b

## botão quadrado só com ícone (engrenagem, carta, fechar...)
static func botao_icone(parent: Node, icone: String, cb := Callable(), som := "toque", tam := ALT_BOTAO) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(tam, tam)
	estilizar_botao(b, "icone")
	b.icon = icone_tex(icone)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var m := roundf(tam * 0.23)
	b.add_theme_stylebox_override("normal", caixa_botao("icone", "normal", {"margens": [m, m]}))
	if not _no_celular():
		b.add_theme_stylebox_override("hover", caixa_botao("icone", "hover", {"margens": [m, m]}))
	b.add_theme_stylebox_override("pressed", caixa_botao("icone", "pressed", {"margens": [m, m]}))
	b.add_theme_stylebox_override("hover_pressed", caixa_botao("icone", "pressed", {"margens": [m, m]}))
	b.add_theme_stylebox_override("disabled", caixa_botao("icone", "disabled", {"margens": [m, m]}))
	DZUI.com_som(b, som)
	if cb.is_valid():
		b.pressed.connect(cb)
	if parent:
		parent.add_child(b)
	return b

## aba (horizontal) ou item de categoria (vertical, com ícone à esquerda); marque com marcar_aba
static func aba(parent: Node, texto: String, cb := Callable(), icone := "", vertical := false, som := "aba") -> Button:
	var b := Button.new()
	b.text = ""
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("tema_aba_v", vertical)
	aplicar_nivel(b, "aba")
	b.add_theme_constant_override("h_separation", 12)
	b.add_theme_constant_override("icon_max_width", 26)
	b.custom_minimum_size.y = ALT_ABA_V if vertical else ALT_ABA
	if vertical:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if icone != "":
		b.icon = icone_tex(icone)
	marcar_aba(b, false)
	animar_toque(b)
	DZUI.com_som(b, som)
	if cb.is_valid():
		b.pressed.connect(cb)
	if parent:
		parent.add_child(b)
	b.text = texto
	_fonte_aba(b)
	return b

## texto com minúscula ("Todos", "Lendário") não fica bem na Anton: vai para a Roboto 700 18 (o texto não muda;
## nada de to_upper, que quebra o turco). Só troca o tamanho se ainda for o padrão da aba
static func _fonte_aba(b: Button) -> void:
	var minusc := b.text != b.text.to_upper()
	var era := 0
	if b.has_meta("tema_aba_min"):
		era = int(b.get_meta("tema_aba_min"))
	if minusc == (era > 0):
		return
	var tam := b.get_theme_font_size("font_size")
	if minusc:
		b.add_theme_font_override("font", fonte_corpo(700))
		if tam == FS_ABA:
			b.add_theme_font_size_override("font_size", FS_CORPO)
		b.set_meta("tema_aba_min", 2 if tam == FS_ABA else 1)
	else:
		b.add_theme_font_override("font", nivel("aba")[0])
		if era == 2 and tam == FS_CORPO:
			b.add_theme_font_size_override("font_size", FS_ABA)
		b.set_meta("tema_aba_min", 0)

## mostra a aba como selecionada ou não (só o visual)
static func marcar_aba(b: Button, sel: bool) -> void:
	_fonte_aba(b)
	var v: bool = b.get_meta("tema_aba_v", false)
	b.set_meta("tema_aba_sel", sel)
	var nrm := caixa_aba("selecionada" if sel else "normal", v)
	b.add_theme_stylebox_override("normal", nrm)
	b.add_theme_stylebox_override("hover", nrm if (sel or _no_celular()) else caixa_aba("hover", v))
	b.add_theme_stylebox_override("pressed", caixa_aba("pressionada", v))
	b.add_theme_stylebox_override("hover_pressed", caixa_aba("pressionada", v))
	b.add_theme_stylebox_override("disabled", caixa_aba("normal", v))
	b.add_theme_stylebox_override("focus", caixa_marca(VERDE_CLARO))
	var c := TEXTO if sel else TEXTO_2
	for k in ["font_color", "font_hover_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_focus_color"]:
		b.add_theme_color_override(k, c)
	var cs := VERDE_CLARO.lightened(0.3) if sel else TEXTO
	for k in ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(k, cs)
	b.add_theme_color_override("icon_normal_color", VERDE_CLARO.lightened(0.2) if sel else TEXTO_2)
	b.add_theme_color_override("font_disabled_color", Color(TEXTO_3, 0.6))
	b.add_theme_color_override("icon_disabled_color", Color(TEXTO_3, 0.5))

## fileira (ou coluna) de abas; cb recebe o índice tocado (a aba tocada já fica marcada)
static func barra_abas(parent: Node, textos: Array, sel: int, cb: Callable, icones: Array = [], vertical := false) -> BoxContainer:
	var bx: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	bx.add_theme_constant_override("separation", 6 if vertical else 4)
	if parent:
		parent.add_child(bx)
	for i in textos.size():
		var ic: String = String(icones[i]) if i < icones.size() else ""
		var b := aba(bx, String(textos[i]), Callable(), ic, vertical)
		marcar_aba(b, i == sel)
		var k := i
		b.pressed.connect(func():
			for c in bx.get_children():
				if c is Button:
					marcar_aba(c, c.get_index() == k)
			if cb.is_valid():
				cb.call(k))
	return bx

## cabeçalho de tela: faixa de cima com o botão de voltar (ou fechar, à direita), o título e um lugar à direita
## para moedas e botões. Devolve {raiz, titulo (Label), voltar (Button), direita (HBoxContainer)}
static func cabecalho(parent: Control, titulo: String, cb_voltar := Callable(), fechar := false, som := "fechar") -> Dictionary:
	var raiz := Control.new()
	raiz.name = "Cabecalho"
	raiz.set_anchors_preset(Control.PRESET_TOP_WIDE)
	raiz.offset_bottom = ALT_CABECALHO
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(raiz)
	var fundo := Panel.new()
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fundo.add_theme_stylebox_override("panel", caixa_cabecalho())
	raiz.add_child(fundo)
	var linha := HBoxContainer.new()
	linha.set_anchors_preset(Control.PRESET_FULL_RECT)
	linha.add_theme_constant_override("separation", 0)
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(linha)
	var bloco := PanelContainer.new()
	bloco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloco.add_theme_stylebox_override("panel", caixa_cabecalho_titulo())
	linha.add_child(bloco)
	var mc := MarginContainer.new()
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloco.add_child(mc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", ESP_4)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_child(hb)
	var voltar: Button = null
	if cb_voltar.is_valid() and not fechar:
		voltar = botao_icone(hb, "back", cb_voltar, som, 52.0)
		voltar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tl := rotulo(hb, "", "titulo_tela", TEXTO)
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tl.size_flags_vertical = Control.SIZE_FILL
	tl.text = titulo
	var esp := Control.new()
	esp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	esp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_child(esp)
	var dir := HBoxContainer.new()
	dir.add_theme_constant_override("separation", ESP_3)
	dir.alignment = BoxContainer.ALIGNMENT_END
	dir.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_child(dir)
	var mdir := Control.new()
	mdir.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_child(mdir)
	if cb_voltar.is_valid() and fechar:
		voltar = botao_icone(dir, "close", cb_voltar, som, 52.0)
		voltar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# margens seguras (entalhe da câmera): o bloco do título começa na borda e o conteúdo depois do recuo
	var ajusta := func():
		var i := recuos_seguros(raiz)
		mc.add_theme_constant_override("margin_left", int(i.x + MARGEM_TELA))
		mc.add_theme_constant_override("margin_top", 6)
		mc.add_theme_constant_override("margin_bottom", 6)
		mdir.custom_minimum_size.x = i.z + MARGEM_TELA
	ajusta.call()
	raiz.resized.connect(ajusta)
	dir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return {"raiz": raiz, "titulo": tl, "voltar": voltar, "direita": dir}

## card de item (Button): foto, nome e a cor da raridade; estado com estado_card. Filhos: "Img" (TextureRect),
## "Nome" (Label), "Selo" (selo do estado). tam: tamanho do card
static func card(parent: Node, nome: String, raridade: Variant = "comum", img: Texture2D = null, cb := Callable(),
		tam := Vector2(150, 184), som := "toque") -> Button:
	var c := Button.new()
	c.text = ""
	c.focus_mode = Control.FOCUS_NONE
	c.custom_minimum_size = tam
	c.size = tam
	c.set_meta("tema_rar", raridade)
	var im := TextureRect.new()
	im.name = "Img"
	im.texture = img
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	im.set_anchors_preset(Control.PRESET_FULL_RECT)
	im.offset_left = 10
	im.offset_top = 10
	im.offset_right = -10
	im.offset_bottom = -44
	c.add_child(im)
	var nl := rotulo(c, "", "nome_card", TEXTO)
	nl.name = "Nome"
	nl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	nl.offset_left = 10
	nl.offset_right = -10
	nl.offset_top = -40
	nl.offset_bottom = -6
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nl.text = nome
	var selo := Control.new()
	selo.name = "Selo"
	selo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selo.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(selo)
	estado_card(c, "normal")
	animar_toque(c)
	DZUI.com_som(c, som)
	if cb.is_valid():
		c.pressed.connect(cb)
	if parent:
		parent.add_child(c)
	return c

## estado do card: "normal", "selecionado", "equipado", "bloqueado", "desabilitado" (só o visual; "desabilitado"
## também desliga o toque)
static func estado_card(c: Button, estado: String) -> void:
	var rar: Variant = c.get_meta("tema_rar", "comum")
	c.set_meta("tema_estado", estado)
	# "equipado" = o normal com o selo; o selo ligado por aqui sai quando o estado muda (o de selo_equipado fica)
	var eq := estado == "equipado"
	if eq:
		estado = "normal"
		if c.get_node_or_null("SeloEquipado") == null:
			_selo_equipado(c, true)
			c.set_meta("tema_selo_estado", true)
	elif c.has_meta("tema_selo_estado"):
		c.remove_meta("tema_selo_estado")
		_selo_equipado(c, false)
	var nrm := caixa_card(estado, rar, {"cantoneira": 0.0} if estado == "selecionado" else {})
	c.add_theme_stylebox_override("normal", nrm)
	c.add_theme_stylebox_override("hover", nrm if (_no_celular() or estado != "normal") else caixa_card("hover", rar))
	var prs := caixa_card("pressionado", rar) if estado == "normal" else nrm
	c.add_theme_stylebox_override("pressed", prs)
	c.add_theme_stylebox_override("hover_pressed", prs)
	c.add_theme_stylebox_override("disabled", caixa_card("desabilitado", rar))
	c.add_theme_stylebox_override("focus", caixa_marca(VERDE_CLARO, {"chanfros": [12, 0, 12, 0]}))
	c.disabled = estado == "desabilitado"
	var im := c.get_node_or_null("Img") as CanvasItem
	var nl := c.get_node_or_null("Nome") as Label
	if im:
		match estado:
			"bloqueado":
				im.modulate = Color(0.5, 0.52, 0.53, 0.85)
			"desabilitado":
				im.modulate = Color(0.45, 0.45, 0.45, 0.6)
			_:
				im.modulate = Color.WHITE
	if nl:
		nl.add_theme_color_override("font_color", TEXTO_3 if estado == "desabilitado" else (TEXTO_2 if estado == "bloqueado" else TEXTO))
	var selo := c.get_node_or_null("Selo") as Control
	if selo == null:
		return
	for k in selo.get_children():
		k.queue_free()
	match estado:
		"bloqueado":
			var ic2 := TextureRect.new()
			ic2.texture = icone_tex("lock")
			ic2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic2.modulate = Color(TEXTO_2, 0.9)
			ic2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			selo.add_child(ic2)
			ic2.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			ic2.offset_left = -30
			ic2.offset_right = -10
			ic2.offset_top = 10
			ic2.offset_bottom = 30
		"selecionado":
			marca_selecao(selo, VERDE_CLARO, true, 7.0, [12, 0, 12, 0])

## selo de equipado: etiqueta verde clara com o check escuro (28x24), no canto de cima à direita de qualquer Control
## (card do TEMA, painel com caixa_card...). Independe do estado: dá para ter "selecionado" e equipado juntos.
## Devolve o selo (null ao desligar)
static func selo_equipado(c: Control, on := true) -> Control:
	if c == null:
		return null
	if c.has_meta("tema_selo_estado"):
		c.remove_meta("tema_selo_estado")
	return _selo_equipado(c, on)

static func _selo_equipado(c: Control, on: bool) -> Control:
	var velho := c.get_node_or_null("SeloEquipado") as Control
	if not on:
		if velho:
			c.remove_child(velho)
			velho.queue_free()
		return null
	if velho:
		return velho
	var p := Panel.new()
	p.name = "SeloEquipado"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", caixa_tag(VERDE_CLARO, {"chanfros": [0, 0, 0, 6], "margens": [0, 0]}))
	p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p.offset_left = -29
	p.offset_right = -1
	p.offset_top = 1
	p.offset_bottom = 25
	var ic := TextureRect.new()
	ic.texture = icone_tex("check")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.modulate = TINTA
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 4
	ic.offset_right = -4
	ic.offset_top = 2
	ic.offset_bottom = -2
	p.add_child(ic)
	c.add_child(p)
	return p

## etiqueta pequena de texto (raridade, NOVO, tempo restante) dentro de parent
static func tag(parent: Node, texto: String, cor := OLIVA, cor_texto := TEXTO) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# texto claro: fundo mais escuro (contraste de pelo menos 4,5:1 com letra pequena)
	p.add_theme_stylebox_override("panel", caixa_tag(cor if cor_texto.get_luminance() < 0.5 else cor.darkened(0.45)))
	var l := rotulo(p, "", "mini", cor_texto)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if parent:
		parent.add_child(p)
	l.text = texto
	return p

## pílula de moeda: ícone (textura da moeda), valor e o "+" âmbar (só com cb_mais; tocar em qualquer parte chama).
## Devolve {raiz (Button), valor (Label), mais (Control ou null)}
static func chip_moeda(parent: Node, icone: Texture2D, valor: String, cb_mais := Callable(), larg := 170.0, som := "abrir") -> Dictionary:
	var b := Button.new()
	b.text = ""
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(larg, ALT_CHIP)
	var sb := caixa_chip()
	if not cb_mais.is_valid():
		sb = caixa_chip({"content_margin_right": 14.0})
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(k, sb if k != "focus" else caixa_marca(AMBAR_CLARO))
	var ic := TextureRect.new()
	ic.texture = icone
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.set_anchors_preset(Control.PRESET_CENTER_LEFT)    # moeda de 32 px, centrada na altura, a 8 px da borda
	ic.offset_left = 8
	ic.offset_right = 40
	ic.offset_top = -16
	ic.offset_bottom = 16
	b.add_child(ic)
	var vl := rotulo(b, "", "numero", TEXTO)
	vl.set_anchors_preset(Control.PRESET_FULL_RECT)
	vl.offset_left = 46
	vl.offset_right = -46 if cb_mais.is_valid() else -12
	vl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vl.clip_text = true
	vl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vl.text = valor
	var mais: Control = null
	if cb_mais.is_valid():
		var mp := Panel.new()
		mp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mp.add_theme_stylebox_override("panel", caixa_botao("principal", "normal", {"chanfros": [6, 0, 6, 0],
			"sombra": 0.0, "hachura": 0.0, "riscos": 0, "filete_brilho": 2.0, "margens": [0, 0]}))
		mp.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		mp.offset_left = -40
		mp.offset_right = -8
		mp.offset_top = -16
		mp.offset_bottom = 16
		b.add_child(mp)
		var pi := TextureRect.new()
		pi.texture = icone_tex("plus")
		pi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pi.modulate = TINTA
		pi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pi.set_anchors_preset(Control.PRESET_FULL_RECT)
		pi.offset_left = 4
		pi.offset_top = 4
		pi.offset_right = -4
		pi.offset_bottom = -4
		mp.add_child(pi)
		mais = mp
		DZUI.com_som(b, som)
		b.pressed.connect(cb_mais)
		animar_toque(b)
	else:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent:
		parent.add_child(b)
	return {"raiz": b, "valor": vl, "mais": mais}

## bolinha de aviso presa num canto de parent (1 = em cima à direita, 0 = em cima à esquerda); comece com o texto
## ou use badge_valor. Fica escondida com texto vazio
static func badge(parent: Control, texto := "", canto := 1, cor := VERMELHO) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "Badge"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", caixa_badge(cor))
	p.custom_minimum_size = Vector2(24, 24)
	var l := rotulo(p, "", "mini", Color.WHITE)
	l.name = "N"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", fonte_corpo(800))
	l.add_theme_font_size_override("font_size", 14)
	if canto == 0:
		p.set_anchors_preset(Control.PRESET_TOP_LEFT)
		p.grow_horizontal = Control.GROW_DIRECTION_END
		p.offset_left = -9
		p.offset_right = -9
		p.offset_top = -9
	else:
		p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		p.offset_right = 9
		p.offset_left = 9
		p.offset_top = -9
	p.resized.connect(func(): p.pivot_offset = p.size * 0.5)
	if parent:
		parent.add_child(p)
	l.text = texto
	p.visible = texto != ""
	return p

## número na bolinha (0 = esconde; passa de "maximo" = "maximo+")
static func badge_valor(b: Control, n: int, maximo := 99) -> void:
	if b == null:
		return
	b.visible = n > 0
	var l := b.get_node_or_null("N") as Label
	if l:
		l.text = (str(maximo) + "+") if n > maximo else str(n)

## janela por cima de tudo (véu escuro + caixa centralizada que entra deslizando). Devolve {layer, caixa,
## titulo, corpo (VBox), botoes (HBox), fechar (Callable: sai animando e apaga)}
static func janela(host: Node, titulo: String, larg := 600.0, alerta := false) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 30
	host.add_child(layer)
	var veu := ColorRect.new()
	veu.color = VEU
	veu.set_anchors_preset(Control.PRESET_FULL_RECT)
	veu.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(veu)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veu.add_child(cc)
	var cx := PanelContainer.new()
	cx.add_theme_stylebox_override("panel", caixa_janela(alerta))
	cx.custom_minimum_size = Vector2(minf(larg, area_util(host).size.x), 0)
	cc.add_child(cx)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", ESP_4)
	cx.add_child(vb)
	var tl := rotulo(vb, "", "titulo_secao", TEXTO)
	tl.add_theme_font_size_override("font_size", 30)
	tl.text = titulo
	var corpo := VBoxContainer.new()
	corpo.add_theme_constant_override("separation", ESP_3)
	vb.add_child(corpo)
	var sep := Control.new()
	sep.custom_minimum_size.y = 2
	vb.add_child(sep)
	var bts := HBoxContainer.new()
	bts.add_theme_constant_override("separation", ESP_4)
	bts.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(bts)
	var fechar := func():
		if is_instance_valid(layer) and not layer.is_queued_for_deletion() and not layer.has_meta("fechando"):
			layer.set_meta("fechando", true)
			# some animando; os botões já não respondem (um toque duplo no OK não roda o callback duas vezes)
			cx.propagate_call("set_mouse_filter", [Control.MOUSE_FILTER_IGNORE])
			sair(cx, func(): layer.queue_free(), Vector2(0, 8))
			var tv := veu.create_tween()
			tv.tween_property(veu, "modulate:a", 0.0, T_SAI)
	veu.modulate.a = 0.0
	var tw := veu.create_tween()
	tw.tween_property(veu, "modulate:a", 1.0, T_ENTRA)
	entrar(cx, Vector2.ZERO, T_ENTRA + 0.04)
	return {"layer": layer, "caixa": cx, "titulo": tl, "corpo": corpo, "botoes": bts, "fechar": fechar}

## janela de confirmação pronta (textos já traduzidos): CANCELAR (secundário) e CONFIRMAR (âmbar)
static func confirmar(host: Node, titulo: String, texto: String, rotulo_ok: String, cb_ok: Callable,
		rotulo_cancelar: String, cb_cancelar := Callable(), alerta := false) -> Dictionary:
	var j := janela(host, titulo, 600.0, alerta)
	var l := rotulo(j.corpo, "", "corpo", TEXTO_2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 520
	l.text = texto
	var fechar: Callable = j.fechar
	if rotulo_cancelar != "":
		var bc := botao(j.botoes, rotulo_cancelar, func():
			fechar.call()
			if cb_cancelar.is_valid():
				cb_cancelar.call(), "secundario", "", "fechar")
		bc.custom_minimum_size.x = 180
	var bo := botao(j.botoes, rotulo_ok, func():
		fechar.call()
		if cb_ok.is_valid():
			cb_ok.call(), "perigo_cheio" if alerta else "principal", "", "confirmar")
	bo.custom_minimum_size = Vector2(220, ALT_BOTAO + 4)
	bo.add_theme_font_size_override("font_size", 26)
	j["ok"] = bo
	return j

## campo de texto (LineEdit) com o visual novo
static func estilizar_campo(le: LineEdit) -> void:
	le.add_theme_stylebox_override("normal", caixa_campo("normal"))
	le.add_theme_stylebox_override("focus", caixa_campo("focus"))
	le.add_theme_stylebox_override("read_only", caixa_campo("read_only"))
	aplicar_nivel(le, "corpo_medio")
	le.add_theme_color_override("font_color", TEXTO)
	le.add_theme_color_override("font_placeholder_color", TEXTO_3)
	le.add_theme_color_override("font_uneditable_color", TEXTO_3)
	le.add_theme_color_override("caret_color", VERDE_CLARO)
	le.add_theme_color_override("selection_color", Color(VERDE_CLARO, 0.32))
	le.custom_minimum_size.y = maxf(le.custom_minimum_size.y, TOQUE_MIN)

## barra de progresso (ProgressBar) com o visual novo
static func estilizar_barra(pb: ProgressBar, cor := VERDE_CLARO) -> void:
	pb.show_percentage = false
	pb.add_theme_stylebox_override("background", caixa_barra_fundo())
	pb.add_theme_stylebox_override("fill", caixa_barra_cheia(cor))

static func barra(parent: Node, valor: float, maximo: float, cor := VERDE_CLARO, alt := 10.0) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = maxf(0.0001, maximo)
	pb.value = valor
	pb.custom_minimum_size.y = alt
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	estilizar_barra(pb, cor)
	if parent:
		parent.add_child(pb)
	return pb

## Theme da Godot com o visual novo (Button, Label, LineEdit, ProgressBar, PanelContainer, Panel e barras de
## rolagem): root.theme = TEMA.tema() veste tudo que estiver embaixo (os overrides de cada controle continuam valendo)
static func tema() -> Theme:
	if _tema:
		return _tema
	var t := Theme.new()
	t.default_font = fonte_corpo(400)
	t.default_font_size = FS_CORPO
	t.set_color("font_color", "Label", TEXTO)
	var nrm := caixa_botao("secundario", "normal")
	t.set_stylebox("normal", "Button", nrm)
	t.set_stylebox("hover", "Button", nrm if _no_celular() else caixa_botao("secundario", "hover"))
	t.set_stylebox("pressed", "Button", caixa_botao("secundario", "pressed"))
	# sem "hover_pressed" (nem *_mirrored) no tema: apertado com o ponteiro em cima o Button cai no "pressed", que o
	# DZUI.hit anula; os botões do TEMA põem o seu "hover_pressed" como override (estilizar_botao, aba, card...)
	t.set_stylebox("disabled", "Button", caixa_botao("secundario", "disabled"))
	t.set_stylebox("focus", "Button", caixa_botao("secundario", "focus"))
	t.set_font("font", "Button", fonte_titulo(1))
	t.set_font_size("font_size", "Button", FS_BOTAO)
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(k, "Button", TEXTO)
	t.set_color("font_pressed_color", "Button", VERDE_CLARO.lightened(0.25))
	t.set_color("font_disabled_color", "Button", TEXTO_3)
	t.set_stylebox("normal", "LineEdit", caixa_campo("normal"))
	t.set_stylebox("focus", "LineEdit", caixa_campo("focus"))
	t.set_stylebox("read_only", "LineEdit", caixa_campo("read_only"))
	t.set_color("font_color", "LineEdit", TEXTO)
	t.set_color("font_placeholder_color", "LineEdit", TEXTO_3)
	t.set_color("caret_color", "LineEdit", VERDE_CLARO)
	t.set_color("selection_color", "LineEdit", Color(VERDE_CLARO, 0.32))
	t.set_stylebox("background", "ProgressBar", caixa_barra_fundo())
	t.set_stylebox("fill", "ProgressBar", caixa_barra_cheia(VERDE_CLARO))
	t.set_stylebox("panel", "PanelContainer", caixa_painel())
	t.set_stylebox("panel", "Panel", caixa_painel())
	for sc in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sc, caixa_rolagem("trilho"))
		t.set_stylebox("scroll_focus", sc, caixa_rolagem("trilho"))
		t.set_stylebox("grabber", sc, caixa_rolagem("pegador"))
		t.set_stylebox("grabber_highlight", sc, caixa_rolagem("pegador_luz"))
		t.set_stylebox("grabber_pressed", sc, caixa_rolagem("pegador_apertado"))
	_tema = t
	return t

# =====================================================================================================
# ANIMAÇÕES (tudo com create_tween; parado não gasta nada)
# =====================================================================================================
## toque: o botão (ou "alvo", o painel que é o visual de um DZUI.hit) encolhe um pouco e brilha rápido; volta ao
## soltar ou quando o aperto é cancelado (lista que começou a rolar). Não usa gui_input (as listas continuam rolando)
static func animar_toque(b: BaseButton, alvo: CanvasItem = null) -> void:
	if b != null and alvo != null:
		_hit_sem_caixa(b)
	if b == null or b.has_meta("tema_toque"):
		return
	b.set_meta("tema_toque", true)
	var v: CanvasItem = alvo if alvo else b
	b.button_down.connect(func(): _toque(b, v, true))
	b.button_up.connect(func(): _toque(b, v, false))
	b.draw.connect(func():
		if b.get_meta("tema_baixo", false) and not b.toggle_mode:
			var dm := b.get_draw_mode()
			if dm != BaseButton.DRAW_PRESSED and dm != BaseButton.DRAW_HOVER_PRESSED:
				_toque(b, v, false))

static func _toque(b: BaseButton, v: CanvasItem, baixo: bool) -> void:
	if not is_instance_valid(v) or not v.is_inside_tree():
		return
	if v.has_meta("tema_tw"):
		var tw0: Variant = v.get_meta("tema_tw")
		if tw0 is Tween and (tw0 as Tween).is_valid():
			(tw0 as Tween).kill()
	if v is Control:
		(v as Control).pivot_offset = (v as Control).size * 0.5
	var tw := v.create_tween()
	v.set_meta("tema_tw", tw)
	if baixo:
		b.set_meta("tema_baixo", true)
		var m0: Color = v.get_meta("tema_m0", v.self_modulate)
		v.set_meta("tema_m0", m0)
		v.self_modulate = Color(m0.r * 1.2, m0.g * 1.2, m0.b * 1.2, m0.a)
		tw.set_parallel(true)
		tw.tween_property(v, "scale", Vector2.ONE * ESCALA_TOQUE, T_TOQUE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(v, "self_modulate", m0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(func(): if is_instance_valid(v): v.remove_meta("tema_m0"))
	else:
		b.set_meta("tema_baixo", false)
		if v.has_meta("tema_m0"):
			tw.set_parallel(true)
			tw.tween_property(v, "self_modulate", v.get_meta("tema_m0"), 0.08)
		tw.tween_property(v, "scale", Vector2.ONE, T_SOLTA).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if v.has_meta("tema_m0"):
			tw.chain().tween_callback(func(): if is_instance_valid(v): v.remove_meta("tema_m0"))

## botão invisível (flat, como o do DZUI.hit) que só dá o toque de um painel: nenhum tema desenha caixa nele, nem a de
## "hover_pressed" (que o DZUI.hit não anula)
static func _hit_sem_caixa(b: BaseButton) -> void:
	if not (b is Button) or not (b as Button).flat:
		return
	var e := StyleBoxEmpty.new()
	for k in ["hover_pressed", "hover_pressed_mirrored"]:
		if not b.has_theme_stylebox_override(k):
			b.add_theme_stylebox_override(k, e)

## botões feitos com DZUI.hit por cima de um Panel: troca a caixa do painel enquanto aperta e anima o toque, sem
## mexer na ação. normal/apertado: as caixas (ex.: TEMA.caixa_botao("secundario", "normal"/"pressed"))
static func estados_hit(hit: BaseButton, painel: Control, normal: StyleBox, apertado: StyleBox, nome := "panel") -> void:
	painel.add_theme_stylebox_override(nome, normal)
	hit.button_down.connect(func(): painel.add_theme_stylebox_override(nome, apertado))
	hit.button_up.connect(func(): painel.add_theme_stylebox_override(nome, normal))
	hit.draw.connect(func():
		if hit.toggle_mode:
			return
		var dm := hit.get_draw_mode()
		if dm != BaseButton.DRAW_PRESSED and dm != BaseButton.DRAW_HOVER_PRESSED and painel.get_theme_stylebox(nome) == apertado:
			painel.add_theme_stylebox_override(nome, normal))
	animar_toque(hit, painel)

## entrada de tela ou painel: aparece deslizando "desloc" (rápido). CanvasLayer: anda o offset da camada e
## clareia os filhos; Control fora de contêiner: anda a posição; dentro de contêiner: só aparece.
## Chame com o nó já na árvore e no lugar.
static func entrar(no: Object, desloc := Vector2(0, 14), dur := T_ENTRA, atraso := 0.0) -> Tween:
	if no is CanvasLayer:
		var cl := no as CanvasLayer
		var tw := cl.create_tween().set_parallel(true)
		var alvo := cl.offset
		cl.offset = alvo + desloc
		tw.tween_property(cl, "offset", alvo, dur).set_delay(atraso).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		for c in cl.get_children():
			if c is CanvasItem:
				(c as CanvasItem).modulate.a = 0.0
				tw.tween_property(c, "modulate:a", 1.0, dur * 0.85).set_delay(atraso)
		return tw
	if not (no is CanvasItem):
		return null
	var ci := no as CanvasItem
	ci.modulate.a = 0.0
	var t2 := ci.create_tween().set_parallel(true)
	t2.tween_property(ci, "modulate:a", 1.0, dur * 0.85).set_delay(atraso).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if ci is Control and (ci.get_parent() is Container or desloc == Vector2.ZERO):
		var c3 := ci as Control
		t2.tween_method(func(t: float):
			if is_instance_valid(c3):
				c3.pivot_offset = c3.size * 0.5
				c3.scale = Vector2.ONE * lerpf(0.965, 1.0, Tween.interpolate_value(0.0, 1.0, t, 1.0, Tween.TRANS_CUBIC, Tween.EASE_OUT) as float),
			0.0, 1.0, dur).set_delay(atraso)
	elif ci is Control:
		_deslizar(t2, ci as Control, desloc, Vector2.ZERO, dur, atraso, Tween.EASE_OUT)
	return t2

## anda o controle de "de" até "ate" (deslocamentos em relação ao lugar dele) somando só a diferença a cada passo:
## se o controle mudar de tamanho ou de âncora no meio, ele termina no lugar certo
static func _deslizar(tw: Tween, c: Control, de: Vector2, ate: Vector2, dur: float, atraso: float, curva: int) -> void:
	c.position += de
	c.set_meta("tema_desl", de)
	tw.tween_method(func(t: float):
		if not is_instance_valid(c):
			return
		var k := Tween.interpolate_value(0.0, 1.0, t, 1.0, Tween.TRANS_CUBIC, curva) as float
		var novo := de.lerp(ate, k)
		var velho: Vector2 = c.get_meta("tema_desl", de)
		c.position += novo - velho
		c.set_meta("tema_desl", novo), 0.0, 1.0, dur).set_delay(atraso)

## entrada em cascata (cards de uma grade, botões de uma lista): cada um um pouco depois do outro
static func entrar_lista(nos: Array, passo := 0.03, desloc := Vector2(0, 10), max_atraso := 0.3) -> void:
	for i in nos.size():
		if nos[i] is CanvasItem:
			entrar(nos[i], desloc, T_ENTRA, minf(max_atraso, passo * float(i)))

## saída: some deslizando e depois chama cb (sem cb: o nó é apagado)
static func sair(no: Object, cb := Callable(), desloc := Vector2(0, 10), dur := T_SAI) -> Tween:
	var tw: Tween = null
	if no is CanvasLayer:
		var cl := no as CanvasLayer
		tw = cl.create_tween().set_parallel(true)
		tw.tween_property(cl, "offset", cl.offset + desloc, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		for c in cl.get_children():
			if c is CanvasItem:
				tw.tween_property(c, "modulate:a", 0.0, dur)
	elif no is CanvasItem:
		var ci := no as CanvasItem
		tw = ci.create_tween().set_parallel(true)
		tw.tween_property(ci, "modulate:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if ci is Control and not (ci.get_parent() is Container) and desloc != Vector2.ZERO:
			_deslizar(tw, ci as Control, Vector2.ZERO, desloc, dur, 0.0, Tween.EASE_IN)
	else:
		if cb.is_valid():
			cb.call()
		return null
	var n: Node = no as Node
	tw.chain().tween_callback(func():
		if cb.is_valid():
			cb.call()
		elif is_instance_valid(n):
			n.queue_free())
	return tw

## pulso suave e contínuo (item selecionado, aviso): tipo "brilho" (clareia), "escala" (cresce um pouco),
## "alfa" (respira), "nada" (não pulsa). Devolve o Tween (kill() para parar); some sozinho com o nó
static func pulso(no: CanvasItem, tipo := "brilho", forca := 0.18, periodo := 1.5) -> Tween:
	if no == null or tipo == "nada":
		return null
	if no.has_meta("tema_pulso"):
		var tw0: Variant = no.get_meta("tema_pulso")
		if tw0 is Tween and (tw0 as Tween).is_valid():
			(tw0 as Tween).kill()
	var tw := no.create_tween().set_loops()
	no.set_meta("tema_pulso", tw)
	var meio := periodo * 0.5
	match tipo:
		"escala":
			if no is Control:
				(no as Control).pivot_offset = (no as Control).size * 0.5
			tw.tween_property(no, "scale", Vector2.ONE * (1.0 + forca * 0.25), meio).set_trans(Tween.TRANS_SINE)
			tw.tween_property(no, "scale", Vector2.ONE, meio).set_trans(Tween.TRANS_SINE)
		"alfa":
			tw.tween_property(no, "modulate:a", 1.0 - forca * 2.0, meio).set_trans(Tween.TRANS_SINE)
			tw.tween_property(no, "modulate:a", 1.0, meio).set_trans(Tween.TRANS_SINE)
		_:
			var k := 1.0 + forca
			tw.tween_property(no, "self_modulate", Color(k, k, k, 1.0), meio).set_trans(Tween.TRANS_SINE)
			tw.tween_property(no, "self_modulate", Color.WHITE, meio).set_trans(Tween.TRANS_SINE)
	return tw

## indicador de seleção solto (só as cantoneiras, respirando) por cima de um controle; apague quando desmarcar
static func marca_selecao(alvo: Control, cor := VERDE_CLARO, pulsar := true, dist := 4.0, chanfros: Array = []) -> Panel:
	var p := Panel.new()
	p.name = "MarcaSelecao"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	var ex := {}
	if dist != 4.0:
		ex["cantoneira_dist"] = dist
	if not chanfros.is_empty():
		ex["chanfros"] = chanfros         # os do alvo: as cantoneiras seguem o corte
	p.add_theme_stylebox_override("panel", caixa_marca(cor, ex))
	alvo.add_child(p)
	if pulsar:
		pulso(p, "alfa", 0.22, 1.4)
	return p

const SHADER_BRILHO := "shader_type canvas_item;
render_mode blend_add, unshaded;
uniform float pos = -1.0;
uniform float larg = 0.12;
uniform float forca = 0.45;
uniform float incl = 0.5;
uniform vec4 chanfro = vec4(0.0);
uniform vec2 tam = vec2(100.0, 50.0);
void fragment() {
	vec2 p = UV * tam;
	float m = clamp((p.x + p.y - chanfro.x) * 0.7, 0.0, 1.0) * clamp((tam.x - p.x + p.y - chanfro.y) * 0.7, 0.0, 1.0)
		* clamp((tam.x - p.x + tam.y - p.y - chanfro.z) * 0.7, 0.0, 1.0)
		* clamp((p.x + tam.y - p.y - chanfro.w) * 0.7, 0.0, 1.0);
	float x = (p.x + (tam.y - p.y) * incl) / tam.x;
	float d = abs(x - pos) / larg;
	float b = clamp(1.0 - d, 0.0, 1.0);
	b = b * b * (3.0 - 2.0 * b);
	COLOR = vec4(1.0, 0.96, 0.84, b * forca * m);
}
"

## brilho que corre pelo botão principal de tempos em tempos (faixa inclinada; um ColorRect com shader simples que
## só fica visível enquanto passa). chanfros: [te, td, bd, be] da caixa do botão (o padrão é o do botão principal)
static func brilho_corrida(b: Control, intervalo := 4.5, chanfros := [14.0, 0.0, 14.0, 0.0], forca := 0.42) -> ColorRect:
	if _sh_brilho == null:
		_sh_brilho = Shader.new()
		_sh_brilho.code = SHADER_BRILHO
	var cr := ColorRect.new()
	cr.name = "BrilhoCorrida"
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = _sh_brilho
	mat.set_shader_parameter("chanfro", Vector4(float(chanfros[0]), float(chanfros[1]), float(chanfros[2]), float(chanfros[3])))
	mat.set_shader_parameter("forca", forca)
	mat.set_shader_parameter("pos", -1.0)
	cr.material = mat
	b.add_child(cr)
	var ajusta := func(): mat.set_shader_parameter("tam", cr.size)
	cr.resized.connect(ajusta)
	ajusta.call()
	# primeiro quadro visível (o shader é montado junto com a tela, sem engasgo depois); depois só quando passa
	var tw := cr.create_tween().set_loops()
	tw.tween_interval(0.05)
	tw.tween_callback(func(): cr.visible = false)
	tw.tween_interval(intervalo * 0.5)
	tw.tween_callback(func():
		mat.set_shader_parameter("pos", -0.35)
		cr.visible = true)
	tw.tween_property(mat, "shader_parameter/pos", 1.35, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): cr.visible = false)
	tw.tween_interval(intervalo * 0.5)
	return cr

# =====================================================================================================
# TELA (16:9 até 21:9, área segura do celular)
# =====================================================================================================
static func _vp_rect(no: Node) -> Rect2:
	if no is CanvasItem and (no as CanvasItem).is_inside_tree():
		return (no as CanvasItem).get_viewport_rect()
	if no != null and no.is_inside_tree():
		return no.get_viewport().get_visible_rect()
	var t := Game.tree()
	return t.root.get_visible_rect() if t and t.root else Rect2(0, 0, 1280, 720)

## recuos da área segura (entalhe da câmera, cantos arredondados), em unidades do canvas: Vector4(esq, cima, dir,
## baixo). simetrico: os dois lados com o maior recuo (o celular pode virar de lado sem refazer a tela).
## No computador: zero (teste: --recuo=48 simula um entalhe dos dois lados; --recuo=64,0 só do lado esquerdo)
static func recuos_seguros(no: Node = null, simetrico := true) -> Vector4:
	if _recuo_teste < -1.0:
		_recuo_teste = -1.0
		for a in Game.args():
			if String(a).begins_with("--recuo="):
				var p: PackedStringArray = String(a).substr(8).split(",")
				_recuo_teste = maxf(0.0, float(p[0]))
				if p.size() > 1:
					_recuo_sim = Vector4(_recuo_teste, 0, maxf(0.0, float(p[1])), 0)
	if _recuo_sim.x >= 0.0:
		if simetrico:
			var m := maxf(_recuo_sim.x, _recuo_sim.z)
			return Vector4(m, _recuo_sim.y, m, _recuo_sim.w)
		return _recuo_sim
	if _recuo_teste >= 0.0:
		return Vector4(_recuo_teste, 0, _recuo_teste, 0)
	if not _no_celular():
		return Vector4.ZERO
	var tela := DisplayServer.window_get_size()
	var seg := DisplayServer.get_display_safe_area()
	if tela.x <= 0 or seg.size.x <= 0:
		return Vector4.ZERO
	var k := _vp_rect(no).size.x / float(tela.x)
	var l := maxf(0.0, float(seg.position.x)) * k
	var t := maxf(0.0, float(seg.position.y)) * k
	var r := maxf(0.0, float(tela.x - seg.end.x)) * k
	var b := maxf(0.0, float(tela.y - seg.end.y)) * k
	if simetrico:
		var m := maxf(l, r)
		l = m
		r = m
	return Vector4(l, t, r, b)

## teste: simula o recorte da câmera (esq, cima, dir, baixo; unidades do canvas), como o celular virando de lado;
## Vector4(-1, 0, -1, 0) desliga
static func simular_recuo(v: Vector4) -> void:
	_recuo_sim = v

## retângulos do recorte da câmera (furo ou entalhe) em unidades do canvas, na rotação de agora: o saguão desvia só do
## que fica na altura deles. No computador: nenhum (teste: --recorte=x,y,larg,alt no canvas, vários separados por ";",
## ou simular_recortes)
static func recortes(no: Node = null) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _recortes_on < 0:
		_recortes_on = 0
		for a in Game.args():
			if String(a).begins_with("--recorte="):
				_recortes_on = 1
				for parte in String(a).substr(10).split(";", false):
					var p: PackedStringArray = parte.split(",")
					if p.size() >= 4:
						_recortes_sim.append(Rect2(float(p[0]), float(p[1]), float(p[2]), float(p[3])))
	if _recortes_on == 1:
		for r in _recortes_sim:
			out.append(r)
		return out
	if _recuo_sim.x >= 0.0 or _recuo_teste >= 0.0 or not _no_celular():
		return out
	var tela := DisplayServer.window_get_size()
	if tela.x <= 0:
		return out
	var k := _vp_rect(no).size.x / float(tela.x)
	for r in DisplayServer.get_display_cutouts():
		var q := Rect2(r)
		if q.size.x > 0.0 and q.size.y > 0.0:
			out.append(Rect2(q.position * k, q.size * k))
	return out

## teste: simula os retângulos do recorte (unidades do canvas), junto com simular_recuo; null desliga
static func simular_recortes(lista: Variant) -> void:
	_recortes_sim = []
	_recortes_on = 0
	if lista is Array:
		_recortes_sim = (lista as Array).duplicate()
		_recortes_on = 1

## área útil da tela (tira a área segura e a margem); use para encostar as coisas nas bordas
static func area_util(no: Node = null, margem := MARGEM_TELA, simetrico := true) -> Rect2:
	var vr := _vp_rect(no)
	var i := recuos_seguros(no, simetrico)
	return Rect2(vr.position.x + i.x + margem, vr.position.y + i.y + margem,
		vr.size.x - i.x - i.z - margem * 2.0, vr.size.y - i.y - i.w - margem * 2.0)

## área útil com a largura limitada e centralizada (grades e listas não esticam demais no 21:9)
static func area_central(no: Node = null, larg_max := LARG_CONTEUDO_MAX, margem := MARGEM_TELA) -> Rect2:
	var a := area_util(no, margem)
	if a.size.x > larg_max:
		a.position.x += (a.size.x - larg_max) * 0.5
		a.size.x = larg_max
	return a

## 0 numa tela 16:9 (1280 de largura lógica), 1 numa 21:9 (~1680): para abrir espaços aos poucos
static func fator_largo(no: Node = null) -> float:
	var s := _vp_rect(no).size
	return clampf((s.x / maxf(1.0, s.y) - 16.0 / 9.0) / (21.0 / 9.0 - 16.0 / 9.0), 0.0, 1.0)

## MarginContainer que cobre parent com as margens seguras (refaz sozinho quando a tela muda de tamanho)
static func margem_segura(parent: Control, margem := MARGEM_TELA) -> MarginContainer:
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(mc)
	var ajusta := func():
		var i := recuos_seguros(mc)
		mc.add_theme_constant_override("margin_left", int(i.x + margem))
		mc.add_theme_constant_override("margin_top", int(i.y + margem))
		mc.add_theme_constant_override("margin_right", int(i.z + margem))
		mc.add_theme_constant_override("margin_bottom", int(i.w + margem))
	ajusta.call()
	mc.resized.connect(ajusta)
	return mc

## texto que não cabe em w: diminui a letra (DZUI.cabe) e corta com reticências se ainda passar
static func caber(c: Control, w: float, minimo := 0.7) -> void:
	DZUI.cabe(c, w, minimo)
