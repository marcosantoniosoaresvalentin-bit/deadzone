## BANIMENTO (anti-trapaça): trapaça comprovada = conta e aparelho banidos na hora, para sempre.
##  - vem da vigia da partida (vigia_partida.gd: a prova é a assinatura do próprio aparelho) ou do anti-hack do
##    aparelho (guarda.gd: ferramenta de trapaça aberta ou instalada, APK alterado, espaço virtual, Xposed, memória
##    mexida, relógio acelerado; baixar.gd/boot.gd: arquivo do jogo trocado);
##  - fica guardado no aparelho em mais de um lugar (apagar um não tira) e no perfil, que vai para a nuvem (entrar
##    em outra conta neste celular leva o banimento junto; o perfil banido que volta da nuvem também vale);
##  - banido não joga: o aviso CONTA BANIDA aparece já na tela de carregamento (start.gd) e o jogo não entra (só dá
##    para fechar o jogo); se acontecer com o jogo aberto, aparece no saguão (a partida volta para ele);
##  - quem a vigia tirou da partida vira denúncia automática (guardada aqui; vai para a nuvem quando der).
## Sem dado pessoal: ID do jogo, motivo, hora e um resumo do aparelho (sem o identificador dele).
extends RefCounted

const ARQS := ["user://.dzb", "user://lang_cache.bin"]
const DENUNCIAS := "user://denuncias_auto.json"
const MOTIVOS := {
	"dano": "dano de arma alterado",
	"arma": "arma que não existe no jogo",
	"cadencia": "cadência de tiro alterada",
	"vida": "vida alterada",
	"teleporte": "teleporte",
	"velocidade": "velocidade alterada",
	"dano_bot": "bots alterados",
	"ferramenta": "programa de trapaça aberto",
	"app": "aplicativo do jogo modificado",
	"virtual": "jogo aberto dentro de app de clonar ou espaço virtual",
	"gancho": "Xposed/LSPosed mexendo no jogo",
	"trapaca": "programa de trapaça instalado",
	"memoria": "memória do jogo alterada",
	"relogio": "velocidade do jogo alterada",
	"perfil": "arquivo do jogo alterado",
	"pacote": "arquivo do jogo alterado",
	"admin": "decisão da equipe do Deadzone",
}

static var _cache := {}          # banimento lido nesta abertura do jogo ({} = não banido)
static var _lido := false
static var on_banido: Callable   # aviso para a nuvem (conta.gd liga): (registro)
## jogo bloqueado neste aparelho: só arquivo baixado estragado (baixar.gd, motivo "pacote"; não é banimento: um
## celular que desligou no meio da gravação não é trapaça) até fechar o jogo (na abertura ele é apagado e baixado
## de novo). {"m": motivo, "txt": aviso (traduzido na tela), "arg": o que entra no %s do aviso}; {} = livre
static var bloqueio := {}
static var _camada: CanvasLayer = null   # o aviso na tela (banido ou bloqueado)

## resumo do aparelho (não dá para voltar ao identificador)
static func aparelho() -> String:
	return ("dz-ap|" + OS.get_unique_id() + "|" + OS.get_model_name()).sha256_text().substr(0, 24)

static func _selo(r: Dictionary) -> String:
	return ("dz-ban|%s|%s|%d|%d|%s" % [String(r.get("m", "")), String(r.get("id", "")), int(r.get("t", 0)), int(r.get("ate", 0)),
		String(r.get("ap", ""))]).sha256_text().substr(0, 20)

static func _valido(r) -> bool:
	return r is Dictionary and String((r as Dictionary).get("m", "")) != "" and String((r as Dictionary).get("h", "")) == _selo(r)

## banido agora? {} = não; senão {m: motivo, t: quando, ate: até quando (0 = para sempre), id, ap}
static func ativo() -> Dictionary:
	if not _lido:
		_lido = true
		_cache = {}
		var achados := []
		for a in ARQS:
			if FileAccess.file_exists(a):
				var r = JSON.parse_string(FileAccess.get_file_as_string(a))
				if _valido(r):
					achados.append(r)
		var pr = Game.profile.get("ban")
		if _valido(pr):
			achados.append(pr)
		for r in achados:
			if _cache.is_empty() or int((r as Dictionary).get("ate", 0)) == 0:
				_cache = (r as Dictionary).duplicate()
		if not _cache.is_empty():
			_guardar(_cache)                        # repõe onde foi apagado
	elif _cache.is_empty():
		var pr = Game.profile.get("ban")            # o perfil banido chegou da nuvem depois (entrou na conta)
		if _valido(pr):
			_cache = (pr as Dictionary).duplicate()
			_guardar(_cache)
	if not _cache.is_empty() and int(_cache.get("ate", 0)) > 0 and int(Time.get_unix_time_from_system()) >= int(_cache.ate):
		limpar()                                    # banimento por tempo acabou
	return _cache

static func _guardar(r: Dictionary) -> void:
	var txt := JSON.stringify(r)
	for a in ARQS:
		var f := FileAccess.open(a, FileAccess.WRITE)
		if f:
			f.store_string(txt)
			f.close()
	if not _valido(Game.profile.get("ban")) or String((Game.profile.ban as Dictionary).get("h", "")) != String(r.h):
		Game.profile["ban"] = r
		Game.save()

## este aparelho trapaceou: banido na hora (motivo: chave de MOTIVOS; detalhe: o que foi visto, para a equipe)
static func banir_eu(motivo: String, ate := 0, detalhe := "") -> void:
	var r := {"m": motivo, "id": String(Game.profile.get("id", "")), "t": int(Time.get_unix_time_from_system()), "ate": ate, "ap": aparelho()}
	r["h"] = _selo(r)
	if detalhe != "":
		r["x"] = detalhe.left(200)                   # fora do selo: só informação
	if not ativo().is_empty() and int(_cache.get("ate", 0)) == 0:
		return                                      # já banido para sempre
	_cache = r
	_lido = true
	_guardar(r)
	print("[anti-trapaça] banido: ", motivo)
	if on_banido.is_valid():
		on_banido.call(r)

## tira o banimento (a equipe do jogo decidiu na nuvem, ou acabou o tempo)
static func limpar() -> void:
	_cache = {}
	_lido = true
	for a in ARQS:
		if FileAccess.file_exists(a):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(a))
	if Game.profile.has("ban"):
		Game.profile.erase("ban")
		Game.save()

## quem a vigia tirou da partida: denúncia automática (com as provas assinadas, se houver)
static func denuncia_auto(pid: String, motivo: String, provas: Array, partida: String) -> void:
	var l = JSON.parse_string(FileAccess.get_file_as_string(DENUNCIAS)) if FileAccess.file_exists(DENUNCIAS) else []
	if not (l is Array):
		l = []
	(l as Array).append({"t": int(Time.get_unix_time_from_system()), "id": pid, "m": motivo, "partida": partida,
		"por": String(Game.profile.get("id", "")), "pv": provas.slice(0, 6)})
	while (l as Array).size() > 30:
		(l as Array).pop_front()
	var f := FileAccess.open(DENUNCIAS, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(l))
		f.close()

static func texto_motivo(m: String) -> String:
	return Game.t(String(MOTIVOS.get(m, "trapaça")))

## jogo bloqueado (baixar.gd: arquivo baixado estragado): o aviso aparece no saguão e só sai fechando o jogo
static func bloquear(m: String, txt: String, arg := "") -> void:
	if not bloqueio.is_empty():
		return
	bloqueio = {"m": m, "txt": txt, "arg": arg}

static func _camada_viva() -> bool:
	return _camada != null and is_instance_valid(_camada) and not _camada.is_queued_for_deletion()

## aviso por cima de tudo: CONTA BANIDA ou JOGO BLOQUEADO (os dois: só fechar o jogo).
## Devolve a camada (null = pode jogar)
static func tela(host: Node) -> CanvasLayer:
	var r := ativo()
	if r.is_empty():
		if bloqueio.is_empty():
			return null
		if _camada_viva():
			return _camada
		return _tela_bloqueio(host)
	if _camada_viva():
		if String(_camada.name) == "ContaBanida":
			return _camada
		_camada.queue_free()                         # estava bloqueado e agora foi banido
	var layer := CanvasLayer.new()
	layer.name = "ContaBanida"
	layer.layer = 90
	_camada = layer
	host.get_tree().root.add_child.call_deferred(layer)   # pode ser chamado no meio do _ready de uma cena
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.96)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var vp := host.get_viewport().get_visible_rect().size
	var w := minf(720.0, vp.x - 60.0)
	var h := 330.0
	var box := DZUI.panel(dim, Vector2((vp.x - w) / 2.0, (vp.y - h) / 2.0), Vector2(w, h), Color(0.09, 0.05, 0.05, 0.98), 10, Color(0.95, 0.25, 0.2, 0.8))
	var t := DZUI.label(box, Game.tu("Conta banida"), Vector2(0, 22), 40, Color(1, 0.33, 0.28), true)
	t.size.x = w
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var quando := Time.get_datetime_dict_from_unix_time(int(r.get("t", 0)))
	var linhas := [Game.t("Trapaça detectada: %s.") % texto_motivo(String(r.m)),
		Game.t("Data: %02d/%02d/%d") % [int(quando.day), int(quando.month), int(quando.year)]]
	if int(r.get("ate", 0)) > 0:
		var ate := Time.get_datetime_dict_from_unix_time(int(r.ate))
		linhas.append(Game.t("Banida até %02d/%02d/%d.") % [int(ate.day), int(ate.month), int(ate.year)])
	else:
		linhas.append(Game.t("Esta conta não pode mais jogar o Deadzone."))
	var b := DZUI.label(box, "\n".join(linhas), Vector2(30, 92), 21, Color(0.92, 0.92, 0.92))
	b.size = Vector2(w - 60, 150)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bw := 260.0
	var bt := DZUI.panel(box, Vector2((w - bw) / 2.0, h - 78), Vector2(bw, 54), Color(0.75, 0.16, 0.13), 8, Color(1, 1, 1, 0.25))
	var bl := DZUI.label(bt, Game.tu("Sair do jogo"), Vector2(0, 9), 24, Color.WHITE, true)
	bl.size.x = bw
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(bt, func(): host.get_tree().quit(), "fechar")
	return layer

static func _tela_bloqueio(host: Node) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "JogoBloqueado"
	layer.layer = 90
	_camada = layer
	host.get_tree().root.add_child.call_deferred(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var vp := host.get_viewport().get_visible_rect().size
	var w := minf(720.0, vp.x - 60.0)
	var h := 330.0
	var box := DZUI.panel(dim, Vector2((vp.x - w) / 2.0, (vp.y - h) / 2.0), Vector2(w, h), Color(0.08, 0.07, 0.05, 0.98), 10, Color(0.95, 0.7, 0.2, 0.8))
	var t := DZUI.label(box, Game.tu("Jogo bloqueado"), Vector2(0, 22), 40, Color(1, 0.78, 0.3), true)
	t.size.x = w
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var txt := Game.t(String(bloqueio.get("txt", "")))
	if txt.contains("%s"):
		txt = txt % String(bloqueio.get("arg", ""))
	var b := DZUI.label(box, txt, Vector2(30, 96), 22, Color(0.92, 0.92, 0.92))
	b.size = Vector2(w - 60, 140)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# arquivo estragado: só fechando o jogo (na abertura ele é apagado e baixado de novo)
	var bw := 260.0
	var bx := DZUI.panel(box, Vector2((w - bw) / 2.0, h - 78), Vector2(bw, 54), Color(0.75, 0.16, 0.13), 8, Color(1, 1, 1, 0.25))
	var bxl := DZUI.label(bx, Game.tu("Sair do jogo"), Vector2(0, 9), 24, Color.WHITE, true)
	bxl.size.x = bw
	bxl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(bx, func(): host.get_tree().quit(), "fechar")
	return layer
