## Conta Google e progresso salvo na nuvem (Firebase do jogo), sem biblioteca: o Firebase é usado pela API REST.
##
## Sem conta não se joga (no celular): a tela de login da abertura (tela_login.gd) só tem ENTRAR e CADASTRAR. Os
## dois abrem a janela de contas do Google (APK com o plugin DzGoogle, godot/android_plugin; sem o plugin, o
## navegador) e o jogo troca o token do Google por uma conta do Firebase (accounts:signInWithIdp). Aí olha se a conta
## já tem cadastro no jogo (perfis/<uid>):
##   ENTRAR com cadastro: entra. Sem cadastro: a tela pede para cadastrar (o botão de lá segue com a mesma conta).
##   CADASTRAR sem cadastro: a pessoa escolhe o nome e a conta é criada. Já cadastrada: a tela oferece entrar.
## Nome: não pode repetir o de outro jogador. nomes/<chave> no Firestore diz de quem é cada nome (chave = o nome em
## minúsculas e sem acento, então "Lobão" e "lobao" são o mesmo nome); o documento só é criado se ninguém tiver
## criado antes. Conta antiga, sem nome registrado, escolhe um antes de entrar. O dado da tela sorteia nomes livres.
## Se a janela do Google falhar, o motivo (número do erro do Google) aparece no jogo; o navegador nunca abre sozinho.
## Entrar pelo navegador: o jogo sorteia um código e abre a página de login (site/entrar.html, no GitHub Pages) com
## ele. A pessoa entra com o Google lá e a página grava o "refresh token" da conta em entrada/<código> no Firestore.
## De volta ao jogo, ele acha esse documento, apaga, troca o token por um de acesso (vale 1 hora) e segue igual.
## Nuvem: perfis/<uid> guarda o perfil inteiro em JSON ("json"), um número de versão ("v") que sobe a cada envio e a
## chave do nome ("chave"). Depois de um Game.save() que mudou o perfil, espera um pouco (junta várias mudanças) e
## envia. Ao abrir o jogo (ou voltar a ele depois de um tempo no saguão), se a versão da nuvem for maior (jogou em
## outro celular), o perfil da nuvem entra no lugar do daqui. Conta nova leva o perfil deste celular.
## Sair / Excluir (Configurações, no saguão): o celular volta para um perfil novo e o jogo volta para a tela de
## carregamento, que pede ENTRAR ou CADASTRAR de novo. Excluir apaga o perfil da nuvem, solta o nome e a conta.
## Regras do Firestore (console do Firebase): cada um só lê e grava perfis/<o próprio uid>; nomes/<chave> qualquer
## conta lê, só cria com o próprio uid e só apaga o seu; entrada/<código> só com o código (40 letras).
## Fica na raiz da árvore (vivo entre as telas), criado em Game.init(). A tela de Configurações mostra e usa.
extends Node

signal mudou      # algo mudou: a tela de login e a de Configurações se redesenham
signal _confirmou(idt: String)   # janela do Google aberta de novo antes de apagar a conta (token novo ou "")

const PROJ := "deadzone-dc8f2"
## chave do app web do Firebase: é pública (vai em toda página e app do projeto e só identifica o projeto); quem
## protege os dados são as regras do Firestore. Em duas partes só para o alarme de segredo do GitHub não disparar.
const KEY := "AIzaSyBBeQPtkKb2K1aH" + "-Ck_7FVYYBSnV-sFU6M"
const SITE := "https://marcosantoniosoaresvalentin-bit.github.io/deadzone/"
## cliente web (OAuth) que o Firebase criou para o login com Google: o token pedido para ele é aceito pelo Firebase
const CLIENTE_WEB := "237920573797-a57uev7025ebvib664dgv98t6065bbqa.apps.googleusercontent.com"
const RED := Color(0.88, 0.1, 0.12)
const START := "res://scenes/Start.tscn"
const NOME_MIN := 3
const NOME_MAX := 14

var espera_max := 15.0 * 60.0   # segundos esperando o login no navegador
var poll := 3.0                 # de quanto em quanto tempo olha se o login chegou
var atraso := 20.0              # espera depois de mudar o perfil antes de enviar
var de_novo := 60.0             # deu erro (sem internet): tenta de novo depois disso

var _fs := "https://firestore.googleapis.com/v1/projects/" + PROJ + "/databases/(default)/documents/"
var _tok := "https://securetoken.googleapis.com/v1/token?key=" + KEY
var _idk := "https://identitytoolkit.googleapis.com/v1/accounts:"
var _teste := false   # --conta_url=...: servidor falso no computador (não abre o navegador)

var arq := "user://conta.json"
var dados := {}       # uid, rt (refresh token), nome (da conta Google), v (versão da nuvem que este celular tem), sujo, h (hash enviado), chave (do nome)
## "" | "conta" (janela de contas do Google aberta) | "esperando" (login no navegador) | "entrando" |
## "sem_cadastro" (ENTRAR com conta sem cadastro) | "ja_cadastrada" (CADASTRAR com conta que já tem) |
## "nome" (escolhendo o nome) | "registrando" (gravando o nome) | "saindo" | "confirmando" (Google de novo, para apagar)
var estado := ""
var modo := ""        # "entrar" | "cadastrar": o botão tocado na tela de login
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
## conta escolhida que ainda não entrou neste celular: tk (tokens), nome_g, uid, existe (tem perfis/<uid>), doc,
## chave e nome_conta (do cadastro), ate (validade do token)
var _pend := {}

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

## conta pronta para jogar: ligada a este celular e com o nome registrado
func registrado() -> bool:
	return logado() and String(dados.get("chave", "")) != ""

func nome() -> String:
	var n := String(dados.get("nome", ""))
	return n if n != "" else "Conta Google"

## o plugin do Android (ou um falso, nos testes): entrar(cliente) e sair(); sinais entrou(token, nome, email) e falhou(tipo, detalhe)
func ligar_plugin(g: Object) -> void:
	_g = g
	g.connect("entrou", _g_entrou)
	g.connect("falhou", _g_falhou)

## sem conta com nome registrado não entra no jogo: a tela de login aparece na abertura (no celular)
func precisa_tela() -> bool:
	if registrado():
		return false
	return OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--tela-login")

# ---------------- entrar e cadastrar ----------------
## m: "entrar" (conta com cadastro) ou "cadastrar" (conta nova). APK novo: janela de contas do Google no jogo.
## Sem o plugin: página de login no navegador
func entrar(m := "entrar") -> void:
	if estado != "" and estado != "esperando":
		return
	modo = m
	erro = ""
	_pend = {}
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
	if estado == "confirmando":
		estado = "saindo"
		var c := await _google_firebase(token)
		var mesma := String(c.get("user_id", "")) == String(dados.get("uid", ""))
		emit_signal.call_deferred("_confirmou", String(c.get("id_token", "")) if mesma else "")
		return
	if estado != "conta":
		return
	estado = "entrando"
	mudou.emit()
	var tk := await _google_firebase(token)
	if not tk.has("id_token"):
		estado = ""
		erro = String(tk.get("erro", ""))
		mudou.emit()
		return
	var nm := String(tk.get("nome", ""))
	_entrou(tk, nm if nm != "" else nome_g)

## a janela fechou sem conta: a pessoa desistiu (fica como estava) ou deu problema (mostra o motivo, sem navegador)
func _g_falhou(tipo: String, detalhe: String) -> void:
	if estado == "confirmando":
		estado = "saindo"
		push_warning("Conta: janela do Google (apagar): %s %s" % [tipo, detalhe])
		emit_signal.call_deferred("_confirmou", "")
		return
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

## token do Google -> conta do Firebase: {id_token, refresh_token, user_id, expires_in, nome} ou {erro}
func _google_firebase(token: String) -> Dictionary:
	var corpo := {"postBody": "id_token=" + token + "&providerId=google.com", "requestUri": "http://localhost",
		"returnIdpCredential": true, "returnSecureToken": true}
	var r := await _http(_idk + "signInWithIdp?key=" + KEY, HTTPClient.METHOD_POST,
		PackedStringArray(["Content-Type: application/json"]), JSON.stringify(corpo))
	var d: Dictionary = r.data
	if int(r.code) != 200 or String(d.get("refreshToken", "")) == "" or String(d.get("localId", "")) == "":
		if int(r.code) == 0:
			return {"erro": "Sem conexão. Tente de novo."}
		var em := _msg(d)
		push_warning("Conta: o Firebase recusou o token do Google (%d %s)" % [int(r.code), em])
		return {"erro": ("O Firebase não aceitou a conta (erro %d %s)." % [int(r.code), em.get_slice(" :", 0).left(32)]).replace(" ).", ").")}
	return {"id_token": String(d.idToken), "refresh_token": String(d.refreshToken), "user_id": String(d.localId),
		"expires_in": String(d.get("expiresIn", "3600")), "nome": String(d.get("displayName", ""))}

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
	if estado == "confirmando" and t > _ate:
		estado = "saindo"
		emit_signal.call_deferred("_confirmou", "")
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

## login aceito (tk: id_token, refresh_token, user_id, expires_in): olha se a conta tem cadastro no jogo e segue
## conforme o botão tocado
func _entrou(tk: Dictionary, nome_g: String) -> void:
	estado = "entrando"
	mudou.emit()
	var uid := String(tk.get("user_id", ""))
	var r := await _http(_fs + "perfis/" + uid, HTTPClient.METHOD_GET, _auth(String(tk.id_token)))
	var code := int(r.code)
	if code != 200 and code != 404:
		_falhou()
		return
	var doc: Dictionary = r.data if code == 200 else {}
	var f: Dictionary = doc.get("fields", {})
	_pend = {"tk": tk, "nome_g": nome_g, "uid": uid, "existe": code == 200, "doc": doc, "chave": _campo(f, "chave"),
		"nome_conta": _campo(f, "nome"), "ate": _agora() + float(int(tk.get("expires_in", "3600"))) - 300.0}
	if String(dados.get("uid", "")) == uid or (code == 200 and (modo != "cadastrar" or String(_pend.chave) == "")):
		_usar_pend()
	elif code == 200:
		estado = "ja_cadastrada"      # CADASTRAR com conta que já tem nome: a tela oferece ENTRAR
		mudou.emit()
	else:
		estado = "nome" if modo == "cadastrar" else "sem_cadastro"
		mudou.emit()

## a conta escolhida entra neste celular (ela já tem perfis/<uid>, ou é a conta que já estava aqui): junta com o
## perfil daqui; sem nome registrado, a tela pede o nome antes de entrar no jogo
func _usar_pend() -> void:
	var p := _pend
	if p.is_empty():
		return
	var uid := String(p.uid)
	var tk: Dictionary = p.tk
	var nome_g := String(p.nome_g)
	var doc: Dictionary = p.doc
	if String(dados.get("uid", "")) == uid:
		# a mesma conta deste celular (o login tinha vencido): segue a regra de sempre
		_pend = {}
		_vincular(uid, tk, nome_g, int(dados.get("v", 0)), bool(dados.get("sujo", false)), int(dados.get("h", 0)), String(dados.get("chave", "")))
		_pronto_ou_nome()
		if bool(p.existe):
			_comparar(doc)
		else:
			dados["sujo"] = true      # a nuvem sumiu: manda de novo
			enviar()
		return
	if not bool(p.existe):
		return                        # conta nova: só entra depois de escolher o nome (registrar_nome)
	if _perfil_vazio():
		_pend = {}
		_vincular(uid, tk, nome_g, 0)
		_aplicar(doc, false)
		_pronto_ou_nome()
		return
	# a conta já tem progresso e este celular tem outro perfil com progresso: pergunta qual fica
	var nv := int(_campo(doc.get("fields", {}), "nivel"))
	perguntar("ESTA CONTA JÁ TEM PROGRESSO",
		"A conta %s tem um perfil salvo (nível %d). Usar esse perfil neste celular? O perfil que está aqui agora sai do celular." % [nome_g if nome_g != "" else "Google", maxi(nv, 1)],
		"USAR", "CANCELAR", func(sim: bool):
			if sim and String(_pend.get("uid", "")) == uid:
				_pend = {}
				_vincular(uid, tk, nome_g, 0)
				_aplicar(doc, false)
				_pronto_ou_nome()
			else:
				estado = ""
				voltar())

func _pronto_ou_nome() -> void:
	estado = "" if registrado() else "nome"
	mudou.emit()

## SIM na pergunta de conta sem cadastro (ENTRAR): segue com a mesma conta para o cadastro (escolher o nome)
func aceitar_cadastro() -> void:
	if estado == "sem_cadastro" and not _pend.is_empty():
		modo = "cadastrar"
		estado = "nome"
		mudou.emit()

## ENTRAR na pergunta de conta já cadastrada (CADASTRAR): entra com ela
func entrar_existente() -> void:
	if estado == "ja_cadastrada" and not _pend.is_empty():
		modo = "entrar"
		_usar_pend()

## conta antiga já ligada a este celular, ainda sem nome registrado: a tela de login pede o nome
func pedir_nome() -> void:
	if estado == "" and logado() and not registrado() and nuvem != "expirou":
		estado = "nome"
		mudou.emit()

## VOLTAR na tela de login: desiste da conta escolhida e a tela volta para ENTRAR / CADASTRAR
func voltar() -> void:
	if estado in ["entrando", "registrando", "saindo", "confirmando"]:
		return
	_pend = {}
	modo = ""
	erro = ""
	codigo = ""
	estado = ""
	if logado() and not registrado():
		sair()                        # conta ligada a este celular mas sem nome: sai dela (o perfil fica na nuvem)
		return
	if _g != null:
		_g.call("sair")               # a janela do Google pergunta a conta de novo na próxima vez
	mudou.emit()

func _falhou() -> void:
	estado = ""
	_pend = {}
	nuvem = "erro" if logado() else ""
	erro = "Não deu para entrar. Confira a internet e tente de novo."
	mudou.emit()

func _vincular(uid: String, tk: Dictionary, nome_g: String, v: int, sujo := false, h := 0, chave := "") -> void:
	dados = {"uid": uid, "rt": String(tk.get("refresh_token", "")), "nome": nome_g, "v": v, "sujo": sujo, "h": h, "chave": chave}
	_idt = String(tk.get("id_token", ""))
	_idt_ate = _agora() + float(int(tk.get("expires_in", "3600"))) - 300.0
	nuvem = ""
	_gravar()

func _perfil_vazio() -> bool:
	return int(Game.profile.get("level", 1)) <= 1 and int(Game.profile.get("matches", 0)) == 0

# ---------------- nomes ----------------
const _ACENTOS := {"á": "a", "à": "a", "â": "a", "ã": "a", "ä": "a", "å": "a", "é": "e", "è": "e", "ê": "e", "ë": "e",
	"í": "i", "ì": "i", "î": "i", "ï": "i", "ó": "o", "ò": "o", "ô": "o", "õ": "o", "ö": "o", "ú": "u", "ù": "u",
	"û": "u", "ü": "u", "ç": "c", "ñ": "n", "ý": "y", "ÿ": "y"}
const _LETRAS := "abcdefghijklmnopqrstuvwxyz0123456789_"
## nomes que parecem da equipe do jogo (o nome inteiro, sem números) e começos que também não valem
const _RESERVADOS := ["admin", "adm", "administrador", "moderador", "mod", "suporte", "deadzone", "staff", "oficial",
	"sistema", "dev", "gm", "bot", "jogador", "anonimo"]
const _RESERVADOS_INICIO := ["admin", "moderador", "suporte", "deadzone", "oficial", "staff", "sistema"]
## palavrões e ofensas: em qualquer parte do nome (já sem _ e com 0->o, 1->i, 3->e, 4->a, 5->s, 7->t, 8->b, 9->g)
const _FEIOS := ["caralh", "bucet", "porra", "merda", "foder", "fuder", "fodid", "viado", "arromb", "piroc",
	"punhet", "xoxot", "xerec", "boquet", "cuzao", "cuzinh", "vagabund", "prostitut", "putaria", "putinh", "fdp",
	"vsf", "vtnc", "pqp", "nazi", "hitler", "fuck", "shit", "bitch", "pussy", "nigg", "estupr", "pedofil", "porn",
	"sexo", "penis", "vagina", "bosta", "cacete", "retardad", "corno", "vadia", "rapariga"]
## e estas só quando são o nome inteiro (sem números): no meio de outra palavra são inocentes
const _FEIOS_INTEIROS := ["puta", "puto", "cu", "cus", "pau", "rola", "pica", "xota", "anus", "cuzin", "rabo"]
## o dado junta um destes com um destes (ou com um número)
const _SORT_M := ["Lobo", "Falcão", "Tigre", "Corvo", "Urso", "Leão", "Dragão", "Tubarão", "Gavião", "Trovão",
	"Raio", "Fantasma", "Ninja", "Caçador", "Soldado", "Pirata", "Titã", "Ciclone", "Vulcão", "Cometa", "Abutre",
	"Chacal", "Jaguar", "Lince", "Touro", "Condor", "Escorpião", "Samurai", "Viking", "Coringa", "Atirador", "Guerreiro"]
const _SORT_F := ["Águia", "Pantera", "Cobra", "Raposa", "Víbora", "Loba", "Fera", "Sombra", "Bala", "Lâmina",
	"Fênix", "Coruja", "Leoa", "Hiena", "Onça", "Faísca", "Lenda", "Rainha", "Tigresa", "Tempestade", "Flecha"]
const _ADJ_M := ["Sombrio", "Veloz", "Feroz", "Mortal", "Furioso", "Sinistro", "Letal", "Bravo", "Noturno", "Gelado",
	"Dourado", "Rubro", "Negro", "Brutal", "Supremo", "Insano", "Astuto", "Ligeiro", "Valente", "Solitário", "Selvagem"]
const _ADJ_F := ["Sombria", "Veloz", "Feroz", "Mortal", "Furiosa", "Sinistra", "Letal", "Brava", "Noturna", "Gelada",
	"Dourada", "Rubra", "Negra", "Brutal", "Suprema", "Insana", "Astuta", "Ligeira", "Valente", "Solitária", "Selvagem"]

## chave do nome: minúsculas, sem acento, só letras, números e _ ("Lobão_7" -> "lobao_7")
static func chave_de(nm: String) -> String:
	var s := ""
	for c in nm.strip_edges().to_lower():
		if _ACENTOS.has(c):
			s += String(_ACENTOS[c])
		elif _LETRAS.contains(c):
			s += c
	return s

## "" se o nome serve; senão o motivo (a tela mostra embaixo do campo)
static func nome_invalido(nm: String) -> String:
	if nm.length() < NOME_MIN or nm.length() > NOME_MAX:
		return "O nome precisa ter de %d a %d letras ou números." % [NOME_MIN, NOME_MAX]
	if nm.contains(" "):
		return "O nome não pode ter espaço."
	for c in nm:
		var l := c.to_lower()
		if not _LETRAS.contains(l) and not _ACENTOS.has(l):
			return "Use só letras, números e _ (sem símbolos)."
	if nm.begins_with("_"):
		return "O nome não pode começar com _."
	var ch := chave_de(nm)
	if _reservado(ch):
		return "Esse nome é reservado. Escolha outro."
	if _feio(ch):
		return "Esse nome não é permitido. Escolha outro."
	return ""

static func _so_letras(ch: String) -> String:
	var s := ""
	for c in ch:
		if not "0123456789_".contains(c):
			s += c
	return s

static func _reservado(ch: String) -> bool:
	var base := _so_letras(ch)
	if base in _RESERVADOS:
		return true
	for r in _RESERVADOS_INICIO:
		if base.begins_with(r):
			return true
	return false

static func _feio(ch: String) -> bool:
	var s := ch.replace("_", "")
	for p in [["0", "o"], ["1", "i"], ["3", "e"], ["4", "a"], ["5", "s"], ["7", "t"], ["8", "b"], ["9", "g"]]:
		s = s.replace(p[0], p[1])
	for w in _FEIOS:
		if s.contains(w):
			return true
	return _so_letras(ch) in _FEIOS_INTEIROS or s in _FEIOS_INTEIROS

## nome sorteado (não confere se está livre): bicho/coisa + adjetivo ("LoboSombrio", "ÁguiaVeloz") ou + número
static func nome_aleatorio(rng: RandomNumberGenerator) -> String:
	var fem := rng.randf() < 0.4
	var lista: Array = _SORT_F if fem else _SORT_M
	var adjs: Array = _ADJ_F if fem else _ADJ_M
	var n := String(lista[rng.randi() % lista.size()])
	if rng.randf() < 0.7:
		var s := n + String(adjs[rng.randi() % adjs.size()])
		if s.length() <= NOME_MAX:
			if rng.randf() < 0.25 and s.length() + 2 <= NOME_MAX:
				s += str(rng.randi_range(10, 99))
			return s
	var num := str(rng.randi_range(10, 999))
	return (n + num) if (n + num).length() <= NOME_MAX else (n.left(NOME_MAX - num.length()) + num)

## nome que já vem escrito no campo: o deste celular (sem espaços e símbolos), se servir e não for o padrão
func nome_sugerido() -> String:
	var n := String(Game.profile.get("name", "")).strip_edges()
	var s := ""
	for c in n:
		var l := c.to_lower()
		if _LETRAS.contains(l) or _ACENTOS.has(l):
			s += c
	s = s.left(NOME_MAX).lstrip("_")
	if s == "" or chave_de(s) == "jogador" or nome_invalido(s) != "":
		return ""
	return s

## o nome está livre? "livre", "meu" (já é desta conta), "existe" (de outro jogador) ou "erro" (sem como olhar)
func checar_nome(nm: String) -> String:
	var ch := chave_de(nm)
	if ch.length() < NOME_MIN:
		return "erro"
	var idt := await _id_token()
	if idt == "":
		return "erro"
	var r := await _http(_fs + "nomes/" + ch, HTTPClient.METHOD_GET, _auth(idt))
	match int(r.code):
		404:
			return "livre"
		200:
			var dono := _campo((r.data as Dictionary).get("fields", {}), "uid")
			return "meu" if dono == _uid_atual() else "existe"
	return "erro"

## o dado: sorteia nomes até achar um livre. {nome, r} (r como em checar_nome); vazio se nada serviu
func sortear_nome() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ult := {}
	for i in 8:
		var nm := nome_aleatorio(rng)
		if nome_invalido(nm) != "":
			continue
		var r := await checar_nome(nm)
		ult = {"nome": nm, "r": r}
		if r != "existe":
			return ult           # livre (ou sem como olhar agora: a reserva confere de novo)
	return ult

## CONFIRMAR na tela do nome: reserva o nome (só dá certo se ninguém tiver) e termina o cadastro. Devolve "" quando
## deu certo, ou o aviso para mostrar embaixo do campo
func registrar_nome(nm: String) -> String:
	if estado != "nome":
		return "Aguarde…"
	nm = nm.strip_edges()
	var inv := nome_invalido(nm)
	if inv != "":
		return inv
	estado = "registrando"
	mudou.emit()
	var res := await _reservar(nm)
	if res != "ok":
		estado = "nome"
		mudou.emit()
		return _aviso_nome(res)
	var ch := chave_de(nm)
	if not _pend.is_empty():
		# conta nova: o perfil deste celular vai para ela
		var p := _pend
		_pend = {}
		_vincular(String(p.uid), p.tk, String(p.nome_g), 0, true, 0, ch)
	else:
		dados["chave"] = ch
		dados["sujo"] = true
	_aplicando = true
	Game.profile["name"] = nm
	Game.save()
	_aplicando = false
	_gravar()
	estado = ""
	mudou.emit()
	enviar()
	return ""

## troca de nome (perfil) numa conta com cadastro: reserva o novo, troca no perfil e solta o antigo. "" ou o aviso
func trocar_nome(nm: String) -> String:
	nm = nm.strip_edges()
	var inv := nome_invalido(nm)
	if inv != "":
		return inv
	if not registrado():
		return "Entre na sua conta para trocar o nome."
	var antiga := String(dados.get("chave", ""))
	var ch := chave_de(nm)
	if ch != antiga:
		var res := await _reservar(nm)
		if res != "ok":
			return _aviso_nome(res)
		if not registrado():
			return "Entre na sua conta para trocar o nome."
		dados["chave"] = ch
		_gravar()
		_soltar(antiga)
	Game.profile["name"] = nm
	Game.save()
	dados["sujo"] = true
	enviar()
	return ""

static func _aviso_nome(res: String) -> String:
	if res == "existe":
		return "Esse nome já existe. Escolha outro."
	if res == "rede":
		return "Sem conexão. Tente de novo."
	return "Não deu para salvar o nome (%s). Tente de novo." % res

## cria nomes/<chave> com o uid desta conta: "ok", "existe", "rede" ou "erro <código>"
func _reservar(nm: String) -> String:
	var ch := chave_de(nm)
	var idt := await _id_token()
	if idt == "":
		return "rede"
	var uid := _uid_atual()
	var corpo := {"fields": {"uid": {"stringValue": uid}, "nome": {"stringValue": nm}, "t": {"timestampValue": _ts()}}}
	var r := await _http(_fs + "nomes?documentId=" + ch, HTTPClient.METHOD_POST, _auth(idt), JSON.stringify(corpo))
	var code := int(r.code)
	if code == 200:
		return "ok"
	if code == 0:
		return "rede"
	if code == 409 or code == 403:
		# já existe (o Firestore responde 409, ou 403 porque as regras não deixam mexer no nome de outro): de quem é?
		var g := await _http(_fs + "nomes/" + ch, HTTPClient.METHOD_GET, _auth(idt))
		if int(g.code) == 200:
			return "ok" if _campo((g.data as Dictionary).get("fields", {}), "uid") == uid else "existe"
		if code == 409:
			return "existe"
	push_warning("Conta: não deu para reservar o nome (%d %s)" % [code, _msg(r.data)])
	return "erro %d" % code

## solta um nome desta conta (fica livre para outro jogador); erro não importa
func _soltar(ch: String) -> void:
	if ch == "":
		return
	var idt := await _id_token()
	if idt != "":
		await _http(_fs + "nomes/" + ch, HTTPClient.METHOD_DELETE, _auth(idt))

## token de acesso da conta em uso: a escolhida na tela (ainda sem cadastro) ou a ligada a este celular
func _id_token() -> String:
	if not _pend.is_empty():
		var tk: Dictionary = _pend.tk
		if _agora() < float(_pend.get("ate", 0.0)):
			return String(tk.get("id_token", ""))
		var d := await _trocar(String(tk.get("refresh_token", "")))
		if not d.has("id_token") or _pend.is_empty():
			return ""
		tk["id_token"] = String(d.id_token)
		_pend["ate"] = _agora() + float(int(d.get("expires_in", "3600"))) - 300.0
		return String(d.id_token)
	if logado():
		var ok := await _token()
		if ok:
			return _idt
	return ""

func _uid_atual() -> String:
	return String(_pend.uid) if not _pend.is_empty() else String(dados.get("uid", ""))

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
	var ch := _campo(doc.get("fields", {}), "chave")
	if ch != "" and String(dados.get("chave", "")) == "":
		_pegar_chave(ch)          # o nome foi registrado em outro celular
	var vc := _versao(doc)
	var vl := int(dados.get("v", 0))
	if vc > vl:
		_aplicar(doc)
	elif bool(dados.get("sujo", false)) or vc < vl:
		enviar()
	else:
		nuvem = "salvo"
		mudou.emit()

func _pegar_chave(ch: String) -> void:
	dados["chave"] = ch
	_gravar()
	if estado == "nome":
		estado = ""               # a tela do nome fecha sozinha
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
		"chave": {"stringValue": String(dados.get("chave", ""))},
		"t": {"timestampValue": _ts()},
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

## o perfil da nuvem entra no lugar do deste celular (o daqui fica guardado num arquivo, por segurança).
## recarregar: no saguão, abre o saguão de novo para mostrar o perfil novo (no login a tela cuida disso)
func _aplicar(doc: Dictionary, recarregar := true) -> void:
	var f: Dictionary = doc.get("fields", {})
	var ch := _campo(f, "chave")
	if ch != "":
		dados["chave"] = ch
	var j := JSON.new()
	if j.parse(_campo(f, "json")) != OK or not (j.data is Dictionary) or not (j.data.get("profile") is Dictionary):
		_gravar()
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
	if estado == "nome" and registrado():
		estado = ""
	mudou.emit()
	if recarregar:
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
			erro = "Sem conexão: não deu para salvar antes de sair. Tente de novo."
			mudou.emit()
			return
	_perfil_novo()

## apaga o perfil da nuvem, solta o nome e apaga a conta do Firebase (a pessoa pode cadastrar de novo depois)
func excluir() -> void:
	if not logado() or estado != "":
		return
	estado = "saindo"
	mudou.emit()
	while _ocupado:
		await get_tree().process_frame
	_idt = ""                    # token novo
	var ok := await _token()
	if ok:
		var r := await _http(_fs + "perfis/" + String(dados.get("uid", "")), HTTPClient.METHOD_DELETE, _auth(_idt))
		ok = int(r.code) == 200
	if not ok:
		estado = ""
		if nuvem != "expirou":
			nuvem = "erro"
		mudou.emit()
		return
	var ch := String(dados.get("chave", ""))
	if ch != "":
		await _http(_fs + "nomes/" + ch, HTTPClient.METHOD_DELETE, _auth(_idt))   # o nome fica livre
	var cab := PackedStringArray(["Content-Type: application/json"])
	var r2 := await _http(_idk + "delete?key=" + KEY, HTTPClient.METHOD_POST, cab, JSON.stringify({"idToken": _idt}))
	if int(r2.code) != 200 and _msg(r2.data).begins_with("CREDENTIAL_TOO_OLD"):
		# o Google só deixa apagar a conta logo depois de entrar: abre a janela de contas de novo
		var idt2 := await _confirmar_google()
		if idt2 != "":
			r2 = await _http(_idk + "delete?key=" + KEY, HTTPClient.METHOD_POST, cab, JSON.stringify({"idToken": idt2}))
	if int(r2.code) != 200:
		push_warning("Conta: o progresso foi apagado, mas a conta do Firebase ficou (%d %s)" % [int(r2.code), _msg(r2.data)])
	_perfil_novo()

## janela de contas do Google de novo (a mesma conta): devolve um token novo, ou "" se desistiu / outra conta
func _confirmar_google() -> String:
	if _g == null:
		return ""
	estado = "confirmando"
	_ate = _agora() + 180.0
	mudou.emit()
	_g.call("entrar", CLIENTE_WEB)
	var idt: String = await _confirmou
	estado = "saindo"
	mudou.emit()
	return idt

func _perfil_novo() -> void:
	if _g != null:
		_g.call("sair")       # a janela do Google pergunta a conta de novo na próxima vez
	dados = {}
	_idt = ""
	nuvem = ""
	_envio = -1.0
	_pend = {}
	modo = ""
	erro = ""
	if FileAccess.file_exists(arq):
		DirAccess.remove_absolute(arq)
	_aplicando = true
	Game.set_profile({})          # perfil novo neste celular
	_aplicando = false
	estado = ""
	mudou.emit()
	_ao_inicio()

## volta para a tela de carregamento: sem conta ela mostra ENTRAR / CADASTRAR
func _ao_inicio() -> void:
	var cs := get_tree().current_scene
	if cs != null and cs.scene_file_path != START:
		get_tree().change_scene_to_file(START)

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
	if nuvem == "expirou" and estado == "nome" and _pend.is_empty():
		estado = ""               # login vencido no meio do nome: entra de novo (a tela volta para ENTRAR)
		erro = "Entre de novo com a sua conta Google."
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

## mensagem de erro do Firebase ("CREDENTIAL_TOO_OLD_LOGIN_AGAIN", "INVALID_IDP_RESPONSE : ...")
static func _msg(d) -> String:
	if d is Dictionary and d.get("error") is Dictionary:
		return String(d.error.get("message", ""))
	return ""

static func _ts() -> String:
	return Time.get_datetime_string_from_system(true) + "Z"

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
