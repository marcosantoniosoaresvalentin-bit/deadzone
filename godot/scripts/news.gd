## NOVIDADES (carrossel da tela de carregamento: scripts/novidades_carga.gd). Só dados: para uma novidade nova basta
## acrescentar um item em cards(). Campos:
##  - tag: faixa pequena em cima (ex.: "NOVA TEMPORADA"); title: nome grande; sub: linha embaixo do nome (opcional);
##  - text: descrição curta;
##  - banner: arte 2:1 do card inteiro (res://assets/ui/novidades/banner_*.jpg; o assunto à esquerda, o texto fica
##    à direita); img: ilustração antiga recortada, usada só quando não há banner.
extends RefCounted

const BP := preload("res://scripts/battle_pass.gd")

static func cards() -> Array:
	var out := []
	# 0) DZ ROYALE (cartões, transformação e baús; só com a arte pronta)
	if ResourceLoader.exists("res://assets/ui/novidades/banner_dz_royale.jpg"):
		out.append({"tag": "NOVIDADE", "title": "DZ ROYALE", "sub": "",
			"text": "Transforme 5 Cartões DZ Comuns em 1 Cartão DZ Transformado e abra baús de roupas, skins de armas e de veículos. As chances aparecem antes de cada abertura.",
			"banner": "res://assets/ui/novidades/banner_dz_royale.jpg"})
	# 1) passe de batalha: o que vem no DEAD PASS (pago) da temporada atual
	var all: Array = BP.SEASONS_DATA.SEASONS
	var s: Dictionary = all[BP.season_index() % all.size()]
	var dead: Array = s.get("dead", [])
	var top := []
	for i in range(dead.size() - 1, -1, -1):
		if String(dead[i].rar) == "lendario" and top.size() < 3:
			top.append(Game.t(String(dead[i].name)))
	var tx := Game.t("Níveis 101 a 200 com prêmios exclusivos")
	if top.size() > 0:
		tx += ": " + ", ".join(top)
	tx += Game.t(". Libere por %d Moedas DZ.") % BP.DEAD_PRICE
	out.append({"tag": "NOVA TEMPORADA", "title": "DEAD PASS", "sub": String(s.get("name", "")),
		"text": tx, "banner": "res://assets/ui/novidades/banner_passe.jpg", "img": "res://assets/ui/novidades/passe.png"})
	# 2) personagem feminina (só quando ela está no jogo: DZChar.KINDS)
	if "f" in DZChar.KINDS:
		var cf := {"tag": "NOVIDADE", "title": "NOVA PERSONAGEM", "sub": "",
			"text": "A primeira personagem feminina chegou. Escolha com quem você quer jogar na tela de personagens.",
			"img": "res://assets/ui/personagens/f.png"}      # a foto dela da tela de personagens (sem banner próprio)
		if ResourceLoader.exists("res://assets/ui/novidades/banner_personagem.jpg"):
			cf["banner"] = "res://assets/ui/novidades/banner_personagem.jpg"     # arte da personagem nova (2:1)
		out.append(cf)
	# 3) amigos
	out.append({"tag": "NOVIDADE", "title": "AMIGOS", "sub": "",
		"text": "Tela de amigos nova: convide para a equipe, responda pedidos e encontre quem jogou com você.",
		"banner": "res://assets/ui/novidades/banner_amigos.jpg", "img": "res://assets/ui/novidades/amigos.png"})
	# 4) ranking por patente (só com a arte pronta)
	if ResourceLoader.exists("res://assets/ui/novidades/banner_ranking.jpg"):
		out.append({"tag": "NOVIDADE", "title": "RANKING", "sub": "",
			"text": "Suba de patente na Ranqueada: os 10 primeiros a chegar na última patente ganham caixas de prêmios, e o Top 3 leva prêmios lendários.",
			"banner": "res://assets/ui/novidades/banner_ranking.jpg"})
	return out
