extends SceneTree
## Teste OFFLINE do SOM da voz das partidas: o caminho novo (res://scripts/voz.gd: v3, 8 kHz em pacote binário) contra
## o antigo (cópia temporária da versão anterior em --antiga=res://tools/voz_v1_tmp.gd, 8 kHz) e/ou a v2 (cópia da
## 0.99.226 em --v2=res://tools/voz_v2_tmp.gd, 16 kHz em base64/JSON), com o GDScript de verdade de cada um.
## Cada um recebe o mesmo microfone simulado (arquivos float32 de $SP/voz2/q/gera.py) em pedaços de 10 ms, entrando
## onde a captura entra (_entrada). O envio (_mandar) é trocado por uma cópia do corpo dele que, em vez de ir para a
## rede, guarda o pacote; no fim cada pacote é decodificado como quem recebe faz (base64 → JSON → ADPCM, e no novo a
## de-ênfase com o estado de um Jog) e colocado na linha do tempo de quem fala (_pend_o), com silêncio onde nada foi
## mandado. Nada vai para a rede e nada toca.
## Uso (depois de --):
##   --dados=<pasta com mic_*.f32>  --out=<pasta>  [--antiga=res://tools/voz_v1_tmp.gd]  [--v2=res://tools/voz_v2_tmp.gd]
##   [--so=quieto,rua,...]
##   [--partes=cenarios,extra,proposta,fechar,cpu] (o que rodar; padrão: tudo)  [--rep=3] (repetições da CPU)
##   cenarios: os 4 cenários, novo e antigo | extra: novo com 44,1 e 16 kHz na entrada, tons pela reamostragem
##   proposta: o novo com o _fim_bloco da proposta (FIM_BLOCO_PROPOSTA, só aqui) | fechar: microfone desligado no
##   meio da frase (como termina o último pacote) | cpu: tempo de CPU de quem fala e de quem ouve
## Saída: <out>/<caso>.f32 (voz decodificada na taxa do codec), <caso>_pre.f32 (o que entrou no codificador),
## <caso>.json (pacotes, trilha por bloco de 20 ms: rms, ruído, ganho, expansor, ativo; CPU); linhas "VST ..." no log.
## Roteiro: python3 $SP/voz2/q/gera.py → cp $SP/voz2/voz_v1.gd tools/voz_v1_tmp.gd → este teste → apagar a cópia →
## python3 $SP/voz2/q/analisa.py (métricas e WAVs) → python3 $SP/voz2/q/video.py (prévia antes/depois).

const NOVA := "res://scripts/voz.gd"
const CENARIOS := ["quieto", "ventilador", "rua", "alto"]
const SEQ0 := 500000                   # número de sequência típico (6 dígitos, como depois do randi do ligar)

## o voz.gd novo com o _mandar trocado: mesmo corpo (fatia da fila, pré-ênfase, IMA ADPCM, base64, JSON) sem rede
const SUB_NOVA := """extends "res://scripts/voz.gd"
var pacotes: Array = []
var trilha := PackedFloat32Array()
var rastrear := true
var us_cod := 0
var acima_lim := 0
var corte_cod := 0
var pico_pend := 0.0
var pico_enf := 0.0
var pre := PackedFloat32Array()
var lim_conta: float = LIMITE
#FIM_BLOCO
func _fim_bloco() -> void:
	if not rastrear:
		super()
		return
	var s := 0.0
	for i in BLOCO:
		s += _bloco[i] * _bloco[i]
	super()
	trilha.append(sqrt(s / BLOCO))
	trilha.append(_ruido)
	trilha.append(_ganho)
	trilha.append(_exp)
	trilha.append(1.0 if _ativo else 0.0)
#FIM_BLOCO_FIM
func _mandar(n: int, fim: bool) -> void:
	if n <= 0:
		return
	var t0 := Time.get_ticks_usec()
	var trecho := _pend.slice(0, n)
	var o := _pend_o
	_pend = _pend.slice(n)
	_pend_o += n
	if rastrear:
		var t1 := Time.get_ticks_usec()
		if o + n > pre.size():
			pre.resize(o + n + 16000)
		for i in trecho.size():
			var a := absf(trecho[i])
			if a > lim_conta:
				acima_lim += 1
			pico_pend = maxf(pico_pend, a)
			pre[o + i] = trecho[i]
		t0 += Time.get_ticks_usec() - t1
	var ant := _enf
	for i in trecho.size():
		var x := trecho[i]
		trecho[i] = x - ENFASE * ant
		ant = x
	_enf = ant
	if rastrear:
		var t2 := Time.get_ticks_usec()
		for i in trecho.size():
			var a := absf(trecho[i])
			if a > 1.0:
				corte_cod += 1
			pico_enf = maxf(pico_enf, a)
		t0 += Time.get_ticks_usec() - t2
	var dados := codificar(trecho, _est)
#PACOTE
	var js := PackedByteArray()
	js.resize(5)
	js[0] = 1 if fim else 0
	js.encode_u32(1, _seq)
	js.append_array(dados)
#PACOTE_FIM
	_seq += 1
	enviados += 1
	us_cod += Time.get_ticks_usec() - t0
	pacotes.append([o, n, fim, js])
"""

## o pacote da v2 (0.99.222-226): JSON com o ADPCM em base64 (troca o trecho #PACOTE do SUB_NOVA)
const PACOTE_V2 := """#PACOTE
	var pk := {"s": _seq, "d": Marshalls.raw_to_base64(dados)}
	if fim:
		pk["f"] = 1
	var js := JSON.stringify(pk)
#PACOTE_FIM"""

## o voz_v1.gd antigo com o _mandar trocado (mesmo corpo: fatia da fila, IMA ADPCM, base64, JSON) sem rede
const SUB_ANTIGA := """extends "%s"
var pacotes: Array = []
var trilha := PackedFloat32Array()
var rastrear := true
var us_cod := 0
var acima_lim := 0
var corte_cod := 0
var pico_pend := 0.0
var pico_enf := 0.0
var pre := PackedFloat32Array()
func _fim_bloco() -> void:
	if not rastrear:
		super()
		return
	var s := 0.0
	for i in BLOCO:
		s += _bloco[i] * _bloco[i]
	super()
	trilha.append(sqrt(s / BLOCO))
	trilha.append(_ruido)
	trilha.append(_ganho)
	trilha.append(1.0)
	trilha.append(1.0 if _ativo else 0.0)
func _mandar(n: int) -> void:
	if n <= 0:
		return
	var t0 := Time.get_ticks_usec()
	var trecho := _pend.slice(0, n)
	var o := _pend_o
	_pend = _pend.slice(n)
	_pend_o += n
	if rastrear:
		var t1 := Time.get_ticks_usec()
		if o + n > pre.size():
			pre.resize(o + n + 8000)
		for i in trecho.size():
			var a := absf(trecho[i])
			if a >= 1.0:
				corte_cod += 1
			pico_pend = maxf(pico_pend, a)
			pre[o + i] = trecho[i]
		pico_enf = pico_pend
		t0 += Time.get_ticks_usec() - t1
	var dados := codificar(trecho, _est)
	var pk := {"s": _seq, "l": _lado(_eu), "a": "t" if (not na_partida or mic_alvo == "todos") else "e",
		"d": Marshalls.raw_to_base64(dados)}
	var js := JSON.stringify(pk)
	_seq += 1
	enviados += 1
	us_cod += Time.get_ticks_usec() - t0
	pacotes.append([o, n, false, js])
"""

## SÓ PARA MEDIR uma proposta (não muda o jogo): cópia do _fim_bloco do scripts/voz.gd com 3 mudanças marcadas
## PROPOSTA: (1) o ruído de fundo começa do 1º bloco e sobe depressa quando o mínimo de 1,5 s está bem acima dele;
## (2) limitador com teto 0,8 (com o +1,5 dB do barramento "Voz" fica abaixo de 0 dBFS); (3) o ganho automático
## segue o nível dos picos da fala (cai 0,26 dB por bloco), não o rms de cada bloco (sílaba fraca não sobe o ganho).
const FIM_BLOCO_PROPOSTA := """var _nivel_fala := 0.0
const LIM_P := 0.6
const TETO_P := 0.8
const ALVO_P := 0.16
func _fim_bloco() -> void:
	var soma := 0.0
	for i in BLOCO:
		var v := _bloco[i]
		soma += v * v
	var rms := sqrt(soma / BLOCO)
	if _hist.size() != JANELA:
		_hist.resize(JANELA)
		_hist_i = 0
		_hist_n = 0
	_hist[_hist_i] = rms
	_hist_i = (_hist_i + 1) % JANELA
	_hist_n = mini(_hist_n + 1, JANELA)
	var minimo := rms
	for i in _hist_n:
		minimo = minf(minimo, _hist[i])
	if _hist_n == 1:
		_ruido = clampf(rms, RUIDO_MIN, RUIDO_MAX)              # PROPOSTA 1a
	elif rms < _ruido:
		_ruido = maxf(rms, RUIDO_MIN)
	elif minimo > _ruido:
		var sobe := 1.01 if _ativo else 1.04
		if _hist_n >= JANELA and minimo > _ruido * 1.6:
			sobe = 1.1                                          # PROPOSTA 1b
		_ruido = minf(minf(_ruido * sobe, minimo), RUIDO_MAX)
	var liga := maxf(LIM_LIGA, _ruido * 3.2)
	var segue := maxf(LIM_SEGUE, _ruido * 2.0)
	if Time.get_ticks_msec() < _eco_ate:
		liga *= 1.4 if _plug_aec else 2.0
		segue *= 1.2 if _plug_aec else 1.5
	var comecou := false
	var acabou := false
	if _ativo:
		if rms >= segue:
			_cauda = CAUDA
		else:
			_cauda -= 1
			if _cauda <= 0:
				_ativo = false
				acabou = true
	else:
		_acima = _acima + 1 if rms >= liga else 0
		if _acima >= 2 or rms >= liga * 2.5:
			_ativo = true
			_cauda = CAUDA
			_acima = 0
			comecou = true
	if _ativo and rms >= segue:
		_nivel_fala = maxf(rms, _nivel_fala * 0.97)             # PROPOSTA 3
		var alvo := clampf(ALVO_P / maxf(_nivel_fala, 0.0001), 0.5, AGC_MAX)
		alvo = minf(alvo, maxf(1.0, RUIDO_TETO / maxf(_ruido, RUIDO_MIN)))
		var k := 0.25 if alvo < _ganho else (0.08 if alvo > _ganho * 1.5 else 0.04)
		_ganho += (alvo - _ganho) * k
	var lim_exp := _ruido * 3.0
	var e_alvo := clampf(rms / maxf(lim_exp, 0.00001), 0.2, 1.0) if rms < lim_exp else 1.0
	_exp = e_alvo if e_alvo > _exp else maxf(e_alvo, _exp * 0.72)
	var g1 := _ganho * _exp
	var g := _g_ant
	var dg := (g1 - g) / BLOCO
	_g_ant = g1
	var base := _pend.size()
	_pend.resize(base + BLOCO)
	for i in BLOCO:
		g += dg
		var v := _bloco[i] * g
		var a := absf(v)
		if a > LIM_P:                                           # PROPOSTA 2
			var w := LIM_P + (TETO_P - LIM_P) * tanh((a - LIM_P) / (TETO_P - LIM_P))
			v = w if v > 0.0 else -w
		_pend[base + i] = v
	if _ativo or acabou:
		_pico = maxf(_pico, rms * g1)
	if comecou:
		var nf := mini(160, _pend.size())
		for i in nf:
			_pend[i] *= float(i) / nf
		_enf = 0.0
	if _ativo:
		while _pend.size() >= PACOTE:
			_mandar(PACOTE, false)
	elif acabou:
		var n := _pend.size()
		var nf := mini(320, n)
		for i in nf:
			_pend[n - nf + i] *= 1.0 - float(i + 1) / nf
		_mandar(n, true)
	elif _pend.size() > PRE:
		var tira := _pend.size() - PRE
		_pend = _pend.slice(tira)
		_pend_o += tira
	if rastrear:
		trilha.append(rms)
		trilha.append(_ruido)
		trilha.append(_ganho)
		trilha.append(_exp)
		trilha.append(1.0 if _ativo else 0.0)
"""

var dados_dir := ""
var out := ""
var antiga := "res://tools/voz_v1_tmp.gd"
var v2 := ""
var so: Array = []
var partes: Array = ["cenarios", "extra", "proposta", "fechar", "cpu"]
var rep := 3
var sc_nova: GDScript = null
var sc_antiga: GDScript = null
var sc_v2: GDScript = null
var sc_proposta: GDScript = null
var re_b64: RegEx = null
var resumo := {}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dados="):
			dados_dir = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--antiga="):
			antiga = a.substr(9)
		elif a.begins_with("--v2="):
			v2 = a.substr(5)
		elif a.begins_with("--so="):
			so = Array(a.substr(5).split(",", false))
		elif a.begins_with("--partes="):
			partes = Array(a.substr(9).split(",", false))
		elif a.begins_with("--rep="):
			rep = maxi(1, a.substr(6).to_int())
	if not dados_dir.ends_with("/"):
		dados_dir += "/"
	if out == "":
		out = dados_dir + "saida/"
	if not out.ends_with("/"):
		out += "/"
	DirAccess.make_dir_recursive_absolute(out)
	create_timer(900.0).timeout.connect(func() -> void:
		print("VST FALHA tempo esgotado")
		quit(2))
	_rodar.call_deferred()

func _compila(fonte: String) -> GDScript:
	var sc := GDScript.new()
	sc.source_code = fonte
	var err := sc.reload()
	if err != OK:
		print("VST FALHA script não compilou: ", err)
		return null
	return sc

func _quer(cen: String) -> bool:
	return so.is_empty() or so.has(cen)

func _rodar() -> void:
	await process_frame
	re_b64 = RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	sc_nova = _compila(SUB_NOVA)
	if ResourceLoader.exists(antiga) or FileAccess.file_exists(antiga):
		sc_antiga = _compila(SUB_ANTIGA % antiga)
	else:
		print("VST aviso: sem o script antigo em ", antiga, " (só o novo)")
	if v2 != "":
		var a2 := SUB_NOVA.find("#PACOTE\n")
		var b2 := SUB_NOVA.find("#PACOTE_FIM") + "#PACOTE_FIM".length()
		sc_v2 = _compila(SUB_NOVA.substr(0, a2).replace('extends "res://scripts/voz.gd"', 'extends "%s"' % v2)
			+ PACOTE_V2 + SUB_NOVA.substr(b2))
	if sc_nova == null:
		quit(1)
		return
	var a := SUB_NOVA.find("#FIM_BLOCO\n")
	var b := SUB_NOVA.find("#FIM_BLOCO_FIM")
	# o espião conta as amostras acima do começo do limitador (0,6 na proposta)
	if partes.has("proposta"):
		sc_proposta = _compila(SUB_NOVA.substr(0, a).replace("var lim_conta: float = LIMITE",
			"var lim_conta: float = 0.6") + FIM_BLOCO_PROPOSTA + SUB_NOVA.substr(b))
	for cen: String in CENARIOS:
		if not _quer(cen):
			continue
		if partes.has("cenarios"):
			_caso(cen + "_nova", sc_nova, true, dados_dir + "mic_%s_48k.f32" % cen, 48000.0, true)
			if sc_v2 != null:
				_caso(cen + "_v2", sc_v2, true, dados_dir + "mic_%s_48k.f32" % cen, 48000.0, true)
			if sc_antiga != null:
				_caso(cen + "_antiga", sc_antiga, false, dados_dir + "mic_%s_48k_antiga.f32" % cen, 48000.0, true)
		if partes.has("proposta") and sc_proposta != null:
			_caso(cen + "_proposta", sc_proposta, true, dados_dir + "mic_%s_48k.f32" % cen, 48000.0, true)
	if partes.has("extra"):
		# reamostragem do novo: o mesmo microfone a 44,1 kHz e a 16 kHz
		_caso("ventilador_nova_44k", sc_nova, true, dados_dir + "mic_ventilador_44k.f32", 44100.0, true)
		_caso("ventilador_nova_16k", sc_nova, true, dados_dir + "mic_ventilador_16k.f32", 16000.0, true)
		_tons("48k", 48000.0)
		_tons("44k", 44100.0)
	if partes.has("fechar"):
		_fechar_no_meio(sc_nova, true, "nova")
		if sc_antiga != null:
			_fechar_no_meio(sc_antiga, false, "antiga")
	if partes.has("cpu"):
		_cpu()
	var f := FileAccess.open(out + "resumo.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(resumo, " "))
	f.close()
	print("VST FIM")
	quit(0)

## constante do script da voz (ou da base dele: os SUB_* estendem o voz.gd)
func _const(v: Object, nome: String) -> Variant:
	var sc: Script = v.get_script()
	while sc != null:
		var m := sc.get_script_constant_map()
		if m.has(nome):
			return m[nome]
		sc = sc.get_base_script()
	return null

## taxa do codec: a do script (RATE: v2 16 kHz, v3 8 kHz); o v1 antigo era 8 kHz
func _rate(v: Object, nova: bool) -> float:
	return float(_const(v, "RATE")) if nova else 8000.0

func _le(arq: String) -> PackedFloat32Array:
	var b := FileAccess.get_file_as_bytes(arq)
	if b.is_empty():
		print("VST FALHA não li ", arq)
	return b.to_float32_array()

## alimenta o microfone em pedaços de 10 ms; devolve [instância, µs dentro de _entrada]
func _alimenta(sc: GDScript, nova: bool, x: PackedFloat32Array, taxa: float, rastrear: bool) -> Array:
	var v: Node = sc.new()
	v.set("rastrear", rastrear)
	v.call("_ready")
	v.call("_zerar_entrada")
	v.set("_seq", SEQ0)
	var passo := int(round(taxa * 0.01))
	var us := 0
	var i := 0
	while i < x.size():
		var m := mini(passo, x.size() - i)
		if nova:
			var s := x.slice(i, i + m)
			var t0 := Time.get_ticks_usec()
			v.call("_entrada", s, taxa)
			us += Time.get_ticks_usec() - t0
		else:
			# o efeito de captura entrega quadros estéreo (o microfone mono nos dois lados)
			var fr := PackedVector2Array()
			fr.resize(m)
			for k in m:
				var a := x[i + k]
				fr[k] = Vector2(a, a)
			var t0 := Time.get_ticks_usec()
			v.call("_entrada", fr, taxa)
			us += Time.get_ticks_usec() - t0
		i += m
	return [v, us]

## decodifica como quem recebe: JSON → base64 (mesmas conferências do _ao_msg) → ADPCM (+ de-ênfase no novo)
func _decodifica(v: Node, nova: bool, total: int) -> Array:
	var pacotes: Array = v.get("pacotes")
	var saida := PackedFloat32Array()
	saida.resize(total)
	var jog: Object = null
	if nova:
		jog = (_const(v, "Jog") as GDScript).new()     # o Jog do próprio script (v2 ou v3)
	var us := 0
	var ult_fim := true
	var ruins := 0
	for p: Array in pacotes:
		var o: int = p[0]
		var t0 := Time.get_ticks_usec()
		var dados: PackedByteArray
		if p[3] is PackedByteArray:                  # v3: [bits][seq u32] (+ teste: [hora][posição]) + ADPCM
			var pk: PackedByteArray = p[3]
			if pk.size() < 10:
				ruins += 1
				continue
			dados = pk.slice(17 if pk[0] & 2 else 5)
		else:
			var d: Variant = JSON.parse_string(str(p[3]))
			var b64: String = (d as Dictionary).get("d", "")
			var nb := b64.length()
			if nb < 8 or nb % 4 != 0 or re_b64.search(b64) == null:
				ruins += 1
				continue
			dados = Marshalls.base64_to_raw(b64)
		var pcm: PackedVector2Array
		if nova:
			if ult_fim:
				jog.set("de", 0.0)        # começo de fala (fila vazia em quem ouve): de-ênfase do zero
			pcm = v.call("_decodificar_para", jog, dados)
		else:
			pcm = v.call("decodificar", dados)
		us += Time.get_ticks_usec() - t0
		ult_fim = bool(p[2])
		var m := mini(pcm.size(), int(p[1]))
		if o + m > saida.size():
			saida.resize(o + m)
		for k in m:
			saida[o + k] = pcm[k].x
	return [saida, us, ruins]

func _caso(nome: String, sc: GDScript, nova: bool, arq: String, taxa: float, rastrear: bool) -> void:
	var x := _le(arq)
	if x.is_empty():
		return
	var r := _alimenta(sc, nova, x, taxa, rastrear)
	var v: Node = r[0]
	var rate := _rate(v, nova)
	var total := int(ceil(x.size() * rate / taxa)) + 64
	var dr := _decodifica(v, nova, total)
	var saida: PackedFloat32Array = dr[0]
	var f := FileAccess.open(out + nome + ".f32", FileAccess.WRITE)
	f.store_buffer(saida.to_byte_array())
	f.close()
	var pre: PackedFloat32Array = v.get("pre")
	if rastrear:
		pre.resize(saida.size())
		var fp := FileAccess.open(out + nome + "_pre.f32", FileAccess.WRITE)
		fp.store_buffer(pre.to_byte_array())
		fp.close()
	var pacotes: Array = v.get("pacotes")
	var lista: Array = []
	var bytes_js := 0
	var bytes_adpcm := 0
	for p: Array in pacotes:
		if p[3] is PackedByteArray:                  # v3: o pacote vai como está (5 bytes de cabeçalho + ADPCM)
			var pk: PackedByteArray = p[3]
			lista.append([p[0], p[1], 1 if p[2] else 0, pk.size() - 5, 0, pk.size()])
			bytes_js += pk.size()
			bytes_adpcm += pk.size() - 5
			continue
		var js: String = p[3]
		var d: Dictionary = JSON.parse_string(js)
		var nbin := Marshalls.base64_to_raw(str(d["d"])).size()
		lista.append([p[0], p[1], 1 if p[2] else 0, nbin, str(d["d"]).length(), js.length()])
		bytes_js += js.length()
		bytes_adpcm += nbin
	var dur := x.size() / taxa
	var info := {"nome": nome, "nova": nova, "taxa_entrada": taxa, "rate": rate, "dur": dur, "pacotes": lista,
		"trilha": Array(v.get("trilha") as PackedFloat32Array), "us_entrada": r[1], "us_cod": v.get("us_cod"),
		"us_dec": dr[1], "ruins": dr[2], "acima_lim": v.get("acima_lim"), "corte_cod": v.get("corte_cod"),
		"pico_pend": v.get("pico_pend"), "pico_enf": v.get("pico_enf"), "total": saida.size()}
	var fj := FileAccess.open(out + nome + ".json", FileAccess.WRITE)
	fj.store_string(JSON.stringify(info))
	fj.close()
	print("VST %s: %d pacotes (%.1f/s), %.0f B/s na rede, %.0f B/s ADPCM, entrada %.1f ms/s, cod %.2f ms/s, dec %.2f ms/s, pico %.3f, pré-ênfase pico %.3f, cortes %d, acima do limitador %d" % [
		nome, pacotes.size(), pacotes.size() / dur, bytes_js / dur, bytes_adpcm / dur, int(r[1]) / 1000.0 / dur,
		int(v.get("us_cod")) / 1000.0 / dur, int(dr[1]) / 1000.0 / dur, float(v.get("pico_pend")),
		float(v.get("pico_enf")), int(v.get("corte_cod")), int(v.get("acima_lim"))])
	v.free()

## microfone desligado no meio de uma palavra (botão do microfone, app em segundo plano): como acaba o último pacote
func _fechar_no_meio(sc: GDScript, nova: bool, qual: String) -> void:
	var x := _le(dados_dir + ("mic_quieto_48k.f32" if nova else "mic_quieto_48k_antiga.f32"))
	var corte := int(2.62 * 48000.0)             # no meio de "esquerda" (1ª frase)
	var r := _alimenta(sc, nova, x.slice(0, corte), 48000.0, true)
	var v: Node = r[0]
	v.set("_capturando", true)
	v.call("_fechar_mic")
	var rate := _rate(v, nova)
	var dr := _decodifica(v, nova, int(ceil(corte * rate / 48000.0)) + 64)
	var saida: PackedFloat32Array = dr[0]
	var pacotes: Array = v.get("pacotes")
	var ult: Array = pacotes[pacotes.size() - 1]
	var fim := int(ult[0]) + int(ult[1])
	var w := int(rate * 0.02)
	var soma := 0.0
	for k in range(fim - w, fim):
		soma += saida[k] * saida[k]
	var s2 := 0.0
	var w2 := int(rate * 0.002)
	for k in range(fim - w2, fim):
		s2 += saida[k] * saida[k]
	var degrau := sqrt(s2 / w2)                  # rms dos últimos 2 ms: com a saída suave fica perto de zero
	print("VST fechar_mic %s: último pacote (%d amostras, fim=%s): rms dos últimos 2 ms %.1f dBFS; dos últimos 20 ms %.1f dBFS" % [
		qual, int(ult[1]), str(ult[2]), 20.0 * log(maxf(degrau, 1e-9)) / log(10.0),
		20.0 * log(maxf(sqrt(soma / w), 1e-9)) / log(10.0)])
	resumo["fechar_" + qual] = {"degrau_dbfs": 20.0 * log(maxf(degrau, 1e-9)) / log(10.0),
		"rms20_dbfs": 20.0 * log(maxf(sqrt(soma / w), 1e-9)) / log(10.0)}
	v.free()

## anti-serrilhado do novo: tons pela reamostragem para 16 kHz (_para_16k) sozinha
func _tons(tag: String, taxa: float) -> void:
	var x := _le(dados_dir + "tons_%s.f32" % tag)
	if x.is_empty():
		return
	var v: Node = sc_nova.new()
	v.call("_ready")
	v.call("_zerar_entrada")
	var passo := int(round(taxa * 0.01))
	var saida := PackedFloat32Array()
	var i := 0
	while i < x.size():
		var m := mini(passo, x.size() - i)
		var y: PackedFloat32Array = v.call("_para_16k", x.slice(i, i + m), taxa)
		saida.append_array(y)
		i += m
	var f := FileAccess.open(out + "tons_%s_nova.f32" % tag, FileAccess.WRITE)
	f.store_buffer(saida.to_byte_array())
	f.close()
	print("VST tons %s: %d -> %d amostras" % [tag, x.size(), saida.size()])
	v.free()

## CPU deste PC: cadeia de quem fala (entrada → pacote) e de quem ouve (JSON → PCM), sem os espiões
func _cpu() -> void:
	var res := {}
	for qual in ["nova", "nova_16k", "antiga"]:
		var nova: bool = qual != "antiga"
		var sc: GDScript = sc_nova if nova else sc_antiga
		if sc == null:
			continue
		var taxa := 16000.0 if qual == "nova_16k" else 48000.0
		var nomes := {"nova": "mic_ventilador_48k.f32", "nova_16k": "mic_ventilador_16k.f32",
			"antiga": "mic_ventilador_48k_antiga.f32"}
		var arq: String = dados_dir + str(nomes[qual])
		var x := _le(arq)
		var dur := x.size() / taxa
		var melhor_ent := 1 << 60
		var melhor_cod := 1 << 60
		var melhor_dec := 1 << 60
		var fala_s := 0.0
		for k in rep:
			var r := _alimenta(sc, nova, x, taxa, false)
			var v: Node = r[0]
			var rate := _rate(v, nova)
			var dr := _decodifica(v, nova, int(ceil(x.size() * rate / taxa)) + 64)
			melhor_ent = mini(melhor_ent, int(r[1]))
			melhor_cod = mini(melhor_cod, int(v.get("us_cod")))
			melhor_dec = mini(melhor_dec, int(dr[1]))
			var amostras := 0
			for p: Array in v.get("pacotes"):
				amostras += int(p[1])
			fala_s = amostras / rate
			v.free()
		# silêncio: microfone ligado sem ninguém falando (só o ruído do quarto)
		var xq := _le(dados_dir + ("mic_quieto_48k.f32" if nova else "mic_quieto_48k_antiga.f32"))
		xq = xq.slice(0, int(1.4 * 48000.0))    # antes da 1ª frase: só o ruído do quarto
		if qual == "nova_16k":
			var q16 := PackedFloat32Array()
			for k in range(0, xq.size(), 3):
				q16.append(xq[k])                 # só para o tempo (o conteúdo é o ruído baixo do quarto)
			xq = q16
		var rq := _alimenta(sc, nova, xq, taxa, false)
		var us_q := int(rq[1])
		(rq[0] as Node).free()
		res[qual] = {"dur": dur, "fala_s": fala_s, "ms_por_s_entrada": melhor_ent / 1000.0 / dur,
			"ms_por_s_cod": melhor_cod / 1000.0 / dur, "ms_por_s_dec_fala": melhor_dec / 1000.0 / maxf(fala_s, 0.001),
			"ms_por_s_calado": us_q / 1000.0 / 1.4}
		print("VST CPU %s: quem fala %.2f ms por s de áudio (codificar %.2f), calado %.2f ms/s; quem ouve %.2f ms por s de fala (%.1f s de fala em %.1f s)" % [
			qual, melhor_ent / 1000.0 / dur, melhor_cod / 1000.0 / dur, us_q / 1000.0 / 1.4,
			melhor_dec / 1000.0 / maxf(fala_s, 0.001), fala_s, dur])
	resumo["cpu"] = res
