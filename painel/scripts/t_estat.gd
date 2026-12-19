## ABA ESTATÍSTICAS: últimos 7, 14 ou 30 dias. Números do período e gráficos por dia: jogadores novos, jogadores que
## jogaram, compras na loja (Moedas DZ e dinheiro), banimentos e denúncias, e o suporte.
extends Control

const UI = preload("res://scripts/ui.gd")
const MOLD = preload("res://scripts/moldura.gd")
const NV = preload("res://scripts/nuvem.gd")
const GRAF = preload("res://scripts/grafico.gd")

const AZUL := Color("338ced")     # série 1 (cores conferidas para quem não distingue cores)
const LARANJA := Color("e76624")  # série 2
const MAX_DOCS := 5000

var titulo := "ESTATÍSTICAS"
var aba := "estat"
var info := ""

var sh: Node
var N: Node
var dias := 7
var periodo: Dictionary
var kpi := {}                     # chave → [número, legenda]
var graficos := {}                # chave → grafico
var suporte_l := {}
var _carregando := false
var _de_novo := false


func montar(painel: Node, _d: Dictionary) -> void:
	sh = painel
	N = painel.N
	var w := size.x
	# períodos
	periodo = {"valor": 7, "botoes": {}}
	var x := 0.0
	for e in [[7, "7 DIAS"], [14, "14 DIAS"], [30, "30 DIAS"]]:
		var v: int = e[0]
		var b := UI.botao(self, String(e[1]), Vector2(x, 0), Vector2(120, 46), func():
			dias = v
			periodo.valor = v
			_pintar()
			atualizar(), "escuro", "", 15)
		periodo.botoes[v] = b
		x += 128.0
	_pintar()
	var rol := UI.rolagem(self, Vector2(0, 58), Vector2(w, size.y - 58))
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = w - 12
	col.add_theme_constant_override("separation", 14)
	rol.add_child(col)
	var cw: float = col.custom_minimum_size.x
	# números do período
	var linha := Control.new()
	linha.custom_minimum_size = Vector2(cw, 104)
	linha.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(linha)
	var kw := (cw - 3 * 12.0) / 4.0
	var ks := [["novos", "Jogadores novos", "user_add"], ["ativos", "Média por dia que jogaram", "jogadores"],
		["compras", "Compras na loja", "coin"], ["bans", "Jogadores banidos", "banir"]]
	for i in ks.size():
		var m := MOLD.nova(linha, Vector2(i * (kw + 12.0), 0), Vector2(kw, 104), {"corte": 12.0, "brilho": 0.4,
			"cor_cima": Color("17181d"), "cor_baixo": Color("101114")})
		UI.icone(m, String(ks[i][2]), Vector2(16, 16), 24, UI.TEXTO2)
		var nl := UI.rotulo(m, "...", Vector2(16, 42), 32, UI.TEXTO, "titulo")
		var ll := UI.rotulo(m, String(ks[i][1]), Vector2(50, 18), 14, UI.TEXTO2, 600, kw - 60)
		UI.caber(ll, kw - 60, 10)
		ll.autowrap_mode = TextServer.AUTOWRAP_OFF
		kpi[ks[i][0]] = [nl, ll]
	# gráficos 2 x 2
	var gw := (cw - 14.0) * 0.5
	var defs := [
		[["novos", "JOGADORES NOVOS POR DIA", [["Novos", AZUL]]], ["ativos", "JOGARAM NO DIA", [["Jogadores", AZUL]]]],
		[["compras", "COMPRAS NA LOJA POR DIA", [["Moedas DZ", AZUL], ["Dinheiro", LARANJA]]],
			["bans", "BANIMENTOS E DENÚNCIAS POR DIA", [["Banidos", AZUL], ["Denúncias", LARANJA]]]],
	]
	for par in defs:
		var lc := Control.new()
		lc.custom_minimum_size = Vector2(cw, 262)
		lc.mouse_filter = Control.MOUSE_FILTER_PASS
		col.add_child(lc)
		for i in 2:
			var g: Array = par[i]
			var m := MOLD.nova(lc, Vector2(i * (gw + 14.0), 0), Vector2(gw, 262), {"corte": 14.0,
				"cor_cima": Color("15161a"), "cor_baixo": Color("101114")})
			UI.rotulo(m, String(g[1]), Vector2(18, 14), 17, UI.TEXTO, "titulo")
			var leg: Array = g[2]
			if leg.size() > 1:
				var lx := gw - 18.0
				for k in range(leg.size() - 1, -1, -1):
					var txt := String(leg[k][0])
					var tw := UI.fonte(600).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
					lx -= tw
					UI.rotulo(m, txt, Vector2(lx, 17), 13, UI.TEXTO2, 600)
					lx -= 16.0
					UI.retangulo(m, Vector2(lx, 21), Vector2(10, 10), leg[k][1])
					lx -= 14.0
			var gr: Control = GRAF.new()
			gr.position = Vector2(10, 46)
			gr.size = Vector2(gw - 22, 262 - 46 - 10)
			m.add_child(gr)
			graficos[g[0]] = [gr, leg]
	# suporte
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(cw, 92)
	sp.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(sp)
	var sm := MOLD.nova(sp, Vector2.ZERO, Vector2(cw, 92), {"corte": 12.0, "cor_cima": Color("15161a"),
		"cor_baixo": Color("101114")})
	UI.icone(sm, "suporte", Vector2(18, 16), 24, UI.TEXTO2)
	UI.rotulo(sm, "SUPORTE NO PERÍODO", Vector2(52, 15), 17, UI.TEXTO, "titulo")
	var sx := 18.0
	for e in [["recebidas", "Mensagens recebidas"], ["respondidas", "Respondidas"], ["esperando", "Esperando resposta"],
			["contestacoes", "Contestações de banimento"]]:
		var vl := UI.rotulo(sm, "...", Vector2(sx, 46), 24, UI.TEXTO, "titulo")
		UI.rotulo(sm, String(e[1]), Vector2(sx + 70, 54), 14, UI.TEXTO2, 500)
		suporte_l[e[0]] = vl
		sx += (cw - 36) / 4.0
	atualizar()


func _pintar() -> void:
	for v in periodo.botoes:
		var b: Button = periodo.botoes[v]
		var on: bool = v == dias
		var n := UI.caixa(Color("3b0c10") if on else UI.PAINEL2, UI.VERMELHO if on else UI.BORDA_CLARA, 8)
		for k in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(k, n)
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, Color.WHITE if on else UI.TEXTO2)


func atualizar() -> void:
	if _carregando:
		_de_novo = true
		return
	_carregando = true
	for k in kpi:
		(kpi[k][0] as Label).text = "..."
	var agora: int = N.agora()
	var n := dias
	var ini := UI.meia_noite(agora) - (n - 1) * 86400
	var rot := []
	var idx_dia := {}
	for i in n:
		var t := ini + i * 86400 + 43200
		var dd := Time.get_datetime_dict_from_unix_time(t - 3 * 3600)
		rot.append("%02d/%02d" % [dd.day, dd.month])
		idx_dia[UI.dia_br(t)] = i
	# as seis consultas ao mesmo tempo
	var rs: Array = await N.juntos([
		func(): return await _docs("ids", NV.filtro("t", "GREATER_THAN_OR_EQUAL", {"_ts": ini}), ["t"]),
		func(): return await _docs("ativos", NV.filtro("dia", "GREATER_THAN_OR_EQUAL", UI.dia_br(ini + 43200)), ["dia"]),
		func(): return await _docs("compras", NV.filtro("t", "GREATER_THAN_OR_EQUAL", ini), ["t", "moeda"]),
		func(): return await _docs("bans", NV.filtro("t", "GREATER_THAN_OR_EQUAL", ini), ["t", "id"]),
		func(): return await _docs("denuncias", NV.filtro("t", "GREATER_THAN_OR_EQUAL", ini), ["t"]),
		func(): return await _docs("suporte", NV.filtro("t", "GREATER_THAN_OR_EQUAL", ini), ["t", "resp_t", "tipo"])])
	# jogadores novos (ids.t é data/hora)
	var novos := _zeros(n)
	var r: Array = rs[0]
	for d in r:
		_somar(novos, idx_dia, int(d.get("t", 0)))
	# jogaram no dia
	var ativos := _zeros(n)
	r = rs[1]
	for d in r:
		var i = idx_dia.get(int(d.get("dia", 0)))
		if i != null:
			ativos[i] += 1
	# compras
	var c_dz := _zeros(n)
	var c_din := _zeros(n)
	r = rs[2]
	for d in r:
		_somar(c_dz if String(d.get("moeda", "")) == "dz" else c_din, idx_dia, int(d.get("t", 0)))
	# banimentos (um por jogador por dia: cada banimento grava conta, e-mail e aparelho)
	var bans := _zeros(n)
	var vistos := {}
	r = rs[3]
	for d in r:
		var t := int(d.get("t", 0))
		var k := "%s|%d" % [String(d.get("id", "")), UI.dia_br(t)]
		if vistos.has(k):
			continue
		vistos[k] = true
		_somar(bans, idx_dia, t)
	var den := _zeros(n)
	r = rs[4]
	for d in r:
		_somar(den, idx_dia, int(d.get("t", 0)))
	# suporte
	r = rs[5]
	var resp := 0
	var cont := 0
	for d in r:
		if int(d.get("resp_t", 0)) > 0:
			resp += 1
		if String(d.get("tipo", "")) == "recurso":
			cont += 1
	_carregando = false
	if not is_inside_tree():
		return
	_kpi("novos", _soma(novos), "Jogadores novos")
	var media := _soma(ativos) / float(n)
	(kpi.ativos[0] as Label).text = ("%.1f" % media).replace(".", ",") if media < 10 else UI.num(roundi(media))
	_kpi("compras", _soma(c_dz) + _soma(c_din), "Compras na loja")
	_kpi("bans", _soma(bans), "Jogadores banidos")
	_graf("novos", [novos], rot)
	_graf("ativos", [ativos], rot)
	_graf("compras", [c_dz, c_din], rot, true)
	_graf("bans", [bans, den], rot)
	suporte_l.recebidas.text = UI.num(r.size())
	suporte_l.respondidas.text = UI.num(resp)
	suporte_l.esperando.text = UI.num(r.size() - resp)
	suporte_l.contestacoes.text = UI.num(cont)
	var hd := Time.get_datetime_dict_from_unix_time(agora - 3 * 3600)
	info = "Últimos %d dias  ·  atualizado às %02d:%02d" % [n, hd.hour, hd.minute]
	if visible:
		sh.barra()
	if _de_novo:
		_de_novo = false
		atualizar()


## documentos de uma coleção com filtro, só os campos pedidos: [campos]
func _docs(colecao: String, onde: Dictionary, campos: Array) -> Array:
	var sel := []
	for c in campos:
		sel.append({"fieldPath": c})
	var q := {"from": [{"collectionId": colecao}], "where": onde, "select": {"fields": sel}, "limit": MAX_DOCS}
	var r: Dictionary = await N.consultar(q)
	var out := []
	for d in r.docs:
		out.append(d.campos)
	return out


static func _zeros(n: int) -> Array:
	var a := []
	a.resize(n)
	a.fill(0)
	return a


static func _somar(a: Array, idx_dia: Dictionary, t: int) -> void:
	var i = idx_dia.get(UI.dia_br(t))
	if i != null:
		a[i] += 1


static func _soma(a: Array) -> int:
	var s := 0
	for v in a:
		s += int(v)
	return s


func _kpi(k: String, v: int, _txt: String) -> void:
	(kpi[k][0] as Label).text = UI.num(v)


func _graf(k: String, valores: Array, rot: Array, empilhar := false) -> void:
	var g: Array = graficos[k]
	var leg: Array = g[1]
	var s := []
	for i in valores.size():
		s.append({"nome": String(leg[i][0]) if i < leg.size() else "", "cor": leg[i][1] if i < leg.size() else AZUL,
			"valores": valores[i]})
	(g[0] as Control).call("dados", s, rot, empilhar)


func ao_voltar() -> void:
	pass
