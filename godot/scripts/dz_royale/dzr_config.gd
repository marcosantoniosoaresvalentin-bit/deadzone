## DZ ROYALE — configuração: preços dos baús, chances (por categoria), durações dos prêmios temporários, quantidades
## de cartões, baús ativos, destaques, limites e datas do evento.
##  - Vem do arquivo do jogo (dzr_config.json, ao lado deste script) ou, se a equipe mudou na nuvem (Firestore
##    config/dz_royale, campo de texto "json" com o mesmo formato), da cópia guardada em user://dzr_config.json
##    (conta.gd dzr_ler baixa ao entrar). Mudar na nuvem não precisa de atualização do jogo.
##  - Tudo é conferido antes de usar: cada tabela de chances soma 100% exatos (até 2 casas decimais), nada negativo,
##    durações e quantidades com pesos que somam 100, itens com raridade válida. Configuração da nuvem com qualquer
##    erro é ignorada (fica a do jogo); se até a do jogo tiver erro, o DZ ROYALE fica fechado (nunca sorteia errado).
##  - "versao" vai gravada em cada abertura do histórico (qual tabela valeu naquele sorteio).
extends RefCounted

const ARQ := "res://scripts/dz_royale/dzr_config.json"
const NUVEM := "user://dzr_config.json"
const CATS := ["roupas", "armas", "veiculos"]
const RARS := ["comum", "incomum", "raro", "epico", "lendario", "mitico"]
## tudo o que pode sair de um baú: as 6 raridades de item, cartões comuns, cartão transformado e sem recompensa
const SAIDAS := ["comum", "incomum", "raro", "epico", "lendario", "mitico", "cartoes", "transformado", "nada"]

static var _cfg: Dictionary = {}
static var _lido := false
static var origem := ""                # "jogo", "nuvem" ou "" (nenhuma válida: fechado)
static var erros: Array = []           # erros da última configuração recusada (para o teste e o log)

## a configuração em uso ({} = nenhuma válida)
static func dados() -> Dictionary:
	if not _lido:
		carregar()
	return _cfg

static func carregar() -> void:
	_lido = true
	_cfg = {}
	origem = ""
	erros = []
	if FileAccess.file_exists(NUVEM):
		var n = _ler(NUVEM)
		var en := validar(n)
		if en.is_empty():
			_cfg = n
			origem = "nuvem"
			return
		erros = en
	var b = _ler(ARQ)
	var eb := validar(b)
	if eb.is_empty():
		_cfg = b
		origem = "jogo"
	else:
		erros = eb
		push_warning("DZ ROYALE: configuração do jogo com erro: %s" % str(eb.slice(0, 3)))

## texto que veio da nuvem ("" = a equipe não mudou nada: vale o arquivo do jogo). Só grava se estiver tudo certo.
static func da_nuvem(txt: String) -> bool:
	if txt.strip_edges() == "":
		if FileAccess.file_exists(NUVEM):
			DirAccess.remove_absolute(NUVEM)
			carregar()
		return true
	var d = JSON.parse_string(txt)
	var e := validar(d)
	if not e.is_empty():
		push_warning("DZ ROYALE: configuração da nuvem recusada: %s" % str(e.slice(0, 3)))
		return false
	var f := FileAccess.open(NUVEM, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	carregar()
	return true

static func _ler(caminho: String):
	if not FileAccess.file_exists(caminho):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(caminho))

# ---------------- números ----------------
## porcentagem em centésimos (12.5 -> 1250): as contas de chance são todas inteiras (sem erro de arredondamento)
static func bp(x) -> int:
	return roundi(float(x) * 100.0)

static func _numero(x) -> bool:
	return x is float or x is int

## número >= 0 com no máximo 2 casas decimais
static func _pct_ok(x) -> bool:
	if not _numero(x) or float(x) < 0.0 or float(x) > 100.0:
		return false
	return absf(float(x) * 100.0 - roundf(float(x) * 100.0)) < 0.0001

## lista de [valor inteiro, peso %] com pesos que somam 100 (durações em dias, quantidades de cartões)
static func _pesos_ok(L, minimo: int, maximo: int) -> bool:
	if not (L is Array) or (L as Array).is_empty():
		return false
	var soma := 0
	var algum := false
	for p in L:
		if not (p is Array) or (p as Array).size() != 2 or not _numero(p[0]) or not _pct_ok(p[1]):
			return false
		if float(p[0]) != floorf(float(p[0])) or int(p[0]) < minimo or int(p[0]) > maximo:
			return false
		soma += bp(p[1])
		algum = algum or bp(p[1]) > 0
	return soma == 10000 and algum

static func _data_ok(s) -> bool:
	if not (s is String):
		return false
	if s == "":
		return true
	var re := RegEx.create_from_string("^\\d{4}-\\d{2}-\\d{2}(T\\d{2}:\\d{2}(:\\d{2})?)?$")
	return re.search(s) != null

## data da configuração (hora de Brasília) em segundos Unix; 0 = sem data
static func data_unix(s: String) -> int:
	if s == "":
		return 0
	var t := s if s.length() > 10 else s + "T00:00:00"
	if t.length() == 16:
		t += ":00"
	return int(Time.get_unix_time_from_datetime_string(t)) + 3 * 3600

# ---------------- conferência ----------------
## devolve a lista de erros (vazia = pode usar)
static func validar(d) -> Array:
	var e := []
	if not (d is Dictionary):
		return ["não é um objeto JSON"]
	if not (d.get("versao") is String) or String(d.versao).strip_edges() == "":
		e.append("versao vazia")
	for k in ["ativo", "animacoes", "sem_premio", "excluir_permanentes"]:
		if d.has(k) and not (d[k] is bool):
			e.append(k + " precisa ser true/false")
	for k in ["limite_dia", "intervalo_ms"]:
		if d.has(k) and (not _numero(d[k]) or float(d[k]) < 0):
			e.append(k + " inválido")
	var por = d.get("comuns_por_transformado", 0)
	if not _numero(por) or int(por) < 2 or int(por) > 100 or float(por) != floorf(float(por)):
		e.append("comuns_por_transformado inválido (2 a 100)")
	if d.has("repetido") and not (String(d.repetido) in ["somar", "maior"]):
		e.append("repetido precisa ser somar ou maior")
	for k in ["inicio", "fim"]:
		if not _data_ok(d.get(k, "")):
			e.append(k + " precisa ser AAAA-MM-DD ou AAAA-MM-DDTHH:MM")
	var B = d.get("baus")
	if not (B is Dictionary):
		e.append("baus ausente")
	else:
		for c in CATS:
			var b = B.get(c)
			if not (b is Dictionary):
				e.append("baus." + c + " ausente")
				continue
			if not (b.get("ativo") is bool):
				e.append("baus." + c + ".ativo inválido")
			for k in ["cartoes", "dinheiro"]:
				var v = b.get(k)
				if not _numero(v) or float(v) < 0 or float(v) != floorf(float(v)):
					e.append("baus.%s.%s inválido" % [c, k])
			if _numero(b.get("cartoes")) and int(b.get("cartoes")) > 10:
				e.append("baus." + c + ".cartoes no máximo 10")
			if int(b.get("cartoes", 0)) <= 0 and int(b.get("dinheiro", 0)) <= 0:
				e.append("baus." + c + " sem nenhuma forma de abrir")
	var T = d.get("tabelas")
	if not (T is Dictionary):
		e.append("tabelas ausente")
	else:
		for c in CATS:
			var t = T.get(c)
			if not (t is Dictionary):
				e.append("tabelas." + c + " ausente")
				continue
			var soma := 0
			for k in SAIDAS:
				if not _pct_ok(t.get(k)):
					e.append("tabelas.%s.%s inválido (0 a 100, até 2 casas)" % [c, k])
				else:
					soma += bp(t[k])
			for k in t:
				if not (String(k) in SAIDAS):
					e.append("tabelas.%s.%s não existe" % [c, k])
			if soma != 10000:
				e.append("tabelas.%s soma %.2f%% (precisa ser 100%%)" % [c, soma / 100.0])
	var D = d.get("duracoes")
	if not (D is Dictionary):
		e.append("duracoes ausente")
	else:
		for r in RARS:
			if not _pesos_ok(D.get(r), 1, 365):
				e.append("duracoes." + r + " inválido (dias 1 a 365, pesos somando 100)")
	if not _pesos_ok(d.get("qtd_cartoes"), 1, 50):
		e.append("qtd_cartoes inválido")
	if not _pesos_ok(d.get("qtd_transformado"), 1, 10):
		e.append("qtd_transformado inválido")
	var F = d.get("fontes", {})
	if not (F is Dictionary):
		e.append("fontes inválido")
	else:
		for k in F:
			if not _numero(F[k]) or int(F[k]) < 0 or int(F[k]) > 10:
				e.append("fontes." + String(k) + " inválido (0 a 10)")
	var I = d.get("itens", {})
	if not (I is Dictionary):
		e.append("itens inválido")
	else:
		for k in I:
			var it = I[k]
			if not (it is Dictionary):
				e.append("itens." + String(k) + " inválido")
				continue
			if it.has("ativo") and not (it.ativo is bool):
				e.append("itens." + String(k) + ".ativo inválido")
			if it.has("peso") and (not _numero(it.peso) or float(it.peso) < 0 or float(it.peso) > 1000):
				e.append("itens." + String(k) + ".peso inválido")
			if it.has("rar") and not (String(it.rar) in RARS):
				e.append("itens." + String(k) + ".rar inválida")
			if it.has("dias") and not _pesos_ok(it.dias, 1, 365):
				e.append("itens." + String(k) + ".dias inválido")
	var X = d.get("destaques", {})
	if not (X is Dictionary):
		e.append("destaques inválido")
	else:
		for c in X:
			if not (String(c) in CATS) or not (X[c] is Array):
				e.append("destaques." + String(c) + " inválido")
	return e

# ---------------- leitura fácil ----------------
static func ok() -> bool:
	return not dados().is_empty()

static func bau(cat: String) -> Dictionary:
	var B = dados().get("baus", {})
	return B.get(cat, {}) if B is Dictionary else {}

static func por_transformado() -> int:
	return int(dados().get("comuns_por_transformado", 5))

static func versao() -> String:
	return String(dados().get("versao", ""))

static func animacoes() -> bool:
	return bool(dados().get("animacoes", true))

static func item_cfg(k: String) -> Dictionary:
	var I = dados().get("itens", {})
	var it = I.get(k, {}) if I is Dictionary else {}
	return it if it is Dictionary else {}

static func fonte(k: String) -> int:
	var F = dados().get("fontes", {})
	return int(F.get(k, 0)) if F is Dictionary else 0
