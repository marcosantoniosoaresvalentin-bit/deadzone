## Mochila e equipamento do jogador.
##  - 3 lugares de arma: 2 armas principais (fuzil, submetralhadora, escopeta, sniper) e 1 pistola;
##    cada arma guarda as balas do pente e os acessórios encaixados (mira/luneta e silenciador);
##  - munição por calibre, kits, bebidas, granadas e acessórios soltos ocupam espaço na mochila;
##  - capacete e colete (níveis 1 a 3, com durabilidade) e mochila (nível 1 a 3 aumenta o espaço).
extends RefCounted

const DZItems = preload("res://scripts/items.gd")
const COFRE = preload("res://scripts/cofre.gd")

## cofre anti-trapaça (cofre.gd): cópias cifradas ao lado dos números (declaradas antes, para nascerem iguais);
## quem troca o dicionário inteiro passa pelo setter; add/take acertam a cópia de cada chave
var _ac := {}
var _ic := {}
var _hc := COFRE.cifra(0.0)
var _vc := COFRE.cifra(0.0)
var _bc := COFRE.cifra(0.0)
var _infc := COFRE.cifra(0.0)
var _cofre_on := false   # o dono está inscrito no cofre (cofre_recifra): quem grava confere a cópia antes (cofre.gd antes)

var slots := [null, null, null]
var hand := -1
var ammo := {}:
	set(v):
		if _cofre_on:
			COFRE.antes_dic(ammo, _ac, "munição ")
		ammo = v
		_ac = COFRE.cifra_dic(ammo)
var items := {}:
	set(v):
		if _cofre_on:
			COFRE.antes_dic(items, _ic, "item ")
		items = v
		_ic = COFRE.cifra_dic(items)
var helmet := ""
var helmet_hp := 0.0:
	set(v):
		if _cofre_on:
			COFRE.antes(helmet_hp, _hc, "capacete")
		helmet_hp = v
		_hc = COFRE.cifra(helmet_hp)
var vest := ""
var vest_hp := 0.0:
	set(v):
		if _cofre_on:
			COFRE.antes(vest_hp, _vc, "colete")
		vest_hp = v
		_vc = COFRE.cifra(vest_hp)
var bag := 0:
	set(v):
		if _cofre_on:
			COFRE.antes(float(bag), _bc, "mochila")
		bag = v
		_bc = COFRE.cifra(float(bag))
var infinite := false:   # treino: munição da bolsa infinita (o pente continua acabando)
	set(v):
		if _cofre_on:
			COFRE.antes(1.0 if infinite else 0.0, _infc, "munição infinita")
		infinite = v
		_infc = COFRE.cifra(1.0 if infinite else 0.0)
## pilhas da tela da mochila: [{k, n}] na ordem que o jogador arrumou. É só a arrumação: as quantidades
## de verdade continuam em ammo/items (stacks() acerta as pilhas com o que existe, sem criar nem sumir nada)
var order: Array = []

func cap() -> float:
	return DZItems.BAG_CAP[bag]

func used() -> float:
	var u := 0.0
	for c in ammo:
		u += float(ammo[c]) * DZItems.AMMO_SIZE
	for k in items:
		u += float(items[k]) * DZItems.size_of(k)
	return u

func room() -> float:
	return cap() - used()

## quantos desse item cabem (n no máximo)
func fits(key: String, n: int) -> int:
	var mx := int(DZItems.ITEMS.get(key, {}).get("max", 0))
	if mx > 0:
		n = mini(n, maxi(0, mx - count(key)))     # escudo: só um por jogador
	var s := DZItems.size_of(key)
	if s <= 0.0:
		return n
	return clampi(int(floor((room() + 0.001) / s)), 0, n)

func count(key: String) -> int:
	if key.begins_with("ammo:"):
		if infinite:
			return 9999
		return int(ammo.get(key.substr(5), 0))
	return int(items.get(key, 0))

func add(key: String, n: int) -> void:
	if n <= 0:
		return
	if key.begins_with("ammo:"):
		var c := key.substr(5)
		_antes(ammo, _ac, c, "munição ")
		ammo[c] = int(ammo.get(c, 0)) + n
		_ac[c] = COFRE.cifra(float(ammo[c]))
	else:
		_antes(items, _ic, key, "item ")
		items[key] = int(items.get(key, 0)) + n
		_ic[key] = COFRE.cifra(float(items[key]))

## antes de gravar uma quantidade pelo jogo: a que está lá tem que bater com a cópia (cofre.gd antes)
func _antes(d: Dictionary, c: Dictionary, k: String, o: String) -> void:
	if _cofre_on and (d.has(k) or c.has(k)):
		COFRE.antes(float(d.get(k, 0)), int(c.get(k, 0)), o + k)

func take(key: String, n: int) -> int:
	if infinite and key.begins_with("ammo:"):
		return n
	var have := count(key)
	var k := mini(have, n)
	if k <= 0:
		return 0
	if key.begins_with("ammo:"):
		var c := key.substr(5)
		_antes(ammo, _ac, c, "munição ")
		ammo[c] = have - k
		_ac[c] = COFRE.cifra(float(ammo[c]))
		if ammo[c] <= 0:
			ammo.erase(c)
			_ac.erase(c)
	else:
		_antes(items, _ic, key, "item ")
		items[key] = have - k
		_ic[key] = COFRE.cifra(float(items[key]))
		if items[key] <= 0:
			items.erase(key)
			_ic.erase(key)
	return k

## cofre anti-trapaça: "" = os números batem com as cópias; senão o que foi mexido por fora do jogo
func cofre_confere() -> String:
	if not COFRE.ok(helmet_hp, _hc):
		return "capacete"
	if not COFRE.ok(vest_hp, _vc):
		return "colete"
	if not COFRE.ok(float(bag), _bc):
		return "mochila"
	if not COFRE.ok(1.0 if infinite else 0.0, _infc):
		return "munição infinita"
	var k := COFRE.ok_dic(ammo, _ac)
	if k != "":
		return "munição " + k
	k = COFRE.ok_dic(items, _ic)
	if k != "":
		return "item " + k
	return ""

## chave nova: cifra tudo de novo
func cofre_recifra() -> void:
	_cofre_on = true
	_hc = COFRE.cifra(helmet_hp)
	_vc = COFRE.cifra(vest_hp)
	_bc = COFRE.cifra(float(bag))
	_infc = COFRE.cifra(1.0 if infinite else 0.0)
	_ac = COFRE.cifra_dic(ammo)
	_ic = COFRE.cifra_dic(items)

func weapon() -> Dictionary:
	return slots[hand] if hand >= 0 and slots[hand] != null else {}

func weapon_data(i := -1) -> Dictionary:
	var s = slots[hand if i < 0 else i] if (hand >= 0 or i >= 0) else null
	return DZItems.WEAPONS.get(s.id, {}) if s != null else {}

## alguma das armas (os 3 lugares) usa esse calibre? (coleta automática e balas do pente da arma que sai)
func usa_calibre(cal: String) -> bool:
	if cal == "":
		return false
	for s in slots:
		if s != null and String(DZItems.WEAPONS.get(String(s.id), {}).get("cal", "")) == cal:
			return true
	return false

## lugar para uma arma nova: pistola no 3º; as outras no 1º ou 2º vazio (-1 = cheio)
func free_slot(id: String) -> int:
	if DZItems.WEAPONS[id].kind == "pistol":
		return 2 if slots[2] == null else -1
	for i in 2:
		if slots[i] == null:
			return i
	return -1

func armor_cut(head: bool) -> float:
	var k := helmet if head else vest
	if k == "":
		return 0.0
	return DZItems.ARMOR_CUT[int(DZItems.ITEMS[k].lv)]

## heals/curas e granadas que o jogador tem (para os menus)
func list_type(types: Array) -> Array:
	var out := []
	for k in DZItems.ITEMS:
		if items.has(k) and String(DZItems.ITEMS[k].type) in types:
			out.append(k)
	return out

# ---------------- pilhas (arrumação da mochila) ----------------
## tudo o que fica na lista da mochila: chave -> quantidade
func totals() -> Dictionary:
	var t := {}
	if not infinite:
		for c in ammo:
			if int(ammo[c]) > 0:
				t["ammo:" + String(c)] = int(ammo[c])
	for k in items:
		if int(items[k]) > 0:
			t[String(k)] = int(items[k])
	return t

## acerta as pilhas com as quantidades reais (chegou item novo: soma na última pilha dele ou abre uma;
## saiu item: tira das últimas pilhas) e devolve a lista arrumada
func stacks() -> Array:
	var t := totals()
	var have := {}
	for e in order:
		have[e.k] = int(have.get(e.k, 0)) + int(e.n)
	for k in have:
		var diff: int = int(t.get(k, 0)) - int(have[k])
		if diff < 0:
			var i := order.size() - 1
			while diff < 0 and i >= 0:
				if order[i].k == k:
					var cut := mini(int(order[i].n), -diff)
					order[i].n = int(order[i].n) - cut
					diff += cut
				i -= 1
		elif diff > 0:
			for i in range(order.size() - 1, -1, -1):
				if order[i].k == k:
					order[i].n = int(order[i].n) + diff
					break
	for k in t:
		if not have.has(k):
			order.append({"k": k, "n": int(t[k])})
	order = order.filter(func(e): return int(e.n) > 0)
	return order

## divide a pilha i: separa "a" unidades numa pilha nova logo depois dela
func split(i: int, a: int) -> bool:
	stacks()
	if i < 0 or i >= order.size():
		return false
	var n := int(order[i].n)
	if a <= 0 or a >= n:
		return false
	order[i].n = n - a
	order.insert(i + 1, {"k": order[i].k, "n": a})
	return true

## arrastar uma pilha para outro lugar da lista (mesmo item em cima de outra pilha: junta as duas)
func move_stack(from: int, to: int) -> void:
	stacks()
	if from < 0 or from >= order.size() or from == to:
		return
	var e: Dictionary = order[from]
	if to >= 0 and to < order.size() and order[to].k == e.k:
		order[to].n = int(order[to].n) + int(e.n)
		order.remove_at(from)
		return
	order.remove_at(from)
	order.insert(clampi(to, 0, order.size()), e)       # descendo fica embaixo do alvo, subindo fica em cima
