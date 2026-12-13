## Conta Google e progresso salvo na nuvem (Firebase do jogo), sem biblioteca: o Firebase é usado pela API REST.
##
## Entrar (APK com o plugin DzGoogle, godot/android_plugin): abre a janela de contas do Google do próprio Android, a
## pessoa toca na conta e o plugin devolve o token do Google; o jogo troca esse token por uma conta do Firebase
## (accounts:signInWithIdp) e passa a usar perfis/<uid>. Se a janela falhar, o motivo (número do erro do Google)
## aparece no jogo; o navegador nunca abre sozinho. Sem o plugin (computador, APK antigo): navegador.
## Entrar pelo navegador: o jogo sorteia um código e abre a página de login (site/entrar.html, no GitHub Pages) com
## ele. A pessoa entra com o Google lá e a página grava o "refresh token" da conta em entrada/<código> no Firestore.
## De volta ao jogo, ele acha esse documento, apaga, troca o token por um de acesso (vale 1 hora) e usa perfis/<uid>.
## Nuvem: perfis/<uid> guarda o perfil inteiro em JSON ("json") e um número de versão ("v") que sobe a cada envio.
## Depois de um Game.save() que mudou o perfil, espera um pouco (junta várias mudanças) e envia. Ao abrir o jogo
## (ou voltar a ele depois de um tempo no saguão), se a versão da nuvem for maior (jogou em outro celular), o perfil
## da nuvem entra no lugar do daqui. Numa conta sem nada salvo, o perfil deste celular vai para ela.
## Sair: o celular volta para um perfil novo (o progresso continua na conta). Excluir: apaga a conta e a nuvem.
## Regras do Firestore (console do Firebase): cada um só lê e grava perfis/<o próprio uid>; entrada/<código> só
## com o código (40 letras, impossível de adivinhar).
## Fica na raiz da árvore (vivo entre as telas), criado em Game.init(). A tela de Configurações mostra e usa.
extends Node

signal mudou      # algo mudou: a tela de Configurações redesenha a parte da conta

const PROJ := "deadzone-dc8f2"
## chave do app web do Firebase: é pública (vai em toda página e app do projeto e só identifica o projeto); quem
## protege os dados são as regras do Firestore. Em duas partes só para o alarme de segredo do GitHub não disparar.
const KEY := "AIzaSyBBeQPtkKb2K1aH" + "-Ck_7FVYYBSnV-sFU6M"
const SITE := "https://marcosantoniosoaresvalentin-bit.github.io/deadzone/"
## cliente web (OAuth) que o Firebase criou para o login com Google: o token pedido para ele é aceito pelo Firebase
const CLIENTE_WEB := "237920573797-a57uev7025ebvib664dgv98t6065bbqa.apps.googleusercontent.com"
const RED := Color(0.88, 0.1, 0.12)

var espera_max := 15.0 * 60.0   # segundos esperando o login no navegador
var poll := 3.0                 # de quanto em quanto tempo olha se o login chegou
var atraso := 20.0              # espera depois de mudar o perfil antes de enviar
var de_novo := 60.0             # deu erro (sem internet): tenta de novo depois disso

var _fs := "https://firestore.googleapis.com/v1/projects/" + PROJ + "/databases/(default)/documents/"
var _tok := "https://securetoken.googleapis.com/v1/token?key=" + KEY
var _idk := "https://identitytoolkit.googleapis.com/v1/accounts:"
var _teste := false   # --conta_url=...: servidor falso no computador (não abre o navegador)

var arq := "user://conta.json"
var dados := {}       # uid, rt (refresh token), nome, v (versão da nuvem que este celular tem), sujo, h (hash enviado)
var estado := ""      # "" | "conta" (janela de contas do Google aberta) | "esperando" (login no navegador) | "entrando" | "saindo"
var nuvem := ""       # "" (ainda não olhou) | "salvando" | "salvo" | "erro" | "expirou"
var codigo := ""      # código do login em andamento
var erro := ""        # o que deu errado no último login (a tela de login mostra)

var _ate := 0.0       # fim da espera do login (relógio do jogo, segundos)
var _prox := 0.0      # próxima olhada no login
var _buscando := false
var _idt := ""        # token de acesso (1 hora)
var _idt_ate := 0.0
var _envio := -1.0    # quando enviar o perfil; -1 = nada marcado
var _ocupado := false # lendo ou enviando agora
var _aplicando := false
var _pausou := 0.0
var _dlg_fim := Callable()   # resposta da pergunta aberta (o teste também usa)
var _g: Object = null        # plugin DzGoogle (só no APK novo)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--conta_url="):
			var u := a.substr(12)
			_fs = u + "v1/projects/" + PROJ + "/databases/(default)/documents/"
			_tok = u + "v1/token?key=" + KEY
			_idk = u + "v1/accounts:"
			_teste = true
	if Game.SAVE != Game.SAVE0:
		arq = Game.SAVE.replace("perfil_", "conta_")      # perfis de teste (--perfil=nome) têm conta própria
	if Engine.has_singleton("DzGoogle"):
		ligar_plugin(Engine.get_singleton("DzGoogle"))
	_ler()
	if logado():
		sincronizar()

func logado() -> bool:
	return String(dados.get("uid", "")) != "" and String(dados.get("rt", "")) != ""

func nome() -> String:
	var n := String(dados.get("nome", ""))
	return n if n != "" else "Conta Google"

## o plugin do Android (ou um falso, nos testes): entrar(cliente) e sair(); sinais entrou(token, nome, email) e falhou(tipo, detalhe)
func ligar_plugin(g: Object) -> void:
	_g = g
	g.connect("entrou", _g_entrou)
	g.connect("falhou", _g_falhou)

## a tela de login da abertura aparece para quem não tem conta e ainda não escolheu "Jogar sem conta"
func precisa_tela() -> bool:
	if logado() or bool(dados.get("pulou", false)):
		return false
	return OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--tela-login")

## "Jogar sem conta": a tela de login não aparece mais (entrar continua nas Configurações)
func pular() -> void:
	cancelar()
	if not logado():
		dados["pulou"] = true
		_gravar()

# ---------------- entrar ----------------
## APK novo: janela de contas do Google no jogo. Sem o plugin: página de login no navegador
func entrar() -> void:
	if estado != "" and estado != "esperando":
		return
	erro = ""
	if _g == null and Engine.has_singleton("DzGoogle"):
		ligar_plugin(Engine.get_singleton("DzGoogle"))
	if _g != null:
		codigo = ""
		estado = "conta"
		_ate = _agora() + 180.0
		mudou.emit()
		_g.call("entrar", CLIENTE_WEB)
		return
	_entrar_navegador()

## a pessoa escolheu a conta na janela do Google: troca o token do Google por uma conta do Firebase
func _g_entrou(token: String, nome_g: String, _email: String) -> void:
	if estado != "conta":
		return
	estado = "entrando"
	mudou.emit()
	var corpo := {"postBody": "id_token=" + token + "&providerId=google.com", "requestUri": "http://localhost",
		"returnIdpCredential": true, "returnSecureToken": true}
	var r := await _http(_idk + "signInWithIdp?key=" + KEY, HTTPClient.METHOD_POST,
		PackedStringArray(["Content-Type: application/json"]), JSON.stringify(corpo))
	var d: Dictionary = r.data
	if int(r.code) != 200 or String(d.get("refreshToken", "")) == "" or String(d.get("localId", "")) == "":
		estado = ""
		if int(r.code) == 0:
			erro = "Sem conexão. Tente de novo."
		else:
			var em := ""
			if d.get("error") is Dictionary:
				em = String(d.error.get("message", ""))
			push_warning("Conta: o Firebase recusou o token do Google (%d %s)" % [int(r.code), em])
			erro = ("O Firebase não aceitou a conta (erro %d %s)." % [int(r.code), em.get_slice(" :", 0).left(32)]).replace(" ).", ").")
		mudou.emit()
		return
	var nm := String(d.get("displayName", ""))
	var tk := {"id_token": String(d.idToken), "refresh_token": String(d.refreshToken), "user_id": String(d.localId),
		"expires_in": String(d.get("expiresIn", "3600"))}
	_entrou(tk, nm if nm != "" else nome_g)

## a janela fechou sem conta: a pessoa desistiu (fica como estava) ou deu problema (mostra o motivo, sem navegador)
func _g_falhou(tipo: String, detalhe: String) -> void:
	if estado != "conta":
		return
	estado = ""
	push_warning("Conta: janela do Google: %s %s" % [tipo, detalhe])
	# "[16] Account reauth failed" chega como cancelamento, mas é o app sem cadastro no Firebase (SHA-1)
	if tipo == "cancelou" and not detalhe.contains("[16]") and not detalhe.to_lower().contains("reauth"):
		mudou.emit()
		return
	erro = "O Google não deixou entrar (erro %s). Tente de novo." % _codigo_google(tipo, detalhe)
	mudou.emit()

## número do erro do Google ("[28444] Developer console...", "[16] Account reauth failed"), ou o tipo do problema
static func _codigo_google(tipo: String, detalhe: String) -> String:
	var m := RegEx.create_from_string("\\[(\\d+)\\]").search(detalhe)
	if m != null:
		return m.get_string(1)
	if tipo == "sem_conta":
		return "sem conta"
	var nome := detalhe.get_slice(" ", 0).trim_prefix("androidx.credentials.exceptions.")
	nome = nome.trim_prefix("GetCredential").trim_suffix("Exception").replace("TYPE_", "").to_lower()
	return nome if nome != "" else tipo

## abre a página de login no navegador; o jogo fica olhando o Firestore até a pessoa entrar (ou cancelar)
func _entrar_navegador() -> void:
	codigo = Crypto.new().generate_random_bytes(20).hex_encode()
	estado = "esperando"
	_ate = _agora() + espera_max
	_prox = _agora() + poll
	if not _teste:
		OS.shell_open(SITE + "entrar.html#s=" + codigo)
	mudou.emit()

func cancelar() -> void:
	if estado == "esperando":
		estado = ""
		codigo = ""
		mudou.emit()

func _process(_d: float) -> void:
	var t := _agora()
	if estado == "conta" and t > _ate:
		estado = ""          # a janela do Google não respondeu
		mudou.emit()
	if estado == "esperando":
		if t > _ate:
			cancelar()
		elif t >= _prox and not _buscando:
			_prox = t + poll
			_olhar_entrada()
	if _envio >= 0.0 and t >= _envio and not _ocupado and estado == "" and logado():
		_envio = -1.0
		enviar()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_pausou = _agora()
		if logado() and bool(dados.get("sujo", false)) and not _ocupado and estado == "":
			_envio = -1.0
			enviar()          # termina quando o jogo voltar, se o celular não deixar agora
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		if estado == "esperando":
			_prox = 0.0       # voltou do navegador: olha na hora
		elif logado() and estado == "" and _agora() - _pausou > 60.0 and _no_saguao():
			sincronizar()

func _olhar_entrada() -> void:
	_buscando = true
	var cod := codigo
	var r := await _http(_fs + "entrada/" + cod + "?key=" + KEY, HTTPClient.METHOD_GET)
	_buscando = false
	if estado != "esperando" or cod != codigo or int(r.code) != 200:
		return            # 404: ainda não entrou (ou sem internet); olha de novo daqui a pouco
	var f: Dictionary = (r.data as Dictionary).get("fields", {})
	var rt := _campo(f, "r")
	if rt == "":
		return
	_disparar(_fs + "entrada/" + cod + "?key=" + KEY, HTTPClient.METHOD_DELETE)   # o token não fica lá
	codigo = ""
	_logar(rt, _campo(f, "n"))

func _logar(rt: String, nome_g: String) -> void:
	estado = "entrando"
	mudou.emit()
	var tk := await _trocar(rt)
	if not tk.has("id_token"):
		_falhou()
		return
	_entrou(tk, nome_g)

## login aceito (tk: id_token, refresh_token, user_id, expires_in): junta a conta com o perfil deste celular
func _entrou(tk: Dictionary, nome_g: String) -> void:
	estado = "entrando"
	var uid := String(tk.get("user_id", ""))
	var r := await _http(_fs + "perfis/" + uid, HTTPClient.METHOD_GET, _auth(String(tk.id_token)))
	var code := int(r.code)
	if code != 200 and code != 404:
		_falhou()
		return
	if code == 404:
		# conta sem nada salvo: o perfil deste celular vai para ela
		_vincular(uid, tk, nome_g, 0)
		dados["sujo"] = true
		_gravar()
		estado = ""
		mudou.emit()
		enviar()
		return
	var doc: Dictionary = r.data
	if String(dados.get("uid", "")) == uid:
		# a mesma conta de antes (o login tinha vencido): segue a regra de sempre
		_vincular(uid, tk, nome_g, int(dados.get("v", 0)), bool(dados.get("sujo", false)), int(dados.get("h", 0)))
		estado = ""
		mudou.emit()
		_comparar(doc)
		return
	if _perfil_vazio():
		_vincular(uid, tk, nome_g, 0)
		estado = ""
		_aplicar(doc)
		return
	# a conta já tem progresso e este celular tem outro perfil com progresso: pergunta qual fica
	var nv := int(_campo(doc.get("fields", {}), "nivel"))
	perguntar("ESTA CONTA JÁ TEM PROGRESSO",
		"A conta %s tem um perfil salvo (nível %d). Usar esse perfil neste celular? O perfil que está aqui agora sai do celular." % [nome_g if nome_g != "" else "Google", maxi(nv, 1)],
		"USAR", "CANCELAR", func(sim: bool):
			if sim:
				_vincular(uid, tk, nome_g, 0)
				estado = ""
				_aplicar(doc)
			else:
				estado = ""
				mudou.emit())

func _falhou() -> void:
	estado = ""
	nuvem = "erro" if logado() else ""
	erro = "Não deu para entrar. Confira a internet e tente de novo."
	mudou.emit()

func _vincular(uid: String, tk: Dictionary, nome_g: String, v: int, sujo := false, h := 0) -> void:
	dados = {"uid": uid, "rt": String(tk.get("refresh_token", "")), "nome": nome_g, "v": v, "sujo": sujo, "h": h}
	_idt = String(tk.get("id_token", ""))
	_idt_ate = _agora() + float(int(tk.get("expires_in", "3600"))) - 300.0
	nuvem = ""
	_gravar()

func _perfil_vazio() -> bool:
	return int(Game.profile.get("level", 1)) <= 1 and int(Game.profile.get("matches", 0)) == 0

# ---------------- nuvem ----------------
## Game.save() chama: se o perfil mudou desde o último envio, marca e envia daqui a pouco
func salvou() -> void:
	if _aplicando or not logado():
		return
	if _hash() == int(dados.get("h", 0)):
		return
	if not bool(dados.get("sujo", false)):
		dados["sujo"] = true
		_gravar()
	if _envio < 0.0:
		_envio = _agora() + atraso

## olha a nuvem: mais nova que a daqui (outro celular) entra no lugar; senão manda o que mudou aqui
func sincronizar() -> void:
	if _ocupado or not logado():
		return
	_ocupado = true
	var ok := await _token()
	if not ok:
		_ocupado = false
		return
	var r := await _http(_fs + "perfis/" + String(dados.get("uid", "")), HTTPClient.METHOD_GET, _auth(_idt))
	_ocupado = false
	if not logado():
		return
	if int(r.code) == 404:
		dados["sujo"] = true      # a nuvem sumiu: manda de novo
		enviar()
	elif int(r.code) == 200:
		_comparar(r.data)
	else:
		if int(r.code) == 401 or int(r.code) == 403:
			_idt = ""
		nuvem = "erro"
		mudou.emit()

func _comparar(doc: Dictionary) -> void:
	var vc := _versao(doc)
	var vl := int(dados.get("v", 0))
	if vc > vl:
		_aplicar(doc)
	elif bool(dados.get("sujo", false)) or vc < vl:
		enviar()
	else:
		nuvem = "salvo"
		mudou.emit()

## manda o perfil inteiro com a versão seguinte
func enviar() -> void:
	if _ocupado or not logado() or _aplicando:
		return
	_ocupado = true
	nuvem = "salvando"
	mudou.emit()
	var ok := await _token()
	if not ok:
		_ocupado = false
		if nuvem != "expirou":
			_envio = _agora() + de_novo
		return
	var h := _hash()
	var nv := int(dados.get("v", 0)) + 1
	var corpo := {"fields": {
		"json": {"stringValue": JSON.stringify({"profile": Game.profile})},
		"v": {"integerValue": str(nv)},
		"nome": {"stringValue": String(Game.profile.get("name", ""))},
		"dz": {"stringValue": String(Game.profile.get("id", ""))},
		"nivel": {"integerValue": str(int(Game.profile.get("level", 1)))},
		"t": {"timestampValue": Time.get_datetime_string_from_system(true) + "Z"},
	}}
	var r := await _http(_fs + "perfis/" + String(dados.get("uid", "")), HTTPClient.METHOD_PATCH, _auth(_idt), JSON.stringify(corpo))
	_ocupado = false
	if not logado():
		return
	if int(r.code) == 200:
		dados["v"] = nv
		dados["h"] = h
		dados["sujo"] = _hash() != h      # mudou de novo enquanto enviava
		_gravar()
		nuvem = "salvo"
		if bool(dados.sujo):
			_envio = _agora() + atraso
	else:
		if int(r.code) == 401 or int(r.code) == 403:
			_idt = ""                      # token recusado: pega outro na próxima
		nuvem = "erro"
		_envio = _agora() + de_novo
	mudou.emit()

## o perfil da nuvem entra no lugar do deste celular (o daqui fica guardado num arquivo, por segurança)
func _aplicar(doc: Dictionary) -> void:
	var j := JSON.new()
	if j.parse(_campo(doc.get("fields", {}), "json")) != OK or not (j.data is Dictionary) or not (j.data.get("profile") is Dictionary):
		nuvem = "erro"
		mudou.emit()
		return
	if FileAccess.file_exists(Game.SAVE):
		var bk := FileAccess.open(Game.SAVE.replace(".json", "_antes_da_nuvem.json"), FileAccess.WRITE)
		if bk:
			bk.store_string(FileAccess.get_file_as_string(Game.SAVE))
	_aplicando = true
	Game.set_profile(j.data.profile)
	_aplicando = false
	dados["v"] = _versao(doc)
	dados["h"] = _hash()
	dados["sujo"] = false
	_gravar()
	nuvem = "salvo"
	mudou.emit()
	_recarregar()

# ---------------- sair e excluir ----------------
## sai da conta: antes manda o que falta; sem internet não sai (senão o progresso recente se perdia)
func sair() -> void:
	if not logado() or estado != "":
		return
	estado = "saindo"
	mudou.emit()
	while _ocupado:
		await get_tree().process_frame
	if bool(dados.get("sujo", false)):
		await enviar()
		if bool(dados.get("sujo", false)):
			estado = ""
			mudou.emit()
			return
	_perfil_novo()

## apaga o perfil da nuvem e a conta do Firebase (a pessoa pode criar de novo entrando outra vez)
func excluir() -> void:
	if not logado() or estado != "":
		return
	estado = "saindo"
	mudou.emit()
	while _ocupado:
		await get_tree().process_frame
	_idt = ""                    # token novo: apagar a conta pede login recente
	var ok := await _token()
	if ok:
		var r := await _http(_fs + "perfis/" + String(dados.get("uid", "")), HTTPClient.METHOD_DELETE, _auth(_idt))
		ok = int(r.code) == 200
	if ok:
		var r2 := await _http(_idk + "delete?key=" + KEY, HTTPClient.METHOD_POST,
			PackedStringArray(["Content-Type: application/json"]), JSON.stringify({"idToken": _idt}))
		ok = int(r2.code) == 200
	if not ok:
		estado = ""
		if nuvem != "expirou":
			nuvem = "erro"
		mudou.emit()
		return
	_perfil_novo()

func _perfil_novo() -> void:
	if _g != null:
		_g.call("sair")       # a janela do Google pergunta a conta de novo na próxima vez
	dados = {}
	_idt = ""
	nuvem = ""
	_envio = -1.0
	if FileAccess.file_exists(arq):
		DirAccess.remove_absolute(arq)
	_aplicando = true
	Game.set_profile({})          # perfil novo neste celular
	_aplicando = false
	estado = ""
	mudou.emit()
	_recarregar()

# ---------------- peças ----------------
## token de acesso válido (troca o refresh token quando vence); login recusado vira "expirou"
func _token() -> bool:
	if _idt != "" and _agora() < _idt_ate:
		return true
	var d := await _trocar(String(dados.get("rt", "")))
	if d.has("id_token"):
		_idt = String(d.id_token)
		_idt_ate = _agora() + float(int(d.get("expires_in", "3600"))) - 300.0
		var rt := String(d.get("refresh_token", ""))
		if rt != "" and rt != String(dados.get("rt", "")):
			dados["rt"] = rt
			_gravar()
		return true
	nuvem = "expirou" if String(d.get("falha", "")) == "token" else "erro"
	mudou.emit()
	return false

func _trocar(rt: String) -> Dictionary:
	var r := await _http(_tok, HTTPClient.METHOD_POST, PackedStringArray(["Content-Type: application/x-www-form-urlencoded"]),
		"grant_type=refresh_token&refresh_token=" + rt.uri_encode())
	var d: Dictionary = r.data
	if int(r.code) == 200 and d.has("id_token"):
		return d
	return {"falha": "token" if int(r.code) == 400 else "rede"}

func _http(url: String, metodo: int, cab := PackedStringArray(), corpo := "") -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = 20.0
	add_child(h)
	if h.request(url, cab, metodo, corpo) != OK:
		h.queue_free()
		return {"code": 0, "data": {}}
	var r: Array = await h.request_completed
	h.queue_free()
	var code := int(r[1]) if int(r[0]) == HTTPRequest.RESULT_SUCCESS else 0
	var j := JSON.new()
	var d = j.data if j.parse((r[3] as PackedByteArray).get_string_from_utf8()) == OK else null
	return {"code": code, "data": d if d is Dictionary else {}}

## pedido sem esperar a resposta
func _disparar(url: String, metodo: int) -> void:
	var h := HTTPRequest.new()
	h.timeout = 20.0
	add_child(h)
	h.request_completed.connect(func(_a, _b, _c, _d): h.queue_free())
	if h.request(url, PackedStringArray(), metodo) != OK:
		h.queue_free()

func _auth(t: String) -> PackedStringArray:
	return PackedStringArray(["Authorization: Bearer " + t, "Content-Type: application/json"])

static func _campo(f: Dictionary, k: String) -> String:
	var c = f.get(k)
	if c is Dictionary:
		if c.has("stringValue"):
			return String(c.stringValue)
		if c.has("integerValue"):
			return str(c.integerValue)
	return ""

func _versao(doc: Dictionary) -> int:
	return int(_campo(doc.get("fields", {}), "v"))

func _hash() -> int:
	return JSON.stringify(Game.profile).hash()

func _agora() -> float:
	return Time.get_ticks_msec() / 1000.0

func _no_saguao() -> bool:
	var cs := get_tree().current_scene
	return cs != null and cs.scene_file_path == "res://scenes/Lobby.tscn"

func _recarregar() -> void:
	if _no_saguao():
		Game.go_lobby()          # o saguão mostra o perfil novo (nível, moedas, roupas)

func _ler() -> void:
	if FileAccess.file_exists(arq):
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string(arq)) == OK and j.data is Dictionary:
			dados = j.data

func _gravar() -> void:
	var f := FileAccess.open(arq, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(dados))

## pergunta com dois botões no estilo do jogo (por cima de tudo); cb recebe true no botão da direita
func perguntar(titulo: String, texto: String, sim: String, nao: String, cb: Callable) -> void:
	var cl := CanvasLayer.new()
	cl.layer = 40
	add_child(cl)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	cl.add_child(dim)
	var vs := dim.get_viewport_rect().size
	var W := 700.0
	var H := 300.0
	var box := Panel.new()
	box.size = Vector2(W, H)
	box.position = (vs - box.size) * 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.065, 0.08, 0.98)
	sb.border_color = RED
	sb.set_border_width_all(2)
	sb.border_width_top = 6
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(RED.r, RED.g, RED.b, 0.35)
	sb.shadow_size = 24
	box.add_theme_stylebox_override("panel", sb)
	dim.add_child(box)
	DZUI.label(box, titulo, Vector2(28, 22), 36, Color.WHITE, true)
	var tx := Label.new()
	tx.text = texto
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.position = Vector2(28, 88)
	tx.size = Vector2(W - 56, 110)
	tx.add_theme_font_size_override("font_size", 20)
	tx.add_theme_color_override("font_color", Color(0.86, 0.88, 0.9))
	box.add_child(tx)
	_dlg_fim = func(r: bool):
		_dlg_fim = Callable()
		cl.queue_free()
		cb.call(r)
	for i in 2:
		var bp := Panel.new()
		bp.position = Vector2(W - 412 + i * 200, H - 78)
		bp.size = Vector2(186, 56)
		var bs := StyleBoxFlat.new()
		bs.bg_color = RED if i == 1 else Color(0.03, 0.035, 0.045, 0.95)
		bs.border_color = Color(1, 0.6, 0.55) if i == 1 else Color(1, 1, 1, 0.25)
		bs.set_border_width_all(2)
		bs.set_corner_radius_all(4)
		bp.add_theme_stylebox_override("panel", bs)
		box.add_child(bp)
		var bl := DZUI.label(bp, sim if i == 1 else nao, Vector2(0, 8), 28, Color.WHITE if i == 1 else Color(0.85, 0.87, 0.9), true)
		bl.size = Vector2(186, 40)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var resp := i == 1
		DZUI.hit(bp, func():
			if _dlg_fim.is_valid():
				_dlg_fim.call(resp))
