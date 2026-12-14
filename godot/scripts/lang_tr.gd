extends Translation
## Tradução do jogo para uma língua (quem escolhe e liga é scripts/lang.gd).
## A chave é o próprio texto em português, do jeito que está no código. Além do texto igual, acha:
##  - textos com números: "NÍVEL 12" usa a chave "NÍVEL %d" (os números voltam no mesmo lugar);
##  - textos de várias linhas ou com partes "  ·  ": cada pedaço sozinho;
##  - textos montados no código: começo ("Motivo: " + nome) ou fim (nome + " te convidou para a equipe");
##  - texto em MAIÚSCULAS feito com to_upper() de uma chave normal.
## O resultado fica guardado (cache): cada texto só é procurado uma vez.

const M := "\u0001"          # marca de número (no lugar de %d, %s e dos números do texto)

var _exato := {}             # texto -> tradução
var _num := {}               # texto com os números trocados por M -> tradução com M
var _mai := {}               # TEXTO EM MAIÚSCULAS -> TRADUÇÃO EM MAIÚSCULAS
var _pre: Array = []         # [começo, tradução] (chaves que terminam com espaço)
var _suf: Array = []         # [fim, tradução] (chaves que começam com espaço)
var _cache := {}
var _re_num: RegEx
var _re_fmt: RegEx
var _re_tag: RegEx           # uma tag que abre: "[center]", "[color=#fff]"
var coleta := false          # testes: guarda os textos que apareceram e não têm tradução
var faltou := {}
var nomes := {}              # nomes de jogadores (lang.gd): ficam como estão, sozinhos ou dentro de frases

func _init() -> void:
	_re_num = RegEx.create_from_string("\\[[^\\]]*\\]|\\d+(?:[.,]\\d+)*")
	_re_fmt = RegEx.create_from_string("\\[[^\\]]*\\]|%%|%[-+ 0#]*\\d*(?:\\.\\d+)?[sdifxXeEgGc]|\\d+(?:[.,]\\d+)*")
	_re_tag = RegEx.create_from_string("\\[([a-z_]+)(?:=[^\\]]*)?\\]")

## d: {texto em português: tradução}
func carregar(code: String, d: Dictionary) -> void:
	locale = code
	for k in d:
		var v = d[k]
		if not (k is String and v is String) or k == "":
			continue
		_add(k, v)
		var ks: String = k.strip_edges()
		if ks != k and ks != "" and not _exato.has(ks):
			_add(ks, (v as String).strip_edges())
		# "VITÓRIA  ·  " (pedaço que vai antes de outro): também sem o separador
		var kc := ks.trim_suffix("·").trim_prefix("·").strip_edges()
		if kc != ks and kc != "" and not _exato.has(kc):
			_add(kc, (v as String).strip_edges().trim_suffix("·").trim_prefix("·").strip_edges())
		if k.ends_with(" ") and ks != "":
			_pre.append([k, v])
		elif k.begins_with(" ") and ks != "":
			_suf.append([k, v])
	_pre.sort_custom(func(a, b): return String(a[0]).length() > String(b[0]).length())
	_suf.sort_custom(func(a, b): return String(a[0]).length() > String(b[0]).length())

func _add(k: String, v: String) -> void:
	_exato[k] = v
	if not _tem_letra(k):
		return
	var nk := _norm_chave(k)
	if nk.contains(M):
		var nv := _norm_chave(v)
		if nk.count(M) == nv.count(M) and not _num.has(nk):
			_num[nk] = nv
	if not k.contains("%") and not k.contains("[") and k != k.to_upper():
		var ku := k.to_upper()
		if not _exato.has(ku) and not _mai.has(ku):
			_mai[ku] = _maiusculas(v)

func _maiusculas(v: String) -> String:
	if locale == "tr":
		v = v.replace("i", "İ").replace("ı", "I")
	return v.to_upper()

func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var s := String(src_message)
	if s.length() < 2:
		return &""
	var c = _cache.get(s)
	if c != null:
		return c
	var r := _xl(s, 0)
	var out: StringName = StringName(r) if r != "" else &""
	if _cache.size() > 6000:
		_cache.clear()
	_cache[s] = out
	if coleta and r == "" and _tem_letra(s):
		faltou[s] = true
	return out

## chegou nome novo de jogador: o que já foi procurado volta a ser procurado
func esquece() -> void:
	_cache.clear()

func _get_plural_message(src_message: StringName, _src_plural: StringName, _n: int, context: StringName) -> StringName:
	return _get_message(src_message, context)

## "" = sem tradução
func _xl(s: String, fundo: int) -> String:
	if nomes.has(s):
		return ""
	var e = _exato.get(s)
	if e != null:
		return e
	if not _tem_letra(s):
		return ""
	var t := s.strip_edges()
	if t != s:
		if t == "":
			return ""
		var rt := _xl(t, fundo + 1)
		if rt == "":
			return ""
		var a := s.find(t)
		return s.substr(0, a) + rt + s.substr(a + t.length())
	# rich text: "[center]" + texto + "[/center]" -> traduz o texto de dentro (só as tags do começo que
	# fecham no fim, na ordem certa: "[center]Último [color=..]de pé![/color][/center]")
	if s.begins_with("[") and s.ends_with("]"):
		var abre: Array = []                 # [onde a tag termina, nome]
		var i := 0
		while true:
			var m := _re_tag.search(s, i)
			if m == null or m.get_start() != i:
				break
			abre.append([m.get_end(), m.get_string(1)])
			i = m.get_end()
		var fim := s.length()
		var k := 0
		for a in abre:
			var fe := "[/" + String(a[1]) + "]"
			if fim - fe.length() >= int(a[0]) and s.substr(fim - fe.length(), fe.length()) == fe:
				fim -= fe.length()
				k += 1
			else:
				break
		if k > 0:
			var ini: int = int(abre[k - 1][0])
			if fim > ini:
				var rm := _xl(s.substr(ini, fim - ini), fundo + 1)
				if rm != "":
					return s.substr(0, ini) + rm + s.substr(fim)
	var nums: Array = []
	var n := _norm_texto(s, nums)
	if not nums.is_empty():
		var tn = _num.get(n)
		if tn != null:
			var p := _preenche(tn, nums)
			if p != "":
				return p
	var mu = _mai.get(s)
	if mu != null:
		return mu
	if fundo > 4:
		return ""
	# texto montado no código: começo ("Motivo: " + ...) ou fim (... + " te convidou para a equipe")
	for pr in _pre:
		if s.begins_with(pr[0]):
			var resto := s.substr(String(pr[0]).length())
			var rr := _xl(resto, fundo + 1)
			return String(pr[1]) + (rr if rr != "" else resto)
	for sf in _suf:
		if s.ends_with(sf[0]):
			var resto2 := s.substr(0, s.length() - String(sf[0]).length())
			var rr2 := _xl(resto2, fundo + 1)
			return (rr2 if rr2 != "" else resto2) + String(sf[1])
	for sep in ["\n", "  ·  ", " · ", "  |  ", " | "]:
		if s.contains(sep):
			var parts := s.split(sep)
			var out := PackedStringArray()
			var ok := false
			var i := 0
			while i < parts.size():
				# pedaços vizinhos que juntos são uma chave ("a · b" traduzido inteiro) vêm primeiro
				var j := mini(parts.size() - 1, i + 3)
				var rj := ""
				while j > i:
					rj = _xl(sep.join(parts.slice(i, j + 1)), 5)
					if rj != "":
						break
					j -= 1
				if j > i:
					out.append(rj)
					ok = true
				else:
					var rp := _xl(parts[i], fundo + 1)
					if rp != "":
						ok = true
					out.append(rp if rp != "" else parts[i])
				i = j + 1
			if ok:
				return sep.join(out)
			break
	return ""

func _tem_letra(s: String) -> bool:
	return s.to_lower() != s.to_upper()

## texto da tela: números viram M (guardados em nums, na ordem); as tags [..] ficam como estão
func _norm_texto(s: String, nums: Array) -> String:
	var out := ""
	var i := 0
	for m in _re_num.search_all(s):
		out += s.substr(i, m.get_start() - i)
		var g := m.get_string()
		if g.begins_with("["):
			out += g
		else:
			out += M
			nums.append(g)
		i = m.get_end()
	return out + s.substr(i)

## chave ou tradução: %d, %s e números viram M; "%%" vira "%"
func _norm_chave(s: String) -> String:
	var out := ""
	var i := 0
	for m in _re_fmt.search_all(s):
		out += s.substr(i, m.get_start() - i)
		var g := m.get_string()
		if g.begins_with("["):
			out += g
		elif g == "%%":
			out += "%"
		else:
			out += M
		i = m.get_end()
	return out + s.substr(i)

func _preenche(tmpl: String, nums: Array) -> String:
	var parts := tmpl.split(M)
	if parts.size() - 1 != nums.size():
		return ""
	var out := parts[0]
	for i in nums.size():
		out += String(nums[i]) + parts[i + 1]
	return out
