## DZ ROYALE > INVENTÁRIO DE CARTÕES: quantos Cartões DZ Comuns e Transformados o jogador tem, quantas transformações
## dá para fazer e quantos sobram, os botões TRANSFORMAR e ABRIR BAÚS e as movimentações dos cartões (o que ganhou e o
## que usou), do mais novo para o mais velho.
extends Control

const E := preload("res://scripts/dz_royale/dzr_estilo.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const DZR := preload("res://scripts/dz_royale/dzr.gd")
const CFG := preload("res://scripts/dz_royale/dzr_config.gd")
const IT := preload("res://scripts/dz_royale/dzr_itens.gd")
const ORIGEM := {"vitoria": "Vitória no Clássico", "missao": "Missões (caixa de 100 estrelas)", "equipe": "Presente da equipe DEADZONE",
	"presente": "Presente", "caixa": "Caixa"}

var tela
var _nc: Label
var _nt: Label
var _info: Label
var _lista: VBoxContainer


func montar() -> void:
	var W := size.x
	var H := size.y
	E.titulo(self, "INVENTÁRIO DE CARTÕES", Vector2(0, 0), W * 0.7, 24)
	var cw := (W - 16.0) * 0.5
	var ch := 170.0
	_nc = _cartao(Vector2(0, 44), Vector2(cw, ch), E.TEX_COMUM, "CARTÃO DZ COMUM",
		Game.t("Junte %d para transformar em 1 Cartão DZ Transformado.") % CFG.por_transformado(), E.PRATA)
	_nt = _cartao(Vector2(cw + 16.0, 44), Vector2(cw, ch), E.TEX_TRANSF, "CARTÃO DZ TRANSFORMADO",
		Game.t("Abre os baús de ROUPAS, ARMAS e VEÍCULOS."), E.OURO_CLARO)
	var y := 44.0 + ch + 14.0
	var bar := E.painel(self, Vector2(0, y), Vector2(W, 64), Color(E.VIOLETA, 0.45), 12, 0.0, Color(0.08, 0.05, 0.12, 0.94))
	_info = E.rotulo_pronto(bar, "", Vector2(18, 0), 17, E.TXT, false)
	_info.size = Vector2(W - 18.0 - 440.0, 64)
	_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	E.botao(bar, Vector2(W - 428.0, 8), Vector2(204, 48), "TRANSFORMAR", "roxo", func(): tela.ir("transformar"), "aba", "star")
	E.botao(bar, Vector2(W - 214.0, 8), Vector2(200, 48), "ABRIR BAÚS", "ouro", func(): tela.ir("roupas"), "aba", "box")
	y += 64.0 + 16.0
	E.titulo(self, "MOVIMENTAÇÕES", Vector2(0, y), W * 0.7, 20)
	y += 34.0
	_lista = E.rolagem(self, Vector2(0, y), Vector2(W, H - y), 6)
	atualizar()


func _cartao(pos: Vector2, tam: Vector2, img: String, nome: String, txt: String, cor: Color) -> Label:
	var p := E.painel(self, pos, tam, Color(cor, 0.55), 12, 0.6, Color(0.07, 0.065, 0.1, 0.95))
	p.clip_contents = true
	var gl := TextureRect.new()
	gl.texture = E.tex_brilho()
	gl.material = E.mat_soma()
	gl.modulate = Color(cor, 0.2)                  # brilho na cor do cartão (prata ou ouro)
	gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gl.position = Vector2(-70, -70)
	gl.size = Vector2(320, 320)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(gl)
	var iw := minf(200.0, tam.x * 0.42)
	E.imagem(p, img, Vector2(14, 14), Vector2(iw, tam.y - 28.0))
	var x := iw + 28.0
	var w := tam.x - x - 14.0
	var t := E.rotulo(p, nome, Vector2(x, 16), 17, cor, true, w)
	t.size.y = 26
	var n := E.rotulo_pronto(p, "0", Vector2(x, 44), 46, E.TXT, true)
	n.size = Vector2(w, 58)
	E.bloco(p, txt, Vector2(x, 106), Vector2(w, 54), 14, E.CINZA, false, false)
	return n


func atualizar() -> void:
	if not is_instance_valid(_nc):
		return
	var c := DZR.comuns()
	var por := CFG.por_transformado()
	_nc.text = E.num(c)
	_nt.text = E.num(DZR.transformados())
	DZUI.cabe(_nc, _nc.size.x, 0.5, false)
	DZUI.cabe(_nt, _nt.size.x, 0.5, false)
	var pode := c / por
	_info.text = Game.t("Transformações possíveis: %d  ·  Sobram %d Cartões DZ Comuns") % [pode, c - pode * por]
	_monta_lista()


## movimentações dos cartões: ganhos fora do DZ ROYALE, transformações, aberturas pagas com cartão e cartões ganhos
## nos baús
func _monta_lista() -> void:
	for x in _lista.get_children():
		x.queue_free()
	var H: Array = DZR.historico()
	var n := 0
	for i in range(H.size() - 1, -1, -1):
		var e = H[i]
		if not (e is Dictionary):
			continue
		var linhas := _movimentos(e)
		for ln in linhas:
			_lista.add_child(_linha(e, ln))
			n += 1
	if n == 0:
		var l := E.bloco(_lista, "Nenhuma movimentação ainda. Ganhe Cartões DZ Comuns vencendo no Clássico e na caixa de 100 estrelas das missões.",
			Vector2.ZERO, Vector2(_lista.custom_minimum_size.x, 70), 16, E.CINZA, true)
		l.custom_minimum_size = Vector2(_lista.custom_minimum_size.x, 70)


## o que uma entrada do histórico mexeu nos cartões: [[texto, +/- comuns, +/- transformados]]
static func _movimentos(e: Dictionary) -> Array:
	var cat := String(e.get("cat", ""))
	match cat:
		"ganho":
			var o := String(e.get("o", ""))
			return [[Game.t(String(ORIGEM.get(o, "Cartões DZ"))), int(e.get("c", 0)), int(e.get("t", 0))]]
		"transformar":
			return [[Game.t("Transformação"), -int(e.get("usou", 0)), int(e.get("n", 0))]]
	if cat in CFG.CATS:
		var out := []
		var bau := Game.t("BAÚ DE %s") % Game.t(String(E.CAT_NOME.get(cat, "")))
		if String(e.get("pg", "")) == "cartao":
			out.append([Game.t("Abertura: %s") % bau, 0, -int(e.get("v", 1))])
		match String(e.get("s", "")):
			"cartoes":
				out.append([Game.t("Prêmio: %s") % bau, int(e.get("n", 0)), 0])
			"transformado":
				out.append([Game.t("Prêmio: %s") % bau, 0, int(e.get("n", 0))])
		return out
	return []


func _linha(e: Dictionary, ln: Array) -> Control:
	var w := _lista.custom_minimum_size.x
	var p := Panel.new()
	p.custom_minimum_size = Vector2(w, 52)
	p.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"chanfros": [8, 0, 8, 0], "margens": [0, 0]}))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var d := E.rotulo_pronto(p, E.data_hora(int(e.get("q", 0))), Vector2(14, 0), 14, E.CINZA, false)
	d.size = Vector2(150, 52)
	d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# da direita para a esquerda: [aro + cartão] [+N] [Comum/Transformado] para cada tipo que mexeu
	var x := w - 14.0
	for par in [[int(ln[2]), E.TEX_TRANSF_P, E.OURO_CLARO, "Cartão Transformado", "Cartões Transformados"],
			[int(ln[1]), E.TEX_COMUM_P, E.PRATA, "Cartão Comum", "Cartões Comuns"]]:
		var v: int = par[0]
		if v == 0:
			continue
		var tipo := E.rotulo_pronto(p, Game.t(String(par[3] if absi(v) == 1 else par[4])), Vector2.ZERO, 15, par[2], false)
		var tw := DZUI.largura(tipo) + 4.0
		x -= tw
		tipo.position = Vector2(x, 0)
		tipo.size = Vector2(tw, 52)
		tipo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		x -= 6.0
		var s := ("+" if v > 0 else "\u2013") + str(absi(v))
		var l := E.rotulo_pronto(p, s, Vector2.ZERO, 19, TEMA.VERDE_CLARO.lightened(0.2) if v > 0 else TEMA.VERMELHO_CLARO, false)
		var lw := DZUI.largura(l) + 4.0
		x -= lw
		l.position = Vector2(x, 0)
		l.size = Vector2(lw, 52)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		x -= 52.0
		var aro := DZUI.panel(p, Vector2(x - 2.0, 9), Vector2(48, 34), Color(0.05, 0.04, 0.08, 0.9), 6, Color(par[2], 0.9))
		aro.mouse_filter = Control.MOUSE_FILTER_IGNORE
		E.imagem(aro, String(par[1]), Vector2(3, 3), Vector2(42, 28))
		x -= 22.0
	var t := E.rotulo_pronto(p, String(ln[0]), Vector2(172, 0), 16, E.TXT, false)
	var tw0 := maxf(x - 172.0 - 4.0, 120.0)
	t.size = Vector2(tw0, 52)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(t, tw0, 0.82)
	return p
