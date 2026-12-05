## EMOTES: lista de emotes do jogo e a roda (8 lugares) de cada jogador.
## Para um emote novo: 1) a animação em scripts/poses.gd (EMOTE_CLIPS + função da pose);
## 2) uma linha em LIST (nome, clipe, duração, ícone); 3) se tiver objeto na mão, em scripts/emote_prop.gd.
## A roda na partida, o toque no personagem no lobby, o bloqueio dos movimentos e a rede já servem para todos.
extends RefCounted

const LIST := {
	"ultimo_acordo": {"name": "O Último Acordo", "clip": "Emote_UltimoAcordo", "len": 6.0, "icon": "res://assets/emotes/ultimo_acordo.png", "rar": "lendario"},
}
const SLOTS := 8

## emotes que a conta tem (por enquanto, em teste: todos liberados)
static func owned() -> Array:
	return LIST.keys()

## a roda: o que está em cada um dos 8 lugares ("" = vazio)
static func wheel() -> Array:
	var w = Game.profile.get("emote_wheel", null)
	if not (w is Array) or (w as Array).size() != SLOTS:
		w = ["ultimo_acordo", "", "", "", "", "", "", ""]
	var out := []
	for x in w:
		out.append(String(x) if LIST.has(String(x)) and owned().has(String(x)) else "")
	return out
