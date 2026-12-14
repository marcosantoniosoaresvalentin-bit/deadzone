## NOVIDADES (cards que aparecem ao entrar no jogo). Só dados: para uma novidade nova basta
## acrescentar um item em cards(). Campos:
##  - tag: faixa pequena em cima (ex.: "NOVA TEMPORADA"); title: nome grande; text: descrição curta;
##  - img: ilustração (res://assets/ui/novidades/...); cta: texto do botão;
##  - go: função do lobby que o botão abre ("_pass", "_characters", "_friends", "_shop", "_missions"...).
extends RefCounted

const BP := preload("res://scripts/battle_pass.gd")

static func cards() -> Array:
	var out := []
	# 1) passe de batalha: o que vem no DEAD PASS (pago) da temporada atual
	var all: Array = BP.SEASONS_DATA.SEASONS
	var s: Dictionary = all[BP.season_index() % all.size()]
	var dead: Array = s.get("dead", [])
	var top := []
	for i in range(dead.size() - 1, -1, -1):
		if String(dead[i].rar) == "lendario" and top.size() < 3:
			top.append(String(dead[i].name))
	var tx := "Níveis 101 a 200 com prêmios exclusivos"
	if top.size() > 0:
		tx += ": " + ", ".join(top)
	tx += Game.t(". Libere por %d Moedas DZ.") % BP.DEAD_PRICE
	out.append({"tag": "NOVA TEMPORADA", "title": "DEAD PASS", "sub": String(s.get("name", "")),
		"text": tx, "img": "res://assets/ui/novidades/passe.png", "cta": "ENTRAR NO PASSE", "go": "_pass"})
	# 2) personagem feminina (só quando ela está no jogo: DZChar.KINDS)
	if "f" in DZChar.KINDS:
		out.append({"tag": "NOVIDADE", "title": "NOVA PERSONAGEM", "sub": "",
			"text": "A primeira personagem feminina chegou. Escolha com quem você quer jogar na tela de personagens.",
			"img": "res://assets/ui/novidades/personagem.png", "cta": "VER PERSONAGENS", "go": "_characters"})
	# 3) amigos
	out.append({"tag": "NOVIDADE", "title": "AMIGOS", "sub": "",
		"text": "Tela de amigos nova: convide para a equipe, responda pedidos e encontre quem jogou com você.",
		"img": "res://assets/ui/novidades/amigos.png", "cta": "ABRIR AMIGOS", "go": "_friends"})
	return out
