## LÍDER DO SALTO (equipe com 2 ou mais jogadores de verdade no avião, como nos battle royale de celular):
##  - o líder é o jogador de nível mais alto da equipe (empate: a ordem da equipe). Ele pode passar a liderança para
##    qualquer parceiro, e os parceiros podem pedir a liderança (o líder aceita ou recusa; o pedido vale 10 s);
##  - no avião cada parceiro escolhe SEGUIR (salta junto com o líder e desce do lado dele, no mesmo ritmo: o corpo
##    vai sozinho, o analógico não mexe) ou não seguir (salta quando quiser). PARAR DE SEGUIR solta na hora, também
##    caindo ou de paraquedas, e daí em diante é ele quem controla;
##  - quem segue abre o paraquedas quando o líder abre; quando o líder pousa (ou some), cada um desce sozinho o resto.
## Tudo pela rede da partida (match_net.gd): o nível, "seguindo", o líder escolhido e a velocidade vão no estado de
## cada um (quem chegou depois também fica sabendo); passar, pedir e recusar vão como avisos só da equipe.
## O painel fica no lado esquerdo, no meio da altura (no avião e descendo atrás do líder); os botões são do HUD
## (hud.tb: vários dedos ao mesmo tempo) e não fazem som, como os outros botões da partida.
## Sem dado pessoal: nome do jogo, ID do jogo e nível.
extends Control

const LG := preload("res://scripts/lang.gd")
const SEM_NOTICIA := 4000          # parceiro sem mandar nada há tanto tempo (ms): fica fora da escolha do líder
const LIDER_SUMIU := 2500          # descendo: o líder sem mandar nada há tanto tempo (ms) solta quem segue
const PEDIDO_MS := 10000           # o pedido de liderança vale por 10 s
const ESP_QUEDA := 5.0             # distância até o líder na queda livre (m)
const ESP_PARA := 11.0             # de paraquedas (as velas não se encostam)
## lugar de cada um em volta do líder, em distâncias (x: para a direita dele, y: para a frente dele)
const VAGAS := [Vector2(1.0, -0.8), Vector2(-1.0, -0.8), Vector2(0.0, -1.6)]
const W := 330.0                   # largura do painel
const FUNDO := Color(0.04, 0.06, 0.09, 0.74)

var main
var player
var net
var hud
var me := ""
var lider := ""                    # quem é o líder agora
var forcado := ""                  # líder escolhido (passou ou aceitou o pedido); vazio = o de nível mais alto
var ver := 0                       # número da escolha (vale sempre a mais nova)
var seguindo := false
var _info := {}                    # parceiro -> {"lv": nível, "sg": está seguindo, "vel": velocidade}
var _pedidos: Array = []           # (líder) pedidos de liderança que chegaram: [id, ms]
var _pedi := 0                     # quando eu pedi a liderança (ms; 0 = sem pedido)
var _rumo := INF                   # direção da formação (vai virando devagar)
var _esp := ESP_QUEDA
var _viu_aviao := false
var _fim := false                  # já pousou: nada mais a fazer
var _t := 0.0
var _sig := ""
var _sig_t := 0.0
var caixa: Panel                   # o painel (refeito quando muda o que mostra)
var _botoes: Array = []
var _fb: FontVariation

func setup(m) -> void:
	main = m
	player = m.player
	net = m.mnet
	hud = m.hud
	me = String(Game.profile.id)
	LG.nome(Game.profile.name)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	lider = _calc_lider()

## estou seguindo o líder (no avião o botão de saltar some; em queda livre, o de abrir o paraquedas)
func segue() -> bool:
	return seguindo and lider != me and not _fim

# ---------------- rede (match_net.gd) ----------------
## o que vai junto no meu estado (só no ar)
func net_extra() -> Dictionary:
	var d := {}
	if _fim or player == null:
		return d
	var a := int(player.air)
	if a == 0:
		return d
	d["lv"] = _nivel(me)
	if seguindo:
		d["sg"] = 1
	if ver > 0:
		d["jl"] = forcado
		d["jv"] = ver
	if a >= 2:
		var v: Vector3 = player.velocity
		d["vv"] = [snappedf(v.x, 0.1), snappedf(v.y, 0.1), snappedf(v.z, 0.1)]
	return d

## estado de um parceiro chegou
func net_state(pid: String, m: Dictionary) -> void:
	if pid == me or not _da_equipe(pid):
		return
	var inf: Dictionary = _info.get(pid, {})
	if m.has("lv"):
		inf["lv"] = int(m.lv)
	inf["sg"] = int(m.get("sg", 0)) == 1
	var vv = m.get("vv")
	inf["vel"] = Vector3(float(vv[0]), float(vv[1]), float(vv[2])) if vv is Array and (vv as Array).size() == 3 else Vector3.ZERO
	_info[pid] = inf
	if m.has("jv"):
		_aplica(String(m.get("jl", "")), int(m.jv))

## avisos da equipe: passou a liderança, pediu a liderança, recusou o pedido
func net_event(d: Dictionary) -> void:
	var de := String(d.get("from", ""))
	if not _da_equipe(de):
		return
	var to := String(d.get("to", ""))
	match String(d.get("k", "")):
		"jlp":
			_aplica(to, int(d.get("v", 0)))
		"jlr":
			if to == me and lider == me and de != me:
				for p in _pedidos:
					if String(p[0]) == de:
						p[1] = Time.get_ticks_msec()
						return
				_pedidos.append([de, Time.get_ticks_msec()])
				_sig_t = 0.0
		"jln":
			if to == me:
				_pedi = 0
				_sig_t = 0.0

func _aplica(to: String, v: int) -> void:
	if to == "" or v <= 0:
		return
	if v > ver or (v == ver and to < forcado):
		ver = v
		forcado = to
		_sig_t = 0.0

func _da_equipe(id: String) -> bool:
	return net != null and (net.members as Array).has(id)

# ---------------- quem é o líder ----------------
func _presente(id: String) -> bool:
	if id == me:
		return true
	if (net._gone as Dictionary).has(id):
		return false
	var e: Dictionary = net.peers.get(id, {})
	return not e.is_empty() and not bool(e.dead) and Time.get_ticks_msec() - int(e.last) < SEM_NOTICIA

func _nivel(id: String) -> int:
	if id == me:
		return int(Game.profile.get("level", 1))
	return int((_info.get(id, {}) as Dictionary).get("lv", 0))

func _nome(id: String) -> String:
	if id == me:
		return String(Game.profile.name)
	return String((net.peers.get(id, {}) as Dictionary).get("n", "Jogador"))

## o escolhido (se está na partida) ou o de nível mais alto entre os que estão (empate: a ordem da equipe)
func _calc_lider() -> String:
	if forcado != "" and _presente(forcado):
		return forcado
	var best := ""
	var blv := -1
	for id in net.members:
		var s := String(id)
		if not _presente(s):
			continue
		var lv := _nivel(s)
		if lv > blv:
			blv = lv
			best = s
	return best if best != "" else me

## os outros da equipe que estão na partida (na ordem da equipe)
func _outros() -> Array:
	var r := []
	for id in net.members:
		var s := String(id)
		if s != me and _presente(s):
			r.append(s)
	return r

## onde o líder está: 1 avião, 2 queda livre, 3 paraquedas, 0 chão; -1 sem notícias
func _ar_do_lider() -> int:
	if lider == me:
		return int(player.air)
	var e: Dictionary = net.peers.get(lider, {})
	if e.is_empty() or bool(e.dead) or Time.get_ticks_msec() - int(e.last) > LIDER_SUMIU:
		return -1
	return int(e.air)

## meu lugar na formação: a ordem na equipe sem contar o líder
func _vaga() -> int:
	var i := 0
	for id in net.members:
		var s := String(id)
		if s == lider:
			continue
		if s == me:
			return i
		i += 1
	return 0

# ---------------- todo quadro ----------------
func _process(dt: float) -> void:
	if _fim or player == null or net == null:
		return
	_t += dt
	var a := int(player.air)
	if a == 1:
		_viu_aviao = true
	elif a == 0 and (_viu_aviao or _t > 5.0):
		_acabou()                                   # pousou: o salto acabou
		return
	if player.dead:
		_acabou()
		return
	var now := Time.get_ticks_msec()
	if _pedi > 0 and now - _pedi > PEDIDO_MS:
		_pedi = 0
	for i in range(_pedidos.size() - 1, -1, -1):
		if now - int(_pedidos[i][1]) > PEDIDO_MS:
			_pedidos.remove_at(i)
	var novo := _calc_lider()
	if novo != lider:
		lider = novo
		_pedidos.clear()
		_pedi = 0
		if seguindo and (lider == me or a >= 2):
			_parar()                                # virei o líder, ou o líder mudou na descida: cada um por si
		_sig_t = 0.0
	var la := _ar_do_lider()
	player.follow_on = false
	if seguindo and lider != me:
		if a == 1:
			if la >= 2:
				player.leap()                       # o líder saltou: salta junto
		elif a >= 2:
			if la == 2 or la == 3:
				_guiar(dt, la)
			elif la == 0 or la == -1:
				_parar()                            # o líder pousou (ou sumiu): daqui para baixo cada um desce sozinho
	_sig_t -= dt
	if _sig_t <= 0.0:
		_sig_t = 0.15
		var s := _assinatura(int(player.air), _ar_do_lider())
		if s != _sig:
			_sig = s
			_montar(int(player.air), _ar_do_lider())

## leva o corpo para o meu lugar atrás do líder (o player.gd faz o voo: velocidade do líder + a correção)
func _guiar(dt: float, la: int) -> void:
	var e: Dictionary = net.peers.get(lider, {})
	if e.is_empty():
		return
	var vel: Vector3 = (_info.get(lider, {}) as Dictionary).get("vel", Vector3.ZERO)
	var idade := clampf((Time.get_ticks_msec() - int(e.last)) / 1000.0, 0.0, 0.6)
	var lp: Vector3 = (e.tpos as Vector3) + vel * idade             # onde ele deve estar agora
	var hv := Vector2(vel.x, vel.z)
	var quer: float = atan2(hv.x, hv.y) if hv.length() > 4.0 else float(e.trot)
	_rumo = quer if _rumo == INF else lerp_angle(_rumo, quer, minf(1.0, dt * 1.2))
	_esp = lerpf(_esp, ESP_PARA if la == 3 else ESP_QUEDA, minf(1.0, dt * 0.8))
	var fw := Vector3(sin(_rumo), 0, cos(_rumo))
	var rt := Vector3(-cos(_rumo), 0, sin(_rumo))
	var vg: Vector2 = VAGAS[clampi(_vaga(), 0, VAGAS.size() - 1)]
	player.follow_tgt = lp + (rt * vg.x + fw * vg.y) * _esp
	player.follow_vel = vel
	player.follow_rot = float(e.trot)
	player.follow_on = true
	if la == 3 and int(player.air) == 2:
		player.open_chute()                         # o líder abriu o paraquedas: abre junto

func _parar() -> void:
	seguindo = false
	if player:
		player.follow_on = false
	_sig_t = 0.0

func _acabou() -> void:
	_fim = true
	seguindo = false
	if player:
		player.follow_on = false
	_limpa()
	set_process(false)

# ---------------- botões ----------------
func _toque_seguir() -> void:
	if lider == me:
		return
	seguindo = not seguindo
	if not seguindo:
		player.follow_on = false
	_sig_t = 0.0

func _toque_pedir() -> void:
	if lider == me or _pedi > 0:
		return
	_pedi = Time.get_ticks_msec()
	net.send_ev({"k": "jlr", "to": lider})
	_sig_t = 0.0

func _passar(id: String) -> void:
	if lider != me or id == me or not _presente(id):
		return
	var v := ver + 1
	_aplica(id, v)
	net.send_ev({"k": "jlp", "to": id, "v": v})
	_pedidos.clear()
	_sig_t = 0.0

func _toque_aceita() -> void:
	if _pedidos.is_empty():
		return
	_passar(String(_pedidos[0][0]))

func _toque_recusa() -> void:
	if _pedidos.is_empty():
		return
	net.send_ev({"k": "jln", "to": String(_pedidos[0][0])})
	_pedidos.remove_at(0)
	_sig_t = 0.0

# ---------------- painel ----------------
## o que o painel mostra: "lider" (no avião, sou o líder), "membro" (no avião, o líder ainda está nele),
## "desce" (seguindo o líder na queda/paraquedas) ou nada
func _fase(a: int, la: int) -> String:
	if a == 1:
		if lider == me:
			return "lider" if not _outros().is_empty() else ""      # sozinho (os outros saíram): nada a escolher
		return "membro" if la == 1 or (seguindo and la != 0) else ""
	if a >= 2 and seguindo and lider != me:
		return "desce"
	return ""

func _assinatura(a: int, la: int) -> String:
	var f := _fase(a, la)
	if f == "":
		return ""
	var s := "%s|%s|%s|%d|%s|%s|%s" % [f, lider, _nome(lider), _nivel(lider), seguindo, _pedi > 0, Game.settings.get("lang", "")]
	if f == "lider":
		for id in _outros():
			s += "|%s:%s:%s" % [id, _nome(id), bool((_info.get(id, {}) as Dictionary).get("sg", false))]
		if not _pedidos.is_empty():
			s += "|p:" + String(_pedidos[0][0]) + ":" + _nome(String(_pedidos[0][0]))
	return s

func _limpa() -> void:
	for b in _botoes:
		hud.untb(b)
	_botoes.clear()
	if caixa:
		caixa.queue_free()
		caixa = null

func _montar(a: int, la: int) -> void:
	_limpa()
	var f := _fase(a, la)
	if f == "":
		return
	caixa = Panel.new()
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = FUNDO
	sb.border_color = Color(1, 1, 1, 0.1)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.anti_aliasing = true
	caixa.add_theme_stylebox_override("panel", sb)
	add_child(caixa)
	var faixa := ColorRect.new()                 # risquinho amarelo do lado (como os outros painéis do jogo)
	faixa.color = DZUI.YEL
	faixa.position = Vector2(0, 10)
	faixa.size = Vector2(3, 28)
	faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(faixa)
	var y := 12.0
	var bw := (W - 28.0 - 10.0) * 0.5
	match f:
		"membro":
			_coroa(caixa, Vector2(14, y + 1), 20.0)
			_texto(caixa, "LÍDER DO SALTO", Vector2(40, y), 14, DZUI.YEL, W - 54.0)
			y += 26.0
			var nl := _texto(caixa, _nome(lider), Vector2(14, y), 21, Color.WHITE, W - 120.0, false)
			nl.clip_text = true
			nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			nl.size.x = W - 120.0
			_pilula(caixa, Game.t("Nv. %d") % _nivel(lider), Vector2(W - 14.0, y + 3.0))
			y += 36.0
			if seguindo:
				_botao(caixa, "PARAR DE SEGUIR", Vector2(14, y), Vector2(bw, 46), 2, _toque_seguir)
			else:
				_botao(caixa, "SEGUIR", Vector2(14, y), Vector2(bw, 46), 0, _toque_seguir)
			if _pedi > 0:
				_botao(caixa, "PEDIDO ENVIADO", Vector2(24.0 + bw, y), Vector2(bw, 46), 3, Callable())
			else:
				_botao(caixa, "PEDIR LIDERANÇA", Vector2(24.0 + bw, y), Vector2(bw, 46), 1, _toque_pedir)
			y += 46.0 + 14.0
		"lider":
			_coroa(caixa, Vector2(14, y + 1), 20.0)
			_texto(caixa, "VOCÊ É O LÍDER DO SALTO", Vector2(40, y), 14, DZUI.YEL, W - 54.0)
			y += 32.0
			for id in _outros():
				var sg := bool((_info.get(id, {}) as Dictionary).get("sg", false))
				var nw := W - 28.0 - 96.0 - (92.0 if sg else 0.0)
				var n2 := _texto(caixa, _nome(id), Vector2(14, y + 6.0), 17, Color.WHITE, nw, false)
				n2.clip_text = true
				n2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				n2.size.x = nw
				if sg:
					_etiqueta(caixa, "SEGUINDO", Vector2(14.0 + nw + 4.0, y + 8.0), 84.0)
				_botao(caixa, "PASSAR", Vector2(W - 14.0 - 92.0, y), Vector2(92, 36), 1, _passar.bind(id))
				y += 42.0
			if not _pedidos.is_empty():
				var sep := ColorRect.new()
				sep.color = Color(1, 1, 1, 0.12)
				sep.position = Vector2(14, y + 2.0)
				sep.size = Vector2(W - 28.0, 1)
				sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
				caixa.add_child(sep)
				y += 10.0
				var quem := String(_pedidos[0][0])
				_texto(caixa, Game.t("%s PEDIU A LIDERANÇA") % _nome(quem), Vector2(14, y), 15, DZUI.YEL, W - 28.0)
				y += 26.0
				_botao(caixa, "ACEITAR", Vector2(14, y), Vector2(bw, 40), 0, _toque_aceita)
				_botao(caixa, "RECUSAR", Vector2(24.0 + bw, y), Vector2(bw, 40), 1, _toque_recusa)
				y += 40.0
			y += 12.0
		"desce":
			_coroa(caixa, Vector2(14, y + 1), 20.0)
			var tl := _texto(caixa, Game.t("SEGUINDO %s") % _nome(lider), Vector2(40, y - 1.0), 16, Color.WHITE, W - 54.0)
			tl.clip_text = true
			tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tl.size.x = W - 54.0
			y += 30.0
			_botao(caixa, "PARAR DE SEGUIR", Vector2(14, y), Vector2(W - 28.0, 46), 2, _toque_seguir)
			y += 46.0 + 14.0
	caixa.size = Vector2(W, y)
	var vs := get_viewport_rect().size
	caixa.position = Vector2(16, clampf(vs.y * 0.5 - y * 0.5 + 30.0, 200.0, maxf(200.0, vs.y - y - 150.0)))

func _negrito() -> Font:
	if _fb == null:
		_fb = FontVariation.new()
		_fb.base_font = Game.font_body
		_fb.variation_opentype = {"wght": 800}
	return _fb

func _texto(pai: Control, txt: String, pos: Vector2, fs: int, cor: Color, w: float, ajusta := true) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = pos
	l.add_theme_font_override("font", _negrito())
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(l)
	if ajusta:
		_cabe(l, fs, w)
	return l

## diminui a letra até o texto (já traduzido) caber na largura
func _cabe(l: Label, fs: int, w: float) -> void:
	var f := fs
	while f > int(fs * 0.6) and DZUI.largura(l, f) > w:
		f -= 1
	l.add_theme_font_size_override("font_size", f)

## botão de texto do painel. estilo 0: amarelo (ação principal), 1: escuro com borda clara, 2: escuro com borda
## amarela, 3: apagado (esperando resposta, não aperta)
func _botao(pai: Control, txt: String, pos: Vector2, tam: Vector2, estilo: int, cb: Callable) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = tam
	p.pivot_offset = tam * 0.5
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(2)
	sb.anti_aliasing = true
	var tc := Color.WHITE
	match estilo:
		0:
			sb.bg_color = DZUI.YEL
			sb.border_color = Color(1, 0.93, 0.65)
			tc = Color(0.08, 0.07, 0.05)
		1:
			sb.bg_color = Color(0.1, 0.12, 0.15, 0.92)
			sb.border_color = Color(1, 1, 1, 0.5)
		2:
			sb.bg_color = Color(0.1, 0.12, 0.15, 0.92)
			sb.border_color = DZUI.YEL
			tc = DZUI.YEL
		_:
			sb.bg_color = Color(0.1, 0.12, 0.15, 0.55)
			sb.border_color = Color(1, 1, 1, 0.16)
			tc = Color(1, 1, 1, 0.45)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(p)
	var l := Label.new()
	l.text = txt
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", _negrito())
	l.add_theme_color_override("font_color", tc)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	_cabe(l, 17 if tam.y >= 40.0 else 14, tam.x - 14.0)
	if cb.is_valid():
		hud.tb(p, {"down": _aperta.bind(p, true), "up": _aperta.bind(p, false), "tap": cb})
		_botoes.append(p)
	return p

func _aperta(p: Control, on: bool) -> void:
	if is_instance_valid(p):
		p.scale = Vector2.ONE * (0.95 if on else 1.0)
		p.modulate = Color(0.8, 0.8, 0.8) if on else Color.WHITE

## nível do líder (à direita do nome); "dir" é a borda da direita
func _pilula(pai: Control, txt: String, dir: Vector2) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", _negrito())
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.08, 0.07, 0.05))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := DZUI.largura(l, 14) + 16.0
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = DZUI.YEL
	sb.set_corner_radius_all(11)
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = Vector2(dir.x - w, dir.y)
	p.size = Vector2(w, 22)
	pai.add_child(p)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.add_child(l)

## marca "SEGUINDO" ao lado do nome de quem segue (visão do líder)
func _etiqueta(pai: Control, txt: String, pos: Vector2, w: float) -> void:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.2, 0.75, 0.45, 0.25)
	sb.border_color = Color(0.4, 0.95, 0.6, 0.8)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = pos
	p.size = Vector2(w, 20)
	pai.add_child(p)
	var l := Label.new()
	l.text = txt
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", _negrito())
	l.add_theme_color_override("font_color", Color(0.55, 1.0, 0.7))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	_cabe(l, 12, w - 8.0)

## coroa do líder (desenhada aqui: 5 pontas e a base)
func _coroa(pai: Control, pos: Vector2, s: float) -> void:
	var c := Control.new()
	c.position = pos
	c.size = Vector2(s, s)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(_desenha_coroa.bind(c, s))
	pai.add_child(c)

func _desenha_coroa(c: Control, s: float) -> void:
	var pts := PackedVector2Array([Vector2(0.06, 0.78), Vector2(0.0, 0.22), Vector2(0.28, 0.48), Vector2(0.5, 0.1),
		Vector2(0.72, 0.48), Vector2(1.0, 0.22), Vector2(0.94, 0.78)])
	for i in pts.size():
		pts[i] = pts[i] * s
	c.draw_colored_polygon(pts, DZUI.YEL)
	c.draw_rect(Rect2(Vector2(0.06, 0.84) * s, Vector2(0.88, 0.12) * s), DZUI.YEL)
	for q in [Vector2(0.0, 0.22), Vector2(0.5, 0.1), Vector2(1.0, 0.22)]:
		c.draw_circle(q * s, s * 0.08, DZUI.YEL)
