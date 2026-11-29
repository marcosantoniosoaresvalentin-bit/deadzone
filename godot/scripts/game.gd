## Estado global do jogo (carregado automaticamente): perfil do jogador, escolhas do lobby e troca de telas.
## Tudo fica salvo no celular (user://perfil.json).
extends Node

const SAVE := "user://perfil.json"
var profile := {
	"name": "Jogador", "id": "", "level": 1, "xp": 0, "coins": 25, "pass_level": 1, "pass_xp": 0,
	"rank_pts": 0, "gift_day": "", "wins": 0, "kills": 0, "matches": 0,
}
var sel := {"tab": "br", "map": "Ilha Zona Morta", "team": "squad", "ranked": true, "fill": true}
var settings := {"quality": -1, "sens": 70, "sens_rd": 60, "sens_2x": 55, "sens_8x": 40, "sens_eye": 80, "show_fps": true, "fps60": true}

var font_title: FontVariation
var font_body: Font

func _ready() -> void:
	_load()
	var anton: FontFile = load("res://assets/fonts/Anton-Regular.ttf")
	font_title = FontVariation.new()
	font_title.base_font = anton
	font_title.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.22, 1), Vector2.ZERO)   # itálico
	font_body = load("res://assets/fonts/Roboto.ttf")
	var th := Theme.new()
	th.default_font = font_body
	th.default_font_size = 18
	get_tree().root.theme = th
	Engine.max_fps = 60 if settings.fps60 else 30

func _load() -> void:
	if FileAccess.file_exists(SAVE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if d is Dictionary:
			for k in ["profile", "sel", "settings"]:
				if d.has(k) and d[k] is Dictionary:
					var tgt: Dictionary = get(k)
					for kk in d[k]:
						tgt[kk] = d[k][kk]
	if profile.id == "":
		var c := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
		var s := ""
		for i in 6:
			s += c[randi() % c.length()]
		profile.id = "DZ-" + s
		save()

func save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"profile": profile, "sel": sel, "settings": settings}))

func quality() -> int:
	if int(settings.quality) < 0:
		return 0 if OS.has_feature("mobile") else 2
	return int(settings.quality)

# ---------- troca de telas ----------
func go_lobby() -> void:
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")

func go_match() -> void:
	get_tree().change_scene_to_file("res://scenes/Loading.tscn")

# ---------- textos usados no lobby ----------
const TEAM_N := {"solo": "Solo", "duo": "Dupla", "trio": "Trio", "squad": "Squad", "3v3": "3 x 3", "4v4": "4 x 4", "1v1": "1 x 1", "2v2": "2 x 2"}
const TAB_N := {"br": "Battle Royale", "sq": "Contra Squad", "du": "Duelo", "tr": "Treinamento"}
func mode_line() -> String:
	var s: String = TAB_N.get(sel.tab, "Battle Royale")
	if sel.tab != "tr":
		s += " · " + str(TEAM_N.get(sel.team, sel.team))
	if sel.tab == "br":
		s += " · " + ("Ranqueada" if sel.ranked else "Normal")
	return s

# teste automático no computador: godot -- --shot=arquivo.png [--at=150] [--click=x,y]
var _frames := 0
func _process(_dt: float) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_frames += 1
			var at := 150
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--at="):
					at = int(b.substr(5))
				if b.begins_with("--click=") and _frames == at - 40:
					var xy := b.substr(8).split(",")
					for pressed in [true, false]:
						var ev := InputEventMouseButton.new()
						ev.button_index = MOUSE_BUTTON_LEFT
						ev.pressed = pressed
						ev.position = Vector2(float(xy[0]), float(xy[1]))
						Input.parse_input_event(ev)
			if _frames == at:
				get_viewport().get_texture().get_image().save_png(a.substr(7))
				print("FPS ", Engine.get_frames_per_second())
				get_tree().quit()
