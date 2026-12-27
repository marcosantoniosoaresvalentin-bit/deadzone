## Conta Google e progresso salvo na nuvem (Firebase do jogo), sem biblioteca: o Firebase é usado pela API REST.
##
## Sem conta não se joga (no celular): a tela de login da abertura (tela_login.gd) só tem ENTRAR e CADASTRAR. Os
## dois abrem a janela de contas do Google (APK com o plugin DzGoogle, godot/android_plugin; sem o plugin, o
## navegador) e o jogo troca o token do Google por uma conta do Firebase (accounts:signInWithIdp). Aí olha se a conta
## já tem cadastro no jogo (perfis/<uid>):
##   ENTRAR com cadastro: pede a senha (conta antiga, sem senha: cria uma) e o código do e-mail, e entra. Sem
##   cadastro: a tela pede para cadastrar (o botão de lá segue com a mesma conta).
##   CADASTRAR sem cadastro: a pessoa cria a senha, confirma o e-mail com o código e escolhe o nome. Já cadastrada: a
##   tela oferece entrar.
## Senha: fica só o resumo dela na nuvem (perfis/<uid>.senha = "p1$voltas$sal$resumo", PBKDF2-SHA256), que só a
## própria conta lê. "Esqueci a senha" manda um código para o e-mail e deixa criar outra.
## Código de 6 dígitos: o serviço do jogo (site/servidor/codigo.gs, Google Apps Script) confere o token da conta, sorteia o
## código, manda para o e-mail dela e depois confere o que a pessoa digitou. Sem o endereço do serviço (CODIGO_URL)
## o jogo pula essa etapa. No dia em que o Gmail do serviço não manda mais e-mails (limite do Google), a senha basta
## (menos no ESQUECI A SENHA, que só tem o código como prova).
## Um aparelho por vez: ao entrar, o celular sorteia uma sessão e grava em perfis/<uid>.sessao; o último que entrou é
## o da conta. Os outros percebem (aviso pelo MQTT, ao voltar para o jogo, de tempos em tempos e antes de mandar o
## perfil), conferem na nuvem e saem da conta com um aviso, sem mandar mais nada. Celular com o jogo antigo (sem
## sessão) precisa entrar de novo com a senha.
## Nome: não pode repetir o de outro jogador. nomes/<chave> no Firestore diz de quem é cada nome (chave = o nome em
## minúsculas e sem acento, então "Lobão" e "lobao" são o mesmo nome); o documento só é criado se ninguém tiver
## criado antes. Conta antiga, sem nome registrado, escolhe um antes de entrar. O dado da tela sorteia nomes livres.
## Depois do cadastro o nome só muda com o CARTÃO DE TROCA DE NOME (inventário, trocar_nome: reserva o novo e solta o
## antigo); Perfil e Configurações só mostram. O nome fica livre se a conta for excluída ou trocar de nome.
## Se a janela do Google falhar, o motivo (número do erro do Google) aparece no jogo; o navegador nunca abre sozinho.
## Entrar pelo navegador: o jogo sorteia um código e abre a página de login (site/entrar.html, no GitHub Pages) com
## ele. A pessoa entra com o Google lá e a página grava o "refresh token" da conta em entrada/<código> no Firestore.
## De volta ao jogo, ele acha esse documento, apaga, troca o token por um de acesso (vale 1 hora) e segue igual.
## Nuvem: perfis/<uid> guarda o perfil inteiro em JSON ("json"), um número de versão ("v") que sobe a cada envio e a
## chave do nome ("chave"), além da senha e da sessão. Cada envio só troca os campos dele (updateMask). Depois de um
## Game.save() que mudou o perfil, espera um pouco (junta várias mudanças) e envia. Ao abrir o jogo (ou voltar a ele
## depois de um tempo no saguão), se a versão da nuvem for maior, o perfil da nuvem entra no lugar do daqui. Conta
## nova leva o perfil deste celular.
## Sair / Excluir (Configurações, no saguão): o celular volta para um perfil novo e o jogo volta para a tela de
## carregamento, que pede ENTRAR ou CADASTRAR de novo. Excluir apaga o perfil da nuvem, solta o nome e a conta.
## Regras do Firestore (console do Firebase): cada um só lê e grava perfis/<o próprio uid>; nomes/<chave> qualquer
## conta lê, só cria com o próprio uid e só apaga o seu; entrada/<código> só com o código (40 letras).
## Fica na raiz da árvore (vivo entre as telas), criado em Game.init(). A tela de Configurações mostra e usa.
extends Node

signal mudou      # algo mudou: a tela de login e a de Configurações se redesenham
signal correio_novo   # chegou carta da equipe (o saguão atualiza o número da cartinha MENSAGENS; a tela de banido também)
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
## serviço que manda o código de 6 dígitos para o e-mail (site/servidor/codigo.gs publicado como app da Web do Google
## Apps Script). Vazio: o jogo ainda não tem o serviço e pula o código (fica só a senha)
const CODIGO_URL := "https://script.google.com/macros/s/AKfycbxf_1pz3lg9F7m5zEpijvADDkZFRgmLYkBloT6x5MYkYz2bRp91wj0UabSqTFf2ko3_EQ/exec"
const SENHA_MIN := 6
const SENHA_MAX := 32
const VOLTAS := 20000           # voltas do PBKDF2 da senha (uns 50 ms no computador, menos de meio segundo no celular)
const SESS_T := "dz3d/g1/sess/" # aviso pelo MQTT: um celular entrou na conta (só o resumo do uid no nome)
## senhas que todo mundo tenta primeiro (já com letra e número)
const _FRACAS := ["senha123", "senha1", "abc123", "abc1234", "abc12345", "a123456", "123456a", "qwerty1", "qwerty123",
	"password1", "deadzone1", "deadzone123", "1234abcd", "abcd1234", "102030a", "a1b2c3", "a1b2c3d4", "brasil1", "brasil123"]

var espera_max := 15.0 * 60.0   # segundos esperando o login no navegador
var poll := 3.0                 # de quanto em quanto tempo olha se o login chegou
var atraso := 20.0              # espera depois de mudar o perfil antes de enviar
var de_novo := 60.0             # deu erro (sem internet): tenta de novo depois disso
var conferir_cada := 150.0      # de quanto em quanto tempo confere se a conta ainda é deste celular
var espera_codigo := 45.0       # segundos até poder pedir outro código

var _fs := "https://firestore.googleapis.com/v1/projects/" + PROJ + "/databases/(default)/documents/"
var _tok := "https://securetoken.googleapis.com/v1/token?key=" + KEY
var _idk := "https://identitytoolkit.googleapis.com/v1/accounts:"
var _teste := false   # --conta_url=...: servidor falso no computador (não abre o navegador)

var arq := "user://conta.json"
## uid, rt (refresh token), nome (da conta Google), v (versão da nuvem que este celular tem), sujo, h (hash enviado),
## chave (do nome), sessao (deste celular), sessao_ok (a nuvem já tem esta sessão), senha_nova (resumo ainda não enviado)
var dados := {}
## "" | "conta" (janela de contas do Google aberta) | "esperando" (login no navegador) | "entrando" |
## "sem_cadastro" (ENTRAR com conta sem cadastro) | "ja_cadastrada" (CADASTRAR com conta que já tem) |
## "criar_senha" | "senha" (digitando a senha da conta) | "codigo" (digitando o código do e-mail) |
## "conferindo" (senha, envio ou conferência do código; o que é: ocupado_msg) |
## "nome" (escolhendo o nome) | "registrando" (gravando o nome) | "saindo" | "confirmando" (Google de novo, para apagar)
var estado := ""
var modo := ""        # "entrar" | "cadastrar": o botão tocado na tela de login
var nuvem := ""       # "" (ainda não olhou) | "salvando" | "salvo" | "erro" | "expirou"
var codigo := ""      # código do login em andamento
var erro := ""        # o que deu errado no último login (a tela de login mostra)
var ocupado_msg := "" # o que está sendo feito em "conferindo" (a tela de login mostra)
var cod_email := ""   # para onde foi o código (escondido: "an•••@gmail.com")
var cod_reenviar := 0.0  # a partir de quando (relógio do jogo) pode pedir outro código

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
## chave e nome_conta (do cadastro), ate (validade do token), senha (resumo guardado na nuvem), passo ("entrar" |
## "cadastrar": o que vem depois da senha e do código), senha_nova (resumo da senha criada), trocar (esqueci a senha)
var _pend := {}
var _codigo_url := CODIGO_URL
var _visto := -1000.0      # quando a nuvem confirmou pela última vez que a conta é deste celular
var _conferindo := false
var _mqtt_t := -100.0      # último aviso do MQTT que fez conferir
var _avisar := false       # falta avisar pelo MQTT que este celular entrou
var _erros_senha := 0
var _senha_ate := 0.0      # muitas senhas erradas: espera até aqui
var _trocando := false     # trocando o nome com o cartão (trocar_nome)

# anti-trapaça na nuvem (banimento, registro de IDs, denúncias, painel de admin): ver "anti-trapaça na nuvem" abaixo
const BAN := preload("res://scripts/banimento.gd")
const BAN_CADA := 300.0          # s: no saguão confere de novo de tanto em tanto (a equipe pode ter banido ou perdoado)
const BAN_REPETE := 60.0         # s: a conferência não deu (sem internet): tenta de novo
var ban_conferindo := false      # a tela de carregamento espera (pouco) por isto antes de entrar
var ban_ok_t := -1000.0          # (relógio do jogo) a última conferência que deu certo
var ban_falhou_t := -1000.0      # a última que não deu
var _ban_de_novo := false
var ids_admin: Array = Game.ALL_ACCESS.duplicate()   # IDs de admin (testes: --ids_admin=...)
var admin := false               # esta conta é dona de um ID de admin (conferido no registro de IDs nesta abertura)
var id_conferido := ""           # o ID do jogo que a nuvem confirmou ser desta conta (nesta abertura)
var id_de_outro := false         # o ID deste perfil está registrado em outra conta
var _id_t := -1000.0
var _id_ocupado := false
var _den_t := -1000.0
var _den_ocupado := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in Game.args():
		if a.begins_with("--conta_url="):
			var u := a.substr(12)
			_fs = u + "v1/projects/" + PROJ + "/databases/(default)/documents/"
			_tok = u + "v1/token?key=" + KEY
			_idk = u + "v1/accounts:"
			_teste = true
		elif a.begins_with("--codigo_url="):
			_codigo_url = a.substr(13)     # teste: serviço do código falso (ou "-" para desligar)
		elif a.begins_with("--ids_admin="):
			ids_admin = Array(a.substr(12).to_upper().split(",", false))   # teste: IDs de admin de mentira
	if _codigo_url == "-":
		_codigo_url = ""
	if Game.SAVE != Game.SAVE0:
		arq = Game.SAVE.replace("perfil_", "conta_")      # perfis de teste (--perfil=nome) têm conta própria
	if Engine.has_singleton("DzGoogle"):
		ligar_plugin(Engine.get_singleton("DzGoogle"))
	_ler()
	if logado():
		sincronizar()
	BAN.on_banido = _ban_novo
	conferir_ban()                 # a tela de carregamento espera por isto antes de entrar
	if _nuvem_ban():
		recarga_ler()              # preços da recarga que a equipe mudou no app
		dzr_ler()                  # preços, chances e durações do DZ ROYALE que a equipe mudou na nuvem

func logado() -> bool:
	return String(dados.get("uid", "")) != "" and String(dados.get("rt", "")) != ""

## conta pronta para jogar: ligada a este celular (entrou com a senha: tem sessão) e com o nome registrado
func registrado() -> bool:
	return logado() and String(dados.get("chave", "")) != "" and _sessao() != ""

## sessão deste celular ("" = ainda não entrou com a senha: jogo antigo, ou a conta foi para outro celular)
func _sessao() -> String:
	return String(dados.get("sessao", ""))

## a nuvem já sabe que a conta é deste celular (a sessão foi gravada lá)
func _sessao_ok() -> bool:
	return _sessao() != "" and bool(dados.get("sessao_ok", false))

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
	return OS.has_feature("mobile") or Game.args().has("--tela-login")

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
	erro = Game.t("O Google não deixou entrar (erro %s). Tente de novo.") % _codigo_google(tipo, detalhe)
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
		return {"erro": (Game.t("O Firebase não aceitou a conta (erro %d %s).") % [int(r.code), em.get_slice(" :", 0).left(32)]).replace(" ).", ").")}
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
		enviar(bool(dados.get("sujo", false)))
	# outro celular pode ter entrado na conta: confere de tempos em tempos (e logo depois de um aviso do MQTT)
	if t - _visto > conferir_cada and estado == "" and not _ocupado and not _conferindo and _sessao_ok() and registrado():
		conferir_sessao()
	# anti-trapaça na nuvem, no saguão (nunca no meio da partida): banimento de novo de tempos em tempos (a equipe pode
	# ter banido ou perdoado; sem internet tenta a cada minuto), o registro do ID e as denúncias guardadas
	if estado == "" and _nuvem_ban() and _no_saguao():
		if not ban_conferindo and t - maxf(ban_ok_t, ban_falhou_t) > (BAN_CADA if ban_ok_t >= ban_falhou_t else BAN_REPETE):
			conferir_ban()
		if not _id_ocupado and registrado() and String(Game.profile.get("id", "")).to_upper() != id_conferido \
				and t - _id_t > BAN_REPETE:
			registrar_id()
		if not _den_ocupado and registrado() and t - _den_t > BAN_CADA:
			subir_denuncias()
		if not _correio_ocupado and registrado() and t - _correio_t > CORREIO_CADA:
			correio_checar()
		if not _visto_ocupado and registrado() and t - _visto_t > VISTO_CADA:
			marcar_visto()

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
		elif estado == "" and _agora() - _pausou > 15.0:
			_visto = -1000.0  # voltou para o jogo: confere logo se a conta ainda é deste celular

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
		"nome_conta": _campo(f, "nome"), "ate": _agora() + float(int(tk.get("expires_in", "3600"))) - 300.0,
		"senha": _campo(f, "senha")}
	if String(dados.get("uid", "")) == uid or (code == 200 and (modo != "cadastrar" or String(_pend.chave) == "")):
		_pedir_senha("entrar")
	elif code == 200:
		estado = "ja_cadastrada"      # CADASTRAR com conta que já tem nome: a tela oferece ENTRAR
		mudou.emit()
	elif modo == "cadastrar":
		_pedir_senha("cadastrar")
	else:
		estado = "sem_cadastro"
		mudou.emit()

## conta ligada a este celular que ainda não pode jogar: sem sessão (jogo antigo) ela entra de novo com a senha (sem
## abrir o Google: o login guardado vale); sem nome registrado, a tela pede o nome
func continuar() -> void:
	if estado != "" or not logado() or registrado() or nuvem == "expirou":
		return
	if _sessao() != "":
		estado = "nome"
		mudou.emit()
		return
	estado = "entrando"
	erro = ""
	mudou.emit()
	var ok := await _token()
	if not ok or estado != "entrando":
		estado = ""
		erro = "Entre de novo com a sua conta Google." if nuvem == "expirou" else "Não deu para entrar. Confira a internet e tente de novo."
		mudou.emit()
		return
	modo = "entrar"
	_entrou({"id_token": _idt, "refresh_token": String(dados.get("rt", "")), "user_id": String(dados.get("uid", "")),
		"expires_in": str(int(maxf(60.0, _idt_ate - _agora() + 300.0)))}, String(dados.get("nome", "")))

func pedir_nome() -> void:
	continuar()

# ---------------- senha e código ----------------
## depois de escolher a conta: senha (conta sem senha cria uma; cadastro novo sempre cria) e, se o serviço existir, o
## código do e-mail. passo: o que vem depois ("entrar": a conta entra neste celular; "cadastrar": escolher o nome)
func _pedir_senha(passo: String) -> void:
	_pend["passo"] = passo
	_pend.erase("senha_nova")
	_pend.erase("trocar")
	erro = ""
	estado = "senha" if passo == "entrar" and String(_pend.get("senha", "")) != "" else "criar_senha"
	mudou.emit()

## "" se a senha serve; senão o motivo (a tela mostra embaixo dos campos)
static func senha_invalida(s: String) -> String:
	if s.length() < SENHA_MIN:
		return Game.t("A senha precisa ter pelo menos %d caracteres.") % SENHA_MIN
	if s.length() > SENHA_MAX:
		return Game.t("A senha pode ter no máximo %d caracteres.") % SENHA_MAX
	if s.contains(" "):
		return "A senha não pode ter espaço."
	var letra := false
	var num := false
	for c in s:
		if c >= "0" and c <= "9":
			num = true
		elif c.to_lower() != c.to_upper():
			letra = true
	if not letra or not num:
		return "Use letras e números na senha."
	if s.to_lower() in _FRACAS:
		return "Essa senha é fácil demais. Escolha outra."
	return ""

## CONTINUAR na tela de criar a senha: confere as duas e segue para o código. "" quando deu certo, senão o aviso
func criar_senha(s1: String, s2: String) -> String:
	if estado != "criar_senha" or _pend.is_empty():
		return "Aguarde…"
	var inv := senha_invalida(s1)
	if inv != "":
		return inv
	if s1 != s2:
		return "As duas senhas não são iguais."
	_ocupar("Guardando a senha…")
	await get_tree().process_frame       # a tela mostra o aviso antes da conta da senha (segura o jogo um pouco)
	if estado != "conferindo" or _pend.is_empty():
		return ""
	_pend["senha_nova"] = gerar_senha(s1)
	if bool(_pend.get("trocar", false)):
		_seguranca_ok()                  # esqueci a senha: o código já foi conferido
	else:
		_pedir_codigo()
	return ""

## ENTRAR na tela da senha: confere com o resumo guardado na nuvem. "" quando deu certo, senão o aviso
func conferir_senha(s: String) -> String:
	if estado != "senha" or _pend.is_empty():
		return "Aguarde…"
	if _agora() < _senha_ate:
		return Game.t("Muitas tentativas. Espere %d segundos.") % maxi(1, ceili(_senha_ate - _agora() - 0.05))
	if s == "":
		return "Digite a sua senha."
	_ocupar("Conferindo a senha…")
	await get_tree().process_frame
	if estado != "conferindo" or _pend.is_empty():
		return ""
	if not senha_confere(s, String(_pend.get("senha", ""))):
		_erros_senha += 1
		if _erros_senha >= 5:
			_erros_senha = 0
			_senha_ate = _agora() + 60.0
		estado = "senha"
		mudou.emit()
		return "Senha errada. Tente de novo."
	_erros_senha = 0
	_pedir_codigo()
	return ""

## ESQUECI A SENHA: manda o código para o e-mail da conta; com ele certo, a pessoa cria outra senha
func esqueci_senha() -> void:
	if estado != "senha" or _pend.is_empty() or not tem_codigo():
		return
	_pend["trocar"] = true
	_pend.erase("senha_nova")
	_pedir_codigo()

## o jogo tem o serviço do código de 6 dígitos
func tem_codigo() -> bool:
	return _codigo_url != ""

func _ocupar(msg: String) -> void:
	estado = "conferindo"
	ocupado_msg = msg
	erro = ""
	mudou.emit()

## manda o código para o e-mail da conta escolhida (sem o serviço: a senha basta) e abre a tela do código
func _pedir_codigo() -> void:
	if not tem_codigo():
		_seguranca_ok()
		return
	_ocupar("Enviando o código para o seu e-mail…")
	var r := await _servico({"acao": "enviar"})
	if estado != "conferindo" or _pend.is_empty():
		return
	if String(r.get("erro", "")) == "cota" and not bool(_pend.get("trocar", false)):
		# o Gmail do serviço não manda mais e-mails hoje: a senha (já conferida ou criada agora) basta para não
		# deixar ninguém sem jogar. Esqueci a senha não tem outra prova: esse continua pedindo o código
		push_warning("Conta: o serviço do código chegou ao limite de e-mails do dia; segue só com a senha")
		_seguranca_ok()
		return
	estado = "codigo"
	if bool(r.get("ok", false)):
		cod_email = String(r.get("email", ""))
		cod_reenviar = _agora() + espera_codigo
	else:
		erro = _aviso_codigo(r)
		cod_reenviar = _agora() + (float(int(r.get("s", 0))) if String(r.get("erro", "")) == "espere" else 0.0)
	mudou.emit()

## REENVIAR na tela do código
func reenviar_codigo() -> void:
	if estado == "codigo" and _agora() >= cod_reenviar:
		_pedir_codigo()

## CONFIRMAR na tela do código (ou o 6º número digitado). "" quando deu certo, senão o aviso
func conferir_codigo(c: String) -> String:
	if estado != "codigo" or _pend.is_empty():
		return "Aguarde…"
	c = c.strip_edges()
	if c.length() != 6 or not c.is_valid_int():
		return "Digite os 6 números do código."
	_ocupar("Conferindo o código…")
	var r := await _servico({"acao": "conferir", "codigo": c})
	if estado != "conferindo" or _pend.is_empty():
		return ""
	if not bool(r.get("ok", false)):
		estado = "codigo"
		mudou.emit()
		return _aviso_codigo(r)
	if bool(_pend.get("trocar", false)) and not _pend.has("senha_nova"):
		estado = "criar_senha"           # esqueci a senha: agora cria a nova
		erro = ""
		mudou.emit()
		return ""
	_seguranca_ok()
	return ""

static func _aviso_codigo(r: Dictionary) -> String:
	match String(r.get("erro", "")):
		"codigo":
			var n := int(r.get("resta", -1))
			return "Código errado. Confira o e-mail." + (Game.t(" (mais %d tentativas)") % n if n > 0 else "")
		"vencido":
			return "O código venceu. Toque em REENVIAR para receber outro."
		"tentativas":
			return "Muitas tentativas. Toque em REENVIAR para receber outro código."
		"espere":
			return Game.t("Espere %d segundos para pedir outro código.") % maxi(1, int(r.get("s", 30)))
		"limite":
			return "Muitos códigos pedidos. Tente de novo daqui a uma hora."
		"cota":
			return "O envio de códigos chegou ao limite de hoje. Tente amanhã."
		"conta":
			return "Entre de novo com a sua conta Google."
	return "Não deu para falar com o serviço do código. Confira a internet e tente de novo."

## senha e código certos: conta nova vai para o nome (a senha e a sessão vão para a nuvem com o perfil); conta com
## cadastro entra neste celular
func _seguranca_ok() -> void:
	erro = ""
	if String(_pend.get("passo", "")) == "cadastrar":
		estado = "nome"
		mudou.emit()
		return
	estado = "entrando"
	mudou.emit()
	_usar_pend()

## resumo da senha para guardar: "p1$voltas$sal$resumo" (PBKDF2-HMAC-SHA256, sal novo a cada senha)
static func gerar_senha(s: String) -> String:
	var sal := Crypto.new().generate_random_bytes(16)
	return "p1$%d$%s$%s" % [VOLTAS, sal.hex_encode(), _pbkdf2(s, sal, VOLTAS).hex_encode()]

static func senha_confere(s: String, guardada: String) -> bool:
	var p := guardada.split("$")
	if s == "" or p.size() != 4 or p[0] != "p1" or not p[1].is_valid_int() or p[2].length() != 32 or p[3].length() != 64:
		return false
	var v := int(p[1])
	if v < 1000 or v > 2000000:
		return false
	return _pbkdf2(s, p[2].hex_decode(), v).hex_encode() == p[3].to_lower()

## PBKDF2-HMAC-SHA256 com um bloco de 32 bytes (o mesmo do padrão; o XOR vai em 4 números de 64 bits)
static func _pbkdf2(senha: String, sal: PackedByteArray, voltas: int) -> PackedByteArray:
	var cr := Crypto.new()
	var k := senha.to_utf8_buffer()
	if k.is_empty():
		return PackedByteArray()      # (o HMAC do Godot não aceita chave vazia; senha vazia nunca confere)
	var b := sal.duplicate()
	b.append_array(PackedByteArray([0, 0, 0, 1]))
	var u := cr.hmac_digest(HashingContext.HASH_SHA256, k, b)
	if u.size() != 32:
		return PackedByteArray()
	var a0 := u.decode_s64(0)
	var a1 := u.decode_s64(8)
	var a2 := u.decode_s64(16)
	var a3 := u.decode_s64(24)
	for i in voltas - 1:
		u = cr.hmac_digest(HashingContext.HASH_SHA256, k, u)
		a0 ^= u.decode_s64(0)
		a1 ^= u.decode_s64(8)
		a2 ^= u.decode_s64(16)
		a3 ^= u.decode_s64(24)
	var t := PackedByteArray()
	t.resize(32)
	t.encode_s64(0, a0)
	t.encode_s64(8, a1)
	t.encode_s64(16, a2)
	t.encode_s64(24, a3)
	return t

## pedido ao serviço do código (Apps Script) com o token da conta escolhida: {ok, ...} ou {ok: false, erro}.
## O Apps Script responde o POST com 302 para outro endereço, que devolve a resposta (o pedido seguinte é GET)
func _servico(q: Dictionary) -> Dictionary:
	var idt := await _id_token()
	if idt == "":
		return {"ok": false, "erro": "conta"}
	q["token"] = idt
	var h := HTTPRequest.new()
	h.timeout = 30.0
	h.max_redirects = 0
	add_child(h)
	if h.request(_codigo_url, PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(q)) != OK:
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
		g.timeout = 30.0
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
		push_warning("Conta: serviço do código respondeu %d" % code)
		return {"ok": false, "erro": "rede"}
	return d

## a conta escolhida entra neste celular (ela já tem perfis/<uid>, ou é a conta que já estava aqui; a senha e o
## código já foram conferidos): junta com o perfil daqui; sem nome registrado, a tela pede o nome antes de entrar no
## jogo. A sessão nova deste celular (e a senha nova) vai para a nuvem logo depois: o outro celular sai da conta
func _usar_pend() -> void:
	var p := _pend
	if p.is_empty():
		return
	var uid := String(p.uid)
	var tk: Dictionary = p.tk
	var nome_g := String(p.nome_g)
	var doc: Dictionary = p.doc
	var sn := String(p.get("senha_nova", ""))
	if String(dados.get("uid", "")) == uid:
		# a mesma conta deste celular (o login tinha vencido, ou o jogo antigo): segue a regra de sempre
		_pend = {}
		_vincular(uid, tk, nome_g, int(dados.get("v", 0)), bool(dados.get("sujo", false)), int(dados.get("h", 0)), String(dados.get("chave", "")), sn)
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
		_vincular(uid, tk, nome_g, 0, false, 0, "", sn)
		_aplicar(doc, false)
		_pronto_ou_nome()
		enviar(false)
		return
	# a conta já tem progresso e este celular tem outro perfil com progresso: pergunta qual fica
	var nv := int(_campo(doc.get("fields", {}), "nivel"))
	perguntar("ESTA CONTA JÁ TEM PROGRESSO",
		Game.t("A conta %s tem um perfil salvo (nível %d). Usar esse perfil neste celular? O perfil que está aqui agora sai do celular.") % [nome_g if nome_g != "" else "Google", maxi(nv, 1)],
		"USAR", "CANCELAR", func(sim: bool):
			if sim and String(_pend.get("uid", "")) == uid:
				_pend = {}
				_vincular(uid, tk, nome_g, 0, false, 0, "", sn)
				_aplicar(doc, false)
				_pronto_ou_nome()
				enviar(false)
			else:
				estado = ""
				voltar())

func _pronto_ou_nome() -> void:
	estado = "" if registrado() else "nome"
	mudou.emit()

## SIM na pergunta de conta sem cadastro (ENTRAR): segue com a mesma conta para o cadastro (senha, código e nome)
func aceitar_cadastro() -> void:
	if estado == "sem_cadastro" and not _pend.is_empty():
		modo = "cadastrar"
		_pedir_senha("cadastrar")

## ENTRAR na pergunta de conta já cadastrada (CADASTRAR): entra com ela (senha e código)
func entrar_existente() -> void:
	if estado == "ja_cadastrada" and not _pend.is_empty():
		modo = "entrar"
		_pedir_senha("entrar")

## VOLTAR na tela de login: desiste da conta escolhida e a tela volta para ENTRAR / CADASTRAR
func voltar() -> void:
	if estado in ["entrando", "registrando", "saindo", "confirmando", "conferindo"]:
		return
	_pend = {}
	modo = ""
	erro = ""
	codigo = ""
	estado = ""
	if logado() and not registrado():
		sair()                        # conta ligada a este celular mas sem nome ou sem sessão: sai dela (o perfil fica na nuvem)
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

## a conta passa a ser deste celular: sessão nova (vai para a nuvem no próximo envio, com a senha nova se tiver)
func _vincular(uid: String, tk: Dictionary, nome_g: String, v: int, sujo := false, h := 0, chave := "", senha_nova := "") -> void:
	dados = {"uid": uid, "rt": String(tk.get("refresh_token", "")), "nome": nome_g, "v": v, "sujo": sujo, "h": h, "chave": chave,
		"sessao": Crypto.new().generate_random_bytes(12).hex_encode(), "sessao_ok": false}
	if senha_nova != "":
		dados["senha_nova"] = senha_nova
	_avisar = false
	_visto = _agora()
	_idt = String(tk.get("id_token", ""))
	_idt_ate = _agora() + float(int(tk.get("expires_in", "3600"))) - 300.0
	var em := String(_jwt(_idt).get("email", "")).strip_edges().to_lower()
	if em != "":
		dados["email"] = em
	nuvem = ""
	admin = false
	id_conferido = ""
	id_de_outro = false
	_gravar()
	conferir_ban.call_deferred()  # a conta que entrou pode estar banida (a tela de carregamento espera por isto)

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
		# conta nova: o perfil deste celular vai para ela (com a senha e a sessão, no mesmo envio)
		var p := _pend
		_pend = {}
		_vincular(String(p.uid), p.tk, String(p.nome_g), 0, true, 0, ch, String(p.get("senha_nova", "")))
	else:
		dados["chave"] = ch
		dados["sujo"] = true
	_aplicando = true
	Game.profile["name"] = nm
	load("res://scripts/lang.gd").nome(nm)    # o próprio nome não se traduz
	Game.save()
	_aplicando = false
	_gravar()
	estado = ""
	mudou.emit()
	enviar()
	return ""

## CARTÃO DE TROCA DE NOME (troca_nome.gd): reserva o nome novo, solta o antigo e troca o nome da conta. Devolve ""
## quando deu certo, ou o aviso para mostrar embaixo do campo. Só mudar acento ou maiúsculas (a mesma chave) não
## precisa reservar nada. Computador sem conta (testes): só troca o nome aqui
func trocar_nome(nm: String) -> String:
	nm = nm.strip_edges()
	var inv := nome_invalido(nm)
	if inv != "":
		return inv
	if nm == String(Game.profile.get("name", "")):
		return "Esse já é o seu nome."
	if _trocando or estado != "":
		return "Aguarde…"
	var ch := chave_de(nm)
	var velha := String(dados.get("chave", ""))
	if not logado():
		if OS.has_feature("mobile"):
			return "Entre na sua conta para trocar o nome."
		_nome_novo(nm, ch)
		return ""
	_trocando = true
	if ch != velha:
		var res := await _reservar(nm)
		if res != "ok":
			_trocando = false
			return _aviso_nome(res)
	_nome_novo(nm, ch)
	_trocando = false
	if velha != "" and velha != ch:
		dados["soltar"] = velha
		_gravar()
		_soltar_nome()              # o nome antigo fica livre para os outros (sem internet: tenta de novo depois)
	return ""

func _nome_novo(nm: String, ch: String) -> void:
	_aplicando = true
	Game.profile["name"] = nm
	load("res://scripts/lang.gd").nome(nm)    # o próprio nome não se traduz
	Game.save()
	_aplicando = false
	if logado():
		dados["chave"] = ch
		dados["sujo"] = true
		_gravar()
	mudou.emit()
	enviar()

## apaga nomes/<nome antigo> (trocou de nome com o cartão); não deu, fica anotado para tentar no próximo envio
func _soltar_nome() -> void:
	var ch := String(dados.get("soltar", ""))
	if ch == "" or ch == String(dados.get("chave", "")) or not logado():
		dados.erase("soltar")
		return
	var idt := await _id_token()
	if idt == "":
		return
	var r := await _http(_fs + "nomes/" + ch, HTTPClient.METHOD_DELETE, _auth(idt))
	if (int(r.code) == 200 or int(r.code) == 404) and String(dados.get("soltar", "")) == ch:
		dados.erase("soltar")
		_gravar()

static func _aviso_nome(res: String) -> String:
	if res == "existe":
		return "Esse nome já existe. Escolha outro."
	if res == "rede":
		return "Sem conexão. Tente de novo."
	return Game.t("Não deu para salvar o nome (%s). Tente de novo.") % res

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

## olha a nuvem: outro celular entrou na conta? este sai. Mais nova que a daqui entra no lugar; senão manda o que
## mudou aqui. Celular sem sessão (precisa entrar com a senha) não mexe na nuvem
func sincronizar() -> void:
	if _ocupado or not logado() or _sessao() == "":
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
		Game.perfil_suspeito = "" # não há perfil na nuvem para pôr no lugar: vale o daqui
		dados["sujo"] = true      # a nuvem sumiu: manda de novo
		enviar()
	elif int(r.code) == 200:
		if _ver_sessao(r.data) == "fora":
			_derrubado()
			return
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
	if Game.perfil_suspeito != "":
		# o save deste celular foi mexido por fora (ou perdeu a assinatura): o perfil que vale é o da nuvem
		print("[anti-trapaça] perfil do celular (%s): volta o da nuvem" % Game.perfil_suspeito)
		Game.perfil_suspeito = ""
		_aplicar(doc)
		if Game.profile.get("ban") is Dictionary and nuvem != "erro":
			dados["sujo"] = true      # banido aqui: o banimento sobe junto com o perfil que veio da nuvem
			_gravar()
			enviar()
		else:
			enviar(false)
		return
	var vc := _versao(doc)
	var vl := int(dados.get("v", 0))
	if vc > vl:
		_aplicar(doc)
		enviar(false)             # a sessão deste celular, se a nuvem ainda não tem
	elif bool(dados.get("sujo", false)) or vc < vl:
		enviar()
	elif not _sessao_ok():
		enviar(false)
	else:
		nuvem = "salvo"
		mudou.emit()

func _pegar_chave(ch: String) -> void:
	dados["chave"] = ch
	_gravar()
	if estado == "nome":
		estado = ""               # a tela do nome fecha sozinha
	mudou.emit()

## manda para a nuvem: perfil = o perfil inteiro com a versão seguinte; e, enquanto a nuvem não tem a sessão deste
## celular, a sessão (e a senha nova) junto. Cada envio só troca os seus campos (updateMask): a senha e a sessão
## que já estão lá ficam. Antes de mandar o perfil confere se a conta ainda é deste celular (outro pode ter entrado
## enquanto este estava sem internet): se não for, sai sem mandar nada
func enviar(perfil := true) -> void:
	if not logado() or _aplicando or _sessao() == "":
		return
	if _ocupado:
		if _envio < 0.0:
			_envio = _agora() + 2.0        # está lendo ou enviando agora: tenta logo depois
		return
	var assumir := not bool(dados.get("sessao_ok", false))
	if perfil and Game.perfil_suspeito != "":
		perfil = false            # save daqui mexido ou sem assinatura: o perfil só sobe depois que vier o da nuvem
	if not perfil and not assumir:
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
	if not assumir and _agora() - _visto > 60.0:
		var s := await _sessao_nuvem()
		if not logado():
			_ocupado = false
			return
		if s == "fora":
			_ocupado = false
			_derrubado()
			return
		if s == "erro":
			_ocupado = false
			nuvem = "erro"
			_envio = _agora() + de_novo
			mudou.emit()
			return
	var h := _hash()
	var nv := int(dados.get("v", 0)) + 1
	var f := {}
	if perfil:
		f = {"json": {"stringValue": JSON.stringify({"profile": Game.profile})},
			"v": {"integerValue": str(nv)},
			"nome": {"stringValue": String(Game.profile.get("name", ""))},
			"dz": {"stringValue": String(Game.profile.get("id", ""))},
			"nivel": {"integerValue": str(int(Game.profile.get("level", 1)))},
			"chave": {"stringValue": String(dados.get("chave", ""))},
			"t": {"timestampValue": _ts()}}
	var sess := _sessao()
	var sn := String(dados.get("senha_nova", ""))
	if assumir:
		f["sessao"] = {"stringValue": sess}
		f["sessao_t"] = {"timestampValue": _ts()}
		if sn != "":
			f["senha"] = {"stringValue": sn}
	var mask := PackedStringArray()
	for k in f:
		mask.append("updateMask.fieldPaths=" + String(k))
	var r := await _http(_fs + "perfis/" + String(dados.get("uid", "")) + "?" + "&".join(mask), HTTPClient.METHOD_PATCH,
		_auth(_idt), JSON.stringify({"fields": f}))
	_ocupado = false
	if not logado() or _sessao() != sess:
		return                             # saiu da conta (ou entrou de novo) enquanto enviava
	if int(r.code) == 200:
		if perfil:
			dados["v"] = nv
			dados["h"] = h
			dados["sujo"] = _hash() != h      # mudou de novo enquanto enviava
		if assumir:
			dados["sessao_ok"] = true         # agora a conta é deste celular: o outro sai
			if String(dados.get("senha_nova", "")) == sn:
				dados.erase("senha_nova")
			_visto = _agora()
			_avisar = true
			_avisar_mqtt()
		_gravar()
		nuvem = "salvo"
		if bool(dados.get("sujo", false)):
			_envio = _agora() + atraso
		if String(dados.get("soltar", "")) != "":
			_soltar_nome()                 # nome antigo (troca de nome) que ficou preso sem internet
	else:
		if int(r.code) == 401 or int(r.code) == 403:
			_idt = ""                      # token recusado: pega outro na próxima
		nuvem = "erro"
		_envio = _agora() + de_novo
	mudou.emit()

# ---------------- um aparelho por vez ----------------
## a nuvem ainda diz que a conta é deste celular? "ok", "fora" (outro celular entrou) ou "erro" (sem como olhar).
## Só lê o campo da sessão
func _sessao_nuvem() -> String:
	var r := await _http(_fs + "perfis/" + String(dados.get("uid", "")) + "?mask.fieldPaths=sessao", HTTPClient.METHOD_GET, _auth(_idt))
	if int(r.code) == 200:
		return _ver_sessao(r.data)
	if int(r.code) == 404:
		_visto = _agora()
		return "ok"               # a nuvem sumiu: o próximo envio manda tudo de novo
	if int(r.code) == 401 or int(r.code) == 403:
		_idt = ""
	return "erro"

func _ver_sessao(doc: Dictionary) -> String:
	var s := _campo(doc.get("fields", {}), "sessao")
	if _sessao_ok():
		if s != "" and s != _sessao():
			return "fora"
		if s == "":
			dados["sessao_ok"] = false     # a sessão sumiu da nuvem: vai de novo no próximo envio
			_gravar()
	_visto = _agora()
	return "ok"

## confere na nuvem se a conta ainda é deste celular (de tempos em tempos, ao voltar para o jogo e quando chega o
## aviso do MQTT); se outro celular entrou, este sai
func conferir_sessao() -> void:
	if _conferindo or _ocupado or not registrado() or not _sessao_ok():
		return
	_conferindo = true
	_visto = _agora()             # sem internet: tenta de novo só na próxima volta
	var sess := _sessao()
	var ok := await _token()
	var s := "erro"
	if ok and _sessao() == sess:
		s = await _sessao_nuvem()
	_conferindo = false
	if s == "fora" and logado() and _sessao() == sess:
		_derrubado()

## outro celular entrou nesta conta: este sai dela sem mandar nada (a nuvem agora é do outro), volta para a tela de
## entrada e avisa
func _derrubado() -> void:
	if not logado():
		return
	push_warning("Conta: a conta entrou em outro aparelho; este saiu")
	_perfil_novo(false)
	avisar("CONTA ABERTA EM OUTRO APARELHO",
		"A sua conta entrou em outro celular, então este aparelho foi desconectado. Para jogar aqui de novo, entre com a sua senha.",
		"OK")

## nome do aviso no MQTT desta conta (o resumo do uid: o uid não vai para o servidor público)
func _topico() -> String:
	var uid := String(dados.get("uid", ""))
	return "" if uid == "" or _sessao() == "" else SESS_T + uid.sha256_text().left(24)

## o social ligou no servidor MQTT (de novo a cada reconexão): assina o aviso desta conta e, se este celular acabou
## de entrar, avisa (mensagem retida: o celular que estava desligado também recebe quando ligar)
func mqtt_ligou(mq: Node) -> void:
	var t := _topico()
	if t == "" or mq == null:
		return
	if _avisar and _sessao_ok() and mq.connected:
		_avisar = false
		mq.publish(t, {"s": _sessao(), "t": int(Time.get_unix_time_from_system())}, true)
	mq.subscribe(t)

func _avisar_mqtt() -> void:
	var soc := get_tree().root.get_node_or_null("Social")
	if soc != null and soc.get("mq") != null and bool(soc.mq.connected):
		mqtt_ligou(soc.mq)

## chegou pelo MQTT que um celular entrou nesta conta: se não foi este, confere na nuvem logo (o aviso sozinho não
## derruba ninguém: qualquer um pode mandar mensagem no servidor público)
func aviso_sessao(topico: String, d: Dictionary) -> void:
	if topico != _topico() or not _sessao_ok():
		return
	var s := String(d.get("s", ""))
	if s == "" or s == _sessao() or _agora() - _mqtt_t < 10.0:
		return
	_mqtt_t = _agora()
	_visto = -1000.0              # o _process confere assim que estiver livre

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
	# sem sessão (o celular ainda não entrou com a senha) não manda nada: o perfil da conta é o da nuvem
	if bool(dados.get("sujo", false)) and _sessao() != "":
		await enviar()
		if not logado():
			return                    # outro celular entrou na conta enquanto enviava: já saiu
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
	# o cartão público, o "online" e o ranking com este ID também saem do servidor de mensagens (sem avisar "offline"
	# depois: isso guardaria de novo uma mensagem com o ID da conta apagada)
	var soc := get_tree().root.get_node_or_null("Social")
	if soc != null and soc.has_method("apagar_publico"):
		soc.apagar_publico()
	_perfil_novo(false)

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

## o celular fica sem conta e com um perfil novo; o social desliga do servidor (offline: avisa os amigos que saiu;
## quando outro celular entrou na conta, não avisa: a conta continua online lá)
func _perfil_novo(offline := true) -> void:
	if _g != null:
		_g.call("sair")       # a janela do Google pergunta a conta de novo na próxima vez
	var soc := get_tree().root.get_node_or_null("Social")
	if soc != null and soc.has_method("parar"):
		soc.parar(offline)    # o social novo (com o ID novo) começa no saguão
	dados = {}
	_avisar = false
	_visto = -1000.0
	_idt = ""
	nuvem = ""
	admin = false
	id_conferido = ""
	id_de_outro = false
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

# ---------------- anti-trapaça na nuvem ----------------
## BANIMENTO NA NUVEM (coleção bans): bans/c_<uid> (a conta), bans/a_<resumo do aparelho> (o celular: banimento.gd
## aparelho()) e bans/e_<resumo do e-mail> (email_chave: excluir a conta e criar outra com o mesmo e-mail não tira).
## Reinstalar o jogo, apagar os dados ou entrar em outra conta não tira: a tela de carregamento espera esta
## conferência antes de entrar (start.gd) e a conta que entra também é conferida (_vincular). Campos: m (motivo; "admin"
## = a equipe), id (ID do jogo), t (hora do banimento), x (o que foi visto), ap (o aparelho, no da conta), n (quantas
## vezes foi banido) e p (até qual a equipe perdoou): banido = n > p. Da equipe (app DZ Painel): ate (fim do banimento
## por tempo; sem = para sempre), cat (categoria), txt (o motivo escrito, na língua do jogador) e rec (pode contestar).
## O jogo só cria (n = 1, p = 0) e bane de novo depois de um perdão ou do fim do tempo (n + 1); o banimento para sempre
## que vale aqui vai para a conta e o aparelho que faltam; perdoar (p = n), banir por tempo e o e-mail são só da equipe
## (regras do Firestore). Ler não precisa de login (o aparelho banido nem chega a entrar na conta). Sem ban de rede (IP)
## por enquanto (fica para o servidor próprio).
## Só no celular (no computador, só nos testes com o servidor falso: --conta_url)
func _nuvem_ban() -> bool:
	return _teste or OS.has_feature("mobile")

## banido agora neste aparelho (banimento.gd banir_eu): sobe para a nuvem na hora
func _ban_novo(_r: Dictionary) -> void:
	conferir_ban()

## confere o banimento na nuvem (abertura do jogo, conta que entrou, de tempos em tempos no saguão e na hora do
## banimento): banido lá = banido aqui; banido aqui = sobe para lá (conta e aparelho); perdoado lá = volta a jogar
func conferir_ban() -> void:
	if not _nuvem_ban():
		return
	if ban_conferindo:
		_ban_de_novo = true       # mudou algo no meio (banido agora, entrou na conta): confere de novo no fim
		return
	ban_conferindo = true
	var ok := false
	while true:
		_ban_de_novo = false
		ok = await _conferir_ban()
		if not _ban_de_novo:
			break
	ban_conferindo = false
	if ok:
		ban_ok_t = _agora()
	else:
		ban_falhou_t = _agora()

func _conferir_ban() -> bool:
	var uid := String(dados.get("uid", "")) if logado() else ""
	var alvos := ["a_" + BAN.aparelho()]
	if uid != "":
		alvos.append("c_" + uid)
		if email() != "":
			alvos.append("e_" + email_chave(email()))
	var docs := await _ban_ler(alvos)
	var erro := false
	for a in alvos:
		if (docs[a] as Dictionary).has("erro"):
			erro = true
	# o banimento da nuvem que vale agora (para sempre vale mais que por tempo; entre dois por tempo, o mais longo)
	var nd := {}
	for a in alvos:
		var d: Dictionary = docs[a]
		if _ban_ativo(d) and (nd.is_empty() or _mais_forte(d, nd)):
			nd = d
	var L := BAN.ativo()
	if L.is_empty():
		if nd.is_empty():
			return not erro
		L = BAN.de_nuvem(nd)          # banido na nuvem: aqui também
		mudou.emit()
	elif not nd.is_empty() and not BAN.igual(L, nd) and (BAN.da_equipe(L) or (String(nd.get("m", "")) == "admin" \
			and int(nd.get("t", 0)) >= int(L.get("t", 0)))):
		# a equipe mudou o banimento (tempo, motivo, texto) ou decidiu depois do banimento automático daqui: vale o da
		# nuvem (o automático mais novo que a decisão da equipe continua valendo)
		L = BAN.de_nuvem(nd)
		mudou.emit()
	# perdoado pela equipe? (um banimento perdoado com a hora deste e nenhum outro ainda valendo)
	var perdoado := false
	for a in alvos:
		var d: Dictionary = docs[a]
		if _ban_perdoado(d) and int(d.t) == int(L.get("t", -1)):
			perdoado = true
	if perdoado and nd.is_empty():
		if erro:
			return false          # falta ler um deles (pode estar banido lá): decide na próxima
		BAN.perdoar()
		load("res://scripts/guarda.gd")._pego = false   # a guarda volta a olhar o aparelho
		mudou.emit()
		return true
	if int(L.get("ate", 0)) > 0:
		return not erro           # banimento por tempo: só a equipe grava na nuvem
	# para sempre: a nuvem precisa ter este banimento na conta e no aparelho (cria, ou bane de novo depois de um perdão
	# ou do fim de um banimento por tempo); o do e-mail só a equipe grava
	var tudo := not erro
	for a in alvos:
		if String(a).begins_with("e_"):
			continue
		var d: Dictionary = docs[a]
		if d.has("erro") or _ban_ativo(d):
			continue
		var feito := await _ban_gravar(String(a), L, d)
		if not feito:
			tudo = false
	return tudo

## d vale mais que o outro? (para sempre > por tempo; o que acaba depois > o que acaba antes)
static func _mais_forte(d: Dictionary, o: Dictionary) -> bool:
	var a := int(d.get("ate", 0))
	var b := int(o.get("ate", 0))
	if b <= 0:
		return false
	return a <= 0 or a > b

## lê os documentos do banimento ao mesmo tempo: {alvo: {} (não tem) | os campos | {"erro": código}}
func _ban_ler(alvos: Array) -> Dictionary:
	var res := {}
	var falta := [alvos.size()]
	for a in alvos:
		_ban_ler_um(String(a), res, falta)
	while falta[0] > 0:
		await get_tree().process_frame
	return res

func _ban_ler_um(a: String, res: Dictionary, falta: Array) -> void:
	var r := await _http(_fs + "bans/" + a + "?key=" + KEY, HTTPClient.METHOD_GET)
	res[a] = _ban_doc(r)
	falta[0] -= 1

static func _ban_doc(r: Dictionary) -> Dictionary:
	if int(r.code) == 404:
		return {}
	if int(r.code) != 200:
		return {"erro": int(r.code)}
	return _ban_campos((r.data as Dictionary).get("fields", {}))

static func _ban_campos(f: Dictionary) -> Dictionary:
	return {"m": _campo(f, "m"), "id": _campo(f, "id"), "t": int(_campo(f, "t")), "x": _campo(f, "x"), "ap": _campo(f, "ap"),
		"n": int(_campo(f, "n")), "p": int(_campo(f, "p")), "ate": int(_campo(f, "ate")), "cat": _campo(f, "cat"),
		"txt": _campo(f, "txt"), "rec": _campo(f, "rec") == "1"}

## vale agora: banido (n > p) e, se for por tempo, o tempo ainda não acabou (hora da nuvem)
static func _ban_ativo(d: Dictionary) -> bool:
	if d.is_empty() or d.has("erro") or int(d.n) <= int(d.p):
		return false
	var ate := int(d.get("ate", 0))
	return ate <= 0 or int(Time.get_unix_time_from_system()) + int(BAN.hora_dif) < ate

static func _ban_perdoado(d: Dictionary) -> bool:
	return not d.is_empty() and not d.has("erro") and int(d.n) >= 1 and int(d.p) >= int(d.n)

## grava o banimento deste aparelho (L) no documento a; d: o que a nuvem tem ({} = nada; perdoado = bane de novo).
## O da conta vai com o login dela; o do aparelho, sem login
func _ban_gravar(a: String, L: Dictionary, d: Dictionary) -> bool:
	var conta := a.begins_with("c_")
	var cab := PackedStringArray(["Content-Type: application/json"])
	var chave := "key=" + KEY
	if conta:
		var ok := await _token()
		if not ok or a != "c_" + String(dados.get("uid", "")):
			return false
		cab = _auth(_idt)
		chave = ""
	var gid := String(L.get("id", ""))
	if gid == "":
		gid = String(Game.profile.get("id", ""))
	var f := {"m": {"stringValue": String(L.get("m", "")).left(20)}, "id": {"stringValue": gid.left(20)},
		"t": {"integerValue": str(int(L.get("t", 0)))}}
	var x := String(L.get("x", ""))
	if x != "":
		f["x"] = {"stringValue": x.left(200)}
	if conta:
		f["ap"] = {"stringValue": BAN.aparelho()}
	if String(L.get("cat", "")) != "":
		f["cat"] = {"stringValue": String(L.cat).left(20)}
	if String(L.get("txt", "")) != "":
		f["txt"] = {"stringValue": String(L.txt).left(500)}
	if bool(L.get("rec", false)):
		f["rec"] = {"booleanValue": true}
	var r: Dictionary
	if d.is_empty():
		f["n"] = {"integerValue": "1"}
		f["p"] = {"integerValue": "0"}
		r = await _http(_fs + "bans?documentId=" + a + ("&" + chave if chave != "" else ""), HTTPClient.METHOD_POST, cab,
			JSON.stringify({"fields": f}))
	else:
		f["n"] = {"integerValue": str(int(d.n) + 1)}
		var q := PackedStringArray()
		for k in ["m", "id", "t", "x", "n", "ate", "cat", "txt", "txtpt", "rec"] + (["ap"] if conta else []):
			q.append("updateMask.fieldPaths=" + k)
		q.append("currentDocument.exists=true")
		if chave != "":
			q.append(chave)
		r = await _http(_fs + "bans/" + a + "?" + "&".join(q), HTTPClient.METHOD_PATCH, cab, JSON.stringify({"fields": f}))
	if int(r.code) == 401 or int(r.code) == 403:
		if conta:
			_idt = ""
		push_warning("Conta: a nuvem recusou o banimento (%d %s)" % [int(r.code), _msg(r.data)])
	return int(r.code) == 200

## REGISTRO DE IDs (coleção ids): ids/<ID do jogo> = {uid, t}. O primeiro que registrar é o dono; ninguém muda nem
## apaga. Os IDs da equipe (Game.ALL_ACCESS: tudo liberado) só valem na conta dona deles: confere
## a cada abertura; os comuns, uma vez só
func registrar_id() -> void:
	if _id_ocupado or not _nuvem_ban() or not registrado():
		return
	var gid := String(Game.profile.get("id", "")).to_upper()
	var uid := String(dados.get("uid", ""))
	if not gid.begins_with("DZ-") or gid == id_conferido:
		return
	var adm := ids_admin.has(gid)
	if not adm and String(dados.get("id_reg", "")) == gid + "|" + uid:
		id_conferido = gid
		return
	_id_ocupado = true
	_id_t = _agora()
	var dono := await _id_dono(gid, uid)
	_id_ocupado = false
	if dono == "" or String(dados.get("uid", "")) != uid or String(Game.profile.get("id", "")).to_upper() != gid:
		return                    # sem internet (tenta de novo depois), ou a conta ou o perfil mudou no meio
	id_de_outro = dono != uid
	if dono != uid:
		push_warning("Conta: o ID %s está registrado em outra conta" % gid)
		admin = false
		mudou.emit()
		return
	id_conferido = gid
	if not adm:
		dados["id_reg"] = gid + "|" + uid
		_gravar()
		return
	admin = true
	Game._grant_all()             # o que entrou no jogo depois já chega liberado
	mudou.emit()

## dono do ID na nuvem (registra para esta conta se ninguém tiver): o uid, ou "" (sem internet)
func _id_dono(gid: String, uid: String) -> String:
	var ok := await _token()
	if not ok:
		return ""
	var r := await _http(_fs + "ids/" + gid, HTTPClient.METHOD_GET, _auth(_idt))
	if int(r.code) == 200:
		return _campo((r.data as Dictionary).get("fields", {}), "uid")
	if int(r.code) != 404:
		if int(r.code) == 401 or int(r.code) == 403:
			_idt = ""
		return ""
	var c := await _http(_fs + "ids?documentId=" + gid, HTTPClient.METHOD_POST, _auth(_idt),
		JSON.stringify({"fields": {"uid": {"stringValue": uid}, "t": {"timestampValue": _ts()}}}))
	if int(c.code) == 200:
		return uid
	if int(c.code) == 409 or int(c.code) == 403:
		var r2 := await _http(_fs + "ids/" + gid, HTTPClient.METHOD_GET, _auth(_idt))   # outra conta registrou antes
		if int(r2.code) == 200:
			return _campo((r2.data as Dictionary).get("fields", {}), "uid")
	return ""

## DENÚNCIAS (coleção denuncias): quem a vigia tirou da partida (banimento.gd denuncia_auto) e a denúncia do
## espectador (denuncia_jogador, m = "jogador") sobem para a equipe ver no app DZ Painel; o que subiu sai do aparelho
func subir_denuncias() -> void:
	if _den_ocupado or not _nuvem_ban() or not registrado() or not FileAccess.file_exists(BAN.DENUNCIAS):
		return
	var l = JSON.parse_string(FileAccess.get_file_as_string(BAN.DENUNCIAS))
	if not (l is Array) or (l as Array).is_empty():
		return
	_den_ocupado = true
	_den_t = _agora()
	var ok := await _token()
	var foram := []
	if ok:
		for e in (l as Array).slice(0, 10):
			if not (e is Dictionary):
				foram.append(e)
				continue
			var pv: Array = (e.get("pv", []) as Array).duplicate() if e.get("pv") is Array else []
			while pv.size() > 0 and JSON.stringify(pv).length() > 2000:
				pv.pop_back()
			var f := {"id": {"stringValue": String(e.get("id", "")).left(20)}, "m": {"stringValue": String(e.get("m", "")).left(20)},
				"partida": {"stringValue": String(e.get("partida", "")).left(64)}, "por": {"stringValue": String(e.get("por", "")).left(20)},
				"uid": {"stringValue": String(dados.get("uid", ""))}, "t": {"integerValue": str(int(e.get("t", 0)))},
				"pv": {"stringValue": JSON.stringify(pv)}}
			var r := await _http(_fs + "denuncias", HTTPClient.METHOD_POST, _auth(_idt), JSON.stringify({"fields": f}))
			if int(r.code) != 200:
				if int(r.code) == 401 or int(r.code) == 403:
					_idt = ""
				break
			foram.append(e)
	if not foram.is_empty():
		# relê (pode ter chegado outra enquanto mandava) e tira só as que subiram
		var l2 = JSON.parse_string(FileAccess.get_file_as_string(BAN.DENUNCIAS)) if FileAccess.file_exists(BAN.DENUNCIAS) else []
		var resto := []
		for e in (l2 if l2 is Array else []):
			if not foram.has(e):
				resto.append(e)
		var fa := FileAccess.open(BAN.DENUNCIAS, FileAccess.WRITE)
		if fa:
			fa.store_string(JSON.stringify(resto))
			fa.close()
	_den_ocupado = false

# ---------------- equipe do jogo (app DZ Painel, fora do jogo) ----------------
## A equipe cuida do jogo pelo app separado DZ Painel (o jogo não tem painel de admin). O jogo só: deixa na conta o
## que a equipe precisa ver (perfis/<uid>: e-mail da conta Google, língua, aparelho e quando entrou), marca o dia de
## jogo (ativos/<dia>_<uid>, estatística), recebe as cartinhas da equipe (correio), manda a pergunta do SUPORTE (ou a
## contestação do banimento), lê os preços da recarga e anota as compras da loja (compras, estatística).
const CORREIO_CADA := 300.0       # s: no saguão olha o correio da equipe de tanto em tanto
const VISTO_CADA := 6 * 3600.0    # s: de quanto em quanto atualiza o "visto" com o jogo aberto
const SEMANA := 604800            # s: uma mensagem para o suporte por semana
const SUPORTE_MAX := 600          # letras da mensagem
const RECARGA_ARQ := "user://recarga.json"
var _correio_t := -1000.0
var _correio_ocupado := false
var _visto_t := -1000.0
var _visto_ocupado := false
var _hora_dif := 0                # hora da nuvem - hora do celular (cabeçalho Date das respostas)
var hora_nuvem := 0               # hora da nuvem na última resposta (0 = a nuvem ainda não respondeu)
var hora_ms := 0                  # Time.get_ticks_msec() dessa resposta

## hora certa: a da nuvem depois da primeira resposta (mudar o relógio do celular não encurta banimento nem semana)
func agora_real() -> int:
	return int(Time.get_unix_time_from_system()) + _hora_dif

## hora firme: a da última resposta da nuvem mais o tempo que passou desde ela pelo relógio interno do jogo (mudar o
## relógio do celular com o jogo aberto não mexe nela); 0 = a nuvem ainda não respondeu (prêmio diário, diario.gd)
func agora_firme() -> int:
	if hora_nuvem <= 0:
		return 0
	return hora_nuvem + int((Time.get_ticks_msec() - hora_ms) / 1000)

## dia do Brasil (UTC-3) em número: 20261219
static func dia_br(t: int) -> int:
	var d := Time.get_datetime_dict_from_unix_time(t - 3 * 3600)
	return int(d.year) * 10000 + int(d.month) * 100 + int(d.day)

## e-mail da conta Google (vem assinado pelo Firebase dentro do token de acesso)
func email() -> String:
	return String(dados.get("email", ""))

## resumo do e-mail para o banimento por e-mail (bans/e_<resumo>): excluir a conta e criar outra com o mesmo e-mail
## não tira o banimento
static func email_chave(em: String) -> String:
	return ("dz-email|" + em.strip_edges().to_lower()).sha256_text().substr(0, 24)

static func _jwt(t: String) -> Dictionary:
	var p := t.split(".")
	if p.size() < 2:
		return {}
	var s := p[1].replace("-", "+").replace("_", "/")
	while s.length() % 4 != 0:
		s += "="
	var d = JSON.parse_string(Marshalls.base64_to_raw(s).get_string_from_utf8())
	return d if d is Dictionary else {}

func _guardar_email(idt: String) -> void:
	var em := String(_jwt(idt).get("email", "")).strip_edges().to_lower()
	if em != "" and em != String(dados.get("email", "")) and logado():
		dados["email"] = em
		_gravar()

## o que a equipe vê da conta (perfis/<uid>: email, lang, ap, visto) e o dia de jogo (ativos/<dia>_<uid>): ao chegar
## no saguão e de 6 em 6 horas com o jogo aberto
func marcar_visto() -> void:
	if _visto_ocupado or not registrado() or not _sessao_ok():
		return
	_visto_ocupado = true
	_visto_t = _agora()
	var ok := await _token()
	var uid := String(dados.get("uid", ""))
	if ok:
		var f := {"lang": {"stringValue": String(load("res://scripts/lang.gd").atual)}, "ap": {"stringValue": BAN.aparelho()},
			"visto": {"timestampValue": _ts()}}
		if email() != "":
			f["email"] = {"stringValue": email()}
		var q := PackedStringArray(["currentDocument.exists=true"])
		for k in f:
			q.append("updateMask.fieldPaths=" + k)
		var r := await _http(_fs + "perfis/" + uid + "?" + "&".join(q), HTTPClient.METHOD_PATCH, _auth(_idt),
			JSON.stringify({"fields": f}))
		if int(r.code) == 401 or int(r.code) == 403:
			_idt = ""
		var dia := dia_br(agora_real())
		if int(r.code) == 200 and int(dados.get("ativo_dia", 0)) != dia and String(dados.get("uid", "")) == uid:
			var c := await _http(_fs + "ativos?documentId=%d_%s" % [dia, uid], HTTPClient.METHOD_POST, _auth(_idt),
				JSON.stringify({"fields": {"dia": {"integerValue": str(dia)}, "t": {"timestampValue": _ts()}}}))
			if (int(c.code) == 200 or int(c.code) == 409) and String(dados.get("uid", "")) == uid:
				dados["ativo_dia"] = dia
				_gravar()
	_visto_ocupado = false

## CORREIO DA EQUIPE (correio/<uid>/cartas): mensagem, advertência, resposta do suporte e Moedas DZ ou dinheiro (+ ou -)
## mandados pelo app. Cada carta vira uma cartinha em MENSAGENS (presentes.gd de_equipe; moedas entram na hora) e sai
## da nuvem; a mesma carta nunca entra duas vezes (o ID dela fica anotado no perfil)
func correio_checar() -> void:
	if _correio_ocupado or not registrado() or not _sessao_ok():
		return
	_correio_ocupado = true
	_correio_t = _agora()
	var ok := await _token()
	var uid := String(dados.get("uid", ""))
	if ok:
		var r := await _http(_fs + "correio/" + uid + "/cartas?pageSize=30", HTTPClient.METHOD_GET, _auth(_idt))
		if int(r.code) == 200 and String(dados.get("uid", "")) == uid:
			var PR = load("res://scripts/presentes.gd")
			var chegou := false
			for doc in ((r.data as Dictionary).get("documents", []) as Array):
				if not (doc is Dictionary):
					continue
				var cid := String(doc.get("name", "")).get_file()
				if cid == "":
					continue
				if PR.de_equipe(cid, _carta(doc.get("fields", {}))):
					chegou = true
				await _http(_fs + "correio/" + uid + "/cartas/" + cid, HTTPClient.METHOD_DELETE, _auth(_idt))
			if chegou:
				Game.save()
				correio_novo.emit()
		elif int(r.code) == 401 or int(r.code) == 403:
			_idt = ""
	_correio_ocupado = false

static func _carta(f: Dictionary) -> Dictionary:
	return {"tipo": _campo(f, "tipo"), "titulo": _campo(f, "titulo"), "texto": _campo(f, "texto"), "de": _campo(f, "de"),
		"t": int(_campo(f, "t")), "dz": int(_campo(f, "dz")), "din": int(_campo(f, "din")), "n": int(_campo(f, "n"))}

## SUPORTE: uma mensagem por semana para a equipe (suporte/<uid>_<semana>; a nuvem não deixa duas na mesma semana).
## tipo: "pergunta" (Configurações > Suporte) ou "recurso" (CONTESTAR na tela de banimento). A resposta chega numa
## cartinha em MENSAGENS, na língua do jogador. Devolve "" (foi) ou o motivo (em português; a tela traduz)
func suporte_enviar(texto: String, tipo := "pergunta") -> String:
	texto = texto.strip_edges().left(SUPORTE_MAX)
	if texto.length() < 5:
		return "Escreva a sua mensagem."
	if not registrado():
		return "Entre na sua conta para falar com a equipe."
	if suporte_espera() > 0:
		return "Você já mandou uma mensagem esta semana."
	var ok := await _token()
	if not ok:
		return "Sem conexão. Tente de novo."
	var uid := String(dados.get("uid", ""))
	var t := agora_real()
	var sem0 := floori(t / float(SEMANA))
	var code := 0
	for sem in [sem0, sem0 - 1, sem0 + 1]:      # relógio do celular na virada da semana: a nuvem escolhe
		var f := {"uid": {"stringValue": uid}, "id": {"stringValue": String(Game.profile.get("id", "")).left(20)},
			"nome": {"stringValue": String(Game.profile.get("name", "")).left(20)},
			"lang": {"stringValue": String(load("res://scripts/lang.gd").atual)},
			"texto": {"stringValue": texto}, "tipo": {"stringValue": tipo}, "t": {"integerValue": str(t)},
			"sem": {"integerValue": str(sem)}}
		if email() != "":
			f["email"] = {"stringValue": email()}
		var r := await _http(_fs + "suporte?documentId=%s_%d" % [uid, sem], HTTPClient.METHOD_POST, _auth(_idt),
			JSON.stringify({"fields": f}))
		code = int(r.code)
		if code != 403:
			break
	if code == 403 and String(dados.get("uid", "")) == uid:
		# a nuvem recusou as três semanas: talvez já tenha a mensagem desta semana (mandada antes de reinstalar o jogo)
		var j := await _http(_fs + "suporte/%s_%d" % [uid, sem0], HTTPClient.METHOD_GET, _auth(_idt))
		if int(j.code) == 200:
			code = 409
			t = maxi(int(_campo((j.data as Dictionary).get("fields", {}), "t")), sem0 * SEMANA)
	if String(dados.get("uid", "")) != uid:
		return "Sem conexão. Tente de novo."
	if code == 200 or code == 409:
		dados["suporte_t"] = t
		if code == 200:
			dados["suporte_txt"] = texto.left(200)
		_gravar()
		return "" if code == 200 else "Você já mandou uma mensagem esta semana."
	if code == 401 or code == 403:
		_idt = ""
		return "Não foi possível enviar agora. Tente mais tarde."
	return "Sem conexão. Tente de novo."

## segundos até poder mandar outra mensagem (0 = pode)
func suporte_espera() -> int:
	var t0 := int(dados.get("suporte_t", 0))
	return 0 if t0 <= 0 else maxi(0, t0 + SEMANA - agora_real())

## preços da RECARGA que a equipe muda no app (config/recarga: "dz" e "din" em JSON, como shop.gd DZ_PACKS). Lidos ao
## abrir o jogo e guardados no celular (valem sem internet); a loja confere cada pacote (shop.gd pacotes)
## DZ ROYALE: configuração que a equipe mudou na nuvem (config/dz_royale, campo de texto "json"); sem o documento
## vale a do jogo. scripts/dz_royale/dzr_config.gd confere tudo antes de usar (com erro, fica a do jogo)
func dzr_ler() -> void:
	var r := await _http(_fs + "config/dz_royale?key=" + KEY, HTTPClient.METHOD_GET)
	if int(r.code) != 200 and int(r.code) != 404:
		return
	var txt := ""
	if int(r.code) == 200:
		txt = _campo((r.data as Dictionary).get("fields", {}), "json")
	load("res://scripts/dz_royale/dzr_config.gd").da_nuvem(txt)
	load("res://scripts/dz_royale/dzr_itens.gd").limpar()

func recarga_ler() -> void:
	var r := await _http(_fs + "config/recarga?key=" + KEY, HTTPClient.METHOD_GET)
	if int(r.code) != 200 and int(r.code) != 404:
		return
	var cfg := {}
	if int(r.code) == 200:
		var f: Dictionary = (r.data as Dictionary).get("fields", {})
		for k in ["dz", "din"]:
			var l = JSON.parse_string(_campo(f, k))
			if l is Array:
				cfg[k] = l
	var fa := FileAccess.open(RECARGA_ARQ, FileAccess.WRITE)
	if fa:
		fa.store_string(JSON.stringify(cfg))
		fa.close()
	load("res://scripts/shop.gd").recarga_mudou()

## compra na loja (estatística do app): compras/<auto> = {uid, id, item, moeda ("dz" | "din"), preco, t}
func compra(item: String, moeda: String, preco: int) -> void:
	if not registrado() or not _nuvem_ban():
		return
	var ok := await _token()
	if not ok:
		return
	var f := {"uid": {"stringValue": String(dados.get("uid", ""))}, "id": {"stringValue": String(Game.profile.get("id", "")).left(20)},
		"item": {"stringValue": item.left(64)}, "moeda": {"stringValue": moeda}, "preco": {"integerValue": str(maxi(0, preco))},
		"t": {"integerValue": str(agora_real())}}
	var r := await _http(_fs + "compras", HTTPClient.METHOD_POST, _auth(_idt), JSON.stringify({"fields": f}))
	if int(r.code) == 401 or int(r.code) == 403:
		_idt = ""

# ---------------- peças ----------------
## token de acesso válido (troca o refresh token quando vence); login recusado vira "expirou"
func _token() -> bool:
	if _idt != "" and _agora() < _idt_ate:
		return true
	var d := await _trocar(String(dados.get("rt", "")))
	if d.has("id_token"):
		_idt = String(d.id_token)
		_idt_ate = _agora() + float(int(d.get("expires_in", "3600"))) - 300.0
		_guardar_email(_idt)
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
	if code > 0:
		_hora_do(r[2])
	var j := JSON.new()
	var d = j.data if j.parse((r[3] as PackedByteArray).get_string_from_utf8()) == OK else null
	return {"code": code, "data": d if d is Dictionary else {}, "lista": d if d is Array else []}

## cabeçalho Date da resposta ("Sat, 19 Dec 2026 11:23:32 GMT"): guarda a diferença para o relógio do celular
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
			_hora_dif = t - int(Time.get_unix_time_from_system())
			BAN.hora_dif = _hora_dif
			hora_nuvem = t
			hora_ms = Time.get_ticks_msec()
		return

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
		if c.has("booleanValue"):
			return "1" if bool(c.booleanValue) else ""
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

## aviso com um botão só, no estilo das perguntas (por cima de tudo, fica mesmo trocando de tela)
func avisar(titulo: String, texto: String, botao := "OK", cb := Callable()) -> void:
	perguntar(titulo, texto, botao, "", cb)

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
		if cb.is_valid():
			cb.call(r)
	for i in 2:
		if i == 0 and nao == "":
			continue                      # aviso: só o botão da direita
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
				_dlg_fim.call(resp), "confirmar" if resp else "fechar")
