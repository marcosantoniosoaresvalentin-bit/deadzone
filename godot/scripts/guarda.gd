## GUARDA (anti-trapaça do aparelho): roda o tempo todo, por cima de todas as telas (Game.init a cria).
##  - memória: confere o cofre (cofre.gd: vida, colete, capacete, mochila, munição, itens e pente) a cada meio
##    segundo e as tabelas de armas e itens (items.gd) a cada 2 s; número mexido por fora do jogo = banido ("memoria");
##  - relógio (só no celular): compara o relógio do jogo com a hora de um servidor do Google (cabeçalho Date);
##    relógio do jogo andando mais rápido que o de verdade (speed hack), conferido duas vezes = banido ("relogio");
##  - aparelho: o plugin DzGuarda (android_plugin/DzGuarda.java) examina o processo do jogo e o celular ao abrir,
##    a cada 90 s e no começo de cada partida; quem decide é avaliar():
##      banido na hora: Frida/injetor/Substrate dentro do jogo, ferramenta grudada no processo (3 exames seguidos),
##        depurador ligado num APK oficial (que não é depurável), APK que não é o oficial (outra chave, outro pacote
##        ou depurável), espaço virtual/clonador de apps, Xposed/LSPosed mexendo no jogo, programa de trapaça
##        instalado (GameGuardian, Lucky Patcher...);
##      só marca no relatório: root, emulador, bibliotecas de outros aplicativos.
## Nada pessoal sai daqui: o relatório só tem o que denuncia trapaça (ver o plugin).
extends Node

const BAN = preload("res://scripts/banimento.gd")
const COFRE = preload("res://scripts/cofre.gd")
const DZItems = preload("res://scripts/items.gd")

const PACOTE := "com.deadzone.godot"
## SHA-256 do certificado do APK oficial (a chave que o CI usa: o log do CI mostra o SHA256 dela). Ao publicar na
## Play Store com a assinatura da Google, acrescentar aqui também a chave da Play (Play Console > Integridade do app)
const CERTS := ["ab268964b7b759bca7bf3c6fb6167a329a7a30ef34ef3e959862433e28762788"]
const VC_NAO_DEPURA := 306       # do APK 306 em diante o oficial sai não depurável: APK depurável = alterado

## nome do arquivo (no mapa de memória do jogo) que só ferramenta de injeção tem: banido
const INJETORES := ["frida", "gum-js", "linjector", "libgadget", "libsubstrate"]
const PASTAS_INJETOR := ["/re.frida.server/", "/data/local/tmp/frida"]
## ganchos (Xposed e parentes) carregados dentro do jogo: banido. Os nomes curtos (4 letras) só valem no nome do
## arquivo: as pastas do Android têm trechos sorteados (/data/app/~~aB3x...==/) onde 4 letras podem cair por acaso
const GANCHOS := ["xposed", "lsposed", "sandhook"]
const GANCHOS_ARQ := ["lspd", "edxp"]
## root aparecendo dentro do processo (Magisk/Zygisk/Riru): só marca
const ROOT_MAPA := ["magisk", "zygisk", "riru"]
## linhas de execução que só o Frida cria (gmain/gdbus sozinhas só marcam: a GLib também usa esses nomes)
const LINHAS_INJETOR := ["gum-js-loop", "frida", "pool-frida", "linjector"]
const LINHAS_GLIB := ["gmain", "gdbus"]

const EXAME_S := 90.0            # exame do aparelho de tempos em tempos
const TRACER_SEGUIDOS := 3       # alguém grudado no processo: confere 3 vezes seguidas antes de banir
const TRACER_REPETE_S := 4.0

const RELOGIO_URLS := ["https://connectivitycheck.gstatic.com/generate_204", "https://www.gstatic.com/generate_204"]
const RELOGIO_PARTIDA_S := 60.0
const RELOGIO_COMECO_S := 30.0   # as 4 primeiras amostras (antes disso não dá para comparar)
const RELOGIO_FORA_S := 180.0
const RELOGIO_DE_NOVO_S := 10.0  # relógio adiantado: confere logo de novo
const RELOGIO_MAX := 40          # amostras guardadas
const RELOGIO_FOLGA_MS := 2500.0
const RELOGIO_DERIVA := 0.02     # 2% do tempo passado (um relógio de verdade erra 0,005%)
const MESES := ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]

const CENA_SAGUAO := "res://scenes/Lobby.tscn"
const CENA_CARREGANDO := "res://scenes/Start.tscn"
const CENAS_PARTIDA := ["res://scenes/Match.tscn", "res://scenes/Espera.tscn"]

## aplicativos procurados no celular: pacote -> [tipo, nome]. A MESMA lista de android_plugin/apps_vigiados.txt
## (de onde sai o <queries> do manifesto; o teste confere as duas). trapaca = banido; root/gancho/virtual = marca
const APPS := {
	"catch_.me_.if_.you_.can_": ["trapaca", "GameGuardian"],
	"com.chelpus.lackypatch": ["trapaca", "Lucky Patcher"],
	"com.chelpus.luckypatcher": ["trapaca", "Lucky Patcher"],
	"com.dimonvideo.luckypatcher": ["trapaca", "Lucky Patcher"],
	"com.forpda.lp": ["trapaca", "Lucky Patcher"],
	"com.android.vending.billing.InAppBillingService.LUCK": ["trapaca", "Lucky Patcher"],
	"com.android.vending.billing.InAppBillingService.CLON": ["trapaca", "Lucky Patcher"],
	"com.android.vending.billing.InAppBillingService.CRAC": ["trapaca", "Lucky Patcher"],
	"com.android.vending.billing.InAppBillingService.LOCK": ["trapaca", "Lucky Patcher"],
	"com.android.vending.billing.InAppBillingService.COIN": ["trapaca", "Lucky Patcher"],
	"com.android.vending.billing.InAppBillingService.BINH": ["trapaca", "Lucky Patcher"],
	"ru.aaaaaaac.installer": ["trapaca", "Lucky Patcher"],
	"org.sbtools.gamehack": ["trapaca", "SB Game Hacker"],
	"com.cih.game_cih": ["trapaca", "Game CIH"],
	"com.cih.gamecih2": ["trapaca", "Game CIH"],
	"cn.maocai.gamekiller": ["trapaca", "Game Killer"],
	"cn.maocai.gameki11er": ["trapaca", "Game Killer"],
	"com.xmodgame": ["trapaca", "Xmodgames"],
	"com.huluxia.gametools": ["trapaca", "HuluXia"],
	"com.topjohnwu.magisk": ["root", "Magisk"],
	"io.github.huskydg.magisk": ["root", "Magisk"],
	"io.github.vvb2060.magisk": ["root", "Magisk"],
	"me.weishu.kernelsu": ["root", "KernelSU"],
	"me.bmax.apatch": ["root", "APatch"],
	"eu.chainfire.supersu": ["root", "SuperSU"],
	"com.koushikdutta.superuser": ["root", "Superuser"],
	"com.noshufou.android.su": ["root", "Superuser"],
	"com.thirdparty.superuser": ["root", "Superuser"],
	"com.yellowes.su": ["root", "Superuser"],
	"com.kingroot.kinguser": ["root", "KingRoot"],
	"com.kingo.root": ["root", "Kingo Root"],
	"com.smedialink.oneclickroot": ["root", "One Click Root"],
	"com.zhiqupk.root.global": ["root", "Root"],
	"com.alephzain.framaroot": ["root", "Framaroot"],
	"com.devadvance.rootcloak": ["root", "RootCloak"],
	"com.devadvance.rootcloakplus": ["root", "RootCloak"],
	"com.amphoras.hidemyroot": ["root", "Hide My Root"],
	"com.amphoras.hidemyrootadfree": ["root", "Hide My Root"],
	"com.formyhm.hideroot": ["root", "Hide Root"],
	"com.formyhm.hiderootPremium": ["root", "Hide Root"],
	"com.tsng.hidemyapplist": ["root", "Hide My Applist"],
	"com.zachspong.temprootremovejb": ["root", "Temp Root Remove"],
	"com.ramdroid.appquarantine": ["root", "App Quarantine"],
	"de.robv.android.xposed.installer": ["gancho", "Xposed"],
	"org.meowcat.edxposed.manager": ["gancho", "EdXposed"],
	"com.solohsu.android.edxp.manager": ["gancho", "EdXposed"],
	"org.lsposed.manager": ["gancho", "LSPosed"],
	"io.va.exposed": ["gancho", "VirtualXposed"],
	"io.va.exposed64": ["gancho", "VirtualXposed"],
	"com.saurik.substrate": ["gancho", "Substrate"],
	"com.lbe.parallel.intl": ["virtual", "Parallel Space"],
	"com.lbe.parallel.intl.arm64": ["virtual", "Parallel Space"],
	"com.excelliance.dualaid": ["virtual", "Dual Space"],
	"com.ludashi.dualspace": ["virtual", "Dual Space"],
	"com.parallel.space.lite": ["virtual", "Parallel Space"],
	"com.parallel.space.pro": ["virtual", "Parallel Space"],
	"com.applisto.appcloner": ["virtual", "App Cloner"],
	"com.vmos.glb": ["virtual", "VMOS"],
	"com.vmos.app": ["virtual", "VMOS"],
	"com.x8zs.sandbox": ["virtual", "X8 Sandbox"],
	"com.polestar.domultiple": ["virtual", "Multiple Accounts"],
}

static var eu = null                 # a guarda viva
static var ultimo := {}              # último exame do aparelho avaliado (vai para a nuvem na fase 3)
static var _pego := false            # já banido nesta abertura: não repete
static var _re_dir: RegEx = null
static var _re_files: RegEx = null

var _plugin: Object = null
var _foto := 0
var _t_cofre := 0.0
var _t_tab := 0.0
var _t_aviso := 0.0
var _exame_t := 2.0                  # segundos até o próximo exame do aparelho
var _examinando := 0.0               # > 0: esperando a resposta do plugin (segundos)
var _tracer_pid := 0
var _tracer_n := 0
var _cena := ""
var _amostras: Array = []            # relógio: [lo, hi, t1] em ms (ver amostra())
var _violas := 0
var _rel_t := 25.0
var _rel_on := false
var _rel_pedindo := false
var _http: HTTPRequest = null
var _http_t0 := 0
var _http_i := 0

## MENU DE TESTE DO ANTI-HACKER (menu_teste.gd): o speed hack de teste acelera o relógio que a guarda vê. Só adianta
## (pode fazer a guarda pegar, nunca esconder nada); fora do teste fica 1
static var acelera := 1.0
static var _ac_t0 := 0
static var _ac_mais := 0.0

func _ready() -> void:
	eu = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_foto = foto_tabelas()
	if Engine.has_singleton("DzGuarda"):
		_plugin = Engine.get_singleton("DzGuarda")
		_plugin.connect("examinou", _examinou)
	# pacote do jogo alterado de propósito (boot.gd e baixar.gd veem antes do perfil carregar): banido agora
	if Engine.has_meta("dz_pacote"):
		var x := String(Engine.get_meta("dz_pacote"))
		Engine.remove_meta("dz_pacote")
		trapaca("pacote", x)
	if Engine.has_meta("dz_pacote_marca"):
		print("[anti-trapaça] marca: ", Engine.get_meta("dz_pacote_marca"))   # arquivo estragado: baixou de novo
	_rel_on = OS.has_feature("mobile") or Game.args().has("--guarda-relogio")
	if _rel_on:
		_http = HTTPRequest.new()
		_http.timeout = 15.0
		_http.request_completed.connect(_relogio_veio)
		add_child(_http)

func _exit_tree() -> void:
	if eu == self:
		eu = null

func _process(dt: float) -> void:
	var cs := get_tree().current_scene
	var nome := cs.scene_file_path if cs else ""
	if nome != _cena:
		_cena = nome
		if nome in CENAS_PARTIDA:
			_exame_t = minf(_exame_t, 3.0)          # começo de partida: examina o aparelho logo
		_t_aviso = 1.0
	# banido (ou bloqueado por arquivo baixado estragado): na partida volta para o saguão, no saguão o aviso fica por cima
	_t_aviso += dt
	if _t_aviso >= 1.0:
		_t_aviso = 0.0
		if not BAN.ativo().is_empty() or not BAN.bloqueio.is_empty():
			_mostrar()
	if _pego:
		return
	# memória: o cofre a cada meio segundo, as tabelas a cada 2 s
	_t_cofre += dt
	if _t_cofre >= 0.5:
		_t_cofre = 0.0
		var r := COFRE.conferir()
		if r != "":
			trapaca("memoria", r)
			return
	_t_tab += dt
	if _t_tab >= 2.0:
		_t_tab = 0.0
		if foto_tabelas() != _foto:
			trapaca("memoria", "tabela de armas e itens")
			return
	# o aparelho (plugin)
	if _plugin:
		if _examinando > 0.0:
			_examinando += dt
			if _examinando > 30.0:
				_examinando = 0.0                     # o plugin não respondeu: tenta de novo mais tarde
		else:
			_exame_t -= dt
			if _exame_t <= 0.0:
				_examinar()
	# relógio (celular)
	if _rel_on and not _rel_pedindo:
		_rel_t -= dt
		if _rel_t <= 0.0:
			_relogio_pede()

## relógio do jogo (ms) como a guarda vê: o do celular (um speed hack de verdade acelera este relógio)
static func ms() -> int:
	var t := Time.get_ticks_msec()
	var mais := _ac_mais
	if acelera > 1.0:
		mais += float(t - _ac_t0) * (acelera - 1.0)
	return t + int(mais)

## menu de teste: relógio f vezes mais rápido daqui em diante (1 = normal; o que já adiantou continua adiantado,
## como no speed hack de verdade)
static func acelerar(f: float) -> void:
	var t := Time.get_ticks_msec()
	if acelera > 1.0:
		_ac_mais += float(t - _ac_t0) * (acelera - 1.0)
	acelera = maxf(1.0, f)
	_ac_t0 = t

## menu de teste: pergunta a hora da internet agora (sem esperar a próxima vez)
func relogio_agora() -> void:
	if _rel_on and not _rel_pedindo and not _pego:
		_rel_t = 0.0

# ---------------- banido / bloqueado ----------------
## trapaça comprovada: banido na hora (conta e aparelho) e o aviso aparece (na partida, volta para o saguão)
static func trapaca(motivo: String, detalhe := "") -> void:
	if _pego:
		return
	_pego = true
	BAN.banir_eu(motivo, 0, detalhe)
	print("[anti-trapaça] ", motivo, ": ", detalhe)
	_mostrar()

## aviso por cima (banido ou bloqueado): no saguão e na tela de carregamento na hora; na partida volta para o
## saguão, que mostra o aviso; na abertura (atualização) a tela de carregamento mostra logo em seguida
static func _mostrar() -> void:
	var tr := Engine.get_main_loop() as SceneTree
	if tr == null or tr.current_scene == null:
		return
	var cs := tr.current_scene
	if cs.scene_file_path == CENA_SAGUAO or (cs.scene_file_path == CENA_CARREGANDO and not BAN.ativo().is_empty()):
		BAN.tela(cs)
	elif cs.scene_file_path in CENAS_PARTIDA:
		Game.go_lobby()

# ---------------- exame do aparelho (plugin DzGuarda) ----------------
func _examinar() -> void:
	_examinando = 0.001
	_exame_t = EXAME_S
	_plugin.examinar(",".join(PackedStringArray(APPS.keys())))

func _examinou(json: String) -> void:
	_examinando = 0.0
	var r = JSON.parse_string(json)
	if not (r is Dictionary):
		return
	var a := avaliar(r)
	ultimo = a
	# alguém grudado no processo (depurador, ferramenta de memória): o mesmo, 3 exames seguidos = banido
	var tp := int(a.tracer)
	if tp > 0:
		_tracer_n = _tracer_n + 1 if tp == _tracer_pid else 1
		_tracer_pid = tp
		if _tracer_n >= TRACER_SEGUIDOS:
			trapaca("ferramenta", "programa grudado no processo do jogo (%d)" % tp)
			return
		_exame_t = TRACER_REPETE_S
	else:
		_tracer_pid = 0
		_tracer_n = 0
	if String(a.ban) != "":
		trapaca(String(a.ban), String(a.ban_x))

static func _lista(r: Dictionary, k: String) -> Array:
	var v = r.get(k, [])
	return v if v is Array else []

## o que fazer com o relatório do plugin: {ban, ban_x, marcas, tracer}
## (ban = motivo do banimento, ban_x = o que foi achado; marcas = só para o relatório)
static func avaliar(r: Dictionary) -> Dictionary:
	var out := {"ban": "", "ban_x": "", "marcas": [], "tracer": int(r.get("tracer", 0))}
	var marcas: Array = out.marcas
	var dbg := bool(r.get("dbg", false))
	var vc := int(r.get("vc", 0))
	var pkg := String(r.get("pkg", ""))
	var gancho_x := "Xposed/LSPosed dentro do jogo" if bool(r.get("xp", false)) else ""
	# 1) ferramenta de injeção dentro do jogo (mapa de memória e linhas de execução): banido
	for l in _lista(r, "maps"):
		var s := String(l).to_lower()
		var arq := s.get_file()
		var achou := ""
		for k in INJETORES:
			if arq.contains(k):
				achou = k
		for k in PASTAS_INJETOR:
			if s.contains(k):
				achou = k
		if achou != "" and out.ban == "":
			out.ban = "ferramenta"
			out.ban_x = "injetor no jogo: " + String(l).get_file()
		if s.begins_with("/data/local/tmp/"):
			if dbg:
				marcas.append("tmp")
			elif out.ban == "":
				out.ban = "ferramenta"
				out.ban_x = "biblioteca de /data/local/tmp no jogo: " + String(l).get_file()
		if gancho_x == "":
			for k in GANCHOS:
				if s.contains(k):
					gancho_x = "Xposed no jogo: " + String(l).get_file()
			for k in GANCHOS_ARQ:
				if arq.contains(k):
					gancho_x = "Xposed no jogo: " + String(l).get_file()
		for k in ROOT_MAPA:
			if s.contains(k) and not marcas.has("root"):
				marcas.append("root")
	for f in _lista(r, "fios"):
		var n := String(f).to_lower()
		for k in LINHAS_INJETOR:
			if n.contains(k) and out.ban == "":
				out.ban = "ferramenta"
				out.ban_x = "linha de execução de injetor: " + String(f)
		for k in LINHAS_GLIB:
			if n.contains(k) and not marcas.has("glib"):
				marcas.append("glib")
	# 2) depurador Java ligado: num APK oficial (não depurável) só com o jogo alterado
	if bool(r.get("dbgcon", false)):
		if dbg:
			marcas.append("depurador")
		elif out.ban == "":
			out.ban = "ferramenta"
			out.ban_x = "depurador ligado no jogo"
	# 3) o próprio aplicativo: outro pacote, outra chave ou depurável = APK alterado: banido
	var cx := ""
	var cx_x := ""
	var certs := _lista(r, "cert")
	if pkg != "" and pkg != PACOTE:
		cx = "app"
		cx_x = "pacote " + pkg.left(60)
	elif not CERTS.is_empty() and not certs.is_empty() and not certs.any(func(c): return String(c).to_lower() in CERTS):
		cx = "app"
		cx_x = "chave " + String(certs[0]).to_lower().left(16)
	elif dbg and vc >= VC_NAO_DEPURA:
		cx = "app"
		cx_x = "APK depurável (versão %d)" % vc
	if certs.is_empty():
		marcas.append("sem chave")
	# 4) espaço virtual / clonador: o jogo roda dentro de outro aplicativo: banido
	if cx == "":
		var onde := _virtual_onde(r, pkg if pkg != "" else PACOTE)
		if onde != "":
			cx = "virtual"
			cx_x = onde
	# 5) Xposed/LSPosed mexendo no jogo: banido
	if cx == "" and gancho_x != "":
		cx = "gancho"
		cx_x = gancho_x
	# 6) aplicativos instalados (programa de trapaça: banido; os outros só marcam)
	var trap: Array = []
	for p in _lista(r, "apps"):
		var e = APPS.get(String(p))
		if e == null:
			continue
		if String(e[0]) == "trapaca":
			if not trap.has(String(e[1])):
				trap.append(String(e[1]))
		elif not marcas.has(String(e[0])):
			marcas.append(String(e[0]))
	if cx == "" and not trap.is_empty():
		cx = "trapaca"
		cx_x = "instalado: " + ", ".join(PackedStringArray(trap))
	# 7) só marcas
	if not _lista(r, "su").is_empty() and not marcas.has("root"):
		marcas.append("root")
	if String(r.get("tags", "")).contains("test-keys"):
		marcas.append("test-keys")
	if not _lista(r, "emu").is_empty():
		marcas.append("emulador")
	if not _lista(r, "outros").is_empty():
		marcas.append("outros")
	if out.ban == "" and cx != "":
		out.ban = cx
		out.ban_x = cx_x
	return out

## rodando dentro de outro aplicativo? (a pasta do jogo, o APK ou o nome do processo não são os do Android)
static func _virtual(r: Dictionary, pkg: String) -> bool:
	return _virtual_onde(r, pkg) != ""

## o que mostrou o espaço virtual ("" = o jogo roda direto no Android)
static func _virtual_onde(r: Dictionary, pkg: String) -> String:
	if _re_dir == null:
		var p := pkg.replace(".", "\\.")
		_re_dir = RegEx.create_from_string("^(/data/(data|user/\\d+|user_de/\\d+)|/mnt/expand/[^/]+/user/\\d+)/" + p + "$")
		_re_files = RegEx.create_from_string("^(/data/(data|user/\\d+|user_de/\\d+)|/mnt/expand/[^/]+/user/\\d+|/data_mirror/data_ce/[^/]+/\\d+)/" + p + "/files$")
	var d := String(r.get("dir", ""))
	if d != "" and _re_dir.search(d) == null:
		return "pasta " + d.left(100)
	var f := String(r.get("files", ""))
	if f != "" and _re_files.search(f) == null:
		return "pasta " + f.left(100)
	var s := String(r.get("src", ""))
	if s.begins_with("/data/data/") or s.begins_with("/data/user/"):
		return "APK em " + s.left(100)              # o APK dentro da pasta de outro aplicativo
	var pr := String(r.get("proc", ""))
	if pr != "" and pr != pkg and not pr.begins_with(pkg + ":"):
		return "processo " + pr.left(60)
	return ""

# ---------------- tabelas de armas e itens ----------------
## impressão de todos os números das tabelas (dano, cadência, pente, alcance, colete, mochila...): o hash do
## Godot percorre tudo em C++ (rápido, cabe a cada 2 s até em celular fraco)
static func foto_tabelas() -> int:
	return foto_de([DZItems.WEAPONS, DZItems.ITEMS, DZItems.CAL, DZItems.ARMOR_CUT, DZItems.BAG_CAP, DZItems.MONEY_BAGS])

static func foto_de(tabelas: Array) -> int:
	return tabelas.hash()

# ---------------- relógio (speed hack) ----------------
## Cada amostra é um intervalo onde com certeza está a diferença (hora do servidor - relógio do jogo):
## o servidor escreveu a hora D (segundos) em algum momento entre o pedido sair (t0) e a resposta chegar (t1).
## Com o relógio do jogo honesto essa diferença nunca diminui (o celular dormindo só aumenta); acelerado, diminui.
static func amostra(data: String, t0: int, t1: int) -> Array:
	var u := data_http(data)
	if u <= 0 or t1 < t0 or t1 - t0 > 15000:
		return []
	var ms := float(u) * 1000.0
	return [ms - float(t1), ms + 1000.0 - float(t0), float(t1)]

## a amostra nova mostra o relógio do jogo correndo na frente? (com 4 antigas ou mais, contra pelo menos 2 e mais
## da metade delas: uma ou duas respostas estranhas de servidor não condenam ninguém)
static func viola(antes: Array, nova: Array) -> bool:
	if antes.size() < 4:
		return false
	var c := 0
	for a in antes:
		if float(a[0]) - float(nova[1]) > RELOGIO_FOLGA_MS + RELOGIO_DERIVA * (float(nova[2]) - float(a[2])):
			c += 1
	return c >= 2 and c * 2 > antes.size()

## "Sat, 19 Dec 2026 12:34:56 GMT" -> segundos Unix (0 = não deu)
static func data_http(h: String) -> int:
	var p := h.strip_edges().replace(",", " ").split(" ", false)
	if p.size() > 0 and not p[0].is_valid_int():
		p = p.slice(1)
	if p.size() < 4:
		return 0
	var dia := p[0].to_int()
	var mes := MESES.find(p[1].to_lower().left(3)) + 1
	var ano := p[2].to_int()
	var hms := p[3].split(":")
	if mes <= 0 or hms.size() != 3 or ano < 2020 or ano > 2200 or dia < 1 or dia > 31:
		return 0
	return Time.get_unix_time_from_datetime_dict({"year": ano, "month": mes, "day": dia,
		"hour": hms[0].to_int(), "minute": hms[1].to_int(), "second": hms[2].to_int()})

## de onde vem a hora (teste no computador: --relogio_url=endereço do servidor de teste)
func _urls() -> Array:
	for a in Game.args():
		if a.begins_with("--relogio_url="):
			return [a.substr(14)]
	return RELOGIO_URLS

func _relogio_pede() -> void:
	_rel_pedindo = true
	_http_t0 = ms()
	var us := _urls()
	var url: String = us[_http_i % us.size()]
	if _http.request(url, PackedStringArray(["Cache-Control: no-cache"])) != OK:
		_rel_pedindo = false
		_http_i += 1
		_rel_t = 60.0

func _relogio_veio(result: int, code: int, headers: PackedStringArray, _body: PackedByteArray) -> void:
	_rel_pedindo = false
	var t1 := ms()
	_rel_t = RELOGIO_PARTIDA_S if _cena in CENAS_PARTIDA else RELOGIO_FORA_S
	if _amostras.size() < 4:
		_rel_t = RELOGIO_COMECO_S
	if result != HTTPRequest.RESULT_SUCCESS or code <= 0:
		_http_i += 1                                # sem internet ou servidor fora: tenta o outro depois
		_rel_t = minf(_rel_t, 60.0)
		return
	var data := ""
	for h in headers:
		if h.to_lower().begins_with("date:"):
			data = h.substr(5).strip_edges()
	var a := amostra(data, _http_t0, t1)
	if a.is_empty() or _pego:
		return
	if viola(_amostras, a):
		_violas += 1
		_rel_t = RELOGIO_DE_NOVO_S
		if _violas >= 2:
			trapaca("relogio", "relógio do jogo correndo mais rápido que a hora da internet")
			return
	else:
		_violas = 0
	_amostras.append(a)
	while _amostras.size() > RELOGIO_MAX:
		_amostras.pop_front()
