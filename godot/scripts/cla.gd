## Clã do jogador: guardado na nuvem (Firestore, pelas funções do nó Conta) com avisos ao vivo pelo MQTT.
## Nó /root/Cla, criado na hora por get_or_make() (o jogo não tem autoload). A tela é cla_tela.gd.
## Nuvem (regras no console do Firebase):
##   clas/{cid}          o clã inteiro num documento: nome, chave, tag, emb, cor, desc, aviso, tipo, nmin, lider, t, xp,
##                       xs {w<semana>: pontos}, n (membros), ult, m {uid: membro}, p {uid: pedido}, c {uid: convite}
##   clas/{cid}/chat/{id} mensagens do chat {uid, nome, txt, t, k}  (k: "m" mensagem, "s" aviso do sistema)
##   cla_de/{uid}        em qual clã o jogador está {cid, t} (um clã por jogador)
##   cla_nomes/{chave}   nome único do clã {cid, uid, t}
## Membro: {nome, pid (ID DZ), cg (3 líder, 2 vice-líder, 1 oficial, 0 membro), t, xp (pontos dados ao clã), xw/w (pontos
## da semana w), tx (hora dos últimos pontos), nv (nível da conta), vis (visto), pd (dia da presença)}
extends Node

signal mudou                       # meu clã mudou (entrar, sair, membros, pedidos, ajustes, pontos)
signal chat_novo(msg: Dictionary)  # mensagem nova no chat do meu clã {uid, nome, txt, t, k}
signal convites_mudou              # chegou ou saiu convite para mim

const PRECO := 500                 # Moedas DZ para criar um clã
const NIVEIS := [0, 500, 1500, 3000, 5000, 8000, 12000, 17000, 23000, 30000]   # pontos de cada nível (1 a 10)
const VAGAS := [20, 23, 26, 29, 32, 35, 38, 41, 45, 50]                        # membros por nível
const MAX_VICE := 2
const MAX_OFICIAL := 5
const MAX_PEDIDOS := 30
const MAX_CONVITES := 30
const TIPOS := ["aberto", "pedido", "fechado"]
const NOME_TIPO := {"aberto": "Entrada livre", "pedido": "Com aprovação", "fechado": "Só convite"}
const CARGOS := ["Membro", "Oficial", "Vice-líder", "Líder"]
const PONTOS_PRESENCA := 20        # pontos do clã pela presença do dia
const DINHEIRO_PRESENCA := 100     # dinheiro do jogador pela presença do dia
const TXT_MAX := 160               # mensagem do chat
const DESC_MAX := 120              # descrição e mural

var pronto := false     # já leu se estou num clã
var parado := false     # testes de tela: não vai à nuvem (o estado é posto à mão)
var cid := ""           # meu clã ("" = sem clã)
var cla := {}           # meu clã (campos do documento, decodificados)
var convites := []      # convites para mim: [{cid, nome, tag, emb, cor, n, xp, tipo, por}]
var pedidos_meus := []  # clãs para os quais pedi para entrar (cid)
var chat := []          # últimas mensagens do meu clã, mais antigas primeiro [{id, uid, nome, txt, t, k}]
var nao_lidas := 0      # mensagens do chat que chegaram com a tela do chat fechada
var erro := ""          # "" | "regras" (servidor ainda sem as regras do clã) | "rede" | "conta"


static func get_or_make() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	var n := tree.root.get_node_or_null("Cla")
	if n == null:
		n = load("res://scripts/cla.gd").new()
		n.name = "Cla"
		tree.root.add_child(n)
	return n


# ---------------------------------------------------------------- contas e regras do jogo

## nível do clã (1 a 10) pelos pontos
static func nivel(xp: int) -> int:
	var lv := 1
	for i in NIVEIS.size():
		if xp >= int(NIVEIS[i]):
			lv = i + 1
	return lv


## pontos do começo do nível e do próximo (no último nível os dois são iguais)
static func faixa(xp: int) -> Vector2i:
	var lv := nivel(xp)
	var a := int(NIVEIS[lv - 1])
	var b := int(NIVEIS[mini(lv, NIVEIS.size() - 1)])
	return Vector2i(a, b)


static func vagas(xp: int) -> int:
	return int(VAGAS[nivel(xp) - 1])


static func nome_cargo(cg: int) -> String:
	return CARGOS[clampi(cg, 0, 3)]


## semana do clã: vira na segunda 00:00 de Brasília (igual às regras da nuvem)
static func semana_de(t: int) -> int:
	return int(floor((float(t) * 1000.0 - 356400000.0) / 604800000.0))


static func dia_de(t: int) -> int:
	return int(floor((float(t) * 1000.0 - 10800000.0) / 86400000.0))


func agora() -> int:
	var c := get_tree().root.get_node_or_null("Conta")
	if c and c.has_method("agora_real"):
		return int(c.agora_real())
	return int(Time.get_unix_time_from_system())


func semana() -> int:
	return semana_de(agora())


func dia() -> int:
	return dia_de(agora())


## chave do nome (única na nuvem): minúsculas sem acento, só letras e números
static func chave_de(nome: String) -> String:
	var s := nome.strip_edges().to_lower()
	var de := "áàâãäéèêëíìîïóòôõöúùûüçñ"
	var para := "aaaaaeeeeiiiiooooouuuucn"
	var out := ""
	for ch in s:
		var i := de.find(ch)
		if i >= 0:
			ch = para[i]
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
	return out


## "" se o nome serve; senão o motivo pronto para mostrar
static func nome_invalido(nome: String) -> String:
	var s := nome.strip_edges()
	if s.length() < 3:
		return "O nome precisa ter pelo menos 3 letras"
	if s.length() > 16:
		return "O nome pode ter no máximo 16 letras"
	if chave_de(s).length() < 3:
		return "Use pelo menos 3 letras ou números"
	for ch in s:
		var ok := ch == " " or ch == "_" or ch == "-" or ch == "." or chave_de(ch) != "" or "áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ".contains(ch)
		if not ok:
			return "Use só letras, números e espaço"
	if preload("res://scripts/sala_criar.gd").nome_feio(s):
		return "Esse nome não é permitido"
	return ""


## TAG: 2 a 4 letras ou números, maiúsculas
static func tag_limpa(t: String) -> String:
	var out := ""
	for ch in t.to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			out += ch
	return out.substr(0, 4)


static func tag_invalida(t: String) -> String:
	var s := tag_limpa(t)
	if s.length() < 2:
		return "A TAG precisa ter de 2 a 4 letras"
	if preload("res://scripts/sala_criar.gd").nome_feio(s):
		return "Essa TAG não é permitida"
	return ""


# ---------------------------------------------------------------- meu clã

## meu uid na nuvem ("" sem conta)
func eu() -> String:
	var c := get_tree().root.get_node_or_null("Conta")
	if c == null:
		return ""
	return String(c.dados.get("uid", ""))


func tem_cla() -> bool:
	return cid != "" and not cla.is_empty()


## meu cargo no meu clã (-1 sem clã)
func meu_cargo() -> int:
	if not tem_cla():
		return -1
	return int((cla.get("m", {}) as Dictionary).get(eu(), {}).get("cg", -1))


func tag() -> String:
	return String(cla.get("tag", "")) if tem_cla() else ""


## membros do meu clã em ordem (cargo, pontos da semana, pontos): [{uid, nome, pid, cg, xp, xw, nv, vis, ...}]
func membros() -> Array:
	return membros_de(cla, semana())


static func membros_de(d: Dictionary, sem: int) -> Array:
	var out := []
	var m: Dictionary = d.get("m", {})
	for uid in m:
		var e: Dictionary = (m[uid] as Dictionary).duplicate()
		e["uid"] = uid
		e["sem"] = int(e.get("xw", 0)) if int(e.get("w", -1)) == sem else 0
		out.append(e)
	out.sort_custom(func(a, b):
		if int(a.cg) != int(b.cg):
			return int(a.cg) > int(b.cg)
		if int(a.sem) != int(b.sem):
			return int(a.sem) > int(b.sem)
		return int(a.get("xp", 0)) > int(b.get("xp", 0)))
	return out


## pedidos para entrar no meu clã, mais antigos primeiro: [{uid, nome, pid, nv, t}]
func pedidos() -> Array:
	var out := []
	var p: Dictionary = cla.get("p", {})
	for uid in p:
		var e: Dictionary = (p[uid] as Dictionary).duplicate()
		e["uid"] = uid
		out.append(e)
	out.sort_custom(func(a, b): return int(a.get("t", 0)) < int(b.get("t", 0)))
	return out


## pontos do clã nesta semana
func pontos_semana(d: Dictionary = {}) -> int:
	var x: Dictionary = (cla if d.is_empty() else d).get("xs", {})
	return int(x.get("w%d" % semana(), 0))


## o que eu posso fazer no meu clã (alvo = uid do membro, quando a ação é sobre alguém)
func pode(acao: String, alvo := "") -> bool:
	var cg := meu_cargo()
	if cg < 0:
		return false
	var m: Dictionary = cla.get("m", {})
	var cg_alvo := int((m.get(alvo, {}) as Dictionary).get("cg", -1))
	match acao:
		"aceitar", "convidar":
			return cg >= 1
		"expulsar":
			return cg >= 1 and cg_alvo >= 0 and cg > cg_alvo and alvo != eu()
		"promover":
			return cg >= 2 and cg_alvo >= 0 and cg_alvo + 1 < cg and alvo != eu()
		"rebaixar":
			return cg >= 2 and cg_alvo > 0 and cg_alvo < cg and alvo != eu()
		"ajustes":
			return cg >= 2
		"lider":
			return cg == 3 and cg_alvo >= 0 and alvo != eu()
		"desfazer":
			return cg == 3
		"sair":
			return cg < 3
	return false


## preço para criar um clã (contas da equipe com tudo liberado não pagam)
func preco() -> int:
	return 0 if Game.ALL_ACCESS.has(String(Game.profile.get("id", ""))) else PRECO


func saldo_dz() -> int:
	return int(Game.profile.get("dz", 0))


## já marquei presença hoje?
func presenca_feita() -> bool:
	if not tem_cla():
		return false
	return int((cla.get("m", {}) as Dictionary).get(eu(), {}).get("pd", 0)) == dia()


# ---------------------------------------------------------------- nuvem

const MQTT := preload("res://scripts/mqtt.gd")
const T := "dz3d/g1/cla/"   # k/<cid>: sala do clã (chat novo, clã mudou, desfeito); u/<ID DZ>: avisos para o jogador
const RESUMO := ["nome", "chave", "tag", "emb", "cor", "tipo", "nmin", "n", "xp", "xs", "desc", "lider", "t"]
const PX_MAX := 3000        # pontos guardados esperando para subir (partidas sem internet)
const PX_LOTE := 300        # pontos por envio (as regras da nuvem aceitam até 300 a cada 60 s)
## avisos do sistema no chat (k "s"): txt é o código e nome é de quem se fala (a tela mostra traduzido)
const SISTEMA := {"criou": "%s criou o clã", "entrou": "%s entrou no clã", "saiu": "%s saiu do clã",
	"expulso": "%s foi expulso do clã", "cargo0": "%s agora é Membro", "cargo1": "%s agora é Oficial",
	"cargo2": "%s agora é Vice-líder", "lider": "%s agora é o Líder"}

var mq: Node = null
var chat_aberto := false    # a aba do chat está na tela (mensagem nova não conta como não lida)
var _assinados: Array = []
var _atualizando := false
var _atualizou_ms := -1000000
var _relendo := false
var _sujo := false        # chegou aviso do clã durante a partida: relê tudo ao voltar ao saguão
var ranking_falhou := false # a última leitura do ranking não veio da nuvem (sem internet): a aba mostra TENTAR DE NOVO
var _px_ocupado := false
var _px_timer := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


## avisos para o botão do saguão: convites (sem clã) ou pedidos (oficiais) + mensagens não lidas
func avisos() -> int:
	if not tem_cla():
		return convites.size()
	return (pedidos().size() if meu_cargo() >= 1 else 0) + nao_lidas


## texto de uma mensagem do chat (aviso do sistema já traduzido)
static func texto_chat(m: Dictionary) -> String:
	if String(m.get("k", "m")) == "s":
		var mod := String(SISTEMA.get(String(m.get("txt", "")), ""))
		if mod != "":
			return Game.t(mod) % String(m.get("nome", ""))
	return String(m.get("txt", ""))


## pontos do clã que a partida dá (match_end.gd): Battle Royale e Contra Squad; treino e salinha não dão
static func pontos_partida(tab: String, kills: int, lugar: int, venceu: bool) -> int:
	if tab == "br" or tab == "du":
		var p := 10 + 2 * kills
		if lugar == 1:
			p += 30
		elif lugar > 0 and lugar <= 3:
			p += 15
		elif lugar > 0 and lugar <= 10:
			p += 5
		return mini(p, 80)
	if tab == "sq":
		return mini(6 + kills + (10 if venceu else 0), 40)
	return 0


# ---- pedidos à nuvem (pelas funções da Conta: token, endereço e servidor de teste)

func _co():
	return get_tree().root.get_node_or_null("Conta") if is_inside_tree() else null


## caminho depois de ".../documents" ("/clas/x", ":commit", "/clas/x:runQuery"). code: -1 sem conta, 0 sem internet
func _req(caminho: String, metodo: int, corpo = null) -> Dictionary:
	var co = _co()
	if parado or co == null or not bool(co.registrado()):
		return {"code": -1, "data": {}, "lista": []}
	var ok: bool = await co._token()
	if not ok:
		return {"code": 0, "data": {}, "lista": []}
	var url := String(co._fs).trim_suffix("/") + caminho
	var txt := JSON.stringify(corpo) if corpo != null else ""
	var r: Dictionary = await co._http(url, metodo, co._auth(String(co._idt)), txt)
	if int(r.code) == 401:
		co._idt = ""
	return r


func _raiz() -> String:
	var co = _co()
	var fs := String(co._fs) if co != null else ""
	var i := fs.find("projects/")
	return fs.substr(i) if i >= 0 else ""


func _ler(caminho: String) -> Dictionary:
	var r := await _req("/" + caminho, HTTPClient.METHOD_GET)
	var out := {"code": int(r.code), "campos": {}}
	if int(r.code) == 200:
		out["campos"] = _campos((r.data as Dictionary).get("fields", {}))
	return out


func _commit(ws: Array) -> int:
	var r := await _req(":commit", HTTPClient.METHOD_POST, {"writes": ws})
	if int(r.code) != 200 and int(r.code) > 0:
		push_warning("Clã: gravação recusada (%d) %s" % [int(r.code), JSON.stringify(r.data).left(300)])
	return int(r.code)


## consulta: {"code", "docs": [{"id", "campos"}]}
func _consulta(q: Dictionary, pai := "") -> Dictionary:
	var r := await _req(("/" + pai if pai != "" else "") + ":runQuery", HTTPClient.METHOD_POST, {"structuredQuery": q})
	var docs := []
	if int(r.code) == 200:
		for e in (r.lista as Array):
			if e is Dictionary and (e as Dictionary).has("document"):
				var d: Dictionary = e["document"]
				docs.append({"id": String(d.get("name", "")).get_file(), "campos": _campos(d.get("fields", {}))})
	elif int(r.code) == 403:
		_sem_regras()
	return {"code": int(r.code), "docs": docs}


## a nuvem recusou a leitura dos clãs: as regras novas ainda não foram publicadas no Firebase
func _sem_regras() -> void:
	if erro != "regras":
		erro = "regras"
		mudou.emit()


## gravação: campos + máscara (campo da máscara que não vier é apagado), existe (true/false/null) e somas
func _w(caminho: String, campos: Dictionary, mascara = null, existe = null, incr := {}) -> Dictionary:
	var w := {"update": {"name": _raiz() + caminho, "fields": _valores(campos)}}
	if mascara != null:
		var fps := []
		for m in mascara:
			fps.append(_fp(String(m)))
		w["updateMask"] = {"fieldPaths": fps}
	if existe != null:
		w["currentDocument"] = {"exists": bool(existe)}
	if not incr.is_empty():
		var tr := []
		for k in incr:
			tr.append({"fieldPath": _fp(String(k)), "increment": _vfs(incr[k])})
		w["updateTransforms"] = tr
	return w


func _del(caminho: String) -> Dictionary:
	return {"delete": _raiz() + caminho}


## campo do Firestore com crase onde precisa (uid que começa com número)
static func _fp(caminho: String) -> String:
	var out := PackedStringArray()
	for s in caminho.split("."):
		var ok := s != "" and (s[0] == "_" or (s[0] >= "a" and s[0] <= "z") or (s[0] >= "A" and s[0] <= "Z"))
		if ok:
			for ch in s:
				if not (ch == "_" or (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9")):
					ok = false
					break
		out.append(s if ok else "`" + s + "`")
	return ".".join(out)


static func _val(v):
	if not (v is Dictionary):
		return null
	var d: Dictionary = v
	if d.has("stringValue"):
		return String(d["stringValue"])
	if d.has("integerValue"):
		return int(d["integerValue"])
	if d.has("booleanValue"):
		return bool(d["booleanValue"])
	if d.has("doubleValue"):
		return int(float(d["doubleValue"]))
	if d.has("mapValue"):
		return _campos((d["mapValue"] as Dictionary).get("fields", {}))
	if d.has("arrayValue"):
		var l := []
		for e in ((d["arrayValue"] as Dictionary).get("values", []) as Array):
			l.append(_val(e))
		return l
	if d.has("timestampValue"):
		return int(Time.get_unix_time_from_datetime_string(String(d["timestampValue"]).left(19)))
	return null


static func _campos(f: Dictionary) -> Dictionary:
	var o := {}
	for k in f:
		o[k] = _val(f[k])
	return o


static func _vfs(v) -> Dictionary:
	match typeof(v):
		TYPE_BOOL:
			return {"booleanValue": v}
		TYPE_INT:
			return {"integerValue": str(v)}
		TYPE_FLOAT:
			return {"integerValue": str(int(v))}   # o clã só guarda números inteiros (as regras conferem)
		TYPE_DICTIONARY:
			return {"mapValue": {"fields": _valores(v)}}
		TYPE_ARRAY:
			var l := []
			for e in v:
				l.append(_vfs(e))
			return {"arrayValue": {"values": l}}
	return {"stringValue": str(v)}


static func _valores(c: Dictionary) -> Dictionary:
	var o := {}
	for k in c:
		o[k] = _vfs(c[k])
	return o


func _id_novo(n: int) -> String:
	var a := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
	var s := ""
	for i in n:
		s += a[_rng.randi() % a.length()]
	return s


func _mid() -> String:
	return "m%d%s" % [int(Time.get_unix_time_from_system() * 1000.0), _id_novo(4)]


func _ok() -> Dictionary:
	return {"ok": true, "erro": ""}


func _falha(code: int, txt: String) -> Dictionary:
	if code == -1:
		return {"ok": false, "erro": "Entre na sua conta para usar os clãs"}
	if code == 0:
		return {"ok": false, "erro": "Sem internet. Tente de novo."}
	if code == 403 and erro == "regras":
		return {"ok": false, "erro": "Clãs indisponíveis no momento"}
	return {"ok": false, "erro": txt}


func _nao(txt: String) -> Dictionary:
	return {"ok": false, "erro": txt}


func _meu_nome() -> String:
	var n := String(Game.profile.get("name", "")).strip_edges()
	return (n if n != "" else "Jogador").left(24)


func _meu_pid() -> String:
	return String(Game.profile.get("id", "")).to_upper().left(12)


func _meu_nv() -> int:
	return clampi(int(Game.profile.get("level", 1)), 1, 9999)


func _membro(nome: String, pid: String, cg: int, nv: int, vis := 0) -> Dictionary:
	var t := agora()
	return {"nome": (nome if nome.strip_edges() != "" else "Jogador").left(24), "pid": pid.left(12), "cg": cg, "t": t,
		"xp": 0, "xw": 0, "w": 0, "tx": 0, "nv": maxi(1, nv), "vis": vis if vis > 0 else t}


## aviso do sistema no chat (vai na mesma gravação da ação)
func _w_chat(cod: String, nome: String) -> Dictionary:
	return _w("clas/" + cid + "/chat/" + _mid(), {"uid": eu(), "nome": (nome if nome != "" else "Jogador").left(24),
		"txt": cod, "t": agora(), "k": "s"}, null, false)


func _resumo(id: String, f: Dictionary) -> Dictionary:
	var xs: Dictionary = f.get("xs", {}) if f.get("xs") is Dictionary else {}
	return {"cid": id, "nome": String(f.get("nome", "")), "tag": String(f.get("tag", "")), "emb": int(f.get("emb", 0)),
		"cor": int(f.get("cor", 0)), "tipo": String(f.get("tipo", "aberto")), "nmin": int(f.get("nmin", 1)),
		"n": int(f.get("n", 0)), "xp": int(f.get("xp", 0)), "desc": String(f.get("desc", "")),
		"lider": String(f.get("lider", "")), "sem": int(xs.get("w%d" % semana(), 0)), "t": int(f.get("t", 0))}


func _sel() -> Dictionary:
	var l := []
	for k in RESUMO:
		l.append({"fieldPath": k})
	return {"fields": l}


# ---- avisos ao vivo (MQTT, pela conexão única do celular)

func _ligar_mq() -> void:
	if mq != null or parado:
		return
	mq = MQTT.new()
	mq.on_message = _rx
	mq.on_connected = func():
		_assinados = []
		_assinar()
	add_child(mq)
	mq.start("dzc_" + str(_rng.randi() % 1000000))


func _assinar() -> void:
	if mq == null or not mq.connected:
		return
	var quero := []
	if cid != "":
		quero.append(T + "k/" + cid)
	if _meu_pid() != "":
		quero.append(T + "u/" + _meu_pid())
	for t in _assinados:
		if not quero.has(t):
			mq.unsubscribe(String(t))
	var novos := []
	for t in quero:
		if not _assinados.has(t):
			novos.append(t)
	if not novos.is_empty():
		mq.subscribe_many(novos)
	_assinados = quero


func _avisar(topico: String, d: Dictionary) -> void:
	if mq != null and mq.connected:
		d["de"] = eu()
		mq.publish(topico, d)


func _avisar_sala(k: String) -> void:
	if cid != "":
		_avisar(T + "k/" + cid, {"k": k})


func _rx(topic: String, d: Dictionary) -> void:
	if String(d.get("de", "")) == eu():
		return            # o meu próprio aviso voltando
	if not _no_saguao():
		# na partida o clã não vai à internet (nada de pedido no meio do tiroteio): só anota e relê ao voltar
		_sujo = true
		if topic.begins_with(T + "k/") and String(d.get("k", "")) == "chat" and not chat_aberto:
			nao_lidas += 1
		return
	if topic.begins_with(T + "k/"):
		if cid == "" or topic != T + "k/" + cid:
			return
		match String(d.get("k", "")):
			"chat":
				_chat_chegou(String(d.get("id", "")))
			"mud":
				_reler()
			"fim":
				atualizar()
	elif topic == T + "u/" + _meu_pid():
		atualizar()       # convite novo, pedido aceito ou expulso: relê tudo


## estou no saguão (as telas do clã só abrem lá); fora dele (partida, carregamento) o clã espera
func _no_saguao() -> bool:
	var cena := get_tree().current_scene if is_inside_tree() else null
	return cena != null and cena.scene_file_path.ends_with("Lobby.tscn")


## relê só o documento do clã (avisos seguidos viram uma leitura)
func _reler() -> void:
	if _relendo or cid == "":
		return
	_relendo = true
	await get_tree().create_timer(0.4).timeout
	var id := cid
	var c := await _ler("clas/" + id)
	_relendo = false
	if id != cid:
		return
	var f: Dictionary = c.campos
	if int(c.code) == 200 and (f.get("m", {}) as Dictionary).has(eu()):
		cla = f
		mudou.emit()
	elif int(c.code) == 200 or int(c.code) == 404:
		atualizar()       # saí do clã (expulso ou desfeito)


# ---- estado

func _usar(id: String, d: Dictionary) -> void:
	if id != cid:
		chat = []
		nao_lidas = 0
	var tag_antes := tag()
	cid = id
	cla = d
	_assinar()
	if tag() != tag_antes:
		_cartao()


## a TAG do clã vai no cartão da conta (social.gd "cl"): os parceiros veem "[TAG] Nome" na placa do saguão
func _cartao() -> void:
	var soc: Node = get_tree().root.get_node_or_null("Social") if is_inside_tree() else null
	if soc and soc.has_method("publish_card"):
		soc.publish_card()


## relê meu ponteiro, meu clã e os convites. forcar = false: no máximo uma vez por minuto (saguão)
func atualizar(forcar := true) -> void:
	if parado:
		pronto = true
		return
	if _atualizando:
		while _atualizando:
			await get_tree().process_frame
		return
	if not forcar and pronto and not _sujo and Time.get_ticks_msec() - _atualizou_ms < 60000:
		return
	_atualizando = true
	_sujo = false
	await _atualizar()
	_atualizando = false
	_atualizou_ms = Time.get_ticks_msec()
	pronto = true
	mudou.emit()
	convites_mudou.emit()


func _atualizar() -> void:
	var u := eu()
	var co = _co()
	if u == "" or co == null or not bool(co.registrado()):
		erro = "conta"
		_usar("", {})
		return
	_ligar_mq()
	var p := await _ler("cla_de/" + u)
	if int(p.code) == 403:
		erro = "regras"
		return
	if int(p.code) != 200 and int(p.code) != 404:
		if erro == "" or erro == "conta":
			erro = "rede" if int(p.code) == 0 else erro
		return
	erro = ""
	var id := String((p.campos as Dictionary).get("cid", "")) if int(p.code) == 200 else ""
	if id != "":
		var c := await _ler("clas/" + id)
		var f: Dictionary = c.campos
		if int(c.code) == 200 and (f.get("m", {}) as Dictionary).has(u):
			_usar(id, f)
		elif int(c.code) == 200 or int(c.code) == 404:
			await _commit([_del("cla_de/" + u)])   # clã desfeito (ou saí sem apagar): solta o ponteiro
			_usar("", {})
		else:
			return
	else:
		_usar("", {})
	if tem_cla():
		convites = []
		pedidos_meus = []
		await _meus_dados()
		_mandar_pontos()
	else:
		await _ler_convites()


## convites para mim e clãs onde pedi para entrar
func _ler_convites() -> void:
	var u := eu()
	var l := []
	var q := {"from": [{"collectionId": "clas"}], "where": {"fieldFilter": {"field": {"fieldPath": _fp("c." + u + ".t")},
		"op": "GREATER_THAN", "value": _vfs(0)}}, "limit": 20}
	var r := await _consulta(q)
	if int(r.code) == 200:
		for d in r.docs:
			var f: Dictionary = d.campos
			var cv: Dictionary = (f.get("c", {}) as Dictionary).get(u, {})
			var por := String(cv.get("por", ""))
			var res := _resumo(String(d.id), f)
			res["por"] = String(((f.get("m", {}) as Dictionary).get(por, {}) as Dictionary).get("nome", ""))
			res["t_conv"] = int(cv.get("t", 0))
			l.append(res)
		convites = l
	var q2 := {"from": [{"collectionId": "clas"}], "where": {"fieldFilter": {"field": {"fieldPath": _fp("p." + u + ".t")},
		"op": "GREATER_THAN", "value": _vfs(0)}}, "select": {"fields": [{"fieldPath": "nome"}]}, "limit": 20}
	var r2 := await _consulta(q2)
	if int(r2.code) == 200:
		var ids := []
		for d in r2.docs:
			ids.append(String(d.id))
		pedidos_meus = ids


## nome, ID, nível e visto por último na minha linha do clã
func _meus_dados() -> void:
	var u := eu()
	var m: Dictionary = (cla.get("m", {}) as Dictionary).get(u, {})
	if m.is_empty():
		return
	var mud := {}
	if String(m.get("nome", "")) != _meu_nome():
		mud["nome"] = _meu_nome()
	if _meu_pid() != "" and String(m.get("pid", "")) != _meu_pid():
		mud["pid"] = _meu_pid()
	if int(m.get("nv", 0)) != _meu_nv():
		mud["nv"] = _meu_nv()
	if agora() - int(m.get("vis", 0)) > 3600:
		mud["vis"] = agora()
	if mud.is_empty():
		return
	var mascara := []
	for k in mud:
		mascara.append("m.%s.%s" % [u, k])
	var code := await _commit([_w("clas/" + cid, {"m": {u: mud}}, mascara, true)])
	if code == 200:
		for k in mud:
			m[k] = mud[k]


## relê meu clã agora
func _reler_agora() -> void:
	if cid == "":
		return
	var c := await _ler("clas/" + cid)
	var f: Dictionary = c.campos
	if int(c.code) == 200 and (f.get("m", {}) as Dictionary).has(eu()):
		cla = f
	elif int(c.code) == 200 or int(c.code) == 404:
		await atualizar()


# ---- listas

## clãs pelo nome (começo do nome) ou pela TAG
func procurar(texto: String) -> Array:
	var s := texto.strip_edges()
	if s == "":
		return await recomendados()
	if parado:
		return []
	var out := []
	var vistos := {}
	var ch := chave_de(s)
	if ch != "":
		var q := {"from": [{"collectionId": "clas"}], "where": {"compositeFilter": {"op": "AND", "filters": [
			{"fieldFilter": {"field": {"fieldPath": "chave"}, "op": "GREATER_THAN_OR_EQUAL", "value": _vfs(ch)}},
			{"fieldFilter": {"field": {"fieldPath": "chave"}, "op": "LESS_THAN", "value": _vfs(ch + "\uf8ff")}}]}},
			"select": _sel(), "limit": 20}
		var r := await _consulta(q)
		for d in r.docs:
			vistos[String(d.id)] = true
			out.append(_resumo(String(d.id), d.campos))
	var tg := tag_limpa(s)
	if tg.length() >= 2 and tg.length() == s.length():
		var q2 := {"from": [{"collectionId": "clas"}], "where": {"fieldFilter": {"field": {"fieldPath": "tag"}, "op": "EQUAL",
			"value": _vfs(tg)}}, "select": _sel(), "limit": 10}
		var r2 := await _consulta(q2)
		for d in r2.docs:
			if not vistos.has(String(d.id)):
				out.append(_resumo(String(d.id), d.campos))
	out.sort_custom(func(a, b): return int(a.xp) > int(b.xp))
	return out


## clãs para mostrar sem busca: os de mais pontos que ainda têm vaga e não são só por convite
func recomendados() -> Array:
	if parado:
		return []
	var q := {"from": [{"collectionId": "clas"}], "orderBy": [{"field": {"fieldPath": "xp"}, "direction": "DESCENDING"}],
		"select": _sel(), "limit": 40}
	var r := await _consulta(q)
	var out := []
	for d in r.docs:
		var res := _resumo(String(d.id), d.campos)
		if res.tipo != "fechado" and int(res.n) < vagas(int(res.xp)) and String(d.id) != cid:
			out.append(res)
	return out.slice(0, 20)


## ranking dos clãs (até 50): semanal (pontos da semana) ou geral (pontos totais)
func ranking(semanal: bool) -> Array:
	if parado:
		return []
	var campo := "xs.w%d" % semana() if semanal else "xp"
	var q := {"from": [{"collectionId": "clas"}], "orderBy": [{"field": {"fieldPath": campo}, "direction": "DESCENDING"}],
		"select": _sel(), "limit": 50}
	var r := await _consulta(q)
	ranking_falhou = int(r.code) != 200
	var out := []
	for d in r.docs:
		var res := _resumo(String(d.id), d.campos)
		if not semanal or int(res.sem) > 0:
			out.append(res)
	return out


## posição do meu clã no ranking (0 = sem posição: sem clã, sem pontos ou sem internet)
func posicao(semanal: bool) -> int:
	if parado or not tem_cla():
		return 0
	var campo := "xs.w%d" % semana() if semanal else "xp"
	var meu := pontos_semana() if semanal else int(cla.get("xp", 0))
	if semanal and meu <= 0:
		return 0
	var sq := {"from": [{"collectionId": "clas"}], "where": {"fieldFilter": {"field": {"fieldPath": campo},
		"op": "GREATER_THAN", "value": _vfs(meu)}}}
	var corpo := {"structuredAggregationQuery": {"structuredQuery": sq, "aggregations": [{"alias": "n", "count": {}}]}}
	var r := await _req(":runAggregationQuery", HTTPClient.METHOD_POST, corpo)
	if int(r.code) != 200:
		return 0
	for e in (r.lista as Array):
		if e is Dictionary and (e as Dictionary).has("result"):
			var f: Dictionary = ((e as Dictionary)["result"] as Dictionary).get("aggregateFields", {})
			return int(_val(f.get("n", {}))) + 1
	return 0


## clã completo ({} se não achou); tem "cid"
func ler_cla(id: String) -> Dictionary:
	if parado or id == "":
		return cla if id == cid else {}
	var c := await _ler("clas/" + id)
	if int(c.code) != 200:
		if int(c.code) == 403:
			_sem_regras()
		return {}
	var f: Dictionary = c.campos
	f["cid"] = id
	return f


## "livre" | "existe" | "erro"
func nome_livre(nome: String) -> String:
	var e := await _nome_estado(chave_de(nome))
	return "livre" if e == "solto" else e


## "livre" | "solto" (de um clã que não existe mais) | "existe" | "erro"
func _nome_estado(ch: String) -> String:
	if ch.length() < 3 or parado:
		return "erro"
	var r := await _ler("cla_nomes/" + ch)
	if int(r.code) == 404:
		return "livre"
	if int(r.code) != 200:
		if int(r.code) == 403:
			_sem_regras()
		return "erro"
	var c := await _ler("clas/" + String((r.campos as Dictionary).get("cid", "")))
	if int(c.code) == 404:
		return "solto"
	return "existe" if int(c.code) == 200 else "erro"


# ---- ações (todas devolvem {"ok", "erro"})

func criar(nome: String, tg: String, emb: int, cor: int, desc: String, tipo: String, nmin: int) -> Dictionary:
	var u := eu()
	if u == "" or parado:
		return _falha(-1, "")
	if tem_cla():
		return _nao("Você já está num clã")
	var e := nome_invalido(nome)
	if e == "":
		e = tag_invalida(tg)
	if e != "":
		return _nao(e)
	var pr := preco()
	if saldo_dz() < pr:
		return _nao("Moedas DZ insuficientes")
	var nm := " ".join(nome.strip_edges().split(" ", false))
	var ch := chave_de(nm).left(16)
	var est := await _nome_estado(ch)
	if est == "existe":
		return _nao("Esse nome já existe")
	if est == "erro":
		return _falha(0 if erro != "regras" else 403, "Não foi possível criar o clã. Tente de novo.")
	if est == "solto":
		await _commit([_del("cla_nomes/" + ch)])
	var id := _id_novo(20)
	var t := agora()
	var doc := {"nome": nm, "chave": ch, "tag": tag_limpa(tg), "emb": clampi(emb, 0, 127), "cor": clampi(cor, 0, 31),
		"desc": desc.strip_edges().left(DESC_MAX), "aviso": "", "tipo": tipo if TIPOS.has(tipo) else "aberto",
		"nmin": clampi(nmin, 1, 50), "lider": u, "t": t, "xp": 0, "xs": {}, "m": {u: _membro(_meu_nome(), _meu_pid(), 3, _meu_nv())},
		"p": {}, "c": {}, "n": 1, "ult": u}
	var ws := [_w("cla_nomes/" + ch, {"cid": id, "uid": u, "t": t}, null, false), _w("clas/" + id, doc, null, false),
		_w("cla_de/" + u, {"cid": id, "t": t})]
	var code := await _commit(ws)
	if code != 200:
		if code > 0 and (await _nome_estado(ch)) == "existe":
			return _nao("Esse nome já existe")
		return _falha(code, "Não foi possível criar o clã. Tente de novo.")
	if pr > 0:
		Game.profile["dz"] = maxi(0, int(Game.profile.get("dz", 0)) - pr)
		Game.save()
		var co = _co()
		if co != null:
			co.compra("cla:criar", "dz", pr)
	convites = []
	pedidos_meus = []
	_usar(id, doc)
	await _commit([_w_chat("criou", _meu_nome())])
	mudou.emit()
	convites_mudou.emit()
	return _ok()


## entra num clã aberto (ou com convite)
func entrar(id: String) -> Dictionary:
	var u := eu()
	if u == "" or parado:
		return _falha(-1, "")
	if tem_cla():
		return _nao("Você já está num clã")
	var c := await _ler("clas/" + id)
	if int(c.code) != 200:
		return _falha(int(c.code), "Clã não encontrado")
	var d: Dictionary = c.campos
	var convidado := (d.get("c", {}) as Dictionary).has(u)
	var tipo := String(d.get("tipo", "aberto"))
	if tipo != "aberto" and not convidado:
		return _nao("Esse clã só entra com pedido" if tipo == "pedido" else "Esse clã só entra com convite")
	if (d.get("m", {}) as Dictionary).size() >= vagas(int(d.get("xp", 0))):
		return _nao("Clã cheio")
	if not convidado and _meu_nv() < int(d.get("nmin", 1)):
		return _nao(Game.t("Precisa do nível %d") % int(d.get("nmin", 1)))
	var ws := [_w("clas/" + id, {"m": {u: _membro(_meu_nome(), _meu_pid(), 0, _meu_nv())}, "ult": u},
			["m." + u, "p." + u, "c." + u, "ult"], true, {"n": 1}),
		_w("cla_de/" + u, {"cid": id, "t": agora()}),
		_w("clas/" + id + "/chat/" + _mid(), {"uid": u, "nome": _meu_nome(), "txt": "entrou", "t": agora(), "k": "s"}, null, false)]
	var code := await _commit(ws)
	if code != 200:
		return _falha(code, "Não foi possível entrar no clã")
	await atualizar()
	_avisar_sala("mud")
	return _ok()


## pede para entrar num clã com pedido
func pedir(id: String) -> Dictionary:
	var u := eu()
	if u == "" or parado:
		return _falha(-1, "")
	if tem_cla():
		return _nao("Você já está num clã")
	var c := await _ler("clas/" + id)
	if int(c.code) != 200:
		return _falha(int(c.code), "Clã não encontrado")
	var d: Dictionary = c.campos
	var tipo := String(d.get("tipo", "aberto"))
	if tipo == "aberto" or (d.get("c", {}) as Dictionary).has(u):
		return await entrar(id)
	if tipo != "pedido":
		return _nao("Esse clã só entra com convite")
	if (d.get("p", {}) as Dictionary).has(u):
		if not pedidos_meus.has(id):
			pedidos_meus.append(id)
		return _ok()
	if (d.get("m", {}) as Dictionary).size() >= vagas(int(d.get("xp", 0))):
		return _nao("Clã cheio")
	if _meu_nv() < int(d.get("nmin", 1)):
		return _nao(Game.t("Precisa do nível %d") % int(d.get("nmin", 1)))
	if (d.get("p", {}) as Dictionary).size() >= MAX_PEDIDOS:
		return _nao("Esse clã tem pedidos demais. Tente mais tarde.")
	var ws := [_w("clas/" + id, {"p": {u: {"nome": _meu_nome(), "pid": _meu_pid(), "nv": _meu_nv(), "t": agora()}}},
		["p." + u], true)]
	var code := await _commit(ws)
	if code != 200:
		return _falha(code, "Não foi possível enviar o pedido")
	if not pedidos_meus.has(id):
		pedidos_meus.append(id)
	_avisar(T + "k/" + id, {"k": "mud"})
	mudou.emit()
	return _ok()


func cancelar_pedido(id: String) -> Dictionary:
	return await _tirar_meu(id, "Não foi possível cancelar o pedido")


func recusar_convite(id: String) -> Dictionary:
	return await _tirar_meu(id, "Não foi possível recusar o convite")


func _tirar_meu(id: String, falha: String) -> Dictionary:
	var u := eu()
	if u == "" or parado:
		return _falha(-1, "")
	var code := await _commit([_w("clas/" + id, {}, ["p." + u, "c." + u], true)])
	if code != 200 and code != 404 and code != 400:
		return _falha(code, falha)
	pedidos_meus.erase(id)
	var l := []
	for cv in convites:
		if String(cv.get("cid", "")) != id:
			l.append(cv)
	convites = l
	_avisar(T + "k/" + id, {"k": "mud"})
	mudou.emit()
	convites_mudou.emit()
	return _ok()


## aceita o pedido de um jogador (oficial para cima)
func aceitar(x: String) -> Dictionary:
	if not pode("aceitar"):
		return _nao("Só oficiais aceitam pedidos")
	var p: Dictionary = (cla.get("p", {}) as Dictionary).get(x, {})
	if p.is_empty():
		return _nao("Pedido não encontrado")
	if (cla.get("m", {}) as Dictionary).size() >= vagas(int(cla.get("xp", 0))):
		return _nao("Clã cheio")
	var mb := _membro(String(p.get("nome", "")), String(p.get("pid", "")), 0, int(p.get("nv", 1)), int(p.get("t", 0)))
	var ws := [_w("clas/" + cid, {"m": {x: mb}, "ult": x}, ["m." + x, "p." + x, "c." + x, "ult"], true, {"n": 1}),
		_w("cla_de/" + x, {"cid": cid, "t": agora()}), _w_chat("entrou", String(mb.nome))]
	var code := await _commit(ws)
	if code != 200:
		if code == 403:
			# já está em outro clã (ou o clã mudou): confere e tira o pedido velho
			var ptr := await _ler("cla_de/" + x)
			var outro := String((ptr.campos as Dictionary).get("cid", ""))
			if int(ptr.code) == 200 and outro != "" and outro != cid:
				await recusar(x)
				return _nao("Esse jogador já entrou em outro clã")
			await _reler_agora()
			mudou.emit()
		return _falha(code, "Não foi possível aceitar o pedido")
	_avisar(T + "u/" + String(mb.pid), {"k": "aceito"})
	_avisar_sala("mud")
	await _reler_agora()
	mudou.emit()
	return _ok()


func recusar(x: String) -> Dictionary:
	return await _limpar(["p." + x], "Não foi possível recusar o pedido")


func recusar_todos() -> Dictionary:
	var l := []
	for k in (cla.get("p", {}) as Dictionary):
		l.append("p." + String(k))
	if l.is_empty():
		return _ok()
	return await _limpar(l, "Não foi possível recusar os pedidos")


func cancelar_convite(x: String) -> Dictionary:
	return await _limpar(["c." + x], "Não foi possível cancelar o convite")


func _limpar(mascara: Array, falha: String) -> Dictionary:
	if not pode("aceitar"):
		return _nao("Só oficiais podem fazer isso")
	var code := await _commit([_w("clas/" + cid, {}, mascara, true)])
	if code != 200:
		return _falha(code, falha)
	for k in mascara:
		var pp := String(k).split(".")
		var mapa: Dictionary = cla.get(pp[0], {})
		mapa.erase(pp[1])
	_avisar_sala("mud")
	mudou.emit()
	return _ok()


## convida um jogador pelo ID DZ (amigo)
func convidar(pid: String, nome: String) -> Dictionary:
	if not pode("convidar"):
		return _nao("Só oficiais convidam")
	var r := await _ler("ids/" + pid.to_upper())
	if int(r.code) == 404:
		return _nao("Esse jogador ainda não tem conta")
	if int(r.code) != 200:
		return _falha(int(r.code), "Não foi possível convidar")
	var x := String((r.campos as Dictionary).get("uid", ""))
	if x == "":
		return _nao("Esse jogador ainda não tem conta")
	if (cla.get("m", {}) as Dictionary).has(x):
		return _nao("Esse jogador já está no clã")
	if (cla.get("c", {}) as Dictionary).has(x):
		return _nao("Convite já enviado")
	if (cla.get("c", {}) as Dictionary).size() >= MAX_CONVITES:
		return _nao("Convites demais. Cancele alguns antes.")
	var cv := {"nome": (nome if nome.strip_edges() != "" else "Jogador").left(24), "por": eu(), "t": agora()}
	var code := await _commit([_w("clas/" + cid, {"c": {x: cv}, "ult": x}, ["c." + x, "ult"], true)])
	if code != 200:
		return _falha(code, "Não foi possível convidar")
	(cla.get("c", {}) as Dictionary)[x] = cv
	_avisar(T + "u/" + pid.to_upper(), {"k": "convite"})
	_avisar_sala("mud")
	mudou.emit()
	return _ok()


func sair() -> Dictionary:
	var u := eu()
	if not tem_cla():
		return _nao("Você não está num clã")
	if meu_cargo() == 3:
		if (cla.get("m", {}) as Dictionary).size() > 1:
			return _nao("Passe a liderança antes de sair")
		return await desfazer()
	var ws := [_w("clas/" + cid, {"ult": u}, ["m." + u, "ult"], true, {"n": -1}), _del("cla_de/" + u), _w_chat("saiu", _meu_nome())]
	var code := await _commit(ws)
	if code == 403:
		ws.remove_at(1)
		code = await _commit(ws)
	if code != 200:
		return _falha(code, "Não foi possível sair do clã")
	_avisar_sala("mud")
	_usar("", {})
	await atualizar()
	return _ok()


func expulsar(x: String) -> Dictionary:
	if not pode("expulsar", x):
		return _nao("Você não pode expulsar esse membro")
	var e: Dictionary = (cla.get("m", {}) as Dictionary).get(x, {})
	var ws := [_w("clas/" + cid, {"ult": x}, ["m." + x, "ult"], true, {"n": -1}), _del("cla_de/" + x),
		_w_chat("expulso", String(e.get("nome", "")))]
	var code := await _commit(ws)
	if code == 403:
		ws.remove_at(1)
		code = await _commit(ws)
	if code != 200:
		return _falha(code, "Não foi possível expulsar")
	_avisar(T + "u/" + String(e.get("pid", "")), {"k": "expulso"})
	_avisar_sala("mud")
	await _reler_agora()
	mudou.emit()
	return _ok()


## cargo novo: 0 membro, 1 oficial, 2 vice-líder
func mudar_cargo(x: String, cg: int) -> Dictionary:
	var m: Dictionary = cla.get("m", {})
	var meu := meu_cargo()
	var antes := int((m.get(x, {}) as Dictionary).get("cg", -1))
	if x == eu() or antes < 0 or cg < 0 or cg > 2 or cg == antes or cg >= meu or antes >= meu or meu < 2:
		return _nao("Você não pode mudar esse cargo")
	var n := 0
	for k in m:
		if int((m[k] as Dictionary).get("cg", 0)) == cg:
			n += 1
	if cg == 2 and n >= MAX_VICE:
		return _nao(Game.t("Máximo de %d vice-líderes") % MAX_VICE)
	if cg == 1 and n >= MAX_OFICIAL:
		return _nao(Game.t("Máximo de %d oficiais") % MAX_OFICIAL)
	var nome := String((m.get(x, {}) as Dictionary).get("nome", ""))
	var ws := [_w("clas/" + cid, {"m": {x: {"cg": cg}}, "ult": x}, ["m." + x + ".cg", "ult"], true), _w_chat("cargo%d" % cg, nome)]
	var code := await _commit(ws)
	if code != 200:
		return _falha(code, "Não foi possível mudar o cargo")
	(m[x] as Dictionary)["cg"] = cg
	_avisar_sala("mud")
	mudou.emit()
	return _ok()


func passar_lider(x: String) -> Dictionary:
	if not pode("lider", x):
		return _nao("Você não pode passar a liderança")
	var u := eu()
	var m: Dictionary = cla.get("m", {})
	var nome := String((m.get(x, {}) as Dictionary).get("nome", ""))
	var ws := [_w("clas/" + cid, {"lider": x, "m": {x: {"cg": 3}, u: {"cg": 2}}}, ["lider", "m." + x + ".cg", "m." + u + ".cg"], true),
		_w_chat("lider", nome)]
	var code := await _commit(ws)
	if code != 200:
		return _falha(code, "Não foi possível passar a liderança")
	cla["lider"] = x
	(m[x] as Dictionary)["cg"] = 3
	(m[u] as Dictionary)["cg"] = 2
	_avisar_sala("mud")
	mudou.emit()
	return _ok()


## campos: desc, aviso, tipo, nmin, emb, cor, tag (manda só os que mudaram)
func salvar_ajustes(campos: Dictionary) -> Dictionary:
	if not pode("ajustes"):
		return _nao("Só o líder e os vice-líderes mudam os ajustes")
	var c := {}
	for k in ["desc", "aviso", "tipo", "nmin", "emb", "cor", "tag"]:
		if not campos.has(k):
			continue
		var v = campos[k]
		match k:
			"desc", "aviso":
				v = String(v).strip_edges().left(DESC_MAX)
			"tipo":
				if not TIPOS.has(String(v)):
					continue
				v = String(v)
			"nmin":
				v = clampi(int(v), 1, 50)
			"emb":
				v = clampi(int(v), 0, 127)
			"cor":
				v = clampi(int(v), 0, 31)
			"tag":
				var e := tag_invalida(String(v))
				if e != "":
					return _nao(e)
				v = tag_limpa(String(v))
		if v != cla.get(k):
			c[k] = v
	if c.is_empty():
		return _ok()
	var code := await _commit([_w("clas/" + cid, c, c.keys(), true)])
	if code != 200:
		return _falha(code, "Não foi possível salvar")
	for k in c:
		cla[k] = c[k]
	_avisar_sala("mud")
	mudou.emit()
	return _ok()


func desfazer() -> Dictionary:
	if meu_cargo() != 3:
		return _nao("Só o líder pode desfazer o clã")
	var u := eu()
	var ws := [_del("clas/" + cid), _del("cla_nomes/" + String(cla.get("chave", ""))), _del("cla_de/" + u)]
	var code := await _commit(ws)
	if code != 200:
		return _falha(code, "Não foi possível desfazer o clã")
	_avisar_sala("fim")
	_usar("", {})
	await atualizar()
	return _ok()


## presença do dia: +PONTOS_PRESENCA para o clã e +DINHEIRO_PRESENCA para o jogador (uma vez por dia)
func presenca() -> Dictionary:
	if not tem_cla():
		return _nao("Você não está num clã")
	if presenca_feita():
		return _nao("Presença de hoje já feita")
	var m: Dictionary = (cla.get("m", {}) as Dictionary).get(eu(), {})
	if agora() < int(m.get("tx", 0)) + 60:
		return _nao("Aguarde um minuto e tente de novo")
	var r := await _pontos(PONTOS_PRESENCA, true)
	if not r.ok:
		return r
	if int(Game.profile.get("cla_pd", 0)) != dia():
		Game.profile["cla_pd"] = dia()
		Game.profile["coins"] = int(Game.profile.get("coins", 0)) + DINHEIRO_PRESENCA
		Game.save()
	return r


## soma pontos na minha linha e no clã (as regras conferem: até 300, um envio por minuto)
func _pontos(dx: int, com_presenca := false) -> Dictionary:
	var u := eu()
	var m: Dictionary = (cla.get("m", {}) as Dictionary).get(u, {})
	if m.is_empty() or dx <= 0:
		return _nao("Você não está num clã")
	var sem := semana()
	var t := agora()
	var base := int(m.get("xw", 0)) if int(m.get("w", -1)) == sem else 0
	var linha := {"w": sem, "tx": t, "xw": base + dx}
	var mascara := ["m.%s.w" % u, "m.%s.tx" % u, "m.%s.xw" % u]
	if com_presenca:
		linha["pd"] = dia()
		mascara.append("m.%s.pd" % u)
	var chave_sem := "w%d" % sem
	var code := await _commit([_w("clas/" + cid, {"m": {u: linha}}, mascara, true,
		{"xp": dx, "m.%s.xp" % u: dx, "xs." + chave_sem: dx})])
	if code != 200:
		if code == 403:
			await _reler_agora()
		return _falha(code, "Não foi possível agora. Tente de novo.")
	for k in linha:
		m[k] = linha[k]
	m["xp"] = int(m.get("xp", 0)) + dx
	cla["xp"] = int(cla.get("xp", 0)) + dx
	var xs: Dictionary = cla.get("xs", {}) if cla.get("xs") is Dictionary else {}
	xs[chave_sem] = int(xs.get(chave_sem, 0)) + dx
	cla["xs"] = xs
	_avisar_sala("mud")
	mudou.emit()
	return _ok()


## pontos do clã ganhos na partida: ficam guardados no perfil (o jogo grava) e sobem quando der
func ganhar_pontos(n: int) -> void:
	if n <= 0 or parado or (pronto and not tem_cla()):
		return
	Game.profile["cla_px"] = mini(int(Game.profile.get("cla_px", 0)) + n, PX_MAX)
	_mandar_pontos.call_deferred()


func _mandar_pontos() -> void:
	if _px_ocupado or parado or not tem_cla():
		return
	var px := int(Game.profile.get("cla_px", 0))
	if px <= 0:
		return
	var m: Dictionary = (cla.get("m", {}) as Dictionary).get(eu(), {})
	var falta := int(m.get("tx", 0)) + 61 - agora()
	if falta > 0:
		_agendar(falta)
		return
	_px_ocupado = true
	var dx := mini(px, PX_LOTE)
	var r := await _pontos(dx)
	_px_ocupado = false
	if r.ok:
		Game.profile["cla_px"] = maxi(0, int(Game.profile.get("cla_px", 0)) - dx)
		Game.save()
	if int(Game.profile.get("cla_px", 0)) > 0:
		_agendar(62)


func _agendar(s: int) -> void:
	if _px_timer or not is_inside_tree():
		return
	_px_timer = true
	await get_tree().create_timer(float(clampi(s, 1, 600))).timeout
	_px_timer = false
	_mandar_pontos()


# ---- chat

func chat_enviar(txt: String) -> Dictionary:
	var s := txt.strip_edges().left(TXT_MAX)
	if s == "":
		return _nao("")
	if not tem_cla():
		return _nao("Você não está num clã")
	var mid := _mid()
	var msg := {"uid": eu(), "nome": _meu_nome(), "txt": s, "t": agora(), "k": "m"}
	var code := await _commit([_w("clas/" + cid + "/chat/" + mid, msg, null, false)])
	if code != 200:
		return _falha(code, "Não foi possível enviar a mensagem")
	msg["id"] = mid
	_chat_add(msg)
	_avisar(T + "k/" + cid, {"k": "chat", "id": mid})
	return _ok()


## últimas 40 mensagens do chat (também ficam em `chat`, mais antigas primeiro)
func chat_carregar() -> Array:
	if parado or not tem_cla():
		return chat
	var q := {"from": [{"collectionId": "chat"}], "orderBy": [{"field": {"fieldPath": "t"}, "direction": "DESCENDING"}], "limit": 40}
	var r := await _consulta(q, "clas/" + cid)
	if int(r.code) == 200:
		var l := []
		for d in r.docs:
			var m: Dictionary = d.campos
			m["id"] = String(d.id)
			l.append(m)
		l.sort_custom(_antes)
		chat = l
	return chat


static func _antes(a: Dictionary, b: Dictionary) -> bool:
	if int(a.get("t", 0)) != int(b.get("t", 0)):
		return int(a.get("t", 0)) < int(b.get("t", 0))
	return String(a.get("id", "")) < String(b.get("id", ""))


func _chat_chegou(id: String) -> void:
	if id == "" or cid == "":
		return
	for m in chat:
		if String(m.get("id", "")) == id:
			return
	var r := await _ler("clas/" + cid + "/chat/" + id)
	if int(r.code) == 200:
		var m: Dictionary = r.campos
		m["id"] = id
		_chat_add(m)


func _chat_add(m: Dictionary) -> void:
	for x in chat:
		if String(x.get("id", "")) == String(m.get("id", "")):
			return
	chat.append(m)
	chat.sort_custom(_antes)
	while chat.size() > 80:
		chat.remove_at(0)
	if not chat_aberto and String(m.get("uid", "")) != eu() and String(m.get("k", "m")) == "m":
		nao_lidas += 1
	chat_novo.emit(m)
