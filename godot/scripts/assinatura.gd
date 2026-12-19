## ASSINATURA DAS MENSAGENS DA PARTIDA (anti-trapaça, vigia_partida.gd): cada aparelho tem uma chave RSA, criada uma
## vez e guardada nele. As mensagens importantes da partida (dano, abates, saída, bots, atropelamento, granadas,
## banimento e 1 de cada 5 estados) saem assinadas com ela:
##  - ninguém consegue se passar por outro jogador (a assinatura só fecha com a chave dele);
##  - o que um trapaceiro mandou vira prova: só a chave dele faz aquela assinatura (banimento com prova);
##  - assinar fica numa linha de trabalho separada (não pesa no quadro do jogo); conferir é rápido;
##  - a assinatura vai no fim do próprio texto: {...,"_sg":"<base64>"} (quem não confere lê normal).
## Sem dado pessoal: só a chave pública vai para a partida.
extends Node

const ARQ := "user://chave_partida.pem"
const BITS := 1024
const MARCA := ',"_sg":"'        # onde começa a assinatura no fim do texto (nome que nenhuma outra mensagem usa)

static var eu: Node              # a instância (fica na raiz da árvore, criada no Game.init)
static var _c: Crypto            # para conferir (no quadro do jogo)

var pub_pem := ""                # chave pública (texto), pronta depois que a linha de trabalho carrega/cria a chave
var pronto := false
var _th: Thread
var _mx := Mutex.new()
var _sem := Semaphore.new()
var _fila: Array = []            # [texto, id do objeto, método, extra]
var _sair := false

func _enter_tree() -> void:
	eu = self

func _ready() -> void:
	load("res://scripts/vigia_partida.gd").teto("")      # tetos de dano guardados já na abertura do jogo
	_th = Thread.new()
	_th.start(_trabalho)

func _exit_tree() -> void:
	_mx.lock()
	_sair = true
	_mx.unlock()
	_sem.post()
	if _th and _th.is_started():
		_th.wait_to_finish()
	if eu == self:
		eu = null

## chave pública pronta? (texto vazio = ainda carregando)
static func chave_publica() -> String:
	if eu == null:
		return ""
	eu._mx.lock()
	var s: String = eu.pub_pem
	eu._mx.unlock()
	return s

## assina o texto JSON em segundo plano; pronto, chama obj.metodo(texto_assinado, extra) no quadro do jogo.
## false = sem assinador (teste sem o Game.init): quem chamou manda sem assinatura
static func assinar(txt: String, obj: Object, metodo: StringName, extra: Variant = null) -> bool:
	if eu == null or not is_instance_valid(eu) or not txt.ends_with("}"):
		return false
	eu._mx.lock()
	eu._fila.append([txt, obj.get_instance_id(), metodo, extra])
	eu._mx.unlock()
	eu._sem.post()
	return true

func _trabalho() -> void:
	var c := Crypto.new()
	var k := CryptoKey.new()
	if not (FileAccess.file_exists(ARQ) and k.load(ARQ) == OK and k.save_to_string(true).length() > 100):
		k = c.generate_rsa(BITS)
		k.save(ARQ)
	var pem := k.save_to_string(true)
	_mx.lock()
	pub_pem = pem
	pronto = true
	_mx.unlock()
	while true:
		_sem.wait()
		_mx.lock()
		if _sair:
			_mx.unlock()
			return
		var job: Array = _fila.pop_front() if not _fila.is_empty() else []
		_mx.unlock()
		if job.is_empty():
			continue
		var txt: String = job[0]
		var sig := c.sign(HashingContext.HASH_SHA256, txt.sha256_buffer(), k)
		var out := txt.substr(0, txt.length() - 1) + MARCA + Marshalls.raw_to_base64(sig) + '"}'
		_entregar.call_deferred(out, job[1], job[2], job[3])

## assina agora, no quadro do jogo (só para o aviso de saída: a conexão fecha logo depois). Sem chave: sai sem assinatura
static var _k_ja: CryptoKey
static func assinar_ja(txt: String) -> String:
	if eu == null or not FileAccess.file_exists(ARQ) or not txt.ends_with("}"):
		return txt
	if _k_ja == null:
		var k := CryptoKey.new()
		if k.load(ARQ) != OK:
			return txt
		_k_ja = k
	if _c == null:
		_c = Crypto.new()
	var sig := _c.sign(HashingContext.HASH_SHA256, txt.sha256_buffer(), _k_ja)
	return txt.substr(0, txt.length() - 1) + MARCA + Marshalls.raw_to_base64(sig) + '"}'

func _entregar(out: String, oid: int, metodo: StringName, extra: Variant) -> void:
	var o: Object = instance_from_id(oid)
	if o != null and is_instance_valid(o) and o.has_method(metodo):
		o.call(metodo, out, extra)

# ---------------- conferir (qualquer aparelho) ----------------
## separa o texto assinado: [texto como foi assinado, assinatura em bytes]; vazio = sem assinatura
static func separar(raw: String) -> Array:
	var i := raw.rfind(MARCA)
	if i < 0 or not raw.ends_with('"}') or raw.length() - i > 400:
		return []
	var b64 := raw.substr(i + MARCA.length(), raw.length() - i - MARCA.length() - 2)
	if b64.length() < 100:
		return []
	var sig := Marshalls.base64_to_raw(b64)
	if sig.size() < 64:
		return []
	return [raw.substr(0, i) + "}", sig]

## 1 = assinatura certa com essa chave, 0 = mensagem sem assinatura, -1 = assinatura errada (outro se passando)
static func confere(raw: String, chave: CryptoKey) -> int:
	var p := separar(raw)
	if p.is_empty():
		return 0
	if chave == null:
		return -1
	if _c == null:
		_c = Crypto.new()
	return 1 if _c.verify(HashingContext.HASH_SHA256, (p[0] as String).sha256_buffer(), p[1], chave) else -1

## chave pública (texto) -> CryptoKey; null = texto inválido
static func chave_de(pem: String) -> CryptoKey:
	if pem.length() < 100 or pem.length() > 2000 or not pem.begins_with("-----BEGIN PUBLIC KEY-----"):
		return null
	var k := CryptoKey.new()
	if k.load_from_string(pem, true) != OK:
		return null
	return k
