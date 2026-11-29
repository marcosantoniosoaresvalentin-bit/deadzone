## Mochila e equipamento do jogador.
##  - 3 lugares de arma: 2 armas principais (fuzil, submetralhadora, escopeta, sniper) e 1 pistola;
##    cada arma guarda as balas do pente e os acessórios encaixados (mira/luneta e silenciador);
##  - munição por calibre, kits, bebidas, granadas e acessórios soltos ocupam espaço na mochila;
##  - capacete e colete (níveis 1 a 3, com durabilidade) e mochila (nível 1 a 3 aumenta o espaço).
extends RefCounted

const DZItems = preload("res://scripts/items.gd")

var slots := [null, null, null]
var hand := -1
var ammo := {}
var items := {}
var helmet := ""
var helmet_hp := 0.0
var vest := ""
var vest_hp := 0.0
var bag := 0
var infinite := false    # treino: munição da bolsa infinita (o pente continua acabando)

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
		ammo[c] = int(ammo.get(c, 0)) + n
	else:
		items[key] = int(items.get(key, 0)) + n

func take(key: String, n: int) -> int:
	if infinite and key.begins_with("ammo:"):
		return n
	var have := count(key)
	var k := mini(have, n)
	if k <= 0:
		return 0
	if key.begins_with("ammo:"):
		var c := key.substr(5)
		ammo[c] = have - k
		if ammo[c] <= 0:
			ammo.erase(c)
	else:
		items[key] = have - k
		if items[key] <= 0:
			items.erase(key)
	return k

func weapon() -> Dictionary:
	return slots[hand] if hand >= 0 and slots[hand] != null else {}

func weapon_data(i := -1) -> Dictionary:
	var s = slots[hand if i < 0 else i] if (hand >= 0 or i >= 0) else null
	return DZItems.WEAPONS.get(s.id, {}) if s != null else {}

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
