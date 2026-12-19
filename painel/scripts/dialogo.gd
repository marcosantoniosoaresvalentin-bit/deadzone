## JANELA por cima do painel (fundo escurecido + quadro no meio): formulários (banir, advertir, moedas, mensagem,
## e-mail) e confirmações. Quem abre põe os campos em "corpo" e os botões com botoes().
extends Control

const UI = preload("res://scripts/ui.gd")
const MOLD = preload("res://scripts/moldura.gd")

signal fechou(resultado)

var sh: Node
var caixa: Control
var corpo: Control
var titulo_l: Label
var _fechada := false


## abre a janela no painel (sh). tam = tamanho do quadro
static func abrir(painel: Node, titulo: String, tam: Vector2, icone_nome := "") -> Control:
	var d: Control = load("res://scripts/dialogo.gd").new()
	d.sh = painel
	painel.add_child(d)
	d._montar(titulo, tam, icone_nome)
	painel.dialogos.append(d)
	return d


func _montar(titulo: String, tam: Vector2, icone_nome: String) -> void:
	var vp := get_viewport_rect().size
	position = Vector2.ZERO
	size = vp
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.72)
	fundo.size = vp
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fundo)
	tam.y = minf(tam.y, vp.y - 24.0)
	caixa = MOLD.nova(self, (vp - tam) * 0.5, tam, {"corte": 20.0, "brilho": 1.0, "listras": true,
		"cor_cima": Color("17191e"), "cor_baixo": Color("0e0f12")})
	caixa.mouse_filter = Control.MOUSE_FILTER_STOP
	var x := 26.0
	if icone_nome != "":
		UI.icone(caixa, icone_nome, Vector2(26, 22), 28, UI.VERMELHO_CLARO)
		x = 64.0
	titulo_l = UI.rotulo(caixa, titulo, Vector2(x, 17), 27, UI.TEXTO, "titulo")
	UI.caber(titulo_l, tam.x - x - 80, 16)
	UI.botao_icone(caixa, "close", Vector2(tam.x - 22 - 42, 16), 42, func(): fechar(null), UI.TEXTO2, false)
	UI.retangulo(caixa, Vector2(22, 66), Vector2(tam.x - 44, 1), UI.BORDA)
	corpo = Control.new()
	corpo.position = Vector2(26, 80)
	corpo.size = Vector2(tam.x - 52, tam.y - 80 - 122)
	corpo.mouse_filter = Control.MOUSE_FILTER_PASS
	caixa.add_child(corpo)
	modulate.a = 0.0
	caixa.scale = Vector2(0.96, 0.96)
	caixa.pivot_offset = tam * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.14)
	tw.tween_property(caixa, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## botões embaixo, da direita para a esquerda: [[texto, tipo, função], ...]. Devolve os botões (na ordem dada)
func botoes(lista: Array) -> Array:
	var out := []
	var x := caixa.size.x - 26.0
	var y := caixa.size.y - 26.0 - 56.0
	for i in range(lista.size() - 1, -1, -1):
		var e: Array = lista[i]
		var txt := String(e[0])
		var w := maxf(150.0, UI.fonte(700).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 56.0)
		x -= w
		var b := UI.botao(caixa, txt, Vector2(x, y), Vector2(w, 56), e[2], String(e[1]))
		out.push_front(b)
		x -= 12.0
	return out


## mensagem de erro em cima dos botões
var _erro_l: Label

func erro(txt: String, cor := UI.VERMELHO_CLARO) -> void:
	if _erro_l == null:
		_erro_l = UI.rotulo(caixa, "", Vector2(26, caixa.size.y - 26 - 56 - 34), 15, cor, 600, caixa.size.x - 52)
		_erro_l.autowrap_mode = TextServer.AUTOWRAP_OFF
		_erro_l.clip_text = true
	_erro_l.text = txt
	_erro_l.add_theme_color_override("font_color", cor)


func fechar(resultado = null) -> void:
	if _fechada:
		return
	_fechada = true
	UI.teclado_fora()
	if is_instance_valid(sh) and sh.get("dialogos") != null:
		(sh.dialogos as Array).erase(self)
	fechou.emit(resultado)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	tw.tween_callback(queue_free)


# ---------------- peças dos formulários ----------------
## etiqueta pequena em cima de um campo
func etiqueta(txt: String, pos: Vector2) -> Label:
	return UI.rotulo(corpo, txt.to_upper(), pos, 13, UI.TEXTO3, 700)


## fileira de opções (uma escolhida): [[valor, texto], ...]. muda(valor) quando troca
func opcoes(pos: Vector2, lista: Array, valor, muda: Callable, largura := 0.0, alto := 46.0) -> Dictionary:
	var grupo := {"valor": valor, "botoes": {}}
	var x := pos.x
	var y := pos.y
	var limite := corpo.size.x if largura <= 0.0 else pos.x + largura
	for e in lista:
		var v = e[0]
		var txt := String(e[1])
		var w := UI.fonte(700).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 34.0
		if x + w > limite and x > pos.x:
			x = pos.x
			y += alto + 8.0
		var b := UI.botao(corpo, txt, Vector2(x, y), Vector2(w, alto), Callable(), "escuro", "", 15)
		b.pressed.connect(func():
			grupo.valor = v
			_pintar_opcoes(grupo)
			if muda.is_valid():
				muda.call(v))
		grupo.botoes[v] = b
		x += w + 8.0
	grupo["fim_y"] = y + alto
	_pintar_opcoes(grupo)
	return grupo


func _pintar_opcoes(grupo: Dictionary) -> void:
	for v in grupo.botoes:
		var b: Button = grupo.botoes[v]
		var on: bool = v == grupo.valor
		var n := UI.caixa(Color("3b0c10") if on else UI.PAINEL2, UI.VERMELHO if on else UI.BORDA_CLARA, 8)
		b.add_theme_stylebox_override("normal", n)
		b.add_theme_stylebox_override("hover", n)
		b.add_theme_stylebox_override("pressed", n)
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, Color.WHITE if on else UI.TEXTO2)


func escolher(grupo: Dictionary, v) -> void:
	grupo.valor = v
	_pintar_opcoes(grupo)


# ---------------- confirmação pronta ----------------
## pergunta e espera: true = confirmou
static func confirmar(painel: Node, titulo: String, texto: String, sim := "CONFIRMAR", tipo := "vermelho",
		icone_nome := "alert") -> bool:
	var d: Control = abrir(painel, titulo, Vector2(600, 330), icone_nome)
	UI.rotulo(d.corpo, texto, Vector2(0, 6), 18, UI.TEXTO2, 500, d.corpo.size.x)
	d.botoes([["CANCELAR", "escuro", func(): d.fechar(false)], [sim, tipo, func(): d.fechar(true)]])
	var r = await d.fechou
	return r == true
