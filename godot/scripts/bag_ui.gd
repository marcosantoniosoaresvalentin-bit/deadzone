## MOCHILA (painel tático na lateral direita, com a partida rodando por trás — o personagem continua andando).
## Visual próprio: fundo preto/grafite, cantos cortados na diagonal, detalhes em vermelho.
##  - cabeçalho: mochila (nível), espaço ocupado / total com barra, X para fechar (o botão da mochila também fecha)
##  - lugares de arma: 1 e 2 (principais, grandes) e P (pistola, menor e só dela), cada um com foto, nome,
##    calibre, balas no pente / na mochila e os encaixes de acessório que aquela arma aceita
##  - equipamento: capacete, colete (nível e condição) e mochila (nível e espaço)
##  - lista com rolagem: abas Mochila (pilhas, na ordem que o jogador arrumou) e Chão (o que está perto)
##  - informações do que está selecionado (foto, nome, quantidade, descrição) e os botões
##    Descartar / Dividir / Usar (o terceiro muda: Usar, Equipar, Guardar, Instalar, Remover, Pegar)
##  - segurar e arrastar: acessório até a arma ou o encaixe (só se servir; se não servir fica vermelho e
##    nada muda), arma de um lugar para o outro, item do chão para a mochila ou para a arma, pilha para
##    arrumar a lista (em cima de outra igual junta) e qualquer coisa para fora do painel = soltar no chão
## Tudo passa pelas funções do inventário/jogador (nada é criado nem some no arraste).
extends Control

const DZItems = preload("res://scripts/items.gd")
const RED := Color(0.9, 0.12, 0.14)
const RED_D := Color(0.45, 0.05, 0.07)
const INK := Color(0.035, 0.038, 0.045, 0.9)
const INK2 := Color(0.085, 0.09, 0.105, 0.94)
const LINE := Color(1, 1, 1, 0.13)
const TXT := Color(1, 1, 1, 0.94)
const DIM := Color(1, 1, 1, 0.55)
const OK_C := Color(0.35, 0.9, 0.55)
const PW := 720.0               # largura do painel
const MAPW := 210.0             # coluna do minimapa (a lista fica embaixo dele)
const ROW := 58.0               # altura de cada linha da lista
const HOLD := 0.26              # segurar para começar a arrastar
const SLOP := 9.0               # quanto o dedo anda antes de virar rolagem/arraste
const SN := {"scope": "Mira", "muzzle": "Boca"}

var hc                          # hud_combat (ícones, gun, player)
var player
var font: Font
var font_b: FontVariation
var listc: Control              # a lista (recorta o que passa da borda)
var anim := 0.0                 # 0 fechado .. 1 aberto
var _closing := false
var tab := 0                    # 0 Mochila, 1 Chão
var scroll := 0.0
var _vel := 0.0
var sel := {}                   # o que está selecionado
var drag := {}                  # arrastando: {src, pos, tex, tgt, ok}
var qty := {}                   # escolher quantidade: {mode: "drop"/"split", n, max, min}
var _tok := 0
var _act := -1                  # dedo que está mexendo no painel
var _t := {}                    # {p0, t0, mode, hit, last}
var _flash := []                # [{r, t, ok}]
var _rows: Array = []           # linhas da lista: {y, e}
# retângulos (calculados em _layout)
var R := Rect2()
var r_head := Rect2()
var r_close := Rect2()
var r_w: Array = [Rect2(), Rect2(), Rect2()]
var r_att := {}                 # "i:sn" -> Rect2
var r_eq := {}                  # helmet/vest/bag -> Rect2
var r_info := Rect2()
var r_tabs: Array = [Rect2(), Rect2()]
var r_list := Rect2()
var r_btn: Array = [Rect2(), Rect2(), Rect2()]
var r_q := {}                   # botões do seletor de quantidade
var _vs := Vector2.ZERO

func setup(h) -> void:
	hc = h
	player = h.player
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = Game.font_body if Game.font_body else ThemeDB.fallback_font
	font_b = FontVariation.new()
	font_b.base_font = font
	font_b.variation_opentype = {"wght": 760}
	listc = Control.new()
	listc.clip_contents = true
	listc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	listc.draw.connect(_draw_list)
	add_child(listc)
	visible = false
	# recorte (_used) de todos os ícones do loot já no carregamento: o get_image() de cada ícone lê a textura de
	# volta da placa de vídeo e dava um tranco na primeira vez que a mochila abria (o keep.gd já segura os ícones)
	for f in ResourceLoader.list_directory("res://assets/icons/loot"):
		if f.ends_with(".png"):
			var t := load("res://assets/icons/loot/" + f) as Texture2D
			if t:
				_used(t)

# ---------------- abrir / fechar ----------------
func open(on: bool) -> void:
	if on:
		visible = true
		_closing = false
		sel = {}
		qty = {}
		drag = {}
		_act = -1
	elif visible:
		_closing = true
		drag = {}
		qty = {}
		_act = -1

func _boxes():
	return player.boxes

func is_open() -> bool:
	return visible and not _closing

## onde o painel começa (para o HUD arrumar os botões do lado)
func left_x() -> float:
	return R.position.x

# ---------------- medidas ----------------
func _layout() -> void:
	var vs := get_viewport_rect().size
	if vs == _vs:
		return
	_vs = vs
	var x1 := vs.x - 12.0
	var pw := minf(PW, vs.x - 500.0)
	var x0 := x1 - pw
	R = Rect2(x0, 58.0, pw, vs.y - 58.0 - 10.0)
	var lx1 := x1 - MAPW - 10.0
	var lw := lx1 - x0
	r_head = Rect2(x0, 58.0, lw, 42.0)
	r_close = Rect2(lx1 - 52.0, 62.0, 46.0, 34.0)
	r_w[0] = Rect2(x0 + 6.0, 106.0, lw - 12.0, 118.0)
	r_w[1] = Rect2(x0 + 6.0, 230.0, lw - 12.0, 118.0)
	var pwid := (lw - 12.0) * 0.5 - 3.0
	r_w[2] = Rect2(x0 + 6.0, 354.0, pwid, 96.0)
	var ex := x0 + 6.0 + pwid + 6.0
	var ew := (lx1 - 6.0 - ex - 8.0) / 3.0
	var i := 0
	for e in ["helmet", "vest", "bag"]:
		r_eq[e] = Rect2(ex + i * (ew + 4.0), 354.0, ew, 96.0)
		i += 1
	r_att.clear()
	for k in 3:
		var r: Rect2 = r_w[k]
		var a := 40.0 if k == 2 else 46.0
		var sl := ["muzzle"] if k == 2 else ["scope", "muzzle"]
		for j in sl.size():
			r_att["%d:%s" % [k, sl[j]]] = Rect2(r.position.x + 10.0 + j * (a + 6.0), r.end.y - a - 8.0, a, a)
	var bot := R.end.y
	r_info = Rect2(x0 + 6.0, 456.0, lw - 12.0, bot - 62.0 - 456.0)
	var bw := (pw - 12.0 - 16.0) / 3.0
	for k in 3:
		r_btn[k] = Rect2(x0 + 6.0 + k * (bw + 8.0), bot - 54.0, bw, 48.0)
	var cx := lx1 + 10.0
	var cw := x1 - cx
	r_tabs[0] = Rect2(cx, 262.0, cw * 0.5 - 2.0, 34.0)
	r_tabs[1] = Rect2(cx + cw * 0.5 + 2.0, 262.0, cw * 0.5 - 2.0, 34.0)
	r_list = Rect2(cx, 300.0, cw, bot - 62.0 - 300.0)
	listc.position = r_list.position
	listc.size = r_list.size

# ---------------- dados ----------------
func _inv():
	return player.inv

## lista do chão guardada só durante o desenho da mochila (o rótulo da aba e a lista do listc, desenhados um logo
## depois do outro no mesmo quadro, usam a mesma; antes cada um varria o chão de novo, com um raio por item)
var _gm: Array = []
var _gm_f := -1
var _gm_on := false
func _ground() -> Array:
	var f := Engine.get_process_frames()
	if _gm_f == f:
		return _gm
	if player.loot == null:
		return []
	# itens das caixas de loot perto entram junto com os do chão (pegar = tirar da caixa)
	var L: Array = player.loot.nearby(player.global_position, 3.0)
	if _boxes():
		L.append_array(_boxes().items_near(player.global_position, 3.0))
	if _gm_on:
		_gm = L
		_gm_f = f
	return L

## linhas da aba aberta: {k, n, i (pilha) | id (chão)}
func _entries() -> Array:
	var out := []
	if tab == 0:
		var st: Array = _inv().stacks()
		for i in st.size():
			out.append({"k": String(st[i].k), "n": int(st[i].n), "i": i})
	else:
		for id in _ground():
			var it: Dictionary = player.loot.items[id]
			out.append({"k": String(it.key), "n": int(it.n), "id": int(id)})
	return out

func _sel_valid() -> bool:
	if sel.is_empty():
		return false
	var inv = _inv()
	match String(sel.t):
		"stack":
			var st: Array = inv.stacks()
			return int(sel.i) < st.size() and String(st[sel.i].k) == String(sel.k)
		"w":
			return inv.slots[sel.i] != null
		"att":
			return inv.slots[sel.i] != null and (inv.slots[sel.i].att as Dictionary).has(sel.sn)
		"eq":
			return (sel.e == "helmet" and inv.helmet != "") or (sel.e == "vest" and inv.vest != "") or (sel.e == "bag" and inv.bag > 0)
		"g":
			return player.loot != null and player.loot.items.has(int(sel.id))
	return false

func _key_of(s: Dictionary) -> String:
	var inv = _inv()
	match String(s.get("t", "")):
		"stack", "g":
			return String(s.k)
		"w":
			return String(inv.slots[s.i].id) if inv.slots[s.i] != null else ""
		"att":
			return String(inv.slots[s.i].att.get(s.sn, "")) if inv.slots[s.i] != null else ""
		"eq":
			if s.e == "helmet":
				return inv.helmet
			if s.e == "vest":
				return inv.vest
			return "mochila%d" % inv.bag if inv.bag > 0 else ""
	return ""

func _count_of(s: Dictionary) -> int:
	match String(s.get("t", "")):
		"stack":
			var st: Array = _inv().stacks()
			return int(st[s.i].n) if int(s.i) < st.size() else 0
		"g":
			return int(player.loot.items[int(s.id)].n) if player.loot and player.loot.items.has(int(s.id)) else 0
	return 1

# ---------------- ações ----------------
## o que o 3º botão faz com a seleção: [texto, ativo]
func _use_label() -> Array:
	if not _sel_valid():
		return ["Usar", false]
	var k := _key_of(sel)
	var gun = player.gun
	match String(sel.t):
		"w":
			return ["Guardar" if _inv().hand == int(sel.i) else "Equipar", true]
		"att":
			return ["Remover", true]
		"eq":
			return ["Usar", false]
		"g":
			if _boxes() and _boxes().is_pending(int(sel.id)):
				return ["Pegando", false]
			return ["Pegar", true]
	if k.begins_with("ammo:"):
		var W: Dictionary = _inv().weapon_data()
		return ["Recarregar", not W.is_empty() and "ammo:" + String(W.cal) == k]
	var tp := String(DZItems.ITEMS.get(k, {}).get("type", ""))
	match tp:
		"heal", "boost":
			return ["Usar", player.using == "" and not player.downed]
		"adren":
			# adrenalina: só caído (o botão LEVANTAR da tela faz o mesmo)
			return ["Usar", player.using == "" and player.downed and not player.dead]
		"fuel":
			# galão: só com um veículo perto (ou dentro dele, parado) e sem o tanque cheio
			var V = player._vehicles()
			return ["Abastecer", player.using == "" and not player.downed and V != null and V.fuel_target() != null]
		"tire":
			# pneu: só perto de uma roda furada (a pé, carro parado)
			var V2 = player._vehicles()
			return ["Trocar", player.using == "" and not player.downed and V2 != null and not V2.tire_target().is_empty()]
		"throw", "shield":
			return ["Equipar", gun.throw_key != k]
		"att":
			return ["Instalar", _best_weapon_for(k) >= 0]
	return ["Usar", false]

## arma que recebe o acessório pelo botão Instalar: a da mão primeiro, encaixe vazio antes de trocar
func _best_weapon_for(k: String) -> int:
	var inv = _inv()
	var sn: String = DZItems.ITEMS[k].slot
	var order := [inv.hand, 0, 1, 2]
	for pass_ in 2:
		for i in order:
			if i < 0 or inv.slots[i] == null or not DZItems.att_fits(inv.slots[i].id, k):
				continue
			if pass_ == 1 or not (inv.slots[i].att as Dictionary).has(sn):
				return i
	return -1

func _do_use() -> void:
	var lb := _use_label()
	if not lb[1]:
		_flash_rect(r_btn[2], false)
		return
	var k := _key_of(sel)
	var gun = player.gun
	match String(sel.t):
		"w":
			gun.equip(int(sel.i))
		"att":
			player.remove_att(int(sel.i), String(sel.sn))
			sel = {}
		"g":
			player.pick(int(sel.id))
			sel = {}
		"stack":
			if k.begins_with("ammo:"):
				gun.reload()
			else:
				var tp := String(DZItems.ITEMS[k].type)
				if tp in ["heal", "boost", "fuel", "tire", "adren"]:
					var before: String = player.using
					player.use_item(k)
					if player.using == before:
						_flash_rect(r_btn[2], false)     # vida cheia (ou não deu para usar agora)
						return
				elif tp == "throw" or tp == "shield":
					gun.equip_throw(k)
				elif tp == "att":
					var wi := _best_weapon_for(k)
					if wi < 0 or not player.install_att(wi, k):
						_flash_rect(r_btn[2], false)
						return
					_flash_rect(r_w[wi], true)
	_flash_rect(r_btn[2], true)

func _can_drop() -> bool:
	if not _sel_valid():
		return false
	match String(sel.t):
		"g":
			return false
		"eq":
			return sel.e != "bag" or _inv().used() <= DZItems.BAG_CAP[0]
	return true

func _do_drop(n := -1) -> void:
	if not _can_drop():
		_flash_rect(r_btn[0], false)
		return
	var inv = _inv()
	match String(sel.t):
		"w":
			player.drop_weapon(int(sel.i))
		"att":
			player.remove_att(int(sel.i), String(sel.sn), true)
		"eq":
			player.drop_armor(String(sel.e))
		"stack":
			var c := _count_of(sel)
			if n < 0 and c > 1:
				qty = {"mode": "drop", "n": c, "min": 1, "max": c}
				return
			var a := clampi(n if n > 0 else c, 1, c)
			var st: Array = inv.stacks()
			st[sel.i].n = int(st[sel.i].n) - a          # sai desta pilha (e não da última)
			player.drop_item(String(sel.k), a)
			inv.stacks()
	sel = {}
	qty = {}

func _do_split(n := -1) -> void:
	if not _sel_valid() or String(sel.t) != "stack" or _count_of(sel) < 2:
		_flash_rect(r_btn[1], false)
		return
	var c := _count_of(sel)
	if n < 0:
		qty = {"mode": "split", "n": c / 2, "min": 1, "max": c - 1}
		return
	if _inv().split(int(sel.i), clampi(n, 1, c - 1)):
		sel = {"t": "stack", "i": int(sel.i) + 1, "k": sel.k}
	qty = {}

func _qty_ok() -> void:
	var n := int(qty.n)
	if qty.mode == "drop":
		_do_drop(n)
	else:
		_do_split(n)

# ---------------- arrastar e soltar ----------------
func _target(pos: Vector2) -> Dictionary:
	if not R.has_point(pos):
		return {"t": "ground"}
	for k in r_att:
		if (r_att[k] as Rect2).grow(3.0).has_point(pos):
			var p := String(k).split(":")
			return {"t": "att", "i": int(p[0]), "sn": p[1]}
	for i in 3:
		if (r_w[i] as Rect2).has_point(pos):
			return {"t": "w", "i": i}
	for e in r_eq:
		if (r_eq[e] as Rect2).has_point(pos):
			return {"t": "eq", "e": e}
	if (r_tabs[0] as Rect2).has_point(pos):
		return {"t": "list", "row": 1 << 20, "tab": 0}
	if (r_tabs[1] as Rect2).has_point(pos):
		return {"t": "tabg"}
	if r_list.has_point(pos):
		var y := pos.y - r_list.position.y + scroll
		return {"t": "list", "row": int(floor(y / ROW)), "tab": tab}
	return {}

## dá para soltar src em tgt?
func _drop_ok(src: Dictionary, tgt: Dictionary) -> bool:
	if tgt.is_empty():
		return false
	var inv = _inv()
	var k := _key_of(src)
	var tt := String(tgt.t)
	match String(src.t):
		"stack":
			if tt == "ground" or tt == "tabg":
				return true
			if tt == "list":
				return int(tgt.tab) == 0
			if tt == "w" or tt == "att":
				var i := int(tgt.i)
				if inv.slots[i] == null or String(DZItems.ITEMS.get(k, {}).get("type", "")) != "att":
					return false
				if tt == "att" and String(DZItems.ITEMS[k].slot) != String(tgt.sn):
					return false
				return DZItems.att_fits(inv.slots[i].id, k)
		"att":
			if tt == "ground" or tt == "tabg":
				return true
			if tt == "list":
				return int(tgt.tab) == 0 and inv.fits(k, 1) >= 1
			if tt == "w" or tt == "att":
				var j := int(tgt.i)
				if j == int(src.i) or inv.slots[j] == null:
					return false
				if tt == "att" and String(tgt.sn) != String(src.sn):
					return false
				var other := String(inv.slots[j].att.get(src.sn, ""))
				return DZItems.att_fits(inv.slots[j].id, k) and (other == "" or DZItems.att_fits(inv.slots[src.i].id, other))
		"w":
			if tt == "ground" or tt == "tabg":
				return true
			if tt == "w":
				return int(tgt.i) != int(src.i) and int(tgt.i) < 2 and int(src.i) < 2
		"eq":
			if tt == "ground" or tt == "tabg":
				return src.e != "bag" or inv.used() <= DZItems.BAG_CAP[0]
		"g":
			if tt == "ground" or tt == "tabg":
				return false
			if tt == "list":
				if int(tgt.tab) != 0:
					return false
				if DZItems.WEAPONS.has(k):
					return true
				var tp := String(DZItems.ITEMS.get(k, {}).get("type", ""))
				return tp in ["helmet", "vest", "bag"] or k.begins_with("ammo:") and inv.fits(k, 1) >= 1 or (tp in ["heal", "boost", "throw", "shield", "att", "money", "fuel", "tire", "adren"] and inv.fits(k, 1) >= 1)
			if tt == "w":
				if DZItems.WEAPONS.has(k):
					return (DZItems.WEAPONS[k].kind == "pistol") == (int(tgt.i) == 2)
				return inv.slots[tgt.i] != null and DZItems.att_fits(inv.slots[tgt.i].id, k) and inv.fits(k, 1) >= 1
			if tt == "att":
				return inv.slots[tgt.i] != null and String(DZItems.ITEMS.get(k, {}).get("slot", "")) == String(tgt.sn) and DZItems.att_fits(inv.slots[tgt.i].id, k) and inv.fits(k, 1) >= 1
			if tt == "eq":
				var tp2 := String(DZItems.ITEMS.get(k, {}).get("type", ""))
				return tp2 == String(tgt.e)
	return false

func _apply_drop(src: Dictionary, tgt: Dictionary) -> void:
	var inv = _inv()
	var k := _key_of(src)
	var tt := String(tgt.t)
	match String(src.t):
		"stack":
			if tt == "ground" or tt == "tabg":
				var st: Array = inv.stacks()
				var a := int(st[src.i].n)
				st[src.i].n = 0
				player.drop_item(k, a)
				inv.stacks()
			elif tt == "list":
				inv.move_stack(int(src.i), int(tgt.row))
			else:
				var i := int(tgt.i)
				var tmp: Array = inv.stacks()
				tmp[src.i].n = int(tmp[src.i].n) - 1       # o acessório sai desta pilha
				if not player.install_att(i, k):
					tmp[src.i].n = int(tmp[src.i].n) + 1
				inv.stacks()
				_flash_rect(r_w[i], true)
		"att":
			if tt == "ground" or tt == "tabg":
				player.remove_att(int(src.i), String(src.sn), true)
			elif tt == "list":
				player.remove_att(int(src.i), String(src.sn))
			else:
				player.move_att(int(src.i), String(src.sn), int(tgt.i))
				_flash_rect(r_w[int(tgt.i)], true)
		"w":
			if tt == "ground" or tt == "tabg":
				player.drop_weapon(int(src.i))
			else:
				player.swap_weapons()
				_flash_rect(r_w[int(tgt.i)], true)
		"eq":
			player.drop_armor(String(src.e))
		"g":
			var id := int(src.id)
			if tt == "list" or tt == "eq":
				player.pick(id)
			elif tt == "w" and DZItems.WEAPONS.has(k):
				player.pick_weapon_to(id, int(tgt.i))
				_flash_rect(r_w[int(tgt.i)], true)
			elif player.loot.items[id].has("box"):
				player.pick(id)            # da caixa: o pedido entrega e encaixa sozinho numa arma que aceita
			else:
				# acessório do chão direto na arma: entra na mochila e vai para o encaixe
				var it: Dictionary = player.loot.items[id]
				var i2 := int(tgt.i)
				inv.add(k, 1)
				if player.install_att(i2, k):
					it.n = int(it.n) - 1
					if int(it.n) <= 0:
						player.loot.remove(id)
					_flash_rect(r_w[i2], true)
				else:
					inv.take(k, 1)
	sel = {}

# ---------------- toques (o HUD manda para cá) ----------------
## o que está embaixo do dedo: o painel inteiro pega o toque (o HUD não anda nem gira a câmera por ele)
func hit(pos: Vector2) -> Dictionary:
	if not is_open() or not R.has_point(pos):
		return {}
	_tok += 1
	var tk := _tok
	return {"c": self, "down": func(): _down(tk, pos), "drag": func(p: Vector2): _move(tk, p), "up_at": func(p: Vector2): _up(tk, p)}

func _down(tk: int, pos: Vector2) -> void:
	if _act >= 0:
		return
	_act = tk
	_vel = 0.0
	_t = {"p0": pos, "t0": Time.get_ticks_msec(), "mode": "", "last": pos, "src": _src_at(pos), "sel0": sel.duplicate()}

## o que dá para arrastar onde o dedo encostou
func _src_at(pos: Vector2) -> Dictionary:
	if not qty.is_empty():
		return {}
	var inv = _inv()
	for k in r_att:
		if (r_att[k] as Rect2).has_point(pos):
			var p := String(k).split(":")
			var i := int(p[0])
			if inv.slots[i] != null and (inv.slots[i].att as Dictionary).has(p[1]):
				return {"t": "att", "i": i, "sn": p[1]}
			return {}
	for i in 3:
		if (r_w[i] as Rect2).has_point(pos):
			return {"t": "w", "i": i} if inv.slots[i] != null else {}
	for e in r_eq:
		if (r_eq[e] as Rect2).has_point(pos):
			var s := {"t": "eq", "e": e}
			return s if _key_of(s) != "" else {}
	if r_list.has_point(pos):
		var row := int(floor((pos.y - r_list.position.y + scroll) / ROW))
		var E := _entries()
		if row >= 0 and row < E.size():
			var e2: Dictionary = E[row]
			if tab == 0:
				return {"t": "stack", "i": int(e2.i), "k": String(e2.k)}
			return {"t": "g", "id": int(e2.id), "k": String(e2.k)}
	return {}

func _move(tk: int, pos: Vector2) -> void:
	if tk != _act:
		return
	if not qty.is_empty() and (_t.mode == "" or _t.mode == "qty") and qty_drag(pos):
		_t.mode = "qty"
		return
	var d: Vector2 = pos - (_t.p0 as Vector2)
	if _t.mode == "":
		if d.length() > SLOP:
			var in_list := r_list.has_point(_t.p0)
			if in_list and absf(d.y) > absf(d.x) * 1.1:
				_t.mode = "scroll"
			elif not (_t.src as Dictionary).is_empty():
				_start_drag(pos)
			else:
				_t.mode = "none"
	if _t.mode == "scroll":
		var dy: float = pos.y - (_t.last as Vector2).y
		scroll -= dy
		_vel = -dy / maxf(get_process_delta_time(), 0.001)
		_clamp_scroll()
	elif _t.mode == "drag":
		if d.length() > SLOP:
			_t.moved = true
		drag.pos = pos
		drag.tgt = _target(pos)
		drag.ok = _drop_ok(drag.src, drag.tgt)
	_t.last = pos

func _start_drag(pos: Vector2) -> void:
	_t.mode = "drag"
	var src: Dictionary = _t.src
	var k := _key_of(src)
	drag = {"src": src, "pos": pos, "tex": hc._icon(k), "k": k, "tgt": {}, "ok": false}
	sel = src.duplicate()
	Input.vibrate_handheld(20)

func _up(tk: int, pos: Vector2) -> void:
	if tk != _act:
		return
	_act = -1
	var mode := String(_t.mode)
	if mode == "drag" and (pos - (_t.p0 as Vector2)).length() < SLOP * 2.0 and not bool(_t.get("moved", false)):
		# segurou mas não arrastou: vale como toque
		drag = {}
		var s0: Dictionary = _t.sel0
		var src: Dictionary = _t.src
		sel = {} if _same(s0, src) else src
		return
	if mode == "drag":
		var tgt := _target(pos)
		if _drop_ok(drag.src, tgt):
			_apply_drop(drag.src, tgt)
		else:
			_flash_at(tgt, pos)
		drag = {}
		return
	if mode == "scroll":
		return
	if mode == "" and (pos - (_t.p0 as Vector2)).length() < SLOP * 2.0:
		_tap(pos)

func _flash_at(tgt: Dictionary, pos: Vector2) -> void:
	var tt := String(tgt.get("t", ""))
	if tt == "att":
		_flash_rect(r_att["%d:%s" % [tgt.i, tgt.sn]], false)
	elif tt == "w":
		_flash_rect(r_w[int(tgt.i)], false)
	elif tt == "eq":
		_flash_rect(r_eq[tgt.e], false)
	elif tt == "list":
		_flash_rect(r_list, false)
	else:
		_flash_rect(Rect2(pos - Vector2(30, 30), Vector2(60, 60)), false)

func _tap(pos: Vector2) -> void:
	# seletor de quantidade aberto: os botões dele primeiro
	if not qty.is_empty():
		for k in r_q:
			if (r_q[k] as Rect2).grow(4.0).has_point(pos):
				match String(k):
					"minus": qty.n = maxi(int(qty.min), int(qty.n) - 1)
					"plus": qty.n = mini(int(qty.max), int(qty.n) + 1)
					"half": qty.n = clampi(int(qty.max) / 2, int(qty.min), int(qty.max))
					"max": qty.n = int(qty.max)
					"ok": _qty_ok()
					"cancel": qty = {}
					"bar":
						var r: Rect2 = r_q.bar
						var f := clampf((pos.x - r.position.x) / r.size.x, 0.0, 1.0)
						qty.n = clampi(int(round(lerpf(float(qty.min), float(qty.max), f))), int(qty.min), int(qty.max))
				return
		if r_info.has_point(pos):
			return
		qty = {}
	if r_close.grow(6.0).has_point(pos):
		hc._open_bag(false)
		return
	for k in 3:
		if (r_btn[k] as Rect2).has_point(pos):
			match k:
				0: _do_drop()
				1: _do_split()
				2: _do_use()
			return
	for k in 2:
		if (r_tabs[k] as Rect2).has_point(pos):
			if tab != k:
				tab = k
				scroll = 0.0
				sel = {}
			return
	var s := _src_at(pos)
	if s.is_empty():
		# encaixe vazio ou lugar vazio: só limpa a seleção
		sel = {}
		return
	sel = {} if _same(sel, s) else s

func _same(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or String(a.get("t", "")) != String(b.get("t", "")):
		return false
	for k in b:
		if str(a.get(k, "")) != str(b[k]):
			return false
	return true

func _flash_rect(r: Rect2, ok: bool) -> void:
	_flash.append({"r": r, "t": Time.get_ticks_msec(), "ok": ok})

## n = quantas linhas a aba tem (-1 = conta agora)
func _clamp_scroll(n := -1) -> void:
	var total := (n if n >= 0 else _entries().size()) * ROW
	scroll = clampf(scroll, 0.0, maxf(0.0, total - r_list.size.y))

# ---------------- todo quadro ----------------
func _process_dz(dt: float) -> void:
	if not visible:
		return
	_layout()
	anim = move_toward(anim, 0.0 if _closing else 1.0, dt * (7.0 if _closing else 6.0))
	if _closing and anim <= 0.0:
		visible = false
		_closing = false
		return
	var ne := _entries().size()          # linhas da aba: nada daqui até o fim mexe na mochila, no chão nem na aba
	# segurou parado: começa a arrastar
	if _act >= 0 and _t.mode == "" and not (_t.src as Dictionary).is_empty() and Time.get_ticks_msec() - int(_t.t0) > HOLD * 1000.0:
		_start_drag(_t.last)
	# arrastando perto da borda de cima/baixo da lista: ela rola sozinha
	if not drag.is_empty() and tab == 0 and bool(_t.get("moved", false)):
		var dp: Vector2 = drag.pos
		if dp.x > r_list.position.x - 20.0 and dp.x < r_list.end.x + 20.0:
			if dp.y < r_list.position.y + 34.0 and dp.y > r_list.position.y - 40.0:
				scroll -= 420.0 * dt
			elif dp.y > r_list.end.y - 34.0 and dp.y < r_list.end.y + 40.0:
				scroll += 420.0 * dt
			_clamp_scroll(ne)
			drag.tgt = _target(dp)
			drag.ok = _drop_ok(drag.src, drag.tgt)
	# rolagem continua um pouco depois de soltar
	if _act < 0 and absf(_vel) > 5.0:
		scroll += _vel * dt
		_vel = move_toward(_vel, 0.0, dt * 2600.0)
		_clamp_scroll(ne)
	if not _sel_valid():
		sel = {}
		if not qty.is_empty() and drag.is_empty():
			qty = {}
	if not qty.is_empty():
		qty.max = mini(int(qty.max), maxi(1, _count_of(sel) - (1 if qty.mode == "split" else 0)))
		qty.n = clampi(int(qty.n), int(qty.min), int(qty.max))
	var now := Time.get_ticks_msec()
	if not _flash.is_empty():
		_flash = _flash.filter(func(f): return now - int(f.t) < 520)     # sem aviso na tela: nada a tirar
	_clamp_scroll(ne)
	var off := (1.0 - _ease(anim)) * 120.0
	position.x = off
	modulate.a = clampf(anim * 1.4, 0.0, 1.0)
	listc.position = r_list.position
	listc.size = r_list.size
	queue_redraw()
	listc.queue_redraw()

func _ease(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)

# ---------------- desenho ----------------
## caixa com dois cantos cortados na diagonal (cima-esquerda e baixo-direita)
func _poly(r: Rect2, c: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y - c), Vector2(b.x - c, b.y), Vector2(a.x, b.y), Vector2(a.x, a.y + c)])

func _shape(ci: CanvasItem, r: Rect2, fill: Color, line: Color, c := 10.0, w := 1.5) -> void:
	var p := _poly(r, c)
	ci.draw_colored_polygon(p, fill)
	var q := p.duplicate()
	q.append(p[0])
	ci.draw_polyline(q, line, w, true)

func _text(ci: CanvasItem, pos: Vector2, s: String, sz: int, col: Color, bold := false, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	ci.draw_string(font_b if bold else font, pos, Game.t(s), al, w, sz, col)

var _ucache := {}
## parte da imagem que tem desenho (os ícones têm sobra transparente em volta)
func _used(t: Texture2D) -> Rect2:
	if _ucache.has(t):
		return _ucache[t]
	var u := Rect2(Vector2.ZERO, t.get_size())
	var im := t.get_image()
	if im:
		var ur := im.get_used_rect()
		if ur.size.x > 0 and ur.size.y > 0:
			u = Rect2(ur)
	_ucache[t] = u
	return u

## desenha o ícone o maior possível dentro de r (sem a sobra transparente)
func _dtex(ci: CanvasItem, t: Texture2D, r: Rect2, col := Color(1, 1, 1)) -> void:
	var u := _used(t)
	var k := minf(r.size.x / u.size.x, r.size.y / u.size.y)
	var z := u.size * k
	ci.draw_texture_rect_region(t, Rect2(r.position + (r.size - z) * 0.5, z), u, col)

func _fit(t: Texture2D, r: Rect2) -> Rect2:
	if t == null:
		return r
	var s := Vector2(t.get_width(), t.get_height())
	var k := minf(r.size.x / s.x, r.size.y / s.y)
	var z := s * k
	return Rect2(r.position + (r.size - z) * 0.5, z)

func _sel_is(s: Dictionary) -> bool:
	return _same(sel, s)

func _draw_dz() -> void:
	if not visible:
		return
	var inv = _inv()
	# fundo do painel: coluna da esquerda (cabeçalho, armas, equipamento, informações) e a da lista
	var lx1 := r_head.end.x
	var left := Rect2(R.position, Vector2(lx1 - R.position.x, R.size.y))
	_shape(self, left, INK, Color(1, 1, 1, 0.1), 16.0)
	var col := Rect2(Vector2(r_tabs[0].position.x - 4.0, r_tabs[0].position.y - 6.0), Vector2(R.end.x - r_tabs[0].position.x + 4.0, R.end.y - r_tabs[0].position.y + 6.0))
	_shape(self, col, INK, Color(1, 1, 1, 0.1), 12.0)
	# faixa vermelha do cabeçalho
	draw_colored_polygon(PackedVector2Array([R.position + Vector2(16, 0), Vector2(lx1, R.position.y), Vector2(lx1, R.position.y + 3), R.position + Vector2(13, 3)]), RED)
	_draw_head(inv)
	for i in 3:
		_draw_weapon(i, inv)
	_draw_equip(inv)
	_draw_tabs()
	_draw_info(inv)
	_draw_buttons()
	# avisos rápidos (verde = feito, vermelho = não deu)
	var now := Time.get_ticks_msec()
	for f in _flash:
		var k := 1.0 - float(now - int(f.t)) / 520.0
		var r: Rect2 = f.r
		if not f.ok:
			r.position.x += sin(k * 40.0) * 5.0 * k
		var c: Color = OK_C if f.ok else RED
		_shape(self, r.grow(2.0), Color(c.r, c.g, c.b, 0.18 * k), Color(c.r, c.g, c.b, 0.95 * k), 10.0, 3.0)
		if not f.ok:
			var cc := r.get_center()
			draw_line(cc + Vector2(-10, -10), cc + Vector2(10, 10), Color(1, 0.3, 0.3, k), 4.0)
			draw_line(cc + Vector2(10, -10), cc + Vector2(-10, 10), Color(1, 0.3, 0.3, k), 4.0)
	# o que está sendo arrastado: foto embaixo do dedo e o alvo aceso (branco = pode, vermelho = não serve)
	if not drag.is_empty():
		var tgt: Dictionary = drag.tgt
		var tr := _tgt_rect(tgt)
		if tr.size.x > 0.0:
			var c2: Color = Color(1, 1, 1) if drag.ok else RED
			_shape(self, tr.grow(3.0), Color(c2.r, c2.g, c2.b, 0.12), c2, 10.0, 3.0)
		var g := Rect2(drag.pos - Vector2(46, 70), Vector2(92, 64))
		_shape(self, g, Color(0, 0, 0, 0.75), RED if not drag.ok else Color(1, 1, 1, 0.8), 8.0, 2.0)
		if drag.tex:
			_dtex(self, drag.tex, g.grow(-6.0))
		if String(tgt.get("t", "")) == "ground" and drag.ok:
			_text(self, g.position + Vector2(0, -6), "Soltar no chão", 14, TXT, true, g.size.x, HORIZONTAL_ALIGNMENT_CENTER)

func _tgt_rect(tgt: Dictionary) -> Rect2:
	match String(tgt.get("t", "")):
		"att":
			return r_att["%d:%s" % [tgt.i, tgt.sn]]
		"w":
			return r_w[int(tgt.i)]
		"eq":
			return r_eq[tgt.e]
		"list":
			return r_list if int(tgt.get("tab", 0)) == tab else r_tabs[0]
		"tabg":
			return r_tabs[1]
	return Rect2()

func _draw_head(inv) -> void:
	var p := r_head.position
	# ícone: mochila desenhada (alças + bolso) em vermelho
	var ic := Rect2(p + Vector2(14, 8), Vector2(26, 28))
	draw_rect(Rect2(ic.position + Vector2(3, 6), Vector2(20, 22)), RED)
	draw_rect(Rect2(ic.position + Vector2(7, 16), Vector2(12, 8)), Color(0, 0, 0, 0.45))
	draw_arc(ic.position + Vector2(13, 7), 6.0, PI, TAU, 12, RED, 3.0)
	_text(self, p + Vector2(50, 30), "MOCHILA", 22, TXT, true)
	var lv := Game.t("Nv. %d") % inv.bag if inv.bag > 0 else "sem mochila"
	# o nível vem logo depois do título (MOCHILA é mais comprido em outras línguas: SAC À DOS, РЮКЗАК...)
	var lx := maxf(156.0, 50.0 + font_b.get_string_size(Game.t("MOCHILA"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 10.0)
	_text(self, p + Vector2(lx, 29), lv, 15, DIM)
	var lw := font.get_string_size(Game.t(lv), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	# espaço: número + barra
	var used: float = inv.used()
	var cap: float = inv.cap()
	var full := used / maxf(1.0, cap)
	var bx := p.x + maxf(250.0, lx + lw + 14.0)
	var bw := r_close.position.x - 16.0 - bx
	_text(self, Vector2(bx, p.y + 22), "%d / %d" % [int(ceil(used)), int(cap)], 17, RED if full > 0.95 else TXT, true, bw, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(bx, p.y + 29, bw, 5), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(bx, p.y + 29, bw * clampf(full, 0.0, 1.0), 5), RED if full > 0.9 else Color(1, 1, 1, 0.85))
	# X: paralelogramo vermelho
	var r := r_close
	var q := PackedVector2Array([r.position + Vector2(8, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(8, 0), Vector2(r.position.x, r.end.y)])
	draw_colored_polygon(q, RED)
	var c := r.get_center()
	draw_line(c + Vector2(-8, -8), c + Vector2(8, 8), Color.WHITE, 3.0, true)
	draw_line(c + Vector2(8, -8), c + Vector2(-8, 8), Color.WHITE, 3.0, true)

func _draw_weapon(i: int, inv) -> void:
	var r: Rect2 = r_w[i]
	var w = inv.slots[i]
	var on: bool = w != null and inv.hand == i and player.gun.throw_key == ""
	var s := {"t": "w", "i": i}
	var line := RED if _sel_is(s) else (Color(1, 1, 1, 0.42) if on else LINE)
	_shape(self, r, INK2, line, 12.0, 2.0 if _sel_is(s) else 1.3)
	# número do lugar (1, 2 ou P) num marcador vermelho
	var tag: String = ["1", "2", "P"][i]
	draw_colored_polygon(PackedVector2Array([r.position + Vector2(12, 0), r.position + Vector2(36, 0), r.position + Vector2(30, 22), r.position + Vector2(0, 22), r.position + Vector2(0, 12)]), RED if on else RED_D)
	_text(self, r.position + Vector2(9, 17), tag, 15, TXT, true, 22, HORIZONTAL_ALIGNMENT_CENTER)
	if w == null:
		_text(self, r.position + Vector2(44, 18), "Pistola" if i == 2 else "Arma principal", 15, DIM)
		_text(self, Rect2(r).get_center() + Vector2(-60, 8), "vazio", 15, Color(1, 1, 1, 0.3), false, 120, HORIZONTAL_ALIGNMENT_CENTER)
		_draw_atts(i, null)
		return
	var W: Dictionary = DZItems.WEAPONS[w.id]
	_text(self, r.position + Vector2(44, 18), String(W.name), 17 if i < 2 else 15, TXT, true)
	if on:
		_text(self, r.position + Vector2(44, 36), "NA MÃO", 11, RED, true)
	var cal := Game.t(String(DZItems.CAL[W.cal].name))
	var res: String = "∞" if inv.infinite else str(inv.count("ammo:" + String(W.cal)))
	var ammo_s := "%d / %s" % [int(w.mag), res]
	var aw := font_b.get_string_size(ammo_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_text(self, Vector2(r.end.x - 12 - aw, r.position.y + 19), ammo_s, 16, TXT, true)
	var cw := font.get_string_size(cal, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_text(self, Vector2(r.end.x - 20 - aw - cw, r.position.y + 19), cal, 13, DIM)
	# foto da arma
	var img := Rect2(r.position + Vector2(r.size.x * (0.3 if i < 2 else 0.36), 26), Vector2(r.size.x * (0.66 if i < 2 else 0.6), r.size.y - 34))
	var t: Texture2D = hc._icon(w.id)
	if t:
		_dtex(self, t, img)
	_draw_atts(i, w)

func _draw_atts(i: int, w) -> void:
	for k in r_att:
		var p := String(k).split(":")
		if int(p[0]) != i:
			continue
		var r: Rect2 = r_att[k]
		var sn: String = p[1]
		var ok := w == null or sn in DZItems.att_slots(w.id)
		var key := String(w.att.get(sn, "")) if w != null else ""
		var s := {"t": "att", "i": i, "sn": sn}
		var line := RED if _sel_is(s) else Color(1, 1, 1, 0.22 if ok else 0.08)
		_shape(self, r, Color(0, 0, 0, 0.45 if ok else 0.2), line, 6.0, 2.0 if _sel_is(s) else 1.0)
		if key != "":
			var t: Texture2D = hc._icon(key)
			if t:
				_dtex(self, t, r.grow(-4.0))
		elif ok:
			_slot_glyph(r, sn, Color(1, 1, 1, 0.3))
		else:
			draw_line(r.position + Vector2(8, 8), r.end - Vector2(8, 8), Color(1, 1, 1, 0.12), 2.0)

## desenho do encaixe vazio: retículo (mira) ou cano com anéis (boca)
func _slot_glyph(r: Rect2, sn: String, c: Color) -> void:
	var cc := r.get_center()
	var s := r.size.x * 0.28
	if sn == "scope":
		draw_arc(cc, s, 0, TAU, 20, c, 2.0, true)
		draw_line(cc - Vector2(s + 4, 0), cc - Vector2(s * 0.4, 0), c, 2.0)
		draw_line(cc + Vector2(s * 0.4, 0), cc + Vector2(s + 4, 0), c, 2.0)
		draw_line(cc - Vector2(0, s + 4), cc - Vector2(0, s * 0.4), c, 2.0)
	else:
		draw_rect(Rect2(cc - Vector2(s + 2, s * 0.45), Vector2(s * 2 + 4, s * 0.9)), c, false, 2.0)
		for k in 3:
			var x := cc.x - s * 0.5 + k * s * 0.5
			draw_line(Vector2(x, cc.y - s * 0.45), Vector2(x, cc.y + s * 0.45), c, 1.5)

func _draw_equip(inv) -> void:
	var names := {"helmet": "Capacete", "vest": "Colete", "bag": "Mochila"}
	for e in r_eq:
		var r: Rect2 = r_eq[e]
		var s := {"t": "eq", "e": e}
		var key := _key_of(s)
		_shape(self, r, INK2, RED if _sel_is(s) else LINE, 9.0, 2.0 if _sel_is(s) else 1.3)
		if key == "":
			_text(self, r.position + Vector2(0, r.size.y * 0.55), String(names[e]), 13, Color(1, 1, 1, 0.3), false, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var t: Texture2D = hc._icon(key)
		if t:
			_dtex(self, t, Rect2(r.position + Vector2(6, 6), r.size - Vector2(12, 34)))
		var lv := int(DZItems.ITEMS[key].lv)
		_text(self, Vector2(r.position.x, r.end.y - 12), Game.t("Nv.%d") % lv, 14, TXT, true, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		if e != "bag":
			var hp: float = inv.helmet_hp if e == "helmet" else inv.vest_hp
			var k: float = clampf(hp / maxf(1.0, float(DZItems.ITEMS[key].hp)), 0.0, 1.0)
			draw_rect(Rect2(r.position.x + 8, r.end.y - 6, r.size.x - 16, 3), Color(1, 1, 1, 0.15))
			draw_rect(Rect2(r.position.x + 8, r.end.y - 6, (r.size.x - 16) * k, 3), Color(0.95, 0.95, 0.95) if k > 0.3 else RED)

func _draw_tabs() -> void:
	var ng := _ground().size()
	var names := ["MOCHILA", Game.t("CHÃO (%d)") % ng]
	for k in 2:
		var r: Rect2 = r_tabs[k]
		var on := tab == k
		_shape(self, r, RED if on else Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.3) if on else LINE, 7.0, 1.2)
		_text(self, r.position + Vector2(0, 23), names[k], 14, TXT if on else DIM, true, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_list() -> void:
	var ci: CanvasItem = listc
	var E := _entries()
	_gm_f = -1                           # a lista do chão guardada no desenho da mochila vale só até aqui
	var w := r_list.size.x
	if E.is_empty():
		_text(ci, Vector2(0, 40), "Nada aqui" if tab == 0 else "Nada no chão perto", 14, DIM, false, w, HORIZONTAL_ALIGNMENT_CENTER)
		return
	for i in E.size():
		var y := i * ROW - scroll
		if y < -ROW or y > r_list.size.y:
			continue
		var e: Dictionary = E[i]
		var s := {"t": "stack", "i": int(e.i), "k": String(e.k)} if tab == 0 else {"t": "g", "id": int(e.id), "k": String(e.k)}
		var on := _sel_is(s)
		var dragging := not drag.is_empty() and _same(drag.src, s)
		var r := Rect2(2, y + 2, w - 4, ROW - 5)
		_shape(ci, r, Color(0.13, 0.03, 0.04, 0.9) if on else INK2, RED if on else LINE, 8.0, 2.0 if on else 1.0)
		if on:
			ci.draw_rect(Rect2(r.position.x, r.position.y + 8, 3, r.size.y - 16), RED)
		var t: Texture2D = hc._icon(String(e.k))
		var a := 0.35 if dragging else 1.0
		if t:
			_dtex(ci, t, Rect2(r.position + Vector2(6, 4), Vector2(54, r.size.y - 8)), Color(1, 1, 1, a))
		var nm := DZItems.label(String(e.k))
		_text(ci, r.position + Vector2(66, 21), nm, 13, Color(TXT.r, TXT.g, TXT.b, a), true, w - 74)
		var qn := Game.t("x%d") % int(e.n) if int(e.n) > 1 or tab == 0 else ""
		if tab == 1 and _boxes() and _boxes().is_pending(int(e.id)):
			qn = "..."
		_text(ci, r.position + Vector2(66, 42), qn, 15, Color(1, 1, 1, 0.75 * a), true, w - 76, HORIZONTAL_ALIGNMENT_RIGHT)
		if tab == 1 and player.loot.items.has(int(e.id)):
			_text(ci, r.position + Vector2(66, 42), _detail(player.loot.items[int(e.id)]), 12, DIM, false, w - 110)
		if tab == 0:
			var sz := DZItems.size_of(String(e.k)) * int(e.n)
			if sz > 0.0:
				_text(ci, r.position + Vector2(66, 42), "%s esp." % _num(sz), 12, DIM)
	# onde vai cair a pilha arrastada (linha vermelha)
	if not drag.is_empty() and String(drag.tgt.get("t", "")) == "list" and drag.ok and tab == 0 and String(drag.src.t) == "stack":
		var row := clampi(int(drag.tgt.row), 0, E.size())
		var ly := row * ROW - scroll + (ROW if row > int(drag.src.i) else 0.0)
		ci.draw_rect(Rect2(4, ly - 2, w - 8, 3), RED)
	# barrinha de rolagem
	var total := E.size() * ROW
	if total > r_list.size.y:
		var h := r_list.size.y * r_list.size.y / total
		var yy := (r_list.size.y - h) * scroll / maxf(1.0, total - r_list.size.y)
		ci.draw_rect(Rect2(w - 3, yy, 3, h), Color(RED.r, RED.g, RED.b, 0.8))

## linha pequena do item do chão/caixa: balas no pente e acessórios da arma, condição do capacete/colete
func _detail(it: Dictionary) -> String:
	var k := String(it.key)
	if DZItems.WEAPONS.has(k):
		var s := "%d balas" % int(it.get("mag", 0))
		for sn in (it.get("att", {}) as Dictionary):
			s += " · " + String({"holo": "Holo", "luneta2": "2x", "luneta3": "3x", "luneta4": "4x", "luneta6": "6x", "luneta8": "8x",
				"luneta_tat": "2-8x", "silenciador": "Silenc."}.get(String(it.att[sn]), DZItems.label(String(it.att[sn]))))
		return s
	if it.has("hp") and DZItems.ITEMS.has(k) and DZItems.ITEMS[k].has("hp"):
		return "%d%%" % int(round(100.0 * float(it.hp) / maxf(1.0, float(DZItems.ITEMS[k].hp))))
	return ""

func _num(v: float) -> String:
	return str(int(v)) if absf(v - round(v)) < 0.01 else "%.1f" % v

## descrição do item (feita com os números reais do jogo)
func _desc(k: String) -> String:
	if DZItems.WEAPONS.has(k):
		var W: Dictionary = DZItems.WEAPONS[k]
		var kinds := {"rifle": "Fuzil", "smg": "Submetralhadora", "shotgun": "Escopeta", "sniper": "Sniper", "pistol": "Pistola"}
		return Game.t("%s · %s · pente %d · dano %d · alcance %d m · %s") % [Game.t(kinds[W.kind]), DZItems.CAL[W.cal].name, int(W.mag), int(W.dmg), int(W.range), Game.t("automática") if W.auto else Game.t("tiro a tiro")]
	if k.begins_with("ammo:"):
		var c := k.substr(5)
		var who := []
		for id in DZItems.WEAPONS:
			if String(DZItems.WEAPONS[id].cal) == c:
				who.append(String(DZItems.WEAPONS[id].name))
		return Game.t("Munição para: ") + ", ".join(who)
	if not DZItems.ITEMS.has(k):
		return ""
	var it: Dictionary = DZItems.ITEMS[k]
	match String(it.type):
		"heal":
			if k == "bandagem":
				return Game.t("Recupera %d de vida (até %d%%). Leva %d s.") % [int(it.hp), int(it.cap), int(it.time)]
			return Game.t("Recupera a vida até %d%%. Leva %d s.") % [int(minf(it.hp, it.cap)), int(it.time)]
		"boost":
			return Game.t("Enche %d da energia (recupera vida aos poucos e corre mais). Leva %d s.") % [int(it.boost), int(it.time)]
		"fuel":
			return Game.t("Abastece o veículo perto (ou o seu, parado) com %d litros e fica vazio. Leva %d s.") % [int(it.liters), int(it.time)]
		"tire":
			return Game.t("Troca o pneu furado do carro: chegue perto da roda (carro parado) e use. Leva %d s.") % int(it.time)
		"adren":
			return Game.t("Quando você cair, toque em LEVANTAR para se levantar sozinho. Leva %d s. Só cabe uma por jogador.") % int(it.time)
		"throw":
			return Game.t({"granada": "Explode depois de alguns segundos.", "fumaca": "Faz uma nuvem de fumaça para se esconder.", "atordoante": "Clarão que deixa a tela branca de quem está perto.", "molotov": "Garrafa que quebra e põe fogo no chão em volta."}.get(k, ""))
		"shield":
			return Game.t("Escudo de aço que se monta no chão e cobre você inteiro (janela no meio para atirar). Leva %.1f s para montar. Só cabe um na mochila.") % 1.5
		"helmet", "vest":
			return (Game.t("Segura %d%% do dano na cabeça. Condição %s.") if it.type == "helmet" else Game.t("Segura %d%% do dano no corpo. Condição %s.")) % [int(DZItems.ARMOR_CUT[int(it.lv)] * 100.0), "%d%%" % _armor_pct(k)]
		"bag":
			return Game.t("Espaço da mochila: %d.") % int(DZItems.BAG_CAP[int(it.lv)])
		"att":
			var ws := []
			for kind in ["rifle", "smg", "shotgun", "sniper", "pistol"]:
				for id in DZItems.weapons_of(kind):
					if DZItems.att_fits(id, k):
						ws.append(Game.t({"rifle": "fuzis", "smg": "submetralhadoras", "shotgun": "escopetas", "sniper": "snipers", "pistol": "pistolas"}[kind]))
						break
			var z := Game.t(" · zoom %sx") % _num(float(it.zoom)) if it.has("zoom") else ""
			if it.has("zmin"):
				z = Game.t(" · zoom %sx") % (_num(float(it.zmin)) + "-" + _num(float(it.zoom)))   # luneta tática
			var tx: String = Game.t("Encaixe: %s%s. Serve em %s.") % [Game.t(String(SN[it.slot])), z, ", ".join(ws)]
			if it.has("zmin"):
				tx += " " + Game.t("Mede a distância até onde você mira.")
			return tx
		"money":
			return "Moedas DZ da partida: compram na lojinha do mapa e no pager. Não vão para a conta."
	return ""

func _armor_pct(k: String) -> int:
	var inv = _inv()
	var hp: float = inv.helmet_hp if DZItems.ITEMS[k].type == "helmet" else inv.vest_hp
	return int(round(100.0 * hp / maxf(1.0, float(DZItems.ITEMS[k].hp))))

func _draw_info(inv) -> void:
	var r := r_info
	_shape(self, r, Color(0, 0, 0, 0.35), LINE, 10.0, 1.0)
	r_q.clear()
	if not _sel_valid():
		# as três dicas com a mesma letra, a maior que couber na largura do painel (outras línguas são mais longas)
		var dicas := ["Toque num item para ver e usar.", "Segure e arraste para encaixar, trocar ou arrumar.",
			"Arraste para fora do painel para soltar no chão."]
		var fs := 15
		for d in dicas:
			while fs > 10 and font.get_string_size(Game.t(d), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x - 28:
				fs -= 1
		for i in dicas.size():
			_text(self, r.position + Vector2(16, 30 + 24 * i), dicas[i], fs, DIM)
		return
	var k := _key_of(sel)
	var t: Texture2D = hc._icon(k)
	var img := Rect2(r.position + Vector2(10, 10), Vector2(118, r.size.y - 20))
	_shape(self, img, Color(1, 1, 1, 0.04), LINE, 8.0, 1.0)
	if t:
		_dtex(self, t, img.grow(-8.0))
	var x := img.end.x + 14.0
	var tw := r.end.x - x - 12.0
	_text(self, Vector2(x, r.position.y + 30), DZItems.label(k), 20, TXT, true, tw)
	var n := _count_of(sel)
	var sub := ""
	match String(sel.t):
		"stack": sub = Game.t("Quantidade: %d") % n
		"g": sub = ("Na caixa de loot: %d" if player.loot.items.has(int(sel.id)) and player.loot.items[int(sel.id)].has("box") else "No chão: %d") % n
		"w": sub = ["Arma principal 1", "Arma principal 2", "Pistola"][int(sel.i)]
		"att": sub = Game.t("Encaixado na arma %s") % ["1", "2", "P"][int(sel.i)]
		"eq": sub = "Equipado"
	_text(self, Vector2(x, r.position.y + 52), sub, 14, RED, true, tw)
	if not qty.is_empty():
		_draw_qty(Rect2(x, r.position.y + 62, tw, r.end.y - r.position.y - 70))
		return
	# descrição em até 4 linhas
	var words := _desc(k).split(" ")
	var line := ""
	var y := r.position.y + 78.0
	var lines := 0
	for wd in words:
		var tryl := (line + " " + wd).strip_edges()
		if font.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > tw and line != "":
			_text(self, Vector2(x, y), line, 14, Color(1, 1, 1, 0.78))
			y += 19.0
			lines += 1
			line = wd
			if lines >= 4:
				return
		else:
			line = tryl
	if line != "":
		_text(self, Vector2(x, y), line, 14, Color(1, 1, 1, 0.78))

## escolher quantidade: barra (tocar/arrastar), - e +, metade, tudo, confirmar e cancelar
func _draw_qty(r: Rect2) -> void:
	var title := "Descartar quantos?" if qty.mode == "drop" else "Separar quantos?"
	_text(self, r.position + Vector2(0, 16), title, 15, TXT, true)
	var mn := int(qty.min)
	var mx := int(qty.max)
	var bar := Rect2(r.position.x + 48, r.position.y + 30, r.size.x - 96, 30)
	r_q["bar"] = bar
	r_q["minus"] = Rect2(r.position.x, bar.position.y - 4, 40, 38)
	r_q["plus"] = Rect2(bar.end.x + 8, bar.position.y - 4, 40, 38)
	for k in ["minus", "plus"]:
		_shape(self, r_q[k], INK2, Color(1, 1, 1, 0.35), 6.0, 1.3)
		var c: Vector2 = (r_q[k] as Rect2).get_center()
		draw_line(c - Vector2(8, 0), c + Vector2(8, 0), TXT, 3.0)
		if k == "plus":
			draw_line(c - Vector2(0, 8), c + Vector2(0, 8), TXT, 3.0)
	var f := 0.0 if mx <= mn else float(int(qty.n) - mn) / float(mx - mn)
	draw_rect(Rect2(bar.position.x, bar.get_center().y - 3, bar.size.x, 6), Color(1, 1, 1, 0.15))
	draw_rect(Rect2(bar.position.x, bar.get_center().y - 3, bar.size.x * f, 6), RED)
	var kx := bar.position.x + bar.size.x * f
	draw_colored_polygon(PackedVector2Array([Vector2(kx, bar.position.y), Vector2(kx + 9, bar.get_center().y), Vector2(kx, bar.end.y), Vector2(kx - 9, bar.get_center().y)]), Color.WHITE)
	var by := bar.end.y + 8.0
	var bw := (r.size.x - 18.0) / 4.0
	var labels := [["half", "Metade"], ["max", "Tudo"], ["cancel", "Cancelar"], ["ok", Game.t("%d  OK") % int(qty.n)]]
	for i in 4:
		var bk: String = labels[i][0]
		var br := Rect2(r.position.x + i * (bw + 6.0), by, bw, maxf(34.0, minf(40.0, r.end.y - by)))
		r_q[bk] = br
		var hot := bk == "ok"
		_shape(self, br, RED if hot else INK2, Color(1, 1, 1, 0.3), 6.0, 1.2)
		_text(self, br.position + Vector2(0, br.size.y * 0.5 + 6), String(labels[i][1]), 14, TXT, true, br.size.x, HORIZONTAL_ALIGNMENT_CENTER)

## arrastar na barra de quantidade (o dedo segue a barra)
func qty_drag(pos: Vector2) -> bool:
	if qty.is_empty() or not r_q.has("bar"):
		return false
	var r: Rect2 = r_q.bar
	if not r.grow(14.0).has_point(pos):
		return false
	var f := clampf((pos.x - r.position.x) / r.size.x, 0.0, 1.0)
	qty.n = clampi(int(round(lerpf(float(qty.min), float(qty.max), f))), int(qty.min), int(qty.max))
	return true

func _draw_buttons() -> void:
	var ul := _use_label()
	var info := [["Descartar", _can_drop(), "trash"], ["Dividir", _sel_valid() and String(sel.t) == "stack" and _count_of(sel) >= 2, "split"], [String(ul[0]), bool(ul[1]), "use"]]
	for k in 3:
		var r: Rect2 = r_btn[k]
		var on: bool = info[k][1]
		var main_b := k == 2
		var fill := (RED if on else RED_D) if main_b else (INK2 if on else Color(0.05, 0.05, 0.06, 0.8))
		_shape(self, r, fill, Color(1, 1, 1, 0.35 if on else 0.1), 12.0, 1.4)
		var a := 1.0 if on else 0.35
		var c := Vector2(r.position.x + 34, r.get_center().y)
		_btn_glyph(String(info[k][2]), c, Color(1, 1, 1, a))
		_text(self, Vector2(r.position.x + 56, r.get_center().y + 7), String(info[k][0]), 19, Color(1, 1, 1, a), true, r.size.x - 64)

## ícones dos botões (desenhados aqui): lixeira, dividir (duas pilhas) e usar (visto)
func _btn_glyph(kind: String, c: Vector2, col: Color) -> void:
	match kind:
		"trash":
			draw_rect(Rect2(c + Vector2(-8, -6), Vector2(16, 17)), col, false, 2.0)
			draw_line(c + Vector2(-11, -8), c + Vector2(11, -8), col, 2.5)
			draw_line(c + Vector2(-4, -12), c + Vector2(4, -12), col, 2.5)
			draw_line(c + Vector2(-3, -2), c + Vector2(-3, 8), col, 1.6)
			draw_line(c + Vector2(3, -2), c + Vector2(3, 8), col, 1.6)
		"split":
			draw_rect(Rect2(c + Vector2(-12, -9), Vector2(10, 18)), col, false, 2.0)
			draw_rect(Rect2(c + Vector2(3, -9), Vector2(10, 18)), col, false, 2.0)
			draw_line(c + Vector2(-1, 0), c + Vector2(2, 0), col, 2.0)
		_:
			draw_polyline(PackedVector2Array([c + Vector2(-10, 0), c + Vector2(-3, 8), c + Vector2(11, -9)]), col, 3.5, true)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("mochila", t0)

func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	_gm_on = true
	_draw_dz()
	_gm_on = false
	preload("res://scripts/perf.gd").add("mochila desenho", t0)
