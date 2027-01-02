## O QUE A PARTIDA USA, CARREGADO ANTES DE ELA COMEÇAR: sons (tiro, granada, porta, passos, vidro, veículos, águia),
## ícones do HUD e do loot, fotos do chat de abates, escudo, modelos de itens e os scripts das telas que abrem no meio do
## jogo (mochila, emotes, fim). Antes cada um era lido do disco na primeira vez que aparecia, e no celular cada leitura
## dessas era um engasgo no meio da partida. Agora tudo vai junto com os blocos do mapa na tela de carregamento (em
## segundo plano) e fica guardado na memória enquanto durar a partida; o load() de depois só acha pronto. Na volta ao
## saguão tudo é solto (soltar, chamado por memoria.gd) e a próxima tela de carregamento pede de novo.
extends RefCounted

## pastas inteiras (com subpastas)
const DIRS := ["res://assets/sfx", "res://assets/icons/hud", "res://assets/icons/loot", "res://assets/ui/fotos",
	"res://assets/shield", "res://assets/emotes", "res://assets/fx",
	# colete e capacetes (equip.gd): no personagem, no chão e as texturas
	"res://assets/equip",
	# pager do airdrop (pager.gd): o modelo e as texturas (montado no começo da partida, escondido até abrir)
	"res://assets/pager"]
## arquivos soltos; terminando em "_" = todos da pasta que começam assim
const FILES := ["res://assets/ui/moeda_dz.png", "res://assets/items/remedio_frasco.res", "res://assets/items/remedio_tampa.res",
	"res://assets/items/remedio_comprimido.res", "res://assets/items/lata_energetico.res", "res://assets/items/lootbox.glb",
	# galão de combustível (tools/build_galao.gd): cheio (na mão e no chão), vazio (largado depois de abastecer) e texturas
	"res://assets/items/galao.res", "res://assets/items/galao_",
	# pneu do buggy: o item (no chão e na mão) e a roda furada (faísca, risco no chão e sons: pneus.gd)
	"res://assets/items/pneu.res", "res://scripts/pneus.gd",
	# granada de fumaça (tools/build_fumaca.gd): a lata (no chão, na mão e voando) e as texturas dela
	"res://assets/items/fumaca.res", "res://assets/items/fumaca_",
	# adrenalina (tools/build_adrenalina.gd): a caneta deitada (chão e mochila), as peças da animação e as texturas
	"res://assets/items/adrenalina.res", "res://assets/items/adrenalina_",
	"res://assets/items/mochila1.res", "res://assets/items/mochila2.res", "res://assets/items/mochila3.res",
	# skins de mochila (mochila.gd): shaders e texturas, para pegar a mochila no chão sem engasgo
	"res://assets/items/mochila_",
	"res://assets/pet/aguia_rig.glb", "res://assets/pet/aguia_pele.gdshader", "res://assets/pet/aguia_aguia_0.jpg",
	"res://assets/pet/aguia_aguia_1.jpg", "res://assets/pet/aguia_aguia_2.jpg", "res://assets/vehicles/canopy.gdshader",
	# Águia de Fogo (aguia_fogo.gd): o script, os 3 shaders (pele, chamas, brasas) e as 2 texturas dela
	"res://scripts/aguia_fogo.gd", "res://assets/pet/aguia_fogo.gdshader", "res://assets/pet/aguia_chama.gdshader",
	"res://assets/pet/aguia_brasa.gdshader", "res://assets/pet/aguia_fogo_mascara.png", "res://assets/pet/aguia_fogo_ruido.png",
	"res://assets/vehicles/skins/chute_",
	# avião (drop.gd): o airdrop usa o mesmo modelo do avião do começo, que já foi solto quando a caixa chega
	"res://assets/vehicles/plane.glb",
	# caixa do airdrop (airdrop_caixa.gd, tools/build_airdrop.gd: corpo, tampa, texturas e os shaders da luz) e o
	# paraquedas redondo de carga (drop_chute.gd)
	"res://scripts/airdrop_caixa.gd", "res://assets/items/airdrop_", "res://scripts/drop_chute.gd",
	"res://assets/vehicles/drop_chute.gdshader", "res://assets/vehicles/drop_chute_linhas.gdshader",
	# skins do planador (veh_skin.gd apply_glider): trocam a textura quando o dono pilota
	"res://assets/vehicles/skins/planador_",
	# skins de arma (gun_skin.gd): modelos, texturas e shaders
	"res://assets/weapons/m4lab.res", "res://assets/weapons/m4lab.gdshader", "res://assets/weapons/m4lab_",
	"res://assets/weapons/kar98gelo.res", "res://assets/weapons/kar98gelo.gdshader", "res://assets/weapons/kar98gelo_",
	"res://assets/weapons/scar_oss.res", "res://assets/weapons/scar_oss.gdshader", "res://assets/weapons/scar_oss_",
	# mira holográfica 1x (tools/build_holo.gd; a compacta da pistola: tools/build_holo_p.gd): modelo, vidro e retículo
	"res://assets/items/holodz.res", "res://assets/items/holodz_p.res", "res://assets/items/holo_vidro.gdshader", "res://assets/items/holo_reticulo.gdshader",
	# lunetas 2x, 3x, 4x, 6x, 8x e a tática (tools/build_lunetas.gd) e a volta da luneta na visão de mira
	"res://assets/items/luneta2dz.res", "res://assets/items/luneta3dz.res", "res://assets/items/luneta4dz.res",
	"res://assets/items/luneta6dz.res", "res://assets/items/luneta8dz.res", "res://assets/items/luneta_tatdz.res",
	"res://assets/ui/luneta_volta.gdshader",
	"res://assets/ui/luneta_volta_leve.gdshader",
	# escopetas: cartucho vazio que sai voando (Serrada, Saiga e AA-12), o pente da Saiga e o tambor da AA-12 na mão e
	# caindo no chão
	"res://assets/weapons/serradadz_cart.res", "res://assets/weapons/saigadz_pente.res", "res://assets/weapons/aa12dz_tambor.res",
	# pistolas: os pentes da M9, da CZ 75, da P320 e da Makarov (caem soltos do punho) e os estojos de 9 mm e de .45 que
	# saem voando
	"res://assets/weapons/m9dz_pente.res", "res://assets/weapons/estojo9dz.res", "res://assets/weapons/cz75dz_pente.res",
	"res://assets/weapons/p320dz_pente.res", "res://assets/weapons/estojo45dz.res", "res://assets/weapons/mkdz_pente.res",
	# SVD: o pente de 10 na mão e caindo no chão e o estojo de aro que sai voando
	"res://assets/weapons/svddz_pente.res", "res://assets/weapons/estojo762dz.res",
	# M82 e KSVK: os pentes de 5 na mão e caindo no chão e o estojo de .50 que sai voando
	"res://assets/weapons/m82dz_pente.res", "res://assets/weapons/estojo50dz.res", "res://assets/weapons/ksvkdz_pente.res",
	# Kar98: o carregador de 5 na mão e o vazio que pula fora, o cartucho solto (recarga com luneta) e o estojo
	"res://assets/weapons/kar98dz_clip.res", "res://assets/weapons/kar98dz_clipv.res", "res://assets/weapons/kar98dz_bala.res",
	"res://assets/weapons/kar98dz_estojo.res",
	# scripts que a partida só abria na hora: fim da partida, assistir depois de morrer, configurações pelo HUD,
	# física da mochila nas costas e tecido das roupas
	"res://scripts/match_end.gd", "res://scripts/match_result.gd", "res://scripts/spectator.gd",
	"res://scripts/settings_screen.gd", "res://scripts/mochila_fis.gd", "res://scripts/pano.gd",
	"res://scripts/equip.gd", "res://scripts/cabelo_capacete.gd",
	# chaveiros da mochila: a física e o catálogo, e as duas correntes (os pingentes são lidos quando aparecem)
	"res://scripts/chav_fis.gd", "res://scripts/chaveiros.gd", "res://assets/chaveiros/corrente_",
	# objetos dos gestos (pistola, katana, troféu, guitarra holográficos, bandeira): o nó, as malhas e o OBJ de cada um
	"res://scripts/gesto_obj.gd", "res://scripts/gesto_malhas.gd", "res://scripts/gestos/obj_"]
const EXT := ["ogg", "wav", "png", "jpg", "jpeg", "svg", "webp", "res", "tres", "glb", "gd", "gdshader"]

static var keep := {}          # caminho -> recurso (segura na memória)
static var _list := PackedStringArray()
static var _asked := false

static func paths() -> PackedStringArray:
	if _list.is_empty():
		var out := PackedStringArray()
		for d in DIRS:
			_walk(d, out)
		for f in FILES:
			if f.ends_with("_"):
				var dir: String = f.get_base_dir()
				for n in ResourceLoader.list_directory(dir):
					if n.begins_with(f.get_file()) and n.get_extension().to_lower() in EXT:
						out.append(dir.path_join(n))
			elif ResourceLoader.exists(f):
				out.append(f)
		# skins de veículo que o jogador está usando (shader e texturas): eram lidas na primeira vez que ele entrava no
		# veículo, no meio da partida
		for f in load("res://scripts/veh_skin.gd").arquivos_equipados():
			if not out.has(f) and ResourceLoader.exists(f):
				out.append(f)
		_list = out
	return _list

static func _walk(d: String, out: PackedStringArray) -> void:
	for n in ResourceLoader.list_directory(d):
		if n.ends_with("/"):
			_walk(d.path_join(n.trim_suffix("/")), out)
		elif n.get_extension().to_lower() in EXT:
			out.append(d.path_join(n))

## pede tudo em segundo plano (vai junto com os blocos do mapa)
static func request() -> void:
	if _asked:
		return
	_asked = true
	for p in paths():
		if keep.has(p):
			continue
		# o que ainda está sendo lido (saiu da ilha de espera e voltou logo para outra partida) não é pedido de novo
		var st := ResourceLoader.load_threaded_get_status(p)
		if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS and st != ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_request(p)

## guarda o que já terminou; devolve quanto já está pronto (0..1)
static func collect() -> float:
	var ps := paths()
	if ps.is_empty():
		return 1.0
	var n := 0
	for p in ps:
		if keep.has(p):
			n += 1
			continue
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		keep[p] = ResourceLoader.load_threaded_get(p) if st == ResourceLoader.THREAD_LOAD_LOADED else null
		n += 1
	return float(n) / ps.size()

## volta ao saguão (memoria.gd): solta tudo isso (o que o saguão também usa continua vivo por ele); a próxima tela de
## carregamento da partida pede de novo
static func soltar() -> void:
	keep.clear()
	_list = PackedStringArray()      # a próxima partida lista de novo (o jogador pode trocar a skin do veículo no saguão)
	_asked = false

## partida aberta sem a tela de carregamento (testes, reabrir): carrega agora o que faltar
static func ensure() -> void:
	if _asked:
		collect()
	for p in paths():
		if not keep.has(p):
			keep[p] = load(p)
