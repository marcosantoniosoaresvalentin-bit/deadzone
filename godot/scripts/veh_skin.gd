## Skins de veículo. "inferno": pintura do buggy (candy vermelho que vira roxo/magenta para trás, com brilho
## metálico), duas faixas douradas no capô/teto e o grafite DEADZONE nas duas laterais. A textura original do
## buggy é um atlas picado (fotogrametria), então a pintura é feita pela posição na carroceria (espaço do
## modelo) e não pelo UV; a luminância da textura original é mantida para não perder os detalhes.
extends RefCounted

## ---------------- inventário: skins por veículo (aba VEÍCULOS do inventário, wardrobe.gd) ----------------
## [id, nome, ícone, modelo usado na vitrine]
const KINDS := [["aviao", "AVIÃO", "plane"], ["heli", "HELICÓPTERO", "heli"], ["moto", "MOTO", "moto"],
	["carro", "CARRO", "car"], ["planador", "PLANADOR", "ultralight"], ["paraquedas", "PARAQUEDAS", "glider"]]
## skins de cada veículo: [id, nome, raridade, descrição, (prêmio do passe)]. "" = pintura original (sempre tem).
## Com o 5º campo, só tem quem pegou aquele item no passe de batalha (fica em Game.profile.bp_items); com preço em
## PRICE (dinheiro) ou PRICE_DZ (Moedas DZ), só tem quem comprou na loja (aba VEÍCULOS, fica em
## Game.profile.veh_bought); em TEMP, também quem pegou no passe, enquanto o tempo não acabar.
const SKINS := {
	"aviao": [["aurora", "Aurora", "lendario", "Dead Pass da Temporada 1 (nível 200). Grafite neon, estrelas e boca de tubarão", "s1_pi_aurora"],
		# lote 3 (tools/make_aviao_lote3.py e os shaders aviao_*.gdshader)
		["retro", "Retrô", "comum", "Creme com as três faixas dos anos 70 (mostarda, laranja e chocolate) subindo em curva pelo leme e barriga caramelo"],
		["grafite_voador", "Grafite Voador", "raro", "Mural de spray do roxo ao laranja nas laterais, bolhas com volume, raio amarelo nas asas e o avião de papel no leme"],
		["tormenta", "Tormenta", "lendario", "Nuvens de tempestade correndo pelo casco escuro, raios que acendem de verdade e correm pelas asas, faíscas nas pontas e hélices elétricas"]],
	"heli": [["soberano", "Soberano do Caos", "lendario", "Preto com rajadas vermelhas e a caveira coroada"],
		# lote 3 (shaders heli_*.gdshader; arte do Pop Art em tools/make_heli_lote3.py)
		["cobalto", "Cobalto", "comum", "Azul-cobalto metálico com barriga branco-pérola e a faixa laranja de frisos brancos subindo do bico até a cauda"],
		["pop_art", "Pop Art", "raro", "Página de quadrinho: bico ciano, cabine amarela e cauda vermelha com retícula de pontos, contornos pretos, explosão e linhas de velocidade"],
		["holograma", "Holograma", "lendario", "Projeção holográfica: grade ciano acesa no casco escuro, faixa de varredura subindo e falhas de sinal que fazem o helicóptero tremer"]],
	"moto": [
		# lote 3 (shaders moto_*.gdshader, base em moto_base.gdshaderinc)
		["classica", "Clássica", "comum", "Carenagem vermelho-cereja metálico, painéis em creme marfim e aros dourados"],
		["chamas_azuis", "Chamas Azuis", "raro", "Preto brilhante com labaredas azuis pintadas à mão no tanque, na carenagem e no para-lama, com friso celeste"],
		["neon_noturno", "Neon Noturno", "lendario", "Preto fosco com bordas de neon do magenta ao ciano, pulsos de luz correndo pela moto e aros com anel ciano aceso"]],
	"carro": [["inferno", "Inferno", "epico", "Dead Pass da Temporada 1 (nível 150). Vermelho candy que vira roxo, com o grafite DEADZONE", "s1_pi_inferno"],
		# lote 3 (shaders carro_*.gdshader, base em carro_base.gdshaderinc; estampa do Fliperama em tools/make_carro_lote3.py)
		["tangerina", "Tangerina", "comum", "Laranja tangerina brilhante com painéis brancos, faixa no capô, gaiola preta e rodas brancas"],
		["fliperama", "Fliperama", "raro", "Estampa geométrica dos anos 80 no creme: triângulos, círculos, zigue-zagues e rabiscos, com painéis turquesa e rodas amarelas"],
		["miragem", "Miragem", "lendario", "Pintura furta-cor que escorre pela lataria trocando de cor sem parar, ondas de calor, brilhos na tinta e cromado furta-cor"]],
	"planador": [["rei_lobo", "Rei Lobo", "lendario", "Asa preta com garras vermelhas e o lobo coroado, olhos de fera no nariz e coroas nos tanques e nas pontas da asa"],
		# lote 3 (tools/make_planador_lote3.py)
		["ceu_azul", "Céu Azul", "comum", "Vela em leque nos azuis do céu, bordo de ataque marinho e chassi branco"],
		["vitral", "Vitral", "raro", "A asa vira uma vidraça: rosácea de rubi, safira e ouro no meio e cacos de vidro coloridos com o chumbo escuro entre eles"],
		["arcanjo", "Arcanjo", "lendario", "Asas de penas brancas com filetes de ouro e uma onda de luz dourada que corre do meio para as pontas"]],
	"paraquedas": [["marco", "Marco Zero", "raro", "Passe grátis da Temporada 1. Grafite MARCO ZERO e brasões T1: só quem esteve desde o começo", "s1_pq_marco"],
		# vendidos na loja com dinheiro (estampas feitas em código: tools/make_chutes_loja.py)
		["bandeirada", "Bandeirada", "comum", "Quadriculado de chegada nas pontas, faixas de velocidade e o número 77"],
		["folia", "Folia", "raro", "Máscara dourada com plumas, serpentinas, confete e lantejoulas no roxo de carnaval"],
		["nebulosa", "Cosmos", "epico", "Nuvem de gás colorida, planeta com anel, lua, cometa e milhares de estrelas"],
		["magma", "Vulcão", "epico", "Rocha vulcânica rachada, com rios de lava brilhando"],
		# lote 3 (tools/make_chutes_lote3.py)
		["picole", "Picolé", "comum", "Três sabores escorrendo um no outro: morango, manga e limão"],
		["festa_junina", "Festa Junina", "raro", "Chita de flores grandes com dois varais de bandeirinhas coloridas"],
		["sol_nascente", "Sol Nascente", "lendario", "O sol nasce atrás de você: raios de luz girando, céu do dourado ao anil e estrelas piscando nas pontas"]],
}
## skins vendidas na loja com dinheiro (as notas): "tipo:id" -> preço
const PRICE := {"paraquedas:bandeirada": 1000, "paraquedas:folia": 1400,
	"paraquedas:nebulosa": 2200, "paraquedas:magma": 2200,
	"paraquedas:picole": 900, "paraquedas:festa_junina": 1500,
	"planador:ceu_azul": 1600, "planador:vitral": 2600,
	"aviao:retro": 1800, "aviao:grafite_voador": 3000,
	"heli:cobalto": 1800, "heli:pop_art": 3000,
	"moto:classica": 1800, "moto:chamas_azuis": 3000,
	"carro:tangerina": 1800, "carro:fliperama": 3000}
## skins vendidas na loja com Moedas DZ (para sempre): "tipo:id" -> preço
const PRICE_DZ := {"planador:rei_lobo": 1600, "paraquedas:sol_nascente": 900, "planador:arcanjo": 1400, "aviao:tormenta": 1600,
	"heli:holograma": 1600, "moto:neon_noturno": 1600, "carro:miragem": 1600}
## skins temporárias do passe de batalha: "tipo:id" -> {item do passe: dias}. Coletar soma os dias (a partir de
## agora ou do fim do tempo que ainda falta); comprar na loja deixa para sempre. Venceu: o veículo volta para a
## pintura original sozinho.
const TEMP := {"planador:rei_lobo": {"s1_pi_reilobo_7d": 7, "s1_pi_reilobo_17d": 17}}
const ICONS := "res://assets/vehicles/skins/icones/%s_%s.png"    # tipo, skin ("padrao" = original)
const TS := preload("res://scripts/tempo_skin.gd")
## skin com arquivo próprio que o jogador ainda não baixou (scripts/baixar.gd): o veículo fica com a pintura original
const Baixar = preload("res://scripts/baixar.gd")

static func baixada(kind: String, skin: String) -> bool:
	return Baixar.veiculo(kind, skin)

## skin equipada no veículo (sem escolha guardada: a primeira que o jogador tem)
static func equipped(kind: String) -> String:
	var E = Game.profile.get("veh_skins", {})
	if E is Dictionary and (E as Dictionary).has(kind) and has_skin(kind, String(E[kind])):
		return String(E[kind])
	if kind == "aviao" and Game.profile.has("plane_skin") and has_skin(kind, String(Game.profile.plane_skin)):
		return String(Game.profile.plane_skin)
	var L: Array = owned(kind)
	return String(L[0][0]) if L.size() > 0 else ""

## skins que o jogador tem daquele veículo (as do passe só depois de coletadas, as da loja só depois de compradas)
static func owned(kind: String) -> Array:
	var got := {}
	var B = Game.profile.get("bp_items", [])
	if B is Array:
		for it in B:
			if it is Dictionary:
				got[String((it as Dictionary).get("id", ""))] = true
	var out := []
	for s in SKINS.get(kind, []):
		var key := kind + ":" + String(s[0])
		if (s as Array).size() >= 5:
			if got.has(String(s[4])):
				out.append(s)
		elif TEMP.has(key) or PRICE_DZ.has(key) or PRICE.has(key):
			if bought(kind, String(s[0])) or temp_until(kind, String(s[0])) > TS.now():
				out.append(s)
		else:
			out.append(s)
	return out

## ---------------- temporárias (passe de batalha) ----------------
## até quando vale a skin pega no passe (0 = não tem)
static func temp_until(kind: String, id: String) -> int:
	var best := 0
	var V = Game.profile.get("veh_temp")          # ganha por tempo no DZ ROYALE ({"tipo:id": até quando})
	if V is Dictionary:
		best = int((V as Dictionary).get(kind + ":" + id, 0))
	var T: Dictionary = TEMP.get(kind + ":" + id, {})
	if T.is_empty():
		return best
	var B = Game.profile.get("bp_items", [])
	if B is Array:
		for b in B:
			if b is Dictionary and T.has(String((b as Dictionary).get("id", ""))):
				best = maxi(best, int((b as Dictionary).get("exp", 0)))
	return best

## a skin é temporária agora (pegou no passe e não comprou)?
static func is_temp(kind: String, id: String) -> bool:
	return not bought(kind, id) and temp_until(kind, id) > TS.now()

## segundos até a skin temporária sumir (0 = para sempre, ou não tem)
static func left(kind: String, id: String) -> int:
	if bought(kind, id):
		return 0
	return maxi(0, temp_until(kind, id) - TS.now())

## item "pintura" pego no passe (battle_pass.gd) ou liberado à mão (game.gd): se for de skin temporária, marca até
## quando vale (soma os dias ao tempo que ainda falta) e já equipa no veículo se ele estava sem skin
static func on_claim(entry: Dictionary) -> void:
	var bp := String(entry.get("id", ""))
	for key in TEMP:
		var T: Dictionary = TEMP[key]
		if not T.has(bp):
			continue
		var kind := String(key).get_slice(":", 0)
		var id := String(key).get_slice(":", 1)
		entry["exp"] = maxi(TS.now(), temp_until(kind, id)) + int(T[bp]) * 86400
		var E = Game.profile.get("veh_skins", {})
		var D: Dictionary = (E as Dictionary).duplicate() if E is Dictionary else {}
		var cur := String(D.get(kind, ""))
		if cur == "" or not has_skin(kind, cur):
			D[kind] = id
			Game.profile["veh_skins"] = D
		return

## ---------------- loja (aba VEÍCULOS, shop.gd) ----------------
static func bought(kind: String, id: String) -> bool:
	var L = Game.profile.get("veh_bought", [])
	return L is Array and (L as Array).has(kind + ":" + id)

## skins à venda daquele veículo, na ordem do catálogo (dz: só as de Moedas DZ / só as de dinheiro)
static func for_sale(kind: String, dz := false) -> Array:
	var out := []
	for s in SKINS.get(kind, []):
		if (PRICE_DZ if dz else PRICE).has(kind + ":" + String(s[0])):
			out.append(String(s[0]))
	return out

## nome, raridade, descrição e preço (o formato da caixa de compra da loja): "dz" (Moedas DZ) ou "price" (dinheiro)
static func info(kind: String, id: String) -> Dictionary:
	var k := kind + ":" + id
	for s in SKINS.get(kind, []):
		if String(s[0]) == id:
			var d := {"name": String(s[1]), "rar": String(s[2]), "desc": String(s[3])}
			if PRICE_DZ.has(k):
				d["dz"] = int(PRICE_DZ[k])
			else:
				d["price"] = int(PRICE.get(k, 0))
			return d
	return {}

## compra com dinheiro (Game.profile.coins) ou Moedas DZ (Game.profile.dz); fica para sempre e já equipada.
## Devolve se comprou.
static func buy(kind: String, id: String) -> bool:
	var k := kind + ":" + id
	if not (PRICE.has(k) or PRICE_DZ.has(k)) or bought(kind, id):
		return false
	if PRICE_DZ.has(k):
		var pz := int(PRICE_DZ[k])
		if int(Game.profile.get("dz", 0)) < pz:
			return false
		Game.profile["dz"] = int(Game.profile.get("dz", 0)) - pz
	else:
		var pr := int(PRICE[k])
		if int(Game.profile.coins) < pr:
			return false
		Game.profile.coins = int(Game.profile.coins) - pr
	var L = Game.profile.get("veh_bought", [])
	if not (L is Array):
		L = []
	(L as Array).append(k)
	Game.profile["veh_bought"] = L
	set_equipped(kind, id)       # salva
	return true

## ícone de uma skin de veículo que é prêmio do passe (para a tela do passe); "" se não for
static func bp_icon(bp_id: String) -> String:
	for k in SKINS:
		for s in SKINS[k]:
			if (s as Array).size() >= 5 and String(s[4]) == bp_id:
				return ICONS % [k, String(s[0])]
	for key in TEMP:
		if (TEMP[key] as Dictionary).has(bp_id):
			return ICONS % [String(key).get_slice(":", 0), String(key).get_slice(":", 1)]
	return ""

## o jogador tem essa skin? ("" = pintura original; uma skin que saiu do jogo não vale mais)
static func has_skin(kind: String, id: String) -> bool:
	if id == "":
		return true
	for s in owned(kind):
		if String(s[0]) == id:
			return true
	return false

## cores de cada skin de paraquedas: linhas, embaixo do velame no meio e nas pontas
const CHUTE := {
	"marco": [Color(0.62, 0.95, 0.2), Color(0.12, 0.12, 0.15), Color(0.05, 0.3, 0.33)],
	"bandeirada": [Color(0.92, 0.14, 0.12), Color(0.06, 0.06, 0.07), Color(0.78, 0.08, 0.07)],
	"folia": [Color(1.0, 0.82, 0.3), Color(0.3, 0.07, 0.45), Color(0.75, 0.5, 0.1)],
	"nebulosa": [Color(0.35, 0.85, 1.0), Color(0.07, 0.04, 0.15), Color(0.12, 0.3, 0.55)],
	"magma": [Color(1.0, 0.52, 0.12), Color(0.07, 0.05, 0.05), Color(0.55, 0.12, 0.02)],
	"picole": [Color(1.0, 0.93, 0.96), Color(0.98, 0.8, 0.45), Color(0.92, 0.36, 0.5)],
	"festa_junina": [Color(1.0, 0.82, 0.18), Color(0.6, 0.07, 0.1), Color(0.95, 0.72, 0.12)],
	"sol_nascente": [Color(1.0, 0.78, 0.3), Color(0.2, 0.08, 0.3), Color(0.75, 0.3, 0.12)],
}
## efeito animado do velame (canopy.gdshader "fx"): só nas lendárias
const CHUTE_FX := {"sol_nascente": 1.0}

## pinta (ou volta à pintura original) o modelo do veículo daquele tipo
static func apply(kind: String, model: Node3D, skin: String) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = null
		if kind == "paraquedas" and (mi as MeshInstance3D).mesh:
			for i in (mi as MeshInstance3D).mesh.get_surface_count():
				(mi as MeshInstance3D).set_surface_override_material(i, null)
	if not Baixar.veiculo(kind, skin):
		return
	match kind:
		"aviao": apply_plane(model, skin)
		"heli": apply_heli(model, skin)
		"carro": apply_buggy(model, skin)
		"moto": apply_moto(model, skin)
		"planador": apply_glider(model, skin)
		"paraquedas": apply_chute(model, skin)

## moto: skins com shader próprio em arquivo (assets/vehicles/skins/moto_<id>.gdshader, base em
## moto_base.gdshaderinc): id -> texturas extras do shader (uniforme -> caminho). Pinta o corpo, a frente que vira
## (posição medida no eixo da direção, então a pintura acompanha o guidão) e as rodas.
const MOTO_SH := {"classica": {}, "chamas_azuis": {}, "neon_noturno": {}}

static func apply_moto(model: Node3D, skin: String) -> void:
	if not MOTO_SH.has(skin) or not Baixar.veiculo("moto", skin):
		return
	var sh: Shader = load("res://assets/vehicles/skins/moto_%s.gdshader" % skin)
	var extra: Dictionary = MOTO_SH[skin]
	var VP = load("res://scripts/veh_parts.gd")
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not (m.mesh.surface_get_material(0) is BaseMaterial3D):
			continue
		var base := m.mesh.surface_get_material(0) as BaseMaterial3D
		var path := m.mesh.resource_path
		var part := 0.0
		var xo := Vector3.ZERO
		if path == VP.MOTO_STEER:
			part = 1.0
			xo = VP.MOTO_STEER_P
		elif path == VP.MOTO_WF:
			part = 2.0
		elif path == VP.MOTO_WR:
			part = 3.0
		elif path != VP.MOTO_BODY:
			continue
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("base_tex", base.albedo_texture)
		sm.set_shader_parameter("orm_tex", base.roughness_texture)
		sm.set_shader_parameter("nmap", base.normal_texture)
		sm.set_shader_parameter("part", part)
		sm.set_shader_parameter("xo", xo)
		for u in extra:
			sm.set_shader_parameter(u, load(extra[u]))
		m.material_override = sm

## planador: a skin é uma textura inteira pintada texel por texel (tools/make_planador_rei_lobo.py), então só troca
## as texturas de cor e de aspereza/metal do material (mesmos canais da original: G aspereza, B metal). Custa o
## mesmo que a pintura original. Um material por skin e peça (corpo e hélice), dividido entre todos os planadores.
const GLIDER_TEX := "res://assets/vehicles/skins/planador_%s_cor.png"
const GLIDER_ORM := "res://assets/vehicles/skins/planador_%s_orm.png"
## lendárias com efeito animado: o alfa da textura de cor diz onde brilha (planador_fx.gdshader), skin -> cor da luz
const GLIDER_FX := {"arcanjo": Color(1.0, 0.78, 0.35)}
static var _glider_mats := {}

static func apply_glider(model: Node3D, skin: String) -> void:
	if skin == "" or not Baixar.veiculo("planador", skin) or not ResourceLoader.exists(GLIDER_TEX % skin):
		return
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not (m.mesh.surface_get_material(0) is StandardMaterial3D):
			continue
		var key := skin + ":" + m.mesh.resource_path
		if not _glider_mats.has(key) and GLIDER_FX.has(skin):
			var fx := ShaderMaterial.new()
			fx.shader = preload("res://assets/vehicles/skins/planador_fx.gdshader")
			fx.set_shader_parameter("cor", load(GLIDER_TEX % skin))
			fx.set_shader_parameter("orm", load(GLIDER_ORM % skin))
			fx.set_shader_parameter("nmap", (m.mesh.surface_get_material(0) as StandardMaterial3D).normal_texture)
			fx.set_shader_parameter("luz", GLIDER_FX[skin])
			_glider_mats[key] = fx
		if not _glider_mats.has(key):
			var sm := (m.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
			sm.albedo_texture = load(GLIDER_TEX % skin)
			var orm: Texture2D = load(GLIDER_ORM % skin)
			sm.roughness_texture = orm
			sm.metallic_texture = orm
			_glider_mats[key] = sm
		m.material_override = _glider_mats[key]

## paraquedas da vitrine/ícone (o modelo do .glb aberto): o mesmo tecido do jogo (canopy.gdshader) com a skin
static func apply_chute(model: Node3D, skin: String) -> void:
	if not CHUTE.has(skin) or not Baixar.veiculo("paraquedas", skin):
		return
	var tex: Texture2D = load("res://assets/vehicles/skins/chute_%s.png" % skin)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i)
			var sm := ShaderMaterial.new()
			sm.shader = preload("res://assets/vehicles/canopy.gdshader")
			if src is BaseMaterial3D:
				sm.set_shader_parameter("tex", (src as BaseMaterial3D).albedo_texture)
			sm.set_shader_parameter("lines", i > 0)
			sm.set_shader_parameter("skinned", tex != null)
			sm.set_shader_parameter("skin_tex", tex)
			var cc: Array = CHUTE.get(skin, [Color(0.85, 0.62, 0.2), Color(0.06, 0.05, 0.05), Color(0.4, 0.06, 0.06)])
			sm.set_shader_parameter("line_col", cc[0])
			sm.set_shader_parameter("under_mid", cc[1])
			sm.set_shader_parameter("under_edge", cc[2])
			sm.set_shader_parameter("fx", float(CHUTE_FX.get(skin, 0.0)))
			m.set_surface_override_material(i, sm)

## modelo do veículo para vitrine (inventário) e ícones: sem física, só a malha
static func showcase(kind: String) -> Node3D:
	var r := Node3D.new()
	match kind:
		"aviao": r.add_child((load("res://assets/vehicles/plane.glb") as PackedScene).instantiate())
		"heli": r.add_child((load("res://assets/vehicles/helicopter.glb") as PackedScene).instantiate())
		"carro": r.add_child((load("res://assets/vehicles/buggy.glb") as PackedScene).instantiate())
		"planador": r.add_child(load("res://scripts/veh_parts.gd").glider().body)
		"paraquedas": r.add_child((load("res://assets/vehicles/parachute.glb") as PackedScene).instantiate())
		"moto":
			var M: Dictionary = load("res://scripts/veh_parts.gd").moto()
			r.add_child(M.body)
			for w in M.wheels:
				(w.node as Node3D).position = w.c
				r.add_child(w.node)
	return r

## caixa do modelo no espaço da raiz r (r ainda pode estar fora da árvore)
static func bounds(r: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var tr := Transform3D()
		var n: Node = m
		while n != null and n != r:
			tr = (n as Node3D).transform * tr
			n = n.get_parent()
		var bb: AABB = tr * m.mesh.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	return box

static func set_equipped(kind: String, id: String) -> void:
	var E = Game.profile.get("veh_skins", {})
	var D: Dictionary = (E as Dictionary).duplicate() if E is Dictionary else {}
	D[kind] = id
	Game.profile["veh_skins"] = D
	Game.save()

const GRAF := "res://assets/vehicles/skins/buggy_grafite.png"
const SHADER := """
shader_type spatial;
uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform sampler2D graf : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 decal = vec4(-0.52, 0.51, 0.62, 0.88);   // z de trás, y de baixo, z da frente, y de cima (mesma proporção da imagem, 800 x 260)
varying vec3 P;
varying vec3 N;
void vertex() { P = VERTEX; N = NORMAL; }
void fragment() {
	vec3 t = texture(base_tex, UV).rgb;
	float l = dot(t, vec3(0.3, 0.59, 0.11));
	float zf = clamp((P.z + 1.95) / 3.9, 0.0, 1.0);
	vec3 front = vec3(0.78, 0.03, 0.10);
	vec3 mid = vec3(0.62, 0.02, 0.42);
	vec3 rear = vec3(0.30, 0.04, 0.70);
	vec3 paint = zf > 0.5 ? mix(mid, front, smoothstep(0.5, 0.9, zf)) : mix(rear, mid, smoothstep(0.1, 0.5, zf));
	float pm = smoothstep(0.09, 0.17, l) * (1.0 - smoothstep(0.75, 0.9, l));
	vec3 col = mix(t * 0.55, paint * (0.35 + l * 2.1), pm);
	float ax = abs(P.x);
	float st = (step(0.07, ax) - step(0.15, ax)) * smoothstep(0.55, 0.75, N.y);
	col = mix(col, vec3(1.0, 0.72, 0.16) * (0.55 + l * 1.1), st * pm);
	float side = N.x * sign(P.x);
	float len = decal.z - decal.x;
	float u = P.x > 0.0 ? (decal.z - P.z) / len : (P.z - decal.x) / len;
	float v = 1.0 - (P.y - decal.y) / (decal.w - decal.y);
	vec4 g = vec4(0.0);
	if (side > 0.2 && ax > 0.38 && u > 0.0 && u < 1.0 && v > 0.0 && v < 1.0) g = texture(graf, vec2(u, v));
	col = mix(col, g.rgb * (0.75 + l * 0.5), g.a);
	ALBEDO = col;
	METALLIC = mix(0.25, 0.75, pm * (1.0 - g.a));
	ROUGHNESS = mix(0.65, 0.3, pm);
	SPECULAR = 0.6;
}
"""

## avião "aurora": fuselagem em degradê (violeta no nariz, azul no meio, turquesa na cauda), barriga escura,
## asas com faixas neon nas pontas e friso dourado, leme em degradê magenta para dourado com faixas, e o
## grafite (boca de tubarão, faixas de tinta neon, estrelas) nas duas laterais. Posições em metros no espaço
## do modelo plane.glb: nariz em z -11,2, cauda em z 17,8, asa em x -19,8..19,9, leme de y 5,5 a 11,6.
const PLANE_GRAF := "res://assets/vehicles/skins/aviao_grafite.png"
const PLANE_FRONT := "res://assets/vehicles/skins/aviao_boca_frente.png"
const PLANE_DEFAULT := "aurora"
const PLANE_SHADER := """
shader_type spatial;
uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform sampler2D graf : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D graf_front : source_color, filter_linear_mipmap, repeat_disable;
uniform mat4 xf;
uniform float body = 1.0;
uniform float glass = 0.0;
varying vec3 P;
varying vec3 N;
void vertex() { P = (xf * vec4(VERTEX, 1.0)).xyz; N = normalize(mat3(xf) * NORMAL); }
void fragment() {
	// detalhe da textura original bem borrado (some com letras e insígnias, ficam só as manchas)
	float l = dot(textureLod(base_tex, UV, 4.0).rgb, vec3(0.3, 0.59, 0.11));
	float sh = 0.82 + (l - 0.4) * 0.6;
	float zf = clamp((P.z + 11.2) / 29.0, 0.0, 1.0);
	vec3 c_nose = vec3(0.34, 0.05, 0.62);
	vec3 c_mid = vec3(0.04, 0.10, 0.48);
	vec3 c_tail = vec3(0.0, 0.48, 0.58);
	vec3 paint = zf < 0.45 ? mix(c_nose, c_mid, smoothstep(0.0, 0.45, zf)) : mix(c_mid, c_tail, smoothstep(0.45, 1.0, zf));
	float fus0 = body > 0.5 || glass > 0.5 || (abs(P.x) < 3.2 && P.y < 2.8) ? 1.0 : 0.0;
	paint = mix(paint, vec3(0.03, 0.03, 0.07), smoothstep(-0.1, -0.6, N.y) * fus0);
	float ax = abs(P.x);
	float gold = 0.0;
	// carenagens do trem de pouso (peças de asa coladas na fuselagem, embaixo) seguem a pintura da fuselagem
	float fus = body > 0.5 || glass > 0.5 || (ax < 3.2 && P.y < 2.8) ? 1.0 : 0.0;
	if (fus < 0.5) {
		// asa: degradê até a ponta, faixas neon em V perto da ponta e friso dourado na borda da frente
		float wf = clamp((ax - 2.5) / 12.0, 0.0, 1.0);
		paint = mix(vec3(0.0, 0.38, 0.52), vec3(0.42, 0.05, 0.66), smoothstep(0.0, 1.0, wf));
		// friso magenta na borda de trás da asa
		if (P.y > 1.5 && P.y < 5.0 && ax > 3.4 && P.z > 2.6 && P.z < 3.3) paint = vec3(1.0, 0.16, 0.74);
		float k = ax - 14.0 + (P.z + 3.0) * 0.45;
		if (ax > 13.0 && P.y > 1.5 && P.y < 5.0) {
			float band = fract(k / 1.6);
			if (band < 0.34) paint = vec3(0.0, 0.88, 1.0);
			else if (band > 0.5 && band < 0.84) paint = vec3(1.0, 0.16, 0.74);
		}
		if (ax > 3.5 && P.z < -2.6 && P.z > -4.6 && P.y > 1.5 && P.y < 5.0 && N.z < -0.3) gold = 1.0;
		// leme e estabilizadores
		if (P.z > 12.0 && P.y > 3.8) {
			float hf = clamp((P.y - 5.0) / 6.6, 0.0, 1.0);
			paint = mix(vec3(0.55, 0.04, 0.62), vec3(1.0, 0.2, 0.55), smoothstep(0.0, 0.5, hf));
			paint = mix(paint, vec3(1.0, 0.72, 0.12), smoothstep(0.5, 1.0, hf));
			float st = fract((P.y + P.z * 0.6) / 1.4);
			if (P.y > 5.4 && st < 0.12) paint = vec3(0.02);
			if (P.y < 5.4 && ax > 1.0) {
				float sb = fract((ax + P.z * 0.5) / 1.8);
				paint = sb < 0.4 ? vec3(0.0, 0.88, 1.0) : vec3(0.30, 0.05, 0.62);
			}
		}
	}
	// céu estrelado pintado por cima (pontinhos neon espalhados)
	vec2 cell = floor(vec2(P.x + P.y * 0.7, P.z) / 0.55);
	float h = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 f = fract(vec2(P.x + P.y * 0.7, P.z) / 0.55) - 0.5;
	float dotm = (h > 0.93 && length(f) < 0.05 + (h - 0.93) * 2.5) ? 1.0 : 0.0;
	vec3 dc = h > 0.98 ? vec3(1.0, 0.8, 0.2) : (h > 0.955 ? vec3(0.0, 0.9, 1.0) : vec3(1.0, 0.3, 0.8));
	paint = mix(paint, dc, dotm * (1.0 - smoothstep(-0.1, -0.5, N.y)));
	vec3 col = mix(paint * sh, vec3(1.0, 0.75, 0.2) * sh, gold);
	vec4 g = vec4(0.0);
	// lateral (projeção de lado) e bico (projeção de frente: a boca fecha de um lado ao outro)
	float ws = smoothstep(0.25, 0.5, abs(N.x));
	float wf = smoothstep(0.15, 0.45, -N.z) * (1.0 - step(-8.8, P.z));
	if (fus > 0.5 && P.y < 4.7) {
		if (ws >= wf && abs(N.x) > 0.3) {
			float u = (17.6 - P.z) / 28.8;
			float v = (6.0 - P.y) / 5.8;
			if (u > 0.0 && u < 1.0 && v > 0.0 && v < 1.0) g = texture(graf, vec2(u, v));
		} else if (wf > 0.0) {
			vec2 fu = vec2((2.2 - P.x) / 4.4, (2.8 - P.y) / 2.6);
			if (fu.x > 0.0 && fu.x < 1.0 && fu.y > 0.0 && fu.y < 1.0) g = texture(graf_front, fu);
		}
	}
	col = mix(col, g.rgb * (0.85 + (l - 0.4) * 0.3), g.a);
	// vidros: as duas janelinhas de baixo do bico (dentro da boca) viram pintura; o resto é vidro escuro
	float is_glass = glass * (P.y < 2.5 && P.z < -9.5 ? 0.0 : 1.0);
	ALBEDO = mix(col, vec3(0.03, 0.05, 0.08), is_glass);
	METALLIC = mix(mix(0.55, 0.15, g.a), 0.9, is_glass);
	ROUGHNESS = mix(mix(0.32, 0.5, g.a), 0.08, is_glass);
	SPECULAR = 0.6;
}
"""

static var _mats := {}
static var _plane_sh: Shader

## skins do avião com shader próprio em arquivo (assets/vehicles/skins/aviao_<id>.gdshader, base em
## aviao_base.gdshaderinc): id -> texturas extras do shader (uniforme -> caminho)
const PLANE_SH := {"retro": {},
	"grafite_voador": {"lado": "res://assets/vehicles/skins/aviao_grafite_voador_lado.png", "asa": "res://assets/vehicles/skins/aviao_grafite_voador_asa.png"},
	"tormenta": {"raios_lado": "res://assets/vehicles/skins/aviao_tormenta_lado.png", "raios_asa": "res://assets/vehicles/skins/aviao_tormenta_asa.png",
		"raios_topo": "res://assets/vehicles/skins/aviao_tormenta_topo.png", "nuvem": "res://assets/vehicles/skins/aviao_tormenta_nuvem.png"}}

## material da carroceria do buggy com a skin (base = material original, para reaproveitar a textura)
static func buggy_mat(base: Material, skin := "inferno") -> Material:
	if _mats.has(skin):
		return _mats[skin]
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	sm.shader = sh
	if base is BaseMaterial3D:
		sm.set_shader_parameter("base_tex", (base as BaseMaterial3D).albedo_texture)
	sm.set_shader_parameter("graf", load(GRAF))
	_mats[skin] = sm
	return sm

## carro: skins com shader próprio em arquivo (assets/vehicles/skins/carro_<id>.gdshader, base em
## carro_base.gdshaderinc): id -> texturas extras do shader (uniforme -> caminho). Pinta a lataria e as rodas.
const CAR_SH := {"tangerina": {}, "fliperama": {"estampa": "res://assets/vehicles/skins/carro_fliperama.png"}, "miragem": {}}
static var _car_mats := {}

## rodas do buggy: no modelo inteiro (vitrine, lobby) são os filhos "roda_*"; no veículo da partida ficam fora do
## modelo (nas VehicleWheel3D) e veh_parts.buggy() guarda os nós delas na meta "skin_rodas"
static func _buggy_rodas(model: Node) -> Array:
	var r := []
	for n in model.find_children("roda_*", "MeshInstance3D", true, false):
		r.append(n)
	for w in model.get_meta("skin_rodas", []):
		if is_instance_valid(w):
			for n in (w as Node).find_children("*", "MeshInstance3D", true, false):
				r.append(n)
	return r

## aplica a skin no modelo do buggy (nó com o filho "corpo")
static func apply_buggy(model: Node, skin := "inferno") -> void:
	var rodas := _buggy_rodas(model)
	for m in rodas:
		(m as MeshInstance3D).material_override = null
	var c: MeshInstance3D = model.find_child("corpo", true, false) as MeshInstance3D
	if c == null or c.mesh == null:
		return
	if not Baixar.veiculo("carro", skin):
		c.material_override = null
		return
	if skin == "inferno":
		c.material_override = buggy_mat(c.mesh.surface_get_material(0), skin)
		return
	if not CAR_SH.has(skin):
		return
	for m in [c] + rodas:
		var mi := m as MeshInstance3D
		if mi.mesh == null or not (mi.mesh.surface_get_material(0) is BaseMaterial3D):
			continue
		var part := 0.0 if mi == c else 1.0
		var key := "%s:%d" % [skin, int(part)]
		if not _car_mats.has(key):
			var base := mi.mesh.surface_get_material(0) as BaseMaterial3D
			var sm := ShaderMaterial.new()
			sm.shader = load("res://assets/vehicles/skins/carro_%s.gdshader" % skin)
			sm.set_shader_parameter("base_tex", base.albedo_texture)
			sm.set_shader_parameter("orm_tex", base.roughness_texture)
			sm.set_shader_parameter("nmap", base.normal_texture)
			sm.set_shader_parameter("part", part)
			var extra: Dictionary = CAR_SH[skin]
			for u in extra:
				sm.set_shader_parameter(u, load(extra[u]))
			_car_mats[key] = sm
		mi.material_override = _car_mats[key]

## aplica a skin no avião (raiz do plane.glb instanciado), antes das hélices ganharem pivô. Cada peça do
## modelo tem escala própria; o material recebe a transformação da peça até a raiz para pintar em metros.
static func apply_plane(model: Node3D, skin := PLANE_DEFAULT) -> void:
	if not Baixar.veiculo("aviao", skin):
		return
	var sh: Shader
	var extra := {}
	if skin == "aurora":
		if _plane_sh == null:
			_plane_sh = Shader.new()
			_plane_sh.code = PLANE_SHADER
		sh = _plane_sh
		extra = {"graf": PLANE_GRAF, "graf_front": PLANE_FRONT}
	elif PLANE_SH.has(skin):
		sh = load("res://assets/vehicles/skins/aviao_%s.gdshader" % skin)
		extra = PLANE_SH[skin]
	else:
		return
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var base := m.mesh.surface_get_material(0)
		var nm := base.resource_name if base else ""
		if nm == "Interior":
			continue
		var tr := Transform3D()
		var n: Node = m
		while n != null and n != model:
			tr = (n as Node3D).transform * tr
			n = n.get_parent()
		var sm := ShaderMaterial.new()
		sm.shader = sh
		if base is BaseMaterial3D:
			sm.set_shader_parameter("base_tex", (base as BaseMaterial3D).albedo_texture)
		for u in extra:
			sm.set_shader_parameter(u, load(extra[u]))
		sm.set_shader_parameter("glass", 1.0 if nm == "Glass" else 0.0)
		sm.set_shader_parameter("xf", Projection(tr))
		sm.set_shader_parameter("body", 1.0 if nm == "Main" else 0.0)
		# as 4 hélices (Wings_001 a Wings_004): pintadas em volta do próprio centro
		var pn := String(m.name)
		if pn.begins_with("Wings_00") and pn.substr(8, 1) in ["1", "2", "3", "4"]:
			sm.set_shader_parameter("prop", 1.0)
			sm.set_shader_parameter("prop_c", (tr * m.mesh.get_aabb()).get_center())
		m.material_override = sm

## helicóptero "soberano" (Soberano do Caos): preto brilhante com rajadas vermelhas e brancas em ângulo, a
## caveira com coroa nas duas laterais (atrás das portas, embaixo do motor), coroa no leme, nariz com presas
## vermelhas, aro do rotor de cauda vermelho, esquis com faixas e pás com as pontas vermelha e branca.
## O helicóptero é uma malha só com atlas de fotogrametria: pinta pela posição em metros (nariz em +Z, z -7..7,
## esquis no y 0); vidros são achados pela cor da textura (azulados e escuros) e ficam como estão.
const HELI_DEFAULT := "soberano"
const HELI_SKULL := "res://assets/vehicles/skins/heli_caveira.png"
const HELI_FIN := "res://assets/vehicles/skins/heli_coroa.png"
const HELI_MURAL := "res://assets/vehicles/skins/heli_rajadas.png"
const HELI_SHADER := """
shader_type spatial;
uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform sampler2D skull_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D fin_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D mural : source_color, filter_linear_mipmap, repeat_disable;
uniform float part = 0.0;     // 0 corpo, 1 rotor principal, 2 rotor de cauda
uniform vec4 skull = vec4(0.72, 1.98, 1.6, 1.8);   // centro z, centro y, largura, altura (m)
uniform vec4 fin = vec4(-5.98, 3.46, 0.66, 0.495);
uniform vec3 fan = vec3(-5.74, 2.15, 0.0);
varying vec3 P;
varying vec3 N;
void vertex() { P = VERTEX; N = NORMAL; }
vec4 decal(sampler2D tx, vec4 b, float s) {
	float u = (s > 0.0 ? (b.x + b.z * 0.5 - P.z) : (P.z - b.x + b.z * 0.5)) / b.z;
	float v = (b.y + b.w * 0.5 - P.y) / b.w;
	if (u < 0.0 || u > 1.0 || v < 0.0 || v > 1.0) return vec4(0.0);
	return texture(tx, vec2(u, v));
}
void fragment() {
	vec3 t = texture(base_tex, UV).rgb;
	float l = dot(t, vec3(0.3, 0.59, 0.11));
	vec3 RED = vec3(0.78, 0.02, 0.04);
	float ax = abs(P.x);
	float met = 0.55;
	float rou = 0.32;
	vec3 col = vec3(0.025, 0.025, 0.03) + t * 0.22;      // preto brilhante (detalhes da textura por baixo)
	if (part > 1.5) {
		// rotor de cauda: pás pretas com a borda vermelha
		float r = length(P.yz - fan.xy * vec2(0.0, 0.0) - vec2(2.15, -5.74));
		col = mix(col, RED * (0.6 + l * 1.4), smoothstep(0.36, 0.40, r));
	} else if (part > 0.5) {
		// rotor principal: pás pretas, ponta vermelha com faixa branca
		float r = length(P.xz - vec2(0.0, 1.724));
		col = mix(col, RED * (0.7 + l), step(5.35, r));
		col = mix(col, vec3(0.92) * (0.6 + l * 0.6), step(4.85, r) * (1.0 - step(5.15, r)));
	} else {
		float gl = smoothstep(0.02, 0.06, t.b - t.r);       // vidro (azulado na textura): fica como está
		float sx = sign(P.x);
		float side = smoothstep(0.3, 0.5, abs(N.x));
		// rajadas nas laterais
		vec2 mu = vec2((7.2 - P.z) / 14.4, (4.3 - P.y) / 4.3);
		vec4 m = texture(mural, mu) * side;
		// e em cima (as mesmas, deitadas)
		float top = smoothstep(0.45, 0.7, N.y) * (1.0 - side);
		vec4 mt = texture(mural, vec2(mu.x, 0.35 + P.x * 0.22)) * top;
		m = m.a > mt.a ? m : mt;
		col = mix(col, m.rgb * (0.62 + l * 1.3), m.a);
		// nariz: presas vermelhas em V
		float fr = smoothstep(0.35, 0.6, N.z) * step(4.9, P.z);
		float y0 = 0.86 + 0.62 * ax;
		float vs = (1.0 - smoothstep(0.05, 0.075, abs(P.y - y0))) * step(0.07, ax);
		float vw = (1.0 - smoothstep(0.018, 0.03, abs(P.y - y0 - 0.17))) * step(0.12, ax);
		col = mix(col, RED * (0.7 + l * 1.2), vs * fr);
		col = mix(col, vec3(0.95) * (0.6 + l * 0.6), vw * fr);
		// aro do rotor de cauda (duto) vermelho
		float rr = length(vec2(P.z - fan.x, P.y - fan.y));
		float ring = step(P.z, -5.0) * (smoothstep(0.5, 0.53, rr) - smoothstep(0.66, 0.69, rr));
		col = mix(col, RED * (0.7 + l * 1.2), ring);
		// esquis: faixas vermelhas
		float sk = step(P.y, 0.26) * step(1.15, ax) * step(fract(P.z * 0.8), 0.3);
		col = mix(col, RED * (0.7 + l * 1.2), sk);
		// caveira com coroa (laterais) e coroa no leme
		vec4 d = decal(skull_tex, skull, sx) * side;
		col = mix(col, d.rgb * (0.7 + l * 0.8), d.a);
		vec4 c = decal(fin_tex, fin, sx) * side * step(P.z, -5.2);
		col = mix(col, c.rgb * (0.7 + l * 0.8), c.a);
		met = mix(met, 0.15, max(d.a, c.a));
		rou = mix(rou, 0.5, max(d.a, c.a));
		col = mix(col, t, gl);
		met = mix(met, 0.3, gl);
		rou = mix(rou, 0.15, gl);
	}
	ALBEDO = col;
	METALLIC = met;
	ROUGHNESS = rou;
	SPECULAR = 0.6;
}
"""
static var _heli_sh: Shader

## skins do helicóptero com shader próprio em arquivo (assets/vehicles/skins/heli_<id>.gdshader, base em
## heli_base.gdshaderinc): id -> texturas extras do shader (uniforme -> caminho)
const HELI_SH := {"cobalto": {}, "pop_art": {"lado": "res://assets/vehicles/skins/heli_pop_lado.png"}, "holograma": {}}

## aplica a skin no helicóptero (raiz do helicopter.glb instanciado; vale antes ou depois dos pivôs dos rotores)
static func apply_heli(model: Node3D, skin := HELI_DEFAULT) -> void:
	if not Baixar.veiculo("heli", skin):
		return
	var sh: Shader
	var extra := {}
	if skin == "soberano":
		if _heli_sh == null:
			_heli_sh = Shader.new()
			_heli_sh.code = HELI_SHADER
		sh = _heli_sh
		extra = {"skull_tex": HELI_SKULL, "fin_tex": HELI_FIN, "mural": HELI_MURAL}
	elif HELI_SH.has(skin):
		sh = load("res://assets/vehicles/skins/heli_%s.gdshader" % skin)
		extra = HELI_SH[skin]
	else:
		return
	for nm in [["corpo", 0.0], ["main_rotor", 1.0], ["back_fan", 2.0]]:
		var m := model.find_child(nm[0], true, false) as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		var base := m.mesh.surface_get_material(0)
		var sm := ShaderMaterial.new()
		sm.shader = sh
		if base is BaseMaterial3D:
			sm.set_shader_parameter("base_tex", (base as BaseMaterial3D).albedo_texture)
		for u in extra:
			sm.set_shader_parameter(u, load(extra[u]))
		sm.set_shader_parameter("part", nm[1])
		m.material_override = sm

## ---------------- tela de carregamento (keep.gd e aquecer.gd) ----------------
## A skin do veículo que o jogador usa era lida (shader e texturas) e o shader montado na primeira vez que ele entrava
## no veículo, no meio da partida. Agora os arquivos vão com a tela de carregamento (keep.gd) e os materiais são
## desenhados atrás da capa (aquecer.gd). O avião da partida já é montado no carregamento (main.gd) e o planador e o
## paraquedas já iam inteiros no keep.gd (só os materiais deles entram aqui).
const _ARQ_PARTIDA := ["heli", "moto", "carro"]
const _MAT_PARTIDA := ["heli", "moto", "carro", "planador"]

## arquivos (shader e texturas) das skins equipadas de helicóptero, moto e carro
static func arquivos_equipados() -> PackedStringArray:
	var out := PackedStringArray()
	for k in _ARQ_PARTIDA:
		var s := equipped(k)
		if s == "" or not Baixar.veiculo(k, s):
			continue
		var extra := {}
		match k:
			"heli":
				if s == HELI_DEFAULT:
					extra = {"skull_tex": HELI_SKULL, "fin_tex": HELI_FIN, "mural": HELI_MURAL}
				elif HELI_SH.has(s):
					out.append("res://assets/vehicles/skins/heli_%s.gdshader" % s)
					extra = HELI_SH[s]
			"moto":
				if MOTO_SH.has(s):
					out.append("res://assets/vehicles/skins/moto_%s.gdshader" % s)
					extra = MOTO_SH[s]
			"carro":
				if s == "inferno":
					extra = {"graf": GRAF}
				elif CAR_SH.has(s):
					out.append("res://assets/vehicles/skins/carro_%s.gdshader" % s)
					extra = CAR_SH[s]
		for u in extra:
			out.append(String(extra[u]))
	return out

## materiais das skins equipadas: montados num modelo de vitrine fora da cena, pelo mesmo caminho de quando o jogador
## entra no veículo (carro e planador guardam o material e a partida usa o mesmo; helicóptero e moto usam o mesmo
## shader, que o keep.gd segura até o fim da partida)
static func aquecer_mats() -> Array:
	var out: Array = []
	for k in _MAT_PARTIDA:
		var s := equipped(k)
		if s == "" or not Baixar.veiculo(k, s):
			continue
		var md := showcase(k)
		apply(k, md, s)
		for mi in md.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.material_override:
				out.append(m.material_override)
		md.free()
	return out
