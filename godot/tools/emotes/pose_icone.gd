extends SceneTree
## ÍCONES DOS GESTOS (1/2): exporta a pose de cada gesto para tools/emotes/poses/<id>.json; quem desenha o ícone
## (boneco branco liso, no estilo do ícone do "Vem!") é tools/emotes/gen_icones_gestos.py.
## Monta o personagem só com os clipes dos gestos (poses.so_gestos, sem as animações prontas), toca cada clipe parado
## no tempo ICONE do scripts/gestos/<id>.gd (sem ICONE: o tempo de TEMPO_PADRAO aqui embaixo) e grava, em metros e no
## espaço do mundo (personagem de frente para +Z, Y para cima, X = esquerda do personagem):
##   "ossos": posição e eixos (colunas X, Y, Z da base, sem escala) de todos os ossos do esqueleto (quadril, coluna,
##            pescoço, cabeça, olhos, ombros, braços, mãos, as 3 falanges de cada dedo, pernas, pés, dedos dos pés)
##   "pontas": ponta de cada dedo e dos dedos dos pés (prolonga a última falange)
##   "obj": o objeto do gesto (pistola, katana, troféu, bandeira, guitarra) criado por scripts/gesto_obj.gd no
##          personagem com o mesmo arquivo de OBJ que o jogo usa ("obj" em scripts/emotes.gd LIST; senão o OBJ do
##          arquivo do gesto ou scripts/gestos/obj_<id>.gd): tipo e global_transform do nó "GestoObj" (origem e eixos,
##          como em scripts/gesto_malhas.gd), ou null
## A pasta tools/emotes é ignorada pelo Godot (.gdignore): rode por caminho absoluto, sempre pelo launcher com trava:
##   source ~/.dzenv; cd /home/user/deadzone/godot
##   bash $SP/perf3/godot_run_em.sh --dir=/home/user/deadzone/godot --trava=$SP/arte/godot.lock --tela=400x400 \
##     --tempo=300 -- --resolution 400x400 -s /home/user/deadzone/godot/tools/emotes/pose_icone.gd -- --lang=pt \
##     [--gestos=robo,samurai] [--t_robo=1.5] [--saida=/outra/pasta]
## Sem --gestos exporta os 10 (poses.GESTOS). --t_<id>=s força outro tempo (para experimentar). Um gesto cujo arquivo
## não carrega (alguém editando) é pulado e o JSON antigo dele fica como estava.
## Depois: python3 tools/emotes/gen_icones_gestos.py [ids...]

## tempo (s) usado quando o arquivo do gesto ainda não tem a constante ICONE
const TEMPO_PADRAO := {"esperando": 3.0, "chora_nao": 1.25, "gargalhada": 2.5, "pistoleiro": 2.42, "samurai": 2.5,
	"campeao": 2.4, "bandeira": 3.5, "passinho": 2.0, "robo": 1.45, "guitarra": 4.5}
const DEDOS := ["Thumb", "Index", "Middle", "Ring", "Pinky"]

var A := {}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			A[kv[0]] = kv[1]
	call_deferred("_run")

## arquivo com o OBJ do gesto (o mesmo que o jogo passa para scripts/gesto_obj.gd criar): o "obj" da lista de
## scripts/emotes.gd; senão o próprio arquivo do gesto, se tiver OBJ; senão scripts/gestos/obj_<id>.gd; "" = sem objeto
func _arquivo_obj(gid: String, cm: Dictionary) -> String:
	var EM = load("res://scripts/emotes.gd")
	var cands: Array = []
	if EM != null:
		var L: Dictionary = (EM as GDScript).get_script_constant_map().get("LIST", {})
		var f := String((L.get(gid, {}) as Dictionary).get("obj", ""))
		if f != "":
			cands.append(f)
	if cm.has("OBJ"):
		cands.append("res://scripts/gestos/%s.gd" % gid)
	cands.append("res://scripts/gestos/obj_%s.gd" % gid)
	for f in cands:
		if not ResourceLoader.exists(f):
			continue
		var sc = load(f)
		if sc is GDScript and (sc as GDScript).get_script_constant_map().has("OBJ"):
			return f
	return ""

func _v(v: Vector3) -> Array:
	return [snappedf(v.x, 0.00001), snappedf(v.y, 0.00001), snappedf(v.z, 0.00001)]

func _run() -> void:
	await process_frame
	var PO = load("res://scripts/poses.gd")
	var ids: Array = []
	if A.has("gestos"):
		for x in String(A.gestos).split(",", false):
			ids.append(x.strip_edges())
	else:
		ids = Array(PO.GESTOS)
	var saida := String(A.get("saida", "res://tools/emotes/poses"))
	if saida.begins_with("res://"):
		saida = ProjectSettings.globalize_path(saida)
	DirAccess.make_dir_recursive_absolute(saida)
	# só os gestos que carregam (um arquivo no meio de uma edição fica de fora, sem derrubar os outros)
	var G := {}
	var ok_ids: Array = []
	for gid in ids:
		var path := "res://scripts/gestos/%s.gd" % gid
		var sc = load(path)
		if sc == null or not (sc as GDScript).can_instantiate():
			print("ICONE_ERRO %s: o arquivo do gesto não carregou (pulado)" % gid)
			continue
		G[gid] = sc
		ok_ids.append(gid)
	if ok_ids.is_empty():
		quit(1)
		return
	PO.so_gestos = ok_ids
	DZAnim.no_baked = true
	var mundo := Node3D.new()
	root.add_child(mundo)
	var cam := Camera3D.new()
	mundo.add_child(cam)
	cam.position = Vector3(0, 1.0, 4.0)
	cam.current = true
	var ch: Node3D = DZChar.make("m")
	mundo.add_child(ch)
	await process_frame
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	var skel: Skeleton3D = DZAnim.find_skeleton(ch)
	if ap == null or skel == null:
		print("ICONE_ERRO personagem sem DZAnim/esqueleto")
		quit(1)
		return
	var n_ok := 0
	for gid in ok_ids:
		var sc: GDScript = G[gid]
		var cm: Dictionary = sc.get_script_constant_map()
		var clip := String(cm.get("CLIP", ""))
		var LEN := float(cm.get("LEN", 1.0))
		if not ap.has_animation(clip):
			print("ICONE_ERRO %s: o clipe %s não montou (pulado)" % [gid, clip])
			continue
		var fonte := "ICONE"
		var t := 0.0
		if A.has("t_" + gid):
			t = float(A["t_" + gid])
			fonte = "linha de comando"
		elif cm.has("ICONE"):
			t = float(cm.ICONE)
		else:
			t = float(TEMPO_PADRAO.get(gid, LEN * 0.5))
			fonte = "padrão (o gesto ainda não tem ICONE)"
		t = clampf(t, 0.0, LEN - 0.002)
		load("res://scripts/gesto_obj.gd").tirar(ch)
		ap.stop()
		ap.play(clip, 0.0)
		ap.speed_scale = 0.0
		ap.seek(t, true)
		await process_frame
		await process_frame
		var gx := skel.global_transform
		var ossos := {}
		var P := {}
		var BX := {}
		for i in skel.get_bone_count():
			var bp := skel.get_bone_global_pose(i)
			var nm := skel.get_bone_name(i)
			var b := (gx.basis * bp.basis).orthonormalized()
			var o := gx * bp.origin
			P[nm] = o
			BX[nm] = b.x
			var pai := skel.get_bone_parent(i)
			ossos[nm] = {"p": _v(o), "x": _v(b.x), "y": _v(b.y), "z": _v(b.z),
				"pai": skel.get_bone_name(pai) if pai >= 0 else ""}
		# pontas: dedos das mãos (última falange prolongada) e dos pés
		var pontas := {}
		for s in ["Left", "Right"]:
			for d in DEDOS:
				var b1: String = "%sHand%s2" % [s, d]
				var b2: String = "%sHand%s3" % [s, d]
				var b3: String = "%sHand%s4" % [s, d]
				if P.has(b3):
					pontas[b3] = _v(P[b3])
				elif P.has(b1) and P.has(b2):
					pontas[b3] = _v((P[b2] as Vector3) + ((P[b2] as Vector3) - (P[b1] as Vector3)) * 0.85)
			var tb: String = s + "ToeBase"
			var te: String = s + "Toe_End"
			if P.has(te):
				pontas[te] = _v(P[te])
			elif P.has(tb) and P.has(s + "Foot"):
				# ao longo do osso dos dedos (eixo X dele), para o lado do pé que vai do tornozelo para os dedos
				var ax: Vector3 = BX[tb]
				var dirp: Vector3 = (P[tb] as Vector3) - (P[s + "Foot"] as Vector3)
				if ax.dot(dirp) < 0.0:
					ax = -ax
				pontas[te] = _v((P[tb] as Vector3) + ax * 0.075)
		# objeto do gesto (segue o clipe sozinho: espera 2 quadros)
		var obj = null
		var fobj := _arquivo_obj(gid, cm)
		if fobj != "":
			var co: Dictionary = (load(fobj) as GDScript).get_script_constant_map()
			load("res://scripts/gesto_obj.gd").criar(fobj, ch)
			await process_frame
			await process_frame
			var no := ch.get_node_or_null("GestoObj") as Node3D
			if no != null:
				var x := no.global_transform
				var bo := x.basis
				obj = {"tipo": String((co.OBJ as Dictionary).get("tipo", "")), "origem": _v(x.origin),
					"x": _v(bo.x), "y": _v(bo.y), "z": _v(bo.z), "visivel": no.visible, "arquivo": fobj}
			else:
				print("ICONE_AVISO %s: o objeto não apareceu" % gid)
		var J := {"id": gid, "clip": clip, "len": LEN, "t": t, "fonte_t": fonte,
			"unidade": "m", "eixos": "Y para cima, personagem de frente para +Z, X = esquerda do personagem",
			"ossos": ossos, "pontas": pontas, "obj": obj}
		var f := FileAccess.open(saida.path_join(gid + ".json"), FileAccess.WRITE)
		if f == null:
			print("ICONE_ERRO %s: não gravou em %s" % [gid, saida])
			continue
		f.store_string(JSON.stringify(J, " "))
		f.close()
		n_ok += 1
		print("ICONE_OK %s t=%.3f (%s) obj=%s ossos=%d" % [gid, t, fonte, "sim" if obj != null else "não", ossos.size()])
	load("res://scripts/gesto_obj.gd").tirar(ch)
	print("ICONE_FIM %d de %d" % [n_ok, ids.size()])
	quit(0 if n_ok > 0 else 1)
