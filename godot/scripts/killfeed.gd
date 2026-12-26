## CHAT DE ABATES da partida (Battle Royale clássico e ranqueado): quem derrubou/matou quem e com o quê.
## Cada linha: foto de quem fez + nome, desenho da arma, caveira (matou) ou boneco deitado (derrubou),
## foto de quem caiu + nome. Fica fixo embaixo da lista dos parceiros (desenhado pelo minimap.gd);
## as linhas novas entram em cima e as antigas somem depois de um tempo.
## Quem: {"n": nome, "pic": foto (0..7), "me": é o jogador, "mate": é parceiro}; sem nome = zona/veículo.
## O abate é de quem derrubou; quem só finalizou o caído aparece depois do dono, menor ("+ nome": assistência).
extends Node

const KEEP := 9.0             # segundos que uma linha fica
const MAX := 6
const PICS := 8

var list: Array = []          # [{k, v, w, knock, t, as}]
var _pics := {}
var _sil := {}

## foto de perfil (0..7)
func pic(i: int) -> Texture2D:
	i = clampi(i, 0, PICS - 1)
	if not _pics.has(i):
		_pics[i] = load("res://assets/ui/fotos/foto_%d.jpg" % i)
	return _pics[i]

## foto de um bot: sempre a mesma para o mesmo nome
static func bot_pic(nm: String) -> int:
	return absi(nm.hash()) % PICS

## desenho branco da arma (só o contorno cheio, como nos jogos de tiro)
func weapon_icon(w: String) -> Texture2D:
	if _sil.has(w):
		return _sil[w]
	var key := w
	var tex: Texture2D = null
	match w:
		"soco":
			tex = load("res://assets/icons/hud/fist.svg")
		"veiculo":
			tex = load("res://assets/icons/hud/car.svg")
		"zona", "agua", "bombardeio":
			tex = null                         # (o chat desenha o círculo da zona / a bomba: minimap.gd)
		_:
			var path := "res://assets/icons/loot/%s.png" % key
			if ResourceLoader.exists(path):
				var src: Texture2D = load(path)
				var img := src.get_image()
				if img:
					if img.is_compressed():
						img.decompress()
					img.convert(Image.FORMAT_RGBA8)
					var bb := img.get_used_rect()
					if bb.size.x > 0:
						img = img.get_region(bb)
					# tudo branco mantendo a transparência (contraste zero = cinza, depois o brilho em dobro = branco),
					# feito pelo motor de uma vez (pixel por pixel no script travava o quadro do primeiro abate)
					img.adjust_bcs(1.0, 0.0, 1.0)
					img.adjust_bcs(2.1, 1.0, 1.0)
					tex = ImageTexture.create_from_image(img)
	_sil[w] = tex
	return tex

## na entrada da partida: fotos e desenhos de todas as armas prontos (o primeiro abate com cada arma não monta nada)
func warm() -> void:
	for i in PICS:
		pic(i)
	for w in ["soco", "veiculo", "granada", "molotov"] + preload("res://scripts/items.gd").WEAPONS.keys():
		weapon_icon(String(w))

func add(k: Dictionary, v: Dictionary, w: String, knock: bool, ass := {}) -> void:
	var e := {"k": k, "v": v, "w": w, "knock": knock, "t": Time.get_ticks_msec()}
	if not knock and ass.has("n") and String(ass.get("n", "")) != "" and String(ass.get("n", "")) != String(k.get("n", "")):
		e["as"] = ass                     # quem finalizou (assistência)
	list.push_front(e)
	while list.size() > MAX:
		list.pop_back()

func _process_dz(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	while not list.is_empty() and now - int(list[list.size() - 1].t) > KEEP * 1000.0:
		list.pop_back()

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("hud", t0)
