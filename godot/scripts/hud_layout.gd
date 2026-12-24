## Lugar e visibilidade das peças do HUD da partida (Configurações > Controles > Editar HUD).
## Cada peça fica presa num canto (ou no meio) da tela: ax/ay = 0 esquerda/topo, 0,5 meio, 1 direita/baixo, e x/y
## é a distância desse ponto até o canto de cima à esquerda da peça (pixels da tela de 720 de altura).
## O que o jogador mexeu fica em Game.settings["hud"][chave] = {"ax", "ay", "x", "y"} (lugar), "a" (visibilidade
## de 0 a 1) e "s" (tamanho: 1 = normal, de S_MIN a S_MAX; a peça cresce e diminui em volta do meio dela, então o
## lugar salvo continua sendo o canto da peça no tamanho normal); sem nada salvo vale o padrão daqui (o mesmo que o
## hud.gd, hud_combat.gd, hud_drive.gd e minimap.gd montam). O editor desenha as peças na ordem daqui (a última
## fica por cima).
extends RefCounted

## tamanho da peça no Editar HUD (50% a 200%)
const S_MIN := 0.5
const S_MAX := 2.0

## páginas do editor: a pé, veículos de chão (buggy, moto, ultraleve) e helicóptero
const PAGES := [["pe", "A PÉ"], ["veh", "VEÍCULO"], ["heli", "HELICÓPTERO"]]
## o que aparece apagado nas páginas dos veículos (não mexe ali): o que fica na tela dirigindo
const REFS := {"veh": ["map", "settings", "exit", "voz"], "heli": ["map", "settings", "exit", "voz"]}

## chave: [nome, páginas, ax, ay, x, y, largura, altura, desenho]
## desenho: "svg:nome" (botão escuro com o ícone de assets/icons/hud: redondo, ou de cantos redondos quando a
## largura e a altura são diferentes, como os pedais), "map", "slots" (as três armas), "sel:item" (cura/granada com a setinha), "loot", "dash" (o
## painel do veículo: velocidade, combustível e lataria) ou "voz" (os botões MICROFONE e SOM das partidas online)
const ITEMS := {
	"loot": ["Itens do chão", "pe", 1.0, 0.5, -643.0, -230.0, 268.0, 290.0, "loot"],
	"map": ["Mapa", "pe", 1.0, 0.0, -226.0, 12.0, 210.0, 210.0, "map"],
	"slots": ["Armas", "pe", 0.5, 1.0, -213.0, -96.0, 426.0, 64.0, "slots"],
	"heal": ["Curas", "pe", 0.5, 1.0, -293.0, -128.0, 72.0, 96.0, "sel:socorros"],
	"throw": ["Granadas", "pe", 0.5, 1.0, 221.0, -128.0, 72.0, 96.0, "sel:granada"],
	"bag": ["Mochila", "pe", 0.5, 1.0, -363.0, -94.0, 60.0, 60.0, "svg:bag"],
	"swap": ["Trocar arma", "pe", 0.5, 1.0, -32.0, -172.0, 64.0, 64.0, "svg:weapon_swap"],
	"settings": ["Configurações", "pe", 1.0, 0.0, -288.0, 14.0, 52.0, 52.0, "svg:settings"],
	"exit": ["Sair", "pe", 1.0, 0.0, -350.0, 14.0, 52.0, 52.0, "svg:exit"],
	"voz": ["Voz (microfone e som)", "pe", 1.0, 0.0, -486.0, 14.0, 122.0, 72.0, "voz"],
	"ping": ["Marcar", "pe", 1.0, 0.0, -290.0, 78.0, 64.0, 64.0, "svg:pin"],
	"eagle": ["Águia", "pe", 1.0, 0.0, -290.0, 152.0, 64.0, 64.0, "svg:eagle"],
	"pager": ["Pager", "pe", 1.0, 0.0, -290.0, 226.0, 64.0, 64.0, "svg:pager"],
	"cart": ["Loja", "pe", 1.0, 0.5, -365.0, -288.0, 64.0, 64.0, "svg:cart"],
	"eye": ["Olhadinha", "pe", 1.0, 0.0, -120.0, 300.0, 74.0, 74.0, "svg:eye"],
	"door": ["Porta", "pe", 1.0, 0.5, -365.0, -67.0, 64.0, 64.0, "svg:door_open"],
	"revive": ["Reanimar", "pe", 1.0, 0.5, -366.0, 4.0, 66.0, 66.0, "svg:revive"],
	"levantar": ["Levantar (adrenalina)", "pe", 1.0, 1.0, -128.0, -258.0, 90.0, 90.0, "svg:levantar"],
	"portal": ["Portal e Arsenal", "pe", 1.0, 0.5, -610.0, -310.0, 74.0, 74.0, "svg:portal"],
	"car": ["Entrar no veículo", "pe", 1.0, 0.5, -369.0, -217.0, 72.0, 72.0, "svg:car"],
	"seat_in": ["Entrar como passageiro", "pe", 1.0, 0.5, -365.0, -138.0, 64.0, 64.0, "svg:seat"],
	"fuel": ["Abastecer (galão)", "pe", 1.0, 0.5, -450.0, -310.0, 74.0, 74.0, "svg:fuel"],
	"pneu": ["Trocar pneu", "pe", 1.0, 0.5, -530.0, -310.0, 74.0, 74.0, "svg:pneu"],
	"fire2": ["Atirar (esquerda)", "pe", 0.0, 1.0, 336.0, -470.0, 84.0, 84.0, "svg:fire2"],
	"emote": ["Emotes", "pe", 0.0, 1.0, 348.0, -552.0, 60.0, 60.0, "svg:emote"],
	"lean_l": ["Inclinar à esquerda", "pe", 0.0, 0.5, 40.0, -124.0, 70.0, 70.0, "svg:lean_left"],
	"lean_r": ["Inclinar à direita", "pe", 0.0, 0.5, 128.0, -124.0, 70.0, 70.0, "svg:lean_right"],
	"run": ["Correr", "pe", 0.0, 1.0, 40.0, -318.0, 84.0, 84.0, "svg:run"],
	"prone": ["Deitar", "pe", 1.0, 1.0, -236.0, -214.0, 82.0, 82.0, "svg:prone"],
	"crouch": ["Agachar", "pe", 1.0, 1.0, -262.0, -112.0, 82.0, 82.0, "svg:crouch"],
	"jump": ["Pular", "pe", 1.0, 1.0, -146.0, -160.0, 108.0, 108.0, "svg:jump"],
	"reload": ["Recarregar", "pe", 1.0, 1.0, -373.0, -283.0, 66.0, 66.0, "svg:reload"],
	"aim": ["Mirar", "pe", 1.0, 1.0, -118.0, -338.0, 76.0, 76.0, "svg:aim"],
	"fire": ["Atirar", "pe", 1.0, 1.0, -268.0, -388.0, 116.0, 116.0, "svg:fire"],
	"veh_seat": ["Trocar de banco", "veh heli", 1.0, 0.0, -306.0, 162.0, 74.0, 74.0, "svg:swap"],
	"veh_out": ["Sair do veículo", "veh heli", 1.0, 0.0, -306.0, 78.0, 74.0, 74.0, "svg:veh_exit"],
	"veh_fuel": ["Abastecer parado (galão)", "veh heli", 0.0, 1.0, 362.0, -317.0, 74.0, 74.0, "svg:fuel"],
	"veh_dash": ["Painel do veículo", "veh heli", 0.0, 1.0, 48.0, -318.0, 300.0, 76.0, "dash"],
	"left": ["Virar à esquerda", "veh", 0.0, 1.0, 48.0, -215.0, 118.0, 118.0, "svg:left"],
	"right": ["Virar à direita", "veh", 0.0, 1.0, 196.0, -215.0, 118.0, 118.0, "svg:right"],
	"rev": ["Ré", "veh", 1.0, 1.0, -330.0, -180.0, 150.0, 100.0, "svg:reverse"],
	"brake": ["Freio", "veh", 1.0, 1.0, -300.0, -330.0, 104.0, 104.0, "svg:brake"],
	"gas": ["Acelerar", "veh", 1.0, 1.0, -150.0, -250.0, 100.0, 150.0, "svg:gas"],
	"wheelie": ["Empinar (moto)", "veh", 1.0, 1.0, -145.0, -342.0, 86.0, 86.0, "svg:wheelie"],
	"up": ["Subir", "heli", 1.0, 1.0, -160.0, -330.0, 112.0, 112.0, "svg:up"],
	"down": ["Descer", "heli", 1.0, 1.0, -160.0, -190.0, 112.0, 112.0, "svg:down"],
}

## cópia do que está salvo (o editor mexe nela e só grava no SALVAR)
static func saved_copy() -> Dictionary:
	var L = Game.settings.get("hud", {})
	return (L as Dictionary).duplicate(true) if L is Dictionary else {}

static func entry(key: String, L: Dictionary) -> Dictionary:
	var e = L.get(key)
	return e if e is Dictionary else {}

## visibilidade da peça (1 = normal, 0 = invisível; o toque continua valendo)
static func alpha(key: String, L: Dictionary) -> float:
	return clampf(float(entry(key, L).get("a", 1.0)), 0.0, 1.0)

## tamanho da peça (1 = normal)
static func scale_of(key: String, L: Dictionary) -> float:
	return clampf(float(entry(key, L).get("s", 1.0)), S_MIN, S_MAX)

static func on_page(key: String, page: String) -> bool:
	return page in String(ITEMS[key][1]).split(" ")

static func size_of(key: String) -> Vector2:
	var it: Array = ITEMS[key]
	return Vector2(float(it[6]), float(it[7]))

## canto de cima à esquerda da peça no padrão (na tela de tamanho vs)
static func def_pos(key: String, vs: Vector2) -> Vector2:
	var it: Array = ITEMS[key]
	return Vector2(float(it[2]) * vs.x + float(it[4]), float(it[3]) * vs.y + float(it[5]))

## onde a peça fica na tela (o lugar salvo ou o padrão)
static func rect(key: String, vs: Vector2, L: Dictionary) -> Rect2:
	var e := entry(key, L)
	var p := def_pos(key, vs)
	if e.has("x"):
		p = Vector2(float(e.ax) * vs.x + float(e.x), float(e.ay) * vs.y + float(e.y))
	return Rect2(p, size_of(key))

## guarda o lugar novo: a peça fica presa no canto, na beirada ou no meio da tela mais perto do centro dela
## (em telas mais largas ou mais altas ela continua à mesma distância daquela beirada)
static func put(key: String, vs: Vector2, top_left: Vector2, L: Dictionary) -> void:
	var c := top_left + size_of(key) * 0.5
	var ax := 0.0 if c.x < vs.x / 3.0 else (1.0 if c.x > vs.x * 2.0 / 3.0 else 0.5)
	var ay := 0.0 if c.y < vs.y / 3.0 else (1.0 if c.y > vs.y * 2.0 / 3.0 else 0.5)
	var e := entry(key, L).duplicate()
	e["ax"] = ax
	e["ay"] = ay
	e["x"] = roundf(top_left.x - ax * vs.x)
	e["y"] = roundf(top_left.y - ay * vs.y)
	L[key] = e

## onde a peça aparece com o tamanho escolhido (cresce/diminui em volta do meio do rect)
static func vis_rect(key: String, vs: Vector2, L: Dictionary) -> Rect2:
	var r := rect(key, vs, L)
	var s := scale_of(key, L)
	return Rect2(r.get_center() - r.size * s * 0.5, r.size * s)

static func set_scale(key: String, sc: float, L: Dictionary) -> void:
	var e := entry(key, L).duplicate()
	sc = snappedf(clampf(sc, S_MIN, S_MAX), 0.01)
	if absf(sc - 1.0) < 0.001:
		e.erase("s")
	else:
		e["s"] = sc
	if e.is_empty():
		L.erase(key)
	else:
		L[key] = e

static func set_alpha(key: String, a: float, L: Dictionary) -> void:
	var e := entry(key, L).duplicate()
	if a >= 0.999:
		e.erase("a")
	else:
		e["a"] = snappedf(clampf(a, 0.0, 1.0), 0.01)
	if e.is_empty():
		L.erase(key)
	else:
		L[key] = e

## o que vai para o save: só as peças que saíram do padrão
static func clean(L: Dictionary) -> Dictionary:
	var out := {}
	for k in L:
		if not ITEMS.has(k):
			continue
		var e := entry(String(k), L)
		var o := {}
		if e.has("x") and e.has("y") and e.has("ax") and e.has("ay"):
			for f in ["ax", "ay", "x", "y"]:
				o[f] = float(e[f])
		if e.has("a") and float(e.a) < 0.999:
			o["a"] = float(e.a)
		if e.has("s") and absf(float(e.s) - 1.0) > 0.001:
			o["s"] = clampf(float(e.s), S_MIN, S_MAX)
		if not o.is_empty():
			out[k] = o
	return out
