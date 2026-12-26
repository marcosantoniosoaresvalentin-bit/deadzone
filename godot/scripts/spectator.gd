## MODO ESPECTADOR — você foi eliminado e ainda tem parceiro na partida.
##  - a câmera acompanha um parceiro vivo (de verdade ou bot parceiro) por trás do ombro, sem atravessar parede
##    (raio da cabeça dele até a câmera); a troca de alvo é suave e nunca congela a imagem;
##  - em cima à esquerda: MODO ESPECTADOR / Assistindo: nome, e o painel do jogador assistido (foto, nome, ID,
##    abates, assistências, dano e tempo vivo — só o que a partida mede; o que não existe fica escondido);
##  - em cima à direita: a EQUIPE ATUAL com o estado de cada um (Vivo, Caído, Eliminado, Saiu) e quem está
##    sendo assistido; tocar num parceiro vivo passa a assistir ele;
##  - embaixo à esquerda: TROCAR PARCEIRO e DENUNCIAR; embaixo à direita: CURTIR e VOLTAR PARA O LOBBY.
## Só parceiros podem ser assistidos (não dá para espiar adversários). Sem parceiro na partida, main.gd abre o
## resultado. Nada aqui mexe no jogador assistido: só olha.
extends CanvasLayer

const RED := Color(0.86, 0.09, 0.11)
const RED_D := Color(0.32, 0.02, 0.04)
const GOLD := Color(1.0, 0.8, 0.22)
const INK := Color(0.03, 0.03, 0.04, 0.82)
const GREY := Color(0.62, 0.64, 0.68)
const GREEN := Color(0.32, 0.88, 0.45)
const ORANGE := Color(1.0, 0.6, 0.18)
const SLOT := [Color(0.2, 0.72, 0.95), Color(0.98, 0.55, 0.12), Color(0.36, 0.82, 0.32), Color(0.62, 0.36, 0.95)]
const REASONS := ["Trapaça (hack, mira automática)", "Comportamento abusivo", "Nome ofensivo", "Outro motivo"]
const REPORTS := "user://denuncias.json"

var main
var cam: Camera3D
var cur := ""                     # ID de quem estou assistindo
var root: Control
var _yaw := 0.0
var _cam_p := Vector3.INF
var _fresh := 0.0                 # troca de alvo: a câmera corre até o novo alvo
var _t := 0.0
var _hdr_name: Label
var _info: Panel
var _info_name: Label
var _info_id: Label
var _info_pic: TextureRect
var _info_badge: Panel
var _info_num: Label
var _stat_rows := {}              # chave -> [Control da linha, Label do valor]
var _team_box: Panel
var _team_title: Label
var _team_rows: Array = []
var _marker: Control
var _like_btn: Panel
var _like_lb: Label
var _like_ic: TextureRect
var _report_btn: Panel
var _toast: Label
var _toast_t := 0.0
var _modal: Control
var _local_likes := {}            # fora do online: curtidas só nesta partida, neste aparelho
var _pics := {}

func open(m) -> void:
	main = m
	layer = 12
	cam = Camera3D.new()
	main.add_child(cam)
	cam.fov = 70.0
	cam.far = main.player.cam.far
	cam.global_transform = main.player.cam.global_transform
	cam.make_current()
	_build()
	var T := targets()
	if not T.is_empty():
		_select(String(T[0].id), false)

func close() -> void:
	_tag(null)
	if is_instance_valid(cam):
		cam.queue_free()
	queue_free()

# ---------------- quem é quem ----------------
## a equipe inteira (eu, parceiros de verdade, bots parceiros), na ordem da equipe
func members() -> Array:
	var out := []
	var me := String(Game.profile.id)
	out.append({"id": me, "n": String(Game.profile.name), "me": true, "bot": false, "dead": true, "down": false, "gone": false,
		"node": null, "pic": int(Game.profile.get("pic", 0))})
	var mn = main.get("mnet")
	if mn:
		for id in mn.members:
			var pid := String(id)
			if pid == me:
				continue
			var e: Dictionary = mn.peers.get(pid, {})
			var gone: bool = not mn._present(pid)
			out.append({"id": pid, "n": String(e.get("n", pid)), "me": false, "bot": false, "dead": bool(e.get("dead", false)),
				"down": bool(e.get("downed", false)), "gone": gone, "node": e.get("model"), "pic": int(e.get("pic", 0)), "e": e})
	var B = main.bots
	if B and int(B.team_size) > 1:
		for b in _bot_mates(B):
			out.append({"id": "b%d" % int(b.i), "n": String(b.name), "me": false, "bot": true, "dead": bool(b.dead),
				"down": String(b.get("st", "")) == "down", "gone": false, "node": b.n, "pic": absi(String(b.name).hash()) % 8, "b": b})
	return out

## os bots da minha equipe (time 0), na ordem da lista: guardados e refeitos quando a lista de bots muda de tamanho
## (o time de cada bot só é escrito na montagem da partida, antes de existir espectador). Antes todo quadro passava
## pelos ~99 bots da partida para achar os 3 parceiros.
var _mates: Array = []
var _mates_src = null
var _mates_n := -1
func _bot_mates(B) -> Array:
	var L: Array = B.list
	if _mates_n != L.size() or not is_same(_mates_src, L):
		_mates_src = L
		_mates_n = L.size()
		_mates = []
		for b in L:
			if int(b.team) == 0:
				_mates.append(b)
	return _mates

## quem dá para assistir agora: parceiro na partida, não eliminado, com corpo no mapa
func targets() -> Array:
	var out := []
	for m in members():
		if m.me or m.dead or m.gone:
			continue
		if not (m.node is Node3D) or not is_instance_valid(m.node):
			continue
		out.append(m)
	return out

func _member(id: String) -> Dictionary:
	for m in members():
		if String(m.id) == id:
			return m
	return {}

# ---------------- trocar de alvo ----------------
func next_target() -> void:
	var T := targets()
	if T.is_empty():
		return
	if T.size() == 1 and String(T[0].id) == cur:
		_say("Nenhum outro parceiro disponível")
		return
	var i := -1
	for k in T.size():
		if String(T[k].id) == cur:
			i = k
	_select(String(T[(i + 1) % T.size()].id))

func select_id(id: String) -> void:
	for m in targets():
		if String(m.id) == id:
			if id != cur:
				_select(id)
			return
	var mm := _member(id)
	if not mm.is_empty() and not mm.me:
		_say(Game.t("%s não pode ser assistido agora") % String(mm.n))

## o nome 3D do jogador assistido some (o marcador do espectador já mostra o nome; não fica repetido)
var _hid_tag: Label3D
func _tag(t: Label3D) -> void:
	if _hid_tag == t:
		return
	if _hid_tag != null and is_instance_valid(_hid_tag):
		_hid_tag.visible = true
	_hid_tag = t
	if t != null:
		t.visible = false

func _select(id: String, smooth := true) -> void:
	cur = id
	var e: Dictionary = m_peer(id)
	_tag(e.tag if e.get("tag") is Label3D else null)
	_fresh = 1.0 if smooth else 0.0
	if not smooth:
		_cam_p = Vector3.INF
	var m := _member(id)
	if m.has("node") and m.node is Node3D:
		_yaw = (m.node as Node3D).global_rotation.y
	_refresh(true)

func m_peer(id: String) -> Dictionary:
	var mn = main.get("mnet") if main else null
	if mn == null:
		return {}
	return mn.peers.get(id, {})

# ---------------- todo quadro ----------------
func _process(dt: float) -> void:
	if main == null:
		return
	var m := _member(cur)
	var ok: bool = not m.is_empty() and not m.dead and not m.gone and m.node is Node3D and is_instance_valid(m.node)
	if not ok:
		# o assistido foi eliminado ou saiu: passa para outro parceiro (sem nenhum, main.gd encerra)
		var T := targets()
		if not T.is_empty():
			var was := String(m.get("n", ""))
			_select(String(T[0].id))
			if was != "":
				_say("%s foi eliminado" % was if bool(m.get("dead", false)) else "%s saiu da partida" % was)
		return
	_follow(m.node as Node3D, dt)
	_t -= dt
	if _t <= 0.0:
		_t = 0.25
		_refresh(false)
	_place_marker(m)
	if _toast_t > 0.0:
		_toast_t -= dt
		_toast.modulate.a = clampf(_toast_t / 0.4, 0.0, 1.0)

## câmera atrás do ombro do assistido, virando junto com ele; parede no meio: chega mais perto
func _follow(n: Node3D, dt: float) -> void:
	var head := n.global_position + Vector3(0, 1.55, 0)
	_yaw = lerp_angle(_yaw, n.global_rotation.y, minf(1.0, dt * 2.5))
	var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
	var right := Vector3(-fwd.z, 0, fwd.x)
	var want := head - fwd * 3.6 + Vector3(0, 0.55, 0) - right * 0.55
	var ss: PhysicsDirectSpaceState3D = (main as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(head, want)
	var ex := []
	if n is CollisionObject3D:
		ex.append((n as CollisionObject3D).get_rid())
	for c in n.get_children():
		if c is CollisionObject3D:
			ex.append((c as CollisionObject3D).get_rid())
	q.exclude = ex
	var h := ss.intersect_ray(q)
	if not h.is_empty():
		want = (h.position as Vector3) + (head - want).normalized() * 0.3
	if _cam_p == Vector3.INF:
		_cam_p = want
	var k := minf(1.0, dt * (9.0 if _fresh > 0.0 else 6.0))
	# parede apareceu: encosta na hora (não deixa a câmera do lado de dentro dela)
	if not h.is_empty() and _cam_p.distance_to(head) > want.distance_to(head):
		k = 1.0
	_cam_p = _cam_p.lerp(want, k)
	_fresh = maxf(0.0, _fresh - dt * 1.5)
	cam.global_position = _cam_p
	if _cam_p.distance_to(head + fwd * 6.0) > 0.01:
		cam.look_at(head + fwd * 6.0 + Vector3(0, -0.3, 0), Vector3.UP)

## nome em cima do assistido (número e nome, com a setinha apontando)
func _place_marker(m: Dictionary) -> void:
	var p: Vector3 = (m.node as Node3D).global_position + Vector3(0, 2.15, 0)
	var vis := not cam.is_position_behind(p)
	_marker.visible = vis
	if vis:
		var sp := cam.unproject_position(p)
		_marker.position = sp - Vector2(_marker.size.x * 0.5, _marker.size.y)

# ---------------- números ----------------
## números ao vivo de quem estou assistindo (-1 = a partida não mede)
func stats(m: Dictionary) -> Dictionary:
	var out := {"k": -1, "as": -1, "dg": -1, "tm": -1}
	var mn = main.get("mnet")
	var asm := {}
	var ai: Array = []
	if mn == null or bool(mn.is_host):
		var hp: Dictionary = load("res://scripts/match_result.gd").host_part(main)
		asm = hp.get("as", {})
		ai = hp.get("ai", [])
	else:
		var r: Dictionary = mn.results.get("ai", {})
		asm = r.get("as", {})
		ai = r.get("ai", [])
	if m.bot:
		for a in ai:
			if String(a.get("id", "")) == String(m.id):
				out.k = int(a.get("kills", -1))
				out["as"] = int(a.get("as", -1))
				out.dg = int(a.get("dmg", -1))
				out.tm = int(a.get("time", -1))
	else:
		var e: Dictionary = m.get("e", {})
		out.k = int(e.get("k", -1))
		out.dg = int(e.get("dg", -1))
		out.tm = int(e.get("tm", -1))
		if not asm.is_empty() or (mn and bool(mn.is_host)):
			out["as"] = int(asm.get(String(m.id), 0)) + int(e.get("pa", 0))
	return out

static func clock(s: int) -> String:
	return "%d:%02d" % [s / 60, s % 60]

func _refresh(full: bool) -> void:
	var M := members()
	var m := {}
	for e in M:
		if String(e.id) == cur:
			m = e
			break
	if m.is_empty():
		return
	_hdr_name.text = String(m.n)
	var idx := 0
	for i in M.size():
		if String(M[i].id) == cur:
			idx = i
	_info_name.text = String(m.n)
	_info_id.text = ("Parceiro controlado pelo jogo" if m.bot else Game.t("ID: %s") % String(m.id))
	_info_num.text = str(idx + 1)
	var ibs := _info_badge.get_theme_stylebox("panel") as StyleBoxFlat
	if ibs.bg_color != SLOT[idx % SLOT.size()]:
		ibs.bg_color = SLOT[idx % SLOT.size()]
	_info_pic.texture = _pic(int(m.pic))
	var S := stats(m)
	var vals := {"k": str(S.k), "as": str(S["as"]), "dg": str(S.dg), "tm": clock(int(S.tm)) if int(S.tm) >= 0 else ""}
	var y := 70.0
	for key in ["k", "as", "dg", "tm"]:
		var row: Array = _stat_rows[key]
		var on := int(S[key]) >= 0
		(row[0] as Control).visible = on
		if on:
			(row[0] as Control).position.y = y
			(row[1] as Label).text = vals[key]
			y += 30.0
	_info.size.y = y + 8.0
	# equipe
	if full or _team_rows.size() != M.size():
		_build_team(M)
	var alive := 0
	for i in M.size():
		var mm: Dictionary = M[i]
		if not mm.dead and not mm.gone:
			alive += 1
		var r: Dictionary = _team_rows[i]
		var st := "Vivo"
		var col := GREEN
		if mm.me:
			st = "Eliminado"
			col = GREY
		elif mm.gone:
			st = "Saiu"
			col = GREY
		elif mm.dead:
			st = "Eliminado"
			col = GREY
		elif mm.down:
			st = "Caído"
			col = ORANGE
		var watching := String(mm.id) == cur
		(r.state as Label).text = "Assistindo" if watching else st
		# cores só quando mudam: cada troca de cor do tema refazia o texto do Label (a cada 0,25 s, em todas as linhas)
		var scol: Color = GOLD if watching else col
		if r.get("sc") != scol:
			r["sc"] = scol
			(r.state as Label).add_theme_color_override("font_color", scol)
		(r.eye as Control).visible = watching
		(r.skull as Control).visible = not watching and (mm.dead or mm.me)
		var sb: StyleBoxFlat = (r.panel as Panel).get_theme_stylebox("panel")
		var bc: Color = GOLD if watching else Color(1, 1, 1, 0.08)
		if sb.border_color != bc:
			sb.border_color = bc
		var bg := Color(0.35, 0.05, 0.06, 0.55) if watching else Color(0, 0, 0, 0.35)
		if sb.bg_color != bg:
			sb.bg_color = bg
		var ncol: Color = Color.WHITE if not (mm.dead or mm.gone) else GREY
		if r.get("nc") != ncol:
			r["nc"] = ncol
			(r.name as Label).add_theme_color_override("font_color", ncol)
	_team_title.text = Game.t("EQUIPE ATUAL   %d/%d") % [alive, M.size()]
	# marcador e curtir
	(_marker.get_node("num") as Label).text = str(idx + 1)
	var mbs := (_marker.get_node("badge") as Panel).get_theme_stylebox("panel") as StyleBoxFlat
	if mbs and mbs.bg_color != SLOT[idx % SLOT.size()]:
		mbs.bg_color = SLOT[idx % SLOT.size()]
	(_marker.get_node("name") as Label).text = String(m.n)
	_like_refresh(m)
	_report_btn.modulate.a = 0.4 if m.bot else 1.0

func _pic(i: int) -> Texture2D:
	i = clampi(i, 0, 7)
	if not _pics.has(i):
		_pics[i] = load("res://assets/ui/fotos/foto_%d.jpg" % i)
	return _pics[i]

# ---------------- curtir ----------------
func liked(id: String) -> bool:
	var mn = main.get("mnet")
	return mn.liked(id) if mn else _local_likes.has(id)

func like_count(id: String) -> int:
	var mn = main.get("mnet")
	return mn.like_count(id) if mn else (1 if _local_likes.has(id) else 0)

func like() -> void:
	var m := _member(cur)
	if m.is_empty():
		return
	var id := String(m.id)
	if liked(id):
		_say(Game.t("Você já curtiu %s nesta partida") % String(m.n))
		return
	var mn = main.get("mnet")
	var ok := false
	if mn:
		ok = mn.like(id)                 # vai para a equipe pela rede da partida (o resultado mostra também)
	else:
		_local_likes[id] = true
		ok = true
	if ok:
		_say(Game.t("Você curtiu %s") % String(m.n))
	_like_refresh(m)

func _like_refresh(m: Dictionary) -> void:
	var id := String(m.id)
	var on := liked(id)
	var n := like_count(id)
	var lt := "Curtido" if on else "Curtir"
	if n > 0:
		lt += "  (%d)" % n
	_like_lb.text = lt                 # uma escrita só (antes o texto mudava duas vezes a cada 0,25 s)
	_like_ic.modulate = GOLD if on else Color.WHITE
	var sb: StyleBoxFlat = _like_btn.get_theme_stylebox("panel")
	var lbc: Color = GOLD if on else RED
	if sb.border_color != lbc:
		sb.border_color = lbc

# ---------------- denunciar ----------------
func report_open() -> void:
	var m := _member(cur)
	if m.is_empty() or _modal != null:
		return
	if m.bot:
		_say("Parceiro controlado pelo jogo não pode ser denunciado")
		return
	if reported(String(m.id)):
		_say(Game.t("Você já denunciou %s nesta partida") % String(m.n))
		return
	var vs := root.size
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	_modal = dim
	var w := 460.0
	var h := 120.0 + REASONS.size() * 50.0 + 70.0
	var box := _panel(dim, Vector2((vs.x - w) * 0.5, (vs.y - h) * 0.5), Vector2(w, h), INK, RED)
	DZUI.label(box, "DENUNCIAR JOGADOR", Vector2(20, 10), 24, Color.WHITE, true)
	DZUI.label(box, Game.t("%s   ·   ID: %s") % [String(m.n), String(m.id)], Vector2(20, 48), 17, GOLD, false, true)
	DZUI.label(box, "Motivo:", Vector2(20, 78), 15, GREY)
	var pick := {"r": -1}
	var opts: Array = []
	var send := _panel(box, Vector2(w - 210, h - 58), Vector2(190, 44), RED_D, RED)
	var sl := DZUI.label(send, "Enviar denúncia", Vector2(0, 10), 17, GREY, false, true)
	sl.size = Vector2(190, 24)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in REASONS.size():
		var o := _panel(box, Vector2(20, 104 + i * 50), Vector2(w - 40, 42), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.15))
		DZUI.label(o, REASONS[i], Vector2(16, 9), 17, Color.WHITE)
		opts.append(o)
		var ii := i
		DZUI.hit(o, func():
			pick.r = ii
			for k in opts.size():
				var sb: StyleBoxFlat = (opts[k] as Panel).get_theme_stylebox("panel")
				sb.border_color = GOLD if k == ii else Color(1, 1, 1, 0.15)
				sb.bg_color = Color(0.35, 0.05, 0.06, 0.6) if k == ii else Color(1, 1, 1, 0.05)
			sl.add_theme_color_override("font_color", Color.WHITE))
	var cancel := _panel(box, Vector2(20, h - 58), Vector2(150, 44), Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.25))
	var cl := DZUI.label(cancel, "Cancelar", Vector2(0, 10), 17, Color.WHITE, false, true)
	cl.size = Vector2(150, 24)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(cancel, _close_modal, "fechar")
	var target := {"id": String(m.id), "n": String(m.n)}
	DZUI.hit(send, func():
		if int(pick.r) < 0:
			return                                   # sem motivo escolhido: o botão fica apagado
		var ok: bool = report_send(String(target.id), String(target.n), REASONS[int(pick.r)])
		_close_modal()
		_say("Denúncia registrada" if ok else "Não foi possível registrar a denúncia"), "confirmar")

func _close_modal() -> void:
	if _modal:
		_modal.queue_free()
		_modal = null

func _match_key() -> String:
	var mn = main.get("mnet")
	if mn:
		return mn.match_id()
	return "local-%d" % int(main.minfo.get("t0", 0))

func _load_reports() -> Array:
	if not FileAccess.file_exists(REPORTS):
		return []
	var f := FileAccess.open(REPORTS, FileAccess.READ)
	if f == null:
		return []
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Array else []

func reported(id: String) -> bool:
	var mk := _match_key()
	for r in _load_reports():
		if r is Dictionary and String(r.get("match", "")) == mk and String(r.get("target", "")) == id:
			return true
	return false

## guarda a denúncia (uma por jogador por partida). Devolve true só se ficou gravada.
func report_send(id: String, nm: String, reason: String) -> bool:
	if reported(id):
		return false
	var L := _load_reports()
	L.append({"match": _match_key(), "target": id, "name": nm, "reason": reason, "by": String(Game.profile.id),
		"t": int(Time.get_unix_time_from_system())})
	var f := FileAccess.open(REPORTS, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(L.slice(maxi(0, L.size() - 200))))
	f.close()
	# vai para a equipe (app DZ Painel, sino de denúncias) junto com as denúncias automáticas
	load("res://scripts/banimento.gd").denuncia_jogador(id, reason, _match_key())
	return reported(id)

# ---------------- voltar para o lobby ----------------
func lobby_open() -> void:
	if _modal != null:
		return
	var vs := root.size
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	_modal = dim
	var w := 440.0
	var h := 170.0
	var box := _panel(dim, Vector2((vs.x - w) * 0.5, (vs.y - h) * 0.5), Vector2(w, h), INK, RED)
	DZUI.label(box, "VOLTAR PARA O LOBBY?", Vector2(20, 12), 24, Color.WHITE, true)
	var t := DZUI.label(box, "Sua equipe continua na partida.", Vector2(20, 54), 16, GREY)
	t.size = Vector2(w - 40, 40)
	var no := _panel(box, Vector2(20, h - 58), Vector2(150, 44), Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.25))
	var nl := DZUI.label(no, "Cancelar", Vector2(0, 10), 17, Color.WHITE, false, true)
	nl.size = Vector2(150, 24)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(no, _close_modal, "fechar")
	var yes := _panel(box, Vector2(w - 190, h - 58), Vector2(170, 44), RED_D, RED)
	var yl := DZUI.label(yes, "Voltar", Vector2(0, 10), 17, Color.WHITE, false, true)
	yl.size = Vector2(170, 24)
	yl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(yes, func():
		_close_modal()
		main.leave_to_lobby(), "confirmar")

# ---------------- montar a tela ----------------
func _panel(parent: Control, pos: Vector2, sz: Vector2, col: Color, border: Color, skew := 0.0) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.border_width_left = 4
	sb.set_corner_radius_all(3)
	sb.skew = Vector2(skew, 0)
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p

## prende num canto (ax/ay 0 = esquerda/topo, 1 = direita/baixo); "off" conta a partir do canto
func _corner(c: Control, ax: float, ay: float, off: Vector2) -> void:
	var sz := c.size
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = off.x
	c.offset_top = off.y
	c.offset_right = off.x + sz.x
	c.offset_bottom = off.y + sz.y

## botão compacto: ícone + texto, borda vermelha e cantos cortados
func _button(icon: String, text: String, sz: Vector2, cb: Callable, icol := Color.WHITE, som := "toque") -> Array:
	var b := _panel(root, Vector2.ZERO, sz, INK, RED, -0.22)
	var ic := DZUI.icon(b, icon, Vector2(14, (sz.y - 26) * 0.5), 26, icol)
	var l := DZUI.label(b, text, Vector2(50, 0), 17, Color.WHITE, false, true)
	l.size = Vector2(sz.x - 58, sz.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(b, cb, som)
	return [b, l, ic]

func _safe() -> Vector2:
	# bordas seguras da tela (entalhe/câmera do celular): o que o sistema avisa, convertido para a tela do jogo
	var sa := DisplayServer.get_display_safe_area()
	var ss := DisplayServer.screen_get_size()
	var vs := root.get_viewport_rect().size
	if ss.x <= 0 or sa.size.x <= 0:
		return Vector2(16, 12)
	var kx := vs.x / float(ss.x)
	return Vector2(maxf(16.0, maxf(sa.position.x, ss.x - sa.end.x) * kx), 12.0)

func _build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var sf := _safe()
	# cabeçalho
	var hdr := _panel(root, Vector2.ZERO, Vector2(380, 60), INK, RED, -0.25)
	_corner(hdr, 0, 0, Vector2(sf.x + 8, sf.y))
	DZUI.icon(hdr, "eye", Vector2(18, 13), 34, Color.WHITE)
	DZUI.label(hdr, "MODO ESPECTADOR", Vector2(64, 1), 25, Color.WHITE, true)
	var al := DZUI.label(hdr, "Assistindo:", Vector2(64, 35), 16, GREY)      # (um respiro embaixo do título)
	al.size = Vector2(90, 22)
	_hdr_name = DZUI.label(hdr, "", Vector2(152, 34), 17, GOLD, false, true)
	_hdr_name.clip_text = true
	_hdr_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hdr_name.size = Vector2(210, 22)
	# jogador assistido
	_info = _panel(root, Vector2.ZERO, Vector2(300, 190), INK, Color(1, 1, 1, 0.1))
	_corner(_info, 0, 0, Vector2(sf.x, sf.y + 70))
	_info_badge = DZUI.panel(_info, Vector2(10, 10), Vector2(30, 50), SLOT[0], 3, Color(0, 0, 0, 0))
	_info_num = DZUI.label(_info_badge, "1", Vector2(0, 8), 26, Color.WHITE, true)
	_info_num.size = Vector2(30, 34)
	_info_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_pic = TextureRect.new()
	_info_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_info_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_info_pic.position = Vector2(46, 10)
	_info_pic.size = Vector2(50, 50)
	_info.add_child(_info_pic)
	_info_name = DZUI.label(_info, "", Vector2(104, 10), 20, Color.WHITE, false, true)
	_info_name.clip_text = true
	_info_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_info_name.size = Vector2(186, 26)
	_info_id = DZUI.label(_info, "", Vector2(104, 37), 13, GREY)
	_info_id.clip_text = true
	_info_id.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_info_id.size = Vector2(186, 20)
	var defs := [["k", "skull", "Abates"], ["as", "assist", "Assistências"], ["dg", "burst", "Dano"], ["tm", "clock", "Sobreviveu"]]
	for d in defs:
		var row := Control.new()
		row.size = Vector2(290, 28)
		row.position = Vector2(10, 70)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_info.add_child(row)
		DZUI.icon(row, String(d[1]), Vector2(4, 2), 22, Color(1, 0.4, 0.38) if d[0] == "dg" else Color.WHITE)
		DZUI.label(row, String(d[2]) + ":", Vector2(36, 1), 17, Color(0.9, 0.9, 0.92))
		var v := DZUI.label(row, "", Vector2(172, 0), 18, Color.WHITE, false, true)
		_stat_rows[d[0]] = [row, v]
	# equipe
	_team_box = _panel(root, Vector2.ZERO, Vector2(330, 60), INK, RED)
	_corner(_team_box, 1, 0, Vector2(-330 - sf.x, sf.y))
	_team_title = DZUI.label(_team_box, "EQUIPE ATUAL", Vector2(14, 6), 20, Color.WHITE, true)
	# marcador em cima do assistido
	_marker = Control.new()
	_marker.size = Vector2(170, 52)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_marker)
	var mb := _panel(_marker, Vector2(0, 0), Vector2(170, 32), INK, Color(1, 1, 1, 0.15))
	mb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bd := DZUI.panel(_marker, Vector2(0, 0), Vector2(30, 32), SLOT[0], 2, Color(0, 0, 0, 0))
	bd.name = "badge"
	bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nl := DZUI.label(_marker, "1", Vector2(0, 2), 20, Color.WHITE, true)
	nl.name = "num"
	nl.size = Vector2(30, 28)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var nm := DZUI.label(_marker, "", Vector2(38, 4), 17, Color.WHITE, false, true)
	nm.name = "name"
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size = Vector2(128, 24)
	var ch := DZUI.icon(_marker, "next", Vector2(71, 30), 26, Color(0.3, 0.85, 1.0))
	ch.rotation_degrees = 90
	ch.pivot_offset = Vector2(13, 13)
	# botões de baixo (compactos)
	var sw := _button("swap", "Trocar Parceiro", Vector2(212, 50), next_target)
	_corner(sw[0], 0, 1, Vector2(sf.x + 12, -132))
	var rp := _button("alert", "Denunciar", Vector2(170, 44), report_open, Color(1, 0.3, 0.28), "abrir")
	_corner(rp[0], 0, 1, Vector2(sf.x + 12, -70))
	_report_btn = rp[0]
	var lk := _button("thumb", "Curtir", Vector2(164, 48), like, Color.WHITE, "confirmar")
	_corner(lk[0], 1, 1, Vector2(-164 - 236 - sf.x - 24, -72))
	_like_btn = lk[0]
	_like_lb = lk[1]
	_like_ic = lk[2]
	var lb := _button("home", "Voltar para o Lobby", Vector2(236, 48), lobby_open, Color.WHITE, "abrir")
	_corner(lb[0], 1, 1, Vector2(-236 - sf.x - 12, -72))
	# aviso curto (no meio, embaixo)
	_toast = DZUI.label(root, "", Vector2.ZERO, 17, Color.WHITE, false, true)
	_toast.size = Vector2(520, 30)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_toast.add_theme_constant_override("outline_size", 6)
	_corner(_toast, 0.5, 1, Vector2(-260, -128))
	_toast.modulate.a = 0.0

func _build_team(M: Array) -> void:
	for r in _team_rows:
		(r.panel as Node).queue_free()
	_team_rows.clear()
	for i in M.size():
		var mm: Dictionary = M[i]
		var p := _panel(_team_box, Vector2(8, 40 + i * 46), Vector2(314, 42), Color(0, 0, 0, 0.35), Color(1, 1, 1, 0.08))
		var bd := DZUI.panel(p, Vector2(4, 4), Vector2(28, 34), SLOT[i % SLOT.size()], 3, Color(0, 0, 0, 0))
		var nn := DZUI.label(bd, str(i + 1), Vector2(0, 3), 22, Color.WHITE, true)
		nn.size = Vector2(28, 28)
		nn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var pic := TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.position = Vector2(36, 5)
		pic.size = Vector2(32, 32)
		pic.texture = _pic(int(mm.pic))
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(pic)
		var nm := DZUI.label(p, String(mm.n) + (" (você)" if mm.me else ""), Vector2(76, 9), 16, Color.WHITE, false, true)
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.size = Vector2(130, 24)
		var eye := DZUI.icon(p, "eye", Vector2(204, 10), 22, GOLD)
		var sk := DZUI.icon(p, "skull", Vector2(208, 10), 20, GREY)
		var st := DZUI.label(p, "", Vector2(230, 10), 14, GREEN, false, true)
		st.size = Vector2(80, 22)
		var id := String(mm.id)
		if not mm.me:
			DZUI.hit(p, func(): select_id(id))
		_team_rows.append({"panel": p, "name": nm, "state": st, "eye": eye, "skull": sk})
	_team_box.size.y = 46 + M.size() * 46

func _say(t: String) -> void:
	_toast.text = t
	_toast_t = 2.4
	_toast.modulate.a = 1.0
