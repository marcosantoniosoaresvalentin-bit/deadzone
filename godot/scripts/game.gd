## Estado global do jogo: perfil do jogador, escolhas do lobby, configurações e troca de telas.
## Tudo fica salvo no celular (user://perfil.json) e, com a conta Google, também na nuvem (conta.gd).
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
## PERFIL ASSINADO (anti-trapaça): o save leva o perfil também como texto ("pt") e a assinatura dele ("ps",
## HMAC-SHA256 com a chave do jogo). Mexeu no arquivo por fora (editor de save, root) = a assinatura não bate =
## banido na hora (motivo "perfil", banimento.gd) e o perfil volta da nuvem (conta.gd). A cópia "profile" continua
## no arquivo para versões antigas do jogo (quem voltar uma versão não perde nada). Save sem assinatura: o primeiro é
## aceito (é de antes desta versão); depois que este celular gravou um save assinado (marca .dzp ao lado), um save
## sem assinatura só vale até a nuvem responder (o perfil vem de lá) e não é assinado antes disso.
## PS_V vai no save ("pv"): trocar a chave ou o formato = subir PS_V (o save da versão anterior vira "sem_assinatura" e
## o perfil vem da nuvem; nunca banimento).
const PS_V := 1
static var perfil_suspeito := ""   # "" | "sem_assinatura" | "assinatura" | "copia": conta.gd traz o perfil da nuvem
## perfil de quem começa agora (perfil novo ao sair da conta Google também parte daqui)
const PROFILE0 := {
	"name": "Jogador", "id": "", "level": 1, "xp": 0, "coins": 25, "pass_level": 1, "pass_xp": 0,
	"rank_pts": 0, "gift_day": "", "wins": 0, "kills": 0, "matches": 0, "outfit": {"shirt": ""}, "pic": 0,
}
static var profile := PROFILE0.duplicate(true)
static var sel := {"tab": "br", "map": "Ilha Zona Morta", "team": "squad", "ranked": true, "fill": true}
static var settings := {"quality": -1, "graf_auto": true, "sens": 70, "sens_fire": 70, "show_fps": true, "fps60": true, "fps_max": 0, "fps_auto_v": 1, "music": 70, "master": 100, "fire_aux": 1, "fire_mode": 0, "run_mode": 1, "crouch_mode": 0, "lean_mode": 0, "swap_btn": 1, "interact_mode": 0, "btn_alpha": 0, "auto_pick_on": true, "auto_gear": true, "auto_pick": {}, "hud": {}, "ver_equip": true}
static var version := {"build": 0, "name": "?"}
static var music   # tocador de música (scripts/music.gd), vivo entre as telas
static var carry := {}    # treino: o que o jogador leva de um lugar para o outro (armas, munição, itens)

static var font_title: FontVariation
static var font_body: Font
static var _started := false

## chamado uma vez, logo depois da atualização (tela Start)
static func init() -> void:
	load("res://scripts/baixar.gd").ligar()      # liga os pacotes baixados (mapa e skins) antes de tudo
	_hook_skins()
	if _started:
		return
	_started = true
	for a in args():
		if a.begins_with("--perfil="):
			SAVE = "user://perfil_" + a.substr(9) + ".json"
	_load()
	load("res://scripts/lang.gd").ligar()        # língua do jogo (antes de qualquer tela com texto)
	var anton: FontFile = load("res://assets/fonts/Anton-Regular.ttf")
	font_title = FontVariation.new()
	font_title.base_font = anton
	font_title.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.22, 1), Vector2.ZERO)   # itálico
	font_body = load("res://assets/fonts/Roboto.ttf")
	var fb: Array[Font] = [font_body]
	anton.fallbacks = fb                          # letras que a Anton não tem (russo): Roboto do jogo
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
	# listas que rolam passando o dedo em cima dos itens (todas as telas)
	var ar: Node = load("res://scripts/arrastar.gd").new()
	ar.name = "ArrastarListas"
	tree().root.add_child.call_deferred(ar)
	music = load("res://scripts/music.gd").new()
	music.name = "Musica"
	tree().root.add_child.call_deferred(music)
	# sons dos botões (todas as telas e os menus da partida)
	var su: Node = load("res://scripts/som_ui.gd").new()
	su.name = "SonsBotoes"
	tree().root.add_child.call_deferred(su)
	# memória entre o saguão e a partida: solta o que cada ambiente não usa e mede as trocas (memoria.gd)
	var mm: Node = load("res://scripts/memoria.gd").new()
	mm.name = "Memoria"
	tree().root.add_child.call_deferred(mm)
	# conta Google e progresso salvo na nuvem (conta.gd)
	var ct: Node = load("res://scripts/conta.gd").new()
	ct.name = "Conta"
	tree().root.add_child.call_deferred(ct)
	# anti-trapaça: chave deste aparelho para assinar as mensagens da partida (assinatura.gd, vigia_partida.gd)
	var asn: Node = load("res://scripts/assinatura.gd").new()
	asn.name = "Assinatura"
	tree().root.add_child.call_deferred(asn)
	# anti-trapaça do aparelho: memória (cofre.gd), tabelas de armas, relógio e o exame do celular (guarda.gd)
	var gd: Node = load("res://scripts/guarda.gd").new()
	gd.name = "Guarda"
	tree().root.add_child.call_deferred(gd)

## texto na língua do jogador (scripts/lang.gd): use nos textos montados (formatos) e nos desenhados
static func t(s: String) -> String:
	return String(TranslationServer.translate(s))

## t() em MAIÚSCULAS (no turco, i vira İ)
static func tu(s: String) -> String:
	var r := t(s)
	if TranslationServer.get_locale().begins_with("tr"):
		r = r.replace("i", "İ").replace("ı", "I")
	return r.to_upper()

## distância na língua do jogador: "850 m" / "1,25 km" (no russo: м / км)
static func dist(m: float, casas := 2) -> String:
	if m >= 1000.0:
		return t("%s km") % (("%." + str(casas) + "f") % (m / 1000.0)).replace(".", decimal())
	return t("%d m") % int(m)

## separador decimal da língua (11,2 MB / 11.2 MB)
static func decimal() -> String:
	return "." if TranslationServer.get_locale().left(2) == "en" else ","

## separador de milhar da língua (1.500 / 1,500 / 1 500)
static func milhar() -> String:
	match TranslationServer.get_locale().left(2):
		"en":
			return ","
		"fr", "ru":
			return " "
	return "."

## opções de teste da linha de comando: só no computador (editor). No celular qualquer aplicativo pode abrir o jogo
## com parâmetros: lá a lista vem sempre vazia (servidor falso, atualização de outro lugar, pular telas, loot...)
static func args() -> PackedStringArray:
	return OS.get_cmdline_user_args() if OS.has_feature("editor") else PackedStringArray()

static func tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

static func _load() -> void:
	var visto := ""                        # perfil mexido por fora: o que foi visto (para a equipe)
	if FileAccess.file_exists(SAVE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if d is Dictionary:
			visto = _conferir_assinatura(d)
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
			# as sensibilidades de cada mira e da olhadinha saíram: ficou a da tela e a de atirando
			for k in ["sens_rd", "sens_2x", "sens_8x", "sens_eye"]:
				settings.erase(k)
			# a Ilha de Espera do Treinamento virou a Ilha de Passeio
			if String(sel.get("map", "")) == "Ilha de Espera":
				sel["map"] = ILHA_MAP
			# modo que ficou EM BREVE (Duelo): quem tinha escolhido volta para o Battle Royale
			if String(sel.get("tab", "br")) in MODOS_EM_BREVE:
				sel["tab"] = "br"
				sel["map"] = "Ilha Zona Morta"
				sel["team"] = "squad"
			# taxa de quadros: "Automática" virou o padrão. Quem estava em 60 (o padrão antigo) passa para ela uma vez;
			# quem tinha escolhido 30, 90 ou 120 continua como estava
			var ds: Dictionary = d.settings if d.get("settings") is Dictionary else {}
			if not ds.has("fps_auto_v"):
				settings["fps_auto_v"] = 1
				var fv = ds.get("fps_max", null)
				if fv == null:
					fv = 60 if bool(ds.get("fps60", true)) else 30
				settings["fps_max"] = 0 if int(fv) == 60 else int(fv)
		elif FileAccess.file_exists(_marca()):
			perfil_suspeito = "sem_assinatura"   # save estragado: o perfil vem da nuvem (o vazio não sobe por cima dela)
	elif FileAccess.file_exists(_marca()):
		perfil_suspeito = "sem_assinatura"       # save sumiu: o mesmo
	for k in ["menu_teste", "menu_teste_pos", "teste_res", "teste_hack"]:
		settings.erase(k)                        # restos da ferramenta de teste que saiu do jogo (0.99.182)
	_after_load()
	if perfil_suspeito == "assinatura" or perfil_suspeito == "copia":
		load("res://scripts/banimento.gd").banir_eu("perfil", 0, visto)

## assinatura do texto do perfil (hex)
static func assinar(txt: String) -> String:
	var k := ("dz-perfil|%d|" % PS_V + "q7Rv" + "e2Lk" + "|zm").sha256_buffer()
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, k, txt.to_utf8_buffer()).hex_encode()

## marca de que este celular já gravou um save assinado
static func _marca() -> String:
	return SAVE.get_basename() + ".dzp"

## confere a assinatura do perfil do save lido (muda d: fica o perfil que vale). Marca perfil_suspeito e devolve o
## que foi visto quando não bate ("" = tudo certo)
static func _conferir_assinatura(d: Dictionary) -> String:
	perfil_suspeito = ""
	var pt = d.get("pt")
	var ps = d.get("ps")
	if pt is String and ps is String and int(d.get("pv", 1)) != PS_V:
		perfil_suspeito = "sem_assinatura"      # assinado por outra versão do jogo (outra chave): vale a nuvem, sem ban
		return ""
	if pt is String and ps is String:
		var pd = JSON.parse_string(pt)
		if String(ps) != assinar(pt) or not (pd is Dictionary):
			perfil_suspeito = "assinatura"      # o texto do perfil foi mexido: ele não entra (o da nuvem vem no lugar)
			var id0 = (pd as Dictionary).get("id", "") if pd is Dictionary else ""
			d.erase("profile")
			return "assinatura do perfil não bate (ID do arquivo: %s)" % str(id0)
		var c = d.get("profile")
		d["profile"] = pd
		if c is Dictionary and c != pd:
			perfil_suspeito = "copia"           # mexeu na cópia das versões antigas: vale o perfil assinado
			return "cópia do perfil diferente da assinada"
		return ""
	if pt != null or ps != null:
		perfil_suspeito = "assinatura"          # metade da assinatura arrancada à mão
		d.erase("profile")
		return "assinatura do perfil pela metade"
	if FileAccess.file_exists(_marca()):
		perfil_suspeito = "sem_assinatura"      # já foi assinado e a assinatura sumiu: vale até a nuvem responder
	return ""

## o que roda depois de carregar um perfil (do arquivo ou o que veio da nuvem): números, ID novo e liberações
static func _after_load() -> void:
	_fix_ints()
	if profile.id == "":
		var c := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
		var s := ""
		for i in 6:
			s += c[randi() % c.length()]
		profile.id = "DZ-" + s
		save()
	# quem escolheu a feminina antiga (0.76 a 0.99.151) ficou com "char": "f" no perfil e joga de masculino desde que
	# ela saiu: com a personagem nova de volta todo mundo continua com o masculino (a troca é na tela de personagens).
	# Uma vez só: "char_v" fica no perfil (fora do PROFILE0, senão o perfil antigo da nuvem pulava a troca)
	if int(profile.get("char_v", 0)) < 1:
		profile["char"] = "m"
		profile["char_v"] = 1
		save()
	_grants()
	_grant_clothes()
	_grant_gun_skins()
	_grant_veh_skins()
	_grant_all()
	_veh_refunds()
	_clothes_refunds()
	_renames()

## o JSON devolve todo número como float e Array.has(3) não acha 3.0: as listas do que já foi resgatado (níveis do
## passe, missões e caixas das missões, patentes) voltam a ser int; sem isso, ao abrir o jogo de novo, o prêmio
## aparecia como não coletado e dava para pegar outra vez
static func _fix_ints() -> void:
	var B = profile.get("bp")
	if B is Dictionary:
		for k in ["gz", "gd"]:
			B[k] = ints(B.get(k))
	var M = profile.get("mis")
	if M is Dictionary:
		for t in M:
			if t == "tot" or not (M[t] is Dictionary):
				continue                     # em "tot", "box" é o contador de caixas saqueadas, não uma lista
			for k in ["got", "box"]:
				if M[t].has(k):
					M[t][k] = ints(M[t][k])
		# perfis salvos entre a 0.99.142 e a 0.99.144: o contador "box" dos totais virou lista e as missões
		# paravam de contar no fim da partida; o que não for número volta a zero
		var T = M.get("tot")
		if T is Dictionary:
			for k in T.keys():
				if not (T[k] is int or T[k] is float):
					T[k] = 0
	var R = profile.get("rank_claim")
	if R is Dictionary:
		for s in R:
			R[s] = ints(R[s])
	var C = profile.get("caixas")
	if C is Dictionary:
		for r in C:
			C[r] = int(C[r])

## lista com os números como int (o que não é número fica igual)
static func ints(v) -> Array:
	var out := []
	if v is Array:
		for x in v:
			out.append(int(x) if x is float else x)
	return out

## itens liberados à mão para contas específicas (pelo ID do jogador); entram uma vez só no inventário do passe
const GRANTS := {
	"DZ-ZCTVNP": [{"id": "s1_pq_marco", "t": "paraquedas", "name": "Paraquedas Marco Zero", "rar": "raro", "season": 1},
		{"id": "s1_cm_caveira", "t": "camiseta", "name": "Camiseta Mira Mortal", "rar": "epico", "season": 1},
		{"id": "s1_ca_exercito", "t": "calca", "name": "Calça Mata Fechada", "rar": "epico", "season": 1},
		{"id": "s1_pi_inferno", "t": "pintura", "name": "Buggy Inferno", "rar": "epico", "season": 1},
		{"id": "s1_pi_aurora", "t": "pintura", "name": "Avião Aurora", "rar": "lendario", "season": 1},
		{"id": "s1_cj_vortice", "t": "conjunto", "name": "Conjunto Supernova", "rar": "lendario", "season": 1},
		# temporária (17 dias a partir da liberação, já equipada): veh_skin.gd on_claim
		{"id": "s1_pi_reilobo_17d", "t": "pintura", "name": "Planador Rei Lobo (17 dias)", "rar": "lendario", "season": 1}],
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
			var d := (it as Dictionary).duplicate()
			if String(d.get("t", "")) == "pintura":
				load("res://scripts/veh_skin.gd").on_claim(d)      # skin temporária: começa a contar agora
			B.append(d)
			changed = true
	if changed:
		save()

## itens guardados no inventário do passe com o nome antigo
## (o prêmio do nível 195 era o Conjunto Vórtice Zero, que saiu do jogo: quem já pegou fica com o Supernova, que é o
## prêmio novo com o mesmo id)
const RENAMES := {"s1_cm_caveira": "Camiseta Mira Mortal", "s1_ca_exercito": "Calça Mata Fechada", "s1_cj_vortice": "Conjunto Supernova"}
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
	"DZ-ZCTVNP": ["camiseta_zona_vermelha", "camiseta_coroa", "short_cargo_areia", "calca_jogger_preta",
		"camiseta_neblina", "camiseta_mare", "camiseta_tinta", "bermuda_asfalto", "calca_trilha", "calca_indigo", "mochila1_pixel_rubro", "mochila2_magma", "mochila_nebulosa",
		"coturno_mata_fechada",
		"camiseta_spray_neon", "camiseta_gato_espaco", "camiseta_por_do_sol", "camiseta_pizza", "camiseta_dino", "camiseta_raio",
		"camiseta_olho", "camiseta_k7", "camiseta_bora", "camiseta_pichada", "camiseta_tiedye", "camiseta_xadrez", "camiseta_camo_rosa",
		"bermuda_respingo", "calca_camo_urbana", "bermuda_xadrez", "calca_agasalho_vermelha", "bermuda_tiedye", "calca_jeans_clara",
		"calca_pichada", "bermuda_limao",
		"oculos_redondo_cobre", "oculos_quadrado_grosso", "oculos_esportivo_espelhado", "oculos_hexagonal_dourado", "oculos_neon_festa",
		"oculos_tartaruga_oval", "mascara_pano_preta", "mascara_camuflada_selva", "bandana_rubra", "bandana_grafite", "respirador_tatico",
		# lote 3
		"conjunto_oficina", "conjunto_arte_rua", "conjunto_supernova", "camiseta_marinheiro", "camiseta_tigre_bordado",
		"camiseta_batida_neon", "calca_cargo_chumbo", "calca_camuflada_artica", "calca_aquarela_viva", "bota_duna", "bota_lunar",
		"oculos_aviador", "oculos_olho_gato", "oculos_visor_holograma", "mascara_tatica_areia", "mascara_demonio_rubro",
		"mascara_ciborgue", "mochila_trilha", "mochila_muro", "mochila_reator"],
}
static func _grant_clothes() -> void:
	var L: Array = CLOTHES_GRANTS.get(String(profile.id).to_upper(), [])
	if L.is_empty():
		return
	var C = profile.get("clothes", [])
	if not (C is Array):
		C = []
	var novos := []
	for id in L:
		if not (C as Array).has(id):
			(C as Array).append(id)
			novos.append(id)
	if novos.is_empty():
		return
	profile["clothes"] = C
	# calçado liberado agora já vai no pé de quem estava descalço (aparece na hora; dá para tirar no vestuário).
	# Cada calçado é feito para um corpo: vai para as roupas do personagem dele (a feminina guarda em "outfit_f")
	var OF = load("res://scripts/outfit.gd")
	for id in novos:
		var sid := String(id)
		if not (OF.SHOES as Dictionary).has(sid):
			continue
		var k := "outfit_f" if String(OF.genero(sid)) == "f" else "outfit"
		var o = profile.get(k, {})
		if o is Dictionary and String((o as Dictionary).get("shoes", "")) == "":
			(o as Dictionary)["shoes"] = sid
			profile[k] = o
	save()

## skins de arma liberadas à mão (para testar): entram em Game.profile.gun_skins uma vez só (para sempre, como se
## tivesse comprado na loja) e, nessa hora, já ficam equipadas na arma se ela estava sem skin
const GUN_SKIN_GRANTS := {
	"DZ-ZCTVNP": ["m4_labareda", "kar98_glacial"],
}
static func _grant_gun_skins() -> void:
	var L: Array = GUN_SKIN_GRANTS.get(String(profile.id).to_upper(), [])
	if L.is_empty():
		return
	var S: Dictionary = load("res://scripts/gun_skin.gd").SKINS
	var G = profile.get("gun_skins", [])
	if not (G is Array):
		G = []
	var E = profile.get("gun_skin", {})
	if not (E is Dictionary):
		E = {}
	var changed := false
	for id in L:
		if not S.has(id) or (G as Array).has(id):
			continue
		(G as Array).append(id)
		var w := String(S[id].w)
		if String((E as Dictionary).get(w, "")) == "":
			(E as Dictionary)[w] = id
		changed = true
	if changed:
		profile["gun_skins"] = G
		profile["gun_skin"] = E
		save()

## skins de veículo da loja liberadas à mão (para testar): entram em Game.profile.veh_bought uma vez só ("tipo:id")
const VEH_SKIN_GRANTS := {
	"DZ-ZCTVNP": ["paraquedas:bandeirada", "paraquedas:folia", "paraquedas:nebulosa", "paraquedas:magma"],
}
static func _grant_veh_skins() -> void:
	var L: Array = VEH_SKIN_GRANTS.get(String(profile.id).to_upper(), [])
	if L.is_empty():
		return
	var V = profile.get("veh_bought", [])
	if not (V is Array):
		V = []
	var changed := false
	for k in L:
		if not (V as Array).has(k):
			(V as Array).append(k)
			changed = true
	if changed:
		profile["veh_bought"] = V
		save()

## contas com TUDO liberado: roupas, calçados, conjuntos, mochilas, óculos e máscaras, skins de arma (comuns, raras e
## lendárias), skins de veículo e de paraquedas, chaveiros, gestos, o que só sai no passe e o Dead Pass da temporada. Fica para sempre
## (as temporárias viram permanentes) e o que está equipado não muda. Roda toda vez que o jogo abre: o que entrar
## no jogo depois já chega liberado. Estes IDs também são os admins do jogo (painel de admin, regras do Firestore).
## Só valem na conta dona deles: a conta confere no registro de IDs da nuvem (conta.gd registrar_id) e chama isto de
## novo; trocar o ID do perfil para um destes não libera nada
const ALL_ACCESS := ["DZ-ZCTVNP", "DZ-CZU34Y"]
static func _grant_all() -> void:
	var t := tree()
	var c: Node = t.root.get_node_or_null("Conta") if t and t.root else null
	if c == null or not bool(c.get("admin")) or String(c.get("id_conferido")) != String(profile.id).to_upper():
		return
	if _grant_everything():
		save()

## libera tudo no perfil carregado (sem salvar); devolve se mudou alguma coisa
static func _grant_everything() -> bool:
	var changed := false
	# roupas da loja (com dinheiro ou Moedas DZ)
	var OF = load("res://scripts/outfit.gd")
	var C = profile.get("clothes", [])
	if not (C is Array):
		C = []
	for id in OF.for_sale():
		if not (C as Array).has(id):
			(C as Array).append(id)
			changed = true
	profile["clothes"] = C
	# skins de arma: todas, como se tivesse comprado
	var GS = load("res://scripts/gun_skin.gd")
	var G = profile.get("gun_skins", [])
	if not (G is Array):
		G = []
	for id in GS.SKINS:
		if not (G as Array).has(id):
			(G as Array).append(id)
			changed = true
	profile["gun_skins"] = G
	# skins de veículo e de paraquedas da loja (dinheiro e Moedas DZ)
	var VS = load("res://scripts/veh_skin.gd")
	var V = profile.get("veh_bought", [])
	if not (V is Array):
		V = []
	for k in (VS.PRICE as Dictionary).keys() + (VS.PRICE_DZ as Dictionary).keys():
		if not (V as Array).has(k):
			(V as Array).append(k)
			changed = true
	profile["veh_bought"] = V
	# o que só sai no passe (roupa, pintura e paraquedas que a loja não vende): entra no inventário do passe com o
	# tipo, o nome e a raridade do prêmio
	var need := {}       # id do prêmio -> [tipo, nome, raridade]
	var cats := [[OF.SETS, "conjunto"], [OF.SHIRTS, "camiseta"], [OF.PANTS, "calca"], [OF.SHOES, "calcado"],
		[OF.BAGS, "mochila"], [OF.ACESS, "mascara"]]
	for cat in cats:
		var D: Dictionary = cat[0]
		for id in D:
			var it: Dictionary = D[id]
			if it.has("bp") and not (it.has("price") or it.has("dz")):
				need[String(it.bp)] = [String(cat[1]), String(it.get("name", id)), String(it.get("rar", "epico"))]
	for kind in VS.SKINS:
		for s in VS.SKINS[kind]:
			if (s as Array).size() >= 5:
				need[String(s[4])] = ["paraquedas" if kind == "paraquedas" else "pintura", String(s[1]), String(s[2])]
	var por_id := {}     # prêmio de cada temporada (o tipo e o nome certos)
	var SS: Array = load("res://scripts/battle_pass_seasons.gd").SEASONS
	for i in SS.size():
		for tr in ["zone", "dead"]:
			for e in SS[i][tr]:
				por_id[String(e.id)] = [String(e.t), String(e.name), String(e.rar), i + 1]
	if not (profile.get("bp_items") is Array):
		profile["bp_items"] = []
	var B: Array = profile["bp_items"]
	var tem := {}
	for b in B:
		if b is Dictionary:
			tem[String((b as Dictionary).get("id", ""))] = true
	for bp in need:
		if tem.has(bp):
			continue
		var e: Array = por_id.get(bp, need[bp] + [1])
		B.append({"id": String(bp), "t": String(e[0]), "name": String(e[1]), "rar": String(e[2]), "season": int(e[3])})
		changed = true
	# Dead Pass da temporada que está valendo
	var PD: Dictionary = load("res://scripts/battle_pass.gd").data()
	if not bool(PD.get("dead", false)):
		PD["dead"] = true
		changed = true
	# pets (as águias são vendidas na loja): a de fogo, nova, já fica equipada
	var PTS = load("res://scripts/pets.gd")
	if PTS.dar():
		changed = true
	if PTS.dar(PTS.AGUIA_FOGO, true):
		changed = true
	# chaveiros da mochila (todos são vendidos na loja)
	var CH = load("res://scripts/chaveiros.gd")
	for id in CH.ITENS:
		if CH.dar(String(id)):
			changed = true
	# gestos (emotes da roda: loja e passe); entram sozinhos na roda na próxima vez que ela abrir
	var EMO = load("res://scripts/emotes.gd")
	for id in EMO.LIST:
		if EMO.dar(String(id)):
			changed = true
	# gestos da águia (loja): entram sozinhos na roda dela
	var AGG = load("res://scripts/aguia_gestos.gd")
	for id in AGG.LIST:
		if AGG.dar(String(id)):
			changed = true
	# entradas na equipe (loja): a primeira fica equipada se nenhuma estiver
	var ENT = load("res://scripts/entradas.gd")
	for id in ENT.LIST:
		if ENT.dar(String(id)):
			changed = true
	if ENT.equipada() == "" and not ENT.owned().is_empty() and not profile.has("entrada"):
		profile["entrada"] = String(ENT.owned()[0])
		changed = true
	# DZ ROYALE: cartões para a equipe testar (uma vez só; scripts/dz_royale/dzr.gd)
	if load("res://scripts/dz_royale/dzr.gd").cartoes_teste():
		changed = true
	return changed

## skins de veículo que saíram da loja ("tipo:id" -> preço pago): somem da conta e quem comprou recebe o dinheiro
## de volta, uma vez só (as contas de teste de VEH_SKIN_GRANTS ganharam de graça: só some)
const VEH_REMOVED := {"paraquedas:melancia": 900, "paraquedas:granulado": 900, "paraquedas:arara": 1400,
	"paraquedas:onca": 1500, "paraquedas:amor": 1400, "paraquedas:paz": 1500, "paraquedas:esperanca": 1000,
	"paraquedas:uniao": 2000}
## roupas que saíram da loja (id -> Moedas DZ pagas): somem da conta e quem comprou recebe as moedas de volta, uma vez
## só. O que foi liberado de graça para uma conta (CLOTHES_FREE) só some
const CLOTHES_REMOVED := {"conjunto_ceifador": 1200, "conjunto_vortice": 1500}
const CLOTHES_FREE := {"DZ-ZCTVNP": ["conjunto_ceifador"]}
static func _clothes_refunds() -> void:
	var C = profile.get("clothes", [])
	if not (C is Array):
		return
	var free: Array = CLOTHES_FREE.get(String(profile.id).to_upper(), [])
	var back := 0
	var changed := false
	var o0 = profile.get("outfit", {})
	if o0 is Dictionary and String((o0 as Dictionary).get("set", "")) == "conjunto_vortice":
		(o0 as Dictionary)["set"] = "conjunto_supernova"     # o prêmio do passe (nível 195) agora é o Supernova
	for k in CLOTHES_REMOVED:
		var tinha := false
		while (C as Array).has(k):
			(C as Array).erase(k)
			tinha = true
		if tinha:
			changed = true
			if not free.has(k):
				back += int(CLOTHES_REMOVED[k])            # cada peça devolve o que custou, uma vez
	if not changed:
		return
	profile["clothes"] = C
	profile["dz"] = int(profile.get("dz", 0)) + back
	var o = profile.get("outfit", {})
	if o is Dictionary and CLOTHES_REMOVED.has(String((o as Dictionary).get("set", ""))):
		(o as Dictionary)["set"] = ""
	save()

static func _veh_refunds() -> void:
	var V = profile.get("veh_bought", [])
	if not (V is Array):
		return
	var back := 0
	var changed := false
	for k in VEH_REMOVED:
		if (V as Array).has(k):
			(V as Array).erase(k)
			changed = true
			if not VEH_SKIN_GRANTS.has(String(profile.id).to_upper()):
				back += int(VEH_REMOVED[k])
	if changed:
		profile["veh_bought"] = V
		profile.coins = int(profile.coins) + back
		save()

static func save() -> void:
	var dz := {"profile": profile, "sel": sel, "settings": settings}
	var assina := perfil_suspeito != "sem_assinatura"     # sem assinatura e ainda sem resposta da nuvem: continua sem
	if assina:
		var pt := JSON.stringify(profile)
		dz["pt"] = pt
		dz["ps"] = assinar(pt)
		dz["pv"] = PS_V
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(dz))
		f.close()
		if assina and not FileAccess.file_exists(_marca()):
			var m := FileAccess.open(_marca(), FileAccess.WRITE)
			if m:
				m.store_string("1")
				m.close()
	# conta Google: o perfil mudou, manda para a nuvem daqui a pouco (conta.gd)
	var t := tree()
	var c: Node = t.root.get_node_or_null("Conta") if t and t.root else null
	if c:
		c.salvou()

## troca o perfil inteiro sem trocar o dicionário (quem guardou Game.profile continua vendo o certo): o progresso
## que veio da conta Google, ou um perfil novo ({}: ID novo) ao sair da conta
static func set_profile(p: Dictionary) -> void:
	var ban = profile.get("ban")
	var perdao = profile.get("perdao")
	profile.clear()
	profile.merge(PROFILE0.duplicate(true))
	for k in p:
		profile[k] = p[k]
	if ban is Dictionary and not profile.has("ban"):
		profile["ban"] = ban          # banido continua banido com o perfil que veio da nuvem (ou com o perfil novo)
	# banimento que a equipe perdoou (banimento.gd perdoar): o perdão continua e o perfil antigo da nuvem que ainda
	# tinha esse banimento não bane de novo
	if perdao is Array and not (perdao as Array).is_empty():
		var l = profile.get("perdao")
		if not (l is Array):
			l = []
		for h in perdao:
			if not (l as Array).has(h):
				(l as Array).append(h)
		profile["perdao"] = l
	if profile.get("ban") is Dictionary and profile.get("perdao") is Array \
			and (profile.perdao as Array).has(String((profile.ban as Dictionary).get("h", ""))):
		profile.erase("ban")
	_after_load()
	save()

## qualidade gráfica escolhida: 0 Baixa · 1 Média · 2 Alta · 3 Ultra · 4 Extrema (graficos.gd). Automática (-1, o
## padrão) = Baixa no celular, Alta no computador
static func quality() -> int:
	if int(settings.quality) < 0:
		return 0 if OS.has_feature("mobile") else 2
	return clampi(int(settings.quality), 0, 4)

# ---------- troca de telas ----------
static var _volta: Node = null   # troca para o saguão em andamento (volta.gd)

## volta para o saguão sempre pela tela de carregamento (volta.gd): ela aparece na hora, a cena atual sai da memória
## por trás dela, o que só a partida usava é solto (memoria.gd) e o saguão carrega em segundo plano
static func go_lobby() -> void:
	if is_instance_valid(_volta) and not _volta.is_queued_for_deletion() and int(_volta.get("fase")) < 4:
		return                       # já está voltando (dois avisos de saída no mesmo instante); sumindo, pode voltar de novo
	_volta = load("res://scripts/volta.gd").new()
	_volta.name = "Transicao"
	tree().root.add_child.call_deferred(_volta)   # pode ser chamado no meio do _ready de uma cena

static func go_match() -> void:
	if music:
		music.loading()       # passa para o trecho instrumental da tela de carregamento
	tree().change_scene_to_file("res://scenes/Loading.tscn")

## Treinamento > Ilha de Passeio: abre só a ilha para passear e conversar com quem está nela, sem fila e sem
## relógio (o nome antigo, Ilha de Espera, ainda vale para quem tinha escolhido antes)
const ILHA_MAP := "Ilha de Passeio"
static func island_visit() -> bool:
	if String(sel.get("map", "")) == "Ilha de Espera":
		sel["map"] = ILHA_MAP
	return sel.tab == "tr" and String(sel.get("map", "")) == ILHA_MAP

# ---------- textos usados no lobby ----------
const TEAM_N := {"solo": "Solo", "duo": "Dupla", "trio": "Trio", "squad": "Squad", "3v3": "3 x 3", "4v4": "4 x 4", "1v1": "1 x 1", "2v2": "2 x 2"}
const TAB_N := {"br": "Battle Royale", "sq": "Contra Squad", "du": "Duelo", "tr": "Treinamento"}
## modos que aparecem na escolha de modo mas ainda não abrem: selo EM BREVE, sem confirmar e sem partida
const MODOS_EM_BREVE := ["du"]
static func mode_line() -> String:
	var s: String = TAB_N.get(sel.tab, "Battle Royale")
	if sel.tab != "tr":
		s += " · " + str(TEAM_N.get(sel.team, sel.team))
	if sel.tab == "br":
		s += " · " + ("Ranqueada" if sel.ranked else "Normal")
	return s

## limite de quadros: o escolhido nas configurações (30, 60, 90 ou 120; o celular para no que a tela dele aguenta) ou,
## na "Automática" (o padrão), 60, que vira 30 na partida quando o aparelho não segura 60 (visao.gd decide e guarda).
## A física roda no máximo 3 passos por quadro: num quadro lento o jogo não entra na espiral de ficar
## calculando física atrasada (o que derrubava ainda mais o FPS).
static var fps_auto_30 := false      # a partida decidiu 30 (só na partida; o saguão fica em 60)
static func fps_cap() -> int:
	var v := fps_escolha()
	if v <= 0:
		return 30 if fps_auto_30 else 60
	return v

## o que está nas configurações: 0 = Automática, ou 30, 60, 90, 120
static func fps_escolha() -> int:
	var v = settings.get("fps_max", null)
	if v == null:
		return 60 if settings.get("fps60", true) else 30
	return int(v)

## RITMO DOS QUADROS. Dois limitadores juntos (o limite de FPS do Godot dormindo até a hora do quadro + a sincronia
## vertical esperando a tela) brigavam: qualquer atraso no sono perdia a batida da tela e o quadro esperava a próxima.
## No computador: limite igual ou acima do que a tela mostra = só a sincronia da tela; abaixo = só o limite do jogo.
## No Android (modo gráfico do jogo) a sincronia com a tela fica SEMPRE ligada (o Godot só consegue desligar no
## Vulkan): numa tela de 90 Hz com limite de 60 cada quadro aparecia por 1 ou 2 batidas da tela (11 e 22 ms,
## alternando) e a imagem dava trancos mesmo com 60 no marcador. Agora o jogo pede ao Android a taxa da tela igual
## ao limite (60 Hz para 60 FPS, como os outros jogos fazem; o sistema troca a tela enquanto o jogo está aberto) e,
## com a tela já na taxa certa, só a sincronia da tela manda (cada quadro exatamente uma batida).
static var screen_hz := 0          # taxa da tela agora (o painel de desempenho mostra)
static var _hz_t := 0
static func apply_fps() -> void:
	_ask_hz(fps_cap())
	_pace()
	Engine.max_physics_steps_per_frame = 3

static func _pace() -> void:
	var cap := fps_cap()
	var hz := roundi(DisplayServer.screen_get_refresh_rate())
	if hz <= 0:
		hz = 60
	screen_hz = hz
	if cap >= hz - 2:
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		Engine.max_fps = cap
		if OS.get_name() != "Android":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

## a tela troca de taxa um pouco depois do pedido (e o sistema pode mudar sozinho): confere de vez em quando
static func pace_tick() -> void:
	var now := Time.get_ticks_msec()
	if now - _hz_t < 1000:
		return
	_hz_t = now
	if roundi(DisplayServer.screen_get_refresh_rate()) != screen_hz:
		_pace()

## pede ao Android a taxa da tela (Surface.setFrameRate, Android 11+): 30 e 60 FPS = 60 Hz; 90/120 = o próprio
## valor. Sem o recurso (Android antigo, computador) não faz nada; erro do lado do Java não derruba o jogo.
static func _ask_hz(cap: int) -> void:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return
	var rt = Engine.get_singleton("AndroidRuntime")
	var act = rt.call("getActivity")
	if act == null or not act.call("has_java_method", "getGodot"):
		return
	var gd = act.call("getGodot")
	if gd == null or not gd.call("has_java_method", "getRenderView"):
		return
	var rv = gd.call("getRenderView")
	if rv == null or not rv.call("has_java_method", "getView"):
		return
	var sv = rv.call("getView")
	if sv == null or not sv.call("has_java_method", "getHolder"):
		return
	var sh = sv.call("getHolder")
	if sh == null or not sh.call("has_java_method", "getSurface"):
		return
	var sf = sh.call("getSurface")
	if sf == null or not sf.call("has_java_method", "setFrameRate") or not bool(sf.call("isValid")):
		return
	sf.call("setFrameRate", float(60 if cap <= 60 else cap), 0)      # 0 = FRAME_RATE_COMPATIBILITY_DEFAULT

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
