## PAINEL: topo (letras DZ + DEADZONE à esquerda; sino, engrenagem e a placa Painel Administrativo à direita), menu
## (Jogadores, Banidos, Estatísticas, Suporte) e a área das telas. Cada tela nova entra numa pilha: o botão VOLTAR
## (ou o gesto de voltar do celular) tira a de cima e mostra a anterior do jeito que estava.
extends Control

const UI = preload("res://scripts/ui.gd")
const MOLD = preload("res://scripts/moldura.gd")
const NV = preload("res://scripts/nuvem.gd")

const ABAS := [
	["jogadores", "Jogadores", "jogadores", "res://scripts/t_jogadores.gd"],
	["banidos", "Banidos", "banir", "res://scripts/t_banidos.gd"],
	["estat", "Estatísticas", "grafico", "res://scripts/t_estat.gd"],
	["suporte", "Suporte", "suporte", "res://scripts/t_suporte.gd"],
]
const TOPO := 86.0
const MENU := 248.0
const PILHA_MAX := 14
const CONTAR_CADA := 60.0         # s: sino e suporte contam de novo
const SINO_ARQ := "user://sino.json"

var main: Node
var N: Node
var W := 1280.0
var H := 720.0
var mg := Vector2.ZERO
var area: Control
var area_tam := Vector2.ZERO
var pilha: Array[Control] = []
var menu := {}                    # aba → {"m": moldura, "i": ícone, "l": texto, "s": seta}
var titulo_l: Label
var info_l: Label
var voltar_b: Button
var atualizar_b: Button
var barras_l: Control
var sino_bola: Control
var sino_n: Label
var sup_bola: Control
var sup_n: Label
var dialogos: Array[Control] = []
var _toast: Control
var _toast_l: Label
var _toast_tw: Tween
var _contar_t := 0.0
var _contando := false
var sino_visto := 0               # hora (unix) da última vez que abriu o sino
var pendentes := 0                # mensagens do suporte esperando resposta


func iniciar(m: Node, d: Dictionary) -> void:
	main = m
	N = m.nuvem
	var vp := get_viewport_rect().size
	W = vp.x
	H = vp.y
	mg = m.margens()
	_ler_sino()
	_topo()
	_menu()
	_conteudo()
	abrir_aba("jogadores")
	if bool(d.get("ligou", false)):
		aviso("Este celular foi ligado ao painel. Só ele entra a partir de agora.", UI.VERDE)
	_contar()


# ================= topo =================
func _topo() -> void:
	var fundo := Control.new()
	fundo.size = Vector2(W, TOPO)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fundo)
	fundo.draw.connect(func():
		var p := PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, TOPO), Vector2(0, TOPO)])
		fundo.draw_polygon(p, PackedColorArray([Color("17181d"), Color("17181d"), Color("0c0d10"), Color("0c0d10")]))
		fundo.draw_line(Vector2(0, TOPO - 1), Vector2(W, TOPO - 1), UI.BORDA, 1.0)
		# faixa vermelha embaixo do nome do jogo, subindo em diagonal
		var x1 := mg.x + 380.0
		var faixa := PackedVector2Array([Vector2(0, TOPO - 1.5), Vector2(x1, TOPO - 1.5), Vector2(x1 + 22, TOPO - 14)])
		for k in 3:
			var larg: float = [7.0, 3.5, 1.8][k]
			var a: float = [0.1, 0.25, 1.0][k]
			fundo.draw_polyline(faixa, Color(UI.VERMELHO, a), larg, true)
		for i in 3:
			var x := x1 + 40.0 + i * 13.0
			fundo.draw_colored_polygon(PackedVector2Array([Vector2(x, TOPO - 19), Vector2(x + 7, TOPO - 19),
				Vector2(x + 2, TOPO - 10), Vector2(x - 5, TOPO - 10)]), Color(UI.VERMELHO, 0.85 - i * 0.25)))
	UI.imagem(self, "res://assets/arte/dz.png", Vector2(mg.x + 20, 14), Vector2(104, 57))
	UI.retangulo(self, Vector2(mg.x + 138, 20), Vector2(1, 46), UI.BORDA_CLARA)
	UI.imagem(self, "res://assets/arte/marca.png", Vector2(mg.x + 150, 15), Vector2(190, 56))
	# placa da direita: coroa + Painel Administrativo
	var px := W - mg.y - 18.0 - 292.0
	var placa := MOLD.nova(self, Vector2(px, 14), Vector2(292, 58), {"corte": 12.0, "brilho": 0.7,
		"cantos": [true, false, true, false], "cor_cima": Color("1a1b20"), "cor_baixo": Color("101114")})
	UI.icone(placa, "coroa", Vector2(16, 12), 34, UI.VERMELHO_CLARO)
	var pl := UI.rotulo(placa, "PAINEL ADMINISTRATIVO", Vector2(62, 12), 23, UI.TEXTO, "titulo")
	UI.caber(pl, 214, 16)
	# engrenagem e sino
	var gx := px - 18.0 - 54.0
	UI.botao_icone(self, "gear", Vector2(gx, 16), 54, func(): abrir("res://scripts/config.gd"), UI.TEXTO2, false)
	UI.retangulo(self, Vector2(gx - 12, 24), Vector2(1, 38), UI.BORDA_CLARA)
	var sx := gx - 24.0 - 54.0
	UI.botao_icone(self, "sino", Vector2(sx, 16), 54, func(): abrir("res://scripts/t_sino.gd"), UI.TEXTO2, false)
	sino_bola = _bolinha(self, Vector2(sx + 32, 12))
	sino_n = sino_bola.get_child(0)


## bolinha vermelha com número (avisos)
func _bolinha(pai: Node, pos: Vector2) -> Control:
	var b := Panel.new()
	b.position = pos
	b.size = Vector2(26, 26)
	var s := StyleBoxFlat.new()
	s.bg_color = UI.VERMELHO
	s.set_corner_radius_all(13)
	s.border_color = Color("0c0d10")
	s.set_border_width_all(2)
	s.shadow_color = Color(0.9, 0.06, 0.08, 0.5)
	s.shadow_size = 5
	b.add_theme_stylebox_override("panel", s)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(b)
	var l := UI.rotulo(b, "0", Vector2(0, 2), 14, Color.WHITE, 800, 26, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.visible = false
	return b


func _numero_bolinha(b: Control, l: Label, n: int) -> void:
	b.visible = n > 0
	l.text = str(n) if n < 100 else "99+"
	b.size.x = 26.0 if n < 10 else 34.0
	l.size.x = b.size.x


# ================= menu =================
func _menu() -> void:
	var y := TOPO + 16.0
	for a in ABAS:
		var aba: String = a[0]
		var m := MOLD.nova(self, Vector2(mg.x + 12, y), Vector2(MENU - 24, 64), {"corte": 12.0})
		var ic := UI.icone(m, String(a[2]), Vector2(20, 17), 30, UI.TEXTO2)
		var l := UI.rotulo(m, String(a[1]), Vector2(66, 19), 20, UI.TEXTO, 500)
		var s := UI.icone(m, "seta", Vector2(MENU - 24 - 38, 21), 22, UI.VERMELHO_CLARO)
		var b := UI.toque(m, func(): abrir_aba(aba))
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		menu[aba] = {"m": m, "i": ic, "l": l, "s": s}
		if aba == "suporte":
			sup_bola = _bolinha(m, Vector2(MENU - 24 - 74, 19))
			sup_n = sup_bola.get_child(0)
		y += 74.0
	# embaixo: o emblema e o nome do jogo
	var hb := 132.0
	var caixa := MOLD.nova(self, Vector2(mg.x + 12, H - 16 - hb), Vector2(MENU - 24, hb), {"corte": 16.0,
		"brilho": 0.8, "listras": true, "cor_cima": Color("15161a"), "cor_baixo": Color("0c0d10")})
	var g := Control.new()
	g.position = Vector2((MENU - 24 - 78) * 0.5, 8)
	g.size = Vector2(78, 78)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(g)
	for n in ["engrenagem", "disco", "z", "coroa"]:
		var r := TextureRect.new()
		r.texture = load("res://assets/arte/emblema_%s.png" % n)
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.size = g.size
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(r)
	UI.imagem(caixa, "res://assets/arte/marca.png", Vector2((MENU - 24 - 150) * 0.5, 86), Vector2(150, 44))


func _marcar_menu(aba: String) -> void:
	for k in menu:
		var e: Dictionary = menu[k]
		var on: bool = k == aba
		var m: Control = e.m
		m.set("cor_cima", Color("3b0c10") if on else Color("15161a"))
		m.set("cor_baixo", Color("1a0708") if on else Color("101114"))
		m.set("cor_borda", UI.VERMELHO if on else UI.BORDA)
		m.set("brilho", 1.0 if on else 0.0)
		m.queue_redraw()
		(e.i as TextureRect).modulate = Color.WHITE if on else UI.TEXTO2
		(e.l as Label).add_theme_font_override("font", UI.fonte(700 if on else 500))
		(e.l as Label).add_theme_color_override("font_color", Color.WHITE if on else UI.TEXTO2)
		(e.s as TextureRect).visible = on


# ================= área das telas =================
func _conteudo() -> void:
	var x0 := mg.x + MENU + 2.0
	var y0 := TOPO + 16.0
	var w := W - mg.y - 14.0 - x0
	var h := H - 16.0 - y0
	var p := MOLD.nova(self, Vector2(x0, y0), Vector2(w, h), {"corte": 22.0, "brilho": 0.9, "listras": true,
		"cor_cima": Color("131418"), "cor_baixo": Color("0c0d10")})
	voltar_b = UI.botao_icone(p, "back", Vector2(16, 11), 46, voltar_seguro, UI.TEXTO, true)
	barras_l = Control.new()
	barras_l.size = Vector2(30, 30)
	barras_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(barras_l)
	barras_l.draw.connect(func():
		for i in 2:
			var x := i * 12.0
			barras_l.draw_colored_polygon(PackedVector2Array([Vector2(x + 8, 0), Vector2(x + 16, 0), Vector2(x + 8, 28),
				Vector2(x, 28)]), UI.VERMELHO if i == 0 else UI.VERMELHO_CLARO))
	titulo_l = UI.rotulo(p, "", Vector2(0, 12), 29, UI.TEXTO, "titulo")
	atualizar_b = UI.botao_icone(p, "atualizar", Vector2(w - 16 - 46, 11), 46, _atualizar, UI.TEXTO2, true)
	info_l = UI.rotulo(p, "", Vector2(w - 16 - 46 - 14 - 420, 24), 15, UI.TEXTO2, 500, 420, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.retangulo(p, Vector2(16, 68), Vector2(w - 32, 1), UI.BORDA)
	area = Control.new()
	area.position = Vector2(18, 80)
	area_tam = Vector2(w - 36, h - 80 - 18)
	area.size = area_tam
	area.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(area)


## põe uma tela nova na pilha (a de baixo fica guardada do jeito que está)
func abrir(caminho: String, dados := {}) -> Control:
	fechar_dialogos()
	var s: GDScript = load(caminho)
	var v: Control = s.new()
	v.size = area_tam
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	if not pilha.is_empty():
		pilha.back().visible = false
	pilha.append(v)
	area.add_child(v)
	while pilha.size() > PILHA_MAX:
		var velha: Control = pilha.pop_front()
		velha.queue_free()
	if v.has_method("montar"):
		v.montar(self, dados)
	barra()
	return v


func abrir_aba(aba: String) -> void:
	for a in ABAS:
		if a[0] == aba:
			if not pilha.is_empty() and String(pilha.back().get("aba")) == aba and pilha.back().get_script().resource_path == a[3]:
				_atualizar()             # já está nela: só atualiza
				return
			abrir(String(a[3]))
			return


## VOLTAR: fecha a janela aberta, ou tira a tela de cima. false = não tem para onde voltar
func voltar() -> bool:
	if fechar_dialogos():
		return true
	if pilha.size() <= 1:
		return false
	var v: Control = pilha.pop_back()
	v.queue_free()
	var t: Control = pilha.back()
	t.visible = true
	if t.has_method("ao_voltar"):
		t.ao_voltar()
	barra()
	return true


func voltar_seguro() -> void:
	voltar()


## título, informação da direita, botão voltar e o menu aceso, conforme a tela de cima
func barra() -> void:
	if pilha.is_empty():
		return
	var v: Control = pilha.back()
	var tem_voltar := pilha.size() > 1
	voltar_b.visible = tem_voltar
	var x := 74.0 if tem_voltar else 18.0
	barras_l.position = Vector2(x, 20)
	titulo_l.position.x = x + 36.0
	titulo_l.text = String(v.get("titulo") if v.get("titulo") != null else "")
	info_l.text = String(v.get("info") if v.get("info") != null else "")
	atualizar_b.visible = v.has_method("atualizar")
	var aba = v.get("aba")
	_marcar_menu(String(aba) if aba != null else "")


func _atualizar() -> void:
	if pilha.is_empty():
		return
	var v: Control = pilha.back()
	if v.has_method("atualizar"):
		v.atualizar()
	_contar()


# ================= janelas (dialogo.gd) =================
func fechar_dialogos() -> bool:
	var fechou := false
	for d in dialogos.duplicate():
		if is_instance_valid(d):
			d.fechar()
			fechou = true
	dialogos.clear()
	return fechou


# ================= aviso rápido (embaixo) =================
func aviso(txt: String, cor := UI.TEXTO) -> void:
	if not is_instance_valid(_toast):
		_toast = MOLD.nova(self, Vector2.ZERO, Vector2(560, 56), {"corte": 12.0, "cor_cima": Color("1d1f25"),
			"cor_baixo": Color("15161a"), "cor_borda": UI.BORDA_CLARA})
		_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast_l = UI.rotulo(_toast, "", Vector2(20, 0), 17, UI.TEXTO, 600, 520)
		_toast_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_toast_l.size.y = 56
	move_child(_toast, -1)
	_toast_l.text = txt
	_toast_l.add_theme_color_override("font_color", cor)
	var alto: float = maxf(56.0, _toast_l.get_minimum_size().y + 20.0)
	_toast.size.y = alto
	_toast_l.size.y = alto
	_toast.set("cor_borda", cor if cor != UI.TEXTO else UI.BORDA_CLARA)
	_toast.queue_redraw()
	var cx := mg.x + MENU + (W - mg.y - mg.x - MENU) * 0.5
	_toast.position = Vector2(cx - 280, H - 40 - alto)
	_toast.modulate.a = 0.0
	_toast.visible = true
	if _toast_tw:
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_property(_toast, "modulate:a", 1.0, 0.18)
	_toast_tw.tween_interval(3.2 + txt.length() * 0.02)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.35)
	_toast_tw.tween_callback(func(): _toast.visible = false)


# ================= sino e suporte (contagens) =================
func _process(dt: float) -> void:
	_contar_t += dt
	if _contar_t >= CONTAR_CADA:
		_contar()


func _contar() -> void:
	_contar_t = 0.0
	if _contando or not N.entrou():
		return
	_contando = true
	var vis := sino_visto
	var rs: Array = await N.juntos([func(): return await N.contar("denuncias", NV.filtro("t", "GREATER_THAN", vis)),
		func(): return await N.contar("painel_alertas", NV.filtro("t", "GREATER_THAN", vis)),
		func(): return await load("res://scripts/t_suporte.gd").contar_pendentes(N)])
	var den := int(rs[0])
	var ale := int(rs[1])
	var pend := int(rs[2])
	_contando = false
	if not is_inside_tree():
		return
	_numero_bolinha(sino_bola, sino_n, maxi(0, den) + maxi(0, ale))
	if pend >= 0:
		pendentes = pend
		_numero_bolinha(sup_bola, sup_n, pend)


func sino_lido() -> void:
	sino_visto = N.agora()
	_numero_bolinha(sino_bola, sino_n, 0)
	var f := FileAccess.open(SINO_ARQ, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"visto": sino_visto}))
		f.close()


func _ler_sino() -> void:
	if not FileAccess.file_exists(SINO_ARQ):
		sino_visto = N.agora() - 7 * 86400     # primeira vez: avisa o que chegou na última semana
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SINO_ARQ))
	sino_visto = int(d.get("visto", 0)) if d is Dictionary else 0


## o suporte respondeu uma mensagem: conta de novo
func suporte_mudou() -> void:
	_contar()
