## SALA DE ESPERA da sala personalizada (tela cheia, por cima do saguão). Abre depois de CRIAR SALA (sala_criar.gd)
## ou de entrar numa sala pela lista SALAS (salas_lista.gd), sempre com a rede da sala (net, sala_net.gd).
##  - em cima: SAIR (pergunta antes; o dono fecha a sala para todos), o nome da sala, o modo (1 x 1, 2 x 2, 4 x 4),
##    o cadeado da sala privada, o CÓDIGO com o botão de copiar e o MAPA da sala ("<mapa> · sem bots");
##  - no meio: as duas equipes, VERMELHA (lado 0) à esquerda e AMARELA (lado 1) à direita, espelhadas (as fotos
##    ficam nas pontas da tela). Vaga com jogador: foto (coroa no dono), nome, nível, PRONTO ou AGUARDANDO, o
##    microfone (acende e as barrinhas mexem quando a pessoa fala: sinal falando do voz.gd) e o botão de som que
##    muta aquele jogador (não aparece na minha vaga). Vaga livre: VAGA LIVRE e, na outra equipe, TOCAR PARA
##    TROCAR. Tocar em qualquer lugar da outra equipe troca de equipe (net.trocar); o dono toca num jogador para
##    EXPULSAR (com pergunta);
##  - embaixo: MICROFONE (apagado com aviso quando o aplicativo não tem microfone: voz.pode_mic) e SOM, quantos
##    jogadores e prontos, uma dica e o botão grande: PRONTO / CANCELAR (membro; pode_pronto) ou INICIAR (dono:
##    aceso só com todos prontos e alguém em cada equipe; apagado diz o que falta; pode_iniciar). Antes deles a tela
##    confere o mapa da sala: as Arenas da Ilha pedem o mapa da ilha baixado (o saguão oferece baixar).
## Começou (net.comecou): ao_comecar.call(info) ou, sem ele, Game.sel["match"] = info + Game.go_match(). A sala
## fechou, fui expulso ou a conexão caiu (net.fechou): aviso e a tela fecha. O voz.gd é carregado na hora (load):
## sem ele a tela funciona sem voz. Tudo o que vem da rede é conferido (tipo, chave faltando): o APK de lançamento
## fecha com erro de tipo.
extends CanvasLayer

const Nuvem = preload("res://scripts/nuvem.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const Baixar := preload("res://scripts/baixar.gd")       # o mapa da sala precisa estar no celular para jogar
const PF := preload("res://scripts/mapa_perfil.gd")      # os nomes dos mapas do Contra Squad
const VOZ_GD := "res://scripts/voz.gd"
const FUNDO := Color("0d1012")             # TEMA.GRAFITE
const VERM := Color("c03a30")              # TEMA.VERMELHO (alerta)
const OURO := Color("8e989e")              # filetes e bordas: TEMA.METAL
const YEL := Color("d0d6d9")               # TEMA.METAL_CLARO (código, nível: o âmbar fica só nas ações)
const INK := Color("1a1308")               # TEMA.TINTA
const CINZA := Color("b2b9b2")             # TEMA.TEXTO_2
const VERDE := Color("a9bd70")             # TEMA.VERDE_CLARO (pronto, ligado)
const AMBAR := Color("e0a33c")             # TEMA.AMBAR (aguardando, falta)
const EU := Color("a9bd70")                # a minha vaga: a moldura verde do escolhido
const COLS := [Color(0.93, 0.2, 0.16), Color(1.0, 0.78, 0.15)]     # equipes (contra.gd COLS): VERMELHA e AMARELA
const EQUIPE_N := ["EQUIPE VERMELHA", "EQUIPE AMARELA"]
const VAGAS := {"1v1": 1, "2v2": 2, "4v4": 4}
const MODO_N := {"1v1": "1 x 1", "2v2": "2 x 2", "4v4": "4 x 4"}
const FALA_MS := 320               # sem o sinal falando nesse tempo: parou de falar
const PR_MS := 2500                # PRONTO apertado agora vale até o estado do dono confirmar (ou esse tempo)
const INI_MS := 6000               # INICIAR apertado sem a partida começar nesse tempo: libera o botão de novo

## ícones que não existem em assets/icons, desenhados aqui no mesmo traço dos outros (48 x 48, linha de 3)
const SVG_TRACO := "<svg xmlns='http://www.w3.org/2000/svg' width='48' height='48' viewBox='0 0 48 48' fill='none' stroke='#fff' stroke-width='3' stroke-linecap='round' stroke-linejoin='round'>%s</svg>"
const SVG_PURO := "<svg xmlns='http://www.w3.org/2000/svg' width='48' height='48' viewBox='0 0 48 48'>%s</svg>"
const SVG := {
	"mic": "<rect x='17' y='5' width='14' height='24' rx='7'/><path d='M10 22a14 14 0 0 0 28 0M24 36v7M17 43h14'/>",
	"mic_off": "<rect x='17' y='5' width='14' height='24' rx='7'/><path d='M10 22a14 14 0 0 0 28 0M24 36v7M17 43h14'/><path d='M7 6l34 36' stroke-width='3.6'/>",
	"mudo": "<path d='M6 18h8l10-8v28l-10-8H6z'/><path d='M32 19l10 10M42 19L32 29'/>",
	"play": "<path d='M15 9l24 15-24 15z' fill='#fff'/>",
	# coroa dourada do dono (com o degradê do cartão)
	"*coroa": "<defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#fff4b8'/><stop offset='0.5' stop-color='#ffc933'/><stop offset='1' stop-color='#d4840c'/></linearGradient></defs><path d='M7 35L4.5 14.5 15.5 23 24 8.5 32.5 23 43.5 14.5 41 35z' fill='url(#g)' stroke='#4a2c00' stroke-width='2.4' stroke-linejoin='round'/><rect x='6.5' y='36.5' width='35' height='6' rx='1.8' fill='url(#g)' stroke='#4a2c00' stroke-width='2.4'/><circle cx='4.5' cy='13.5' r='2.8' fill='#fff4b8' stroke='#4a2c00' stroke-width='1.8'/><circle cx='24' cy='7.5' r='3' fill='#fff4b8' stroke='#4a2c00' stroke-width='1.8'/><circle cx='43.5' cy='13.5' r='2.8' fill='#fff4b8' stroke='#4a2c00' stroke-width='1.8'/><circle cx='24' cy='27' r='3' fill='#e53935' stroke='#4a2c00' stroke-width='1.4'/>",
	# emblema da sala (a casa dourada com a turma dentro, como no cartão)
	"*emblema": "<path d='M6 23L24 8l18 15' fill='none' stroke='#ffc933' stroke-width='3.6' stroke-linecap='round' stroke-linejoin='round'/><path d='M33 10v5.5' stroke='#ffc933' stroke-width='3.6' stroke-linecap='round'/><path d='M11 20v21h26V20' fill='none' stroke='#ffc933' stroke-width='3.6' stroke-linecap='round' stroke-linejoin='round'/><circle cx='24' cy='26' r='3.6' fill='#fff'/><path d='M17.6 38.5c0-4.2 2.8-6.9 6.4-6.9s6.4 2.7 6.4 6.9z' fill='#fff'/><circle cx='16.6' cy='29' r='2.6' fill='#d9dde3'/><path d='M12.4 38.5c0-3.1 1.8-5.1 4.2-5.1 1 0 1.9.3 2.6.8-1 1.2-1.6 2.6-1.8 4.3z' fill='#d9dde3'/><circle cx='31.4' cy='29' r='2.6' fill='#d9dde3'/><path d='M35.6 38.5c0-3.1-1.8-5.1-4.2-5.1-1 0-1.9.3-2.6.8 1 1.2 1.6 2.6 1.8 4.3z' fill='#d9dde3'/>",
}

var net                            # sala_net.gd: a rede da sala (estado em net.sala)
var lobby                          # o saguão (pode ser null)
var ao_comecar: Callable           # integração: a partida começou (o info do dono)
var pode_pronto: Callable          # -> "" pode apertar PRONTO; senão o aviso para mostrar
var pode_iniciar: Callable         # -> "" pode INICIAR; senão o aviso
var voz                            # voz.gd (criado aqui; os testes passam um falso antes de abrir a tela)
var ct_ate := -1                   # o cartão usado para criar (vem da CRIAR SALA; a integração lê daqui ou da rede)

var root: Control
var _vs := Vector2(1280, 720)
var _corpo: Control                # tudo o que muda com o estado (refeito quando a assinatura muda)
var _janela: Control               # janelinha aberta (sair / expulsar)
var _janela_pid := ""              # quem a janela de expulsar mostra (saiu da sala: a janela fecha)
var _sig := ""
var _t_sig := 0.0
var _fala := {}                    # pid -> [ms do último sinal falando, nível 0..1]
var _vivos := {}                   # pid -> {"v": nível mostrado, "c": [desenhos que mexem com a voz]}
var _pr_local := -1                # PRONTO que eu apertei agora (0/1), até o estado do dono confirmar
var _pr_ms := 0
var _iniciando := false            # dono apertou INICIAR: espera o começo (net.comecou)
var _ini_ms := 0
var _saindo := false
var _comecou := false
var _fechando := false
var _voz_parada := false
var _voz_ligada := false           # voz.ligar só com o prefixo da sala (o membro recebe depois de entrar)
var _teve_sala := false            # já chegou um estado (sala vazia depois disso: saindo; não mostra "Conectando")
var _vazia_ms := 0                 # desde quando a sala está vazia depois de ter estado
var _tinha_net := false
var _atualiza_pend := false
var _mic_rede := -1                # o microfone que a sala mostra para mim (0/1; -1 antes do primeiro estado)
var _top := 104.0                  # onde começam as colunas das equipes
var _base := 620.0                 # onde começa a faixa de baixo
var _cw := 572.0                   # largura de cada coluna
var _cx := PackedFloat32Array([20.0, 688.0])
static var _svgs := {}             # ícones desenhados: "nome@px" -> textura

func _ready() -> void:
	layer = 21                       # acima do inventário (19), abaixo da loja (25) e dos avisos (40)
	_vs = get_viewport().get_visible_rect().size
	_geo()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = TEMA.tema()                    # o tema do jogo não atravessa a camada
	add_child(root)
	_lobby_ui(false)
	_fundo()
	_corpo = Control.new()
	_corpo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_corpo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_corpo)
	_ligar_rede()
	_ligar_voz()
	_atualiza(true)
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)

func _exit_tree() -> void:
	_parar_voz()

func _process(dt: float) -> void:
	_t_sig -= dt
	if _t_sig <= 0.0:
		_t_sig = 0.4
		_atualiza()          # pega o que mudou sem o sinal mudou (microfone liberado, tempo do PRONTO)
	_anima_voz(dt)

## colunas: duas iguais com o VS no meio; na tela larga ficam no máximo 680 de largura (sobra vai para o meio)
func _geo() -> void:
	var m := 20.0
	var meio := clampf(_vs.x * 0.075, 84.0, 140.0)
	_cw = minf(680.0, (_vs.x - 2.0 * m - meio) * 0.5)
	meio = _vs.x - 2.0 * m - 2.0 * _cw
	_cx = PackedFloat32Array([m, m + _cw + meio])
	_top = 104.0
	_base = _vs.y - 100.0

# ---------------- dados da rede (sempre conferidos) ----------------

static func _txt(v, padrao := "") -> String:
	if v is String:
		return v
	if v is StringName:
		return String(v)
	if v is int or v is bool:
		return str(v)
	if v is float:
		return str(int(v)) if is_finite(v) and v == floorf(v) and absf(v) < 1e15 else str(v)
	return padrao

static func _int(v, padrao := 0) -> int:
	if v is int:
		return v
	if v is float:
		return int(v) if is_finite(v) and absf(v) < 1e15 else padrao
	if v is bool:
		return 1 if v else 0
	if v is String and (v as String).is_valid_int():
		return (v as String).to_int()
	return padrao

static func _flt(v, padrao := 0.0) -> float:
	if v is float:
		return v if is_finite(v) else padrao
	if v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return (v as String).to_float()
	return padrao

static func _bool(v) -> bool:
	if v is bool:
		return v
	if v is int:
		return v != 0
	if v is float:
		return v != 0.0
	if v is String:
		return v == "true" or v == "1"
	return false

## chama um método da rede se ela existir e tiver o método (a rede é de outro arquivo: nada de erro aqui)
func _n(m: String, args: Array = [], padrao = null) -> Variant:
	if is_instance_valid(net) and net.has_method(m):
		return net.callv(m, args)
	return padrao

func _sala() -> Dictionary:
	if not is_instance_valid(net):
		return {}
	var s = net.get("sala")
	return s if s is Dictionary else {}

## vagas por equipe (1, 2 ou 4)
func _vagas() -> int:
	var m := _txt(_sala().get("modo"))
	if VAGAS.has(m):
		return int(VAGAS[m])
	var n := _int(_n("vagas", [], 0))
	return clampi(n, 1, 4) if n > 0 else 2

func _modo() -> String:
	var m := _txt(_sala().get("modo"))
	if VAGAS.has(m):
		return m
	var n := _vagas()
	return "1v1" if n == 1 else ("4v4" if n >= 3 else "2v2")

## o mapa da sala: as Arenas da Ilha só com o nome exato; o resto (sala sem o campo, lixo) é o próprio do Contra Squad
func _mapa() -> String:
	return PF.ARENAS_ILHA if _txt(_sala().get("map")) == PF.ARENAS_ILHA else PF.CS1

## as duas equipes do tamanho do modo: [[pid ou "", ...], [...]] (lado 0 = VERMELHA, lado 1 = AMARELA)
func _lados() -> Array:
	var n := _vagas()
	var L = _sala().get("lados")
	var out: Array = []
	for l in 2:
		var src = (L as Array)[l] if L is Array and (L as Array).size() > l else null
		var lado: Array = []
		for v in n:
			var pid := ""
			if src is Array and v < (src as Array).size():
				pid = _txt((src as Array)[v])
			lado.append(pid)
		out.append(lado)
	return out

func _jog(pid: String) -> Dictionary:
	var J = _sala().get("j")
	if J is Dictionary:
		var d = (J as Dictionary).get(pid)
		if d is Dictionary:
			return d
	return {}

func _nome(pid: String) -> String:
	var n := _txt(_jog(pid).get("n")).strip_edges()
	return n if n != "" else "Jogador"

func _eu() -> String:
	return _txt(net.get("eu")) if is_instance_valid(net) else ""

func _dono_id() -> String:
	return _txt(_sala().get("dono"))

func _sou_dono() -> bool:
	if not is_instance_valid(net):
		return false
	var e := _eu()
	return _bool(net.get("dono")) or (e != "" and e == _dono_id())

func _lado_de(pid) -> int:
	var p := _txt(pid)
	if p == "":
		return -1
	var L := _lados()
	for l in 2:
		if (L[l] as Array).has(p):
			return l
	return -1

func _meu_lado() -> int:
	return _lado_de(_eu())

func _pronto_estado(pid: String) -> bool:
	if pid == "":
		return false
	if pid == _dono_id():
		return true                     # o dono está sempre pronto
	return _bool(_jog(pid).get("pr"))

func _pronto(pid: String) -> bool:
	if pid != "" and pid == _eu() and _pr_local >= 0 and Time.get_ticks_msec() - _pr_ms < PR_MS:
		return _pr_local == 1
	return _pronto_estado(pid)

static func _ocupadas(lado: Array) -> int:
	var n := 0
	for p in lado:
		if String(p) != "":
			n += 1
	return n

## o que falta para o dono poder INICIAR ("" = pode)
func _falta_iniciar() -> String:
	var L := _lados()
	if _ocupadas(L[0]) == 0 or _ocupadas(L[1]) == 0:
		return "Precisa de jogador nas duas equipes"
	for l in 2:
		for p in L[l]:
			if String(p) != "" and not _pronto(String(p)):
				return "Aguardando todos ficarem prontos"
	return ""

## o mapa da sala precisa ser baixado e não está neste celular? Avisa (o saguão oferece baixar; sem ele, só o aviso).
## Vem antes do pode_pronto / pode_iniciar da integração
func _falta_mapa() -> bool:
	var id := Baixar.mapa_de("sq", _mapa())
	if id == "" or Baixar.ok(id):
		return false
	DZUI.som("negado")
	var msg := Game.t("Baixe o mapa %s para jogar.") % Baixar.nome_mapa(id)
	if is_instance_valid(lobby) and lobby.has_method("_sem_mapa"):
		lobby.call("_sem_mapa", id, msg)
	else:
		Nuvem.aviso(self, msg)
	return true

static func _motivo_iniciar(r: String) -> String:
	match r:
		"faltam_prontos":
			return "Aguardando todos ficarem prontos"
		"lado_vazio":
			return "Precisa de jogador nas duas equipes"
		"nao_dono":
			return "Só o dono da sala pode iniciar"
		"sem_rede":
			return "Sem conexão. Tente de novo"
	return "Não deu para iniciar a partida"

# ---------------- voz ----------------

func _ligar_rede() -> void:
	if not is_instance_valid(net):
		return
	_tinha_net = true
	for par in [["mudou", _mudou], ["fechou", _fechou], ["comecou", _comecou_partida], ["entrou", _entrou]]:
		var sg := String(par[0])
		var cb: Callable = par[1]
		if net.has_signal(sg) and not net.is_connected(sg, cb):
			net.connect(sg, cb)

## o voz.gd é de outro arquivo e vem por load (sem ele, ou com erro nele, a sala funciona sem voz)
func _ligar_voz() -> void:
	if voz == null and ResourceLoader.exists(VOZ_GD):
		var sc = load(VOZ_GD)
		if sc is GDScript and (sc as GDScript).can_instantiate():
			voz = (sc as GDScript).new()
	if not is_instance_valid(voz) or not (voz is Node):
		voz = null
		return
	if (voz as Node).get_parent() == null:
		add_child(voz)
	if voz.has_signal("falando") and not voz.is_connected("falando", _falando):
		voz.connect("falando", _falando)
	if voz.has_signal("mic_negado") and not voz.is_connected("mic_negado", _mic_negado):
		voz.connect("mic_negado", _mic_negado)

## liga a voz na sala (uma vez, quando a rede já tem o prefixo dos tópicos da sala)
func _voz_na_sala() -> void:
	if _voz_ligada or _voz_parada or not _voz_ok() or not voz.has_method("ligar"):
		return
	var pf := _txt(_n("prefixo", [], ""))
	if pf == "" or _eu() == "":
		return
	_voz_ligada = true
	var lado_de: Callable = Callable(net, "lado_de") if is_instance_valid(net) and net.has_method("lado_de") else _lado_de
	voz.ligar(pf, _eu(), lado_de)

func _parar_voz() -> void:
	if _voz_parada:
		return
	_voz_parada = true
	if _voz_ok() and voz.has_method("desligar"):
		voz.desligar()

func _voz_ok() -> bool:
	return voz != null and is_instance_valid(voz)

func _pode_mic() -> bool:
	return _voz_ok() and voz.has_method("pode_mic") and _bool(voz.pode_mic())

func _mic_on() -> bool:
	return _voz_ok() and _bool(voz.get("mic"))

func _som_on() -> bool:
	return _voz_ok() and _bool(voz.get("som"))

func _mudo(pid: String) -> bool:
	if not _voz_ok():
		return false
	var m = voz.get("mudos")
	return m is Dictionary and _bool((m as Dictionary).get(pid, false))

## sinal do voz.gd (~10 por segundo enquanto alguém fala; pid == eu: o meu microfone)
func _falando(pid = "", nivel = 0.0) -> void:
	var p := _txt(pid)
	if p == "":
		return
	var n := clampf(_flt(nivel), 0.0, 1.0)
	_fala[p] = [Time.get_ticks_msec(), clampf(0.45 + sqrt(n) * 0.7, 0.45, 1.0)]

func _mic_negado(_a = null) -> void:
	_mic_rede = false
	_n("mic", [false])
	DZUI.som("negado")
	Nuvem.aviso(self, "Permita o microfone nas configurações do celular")
	_pede_atualizar()

## a sala mostra o meu microfone como a voz está (ligou, a permissão chegou depois, o Android negou...)
func _sync_mic() -> void:
	if not _voz_ok() or _mic_rede < 0:
		return
	var m := 1 if _mic_on() else 0
	if m != _mic_rede:
		_mic_rede = m
		_n("mic", [m == 1])

## o anel da foto, o selo do microfone e as barrinhas de quem fala (mexem a cada quadro enquanto tem voz)
func _anima_voz(dt: float) -> void:
	if _vivos.is_empty():
		return
	var agora := Time.get_ticks_msec()
	for pid in _vivos:
		var d: Dictionary = _vivos[pid]
		var alvo := 0.0
		var f = _fala.get(pid)
		if f is Array and (f as Array).size() >= 2 and agora - int(f[0]) < FALA_MS:
			alvo = float(f[1])
		var v0 := float(d.get("v", 0.0))
		var v := move_toward(v0, alvo, dt * (8.0 if alvo > v0 else 3.0))
		if v <= 0.0 and v0 <= 0.0:
			continue
		d["v"] = v
		for c in d.get("c", []):
			if is_instance_valid(c):
				(c as Control).set_meta("v", v)
				(c as Control).queue_redraw()

# ---------------- montagem ----------------

## o que a tela mostra, numa linha: mudou = monta de novo
func _assina() -> String:
	var s := _sala()
	var L := _lados()
	var p: Array = [_txt(s.get("nome")), _modo(), _bool(s.get("priv")), _txt(s.get("id")), _dono_id(), _eu(),
		_sou_dono(), _txt(s.get("st")), L, _voz_ok(), _pode_mic(), _mic_on(), _som_on(), _iniciando, s.is_empty()]
	for l in 2:
		for pid in L[l]:
			var id := String(pid)
			if id != "":
				var j := _jog(id)
				p.append([id, _nome(id), _int(j.get("pic")), _pronto(id), _bool(j.get("mic")), _int(j.get("lv"), 1), _mudo(id)])
	return str(p)

func _mudou(_a = null, _b = null) -> void:
	_pede_atualizar()

## monta de novo no fim do quadro (nunca no meio do toque de um botão que vai sumir)
func _pede_atualizar() -> void:
	if _atualiza_pend:
		return
	_atualiza_pend = true
	_atualiza_adiado.call_deferred()

func _atualiza_adiado() -> void:
	_atualiza_pend = false
	_atualiza()

func _atualiza(forca := false) -> void:
	if _fechando or not is_instance_valid(_corpo):
		return
	if _tinha_net and not is_instance_valid(net):
		_fechou("sem_rede")                # a rede sumiu (liberada por fora)
		return
	var agora := Time.get_ticks_msec()
	if _pr_local >= 0 and (_pronto_estado(_eu()) == (_pr_local == 1) or agora - _pr_ms >= PR_MS):
		_pr_local = -1
	if _iniciando and agora - _ini_ms >= INI_MS:
		_iniciando = false
	var s := _sala()
	# a sala fechou e o sinal não veio (o dono fecha: estado "fechada")
	if _txt(s.get("st")) == "fechada" and not _sou_dono() and not _saindo:
		_fechou("fechada")
		return
	if s.is_empty() and _teve_sala:
		# a rede esqueceu a sala: o aviso (fechou) chega logo; sem ele (sair chamado por fora), a tela fecha sozinha
		if _vazia_ms == 0:
			_vazia_ms = agora
		elif agora - _vazia_ms > 2500:
			_fechar()
		return
	_vazia_ms = 0
	if not s.is_empty():
		_teve_sala = true
		_voz_na_sala()
		if _mic_rede < 0:
			_mic_rede = 1 if _bool(_jog(_eu()).get("mic")) else 0
		_sync_mic()
	var sg := _assina()
	if sg == _sig and not forca:
		return
	_sig = sg
	_montar()
	if _janela_pid != "" and _lado_de(_janela_pid) < 0:
		_fechar_janela()            # quem ia ser expulso já saiu

func _montar() -> void:
	for c in _corpo.get_children():
		_corpo.remove_child(c)
		c.queue_free()
	_vivos.clear()
	var s := _sala()
	_cabecalho(s)
	if s.is_empty():
		_conectando()
	else:
		var L := _lados()
		for l in 2:
			_equipe(l, L[l])
		_vs_meio()
	_rodape(s)
	_tema_letras(_corpo)

## troca as letras do jogo (a de título inclinada e a de corpo 800) pelas do TEMA (Anton reta e Roboto 700)
func _tema_letras(no: Node) -> void:
	if not is_instance_valid(no):
		return
	var anton: Font = Game.font_title.base_font if Game.font_title else null
	for n in no.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.has_theme_font_override("font"):
			continue
		var f := l.get_theme_font("font")
		# (sem o espaço a mais entre as letras: as medidas da tela foram feitas com a letra antiga)
		if f == Game.font_title:
			l.add_theme_font_override("font", TEMA.fonte_titulo(0))
		elif f is FontVariation:
			var fv := f as FontVariation
			if anton != null and fv.base_font == anton:
				l.add_theme_font_override("font", TEMA.fonte_titulo(fv.spacing_glyph))
			elif fv.base_font == Game.font_body:
				l.add_theme_font_override("font", TEMA.fonte_corpo(700))

## fundo fixo: escuro, o brilho de cada equipe atrás da coluna dela, faixas finas inclinadas (o fundo do cartão),
## a faixa do meio inclinada (vermelha e dourada) e as faixas escuras de cima e de baixo
func _fundo() -> void:
	var bg := ColorRect.new()
	bg.color = FUNDO
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var meio_y := (_top + _base) * 0.5
	for l in 2:
		var cor: Color = COLS[l]
		_brilho(root, Vector2(_cx[l] + _cw * 0.5, meio_y), Vector2(_cw * 1.7, (_base - _top) * 1.7), cor, 0.2 if l == 0 else 0.15)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(deco)
	var c0: Color = COLS[0]
	var c1: Color = COLS[1]
	deco.draw.connect(func():
		var W := _vs.x
		var H := _vs.y
		var x := -H
		while x < W:
			deco.draw_colored_polygon(PackedVector2Array([Vector2(x, H), Vector2(x + 22, H), Vector2(x + 22 + H, 0), Vector2(x + H, 0)]), Color(1, 1, 1, 0.012))
			x += 64.0
		# faixa do meio: vermelha e dourada, inclinada, de cima a baixo entre as colunas
		var cx := W * 0.5
		var y0 := _top
		var y1 := _base - 10.0
		var k := 34.0
		deco.draw_colored_polygon(PackedVector2Array([Vector2(cx - 3 + k, y0), Vector2(cx + 5 + k, y0), Vector2(cx + 5 - k, y1), Vector2(cx - 3 - k, y1)]), Color(c0, 0.35))
		deco.draw_colored_polygon(PackedVector2Array([Vector2(cx + 9 + k, y0), Vector2(cx + 12 + k, y0), Vector2(cx + 12 - k, y1), Vector2(cx + 9 - k, y1)]), Color(c1, 0.3))
		# faixas de cima e de baixo
		deco.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, 94), Vector2(0, 94)]),
			PackedColorArray([Color("1d2226", 0.92), Color("1d2226", 0.92), Color("14181b", 0.92), Color("14181b", 0.92)]))
		deco.draw_rect(Rect2(0, 94, W, 1), Color(OURO, 0.45))
		deco.draw_rect(Rect2(0, 95, W, 1), Color(0, 0, 0, 0.5))
		deco.draw_polygon(PackedVector2Array([Vector2(0, _base), Vector2(W, _base), Vector2(W, H), Vector2(0, H)]),
			PackedColorArray([Color("1d2226", 0.9), Color("1d2226", 0.9), Color("0d1012", 0.94), Color("0d1012", 0.94)]))
		deco.draw_rect(Rect2(0, _base, W, 1), Color(OURO, 0.4))
		# ponta oliva em cima à direita (o filete do cabeçalho do TEMA)
		var b := PackedVector2Array([Vector2(W, 0), Vector2(W, 4), Vector2(W - 300, 4), Vector2(W - 296, 0)])
		deco.draw_colored_polygon(b, Color("6e7c3f", 0.95)))

## brilho redondo (degradê) atrás de algo
func _brilho(parent: Control, centro: Vector2, sz: Vector2, cor: Color, a: float) -> void:
	var g := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(cor, a))
	gr.set_color(1, Color(cor, 0.0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	g.texture = gt
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.size = sz
	g.position = centro - sz * 0.5
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.name = "Brilho"
	parent.add_child(g, true)

## em cima: SAIR, emblema, nome da sala (cadeado), modo, pública/privada, as cidades e o CÓDIGO com copiar
func _cabecalho(s: Dictionary) -> void:
	var bs := _forma(_corpo, Vector2(16, 15), Vector2(64, 64), Color("283035", 0.96), Color(OURO, 0.5), 1.5, 12.0, 5, Color("1d2226", 0.96))
	bs.name = "BtnSair"
	DZUI.icon(bs, "back", Vector2(14, 14), 36)
	DZUI.hit(bs, _pedir_sair, "abrir")
	var em := _forma(_corpo, Vector2(92, 15), Vector2(64, 64), Color("3a4527", 0.95), Color(VERDE, 0.6), 1.5, 12.0, 10, Color("232a19", 0.95))
	_ico(em, "*emblema", Vector2(6, 5), 52)
	# código da sala (tocar copia)
	var cw := 304.0
	var cod := _txt(s.get("id")).strip_edges()
	var fim := _vs.x - 16.0 - cw - 22.0
	if cod == "":
		fim = _vs.x - 24.0
	else:
		_codigo(cod, Vector2(_vs.x - 16.0 - cw, 12), cw)
	# nome da sala e o cadeado
	var x := 172.0
	var priv := _bool(s.get("priv"))
	var nome := _txt(s.get("nome")).strip_edges()
	var nl := DZUI.label(_corpo, nome if nome != "" else "SALA PERSONALIZADA", Vector2(x, 4), 38, Color.WHITE, true)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if nome != "" else Node.AUTO_TRANSLATE_MODE_INHERIT
	nl.name = "NomeSala"
	DZUI.cabe(nl, fim - x - (44.0 if priv else 0.0), 0.6)
	if priv:
		var nw := minf(DZUI.largura(nl), fim - x - 44.0)
		DZUI.icon(_corpo, "lock", Vector2(x + nw + 12.0, 13), 30, YEL)
	# modo, pública/privada e o mapa da sala (só com o estado da sala: antes dele o mapa ainda não é conhecido)
	var y2 := 57.0
	var cx := x
	if not s.is_empty():
		var ch := _chip(_corpo, String(MODO_N.get(_modo(), "2 x 2")), Vector2(cx, y2), 20, Color("3a4527", 0.95), Color("eceee8"), Color(VERDE, 0.6), 30.0, "team", true)
		ch.name = "Modo"
		cx += ch.size.x + 8.0
		var cv := _chip(_corpo, "PRIVADA" if priv else "PÚBLICA", Vector2(cx, y2), 15, Color("14181b", 0.9), Color("eceee8"), Color(OURO, 0.4), 30.0, "lock" if priv else "globe")
		cx += cv.size.x + 14.0
		DZUI.icon(_corpo, "map", Vector2(cx, y2 + 5), 20, CINZA)
		var inf := DZUI.label(_corpo, Game.t("%s · sem bots") % Game.t(_mapa()), Vector2(cx + 27.0, y2 + 4), 17, CINZA,
			false, true)
		inf.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # montado com Game.t
		inf.name = "Mapa"
		DZUI.cabe(inf, fim - inf.position.x, 0.7)

## painel do CÓDIGO DA SALA com o botão de copiar (tocar em qualquer lugar dele copia)
func _codigo(cod: String, pos: Vector2, cw: float) -> void:
	var cp := _forma(_corpo, pos, Vector2(cw, 72), Color("1d2226", 0.96), Color(OURO, 0.55), 1.5, 14.0, 10, Color("0d1012", 0.96))
	cp.name = "Codigo"
	DZUI.hit(cp, _copiar, "confirmar")
	DZUI.label(cp, "CÓDIGO DA SALA", Vector2(18, 6), 14, CINZA, false, true)
	var cl := DZUI.label(cp, cod, Vector2(17, 21), 36, YEL, true)
	cl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if Game.font_title != null:
		# letras do código mais afastadas (mesma fonte dos títulos, itálica)
		var fv := FontVariation.new()
		fv.base_font = Game.font_title.base_font
		fv.variation_transform = Game.font_title.variation_transform
		fv.spacing_glyph = 3
		cl.add_theme_font_override("font", fv)
	DZUI.cabe(cl, cw - 96.0, 0.6)
	var bc := _forma(cp, Vector2(cw - 64.0, 10), Vector2(52, 52), Color("f2bd52"), Color("ffe4a3", 0.8), 1.0, 10.0, 10, Color("b9781f"))
	DZUI.icon(bc, "copy", Vector2(11, 11), 30, INK)

## sala ainda sem estado (acabou de entrar): espera o primeiro estado do dono
func _conectando() -> void:
	var sz := Vector2(460, 96)
	var p := _forma(_corpo, ((_vs - sz) * 0.5).round() + Vector2(0, (_top + _base - _vs.y) * 0.5), sz, Color("1f2529", 0.98),
		Color(OURO, 0.6), 1.5, 16.0, 5, Color("111417", 0.98))
	p.name = "Conectando"
	var l := DZUI.label(p, "Conectando à sala…", Vector2(0, 0), 28, Color.WHITE, false, true)
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, sz.x - 40.0, 0.7)
	l.size = sz
	var tw := l.create_tween().set_loops()
	tw.tween_property(l, "modulate:a", 0.45, 0.6)
	tw.tween_property(l, "modulate:a", 1.0, 0.6)

## coluna de uma equipe: painel com a cor dela, a faixa com o nome e as vagas (tocar na outra equipe troca)
func _equipe(l: int, pids: Array) -> void:
	var cor: Color = COLS[l]
	var r := Rect2(_cx[l], _top, _cw, _base - 10.0 - _top)
	var outra := _meu_lado() != l
	var n := pids.size()
	var col := _forma(_corpo, r.position, r.size, Color(cor.r * 0.2, cor.g * 0.2, cor.b * 0.2, 0.72), Color(cor, 0.45), 1.5, 18.0, 8 if l == 0 else 4, Color(0.03, 0.035, 0.045, 0.78))
	col.name = "Equipe%d" % l
	if outra:
		DZUI.hit(col, _tocar_equipe.bind(l, -1), "toque")
	_faixa(col, l, _ocupadas(pids), n, not outra)
	var topo := 64.0
	var area := r.size.y - topo - 12.0
	var gap := 8.0 if n > 2 else 14.0
	var h := minf((area - gap * (n - 1)) / maxf(1.0, n), 280.0 if n == 1 else 184.0)
	var y := topo + (area - (h * n + gap * (n - 1))) * 0.5
	for v in n:
		var rr := Rect2(12.0, roundf(y), r.size.x - 24.0, roundf(h))
		var pid := String(pids[v])
		if pid == "":
			_vaga_livre(col, l, v, rr, outra)
		else:
			_vaga(col, l, v, pid, rr)
		y += h + gap

## faixa no alto da coluna (inclinada para o meio da tela): nome da equipe, SUA EQUIPE e quantos tem
func _faixa(col: Control, l: int, ocup: int, n: int, minha: bool) -> void:
	var cor: Color = COLS[l]
	var w := col.size.x
	var hb := 52.0
	var k := 26.0
	var esp := l == 1
	var fx := Control.new()
	fx.size = Vector2(w, hb)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(fx)
	fx.draw.connect(func():
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, hb), Vector2(k, hb)]) if esp \
			else PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w - k, hb), Vector2(0, hb)])
		var a := cor.lightened(0.14)
		var b := cor.darkened(0.2)
		fx.draw_polygon(pts, PackedColorArray([a, a, b, b]))
		var fecha := pts.duplicate()
		fecha.append(pts[0])
		fx.draw_polyline(fecha, Color(1, 1, 1, 0.3), 1.0, true)
		# brilho fino no alto
		fx.draw_line(Vector2(2, 2), Vector2(w - 2, 2), Color(1, 1, 1, 0.35), 1.0))
	var tc := Color.WHITE if l == 0 else INK
	# quantos tem (do lado do meio da tela)
	var q := Control.new()
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.add_child(q)
	var ql := DZUI.label(q, "%d/%d" % [ocup, n], Vector2(30, 0), 26, tc, true)
	ql.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	ql.size = Vector2(DZUI.largura(ql) + 4.0, hb)
	ql.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.icon(q, "team", Vector2(0, 13), 26, tc)
	q.size = Vector2(30.0 + ql.size.x, hb)
	q.position = Vector2(k + 14.0, 0) if esp else Vector2(w - k - 14.0 - q.size.x, 0)
	# SUA EQUIPE
	var sua_w := 0.0
	if minha:
		var sx := q.position.x + q.size.x + 10.0 if esp else q.position.x - 10.0
		var su := _chip(fx, "SUA EQUIPE", Vector2(sx, 12), 14, Color(0, 0, 0, 0.55), Color.WHITE, Color(1, 1, 1, 0.5), 28.0, "", false, not esp)
		su.name = "SuaEquipe"
		sua_w = su.size.x + 10.0
	# nome da equipe (da ponta de fora)
	var t := DZUI.label(fx, String(EQUIPE_N[l]), Vector2.ZERO, 30, tc, true)
	var tw := w - k - 14.0 - q.size.x - sua_w - 34.0
	t.size = Vector2(tw, hb)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if esp:
		t.position.x = w - 20.0 - tw
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		t.position.x = 20.0
	DZUI.cabe(t, tw, 0.7)
	if esp and t.size.x != tw:
		t.position.x = w - 20.0 - t.size.x

## vaga com jogador (a equipe da direita fica espelhada: a foto na ponta de fora da tela)
func _vaga(col: Control, l: int, v: int, pid: String, r: Rect2) -> void:
	var cor: Color = COLS[l]
	var eu := pid == _eu()
	var dono := pid == _dono_id()
	var j := _jog(pid)
	var w := r.size.x
	var h := r.size.y
	var esp := l == 1
	var comp := h < 140.0                              # 4 x 4: tudo numa linha
	var card := _forma(col, r.position, r.size, Color(cor.r * 0.2 + 0.03, cor.g * 0.2 + 0.035, cor.b * 0.2 + 0.04, 0.97),
		EU if eu else Color(cor, 0.5), 2.0 if eu else 1.5, 14.0, 10 if esp else 5, Color("14181b", 0.97), true, esp)
	card.name = "Vaga%d_%d" % [l, v]
	_moldura(card, esp, EU if eu else Color(cor.lerp(Color("d0d6d9"), 0.35), 0.75), eu)
	# tocar: o dono expulsa (menos ele mesmo); na outra equipe, troca de equipe
	if _sou_dono() and not eu:
		DZUI.hit(card, _pedir_expulsar.bind(pid), "abrir")
	elif l != _meu_lado():
		DZUI.hit(card, _tocar_equipe.bind(l, -1), "toque")
	var X := func(x: float, ww: float) -> float: return w - x - ww if esp else x
	# foto, coroa do dono, anel de quem fala e o selo do microfone
	var ph := minf(h - 20.0, 214.0 if h > 240.0 else 186.0)
	var fx: float = X.call(14.0, ph)
	var fy := roundf((h - ph) * 0.5)
	var anel := Control.new()
	anel.position = Vector2(fx - 6.0, fy - 6.0)
	anel.size = Vector2(ph + 12.0, ph + 12.0)
	anel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(anel)
	anel.draw.connect(_desenha_anel.bind(anel))
	_foto(card, Vector2(fx, fy), ph, _int(j.get("pic"), 0), EU if eu else cor)
	if dono:
		var cs := clampf(ph * 0.42, 30.0, 64.0)
		var co := _ico(card, "*coroa", Vector2(fx - cs * 0.3, fy - cs * 0.42) if not esp else Vector2(fx + ph - cs * 0.7, fy - cs * 0.42), cs)
		co.pivot_offset = Vector2(cs, cs) * 0.5
		co.rotation = deg_to_rad(18.0 if esp else -18.0)
		co.name = "Coroa"
	var bs := clampf(ph * 0.3, 26.0, 46.0)
	var selo := Control.new()
	selo.size = Vector2(bs, bs)
	selo.position = Vector2(fx + ph - bs * 0.72, fy + ph - bs * 0.72) if not esp else Vector2(fx - bs * 0.28, fy + ph - bs * 0.72)
	selo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selo.set_meta("on", _mic_on() if eu else _bool(j.get("mic")))
	selo.name = "Mic"
	card.add_child(selo)
	selo.draw.connect(_desenha_selo.bind(selo))
	# medidas da linha (4 x 4) ou do bloco (1 x 1 e 2 x 2)
	var nfs := 24 if comp else (30 if h < 220.0 else 34)
	var cfs := 15 if comp else (17 if h < 220.0 else 18)
	var chh := 26.0 if comp else (30.0 if h < 220.0 else 32.0)
	var pw := 140.0 if comp else (172.0 if h < 220.0 else 190.0)
	var pph := 40.0 if comp else (46.0 if h < 220.0 else 50.0)
	var pfs := 19 if comp else (22 if h < 220.0 else 24)
	var mb := 52.0 if comp else (56.0 if h < 220.0 else 60.0)
	var tem_mudo := not eu and _voz_ok()
	var x0 := 14.0 + ph + (14.0 if comp else 18.0)
	var nome_y: float
	var chip_y: float
	var pill_pos: Vector2
	var mudo_pos := Vector2.ZERO
	var fim: float
	if comp:
		var bloco := 30.0 + 6.0 + chh
		nome_y = roundf((h - bloco) * 0.5) - 1.0
		chip_y = nome_y + 36.0
		pill_pos = Vector2(w - 12.0 - pw, roundf((h - pph) * 0.5))
		mudo_pos = Vector2(pill_pos.x - 10.0 - mb, roundf((h - mb) * 0.5))
		fim = (mudo_pos.x if tem_mudo else pill_pos.x) - 12.0
	else:
		var nh := float(nfs) * 1.25
		var linha := maxf(pph, mb if tem_mudo else 0.0)
		var bloco := nh + 8.0 + chh + 14.0 + linha
		nome_y = roundf((h - bloco) * 0.5)
		chip_y = nome_y + nh + 8.0
		pill_pos = Vector2(x0, chip_y + chh + 14.0 + (linha - pph) * 0.5)
		mudo_pos = Vector2(x0 + pw + 10.0, chip_y + chh + 14.0 + (linha - mb) * 0.5)
		fim = w - 14.0
	# nome e as barrinhas de quem fala
	var nw := maxf(40.0, fim - x0 - 32.0)
	var nl := DZUI.label(card, _nome(pid), Vector2(x0, nome_y), nfs, Color.WHITE, false, true)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nl.name = "Nome"
	DZUI.cabe(nl, nw, 0.55)
	var lw := minf(DZUI.largura(nl), nw)
	if esp:
		nl.size.x = lw + 2.0
		nl.position.x = X.call(x0, nl.size.x)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var bh := float(nfs) * 0.8
	var bar := Control.new()
	bar.size = Vector2(24, bh)
	bar.position = Vector2(X.call(x0 + lw + 10.0, 24.0), nl.position.y + (float(nfs) * 1.2 - bh) * 0.5)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bar)
	bar.draw.connect(_desenha_barras.bind(bar))
	_vivos[pid] = {"v": 0.0, "c": [anel, selo, bar]}
	# nível e VOCÊ / DONO
	var cxx := x0
	var lv := maxi(1, _int(j.get("lv"), 1))
	var c1 := _chip(card, Game.t("NÍVEL %d") % lv, Vector2(X.call(cxx, 0.0), chip_y), cfs, Color(0, 0, 0, 0.5), YEL, Color(OURO, 0.45), chh, "", false, esp)
	cxx += c1.size.x + 6.0
	if eu:
		_chip(card, "VOCÊ", Vector2(X.call(cxx, 0.0), chip_y), cfs, Color("4b5b30", 0.97), Color("eceee8"), Color(VERDE, 0.85), chh, "user", false, esp)
	elif dono:
		_chip(card, "DONO", Vector2(X.call(cxx, 0.0), chip_y), cfs, Color("283035", 0.95), YEL, Color(OURO, 0.7), chh, "", false, esp)
	# PRONTO / AGUARDANDO
	var pr := _pronto(pid)
	var pp := _status(card, Vector2(X.call(pill_pos.x, pw), pill_pos.y), Vector2(pw, pph), pr, pfs, esp)
	pp.name = "Status"
	# botão de som do jogador (mutar só para mim)
	if tem_mudo:
		var mudo := _mudo(pid)
		var mbx := _forma(card, Vector2(X.call(mudo_pos.x, mb), mudo_pos.y), Vector2(mb, mb), Color("3a1d1a", 0.95) if mudo else Color("283035", 0.92),
			Color("e2685d", 0.85) if mudo else Color(OURO, 0.45), 1.5, 10.0, 10 if esp else 5, Color("241312", 0.95) if mudo else Color("1d2226", 0.92))
		mbx.name = "Mudo"
		DZUI.hit(mbx, _tocar_mudo.bind(pid), "toque")
		var isz := mb * 0.56
		_ico(mbx, "mudo" if mudo else "volume", Vector2(mb - isz, mb - isz) * 0.5, isz, Color(1, 0.82, 0.8) if mudo else Color.WHITE)

## vaga livre: contorno tracejado, VAGA LIVRE e, na outra equipe, TOCAR PARA TROCAR (tocar troca para essa vaga)
func _vaga_livre(col: Control, l: int, v: int, r: Rect2, outra: bool) -> void:
	var cor: Color = COLS[l]
	var esp := l == 1
	var p := Control.new()
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.name = "Vaga%d_%d" % [l, v]
	col.add_child(p)
	p.draw.connect(func():
		var pts := _chanfro(Rect2(Vector2.ZERO, p.size), 14.0, 10 if esp else 5)
		p.draw_colored_polygon(pts, Color(0, 0, 0, 0.3))
		var a := 0.5 if outra else 0.28
		for i in pts.size():
			p.draw_dashed_line(pts[i], pts[(i + 1) % pts.size()], Color(cor, a), 2.0, 9.0))
	if outra:
		DZUI.hit(p, _tocar_equipe.bind(l, v), "toque")
	var comp := r.size.y < 140.0
	var isz := 30.0 if comp else 40.0
	var tl := DZUI.label(p, "VAGA LIVRE", Vector2.ZERO, 26 if comp else 32, Color(1, 1, 1, 0.55), true)
	var tw := DZUI.largura(tl)
	var linha := isz + 10.0 + tw
	var sub_h := 24.0 if outra else 0.0
	var y := (r.size.y - (isz + sub_h)) * 0.5
	var ix := (r.size.x - linha) * 0.5
	DZUI.icon(p, "swap" if outra else "user_add", Vector2(ix, y), isz, Color(cor, 0.85) if outra else Color(1, 1, 1, 0.4))
	tl.position = Vector2(ix + isz + 10.0, y)
	tl.size = Vector2(tw + 4.0, isz)
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if outra:
		var sl := DZUI.label(p, "TOCAR PARA TROCAR", Vector2(0, y + isz + 2.0), 16 if comp else 18, cor.lightened(0.3), false, true)
		sl.size = Vector2(r.size.x, 24)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.name = "Trocar"
		var tw2 := sl.create_tween().set_loops()
		tw2.tween_property(sl, "modulate:a", 0.45, 0.7).set_trans(Tween.TRANS_SINE)
		tw2.tween_property(sl, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)

## VS no meio, entre as equipes
func _vs_meio() -> void:
	var meio := float(_cx[1]) - float(_cx[0]) - _cw
	var s := clampf(meio - 14.0, 66.0, 104.0)
	var c := Vector2(_vs.x * 0.5, _top + 64.0 + (_base - 10.0 - _top - 64.0) * 0.5)
	var em := Control.new()
	em.position = (c - Vector2(s, s) * 0.5).round()
	em.size = Vector2(s, s)
	em.mouse_filter = Control.MOUSE_FILTER_IGNORE
	em.name = "VS"
	_corpo.add_child(em)
	var c0: Color = COLS[0]
	var c1: Color = COLS[1]
	em.draw.connect(func():
		var hh := s * 0.5
		var m := Vector2(hh, hh)
		var los := PackedVector2Array([m + Vector2(0, -hh), m + Vector2(hh, 0), m + Vector2(0, hh), m + Vector2(-hh, 0)])
		em.draw_colored_polygon(los, Color(0.07, 0.06, 0.05, 0.97))
		var dentro := PackedVector2Array([m + Vector2(0, -hh + 7), m + Vector2(hh - 7, 0), m + Vector2(0, hh - 7), m + Vector2(-hh + 7, 0), m + Vector2(0, -hh + 7)])
		em.draw_polyline(dentro, Color(1, 1, 1, 0.12), 1.0, true)
		em.draw_polyline(PackedVector2Array([m + Vector2(0, -hh), m + Vector2(-hh, 0), m + Vector2(0, hh)]), c0, 3.5, true)
		em.draw_polyline(PackedVector2Array([m + Vector2(0, -hh), m + Vector2(hh, 0), m + Vector2(0, hh)]), c1, 3.5, true))
	var t := DZUI.label(em, "VS", Vector2(0, -2), int(s * 0.42), Color.WHITE, true)
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	t.size = em.size
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.add_theme_constant_override("outline_size", 6)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))

## embaixo: MICROFONE, SOM, jogadores/prontos com a dica e o botão grande
func _rodape(s: Dictionary) -> void:
	var by := roundf(_base + (_vs.y - _base - 66.0) * 0.5) + 1.0
	var vz := _voz_ok()
	var pm := _pode_mic()
	var on := _mic_on()
	var bm := _botao_voz(Vector2(20, by), "mic" if on else "mic_off", "MICROFONE",
		("LIGADO" if on else "DESLIGADO") if pm else "INDISPONÍVEL", on, pm, _tocar_mic)
	bm.name = "BtnMic"
	var so := _som_on()
	var bv := _botao_voz(Vector2(242, by), "volume" if so else "mudo", "SOM",
		("LIGADO" if so else "DESLIGADO") if vz else "INDISPONÍVEL", so, vz, _tocar_som)
	bv.name = "BtnSom"
	var gw := 372.0
	var gx := _vs.x - 22.0 - gw
	_botao_grande(Vector2(gx, by - 4.0), Vector2(gw, 74))
	# jogadores e prontos + a dica (entre os botões de voz e o botão grande)
	var hx := 242.0 + 210.0 + 18.0
	var hw := gx - 18.0 - hx
	if hw < 120.0:
		return
	var l1t := ""
	var dica := ""
	if s.is_empty():
		dica = "Conectando à sala…"
	else:
		var L := _lados()
		var nj := 0
		var np := 0
		for l in 2:
			for p in L[l]:
				if String(p) != "":
					nj += 1
					if _pronto(String(p)):
						np += 1
		var tot := _vagas() * 2
		l1t = Game.t("JOGADORES %d/%d") % [nj, tot] + "   ·   " + Game.t("PRONTOS %d/%d") % [np, nj]
		# dica que serve agora: trocar só quando a outra equipe tem vaga
		var ml := _meu_lado()
		var outra_livre := ml >= 0 and (L[1 - ml] as Array).has("")
		if _sou_dono():
			dica = "Passe o código da sala para os amigos entrarem" if nj < tot else "Toque num jogador para expulsar"
		elif outra_livre:
			dica = "Toque na outra equipe para trocar"
		elif nj < tot:
			dica = "Passe o código da sala para os amigos entrarem"
		elif _pronto(_eu()):
			dica = "Aguardando o dono iniciar a partida"
		else:
			dica = "Toque em PRONTO quando estiver pronto"
	if l1t != "":
		var l1 := DZUI.label(_corpo, l1t, Vector2(hx, _base + 20.0), 20, Color.WHITE, false, true)
		l1.size = Vector2(hw, 28)
		l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l1.name = "Contagem"
		l1.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # montado com Game.t
		DZUI.cabe(l1, hw, 0.7)
	var l2 := DZUI.label(_corpo, dica, Vector2(hx, _base + (54.0 if l1t != "" else 36.0)), 16, CINZA, false, true)
	l2.size = Vector2(hw, 24)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l2.name = "Dica"
	DZUI.cabe(l2, hw, 0.75)

## botão do microfone ou do som: aceso (verde) ou não; sem voz no aplicativo fica apagado com o alerta
func _botao_voz(pos: Vector2, ic: String, titulo: String, estado: String, aceso: bool, ativo: bool, cb: Callable) -> Control:
	var sz := Vector2(210, 66)
	var bg := Color("4a5a2f", 0.97) if aceso else Color("283035", 0.96)
	var bg2 := Color("273117", 0.97) if aceso else Color("1d2226", 0.96)
	var b := _forma(_corpo, pos, sz, bg, Color(VERDE, 0.85) if aceso else Color(OURO, 0.4), 1.5, 12.0, 5, bg2)
	var apagado := Color("858e88")
	_ico(b, ic, Vector2(14, 15), 36, (Color("d4e2a6") if aceso else Color("eceee8")) if ativo else apagado)
	var t := DZUI.label(b, titulo, Vector2(62, 5), 24, Color.WHITE if ativo else apagado, true)
	DZUI.cabe(t, sz.x - 70.0, 0.7)
	var e := DZUI.label(b, estado, Vector2(63, 39), 15, (Color("d4e2a6") if aceso else CINZA) if ativo else Color("e2685d"), false, true)
	DZUI.cabe(e, sz.x - (96.0 if not ativo else 72.0), 0.7)
	if not ativo:
		DZUI.icon(b, "alert", Vector2(sz.x - 32.0, 36), 22, Color("e2685d"))
	DZUI.hit(b, cb, "")
	return b

## PRONTO / CANCELAR (membro) ou INICIAR (dono); apagado mostra o que falta
func _botao_grande(pos: Vector2, sz: Vector2) -> void:
	var st := _txt(_sala().get("st"))
	var txt := "PRONTO"
	var sub := ""
	var ic := "check"
	var estilo := "ouro"                    # ouro | escuro | apagado
	var cb := _tocar_pronto
	if _sala().is_empty():
		txt = "AGUARDE"
		ic = "clock"
		estilo = "apagado"
		cb = func(): DZUI.som("negado")
	elif _iniciando or _comecou or st == "jogo":
		txt = "COMEÇANDO"
		ic = "clock"
		estilo = "apagado"
		cb = func(): pass
	elif _sou_dono():
		txt = "INICIAR"
		ic = "play"
		sub = _falta_iniciar()
		estilo = "ouro" if sub == "" else "apagado"
		cb = _tocar_iniciar
	elif _pronto(_eu()):
		txt = "CANCELAR"
		ic = "close"
		sub = "Você está pronto"
		estilo = "escuro"
	var b := Panel.new()
	b.position = pos
	b.size = sz
	b.name = "BtnGrande"
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tipo := "principal" if estilo == "ouro" else ("perigo" if estilo == "escuro" else "principal")
	var sb_n := TEMA.caixa_botao(tipo, "normal" if estilo != "apagado" else "disabled")
	b.add_theme_stylebox_override("panel", sb_n)
	_corpo.add_child(b)
	var fg := INK if estilo == "ouro" else (Color("eceee8") if estilo == "escuro" else Color("858e88"))
	var tfs := 40 if sub == "" else 34
	var th := sz.y if sub == "" else 46.0
	# texto com o ícone na frente, os dois centralizados
	var t := DZUI.label(b, txt, Vector2.ZERO, tfs, fg, true)
	t.name = "Txt"
	var isz := 34.0 if sub == "" else 28.0
	var tw := DZUI.largura(t)
	var x0 := (sz.x - (isz + 12.0 + tw)) * 0.5
	_ico(b, ic, Vector2(x0, (th - isz) * 0.5 + (1.0 if sub == "" else 3.0)), isz, fg)
	t.position = Vector2(x0 + isz + 12.0, 0)
	t.size = Vector2(tw + 4.0, th)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if sub != "":
		var sl := DZUI.label(b, sub, Vector2(14, 44), 15, CINZA if estilo != "ouro" else INK, false, true)
		sl.size = Vector2(sz.x - 28.0, 22)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.name = "Sub"
		DZUI.cabe(sl, sz.x - 28.0, 0.7)
	var hb := DZUI.hit(b, cb, "")
	if estilo != "apagado":
		TEMA.estados_hit(hb, b, sb_n, TEMA.caixa_botao(tipo, "pressed"))
	if estilo == "ouro":
		TEMA.brilho_corrida(hb)
	if estilo == "ouro" and txt == "INICIAR":
		b.pivot_offset = sz * 0.5
		var tw2 := b.create_tween().set_loops()
		tw2.tween_property(b, "scale", Vector2.ONE * 1.035, 0.55).set_trans(Tween.TRANS_SINE)
		tw2.tween_property(b, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE)

# ---------------- peças ----------------

static var _molds := {}

## moldura de esquadrão por cima da vaga: filete claro em cima e as cantoneiras nos cantos retos (verdes na minha)
func _moldura(card: Control, esp: bool, cor: Color, eu: bool) -> void:
	var k := "%s_%s_%s" % [esp, cor.to_html(), eu]
	if not _molds.has(k):
		_molds[k] = TEMA.caixa({"cor_topo": Color(0, 0, 0, 0), "cor_base": Color(0, 0, 0, 0), "borda": 0.0, "filete": 1.0,
			"cor_filete": Color(1, 1, 1, 0.1), "chanfros": [0, 14, 0, 14] if esp else [14, 0, 14, 0],
			"cantoneira": 14.0 if eu else 10.0, "cantoneira_larg": 2.0, "cantoneira_dist": 4.0 if eu else 3.0,
			"cantoneiras": 5 if esp else 10, "cor_cantoneira": cor, "interno": 3.0 if eu else 0.0,
			"cor_interno": Color(EU, 0.2)})
	var m := Panel.new()
	m.name = "Moldura"
	m.size = card.size
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_stylebox_override("panel", _molds[k])
	card.add_child(m)

## retângulo com cantos cortados (o jeito do cartão); cantos: 1 em cima à esquerda, 2 em cima à direita,
## 4 embaixo à direita, 8 embaixo à esquerda
static func _chanfro(r: Rect2, c: float, cantos := 5) -> PackedVector2Array:
	var p := PackedVector2Array()
	var a := r.position
	var b := r.end
	if cantos & 1:
		p.append(Vector2(a.x, a.y + c))
		p.append(Vector2(a.x + c, a.y))
	else:
		p.append(a)
	if cantos & 2:
		p.append(Vector2(b.x - c, a.y))
		p.append(Vector2(b.x, a.y + c))
	else:
		p.append(Vector2(b.x, a.y))
	if cantos & 4:
		p.append(Vector2(b.x, b.y - c))
		p.append(Vector2(b.x - c, b.y))
	else:
		p.append(b)
	if cantos & 8:
		p.append(Vector2(a.x + c, b.y))
		p.append(Vector2(a.x, b.y - c))
	else:
		p.append(Vector2(a.x, b.y))
	return p

## painel de cantos cortados desenhado (cor2: degradê de cima para baixo; horiz: da ponta de fora para dentro,
## inverte = a ponta de fora é a direita); a borda fina lisa por cima
func _forma(parent: Control, pos: Vector2, sz: Vector2, cor: Color, borda := Color(0, 0, 0, 0), bw := 0.0, corte := 10.0,
		cantos := 5, cor2 = null, horiz := false, inverte := false) -> Control:
	var c := Control.new()
	c.position = pos
	c.size = sz
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	var c2: Color = cor2 if cor2 is Color else cor
	c.draw.connect(func():
		var pts := _chanfro(Rect2(Vector2.ZERO, c.size), minf(corte, minf(c.size.x, c.size.y) * 0.45), cantos)
		if c2 == cor:
			c.draw_colored_polygon(pts, cor)
		else:
			var cs := PackedColorArray()
			for p in pts:
				var f := p.y / maxf(1.0, c.size.y)
				if horiz:
					f = p.x / maxf(1.0, c.size.x)
					if inverte:
						f = 1.0 - f
				cs.append(cor.lerp(c2, clampf(f, 0.0, 1.0)))
			c.draw_polygon(pts, cs)
		var fecha := pts.duplicate()
		fecha.append(pts[0])
		if bw > 0.0 and borda.a > 0.0:
			c.draw_polyline(fecha, borda, bw, true)
		else:
			c.draw_polyline(fecha, Color(cor, cor.a * 0.5), 1.0, true))
	return c

## foto do jogador num quadro com a cor da equipe
func _foto(parent: Control, pos: Vector2, s: float, pic: int, cor: Color) -> Control:
	var p := DZUI.panel(parent, pos, Vector2(s, s), Color(0.1, 0.12, 0.15), 6, cor)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(p.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(2)
	p.name = "Foto"
	var t := TextureRect.new()
	var path := "res://assets/ui/fotos/foto_%d.jpg" % clampi(pic, 0, 7)
	if ResourceLoader.exists(path):
		t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.position = Vector2(3, 3)
	t.size = Vector2(s - 6.0, s - 6.0)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(t)
	return p

## etiqueta com texto (e ícone); direita = true: pos é a ponta direita (equipe espelhada)
func _chip(parent: Control, t: String, pos: Vector2, fs: int, bg: Color, fg: Color, borda := Color(0, 0, 0, 0), h := 28.0,
		ic := "", titulo := false, direita := false) -> Control:
	var p := _forma(parent, pos, Vector2(10, h), bg, borda, 1.0 if borda.a > 0.0 else 0.0, h * 0.3, 5)
	var l := DZUI.label(p, t, Vector2.ZERO, fs, fg, titulo, not titulo)
	if _tem_numero(t):
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # com número: já veio pronto (Game.t)
	var lw := ceilf(DZUI.largura(l))
	var isz := roundf(h * 0.58) if ic != "" else 0.0
	var x := 11.0
	if ic != "":
		_ico(p, ic, Vector2(x, roundf((h - isz) * 0.5)), isz, fg)
		x += isz + 5.0
	l.position = Vector2(x, 0)
	l.size = Vector2(lw + 2.0, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.size = Vector2(x + lw + 12.0, h)
	if direita:
		p.position.x = pos.x - p.size.x
	return p

static func _tem_numero(t: String) -> bool:
	for i in t.length():
		var c := t.unicode_at(i)
		if c >= 48 and c <= 57:
			return true
	return false

## PRONTO (verde) ou AGUARDANDO (âmbar)
func _status(parent: Control, pos: Vector2, sz: Vector2, pronto: bool, fs: int, esp: bool) -> Control:
	var p := _forma(parent, pos, sz, Color("61763c", 0.98) if pronto else Color("283035", 0.95),
		Color(VERDE, 0.9) if pronto else Color(OURO, 0.6), 1.5, sz.y * 0.3, 10 if esp else 5,
		Color("344220", 0.98) if pronto else Color("14181b", 0.95))
	var fg := Color("eceee8") if pronto else CINZA
	var l := DZUI.label(p, "PRONTO" if pronto else "AGUARDANDO", Vector2.ZERO, fs, fg, true)
	var isz := roundf(sz.y * 0.5)
	var lw := DZUI.largura(l)
	if lw > sz.x - isz - 26.0:
		DZUI.cabe(l, sz.x - isz - 26.0, 0.7)
		lw = minf(DZUI.largura(l), sz.x - isz - 26.0)
	var x0 := roundf((sz.x - (isz + 7.0 + lw)) * 0.5)
	DZUI.icon(p, "check" if pronto else "clock", Vector2(x0, roundf((sz.y - isz) * 0.5)), isz, fg)
	l.position = Vector2(x0 + isz + 7.0, 0)
	l.size = Vector2(lw + 2.0, sz.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p

## ícone: os do jogo (assets/icons) ou os desenhados aqui (SVG)
func _ico(parent: Control, nome: String, pos: Vector2, s: float, cor := Color.WHITE) -> TextureRect:
	if not SVG.has(nome):
		return DZUI.icon(parent, nome, pos, s, cor)
	var t := TextureRect.new()
	t.texture = _svg_tex(nome, int(ceilf(s * 2.0)))
	t.modulate = cor
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	t.position = pos
	t.size = Vector2(s, s)
	return t

## textura de um ícone desenhado (guardada por tamanho)
static func _svg_tex(nome: String, px: int) -> Texture2D:
	px = clampi(px, 8, 512)
	var k := "%s@%d" % [nome, px]
	if _svgs.has(k):
		return _svgs[k]
	var corpo := String(SVG.get(nome, ""))
	if corpo == "":
		return null
	var src := (SVG_PURO if nome.begins_with("*") else SVG_TRACO) % corpo
	var img := Image.new()
	if img.load_svg_from_string(src, px / 48.0) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	_svgs[k] = tex
	return tex

## anel verde em volta da foto de quem fala
func _desenha_anel(c: Control) -> void:
	var v := float(c.get_meta("v", 0.0))
	if v < 0.03:
		return
	var r := Rect2(Vector2(3, 3), c.size - Vector2(6, 6))
	c.draw_rect(r.grow(2.0), Color(VERDE, 0.22 * v), false, 6.0)
	c.draw_rect(r, Color(VERDE, 0.45 + 0.55 * v), false, 2.0 + 2.0 * v)

## selo do microfone no canto da foto: escuro (microfone desligado: riscado), verde quando fala
func _desenha_selo(c: Control) -> void:
	var v := float(c.get_meta("v", 0.0))
	var on := bool(c.get_meta("on", false))
	var fala := v > 0.04
	var r := c.size.x * 0.5
	var ctr := c.size * 0.5
	if fala:
		c.draw_circle(ctr, r + 2.0 + 4.0 * v, Color(VERDE, 0.28 * v), true, -1.0, true)
	c.draw_circle(ctr, r, VERDE.darkened(0.3) if fala else Color(0.06, 0.07, 0.09, 0.97), true, -1.0, true)
	var bc := Color(0.75, 1.0, 0.8) if fala else (Color(1, 1, 1, 0.5) if on else Color(1, 1, 1, 0.22))
	c.draw_arc(ctr, r - 0.8, 0.0, TAU, 40, bc, 1.6, true)
	var tex := _svg_tex("mic" if (on or fala) else "mic_off", int(ceilf(c.size.x * 1.4)))
	if tex:
		var s := c.size.x * 0.6
		c.draw_texture_rect(tex, Rect2(ctr - Vector2(s, s) * 0.5, Vector2(s, s)), false,
			Color.WHITE if (on or fala) else Color(0.58, 0.6, 0.64))

## barrinhas de voz ao lado do nome (só enquanto fala)
func _desenha_barras(c: Control) -> void:
	var v := float(c.get_meta("v", 0.0))
	if v < 0.03:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var n := 4
	var bw := c.size.x / (n * 1.6)
	for i in n:
		var a := absf(sin(t * (7.0 + i * 2.3) + i * 1.7))
		var hh := c.size.y * (0.22 + 0.78 * v * (0.3 + 0.7 * a))
		var x := i * bw * 1.6 + bw * 0.3
		c.draw_rect(Rect2(x, (c.size.y - hh) * 0.5, bw, hh), Color(VERDE, minf(1.0, v * 1.6)))

## aviso curto (verde, com o visto) por cima de um painel: código copiado
func _flash(alvo: Control, txt: String) -> void:
	var p := _forma(alvo, Vector2.ZERO, alvo.size, Color(0.06, 0.3, 0.14, 0.98), Color(VERDE, 0.95), 2.0, 14.0, 10, Color(0.03, 0.16, 0.08, 0.98))
	p.name = "Flash"
	var l := DZUI.label(p, txt, Vector2.ZERO, 22, Color.WHITE, false, true)
	var isz := 28.0
	var lw := minf(DZUI.largura(l), p.size.x - isz - 34.0)
	DZUI.cabe(l, p.size.x - isz - 34.0, 0.7)
	var x0 := roundf((p.size.x - (isz + 10.0 + lw)) * 0.5)
	DZUI.icon(p, "check", Vector2(x0, (p.size.y - isz) * 0.5), isz, VERDE.lightened(0.3))
	l.position = Vector2(x0 + isz + 10.0, 0)
	l.size = Vector2(lw + 2.0, p.size.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.1)
	tw.tween_interval(1.3)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)

# ---------------- ações ----------------

func _copiar() -> void:
	var cod := _txt(_sala().get("id")).strip_edges()
	if cod == "":
		return
	DisplayServer.clipboard_set(cod)
	var cp := _corpo.find_child("Codigo", false, false) as Control
	if cp != null:
		_flash(cp, "Código copiado")

## tocar na outra equipe: troca para ela (vaga -1 = a primeira livre)
func _tocar_equipe(l: int, v := -1) -> void:
	if _saindo or _comecou or _iniciando or _fechando:
		return
	if l == _meu_lado() or l < 0 or l > 1:
		return
	var lado: Array = _lados()[l]
	if not lado.has(""):
		DZUI.som("negado")
		Nuvem.aviso(self, "A outra equipe está cheia")
		return
	if v >= 0 and (v >= lado.size() or String(lado[v]) != ""):
		v = -1
	_pr_local = -1                       # trocou de equipe: o PRONTO volta a falso
	_n("trocar", [l, v])

func _tocar_pronto() -> void:
	if _saindo or _comecou or _fechando:
		return
	if _pronto(_eu()):
		DZUI.som("fechar")
		_pr_local = 0
		_pr_ms = Time.get_ticks_msec()
		_n("pronto", [false])
	else:
		if _falta_mapa():
			return                           # o mapa da sala não está neste celular: não fica PRONTO
		if pode_pronto.is_valid():
			var m := _txt(pode_pronto.call())
			if m != "":
				DZUI.som("negado")
				Nuvem.aviso(self, m)
				return
		DZUI.som("confirmar")
		_pr_local = 1
		_pr_ms = Time.get_ticks_msec()
		_n("pronto", [true])
	_pede_atualizar()

func _tocar_iniciar() -> void:
	if _iniciando or _comecou or _saindo or _fechando:
		return
	var falta := _falta_iniciar()
	if falta == "" and _falta_mapa():
		return                               # o mapa da sala não está neste celular: não começa
	if falta == "" and pode_iniciar.is_valid():
		falta = _txt(pode_iniciar.call())
	if falta != "":
		DZUI.som("negado")
		Nuvem.aviso(self, falta)
		return
	var r := _txt(_n("iniciar", [], "nao_dono"))
	if r != "":
		DZUI.som("negado")
		Nuvem.aviso(self, _motivo_iniciar(r))
		return
	DZUI.som("iniciar")
	_iniciando = true
	_ini_ms = Time.get_ticks_msec()
	_pede_atualizar()

func _tocar_mic() -> void:
	if not _voz_ok():
		DZUI.som("negado")
		Nuvem.aviso(self, "Atualize o aplicativo para usar a voz")
		return
	if not _pode_mic():
		DZUI.som("negado")
		Nuvem.aviso(self, "Atualize o aplicativo para usar o microfone")
		return
	var v := not _mic_on()
	DZUI.som("confirmar" if v else "fechar")
	if voz.has_method("ligar_mic"):
		voz.ligar_mic(v)
	_sync_mic()                        # net.mic com o que a voz ficou (o Android pode negar na hora)
	_pede_atualizar()

func _tocar_som() -> void:
	if not _voz_ok():
		DZUI.som("negado")
		Nuvem.aviso(self, "Atualize o aplicativo para usar a voz")
		return
	var v := not _som_on()
	voz.set("som", v)
	DZUI.som("confirmar" if v else "fechar")
	_pede_atualizar()

func _tocar_mudo(pid: String) -> void:
	if not _voz_ok() or pid == "" or pid == _eu():
		return
	if voz.has_method("mutar"):
		voz.mutar(pid, not _mudo(pid))
	_pede_atualizar()

# ---------------- janelas (sair / expulsar) ----------------

## janelinha no meio da tela com o título; tocar fora fecha
func _janela_base(titulo: String, w: float, h: float) -> Control:
	_fechar_janela()
	var dim := ColorRect.new()
	dim.name = "Janela"
	dim.color = TEMA.VEU
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	_janela = dim
	DZUI.hit(dim, _fechar_janela, "fechar")
	var box := Panel.new()
	box.position = ((_vs - Vector2(w, h)) * 0.5).round()
	box.size = Vector2(w, h)
	box.add_theme_stylebox_override("panel", TEMA.caixa_janela(true))
	dim.add_child(box)
	box.name = "Caixa"
	box.mouse_filter = Control.MOUSE_FILTER_STOP          # tocar na caixa não fecha
	var tl := DZUI.label(box, titulo, Vector2(28, 20), 34, Color("eceee8"), true)
	DZUI.cabe(tl, w - 56.0, 0.7)
	_tema_letras.call_deferred(dim)                       # depois de quem chamou pôr o texto e os botões
	box.pivot_offset = box.size * 0.5
	box.scale = Vector2.ONE * 0.92
	box.create_tween().tween_property(box, "scale", Vector2.ONE, 0.12)
	return box

func _fechar_janela() -> void:
	if is_instance_valid(_janela):
		_janela.queue_free()
	_janela = null
	_janela_pid = ""

## botão das janelinhas: "verm" (a ação) ou "escuro" (desistir)
func _botao_jan(box: Control, pos: Vector2, sz: Vector2, txt: String, ic: String, estilo: String, cb: Callable, som := "confirmar") -> Control:
	var verm := estilo == "verm"
	var tipo := "perigo_cheio" if verm else "secundario"
	var b := Panel.new()
	b.position = pos
	b.size = sz
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("panel", TEMA.caixa_botao(tipo, "normal"))
	box.add_child(b)
	var l := DZUI.label(b, txt, Vector2.ZERO, 28, Color("eceee8"), true)
	var isz := 26.0
	var lw := DZUI.largura(l)
	if lw > sz.x - isz - 34.0:
		DZUI.cabe(l, sz.x - isz - 34.0, 0.65)
		lw = minf(DZUI.largura(l), sz.x - isz - 34.0)
	var x0 := roundf((sz.x - (isz + 10.0 + lw)) * 0.5)
	DZUI.icon(b, ic, Vector2(x0, roundf((sz.y - isz) * 0.5)), isz, Color("eceee8"))
	l.position = Vector2(x0 + isz + 10.0, 0)
	l.size = Vector2(lw + 2.0, sz.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var hb := DZUI.hit(b, cb, som)
	TEMA.estados_hit(hb, b, TEMA.caixa_botao(tipo, "normal"), TEMA.caixa_botao(tipo, "pressed"))
	return b

func _pedir_sair() -> void:
	if _saindo or _fechando or _comecou:
		return
	var dono := _sou_dono()
	var w := 640.0
	var h := 262.0
	var box := _janela_base("FECHAR A SALA?" if dono else "SAIR DA SALA?", w, h)
	var tx := DZUI.label(box, "", Vector2(30, 80), 21, Color(0.88, 0.9, 0.93), false, true)
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.size = Vector2(w - 60.0, 0)
	tx.text = "Você é o dono: a sala fecha e todos os jogadores saem." if dono else "Você sai da sala e volta para o saguão."
	var bw := 200.0
	var nao := _botao_jan(box, Vector2(w - 30.0 - bw * 2.0 - 16.0, h - 30.0 - 64.0), Vector2(bw, 64), "NÃO", "close", "escuro", _fechar_janela, "fechar")
	nao.name = "BtnNao"
	var sim := _botao_jan(box, Vector2(w - 30.0 - bw, h - 30.0 - 64.0), Vector2(bw, 64), "SIM", "check", "verm", _sair)
	sim.name = "BtnSim"

func _sair() -> void:
	if _saindo or _fechando:
		return
	_fechar_janela()
	_saindo = true
	_n("sair")
	_fechar()

func _pedir_expulsar(pid: String) -> void:
	if not _sou_dono() or pid == "" or pid == _eu() or _saindo or _fechando or _comecou:
		return
	var j := _jog(pid)
	var l := _lado_de(pid)
	if l < 0:
		return
	var cor: Color = COLS[l]
	var w := 660.0
	var h := 300.0
	var box := _janela_base("EXPULSAR JOGADOR?", w, h)
	_janela_pid = pid
	var fs := 112.0
	_foto(box, Vector2(30, 76), fs, _int(j.get("pic"), 0), cor)
	var x := 30.0 + fs + 20.0
	var nm := DZUI.label(box, _nome(pid), Vector2(x, 76), 30, Color.WHITE, false, true)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(nm, w - x - 30.0, 0.65)
	var c1 := _chip(box, Game.t("NÍVEL %d") % maxi(1, _int(j.get("lv"), 1)), Vector2(x, 120), 16, Color(0, 0, 0, 0.5), YEL, Color(OURO, 0.55), 30.0)
	_chip(box, String(EQUIPE_N[l]), Vector2(x + c1.size.x + 8.0, 120), 16, Color(cor, 0.9), Color.WHITE if l == 0 else INK, Color(1, 1, 1, 0.4), 30.0, "", true)
	var tx := DZUI.label(box, "Ele sai da sala na hora.", Vector2(x, 160), 19, Color(0.86, 0.88, 0.92), false, true)
	DZUI.cabe(tx, w - x - 30.0, 0.7)
	var bw := 210.0
	var nao := _botao_jan(box, Vector2(w - 30.0 - bw * 2.0 - 16.0, h - 30.0 - 64.0), Vector2(bw, 64), "CANCELAR", "close", "escuro", _fechar_janela, "fechar")
	nao.name = "BtnNao"
	var sim := _botao_jan(box, Vector2(w - 30.0 - bw, h - 30.0 - 64.0), Vector2(bw, 64), "EXPULSAR", "kick", "verm", _expulsar.bind(pid))
	sim.name = "BtnSim"

func _expulsar(pid: String) -> void:
	_fechar_janela()
	if not _sou_dono() or pid == "" or pid == _eu():
		return
	_n("expulsar", [pid])
	_pede_atualizar()

# ---------------- fim da sala ----------------

## não deu para entrar na sala (a tela abriu antes da resposta do dono): aviso e fecha
func _entrou(ok = false, motivo = "") -> void:
	if _bool(ok) or _saindo or _fechando or _comecou:
		return
	_saindo = true
	var txt := "Não deu para entrar na sala"
	match _txt(motivo):
		"senha":
			txt = "Senha errada"
		"cheia":
			txt = "A sala está cheia"
		"jogo":
			txt = "A partida dessa sala já começou"
		"expulso":
			txt = "Você foi expulso da sala"
		"fechada":
			txt = "O dono fechou a sala"
		"sem_rede":
			txt = "Conexão perdida"
	DZUI.som("negado")
	Nuvem.aviso(self, txt)
	_fechar()

## a sala acabou para mim: o dono fechou, fui expulso ou a conexão caiu
func _fechou(motivo = "") -> void:
	if _saindo or _fechando or _comecou:
		return
	_saindo = true
	var txt := "O dono fechou a sala"
	match _txt(motivo):
		"expulso":
			txt = "Você foi expulso da sala"
		"sem_rede":
			txt = "Conexão perdida"
	DZUI.som("negado")
	Nuvem.aviso(self, txt)
	_fechar()

## a partida começou (o dono mandou o ini): a integração liga ao jogo; sem ela, vai direto para a partida
func _comecou_partida(info = null) -> void:
	if _comecou or _fechando or _saindo:
		return
	if not (info is Dictionary) or (info as Dictionary).is_empty():
		return
	_comecou = true
	_fechar_janela()
	if not _iniciando:
		DZUI.som("iniciar")
	Game.sel["sala_mic"] = _mic_on()   # a partida liga o microfone se ele estava ligado na espera
	_parar_voz()
	if ao_comecar.is_valid():
		ao_comecar.call(info)
	else:
		Game.sel["match"] = info
		Game.save()
		Game.go_match()
	_fechar(false)                     # a partida carrega por cima: o saguão não volta

## fecha a tela (volta: mostra o saguão de novo)
func _fechar(volta := true) -> void:
	if _fechando:
		return
	_fechando = true
	set_process(false)
	_fechar_janela()
	_parar_voz()
	# saiu sem partida (SAIR, expulso, sala fechada, sem rede): a conexão da sala acaba aqui (o sala_net avisa a saída
	# ao ser solto e o MQTT dele ainda manda o resto); a lista SALAS e o CRIAR SALA criam outra
	if not _comecou and is_instance_valid(net) and net is Node:
		(net as Node).queue_free()
	if volta:
		_lobby_ui(true)
	if not is_instance_valid(root):
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)

## esconde (ou mostra de novo) o saguão por trás da tela
func _lobby_ui(v: bool) -> void:
	if lobby == null or not is_instance_valid(lobby):
		return
	var u = lobby.get("ui")
	if u is CanvasItem and is_instance_valid(u):
		(u as CanvasItem).visible = v
	var so = lobby.get("social")
	if so is Object and is_instance_valid(so):
		var ly = (so as Object).get("layer")
		if ly is CanvasLayer and is_instance_valid(ly):
			(ly as CanvasLayer).visible = v
	var ch = lobby.get("chat")
	if ch is CanvasItem and is_instance_valid(ch):
		(ch as CanvasItem).visible = v
	if v and lobby.has_method("_refresh"):
		lobby.call("_refresh")
