## EMOTES: lista de emotes do jogo e a roda (8 lugares) de cada jogador.
## Para um emote novo: 1) a animação num arquivo scripts/gestos/<id>.gd (CLIP, LEN e pose(u)), o id na lista GESTOS de
## scripts/poses.gd e rodar de novo tools/bake_anims.gd (as animações prontas de assets/anim_lib_m.res); 2) uma linha em
## LIST (nome, clipe, duração, ícone, som); 3) se tiver objeto (pistola, katana, troféu, guitarra holográficos, bandeira),
## o OBJ dele em scripts/gestos/obj_<id>.gd e o caminho em "obj" (scripts/gesto_obj.gd mostra durante o clipe).
## A roda na partida, o toque no personagem no lobby, o bloqueio dos movimentos, o som e a rede já servem para todos.
## De quem é: ninguém ganha de graça. Compra na LOJA > GESTOS com dinheiro ("price") ou prêmio do passe ("bp": o id
## do prêmio, tipo "gesto", em battle_pass_seasons.gd). Os da conta ficam em Game.profile["emotes"] = [ids]; as contas
## com tudo liberado (game.gd ALL_ACCESS) ganham todos. O que a conta acabou de ganhar entra sozinho no primeiro lugar
## vazio da roda, uma vez só (Game.profile["emote_vistos"]: quem tirar da roda não ganha o lugar de novo).
extends RefCounted

const LIST := {
	# provocação: chama o inimigo com a mão (palma para cima), depois com as duas, abre os braços e balança a cabeça
	# à venda por 7.500 de dinheiro e grátis no nível 30 do Zone Pass da temporada 1 (prêmio "s1_ge_vem")
	"vem": {"name": "Vem!", "clip": "Emote_Vem", "len": 3.6, "icon": "res://assets/emotes/vem.png",
		"sfx": "res://assets/sfx/emotes/vem.ogg", "rar": "epico", "price": 7500, "bp": "s1_ge_vem",
		"desc": "Provocação: chama o inimigo com a mão, abre os braços e balança a cabeça."},
	# ---- temporada 1: gestos da loja (dinheiro). Animação em scripts/gestos/<id>.gd; ícone feito por tools/emotes ----
	"esperando": {"name": "Tô Esperando", "clip": "Emote_Esperando", "len": 5.0, "icon": "res://assets/emotes/esperando.png",
		"sfx": "res://assets/sfx/emotes/esperando.ogg", "rar": "raro", "price": 5000,
		"desc": "Provocação: cruza os braços, bate o pé e olha o relógio, impaciente."},
	"chora_nao": {"name": "Chora Não", "clip": "Emote_ChoraNao", "len": 4.6, "icon": "res://assets/emotes/chora_nao.png",
		"sfx": "res://assets/sfx/emotes/chora_nao.ogg", "rar": "raro", "price": 5000,
		"desc": "Provocação: finge que chora esfregando os olhos, depois aponta e ri."},
	"gargalhada": {"name": "Gargalhada", "clip": "Emote_Gargalhada", "len": 4.2, "icon": "res://assets/emotes/gargalhada.png",
		"sfx": "res://assets/sfx/emotes/gargalhada.ogg", "rar": "raro", "price": 5000,
		"desc": "Provocação: aponta para o inimigo e se acaba de rir, batendo na perna."},
	"campeao": {"name": "Campeão", "clip": "Emote_Campeao", "len": 4.8, "icon": "res://assets/emotes/campeao.png",
		"sfx": "res://assets/sfx/emotes/campeao.ogg", "rar": "epico", "price": 7500, "obj": "res://scripts/gestos/obj_campeao.gd",
		"desc": "Comemoração: ergue um troféu holográfico de ouro bem alto."},
	"bandeira": {"name": "Bandeira", "clip": "Emote_Bandeira", "len": 5.4, "icon": "res://assets/emotes/bandeira.png",
		"sfx": "res://assets/sfx/emotes/bandeira.ogg", "rar": "epico", "price": 7500, "obj": "res://scripts/gestos/obj_bandeira.gd",
		"desc": "Comemoração: agita a bandeira do DEADZONE e finca no chão."},
	"passinho": {"name": "Passinho", "clip": "Emote_Passinho", "len": 6.4, "icon": "res://assets/emotes/passinho.png",
		"sfx": "res://assets/sfx/emotes/passinho.ogg", "rar": "epico", "price": 7500,
		"desc": "Dança: passinho cheio de ginga no ritmo da batida."},
	"robo": {"name": "Robô", "clip": "Emote_Robo", "len": 6.0, "icon": "res://assets/emotes/robo.png",
		"sfx": "res://assets/sfx/emotes/robo.ogg", "rar": "epico", "price": 7500,
		"desc": "Dança: movimentos travados de robô, com direito a desligar e religar."},
	"pistoleiro": {"name": "Pistoleiro", "clip": "Emote_Pistoleiro", "len": 5.2, "icon": "res://assets/emotes/pistoleiro.png",
		"sfx": "res://assets/sfx/emotes/pistoleiro.ogg", "rar": "lendario", "price": 10000, "obj": "res://scripts/gestos/obj_pistoleiro.gd",
		"desc": "Provocação: saca uma pistola holográfica, gira no dedo, atira para cima e sopra o cano."},
	"samurai": {"name": "Samurai", "clip": "Emote_Samurai", "len": 5.0, "icon": "res://assets/emotes/samurai.png",
		"sfx": "res://assets/sfx/emotes/samurai.ogg", "rar": "lendario", "price": 10000, "obj": "res://scripts/gestos/obj_samurai.gd",
		"desc": "Estilo: saca uma katana de energia e corta o ar em X."},
	"guitarra": {"name": "Solo de Guitarra", "clip": "Emote_Guitarra", "len": 6.0, "icon": "res://assets/emotes/guitarra.png",
		"sfx": "res://assets/sfx/emotes/guitarra.ogg", "rar": "lendario", "price": 10000, "obj": "res://scripts/gestos/obj_guitarra.gd",
		"desc": "Dança: toca um solo numa guitarra holográfica e termina em pose de rock."},
}
const SLOTS := 8
## grátis para todos (entram sozinhos na conta, sem comprar): por enquanto nenhum
const GRATIS := []

static func _lista() -> Array:
	var P: Dictionary = Game.profile
	if not (P.get("emotes") is Array):
		P["emotes"] = []
	return P["emotes"]

## emotes que a conta tem (comprados, do passe, liberados e os grátis), na ordem de LIST
static func owned() -> Array:
	var out := []
	for id in LIST:
		if tem(String(id)):
			out.append(String(id))
	return out

static func tem(id: String) -> bool:
	return LIST.has(id) and (GRATIS.has(id) or _lista().has(id))

## dá o emote (não grava: quem chama grava); devolve se mudou
static func dar(id: String) -> bool:
	if not LIST.has(id) or tem(id):
		return false
	_lista().append(id)
	return true

## à venda na LOJA > GESTOS (dinheiro), do mais barato ao mais caro
static func a_venda() -> Array:
	var L := []
	for id in LIST:
		if (LIST[id] as Dictionary).has("price"):
			L.append(String(id))
	L.sort_custom(func(a, b): return int(LIST[a].price) < int(LIST[b].price) or (int(LIST[a].price) == int(LIST[b].price) and a < b))
	return L

## compra com dinheiro e grava; false se falta dinheiro, já tem ou não está à venda
static func comprar(id: String) -> bool:
	var it: Dictionary = LIST.get(id, {})
	if not it.has("price") or tem(id):
		return false
	var P: Dictionary = Game.profile
	if int(P.get("coins", 0)) < int(it.price):
		return false
	P["coins"] = int(P.get("coins", 0)) - int(it.price)
	dar(id)
	Game.save()
	return true

## emote de um prêmio do passe ("" se o prêmio não é um emote de verdade)
static func by_bp(bp: String) -> String:
	if bp == "":
		return ""
	for id in LIST:
		if String((LIST[id] as Dictionary).get("bp", "")) == bp:
			return String(id)
	return ""

## a roda: o que está em cada um dos 8 lugares ("" = vazio). Emote que a conta ganhou e ainda não tinha visto entra
## no primeiro lugar vazio (uma vez só)
static func wheel() -> Array:
	var w = Game.profile.get("emote_wheel", null)
	if not (w is Array) or (w as Array).size() != SLOTS:
		w = ["", "", "", "", "", "", "", ""]
	var mine := owned()
	var out := []
	for x in w:
		out.append(String(x) if mine.has(String(x)) else "")
	var vistos: Array = []
	var vv = Game.profile.get("emote_vistos", [])
	if vv is Array:
		vistos = (vv as Array).duplicate()
	var novo := false
	for id in mine:
		if not vistos.has(id):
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

## objeto do gesto (pistola, katana, troféu, guitarra, bandeira): scripts/gesto_obj.gd põe no personagem, segue a mão
## pelo tempo do clipe e some sozinho quando o clipe acaba ou é trocado. Vale também sem o som (play_sfx já chama)
static func objeto(id: String, who: Node3D) -> void:
	var o := String(LIST.get(id, {}).get("obj", ""))
	if o != "" and who != null and is_instance_valid(who):
		load("res://scripts/gesto_obj.gd").criar(o, who)

## som do emote, preso no personagem (3D: quem está perto ouve); começa junto com o clipe (e o objeto do gesto, se tiver)
static func play_sfx(id: String, who: Node3D) -> void:
	objeto(id, who)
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

## emote interrompido (andou, caiu, levou tiro): o som para junto e o objeto do gesto some
static func stop_sfx(who: Node3D) -> void:
	if who == null or not is_instance_valid(who):
		return
	var a: AudioStreamPlayer3D = who.get_node_or_null("EmoteSom")
	if a:
		a.stop()
	var o := who.get_node_or_null("GestoObj")
	if o:
		o.set("_fim", true)
