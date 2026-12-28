## O QUE AS TELAS DO SAGUÃO ABREM, CARREGADO EM SEGUNDO PLANO LOGO DEPOIS QUE O SAGUÃO APARECE: os scripts das telas
## (loja, missões, passe, ranking, inventário, perfil, configurações, modos, amigos, presentes, caixas) e as imagens delas
## (fundos, cartões da loja, caixas das missões e do ranking, patentes, ícones das roupas e dos veículos), e a caixa 3D
## que abre (malhas, texturas e sons). Antes cada tela lia tudo isso do disco no toque: no celular a primeira abertura
## passava de meio segundo e o fundo das missões era lido de novo a cada vez.
## Poucos arquivos por vez (o saguão continua leve). As imagens são soltas quando a partida começa (memória para ela) e
## voltam a ser carregadas no saguão seguinte; os scripts ficam.
extends RefCounted

## pastas (só os arquivos de dentro, sem subpastas)
const DIRS := ["res://assets/ui/missoes", "res://assets/ui/ranking", "res://assets/ui/loja", "res://assets/ui/personagens", "res://assets/ui/armas",
	"res://assets/ui/patentes", "res://assets/vehicles/skins/icones", "res://assets/icons", "res://assets/cla"]
## arquivos soltos; terminando em "_" = todos da pasta que começam assim
const FILES := ["res://assets/ui/load1.jpg", "res://assets/ui/load0.jpg", "res://assets/ui/load2.jpg",
	"res://assets/ui/moeda_dz_loja.png", "res://assets/ui/dinheiro.png", "res://assets/ui/moeda_dz.png",
	"res://assets/outfit/coturno_mata_fechada_icone.png", "res://assets/pet/aguia_icone.png",
	"res://scripts/missions_screen.gd", "res://scripts/battle_pass_screen.gd", "res://scripts/ranking.gd",
	"res://scripts/ranks_screen.gd", "res://scripts/shop.gd", "res://scripts/recarga.gd", "res://scripts/wardrobe.gd",
	"res://scripts/showroom.gd", "res://scripts/armas_screen.gd", "res://scripts/char_select.gd", "res://scripts/profile_screen.gd",
	"res://scripts/settings_screen.gd", "res://scripts/mode_select.gd", "res://scripts/friends_screen.gd",
	"res://scripts/eagle.gd", "res://scripts/aguia_pousada.gd", "res://scripts/aguia_rig.gd", "res://scripts/aguia_fogo.gd",
	"res://assets/pet/aguia_fogo_icone.png", "res://assets/pet/aguia_fogo.gdshader", "res://assets/pet/aguia_chama.gdshader",
	"res://assets/pet/aguia_brasa.gdshader", "res://assets/pet/aguia_fogo_mascara.png", "res://assets/pet/aguia_fogo_ruido.png",
	"res://scripts/autopick.gd", "res://scripts/presentes_screen.gd", "res://scripts/premio.gd",
	"res://scripts/caixa_tela.gd", "res://scripts/caixa3d.gd", "res://scripts/caixas.gd", "res://scripts/rank_temporada.gd",
	"res://scripts/mochila_editor.gd", "res://scripts/chaveiros.gd", "res://scripts/chav_fis.gd",
	# tela do CLÃ (cla_tela.gd e as abas; os símbolos dos emblemas vêm da pasta assets/cla)
	"res://scripts/cla_tela.gd", "res://scripts/cla_procurar.gd", "res://scripts/cla_convites.gd", "res://scripts/cla_criar.gd",
	"res://scripts/cla_inicio.gd", "res://scripts/cla_membros.gd", "res://scripts/cla_pedidos.gd", "res://scripts/cla_chat.gd",
	"res://scripts/cla_ranking.gd", "res://scripts/cla_ajustes.gd", "res://scripts/cla_emblema.gd",
	"res://scripts/entradas.gd", "res://scripts/entrada_tele.gd", "res://assets/entradas/teleporte.png",
	"res://assets/sfx/entradas/teleporte.ogg",
	"res://scripts/entrada_portal.gd", "res://assets/entradas/portal.png", "res://assets/sfx/entradas/portal.ogg",
	"res://scripts/entrada_heli.gd", "res://assets/entradas/helicoptero.png", "res://assets/sfx/entradas/helicoptero.ogg",
	# objetos dos gestos (o nó e as malhas; o OBJ de cada gesto é lido na hora, é pequeno)
	"res://scripts/gesto_obj.gd", "res://scripts/gesto_malhas.gd",
	"res://assets/items/caixa/corpo.res", "res://assets/items/caixa/corpo_dentro.res", "res://assets/items/caixa/tampa.res",
	"res://assets/items/caixa/tampa_dentro.res", "res://assets/items/caixa/casca.gdshader", "res://assets/items/caixa/forro.gdshader",
	"res://assets/items/lootbox_lootbox_1.jpg", "res://assets/items/lootbox_lootbox_0.jpg", "res://assets/sfx/ui/caixa_cai.ogg",
	"res://assets/sfx/ui/caixa_bate.ogg", "res://assets/sfx/ui/caixa_trava.ogg", "res://assets/sfx/ui/caixa_abre.ogg",
	"res://assets/sfx/ui/caixa_brilho.ogg",
	# DZ ROYALE (tela, abas, animações, palco 3D dos baús e as artes dos cartões)
	"res://scripts/dz_royale/dzr_tela.gd", "res://scripts/dz_royale/dzr_estilo.gd", "res://scripts/dz_royale/dzr_aba_inicio.gd",
	"res://scripts/dz_royale/dzr_aba_transformar.gd", "res://scripts/dz_royale/dzr_aba_bau.gd", "res://scripts/dz_royale/dzr_aba_cartoes.gd",
	"res://scripts/dz_royale/dzr_aba_historico.gd", "res://scripts/dz_royale/dzr_aba_chances.gd", "res://scripts/dz_royale/dzr_palco.gd",
	"res://scripts/dz_royale/dzr_bau.gd", "res://scripts/dz_royale/dzr_fx_transformar.gd", "res://scripts/dz_royale/dzr_abertura.gd",
	"res://assets/dz_royale/cartao_comum.png", "res://assets/dz_royale/cartao_transformado.png",
	"res://assets/dz_royale/cartao_comum_p.png", "res://assets/dz_royale/cartao_transformado_p.png"]
## ícones das roupas (os *_icone.png da pasta; roupa do outro personagem fica de fora)
const ICONES := "res://assets/outfit"
const CHAV := "res://assets/chaveiros"
const EXT := ["png", "jpg", "jpeg", "svg", "webp", "gd"]
const JUNTOS := 3              # carregando ao mesmo tempo
static var _aguia_ok := false

static var keep := {}          # caminho -> recurso (segura na memória)
static var _list := PackedStringArray()
static var _next := 0
static var _flying := PackedStringArray()

static func paths() -> PackedStringArray:
	if _list.is_empty():
		var out := PackedStringArray()
		# scripts primeiro (são as telas), depois as imagens
		for f in FILES:
			if f.ends_with(".gd") and ResourceLoader.exists(f):
				out.append(f)
		for f in FILES:
			if not f.ends_with(".gd") and ResourceLoader.exists(f):
				out.append(f)
		for d in DIRS:
			for n in ResourceLoader.list_directory(d):
				if not n.ends_with("/") and n.get_extension().to_lower() in EXT:
					out.append(d.path_join(n))
		var OF = preload("res://scripts/outfit.gd")
		for n in ResourceLoader.list_directory(ICONES):
			if n.ends_with("_icone.png"):
				# roupa do outro personagem não vai para a memória (carrega na hora, se aparecer)
				var oid := n.trim_suffix("_icone.png")
				if not OF.info(oid).is_empty() and not OF.serve(oid):
					continue
				out.append(ICONES.path_join(n))
		for n in ResourceLoader.list_directory(CHAV):      # chaveiros (loja e inventário)
			if n.ends_with("_icone.png"):
				out.append(CHAV.path_join(n))
		_list = out
	return _list

## a cada quadro do saguão: guarda o que ficou pronto e pede mais alguns (quando termina, não faz mais nada)
static func step() -> void:
	var ps := paths()
	if _next >= ps.size() and _flying.is_empty():
		# tudo carregado: assa um clipe da águia por vez (aguia_rig.gd), para ela nunca engasgar na primeira vez
		if not _aguia_ok:
			_aguia_ok = preload("res://scripts/aguia_rig.gd").preparar()
		return
	var i := 0
	while i < _flying.size():
		var p := _flying[i]
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			i += 1
			continue
		keep[p] = ResourceLoader.load_threaded_get(p) if st == ResourceLoader.THREAD_LOAD_LOADED else null
		_flying.remove_at(i)
	while _flying.size() < JUNTOS and _next < ps.size():
		var p := ps[_next]
		_next += 1
		if keep.has(p):
			continue
		if ResourceLoader.has_cached(p):
			keep[p] = load(p)          # já está na memória: só segura
			continue
		if ResourceLoader.load_threaded_request(p) == OK:
			_flying.append(p)

## a partida vai começar: solta as imagens (os scripts ficam); o próximo saguão carrega de novo
static func release() -> void:
	for p in keep.keys():
		if not String(p).ends_with(".gd"):
			keep.erase(p)
	_next = 0
	# o que ainda estava sendo lido não fica preso esperando o próximo saguão: memoria.gd recolhe e solta
	var mem = load("res://scripts/memoria.gd")
	for p in _flying:
		mem.descartar(p)
	_flying.clear()
