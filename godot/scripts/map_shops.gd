## LOJAS DO MAPA (Battle Royale): 8 lojinhas (modelo assets/props/loja.glb) espalhadas por cidades,
## longe umas das outras e fora do círculo de 220 m da zona (no fim todas ficam no gás).
## A partida (semente da zona) escolhe os lugares e o estoque de cada loja: armas, equipamento,
## consumíveis, munição e especiais mudam de partida para partida, com preços em Moedas DZ.
## Munição: todos os calibres em todas as lojas, menos 2 sorteados na partida (nunca o da sniper à venda).
## Sniper: uma (e só uma) por partida, numa das lojas, sorteada entre as comuns (as .50 são só do airdrop do pager).
## Raras numa loja só: a luneta 8x às vezes, e a luneta tática às vezes e sempre mais cara que a 8x.
## Escudo de campo, pneu do carro e adrenalina estão sempre em todas as lojas.
## Perto da frente de uma loja aparece o botão do carrinho (hud_combat.gd); a tela é a mesma do
## Contra Squad (contra_shop.gd, modo "br").
extends Node3D

const DZItems = preload("res://scripts/items.gd")
const N_SHOPS := 8
const SCALE := 3.7
const NEAR := 5.5                 # metros do centro da loja para o botão aparecer
## lugares possíveis: x, chão, z, giro (a frente +X olha para o centro da cidade)
const SPOTS := [
	[238.8, 42.03, -405.9, 0.898], [-142.5, 21.44, 789.4, 2.244], [866.0, 41.54, 737.0, -3.142],
	[792.0, 17.23, 120.0, -3.142], [-910.0, 8.25, 235.0, -3.142], [-608.0, 61.24, -620.0, -3.142],
	[-168.3, 10.11, 242.7, 2.917], [666.0, 15.62, -471.0, -3.142], [-752.5, 9.79, -127.6, 2.244],
	[-133.0, 22.48, -965.4, 1.795], [429.4, 31.46, 527.5, 2.468], [376.0, 1.58, 1285.5, -1.346],
	[-700.0, 16.37, 474.0, 1.571], [496.7, 13.95, -737.2, 1.795], [-407.0, 18.44, -93.0, 2.020],
	[-1535.0, 6.00, 462.0, 1.571], [-498.0, 32.39, 894.0, -3.142], [1026.4, 19.22, 320.4, 0.449],
]
## preço base em Moedas DZ (a partida muda cada preço de -20% a +25%). A luneta tática custa no mínimo 960, mais que
## a 8x no máximo (900)
const BASE := {
	"rifle_assault_west": 420, "rifle_assault_east": 450, "rifle_battle_west": 520, "rifle_battle_east": 400,
	"smg_full_west": 300, "smg_full_east": 320, "smg_compact_east": 240, "smg_compact_west": 260,
	"shotgun_pump_east": 260, "shotgun_pump_west": 180, "shotgun_auto_east": 360, "shotgun_auto_west": 480,
	"sniper_rifle_west": 950, "sniper_rifle_east": 1000, "sniper_bolt_west": 1150,
	"pistol_compact_east": 60, "pistol_compact_west": 80, "pistol_full_east": 110, "pistol_full_west": 95,
	"colete1": 90, "colete2": 230, "colete3": 540, "capacete1": 80, "capacete2": 210, "capacete3": 490,
	"mochila1": 70, "mochila2": 190, "mochila3": 430,
	"bandagem": 45, "socorros": 120, "energetico": 80, "analgesico": 140, "adrenalina": 400,
	"granada": 110, "fumaca": 60, "atordoante": 85, "molotov": 95, "holo": 90, "luneta2": 140, "luneta3": 200,
	"luneta4": 270, "luneta6": 450, "luneta8": 720, "luneta_tat": 1200, "silenciador": 180, "escudo": 520, "pneu": 150,
	"ammo:a556": 45, "ammo:a545": 45, "ammo:a762": 60, "ammo:a9": 35, "ammo:a45": 35, "ammo:a12": 40, "ammo:a50": 90,
}
const GUNS := ["rifle_assault_west", "rifle_assault_east", "rifle_battle_west", "rifle_battle_east",
	"smg_full_west", "smg_full_east", "smg_compact_east", "smg_compact_west",
	"shotgun_pump_east", "shotgun_pump_west", "shotgun_auto_east", "shotgun_auto_west",
	"pistol_compact_east", "pistol_compact_west", "pistol_full_east", "pistol_full_west"]
## sniper da lojinha: uma por partida, sorteada entre estas (M82 e KSVK, as .50, são só do airdrop do pager)
const SNIPERS := ["sniper_rifle_west", "sniper_rifle_east", "sniper_bolt_west"]
const GEAR := [["colete1", 5.0], ["colete2", 3.0], ["colete3", 0.8], ["capacete1", 5.0], ["capacete2", 3.0],
	["capacete3", 0.8], ["mochila1", 4.0], ["mochila2", 2.5], ["mochila3", 0.7]]
const CONS := ["bandagem", "socorros", "energetico", "analgesico"]
## munição: todos os calibres do jogo; a partida tira AMMO_FORA deles de todas as lojas
const AMMO := ["ammo:a556", "ammo:a545", "ammo:a762", "ammo:a9", "ammo:a45", "ammo:a12", "ammo:a50"]
const AMMO_FORA := 2
const GUNS_N := Vector2i(4, 6)      # armas por loja (sem contar a sniper da partida)
const SPEC := [["granada", 4.0], ["fumaca", 3.0], ["atordoante", 3.0], ["molotov", 3.0], ["holo", 3.0], ["luneta2", 2.5],
	["luneta3", 1.8], ["luneta4", 1.2], ["luneta6", 0.7], ["silenciador", 1.5]]
const SCOPE8_CHANCE := 0.25        # partida com luneta 8x (numa loja só)
const TAT_CHANCE := 0.3            # partida com luneta tática (numa loja só; nem toda partida tem)

var main
var shops: Array = []              # [{pos: Vector3, fwd: Vector3, stock: [{key, price, n}]}]
var ui                             # contra_shop.gd (modo br)
var current := -1                  # loja aberta

## alcance de desenho das lojinhas (distancias.gd LOJA): no começo e quando a qualidade muda
const DIST = preload("res://scripts/distancias.gd")
var _lojas: Array = []
func aplicar_dist() -> void:
	for lj in _lojas:
		if is_instance_valid(lj):
			DIST.faixa(lj, DIST.objeto(DIST.LOJA), DIST.OBJETO_MARGEM)

func setup(m, seed: int) -> void:
	main = m
	add_to_group("dz_dist")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 31 + 7
	_place(rng)
	_stock(rng)
	var sc: PackedScene = load("res://assets/props/loja.glb")
	for s in shops:
		var lj: Node3D = sc.instantiate()
		add_child(lj)
		_lojas.append(lj)
		lj.scale = Vector3.ONE * SCALE
		lj.position = (s.pos as Vector3) + Vector3(0, 0.437 * SCALE, 0)
		lj.rotation.y = float(s.yaw)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.74, 0.86, 0.96) * SCALE
		cs.shape = bx
		body.add_child(cs)
		add_child(body)
		body.position = (s.pos as Vector3) + Vector3(0, 0.43 * SCALE, 0)
		body.rotation.y = float(s.yaw)
	aplicar_dist()
	ui = load("res://scripts/contra_shop.gd").new()
	add_child(ui)
	ui.setup_br(self)

## 8 lugares bem separados (o mais longe dos já escolhidos) e fora do círculo de 220 m da zona
func _place(rng: RandomNumberGenerator) -> void:
	var zc := Vector2(1.0e9, 1.0e9)
	var zn = main.get("zone")
	if zn and (zn._centers as Array).size() > 4:
		zc = zn._centers[4]
	# o Deserto Rubro (menor) tem os lugares dele, menos lojinhas e uma folga menor da zona final (mapa_perfil.gd)
	var PERFIL = load("res://scripts/mapa_perfil.gd")
	var des: bool = PERFIL.deserto()
	var spots: Array = PERFIL.LOJAS_DESERTO if des else SPOTS
	var n_shops: int = PERFIL.LOJAS_N_DESERTO if des else N_SHOPS
	var longe: float = PERFIL.LOJAS_LONGE_DESERTO if des else 245.0
	var cand := []
	for s in spots:
		if Vector2(s[0], s[2]).distance_to(zc) > longe:
			cand.append(s)
	var pick := []
	if cand.size() > 0:
		pick.append(cand.pop_at(rng.randi() % cand.size()))
	while pick.size() < n_shops and cand.size() > 0:
		var best := 0
		var bd := -1.0
		for i in cand.size():
			var d := 1.0e9
			for p in pick:
				d = minf(d, Vector2(cand[i][0], cand[i][2]).distance_to(Vector2(p[0], p[2])))
			d *= rng.randf_range(0.85, 1.0)          # um pouco de sorte para não ser sempre igual
			if d > bd:
				bd = d
				best = i
		pick.append(cand.pop_at(best))
	for p in pick:
		var yaw := float(p[3])
		shops.append({"pos": Vector3(p[0], p[1], p[2]), "yaw": yaw,
			"fwd": Basis(Vector3.UP, yaw) * Vector3(1, 0, 0), "stock": []})

static func _weighted(rng: RandomNumberGenerator, pool: Array) -> String:
	var tot := 0.0
	for e in pool:
		tot += float(e[1])
	var r := rng.randf() * tot
	for e in pool:
		r -= float(e[1])
		if r <= 0.0:
			return String(e[0])
	return String(pool[0][0])

func _price(rng: RandomNumberGenerator, k: String) -> int:
	return maxi(5, int(round(float(BASE.get(k, 100)) * rng.randf_range(0.8, 1.25) / 5.0)) * 5)

## a sniper da partida e os calibres à venda (todos menos AMMO_FORA sorteados; o da sniper nunca sai)
static func _sorteio(rng: RandomNumberGenerator) -> Dictionary:
	var sn := String(SNIPERS[rng.randi() % SNIPERS.size()])
	var sn_cal := "ammo:" + String(DZItems.WEAPONS[sn].cal)
	var pode: Array = AMMO.filter(func(k): return k != sn_cal)
	for i in AMMO_FORA:
		pode.remove_at(rng.randi() % pode.size())
	return {"sniper": sn, "ammo": AMMO.filter(func(k): return k == sn_cal or pode.has(k))}

## estoque de cada loja: armas, equipamento, consumíveis, munição e especiais sorteados
func _stock(rng: RandomNumberGenerator) -> void:
	var sorteio := _sorteio(rng)
	for s in shops:
		var st := {}
		var add := func(k: String, n: int) -> void:
			if not st.has(k):
				st[k] = {"key": k, "price": _price(rng, k), "n": n}
		var guns := GUNS.duplicate()
		for i in rng.randi_range(GUNS_N.x, GUNS_N.y):
			add.call(String(guns.pop_at(rng.randi() % guns.size())), 1)
		for i in rng.randi_range(2, 3):
			add.call(_weighted(rng, GEAR), 1)
		var cons := CONS.duplicate()
		for i in rng.randi_range(2, 4):
			var k := String(cons.pop_at(rng.randi() % cons.size()))
			add.call(k, rng.randi_range(1, 3))
		for k in sorteio.ammo:
			add.call(String(k), rng.randi_range(3, 6))
		for i in rng.randi_range(1, 3):
			add.call(_weighted(rng, SPEC), rng.randi_range(1, 2))
		s.stock = st.values()
	if shops.is_empty():
		return
	# a sniper da partida: sempre uma (e só uma), numa das lojas
	var k1 := String(sorteio.sniper)
	var s1: Dictionary = shops[rng.randi() % shops.size()]
	(s1.stock as Array).push_front({"key": k1, "price": _price(rng, k1), "n": 1})
	# raridades, cada uma numa loja só: luneta 8x às vezes; luneta tática às vezes (mais cara que a 8x)
	if rng.randf() < SCOPE8_CHANCE:
		var s2: Dictionary = shops[rng.randi() % shops.size()]
		(s2.stock as Array).append({"key": "luneta8", "price": _price(rng, "luneta8"), "n": 1})
	if rng.randf() < TAT_CHANCE:
		var s4: Dictionary = shops[rng.randi() % shops.size()]
		(s4.stock as Array).append({"key": "luneta_tat", "price": _price(rng, "luneta_tat"), "n": 1})
	# escudo de campo, pneu do carro e adrenalina: sempre em todas as lojas (pneu em quantidade; a adrenalina é uma
	# por jogador, a loja tem poucas)
	for s3 in shops:
		(s3.stock as Array).append({"key": "escudo", "price": _price(rng, "escudo"), "n": rng.randi_range(2, 3)})
		(s3.stock as Array).append({"key": "pneu", "price": _price(rng, "pneu"), "n": rng.randi_range(4, 6)})
		(s3.stock as Array).append({"key": "adrenalina", "price": _price(rng, "adrenalina"), "n": rng.randi_range(1, 2)})

# ---------------- perto da loja ----------------
## índice da loja perto do jogador (-1 = nenhuma)
var _nc: Array = []                 # frente de cada loja (pos + fwd * 2), feita uma vez (o HUD pergunta todo quadro)
var _nc_n := -1
func near() -> int:
	var P = main.player
	if P == null or P.dead or P.downed or P.veh != null:
		return -1
	var p: Vector3 = P.global_position
	if _nc_n != shops.size():           # lojas só entram no setup e não andam
		_nc_n = shops.size()
		_nc = []
		for s0 in shops:
			_nc.append((s0.pos as Vector3) + (s0.fwd as Vector3) * 2.0)
	for i in _nc.size():
		var c: Vector3 = _nc[i]
		if absf(p.x - c.x) >= NEAR or absf(p.z - c.z) >= NEAR:
			continue                        # longe num eixo: a distância também não fica abaixo de NEAR
		var s: Dictionary = shops[i]
		if Vector2(p.x - c.x, p.z - c.z).length() < NEAR and absf(p.y - (s.pos as Vector3).y) < 4.0:
			return i
	return -1

func is_open() -> bool:
	return ui != null and ui.is_open()

func toggle() -> void:
	if is_open():
		ui.close()
		return
	var i := near()
	if i < 0:
		return
	current = i
	ui.open()

func _process_dz(_dt: float) -> void:
	if is_open() and near() != current:
		ui.close()

## posições para o mapa (ícone do carrinho)
func points() -> Array:
	var out := []
	for s in shops:
		out.append(s.pos)
	return out

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("lojas", t0)
