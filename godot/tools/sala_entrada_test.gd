## teste (só no computador): ENTRADA NA PARTIDA DA SALA PERSONALIZADA quando os jogos carregam em tempos diferentes
## (o dono chega por último, bem depois, ou nunca chega).
##   godot res://scenes/Match.tscn -- --perfil=b --contra --csmi=IDA,IDB,semente,1 --cssala=TESTE1 --set=b
##        --setdur=90 [--setshot=pasta/] --broker=ws://127.0.0.1:8885
## A cada segundo grava: estado das rodadas, quem roda a partida, a rodada, a posição do jogador e o chão embaixo dele
## (no ar = flutuando) e o aviso de espera na tela. Com tela (--setshot): fotos aos 4, 12, 25, 40 e 60 s.
extends Node
var who := ""
var dur := 90.0
var shot_dir := ""
var main
var t0 := 0
var _shots := [4.0, 12.0, 25.0, 40.0, 60.0]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--set="):
			who = a.substr(6)
		if a.begins_with("--setdur="):
			dur = float(a.substr(9))
		if a.begins_with("--setshot="):
			shot_dir = a.substr(10)
	main = get_parent()
	t0 = Time.get_ticks_msec()
	_run()

func _s() -> float:
	return float(Time.get_ticks_msec() - t0) / 1000.0

## chão de verdade embaixo do jogador (raio na colisão)
func _chao(p: Vector3) -> float:
	var w = main.get("world")
	if w == null:
		return -999.0
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.0, 0), p - Vector3(0, 400.0, 0))
	var pl = main.get("player")
	if pl:
		q.exclude = [pl.get_rid()]
	var r: Dictionary = (w as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return float((r.position as Vector3).y) if not r.is_empty() else -999.0

## aviso de espera na tela (quantos já carregaram), se estiver esperando a 1ª rodada
func _aviso() -> String:
	var c = main.get("contra")
	if c and String(c.state) == "wait" and c.has_method("espera_info"):
		var ei: Dictionary = c.call("espera_info")
		return "Aguardando jogadores %d/%d" % [int(ei.n), int(ei.total)]
	return ""

func _run() -> void:
	await get_tree().create_timer(0.5).timeout
	var last := -1
	while _s() < dur:
		await get_tree().process_frame
		var s := int(_s())
		if s == last:
			continue
		last = s
		var c = main.get("contra")
		var n = main.get("mnet")
		var p = main.get("player")
		if c == null or n == null or p == null:
			print("SET %s t=%d (carregando)" % [who, s])
			continue
		var pos: Vector3 = p.global_position
		var g := _chao(pos)
		var cid := int(c.city)
		print("SET %s t=%d st=%s r=%d cid=%d host=%s eu_host=%s ep=%d pos=(%.1f,%.1f,%.1f) chao=%.1f ar=%.1f prot=%s placar=%s aviso=[%s] presentes=%s" % [
			who, s, String(c.state), int(c.round_n), cid, String(n.host).substr(0, 9), str(bool(n.is_host)), int(n.epoch),
			pos.x, pos.y, pos.z, g, pos.y - g, str(bool(p.get("protegido"))), str(c.score), _aviso(), str(_presentes(n))])
		if shot_dir != "" and not _shots.is_empty() and _s() >= float(_shots[0]):
			_shots.pop_front()
			var img := get_viewport().get_texture().get_image()
			if img:
				img.save_png(shot_dir + "%s_%02d.png" % [who, s])
	print("SET %s FIM" % who)
	get_tree().quit()

func _presentes(n) -> Array:
	var out := []
	for id in n.all_ids:
		if n._present(String(id)):
			out.append(String(id).substr(0, 9))
	return out
