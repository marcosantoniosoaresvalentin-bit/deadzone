## DZ ROYALE > TRANSFORMAÇÃO: 5 Cartões DZ Comuns viram 1 Cartão DZ Transformado. Mostra a conta (5 = 1), deixa
## escolher quantos (- e +, 1 ou TODOS), mostra o que vai usar, o que recebe e o que sobra, e TRANSFORMAR (a tela
## pergunta antes de confirmar e toca a animação).
extends Control

const E := preload("res://scripts/dz_royale/dzr_estilo.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const DZR := preload("res://scripts/dz_royale/dzr.gd")
const CFG := preload("res://scripts/dz_royale/dzr_config.gd")

var tela
var qtd := 1
var _n: Label
var _usa: Label
var _rec: Label
var _sobra: Label
var _tem: Label
var _bt: Panel
var _menos: Panel
var _mais: Panel
var _cartas: Array = []


func montar() -> void:
	var W := size.x
	var H := size.y
	var por := CFG.por_transformado()
	E.titulo(self, "TRANSFORMAÇÃO", Vector2(0, 0), W * 0.6, 24)
	var sub := E.rotulo_pronto(self, Game.t("%d Cartões DZ Comuns = 1 Cartão DZ Transformado") % por, Vector2(14, 34), 17, E.CINZA, false)
	sub.size = Vector2(W - 14.0, 26)
	# ---- a conta: cinco cartas em leque -> o cartão transformado ----
	var fh := 268.0
	var f := E.painel(self, Vector2(0, 70), Vector2(W, fh), Color(E.VIOLETA, 0.5), 14, 1.0, Color(0.08, 0.05, 0.13, 0.94))
	f.clip_contents = true
	var gl := TextureRect.new()
	gl.texture = E.tex_brilho()
	gl.material = E.mat_soma()
	gl.modulate = Color(E.OURO, 0.32)              # brilho dourado atrás do cartão transformado
	gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gl.position = Vector2(W * 0.62 - 220, fh * 0.5 - 220)
	gl.size = Vector2(440, 440)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(gl)
	var cw := 150.0
	var chh := cw * 607.0 / 1024.0
	var cx := W * 0.26
	var cy := fh * 0.5 - 10.0
	var nmostra := mini(por, 5)
	for i in nmostra:
		var a := (i - (nmostra - 1) * 0.5) * 0.17
		var c := E.imagem(f, E.TEX_COMUM, Vector2(cx - cw * 0.5 + (i - (nmostra - 1) * 0.5) * 34.0, cy - chh * 0.5 + absf(a) * 60.0),
			Vector2(cw, chh))
		c.pivot_offset = Vector2(cw * 0.5, chh)
		c.rotation = a
		_cartas.append(c)
	var xl := E.rotulo_pronto(f, "x%d" % por, Vector2(cx - 40.0, fh - 50.0), 26, E.PRATA, true)
	xl.size = Vector2(80, 34)
	xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# seta
	var ax := W * 0.47
	DZUI.icon(f, "next", Vector2(ax - 22.0, cy - 22.0), 44, E.OURO_CLARO)
	var tw2 := 230.0
	var th2 := tw2 * 659.0 / 1024.0
	var tx := E.imagem(f, E.TEX_TRANSF, Vector2(W * 0.67 - tw2 * 0.5, cy - th2 * 0.5), Vector2(tw2, th2))
	tx.pivot_offset = tx.size * 0.5
	var tl := E.rotulo_pronto(f, "x1", Vector2(W * 0.67 - 40.0, fh - 50.0), 26, E.OURO_CLARO, true)
	tl.size = Vector2(80, 34)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# brilho do cartão transformado respirando
	var tw := tx.create_tween().set_loops()
	tw.tween_property(tx, "scale", Vector2.ONE * 1.04, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_property(tx, "scale", Vector2.ONE, 1.1).set_trans(Tween.TRANS_SINE)
	# ---- escolha da quantidade ----
	var y := 70.0 + fh + 18.0
	var ph := H - y
	var lw := minf(470.0, W * 0.5)
	var p := E.painel(self, Vector2(0, y), Vector2(lw, ph), Color(1, 1, 1, 0.12), 12, 0.0, Color(0.07, 0.07, 0.1, 0.94))
	E.rotulo(p, "QUANTIDADE", Vector2(20, 14), 18, E.OURO_CLARO, true, lw - 40.0)
	_menos = _botao_sinal(p, Vector2(20, 52), false, func(): _muda(qtd - 1))
	var nb := E.painel(p, Vector2(104, 52), Vector2(lw - 208.0, 64), Color(E.VIOLETA, 0.6), 10, 0.0, Color(0.04, 0.03, 0.07, 1))
	nb.add_theme_stylebox_override("panel", TEMA.caixa_campo("normal", {"margens": [0, 0]}))   # o campo do número
	_n = E.rotulo_pronto(nb, "1", Vector2.ZERO, 34, E.TXT, true)
	_n.size = nb.size
	_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mais = _botao_sinal(p, Vector2(lw - 90.0, 52), true, func(): _muda(qtd + 1))
	var bw := (lw - 40.0 - 12.0) * 0.5
	E.botao(p, Vector2(20, 130), Vector2(bw, 48), "MÍN", "escuro", func(): _muda(1), "toque")
	E.botao(p, Vector2(32 + bw, 130), Vector2(bw, 48), "MÁX", "escuro", func(): _muda(DZR.transformacoes_possiveis()), "toque")
	_tem = E.rotulo_pronto(p, "", Vector2(20, ph - 40.0), 15, E.CINZA, false)
	_tem.size = Vector2(lw - 40.0, 26)
	# ---- resumo e botão ----
	var rx := lw + 16.0
	var rw := W - rx
	var r := E.painel(self, Vector2(rx, y), Vector2(rw, ph), Color(E.OURO, 0.45), 12, 0.0, Color(0.07, 0.07, 0.1, 0.94))
	E.rotulo(r, "RESUMO", Vector2(20, 14), 18, E.OURO_CLARO, true, rw - 40.0)
	_usa = _linha(r, "Usar", 50.0, rw, E.PRATA)
	_rec = _linha(r, "Receber", 84.0, rw, E.OURO_CLARO)
	_sobra = _linha(r, "Sobram", 118.0, rw, E.CINZA)
	_bt = E.botao(r, Vector2(20, ph - 74.0), Vector2(rw - 40.0, 58), "TRANSFORMAR", "roxo", func(): tela.pedir_transformar(qtd),
		"confirmar", "star")
	qtd = clampi(qtd, 1, maxi(DZR.transformacoes_possiveis(), 1))
	atualizar()


func _linha(pai: Control, rotulo: String, y: float, w: float, cor: Color) -> Label:
	var a := E.rotulo(pai, rotulo, Vector2(20, y), 17, E.CINZA, false, (w - 40.0) * 0.3, false)
	a.size = Vector2((w - 40.0) * 0.3, 30)
	a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var b := E.rotulo_pronto(pai, "", Vector2(20 + (w - 40.0) * 0.3, y), 18, cor, true)
	b.size = Vector2((w - 40.0) * 0.7, 30)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return b


## botão de - ou + com o sinal desenhado (grande e nítido); apagado = o botão todo mais transparente
func _botao_sinal(pai: Control, pos: Vector2, mais: bool, cb: Callable) -> Panel:
	var b := E.botao(pai, pos, Vector2(70, 64), "", "escuro", cb, "toque")
	var c := Vector2(35, 32)
	var h := DZUI.panel(b, c - Vector2(14, 2.5), Vector2(28, 5), E.TXT, 1, Color(0, 0, 0, 0))
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mais:
		var v := DZUI.panel(b, c - Vector2(2.5, 14), Vector2(5, 28), E.TXT, 1, Color(0, 0, 0, 0))
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _muda(n: int) -> void:
	qtd = clampi(n, 1, maxi(DZR.transformacoes_possiveis(), 1))
	atualizar()


func atualizar() -> void:
	if not is_instance_valid(_n):
		return
	var por := CFG.por_transformado()
	var pode := DZR.transformacoes_possiveis()
	qtd = clampi(qtd, 1, maxi(pode, 1))
	_n.text = str(qtd)
	var c := DZR.comuns()
	_usa.text = Game.t("%d Cartões DZ Comuns") % (qtd * por) if qtd * por != 1 else Game.t("1 Cartão DZ Comum")
	_rec.text = Game.t("%d Cartões DZ Transformados") % qtd if qtd != 1 else Game.t("1 Cartão DZ Transformado")
	var s := maxi(c - qtd * por, 0)
	_sobra.text = Game.t("%d Cartões DZ Comuns") % s if s != 1 else Game.t("1 Cartão DZ Comum")
	for l in [_usa, _rec, _sobra]:
		DZUI.cabe(l, l.size.x, 0.6, false)
	_tem.text = Game.t("Você tem %d Cartões DZ Comuns.") % c if c != 1 else Game.t("Você tem 1 Cartão DZ Comum.")
	E.estilo_botao(_bt, "roxo" if pode > 0 else "off")
	_menos.modulate.a = 1.0 if qtd > 1 else 0.4
	_mais.modulate.a = 1.0 if qtd < pode else 0.4
	# as cartas do leque ficam apagadas quando faltam cartões
	for i in _cartas.size():
		(_cartas[i] as TextureRect).modulate = Color.WHITE if i < c else Color(0.35, 0.35, 0.4, 0.55)
