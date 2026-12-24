## EMOTES: lista de emotes do jogo e a roda (8 lugares) de cada jogador.
## Para um emote novo: 1) a animação em scripts/poses.gd (EMOTE_CLIPS + função da pose) e rodar de novo
## tools/bake_anims.gd (as animações prontas de assets/anim_lib_m.res); 2) uma linha em LIST (nome, clipe, duração,
## ícone, som); 3) se tiver objeto na mão, um nó que o mostre durante o clipe.
## A roda na partida, o toque no personagem no lobby, o bloqueio dos movimentos, o som e a rede já servem para todos.
extends RefCounted

const LIST := {
	# provocação: chama o inimigo com a mão (palma para cima), depois com as duas, abre os braços e balança a cabeça
	"vem": {"name": "Vem!", "clip": "Emote_Vem", "len": 3.6, "icon": "res://assets/emotes/vem.png",
		"sfx": "res://assets/sfx/emotes/vem.ogg", "rar": "comum"},
}
const SLOTS := 8
## grátis para todos: entram sozinhos no primeiro lugar vazio da roda, uma vez por conta (quem tirar não ganha de novo)
const GRATIS := ["vem"]

## emotes que a conta tem (por enquanto, em teste: todos liberados)
static func owned() -> Array:
	return LIST.keys()

## a roda: o que está em cada um dos 8 lugares ("" = vazio)
static func wheel() -> Array:
	var w = Game.profile.get("emote_wheel", null)
	if not (w is Array) or (w as Array).size() != SLOTS:
		w = ["", "", "", "", "", "", "", ""]
	var out := []
	for x in w:
		out.append(String(x) if LIST.has(String(x)) and owned().has(String(x)) else "")
	var vistos: Array = []
	var vv = Game.profile.get("emote_vistos", [])
	if vv is Array:
		vistos = (vv as Array).duplicate()
	var novo := false
	for id in GRATIS:
		if LIST.has(id) and not vistos.has(id):
			vistos.append(id)
			novo = true
			var i := out.find("")
			if not out.has(id) and i >= 0:
				out[i] = id
	if novo:
		Game.profile["emote_vistos"] = vistos
		Game.profile["emote_wheel"] = out.duplicate()
		Game.save()
	return out

## id do emote pelo nome do clipe ("" se não for emote): os outros jogadores mandam só o clipe pela rede
static func by_clip(clip: String) -> String:
	if not clip.begins_with("Emote_"):
		return ""
	for id in LIST:
		if String(LIST[id].clip) == clip:
			return id
	return ""

## som do emote, preso no personagem (3D: quem está perto ouve); começa junto com o clipe
static func play_sfx(id: String, who: Node3D) -> void:
	var path := String(LIST.get(id, {}).get("sfx", ""))
	if path == "" or who == null or not is_instance_valid(who) or not who.is_inside_tree():
		return
	var a: AudioStreamPlayer3D = who.get_node_or_null("EmoteSom")
	if a == null:
		a = AudioStreamPlayer3D.new()
		a.name = "EmoteSom"
		a.unit_size = 4.0
		a.max_distance = 28.0
		a.position = Vector3(0, 1.4, 0)
		who.add_child(a)
	a.stream = load(path)
	a.play()

## emote interrompido (andou, caiu, levou tiro): o som para junto
static func stop_sfx(who: Node3D) -> void:
	if who == null or not is_instance_valid(who):
		return
	var a: AudioStreamPlayer3D = who.get_node_or_null("EmoteSom")
	if a:
		a.stop()
