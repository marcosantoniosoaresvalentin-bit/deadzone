## NUVEM DO PAINEL: a entrada (e-mail e senha da conta do painel), a trava do celular e tudo o que o app lê e grava
## no Firestore do jogo (os mesmos documentos que o jogo usa: perfis, ids, bans, denuncias, suporte, correio, config,
## compras, ativos). Quem decide quem pode o quê são as regras do Firestore: só a conta do painel, e só no celular
## que ligou o painel primeiro (painel/aparelho guarda a hora do login desse celular).
## A senha nunca é guardada. O app guarda só a sessão deste celular (o refresh token), cifrada com uma chave tirada do
## próprio aparelho: copiada para outro celular ela não abre. Toda vez que o app abre, a senha é pedida de novo.
extends Node

signal saiu(motivo: String)      # a nuvem não reconhece mais este celular: volta para a tela de entrada

const PROJ := "deadzone-dc8f2"
const KEY := "AIzaSyBBeQPtkKb2K1aH" + "-Ck_7FVYYBSnV-sFU6M"   # chave pública do Firebase do jogo (a mesma do jogo)
## serviço do jogo no Google Apps Script (o mesmo do código por e-mail): e-mail da equipe e tradução
const SERVICO := "https://script.google.com/macros/s/AKfycbxf_1pz3lg9F7m5zEpijvADDkZFRgmLYkBloT6x5MYkYz2bRp91wj0UabSqTFf2ko3_EQ/exec"
const ARQ := "user://painel.dat"

static var eu: Node              # a nuvem do app (main.gd cria)

var fs := "https://firestore.googleapis.com/v1/projects/" + PROJ + "/databases/(default)/documents"
var idk := "https://identitytoolkit.googleapis.com/v1/accounts:"
var tok := "https://securetoken.googleapis.com/v1/token?key=" + KEY
var servico := SERVICO
var teste := false

var email := ""                  # conta que entrou (só para mostrar)
var aparelho_nome := ""          # nome do celular ligado ao painel
var hora_dif := 0                # hora da nuvem - hora do celular (cabeçalho Date)
var _sessao := {}
var _idt := ""
var _idt_ate := 0.0
var _renovando := false


func _ready() -> void:
	eu = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in args():
		if a.begins_with("--teste_url="):       # testes no computador: servidor falso
			var u := a.substr(12)
			fs = u + "v1/projects/" + PROJ + "/databases/(default)/documents"
			idk = u + "v1/accounts:"
			tok = u + "v1/token?key=" + KEY
			servico = u + "exec"
			teste = true
		elif a.begins_with("--arq_sessao="):
			_arq_teste = a.substr(13)


var _arq_teste := ""

## opções de teste (servidor falso, arquivo da sessão, teclado...) só no computador (editor). No celular são ignoradas:
## outro app instalado consegue abrir o painel com opções na linha de comando, e um servidor falso pegaria a senha.
static func args() -> PackedStringArray:
	return (OS.get_cmdline_user_args() + OS.get_cmdline_args()) if OS.has_feature("editor") else PackedStringArray()

func _arq() -> String:
	return _arq_teste if _arq_teste != "" else ARQ


# ---------------- entrar ----------------
## entra com e-mail e senha. A senha certa só abre a porta: quem manda é a sessão guardada deste celular. Sem sessão
## guardada, liga o painel neste celular (se nenhum outro estiver ligado). {"ok": true} ou {"erro": texto}
func entrar(em: String, senha: String) -> Dictionary:
	em = em.strip_edges().to_lower()
	if em == "" or senha == "":
		return {"erro": "Preencha o e-mail e a senha."}
	var r := await _http(idk + "signInWithPassword?key=" + KEY, HTTPClient.METHOD_POST, _json(),
		JSON.stringify({"email": em, "password": senha, "returnSecureToken": true}))
	if int(r.code) != 200:
		var m := _msg(r.data)
		if int(r.code) == 0:
			return {"erro": "Sem internet. Confira a conexão e tente de novo."}
		if m.begins_with("TOO_MANY_ATTEMPTS"):
			return {"erro": "Muitas tentativas erradas. Espere alguns minutos."}
		if m.begins_with("USER_DISABLED"):
			return {"erro": "Esta conta foi desativada."}
		if m.begins_with("OPERATION_NOT_ALLOWED") or m.begins_with("PASSWORD_LOGIN_DISABLED"):
			return {"erro": "A entrada com e-mail e senha está desligada no Firebase."}
		return {"erro": "E-mail ou senha errados."}
	var d: Dictionary = r.data
	var uid := String(d.get("localId", ""))
	var novo_idt := String(d.get("idToken", ""))
	var novo_rt := String(d.get("refreshToken", ""))
	var auth_time := int(_jwt(novo_idt).get("auth_time", 0))
	# 0) e-mail confirmado: prova que quem entra é o dono da caixa de e-mail (as regras da nuvem exigem; sem isso,
	# quem soubesse o e-mail poderia criar uma conta com ele). Na primeira vez o Firebase manda o link de confirmação.
	if not bool(_jwt(novo_idt).get("email_verified", false)):
		var cv := await _http(idk + "sendOobCode?key=" + KEY, HTTPClient.METHOD_POST, _json(),
			JSON.stringify({"requestType": "VERIFY_EMAIL", "idToken": novo_idt}))
		if int(cv.code) == 0:
			return {"erro": "Sem internet. Confira a conexão e tente de novo."}
		if int(cv.code) != 200 and not _msg(cv.data).begins_with("TOO_MANY_ATTEMPTS"):
			return {"erro": "Não deu para mandar o link de confirmação do e-mail. Tente de novo."}
		return {"erro": "Falta confirmar o e-mail: abra o link que mandamos (veja o Spam) e toque em ENTRAR.",
			"confirmar": true}
	# 1) este celular já é o do painel: continua a sessão guardada
	_ler_sessao()
	if String(_sessao.get("uid", "")) == uid and String(_sessao.get("rt", "")) != "":
		var v := await _renovar()
		if v == -1:
			return {"erro": "Sem internet. Confira a conexão e tente de novo."}
		if v == 1:
			var a := await sou_admin()
			if a == 1:
				email = em
				aparelho_nome = String(_sessao.get("nome", OS.get_model_name()))
				return {"ok": true}
			if a == -1:
				return {"erro": "Sem internet. Confira a conexão e tente de novo."}
		_apagar_sessao()            # a sessão guardada não vale mais: tenta ligar de novo
	# 2) primeiro login neste celular: liga o painel aqui se nenhum outro celular estiver ligado
	_idt = novo_idt
	_idt_ate = _agora() + float(int(d.get("expiresIn", "3600"))) - 300.0
	var ap := await ler("painel/aparelho")
	var nome_cel := _nome_celular()
	if int(ap.code) == 404:
		var c := await criar("painel", "aparelho", {"auth_time": auth_time, "nome": nome_cel, "t": agora()})
		if int(c.code) == 200:
			_sessao = {"rt": novo_rt, "uid": uid, "email": em, "auth_time": auth_time, "nome": nome_cel}
			_gravar_sessao()
			email = em
			aparelho_nome = nome_cel
			return {"ok": true, "ligou": true}
		if int(c.code) == 0:
			_idt = ""
			return {"erro": "Sem internet. Confira a conexão e tente de novo."}
		ap = {"code": 200}          # outro celular ligou no mesmo instante
	if int(ap.code) == 200:
		# o painel já está ligado em outro celular: deixa o aviso no sino do celular certo e não entra
		await criar("painel_alertas", "", {"tipo": "login", "nome": nome_cel.left(60), "t": agora()})
		_idt = ""
		return {"erro": "Acesso negado: o painel está ligado em outro celular.", "trava": true}
	_idt = ""
	if int(ap.code) == 403:
		return {"erro": "Esta conta não tem acesso ao painel."}
	return {"erro": "Sem internet. Confira a conexão e tente de novo."}


## 1 = a nuvem reconhece a conta e este celular; 0 = não; -1 = sem resposta
func sou_admin() -> int:
	var r := await ler("painel/ok")
	if int(r.code) == 404 or int(r.code) == 200:
		return 1
	if int(r.code) == 401 or int(r.code) == 403:
		return 0
	return -1


## desliga este celular do painel (o próximo celular que entrar liga o painel nele) e sai
func desligar() -> bool:
	var r := await apagar("painel/aparelho")
	if int(r.code) != 200:
		return false
	_apagar_sessao()
	_idt = ""
	email = ""
	return true


## volta para a tela de entrada (a sessão deste celular continua guardada: só pede a senha de novo)
func sair() -> void:
	_idt = ""
	email = ""


func entrou() -> bool:
	return _idt != "" and email != ""


# ---------------- sessão guardada (cifrada com a chave deste aparelho) ----------------
func _chave() -> String:
	var id := OS.get_unique_id()
	if id == "":
		id = "sem-id"
	return ("dz-painel|" + id + "|" + OS.get_model_name() + "|" + PROJ).sha256_text()


func _ler_sessao() -> void:
	_sessao = {}
	if not FileAccess.file_exists(_arq()):
		return
	var f := FileAccess.open_encrypted_with_pass(_arq(), FileAccess.READ, _chave())
	if f == null:
		return                       # outra chave: o arquivo veio de outro celular
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if d is Dictionary:
		_sessao = d


func _gravar_sessao() -> void:
	var f := FileAccess.open_encrypted_with_pass(_arq(), FileAccess.WRITE, _chave())
	if f:
		f.store_string(JSON.stringify(_sessao))
		f.close()


func _apagar_sessao() -> void:
	_sessao = {}
	if FileAccess.file_exists(_arq()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_arq()))


func email_lembrado() -> String:
	_ler_sessao()
	return String(_sessao.get("email", ""))


func _nome_celular() -> String:
	var m := OS.get_model_name()
	return ("Computador" if m == "" or m == "GenericDevice" else m).left(60)


## token de acesso válido (renova com a sessão deste celular quando vence)
func token() -> String:
	if _idt != "" and _agora() < _idt_ate:
		return _idt
	if String(_sessao.get("rt", "")) == "":
		return _idt
	while _renovando:
		await get_tree().process_frame
	if _idt != "" and _agora() < _idt_ate:
		return _idt
	var v := await _renovar()
	if v == 0:
		_perdeu("A sessão deste celular acabou. Entre de novo.")
	return _idt


## 1 = renovou; 0 = a sessão não vale mais; -1 = sem internet
func _renovar() -> int:
	_renovando = true
	var r := await _http(tok, HTTPClient.METHOD_POST, PackedStringArray(["Content-Type: application/x-www-form-urlencoded"]),
		"grant_type=refresh_token&refresh_token=" + String(_sessao.get("rt", "")).uri_encode())
	_renovando = false
	var d: Dictionary = r.data
	if int(r.code) == 200 and d.has("id_token"):
		_idt = String(d.id_token)
		_idt_ate = _agora() + float(int(d.get("expires_in", "3600"))) - 300.0
		var rt := String(d.get("refresh_token", ""))
		if rt != "" and rt != String(_sessao.get("rt", "")):
			_sessao["rt"] = rt
			_gravar_sessao()
		return 1
	if int(r.code) == 0 or int(r.code) >= 500:
		return -1
	return 0


func _perdeu(motivo: String) -> void:
	if _idt == "" and email == "":
		return
	_idt = ""
	email = ""
	saiu.emit(motivo)


# ---------------- Firestore ----------------
## lê um documento: {"code", "campos" (já convertidos), "nome"}
func ler(caminho: String) -> Dictionary:
	var r := await _fs(fs + "/" + caminho, HTTPClient.METHOD_GET)
	var out := {"code": int(r.code), "campos": {}, "nome": ""}
	if int(r.code) == 200:
		out.campos = campos((r.data as Dictionary).get("fields", {}))
		out.nome = String((r.data as Dictionary).get("name", "")).get_file()
	return out


## grava os campos (cria ou troca). mascara: só esses campos (os da máscara que não vierem são apagados)
func gravar(caminho: String, c: Dictionary, mascara: Array = [], so_se_existe := false) -> Dictionary:
	var q := PackedStringArray()
	for k in mascara:
		q.append("updateMask.fieldPaths=" + String(k))
	if so_se_existe:
		q.append("currentDocument.exists=true")
	var url := fs + "/" + caminho + ("?" + "&".join(q) if not q.is_empty() else "")
	var r := await _fs(url, HTTPClient.METHOD_PATCH, JSON.stringify({"fields": valores(c)}))
	return {"code": int(r.code)}


## cria um documento (id "" = a nuvem escolhe): {"code", "id"}
func criar(colecao: String, id: String, c: Dictionary) -> Dictionary:
	var url := fs + "/" + colecao + ("?documentId=" + id.uri_encode() if id != "" else "")
	var r := await _fs(url, HTTPClient.METHOD_POST, JSON.stringify({"fields": valores(c)}))
	return {"code": int(r.code), "id": String((r.data as Dictionary).get("name", "")).get_file()}


func apagar(caminho: String) -> Dictionary:
	var r := await _fs(fs + "/" + caminho, HTTPClient.METHOD_DELETE)
	return {"code": int(r.code)}


## consulta (structuredQuery do Firestore): {"code", "docs": [{"id", "caminho", "campos"}]}
func consultar(q: Dictionary, pai := "") -> Dictionary:
	var url := fs + ("/" + pai if pai != "" else "") + ":runQuery"
	var r := await _fs(url, HTTPClient.METHOD_POST, JSON.stringify({"structuredQuery": q}))
	var docs := []
	if int(r.code) == 200:
		for e in (r.lista as Array):
			if e is Dictionary and (e as Dictionary).has("document"):
				var d: Dictionary = e.document
				docs.append({"id": String(d.get("name", "")).get_file(), "caminho": String(d.get("name", "")),
					"campos": campos(d.get("fields", {}))})
	return {"code": int(r.code), "docs": docs}


## lista uma coleção inteira (ou até max documentos), página por página
func listar(colecao: String, max_docs := 1000) -> Dictionary:
	var docs := []
	var pag := ""
	while docs.size() < max_docs:
		var url := fs + "/" + colecao + "?pageSize=300" + ("&pageToken=" + pag.uri_encode() if pag != "" else "")
		var r := await _fs(url, HTTPClient.METHOD_GET)
		if int(r.code) != 200:
			return {"code": int(r.code), "docs": docs}
		for d in ((r.data as Dictionary).get("documents", []) as Array):
			docs.append({"id": String(d.get("name", "")).get_file(), "caminho": String(d.get("name", "")),
				"campos": campos(d.get("fields", {}))})
		pag = String((r.data as Dictionary).get("nextPageToken", ""))
		if pag == "":
			break
	return {"code": 200, "docs": docs}


## quantos documentos (com filtro opcional, no formato "where" do structuredQuery); -1 = não deu
func contar(colecao: String, onde = null) -> int:
	var sq := {"from": [{"collectionId": colecao}]}
	if onde != null:
		sq["where"] = onde
	var corpo := {"structuredAggregationQuery": {"structuredQuery": sq, "aggregations": [{"alias": "n", "count": {}}]}}
	var r := await _fs(fs + ":runAggregationQuery", HTTPClient.METHOD_POST, JSON.stringify(corpo))
	if int(r.code) != 200:
		return -1
	for e in (r.lista as Array):
		if e is Dictionary and (e as Dictionary).has("result"):
			var f: Dictionary = (e.result as Dictionary).get("aggregateFields", {})
			return int(valor(f.get("n", {})))
	return -1


## filtros prontos para consultas
static func filtro(campo: String, op: String, v) -> Dictionary:
	return {"fieldFilter": {"field": {"fieldPath": campo}, "op": op, "value": valor_fs(v)}}


static func e_(filtros: Array) -> Dictionary:
	return {"compositeFilter": {"op": "AND", "filters": filtros}}


func _fs(url: String, metodo: int, corpo := "") -> Dictionary:
	var t := await token()
	var cab := _json()
	if t != "":
		cab.append("Authorization: Bearer " + t)
	elif not url.contains("?"):
		url += "?key=" + KEY
	var r := await _http(url, metodo, cab, corpo)
	if (int(r.code) == 401 or int(r.code) == 403) and t != "" and entrou():
		# recusado: confere se este celular ainda é o do painel (senão volta para a tela de entrada)
		if not url.ends_with("/painel/ok"):
			var a := await sou_admin()
			if a == 0:
				_perdeu("Este celular não está mais ligado ao painel.")
	return r


# ---------------- serviço do jogo (Apps Script): tradução e e-mail ----------------
## traduz textos (de "" = descobre a língua). Devolve a lista traduzida, ou [] se não deu
func traduzir(textos: Array, para: String, de := "") -> Array:
	var r := await chamar("traduzir", {"textos": textos, "para": para, "de": de})
	if bool(r.get("ok", false)) and r.get("textos") is Array and (r.textos as Array).size() == textos.size():
		return r.textos
	return []


## manda um e-mail da equipe (sai da conta Google do serviço do jogo). Devolve "" ou o erro
func mandar_email(para: String, assunto: String, texto: String) -> String:
	var r := await chamar("admin_email", {"para": para, "assunto": assunto, "texto": texto})
	if bool(r.get("ok", false)):
		return ""
	match String(r.get("erro", "")):
		"cota":
			return "O Google não deixa mandar mais e-mails hoje."
		"conta":
			return "O serviço não reconheceu o painel. Confira o passo do Apps Script."
		"pedido":
			return "E-mail inválido."
	return "Não foi possível mandar agora. Tente de novo."


func chamar(acao: String, q: Dictionary) -> Dictionary:
	var t := await token()
	if t == "":
		return {"ok": false, "erro": "conta"}
	q = q.duplicate()
	q["acao"] = acao
	q["token"] = t
	var h := HTTPRequest.new()
	h.timeout = 45.0
	h.max_redirects = 0
	add_child(h)
	if h.request(servico, _json(), HTTPClient.METHOD_POST, JSON.stringify(q)) != OK:
		h.queue_free()
		return {"ok": false, "erro": "rede"}
	var r: Array = await h.request_completed
	h.queue_free()
	var code := int(r[1])
	var corpo: PackedByteArray = r[3]
	if code in [301, 302, 303, 307, 308]:
		var para := ""
		for l in (r[2] as PackedStringArray):
			if l.to_lower().begins_with("location:"):
				para = l.substr(9).strip_edges()
		if para == "":
			return {"ok": false, "erro": "rede"}
		var g := HTTPRequest.new()
		g.timeout = 45.0
		add_child(g)
		if g.request(para) != OK:
			g.queue_free()
			return {"ok": false, "erro": "rede"}
		r = await g.request_completed
		g.queue_free()
		code = int(r[1])
		corpo = r[3]
	elif int(r[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "erro": "rede"}
	var d = JSON.parse_string(corpo.get_string_from_utf8())
	if code != 200 or not (d is Dictionary):
		return {"ok": false, "erro": "rede"}
	return d


# ---------------- valores do Firestore ----------------
## campos do Firestore → valores do Godot (timestamp vira segundos unix)
static func campos(f: Dictionary) -> Dictionary:
	var o := {}
	for k in f:
		o[k] = valor(f[k])
	return o


static func valor(v):
	if not (v is Dictionary):
		return null
	if v.has("stringValue"):
		return String(v.stringValue)
	if v.has("integerValue"):
		return int(v.integerValue)
	if v.has("booleanValue"):
		return bool(v.booleanValue)
	if v.has("doubleValue"):
		return float(v.doubleValue)
	if v.has("timestampValue"):
		return unix_de(String(v.timestampValue))
	if v.has("mapValue"):
		return campos((v.mapValue as Dictionary).get("fields", {}))
	if v.has("arrayValue"):
		var l := []
		for e in ((v.arrayValue as Dictionary).get("values", []) as Array):
			l.append(valor(e))
		return l
	return null


## valores do Godot → Firestore. Para gravar uma hora como timestamp: {"_ts": segundos}
static func valores(c: Dictionary) -> Dictionary:
	var o := {}
	for k in c:
		o[k] = valor_fs(c[k])
	return o


static func valor_fs(v) -> Dictionary:
	match typeof(v):
		TYPE_BOOL:
			return {"booleanValue": v}
		TYPE_INT:
			return {"integerValue": str(v)}
		TYPE_FLOAT:
			return {"doubleValue": v}
		TYPE_DICTIONARY:
			if (v as Dictionary).has("_ts"):
				return {"timestampValue": Time.get_datetime_string_from_unix_time(int(v._ts)) + "Z"}
			return {"mapValue": {"fields": valores(v)}}
		TYPE_ARRAY:
			var l := []
			for e in v:
				l.append(valor_fs(e))
			return {"arrayValue": {"values": l}}
	return {"stringValue": str(v)}


static func unix_de(s: String) -> int:
	# "2026-12-19T14:03:22.123456Z"
	var base := s.left(19)
	var t := Time.get_unix_time_from_datetime_string(base)
	return int(t)


# ---------------- peças ----------------
## hora certa (a da nuvem, pelo cabeçalho Date das respostas)
func agora() -> int:
	return int(Time.get_unix_time_from_system()) + hora_dif


func _agora() -> float:
	return Time.get_ticks_msec() / 1000.0


func _json() -> PackedStringArray:
	return PackedStringArray(["Content-Type: application/json"])


func _http(url: String, metodo: int, cab := PackedStringArray(), corpo := "") -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = 25.0
	add_child(h)
	if h.request(url, cab, metodo, corpo) != OK:
		h.queue_free()
		return {"code": 0, "data": {}, "lista": []}
	var r: Array = await h.request_completed
	h.queue_free()
	var code := int(r[1]) if int(r[0]) == HTTPRequest.RESULT_SUCCESS else 0
	if code > 0:
		_hora_do(r[2])
	var j := JSON.new()
	var d = j.data if j.parse((r[3] as PackedByteArray).get_string_from_utf8()) == OK else null
	return {"code": code, "data": d if d is Dictionary else {}, "lista": d if d is Array else []}


func _hora_do(cab: PackedStringArray) -> void:
	for c in cab:
		if not c.to_lower().begins_with("date:"):
			continue
		var p := c.substr(5).strip_edges().split(" ", false)
		if p.size() < 5:
			return
		var meses := ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
		var m := meses.find(p[2].to_lower().left(3))
		var hms := p[4].split(":")
		if m < 0 or hms.size() < 3 or not p[1].is_valid_int() or not p[3].is_valid_int():
			return
		var t := int(Time.get_unix_time_from_datetime_dict({"year": int(p[3]), "month": m + 1, "day": int(p[1]),
			"hour": int(hms[0]), "minute": int(hms[1]), "second": int(hms[2])}))
		if t > 1600000000:
			hora_dif = t - int(Time.get_unix_time_from_system())
		return


static func _jwt(t: String) -> Dictionary:
	var p := t.split(".")
	if p.size() < 2:
		return {}
	var s := p[1].replace("-", "+").replace("_", "/")
	while s.length() % 4 != 0:
		s += "="
	var d = JSON.parse_string(Marshalls.base64_to_raw(s).get_string_from_utf8())
	return d if d is Dictionary else {}


static func _msg(d) -> String:
	if d is Dictionary and d.get("error") is Dictionary:
		return String(d.error.get("message", ""))
	return ""
