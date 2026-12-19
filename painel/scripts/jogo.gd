## O QUE O PAINEL SABE DO JOGO: patentes, categorias de banimento, motivos automáticos, línguas, e as ações da equipe
## gravadas nos mesmos documentos que o jogo lê (bans, correio, avisos, suporte). Tudo igual ao jogo
## (godot/scripts/banimento.gd, conta.gd, presentes.gd, ranks.gd, rank_temporada.gd).
extends RefCounted

const NV = preload("res://scripts/nuvem.gd")

# ---------------- patentes (ranks.gd e rank_temporada.gd) ----------------
const TIERS := ["Recruta", "Combatente", "Operador", "Veterano", "Especialista", "Elite", "Comandante", "Lenda",
	"Mito", "Dead Lord"]
const ROMAN := ["I", "II", "III", "IV", "V"]
const COLS := [Color("c9a06a"), Color("8fd14f"), Color("4fb3e8"), Color("e8c24f"), Color("a678ff"), Color("ff4d4d"),
	Color("5b9bff"), Color("3fd08a"), Color("b070ff"), Color("ffc23a")]
const NEED_TEMP := [60, 70, 80, 90, 100, 110, 120, 130, 140, 150, 160, 170, 180, 190, 200, 210, 220, 230, 240, 250,
	260, 270, 280, 290, 300, 320, 340, 360, 380, 400, 420, 440, 460, 480, 500, 530, 560, 590, 620, 650,
	680, 710, 740, 770, 800, 850, 900, 950, 1000]

static func patente(lv: int) -> String:
	lv = clampi(lv, 1, 50)
	return "%s %s" % [TIERS[(lv - 1) / 5], ROMAN[(lv - 1) % 5]]

static func cor_patente(lv: int) -> Color:
	return COLS[(clampi(lv, 1, 50) - 1) / 5]

static func icone_patente(lv: int) -> Texture2D:
	var p := "res://assets/patentes/p_%02d.png" % clampi(lv, 1, 50)
	return load(p) if ResourceLoader.exists(p) else null

## patente da temporada pelos pontos do ranqueado
static func nivel_temp(p: int) -> int:
	var lv := 1
	var t := 0
	while lv < 50 and p >= t + int(NEED_TEMP[lv - 1]):
		t += int(NEED_TEMP[lv - 1])
		lv += 1
	return lv

# ---------------- banimento (banimento.gd) ----------------
const CATEGORIAS := {
	"hack": "Trapaça (hack)",
	"abuso": "Comportamento abusivo",
	"nome": "Nome ofensivo",
	"golpe": "Golpe ou fraude",
	"avisos": "Excesso de advertências",
	"outro": "Outro motivo",
}
const MOTIVOS := {
	"dano": "dano de arma alterado",
	"arma": "arma que não existe no jogo",
	"cadencia": "cadência de tiro alterada",
	"vida": "vida alterada",
	"teleporte": "teleporte",
	"velocidade": "velocidade alterada",
	"dano_bot": "bots alterados",
	"ferramenta": "programa de trapaça aberto",
	"app": "aplicativo do jogo modificado",
	"virtual": "jogo aberto em app de clonar ou espaço virtual",
	"gancho": "Xposed/LSPosed mexendo no jogo",
	"trapaca": "programa de trapaça instalado",
	"memoria": "memória do jogo alterada",
	"relogio": "velocidade do jogo alterada",
	"perfil": "arquivo do jogo alterado",
	"pacote": "arquivo do jogo alterado",
	"admin": "decisão da equipe",
	"jogador": "denúncia de jogador",
}
const AVISOS_MAX := 3
const LINGUAS := {"pt": "Português", "en": "Inglês", "es": "Espanhol", "fr": "Francês", "id": "Indonésio",
	"vi": "Vietnamita", "ru": "Russo", "tr": "Turco"}

static func lingua(c: String) -> String:
	return String(LINGUAS.get(c, c.to_upper() if c != "" else "—"))

## o banimento vale agora? (n > p e, se for por tempo, ainda não acabou)
static func ativo(d: Dictionary, agora: int) -> bool:
	if d.is_empty() or int(d.get("n", 0)) <= int(d.get("p", 0)):
		return false
	var ate := int(d.get("ate", 0))
	return ate <= 0 or agora < ate

## categoria para mostrar e filtrar: a da equipe, ou "auto" (anti-trapaça do jogo)
static func categoria(d: Dictionary) -> String:
	var c := String(d.get("cat", ""))
	if c != "" and CATEGORIAS.has(c) and String(d.get("m", "")) == "admin":
		return c
	return "auto" if String(d.get("m", "")) != "admin" else (c if CATEGORIAS.has(c) else "outro")

static func nome_categoria(c: String) -> String:
	return "Anti-trapaça" if c == "auto" else String(CATEGORIAS.get(c, "Outro motivo"))

## motivo em português (para a equipe)
static func motivo(d: Dictionary) -> String:
	if String(d.get("m", "")) == "admin":
		var t := String(d.get("txtpt", ""))
		return t if t != "" else nome_categoria(categoria(d))
	var m := String(MOTIVOS.get(String(d.get("m", "")), String(d.get("m", ""))))
	var x := String(d.get("x", ""))
	var mm := m.left(1).to_upper() + m.substr(1)
	return mm if x == "" else "%s (%s)" % [mm, x]

# ---------------- chaves iguais às do jogo ----------------
const _ACENTOS := {"á": "a", "à": "a", "â": "a", "ã": "a", "ä": "a", "å": "a", "é": "e", "è": "e", "ê": "e", "ë": "e",
	"í": "i", "ì": "i", "î": "i", "ï": "i", "ó": "o", "ò": "o", "ô": "o", "õ": "o", "ö": "o", "ú": "u", "ù": "u",
	"û": "u", "ü": "u", "ç": "c", "ñ": "n", "ý": "y", "ÿ": "y"}
const _LETRAS := "abcdefghijklmnopqrstuvwxyz0123456789_"

static func chave_nome(nm: String) -> String:
	var s := ""
	for c in nm.strip_edges().to_lower():
		if _ACENTOS.has(c):
			s += String(_ACENTOS[c])
		elif _LETRAS.contains(c):
			s += c
	return s

static func email_chave(em: String) -> String:
	return ("dz-email|" + em.strip_edges().to_lower()).sha256_text().substr(0, 24)

## "dz-xxxxxx", "XXXXXX" ou "DZ XXXXXX" → "DZ-XXXXXX" ("" se não parece um ID)
static func id_de(txt: String) -> String:
	var s := txt.strip_edges().to_upper().replace(" ", "").replace("#", "")
	if s.begins_with("DZ-"):
		s = s.substr(3)
	elif s.begins_with("DZ") and s.length() == 8:
		s = s.substr(2)
	var r := RegEx.create_from_string("^[A-Z0-9]{6}$")
	return "DZ-" + s if r.search(s) else ""


# ---------------- jogador: tudo o que o painel mostra ----------------
## procura por ID (DZ-XXXXXX), nome (ou o começo dele) ou e-mail: {"uid", "id"}, {"lista": [{uid, nome, id}]} ou {"erro"}
static func procurar(txt: String) -> Dictionary:
	var N = NV.eu
	txt = txt.strip_edges()
	if txt == "":
		return {"erro": "Digite o ID, o nome ou o e-mail do jogador."}
	var gid := id_de(txt)
	if gid != "":
		# ao mesmo tempo: o perfil com esse ID (já vai pronto para a ficha, que então carrega o resto de uma vez só) e o
		# registro do ID (quem não tem o campo no perfil)
		var qd := {"from": [{"collectionId": "perfis"}], "where": NV.filtro("dz", "EQUAL", gid), "limit": 1}
		var rs: Array = await N.juntos([func(): return await N.ler("ids/" + gid), func(): return await N.consultar(qd)])
		var r: Dictionary = rs[0]
		var r2: Dictionary = rs[1]
		var achou: bool = int(r2.code) == 200 and not (r2.docs as Array).is_empty()
		var uid_r := String(r.campos.get("uid", "")) if int(r.code) == 200 else ""
		if achou and (uid_r == "" or uid_r == String(r2.docs[0].id)):
			return {"uid": String(r2.docs[0].id), "id": gid, "perfil": r2.docs[0].campos}
		if uid_r != "":
			return {"uid": uid_r, "id": gid}
		if int(r.code) != 404 and int(r2.code) != 200:
			return {"erro": "Sem resposta da nuvem. Tente de novo."}
	if txt.contains("@"):
		var q := {"from": [{"collectionId": "perfis"}], "where": NV.filtro("email", "EQUAL", txt.to_lower()), "limit": 1}
		var r2: Dictionary = await N.consultar(q)
		if int(r2.code) == 200 and not (r2.docs as Array).is_empty():
			return {"uid": String(r2.docs[0].id)}
		return {"erro": "Nenhum jogador com esse e-mail."}
	var ch := chave_nome(txt)
	if ch.length() >= 3:
		var r3: Dictionary = await N.ler("nomes/" + ch)
		if int(r3.code) == 200:
			return {"uid": String(r3.campos.get("uid", ""))}
	# começo do nome ("luna" acha "LunaStorm"): um só abre direto, vários viram uma lista
	if ch.length() >= 2:
		var q4 := {"from": [{"collectionId": "perfis"}], "select": {"fields": [{"fieldPath": "nome"}, {"fieldPath": "dz"}]},
			"where": NV.e_([NV.filtro("chave", "GREATER_THAN_OR_EQUAL", ch), NV.filtro("chave", "LESS_THAN", ch + "\uf8ff")]),
			"orderBy": [{"field": {"fieldPath": "chave"}, "direction": "ASCENDING"}], "limit": 12}
		var r4: Dictionary = await N.consultar(q4)
		if int(r4.code) != 200:
			return {"erro": "Sem resposta da nuvem. Tente de novo."}
		if (r4.docs as Array).size() == 1:
			return {"uid": String(r4.docs[0].id)}
		if (r4.docs as Array).size() > 1:
			var l := []
			for d in r4.docs:
				l.append({"uid": String(d.id), "nome": String(d.campos.get("nome", "")), "id": String(d.campos.get("dz", "")).to_upper()})
			return {"lista": l}
	return {"erro": "Jogador não encontrado."}


## carrega o jogador inteiro (perfil, banimentos, advertências, cartas na fila). Os pedidos saem juntos (antes era um
## depois do outro). gid: o ID, quando já se sabe, adianta a consulta dos banimentos com esse ID; perfil: os campos do
## perfil que a busca já trouxe (aí tudo sai numa leva só)
static func carregar(uid: String, gid := "", perfil := {}) -> Dictionary:
	var N = NV.eu
	gid = gid.strip_edges().to_upper()
	var cam := ["avisos/" + uid, "bans/c_" + uid]
	if perfil.is_empty():
		cam.append("perfis/" + uid)
	else:
		if String(perfil.get("email", "")) != "":
			cam.append("bans/e_" + email_chave(String(perfil.email)))
		if String(perfil.get("ap", "")) != "":
			cam.append("bans/a_" + String(perfil.ap))
	if gid != "":
		cam.append("ids/" + gid)
	var lev := [func(): return await N.ler_varios(cam), func(): return await N.listar("correio/" + uid + "/cartas", 50)]
	if gid != "":
		lev.append(func(): return await N.consultar(_q_bans(gid)))
	var r1: Array = await N.juntos(lev)
	var pre: Dictionary = r1[0]
	var r: Dictionary = {"code": 200, "campos": perfil} if not perfil.is_empty() else pre.get("perfis/" + uid, {"code": 0})
	if int(r.code) != 200:
		return {"erro": "Perfil não encontrado." if int(r.code) == 404 else "Sem resposta da nuvem. Tente de novo."}
	var c: Dictionary = r.campos
	var P = JSON.parse_string(String(c.get("json", "{}")))
	if not (P is Dictionary):
		P = {}
	var j := {"uid": uid, "campos": c, "perfil": P, "nome": String(c.get("nome", P.get("name", "Jogador"))),
		"id": String(c.get("dz", P.get("id", ""))).to_upper(), "email": String(c.get("email", "")),
		"lang": String(c.get("lang", "")), "ap": String(c.get("ap", "")), "visto": int(c.get("visto", 0)),
		"salvo": int(c.get("t", 0))}
	if gid != "" and gid == String(j.id):
		pre["q"] = r1[2]
	# o que depende do perfil e ainda falta (o registro do ID e os banimentos do e-mail, do aparelho e com o ID)
	var reg_cam := "ids/" + String(j.id)
	j["bans"] = await bans_do(j, pre, [reg_cam] if String(j.id) != "" else [])
	var reg: Dictionary = pre.get(reg_cam, {"code": 0})
	j["criado"] = int(reg.campos.get("t", 0)) if int(reg.code) == 200 else 0
	var av: Dictionary = pre.get("avisos/" + uid, {"code": 0})
	j["avisos"] = av.campos if int(av.code) == 200 else {"n": 0}
	j["fila"] = (r1[1] as Dictionary).get("docs", [])
	return j


## os documentos de banimento do jogador: conta, e-mail, aparelho e todos com o ID dele. pre: o que já foi lido
## ({"bans/<alvo>": como ler(), "q": a consulta dos banimentos com o ID}); extra: outros documentos para ler junto
## (entram em pre). O que falta sai num pedido só, ao mesmo tempo que a consulta
static func bans_do(j: Dictionary, pre := {}, extra := []) -> Array:
	var alvos := ["c_" + String(j.uid)]
	if String(j.get("email", "")) != "":
		alvos.append("e_" + email_chave(String(j.email)))
	if String(j.get("ap", "")) != "":
		alvos.append("a_" + String(j.ap))
	var cams := []
	for a in alvos:
		cams.append("bans/" + a)
	await _ler_falta(pre, cams + extra, String(j.get("id", "")))
	var out := []
	var vistos := {}
	var mais := []
	var q = pre.get("q", {})
	if q is Dictionary and int(q.get("code", 0)) == 200:
		for d in q.docs:
			vistos[String(d.id)] = true
			out.append({"alvo": String(d.id), "d": d.campos})
			var apc := String((d.campos as Dictionary).get("ap", ""))
			if apc != "" and not alvos.has("a_" + apc):
				alvos.append("a_" + apc)
				mais.append("bans/a_" + apc)
	# aparelho de outro banimento com o mesmo ID que não veio na consulta: mais uma leitura (rara)
	await _ler_falta(pre, mais.filter(func(x): return not vistos.has(String(x).get_file())), "")
	for a in alvos:
		if vistos.has(a):
			continue
		var r2: Dictionary = pre.get("bans/" + String(a), {"code": 0})
		if int(r2.code) == 200:
			out.append({"alvo": String(a), "d": r2.campos})
	return out


## lê o que ainda não está em pre: os documentos num pedido só e (id) a consulta dos banimentos com o ID, juntos
static func _ler_falta(pre: Dictionary, cams: Array, id: String) -> void:
	var N = NV.eu
	var falta := cams.filter(func(x): return not pre.has(x))
	var lev := []
	if not falta.is_empty():
		lev.append(func(): return await N.ler_varios(falta))
	var q := id != "" and not pre.has("q")
	if q:
		lev.append(func(): return await N.consultar(_q_bans(id)))
	if lev.is_empty():
		return
	var rs: Array = await N.juntos(lev)
	if not falta.is_empty():
		pre.merge(rs[0])
	if q:
		pre["q"] = rs[rs.size() - 1]


static func _q_bans(id: String) -> Dictionary:
	return {"from": [{"collectionId": "bans"}], "where": NV.filtro("id", "EQUAL", id), "limit": 50}


## o banimento que vale agora para o jogador ({} = não está banido)
static func ban_atual(j: Dictionary) -> Dictionary:
	var agora: int = NV.eu.agora()
	var melhor := {}
	for b in (j.get("bans", []) as Array):
		var d: Dictionary = b.d
		if not ativo(d, agora):
			continue
		if melhor.is_empty():
			melhor = d
			continue
		var a := int(d.get("ate", 0))
		var m := int(melhor.get("ate", 0))
		if m > 0 and (a <= 0 or a > m):
			melhor = d
	return melhor


## quantos jogadores estão banidos agora (IDs diferentes com banimento valendo). -1 = não deu
static func banidos_agora() -> int:
	var N = NV.eu
	var q := {"from": [{"collectionId": "bans"}], "select": {"fields": [{"fieldPath": "id"}, {"fieldPath": "n"},
		{"fieldPath": "p"}, {"fieldPath": "ate"}]}, "limit": 5000}
	var r: Dictionary = await N.consultar(q)
	if int(r.code) != 200:
		return -1
	var agora: int = N.agora()
	var ids := {}
	for d in r.docs:
		var c: Dictionary = d.campos
		if ativo(c, agora):
			var k := String(c.get("id", ""))
			ids[k if k != "" else String(d.id)] = true
	return ids.size()


## os últimos IDs criados: [{"id", "uid", "t"}]
static func recentes(n := 6) -> Array:
	var q := {"from": [{"collectionId": "ids"}], "orderBy": [{"field": {"fieldPath": "t"}, "direction": "DESCENDING"}],
		"limit": n}
	var r: Dictionary = await NV.eu.consultar(q)
	var out := []
	for d in r.docs:
		out.append({"id": String(d.id), "uid": String(d.campos.get("uid", "")), "t": int(d.campos.get("t", 0))})
	return out


## nome, foto e e-mail de uma conta (guardado para não ler duas vezes): {"nome", "id", "email", "pic", "lang"}
static var _perfis := {}

static func perfil_curto(uid: String) -> Dictionary:
	if uid == "":
		return {}
	if _perfis.has(uid):
		return _perfis[uid]
	var o := _curto(await NV.eu.ler("perfis/" + uid))
	if not o.is_empty():
		_perfis[uid] = o
	return o


## o mesmo de várias contas num pedido só: {uid: {"nome", "id", "email", "pic", "lang"}} (as que não achou ficam de fora)
static func perfis_curtos(uids: Array) -> Dictionary:
	var out := {}
	var falta := []
	for u in uids:
		var s := String(u)
		if s == "" or out.has(s):
			continue
		if _perfis.has(s):
			out[s] = _perfis[s]
		elif not falta.has("perfis/" + s):
			falta.append("perfis/" + s)
	if falta.is_empty():
		return out
	var r: Dictionary = await NV.eu.ler_varios(falta)
	for k in r:
		var o := _curto(r[k])
		if not o.is_empty():
			_perfis[String(k).get_file()] = o
			out[String(k).get_file()] = o
	return out


static func _curto(r: Dictionary) -> Dictionary:
	if int(r.get("code", 0)) != 200:
		return {}
	var c: Dictionary = r.campos
	var P = JSON.parse_string(String(c.get("json", "{}")))
	if not (P is Dictionary):
		P = {}
	return {"nome": String(c.get("nome", P.get("name", ""))), "id": String(c.get("dz", P.get("id", ""))).to_upper(),
		"email": String(c.get("email", "")), "pic": int(P.get("pic", 0)), "lang": String(c.get("lang", ""))}


## uid de um ID (DZ-XXXXXX), guardado
static var _uids := {}

static func uid_do_id(gid: String) -> String:
	if gid == "":
		return ""
	if _uids.has(gid):
		return _uids[gid]
	var r: Dictionary = await NV.eu.ler("ids/" + gid)
	var u := String(r.campos.get("uid", "")) if int(r.code) == 200 else ""
	if u != "":
		_uids[gid] = u
	return u


## o mesmo de vários IDs num pedido só: {gid: uid} (os que não achou ficam de fora)
static func uids_dos_ids(gids: Array) -> Dictionary:
	var out := {}
	var falta := []
	for g in gids:
		var s := String(g)
		if s == "" or out.has(s):
			continue
		if _uids.has(s):
			out[s] = _uids[s]
		elif not falta.has("ids/" + s):
			falta.append("ids/" + s)
	if falta.is_empty():
		return out
	var r: Dictionary = await NV.eu.ler_varios(falta)
	for k in r:
		var d: Dictionary = r[k]
		var u := String(d.campos.get("uid", "")) if int(d.code) == 200 else ""
		if u != "":
			_uids[String(k).get_file()] = u
			out[String(k).get_file()] = u
	return out


static func foto(pic: int) -> String:
	return "res://assets/fotos/foto_%d.jpg" % clampi(pic, 0, 7)


# ---------------- ações da equipe ----------------
## traduz o texto da equipe (português) para a língua do jogador; sem tradução, vai em português
static func para_jogador(texto: String, lang: String) -> String:
	if lang == "" or lang == "pt" or texto.strip_edges() == "":
		return texto
	var t: Array = await NV.eu.traduzir([texto], lang, "pt")
	return String(t[0]) if not t.is_empty() and String(t[0]).strip_edges() != "" else texto


## BANIR: conta, e-mail e aparelho (e todo documento com o ID dele). dias 0 = para sempre. "" ou o erro
static func banir(j: Dictionary, cat: String, dias: int, contestar: bool, texto_pt: String) -> String:
	var N = NV.eu
	var agora: int = N.agora()
	var txt: String = await para_jogador(texto_pt, String(j.get("lang", "")))
	var alvos := {"c_" + String(j.uid): {}}
	if String(j.get("email", "")) != "":
		alvos["e_" + email_chave(String(j.email))] = {}
	if String(j.get("ap", "")) != "":
		alvos["a_" + String(j.ap)] = {}
	for b in (j.get("bans", []) as Array):
		alvos[String(b.alvo)] = b.d
	var erros := 0
	for a in alvos:
		var velho: Dictionary = alvos[a]
		var n := maxi(int(velho.get("n", 0)), int(velho.get("p", 0))) + 1
		var p := int(velho.get("p", 0))
		var c := {"m": "admin", "id": String(j.get("id", "")).left(20), "t": agora, "n": n, "p": p,
			"cat": cat.left(20), "txt": txt.left(1000), "txtpt": texto_pt.left(1000), "rec": contestar}
		if dias > 0:
			c["ate"] = agora + dias * 86400
		if String(a).begins_with("c_") and String(j.get("ap", "")) != "":
			c["ap"] = String(j.ap).left(24)
		var r: Dictionary = await N.gravar("bans/" + String(a), c)
		if int(r.code) != 200:
			erros += 1
	return "" if erros == 0 else "A nuvem recusou %d de %d gravações." % [erros, alvos.size()]


## PERDOAR: todos os banimentos do jogador deixam de valer (a hora fica: o jogo reconhece o perdão por ela)
static func perdoar(j: Dictionary) -> String:
	var N = NV.eu
	var erros := 0
	for b in (j.get("bans", []) as Array):
		var d: Dictionary = b.d
		if int(d.get("p", 0)) >= int(d.get("n", 0)):
			continue
		var r: Dictionary = await N.gravar("bans/" + String(b.alvo), {"p": int(d.get("n", 0))}, ["p"], true)
		if int(r.code) != 200:
			erros += 1
	return "" if erros == 0 else "A nuvem recusou %d gravações." % erros


## CARTINHA no correio do jogador (vira cartinha em PRESENTES no jogo). tipo: msg | aviso | resp | ajuste
static func carta(uid: String, tipo: String, texto: String, extra := {}) -> String:
	var N = NV.eu
	var c := {"tipo": tipo, "titulo": "", "texto": texto.left(2000), "de": "EQUIPE DEADZONE", "t": N.agora()}
	for k in extra:
		c[k] = extra[k]
	var id := "%d%04d" % [int(N.agora()), randi() % 10000]
	var r: Dictionary = await N.criar("correio/" + uid + "/cartas", id, c)
	return "" if int(r.code) == 200 else "A nuvem recusou a carta (%d)." % int(r.code)


## ADVERTIR: carta de advertência (1 a 3). A quarta bane para sempre (categoria "avisos").
## {"n": advertências agora, "baniu": bool} ou {"erro"}
static func advertir(j: Dictionary, texto_pt: String) -> Dictionary:
	var N = NV.eu
	var av: Dictionary = j.get("avisos", {})
	var n := int(av.get("n", 0)) + 1
	var lista = JSON.parse_string(String(av.get("lista", "[]")))
	if not (lista is Array):
		lista = []
	(lista as Array).append({"t": N.agora(), "txt": texto_pt.left(300)})
	var r: Dictionary = await N.gravar("avisos/" + String(j.uid), {"n": n, "lista": JSON.stringify(lista)})
	if int(r.code) != 200:
		return {"erro": "A nuvem recusou a advertência."}
	j["avisos"] = {"n": n, "lista": JSON.stringify(lista)}
	if n > AVISOS_MAX:
		var e: String = await banir(j, "avisos", 0, true,
			"Conta banida por excesso de advertências. Última advertência: " + texto_pt)
		return {"erro": e} if e != "" else {"n": n, "baniu": true}
	var txt: String = await para_jogador(texto_pt, String(j.get("lang", "")))
	var e2: String = await carta(String(j.uid), "aviso", txt, {"n": n})
	return {"erro": e2} if e2 != "" else {"n": n, "baniu": false}


## tira a última advertência (erro da equipe)
static func tirar_advertencia(j: Dictionary) -> String:
	var av: Dictionary = j.get("avisos", {})
	var n := maxi(0, int(av.get("n", 0)) - 1)
	var lista = JSON.parse_string(String(av.get("lista", "[]")))
	if lista is Array and not (lista as Array).is_empty():
		(lista as Array).pop_back()
	var r: Dictionary = await NV.eu.gravar("avisos/" + String(j.uid), {"n": n, "lista": JSON.stringify(lista if lista is Array else [])})
	if int(r.code) != 200:
		return "A nuvem recusou."
	j["avisos"] = {"n": n, "lista": JSON.stringify(lista if lista is Array else [])}
	return ""
