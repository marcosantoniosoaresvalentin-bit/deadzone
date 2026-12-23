## COFRE (anti-trapaça da memória): cópia disfarçada dos números que programas de memória (GameGuardian e
## parecidos) costumam congelar ou trocar — vida, vida caído, energia, imortal, colete, capacete, balas do pente,
## munição e itens da mochila.
##  - cada número guarda ao lado a sua cópia cifrada com a chave da vez (quem escreve o número pelo jogo atualiza
##    a cópia junto: setters em player.gd/inv.gd, e o pente em gun.gd);
##  - a guarda (guarda.gd) confere tudo a cada meio segundo e troca a chave a cada GIRA_MS, recifrando tudo:
##    quem congela o número (e até a cópia) fica com a cifra velha e não bate mais;
##  - não bateu = a memória foi mexida por fora do jogo = banido (motivo "memoria").
## Só vale para quem se inscreve (vigiar: o jogador local); objeto fora da vigilância não é conferido.
extends RefCounted

const GIRA_MS := 4000

static var _k := 0                # chave da vez (aleatória)
static var _gira_t := 0
static var _donos: Array = []     # weakref dos jogadores conferidos
static var _lavado := ""          # número mexido por fora em que o jogo ia gravar por cima (antes): a próxima conferida acusa

static func _chave() -> int:
	if _k == 0:
		_k = _nova()
	return _k

static func _nova() -> int:
	var k := 0
	while k == 0 or k == _k:
		k = (randi() << 31) ^ randi()
	return k

static func _n(v: float) -> int:
	return int(roundf(v * 1024.0))

## cópia cifrada de um número (guardar ao lado dele). _n e _chave escritos aqui dentro (a mesma conta, sem as
## chamadas a mais em cada escrita protegida)
static func cifra(v: float) -> int:
	if _k == 0:
		_k = _nova()
	return int(roundf(v * 1024.0)) ^ _k

static func ok(v: float, c: int) -> bool:
	if _k == 0:
		_k = _nova()
	return (int(roundf(v * 1024.0)) ^ _k) == c

## cópias de um dicionário de quantidades (munição por calibre, itens da mochila)
static func cifra_dic(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[k] = cifra(float(d[k]))
	return out

## "" = tudo bate; senão a chave que não bate
static func ok_dic(d: Dictionary, c: Dictionary) -> String:
	for k in d:
		if not c.has(k) or not ok(float(d[k]), int(c[k])):
			return String(k)
	for k in c:
		if not d.has(k):
			return String(k)
	return ""

## quem grava um número pelo jogo (setters, add/take, pente) confere antes a cópia do número que está lá. Sem isso,
## gravar por cima "lavava" o número trocado por fora: vida 999 + levar um tiro = 989 com cópia nova, valendo.
## Só para quem está inscrito (_cofre_on nos donos: a cópia de quem não está inscrito fica com a chave velha)
static func antes(v: float, c: int, o: String) -> void:
	if _lavado == "" and not ok(v, c):
		_lavado = o

static func antes_dic(d: Dictionary, c: Dictionary, o: String) -> void:
	if _lavado == "":
		var k := ok_dic(d, c)
		if k != "":
			_lavado = o + k

## o jogador local se inscreve (player.gd, no _ready): a partir daí a guarda confere os números dele
static func vigiar(dono: Object) -> void:
	for w in _donos:
		if (w as WeakRef).get_ref() == dono:
			return
	_donos.append(weakref(dono))
	dono.cofre_recifra()          # a chave pode ter girado entre ele nascer e se inscrever

## a guarda chama a cada meio segundo: "" = tudo certo; senão o que foi mexido. Na hora certa troca a chave e
## recifra tudo de quem está inscrito (o que estiver congelado fica com a cifra velha)
static func conferir() -> String:
	if _lavado != "":
		var l := _lavado
		_lavado = ""
		return l
	var vivos := []
	var achou := ""
	for w in _donos:
		var d = (w as WeakRef).get_ref()
		if d == null or not is_instance_valid(d):
			continue
		vivos.append(w)
		if achou == "":
			achou = String(d.cofre_confere())
	_donos = vivos
	if achou != "":
		return achou
	var agora := Time.get_ticks_msec()
	if agora - _gira_t >= GIRA_MS:
		_gira_t = agora
		_k = _nova()
		for w in _donos:
			var d = (w as WeakRef).get_ref()
			if d != null and is_instance_valid(d):
				d.cofre_recifra()
	return ""
