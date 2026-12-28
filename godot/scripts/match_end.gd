## FIM DE PARTIDA — VITÓRIA / DERROTA (tela cheia por cima da partida).
##  - fundo: a própria ilha da partida (câmera de cinema girando devagar), com cor e partículas próprias de cada
##    resultado: vitória quente com brasas subindo; derrota escura, sem cor, com cinzas caindo e fumaça;
##  - esquerda: o personagem 3D do MVP da equipe com a roupa dele (vitória: comemora; derrota: agachado);
##  - meio: emblema e nome do MVP e o painel de desempenho (o seu; tocar num nome do ranking mostra o dele);
##  - direita: VITÓRIA/DERROTA, modo, mapa, colocação e duração, e o RANKING DA EQUIPE (pontuação do MVP:
##    abates, assistências, dano, tempo vivo e se terminou vivo — ver match_result.gd) com curtir;
##  - embaixo: COMPARTILHAR (copia o resumo), VOLTAR AO LOBBY e JOGAR NOVAMENTE. Na equipe, JOGAR NOVAMENTE
##    é o PRONTO: a nova partida só começa quando todos da equipe (online) confirmaram; o dono confere de novo
##    na hora de começar. Sozinho, procura outra partida do mesmo modo.
## Os números vêm da partida (match_result.gd); o que não foi medido aparece como "N/D".
## Salva tudo no perfil uma vez só (partidas, vitórias, abates, XP, nível, dinheiro, histórico).
extends CanvasLayer

const MR := preload("res://scripts/match_result.gd")
const PS := preload("res://scripts/profile_screen.gd")
const Outfit := preload("res://scripts/outfit.gd")
const RANKS := preload("res://scripts/ranks.gd")
const RTS := preload("res://scripts/rank_temporada.gd")
const RED := Color(0.9, 0.1, 0.12)
const RED_D := Color(0.38, 0.03, 0.05)
const GOLD := Color(1.0, 0.78, 0.25)
const INK := Color(0.03, 0.03, 0.04, 0.88)
const GREY := Color(0.7, 0.72, 0.76)
const GREEN := Color(0.3, 0.85, 0.42)

var main
var res := {}                 # resultado (vitória/derrota, colocação, modo, mapa, duração)
var win := false
var state := "loss"           # win · loss · out (saiu antes do fim, equipe ainda jogando)
var root: Control
var vs := Vector2.ZERO
var RW := 0.0
var _go_txt := ""
var RX := 0.0
var X0 := 0.0
var _rank_box: Control
var _rm_box: Control
var _stats_box: Control
var _mvp_box: Control
var _char_vp: SubViewport
var _char: Node3D
var _btn_go: Panel
var _btn_go_l: Label
var _btn_go_s: Label
var _toast: Control
var _sig := ""
var _mvp := ""
var _rw := {}                   # recompensas (a faixa de baixo é refeita quando o MVP muda)
var _ban_root: Control          # faixa de baixo (parabéns / recompensas)
var _ban_key := ""
var _show := ""               # de quem é o painel de desempenho
var _list: Array = []
var _cam: Camera3D
var _cam_a := 0.0
var _cam_p := Vector3.ZERO
var _soc: Node
var _rm_on := false           # mostrando o painel da nova partida
var _searching := false
var _search_t := 0.0
var _count_t := -1.0          # dono: contagem para começar (todos prontos)
var _launching := false
var _t := 0.0
var _pub_t := 0.0
var _msg := ""
var _msg_t := 0.0
var _roster := []
var _was_ready := false        # eu estava PRONTO na equipe (se a equipe acabar, continuo querendo jogar)

func show_result(st: Dictionary) -> void:
	layer = 30
	main = get_parent()
	res = st
	win = bool(st.win)
	state = String(st.get("state", "win" if win else "loss"))
	if main.get("hud"):
		main.hud.visible = false
		main.hud.set_process_input(false)
	var p = main.get("player")
	if p:
		p.move_in = Vector2.ZERO
		p.set_sprint(false)
		if p.gun:
			p.gun.trigger = false
	var rw := _save_profile(st)
	_soc = Game.tree().root.get_node_or_null("Social")
	if _soc:
		_soc.publish_card()                 # amigos veem os números novos da conta
		_soc.go_cb = func(d: Dictionary): _team_go(d)
		_soc.on_team_msg = func(t: String): _say(t)
		_roster = _soc.members().duplicate()
	_world_bg()
	_ui(rw)
	var rr: Dictionary = rw.get("rr", {}) if rw.get("rr", {}) is Dictionary else {}
	if bool(rw.get("rk", false)) and not rr.is_empty() and not bool(rr.get("ja", false)):
		get_tree().create_timer(0.9).timeout.connect(_rank_card.bind(rw))   # pontos da temporada (depois a patente da conta)
	elif int(rw.lv) > int(rw.lvl0):
		get_tree().create_timer(0.9).timeout.connect(_rank_up.bind(int(rw.lv)))

## número com sinal ("+35", "-12", "0"): os pontos da Ranqueada sobem e descem
static func _sinal(n: int) -> String:
	return ("+%d" % n) if n > 0 else str(n)

static func _cor_pts(n: int) -> Color:
	return GREEN if n > 0 else (Color(1.0, 0.32, 0.3) if n < 0 else GREY)

## cartão da Ranqueada: quantos pontos a partida deu ou tirou (colocação, abates e a proteção da patente) e a
## patente da temporada depois dela. Toque fecha (some sozinho em 5 s); depois vem a promoção da conta, se houver.
func _rank_card(rw: Dictionary) -> void:
	var rr: Dictionary = rw.rr
	var vs := get_viewport().get_visible_rect().size
	var p0 := int(rr.get("p0", 0))
	var p1 := int(rr.get("p", 0))
	var d := int(rr.get("d", 0))
	var lv0: int = RTS.nivel(p0)
	var lv1: int = RTS.nivel(p1)
	var col: Color = RTS.cor(p1)
	var ov := Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ov)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(dim)
	var W := 600.0
	# a altura segue o que entra: as linhas de onde vieram os pontos e a frase de subiu/caiu
	var n_lin := 3 if int(rr.get("pp", 0)) > 0 else 2
	var Hh := 240.0 + n_lin * 32.0 + (40.0 if lv1 != lv0 else 0.0) + 44.0
	var bx := DZUI.panel(ov, (vs - Vector2(W, Hh)) * 0.5, Vector2(W, Hh), Color(0.05, 0.05, 0.06, 1.0), 6, Color(col, 0.85))
	bx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bx.pivot_offset = Vector2(W, Hh) * 0.5
	var faixa := ColorRect.new()                    # faixa da cor da patente no topo
	faixa.color = col
	faixa.size = Vector2(W, 4)
	faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bx.add_child(faixa)
	var hd := DZUI.label(bx, "", Vector2(0, 16), 16, GREY, false, true)
	hd.size.x = W
	hd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hd.text = Game.tu(Game.t("RANQUEADA  ·  PATENTE DA TEMPORADA"))
	DZUI.cabe(hd, W - 30)
	var im := TextureRect.new()
	im.texture = RTS.icone(p1)
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.size = Vector2(150, 150)
	im.position = Vector2(26, 50)
	im.pivot_offset = im.size * 0.5
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bx.add_child(im)
	im.visible = im.texture != null
	var ix := 196.0 if im.texture != null else 30.0    # patente ainda sem imagem: o nome e os pontos ficam no lugar dela
	var nm := DZUI.label(bx, String(RTS.titulo(p1)).to_upper(), Vector2(ix, 50), 34, col, true)
	DZUI.cabe(nm, W - ix - 20.0)
	var num := DZUI.label(bx, "0", Vector2(ix, 88), 66, _cor_pts(d), true)
	var pt := DZUI.label(bx, "PONTOS", Vector2(ix + 4.0, 168), 16, GREY, false, true)
	var fnum: Font = num.get_theme_font("font")
	var fpt: Font = pt.get_theme_font("font")
	var pt_y := 140.0
	if fnum and fpt:                        # "PONTOS" na linha de base do número grande
		pt_y = 88.0 + fnum.get_ascent(66) - fpt.get_ascent(16)
	var go_x := func():
		pt.position.x = ix + 4.0 + maxf(num.get_minimum_size().x + 12.0, 0.0)
		pt.position.y = pt_y
	go_x.call()
	# barra da patente (até a próxima); na última, cheia
	var pr: Array = RTS.progresso(p1)
	var bw := W - ix - 26.0
	var bar0 := DZUI.panel(bx, Vector2(ix, 186), Vector2(bw, 10), Color(1, 1, 1, 0.12), 5, Color(0, 0, 0, 0))
	bar0.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar1 := DZUI.panel(bar0, Vector2.ZERO, Vector2(maxf(10.0, bw * float(pr[2])), 10), col, 5, Color(0, 0, 0, 0))
	bar1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bl := DZUI.label(bx, "", Vector2(ix, 198), 14, GREY, false, true)
	bl.size.x = bw
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bl.text = Game.t("PATENTE MÁXIMA") if lv1 >= RTS.MAX else (Game.t("%d / %d PARA A PRÓXIMA") % [int(pr[0]), int(pr[1])])
	DZUI.cabe(bl, bw)
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.12)
	sep.size = Vector2(W - 52, 1)
	sep.position = Vector2(26, 228)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bx.add_child(sep)
	# de onde vieram os pontos
	var linhas := []
	var pl := int(res.get("place", 0))
	if String(res.get("state", "")) == "out":
		pl = 0
	linhas.append([(Game.t("COLOCAÇÃO #%d DE %d") % [pl, int(res.get("total", 0))]) if pl > 0 else Game.t("COLOCAÇÃO"), int(rr.get("pc", 0)), false])
	linhas.append([Game.t("ABATES: %d") % int(res.get("kills", 0)) + ((Game.t(" (CONTAM ATÉ %d)") % RTS.ABATES_MAX) if int(res.get("kills", 0)) > RTS.ABATES_MAX else ""), int(rr.get("pk", 0)), false])
	if int(rr.get("pp", 0)) > 0:
		linhas.append([Game.t("PROTEÇÃO DA PATENTE"), int(rr.pp), true])
	var y := 240.0
	for ln in linhas:
		var a := DZUI.label(bx, String(ln[0]), Vector2(30, y), 18, Color.WHITE, false, true)
		DZUI.cabe(a, W - 170)
		var v := DZUI.label(bx, _sinal(int(ln[1])), Vector2(W - 150, y - 2), 22, GOLD if bool(ln[2]) else _cor_pts(int(ln[1])), true)
		v.size.x = 120
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var fa: Font = a.get_theme_font("font")
		var fv: Font = v.get_theme_font("font")
		if fa and fv:                       # o número na mesma linha de base do texto
			v.position.y = y + fa.get_ascent(a.get_theme_font_size("font_size")) - fv.get_ascent(22)
		y += 32.0
	var stx := ""
	var stc := GREY
	if lv1 > lv0:
		stx = "SUBIU DE PATENTE!"
		stc = GREEN
	elif lv1 < lv0:
		stx = "CAIU DE PATENTE"
		stc = Color(1.0, 0.32, 0.3)
	var stl := DZUI.label(bx, "", Vector2(0, Hh - 64), 22, stc, true)
	stl.size.x = W
	stl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stl.text = stx
	var tq := DZUI.label(bx, "", Vector2(0, Hh - 28), 13, Color(1, 1, 1, 0.45), false, true)
	tq.size.x = W
	tq.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tq.text = Game.t("Toque para continuar")
	# entrada: o cartão cresce um pouco e o número conta até o resultado
	bx.modulate.a = 0.0
	bx.scale = Vector2(0.92, 0.92)
	var tw := ov.create_tween()
	tw.tween_property(bx, "modulate:a", 1.0, 0.18)
	tw.parallel().tween_property(bx, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(f: float):
		if is_instance_valid(num):
			num.text = _sinal(int(round(d * f)))
			go_x.call(), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if lv1 != lv0:
		tw.tween_property(im, "scale", Vector2(1.12, 1.12), 0.12)
		tw.tween_property(im, "scale", Vector2.ONE, 0.16)
	var lv_conta := int(rw.lv)
	var sobe_conta := lv_conta > int(rw.lvl0)
	var shut := func():
		if is_instance_valid(ov) and not ov.has_meta("bye"):
			ov.set_meta("bye", true)
			var t := ov.create_tween()
			t.tween_property(ov, "modulate:a", 0.0, 0.2)
			t.tween_callback(ov.queue_free)
			if sobe_conta:
				get_tree().create_timer(0.25).timeout.connect(_rank_up.bind(lv_conta))
	DZUI.hit(ov, shut, "fechar")
	var tm := Timer.new()                   # fecha sozinho; o relógio vai embora junto com o cartão
	tm.one_shot = true
	tm.wait_time = 5.0
	tm.autostart = true
	tm.process_mode = Node.PROCESS_MODE_ALWAYS
	tm.timeout.connect(shut)
	ov.add_child(tm)

## promoção de patente: o brasão surge grande, perto da tela, e vem rápido até o lugar dele e BATE
## (tremor, onda de luz, raios). O som (assets/sfx/ui/promo_patente.ogg) acompanha: aparece, vem chegando, bate.
const PROMO_HIT := 0.55          # momento da batida (igual ao do som)
func _rank_up(lv: int) -> void:
	var vs := get_viewport().get_visible_rect().size
	var ov := Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ov)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(dim)
	var col: Color = RANKS.color(lv)
	var c := vs * 0.5 + Vector2(0, -30)
	var stage := Control.new()                      # tudo o que treme na batida
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.size = vs
	ov.add_child(stage)
	var glow := Control.new()                       # raios atrás do brasão (aparecem na batida)
	glow.position = c
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(glow)
	glow.draw.connect(func():
		for k in 16:
			var a := k * TAU / 16.0
			var w := 0.07
			glow.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a - w) * 360.0,
				Vector2.from_angle(a + w) * 360.0]), Color(col, 0.13))
		glow.draw_circle(Vector2.ZERO, 125.0, Color(col, 0.16)))
	glow.modulate.a = 0.0
	glow.scale = Vector2(0.6, 0.6)
	var ring := Control.new()                       # onda de luz da batida
	ring.position = c
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(ring)
	ring.draw.connect(func():
		ring.draw_arc(Vector2.ZERO, 120.0, 0, TAU, 64, Color(col.lightened(0.4), 0.9), 10.0, true))
	ring.modulate.a = 0.0
	var im := TextureRect.new()
	im.texture = RANKS.icon(lv)
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.size = Vector2(230, 230)
	im.position = c - im.size * 0.5
	im.pivot_offset = im.size * 0.5
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(im)
	var flash := ColorRect.new()                    # clarão da batida
	flash.color = Color(1, 1, 1, 0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(flash)
	var t1 := DZUI.label(stage, "NOVA PATENTE DA CONTA", Vector2(0, c.y + 122), 22, GOLD, false, true)
	var t2 := DZUI.label(stage, RANKS.title(lv).to_upper(), Vector2(0, c.y + 148), 46, col, true)
	for l in [t1, t2]:
		l.size.x = vs.x
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.modulate.a = 0.0
	# som
	var snd := AudioStreamPlayer.new()
	snd.stream = load("res://assets/sfx/ui/promo_patente.ogg")
	snd.volume_db = -2.0
	ov.add_child(snd)
	snd.play()
	# 1) surge grande, colado na tela
	im.scale = Vector2(3.4, 3.4)
	im.modulate.a = 0.0
	im.rotation = 0.12
	var tw := ov.create_tween()
	tw.tween_property(im, "modulate:a", 1.0, 0.08)
	# 2) vem rápido até o lugar (acelerando)
	tw.parallel().tween_property(im, "scale", Vector2(0.94, 0.94), PROMO_HIT).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(im, "rotation", 0.0, PROMO_HIT).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	# 3) BATE: quica, clarão, onda, raios, tremor, nome
	tw.tween_property(im, "scale", Vector2(1.06, 1.06), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(flash, "color:a", 0.35, 0.03)
	tw.parallel().tween_property(ring, "modulate:a", 1.0, 0.02)
	tw.parallel().tween_property(glow, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(glow, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(im, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(flash, "color:a", 0.0, 0.3)
	tw.parallel().tween_property(ring, "scale", Vector2(2.6, 2.6), 0.45).from(Vector2(0.9, 0.9)).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.45)
	tw.parallel().tween_property(t1, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(t2, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(t2, "position:y", t2.position.y, 0.25).from(t2.position.y + 18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	get_tree().create_timer(PROMO_HIT).timeout.connect(func():
		if not is_instance_valid(stage):
			return
		var sh := stage.create_tween()             # tremor curto que vai parando
		for k in 8:
			var amp := 16.0 * (1.0 - k / 8.0)
			sh.tween_property(stage, "position", Vector2(randf_range(-amp, amp), randf_range(-amp, amp)), 0.03)
		sh.tween_property(stage, "position", Vector2.ZERO, 0.04)
		var gt := glow.create_tween().set_loops()
		gt.tween_property(glow, "rotation", TAU, 14.0).from(0.0))
	var shut := func():
		if is_instance_valid(ov) and not ov.has_meta("bye"):
			ov.set_meta("bye", true)
			var t := ov.create_tween()
			t.tween_property(ov, "modulate:a", 0.0, 0.25)
			t.tween_callback(ov.queue_free)
	DZUI.hit(ov, shut, "fechar")
	get_tree().create_timer(3.6).timeout.connect(shut)

# ---------------- perfil (uma vez) ----------------
## O que cada modo vale: patente (a da conta e a do ranking da temporada) só no Clássico Ranqueado; XP do Passe e
## missões só no Clássico (ranqueado ou normal); Contra Squad, Duelo e Treino dão só dinheiro e estatísticas.
func _save_profile(st: Dictionary) -> Dictionary:
	if bool(st.get("sala", false)):
		# sala personalizada: partida entre amigos, sem dinheiro, XP, missões, ranking nem números da conta
		var l0 := int(Game.profile.get("level", 1))
		return {"xp": 0, "coins": 0, "lvl0": l0, "lv": l0, "rp": 0, "bp": 0, "rk": false, "br": false, "sala": true}
	var place: int = int(st.place)
	var total: int = int(st.total)
	var kills: int = int(st.kills)
	var br := String(st.get("tab", "br")) == "br"
	var rk: bool = br and bool(st.get("ranked", false)) and RTS.pode_ranqueada()
	if not rk and br and String(st.get("rid", "")) != "" and String(RTS.pend().get("id", "")) == String(st.get("rid", "")):
		rk = true                          # começou valendo pontos (desconto da largada): termina valendo também
	var xp := (50 + kills * 30 + (int(float(total - place) * 1.5) if place > 0 else 0) + (150 if win else 0)) if rk else 0
	var coins := 5 + kills * 4 + (40 if win else (maxi(0, 12 - place) if place > 0 else 0))
	var P: Dictionary = Game.profile
	var lvl0 := int(P.level)
	P.matches = int(P.matches) + 1
	P.kills = int(P.kills) + kills
	if win:
		P.wins = int(P.wins) + 1
	P.coins = int(P.coins) + coins
	var lv := lvl0
	if rk:
		lv = RANKS.add_xp(P, xp)           # patentes (Recruta I a Dead Lord V)
	# pontos da temporada (rank_temporada.gd): a colocação dá ou TIRA pontos conforme a patente; os abates somam.
	# A partida já descontou o pior resultado na largada (main.gd): aqui ele volta e entra o de verdade.
	var rid := String(st.get("rid", ""))
	var rp := 0
	var ab := false                    # saiu vivo no meio: abandono (fica o desconto da largada)
	var ja := false                    # já fechada antes (outra partida começou primeiro): o histórico já tem os pontos
	var rr := {}
	if rk:
		if String(st.get("state", "")) == "out" and bool(st.get("vivo", false)):
			ab = true
			if rid != "":
				var pd: Dictionary = RTS.abandono_fim("", rid, false)
				ja = pd.is_empty()
				rp = int(pd.get("d", 0))
			else:
				rr = RTS.fechar("", 0, total, 0)
				rp = int(rr.d)
		else:
			var pr := place
			if String(st.get("state", "")) == "out":
				pr = int(st.get("pl_min", 0))       # saiu morto com a equipe jogando: vale a colocação em que caiu
			rr = RTS.fechar(rid, pr, total, kills)
			rp = int(rr.d)
			ja = bool(rr.get("ja", false))
		if ja:
			rp = 0                          # esta partida já tinha sido fechada como abandono (o desconto ficou)
	if place > 0 and place <= 10:
		P["top10"] = int(P.get("top10", 0)) + 1
	P["best_kills"] = maxi(int(P.get("best_kills", 0)), kills)
	P["hs"] = int(P.get("hs", 0)) + int(st.get("hs", 0))
	P["dmg_total"] = int(P.get("dmg_total", 0)) + int(st.get("dmg", 0))
	P["time_total"] = int(P.get("time_total", 0)) + int(st.get("time", 0))
	P["dist_total"] = int(P.get("dist_total", 0)) + int(st.get("dist", 0))
	var H: Array = P.get("history", []) if P.get("history", []) is Array else []
	if rk and rid != "":
		# a mesma partida já entrou no histórico como abandono (outra partida começou antes desta fechar): fica uma só
		for i in range(H.size() - 1, -1, -1):
			if H[i] is Dictionary and String((H[i] as Dictionary).get("rid", "")) == rid:
				if ja:
					rp = int((H[i] as Dictionary).get("rp", 0))
					ab = ab or bool((H[i] as Dictionary).get("ab", false))
				H.remove_at(i)
	var he := {"t": int(Time.get_unix_time_from_system()), "tab": String(st.get("tab", "br")), "team": String(st.get("team", "squad")),
		"map": String(st.get("map", "")), "place": place, "total": total, "kills": kills, "dmg": int(st.get("dmg", 0)),
		"time": int(st.get("time", 0)), "win": win, "rp": rp, "rk": rk}
	if ab:
		he["ab"] = true
	if rk and rid != "":
		he["rid"] = rid
	H.push_front(he)
	P["history"] = H.slice(0, 20)
	var bp := 0
	if br:
		load("res://scripts/missions.gd").record(st, win)
		bp = load("res://scripts/battle_pass.gd").record_match(st, win)      # XP do Passe de Batalha
	# pontos do clã (scripts/cla.gd): Clássico vale mais, Contra Squad menos, treino nada. Ficam guardados no perfil
	# ("cla_px") e sobem para o clã em lotes (sem internet agora, sobem depois)
	var clp := 0
	var kc: Node = Game.tree().root.get_node_or_null("Cla")   # (main.leave_to_lobby usa esta tela fora da árvore)
	if kc and kc.tem_cla():
		clp = int(load("res://scripts/cla.gd").pontos_partida(String(st.get("tab", "br")), kills, place, win))
		kc.ganhar_pontos(clp)
	# DZ ROYALE: vencer no Clássico vale Cartão DZ Comum (quantos: configuração do DZ ROYALE; 0 = desligado)
	var dzc := 0
	if br and win:
		dzc = int(load("res://scripts/dz_royale/dzr_config.gd").fonte("vitoria_br"))
		if dzc > 0:
			load("res://scripts/dz_royale/dzr.gd").ganhar_cartoes(dzc, 0, "vitoria")
	Game.save()
	return {"xp": xp, "coins": coins, "lvl0": lvl0, "lv": lv, "rp": rp, "bp": bp, "rk": rk, "br": br, "cl": clp, "dzc": dzc,
		"rr": rr, "ab": ab}

# ---------------- fundo: a ilha da partida ----------------
func _world_bg() -> void:
	var p = main.get("player")
	_cam_p = p.global_position if p else Vector3.ZERO
	_cam = Camera3D.new()
	main.add_child(_cam)
	_cam.fov = 62.0
	_cam.far = 1500.0
	_cam_a = p.model.rotation.y if p else 0.0
	_cam.make_current()
	var env: Environment = main.get("env")
	var sun: DirectionalLight3D = main.get("sun")
	if env:
		# a neblina da partida é por distância (visao.gd): o clima do fim imita a exponencial de antes sem trocar o modo
		var V = load("res://scripts/visao.gd")
		if win:
			env.fog_light_color = Color(0.95, 0.52, 0.34)
			V.neblina_exp(env, 0.006)
		else:
			env.fog_light_color = Color(0.26, 0.24, 0.27)
			V.neblina_exp(env, 0.014)
			env.ambient_light_energy = 0.3
	if sun:
		sun.light_color = Color(1.0, 0.72, 0.55) if win else Color(0.75, 0.75, 0.82)
		# o fator do sol da qualidade gráfica (graficos.gd: Baixa, sem sombra) continua valendo
		sun.light_energy = (1.25 if win else 0.45) * float(sun.get_meta(&"graf_sol", 1.0))
	_cam_tick(0.0)

func _cam_tick(dt: float) -> void:
	if _cam == null:
		return
	_cam_a += dt * (0.045 if win else 0.025)
	var h := 7.5 if win else 2.6
	_cam.global_position = _cam_p + Vector3(0, h, 0)
	_cam.rotation = Vector3(deg_to_rad(-7.0 if win else -3.0), _cam_a, 0)

# ---------------- montagem ----------------
func _ui(rw: Dictionary) -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	vs = root.get_viewport_rect().size
	RW = clampf(vs.x * 0.44, 600.0, 720.0)
	RX = vs.x - RW - 18.0
	X0 = RX - 368.0
	_grade()
	_particles()
	_header()
	_character_view()
	_list = MR.members(main)
	_sig = _signature(_list)
	var R := MR.ranked(_list)
	_mvp = String(R[0].id) if not R.is_empty() else String(Game.profile.id)
	_title()
	_show = String(Game.profile.id)
	_mvp_box = Control.new()
	_mvp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_mvp_box)
	_stats_box = Control.new()
	_stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_stats_box)
	_rank_box = Control.new()
	_rank_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_rank_box)
	_rm_box = Control.new()
	_rm_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rm_box.visible = false
	root.add_child(_rm_box)
	_fill_mvp(true)
	_fill_stats(true)
	_fill_rank(true)
	_rw = rw
	_banner(rw)
	_buttons()
	_set_char(_member(_mvp))
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.35)

## cor do fundo: vitória quente e viva; derrota sem cor e escura; vinheta e faixas escuras atrás dos painéis
func _grade() -> void:
	var cr := ColorRect.new()
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform float sat = 1.0;
uniform vec3 tint = vec3(1.0);
uniform float dark = 0.0;
uniform float vig = 0.6;
void fragment() {
	vec3 c = texture(scr, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat) * tint;
	c = (c - 0.5) * 1.12 + 0.5;
	vec2 q = SCREEN_UV - 0.5;
	c *= 1.0 - dot(q, q) * vig;
	c *= 1.0 - dark;
	COLOR = vec4(c, 1.0);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	if win:
		m.set_shader_parameter("sat", 1.1)
		m.set_shader_parameter("tint", Vector3(1.08, 0.82, 0.78))
		m.set_shader_parameter("dark", 0.28)
	else:
		m.set_shader_parameter("sat", 0.12)
		m.set_shader_parameter("tint", Vector3(0.92, 0.86, 0.88))
		m.set_shader_parameter("dark", 0.42)
		m.set_shader_parameter("vig", 1.4)
	cr.material = m
	root.add_child(cr)
	# escuro atrás do personagem (esquerda) e atrás do ranking (direita)
	for side in 2:
		var tr := TextureRect.new()
		var gt := GradientTexture2D.new()
		var g := Gradient.new()
		g.set_color(0, Color(0.0, 0.0, 0.0, 0.75))
		g.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
		gt.gradient = g
		gt.fill_from = Vector2(0, 0) if side == 0 else Vector2(1, 0)
		gt.fill_to = Vector2(1, 0) if side == 0 else Vector2(0, 0)
		tr.texture = gt
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var w := X0 + 100.0 if side == 0 else RW + 160.0
		tr.size = Vector2(w, vs.y)
		tr.position = Vector2(0 if side == 0 else vs.x - w, 0)
		root.add_child(tr)
	# brilho vermelho embaixo (fogo da batalha)
	var gl := TextureRect.new()
	var gt2 := GradientTexture2D.new()
	gt2.fill = GradientTexture2D.FILL_RADIAL
	gt2.fill_from = Vector2(0.5, 1.0)
	gt2.fill_to = Vector2(1.0, 0.4)
	var g2 := Gradient.new()
	g2.set_color(0, Color(RED.r, RED.g * 0.6, 0.05, 0.45 if win else 0.3))
	g2.set_color(1, Color(RED.r, 0.05, 0.05, 0.0))
	gt2.gradient = g2
	gl.texture = gt2
	gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gl.position = Vector2(0, vs.y * 0.45)
	gl.size = Vector2(vs.x * 0.6, vs.y * 0.55)
	root.add_child(gl)

func _soft_dot() -> Texture2D:
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = g
	return gt

## vitória: brasas subindo; derrota: cinzas caindo e fumaça arrastando embaixo
func _particles() -> void:
	var dot := _soft_dot()
	var p := CPUParticles2D.new()
	p.texture = dot
	p.amount = 46
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(vs.x * 0.55, 10)
	p.position = Vector2(vs.x * 0.5, vs.y + 10 if win else -10.0)
	p.direction = Vector2(0, -1 if win else 1)
	p.spread = 25.0
	p.gravity = Vector2(0, 0)
	p.initial_velocity_min = 40.0 if win else 25.0
	p.initial_velocity_max = 110.0 if win else 60.0
	p.scale_amount_min = 0.06
	p.scale_amount_max = 0.18
	p.color = Color(1.0, 0.55, 0.18, 0.9) if win else Color(0.75, 0.74, 0.74, 0.55)
	root.add_child(p)
	var sm := CPUParticles2D.new()
	sm.texture = dot
	sm.amount = 14
	sm.lifetime = 9.0
	sm.preprocess = 9.0
	sm.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sm.emission_rect_extents = Vector2(vs.x * 0.5, 30)
	sm.position = Vector2(vs.x * 0.5, vs.y - 20)
	sm.direction = Vector2(1, -0.15)
	sm.spread = 15.0
	sm.gravity = Vector2.ZERO
	sm.initial_velocity_min = 12.0
	sm.initial_velocity_max = 30.0
	sm.scale_amount_min = 3.0
	sm.scale_amount_max = 6.0
	sm.color = Color(0.5, 0.08, 0.06, 0.16) if win else Color(0.2, 0.2, 0.22, 0.32)
	root.add_child(sm)

func _header() -> void:
	var top := Polygon2D.new()
	top.polygon = PackedVector2Array([Vector2(0, 0), Vector2(330, 0), Vector2(298, 62), Vector2(0, 62)])
	top.color = INK
	root.add_child(top)
	var red := Polygon2D.new()
	red.polygon = PackedVector2Array([Vector2(330, 0), Vector2(344, 0), Vector2(312, 62), Vector2(298, 62)])
	red.color = RED
	root.add_child(red)
	DZUI.logo(root, Vector2(18, 7), 48, 250)
	var idp := Polygon2D.new()
	idp.polygon = PackedVector2Array([Vector2(vs.x - 300, 0), Vector2(vs.x, 0), Vector2(vs.x, 52), Vector2(vs.x - 280, 52)])
	idp.color = INK
	root.add_child(idp)
	var il := DZUI.label(root, "ID: " + String(Game.profile.id), Vector2(vs.x - 270, 8), 26, Color.WHITE, true)
	il.size = Vector2(250, 36)
	il.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

# ---------------- personagem do MVP (3D, à parte) ----------------
func _character_view() -> void:
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.position = Vector2(0, 52)
	svc.size = Vector2(X0 + 40.0, vs.y - 52 - 118)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(svc)
	_char_vp = SubViewport.new()
	_char_vp.own_world_3d = true
	_char_vp.transparent_bg = true
	_char_vp.msaa_3d = Viewport.MSAA_DISABLED   # MSAA estraga rosto e cabelo no celular
	svc.add_child(_char_vp)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.5, 0.52)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	_char_vp.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 30.0
	var aspect := svc.size.x / maxf(1.0, svc.size.y)
	cam.position = Vector3(0, 0.98, 4.0 if aspect > 0.75 else 4.6)
	cam.look_at_from_position(cam.position, Vector3(0, 0.92, 0))
	_char_vp.add_child(cam)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 35, 0)
	key.light_energy = 1.3 if win else 0.8
	key.light_color = Color(1.0, 0.9, 0.82)
	_char_vp.add_child(key)
	var rim := OmniLight3D.new()                    # luz vermelha por trás (contorno)
	rim.position = Vector3(-0.8, 1.6, -1.4)
	rim.light_color = RED
	rim.light_energy = 3.0
	rim.omni_range = 4.0
	_char_vp.add_child(rim)
	var rim2 := OmniLight3D.new()
	rim2.position = Vector3(1.0, 1.2, -1.2)
	rim2.light_color = Color(1.0, 0.6, 0.3) if win else Color(0.6, 0.65, 0.8)
	rim2.light_energy = 2.0
	rim2.omni_range = 4.0
	_char_vp.add_child(rim2)
	# sombra no chão
	var sh := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	sh.mesh = q
	sh.rotation_degrees.x = -90
	sh.position.y = 0.01
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _soft_dot()
	sm.albedo_color = Color(0, 0, 0, 0.7)
	sh.material_override = sm
	_char_vp.add_child(sh)

## veste o personagem do MVP com a roupa que ele usou na partida
func _set_char(m: Dictionary) -> void:
	if _char and is_instance_valid(_char):
		_char.queue_free()
	var mine_ := String(m.get("id", "")) == String(Game.profile.id)
	_char = DZChar.make(DZChar.mine() if mine_ else String(m.get("c", "m")))
	_char_vp.add_child(_char)
	_char.rotation.y = 0.18
	if String(m.get("id", "")) == String(Game.profile.id):
		Outfit.apply_all(_char)
	else:
		Outfit.apply(_char, String(m.get("o", "")))
		Outfit.apply_pants(_char, String(m.get("p", "")))
		if String(m.get("t", "")) != "":
			Outfit.apply_shoes(_char, String(m.get("t", "")))
		Outfit.apply_acc_code(_char, String(m.get("ac", "")))
	var ap: AnimationPlayer = _char.get_node_or_null("DZAnim")
	if ap == null:
		return
	if not win and ap.has_animation("CrouchIdle"):
		ap.play("CrouchIdle")
	elif ap.has_animation("Idle"):
		ap.play("Idle")
	var s0: Vector3 = _char.scale              # o tamanho certo do modelo (1,8 m)
	_char.scale = s0 * 0.92
	var tw := _char.create_tween()
	tw.tween_property(_char, "scale", s0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------------- título ----------------
func _title() -> void:
	var T := "VITÓRIA" if win else ("ELIMINADO" if state == "out" else "DERROTA")
	var box := Control.new()
	box.position = Vector2(RX, 46)
	box.size = Vector2(RW, 210)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	# faixa vermelha atrás do título
	var sl := Polygon2D.new()
	sl.polygon = PackedVector2Array([Vector2(40, 70), Vector2(RW, 52), Vector2(RW - 30, 118), Vector2(10, 128)])
	sl.color = Color(RED.r, RED.g, RED.b, 0.55 if win else 0.35)
	box.add_child(sl)
	if not win and int(res.get("place", 0)) > 0:
		# derrota: a colocação enorme e apagada atrás
		var big := DZUI.label(box, "#%d" % int(res.place), Vector2(RW - 300, -30), 200, Color(1, 1, 1, 0.07), true)
		big.size = Vector2(300, 220)
		big.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var t := DZUI.label(box, T, Vector2(0, -6), 118 if T.length() <= 7 else 96, Color.WHITE, true)
	t.size = Vector2(RW, 140)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_constant_override("outline_size", 10)
	t.add_theme_color_override("font_outline_color", RED_D if win else Color(0.2, 0.02, 0.03))
	t.material = _metal()
	t.pivot_offset = Vector2(RW * 0.5, 70)
	t.scale = Vector2(1.7, 1.7)
	t.modulate.a = 0.0
	var tw := t.create_tween().set_parallel()
	tw.tween_property(t, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(t, "modulate:a", 1.0, 0.25)
	# frase
	var sub := RichTextLabel.new()
	sub.bbcode_enabled = true
	sub.fit_content = true
	sub.scroll_active = false
	sub.autowrap_mode = TextServer.AUTOWRAP_OFF
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.add_theme_font_override("normal_font", Game.font_title)
	sub.add_theme_font_size_override("normal_font_size", 30)
	sub.add_theme_constant_override("outline_size", 6)
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	sub.position = Vector2(0, 136)
	sub.size = Vector2(RW, 40)
	sub.name = "SUB"
	box.add_child(sub)
	_sub_text(sub)
	# modo · mapa · colocação · duração
	var d := int(res.get("dur", 0))
	var bits := []
	if int(res.get("place", 0)) > 0:
		bits.append("#%d/%d" % [int(res.place), int(res.total)])
	bits.append(String(Game.TAB_N.get(String(res.get("tab", "br")), "Battle Royale")))
	bits.append(String(Game.TEAM_N.get(String(res.get("team", "solo")), "")))
	if String(res.get("map", "")) != "":
		bits.append(String(res.map))
	bits.append("%d:%02d" % [d / 60, d % 60])
	var info := DZUI.label(box, "  ·  ".join(bits), Vector2(0, 178), 18, GREY, false, true)
	info.size = Vector2(RW, 26)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_constant_override("outline_size", 4)
	info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))

func _sub_text(sub: RichTextLabel) -> void:
	var me_mvp := _mvp_is_me() and _mvp_ok()
	var team := _list.size() > 1
	var s := ""
	if state == "out":
		s = "Você saiu antes do fim · [color=#ff3b3b]sua equipe continua na partida[/color]"
	elif win:
		if me_mvp and team:
			s = "Você foi o destaque [color=#ff3b3b]da equipe![/color]"
		elif team:
			s = "Sua equipe [color=#ff3b3b]dominou a ilha![/color]"
		else:
			s = "Último [color=#ff3b3b]de pé![/color]"
	else:
		var k := String(res.get("killer", ""))
		if k == "zona":
			s = "Eliminado [color=#ff3b3b]pela zona[/color]"
		elif k == "agua":
			s = "Eliminado [color=#ff3b3b]afogado[/color]"
		elif k == "|veiculo":
			s = "Eliminado [color=#ff3b3b]por um veículo[/color]"
		elif k == "|bombardeio":
			s = "Eliminado [color=#ff3b3b]pelo bombardeio[/color]"
		elif k != "":
			var parts := k.split("|")
			var wn := ""
			if parts.size() > 1 and parts[1] == "veiculo":
				wn = Game.t("atropelado")
			elif parts.size() > 1:
				wn = String(load("res://scripts/items.gd").WEAPONS.get(parts[1], {}).get("name", ""))
			s = Game.t("Eliminado por [color=#ff3b3b]%s[/color]%s") % [parts[0].replace("[", "("), ("  ·  " + wn) if wn != "" else ""]
		elif team:
			s = "Sua equipe [color=#ff3b3b]caiu[/color]"
		else:
			s = "Eliminado"                  # solo: não tem equipe
		if me_mvp and team:
			s += "  ·  você foi o MVP da equipe"
	sub.text = "[center]" + s + "[/center]"

## texto metálico (branco no alto, cinza no meio, branco embaixo)
func _metal() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float top = 0.0;
uniform float h = 140.0;
uniform vec3 a = vec3(1.0);
uniform vec3 b = vec3(0.62, 0.64, 0.68);
varying float y;
void vertex() { y = clamp((VERTEX.y - top) / h, 0.0, 1.0); }
void fragment() {
	vec4 t = texture(TEXTURE, UV) * COLOR;
	float k = smoothstep(0.35, 0.62, y);
	vec3 m = mix(a, b, k);
	m = mix(m, a * 0.95, smoothstep(0.72, 0.95, y));
	COLOR = vec4(t.rgb * m, t.a);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	if not win:
		m.set_shader_parameter("a", Vector3(0.85, 0.85, 0.88))
		m.set_shader_parameter("b", Vector3(0.42, 0.42, 0.46))
	return m

# ---------------- MVP (emblema, nome) ----------------
func _fill_mvp(anim: bool) -> void:
	for c in _mvp_box.get_children():
		c.queue_free()
	var m := _member(_mvp)
	var cx := X0 + 175.0
	var em := PS.emblem(_mvp_box, Vector2(cx - 66, 56), 132, GOLD if win else Color(0.75, 0.2, 0.2), "")
	if anim:
		em.pivot_offset = Vector2(66, 66)
		em.scale = Vector2.ZERO
		var tw := em.create_tween()
		tw.tween_interval(0.35)
		tw.tween_property(em, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var np := _skew_panel(_mvp_box, Vector2(cx - 140, 186), Vector2(280, 46), Color(0.05, 0.04, 0.05, 0.92), RED)
	# parceiro ainda jogando (ou o resultado dele chegando): ninguém é o MVP ainda
	var nl := DZUI.label(np, String(m.get("n", "?")).to_upper() if _mvp_ok() else "AGUARDANDO", Vector2(0, 0), 30, Color.WHITE, true)
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nl.size = Vector2(280, 46)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var rb := _skew_panel(_mvp_box, Vector2(cx - 120, 232), Vector2(240, 38), GOLD, Color(1, 0.95, 0.7))
	var solo_txt := ""
	if not win and _list.size() <= 1:            # solo: não tem equipe; a faixa mostra a colocação
		solo_txt = "#%d/%d" % [int(res.get("place", 0)), int(res.get("total", 0))] if int(res.get("place", 0)) > 0 else ""
		rb.visible = solo_txt != ""
	var rl := DZUI.label(rb, solo_txt if solo_txt != "" else ("MVP DA PARTIDA" if win else "MVP DA EQUIPE"), Vector2(0, 0), 24, Color("1a1206"), true)
	rl.size = Vector2(240, 38)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _skew_panel(parent: Control, pos: Vector2, size: Vector2, col: Color, border: Color) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.skew = Vector2(0.18, 0)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(2)
	p.add_theme_stylebox_override("panel", sb)
	p.position = pos
	p.size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

# ---------------- desempenho ----------------
func _fill_stats(anim: bool) -> void:
	for c in _stats_box.get_children():
		c.queue_free()
	var m := _member(_show)
	var y0 := 284.0
	var w := 350.0
	var hd := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(RED.r, RED.g, RED.b, 0.85)
	sb.skew = Vector2(0.2, 0)
	hd.add_theme_stylebox_override("panel", sb)
	hd.position = Vector2(X0, y0)
	hd.size = Vector2(w, 30)
	_stats_box.add_child(hd)
	var me := String(m.get("id", "")) == String(Game.profile.id)
	var ht := DZUI.label(hd, ("SEU DESEMPENHO" if me else "DESEMPENHO · " + String(m.get("n", "")).to_upper()), Vector2(12, 1), 20, Color.WHITE, true)
	ht.clip_text = true
	ht.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ht.size = Vector2(w - 20, 28)
	var t := int(m.get("time", -1))
	var dist := int(m.get("dist", -1))
	var acc := float(m.get("acc", -1.0))
	var rows := [["skull", "ABATES", _n(int(m.get("kills", -1)))], ["assist", "ASSISTÊNCIAS", _n(int(m.get("as", -1)))],
		["burst", "DANO CAUSADO", _n(int(m.get("dmg", -1)))], ["aim", "PRECISÃO", ("%.1f%%" % acc).replace(".", Game.decimal()) if acc >= 0.0 else "N/D"],
		["clock", "TEMPO DE SOBREVIVÊNCIA", ("%d:%02d" % [t / 60, t % 60]) if t >= 0 else "N/D"],
		["pin", "DISTÂNCIA PERCORRIDA", Game.dist(dist) if dist >= 0 else "N/D"]]
	if bool(m.get("wait", false)):
		for r in rows:
			r[2] = "…"
	for i in rows.size():
		var r: Array = rows[i]
		var row := Panel.new()
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(0.04, 0.04, 0.05, 0.86) if i % 2 == 0 else Color(0.08, 0.08, 0.09, 0.86)
		rs.border_color = Color(1, 1, 1, 0.06)
		rs.border_width_bottom = 1
		row.add_theme_stylebox_override("panel", rs)
		row.position = Vector2(X0, y0 + 34 + i * 48)
		row.size = Vector2(w, 46)
		_stats_box.add_child(row)
		DZUI.icon(row, r[0], Vector2(12, 8), 30, RED)
		var l := DZUI.label(row, r[1], Vector2(54, 4), 16, Color.WHITE, false, true)
		l.size = Vector2(170, 40)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_constant_override("line_spacing", -4)
		var v := DZUI.label(row, r[2], Vector2(w - 140, 2), 32, Color.WHITE, true)
		v.size = Vector2(128, 42)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if anim:
			row.modulate.a = 0.0
			row.position.x -= 40
			var tw := row.create_tween().set_parallel()
			tw.tween_property(row, "modulate:a", 1.0, 0.25).set_delay(0.5 + i * 0.07)
			tw.tween_property(row, "position:x", X0, 0.3).set_delay(0.5 + i * 0.07).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _n(v: int) -> String:
	return str(v) if v >= 0 else "N/D"

# ---------------- ranking da equipe ----------------
func _fill_rank(anim: bool) -> void:
	for c in _rank_box.get_children():
		c.queue_free()
	var y0 := 262.0
	var hd := _skew_panel(_rank_box, Vector2(RX + 60, y0), Vector2(RW - 120, 44), Color(0.1, 0.02, 0.03, 0.92), RED)
	var hl := DZUI.label(hd, "RANKING DA EQUIPE" if _list.size() > 1 else "RANKING", Vector2(0, 0), 30, Color.WHITE, true)
	hl.size = Vector2(RW - 120, 44)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var R := MR.ranked(_list)
	var rh := 64.0 if R.size() <= 4 else 52.0
	var mn = main.get("mnet")
	for i in R.size():
		var m: Dictionary = R[i]
		var id := String(m.id)
		var first := i == 0
		var me := id == String(Game.profile.id)
		var row := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.14, 0.1, 0.03, 0.92) if first else Color(0.04, 0.04, 0.05, 0.88)
		sb.border_color = GOLD if first else (Color(1, 1, 1, 0.12) if not me else Color(RED.r, RED.g, RED.b, 0.7))
		sb.set_border_width_all(2 if first else 1)
		sb.skew = Vector2(0.06, 0)
		if first:
			sb.shadow_color = Color(1, 0.7, 0.1, 0.28)
			sb.shadow_size = 10
		row.add_theme_stylebox_override("panel", sb)
		row.position = Vector2(RX, y0 + 54 + i * (rh + 6))
		row.size = Vector2(RW, rh)
		_rank_box.add_child(row)
		DZUI.hit(row, func(): _pick(id))
		var solo_pl := int(res.get("place", 0)) if _list.size() <= 1 else 0
		_medal(row, Vector2(10, (rh - 50) * 0.5), 50, solo_pl if solo_pl > 0 else i + 1)
		# foto
		var av := DZUI.panel(row, Vector2(72, 4), Vector2(rh - 8, rh - 8), Color(0.12, 0.13, 0.16), 3, GOLD if first else Color(1, 1, 1, 0.3))
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if bool(m.get("bot", false)):
			DZUI.icon(av, "soldier", Vector2(8, 8), rh - 24, Color(0.75, 0.78, 0.82))
		else:
			var tr := TextureRect.new()
			tr.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(_pic(m), 0, 7))
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.position = Vector2(2, 2)
			tr.size = Vector2(rh - 12, rh - 12)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			av.add_child(tr)
		var nx := 72.0 + rh + 4
		var nm := String(m.get("n", id)).to_upper()
		var nl := DZUI.label(row, nm, Vector2(nx, (rh - 40) * 0.5), 28, GOLD.lightened(0.3) if first else Color.WHITE, true)
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.size = Vector2(RW * 0.34, 40)
		var tx := nx + minf(DZUI.largura(nl), RW * 0.34) + 12  # largura do nome já traduzido
		var tags := []
		if id == _mvp and _mvp_ok() and R.size() > 1:     # solo: sem MVP de uma pessoa só
			tags.append(["MVP", GOLD, Color("1a1206")])
		if me:
			tags.append(["VOCÊ", RED, Color.WHITE])
		if bool(m.get("bot", false)):
			tags.append(["IA", Color(0.3, 0.32, 0.36), Color.WHITE])
		for tg in tags:
			var tp := DZUI.panel(row, Vector2(tx, (rh - 28) * 0.5), Vector2(14 + Game.t(tg[0]).length() * 13, 28), tg[1], 3, Color(1, 1, 1, 0.3))
			tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var tl := DZUI.label(tp, tg[0], Vector2(0, -1), 20, tg[2], true)
			tl.size = tp.size
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tx += tp.size.x + 6
		# abates
		var kx := RW - 222.0
		DZUI.icon(row, "skull", Vector2(kx, (rh - 24) * 0.5), 24, Color(1, 1, 1, 0.55))
		var kl := DZUI.label(row, "…" if bool(m.get("wait", false)) else str(int(m.get("kills", 0))), Vector2(kx + 28, (rh - 44) * 0.5), 34, Color.WHITE, true)
		kl.size = Vector2(56, 44)
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		# curtir (só jogadores de verdade, não você)
		var lx := RW - 128.0
		if mn and not bool(m.get("bot", false)):
			var n: int = mn.like_count(id)
			if not me:
				var done: bool = mn.liked(id)
				var lb := DZUI.panel(row, Vector2(lx, (rh - 46) * 0.5), Vector2(56, 46), Color(RED.r, RED.g, RED.b, 0.9) if done else Color(1, 1, 1, 0.07), 4, RED if done else Color(1, 1, 1, 0.25))
				DZUI.icon(lb, "thumb", Vector2(12, 7), 32)
				DZUI.hit(lb, func(): _like(id), "confirmar")
			if n > 0:
				var cl := DZUI.label(row, str(n), Vector2(lx + 62, (rh - 30) * 0.5), 22, GOLD if n > 0 else GREY, true)
				cl.size = Vector2(50, 30)
		if bool(m.get("wait", false)):
			var wl := DZUI.label(row, "aguardando dados", Vector2(nx, rh - 22), 12, GREY)
			wl.size = Vector2(200, 16)
		if anim:
			row.modulate.a = 0.0
			var x1 := row.position.x
			row.position.x += 60
			var tw := row.create_tween().set_parallel()
			tw.tween_property(row, "modulate:a", 1.0, 0.25).set_delay(0.75 + i * 0.09)
			tw.tween_property(row, "position:x", x1, 0.35).set_delay(0.75 + i * 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _pic(m: Dictionary) -> int:
	if m.has("pic") and int(m.pic) >= 0 and String(m.id) == String(Game.profile.id):
		return int(Game.profile.get("pic", 0))
	if _soc:
		var c: Dictionary = _soc.card(String(m.id))
		if c.has("pic"):
			return int(c.pic)
	return int(m.get("pic", 0))

## medalha da posição (louros desenhados): 1 ouro, 2 prata, 3 bronze, resto cinza
func _medal(parent: Control, pos: Vector2, s: float, n: int) -> void:
	var c := Control.new()
	c.position = pos
	c.size = Vector2(s, s)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	var col: Color = [GOLD, Color(0.82, 0.85, 0.9), Color(0.85, 0.5, 0.25)][n - 1] if n <= 3 else Color(0.5, 0.52, 0.56)
	c.draw.connect(func():
		var o := Vector2(s, s) * 0.5
		c.draw_circle(o, s * 0.3, Color(0.06, 0.05, 0.04))
		c.draw_arc(o, s * 0.3, 0, TAU, 28, col, 2.0, true)
		# louros: folhinhas dos dois lados
		for side in [-1.0, 1.0]:
			for k in 6:
				var a: float = PI * 0.5 + side * (0.35 + k * 0.38)
				var p := o + Vector2(cos(a), sin(a)) * s * 0.42
				var dir := Vector2(cos(a + side * PI * 0.5), sin(a + side * PI * 0.5))
				var leaf := PackedVector2Array([p - dir * s * 0.07, p + Vector2(-dir.y, dir.x) * s * 0.035, p + dir * s * 0.07, p - Vector2(-dir.y, dir.x) * s * 0.035])
				c.draw_colored_polygon(leaf, col.darkened(0.1 * k / 6.0))
		var f: Font = Game.font_title
		var t := str(n)
		var fs := int(s * (0.5 if t.length() <= 1 else (0.42 if t.length() == 2 else 0.31)))
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(f, Vector2(o.x - w * 0.5, o.y + fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.25)))

func _like(id: String) -> void:
	var mn = main.get("mnet")
	if mn and mn.like(id):
		_fill_rank(false)
		_say("Curtida enviada")

func _pick(id: String) -> void:
	_show = id
	_fill_stats(false)

func _member(id: String) -> Dictionary:
	for m in _list:
		if String(m.id) == id:
			return m
	return _list[0] if not _list.is_empty() else {}

func _mvp_is_me() -> bool:
	return _mvp == String(Game.profile.id)

## o MVP já é o de verdade: chegaram os números de todos da equipe (ou já esperou 10 s). Antes disso quem foi eliminado
## aparecia como MVP para ele mesmo (os números do parceiro que ainda jogava valiam zero) e o "Parabéns" ficava lá
## com o nome dele, mesmo depois do MVP de verdade aparecer em cima
func _mvp_ok() -> bool:
	var espera := false
	for m in _list:
		var d := m as Dictionary
		if bool(d.get("wait", false)):
			if bool(d.get("alive", false)):
				return false              # parceiro ainda jogando: o MVP só sai quando ele terminar
			espera = true                 # (já acabou: o resultado dele está chegando)
	return not espera or _t > 10.0

## o que a faixa de baixo e o destaque de cima mostram (muda: refaz os dois)
func _mvp_key() -> String:
	return "%s|%s|%s" % [_mvp, str(_mvp_ok()), str(_sou_mvp())]

## sou o MVP da equipe (de verdade): só aí aparece o parabéns
func _sou_mvp() -> bool:
	return _mvp_is_me() and _list.size() > 1 and _mvp_ok()

func _signature(L: Array) -> String:
	var s := ""
	for m in L:
		s += "%s:%d:%d:%d:%d:%s|" % [m.id, int(m.get("kills", 0)), int(m.get("dmg", 0)), int(m.get("as", -1)), int(m.get("time", 0)), str(m.get("wait", false))]
	return s

# ---------------- faixa de baixo à esquerda: parabéns / recompensas ----------------
func _banner(rw: Dictionary) -> void:
	var idx := -1
	if _ban_root and is_instance_valid(_ban_root):
		idx = _ban_root.get_index()
		root.remove_child(_ban_root)
		_ban_root.queue_free()
	_ban_root = Control.new()
	_ban_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ban_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_ban_root)
	if idx >= 0:
		root.move_child(_ban_root, mini(idx, root.get_child_count() - 1))   # mesmo lugar de antes (embaixo dos botões)
	_ban_key = _mvp_key()
	var y := vs.y - 106.0
	var b := Polygon2D.new()
	b.polygon = PackedVector2Array([Vector2(16, y), Vector2(X0 + 140, y), Vector2(X0 + 110, y + 88), Vector2(16, y + 88)])
	b.color = INK
	_ban_root.add_child(b)
	var ed := Polygon2D.new()
	ed.polygon = PackedVector2Array([Vector2(X0 + 140, y), Vector2(X0 + 152, y), Vector2(X0 + 122, y + 88), Vector2(X0 + 110, y + 88)])
	ed.color = RED
	_ban_root.add_child(ed)
	var box := Control.new()
	box.position = Vector2(16, y)
	box.size = Vector2(X0 + 100, 88)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.name = "BANNER"
	_ban_root.add_child(box)
	PS.emblem(box, Vector2(6, 6), 76, GOLD if _sou_mvp() else Color(0.6, 0.62, 0.66), "")
	var nm := String(Game.profile.name).to_upper()
	if _sou_mvp():
		var rt := RichTextLabel.new()
		rt.bbcode_enabled = true
		rt.fit_content = true
		rt.scroll_active = false
		rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rt.add_theme_font_override("normal_font", Game.font_title)
		rt.add_theme_font_size_override("normal_font_size", 30)
		rt.position = Vector2(96, 6)
		rt.size = Vector2(X0 - 10, 40)
		rt.text = Game.t("Parabéns, [color=#ffc640]%s![/color]") % nm.replace("[", "(")
		box.add_child(rt)
		DZUI.label(box, "Você foi o MVP da equipe com a melhor performance da partida.", Vector2(98, 42), 15, GREY, false, true)
	else:
		DZUI.label(box, "RECOMPENSAS", Vector2(98, 6), 26, Color.WHITE, true)
	# Ranqueada: XP da patente, pontos do ranking e a patente; Clássico normal: XP do Passe; outros modos: dinheiro
	var rt := "+ $ %d" % int(rw.coins)
	if bool(rw.get("sala", false)):
		rt = Game.t("SALA PERSONALIZADA · SEM RECOMPENSAS")
	elif bool(rw.get("rk", false)):
		# pontos da temporada com sinal (sobem e descem) e a patente da temporada depois da partida
		var rr: Dictionary = rw.get("rr", {}) if rw.get("rr", {}) is Dictionary else {}
		var p1 := int(rr.get("p", RTS.pontos()))
		var p0 := int(rr.get("p0", p1))
		var mv := ""
		if RTS.nivel(p1) > RTS.nivel(p0):
			mv = Game.t("  (subiu!)")
		elif RTS.nivel(p1) < RTS.nivel(p0):
			mv = Game.t("  (caiu)")
		rt = Game.t("+%d XP  ·  %s PONTOS  ·  + $ %d  ·  %s") % [int(rw.xp), "\u0001", int(rw.coins), RTS.titulo(p1)] + mv
	elif bool(rw.get("br", false)):
		rt = Game.t("+%d XP DO PASSE  ·  + $ %d") % [int(rw.get("bp", 0)), int(rw.coins)]
	if int(rw.get("cl", 0)) > 0:
		rt += Game.t("  ·  +%d CLÃ") % int(rw.cl)
	if int(rw.get("dzc", 0)) > 0:
		rt += Game.t("  ·  +%d CARTÃO DZ") % int(rw.dzc)
	var marca := rt.find("\u0001")
	var rpt := _sinal(int(rw.get("rp", 0)))
	if marca >= 0:
		rt = rt.replace("\u0001", rpt)
	var rl := DZUI.label(box, rt, Vector2(98, 62), 16, GOLD, false, true)
	rl.size = Vector2(X0, 22)
	var rf := rl.get_theme_font("font")
	var rs := 16
	while rs > 11 and rf != null and rf.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, rs).x > X0:
		rs -= 1
	rl.add_theme_font_size_override("font_size", rs)
	if marca >= 0 and rf != null:
		# os pontos da Ranqueada em verde (ganhou) ou vermelho (perdeu), no mesmo lugar do texto
		var cpt := _cor_pts(int(rw.get("rp", 0)))
		var pre := rt.substr(0, marca)
		var lp := Label.new()
		lp.text = rpt
		lp.add_theme_font_override("font", rf)
		lp.add_theme_font_size_override("font_size", rs)
		lp.add_theme_color_override("font_color", cpt)
		var xn := 98.0 + rf.get_string_size(pre, HORIZONTAL_ALIGNMENT_LEFT, -1, rs).x
		lp.position = Vector2(xn, 62)
		lp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lp)
		# o texto dourado vira duas partes: antes e depois do número
		rl.text = pre
		var suf := rl.duplicate() as Label
		suf.text = rt.substr(marca + rpt.length())
		suf.position = Vector2(xn + rf.get_string_size(rpt, HORIZONTAL_ALIGNMENT_LEFT, -1, rs).x, 62)
		suf.size = Vector2(maxf(10.0, X0 - (suf.position.x - 98.0)), 22)
		box.add_child(suf)

# ---------------- botões ----------------
func _buttons() -> void:
	var y := vs.y - 94.0
	# o botão principal (JOGAR NOVAMENTE) é o maior; compartilhar vira um botão quadrado só com o ícone
	var w1 := 74.0
	var w2 := clampf((RW - w1 - 24.0) * 0.44, 200.0, 250.0)
	var w3 := RW - w1 - w2 - 24.0
	var b1 := _btn(Vector2(RX, y), Vector2(w1, 74), "share", "", false)
	DZUI.hit(b1, _share, "abrir")
	var b2 := _btn(Vector2(RX + w1 + 12, y), Vector2(w2, 74), "home", "VOLTAR AO LOBBY", false)
	DZUI.hit(b2, _to_lobby, "fechar")
	_btn_go = _btn(Vector2(RX + w1 + w2 + 24, y), Vector2(w3, 74), "replay", "JOGAR NOVAMENTE", true)
	_btn_go_l = _btn_go.get_node("L")
	_btn_go_s = DZUI.label(_btn_go, "", Vector2(64, 46), 14, Color(1, 1, 1, 0.85), false, true)
	_btn_go_s.size = Vector2(w3 - 74, 20)
	DZUI.hit(_btn_go, _go_tap, "")
	if bool(res.get("sala", false)):
		_btn_go.visible = false              # sala personalizada: a próxima partida é numa sala nova (saguão)
	for i in 3:
		var b: Control = [b1, b2, _btn_go][i]
		b.modulate.a = 0.0
		b.create_tween().tween_property(b, "modulate:a", 1.0, 0.3).set_delay(1.1 + i * 0.08)
	_refresh_go()

func _btn(pos: Vector2, size: Vector2, ic: String, text: String, hot: bool) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.72, 0.04, 0.06, 0.95) if hot else Color(0.04, 0.04, 0.05, 0.92)
	sb.border_color = Color(1, 0.35, 0.3) if hot else Color(1, 1, 1, 0.35)
	sb.set_border_width_all(2)
	sb.skew = Vector2(0.14, 0)
	sb.set_corner_radius_all(2)
	if hot:
		sb.shadow_color = Color(1, 0.1, 0.1, 0.4)
		sb.shadow_size = 12
	p.add_theme_stylebox_override("panel", sb)
	p.position = pos
	p.size = size
	root.add_child(p)
	if text == "":
		DZUI.icon(p, ic, (size - Vector2(36, 36)) * 0.5, 36)     # só o ícone, no meio
		return p
	DZUI.icon(p, ic, Vector2(16, (size.y - 34) * 0.5), 34)
	var l := DZUI.label(p, text, Vector2(60, 0), 24 if hot else 21, Color.WHITE, true)
	l.name = "L"
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = Vector2(size.x - 66, size.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, size.x - 70, 0.75)   # letra menor antes de cortar (textos traduzidos maiores)
	return p

func _share() -> void:
	var me := _member(String(Game.profile.id))
	var t := Game.t("DEAD ZONE — %s\n") % ("VITÓRIA" if win else ("ELIMINADO" if state == "out" else "DERROTA"))
	t += Game.t("Jogador: %s%s\n") % [String(Game.profile.name), " (MVP)" if _mvp_is_me() and _mvp_ok() else ""]
	t += "%s · %s · %s\n" % [String(Game.TAB_N.get(String(res.get("tab", "br")), "")), String(Game.TEAM_N.get(String(res.get("team", "")), "")), String(res.get("map", ""))]
	if int(res.get("place", 0)) > 0:
		t += Game.t("Colocação: #%d de %d\n") % [int(res.place), int(res.total)]
	t += Game.t("Abates: %d · Dano: %d\n") % [int(me.get("kills", 0)), int(me.get("dmg", 0))]
	t += Game.t("ID: %s") % String(Game.profile.id)
	DisplayServer.clipboard_set(t)
	_say("Resultado copiado")

func _say(text: String) -> void:
	if _toast and is_instance_valid(_toast):
		_toast.queue_free()
	_toast = DZUI.panel(root, Vector2(RX + RW * 0.5 - 200, vs.y - 150), Vector2(400, 44), Color(0.04, 0.04, 0.05, 0.95), 4, RED)
	var l := DZUI.label(_toast, text, Vector2(0, 0), 18, Color.WHITE, false, true)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = Vector2(400, 44)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var tw := _toast.create_tween()
	tw.tween_interval(2.0)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.3)
	tw.tween_callback(_toast.queue_free)

## voltar ao lobby: sai da sala da partida, desmarca o "pronto" da nova partida (a equipe continua)
func _to_lobby() -> void:
	if _launching:
		return
	_launching = true
	_publish()
	if _soc and _soc.in_team() and _soc.rematch_ready(_soc.me):
		_soc.set_rematch(false)
	var mn = main.get("mnet")
	if mn:
		mn.leave()
	Game.go_lobby()

func _publish() -> void:
	if main.has_method("publish_result"):
		main.publish_result()

# ---------------- jogar novamente / pronto ----------------
func _team() -> bool:
	return _soc != null and _soc.in_team()

func _go_tap() -> void:
	if _launching or bool(res.get("sala", false)):
		return
	if not _team():
		# sozinho: procura outra partida do mesmo modo (tocar de novo cancela)
		_searching = not _searching
		DZUI.som("iniciar" if _searching else "fechar")
		_search_t = 0.0
		_refresh_go()
		return
	var on: bool = not _soc.rematch_ready(_soc.me)
	DZUI.som("confirmar" if on else "fechar")
	_soc.set_rematch(on)
	_rm_on = true
	_count_t = -1.0
	_fill_rematch()
	_refresh_go()

func _refresh_go() -> void:
	if _btn_go == null:
		return
	var sub := ""
	if _launching:
		_btn_go_l.text = "ENTRANDO..."
	elif not _team():
		if _searching:
			var s := int(_search_t)
			_btn_go_l.text = "PROCURANDO"
			sub = Game.t("%02d:%02d · tocar cancela") % [s / 60, s % 60]
		else:
			_btn_go_l.text = "JOGAR NOVAMENTE"
	else:
		var n := 0
		for m in _soc.members():
			if _soc.rematch_ready(String(m)):
				n += 1
		var mine: bool = _soc.rematch_ready(_soc.me)
		if _count_t >= 0.0:
			_btn_go_l.text = Game.t("INICIANDO %d") % int(ceil(_count_t))
		else:
			_btn_go_l.text = "CANCELAR PRONTO" if mine else "JOGAR NOVAMENTE"
		sub = Game.t("%d/%d PRONTOS") % [n, _soc.members().size()]
	_btn_go_s.text = sub
	_btn_go_l.position.y = -8 if sub != "" else 0
	if _btn_go_l.text != _go_txt:            # texto novo (PROCURANDO, CANCELAR PRONTO...): letra que caiba inteira
		_go_txt = _btn_go_l.text
		_btn_go_l.add_theme_font_size_override("font_size", 24)
		DZUI.cabe(_btn_go_l, _btn_go.size.x - 70, 0.7)

## painel da nova partida (no lugar do ranking): cada membro e se está pronto
func _fill_rematch() -> void:
	for c in _rm_box.get_children():
		c.queue_free()
	_rm_box.visible = _rm_on and _team()
	_rank_box.visible = not _rm_box.visible
	if not _rm_box.visible:
		return
	var y0 := 262.0
	var hd := _skew_panel(_rm_box, Vector2(RX + 60, y0), Vector2(RW - 120, 44), Color(0.1, 0.02, 0.03, 0.95), RED)
	var hl := DZUI.label(hd, "NOVA PARTIDA", Vector2(0, 0), 30, Color.WHITE, true)
	hl.size = Vector2(RW - 120, 44)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var M: Array = _soc.members()
	var n := 0
	for m in M:
		if _soc.rematch_ready(String(m)):
			n += 1
	var st := DZUI.label(_rm_box, "Aguardando todos os membros da equipe" if n < M.size() else "Todos prontos", Vector2(RX, y0 + 50), 17, GREY, false, true)
	st.size = Vector2(RW - 130, 24)
	var cnt := DZUI.label(_rm_box, Game.t("%d/%d PRONTOS") % [n, M.size()], Vector2(RX + RW - 160, y0 + 46), 24, GREEN if n == M.size() else Color.WHITE, true)
	cnt.size = Vector2(160, 30)
	cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in M.size():
		var id := String(M[i])
		var row := DZUI.panel(_rm_box, Vector2(RX, y0 + 80 + i * 54), Vector2(RW, 48), Color(0.04, 0.04, 0.05, 0.9), 3, Color(1, 1, 1, 0.12))
		var c: Dictionary = _soc.card(id)
		var av := DZUI.panel(row, Vector2(6, 4), Vector2(40, 40), Color(0.12, 0.13, 0.16), 3, Color(1, 1, 1, 0.3))
		var tr := TextureRect.new()
		tr.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(c.get("pic", 0)), 0, 7))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.position = Vector2(2, 2)
		tr.size = Vector2(36, 36)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av.add_child(tr)
		var nl := DZUI.label(row, String(c.get("n", id)).to_upper() + ("  (VOCÊ)" if id == _soc.me else ""), Vector2(58, 6), 24, Color.WHITE, true)
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.size = Vector2(RW * 0.5, 36)
		if id == _soc.leader():
			var dl := DZUI.panel(row, Vector2(RW * 0.5 + 40, 11), Vector2(64, 26), GOLD, 3, Color(0, 0, 0, 0))
			var dt := DZUI.label(dl, "DONO", Vector2(0, -1), 18, Color("1a1206"), true)
			dt.size = dl.size
			dt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var on: bool = _soc.is_online(id)
		var rd: bool = _soc.rematch_ready(id)
		var col := GREEN if rd and on else (RED if not on else Color(0.45, 0.47, 0.5))
		var pill := DZUI.panel(row, Vector2(RW - 170, 9), Vector2(158, 30), Color(col.r, col.g, col.b, 0.22), 15, col)
		var pl := DZUI.label(pill, "OFFLINE" if not on else ("PRONTO" if rd else "AGUARDANDO"), Vector2(0, 1), 16, col.lightened(0.3), false, true)
		pl.size = Vector2(158, 28)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var yb := y0 + 80 + M.size() * 54 + 2
	if _msg != "":
		var ml := DZUI.label(_rm_box, _msg, Vector2(RX, yb), 15, GOLD, false, true)
		ml.clip_text = true
		ml.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ml.size = Vector2(RW - 150, 22)
	var back := Control.new()
	back.position = Vector2(RX + RW - 140, yb - 4)
	back.size = Vector2(140, 30)
	_rm_box.add_child(back)
	var bl := DZUI.label(back, "VER RANKING", Vector2(0, 2), 15, GREY, false, true)
	bl.size = Vector2(140, 24)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	DZUI.hit(back, func():
		_rm_on = false
		_fill_rematch(), "fechar")

## nova partida da equipe começou (o dono avisou): entra junto
func _team_go(d: Dictionary) -> void:
	if _launching:
		return
	_launching = true
	if d.has("tab"):
		Game.sel.tab = String(d.tab)
		Game.sel.map = String(d.get("map", Game.sel.map))
		Game.sel.team = String(d.get("team", Game.sel.team))
	if d.has("ranked"):
		Game.sel.ranked = bool(d.ranked)
	if d.has("fill"):
		Game.sel.fill = bool(d.fill)          # completar com bots: o mesmo que o dono escolheu
	Game.sel["match"] = d
	Game.save()
	var mn = main.get("mnet")
	if mn:
		mn.leave()
	_refresh_go()
	Game.go_match()

## dono: todos prontos → contagem de 3 s → confere de novo (todos prontos e online) → começa
func _leader_tick(dt: float) -> void:
	if not _team() or not _soc.is_leader() or _launching:
		_count_t = -1.0
		return
	var ok: bool = _soc.rematch_all()
	if not ok:
		if _count_t >= 0.0:
			_count_t = -1.0
			_refresh_go()
		return
	if _count_t < 0.0:
		_count_t = 3.0
		_rm_on = true
		_fill_rematch()
	_count_t -= dt
	if _count_t <= 0.0:
		_count_t = -1.0
		if not _soc.rematch_all():           # alguém desistiu ou caiu bem agora: não começa
			_refresh_go()
			return
		_launching = true
		var info: Dictionary = _soc.new_match_info()
		Game.sel["match"] = info
		_soc.start_match(info)
		Game.save()
		var mn = main.get("mnet")
		if mn:
			mn.leave()
		_refresh_go()
		Game.go_match()
		return
	_refresh_go()

# ---------------- todo quadro ----------------
func _process(dt: float) -> void:
	_t += dt
	_cam_tick(dt)
	if root == null:
		return
	# sozinho: "procurando partida" por uns segundos e entra (mesmo modo e mapa)
	if _searching and not _launching:
		_search_t += dt
		if int(_search_t * 4.0) != int((_search_t - dt) * 4.0):
			_refresh_go()
		if _search_t > 3.0:
			_searching = false
			_launching = true
			Game.sel.erase("match")
			var mn = main.get("mnet")
			if mn:
				mn.leave()
			_refresh_go()
			Game.go_match()
			return
	_leader_tick(dt)
	_pub_t -= dt
	if _pub_t <= 0.0:
		_pub_t = 0.5
		# quem roda os bots manda os números dos bots parceiros e as assistências (para quem chegar depois)
		var mn = main.get("mnet")
		if mn and mn.is_host and int(_t * 2.0) % 6 == 0:
			mn.publish_ai(MR.host_part(main))
		# chegaram números novos? (parceiros mandando o resultado): refaz ranking e MVP
		var L := MR.members(main)
		var sg := _signature(L)
		if sg != _sig:
			_sig = sg
			_list = L
			var R := MR.ranked(_list)
			var nm := String(R[0].id) if not R.is_empty() else _mvp
			if nm != _mvp:
				_mvp = nm
				_fill_mvp(false)
				_set_char(_member(_mvp))
				var sub: RichTextLabel = root.find_child("SUB", true, false)
				if sub:
					_sub_text(sub)
			_fill_stats(false)
			_fill_rank(false)
		# parabéns só para o MVP de verdade: refaz a faixa de baixo quando o MVP muda (ou fica certo)
		if _mvp_key() != _ban_key:
			_banner(_rw)
			_fill_mvp(false)
			_fill_rank(false)
			var sub2: RichTextLabel = root.find_child("SUB", true, false)
			if sub2:
				_sub_text(sub2)
		# equipe: quem saiu ou entrou
		if _soc:
			var now: Array = _soc.members()
			for id in _roster:
				if not now.has(id) and String(id) != _soc.me:
					_say("%s saiu da equipe" % String(_soc.card(String(id)).get("n", id)))
					_msg = "%s saiu da equipe" % String(_soc.card(String(id)).get("n", id))
			_roster = now.duplicate()
			if _team():
				_was_ready = _soc.rematch_ready(_soc.me)
			elif _was_ready and not _searching and not _launching and not bool(res.get("sala", false)):
				_was_ready = false            # fiquei sozinho mas tinha pedido para jogar: procura partida
				_rm_on = false
				_searching = true
				_search_t = 0.0
			if _team() and not _rm_on:
				for m in now:
					if _soc.rematch_ready(String(m)):
						_rm_on = true             # alguém já quer jogar de novo: mostra o painel
						break
			_fill_rematch()
		_refresh_go()
