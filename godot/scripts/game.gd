## Estado global do jogo: perfil do jogador, escolhas do lobby, configurações e troca de telas.
## Tudo fica salvo no celular (user://perfil.json).
##
## É uma classe (não um "autoload"): só é carregada DEPOIS que a tela de abertura instala a atualização
## baixada — assim a atualização também consegue trocar este arquivo.
## Regras para as atualizações sem reinstalar (o APK base não muda):
##  - não criar "class_name" novo (use: const X = preload("res://scripts/x.gd"));
##  - não mudar o project.godot (autoload, cena inicial, configurações) — isso exige um APK base novo.
class_name Game
extends RefCounted

const SAVE0 := "user://perfil.json"
static var SAVE := SAVE0     # teste no computador: --perfil=nome usa outro arquivo (dois jogadores na mesma máquina)
static var profile := {
	"name": "Jogador", "id": "", "level": 1, "xp": 0, "coins": 25, "pass_level": 1, "pass_xp": 0,
	"rank_pts": 0, "gift_day": "", "wins": 0, "kills": 0, "matches": 0, "outfit": {"shirt": ""}, "pic": 0,
}
static var sel := {"tab": "br", "map": "Ilha Zona Morta", "team": "squad", "ranked": true, "fill": true}
static var settings := {"quality": -1, "sens": 70, "sens_rd": 60, "sens_2x": 55, "sens_8x": 40, "sens_eye": 80, "show_fps": true, "fps60": true, "music": 70, "master": 100, "fire_aux": 1, "fire_mode": 0, "run_mode": 1, "crouch_mode": 0, "swap_btn": 1, "interact_mode": 0, "btn_alpha": 0, "auto_pick_on": true, "auto_gear": true, "auto_pick": {}}
static var version := {"build": 0, "name": "?"}
static var music   # tocador de música (scripts/music.gd), vivo entre as telas
static var carry := {}    # treino: o que o jogador leva de um lugar para o outro (armas, munição, itens)

static var font_title: FontVariation
static var font_body: Font
static var _started := false

## chamado uma vez, logo depois da atualização (tela Start)
static func init() -> void:
	_hook_skins()
	if _started:
		return
	_started = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perfil="):
			SAVE = "user://perfil_" + a.substr(9) + ".json"
	_load()
	var anton: FontFile = load("res://assets/fonts/Anton-Regular.ttf")
	font_title = FontVariation.new()
	font_title.base_font = anton
	font_title.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.22, 1), Vector2.ZERO)   # itálico
	font_body = load("res://assets/fonts/Roboto.ttf")
	var th := Theme.new()
	th.default_font = font_body
	th.default_font_size = 18
	tree().root.theme = th
	apply_fps()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(settings.get("master", 100)) / 100.0)))
	var v = JSON.parse_string(FileAccess.get_file_as_string("res://version.json"))
	if v is Dictionary:
		version = v
	# marcador de FPS e ferramentas de teste (ficam por cima de todas as telas)
	var ov: Node = load("res://scripts/overlay.gd").new()
	ov.name = "Overlay"
	tree().root.add_child.call_deferred(ov)
	var nw: Node = load("res://scripts/net_watch.gd").new()
	nw.name = "VigiaInternet"
	tree().root.add_child.call_deferred(nw)
	music = load("res://scripts/music.gd").new()
	music.name = "Musica"
	tree().root.add_child.call_deferred(music)

static func tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

static func _load() -> void:
	if FileAccess.file_exists(SAVE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if d is Dictionary:
			for k in ["profile", "sel", "settings"]:
				if d.has(k) and d[k] is Dictionary:
					var tgt: Dictionary = profile if k == "profile" else (sel if k == "sel" else settings)
					for kk in d[k]:
						tgt[kk] = d[k][kk]
			# configuração antiga: "botão de atirar da esquerda" ligado/desligado vira o botão auxiliar
			if settings.has("fire_left"):
				if not bool(settings.fire_left):
					settings["fire_aux"] = 1
				settings.erase("fire_left")
			# configuração antiga: "modo de troca de arma" Automática vira o botão de alternar ativado
			if settings.has("swap_mode"):
				settings["swap_btn"] = 0 if int(settings.swap_mode) == 1 else 1
				settings.erase("swap_mode")
	if profile.id == "":
		var c := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
		var s := ""
		for i in 6:
			s += c[randi() % c.length()]
		profile.id = "DZ-" + s
		save()
	_grants()
	_grant_clothes()
	_renames()

## itens liberados à mão para contas específicas (pelo ID do jogador); entram uma vez só no inventário do passe
const GRANTS := {
	"DZ-ZCTVNP": [{"id": "s1_pq_marco", "t": "paraquedas", "name": "Paraquedas Marco Zero", "rar": "raro", "season": 1},
		{"id": "s1_cm_caveira", "t": "camiseta", "name": "Camiseta Mira Mortal", "rar": "epico", "season": 1},
		{"id": "s1_ca_exercito", "t": "calca", "name": "Calça Mata Fechada", "rar": "epico", "season": 1},
		{"id": "s1_pi_inferno", "t": "pintura", "name": "Buggy Inferno", "rar": "epico", "season": 1},
		{"id": "s1_pi_aurora", "t": "pintura", "name": "Avião Aurora", "rar": "lendario", "season": 1},
		{"id": "s1_cj_vortice", "t": "conjunto", "name": "Conjunto Vórtice Zero", "rar": "lendario", "season": 1}],
}
static func _grants() -> void:
	var L: Array = GRANTS.get(String(profile.id).to_upper(), [])
	if L.is_empty():
		return
	if not (profile.get("bp_items") is Array):
		profile["bp_items"] = []
	var B: Array = profile["bp_items"]
	var changed := false
	for it in L:
		var has := false
		for b in B:
			if b is Dictionary and String((b as Dictionary).get("id", "")) == String(it.id):
				has = true
				if String((b as Dictionary).get("name", "")) != String(it.name):
					(b as Dictionary)["name"] = String(it.name)      # nome novo do item
					changed = true
				break
		if not has:
			B.append((it as Dictionary).duplicate())
			changed = true
	if changed:
		save()

## itens guardados no inventário do passe com o nome antigo
const RENAMES := {"s1_cm_caveira": "Camiseta Mira Mortal", "s1_ca_exercito": "Calça Mata Fechada"}
static func _renames() -> void:
	var B = profile.get("bp_items", [])
	if not (B is Array):
		return
	var changed := false
	for b in B:
		if b is Dictionary and RENAMES.has(String((b as Dictionary).get("id", ""))):
			var nm: String = RENAMES[String(b.id)]
			if String((b as Dictionary).get("name", "")) != nm:
				(b as Dictionary)["name"] = nm
				changed = true
	if changed:
		save()

## roupas da loja liberadas à mão (para testar): entram em Game.profile.clothes uma vez só
const CLOTHES_GRANTS := {
	"DZ-ZCTVNP": ["conjunto_ceifador", "camiseta_zona_vermelha", "camiseta_coroa", "short_cargo_areia", "calca_jogger_preta",
		"camiseta_neblina", "camiseta_mare", "camiseta_tinta", "bermuda_asfalto", "calca_trilha", "calca_indigo", "mochila1_pixel_rubro", "mochila2_magma", "mochila_nebulosa"],
}
static func _grant_clothes() -> void:
	var L: Array = CLOTHES_GRANTS.get(String(profile.id).to_upper(), [])
	if L.is_empty():
		return
	var C = profile.get("clothes", [])
	if not (C is Array):
		C = []
	var changed := false
	for id in L:
		if not (C as Array).has(id):
			(C as Array).append(id)
			changed = true
	if changed:
		profile["clothes"] = C
		save()

static func save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"profile": profile, "sel": sel, "settings": settings}))

static func quality() -> int:
	if int(settings.quality) < 0:
		return 0 if OS.has_feature("mobile") else 2
	return int(settings.quality)

# ---------- troca de telas ----------
static func go_lobby() -> void:
	tree().change_scene_to_file("res://scenes/Lobby.tscn")

static func go_match() -> void:
	if music:
		music.loading()       # passa para o trecho instrumental da tela de carregamento
	tree().change_scene_to_file("res://scenes/Loading.tscn")

# ---------- textos usados no lobby ----------
const TEAM_N := {"solo": "Solo", "duo": "Dupla", "trio": "Trio", "squad": "Squad", "3v3": "3 x 3", "4v4": "4 x 4", "1v1": "1 x 1", "2v2": "2 x 2"}
const TAB_N := {"br": "Battle Royale", "sq": "Contra Squad", "du": "Duelo", "tr": "Treinamento"}
static func mode_line() -> String:
	var s: String = TAB_N.get(sel.tab, "Battle Royale")
	if sel.tab != "tr":
		s += " · " + str(TEAM_N.get(sel.team, sel.team))
	if sel.tab == "br":
		s += " · " + ("Ranqueada" if sel.ranked else "Normal")
	return s

## limite de quadros escolhido nas configurações (30, 60, 90 ou 120; o celular para no que a tela dele aguenta).
## A física roda no máximo 3 passos por quadro: num quadro lento o jogo não entra na espiral de ficar
## calculando física atrasada (o que derrubava ainda mais o FPS).
static func fps_cap() -> int:
	var v = settings.get("fps_max", null)
	if v == null:
		return 60 if settings.get("fps60", true) else 30
	return int(v)

## Dois limitadores juntos (o limite de FPS do Godot dormindo até a hora do quadro + a sincronia vertical
## esperando a tela) brigavam: qualquer atraso no sono perdia a batida da tela e o quadro esperava a próxima,
## e o FPS caía para a metade (60 virava 30). Agora só um manda: limite igual ou acima do que a tela mostra =
## só a sincronia da tela; limite abaixo = só o limite do jogo (o Android não rasga a imagem sem a sincronia).
static func apply_fps() -> void:
	var cap := fps_cap()
	var hz := roundi(DisplayServer.screen_get_refresh_rate())
	if hz <= 0:
		hz = 60
	if cap >= hz - 2:
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		Engine.max_fps = cap
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_physics_steps_per_frame = 3

## Godot 4.7: as malhas com ossos dos modelos importados (.glb) chegam com o caminho do esqueleto vazio e
## aí ficam paradas na pose de modelagem (o 4.3 preenchia ".."). Toda malha com ossos que entra na cena
## direto embaixo de um Skeleton3D ganha o caminho certo: personagem, bots, roupas, animais.
static func _hook_skins() -> void:
	var t := Engine.get_main_loop() as SceneTree
	if t and not t.node_added.is_connected(_skin_fix):
		t.node_added.connect(_skin_fix)

static func _skin_fix(n: Node) -> void:
	var m := n as MeshInstance3D
	if m == null or not m.skeleton.is_empty() or not (m.get_parent() is Skeleton3D):
		return
	if m.skin != null or (m.mesh != null and m.mesh.get_surface_count() > 0 and (m.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_BONES) != 0):
		m.skeleton = NodePath("..")
