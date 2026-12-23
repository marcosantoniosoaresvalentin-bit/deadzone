## VOLTA PARA A PARTIDA: a partida online em andamento (Battle Royale com a equipe) fica guardada no celular a cada
## 2 s e quando o jogo vai para o fundo. Se o jogo fechar no meio (internet caiu, o celular fechou o app, bateria),
## ao abrir de novo o saguão pergunta CONTINUAR ou DESISTIR (net_ui.gd offer):
##  - CONTINUAR monta a mesma partida (mesma semente e o relógio de verdade dela, sem ilha e sem avião), põe o jogador
##    onde estava com tudo o que tinha (vida, caído, armas, pentes, munição, itens, capacete, colete, mochila e os
##    números da partida) e pede para quem roda os bots o resto: loot já pego, o que foi largado, caixas e veículos
##    (match_net.gd "vq" / "vsy");
##  - DESISTIR apaga o arquivo.
## O arquivo vai assinado (Game.assinar): mexido à mão não vale. Só vale para a mesma conta, guardado há menos de
## 10 min e numa partida que começou há menos de 40 min. Morreu, a partida acabou ou saiu pelo menu: o arquivo some.
## Sem dado pessoal: ID do jogo, números da partida e o que o jogador carrega.
extends RefCounted

const ARQ := "user://partida_viva.json"
const VALE_S := 600              # guardado há mais disso: a partida seguiu sem ele (não volta)
const PARTIDA_MAX_S := 2400      # partida que começou há mais disso já acabou

## o arquivo (teste no computador com --perfil=nome: um para cada jogador da mesma máquina)
static func _arq() -> String:
	return ARQ if Game.SAVE == Game.SAVE0 else Game.SAVE.replace("perfil_", "partida_viva_")

## gravação que ainda está indo para o disco noutra linha (WorkerThreadPool); -1 = nenhuma
static var _tarefa := -1

## espera a gravação em andamento (antes de gravar de novo, ler ou apagar: o arquivo fica sempre na ordem certa)
static func esperar() -> void:
	if _tarefa >= 0:
		WorkerThreadPool.wait_for_task_completion(_tarefa)
		_tarefa = -1

## grava no .tmp e troca pelo arquivo (pode rodar noutra linha: só recebe os dois textos prontos)
static func _gravar(arq: String, out: String) -> void:
	var tmp := arq + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(out)
	f.close()
	if DirAccess.rename_absolute(tmp, arq) != OK:        # (no Android a troca é de uma vez: nunca fica pela metade)
		DirAccess.remove_absolute(arq)
		DirAccess.rename_absolute(tmp, arq)

## agora = grava já (indo para o fundo, fechando); senão o disco (lento no celular) grava noutra linha e o quadro
## não trava. O texto e a assinatura são feitos aqui (d aponta para dados que a partida ainda muda)
static func salvar(d: Dictionary, agora := false) -> void:
	d["v"] = 1
	d["id"] = String(Game.profile.get("id", ""))
	d["ts"] = int(Time.get_unix_time_from_system())
	var txt := JSON.stringify(d)
	var out := JSON.stringify({"d": txt, "s": Game.assinar(txt + "|volta")})
	var arq := _arq()
	esperar()                                            # uma gravação por vez
	if agora:
		_gravar(arq, out)
	else:
		_tarefa = WorkerThreadPool.add_task(func(): _gravar(arq, out), false, "partida_viva")

## a partida guardada; vazio = nenhuma (ou não vale mais: o arquivo é apagado)
static func ler() -> Dictionary:
	esperar()
	var arq := _arq()
	if not FileAccess.file_exists(arq):
		return {}
	var o = JSON.parse_string(FileAccess.get_file_as_string(arq))
	if not (o is Dictionary) or not ((o as Dictionary).get("d") is String):
		apagar()
		return {}
	var txt := String(o.d)
	if String((o as Dictionary).get("s", "")) != Game.assinar(txt + "|volta"):
		apagar()
		return {}
	var d = JSON.parse_string(txt)
	if not (d is Dictionary) or int((d as Dictionary).get("v", 0)) != 1:
		apagar()
		return {}
	if String(d.get("id", "")) != String(Game.profile.get("id", "")) or String(d.get("id", "")) == "":
		apagar()
		return {}
	var mi = d.get("mi")
	var now := int(Time.get_unix_time_from_system())
	if not (mi is Dictionary) or (mi.get("m", []) as Array).size() < 2 or now - int(d.get("ts", 0)) > VALE_S \
			or int(preload("res://scripts/banimento.gd").hora_partida()) - int(mi.get("t0", 0)) > PARTIDA_MAX_S:
		apagar()
		return {}
	return d

static func existe() -> bool:
	return not ler().is_empty()

static func apagar() -> void:
	esperar()                    # a gravação que ainda estava indo não volta com o arquivo depois de apagado
	var arq := _arq()
	if FileAccess.file_exists(arq):
		DirAccess.remove_absolute(arq)

## o que o jogador carrega (o mesmo formato do _kit_of de main.gd), pronto para o JSON
static func kit(inv) -> Dictionary:
	var sl := []
	for w in inv.slots:
		if w == null:
			sl.append(null)
		else:
			sl.append({"id": String(w.id), "mag": int(w.get("mag", 0)), "att": (w.get("att", {}) as Dictionary).duplicate()})
	return {"slots": sl, "ammo": (inv.ammo as Dictionary).duplicate(), "items": (inv.items as Dictionary).duplicate(),
		"helmet": String(inv.helmet), "helmet_hp": float(inv.helmet_hp), "vest": String(inv.vest), "vest_hp": float(inv.vest_hp),
		"bag": int(inv.bag), "order": (inv.order as Array).duplicate(true), "hand": int(inv.hand)}

## devolve o que o jogador carregava (o JSON trouxe os números como float: volta para int onde o jogo usa int)
static func kit_volta(inv, k: Dictionary) -> int:
	var IT = load("res://scripts/items.gd")
	var sl := [null, null, null]
	var ks = k.get("slots", [])
	if ks is Array:
		for i in mini(3, (ks as Array).size()):
			var w = ks[i]
			if w is Dictionary and IT.WEAPONS.has(String(w.get("id", ""))):
				var att := {}
				var a0 = w.get("att", {})
				if a0 is Dictionary:
					for kk in a0:
						att[String(kk)] = String(a0[kk]) if a0[kk] is String else a0[kk]
				sl[i] = {"id": String(w.id), "mag": int(w.get("mag", 0)), "att": att}
	var am := {}
	var a1 = k.get("ammo", {})
	if a1 is Dictionary:
		for c in a1:
			if int(a1[c]) > 0:
				am[String(c)] = int(a1[c])
	var its := {}
	var i1 = k.get("items", {})
	if i1 is Dictionary:
		for c in i1:
			if int(i1[c]) > 0:
				its[String(c)] = int(i1[c])
	var od := []
	var o1 = k.get("order", [])
	if o1 is Array:
		for e in o1:
			if not (e is Dictionary):
				continue
			var ok := String(e.get("k", ""))
			if its.has(ok) or (ok.begins_with("ammo:") and am.has(ok.substr(5))):
				od.append({"k": ok, "n": int(e.get("n", 0))})
	inv.slots = sl
	inv.ammo = am
	inv.items = its
	inv.order = od
	inv.helmet = String(k.get("helmet", ""))
	inv.helmet_hp = float(k.get("helmet_hp", 0.0))
	inv.vest = String(k.get("vest", ""))
	inv.vest_hp = float(k.get("vest_hp", 0.0))
	inv.bag = int(k.get("bag", 0))
	inv.hand = -1
	var h := int(k.get("hand", -1))
	return h if h >= 0 and h < 3 and sl[h] != null else -1
