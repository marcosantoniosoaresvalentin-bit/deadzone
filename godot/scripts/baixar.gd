## BAIXAR CONTEÚDO DENTRO DO JOGO. O mapa da ilha e as skins que têm arquivo próprio (estampas, texturas, malhas e
## shaders) não vêm no APK: o jogador baixa pela nuvem do lobby (pacotes), tocando na nuvem no meio da skin (loja,
## vestuário, ARMAS, passe) ou no meio do mapa (escolha de modo). O que é cada recurso: scripts/conteudo.gd. Os
## pacotes são feitos no CI (tools/conteudo_tool.gd) e ficam na versão "godot-conteudo" do GitHub.
##  - manifesto: res://conteudo.json (vem no jogo, feito junto com os pacotes) ou o do servidor, o mais novo vale:
##      {"v": build, "itens": {id: {"f": "arquivo.pck", "s": bytes, "h": sha256, "c": um arquivo do pacote}}}
##  - fila: um recurso por vez, na ordem pedida (um pacote da nuvem = vários em sequência); um mapa por vez;
##    continua de onde parou se a internet cair ou o jogo fechar; parada durante a partida;
##  - cada pacote é conferido (sha256), guardado em user://conteudo e ligado na hora (load_resource_pack); ao abrir o
##    jogo os instalados são ligados de novo (Game.init -> ligar());
##  - ok(id): o recurso pode ser usado (não é baixável, ou os arquivos dele já estão no jogo). As skins que não passam
##    usam o visual padrão (cada sistema de skin pergunta aqui).
## Não usa scripts/conteudo.gd (nomes e arquivos): os sistemas de skin chamam ok() e não podem ter laço de preload.
## Anti-trapaça (pacote trocado por um com paredes transparentes, skin neon, código...):
##  - estado.json e o manifesto guardado levam selo (HMAC): mexeu no estado = banido; manifesto sem selo não vale
##    (fica o do jogo);
##  - antes de ligar, o índice do pacote é lido: pacote de conteúdo com código ou configuração do jogo = banido;
##  - depois de ligar, o sha256 de cada pacote é conferido numa linha separada (a abertura não fica mais lenta; o
##    mapa só é usado na partida). Diferente = o jogo fica bloqueado até fechar (pode ser arquivo estragado: sem ban)
##    e o pacote sai (na próxima abertura não entra; o jogador baixa de novo).
extends Node

signal mudou(id: String)      # entrou na fila, começou, terminou, deu erro ou o manifesto mudou ("" = vários)

const URL := "https://github.com/marcosantoniosoaresvalentin-bit/deadzone/releases/download/godot-conteudo/"
const MAN := "conteudo.json"
## no servidor o manifesto é conteudo2.json desde a 0.99.183 (ilha recortada): o conteudo.json do servidor ficou
## congelado na 0.99.182, e o jogo velho (que lê ele) nunca recebe o mapa novo (misturar mapas na mesma partida dá
## zona, bots e chão diferentes). Daqui para frente a guarda "manifesto mais novo que o jogo" protege as próximas.
const MAN_SERVIDOR := "conteudo2.json"
const DIR := "user://conteudo"
const MAPAS := {"br": "mapa:ilha", "sq": "mapa:ilha", "du": "mapa:ilha"}    # aba do modo -> mapa (treino: no APK)
const NOME_MAPA := {"mapa:ilha": "Ilha Zona Morta", "mapa:deserto": "Deserto Rubro"}
const SELO_V := 1                    # versão do selo (estado.json e manifesto): trocar a chave = subir (sem ban)
## o que um pacote de conteúdo nunca leva (código e configuração do jogo): tools/conteudo_tool.gd deixa no APK
const PROIBIDOS := ["gd", "gdc", "gde", "cs", "gdextension", "so", "dll", "dylib", "jar", "dex"]
const PROIBIDOS_NOMES := ["project.binary", "project.godot", "override.cfg", "uid_cache.bin",
	"global_script_class_cache.cfg", "extension_list.cfg"]
const TXT_PACOTE := "Um arquivo baixado do jogo foi alterado ou estragou. Feche o jogo, abra de novo e baixe outra vez o que estiver faltando."

static var man := {}                 # itens do manifesto em uso: id -> {f, s, h, c}
static var man_v := 0
static var inst := {}                # instalados: id -> {"h": sha256, "f": arquivo em DIR}
static var fila: Array = []          # ids esperando; o primeiro é o que está baixando
static var erro := ""                # último problema (aparece na nuvem enquanto tenta de novo)
static var base_url := URL
static var teste_sem := false        # computador: --sem-conteudo finge que nada baixável está instalado
static var pausa := false            # na partida não baixa (a internet e o processador ficam para o jogo)
static var _ok := {}
static var _ligado := false
static var _no = null                # o nó que baixa (sem tipo: as telas leem _cur)
static var _conferir: Array = []     # [id, arquivo, sha256] ligados nesta abertura, para conferir em segundo plano
static var alterados: Array = []     # pacotes que não passaram nesta abertura (vão no relatório da nuvem)

# download (linha separada do jogo)
var _th: Thread
var _mx := Mutex.new()
var _got := 0
var _st := ""                        # "run", "ok", "err:..."
var _stop := false
var _cur := ""                       # id baixando agora
var _cur_got := 0                    # bytes do atual (lido na linha do jogo)
var _wait := 0.0                     # espera antes de tentar de novo
var _falhas := 0
var _http: HTTPRequest
var _man_ok := -1.0                  # quando o manifesto do servidor chegou (segundos; -1 = ainda não)
var _man_try := -100.0               # quando pediu por último
# conferência dos pacotes ligados (linha separada)
var _conf_th: Thread = null
var _conf_mx := Mutex.new()
var _conf_res: Array = []            # [id, arquivo, esperado, sha256 lido]
var _conf_parar := false

# ---------------- estado (estático: qualquer tela pergunta) ----------------

## abre o jogo (Game.init): lê o manifesto, liga os pacotes instalados e retoma a fila
static func ligar() -> void:
	if _ligado:
		return
	_ligado = true
	for a in Game.args():
		if a == "--sem-conteudo":
			teste_sem = true
		elif a.begins_with("--conteudo-url="):
			base_url = a.substr(15)
	DirAccess.make_dir_recursive_absolute(DIR)
	_le_manifesto()
	var e = _json(DIR + "/estado.json")
	if e is Dictionary:
		if e.get("inst") is Dictionary:
			var ps := String(e.get("ps", ""))
			if ps == "" or int(e.get("pv", SELO_V)) != SELO_V:
				inst = _sem_selo(e.inst)         # estado de antes do selo: fica só o que bate com o manifesto
			elif ps == _selo(_txt_inst(e.inst)):
				inst = e.inst
			else:
				inst = {}                        # mexeram na lista dos instalados: nada entra (e os pacotes saem)
				Engine.set_meta("dz_pacote", "estado dos pacotes baixados alterado")
		if e.get("fila") is Array:
			fila = []
			for id in e.fila:
				if man.has(String(id)) and not fila.has(String(id)):
					fila.append(String(id))
	var usados := {}
	_conferir = []
	for id in inst.keys():
		var f := DIR + "/" + String((inst[id] as Dictionary).get("f", ""))
		if not man.has(id) or not FileAccess.file_exists(f):
			inst.erase(id)                       # saiu do jogo ou o arquivo sumiu
			continue
		var limpo := _pacote_limpo(f)
		if limpo != "":
			inst.erase(id)                       # não entra (e o arquivo sai logo abaixo)
			if limpo != "?":
				Engine.set_meta("dz_pacote", "pacote %s com %s" % [id, limpo])   # código dentro = trapaça
			continue
		if not (inst[id] as Dictionary).has("s"):
			inst[id]["s"] = _tam(f)              # baixado por versão antiga: o tamanho de agora vale daqui em diante
		ProjectSettings.load_resource_pack(f, true)
		usados[String(inst[id].f)] = true
		_conferir.append([String(id), f, String(inst[id].get("h", ""))])
	_conferir.sort_custom(func(a, b): return String(a[0]).begins_with("mapa:") == false and String(b[0]).begins_with("mapa:"))
	# pacotes velhos (trocados por versão nova ou que saíram do jogo)
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".pck") and not usados.has(f):
			DirAccess.remove_absolute(DIR + "/" + f)
	_ok.clear()
	_salva()
	if not fila.is_empty() or not _conferir.is_empty():
		no()

## o saguão abriu: pergunta ao servidor se tem coisa nova (no máximo a cada 5 minutos)
static func atualizar() -> void:
	var n = no()
	if n.is_inside_tree() and (n._man_ok < 0.0 or _agora() - n._man_ok > 300.0):   # nó novo: o _ready já pede
		n._pede_manifesto()

static func _agora() -> float:
	return Time.get_ticks_msec() / 1000.0

## o nó que baixa (fica na raiz da árvore: continua entre as telas)
static func no() -> Node:
	if _no == null or not is_instance_valid(_no):
		_no = load("res://scripts/baixar.gd").new()
		_no.name = "Baixar"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_no)
	return _no

## o recurso pode ser usado agora? (não é baixável, ou os arquivos dele já estão no jogo)
static func ok(id: String) -> bool:
	if not _ligado:
		ligar()                              # alguém perguntou antes de Game.init (seguro: liga uma vez só)
	if id == "" or not man.has(id):
		return true
	if _ok.has(id):
		return _ok[id]
	var r: bool
	if teste_sem:
		r = inst.has(id)
	else:
		var c := String((man[id] as Dictionary).get("c", ""))
		r = c == "" or FileAccess.file_exists(c) or ResourceLoader.exists(c)
		# mapa velho não serve: a ilha mudou e todos da partida precisam do mesmo chão (zona, avião e
		# terreno são calculados em cada celular) -> pede para baixar a versão nova antes de jogar
		if r and id.begins_with("mapa:") and desatualizado(id):
			r = false
	_ok[id] = r
	return r

## skin de arma / roupa / veículo: atalhos para os sistemas de skin ("" = original, sempre pode)
static func arma(skin: String) -> bool:
	return skin == "" or ok("arma:" + skin)

static func roupa(id: String) -> bool:
	return id == "" or ok("roupa:" + id)

static func veiculo(kind: String, skin: String) -> bool:
	return skin == "" or ok("veiculo:%s:%s" % [kind, skin])

static func baixavel(id: String) -> bool:
	if not _ligado:
		ligar()
	return man.has(id)

## instalado mas o servidor tem versão nova (continua funcionando com a velha até baixar)
static func desatualizado(id: String) -> bool:
	return inst.has(id) and man.has(id) and String(inst[id].get("h", "")) != String(man[id].get("h", ""))

## precisa baixar (não tem ou está velho)
static func precisa(id: String) -> bool:
	return baixavel(id) and (not ok(id) or desatualizado(id))

static func tamanho(id: String) -> int:
	return int((man.get(id, {}) as Dictionary).get("s", 0))

## "" (pronto ou não baixável), "baixando", "fila", "baixar" ou "atualizar"
static func estado(id: String) -> String:
	if not precisa(id):
		return ""
	if not fila.is_empty() and fila[0] == id and _no and is_instance_valid(_no) and _no._cur == id:
		return "baixando"
	if fila.has(id):
		return "fila"
	return "atualizar" if ok(id) else "baixar"

## bytes já baixados deste recurso (o que está baixando agora; pronto = tudo)
static func baixado(id: String) -> int:
	if not precisa(id):
		return tamanho(id)
	if _no and is_instance_valid(_no) and _no._cur == id:
		return _no._cur_got
	return 0

## mapa que o modo precisa ("" = vem no APK)
## pacote do mapa de um modo; no Battle Royale depende do mapa escolhido (Ilha ou Deserto Rubro, mapa_perfil.gd).
## mapa vazio = o escolhido agora (Game.sel.map)
static func mapa_de(tab: String, mapa := "") -> String:
	if tab == "br" or tab == "sq":
		var PERFIL = load("res://scripts/mapa_perfil.gd")
		var m := mapa if mapa != "" else String(Game.sel.get("map", ""))
		var id: String = PERFIL.de(tab, m)
		if id == "deserto":
			return PERFIL.PACOTE_DESERTO
		if id == "cs1":
			return ""                    # mapa próprio do Contra Squad: vem no APK (nada para baixar)
	return String(MAPAS.get(tab, ""))

static func nome_mapa(id: String) -> String:
	return Game.t(String(NOME_MAPA.get(id, "o mapa")))

## mapas que este celular tem (vai no cartão do jogador: a equipe sabe quem pode jogar)
static func mapas_ok() -> Array:
	var out := []
	for id in NOME_MAPA:
		if ok(id) and not out.has(id):
			out.append(id)
	return out

## pede para baixar (um recurso ou vários em sequência). Volta "" ou o motivo de não poder.
static func pedir(ids) -> String:
	var lista: Array = ids if ids is Array else [ids]
	var novos := []
	for id in lista:
		var s := String(id)
		if precisa(s) and not fila.has(s) and not novos.has(s):
			novos.append(s)
	if novos.is_empty():
		return ""
	# um mapa por vez: com outro mapa na fila, este espera o jogador pedir de novo depois
	var mapa_na_fila := ""
	for f in fila:
		if String(f).begins_with("mapa:"):
			mapa_na_fila = String(f)
	var mapas := 0
	for s in novos.duplicate():
		if s.begins_with("mapa:"):
			if mapa_na_fila != "" or mapas > 0:
				novos.erase(s)
				if novos.is_empty():
					return Game.t("Só dá para baixar um mapa por vez. Espere %s terminar.") % nome_mapa(mapa_na_fila if mapa_na_fila != "" else s)
				continue
			mapas += 1
	fila.append_array(novos)
	erro = ""
	_salva()
	no()
	for s in novos:
		_emite(s)
	return ""

## tira da fila (o que já baixou fica)
static func cancelar(ids) -> void:
	var lista: Array = ids if ids is Array else [ids]
	for id in lista:
		var s := String(id)
		if _no and is_instance_valid(_no) and _no._cur == s:
			_no._para()
		fila.erase(s)
		_emite(s)
	_salva()

## partida começou / acabou: para o download (o pedaço baixado fica) e continua depois
static func pausar(on: bool) -> void:
	pausa = on
	if on and _no and is_instance_valid(_no):
		_no._para()

static func _emite(id: String) -> void:
	if _no and is_instance_valid(_no):
		_no.mudou.emit(id)

## build deste jogo (lido do arquivo: Game.version só é preenchido depois de ligar())
static func _meu_build() -> int:
	var d = _json("res://version.json")
	return int(d.get("build", 0)) if d is Dictionary else 0

static func _le_manifesto() -> void:
	var best = null
	var meu := _meu_build()
	for d in [_json("res://" + MAN), _manifesto_salvo()]:
		# manifesto de uma versão mais nova do jogo fica para quando a atualização chegar
		if d is Dictionary and meu > 0 and int(d.get("v", 0)) > meu:
			continue
		if d is Dictionary and d.get("itens") is Dictionary and (best == null or int(d.get("v", 0)) > int(best.get("v", 0))):
			best = d
	if best:
		man = best.itens
		man_v = int(best.get("v", 0))

static func _salva() -> void:
	var f := FileAccess.open(DIR + "/estado.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"inst": inst, "fila": fila, "ps": _selo(_txt_inst(inst)), "pv": SELO_V}))
		f.close()

## selo (HMAC-SHA256 com a chave do jogo, em hex)
static func _selo(txt: String) -> String:
	var k := ("dz-conteudo|%d|" % SELO_V + "Hc4u" + "R9me" + "|kt").sha256_buffer()
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, k, txt.to_utf8_buffer()).hex_encode()

## os instalados num texto que não depende da ordem nem do JSON
static func _txt_inst(d: Dictionary) -> String:
	var ks := d.keys()
	ks.sort()
	var out := "dz-inst\n"                    # nunca vazio (o HMAC não aceita texto vazio)
	for id in ks:
		var it = d[id]
		if it is Dictionary:
			out += "%s|%s|%s" % [String(id), String(it.get("h", "")), String(it.get("f", ""))]
			if (it as Dictionary).has("s"):
				out += "|%d" % int(it.s)              # tamanho do arquivo baixado (tirar ele também muda o selo)
			out += "\n"
	return out

## estado.json de antes do selo (versão antiga do jogo): fica o que tem o sha256 do manifesto (a conferência em
## segundo plano confere o arquivo de cada um)
static func _sem_selo(d: Dictionary) -> Dictionary:
	var out := {}
	for id in d:
		var it = d[id]
		if it is Dictionary and man.has(id) and String(it.get("h", "")) == String((man[id] as Dictionary).get("h", "-")):
			out[id] = it
	return out

## o manifesto do servidor guardado no celular: só vale com o selo (quem mexe nele não escolhe o que o jogo aceita)
static func _manifesto_salvo():
	var arq := DIR + "/" + MAN
	if not FileAccess.file_exists(arq) or not FileAccess.file_exists(arq + ".ps"):
		return null
	var txt := FileAccess.get_file_as_string(arq)
	if FileAccess.get_file_as_string(arq + ".ps").strip_edges() != _selo(txt):
		return null
	return JSON.parse_string(txt)

## o índice do pacote (o formato de tools/pack_tool.gd): pacote de conteúdo nunca leva código nem configuração do
## jogo. "" = limpo, "?" = não deu para ler (arquivo estragado), senão o arquivo proibido que está dentro
static func _pacote_limpo(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 96 or f.get_32() != 0x43504447:
		return "?"
	var fmt := f.get_32()
	f.get_32()
	f.get_32()
	f.get_32()
	var dir := 0
	if fmt >= 2:
		if f.get_32() & 1:
			return "?"                           # índice cifrado: o jogo não tem chave (não é pacote do jogo)
		f.get_64()
	if fmt >= 3:
		dir = f.get_64()
	for i in 16:
		f.get_32()
	if fmt >= 3:
		if dir <= 0 or dir >= f.get_length():
			return "?"
		f.seek(dir)
	var n := f.get_32()
	if n > 200000:
		return "?"
	for i in n:
		var sl := f.get_32()
		if sl > 4096 or f.eof_reached():
			return "?"
		var pb := f.get_buffer(sl)
		var z := pb.find(0)
		if z >= 0:
			pb = pb.slice(0, z)
		var p := pb.get_string_from_utf8().to_lower()
		f.get_64()
		f.get_64()
		f.get_buffer(16)
		if fmt >= 2:
			f.get_32()
		if f.eof_reached():
			return "?"
		var nome := p.get_file().trim_suffix(".remap").trim_suffix(".import")
		if nome.get_extension() in PROIBIDOS or nome in PROIBIDOS_NOMES:
			return p
	return ""

## pacote .pck inteiro (formato 3/4 do Godot 4): cabeçalho certo, índice que termina no fim do arquivo e cada arquivo
## de dentro entre o cabeçalho e o índice. Arquivo estragado (gravação cortada, pedaço faltando) quase nunca fica
## assim; inteiro, diferente do baixado e de outro tamanho = trocado por outro pacote de propósito (banido).
## A MESMA conferência está em boot.gd (pck_inteiro), para a atualização.
static func pck_inteiro(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var tam := f.get_length()
	if tam < 108 or f.get_32() != 0x43504447:
		return false
	var fmt := f.get_32()
	if fmt != 3 and fmt != 4:
		return false
	f.get_32()
	f.get_32()
	f.get_32()
	if f.get_32() & 1:
		return false                             # índice cifrado: não é pacote do jogo
	var base := f.get_64()
	var dir := f.get_64()
	if base < 0 or base > tam or dir < 104 or dir + 4 > tam:
		return false
	f.seek(dir)
	var n := f.get_32()
	if n < 1 or n > 200000:
		return false
	for i in n:
		var sl := f.get_32()
		if sl < 1 or sl > 4096 or f.get_position() + sl + 36 > tam:
			return false
		f.seek(f.get_position() + sl)
		var ofs := f.get_64()
		var sz := f.get_64()
		f.seek(f.get_position() + 20)            # md5 e marcas
		if ofs < 0 or sz < 0 or ofs > tam or sz > tam or base + ofs + sz > dir:
			return false
	return f.get_position() == tam

static func _tam(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f else -1

static func _json(path: String):
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

static func _seguro(id: String) -> String:
	return id.replace(":", "_").replace("/", "_")

# ---------------- o nó: manifesto do servidor e a fila ----------------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pede_manifesto()
	if not _conferir.is_empty():
		var lista := _conferir.duplicate(true)
		_conferir = []
		_conf_th = Thread.new()
		_conf_th.start(_confere_tudo.bind(lista))

func _pede_manifesto() -> void:
	if _http or base_url == "":
		return
	_man_try = _agora()
	_http = HTTPRequest.new()
	_http.timeout = 12.0
	add_child(_http)
	_http.request_completed.connect(_ao_manifesto)
	if _http.request(base_url + MAN_SERVIDOR + "?t=%d" % int(Time.get_unix_time_from_system())) != OK:
		_http.queue_free()
		_http = null

func _ao_manifesto(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_http.queue_free()
	_http = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var d = JSON.parse_string(body.get_string_from_utf8())
	if not (d is Dictionary and d.get("itens") is Dictionary) or int(d.get("v", 0)) < man_v:
		return
	# conteúdo de uma versão mais nova do jogo (o CI sobe o conteúdo antes da atualização): espera a
	# atualização chegar, senão este jogo velho pegaria o mapa novo
	var meu := _meu_build()
	if meu > 0 and int(d.get("v", 0)) > meu:
		_man_ok = _agora()
		return
	_man_ok = _agora()
	man = d.itens
	man_v = int(d.get("v", 0))
	var txt := body.get_string_from_utf8()
	var f := FileAccess.open(DIR + "/" + MAN, FileAccess.WRITE)
	if f:
		f.store_string(txt)
		f.close()
		var fs := FileAccess.open(DIR + "/" + MAN + ".ps", FileAccess.WRITE)
		if fs:
			fs.store_string(_selo(txt))
			fs.close()
	for id in fila.duplicate():
		if not man.has(id):
			fila.erase(id)
	_ok.clear()
	_salva()
	mudou.emit("")

func _process(dt: float) -> void:
	if _conf_th:
		_conf_recebe()
	# sem resposta do servidor ainda (sem internet ao abrir): tenta de novo a cada 40 s
	if _man_ok < 0.0 and _http == null and _agora() - _man_try > 40.0:
		_pede_manifesto()
	if _cur != "":
		_mx.lock()
		_cur_got = _got
		var st := _st
		_mx.unlock()
		if st.begins_with("ok"):
			_th.wait_to_finish()
			_instala(_cur, st.substr(3))
		elif st.begins_with("err"):
			_th.wait_to_finish()
			_falhou(_cur, st.substr(4))
		return
	if _wait > 0.0:
		_wait -= dt
		return
	if pausa or fila.is_empty():
		return
	var id := String(fila[0])
	if not precisa(id):
		fila.pop_front()
		_salva()
		mudou.emit(id)
		return
	_comeca(id)

func _comeca(id: String) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var m: Dictionary = man[id]
	var part := DIR + "/" + _seguro(id) + ".part"
	var meta := DIR + "/" + _seguro(id) + ".json"
	var mj = _json(meta)
	if not (mj is Dictionary and String(mj.get("h", "")) == String(m.h)):
		DirAccess.remove_absolute(part)                  # pedaço de outra versão: começa do zero
		var f := FileAccess.open(meta, FileAccess.WRITE)
		f.store_string(JSON.stringify({"h": String(m.h)}))
		f.close()
	var have := 0
	if FileAccess.file_exists(part):
		var pf := FileAccess.open(part, FileAccess.READ)
		have = pf.get_length()
		pf.close()
	if have > int(m.s):
		DirAccess.remove_absolute(part)
		have = 0
	_cur = id
	_got = have
	_cur_got = have
	_st = "run"
	_stop = false
	_th = Thread.new()
	_th.start(_baixa.bind(base_url + String(m.f), part, have, int(m.s)))
	mudou.emit(id)

func _instala(id: String, sha: String) -> void:
	var m: Dictionary = man.get(id, {})
	var part := DIR + "/" + _seguro(id) + ".part"
	_cur = ""
	if m.is_empty():
		fila.erase(id)
		_salva()
		return
	if sha != String(m.h):
		# arquivo estragado ou trocado no servidor no meio do download: pergunta de novo e baixa outra vez
		DirAccess.remove_absolute(part)
		_falhou(id, "arquivo com erro")
		_pede_manifesto()
		return
	var nome := "%s_%s.pck" % [_seguro(id), String(m.h).substr(0, 10)]
	DirAccess.remove_absolute(DIR + "/" + nome)
	DirAccess.rename_absolute(part, DIR + "/" + nome)
	DirAccess.remove_absolute(DIR + "/" + _seguro(id) + ".json")
	var velho := String((inst.get(id, {}) as Dictionary).get("f", ""))
	if not ProjectSettings.load_resource_pack(DIR + "/" + nome, true):
		DirAccess.remove_absolute(DIR + "/" + nome)
		_falhou(id, "não instalou")
		return
	if velho != "" and velho != nome:
		DirAccess.remove_absolute(DIR + "/" + velho)  # o velho já ligado continua aberto até fechar o jogo
	inst[id] = {"h": String(m.h), "f": nome, "s": _tam(DIR + "/" + nome)}
	_ok.erase(id)
	fila.erase(id)
	erro = ""
	_falhas = 0
	_salva()
	mudou.emit(id)

func _falhou(id: String, motivo: String) -> void:
	_cur = ""
	_falhas += 1
	erro = motivo
	if motivo.begins_with("servidor 404"):
		_pede_manifesto()                        # o arquivo saiu do servidor (versão nova): pega a lista nova
	_wait = minf(30.0, 2.0 + _falhas * 3.0)    # tenta de novo sozinho (sem internet: espera um pouco mais)
	mudou.emit(id)

func _para() -> void:
	if _cur == "":
		return
	_stop = true
	if _th and _th.is_started():
		_th.wait_to_finish()
	_stop = false
	_cur = ""

func _exit_tree() -> void:
	_stop = true
	if _th and _th.is_started():
		_th.wait_to_finish()
	_conf_parar = true
	if _conf_th and _conf_th.is_started():
		_conf_th.wait_to_finish()
		_conf_th = null

# ---------------- conferência dos pacotes ligados (anti-trapaça) ----------------

## roda fora da linha do jogo: o sha256 de cada pacote, aos pedaços (dá passagem ao jogo entre eles)
func _confere_tudo(lista: Array) -> void:
	for it in lista:
		var sha := ""
		var tam := -1
		var f := FileAccess.open(String(it[1]), FileAccess.READ)
		if f:
			var hc := HashingContext.new()
			hc.start(HashingContext.HASH_SHA256)
			tam = f.get_length()
			while f.get_position() < tam:
				if _conf_parar:
					return
				hc.update(f.get_buffer(1 << 20))
				OS.delay_msec(1)
			sha = hc.finish().hex_encode()
			f.close()
		_conf_mx.lock()
		_conf_res.append([String(it[0]), String(it[1]), String(it[2]), sha, tam])
		_conf_mx.unlock()

func _conf_recebe() -> void:
	var vivo := _conf_th.is_alive()          # antes de pegar os resultados: morta = todos já chegaram
	_conf_mx.lock()
	var res := _conf_res
	_conf_res = []
	_conf_mx.unlock()
	for r in res:
		var id := String(r[0])
		var it: Dictionary = inst.get(id, {})
		if it.is_empty() or DIR + "/" + String(it.get("f", "")) != String(r[1]):
			continue                             # trocado por uma versão nova no meio da conferência
		if String(r[3]) != String(r[2]):
			var s0 := int(it.get("s", -1))
			if s0 > 0 and int(r[4]) > 0 and int(r[4]) != s0 and pck_inteiro(String(r[1])):
				_pacote_trocado(id, "pacote %s trocado por outro (%d bytes; o baixado tinha %d)" % [id, int(r[4]), s0])
			else:
				_pacote_alterado(id, "sha256 do pacote %s diferente" % id)
	if not vivo:
		_conf_th.wait_to_finish()
		_conf_th = null

## pacote ligado trocado por outro pacote inteiro (de outro tamanho): mexeram de propósito = banido
func _pacote_trocado(id: String, x: String) -> void:
	alterados.append(id)
	inst.erase(id)
	_ok.erase(id)
	_salva()
	mudou.emit(id)
	load("res://scripts/guarda.gd").trapaca("pacote", x)

## pacote ligado que não é o baixado: sai do jogo (na próxima abertura não entra) e o jogo fica bloqueado até fechar
## (o que já está ligado não sai). Pode ser arquivo estragado (celular desligou no meio): sem ban
func _pacote_alterado(id: String, x: String) -> void:
	print("[anti-trapaça] ", x)
	alterados.append(id)
	inst.erase(id)
	_ok.erase(id)
	_salva()
	mudou.emit(id)
	load("res://scripts/banimento.gd").bloquear("pacote", TXT_PACOTE)

func _progresso(got: int, st := "") -> void:
	_mx.lock()
	_got = got
	if st != "":
		_st = st
	_mx.unlock()

## roda fora da linha do jogo: baixa continuando de onde parou e confere o arquivo no fim
func _baixa(url: String, part: String, offset: int, total: int) -> void:
	var u := url
	for hop in 10:
		var p := _parse(u)
		var c := HTTPClient.new()
		c.read_chunk_size = 65536
		if c.connect_to_host(p.host, p.port, TLSOptions.client() if p.https else null) != OK:
			_progresso(offset, "err:sem conexão")
			return
		var t0 := Time.get_ticks_msec()
		while c.get_status() == HTTPClient.STATUS_RESOLVING or c.get_status() == HTTPClient.STATUS_CONNECTING:
			c.poll()
			OS.delay_msec(20)
			if _stop:
				return
			if Time.get_ticks_msec() - t0 > 20000:
				_progresso(offset, "err:sem resposta")
				return
		if c.get_status() != HTTPClient.STATUS_CONNECTED:
			_progresso(offset, "err:sem conexão")
			return
		var hd := PackedStringArray(["User-Agent: Deadzone-Godot", "Accept: */*"])
		if offset > 0:
			hd.append("Range: bytes=%d-" % offset)
		if c.request(HTTPClient.METHOD_GET, p.path, hd) != OK:
			_progresso(offset, "err:pedido")
			return
		while c.get_status() == HTTPClient.STATUS_REQUESTING:
			c.poll()
			OS.delay_msec(10)
			if _stop:
				return
		if not c.has_response():
			_progresso(offset, "err:sem resposta")
			return
		var code := c.get_response_code()
		if code in [301, 302, 303, 307, 308]:
			var loc := _header(c.get_response_headers(), "location")
			c.close()
			if loc == "":
				_progresso(offset, "err:endereço")
				return
			u = loc if loc.begins_with("http") else ("%s://%s%s" % ["https" if p.https else "http", p.host, loc])
			continue
		if code == 416 and total > 0 and offset >= total:
			_confere(part, offset)
			return
		if code == 200:
			offset = 0                 # o servidor não continuou de onde parou: recomeça
		elif code != 206:
			_progresso(offset, "err:servidor %d" % code)
			return
		var f := FileAccess.open(part, FileAccess.READ_WRITE if offset > 0 else FileAccess.WRITE)
		if f == null:
			_progresso(offset, "err:arquivo")
			return
		f.seek_end()
		_progresso(offset)
		var last := Time.get_ticks_msec()
		while c.get_status() == HTTPClient.STATUS_BODY:
			c.poll()
			var ch := c.read_response_body_chunk()
			if ch.is_empty():
				if Time.get_ticks_msec() - last > 25000:
					f.close()
					_progresso(offset, "err:parou")
					return
				OS.delay_msec(5)
			else:
				f.store_buffer(ch)
				offset += ch.size()
				last = Time.get_ticks_msec()
				_progresso(offset)
			if _stop:
				f.close()
				return
		f.close()
		if total > 0 and offset < total:
			_progresso(offset, "err:incompleto")
			return
		_confere(part, offset)
		return
	_progresso(offset, "err:endereço")

func _confere(part: String, got: int) -> void:
	_progresso(got, "ok:" + FileAccess.get_sha256(part))

static func _parse(url: String) -> Dictionary:
	var https := url.begins_with("https://")
	var rest := url.substr(8 if https else 7)
	var s := rest.find("/")
	var hostport := rest if s < 0 else rest.substr(0, s)
	var path := "/" if s < 0 else rest.substr(s)
	var port := 443 if https else 80
	var c := hostport.find(":")
	if c >= 0:
		port = int(hostport.substr(c + 1))
		hostport = hostport.substr(0, c)
	return {"https": https, "host": hostport, "port": port, "path": path}

static func _header(h: PackedStringArray, name: String) -> String:
	for line in h:
		var i := line.find(":")
		if i > 0 and line.substr(0, i).strip_edges().to_lower() == name:
			return line.substr(i + 1).strip_edges()
	return ""
