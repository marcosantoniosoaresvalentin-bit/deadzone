extends RefCounted
## Línguas do jogo. O texto do código (em português) é a chave; res://lang/<código>.json traz a tradução
## e scripts/lang_tr.gd faz a procura. Labels, botões e textos 3D se traduzem sozinhos; textos montados
## (formatos com %s/%d) e desenhados (draw_string) passam por Game.t().
## Game.settings.lang guarda a escolha do jogador; vazio = usa a língua do celular (se o jogo tiver).

const LANGS := [
	["pt", "Português (Brasil)"], ["en", "English"], ["es", "Español"], ["fr", "Français"],
	["id", "Bahasa Indonesia"], ["vi", "Tiếng Việt"], ["ru", "Русский"], ["tr", "Türkçe"]]

static var atual := "pt"
static var _tr: Translation = null
## nomes de jogadores (o próprio, amigos, equipe, quem está na partida): ficam como estão em qualquer língua
## ("Lobo" não vira "Wolf"), sozinhos ou dentro de frases ("Lobo te convidou para a equipe")
static var nomes := {}

static func nome(s) -> void:
	if not (s is String or s is StringName):
		return
	var n := String(s).strip_edges()
	if n.length() < 2 or nomes.has(n) or n.to_lower() == n.to_upper() or n == "Jogador":    # "Jogador": nome padrão
		return
	nomes[n] = true
	nomes[n.to_upper()] = true
	if _tr:
		_tr.call("esquece")

static func tem(code: String) -> bool:
	for l in LANGS:
		if l[0] == code:
			return true
	return false

## língua a usar: --lang=xx (testes), a escolhida nas Configurações ou a do celular (celular numa língua
## que o jogo não tem: inglês)
static func escolhida() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			var c0 := a.substr(7)
			if tem(c0):
				return c0
	var c := String(Game.settings.get("lang", ""))
	if tem(c):
		return c
	c = OS.get_locale_language()
	if c == "in":                    # Android antigo chama o indonésio de "in"
		c = "id"
	return c if tem(c) else "en"

static func ligar(code := "") -> void:
	if code == "":
		code = escolhida()
	if _tr:
		TranslationServer.remove_translation(_tr)
		_tr = null
	var coleta := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang-coleta="):
			coleta = a.substr(14)
	atual = code
	nome(Game.profile.get("name", ""))
	if coleta != "":
		# testes: tradução "igual" com todas as chaves; o que aparecer na tela sem chave fica anotado
		var d0 = JSON.parse_string(FileAccess.get_file_as_string(coleta))
		var t0 = load("res://scripts/lang_tr.gd").new()
		t0.coleta = true
		t0.nomes = nomes
		t0.carregar("en", d0 if d0 is Dictionary else {})
		_tr = t0
		TranslationServer.add_translation(t0)
		TranslationServer.set_locale("en")
		return
	if code != "pt":
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://lang/%s.json" % code))
		if d is Dictionary:
			var t = load("res://scripts/lang_tr.gd").new()
			t.nomes = nomes
			t.carregar(code, d)
			_tr = t
			TranslationServer.add_translation(t)
		else:
			atual = "pt"
	TranslationServer.set_locale("pt_BR" if atual == "pt" else atual)

## Configurações: o jogador escolheu outra língua
static func trocar(code: String) -> void:
	Game.settings["lang"] = code
	Game.save()
	ligar(code)

## testes: textos que apareceram sem tradução
static func faltaram() -> Array:
	if _tr and _tr.get("coleta"):
		return (_tr.get("faltou") as Dictionary).keys()
	return []
