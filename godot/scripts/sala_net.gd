## SALA PERSONALIZADA — a rede (Cartão Criar Sala): o dono cria a sala; os outros entram pela lista SALAS ou pelo
## código (a privada pede a senha). Tudo pelo MQTT (scripts/mqtt.gd: QoS 0, JSON), sem servidor próprio:
##  - o DONO manda na sala: guarda o estado (lados, prontos, microfones) e manda para todos a cada 1 s e logo que
##    muda; os membros só PEDEM (entrar, trocar de lado, pronto, microfone, vivo, sair) e o dono decide (duas
##    pessoas atrás da mesma vaga: fica com ela quem chegou primeiro no dono);
##  - a sala aparece na lista por um anúncio RETIDO do dono a cada 3 s, com a hora: quem lista ignora anúncio
##    velho (sala que caiu sem apagar). Ao fechar, o dono apaga o anúncio; se a conexão dele cair, o "último aviso"
##    do servidor apaga;
##  - mensagem perdida (QoS 0): o estado se repete a cada 1 s, o pedido de entrar se repete até a resposta e
##    trocar/pronto/microfone se repetem (por pouco tempo) até o estado mostrar;
##  - quem fica 8 s sem mandar nada sai da sala; o membro que fica 8 s sem estado do dono dá a sala por fechada
##    (e quem o dono tirou por engano pede para voltar sozinho, sem a tela perceber);
##  - o começo vai RETIDO (quem conecta ou assina de novo ainda recebe), de novo a cada 0,5 s por INI_MS e também
##    dentro do estado; cada um usa só o primeiro, já limpo (o mesmo dicionário em todos os aparelhos). Antes ia só 3
##    vezes em 0,8 s e o dono saía para a partida em 2 s: o membro que travou 1,5 s perdia tudo, via "O dono fechou a
##    sala" e o dono ficava em "Aguardando jogadores 1/2". No fim das repetições o retido é apagado (e o dono apaga
##    também ao criar a sala: um começo velho com o mesmo código nunca começa outra sala).
## Tópicos: dz3d/g1/salas/b<build>/lista/<id> e .../r/<id>/ est | pede/<pid> | resp/<pid> | ini | voz/<pid>.
## Tudo que chega da rede é conferido (tipo, tamanho, letras): mensagem estragada é ignorada, nunca derruba o jogo.
## Sem dado pessoal: ID do jogo, nome do jogo, foto, nível e microfone ligado.
extends Node

const MQTT := preload("res://scripts/mqtt.gd")
const LG := preload("res://scripts/lang.gd")
const PF := preload("res://scripts/mapa_perfil.gd")    # o mapa da sala: o próprio do Contra Squad ou as Arenas da Ilha
const LETRAS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"   # código da sala: sem 0 O 1 I (não confunde ao digitar)
const MODOS := {"1v1": 1, "2v2": 2, "4v4": 4}         # vagas por lado
const NOME_MIN := 3
const NOME_MAX := 20
const JOG_MAX := 16             # nome de jogador (o jogo usa até 14)
const VELHO := 12               # s: anúncio mais velho que isso não aparece na lista
const SUMIU := 8000             # ms sem notícia: o dono tira o membro / o membro dá a sala por fechada
const ENTRAR_MAX := 7.0         # s (conectado) esperando o dono aceitar o pedido de entrar
const SEM_REDE_MAX := 10.0      # s sem conseguir conectar para entrar
const PEND_MS := 4000           # trocar/pronto/microfone: repete por até 4 s enquanto o estado não mostra
const INI_MS := 10000           # dono: o começo se repete por 10 s (a cada INI_DT s) e fica retido até o fim disso
const INI_DT := 0.5
const MOTIVOS := ["senha", "cheia", "jogo", "expulso", "fechada"]

signal mudou                             # estado da sala mudou (redesenhar)
signal entrou(ok: bool, motivo: String)  # motivo: "senha" | "cheia" | "jogo" | "expulso" | "fechada" | "sem_rede"
signal fechou(motivo: String)            # "dono_saiu" | "expulso" | "fechada" | "sem_rede"
signal comecou(info: Dictionary)
signal lista_mudou                       # salas (modo lista) mudaram

var eu := ""                    # meu ID (Game.profile.id)
var dono := false
var sala := {}                  # estado da sala (vazio fora de sala)
var salas := {}                 # modo lista: id -> anúncio (só os vivos)
var perda := 0.0                # (teste) fração das mensagens recebidas jogada fora: rede ruim

var mq: MQTT = null             # fica na raiz da árvore: o último recado sai mesmo quando a tela some com esta sala
var _id := ""                   # sala em que estou (ou que estou tentando entrar)
var _P := ""                    # prefixo dos tópicos da sala
var _hash := ""                 # dono: hash da senha ("" na pública) / membro: o hash que mando
var _fase := ""                 # membro: "" | "entrando" | "dentro" | "reentrando" (o dono me tirou: peço de volta)
var _aceito := false            # o dono já respondeu "ok": paro de repetir o pedido de entrar
var _espera_s := 0.0            # tempo conectado esperando a resposta de entrar
var _visto_fora := ""           # entrando: o que o último estado mostrou ("" nada, "jogo", "cheia", "vaga")
var _sem_rede_s := 0.0          # tempo sem conexão tentando entrar
var _entrar_t := 0.0            # próximo pedido de entrar
var _dono_id := ""              # quem manda na sala (estado de outro ID nesse tópico é ignorado)
var _seq := -1                  # último estado usado (fora de ordem: ignora)
var _visto_ms := 0              # último estado do dono
var _fora_n := 0                # estados seguidos sem mim (dentro da sala)
var _vivo_t := 0.0
var _pend := {}                 # "lado"/"pronto"/"mic" -> {d, ate, prox}: pedido repetido até o estado mostrar
var _meu_mic := false
var _ultimo := {}               # dono: pid -> ms da última mensagem do membro
var _expulsos := {}             # dono: quem foi expulso não entra de novo nesta sala
var _est_t := 0.0
var _anun_t := 0.0
var _ini := {}                  # dono: o começo mandado (vai também dentro do estado)
var _ini_ms := 0
var _ini_ate := 0               # ms até o fim das repetições do começo (o MQTT não pode fechar antes)
var _comecou_ja := false
var _reassinou := false         # membro: já assinou o começo de novo nesta falta de estado do dono
var _listando := false
var _lista_ts := {}             # id -> maior "ts" já visto (anúncio retido velho que volta não revive)
var _lista_ms := {}             # id -> ms (relógio local) da última notícia fresca
var _lista_t := 0.0
var _mudou_pend := false
var _lista_pend := false

func _ready() -> void:
	if eu == "":
		eu = _meu_id()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_fim()

# ---------------- API ----------------

## vira dono de uma sala nova (sai de outra sala antes). Nome limpo e limitado; senha vazia = pública. mapa: o próprio
## do Contra Squad (vazio ou qualquer outro nome) ou as Arenas da Ilha; vai no estado, no anúncio e no começo
func criar(nome: String, modo: String, senha: String, mapa := "") -> void:
	_sai_quieto()
	eu = _meu_id()
	dono = true
	_fase = ""
	_id = codigo()
	_P = _R() + "r/" + _id + "/"
	if not MODOS.has(modo):
		modo = "2v2"
	var nm := limpa_nome(nome, NOME_MAX)
	if nm.length() < NOME_MIN:
		nm = limpa_nome(Game.t("Sala") + " " + _id, NOME_MAX)
	_hash = hash_senha(_id, senha.strip_edges())
	var v: int = MODOS[modo]
	var l0 := []
	var l1 := []
	for i in v:
		l0.append("")
		l1.append("")
	l0[0] = eu
	sala = {"id": _id, "nome": nm, "modo": modo, "map": _mapa_ok(mapa), "priv": _hash != "", "dono": eu, "st": "espera",
		"lados": [l0, l1], "j": {eu: _eu_j(true)}, "seq": 1, "b": _build()}
	_ultimo.clear()
	_expulsos.clear()
	_ini = {}
	_ini_ms = 0
	_comecou_ja = false
	_est_t = 0.0
	_anun_t = 0.0
	LG.nome(nm)
	_novo_mq(_R() + "lista/" + _id)          # conexão caiu sem fechar: o servidor apaga o anúncio
	_emite_mudou()

## pede para entrar (resultado no sinal entrou). O código aceita minúsculas e espaços
func entrar(id: String, senha: String) -> void:
	id = id.strip_edges().to_upper().replace(" ", "").replace("-", "")
	_sai_quieto()
	eu = _meu_id()
	dono = false
	if not _codigo_ok(id):
		call_deferred("emit_signal", "entrou", false, "fechada")
		return
	_id = id
	_P = _R() + "r/" + _id + "/"
	_hash = hash_senha(_id, senha.strip_edges())
	_meu_mic = false
	_comeca_pedido("entrando")
	if mq == null or not is_instance_valid(mq):
		_novo_mq("")
	else:
		_assina_sala()

## modo lista: anúncios das salas vivas em `salas` (sinal lista_mudou)
func ouvir_lista() -> void:
	if eu == "":
		eu = _meu_id()
	if _listando:
		return
	_listando = true
	if mq == null or not is_instance_valid(mq):
		_novo_mq("")
	elif mq.connected:
		mq.subscribe(_R() + "lista/+")

func parar_lista() -> void:
	if not _listando:
		return
	_listando = false
	if mq != null and is_instance_valid(mq) and mq.connected:
		mq.unsubscribe(_R() + "lista/+")
	salas.clear()
	_lista_ts.clear()
	_lista_ms.clear()
	if _id == "":
		_solta_mq()

## troca de equipe (vaga -1 = a primeira livre). Trocou de equipe: PRONTO volta a falso
func trocar(lado: int, vaga := -1) -> void:
	if lado != 0 and lado != 1:
		return
	if dono:
		if String(sala.get("st", "")) == "espera":
			_mover(eu, lado, vaga)
		return
	if _fase != "dentro" or (lado == meu_lado() and vaga < 0):
		return
	_pede_pend("lado", {"k": "lado", "l": lado, "v": vaga})

func pronto(v: bool) -> void:
	if dono or _fase != "dentro":
		return                                   # o dono está sempre pronto
	_pede_pend("pronto", {"k": "pronto", "v": v})

## microfone ligado (só para mostrar o ícone na sala)
func mic(v: bool) -> void:
	_meu_mic = v
	if dono:
		var e = _j().get(eu)
		if e is Dictionary and _sim(e.get("mic")) != v:
			e["mic"] = v
			_muda()
		return
	if _fase == "dentro":
		_pede_pend("mic", {"k": "mic", "v": v})

## dono: começa a partida. "" = começou; senão "nao_dono" | "lado_vazio" | "faltam_prontos" | "sem_rede"
func iniciar() -> String:
	if not dono or _id == "":
		return "nao_dono"
	var st := String(sala.get("st", ""))
	if st == "jogo":
		return ""                                # já começou (toque duplo): não manda outro começo
	if st != "espera":
		return "nao_dono"
	if _conta(0) == 0 or _conta(1) == 0:
		return "lado_vazio"
	if not todos_prontos():
		return "faltam_prontos"
	if mq == null or not is_instance_valid(mq) or not mq.connected:
		return "sem_rede"                        # ninguém receberia o começo
	var m := []
	var side := {}
	var L: Array = sala["lados"]
	for lado in 2:
		for p in L[lado]:
			var pid := _txt(p)
			if pid != "":
				m.append(pid)
				side[pid] = lado
	var modo := String(sala["modo"])
	_ini = {"host": eu, "m": m, "side": side, "seed": randi() % 1000000, "t0": _unix() + 3, "tab": "sq",
		"team": modo, "map": _mapa_ok(sala.get("map")), "fill": false, "b": _build(),
		"sala": {"id": _id, "nome": String(sala["nome"]), "modo": modo}}
	sala["st"] = "jogo"
	_ini_ms = Time.get_ticks_msec()
	_ini_ate = _ini_ms + INI_MS
	_muda(true)                                  # o estado já leva o começo (quem perder as cópias pega nele)
	var t := _P + "ini"
	mq.publish(t, _ini, true)                    # retido: quem conectar (ou assinar) de novo ainda recebe
	var tr := Engine.get_main_loop() as SceneTree
	if tr != null:
		# as repetições ficam com o MQTT (que vive na raiz e só fecha em _ini_ate): saem mesmo depois que a tela fecha
		# esta sala e o dono vai para a partida. No fim, o retido é apagado
		var n := int(float(INI_MS) / 1000.0 / INI_DT)
		for i in range(1, n):
			tr.create_timer(INI_DT * float(i)).timeout.connect(mq.publish.bind(t, _ini, false))
		tr.create_timer(float(INI_MS) / 1000.0 - 0.1).timeout.connect(mq.publish.bind(t, {}, true))
	return ""

## dono: tira o jogador da sala (ele não entra de novo nesta sala)
func expulsar(pid: String) -> void:
	if not dono or pid == eu or lado_de(pid) < 0 or String(sala.get("st", "")) != "espera":
		return
	_expulsos[pid] = true
	_tira(pid)
	_responde(pid, {"ok": false, "m": "expulso"})

## dono: fecha a sala (st "fechada", apaga o anúncio); membro: avisa que saiu. Não emite sinal
func sair() -> void:
	_sai_quieto()

func todos_prontos() -> bool:
	var j := _j()
	var dn := String(sala.get("dono", ""))
	var n := 0
	for f in _lados():
		if not (f is Array):
			continue
		for p in f:
			var pid := _txt(p)
			if pid == "":
				continue
			n += 1
			var e = j.get(pid)
			if pid != dn and not (e is Dictionary and _sim(e.get("pr"))):
				return false
	return n > 0

func meu_lado() -> int:
	return lado_de(eu)

## lado do jogador: 0 VERMELHA, 1 AMARELA, -1 fora da sala
func lado_de(pid: String) -> int:
	if pid == "":
		return -1
	var L := _lados()
	for i in mini(2, L.size()):
		var f = L[i]
		if f is Array and (f as Array).has(pid):
			return i
	return -1

## vagas por lado (1, 2 ou 4; 1 fora de sala)
func vagas() -> int:
	return int(MODOS.get(_txt(sala.get("modo", "")), 1))

## prefixo dos tópicos da sala (voz.gd: prefixo() + "voz/<pid>"); "" fora de sala
func prefixo() -> String:
	return _P

static func codigo() -> String:
	var s := ""
	for i in 6:
		s += LETRAS[randi() % LETRAS.length()]
	return s

static func hash_senha(id: String, senha: String) -> String:
	if senha == "":
		return ""
	return (id + ":" + senha).sha256_text()

## nome que vem do teclado ou da rede: só letras, números e pontuação das línguas do jogo (latim, grego,
## cirílico, vietnamita). Sem controles, caracteres invisíveis ou de direção, emoji (a fonte não tem), acentos
## soltos empilhados ("zalgo") e colchetes (BBCode); espaços juntos viram um; no máximo n letras
static func limpa_nome(s: String, n: int) -> String:
	var out := ""
	var esp := false
	for i in s.length():
		var c := s.unicode_at(i)
		if c == 32 or c == 9 or c == 10 or c == 13 or c == 0xA0 or c == 0x1680 or (c >= 0x2000 and c <= 0x200A) \
				or c == 0x202F or c == 0x205F or c == 0x3000:
			esp = out != ""
			continue
		if not _letra_ok(c):
			continue
		if esp:
			out += " "
			esp = false
		out += String.chr(c)
	if out.length() > n:
		out = out.substr(0, n).strip_edges()
	return out

static func _letra_ok(c: int) -> bool:
	if c < 32 or c == 127 or c == 91 or c == 93:          # controles e [ ] (BBCode)
		return false
	if c < 127:
		return true
	if c >= 0xA1 and c <= 0x24F:
		return c != 0xAD                                   # latim (ç, ñ, ğ, ı...); 0xAD: hífen invisível
	if c >= 0x370 and c <= 0x3FF:
		return true                                        # grego
	if c >= 0x400 and c <= 0x4FF:
		return c < 0x483 or c > 0x489                      # cirílico (sem os sinais que se combinam)
	if c >= 0x1E00 and c <= 0x1EFF:
		return true                                        # vietnamita
	if c >= 0x2010 and c <= 0x2027:
		return true                                        # travessões, aspas, reticências
	return c >= 0x20A0 and c <= 0x20BF                     # moedas

# ---------------- conexão ----------------

static func _R() -> String:
	return "dz3d/g1/salas/b%d/" % _build()

static func _build() -> int:
	return _num(Game.version.get("build", 0))

static func _unix() -> int:
	return int(Time.get_unix_time_from_system())

static func _meu_id() -> String:
	var id := _txt(Game.profile.get("id", ""))
	if not _id_ok(id):
		id = "DZ-" + codigo()                    # perfil sem ID (não acontece no jogo): um de passagem
	return id

## MQTT novo (o antigo fecha sozinho depois de mandar o que falta). aviso: tópico do "último aviso" (vazio, retido)
func _novo_mq(aviso: String) -> void:
	_solta_mq()
	var m: MQTT = MQTT.new()
	m.name = "SalaMQ"
	if aviso != "":
		m.will_topic = aviso
		m.will_msg = ""
	m.on_message = _rx
	m.on_connected = _ao_conectar
	mq = m
	var tr := Engine.get_main_loop() as SceneTree
	if tr != null:
		tr.root.add_child.call_deferred(m)
	m.start("dzsa_" + eu + "_" + str(randi() % 100000))

## solta o MQTT: ainda manda o que está na fila (e as repetições marcadas) e depois desliga e some
func _solta_mq(atraso := 0.6) -> void:
	var m := mq
	mq = null
	if m == null or not is_instance_valid(m):
		return
	m.on_message = Callable()
	m.on_connected = Callable()
	var tr := Engine.get_main_loop() as SceneTree
	if tr == null:
		m.queue_free()
		return
	tr.create_timer(atraso).timeout.connect(m.encerrar)
	tr.create_timer(atraso + 1.0).timeout.connect(m.queue_free)

func _ao_conectar() -> void:
	if mq == null or not is_instance_valid(mq):
		return
	if _listando:
		mq.subscribe(_R() + "lista/+")
	if _id != "":
		if dono and _ini_ms == 0 and String(sala.get("st", "")) == "espera":
			mq.publish(_P + "ini", {}, true)     # começo retido velho com este código (sala antiga que caiu): apaga
		_assina_sala()
		if dono:
			_manda_estado()
			_anuncia()

func _assina_sala() -> void:
	if mq == null or not is_instance_valid(mq) or not mq.connected or _P == "":
		return
	mq.subscribe(_P + "ini")
	if dono:
		mq.subscribe(_P + "pede/+")
	else:
		mq.subscribe(_P + "est")
		mq.subscribe(_P + "resp/" + eu)

## sai da sala sem sinal para a tela (dono fecha; membro avisa)
func _sai_quieto() -> void:
	if _id == "":
		return
	if dono:
		_fecha_dono()
	elif _fase != "":
		_pede({"k": "sair"})
	_sai_local()

## esquece a sala (sem mandar nada)
func _sai_local() -> void:
	if mq != null and is_instance_valid(mq) and mq.connected and _P != "":
		mq.unsubscribe(_P + "ini")
		if dono:
			mq.unsubscribe(_P + "pede/+")
		else:
			mq.unsubscribe(_P + "est")
			mq.unsubscribe(_P + "resp/" + eu)
	_id = ""
	_P = ""
	_hash = ""
	sala = {}
	dono = false
	_fase = ""
	_pend.clear()
	_ultimo.clear()
	_expulsos.clear()
	_ini = {}
	_ini_ms = 0
	_comecou_ja = false
	_dono_id = ""
	_seq = -1
	if not _listando:
		_solta_mq(_resta_ini())

## a tela sumiu com esta sala: fecha/avisa e solta o MQTT (que ainda manda as últimas mensagens)
func _fim() -> void:
	if _id != "":
		if dono:
			if String(sala.get("st", "")) == "jogo":
				_apaga_anuncio()                 # a partida começou: só sai da lista
			else:
				_fecha_dono()
		elif _fase != "":
			_pede({"k": "sair"})
	_solta_mq(_resta_ini())

func _resta_ini() -> float:
	return maxf(0.6, float(_ini_ate - Time.get_ticks_msec()) / 1000.0 + 0.3)

# ---------------- receber ----------------

func _rx(topic: String, d: Dictionary) -> void:
	if perda > 0.0 and randf() < perda:
		return
	var R := _R()
	if not topic.begins_with(R):
		return
	if _listando and topic.begins_with(R + "lista/"):
		_anuncio(topic.substr(R.length() + 6), d)
		return
	if _P == "" or not topic.begins_with(_P):
		return
	var s := topic.substr(_P.length())
	if dono:
		if s.begins_with("pede/"):
			_pedido(s.substr(5), d)
		elif s == "ini":
			_comeca(d)
	elif _fase != "":
		if s == "est":
			_estado(d)
		elif s == "resp/" + eu:
			_resposta(d)
		elif s == "ini" and _fase == "dentro":
			_comeca(d)

# ---------------- lista ----------------

func _anuncio(id: String, d: Dictionary) -> void:
	if not _codigo_ok(id):
		return
	if d.is_empty():                             # o dono fechou a sala (ou o servidor apagou: caiu)
		_lista_ms.erase(id)
		if salas.erase(id):
			_emite_lista()
		return
	var a := _limpa_anuncio(id, d)
	if a.is_empty():
		return
	var ts: int = a["ts"]
	var agora := _unix()
	var ms := Time.get_ticks_msec()
	var antes := int(_lista_ts.get(id, -1))
	var desde := -1
	if antes >= 0 and ts > antes:
		desde = ms                               # anúncio novo: o dono está mandando agora (vale com relógio torto)
	elif absi(agora - ts) <= VELHO:
		desde = ms - clampi(agora - ts, 0, VELHO) * 1000     # primeiro que vejo: vale pela hora dele
	_lista_ts[id] = maxi(ts, antes)
	if desde < 0:
		return                                   # velho (sala que caiu sem apagar o anúncio)
	_lista_ms[id] = maxi(desde, int(_lista_ms.get(id, 0)))
	var velho = salas.get(id)
	salas[id] = a
	LG.nome(String(a["nome"]))
	LG.nome(String(a["dono_n"]))
	if not (velho is Dictionary) or _sem_ts(velho) != _sem_ts(a):
		_emite_lista()

static func _sem_ts(a: Dictionary) -> String:
	var c := a.duplicate()
	c.erase("ts")
	return JSON.stringify(c)

static func _limpa_anuncio(id: String, d: Dictionary) -> Dictionary:
	if _txt(d.get("id")) != id:
		return {}
	var modo := _txt(d.get("modo"))
	var st := _txt(d.get("st"))
	if not MODOS.has(modo) or (st != "espera" and st != "jogo"):
		return {}
	var mx: int = 2 * int(MODOS[modo])
	var nome := limpa_nome(_txt(d.get("nome")), NOME_MAX)
	var dn := limpa_nome(_txt(d.get("dono_n")), JOG_MAX)
	return {"id": id, "nome": nome if nome != "" else id, "modo": modo, "map": _mapa_ok(d.get("map")),
		"priv": _sim(d.get("priv")), "n": clampi(_num(d.get("n"), 1), 0, mx), "max": mx,
		"dono_n": dn if dn != "" else "Jogador", "st": st, "ts": _num(d.get("ts")), "b": _num(d.get("b"))}

# ---------------- dono ----------------

func _pedido(pid: String, d: Dictionary) -> void:
	if not _id_ok(pid) or pid == eu:
		return
	var k := _txt(d.get("k"))
	var dentro := lado_de(pid) >= 0
	var espera := String(sala.get("st", "")) == "espera"
	if dentro:
		_ultimo[pid] = Time.get_ticks_msec()
	match k:
		"entrar":
			_pedido_entrar(pid, d, dentro)
		"lado":
			if dentro and espera:
				_mover(pid, _num(d.get("l"), -1), _num(d.get("v"), -1))
		"pronto":
			var e = _j().get(pid)
			var v := _sim(d.get("v"))
			if dentro and espera and e is Dictionary and _sim(e.get("pr")) != v:
				e["pr"] = v
				_muda()
		"mic":
			var e = _j().get(pid)
			var v := _sim(d.get("v"))
			if dentro and e is Dictionary and _sim(e.get("mic")) != v:
				e["mic"] = v
				_muda()
		"sair":
			if dentro and espera:
				_tira(pid)

func _pedido_entrar(pid: String, d: Dictionary, dentro: bool) -> void:
	var st := String(sala.get("st", ""))
	if _expulsos.has(pid):
		_responde(pid, {"ok": false, "m": "expulso"})
		return
	if dentro and st != "fechada":
		# pedido repetido (a resposta se perdeu) ou o jogo dele fechou e abriu: continua dentro (em jogo, o estado
		# leva o começo e ele vai para a mesma partida)
		_responde(pid, {"ok": true})
		return
	if st != "espera":
		_responde(pid, {"ok": false, "m": "jogo" if st == "jogo" else "fechada"})
		return
	if _hash != "" and _txt(d.get("h")) != _hash:
		_responde(pid, {"ok": false, "m": "senha"})
		return
	var v := vagas()
	var c0 := _conta(0)
	var c1 := _conta(1)
	if c0 + c1 >= 2 * v:
		_responde(pid, {"ok": false, "m": "cheia"})
		return
	var lado := 0 if c0 <= c1 else 1             # o lado com menos gente (empate: VERMELHA)
	var fila: Array = sala["lados"][lado]
	fila[fila.find("")] = pid
	var n := limpa_nome(_txt(d.get("n")), JOG_MAX)
	if n == "":
		n = "Jogador"
	_j()[pid] = {"n": n, "pic": clampi(_num(d.get("pic")), 0, 7), "pr": false, "mic": false,
		"lv": clampi(_num(d.get("lv"), 1), 1, 9999)}
	LG.nome(n)
	_ultimo[pid] = Time.get_ticks_msec()
	_muda(true)                                  # o estado sai antes da resposta: o membro já chega vendo a sala
	_responde(pid, {"ok": true})

## muda o jogador de lugar (o dono decide: vaga ocupada = a primeira livre do lado; lado cheio = fica onde está)
func _mover(pid: String, lado: int, vaga: int) -> void:
	if lado != 0 and lado != 1:
		return
	var de := lado_de(pid)
	if de < 0:
		return
	var L: Array = sala["lados"]
	var fila: Array = L[lado]
	var alvo := -1
	if vaga >= 0 and vaga < fila.size() and String(fila[vaga]) == "":
		alvo = vaga
	elif de != lado:
		alvo = fila.find("")
	if alvo < 0:
		return
	var origem: Array = L[de]
	origem[origem.find(pid)] = ""
	fila[alvo] = pid
	if de != lado and pid != eu:
		var e = _j().get(pid)
		if e is Dictionary:
			e["pr"] = false                      # trocou de equipe: confirma de novo
	_muda()

func _tira(pid: String) -> void:
	var L := _lados()
	for f in L:
		if f is Array:
			var i: int = (f as Array).find(pid)
			if i >= 0:
				f[i] = ""
	_j().erase(pid)
	_ultimo.erase(pid)
	_muda(true)

func _responde(pid: String, d: Dictionary) -> void:
	if mq != null and is_instance_valid(mq):
		mq.publish(_P + "resp/" + pid, d)

## o estado mudou: número novo, manda já e avisa a tela
func _muda(anuncio := false) -> void:
	sala["seq"] = _num(sala.get("seq")) + 1
	_manda_estado()
	if anuncio:
		_anuncia()
	_emite_mudou()

func _manda_estado() -> void:
	_est_t = 1.0
	if mq == null or not is_instance_valid(mq) or _P == "":
		return
	var e := sala.duplicate(true)
	if not _ini.is_empty() and String(sala.get("st", "")) == "jogo":
		e["ini"] = _ini
	mq.publish(_P + "est", e)

func _anuncia() -> void:
	_anun_t = 3.0
	if not dono or _id == "" or mq == null or not is_instance_valid(mq):
		return
	var e = _j().get(eu)
	var dn := _txt(e.get("n")) if e is Dictionary else "Jogador"
	mq.publish(_R() + "lista/" + _id, {"id": _id, "nome": String(sala.get("nome", "")), "modo": String(sala.get("modo", "")),
		"map": _mapa_ok(sala.get("map")), "priv": _hash != "", "n": _conta(0) + _conta(1), "max": 2 * vagas(),
		"dono_n": dn, "st": String(sala.get("st", "")), "ts": _unix(), "b": _build()}, true)

## dono fecha: estado "fechada" 3 vezes + resposta "fechada" para cada um + anúncio apagado
func _fecha_dono() -> void:
	if not dono or _id == "":
		return
	if String(sala.get("st", "")) != "fechada":
		sala["st"] = "fechada"
		sala["seq"] = _num(sala.get("seq")) + 1
	if mq == null or not is_instance_valid(mq):
		return
	var e := sala.duplicate(true)
	var t := _P + "est"
	mq.publish(t, e)
	for pid in _j().keys():
		if String(pid) != eu:
			mq.publish(_P + "resp/" + String(pid), {"ok": false, "m": "fechada"})
	_apaga_anuncio()
	var tr := Engine.get_main_loop() as SceneTree
	if tr != null:
		tr.create_timer(0.15).timeout.connect(mq.publish.bind(t, e, false))
		tr.create_timer(0.3).timeout.connect(mq.publish.bind(t, e, false))

## tira a sala da lista: apaga o anúncio retido (3 vezes: quem está ouvindo pode perder uma, QoS 0)
func _apaga_anuncio() -> void:
	if _id == "" or mq == null or not is_instance_valid(mq):
		return
	var t := _R() + "lista/" + _id
	mq.publish(t, {}, true)
	var tr := Engine.get_main_loop() as SceneTree
	if tr != null:
		tr.create_timer(0.2).timeout.connect(mq.publish.bind(t, {}, true))
		tr.create_timer(0.4).timeout.connect(mq.publish.bind(t, {}, true))

func _eu_j(pr: bool) -> Dictionary:
	var n := limpa_nome(_txt(Game.profile.get("name", "")), JOG_MAX)
	if n == "":
		n = "Jogador"
	return {"n": n, "pic": clampi(_num(Game.profile.get("pic", 0)), 0, 7), "pr": pr, "mic": _meu_mic,
		"lv": clampi(_num(Game.profile.get("level", 1), 1), 1, 9999)}

# ---------------- membro ----------------

func _comeca_pedido(fase: String) -> void:
	_fase = fase
	_aceito = false
	_visto_fora = ""
	_espera_s = 0.0
	_sem_rede_s = 0.0
	_entrar_t = 0.0
	_reassinou = false
	_pend.clear()
	if fase == "entrando":
		_dono_id = ""
		_seq = -1
		_comecou_ja = false

func _manda_entrar() -> void:
	var e := _eu_j(false)
	_pede({"k": "entrar", "h": _hash, "n": e["n"], "pic": e["pic"], "lv": e["lv"]})

func _pede(d: Dictionary) -> void:
	if mq != null and is_instance_valid(mq) and _P != "":
		mq.publish(_P + "pede/" + eu, d)

## pedido que se repete (até PEND_MS) enquanto o estado do dono não mostra o pedido feito
func _pede_pend(chave: String, d: Dictionary) -> void:
	var agora := Time.get_ticks_msec()
	_pend[chave] = {"d": d, "ate": agora + PEND_MS, "prox": agora + 1000}
	_pede(d)

func _confere_pend() -> void:
	var e = _j().get(eu)
	if not (e is Dictionary):
		return
	if _pend.has("pronto") and _sim(e.get("pr")) == _sim(_pend["pronto"]["d"].get("v")):
		_pend.erase("pronto")
	if _pend.has("mic") and _sim(e.get("mic")) == _sim(_pend["mic"]["d"].get("v")):
		_pend.erase("mic")
	if _pend.has("lado"):
		var l := _num(_pend["lado"]["d"].get("l"), -1)
		var L := _lados()
		# chegou lá, ou o dono deu a vaga para outro (lado cheio): para de pedir
		if meu_lado() == l or l < 0 or l >= L.size() or not (L[l] is Array) or not (L[l] as Array).has(""):
			_pend.erase("lado")

func _estado(d: Dictionary) -> void:
	var s := _limpa_estado(d)
	if s.is_empty():
		return
	var dn := String(s["dono"])
	if _dono_id != "" and dn != _dono_id:
		return                                   # outro publicando no lugar do dono: ignora
	var seq: int = s["seq"]
	_dono_id = dn
	_visto_ms = Time.get_ticks_msec()
	_reassinou = false
	if seq < _seq:
		return                                   # chegou fora de ordem
	_seq = seq
	var st := String(s["st"])
	var estou: bool = (s["j"] as Dictionary).has(eu)
	match _fase:
		"entrando":
			if st == "fechada" or (st == "jogo" and not estou):
				_recusado("fechada" if st == "fechada" else "jogo")
				return
			if not estou:
				# ainda fora: guarda o que viu (se a resposta nunca chegar, o motivo no fim do tempo é este)
				var cheia := true
				for fila in s["lados"]:
					if (fila as Array).has(""):
						cheia = false
				_visto_fora = "cheia" if cheia else "vaga"
				return
			_fase = "dentro"
			_fora_n = 0
			_vivo_t = 2.0
			_aplica(s)
			call_deferred("emit_signal", "entrou", true, "")
		"dentro", "reentrando":
			if st == "fechada":
				_fechou("dono_saiu")
				return
			if estou:
				_fora_n = 0
				if _fase == "reentrando":
					_fase = "dentro"
				_aplica(s)
			elif st == "espera":
				_aplica(s)
				_fora_n += 1
				if _fase == "dentro" and _fora_n >= 2:
					_comeca_pedido("reentrando")     # o dono me tirou (8 s sem notícia minha): peço de volta
			else:
				_fechou("fechada")                   # a partida começou sem mim
				return
	if st == "jogo" and estou and _fase == "dentro":
		var ini = d.get("ini")
		if ini is Dictionary:
			_comeca(ini)

func _aplica(s: Dictionary) -> void:
	var antes := meu_lado()
	var novo := JSON.stringify(s) != JSON.stringify(sala)
	sala = s
	var agora := meu_lado()
	if antes >= 0 and agora >= 0 and antes != agora:
		_pend.erase("pronto")                    # o dono zerou o PRONTO na troca de equipe
	_confere_pend()
	if novo:
		LG.nome(String(s["nome"]))
		var j: Dictionary = s["j"]
		for pid in j:
			LG.nome(String(j[pid]["n"]))
		_emite_mudou()

func _resposta(d: Dictionary) -> void:
	var ok := _sim(d.get("ok"))
	var m := _txt(d.get("m"))
	match _fase:
		"entrando":
			if ok:
				_aceito = true                       # entra de vez quando o estado chegar comigo dentro
			else:
				_recusado(m if m in MOTIVOS else "fechada")
		"reentrando":
			if ok:
				_aceito = true
			else:
				_fechou("expulso" if m == "expulso" else "fechada")
		"dentro":
			if not ok and m == "expulso":
				_fechou("expulso")
			elif not ok and m == "fechada":
				_fechou("dono_saiu")

func _recusado(m: String) -> void:
	_sai_local()
	call_deferred("emit_signal", "entrou", false, m)

func _fechou(m: String) -> void:
	_sai_local()
	call_deferred("emit_signal", "fechou", m)

## começo da partida (dono: o próprio que voltou do servidor; membro: do dono). Só o primeiro vale
func _comeca(d) -> void:
	if _comecou_ja:
		return
	var info := _limpa_ini(d)
	if info.is_empty() or String(info["sala"]["id"]) != _id:
		return
	if dono:
		if String(info["host"]) != eu or _ini_ms == 0:
			return                               # (só o começo que eu mandei nesta sala; um retido velho não vale)
	elif String(info["host"]) != _dono_id or not (info["m"] as Array).has(eu):
		return
	_comecou_ja = true
	if not dono and String(sala.get("st", "")) == "espera":
		sala["st"] = "jogo"
	call_deferred("emit_signal", "comecou", info)

## o começo limpo (números inteiros, só IDs válidos com lado 0/1): o mesmo dicionário no dono e nos membros
static func _limpa_ini(d) -> Dictionary:
	if not (d is Dictionary):
		return {}
	var host := _txt(d.get("host"))
	var m0 = d.get("m")
	var sd0 = d.get("side")
	var sl0 = d.get("sala")
	if not _id_ok(host) or not (m0 is Array) or not (sd0 is Dictionary) or not (sl0 is Dictionary):
		return {}
	var modo := _txt(sl0.get("modo"))
	if not MODOS.has(modo):
		return {}
	var m := []
	var side := {}
	for x in m0:
		var pid := _txt(x)
		if _id_ok(pid) and not side.has(pid) and m.size() < 2 * int(MODOS[modo]):
			var l := _num(sd0.get(pid), -1)
			if l == 0 or l == 1:
				m.append(pid)
				side[pid] = l
	if not side.has(host) or not side.values().has(0) or not side.values().has(1):
		return {}
	var team := _txt(d.get("team"), modo)
	if not MODOS.has(team):
		team = modo
	var nome := limpa_nome(_txt(sl0.get("nome")), NOME_MAX)
	return {"host": host, "m": m, "side": side, "seed": absi(_num(d.get("seed"))) % 1000000, "t0": _num(d.get("t0")),
		"tab": "sq", "team": team, "map": _mapa_ok(d.get("map")), "fill": false, "b": _num(d.get("b")),
		"sala": {"id": _txt(sl0.get("id")), "nome": nome, "modo": modo}}

## estado do dono limpo: lados com vagas certas (IDs válidos, sem repetir), j só de quem está nos lados
func _limpa_estado(d: Dictionary) -> Dictionary:
	if _txt(d.get("id")) != _id:
		return {}
	var modo := _txt(d.get("modo"))
	var st := _txt(d.get("st"))
	var dn := _txt(d.get("dono"))
	var l0 = d.get("lados")
	if not MODOS.has(modo) or not (st in ["espera", "jogo", "fechada"]) or not _id_ok(dn):
		return {}
	if not (l0 is Array) or (l0 as Array).size() != 2:
		return {}
	var v: int = MODOS[modo]
	var lados := []
	var vistos := {}
	for lado in 2:
		var src = l0[lado]
		var fila := []
		for i in v:
			var pid := ""
			if src is Array and i < (src as Array).size():
				pid = _txt(src[i])
			if pid != "" and (not _id_ok(pid) or vistos.has(pid)):
				pid = ""
			if pid != "":
				vistos[pid] = true
			fila.append(pid)
		lados.append(fila)
	var j0 = d.get("j")
	var j := {}
	for pid in vistos:
		var e = j0.get(pid) if j0 is Dictionary else null
		if not (e is Dictionary):
			e = {}
		var n := limpa_nome(_txt(e.get("n")), JOG_MAX)
		j[pid] = {"n": n if n != "" else "Jogador", "pic": clampi(_num(e.get("pic")), 0, 7),
			"pr": pid == dn or _sim(e.get("pr")), "mic": _sim(e.get("mic")), "lv": clampi(_num(e.get("lv"), 1), 1, 9999)}
	var nome := limpa_nome(_txt(d.get("nome")), NOME_MAX)
	return {"id": _id, "nome": nome if nome != "" else _id, "modo": modo, "map": _mapa_ok(d.get("map")),
		"priv": _sim(d.get("priv")), "dono": dn, "st": st, "lados": lados, "j": j, "seq": _num(d.get("seq")),
		"b": _num(d.get("b"))}

# ---------------- todo quadro ----------------

func _process(dt: float) -> void:
	var agora := Time.get_ticks_msec()
	var on := mq != null and is_instance_valid(mq) and mq.connected
	if _listando:
		_lista_t -= dt
		if _lista_t <= 0.0:
			_lista_t = 0.5
			var tirou := false
			for id in salas.keys():
				if agora - int(_lista_ms.get(id, 0)) > VELHO * 1000:
					salas.erase(id)
					tirou = true
			if tirou:
				_emite_lista()
	if _id == "":
		return
	if dono:
		_process_dono(dt, agora, on)
		return
	match _fase:
		"entrando", "reentrando":
			if on:
				_espera_s += dt
				_entrar_t -= dt
				if not _aceito and _entrar_t <= 0.0:
					_entrar_t = 1.0
					_manda_entrar()
			else:
				_sem_rede_s += dt
			if _espera_s > ENTRAR_MAX or _sem_rede_s > SEM_REDE_MAX:
				# sem resposta: sala sumida (nenhum estado), cheia (o estado mostrou) ou a rede perdeu as respostas
				var m := "sem_rede"
				if _espera_s > ENTRAR_MAX:
					m = {"": "fechada", "cheia": "cheia"}.get(_visto_fora, "sem_rede")
				if _fase == "entrando":
					_recusado(m)
				else:
					_fechou(m if m == "sem_rede" else "fechada")
				return
	if _fase == "dentro" or _fase == "reentrando":
		if _fase == "dentro" and on and not _reassinou and agora - _visto_ms > SUMIU - 3000:
			# o dono sumiu: pode ter começado e ido para a partida enquanto a minha internet travava. Assinar de novo
			# faz o servidor mandar outra vez o começo retido (se ainda estiver lá, começo como os outros)
			_reassinou = true
			mq.subscribe(_P + "ini")
		if agora - _visto_ms > SUMIU:
			_fechou("fechada" if on else "sem_rede")
			return
		if _fase == "dentro":
			_vivo_t -= dt
			if _vivo_t <= 0.0:
				_vivo_t = 2.0
				_pede({"k": "vivo"})
			for k in _pend.keys():
				var p: Dictionary = _pend[k]
				if agora > int(p["ate"]):
					_pend.erase(k)
				elif agora >= int(p["prox"]):
					p["prox"] = agora + 1000
					_pede(p["d"])

func _process_dono(dt: float, agora: int, on: bool) -> void:
	_est_t -= dt
	if _est_t <= 0.0:
		_manda_estado()
	_anun_t -= dt
	if _anun_t <= 0.0:
		_anuncia()
	if String(sala.get("st", "")) == "espera":
		if not on:
			for pid in _ultimo.keys():
				_ultimo[pid] = agora             # eu sem rede: ninguém sai por minha causa
		else:
			for pid in _ultimo.keys():
				if agora - int(_ultimo[pid]) > SUMIU:
					_tira(String(pid))           # 8 s sem mandar nada
	# o meu próprio começo não voltou do servidor: começa assim mesmo (o estado continua levando o começo)
	if _ini_ms > 0 and not _comecou_ja and agora - _ini_ms > 2000:
		_comeca(JSON.parse_string(JSON.stringify(_ini)))

# ---------------- ajudas ----------------

func _emite_mudou() -> void:
	if not _mudou_pend:
		_mudou_pend = true
		call_deferred("_solta_mudou")

func _solta_mudou() -> void:
	_mudou_pend = false
	mudou.emit()

func _emite_lista() -> void:
	if not _lista_pend:
		_lista_pend = true
		call_deferred("_solta_lista")

func _solta_lista() -> void:
	_lista_pend = false
	lista_mudou.emit()

func _lados() -> Array:
	var L = sala.get("lados", [])
	return L if L is Array else []

func _j() -> Dictionary:
	var j = sala.get("j", {})
	return j if j is Dictionary else {}

## jogadores no lado
func _conta(lado: int) -> int:
	var L := _lados()
	var n := 0
	if lado < L.size() and L[lado] is Array:
		for p in L[lado]:
			if _txt(p) != "":
				n += 1
	return n

static func _codigo_ok(s: String) -> bool:
	if s.length() != 6:
		return false
	for c in s:
		if not LETRAS.contains(c):
			return false
	return true

## ID de jogador que chegou da rede: 1 a 24 letras/números, - e _
static func _id_ok(s: String) -> bool:
	if s.length() < 1 or s.length() > 24:
		return false
	for i in s.length():
		var c := s.unicode_at(i)
		if not ((c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 45 or c == 95):
			return false
	return true

## mapa da sala (do CRIAR SALA ou da rede): as Arenas da Ilha só com o nome exato; o resto (vazio, mensagem sem o
## campo, lixo) é o mapa próprio do Contra Squad
static func _mapa_ok(m) -> String:
	return PF.ARENAS_ILHA if _txt(m) == PF.ARENAS_ILHA else PF.CS1

## texto que chegou da rede (outro tipo: o padrão; String(número) fecha o jogo de lançamento)
static func _txt(v, padrao := "") -> String:
	if v is String:
		return v
	if v is StringName:
		return String(v)
	return padrao

## número inteiro que chegou da rede (JSON traz float; outro tipo: o padrão)
static func _num(v, padrao := 0) -> int:
	if v is int:
		return v
	if v is float:
		var f: float = v
		if is_nan(f) or is_inf(f):
			return padrao
		return int(clampf(f, -1.0e15, 1.0e15))
	if v is bool:
		return 1 if v else 0
	return padrao

static func _sim(v, padrao := false) -> bool:
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	return padrao
