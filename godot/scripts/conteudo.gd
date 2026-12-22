## CONTEÚDO BAIXÁVEL: o que pode sair do APK e ser baixado dentro do jogo (scripts/baixar.gd baixa e instala).
##  - itens(): os recursos que podem ter arquivo próprio: "mapa:ilha", "arma:<skin>", "roupa:<id>" (camisetas,
##    calças, calçados, acessórios e mochilas) e "veiculo:<tipo>:<skin>" (avião, helicóptero, moto, carro, planador e
##    paraquedas);
##  - arquivos(id): os arquivos que ele usa. A ferramenta do CI (tools/conteudo_tool.gd) separa o que vai para o pacote:
##    só o que esse recurso usa e o código não abre direto; o resto fica no APK. Skin feita só de cores (o shader comum)
##    fica sem pacote e sempre pronta;
##  - nome(id), icone(id) (a imagem fica sempre no APK: é ela que aparece escurecida debaixo da nuvem) e grupo(id)
##    (os pacotes da nuvem do lobby).
extends RefCounted

const GunSkin = preload("res://scripts/gun_skin.gd")
const Outfit = preload("res://scripts/outfit.gd")
const VehSkin = preload("res://scripts/veh_skin.gd")
const Mochila = preload("res://scripts/mochila.gd")
const Baixar = preload("res://scripts/baixar.gd")

## pacotes da nuvem do lobby: [grupo, título, ícone]
const GRUPOS := [["mapa", "MAPAS", "globe"], ["arma", "SKINS DE ARMAS", "gun"], ["roupa", "ROUPAS E ACESSÓRIOS", "hanger"],
	["veiculo", "VEÍCULOS E PARAQUEDAS", "car"]]
const MAPA_FOTO := {"mapa:ilha": "res://assets/ui/map_br.jpg", "mapa:deserto": "res://assets/ui/map_deserto.jpg"}
const MAPA_PASTAS := {"mapa:ilha": ["res://map/"], "mapa:deserto": ["res://map_deserto/"]}
const VS := "res://assets/vehicles/skins/"

static func itens() -> Array:
	var out := ["mapa:ilha", "mapa:deserto"]
	for k in GunSkin.SKINS:
		out.append("arma:" + String(k))
	for C in [Outfit.SHIRTS, Outfit.PANTS, Outfit.SHOES, Outfit.ACESS, Outfit.BAGS]:
		for k in C:
			if (C[k] as Dictionary).get("base", false):
				continue          # roupa de iniciante: sempre no APK (é ela que fica no lugar da que não baixou)
			out.append("roupa:" + String(k))
	for kind in VehSkin.SKINS:
		for s in VehSkin.SKINS[kind]:
			out.append("veiculo:%s:%s" % [kind, String(s[0])])
	return out

static func grupo(id: String) -> String:
	return id.get_slice(":", 0)

## os recursos baixáveis de um grupo (os que têm pacote no manifesto), na ordem do catálogo
static func do_grupo(g: String) -> Array:
	var out := []
	for id in itens():
		if grupo(id) == g and Baixar.baixavel(id):
			out.append(id)
	return out

## loja/vestuário: o que um item precisa ter baixado (conjunto = camiseta + calça)
static func de_roupa(id: String) -> Array:
	if Outfit.SETS.has(id):
		var S: Dictionary = Outfit.SETS[id]
		return ["roupa:" + String(S.get("top", "")), "roupa:" + String(S.get("bottom", ""))]
	return ["roupa:" + id]

## passe: o que um prêmio precisa ter baixado ([] = nada para baixar)
static func do_passe(R: Dictionary) -> Array:
	var bp := String(R.get("id", ""))
	if bp == "":
		return []
	match String(R.get("t", "")):
		"arma":
			var k := GunSkin.by_bp(bp)
			if k != "":
				return ["arma:" + k]
		"paraquedas", "pintura":
			for kind in VehSkin.SKINS:
				for s in VehSkin.SKINS[kind]:
					if (s as Array).size() >= 5 and String(s[4]) == bp:
						return ["veiculo:%s:%s" % [kind, String(s[0])]]
			for key in VehSkin.TEMP:
				if (VehSkin.TEMP[key] as Dictionary).has(bp):
					return ["veiculo:" + String(key)]
		"camiseta", "calca", "conjunto":
			var o := Outfit.by_bp(bp)
			if o != "":
				return de_roupa(o)
	return []

static func nome(id: String) -> String:
	var p := id.split(":")
	match p[0]:
		"mapa":
			return Baixar.nome_mapa(id)
		"arma":
			return String((GunSkin.SKINS.get(p[1], {}) as Dictionary).get("name", p[1]))
		"roupa":
			return String(Outfit.info(p[1]).get("name", p[1]))
		"veiculo":
			for s in VehSkin.SKINS.get(p[1], []):
				if String(s[0]) == p[2]:
					return String(s[1])
	return id

static func icone(id: String) -> String:
	var p := id.split(":")
	match p[0]:
		"mapa":
			return String(MAPA_FOTO.get(id, ""))
		"arma":
			return String((GunSkin.SKINS.get(p[1], {}) as Dictionary).get("icon", ""))
		"roupa":
			return "res://assets/outfit/%s_icone.png" % p[1]
		"veiculo":
			return VehSkin.ICONS % [p[1], p[2]]
	return ""

## os arquivos que o recurso usa (os que existem no projeto). Ícones e imagens das telas nunca entram.
static func arquivos(id: String) -> PackedStringArray:
	var p := id.split(":")
	var out := []
	match p[0]:
		"mapa":
			for d in MAPA_PASTAS.get(id, []):
				_pasta(String(d), out)
		"arma":
			_textos(GunSkin.SKINS.get(p[1], {}), out)
		"roupa":
			var it := Outfit.info(p[1])
			_textos(it, out)
			if Outfit.SHOES.has(p[1]) and it.has("tex"):
				for s in ["_cor.png", "_relevo.png", "_orm.png"]:
					out.append(String(it.tex) + s)
			if Outfit.ACESS.has(p[1]) and it.has("modelo"):
				for g in ["m", "f"]:
					out.append("res://assets/outfit/acess/%s_%s.res" % [String(it.modelo), g])
			if Outfit.BAGS.has(p[1]):
				_textos(Mochila.SKINS.get(String(it.get("skin", "")), {}), out)
		"veiculo":
			_veiculo(p[1], p[2], out)
	var r := PackedStringArray()
	for f in out:
		var s := String(f)
		if s == "" or not s.begins_with("res://") or "/ui/" in s or "/icones/" in s or s.ends_with("_icone.png"):
			continue
		if s.ends_with(".import") or s.ends_with(".uid") or r.has(s):
			continue
		if FileAccess.file_exists(s) or ResourceLoader.exists(s):
			r.append(s)
	return r

## arquivos de cada skin de veículo (os mesmos caminhos que scripts/veh_skin.gd abre)
static func _veiculo(kind: String, sk: String, out: Array) -> void:
	match kind:
		"aviao":
			if sk == "aurora":
				out.append_array([VehSkin.PLANE_GRAF, VehSkin.PLANE_FRONT])
			else:
				out.append(VS + "aviao_%s.gdshader" % sk)
				_textos(VehSkin.PLANE_SH.get(sk, {}), out)
		"heli":
			if sk == "soberano":
				out.append_array([VehSkin.HELI_SKULL, VehSkin.HELI_FIN, VehSkin.HELI_MURAL])
			else:
				out.append(VS + "heli_%s.gdshader" % sk)
				_textos(VehSkin.HELI_SH.get(sk, {}), out)
		"moto":
			out.append(VS + "moto_%s.gdshader" % sk)
			_textos(VehSkin.MOTO_SH.get(sk, {}), out)
		"carro":
			if sk == "inferno":
				out.append(VehSkin.GRAF)
			else:
				out.append(VS + "carro_%s.gdshader" % sk)
				_textos(VehSkin.CAR_SH.get(sk, {}), out)
		"planador":
			out.append_array([VehSkin.GLIDER_TEX % sk, VehSkin.GLIDER_ORM % sk])
		"paraquedas":
			out.append(VS + "chute_%s.png" % sk)

## todos os textos "res://..." dentro de um item do catálogo (dicionários e listas dentro dele também)
static func _textos(v, out: Array) -> void:
	if v is String or v is StringName:
		var i := String(v).find("res://")         # "shader:res://..." (mochilas) também
		if i >= 0:
			out.append(String(v).substr(i))
	elif v is Dictionary:
		for k in v:
			_textos(v[k], out)
	elif v is Array:
		for x in v:
			_textos(x, out)

static func _pasta(d: String, out: Array) -> void:
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".import") or f.ends_with(".uid") or f.ends_with(".remap") or f.begins_with("."):
			continue
		out.append(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		if not s.begins_with("."):
			_pasta(d.path_join(s), out)
