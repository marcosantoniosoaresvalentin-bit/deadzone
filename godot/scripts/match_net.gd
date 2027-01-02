## PARTIDA ONLINE DA EQUIPE: os amigos da equipe caem juntos na mesma partida e se veem.
##  - todos usam a mesma semente (caminho do avião, loot e zona iguais) e o mesmo relógio (início = t0);
##  - um aparelho por vez roda os bots (começa no dono da equipe); os outros recebem as posições,
##    animações e tiros dos bots 4x por segundo (o tiro de um parceiro num bot vai para quem roda aplicar);
##  - a partida não depende de ninguém: se quem roda os bots sair (ou ficar 4 s sem mandar nada), o próximo
##    jogador da equipe que ainda está na partida assume na hora, do ponto em que estava (vidas, posições,
##    paraquedas, caídos). Cada troca tem um número ("época"): vale sempre a mais nova, então quem volta
##    depois de cair a conexão só passa a receber, sem duas versões dos bots ao mesmo tempo;
##  - cada jogador manda o próprio estado 10x por segundo (posição, animação, arma, vida, caído, roupa);
##  - loot pego some para todos; o que cai de um bot (ou que alguém larga) aparece para todos;
##  - reanimar parceiro de verdade: quem reanima manda o progresso; no fim o caído levanta.
##  - veículos: cada um diz em que veículo e banco está; quem dirige manda posição, velocidade, direção e
##    vida do veículo junto com o próprio estado. Nos outros aparelhos o veículo segue o que ele manda e o
##    parceiro aparece sentado no banco certo. Explodiu num aparelho, explode em todos.
##  - arma dos outros nas duas mãos, com a boca para a frente (remote_arms.gd), levantada quando eles miram/atiram;
##  - granada: quem joga avisa (saiu da mão, estourou onde); a mesma voa e estoura em todos os aparelhos. O dano,
##    a cegueira e o fogo são contados no aparelho de quem foi pego, só se quem jogou é inimigo (is_foe).
##  - anti-trapaça (vigia_partida.gd): tudo o que chega dos outros é conferido antes de valer; as mensagens importantes
##    saem assinadas (assinatura.gd). Trapaça comprovada = banido na hora (banimento.gd); quem a vigia tira some daqui.
## Sem dado pessoal: nome do jogo, ID do jogo e números da partida.
extends Node3D

const MQTT := preload("res://scripts/mqtt.gd")
const LG := preload("res://scripts/lang.gd")
const DZItems = preload("res://scripts/items.gd")
const DZModels = preload("res://scripts/models.gd")
const DZChute = preload("res://scripts/chute.gd")
const RA = preload("res://scripts/remote_arms.gd")
const DIST = preload("res://scripts/distancias.gd")
const BOTS = preload("res://scripts/bots.gd")     # a mesma regra de animação dos bots (anim_rate)
const INCL = preload("res://scripts/inclinar.gd")   # inclinar para o lado: boneco, acerto e veto
const ROOT := "dz3d/g1/m4/"        # m4: pacote + ritmo que se ajusta (0.99.228) — versões antigas não caem na mesma partida
const ST := ["plane", "fall", "chute", "ground", "down"]
const VIGIA := preload("res://scripts/vigia_partida.gd")
const ASS := preload("res://scripts/assinatura.gd")
const BAN := preload("res://scripts/banimento.gd")
## mensagens que saem assinadas (assinatura.gd): dano, abates, saída, bots, atropelamento, granadas, loot, banimento,
## tiro que eu recusei por já estar atrás da parede (pvx)
const ASSINADOS := ["pvp", "pk", "pk2", "pa", "bye", "hit", "kill", "pfl", "nd", "nb", "vboom", "bh", "ban", "drop", "lt", "like", "pvx"]

var main
var _kc := "?"                 # meus chaveiros na rede (chaveiros.gd codigo), lido uma vez por partida
var player
var bots
var loot
var gun
var me := ""
var host := ""
var room := ""
var members: Array = []
var is_host := false
var mq
var peers := {}          # id -> {n, model, ap, tag, hand, pos, tpos, rot, trot, anim, dead, downed, air, stance, last, chute, shirt, shoes}
var _send_t := 0.0
var _bot_t := 0.0
var _anims: Array = []   # nomes das animações (índice no pacote dos bots)
var _shots := {}         # bot índice -> tiros desde o último pacote
var _rv := {}            # id caído -> [progresso, último ms]
var epoch := 0           # quantas vezes trocou quem roda os bots
var _host_seen := 0      # último pacote dos bots (ms)
var _host_vivo := 0      # último estado de quem roda os bots (ms)
var _ai_t := 0.0
var _gone := {}          # quem saiu da partida
var _elect_t := 0.0
var results := {}        # fim de partida: id -> números de cada jogador ("ai": assistências e bots parceiros, de quem roda os bots)
var likes := {}          # curtidas desta partida: id -> {quem curtiu: true}
var _gid := 0            # número das minhas granadas
var vigia                # anti-trapaça (vigia_partida.gd): confere o que chega dos outros
var _q := 0              # número das minhas mensagens assinadas nesta partida
var _raw := ""           # texto da mensagem que está sendo lida (conferir a assinatura)
var _st_n := 0           # estados mandados
## estado assinado (prova para a vigia): pelo relógio, no máximo 1 a cada ASSINADO_MS. Antes era 1 em cada 5 estados,
## e com os estados extras (mudou de pose, atirou) passavam de 5 assinados por segundo, que a fila do limite de envio
## (mqtt.gd) não pode juntar. "sn" segue de 5 em 5 (vigia_partida.gd _seguidas confere a sequência)
const ASSINADO_MS := 450
var _sn := 0
var _sn_ms := -100000
## TIROS DENTRO DO ESTADO (0.99.226): cada tiro era uma mensagem ("shot") e a automática somava 10 a 13 por segundo
## às 10 de posição. O servidor público segura a conexão que manda mais de ~10 por segundo: tudo (posição, acertos,
## até a resposta do ping) chegava segundos atrasado bem na hora da troca de tiros. Agora os tiros vão no próximo
## estado ("sh"); cada um segue em todos os estados de TIRO_JANELA ms (3 ou 4 seguidos), para não sumir quando um
## estado se perde ou é trocado na fila por um mais novo (mqtt.gd), e quem recebe não repete pelo número dele
const TIRO_JANELA := 350
var _tiros: Array = []          # [número, ms, origem, ponto, arma, silenciador]
var _tiro_n := randi() % 1000000
var _tiro_novo := false
var _tiro_visto := {}           # id -> maior número de tiro dele já mostrado aqui
## BALA NA LATARIA (0.99.251): o tiro que bate num veículo vai no estado ("vt"), do mesmo jeito dos tiros: quem recebe
## toca o "tchang" do metal e solta a faísca no mesmo lugar do veículo dele, tira a vida do veículo na cópia dele (quem
## dirige vê a lataria baixando; antes só a cópia de quem atirou sabia) e, se está dentro, vê de onde vem o tiro
var _vtiros: Array = []         # [número, ms, veículo, ponto no veículo, origem, acertos, quadro, bot]
var _vt_n := randi() % 1000000
var _vt_visto := {}             # id -> maior número de "vt" dele já aplicado aqui
var _vt_janela := {}            # id -> [começo da janela (ms), acertos nela]: limite por segundo
const VT_MAX_S := 60            # acertos em veículos por segundo de um aparelho, no máximo (escopeta automática)
var _chave_t := 0.0      # mandar de novo a minha chave pública (fica guardada no servidor)
var _banido := false     # este aparelho foi banido nesta partida
var _pvp := {}           # meus acertos deste quadro em inimigos de verdade: "id\narma" -> [[dano, cabeça], ...]
var _pvp_o := {}         # de onde saiu a bala do primeiro acerto de cada grupo do _pvp (vai no aviso: "o")
var tiro_o = null        # origem do último raio de tiro em inimigos de verdade (ray_hit do br_net/contra_net)
var _nv_ms := -999999    # última vez que passei perto de um veículo (vai nos estados assinados: a vigia dos outros sabe)
var _vigia_t := 0.0
var _t0 := 0             # relógio das mensagens assinadas: hora de verdade na entrada + o relógio do aparelho desde então
var _t0_ms := 0          # (não volta para trás nem se eu cair e voltar para a mesma partida)
var seed_n := 0          # loot do mapa: 1 até seed_n - 1 (mesma semente: iguais em todos os aparelhos)
# volta para a partida (partida_viva.gd): quem entrou de novo pede o estado da partida para quem roda os bots
var em_volta := false    # entrou de novo numa partida que tinha fechado no meio (espera o pacote dos bots)
var _vb_ok := false      # já chegou um pacote dos bots
var _vq := false         # esperando a resposta do pedido ("vq")
var _vq_t := 0.0
var _vq_n := 0
var _vq_sid := ""
var _vq_parts := {}      # pedaço -> mensagem
# abates de jogadores de verdade (br_net / contra_net): quem morre decide quem fica com o abate e avisa ("pk")
var _hit_by := ""        # último inimigo de verdade que me acertou (tiro, granada, fogo, atropelo)
var _hit_ms := 0
var _hit_k := ""         # "nome|arma" desse acerto (chat de abates)
var _hit_hs := false     # esse acerto pegou na cabeça
var _knock_by := ""      # quem me derrubou (caído): fica com o abate se eu morrer caído sem ninguém acabar
var _knock_k := ""
var _knock_hs := false   # a queda veio de um tiro na cabeça (o abate na cabeça é de quem derrubou)
var _knock_bot := false  # quem me derrubou foi um bot: o abate é dele (nenhum jogador), quem finalizar só ganha assistência
var _was_dead := false
var _creditou := false   # esta morte já foi decidida (abate_credito)
var _mortes := 0         # quantas vezes morri nesta partida (número do abate)
var _pk_ses := 0         # marca desta entrada na partida (o número do abate nunca se repete, nem voltando ao jogo)
var _pk_pend := {}       # número do abate -> {d, n, t}: mando de novo até quem matou confirmar ("pka")
var _pk_vistos := {}     # números de abates já contados aqui (o mesmo abate chegando de novo não conta outra vez)
var _vq_live := {"lt": {}, "drop": {}, "box": {}, "bx": {}}    # chegou ao vivo depois do pedido (vale mais que o pacote)
var _v_out: Array = []   # pedaços para mandar (um por quadro: não enche a conexão de uma vez)

func setup(m, info: Dictionary) -> void:
	_t0 = int(Time.get_unix_time_from_system() * 1000.0)
	_t0_ms = Time.get_ticks_msec()
	_q = _t0                                              # número das mensagens: continua crescendo se eu voltar
	_pk_ses = (_t0 / 1000) % 1000000                       # (número dos meus abates: diferente a cada entrada)
	main = m
	player = m.player
	bots = m.bots
	loot = m.loot
	gun = m.gun
	me = String(Game.profile.id)
	host = String(info.get("host", me))
	members = info.get("m", [me])
	is_host = host == me
	_host_seen = Time.get_ticks_msec() + 12000           # carregando: espera antes de achar que o dono sumiu
	seed_n = int(loot.next_id)                           # loot do mapa: números 1 até seed_n - 1 (iguais em todos)
	loot.next_id += 1000000 * maxi(0, members.find(me))      # cada um numera o que larga numa faixa própria
	room = ROOT + host + "_" + str(int(info.get("seed", 0))) + "/"
	vigia = VIGIA.new(self, me, room.sha256_text().substr(0, 10))
	vigia.on_ban = _on_ban
	vigia.on_suspeito = func(pid: String) -> void: BAN.denuncia_auto(pid, "suspeito", [], match_id())
	mq = MQTT.new()
	mq.compartilhar = false                              # conexão própria: a partida tem o limite de envio dela (mqtt.gd TAXA)
	# 0.99.228: tudo o que espera a vez sai junto numa mensagem só (mqtt.gd PACOTE: o servidor conta mensagens) e o
	# ritmo segue a volta do meu estado (mqtt.gd adapta: servidor cheio, manda menos em vez de fazer fila lá). O meu
	# pacote voltando só entrega o meu estado (a volta); bots e eventos meus nem são lidos
	mq.grupo = room
	mq.grupo_eu = me
	mq.adapta = true
	mq.eco_topico = room + "s/" + me
	mq.silencio_ms = 3000                                # nada chegando por 3 s: confere se a conexão vive (morta: ~15 s)
	mq.ip_semente = room                                 # todos da sala entram pelo mesmo endereço do servidor
	mq.on_message = _rx
	mq.on_connected = func(): mq.subscribe(room + "#")
	add_child(mq)
	mq.start("dzm_" + me + "_" + str(randi() % 100000))
	var ap: AnimationPlayer = player.model.get_node_or_null("DZAnim")
	if ap:
		_anims = Array(ap.get_animation_list())
	# ganchos: o que eu faço vai para os outros
	bots.puppet = not is_host
	bots.on_remote_hit = func(i: int, d: float, h: bool): _bh_junta(i, d, h)
	bots.remote_player = func(id: String): return peers[id] if peers.has(id) else {}
	bots.remote_ids = func(): return peers.keys()
	bots.on_hit_remote = func(id: String, d: float, h: bool, by: String, src: Vector3): _ev({"k": "hit", "to": id, "d": d, "h": h, "by": by, "sx": src.x, "sy": src.y, "sz": src.z})
	bots.on_kill_remote = func(id: String, nm: String): _ev({"k": "kill", "to": id, "n": nm})
	bots.on_revive_remote = func(id: String, p: float): _ev({"k": "rv", "to": id, "p": p})
	bots.on_shot = func(i: int): _shots[i] = int(_shots.get(i, 0)) + 1
	if "on_veh_hit" in bots:
		bots.on_veh_hit = func(v, p: Vector3, src: Vector3): veh_hit(v, p, 0, src, true)   # bala de bot na lataria
	bots.on_fling = func(i: int, v: Vector3): _ev({"k": "bfl", "i": i, "v": _v3(v)})
	bots.on_fling_remote = func(id: String, v: Vector3, d: float, by: String): _ev({"k": "pfl", "to": id, "v": _v3(v), "d": d, "by": by})
	loot.on_add = func(id: int, it: Dictionary):
		if _vq:
			_vq_live.drop[id] = true
		_ev({"k": "drop", "id": id, "key": it.key, "n": it.n, "p": _v3(it.pos), "r": snappedf(float(it.rot), 0.01), "x": _extra(it)})
	loot.on_take = func(id: int):
		if _vq:
			_vq_live.lt[id] = true
		_ev({"k": "lt", "id": id})
	pre_bonecos(members.size() - 1)                  # os bonecos da equipe já montados atrás da capa de carregamento

static func _v3(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

static func _extra(it: Dictionary) -> Dictionary:
	var x := {}
	for k in ["mag", "att", "hp"]:
		if it.has(k):
			x[k] = it[k]
	return x

## caixas de loot (deathbox.gd): criar, pedir item, resposta, guardar, sumir
func box_ev(d: Dictionary) -> void:
	_ev(d)

func _ev(d: Dictionary) -> void:
	if mq == null:
		return
	d["from"] = me
	if String(d.get("k", "")) in ASSINADOS:
		_pub_assinado(room + "e", d)
	else:
		if diag:
			_diag(room + "e", d, JSON.stringify(d).length())
		mq.publish(room + "e", d)

## diagnóstico dos testes (desligado no jogo): o que eu mando, por tipo -> [quantas, bytes]
var diag := false
var diag_env := {}
func _diag(topic: String, d: Dictionary, n: int) -> void:
	var k := topic.trim_prefix(room)
	if k == "e":
		k = "e:" + String(d.get("k", "?"))
	elif k.begins_with("s/"):
		k = "s"
	var v: Array = diag_env.get(k, [0, 0])
	v[0] = int(v[0]) + 1
	v[1] = int(v[1]) + n
	diag_env[k] = v

## mensagem assinada (assinatura.gd): o número, o relógio e a marca da partida vão dentro do que é assinado
## tipo: o da fila do limite de envio (mqtt.gd): 0 = sai sempre e na ordem, 1 = o mais novo no tópico troca o que
## ainda espera (pacote dos bots: só o último importa)
func _pub_assinado(topic: String, d: Dictionary, retain := false, tipo := 0) -> void:
	if mq == null:
		return
	_q += 1
	d["_q"] = _q                                     # número (a mesma mensagem duas vezes não vale)
	d["_ts"] = _meu_ts()                             # meu relógio (cadência e velocidade pelo relógio de quem mandou)
	d["_mt"] = vigia.tag if vigia else ""            # marca da partida (mensagem de outra partida não vale)
	var txt := JSON.stringify(d)
	if diag:
		_diag(topic, d, txt.length() + 240)          # + a assinatura
	if not ASS.assinar(txt, self, &"_sai_assinado", [topic, retain, tipo]):
		mq.publish_text(topic, txt, retain, tipo)    # sem assinador (teste sem o Game.init): sai sem assinatura
		if topic == room + "b":
			_bots_pend = 0

## meu relógio nas mensagens assinadas (ms): anda com o relógio do aparelho, começando na hora de verdade da entrada
func _meu_ts() -> int:
	return _t0 + Time.get_ticks_msec() - _t0_ms

func _sai_assinado(txt: String, x: Variant) -> void:
	if String(x[0]) == room + "b":
		_bots_pend = 0                               # saiu da assinatura (agora mqtt.gd na_fila diz se já foi)
	if mq:
		mq.publish_text(String(x[0]), txt, bool(x[1]), int(x[2]) if (x as Array).size() > 2 else 0)

## a vigia tirou alguém da partida (para mim): some daqui como quem saiu; comprovado, a prova vai para a sala
func _on_ban(pid: String, motivo: String, provas: Array, certeza: bool) -> void:
	_gone[pid] = true
	var e: Dictionary = peers.get(pid, {})
	var f = get("foes")
	if e.is_empty() and f is Dictionary:
		e = (f as Dictionary).get(pid, {})
	if not e.is_empty():
		e.dead = true
		e.last = 0
	if pid == host and not is_host:
		_host_seen = 0                              # quem rodava os bots saiu: troca já
		_elect()
	if certeza and not provas.is_empty():
		_ev({"k": "ban", "to": pid, "m": motivo, "pv": provas})
	BAN.denuncia_auto(pid, motivo, provas, match_id())

## a prova é minha (este aparelho mandou um valor impossível): banido na hora, volta ao saguão (aviso CONTA BANIDA)
func _me_banir(motivo: String) -> void:
	if _banido:
		return
	_banido = true
	BAN.banir_eu(motivo)
	leave()
	Game.go_lobby()

## jogadores de verdade da equipe que estão de pé (para poder cair em vez de morrer)
## marcação de item para a equipe (pings.gd)
func send_ping(d: Dictionary) -> void:
	_ev(d)

## aviso para a sala (líder do salto, salto_lider.gd: passar, pedir e recusar a liderança)
func send_ev(d: Dictionary) -> void:
	_ev(d)

## joguei a lata vazia do energético no chão (ou o frasco do analgésico e a tampa dele: kind): os outros também
## veem caindo (cada aparelho faz a física)
func can_toss(at: Transform3D, lv: Vector3, av: Vector3, kind := "lata") -> void:
	var q := at.basis.get_rotation_quaternion()
	var d := {"k": "lata", "p": _v3(at.origin), "q": [snappedf(q.x, 0.001), snappedf(q.y, 0.001), snappedf(q.z, 0.001), snappedf(q.w, 0.001)],
		"v": _v3(lv), "a": _v3(av)}
	if kind != "lata":
		d["t"] = kind
	_ev(d)

func standing() -> int:
	var n := 0
	for id in peers:
		var e: Dictionary = peers[id]
		if not e.dead and (not e.downed or bool(e.get("dna", false))):
			n += 1                                  # caído com adrenalina ainda levanta sozinho
	return n

## parceiro de verdade caído perto de mim (para reanimar)
func downed_near(p: Vector3, r: float) -> String:
	for id in peers:
		var e: Dictionary = peers[id]
		if e.downed and not e.dead and (e.pos as Vector3).distance_to(p) < r:
			return id
	return ""

func send_revive(id: String, p: float) -> void:
	_ev({"k": "rv", "to": id, "p": p})

## estou reanimando um bot parceiro, mas os bots rodam em outro aparelho: o progresso vai para ele (o bot fica parado
## sem sangrar enquanto chega; no fim ele levanta lá e volta para todos no próximo retrato dos bots)
var _rb := {}            # (quem roda os bots) índice do bot -> última vez que chegou o progresso
func send_revive_bot(i: int, p: float) -> void:
	_ev({"k": "rb", "i": i, "p": p})

## chat de abates: o que aconteceu neste aparelho (bot que eu rodo, ou eu mesmo) vai para todos da partida
func send_kf(a: Dictionary, v: Dictionary, w: String, knock: bool, ass := {}) -> void:
	var d := {"k": "kf", "a": a, "v": v, "w": w, "kn": knock}
	if not ass.is_empty():
		d["as"] = ass                               # quem finalizou (assistência): "dono + quem finalizou"
	_ev(d)

# ---------------- receber ----------------
## lê a rede no começo do quadro, antes de mexer nos bonecos (mqtt.gd ler): o estado que chegou vale já neste quadro
## e a hora da chegada fica certa (_idade). Antes só o nó da conexão lia, depois deste: um quadro a mais de atraso.
## Uma vez por quadro (br_net chama antes de juntar parceiros e inimigos)
var _lido_f := -1
func _ler_rede() -> void:
	var f := Engine.get_process_frames()
	if f == _lido_f:
		return
	_lido_f = f
	_veto_fila_tick()                               # tiros que esperavam raios (_escondido): antes das mensagens novas
	_pvx_tick()
	if mq == null or not is_instance_valid(mq) or not mq.connected or not mq.has_method("ler"):
		return
	mq.ler()

## o meu estado voltou do servidor (assino room/#: recebo o que mando). A volta mede a minha internet: vale a menor
## dos últimos 5 a 10 s (o assinado sai depois e a variação só soma). Vai nos meus estados ("eo") e acerta o
## adiantamento dos bonecos (_idade) e a janela do tiro escondido (_janela)
const ECO_BALDE := 5000         # ms de cada balde (a menor vale de 5 a 10 s: a rota muda)
var _eco_ms := -1               # menor volta recente (ms); -1 = ainda não mediu
var _eco_a := -1                # menor volta do balde atual
var _eco_b := -1                # e do anterior
var _eco_t := 0                 # começo do balde atual (ms)
func _eco_rx(d: Dictionary) -> void:
	var ms := int(_num(d.get("ms"), -1.0))
	if ms <= 0:
		return
	var rtt := _meu_ts() - ms
	if rtt < 0 or rtt > 3000:
		return
	var agora := Time.get_ticks_msec()
	if _eco_a < 0 or agora - _eco_t >= ECO_BALDE:
		_eco_b = _eco_a
		_eco_a = rtt
		_eco_t = agora
	else:
		_eco_a = mini(_eco_a, rtt)
	_eco_ms = _eco_a if _eco_b < 0 else mini(_eco_a, _eco_b)

func _rx(topic: String, d: Dictionary, raw := "") -> void:
	_raw = raw if raw != "" else (String(mq.raw_text) if mq else "")
	var k := topic.substr(room.length())
	if k.begins_with("s/"):
		var pid := k.substr(2)
		if pid == me:
			_eco_rx(d)                              # o meu estado voltou: tempo da volta (_eco_ms)
			var ems := int(_num(d.get("ms"), -1.0))
			if ems > 0 and mq:
				mq.eco(_meu_ts() - ems)             # e o ritmo de envio segue a volta (mqtt.gd adapta)
		elif vigia == null or vigia.estado(pid, d, _raw):
			if d.has("vz"):
				vz_on[pid] = Time.get_ticks_msec()  # está com o microfone ligado (a voz abre a conexão dela)
			if pid == host:
				_host_vivo = Time.get_ticks_msec()
			_peer_state(pid, d)
			if d.has("sh"):
				_tiros_rx(pid, d.get("sh"))
			if d.has("vt"):
				_vt_rx(pid, d.get("vt"))
	elif k.begins_with("k/"):
		var kid := k.substr(2)
		if vigia and kid != me:
			vigia.chave(kid, String(d.get("pub", "")))      # chave pública de quem está na partida
	elif k == "b":
		var hh := String(d.get("h", host))
		var ep := int(d.get("ep", 0))
		if hh == me:
			return
		if ep < epoch or (ep == epoch and hh != host and _rank(hh) > _rank(host)):
			return                                          # versão velha (quem voltou depois de cair)
		if vigia and not vigia.bot_snap(hh, ep, _raw, d):
			return                                          # não foi ele, ou troca fora das regras
		if is_host:
			_step_down()
		host = hh
		epoch = ep
		_host_seen = Time.get_ticks_msec()
		_vb_ok = true
		var bts := _bot_ts(hh, d)                   # relógio do dono e idade do pacote: as marionetes andam junto
		bots.apply_snapshot(d, _anims, bts, float(_bt.get("dr_av", 0.0)))
		_zona_acerta(d)
	elif k.begins_with("r/"):
		var rid := k.substr(2)
		if rid != me and not d.is_empty():
			results[rid] = d
	elif k == "e":
		if String(d.get("from", "")) == me:
			return
		_event(d)

# ---------------- fim de partida ----------------
## identificador desta partida (dono + semente)
func match_id() -> String:
	return room.substr(ROOT.length()).trim_suffix("/")

## meus números do fim de partida (guardados no servidor: quem abrir o resultado depois também recebe)
func publish_result(d: Dictionary) -> void:
	if mq:
		mq.publish(room + "r/" + me, d, true)

## quem roda os bots manda as assistências e os números dos bots parceiros
func publish_ai(d: Dictionary) -> void:
	if mq and is_host:
		results["ai"] = d
		mq.publish(room + "r/ai", d, true)

## curtir um jogador desta partida (uma vez por jogador; não dá para curtir a si mesmo)
func like(id: String) -> bool:
	if id == me or id == "" or liked(id):
		return false
	if not likes.has(id):
		likes[id] = {}
		likes[id][me] = true
	else:
		likes[id][me] = true
	_ev({"k": "like", "to": id})
	return true

func liked(id: String) -> bool:
	return (likes.get(id, {}) as Dictionary).has(me)

func like_count(id: String) -> int:
	return (likes.get(id, {}) as Dictionary).size()

func _event(d: Dictionary) -> void:
	var to := String(d.get("to", ""))
	var from := String(d.get("from", ""))
	var kk := String(d.get("k", ""))
	if vigia and not vigia.simples(from):
		return                                      # de fora da partida (ou banido)
	match kk:
		"ban":                                      # alguém comprovou trapaça (a prova vem junto: confiro sozinho)
			if vigia and vigia.aviso_ban(from, d, _raw) == 1:
				_me_banir(String(d.get("m", "")))
		"sq", "sa", "sd":                           # pedidos do pager (supply.gd)
			var sp = get_parent().get("supply")
			if sp:
				sp.net_event(d)
		"jlp", "jlr", "jln":                        # líder do salto: passou, pediu ou recusou a liderança (salto_lider.gd)
			var sl = get_parent().get("salto")
			if sl:
				sl.net_event(d)
		"bh":                                       # parceiro acertou um bot (eu sou o dono)
			if is_host and (vigia == null or vigia.bot_dano(from, d, _raw)):
				var i := int(d.i)
				if i >= 0 and i < bots.list.size():
					var l = d.get("l")
					if l is Array and (l as Array).size() > 1:
						for x in l:                     # chumbos do mesmo tiro (vigia.bot_dano conferiu cada um)
							bots.damage(bots.list[i], float(x[0]), bool(x[1]), "R:" + String(d.from))
					else:
						bots.damage(bots.list[i], float(d.d), bool(d.h), "R:" + String(d.from))
		"hit":                                      # um bot me acertou
			if to == me and not player.dead and (vigia == null or vigia.bot_hit(from, d, _raw)) and _veto_ou_fila(d):
				_hit_aplica(d)                      # (o que ficou na fila do _escondido é aplicado depois, lá)
		"bfl":                                      # um parceiro atropelou um bot: aqui ele voa igual
			var i := int(d.i)
			if i >= 0 and i < bots.list.size():
				var v: Array = d.v
				bots.fling(bots.list[i], Vector3(v[0], v[1], v[2]))
		"pfl":                                      # fui atropelado: voo, caio e levo o golpe
			if to == me and not player.dead and (vigia == null or vigia.atropelo(from, d, _raw)):
				if is_foe(from):
					abate_acerto(from, String(d.get("by", "")), false)   # inimigo me atropelou: ele fica com o abate
				var v = d.get("v")
				if v is Array and (v as Array).size() >= 3:    # nulo ou lista curta fechava o APK
					player.fling(Vector3(_num(v[0], 0.0), _num(v[1], 0.0), _num(v[2], 0.0)), _num(d.get("d"), 0.0), String(d.get("by", "")))
		"kill":                                     # derrubei um bot (o dono avisa)
			if to == me and (vigia == null or vigia.bot_kill(from, d, _raw)):
				if gun:
					gun.kill_confirmed("b:" + String(d.get("n", "")))
				bots.kills += 1
				if bots.on_player_kill.is_valid():
					bots.on_player_kill.call(String(d.n))
		"kf":                                       # chat de abates: aconteceu em outro aparelho
			var mm = get_parent()
			if mm and mm.has_method("kf_rx"):
				mm.kf_rx(d)
		"pka":                                      # quem matou confirmou que contou o abate: paro de mandar de novo
			if to == me:
				_pk_pend.erase(String(d.get("kid", "")))
		"pvx":                                      # quem eu acertei recusou tiros meus (já estava atrás da parede):
			if to == me and vigia:                  # a vigia confere e tira esse dano do "imortal" (vigia_partida.gd)
				vigia.recusa(from, d, _raw)
		"rb":                                       # um parceiro de verdade está reanimando um bot (eu rodo os bots)
			var bi := int(d.get("i", -1))
			if is_host and not bots.puppet and bi >= 0 and bi < bots.list.size():
				var bb: Dictionary = bots.list[bi]
				if not bb.dead and String(bb.st) == "down" and int(bb.team) == (1 if is_foe(from) else 0):
					var pp := clampf(float(d.get("p", 0.0)), 0.0, 1.0)
					_rb[bi] = Time.get_ticks_msec()
					if pp >= 1.0:
						_rb.erase(bi)
						bots.revive(bb)
					else:
						bb.rev_p = maxf(pp, 0.001)
		"rv":                                       # estão me reanimando
			if to == me and player.downed:
				player.revive_p = maxf(float(d.p), 0.001)
				_rv[me] = Time.get_ticks_msec()
				if float(d.p) >= 1.0:
					player.revive_up()
		"drop":
			if vigia and (vigia._critico(from, _raw, d) < 0 or not vigia.loot_drop(from, d)):
				return
			if _vq:
				_vq_live.drop[int(d.id)] = true
			if not loot.items.has(int(d.id)):
				var p: Array = d.p
				loot.add_id(int(d.id), String(d.key), int(d.n), Vector3(p[0], p[1], p[2]), float(d.r), d.get("x", {}))
		"lt":
			if vigia and (vigia._critico(from, _raw, d) < 0 or not vigia.loot_pega(from)):
				return
			if _vq:
				_vq_live.lt[int(d.id)] = true
			loot.remove_silent(int(d.id))
		"cq":                                       # alguém quebrou cactos (cactos.gd): quebram aqui também
			var cq = get_parent().get("cactos")
			if cq and is_instance_valid(cq):
				cq.net_event(d, from)
		"vq":                                       # alguém voltou para a partida (o jogo dele fechou no meio)
			_gone.erase(from)                       # o "bye" de quando fechou não vale mais
			if is_host:
				_v_responde(from, String(d.get("sid", "")))
		"vsy":                                      # a resposta do meu pedido (em pedaços)
			if to == me and _vq and String(d.get("sid", "")) == _vq_sid:
				_vq_parts[int(d.get("i", 0))] = d
				if _vq_parts.size() >= int(d.get("n", 999)):
					_v_aplica()
		"lata":                                     # alguém jogou a lata do energético (ou o frasco/tampa do remédio) no chão
			if gun and d.has("p"):
				var p: Array = d.p
				var q: Array = d.get("q", [0, 0, 0, 1])
				var v: Array = d.get("v", [0, 0, 0])
				var a: Array = d.get("a", [0, 0, 0])
				var b := Basis(Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])).normalized())
				var kind := String(d.get("t", "lata"))
				if kind in ["lata", "frasco", "tampa", "galao", "caneta", "tampa_caneta"]:
					gun.spawn_can(Transform3D(b, Vector3(p[0], p[1], p[2])), Vector3(v[0], v[1], v[2]), Vector3(a[0], a[1], a[2]), null, kind)
		"box", "btq", "bt", "bp", "bx":
			if _vq and (kk == "box" or kk == "bx"):
				_vq_live[kk][int(d.get("b", -1))] = true
			var bx = get_parent().get("boxes")
			if bx:
				bx.net_event(d)
		"shd":                                      # escudo de campo de um parceiro (montou / perdeu um pedaço)
			var sh = get_parent().get("shields")
			if sh:
				sh.net_event(d)
		"vboom":
			var V = get_parent().get("vehicles")
			if V and (vigia == null or vigia.veiculo_boom(from, int(d.get("i", -1)), _raw, d)):
				V.net_boom(int(d.get("i", -1)))
		"vfuel":                                    # alguém abasteceu um veículo com o galão
			var V = get_parent().get("vehicles")
			if V:
				V.net_fuel(int(d.get("i", -1)), float(d.get("l", 0.0)))
		"vpneu":                                    # pneu de um buggy furou (tiro) ou foi trocado
			var V = get_parent().get("vehicles")
			if V:
				V.net_tire(int(d.get("i", -1)), int(d.get("w", -1)), int(d.get("f", 1)))
		"ping", "unping", "tping":
			var pg = get_parent().get("pings")
			if pg:
				pg.remote(d)
		"egm":                                      # a águia de um parceiro viu inimigos
			var pt = get_parent().get("pet")
			if pt:
				pt.remote(d)
		"like":                                     # alguém curtiu um jogador da partida
			if vigia and vigia._critico(from, _raw, d) < 0:
				return
			var lf := String(d.get("from", ""))
			if not likes.has(to):
				likes[to] = {}
			if lf != "" and lf != to and not (likes[to] as Dictionary).has(lf):
				likes[to][lf] = true
				if to == me:
					Game.profile["likes"] = int(Game.profile.get("likes", 0)) + 1     # fica no perfil
					Game.save()
		"bye":                                      # saiu da partida
			if vigia and not vigia.saida(from, d, _raw):
				return                                  # outro se passando por ele
			var pid := String(d.get("from", ""))
			_gone[pid] = true
			if peers.has(pid):
				peers[pid].dead = true
				peers[pid].last = 0
			if pid == host and not is_host:
				_host_seen = 0                              # quem rodava os bots saiu: troca já
				_elect()
		"shot":
			var o: Array = d.o
			var q: Array = d.p
			var so := Vector3(o[0], o[1], o[2])
			var sil := int(_num(d.get("s"), 0.0)) == 1         # com silenciador (versões antigas não mandam: sem)
			gun._tracer(so, Vector3(q[0], q[1], q[2]))
			gun.remote_shot_sound(so, String(d.get("w", "")), sil, "R:" + from, is_foe(from))
			if bots and bots.has_method("ouvir_tiro"):
				bots.ouvir_tiro(so, sil, "R:" + from)           # os bots (no aparelho que roda eles) ouvem também
		"nd":                                       # alguém jogou uma granada: a mesma voa aqui
			if gun and (vigia == null or vigia.granada(from, d, false, _raw)):
				gun.remote_nade(String(d.get("from", "")), d, is_foe(String(d.get("from", ""))))
		"nb":                                       # a granada de alguém estourou: aqui estoura no mesmo ponto
			if gun and (vigia == null or vigia.granada(from, d, true, _raw)):
				gun.remote_boom(String(d.get("from", "")), d, is_foe(String(d.get("from", ""))))

# ---------------- parceiros de verdade ----------------
## posição nova de quem está em outro aparelho. O jogo dele o mudou de lugar de propósito (rodada nova do Contra Squad,
## volta pelo pager, saiu da água: "tp" muda) ou o pulo é grande demais para ser andando: aparece direto lá. Antes o
## boneco ia deslizando do lugar antigo até o novo (no Contra Squad, vinha voando do morro e parecia cair do céu)
const SALTO_LONGE := 25.0
const VEL_MAX := 9.5            # m/s a pé (vigia_partida.gd: RAPIDO_IND): mais que isso não adianta o boneco
## true = estado novo. false = chegou depois de um mais novo (o assinado sai um pouco depois do seguinte): não vale
## (antes o boneco voltava para trás por um instante). "ms" e "v" são novos: sem eles (versão antiga) vale sempre.
## Mais de 1 s sem estado que valeu: vale (o relógio dele voltou; antes o boneco ficava parado até 2 s). "eo" (a volta
## dele pelo servidor) e "vy" (subida) também são novos: sem eles, a minha volta no lugar e o boneco não sobe junto
func _tp_peer(e: Dictionary, m: Dictionary) -> bool:
	var ms := int(_num(m.get("ms"), -1.0))
	var ms0 := int(e.get("ms", -1))
	if ms > 0 and ms0 > 0 and ms <= ms0 and ms0 - ms < 2000 and Time.get_ticks_msec() - int(e.get("last", 0)) < 1000:
		return false
	# de quanto em quanto tempo os estados dele chegam (os 8 últimos): o boneco anda sozinho por esse tempo antes de
	# frear (_mover). Com o limite de envio chegam 3-6 por segundo, não 10: com 0,3 s fixos o boneco parava e
	# pulava a cada estado
	var l0 := int(e.get("last", 0))
	if l0 > 0:
		var ivs: Array = e.get("dr_ivs", [])
		ivs.append(clampi(Time.get_ticks_msec() - l0, 0, 3000))
		if ivs.size() > 8:
			ivs.pop_front()
		e["dr_ivs"] = ivs
		var so := ivs.duplicate()
		so.sort()
		var p75 := float(so[int(0.75 * float(so.size() - 1))]) / 1000.0
		e["dr_p75"] = p75
		e["dr_hz"] = clampf(1.25 * p75, PREV_MAX - PREV_AVANCO, HZ_MAX)
	var eo = m.get("eo")
	if eo != null:
		e["dr_eo"] = clampi(int(_num(eo, -1.0)), -1, 3000)
	var ac = m.get("av")
	if ac != null:
		e["dr_cb"] = clampi(int(_num(ac, -1.0)), -1, 1000)    # até quanto a conta dele adianta os bonecos (_janela)
	_idade(e, ms, ms0)                              # idade do estado ao chegar (dr_av): o quanto adiantar
	# giro: taxa entre os dois últimos "r" no relógio dele (_mover adianta o boneco virando); e.trot ainda é o anterior
	var r := _num(m.get("r"), float(e.get("trot", 0.0)))
	var gw := 0.0
	if ms > 0 and ms0 > 0 and ms - ms0 >= 30 and ms - ms0 <= 400:
		gw = clampf(wrapf(r - float(e.get("trot", r)), -PI, PI) * 1000.0 / float(ms - ms0), -GIRO_MAX, GIRO_MAX)
	e["dr_w"] = gw
	e["ms"] = ms
	var np := Vector3(_num(m.get("x"), 0.0), _num(m.get("y"), 0.0), _num(m.get("z"), 0.0))
	var tp := int(_num(m.get("tp"), 0.0))
	var ar := int(_num(m.get("air"), 0.0))         # 2+ = caindo, paraquedas ou asa (vem sem velocidade)
	if tp != int(e.get("tpn", tp)) or (e.pos as Vector3).distance_to(np) > (SALTO_LONGE if ar < 2 else 150.0):
		e.pos = np
	e["tpn"] = tp
	e.tpos = np
	var v := Vector3.ZERO
	var mv = m.get("v")
	if mv is Array and (mv as Array).size() >= 2:
		var vh := Vector2(clampf(_num(mv[0], 0.0), -VEL_MAX, VEL_MAX), clampf(_num(mv[1], 0.0), -VEL_MAX, VEL_MAX)).limit_length(VEL_MAX)
		var sy := vh.length() * 1.2                 # subida: rampa ou escada de até ~50 graus
		v = Vector3(vh.x, clampf(_num(m.get("vy"), 0.0), -sy, sy), vh.y)
	if ar >= 2 and v == Vector3.ZERO:
		# no ar: vai do lugar de agora até o novo no tempo entre dois estados (um estado atrasado, sem pular;
		# antes saltava 15-70 m a cada estado e parecia teleporte)
		e["ar_p0"] = e.pos
		e["ar_t0"] = Time.get_ticks_msec()
		e["ar_d"] = clampf(float(e.get("dr_p75", 0.1)), 0.1, 1.5)
	else:
		e.erase("ar_t0")
	e["dr_lim"] = 9.0                               # parede na frente: _limite confere no _mover (1 raio)
	e["dr_lq"] = v != Vector3.ZERO
	e["vel"] = v                                    # só vem andando a pé; sem "v" = parado (ou no ar, veículo, versão antiga)
	# vaivém (A-D-A-D): andou para o lado contrário do último andar (até VAIVEM_JANELA depois, mesmo parando no meio):
	# por VAIVEM_MS adianta no máximo VAIVEM_AV. Adiantar muito passa do ponto a cada virada (o erro grande crescia)
	var agora := Time.get_ticks_msec()
	if v != Vector3.ZERO:
		var vn: Vector3 = e.get("dr_vn", Vector3.ZERO)
		if vn.dot(v) < 0.0 and agora - int(e.get("dr_vt", 0)) < VAIVEM_JANELA:
			e["dr_vv"] = agora
		e["dr_vn"] = v
		e["dr_vt"] = agora
	if agora - int(e.get("dr_vv", -100000)) < VAIVEM_MS:
		e["dr_av"] = minf(float(e.get("dr_av", PREV_AVANCO)), VAIVEM_AV)
	return true

## número que chegou pela rede (JSON traz float). Nulo, texto, lista ou infinito = pad: float() em nulo ou lista fecha
## o jogo no APK de lançamento
static func _num(x, pad: float) -> float:
	if x is int:
		return float(x)
	if x is float and is_finite(x):
		return x
	return pad

## boneco de quem está em outro aparelho, todo quadro. O estado chega 10x por segundo e já velho (o tempo da internet).
## Andando, vem com a velocidade ("v"; "vy" subindo rampa ou escada): o boneco anda junto entre um estado e outro e
## fica à frente do último o quanto o estado já tinha de idade ao chegar (dr_av, _idade: até AV_MAX; versão antiga
## sem "ms": PREV_AVANCO). Sem estado novo, anda mais PREV_MAX - PREV_AVANCO no máximo e espera; com parede na frente
## (_limite), para antes dela. A diferença para a conta nova some aos poucos, sem tranco e igual a 30 ou 60 FPS (antes
## ia atrás da última posição com dt * 10). Sem "v": só corrige
const PREV_AVANCO := 0.08       # s à frente do último estado sem "ms" (versão antiga); antes valia para todos
const PREV_MAX := 0.38          # s depois do último estado, no máximo (versão nova: 0,3 s além da idade; antes 0,25)
const CORR := 14.0              # 1/s: a diferença cai ~75% em 0,1 s (antes 10: ~63%)
const GIRO_MAX := 6.0           # rad/s: giro mais rápido que isso conta como 6 (_tp_peer)
const GIRO_AV := 0.5            # rad (~30 graus) à frente do último "r", no máximo (_mover)
const HZ_MAX := 0.6             # s: o boneco anda sozinho no máximo isso depois do último estado (dr_hz, _tp_peer)
const FREIO := 0.25             # s freando até parar quando o próximo estado não chega (antes parava seco)
## andando parado no lugar não: sem estado novo e o boneco já parou, a animação vira a de parado da mesma pose
const ANIM_PARADO := {"Run": "Idle", "Walk": "Idle", "AimWalkF": "Idle", "AimWalkB": "Idle", "AimWalkL": "Idle",
		"AimWalkR": "Idle", "CrouchWalk": "CrouchIdle", "ProneCrawl": "ProneIdle", "DownCrawl": "DownIdle"}
func _mover(e: Dictionary, dt: float, now: int) -> void:
	if e.has("ar_t0") and not e.dead:
		var u := clampf(float(now - int(e["ar_t0"])) / 1000.0 / float(e["ar_d"]), 0.0, 1.0)
		e.pos = (e["ar_p0"] as Vector3).lerp(e.tpos as Vector3, u)
		e.rot = lerp_angle(float(e.rot), float(e.trot), 1.0 - exp(-CORR * dt))
		return
	var v: Vector3 = Vector3.ZERO if e.dead else e.get("vel", Vector3.ZERO)
	if bool(e.get("dr_lq", false)):
		e["dr_lq"] = false
		_limite(e, e.tpos, v)                       # estado novo andando: até onde ele anda sem entrar na parede
	var av := float(e.get("dr_av", PREV_AVANCO))
	var a := float(now - int(e.last)) / 1000.0 + av
	var hz := float(e.get("dr_hz", PREV_MAX - PREV_AVANCO))
	if now - int(e.get("dr_vv", -100000)) < VAIVEM_MS:
		hz = PREV_MAX - PREV_AVANCO                 # vaivém (A-D-A-D): curto como antes
	var lim := float(e.get("dr_lim", 9.0))
	var fim := minf(av + hz, lim)
	var fr := FREIO if av + hz + FREIO * 0.5 <= lim else 0.0     # parede perto: para seco antes dela, como antes
	var p: Vector3 = e.pos
	var te := clampf(a, 0.0, fim)                   # quanto adiantar pela velocidade (s)
	if a < fim:
		p += v * dt                                 # anda junto com a conta (correndo, o boneco não fica para trás)
	elif fr > 0.0 and a < fim + fr:
		var u := (a - fim) / fr                     # freando: a velocidade cai até zero em FREIO
		p += v * dt * (1.0 - u)
		te = fim + fr * (u - 0.5 * u * u)
	elif fr > 0.0:
		te = fim + fr * 0.5
	var k := 1.0 - exp(-CORR * dt)
	e.pos = p.lerp((e.tpos as Vector3) + v * te, k)
	if v != Vector3.ZERO and not e.dead and a > fim + fr + 0.15:
		var ida := String(ANIM_PARADO.get(String(e.get("anim", "")), ""))
		if ida != "" and e.get("ap") and (e.ap as AnimationPlayer).has_animation(ida):
			e.anim = ida                            # (o próximo estado andando toca a de andar de novo)
			(e.ap as AnimationPlayer).play(ida, 0.25)
	# virando: fica à frente do último "r" pela taxa de giro (dr_w) vezes a idade, até GIRO_AV; parou de virar, volta
	# aos poucos (antes ia atrás do último "r": o corpo e a mira do boneco viravam ~0,3 s depois)
	var g := 0.0 if e.dead else clampf(float(e.get("dr_w", 0.0)) * minf(a, av + 0.1), -GIRO_AV, GIRO_AV)
	e.rot = lerp_angle(float(e.rot), float(e.trot) + g, k)

## idade do estado ao chegar (dr_av, s) sem acertar relógio: "ms" é o relógio dele e a chegada é o meu, então
## chegada - ms = diferença dos relógios + o caminho. A menor dos últimos 4 a 8 s é a diferença + o caminho mais
## curto: o que passar dela é a demora a mais deste estado (dr_j guarda a maior recente, para _janela). Mais o
## caminho mais curto (_ida). No máximo AV_MAX: adiantar demais erra feio quando ele para ou vira
const IDADE_BALDE := 4000       # ms de cada balde (a menor vale de 4 a 8 s: a rota muda)
const AV_MAX := 0.35            # s à frente do último estado, no máximo (antes 0,2: a 230-310 ms ficava ~80 ms atrás)
const VAIVEM_AV := 0.2          # s: no vaivém (A-D-A-D) adianta no máximo isso (_tp_peer)
const VAIVEM_MS := 1000         # ms depois da última virada para o lado contrário
const VAIVEM_JANELA := 600      # ms: andar para o lado contrário até isso depois do último andar é vaivém
const ECO_PADRAO := 100         # ms de volta pelo servidor enquanto não medi a minha
const ACERTO_VELHO := 1500      # ms sem estado: o boneco não leva mais tiro (br_net/contra_net; antes 3,5 s)
func _idade(e: Dictionary, ms: int, ms0: int) -> void:
	if ms <= 0:
		e["dr_av"] = PREV_AVANCO                    # versão antiga (sem "ms"): como antes
		return
	var agora := Time.get_ticks_msec()
	var dif := agora - ms
	if ms0 <= 0 or ms <= ms0 or not e.has("dr_t"):
		e["dr_a"] = dif                             # começo, ou o relógio dele voltou: mede de novo
		e["dr_b"] = dif
		e["dr_t"] = agora
	elif agora - int(e.get("dr_t", agora)) >= IDADE_BALDE:
		e["dr_b"] = int(e.get("dr_a", dif))
		e["dr_a"] = dif
		e["dr_t"] = agora
	else:
		e["dr_a"] = mini(int(e.get("dr_a", dif)), dif)
	var jit := dif - mini(int(e.get("dr_a", dif)), int(e.get("dr_b", dif)))
	e["dr_j"] = maxi(int(float(e.get("dr_j", 0)) * 0.97), jit)
	e["dr_av"] = clampf(float(jit + _ida(e)) / 1000.0, 0.0, AV_MAX)

## caminho mais curto dele até mim (ms): metade da minha volta pelo servidor mais metade da dele ("eo"; versão antiga:
## a minha no lugar da dele)
func _ida(e: Dictionary) -> int:
	var eu: int = _eco_ms if _eco_ms >= 0 else ECO_PADRAO
	var ele := int(e.get("dr_eo", -1))
	if ele < 0:
		ele = eu
	return clampi(int(float(eu + ele) * 0.5), 20, 400)

## idade do pacote dos bots ao chegar (bots.gd adianta as marionetes andando): a conta do _idade no relógio do dono
## ("_ts" da assinatura) com a volta dele pelo servidor ("eo" do estado dele). Dono novo: recomeça a conta e o
## primeiro pacote dele não dá velocidade (-1: o relógio é outro)
var _bt := {}                   # conta da idade do pacote dos bots (_idade) e de quem é ("h")
func _bot_ts(hh: String, d: Dictionary) -> int:
	var novo := hh != String(_bt.get("h", ""))
	if novo:
		_bt = {"h": hh}
	var he = bots.remote_player.call(hh) if bots.remote_player.is_valid() else null
	if he is Dictionary and (he as Dictionary).has("dr_eo"):
		_bt["dr_eo"] = int((he as Dictionary).get("dr_eo", -1))
	var ts := int(_num(d.get("_ts"), -1.0))
	_idade(_bt, ts, int(_bt.get("ms", -1)))
	_bt["ms"] = ts
	return -1 if novo else ts

## até onde o boneco anda na conta sem entrar na parede (dr_lim: s depois do estado). Um raio na altura do peito, na
## direção em que ele anda, quando chega estado novo andando (_mover: um por boneco por quadro, no máximo). Rampa e
## chão (ele sobe andando), porta e o que mexe (veículo, bot) não param o boneco
const LIM_FOLGA := 0.35         # m antes da parede (o raio da cápsula + folga)
const LIM_LONGE := 200.0        # m: mais longe que isso, não confere (não se vê o detalhe)
func _limite(e: Dictionary, np: Vector3, v: Vector3) -> void:
	e["dr_lim"] = 9.0
	var sp := v.length()
	if sp < 0.5 or not is_instance_valid(player) or not (player as Node3D).is_inside_tree() \
			or (player as Node3D).global_position.distance_to(np) > LIM_LONGE:
		return
	var ini := np + Vector3(0, 0.9, 0)
	var q := PhysicsRayQueryParameters3D.create(ini, ini + v / sp * (sp * (AV_MAX + PREV_MAX - PREV_AVANCO) + LIM_FOLGA))
	var ex: Array[RID] = []
	ex.append((player as CollisionObject3D).get_rid())
	q.exclude = ex
	var h := (player as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		return
	var c = h.get("collider")
	if c != null and (not is_instance_valid(c) or not (c is StaticBody3D) or c is AnimatableBody3D or _porta(h)):
		return
	var hp = h.get("position")
	var n = h.get("normal")
	if not (hp is Vector3) or (n is Vector3 and (n as Vector3).y > 0.6):
		return                                      # rampa ou chão: ele sobe andando
	e["dr_lim"] = maxf(0.0, ((hp as Vector3).distance_to(ini) - LIM_FOLGA) / sp)

## emote do outro jogador (scripts/emotes.gd): o som começa junto com o clipe e para se ele sair do emote antes do fim
func _emote_som(e: Dictionary, anim: String) -> void:
	var EM = preload("res://scripts/emotes.gd")
	var md = e.get("model")
	if not (md is Node3D) or not is_instance_valid(md):
		return
	var id: String = EM.by_clip(anim)
	if id != "":
		EM.play_sfx(id, md)
	elif String(e.get("anim", "")).begins_with("Emote_"):
		EM.stop_sfx(md)

func _peer_state(pid: String, m: Dictionary) -> void:
	if _gone.has(pid):
		return
	var e: Dictionary = peers.get(pid, {})
	if e.is_empty():
		e = _make_peer(pid, m)
	LG.nome(m.get("n", ""))                  # nome de jogador não se traduz (feed de abates, placar)
	e.n = String(m.get("n", "Jogador")).substr(0, 18)
	(e.tag as Label3D).text = e.n
	if not _tp_peer(e, m):
		return                                      # chegou fora de ordem: o estado mais novo já valeu
	e.trot = _num(m.get("r"), 0.0)
	e.last = Time.get_ticks_msec()
	e.dead = bool(m.get("d", false))
	e.erase("sumiu")
	if e.dead and not e.has("dt0"):
		e["dt0"] = Time.get_ticks_msec()          # morreu de vez: o corpo some depois da queda (fica a caixa)
	elif not e.dead:
		e.erase("dt0")                               # salvo pelo pager: voltou caindo do céu
	e.downed = bool(m.get("dn", false))
	e["fl"] = bool(m.get("fl", false))              # atropelado, voando
	e.air = int(m.get("air", 0))
	e.stance = int(m.get("st", 0))
	e.hp = float(m.get("hp", 100))
	e.vh = int(m.get("vh", -1))
	e.vs = int(m.get("vs", 0))
	if e.vh >= 0 and e.vs == 0 and not e.dead:
		var V = get_parent().get("vehicles")
		if V:
			V.net_apply(e.vh, pid, m)
			V.net_skin(e.vh, String(m.get("vk", "")))
	e.dhp = float(m.get("dhp", 0))
	e["dna"] = e.downed and int(m.get("dna", 0)) == 1          # caído com adrenalina na mochila (levanta sozinho)
	var ad := int(m.get("ad", -1)) if e.downed else -1         # aplicando a adrenalina: 0..1000 da animação
	if ad != int(e.get("ad", -1)):
		e["ad"] = ad
		e["ad_t"] = Time.get_ticks_msec()
	var sk := int(m.get("sk", -1)) if not e.downed else -1     # usando o Primeiro Socorros: 0..1000 da animação
	if sk != int(e.get("sk", -1)):
		e["sk"] = sk
		e["sk_t"] = Time.get_ticks_msec()
	e["k"] = int(m.get("k", -1))
	e["dg"] = int(m.get("dg", -1))
	e["tm"] = int(m.get("tm", -1))
	e["pa"] = int(m.get("pa", 0))                  # assistências em jogadores de verdade (só vem quando tem)
	e["pic"] = int(m.get("pic", 0))
	e.eg = bool(m.get("eg", false))                 # águia dele em reconhecimento
	e["ag"] = int(m.get("ag", 0)) == 1              # ele tem a águia (pet.gd só mostra a de quem tem)
	var ags := String(m.get("ags", ""))             # e o visual dela ("" a comum, "fogo" a Águia de Fogo)
	e["ags"] = ags if ags == "fogo" else ""
	var anim: String = "FreeFall" if e.fl else ("Death" if e.dead else String(m.get("a", "Idle")))
	if anim != e.anim and e.ap and (e.ap as AnimationPlayer).has_animation(anim):
		_emote_som(e, anim)
		e.anim = anim
		(e.ap as AnimationPlayer).play(anim, 0.2)
	# arma na mão (com a skin, gun_skin.gd) ou granada; levantada (mirando/atirando) e o ângulo da mira
	e["aim"] = int(_num(m.get("ai"), 0.0)) == 1
	e["pt"] = _num(m.get("pt"), 0.0)                # dado da rede: nulo ou lista não fecha o jogo (_num)
	e["ln"] = clampf(_num(m.get("ln"), 0.0), -1.0, 1.0)     # inclinado para o lado (inclinar.gd; sem "ln" = reto)
	# no veículo (armas nos veículos): janela/porta do banco aberta e, com a arma na mão, para onde mira em volta do banco
	e["pj"] = int(_num(m.get("pj"), 0.0)) == 1
	e["varm"] = m.has("pg") and int(e.vh) >= 0
	e["vrel"] = clampf(_num(m.get("pg"), 0.0), -PI, PI)
	var gun0 = (e.hand as MeshInstance3D).mesh if e.get("hand") else null
	var gk0 := String(e.get("gk", ""))
	RA.set_gun(e, String(m.get("w", "")), String(m.get("ws", "")), String(m.get("g", "")))
	if String(e.get("gk", "")) != gk0:
		e.erase("fxg")                 # skin nova (o efeito dela é malha nova na mão): _faixa_peer procura de novo
	if e.get("hand") and (e.hand as MeshInstance3D).mesh != gun0:
		e["fx"] = true                 # arma nova na mão: alcance de desenho nela também
	var o := "%s|%s|%s|%s" % [m.get("o", ""), m.get("t", ""), m.get("p", ""), m.get("ac", "")]
	if o != e.look:
		e.look = o
		e["fx"] = true
		var OF = load("res://scripts/outfit.gd")
		OF.apply(e.model, String(m.get("o", "")))
		OF.apply_pants(e.model, String(m.get("p", "")))
		OF.apply_shoes(e.model, String(m.get("t", "")))
		OF.apply_acc_code(e.model, String(m.get("ac", "")))      # óculos e máscara
	var hl := int(m.get("hl", 0))     # capacete e colete vestidos (equip.gd): nível, 0 = sem
	var vl := int(m.get("vl", 0))
	if not preload("res://scripts/equip.gd").visivel():
		hl = 0                         # "Não mostrar" nas configurações: ninguém aparece de capacete nem de colete
		vl = 0
	if hl != int(e.get("hl", 0)) or vl != int(e.get("vl", 0)):
		if (vl > 0) != (int(e.get("vl", 0)) > 0) and int(e.get("bag", 0)) > 0:
			e["bag"] = -1                # a mochila muda de lugar (vai por cima do colete)
		e["hl"] = hl
		e["vl"] = vl
		e["fx"] = true
		preload("res://scripts/equip.gd").wear(e.model, hl, vl)
	# chaveiros da mochila dele (guardados no modelo: a mochila que ele vestir já vem com eles)
	var kc := String(m.get("kc", ""))
	if kc != String(e.get("kc", "")):
		e["kc"] = kc
		e["fx"] = true
		preload("res://scripts/mochila.gd").chaveiros(e.model, preload("res://scripts/chaveiros.gd").de_codigo(kc))
	var bag := int(m.get("b", 0))     # mochila nas costas (mochila.gd) e a skin dela
	var bs := String(m.get("bs", ""))
	if bag != int(e.get("bag", 0)) or bs != String(e.get("bs", "")):
		e["bag"] = bag
		e["bs"] = bs
		e["fx"] = true
		preload("res://scripts/mochila.gd").wear(e.model, bag, bs)
	# paraquedas
	var chute_on: bool = anim.begins_with("Chute")
	if chute_on and e.chute == null:
		var c: Node3D = DZChute.new()
		c.scale = Vector3.ONE * 0.82
		add_child(c)
		c.colors(Color(0.25, 0.55, 0.9), Color(0.95, 0.95, 0.95))
		c.skin(String(m.get("pq", "")))           # paraquedas com a skin de quem está caindo
		c.open(float(e.trot))
		e.chute = c
	elif not chute_on and e.chute != null:
		(e.chute as Node3D).call("soltar")     # murcha e se apaga sozinho (antes ficava na cena até o fim)
		e.chute = null
	preload("res://scripts/asa.gd").rede(e, anim, self)     # asa de planar dele: aberta enquanto plana, poeira no pouso
	var sl = get_parent().get("salto")             # líder do salto: nível, seguindo, líder escolhido, velocidade
	if sl:
		sl.net_state(pid, m)

## alcance de desenho nas malhas de um jogador (corpo, roupas, capacete, colete, mochila e a arma na mão); refeito quando
## ele troca de roupa ou de equipamento (malhas novas) e quando a luneta muda o alcance
var _alc := DIST.JOGADOR_ALCANCE
var _quadro := 0             # contador de quadros (animação dos jogadores da rede a cada 2 ou 3 quadros)
func _faixa_peer(e: Dictionary) -> void:
	# as malhas dele ficam guardadas ("fxg"): só procura de novo quando mudaram (fx) ou ninguém guardou ainda; quem põe
	# malha nova sem marcar fx apaga a lista (skin da arma, adrenalina, Primeiro Socorros)
	var gs = e.get("fxg")
	if bool(e.get("fx", true)) or not (gs is Array):
		gs = []
		for raiz in [e.get("model"), e.get("hand")]:
			if raiz == null or not is_instance_valid(raiz):
				continue
			(gs as Array).append_array((raiz as Node).find_children("*", "GeometryInstance3D", true, false))
			if raiz is GeometryInstance3D:
				(gs as Array).append(raiz)
		e["fxg"] = gs
	e["fx"] = false
	var fim: float = DIST.fim_godot(_alc, DIST.JOGADOR_MARGEM)
	for g in gs:
		if not is_instance_valid(g):
			continue
		var gi := g as GeometryInstance3D
		gi.visibility_range_end = fim
		if gi.visibility_range_end_margin != DIST.JOGADOR_MARGEM:
			gi.visibility_range_end_margin = DIST.JOGADOR_MARGEM
		if gi.lod_bias != DIST.JOGADOR_LOD_BIAS:
			gi.lod_bias = DIST.JOGADOR_LOD_BIAS

## bonecos montados no carregamento (DZChar.make("m") e alguns DZChar.make("f"), fora da árvore: não processam nem
## desenham). Quem chega depois usa um deles em vez de montar o modelo no quadro em que chegou (o mesmo construtor,
## só que antes)
var _pre_bon: Array = []
var _pre_bon_f: Array = []
const PRE_MAX := 24
func pre_bonecos(n: int) -> void:
	n = mini(n, PRE_MAX)
	while _pre_bon.size() < n:
		_pre_bon.append(DZChar.make("m"))
	if "f" in DZChar.KINDS:
		var nf := mini(n, maxi(2, n / 3))          # sozinho (n = 0) não monta nenhuma
		while _pre_bon_f.size() < nf:
			_pre_bon_f.append(DZChar.make("f"))

func _make_peer(pid: String, m: Dictionary) -> Dictionary:
	var kind := String(m.get("c", "m"))
	if not kind in DZChar.KINDS:
		kind = "m"                                  # qualquer outro tipo vira "m" (igual ao DZChar.make)
	var model: Node3D
	if kind == "m" and not _pre_bon.is_empty():
		model = _pre_bon.pop_back()
	elif kind == "f" and not _pre_bon_f.is_empty():
		model = _pre_bon_f.pop_back()
	else:
		model = DZChar.make(kind)
	add_child(model)
	var ap: AnimationPlayer = model.get_node_or_null("DZAnim")
	var tag := Label3D.new()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font = Game.font_body
	tag.font_size = 40
	tag.pixel_size = 0.005
	tag.outline_size = 8
	tag.modulate = Color(0.4, 0.85, 1.0)
	tag.no_depth_test = true
	add_child(tag)
	var hand := MeshInstance3D.new()
	add_child(hand)
	var p := Vector3(_num(m.get("x"), 0.0), _num(m.get("y"), 0.0), _num(m.get("z"), 0.0))      # float(nulo) fechava o APK
	var e := {"n": "Jogador", "model": model, "ap": ap, "tag": tag, "hand": hand, "pos": p, "tpos": p, "rot": 0.0, "trot": 0.0,
		"anim": "", "dead": false, "downed": false, "air": 0, "stance": 0, "hp": 100.0, "dhp": 0.0, "last": 0, "wpn": "", "look": "", "chute": null, "vh": -1, "vs": 0}
	model.global_position = p
	peers[pid] = e
	return e

# ---------------- todo quadro ----------------
var _ap1: Array = []      # tocadores dos jogadores da rede perto (passo 1) neste quadro: andam no fim do _process
var _sem_rede := false    # a conexão estava caída no quadro anterior
var _volta_rede_ms := -100000   # quando a conexão voltou (vigia: trocas de quem roda os bots que eu posso ter perdido)
func _process(dt: float) -> void:
	_ler_rede()                                     # o que chegou vale já neste quadro (antes: um quadro depois)
	_pose_grava()                                   # onde eu estive (tiro de quem me via atrasado: _escondido)
	if mq == null or not mq.connected:
		_sem_rede = true
		return
	if _sem_rede:
		# a conexão voltou: quem roda os bots tem 4 s para aparecer antes de alguém assumir. Sem isso eu assumia no
		# primeiro quadro (nenhum pacote dele chegou ainda, ninguém "presente"), com época nova, e tirava os bots de
		# quem ficou conectado rodando a partida
		_sem_rede = false
		_host_seen = maxi(_host_seen, Time.get_ticks_msec())
		_volta_rede_ms = Time.get_ticks_msec()
	_vigia_t += dt
	if _vigia_t >= 1.0 and vigia:
		_vigia_t = 0.0
		vigia.tick()                                # prova guardada vira banimento quando a chave passa a valer
		_taxa_sala()
	_chave_t -= dt
	if _chave_t <= 0.0:
		var pem := ASS.chave_publica()
		_chave_t = 30.0 if pem != "" else 1.0
		if pem != "":
			mq.publish(room + "k/" + me, {"id": me, "pub": pem}, true)   # minha chave pública (fica guardada no servidor)
	_send_t += dt
	if _send_t >= 0.1:
		_send_t = minf(_send_t - 0.1, 0.05)         # guarda a sobra: 10x por segundo também a 30 FPS (antes ~7,5x)
		_send_me()
	elif _send_t >= ENVIO_ANTES and Time.get_ticks_msec() - _env_ms >= ENVIO_MIN_MS and _mudou():
		_send_t -= 0.1                              # parou, virou ou mudou a pose: manda já (a média fica 10x por segundo)
		_send_me()
	_volta_tick(dt)
	if is_host:
		_bot_t += dt
		if _bot_t >= 0.25:
			_bot_t = minf(_bot_t - 0.25, 0.1)       # guarda a sobra: 4x por segundo também a 30 FPS
			_publish_bots()
		# assistências e números dos bots parceiros (o espectador dos outros aparelhos mostra ao vivo)
		_ai_t += dt
		if _ai_t >= 3.0 and int(bots.team_size) > 1:
			_ai_t = 0.0
			publish_ai(load("res://scripts/match_result.gd").host_part(get_parent()))
	else:
		_elect_t += dt
		if _elect_t >= 0.5:
			_elect_t = 0.0
			_elect()
	# reanimação parou de chegar: volta a sangrar
	if _rv.has(me) and Time.get_ticks_msec() - int(_rv[me]) > 700:
		_rv.erase(me)
		player.revive_p = 0.0
	for bi in _rb.keys():
		if Time.get_ticks_msec() - int(_rb[bi]) > 700:
			_rb.erase(bi)
			if int(bi) < bots.list.size():
				var bb: Dictionary = bots.list[int(bi)]
				if String(bb.st) == "down" and float(bb.rev_t) <= 0.0:
					bb.rev_p = 0.0
	var now := Time.get_ticks_msec()
	var V = get_parent().get("vehicles")
	var occ := {}
	# desenho dos outros jogadores até o alcance dos jogadores (distancias.gd: 400 m, cresce com a luneta; aparece em X e
	# some em X + 2 × margem). Só o desenho (faixa de visibilidade das malhas): a posição, a rede, os tiros (que contam com o
	# boneco "visível") e o nome em cima continuam iguais a qualquer distância
	var cam := get_viewport().get_camera_3d()
	var zoom: float = DIST.zoom_de(cam)
	var alc: float = DIST.jogador_alcance(zoom)
	var nova := absf(alc - _alc) > 1.0
	if nova:
		_alc = alc
	var cp: Vector3 = cam.global_position if cam else Vector3.ZERO
	var sempre := DIST.por_q(DIST.JOGADOR_SEMPRE)
	var fr: Array = []          # planos da câmera (só se alguém estiver de paraquedas)
	_quadro += 1
	var k := 0
	_ap1.clear()
	for pid in peers.keys():
		k += 1
		var e: Dictionary = peers[pid]
		var md: Node3D = e.model
		var sv = null
		if V and int(e.vh) >= 0 and int(e.vh) < V.list.size() and not e.dead and now - int(e.last) < 8000:
			sv = V.list[int(e.vh)]
			if not occ.has(int(e.vh)):
				occ[int(e.vh)] = {}
			occ[int(e.vh)][int(e.vs)] = pid
		if sv != null:
			# sentado no veículo: o corpo vai junto com o banco
			var T: Transform3D = sv.seat_at(int(e.vs))
			e.pos = T.origin
			e.tpos = T.origin
			e["vsb"] = T.basis.orthonormalized()        # base do banco: remote_arms gira só o tronco em volta dela
			var vck := int(e.vh) * 16 + int(e.vs)
			if int(e.get("vck", -1)) != vck:
				e["vck"] = vck
				e["vcfg"] = sv.arm_cfg(int(e.vs)) if sv.has_method("arm_cfg") else {}
			if bool(e.get("pj", false)) and sv.has_method("door_keep"):
				sv.door_keep(int(e.vs))                 # helicóptero: a porta do banco dele fica aberta
			var tv := Transform3D(T.basis.orthonormalized() * Basis.from_scale(Vector3.ONE * DZChar.S), T.origin)
			if md.global_transform != tv:
				md.global_transform = tv                # igual ao do quadro anterior: não avisa esqueleto e malhas de novo
		else:
			if e.has("vsb"):
				e.erase("vsb")
				e.erase("vck")
			_mover(e, dt, now)                          # anda pela velocidade dele e corrige sem tranco (igual a 30 ou 60 FPS)
			# atropelado: o corpo gira no ar (em volta da cintura) até cair
			e["tum"] = float(e.get("tum", 0.0)) + dt * 9.0 if bool(e.get("fl", false)) else 0.0
			var R := Basis(Vector3.UP, float(e.rot)) * Basis(Vector3.RIGHT, float(e.tum))
			var o: Vector3 = (e.pos as Vector3) + Vector3(0, 0.9, 0) - R * Vector3(0, 0.9, 0)
			var tn := Transform3D(R * Basis.from_scale(Vector3.ONE * DZChar.S), o)
			if md.global_transform != tn:
				md.global_transform = tn                # parado (ou morto escondido): não avisa esqueleto e malhas de novo
		md.visible = int(e.air) != 1 and not _gone.has(pid) and not (e.dead and now - int(e.get("dt0", now)) > 1500)    # dentro do avião (ou saiu) não aparece
		if nova or bool(e.get("fx", true)):
			_faixa_peer(e)
		# animação (travadas 0.99.183): a mesma regra dos bots. Perto (ou grande na luneta) anima todo quadro, longe
		# a cada 2 ou 3 quadros; fora da tela (além do "sempre", que segura a sombra) ou escondido, o esqueleto fica
		# parado na última pose. Antes cada jogador da rede animava todo quadro, a qualquer distância. Só o desenho:
		# os tiros não leem os ossos dos outros jogadores
		var dc := md.global_position.distance_to(cp)
		var de := dc / zoom
		var step := 1 if de < float(DIST.JOGADOR_ANIM[0]) else (2 if de < float(DIST.JOGADOR_ANIM[1]) else 3)
		var seen: bool = md.visible and (dc < sempre or (dc < _alc + 2.0 * DIST.JOGADOR_MARGEM and cam != null
			and cam.is_position_in_frustum(md.global_position)))
		var tick := _quadro + k
		BOTS.anim_rate(e, step, dt, tick, not seen, _ap1)
		var hd = e.get("hold")
		if hd != null and is_instance_valid(hd):
			# braços na arma refeitos só no quadro em que a animação andou (como nos bots)
			var adv: bool = seen and (step == 1 or tick % step == 0)
			var st0 := int(e.get("stp", step))
			e["stp"] = step
			hd.skip = not adv and st0 == step
		var nt := e.tag as Label3D
		if bool(e.get("foe", false)):
			nt.visible = false                          # inimigo de verdade (br_net): nunca tem nome em cima
		else:
			nt.global_position = (e.pos as Vector3) + Vector3(0, 1.3 if e.downed else 2.1, 0)
			nt.modulate = Color(1, 0.35, 0.3) if e.downed else Color(0.4, 0.85, 1.0)
			nt.visible = md.visible and (not e.dead or bool(e.get("sumiu", false)))   # sem sinal: o nome continua
		if e.chute != null:
			# velame longe ou fora da tela: segue o boneco sem o balanço do tecido (lite, como nos bots)
			var lite := de > BOTS.CHUTE_PERTO
			if not lite:
				if fr.is_empty() and cam != null:
					fr = cam.get_frustum()
				lite = not BOTS.velame_na_tela(fr, md.global_position)
			(e.chute as Node3D).call("update", dt, (e.pos as Vector3) + Vector3(0, 1.55, 0), float(e.rot), 0.0, 0.0, lite)
		# arma nas duas mãos, com a boca para a frente dele (remote_arms.gd)
		var hand: MeshInstance3D = e.hand
		var kit_on: bool = int(e.get("sk", -1)) >= 0 and not e.dead and not e.downed and md.visible and int(e.air) == 0 and sv == null
		hand.visible = hand.mesh != null and not e.dead and not e.downed and md.visible and int(e.air) == 0 \
			and (sv == null or bool(e.get("varm", false))) and not bool(e.get("fl", false)) and not kit_on
		RA.place(e, dt, hand.visible)
		_adren_peer(e, dt, md.visible and not e.dead and sv == null)
		_kit_peer(e, dt, kit_on)
		if now - int(e.last) > 15000 and not e.dead and _rede_viva():
			e.dead = true                                   # sumiu (saiu do jogo; com a MINHA internet parada não conta)
			e["sumiu"] = true                               # (não morreu: parceiro_na_partida espera mais por ele)
	# tocadores de passo 1 dos jogadores da rede (anim_rate com fila): andam aqui, no fim deste _process, onde o modo IDLE
	# os processava (os bonecos são filhos deste nó); o RA.place acima lê os ossos da pose anterior, como antes
	BOTS.anda_fila(_ap1, dt)
	if V:
		V.set_occ(occ)

## adrenalina aplicada por um jogador caído (a mesma animação que ele vê, adren_anim.gd): a posição da animação
## chega 10x por segundo e anda sozinha no meio (o uso dura 6 s). A tampa e a caneta usada chegam pelo "lata"
const ADR = preload("res://scripts/adren_anim.gd")
func _adren_peer(e: Dictionary, dt: float, show: bool) -> void:
	var ad := int(e.get("ad", -1))
	var N: Dictionary = e.get("adr", {})
	if ad < 0 or not show or not e.downed:
		if not N.is_empty() and float(N.u) >= 0.0:
			ADR.stow(N)
			ADR.release(e.get("hold"))              # os braços voltam a ser da arma (remote_arms.gd)
		return
	var md: Node3D = e.model
	var cam := md.get_viewport().get_camera_3d()
	var dc := cam.global_position.distance_to(md.global_position) if cam else 0.0
	if dc > RA.NEAR:
		if not N.is_empty() and float(N.u) >= 0.0:
			ADR.stow(N)
			ADR.release(e.get("hold"))
		return
	var sk = e.get("skel")
	if sk == null or not is_instance_valid(sk) or not (sk as Node).is_inside_tree():
		sk = DZAnim.find_skeleton(md)
		e["skel"] = sk
	if sk == null:
		return
	var h = e.get("hold")
	if h == null or not is_instance_valid(h):
		h = RA.HOLD.new()
		(sk as Node).add_child(h)
		e["hold"] = h
	if N.is_empty():
		N = ADR.make(md)
		e["adr"] = N
		e.erase("fxg")                 # malhas novas no corpo (caneta e mão): _faixa_peer procura de novo
	var u := clampf(ad / 1000.0 + float(Time.get_ticks_msec() - int(e.get("ad_t", 0))) / 6000.0, 0.0, 1.0)
	var u0 := float(N.u)
	ADR.pose(h, sk, md, N, u, dt, dc)
	# sons de perto: o estalo da tampa e o clique da mola
	if u0 >= 0.0 and dc < 25.0:
		var ps: AudioStreamPlayer3D = N.snd
		if u0 < ADR.T_POP and u >= ADR.T_POP:
			ps.stream = preload("res://assets/sfx/armas/adren_tampa.ogg")
			ps.volume_db = -6.0
			ps.play()
		elif u0 < ADR.T_HIT and u >= ADR.T_HIT:
			ps.stream = preload("res://assets/sfx/armas/adren_clique.ogg")
			ps.volume_db = -3.0
			ps.play()

## Primeiro Socorros usado em pé por um jogador da rede (a mesma animação que ele vê, kit_anim.gd): a posição da
## animação chega 10x por segundo e anda sozinha no meio (o uso dura 6 s); o zíper toca de perto
const KIT = preload("res://scripts/kit_anim.gd")
const KIT_ZIPER = preload("res://assets/sfx/armas/ziper.ogg")
func _kit_peer(e: Dictionary, dt: float, show: bool) -> void:
	var N: Dictionary = e.get("kit", {})
	var md: Node3D = e.model
	var cam := md.get_viewport().get_camera_3d() if show else null
	var dc := cam.global_position.distance_to(md.global_position) if cam else 0.0
	if not show or dc > RA.NEAR:
		if not N.is_empty() and float(N.u) >= 0.0:
			KIT.stow(N)
			KIT.release(e.get("hold"))              # os braços voltam a ser da arma (remote_arms.gd)
		return
	var sk = e.get("skel")
	if sk == null or not is_instance_valid(sk) or not (sk as Node).is_inside_tree():
		sk = DZAnim.find_skeleton(md)
		e["skel"] = sk
	if sk == null:
		return
	var h = e.get("hold")
	if h == null or not is_instance_valid(h):
		h = RA.HOLD.new()
		(sk as Node).add_child(h)
		e["hold"] = h
	if N.is_empty():
		N = KIT.make(md)
		e["kit"] = N
		e.erase("fxg")                 # malhas novas no corpo (bolsa e gaze): _faixa_peer procura de novo
	var u := clampf(int(e.get("sk", 0)) / 1000.0 + float(Time.get_ticks_msec() - int(e.get("sk_t", 0))) / 6000.0, 0.0, 1.0)
	var u0 := float(N.u)
	KIT.pose(h, sk, md, N, u, dt, 0.0, String(md.get_meta("ch", "m")))
	h.band = true                       # braço esquerdo primeiro; a direita sai da bolsa e do antebraço
	if not (e.get("kit_cb") is Callable) or e.get("kit_h") != h:
		e["kit_h"] = h
		e["kit_cb"] = func(s: Skeleton3D, stage: int) -> void: KIT.cb(h, s, N, stage)
	h.band_cb = e.kit_cb
	if u0 >= 0.0 and dc < 25.0:
		var ps: AudioStreamPlayer3D = N.snd
		if (u0 < KIT.T_Z0 and u >= KIT.T_Z0) or (u0 < KIT.T_C0 and u >= KIT.T_C0):
			ps.stream = KIT_ZIPER
			ps.volume_db = -4.0
			ps.pitch_scale = 1.25
			ps.play()

## manda já, sem esperar os 0,1 s, quando muda o que quem recebe usa para adiantar o boneco: a velocidade a pé
## (parou, virou, desviou) ou a pose (agachou, deitou, caiu, morreu, entrou ou saiu do veículo, o jogo me mudou de
## lugar). Pelo menos ENVIO_MIN_MS entre dois e a conta do tempo continua (_send_t): a média fica 10x por segundo e 1
## em cada 5 assinado, como antes
const ENVIO_ANTES := 0.03       # s desde o último: antes disso espera (antes 0,05)
const ENVIO_MIN_MS := 30        # ms entre dois estados, no mínimo (antes 50)
const MUDOU_V := 2.5            # m/s de diferença na velocidade a pé para mandar antes, no máximo
const MUDOU_PARTE := 0.35       # da velocidade (a maior das duas): parar ou virar ~20 graus já conta, mesmo devagar
const MUDOU_MIN := 0.5          # m/s de diferença, no mínimo (o passo não fica mandando à toa)
var _v_env := Vector3.ZERO      # velocidade a pé no último estado mandado
var _sig := 0                   # pose no último estado mandado (_sig_me)
var _env_ms := 0                # quando mandei o último (ms)
var _y_env := 0.0               # altura no último estado (_vy_chao)
var _vs_env := 0.0              # subida entre os dois últimos estados (m/s; escada)
func _mudou() -> bool:
	if not is_instance_valid(player):
		return false
	var pv := _vel_me()
	var lim := clampf(maxf(pv.length(), _v_env.length()) * MUDOU_PARTE, MUDOU_MIN, MUDOU_V)
	return _tiro_novo or _sig_me() != _sig or pv.distance_to(_v_env) > lim     # antes só 2,5 m/s: andando ou mirando, parar não contava

## velocidade a pé no chão (o que vai em "v"): zero no ar, no veículo, atropelado, pulando muro, morto ou quase parado
func _vel_me() -> Vector3:
	var pv: Vector3 = player.velocity
	if player.veh == null and int(player.air) == 0 and float(player.fling_t) <= 0.0 and not player.dead \
			and not player.vaulting() and Vector2(pv.x, pv.z).length() > 0.3:
		return Vector3(pv.x, 0.0, pv.z)
	return Vector3.ZERO

## pose que o boneco dos outros mostra (agachado/deitado, avião/paraquedas, caído, morto, veículo, arma levantada,
## mudado de lugar)
func _sig_me() -> int:
	return int(player.stance) + 4 * int(player.air) + 32 * int(player.downed) + 64 * int(player.dead) \
			+ 128 * int(player.veh != null) + 256 * int(_mirando()) + 512 * int(_num(player.get("tp_n"), 0.0)) \
		+ 1000000 * (roundi(_num(player.get("lean"), 0.0) * 2.0) + 2) \
		+ 10000000 * (int(player.veh_out or player.veh_door) + 2 * int(player.veh != null and player.pas_armed()))
		# air vai até 4 (asa); inclinação em 5 degraus; no veículo: janela/porta aberta e arma na mão no banco

## arma levantada (o "ai" do estado): levantou ou baixou, manda já (o boneco dos outros levanta a arma antes)
func _mirando() -> bool:
	return is_instance_valid(gun) and _num(gun.get("aim_w"), 0.0) > 0.5

## subida andando no chão (m/s), para quem recebe subir o boneco junto (_mover). Rampa: pela inclinação do chão.
## Escada (degraus planos): pelo quanto subi entre os estados, só se subiu (ou desceu) nos dois últimos (um degrau só,
## como o meio-fio, não). Pulando, caindo, parado ou subida impossível (o jogo me mudou de lugar): 0
func _vy_chao(pv: Vector3) -> float:
	var y := (player as Node3D).global_position.y
	var dt := float(Time.get_ticks_msec() - _env_ms) / 1000.0
	var vs: float = (y - _y_env) / dt if dt > 0.03 and dt < 0.3 else 0.0
	_y_env = y
	var cb := player as CharacterBody3D
	if pv == Vector3.ZERO or cb == null or not cb.is_on_floor() or absf(vs) > pv.length() * 1.2:
		_vs_env = 0.0
		return 0.0
	var n := cb.get_floor_normal()
	var vy: float = -(n.x * pv.x + n.z * pv.z) / n.y if n.y >= 0.6 else 0.0
	if absf(vy) < 0.2 and absf(vs) > 0.2 and absf(_vs_env) > 0.2 and signf(vs) == signf(_vs_env):
		vy = (vs + _vs_env) * 0.5                   # escada: média dos dois últimos
	_vs_env = vs
	return clampf(vy, -VEL_MAX, VEL_MAX)

## a minha roupa no estado (o, t, p, ac, c, bs): refeita só quando muda o que decide ela (o conteúdo da roupa vestida,
## das peças compradas e dos prêmios do passe, e o corpo). Antes eram umas 8 buscas no catálogo e um load 10x por segundo
var _look_k: Array = []
var _look_c := {}
func _look_me() -> Dictionary:
	var o = Game.profile.get("outfit")
	var o_f = Game.profile.get("outfit_f")          # roupas da personagem feminina (outfit.gd _chave)
	var C = Game.profile.get("clothes")
	var B = Game.profile.get("bp_items")
	var k := [o.hash() if o is Dictionary else null, (C as Array).hash() if C is Array else null,
		(B as Array).hash() if B is Array else null, String(Game.profile.get("char", "m")),
		o_f.hash() if o_f is Dictionary else null]
	if k != _look_k:
		_look_k = k
		var OF = load("res://scripts/outfit.gd")
		_look_c = {"o": OF.equipped(), "t": OF.equipped("shoes"), "p": OF.equipped("pants"), "ac": OF.acc_code(),
			"c": DZChar.mine(), "bs": OF.bag_skin()}           # (bag_skin vale para qualquer nível da mochila)
	return _look_c

func _send_me() -> void:
	var p: Vector3 = player.global_position
	var w: Dictionary = player.inv.weapon()
	var L := _look_me()
	var st := {"n": Game.profile.name, "x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "z": snappedf(p.z, 0.01),
		"r": snappedf(player.model.rotation.y, 0.01), "a": player._cur_anim, "d": player.dead, "dn": player.downed, "hp": int(player.hp),
		"dhp": int(player.down_hp), "fl": player.fling_t > 0.0, "air": int(player.air), "st": int(player.stance), "w": w.get("id", ""),
		"o": L.o, "t": L.t, "p": L.p, "ac": L.ac, "c": L.c, "b": int(player.inv.bag), "bs": L.bs,
		"hl": player.eq_lv(player.inv.helmet), "vl": player.eq_lv(player.inv.vest),
		# números ao vivo para quem está assistindo (espectador.gd): abates, dano, tempo vivo e foto
		"k": int(bots.kills), "dg": int(bots.dmg_by_player), "tm": int(get_parent().get("alive_t")), "pic": int(Game.profile.get("pic", 0))}
	if int(bots.p_assists) > 0:
		st["pa"] = int(bots.p_assists)              # assistências em jogadores de verdade (espectador)
	# chaveiros pendurados na mochila (chaveiros.gd codigo: 2 letras por lugar), só com mochila nas costas
	if int(player.inv.bag) > 0:
		if _kc == "?":
			_kc = preload("res://scripts/chaveiros.gd").codigo(preload("res://scripts/chaveiros.gd").equipados())
		if _kc != "":
			st["kc"] = _kc
	var ws: String = preload("res://scripts/gun_skin.gd").equipped(String(w.get("id", ""))) if not w.is_empty() else ""
	if ws != "":
		st["ws"] = ws
	if gun:
		# arma levantada e o ângulo da mira; sem arma na mão, a granada que está na mão
		var am: Array = gun.net_aim()
		if am[0]:
			st["ai"] = 1
		st["pt"] = am[1]
		var g: String = gun.net_nade()
		if g != "":
			st["g"] = g
	var ln := _num(player.get("lean"), 0.0)
	if absf(ln) > 0.02:
		st["ln"] = snappedf(ln, 0.05)                 # inclinado para o lado (inclinar.gd): o boneco e o acerto vão junto
	if int(player.air) != 0:
		var pq: String = preload("res://scripts/veh_skin.gd").equipped("paraquedas")
		if pq != "":
			st["pq"] = pq
	var pt = get_parent().get("pet")
	if pt and pt.tem_aguia():
		st["ag"] = 1                                  # tenho a águia (pets.gd): os parceiros mostram ela
		var ags: String = pt.skin_aguia()
		if ags != "":
			st["ags"] = ags                           # com o visual dela (a Águia de Fogo: "fogo")
	if pt and pt.recon_left() > 0.0:
		st["eg"] = true
	var V = get_parent().get("vehicles")
	if V and player.veh != null and not player.dead:
		st["vh"] = V.list.find(player.veh)
		st["vs"] = int(player.veh_seat)
		if player.veh_out or player.veh_door:
			st["pj"] = 1                              # carro: corpo para fora da janela; helicóptero: a porta do banco aberta
		if player.pas_armed():
			st["pg"] = snappedf(float(player.veh_rel), 0.01)   # arma na mão no banco: para onde mira em volta da frente dele
		if player.veh_seat == 0 and player.veh.rdrv == "":
			st.merge(player.veh.net_state())
			var vk: String = preload("res://scripts/veh_skin.gd").equipped(V.kind_of(player.veh))
			if vk != "":
				st["vk"] = vk
	var sl = get_parent().get("salto")
	if sl:
		st.merge(sl.net_extra())
	if player.downed and not player.dead:
		if player.adren_ok():
			st["dna"] = 1                           # caído com adrenalina: conta de pé para a equipe (levanta sozinho)
		if player.using == "adrenalina":
			st["ad"] = int(clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0) * 1000.0)
	elif player.using == "socorros" and not player.dead and gun and Engine.get_process_frames() - int(gun._kit_f) <= 2:
		st["sk"] = int(clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0) * 1000.0)   # Primeiro Socorros (em pé, agachado ou deitado)
	if int(player.get("tp_n")) > 0:
		st["tp"] = int(player.tp_n)                 # o jogo me mudou de lugar de propósito (a vigia dos outros sabe)
	var now_ms := Time.get_ticks_msec()
	if V and not player.dead:
		var pp: Vector3 = player.global_position
		for v in V.list:
			if is_instance_valid(v) and (v as Node3D).global_position.distance_to(pp) < 9.0:
				_nv_ms = now_ms                     # em cima ou do lado de um veículo (pode ser levado por ele)
				break
	st["ms"] = _meu_ts()                            # meu relógio: quem recebe joga fora o estado que chegar fora de ordem
	var pv := _vel_me()
	var vy := _vy_chao(pv)
	if pv != Vector3.ZERO:
		st["v"] = [snappedf(pv.x, 0.01), snappedf(pv.z, 0.01)]    # andando a pé: quem recebe adianta o boneco (_mover)
		if absf(vy) > 0.2:
			st["vy"] = snappedf(vy, 0.01)           # rampa ou escada: quem recebe sobe o boneco junto
	if _eco_ms >= 0:
		st["eo"] = _eco_ms                          # minha volta pelo servidor: quem recebe acerta o adiantamento
	if _st_n % 10 == 0:
		st["av"] = int(AV_MAX * 1000.0)             # até quanto adianto os bonecos (ms, 1x por segundo): _janela de quem recebe
	if not _tiros.is_empty():
		var lim_t := Time.get_ticks_msec() - TIRO_JANELA
		while not _tiros.is_empty() and int(_tiros[0][1]) < lim_t:
			_tiros.pop_front()
		if not _tiros.is_empty():
			var sh: Array = []
			for t in _tiros:
				sh.append([t[0], t[2], t[3], t[4], t[5]])
			st["sh"] = sh                           # meus tiros dos últimos TIRO_JANELA ms (_tiros_rx de quem recebe)
	if not _vtiros.is_empty():
		var lim_v := Time.get_ticks_msec() - TIRO_JANELA
		while not _vtiros.is_empty() and int(_vtiros[0][1]) < lim_v:
			_vtiros.pop_front()
		if not _vtiros.is_empty():
			var vt: Array = []
			for t in _vtiros:
				var e: Array = [t[0], t[2], t[3], t[4], t[5]]
				if int(t[7]) == 1:
					e.append(1)
				vt.append(e)
			st["vt"] = vt                           # meus tiros que bateram em veículos (_vt_rx de quem recebe)
	_tiro_novo = false
	_v_env = pv
	var vzn = get_parent().get("voz") if get_parent() else null
	if vzn is Node and is_instance_valid(vzn) and bool(vzn.get("mic")):
		st["vz"] = 1                                # microfone ligado: a voz dos outros abre a conexão (main.gd)
	_sig = _sig_me()
	_env_ms = Time.get_ticks_msec()
	_st_n += 1
	if vigia and now_ms - _sn_ms >= ASSINADO_MS:
		_sn_ms = now_ms
		_sn += 5
		st["sn"] = _sn                              # número do estado: amostras seguidas (vigia_partida.gd)
		if now_ms - _nv_ms < 3000:
			st["nv"] = 1
		# 2x por segundo assinado: vale como prova (vigia_partida.gd). Na fila do limite de envio (mqtt.gd) a posição mais
		# nova toma o lugar da que ainda espera, assinada ou não (posição velha acumulando na fila atrasa tudo)
		_pub_assinado(room + "s/" + me, st, false, 1)
	else:
		if diag:
			_diag(room + "s/" + me, st, JSON.stringify(st).length())
		mq.publish(room + "s/" + me, st)

# ---------------- tiros dos parceiros (o gun chama como na Vila) ----------------
func ray_hit(_o: Vector3, _d: Vector3, _maxd: float) -> Dictionary:
	return {}                                               # sem fogo amigo

func damage(_pid: String, _amount: float, _head: bool, _wid := "") -> void:
	pass

## acertei um inimigo de verdade (br_net / contra_net): os chumbos do mesmo quadro vão num aviso só (no máximo os
## chumbos de um tiro da arma por aviso). Valor acima do máximo da arma = arma mexida neste aparelho: banido
func _pvp_add(pid: String, amount: float, head: bool, wid: String) -> void:
	if _banido or mq == null:
		return
	if wid == "":
		wid = String(player.inv.weapon().get("id", "soco"))
	if not VIGIA.meu_tiro_ok(wid, amount):
		_me_banir("dano")
		return
	if _pvp.is_empty():
		_flush_pvp.call_deferred()
	var key := pid + "\n" + wid
	if not _pvp_o.has(key):
		_pvp_o[key] = tiro_o                        # o raio deste tiro acabou de passar pelo ray_hit
	var l: Array = _pvp.get(key, [])
	l.append([snappedf(amount, 0.01), head])
	if l.size() >= VIGIA.chumbos(wid):
		_pvp.erase(key)
		var so = _pvp_o.get(key)
		_pvp_o.erase(key)
		_manda_pvp(pid, wid, l, so)
	else:
		_pvp[key] = l

## gun.gd chama logo depois dos chumbos de um tiro de escopeta: o aviso sai neste quadro. Pelo fim do quadro
## (call_deferred) a assinatura só ficava pronta depois do desenho e o aviso saía no quadro seguinte
func pvp_ja() -> void:
	if not _pvp.is_empty():
		_flush_pvp()

func _flush_pvp() -> void:
	var p := _pvp
	var po := _pvp_o
	_pvp = {}
	_pvp_o = {}
	for key in p:
		_manda_pvp(String(key).get_slice("\n", 0), String(key).get_slice("\n", 1), p[key], po.get(key))

func _manda_pvp(pid: String, wid: String, l: Array, so = null) -> void:
	var tot := 0.0
	var hd := false
	for it in l:
		tot += float(it[0])
		hd = hd or bool(it[1])
	var p: Vector3 = player.global_position
	var d := {"k": "pvp", "to": pid, "d": snappedf(tot, 0.01), "h": hd, "by": "%s|%s" % [Game.profile.name, wid],
		"sx": snappedf(p.x, 0.01), "sy": snappedf(p.y + 1.4, 0.01), "sz": snappedf(p.z, 0.01), "vx": 1}
	# "vx": eu conheço o "pvx" (quem eu acertei avisa o tiro que recusou e a minha vigia desconta): ele não usa o
	# VETO_TETO comigo. Sniper: "o" é de onde a bala saiu (gun.gd _bullet_seg) e eu ando enquanto ela voa (VETO_O_VOO)
	if so is Vector3 and (so as Vector3).distance_to(p + Vector3(0, 1.4, 0)) < (VETO_O_VOO if VIGIA.voo(wid) > 0.0 else 3.0):
		d["o"] = [snappedf(so.x, 0.01), snappedf(so.y, 0.01), snappedf(so.z, 0.01)]   # de onde a bala saiu (_escondido)
	if l.size() > 1:
		d["l"] = l                                  # cada chumbo (dano, cabeça): "d" e "h" ficam para versões antigas
	_ev(d)
	if vigia:
		# conta do "imortal" (vigia_partida.gd meu_dano): o número deste aviso (o "pvx" dele volta com ele) e de onde
		# ele confere se eu o via (as origens do _escondido dele; a da arma só bem perto do corpo, sem o arco da
		# sniper: com menos origens tapa mais, nunca menos)
		var o0 := Vector3(float(d.sx), float(d.sy), float(d.sz))
		var og: Array = [o0, o0 + Vector3(0, 0.35, 0)]
		var ox = d.get("o")
		if ox is Array:
			var sv := Vector3(float(ox[0]), float(ox[1]), float(ox[2]))
			if sv.distance_to(o0) < 2.9:
				og.append(sv)
		vigia.meu_dano(pid, tot, int(d.get("_q", -1)), og)

## um inimigo de verdade me acertou (br_net / contra_net): a vigia confere antes; vale chumbo por chumbo. Se no meu
## aparelho eu já estava atrás da parede quando ele atirou (ele via o meu boneco atrasado), não vale (_escondido).
## true = vale já (quem chamou aplica: _pvp_vale); a conferência que não coube nos raios deste quadro fica na fila
## (_veto_fila) e, se valer, é aplicada no começo do próximo quadro
func _pvp_ok(d: Dictionary) -> bool:
	if player.dead or not (vigia == null or vigia.tiro(String(d.get("from", "")), d, _raw)):
		return false
	return _veto_ou_fila(d)

## o tiro de um inimigo de verdade valeu: se eu cair disso, ele fica com o abate
func _pvp_vale(d: Dictionary) -> void:
	player.killer = String(d.get("by", ""))
	abate_acerto(String(d.get("from", "")), String(d.get("by", "")), _pvp_cabeca(d))
	_pvp_aplica(d)

## o tiro de um bot valeu ("hit")
func _hit_aplica(d: Dictionary) -> void:
	player.bot_ms = Time.get_ticks_msec()  # o último golpe foi de um bot: nenhum jogador fica com este abate
	player.killer = String(d.get("by", ""))
	if d.has("sx"):
		player.mark_hit(Vector3(_num(d.get("sx"), 0.0), _num(d.get("sy"), 0.0), _num(d.get("sz"), 0.0)))
	var hd = d.get("h")
	player.hurt(_num(d.get("d"), 0.0), hd is bool and hd)

## confere o tiro (_escondido): true = vale já. Acabaram os raios deste quadro: vai para a fila e é conferido no
## começo do próximo (antes valia sem conferir). Com fila, o novo entra atrás dela (a ordem dos tiros fica a mesma)
func _veto_ou_fila(d: Dictionary) -> bool:
	if _veto_fila.is_empty():
		var r := _escondido(d)
		if r >= 0:
			return r == 0
	_veto_fila.append([d, Time.get_ticks_msec()])
	return false

## começo do quadro (_ler_rede): a fila com a conta de raios nova, na ordem de chegada. A janela de cada um termina
## na hora em que ele chegou. O que não couber espera o próximo quadro
func _veto_fila_tick() -> void:
	while not _veto_fila.is_empty():
		if not is_instance_valid(player) or player.dead:
			_veto_fila.clear()
			return
		var it: Array = _veto_fila[0]
		var r := _escondido(it[0], int(it[1]))
		if r < 0:
			return
		_veto_fila.pop_front()
		if r == 0:
			if String((it[0] as Dictionary).get("k", "")) == "hit":
				_hit_aplica(it[0])
			else:
				_pvp_vale(it[0])

# ---------------- tiro em quem já estava escondido ----------------
## Quem atira acerta o boneco que ele vê (atrasado pela internet) e o aviso ainda leva um tempo para chegar aqui.
## Se NENHUMA das minhas posições desde _janela atrás (o tempo do aviso dele chegar, com folga, até VETO_MAX) dava para
## ver de onde ele estava, no meu aparelho eu já estava atrás da parede quando ele atirou: o tiro (dele ou de um bot)
## não vale. Sniper também: o aviso sai quando a bala bate (gun.gd _bullet_seg) e traz de onde ela saiu ("o"; o arco
## dela passa por cima da reta). Na dúvida vale: perto demais (VETO_PERTO), longe, veículo, no ar, atropelado, pulando
## muro, poses que não cobrem a janela, sniper sem "o" (versão antiga). Acabaram os raios do quadro: a conferência
## fica para o começo do próximo (_veto_fila), nunca vale só por isso. VETO_TETO só para quem atira com versão antiga
## (sem "vx"): a vigia dele conta "imortal" pelo dano que mandou e não sabe que eu recusei. Com "vx" eu aviso o que
## recusei ("pvx", assinado) e a vigia dele desconta: sem teto
const VETO_MS := 120            # ms: janela mínima (internet boa); o tiro de bot usa só ela (antes 200 para todos)
const VETO_TETO := 200.0        # dano barrado em 10 s de um atirador de versão antiga (sem "vx"), no máximo
const VETO_PERTO := 2.0         # m: do ponto do aviso até os meus pés; mais perto, vale (antes 4: quina a 3 m valia)
const VETO_O_VOO := 6.0         # m: sniper: de onde a bala saiu até onde ele estava quando ela bateu (ele anda no voo)
const VETO_ARCO_G := 18.0       # m/s²: queda da bala da sniper (= gun.gd BALA_G)
const VETO_MESMO := 0.5         # m: mesmo atirador no mesmo quadro com as origens até isso: a mesma resposta (_veto_vc)
var _poses: Array = []          # onde eu estive: [ms, pés, topo da cápsula, livre (veículo, ar, atropelado, muro), inclinação, giro do corpo]
var _veto := {}                 # id de quem atirou (versão antiga) -> [[ms, dano barrado], ...]
var _veto_n := 0                # raios neste quadro (_tapado; no máximo VETO_RAIOS)
var _veto_f := -1               # quadro da conta (_veto_quadro)
var _veto_falta := false        # acabaram os raios no meio da conferência (_tapado)
var _veto_fila: Array = []      # tiros esperando raios: [[aviso, ms da chegada], ...] (_veto_fila_tick)
var _veto_vc := {}              # resposta deste quadro: "k|id" -> [ini, origens, resposta, poses, eu] (rajada junta)
var _pvx := {}                  # tiros que recusei e ainda não avisei, por atirador (_pvx_add): id -> {q, d, t, jn, pp}
var _pvx_ms := 0                # quando entrou o primeiro deles (_pvx_tick)
const PVX_LOTE := 150           # ms: as recusas juntam num aviso só (arma rápida: ~17 por segundo virariam 17 assinaturas;
                                # a vigia de quem atirou espera 2,5 s pelo aviso: vigia_partida.gd PVX_ESPERA)
var vetos := 0                  # tiros barrados (testes)
func _pose_grava() -> void:
	if not is_instance_valid(player) or not (player as Node3D).is_inside_tree():
		return
	var now := Time.get_ticks_msec()
	if not _poses.is_empty() and now - int((_poses[-1] as Array)[0]) < 45:
		return
	_poses.append([now, (player as Node3D).global_position, _meu_topo(), _livre(), _num(player.get("lean"), 0.0),
		float((player.model as Node3D).rotation.y)])
	if _poses.size() > 40:
		_poses.pop_front()

## topo da minha cápsula de acerto (br_net.ray_hit: 1,58 em pé, 1,15 agachado, 0,45 deitado, 0,75 caído)
func _meu_topo() -> float:
	return 0.75 if player.downed else [1.58, 1.15, 0.45][clampi(int(player.stance), 0, 2)]

func _livre() -> bool:
	return player.dead or player.veh != null or int(player.air) != 0 or float(player.fling_t) > 0.0 or player.vaulting()

## janela do tiro escondido (ms, _escondido): o aviso dele leva o caminho mais curto (_ida) mais a demora a mais que os
## estados dele andam tendo (dr_j) para chegar aqui; e o boneco que ele via de mim só estava adiantado até onde a conta
## dele cobre (o "av" que ele manda; 0,2 s nas que só mandam "eo"; PREV_AVANCO nas antigas): o resto do atraso entra. Mais a
## folga dos quadros e da assinatura. Entre VETO_MS e VETO_MAX. Do Brasil até o servidor a conta passa de 400 ms e a
## janela fica no teto: VETO_MAX é o quanto o tiro pode chegar atrasado. O que chega mais de VETO_MAX depois de eu
## ficar atrás da parede não vale; quem atira perde só o fim de cada vez que me via (com 250 a 350 ms de atraso, os
## últimos 50 a 150 ms). Antes 400: tiro chegando até ~450 ms depois de eu estar escondido ainda valia
const VETO_FOLGA := 100         # ms: quadros dos dois aparelhos e a assinatura
const VETO_JIT := 150           # ms de demora a mais (dr_j), no máximo
const VETO_MAX := 200           # ms: janela máxima
const VETO_LONGE := 410.0       # m: mais longe que isso, vale (antes 300: de 300 a 400 m o tiro reto ainda acerta e ninguém conferia)
const VETO_PASSO := 0.05        # m: pose que mexeu menos que isso desde a última conferida não precisa de raio
const VETO_RAIOS := 300         # raios por quadro, no máximo (_tapado: celular fraco)
const VETO_RESERVA := 150       # deles, guardados para _escondido (a vigia confere antes: escondido_longo)
const TAPA_PASSOS := 4          # quantas coisas que não tapam (porta, veículo, bot, escudo) o raio atravessa
const AV_EO := 200              # ms: o AV_MAX das versões que mandam "eo" e não mandam "av"
func _janela(se: Dictionary) -> int:
	var ida := _ida(se) + mini(int(se.get("dr_j", 0)), VETO_JIT)
	var cobre: int = int(PREV_AVANCO * 1000.0)      # versão antiga (sem "eo")
	if int(se.get("dr_cb", -1)) >= 0:
		cobre = int(se.get("dr_cb", -1))             # "av": até quanto a conta dele adianta o meu boneco
	elif int(se.get("dr_eo", -1)) >= 0:
		cobre = AV_EO                                # manda "eo" e não "av": adiantava até 0,2 s
	return clampi(ida + maxi(ida - cobre, 0) + VETO_FOLGA, VETO_MS, VETO_MAX)

## a conta dos raios (e a resposta de cada atirador, _veto_vc) é por quadro (a rede agora também é lida no começo do
## quadro, antes de _pose_grava: zerar lá dava conta nova no meio do quadro)
func _veto_quadro() -> void:
	var f := Engine.get_process_frames()
	if f != _veto_f:
		_veto_f = f
		_veto_n = 0
		_veto_vc.clear()

## 1 = eu já estava escondido (não vale), 0 = vale, -1 = acabaram os raios deste quadro (a fila confere no próximo).
## chegou: hora em que o aviso chegou (da fila: a janela termina na chegada, não na hora da conferência)
func _escondido(d: Dictionary, chegou := -1) -> int:
	if not d.has("sx") or _poses.is_empty() or not is_instance_valid(player) or not (player as Node3D).is_inside_tree() \
			or _livre():
		return 0
	var from := String(d.get("from", ""))
	var kk := String(d.get("k", ""))
	var pvp := kk == "pvp"
	var se: Dictionary = peers.get(from, {})
	var f = get("foes")
	if f is Dictionary and (f as Dictionary).has(from):
		se = (f as Dictionary)[from]
	if pvp and int(se.get("vh", -1)) >= 0:
		return 0                                    # atirou de dentro de um veículo
	var o := Vector3(_num(d.get("sx"), 0.0), _num(d.get("sy"), 0.0), _num(d.get("sz"), 0.0))
	var mp: Vector3 = (player as Node3D).global_position
	var dist := o.distance_to(mp)
	if dist < VETO_PERTO or dist > VETO_LONGE:
		return 0
	# sniper de jogador (o tiro do bot é reto): a bala voa e cai. Sem de onde ela saiu ("o"), na dúvida vale
	var vel := 0.0
	if pvp:
		var wd: Dictionary = DZItems.WEAPONS.get(VIGIA.arma_de(String(d.get("by", ""))), {})
		vel = float(wd.get("VEL", 0.0))
	var origens: Array = [o, o + Vector3(0, 0.35, 0)]
	var so = d.get("o")
	if so is Array and (so as Array).size() >= 3:
		var sv := Vector3(_num(so[0], o.x), _num(so[1], o.y), _num(so[2], o.z))
		if sv.distance_to(o) < (VETO_O_VOO if vel > 0.0 else 3.0):
			origens.append(sv)                      # de onde a bala saiu (espiando na quina, a arma vê e o corpo não)
			if vel > 0.0:
				var t := sv.distance_to(mp) / vel
				origens.append(sv + Vector3(0, VETO_ARCO_G * t * t * 0.25, 0))   # o arco passa por cima da reta
	if vel > 0.0 and origens.size() < 4:
		return 0
	var now: int = chegou if chegou >= 0 else Time.get_ticks_msec()
	var jn: int = _janela(se) if pvp else VETO_MS   # bot: só a janela mínima (ele não precisa de folga)
	var ini := now - jn
	if int((_poses[0] as Array)[0]) > ini:
		return 0                                    # não sei onde eu estava no começo da janela
	var dano := 0.0
	if pvp:                                         # (a vigia já conferiu os chumbos; bot: só o "d", e não precisa)
		for it in VIGIA.acertos(d):
			dano += float(it[0])
	var velho := pvp and _num(d.get("vx"), 0.0) < 1.0
	var l: Array = []
	if velho:                                       # versão antiga: no máximo VETO_TETO barrado dele em 10 s
		var barrado := 0.0
		for x in _veto.get(from, []):
			if now - int(x[0]) < 10000:
				l.append(x)
				barrado += float(x[1])
		_veto[from] = l
		if barrado + dano > VETO_TETO:
			return 0
	_veto_quadro()
	var cheia := _veto_n == 0
	var r := 0
	var pp: Array = []
	var ck := kk + "|" + from
	var vc: Array = _veto_vc.get(ck, [])
	if vc.size() >= 5 and absi(int(vc[0]) - ini) <= 20 and _mesmas(vc[1], origens) and mp.distance_to(vc[4]) <= VETO_MESMO:
		r = int(vc[2])                              # rajada que chegou junta: o mesmo atirador do mesmo lugar
		pp = vc[3]
	else:
		r = _veto_raios(origens, mp, ini, pp)
		if r < 0:
			if not cheia:
				return -1
			r = 1                                   # nem com os raios do quadro inteiro: todos deram na parede
		_veto_vc[ck] = [ini, origens, r, pp, mp]
	if r == 0:
		return 0
	if velho:
		l.append([now, dano])
	elif pvp:
		_pvx_add(from, d, dano, now, jn, pp)
	vetos += 1
	return 1

## os raios do _escondido: a minha pose de agora e as da janela, da mais nova para a mais velha (pose que quase não
## mexeu desde a última conferida não precisa de raio de novo: parado atrás da parede, 2 conferências em vez de 10).
## A do começo da janela fica entre as duas poses em volta dele (antes valia a mais velha inteira: até ~70 ms a mais).
## 1 = nenhuma dava para ver, 0 = alguma dava, -1 = acabaram os raios. pp recebe as poses conferidas (vão no "pvx")
func _veto_raios(origens: Array, mp: Vector3, ini: int, pp: Array) -> int:
	var space := (player as Node3D).get_world_3d().direct_space_state
	var ex: Array[RID] = []
	ex.append((player as CollisionObject3D).get_rid())
	_veto_falta = false
	var ult := mp
	var topo := _meu_topo()
	var lnu := _num(player.get("lean"), 0.0)
	pp.append(_pose_pvx(mp, topo))
	if _me_ve(space, ex, origens, mp, topo, VETO_RAIOS, lnu, float((player.model as Node3D).rotation.y)):
		return -1 if _veto_falta else 0
	for i in range(_poses.size() - 1, -1, -1):
		var ps: Array = _poses[i]
		if bool(ps[3]):
			return 0
		var pq: Vector3 = ps[1]
		var tq := float(ps[2])
		var borda := int(ps[0]) <= ini
		if borda and i + 1 < _poses.size():
			var nx: Array = _poses[i + 1]
			var nq: Vector3 = nx[1]
			var t0 := int(ps[0])
			var t1 := int(nx[0])
			if t1 > t0:
				pq = pq.lerp(nq, clampf(float(ini - t0) / float(t1 - t0), 0.0, 1.0))
			tq = maxf(tq, float(nx[2]))
		var lq: float = float(ps[4]) if ps.size() > 5 else 0.0
		if borda or pq.distance_to(ult) > VETO_PASSO or absf(tq - topo) > 0.01 or absf(lq - lnu) > 0.15:
			if pp.size() < 8:
				pp.append(_pose_pvx(pq, tq))
			if _me_ve(space, ex, origens, pq, tq, VETO_RAIOS, lq, float(ps[5]) if ps.size() > 5 else 0.0):
				return -1 if _veto_falta else 0
			ult = pq
			topo = tq
			lnu = lq
		if borda:
			break
	return 1

## as origens de dois avisos são as mesmas (cada uma até VETO_MESMO da outra)?
static func _mesmas(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		var va: Vector3 = a[i]
		var vb: Vector3 = b[i]
		if va.distance_to(vb) > VETO_MESMO:
			return false
	return true

static func _pose_pvx(p: Vector3, top: float) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(top, 0.01)]

## recusei o tiro de quem conhece o "pvx" ("vx" no aviso dele): vai para ele num aviso assinado (um por atirador, no fim
## do quadro) e a vigia dele não conta "imortal" pelo dano que eu recusei. q: os números ("_q") dos avisos dele que
## recusei, d: o dano somado, t: o meu relógio (o mesmo do "_ts") no fim da janela, jn: a janela (ms), pp: as minhas
## poses conferidas ([x, y, z, topo da cápsula], a de agora primeiro): ele pode conferir com os raios dele
func _pvx_add(from: String, d: Dictionary, dano: float, now: int, jn: int, pp: Array) -> void:
	if mq == null or from == "":
		return
	if _pvx.is_empty():
		_pvx_ms = now
	var x: Dictionary = _pvx.get(from, {"q": [], "d": 0.0})
	(x.q as Array).append(int(_num(d.get("_q"), -1.0)))
	x.d = snappedf(float(x.d) + dano, 0.01)
	x.t = _t0 + now - _t0_ms
	x.jn = jn
	x.pp = pp
	_pvx[from] = x

## começo do quadro (_ler_rede): o lote de recusas fecha PVX_LOTE depois da primeira
func _pvx_tick() -> void:
	if not _pvx.is_empty() and Time.get_ticks_msec() - _pvx_ms >= PVX_LOTE:
		_flush_pvx()

func _flush_pvx() -> void:
	var p := _pvx
	_pvx = {}
	for id in p:
		var x: Dictionary = p[id]
		_ev({"k": "pvx", "to": String(id), "q": x.q, "d": x.d, "t": x.t, "jn": x.jn, "pp": x.pp})

## dá para me ver de algum ponto de origens (o ponto do aviso, 35 cm acima dele, porque a arma de quem está em pé sai
## mais alto, e de onde a bala saiu, quando vem) com os pés em b e a cápsula com topo top? Cabeça, peito, os dois lados
## do peito (0,3 m: o raio da cápsula) e as pernas
## ln, rot: inclinado para o lado (inclinar.gd) e o giro do corpo: a cabeça e o alto do tronco que saíram para o lado
## também contam (vêm primeiro: espiando da quina é o que aparece)
func _me_ve(space: PhysicsDirectSpaceState3D, ex: Array[RID], origens: Array, b: Vector3, top: float, teto := VETO_RAIOS,
		ln := 0.0, rot := 0.0) -> bool:
	var o: Vector3 = origens[0]
	var lado := Vector3(b.z - o.z, 0.0, o.x - b.x).normalized() * 0.3
	var meio := b + Vector3(0, top * 0.6, 0)
	var alvos := [b + Vector3(0, top - 0.12, 0), meio, meio + lado, meio - lado]
	if absf(ln) > 0.05:
		var stl := INCL.st_topo(top)
		var hs := top - 0.32
		alvos.push_front(b + Vector3(0, hs, 0) + INCL.desvio(ln, rot, hs, stl))
		alvos.push_front(b + Vector3(0, top - 0.12, 0) + INCL.desvio(ln, rot, top - 0.12, stl))
	if top > 0.6:
		alvos.append(b + Vector3(0, 0.3, 0))
	for oo in origens:
		for a in alvos:
			if not _tapado(space, ex, oo, a, teto):
				return true
	return false

## para a vigia (indício "parede"): nenhuma das minhas poses de PAREDE_LONGA para cá dava para me ver de o (confere uma
## a cada ~150 ms). Sem poses que cubram a janela, veículo, no ar etc.: não é indício
const PAREDE_LONGA := 1200
func escondido_longo(o: Vector3) -> bool:
	if _poses.is_empty() or not is_instance_valid(player) or not (player as Node3D).is_inside_tree() or _livre():
		return false
	_veto_quadro()
	if _veto_n >= VETO_RAIOS - VETO_RESERVA:
		return false                                # raios demais neste quadro: fica a reserva para _escondido
	var now := Time.get_ticks_msec()
	var ini := now - PAREDE_LONGA
	if int((_poses[0] as Array)[0]) > ini:
		return false
	var space := (player as Node3D).get_world_3d().direct_space_state
	var ex: Array[RID] = []
	ex.append((player as CollisionObject3D).get_rid())
	var origens: Array = [o, o + Vector3(0, 0.35, 0)]
	var ult := now + 1000
	for i in range(_poses.size() - 1, -1, -1):
		var ps: Array = _poses[i]
		var t := int(ps[0])
		if t <= ult - 150 or t <= ini:
			if bool(ps[3]) or _me_ve(space, ex, origens, ps[1], float(ps[2]), VETO_RAIOS - VETO_RESERVA,
					float(ps[4]) if ps.size() > 5 else 0.0, float(ps[5]) if ps.size() > 5 else 0.0):
				return false
			ult = t
		if t <= ini:
			break
	return true

## para a vigia (vigia_partida.gd _recusa_ok): dava para ver alguém com os pés em b e a cápsula com topo top de algum
## ponto de origens? A mesma conta do _escondido (_me_ve, _tapado), feita daqui. 1 = via, 0 = tapado, -1 = sem raios
## neste quadro (a vigia tenta de novo na próxima amostra). Só usa os raios fora da reserva do _escondido (como
## escondido_longo); acabou o raio no meio da conta: -1, nunca "via" só por isso
func ve_de(origens: Array, b: Vector3, top: float) -> int:
	if origens.is_empty() or not is_instance_valid(player) or not (player as Node3D).is_inside_tree():
		return -1
	_veto_quadro()
	if _veto_n >= VETO_RAIOS - VETO_RESERVA:
		return -1
	var space := (player as Node3D).get_world_3d().direct_space_state
	var ex: Array[RID] = []
	ex.append((player as CollisionObject3D).get_rid())
	_veto_falta = false
	var v := _me_ve(space, ex, origens, b, top, VETO_RAIOS - VETO_RESERVA)
	if _veto_falta:
		_veto_falta = false
		return -1
	return 1 if v else 0

## o caminho de o até a está tapado por algo igual nos dois aparelhos? Parede, chão e muro (corpo parado) e tronco de
## árvore (corpo só do servidor de física: collider nulo) tapam. Porta (abre e quebra em cada aparelho), escudo (quebra
## em cada aparelho), veículo, bot e o que mexe não: o raio passa e vê o que vem atrás, até TAPA_PASSOS vezes (antes
## parava no primeiro: porta aberta na frente da parede = "ele me via"). Cada raio conta no quadro (_veto_n): passou
## de teto, "ele me via" e _veto_falta (_escondido confere de novo no próximo quadro; escondido_longo: na dúvida vale)
func _tapado(space: PhysicsDirectSpaceState3D, ex: Array[RID], o: Vector3, a: Vector3, teto: int) -> bool:
	var ini := o
	var dir := (a - o).normalized()
	var exc: Array[RID] = ex
	var copia := false
	for _i in TAPA_PASSOS:
		if _veto_n >= teto:
			_veto_falta = true
			return false
		_veto_n += 1
		var q := PhysicsRayQueryParameters3D.create(ini, a)
		q.exclude = exc
		var h := space.intersect_ray(q)
		if h.is_empty():
			return false
		var c = h.get("collider")
		if c == null:
			return true                             # tronco de árvore
		var hp = h.get("position")
		if not (hp is Vector3):
			return false
		if _porta(h):
			if (hp as Vector3).distance_to(a) < 0.35:
				return false                        # na porta: ele me via por ela
			ini = (hp as Vector3) + dir * 0.3       # a porta é do mesmo corpo da parede: passa dela e segue
			continue
		if is_instance_valid(c) and c is StaticBody3D and not (c is AnimatableBody3D) and not (c as Object).has_meta("shield") \
				and not (c as Object).has_meta("cacto"):
			return true                             # (cacto: quebra em cada aparelho e a bala passa nele)
		var rid = h.get("rid")
		if not (rid is RID):
			return false
		if not copia:
			var nova: Array[RID] = []
			nova.append_array(exc)
			exc = nova
			copia = true
		exc.append(rid)                             # veículo, bot, escudo, caco de porta: passa dele
	return false

## porta (folha fechada ou aberta): abre e quebra em cada aparelho (doors.gd door_of)
func _porta(h: Dictionary) -> bool:
	var c = h.get("collider")
	if c == null or not is_instance_valid(c):
		return false
	var dr = main.get("doors") if is_instance_valid(main) else null
	return dr != null and is_instance_valid(dr) and int(dr.door_of(h)) >= 0

func _pvp_aplica(d: Dictionary) -> void:
	if d.has("sx"):
		player.mark_hit(Vector3(_num(d.get("sx"), 0.0), _num(d.get("sy"), 0.0), _num(d.get("sz"), 0.0)))
	for it in VIGIA.acertos(d):
		player.hurt(float(it[0]), bool(it[1]))

func shot(o: Vector3, p: Vector3, w: String, sil := false) -> void:
	_tiro_n += 1
	_tiros.append([_tiro_n, Time.get_ticks_msec(), _v3(o), _v3(p), w, 1 if sil else 0])   # vai no próximo estado
	_tiro_novo = true                                    # o estado sai já (_mudou), sem esperar a vez

## tiros que chegaram dentro do estado de alguém ("sh": [[número, origem, ponto, arma, silenciador], ...])
func _tiros_rx(pid: String, sh) -> void:
	if not (sh is Array) or gun == null:
		return
	var visto := int(_tiro_visto.get(pid, -1))
	var maior := visto
	for t in sh:
		if not (t is Array) or (t as Array).size() < 5 or not (t[1] is Array) or not (t[2] is Array):
			continue
		var o: Array = t[1]
		var q: Array = t[2]
		if o.size() < 3 or q.size() < 3:
			continue
		var n := int(_num(t[0], -1.0))
		if visto >= 0 and n <= visto and visto - n < 5000:
			continue                                     # já mostrado (o mesmo tiro vem em 3 ou 4 estados)
		maior = n if maior < 0 or n > maior or maior - n >= 5000 else maior   # longe demais: ele voltou para a partida
		var so := Vector3(_num(o[0], 0.0), _num(o[1], 0.0), _num(o[2], 0.0))
		var sil := int(_num(t[4], 0.0)) == 1
		gun._tracer(so, Vector3(_num(q[0], 0.0), _num(q[1], 0.0), _num(q[2], 0.0)))
		gun.remote_shot_sound(so, String(t[3]), sil, "R:" + pid, is_foe(pid))
		if bots and bots.has_method("ouvir_tiro"):
			bots.ouvir_tiro(so, sil, "R:" + pid)
	if maior >= 0:
		_tiro_visto[pid] = maior

## meu tiro (ou o de um bot que roda aqui) bateu no veículo v no ponto p: vai no próximo estado ("vt"). "cnt":
## quantos acertos (os chumbos da escopeta no mesmo veículo no mesmo quadro somam numa entrada só); 0 = só o efeito,
## sem tirar vida (tiro de bot: os bots não tiram vida dos veículos, como antes). "o": de onde veio a bala (sem: eu)
func veh_hit(v, p: Vector3, cnt := 1, o = null, bot := false) -> void:
	var V = get_parent().get("vehicles") if get_parent() else null
	if V == null or not is_instance_valid(v) or not (v is Node3D):
		return
	var vi: int = (V.list as Array).find(v)
	if vi < 0:
		return
	var lp: Vector3 = (v as Node3D).global_transform.affine_inverse() * p
	var src: Vector3 = o if o is Vector3 else (player as Node3D).global_position + Vector3(0, 1.4, 0)
	var fr := Engine.get_process_frames()
	if not _vtiros.is_empty():
		var u: Array = _vtiros[-1]
		if int(u[6]) == fr and int(u[2]) == vi and int(u[7]) == int(bot):
			u[5] = mini(int(u[5]) + cnt, 12)
			return
	_vt_n += 1
	_vtiros.append([_vt_n, Time.get_ticks_msec(), vi, _v3(lp), _v3(src), cnt, fr, int(bot)])
	_tiro_novo = true                                    # o estado sai já (_mudou), como no tiro

## tiros que bateram num veículo, dentro do estado de alguém ("vt": [[número, veículo, ponto no veículo, origem,
## acertos(, 1 = bot)], ...]): o "tchang" e a faísca no mesmo lugar do veículo daqui, a vida dele nesta cópia e,
## se estou dentro dele, a marca de onde vem o tiro
func _vt_rx(pid: String, vt) -> void:
	var V = get_parent().get("vehicles") if get_parent() else null
	if not (vt is Array) or gun == null or V == null:
		return
	var visto := int(_vt_visto.get(pid, -1))
	var maior := visto
	for t in vt:
		if not (t is Array) or (t as Array).size() < 5 or not (t[2] is Array) or not (t[3] is Array):
			continue
		var lp: Array = t[2]
		var oo: Array = t[3]
		if lp.size() < 3 or oo.size() < 3:
			continue
		var n := int(_num(t[0], -1.0))
		if visto >= 0 and n <= visto and visto - n < 5000:
			continue                                     # já aplicado (o mesmo vem em 3 ou 4 estados)
		maior = n if maior < 0 or n > maior or maior - n >= 5000 else maior
		var vi := int(_num(t[1], -1.0))
		if vi < 0 or vi >= (V.list as Array).size():
			continue
		var v = V.list[vi]
		if not is_instance_valid(v) or bool(v.dead):
			continue
		# o ponto vem no jeito do veículo (parado ou andando, cai no mesmo lugar da lataria daqui)
		var loc := Vector3(clampf(_num(lp[0], 0.0), -8.0, 8.0), clampf(_num(lp[1], 0.0), -4.0, 6.0), clampf(_num(lp[2], 0.0), -8.0, 8.0))
		var wp: Vector3 = (v as Node3D).global_transform * loc
		var so := Vector3(_num(oo[0], 0.0), _num(oo[1], 0.0), _num(oo[2], 0.0))
		var bot := (t as Array).size() > 5 and int(_num(t[5], 0.0)) == 1
		var dn := so - wp
		gun.veh_impact(v, wp, dn.normalized() if dn.length_squared() > 0.01 else Vector3.UP)
		var cnt := clampi(int(_num(t[4], 1.0)), 0, 12)
		if cnt > 0 and not bot and _vt_conta(pid, cnt):
			_vt_dano(v, cnt)
		if player.veh == v and not player.dead and (bot or is_foe(pid)):
			player.mark_hit(so)                          # estou dentro: de onde estão atirando no veículo
	if maior >= 0:
		_vt_visto[pid] = maior

## limite de acertos em veículos por segundo de cada aparelho (mensagem fora do normal não derruba veículo de ninguém)
func _vt_conta(pid: String, cnt: int) -> bool:
	var now := Time.get_ticks_msec()
	var j: Array = _vt_janela.get(pid, [now, 0])
	if now - int(j[0]) >= 1000:
		j = [now, 0]
	if int(j[1]) + cnt > VT_MAX_S:
		return false
	j[1] = int(j[1]) + cnt
	_vt_janela[pid] = j
	return true

## a vida que o tiro do outro tirou do veículo, nesta cópia: o mesmo que o tiro tira (carro e moto 10, helicóptero e
## ultraleve 7: on_shot de cada um). Quem atirou já tirou na cópia dele; quem dirige manda a dele no estado e as cópias
## ficam com a menor. Daqui não passa de 16%: não pega fogo nem explode por aviso de outro aparelho; a explosão
## continua vindo de quem atirou ("vboom"), como antes
func _vt_dano(v, cnt: int) -> void:
	var kind := String(v.KIND)
	var por := 7.0 if kind == "heli" or kind == "glider" else 10.0
	var piso := float(v.HP) * 0.16
	var hp := float(v.hp)
	if hp > piso:
		v.hp = maxf(hp - por * float(cnt), piso)

# ---------------- granadas (gun.gd / nade.gd) ----------------
## joguei uma granada: os outros veem a mesma saindo da minha mão; volta o número dela
func nade_throw(kind: String, p: Vector3, v: Vector3, t: float) -> int:
	_gid += 1
	_ev({"k": "nd", "g": _gid, "kd": kind, "t": snappedf(t, 0.01), "p": _v3(p), "v": _v3(v)})
	return _gid

## a minha granada estourou: nos outros ela estoura no mesmo ponto
func nade_boom(g: int, kind: String, p: Vector3) -> void:
	_ev({"k": "nb", "g": g, "kd": kind, "p": _v3(p)})

## inimigo de verdade? (aqui todos são da minha equipe: granada de parceiro não machuca; br_net/contra_net mudam)
func is_foe(_id: String) -> bool:
	return false

## granada/fogo de inimigo me pegou (br_net.gd / contra_net.gd contam o abate)
func nade_hit(_from: String, _dmg: float, _fire: bool, _at: Vector3) -> void:
	pass

# ---------------- abates de jogadores de verdade (br_net / contra_net) ----------------
## Quem morre decide quem fica com o abate e avisa essa pessoa ("pk", assinado). Regras (iguais no chat de abates):
##  - morri caído → O ABATE É DE QUEM ME DERRUBOU (jogador de verdade ou bot), mesmo que outro tenha acabado comigo;
##    quem acabou comigo (jogador de verdade, outro que não o dono) ganha a ASSISTÊNCIA ("pa", assinado);
##  - caído sem dono na queda (gás, queda): o golpe final de um inimigo de verdade → ele;
##  - o golpe que me matou de pé foi de um inimigo de verdade (tiro, granada, fogo) → ele;
##  - morri de pé (gás, queda, atropelo...) até 10 s depois de um inimigo me acertar → ele;
##  - o último golpe foi de um bot → nenhum jogador.
## O aviso leva um número próprio ("kid": quem morreu, a entrada na partida e a morte) e vai de novo ("pk2") até quem
## matou confirmar ("pka"): internet piscando não perde o abate e quem recebe conta cada número uma vez só.
## Versões antigas contam o "pk" (uma vez) e não conhecem "pk2"/"pka": nada muda para elas.
const PK_DIRETO := 250           # ms: o golpe que matou (ou derrubou) veio junto com este acerto
const PK_JANELA := 10000         # ms: morreu de pé até 10 s depois do acerto de um inimigo → o abate é dele
const PK_REENVIOS := 5

## um inimigo de verdade me acertou: se eu cair/morrer disso, ele fica com o abate
func abate_acerto(from: String, by: String, hs: bool) -> void:
	if from == "" or from == me:
		return
	_hit_by = from
	_hit_ms = Time.get_ticks_msec()
	_hit_k = by
	_hit_hs = hs

## o aviso de tiro ("pvp") pegou na cabeça? (algum chumbo)
func _pvp_cabeca(d: Dictionary) -> bool:
	for it in VIGIA.acertos(d):
		if bool(it[1]):
			return true
	return false

## o último inimigo de verdade que me acertou ainda vale (não veio um bot depois, nem passou tempo demais)
func _acerto_vale(now: int, janela: int) -> bool:
	return _hit_by != "" and now - _hit_ms < janela and _hit_ms >= int(player.get("bot_ms"))

## caí (main._feed_me, antes do chat de abates): guardo quem me derrubou. Se eu morrer caído sem ninguém acabar
## comigo, o abate é dele; o chat mostra o nome dele também na queda
func abate_caido() -> void:
	var now := Time.get_ticks_msec()
	_knock_hs = false
	_knock_bot = now - int(player.get("bot_ms")) < PK_DIRETO
	if _knock_bot or not _acerto_vale(now, PK_JANELA):
		_knock_by = ""                       # derrubado por bot, gás ou queda: nenhum jogador
		_knock_k = ""
		return
	_knock_by = _hit_by
	_knock_k = _hit_k
	_knock_hs = _hit_hs and now - _hit_ms < PK_DIRETO
	if _hit_k != "":
		player.killer = _hit_k

## morri (player._die → credit_cb, antes do chat de abates; "dead" ainda falso e "downed" como estava)
func abate_credito() -> void:
	if _creditou:
		return
	_creditou = true
	var now := Time.get_ticks_msec()
	var k := ""
	var ks := ""
	var hs := false
	var fin := ""                            # jogador de verdade que acabou comigo caído: assistência
	var caido := bool(player.get("downed"))
	var bot_fim := now - int(player.get("bot_ms")) < PK_DIRETO    # o último golpe foi de um bot
	if caido and (_knock_by != "" or _knock_bot):
		k = _knock_by                        # morri caído: o abate é de quem me derrubou (bot: nenhum jogador)
		ks = _knock_k
		hs = _knock_hs
		if not bot_fim and _acerto_vale(now, PK_DIRETO):
			if _hit_by != _knock_by:
				fin = _hit_by                # quem finalizou: assistência
			elif _hit_hs:
				hs = true                    # derrubou e finalizou na cabeça: abate na cabeça
	elif bot_fim:
		pass                                 # um bot acabou comigo
	elif _acerto_vale(now, PK_DIRETO):
		k = _hit_by                          # o golpe que me matou
		ks = _hit_k
		hs = _hit_hs
	elif not caido and _acerto_vale(now, PK_JANELA):
		k = _hit_by
		ks = _hit_k
	_hit_by = ""
	_knock_by = ""
	_knock_bot = false
	if k == "" and fin == "":
		return
	if ks != "":
		player.killer = ks                   # o chat de abates mostra quem ficou com o abate
	_mortes += 1
	var kid := "%s:%d:%d" % [me, _pk_ses, _mortes]
	if k != "":
		var w := ks.split("|")
		var d := {"k": "pk", "to": k, "n": String(Game.profile.name), "pic": int(Game.profile.get("pic", 0)),
			"w": w[1] if w.size() > 1 else "", "kid": kid, "hs": hs}
		_ev(d.duplicate())
		d["k"] = "pk2"
		_pk_pend[kid] = {"d": d, "n": 0, "t": now + 1200}
	if fin != "":
		# assistência: vai de novo até quem finalizou confirmar ("pka" com o mesmo número); conta uma vez só
		var da := {"k": "pa", "to": fin, "n": String(Game.profile.name), "kid": kid + ":a"}
		_ev(da.duplicate())
		_pk_pend[kid + ":a"] = {"d": da, "n": 0, "t": now + 1200}

## todo quadro (br_net / contra_net): morte que não passou pelo credit_cb, rodada nova e avisos sem confirmação
func _abate_tick() -> void:
	if player.dead and not _was_dead and not _creditou:
		abate_credito()
	if not player.dead:
		if _was_dead:
			abate_limpa()                    # voltei (rodada nova do Contra Squad): começa do zero
		elif not bool(player.get("downed")):
			_knock_by = ""                   # levantei: a próxima queda é outra
			_knock_k = ""
			_knock_bot = false
	_was_dead = player.dead
	if _pk_pend.is_empty():
		return
	var now := Time.get_ticks_msec()
	for kid in _pk_pend.keys():
		var p: Dictionary = _pk_pend[kid]
		if now < int(p.t):
			continue
		p.n = int(p.n) + 1
		if int(p.n) > PK_REENVIOS:
			_pk_pend.erase(kid)                  # (versão antiga do outro lado não confirma: já contou o "pk")
			continue
		p.t = now + 1000 + 600 * int(p.n)
		_ev((p.d as Dictionary).duplicate())

## rodada nova / renasci: ninguém mais fica com abate de antes
func abate_limpa() -> void:
	_hit_by = ""
	_knock_by = ""
	_knock_k = ""
	_knock_bot = false
	_creditou = false

## chegou um aviso de abate para mim ("pk" ou "pk2"): confere a assinatura, confirma e diz se é para contar
## (o mesmo número só conta uma vez; "pk" de versão antiga, sem número, conta como sempre contou)
func _pk_rx(d: Dictionary, from: String) -> bool:
	if String(d.get("to", "")) != me or from == "" or from == me:
		return false
	if vigia != null and vigia._critico(from, _raw, d) < 0:
		return false
	var kid := String(d.get("kid", ""))
	if kid == "":
		return String(d.get("k", "")) == "pk"
	if not kid.begins_with(from + ":"):
		return false
	_ev({"k": "pka", "to": from, "kid": kid})   # confirma (de novo também: a confirmação anterior pode ter se perdido)
	if _pk_vistos.has(kid):
		return false
	_pk_vistos[kid] = true
	return true

func count() -> int:
	return 1 + peers.size()

## quanto eu mando por segundo (mqtt.gd taxa): cada um recebe a mensagem de todos da sala (a própria volta junto), e o
## servidor público, sobrecarregado, atrasa e perde quando chega muita coisa em cada um (medido no GitHub: sala de 2
## mandando 8/s cada chegou com até 4 s de atraso; de 3 mandando 6/s cada, metade se perdeu). Sozinho ou em 2: 6/s;
## 3: 4/s; 4 ou mais: 3/s. O que não cabe espera na fila de mqtt.gd, onde a posição nova toma o lugar da velha e os
## avisos (acertos, abates) saem todos, na ordem
## a minha ligação está viva? Nada chegando do servidor há 2,5-10 s (nem a volta do meu estado): o host "sumido" é a
## minha internet. Não assumo a partida (viravam dois hosts e, quando a internet voltava, um largava tudo: bots e
## rodadas pulavam). Sem nada há mais de 10 s (ou nunca conectou): jogo sozinho como antes
## a minha conexão da partida está recebendo? (sem ela, ninguém pode ser dado como sumido daqui)
func _rede_viva() -> bool:
	return mq != null and mq.connected and Time.get_ticks_msec() - int(mq._rx_ms) < 3000

## quem roda os bots está vivo? Pacote dos bots nos últimos 4 s; ou o estado dele chegando e algum pacote dos bots nos
## últimos 15 s (o dos bots, maior, atrasa primeiro quando a internet aperta: antes o outro assumia com ele ainda
## jogando, e no Contra Squad a rodada recomeçava para os dois)
func _dono_vivo() -> bool:
	if _gone.has(host):
		return false
	var agora := Time.get_ticks_msec()
	var sem_b := agora - _host_seen
	if sem_b < 4000:
		return true
	# o estado dele ainda chega: fila no servidor, não saiu (até 15 s sem os bots); nada dele: 8 s (antes 4)
	return sem_b < (15000 if agora - _host_vivo < 3500 else 8000)

## acertos meus num bot no mesmo quadro (os chumbos de um tiro de escopeta) vão num aviso só, com a lista de cada
## chumbo ("l": [[dano, cabeça], ...]): antes era um aviso assinado por chumbo (até 8 por tiro) e a fila da conexão
## da partida enchia (o estado ficava esperando atrás deles)
var _bh := {}
func _bh_junta(i: int, d: float, h: bool) -> void:
	if _bh.is_empty():
		_bh_manda.call_deferred()
	if not _bh.has(i):
		_bh[i] = []
	(_bh[i] as Array).append([snappedf(d, 0.01), h])

func _bh_manda() -> void:
	for i in _bh:
		var l: Array = _bh[i]
		var dm := 0.0
		var hh := false
		for x in l:
			dm = maxf(dm, float(x[0]))
			hh = hh or bool(x[1])
		var ev := {"k": "bh", "i": int(i), "d": dm, "h": hh}
		if l.size() > 1:
			ev["l"] = l
		_ev(ev)
	_bh.clear()

## alguém da partida (fora eu) com o microfone ligado nos últimos 5 s (main.gd: a conexão da voz só abre assim)
var vz_on := {}
func alguem_fala() -> bool:
	var agora := Time.get_ticks_msec()
	for pid in vz_on:
		if agora - int(vz_on[pid]) < 5000:
			return true
	return false

func _minha_rede_ok() -> bool:
	if mq == null:
		return true
	var sem := Time.get_ticks_msec() - int(mq.get("_rx_ms"))
	return sem < 2500 or sem > 10000

func _taxa_sala() -> void:
	if mq == null:
		return
	var n := count()
	var fo = get("foes")                            # Contra Squad: os inimigos de verdade também recebem tudo (count() só conta a equipe)
	if fo is Dictionary:
		n = maxi(n, 1 + peers.size() + (fo as Dictionary).size())
	mq.taxa = clampf(12.0 / float(maxi(1, n)), 3.0, 6.0)
	mq.taxa_b = 6000.0                              # pacote (0.99.228): leva tudo junto; servidor cheio, mqtt.gd adapta desce

func leave() -> void:
	if mq:
		if mq.connected:
			_q += 1
			var by := {"k": "bye", "from": me, "_q": _q, "_ts": _meu_ts(), "_mt": vigia.tag if vigia else ""}
			mq.publish_text(room + "e", ASS.assinar_ja(JSON.stringify(by)))   # assinado na hora: a conexão fecha já
			mq.publish_text(room + "k/" + me, "", true)     # tira a minha chave do servidor (vazio apaga)
		mq.close()
		mq.on_connected = Callable()
		mq.on_message = Callable()
		mq.queue_free()
		mq = null

func _exit_tree() -> void:
	leave()
	for b in _pre_bon + _pre_bon_f:                  # bonecos do carregamento que ninguém usou (fora da árvore)
		if is_instance_valid(b):
			(b as Node).free()
	_pre_bon.clear()
	_pre_bon_f.clear()

# ---------------- quem roda os bots ----------------
var _bots_pend := 0         # pacotes dos bots ainda na assinatura (assinatura.gd) ou na fila de envio (mqtt.gd)
var _bots_pend_ms := 0
func _publish_bots() -> void:
	# o anterior ainda não saiu: espera ele sair (o pacote só leva os bots que mudaram desde o último, então nenhum
	# pode ser trocado por um mais novo na fila sem perder mudanças). Sem notícia em 3 s, manda assim mesmo
	if mq and (_bots_pend > 0 or mq.na_fila(room + "b")) and Time.get_ticks_msec() - _bots_pend_ms < 3000:
		return
	var s: Dictionary = bots.snapshot(_anims, _shots, _olhos())
	s["h"] = me
	s["ep"] = epoch
	var zr := _zona_rodada()
	var zn = bots.zone
	if zr >= 0 and zn != null and is_instance_valid(zn) and (zn as Node).is_processing():
		s["zt"] = snappedf(float(zn.t), 0.01)          # relógio da zona: os outros seguem este (_zona_acerta)
		if zr > 0:
			s["zr"] = zr
	_bots_pend = 1
	_bots_pend_ms = Time.get_ticks_msec()
	_pub_assinado(room + "b", s, false, 1)             # só quem roda os bots assina o pacote deles
	_shots.clear()

## onde estão os jogadores de verdade que veem os bots que eu rodo (bots.snapshot manda mais vezes os de perto deles);
## eu também, quando algum parceiro morreu (ele pode estar me assistindo)
func _olhos() -> Array:
	var out: Array = []
	var assiste := false
	for dd in [peers, get("foes")]:
		if dd is Dictionary:
			for pid in dd:
				var e = (dd as Dictionary)[pid]
				if e is Dictionary and e.get("tpos") is Vector3:
					out.append(e.tpos)
					if bool(e.get("dead", false)):
						assiste = true
	if assiste and player:
		out.append(player.global_position)
	return out

## relógio da zona: todos seguem o de quem roda os bots ("zt" no pacote deles, com a idade do pacote somada; zone.gd
## acerta). Antes cada celular contava o seu, e a zona e a zona vermelha (que sai do mesmo relógio, bombardeio.gd)
## apareciam e fechavam em horas diferentes para cada um. -1: agora não vale (Contra Squad fora da luta)
func _zona_rodada() -> int:
	return 0

func _zona_acerta(d: Dictionary) -> void:
	var zt := _num(d.get("zt"), -1.0)
	if zt < 0.0 or zt > 7200.0 or int(_num(d.get("zr"), 0.0)) != _zona_rodada():
		return
	var zn = bots.zone
	if zn == null or not is_instance_valid(zn) or not (zn as Node).is_processing() or not zn.has_method("acerta"):
		return
	zn.acerta(zt + float(_bt.get("dr_av", 0.0)))

## ordem da equipe (o dono primeiro)
func _rank(id: String) -> int:
	var i := members.find(id)
	return i if i >= 0 else 999

## ainda está na partida (manda o próprio estado, vivo ou não)
func _present(id: String) -> bool:
	if id == me:
		return true
	if _gone.has(id) or not peers.has(id):
		return false
	return Time.get_ticks_msec() - int(peers[id].last) < 3500

## parceiro ainda jogando (de pé ou caído), para quem foi eliminado e acompanha a equipe. Ficar uns segundos sem
## notícia dele (internet ruim dele ou minha, celular com a tela apagada) NÃO tira a equipe da partida: só conta como
## fora quem morreu, saiu (tchau/banido) ou sumiu há mais de 45 s. Antes era 3,5 s: um soluço da internet mandava
## quem estava morto para a tela final com a equipe ainda viva
func parceiro_na_partida(id: String) -> bool:
	if id == me or _gone.has(id) or not peers.has(id):
		return false
	var e: Dictionary = peers[id]
	if bool(e.dead) and not bool(e.get("sumiu", false)):
		return false
	return Time.get_ticks_msec() - int(e.last) < 45000

## quem roda os bots sumiu: o primeiro da equipe que ainda está aqui assume (todos chegam na mesma conta)
func _elect() -> void:
	if is_host or (em_volta and not _vb_ok):
		return                                      # voltando: não assume os bots antes de saber como a partida está
	if _acabou():
		return
	if _dono_vivo():
		return
	if not _minha_rede_ok():
		return
	var order := members.duplicate()
	for id in peers:
		if not order.has(id):
			order.append(id)
	for id in order:
		if String(id) == host:
			continue
		if _present(String(id)):
			if String(id) == me:
				_take_over()
			return

## a minha partida já acabou (tela do fim): não assume os bots de quem saiu. Se assumisse, os bots daqui (que só
## copiavam o dono) viravam os "certos": o ranking da tela do fim trocava os números deles (abates e dano zerados) e
## o resultado guardado no servidor também
func _acabou() -> bool:
	var m = get_parent()
	return m != null and bool(m.get("ended"))

func _take_over() -> void:
	if vigia and host != me:
		vigia._host_ant = host                      # avisos atrasados de quem rodava antes ainda valem um tempo
		vigia._host_ant_ms = vigia._ms()
	is_host = true
	host = me
	epoch += 1
	bots.take_over()
	_bot_t = 0.0
	_publish_bots()

func _step_down() -> void:
	is_host = false
	bots.give_up()

# ---------------- volta para a partida (partida_viva.gd) ----------------
## quem entrou de novo numa partida que fechou no meio pede o estado dela ("vq"); quem roda os bots responde em pedaços
## ("vsy"): o loot do mapa que ainda está no chão (1 bit por item), o que foi largado depois, as caixas e os veículos.
## O pacote é de um instante antes: o que chegar ao vivo depois do pedido (loot pego/largado, caixa nova/sumiu) vale mais.
## novo = o jogo abriu de novo (não roda os bots até chegar o pacote deles); false = a partida guardada na memória voltou
## (main.gd unpark): só acerta o loot, as caixas e os veículos.
func volta(novo := true) -> void:
	if novo:
		em_volta = true
		_vb_ok = false
		is_host = false
		bots.puppet = true
		_host_seen = Time.get_ticks_msec() + 20000      # 20 s para alguém da partida responder
	_vq = true
	_vq_t = 0.0
	_vq_n = 0
	_vq_sid = ""                                    # volta nova: pedido novo
	_vq_parts.clear()
	for k in _vq_live:
		(_vq_live[k] as Dictionary).clear()

## os pedaços da resposta de quem voltou saem um por vez, quando a fila de avisos esvaziou (a posição e os bots vão
## antes; no máximo 1,5 s entre pedaços): antes ia um por quadro e a resposta inteira (até ~16 KB) segurava a conexão
## de quem roda a partida por 5-25 s — os parceiros o viam parado, depois offline e morto
var _v_ult_ms := 0
var _v_resp := {}        # quem voltou -> [pedido, quando respondi]: o mesmo pedido de novo em menos de 10 s não refaz
var _vq_dono := ""       # quem rodava a partida quando fiz o pedido (outro dono = pedido novo)
func _volta_tick(dt: float) -> void:
	if not _v_out.is_empty():
		var agora := Time.get_ticks_msec()
		if mq == null or not mq.na_fila(room + "e") or agora - _v_ult_ms > 1500:
			_v_ult_ms = agora
			_ev(_v_out.pop_front())
	if em_volta and not _vb_ok and Time.get_ticks_msec() > _host_seen:
		em_volta = false
		_vq = false
		if main and main.has_method("volta_acabou"):
			main.volta_acabou()                     # ninguém mais roda a partida: ela acabou
		return
	if not _vq:
		return
	_vq_t -= dt
	if _vq_t > 0.0:
		return
	_vq_n += 1
	if _vq_n > 6:
		_vq = false                                 # ninguém respondeu o pedido (versão antiga): segue com os bots e os parceiros
		return
	_vq_t = 4.0 + 2.0 * float(_vq_n - 1)          # 4, 6, 8... s: a resposta em pedaços leva tempo para sair
	if _vq_sid == "" or _vq_dono != host:
		_vq_sid = "%d%d" % [_vq_n, Time.get_ticks_msec() % 1000000]
		_vq_parts.clear()                           # (o mesmo dono: o mesmo pedido, e o que já chegou vale)
		_vq_dono = host
	_ev({"k": "vq", "sid": _vq_sid})

## quem roda os bots: monta a resposta para quem voltou (pedaços de até ~12 KB)
func _v_responde(to: String, sid: String) -> void:
	if to == "" or sid == "":
		return
	for q in _v_out:
		if String(q.get("to", "")) == to and String(q.get("sid", "")) == sid:
			return                                  # o mesmo pedido chegou duas vezes
	var ja = _v_resp.get(to)
	if ja is Array and String(ja[0]) == sid and Time.get_ticks_msec() - int(ja[1]) < 10000:
		return                                      # já respondi há pouco (os pedaços ainda estão chegando)
	_v_resp[to] = [sid, Time.get_ticks_msec()]
	var parts: Array = []
	var L: Dictionary = loot.net_snapshot(seed_n)
	parts.append({"lb": int(L.base), "bits": String(L.bits)})
	var soltos: Array = L.soltos
	for i in range(0, soltos.size(), 25):
		parts.append({"ls": soltos.slice(i, i + 25)})      # (~3 KB por pedaço: nenhum espera o balde cheio)
	var bx = get_parent().get("boxes")
	if bx and bx.has_method("net_snapshot"):
		var bl: Array = bx.net_snapshot()
		for i in range(0, bl.size(), 10):
			parts.append({"bx": bl.slice(i, i + 10)})
		parts.append({"bxok": 1})                   # a lista das caixas está completa (pode ser vazia)
	var V = get_parent().get("vehicles")
	if V and V.has_method("net_snapshot"):
		parts.append({"vh": V.net_snapshot()})
	var cq = get_parent().get("cactos")
	if cq and is_instance_valid(cq) and int(cq.get("broken_n")) > 0:
		parts.append({"cq": cq.net_snapshot()})     # cactos quebrados (1 bit por cacto)
	for i in parts.size():
		var p: Dictionary = parts[i]
		p["k"] = "vsy"
		p["to"] = to
		p["sid"] = sid
		p["i"] = i
		p["n"] = parts.size()
		_v_out.append(p)

## chegaram todos os pedaços: acerta o loot, as caixas e os veículos daqui
func _v_aplica() -> void:
	_vq = false
	var bits := ""
	var base := -1
	var soltos: Array = []
	var caixas: Array = []
	var cx_ok := false
	var vh = null
	var cqb = null
	for i in _vq_parts:
		var p: Dictionary = _vq_parts[i]
		if p.get("bits") is String:
			bits = String(p.bits)
			base = int(p.get("lb", -1))
		if p.get("ls") is Array:
			soltos.append_array(p.ls)
		if p.get("bx") is Array:
			caixas.append_array(p.bx)
		if p.has("bxok"):
			cx_ok = true
		if p.get("vh") is Array:
			vh = p.vh
		if p.get("cq") is String:
			cqb = p.cq
	_vq_parts.clear()
	if base == seed_n and bits != "" and loot.has_method("net_restore"):
		loot.net_restore(base, bits, soltos, _vq_live.drop, _vq_live.lt)
	var bx = get_parent().get("boxes")
	if bx and cx_ok and bx.has_method("net_restore"):
		bx.net_restore(caixas, _vq_live.box, _vq_live.bx)
	var V = get_parent().get("vehicles")
	if V and vh is Array and V.has_method("net_restore"):
		V.net_restore(vh)
	var cq = get_parent().get("cactos")
	if cq and is_instance_valid(cq) and cqb is String:
		cq.net_restore(cqb)
	print("VOLTA sincronizou: loot base=%d soltos=%d caixas=%d veiculos=%d" % [base, soltos.size(), caixas.size(), (vh as Array).size() if vh is Array else -1])
