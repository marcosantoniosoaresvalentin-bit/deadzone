## Ferramenta (roda no computador, não vai no jogo): monta os chaveiros em assets/chaveiros/<id>.res com a
## biblioteca tools/chav_lib.gd. Os modelos ficam nas partes tools/chav_<parte>.gd (cada função m_<id>(L) desenha um
## pingente); aqui fica a corrente com o mosquetão (corrente_prata.res e corrente_ouro.res).
## uso: godot --headless --path . -s res://tools/build_chaveiros.gd -- [--ids=a,b] [--partes=comuns_a,top_a]
extends SceneTree

const LIB = preload("res://tools/chav_lib.gd")
const PARTES := ["exemplos", "comuns_a", "comuns_b", "top_a", "top_b"]
## comprimento da corrente (m): do gancho da mochila até o olhal do pingente
const CORRENTE := 0.040


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LIB.DIR))
	var ids := []
	var partes: Array = PARTES.duplicate()
	var so_partes := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ids="):
			ids = Array(a.substr(6).split(",", false))
		elif a.begins_with("--partes="):
			partes = Array(a.substr(9).split(",", false))
			so_partes = true
	if (ids.is_empty() and not so_partes) or "corrente" in ids:
		_corrente("prata", Color(0.80, 0.80, 0.82))
		_corrente("ouro", Color(1.0, 0.76, 0.33))
	var feitos := 0
	for p in partes:
		var path := "res://tools/chav_%s.gd" % p
		if not FileAccess.file_exists(path):
			continue
		var obj = load(path).new()
		for m in obj.get_method_list():
			var nm := String(m.name)
			if not nm.begins_with("m_"):
				continue
			var id := nm.substr(2)
			if not ids.is_empty() and not (id in ids):
				continue
			var L = LIB.new()
			obj.call(nm, L)
			L.salvar(id)
			feitos += 1
	print("CHAVEIROS FEITOS ", feitos)
	quit()


## corrente: mosquetão de garra preso no gancho da mochila (origem), elo giratório, dois elos e a argola que passa pelo
## olhal do pingente (o fundo da argola fica em y = -CORRENTE). Tudo pendurado para -Y, a frente para +Z.
func _corrente(nome: String, cor: Color) -> void:
	var L = LIB.new()
	var esc := cor.darkened(0.25)
	# garra: argola aberta em volta do gancho, com a trava
	L.toro("metal", cor, Vector3(0, -0.0034, 0), Vector3.RIGHT, 0.0031, 0.00085, 14, 6, 300.0, 120.0)
	L.cilindro("metal", esc, Vector3(0, -0.0002, 0.0024), Vector3(0, -0.0046, 0.0031), 0.0006, 6)
	# corpo do mosquetão (gota alongada) e a alavanca
	L.bloco("metal", cor, Vector3(0, -0.0118, 0), Vector3(0.0026, 0.0052, 0.0017), 0.62, 12, 8)
	L.bloco("metal", esc, Vector3(0.0, -0.0098, 0.0019), Vector3(0.0009, 0.0024, 0.0006), 0.5, 8, 4)
	# elo giratório e dois elos ovais
	L.toro("metal", cor, Vector3(0, -0.0185, 0), Vector3.BACK, 0.0017, 0.00075, 10, 5)
	L.push(Transform3D(Basis.from_scale(Vector3(1, 1.45, 1)), Vector3(0, -0.0224, 0)))
	L.toro("metal", cor, Vector3.ZERO, Vector3.RIGHT, 0.0021, 0.0007, 10, 5)
	L.pop()
	L.push(Transform3D(Basis.from_scale(Vector3(1, 1.45, 1)), Vector3(0, -0.0268, 0)))
	L.toro("metal", cor, Vector3.ZERO, Vector3.BACK, 0.0021, 0.0007, 10, 5)
	L.pop()
	# argola (duas voltas) passando pelo olhal do pingente
	var R := 0.0058
	var c := Vector3(0, -CORRENTE + R, 0)
	L.toro("metal", cor, c + Vector3(-0.0005, 0, 0), Vector3.RIGHT, R, 0.00075, 16, 5)
	L.toro("metal", cor.darkened(0.08), c + Vector3(0.0005, 0, 0), Vector3.RIGHT, R, 0.00075, 16, 5)
	L.salvar("corrente_" + nome, {"comprimento": CORRENTE})
