## ESQUELETO DA ÁGUIA: toca os clipes de assets/pet/aguia_anim.json (feitos no kit da águia, com o esqueleto de
## assets/pet/aguia_rig.glb) e mistura do mesmo jeito que o kit (tools/aguia/runtime.py):
##   voo     = planar (ou "soar" no reconhecimento) -> bater (amp) -> freada (flare) + pose de curva (bank)
##   pousada = "perch" + gesto (o gesto troca só os ossos que ele tem, entrando em 0,25 s e saindo em 0,3 s)
##   tudo    = mistura(voo, pousada, fold)
##   pernas  = recolhidas do voo -> legs_reach (pouso) ou legs_push (decolagem) -> em pé da pousada (legs 0..2)
##   olhar   = head_yaw somado no pescoço e na cabeça; na curva a cabeça fica nivelada.
## Os clipes são assados uma vez em tabelas (30 amostras/s; 48 por ciclo nos de batida) e todas as águias usam as
## mesmas tabelas: por quadro é só ler, misturar e mandar os ossos.
extends RefCounted

const ANIM := "res://assets/pet/aguia_anim.json"
const FPS := 30.0
const CYCLE_N := 48
const CYCLE := ["flap", "flare"]          # clipes de 1 ciclo (tocados pela fase da batida)
const POSES := ["legs_reach", "legs_push", "turn", "fold_mid"]   # "fold_mid": asas meio dobradas, o meio do caminho voo -> pousada

static var _names: PackedStringArray = []  # nomes do kit (com '.') na ordem do esqueleto
static var _mir: PackedInt32Array = []     # osso espelhado (L <-> R; os do meio apontam para si mesmos)
static var _leg: PackedByteArray = []      # 1 = osso de perna
static var _asa: PackedByteArray = []      # 1 = osso de asa
static var _raw := {}                      # clipe -> como veio do json
static var _baked := {}                    # clipe -> {len, loop, n, rot:{i:PackedVector3Array}, loc:{...}, scl:{...}}
static var _ok := false
static var _gestos: PackedStringArray = []
static var _toe := PackedVector3Array([Vector3(0.045, -0.013, 0.0), Vector3(0.045, -0.013, 0.0)])  # ponta dos dedos no osso toes

var sk: Skeleton3D
var nb := 0
var rest := PackedVector3Array()
var _b2s := PackedInt32Array()             # índice do kit -> índice no Skeleton3D
var neck1 := -1
var neck2 := -1
var head := -1
var toes: PackedInt32Array = []
# poses de trabalho (graus / unidades do modelo)
var v_fr := PackedVector3Array(); var v_fl := PackedVector3Array(); var v_fs := PackedVector3Array()
var v_pr := PackedVector3Array(); var v_pl := PackedVector3Array(); var v_ps := PackedVector3Array()
var v_tr := PackedVector3Array(); var v_tl := PackedVector3Array(); var v_ts := PackedVector3Array()
var v_tm := PackedByteArray()
var _soar_w := 0.0                         # 0 = planar, 1 = "soar" (reconhecimento): troca suave em ~1 s
var _t_ant := -1.0
var v_or := PackedVector3Array(); var v_ol := PackedVector3Array(); var v_os := PackedVector3Array()

static func pronto() -> bool:
	return ResourceLoader.exists(ANIM)

static func _load() -> void:
	if _ok:
		return
	_ok = true
	var f := FileAccess.open(ANIM, FileAccess.READ)
	if f == null:
		return
	var js = JSON.parse_string(f.get_as_text())
	if typeof(js) != TYPE_DICTIONARY:
		return
	var rig: Dictionary = js.get("rig", {})
	_names = PackedStringArray(rig.get("names", []))
	_mir.resize(_names.size())
	_leg.resize(_names.size())
	_asa.resize(_names.size())
	for i in _names.size():
		var nm := _names[i]
		var m := nm
		if nm.ends_with(".L"):
			m = nm.substr(0, nm.length() - 2) + ".R"
		elif nm.ends_with(".R"):
			m = nm.substr(0, nm.length() - 2) + ".L"
		_mir[i] = _names.find(m)
		_leg[i] = 1 if (nm.begins_with("thigh") or nm.begins_with("shin") or nm.begins_with("foot") or nm.begins_with("toes")) else 0
		_asa[i] = 1 if nm.begins_with("wing") else 0
	var tt: Dictionary = rig.get("toe_tip", {})
	for k in 2:
		var v = tt.get(["L", "R"][k])
		if v is Array and v.size() == 3:
			_toe[k] = Vector3(v[0], v[1], v[2])
	var clips: Dictionary = js.get("clips", {})
	for cn in clips:
		_raw[String(cn)] = clips[cn]
		if not (String(cn) in CYCLE or String(cn) in POSES or cn in ["perch", "glide", "soar"]):
			_gestos.append(String(cn))

## o clipe assado (assa na primeira vez: cada clipe custa pouco; o saguão vai assando um por vez antes, preparar())
static func _clipe(cn: String) -> Dictionary:
	var b: Dictionary = _baked.get(cn, {})
	if b.is_empty() and _raw.has(cn):
		b = _bake(_raw[cn], cn in CYCLE)
		_baked[cn] = b
	return b

static func _has(cn: String) -> bool:
	return _raw.has(cn)

## assa um clipe que falta (chamado aos poucos pelo saguão e pela tela de carregamento); true = tudo pronto
static func preparar() -> bool:
	if not pronto():
		return true
	_load()
	for cn in _raw:
		if not _baked.has(cn):
			_clipe(cn)
			return false
	return true

## trilhas do clipe com o espelho (.L -> .R) aplicado
static func _tracks(c: Dictionary, key: String, kind: int) -> Dictionary:
	var tr: Dictionary = c.get(key, {})
	var out := tr.duplicate()
	if bool(c.get("mirror", false)):
		for nm in tr:
			var s := String(nm)
			if s.ends_with(".L"):
				var m := s.substr(0, s.length() - 2) + ".R"
				if not tr.has(m):
					var K := []
					for k in tr[nm]:
						if kind == 0:
							K.append([k[0], -float(k[1]), -float(k[2]), k[3]])
						elif kind == 1:
							K.append([k[0], k[1], k[2], -float(k[3])])
						else:
							K.append(k)
					out[m] = K
	return out

static func _v(k: Array) -> Vector3:
	return Vector3(float(k[1]), float(k[2]), float(k[3]))

## Hermite cúbica com tangentes Catmull-Rom no tempo (igual ao kit), amostrada em `cnt` pontos de 0 a L (passo L/n)
## numa varredura só: o segmento só anda para a frente
static func _bake_track(keys: Array, L: float, loop: bool, n: int, cnt: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(cnt)
	var m := keys.size()
	if m == 0:
		return out
	if m == 1:
		out.fill(_v(keys[0]))
		return out
	var ts := PackedFloat64Array()
	var vs := PackedVector3Array()
	if loop:
		ts.append(float(keys[m - 2][0]) - L); vs.append(_v(keys[m - 2]))
		ts.append(float(keys[m - 1][0]) - L); vs.append(_v(keys[m - 1]))
	for k in keys:
		ts.append(float(k[0])); vs.append(_v(k))
	if loop:
		ts.append(float(keys[0][0]) + L); vs.append(_v(keys[0]))
		ts.append(float(keys[1][0]) + L); vs.append(_v(keys[1]))
	var ne := ts.size()
	var j := 1 if loop else 0
	for s in cnt:
		var t := L * float(s) / float(n)
		var t0: float; var t1: float; var p0: Vector3; var p1: Vector3; var m0: Vector3; var m1: Vector3
		if loop:
			t = fposmod(t, L)
			while j < ne - 3 and ts[j + 1] <= t:
				j += 1
			t0 = ts[j]; t1 = ts[j + 1]; p0 = vs[j]; p1 = vs[j + 1]
			m0 = (vs[j + 1] - vs[j - 1]) / maxf(ts[j + 1] - ts[j - 1], 1e-6)
			m1 = (vs[j + 2] - vs[j]) / maxf(ts[j + 2] - ts[j], 1e-6)
		else:
			if t <= ts[0]:
				out[s] = vs[0]
				continue
			if t >= ts[ne - 1]:
				out[s] = vs[ne - 1]
				continue
			while j < ne - 2 and ts[j + 1] <= t:
				j += 1
			t0 = ts[j]; t1 = ts[j + 1]; p0 = vs[j]; p1 = vs[j + 1]
			m0 = (vs[j + 1] - vs[j - 1]) / maxf(ts[j + 1] - ts[j - 1], 1e-6) if j > 0 else Vector3.ZERO
			m1 = (vs[j + 2] - vs[j]) / maxf(ts[j + 2] - ts[j], 1e-6) if j + 2 < ne else Vector3.ZERO
		var h := t1 - t0
		if h <= 1e-6:
			out[s] = p1
			continue
		var u := (t - t0) / h
		var u2 := u * u
		var u3 := u2 * u
		out[s] = (2 * u3 - 3 * u2 + 1) * p0 + (u3 - 2 * u2 + u) * h * m0 + (-2 * u3 + 3 * u2) * p1 + (u3 - u2) * h * m1
	return out

static func _bake(c: Dictionary, cycle: bool) -> Dictionary:
	var L := float(c.get("length", 1.0))
	var loop := bool(c.get("loop", false)) and L > 0.0001   # pose de 1 quadro (length 0) não faz laço
	var n := CYCLE_N if cycle else maxi(1, int(ceil(L * FPS)))
	var cnt := n + (0 if loop else 1)
	var out := {"len": L, "loop": loop, "n": n, "rot": {}, "loc": {}, "scl": {}}
	var kinds := [["tracks", "rot", 0], ["loc", "loc", 1], ["scale", "scl", 2]]
	for kd in kinds:
		var tr := _tracks(c, kd[0], kd[2])
		for nm in tr:
			var bi := _names.find(String(nm))
			if bi < 0:
				continue
			out[kd[1]][bi] = _bake_track(tr[nm], L, loop, n, cnt)
	return out

func setup(skel: Skeleton3D) -> bool:
	_load()
	if _names.is_empty():
		return false
	sk = skel
	nb = _names.size()
	_b2s.resize(nb)
	rest.resize(nb)
	for i in nb:
		var si := sk.find_bone(_names[i].replace(".", "_"))
		_b2s[i] = si
		rest[i] = sk.get_bone_rest(si).origin if si >= 0 else Vector3.ZERO
	neck1 = _names.find("neck1"); neck2 = _names.find("neck2"); head = _names.find("head")
	toes = PackedInt32Array([_names.find("toes.L"), _names.find("toes.R")])
	for a in [v_fr, v_fl, v_fs, v_pr, v_pl, v_ps, v_tr, v_tl, v_ts, v_or, v_ol, v_os]:
		a.resize(nb)
	v_tm.resize(nb)
	return true

func _reset(R: PackedVector3Array, Lc: PackedVector3Array, S: PackedVector3Array) -> void:
	R.fill(Vector3.ZERO); Lc.fill(Vector3.ZERO); S.fill(Vector3.ONE)

## lê o clipe no tempo t (s; nos de ciclo, t = fase 0..1) para dentro das poses; marca em v_tm os ossos que ele tem
func _sample(cn: String, t: float, R: PackedVector3Array, Lc: PackedVector3Array, S: PackedVector3Array, mark := false) -> bool:
	var b := _clipe(cn)
	if b.is_empty():
		return false
	var n: int = b.n
	var L: float = b.len
	var x: float
	if cn in CYCLE:
		x = fposmod(t, 1.0) * n
	elif L <= 0.0001:
		x = 0.0                                  # pose de 1 quadro
	elif b.loop:
		x = fposmod(t, L) / L * n
	else:
		x = clampf(t / L, 0.0, 1.0) * n
	var i0 := int(x)
	var fr := x - i0
	var i1 := i0 + 1
	if b.loop:
		i0 = i0 % n; i1 = i1 % n
	else:
		i0 = mini(i0, n); i1 = mini(i1, n)
	if mark:
		v_tm.fill(0)
	var rot: Dictionary = b.rot
	for bi in rot:
		var a: PackedVector3Array = rot[bi]
		R[bi] = a[i0].lerp(a[i1], fr)
		if mark:
			v_tm[bi] = 1
	var loc: Dictionary = b.loc
	for bi in loc:
		var a: PackedVector3Array = loc[bi]
		Lc[bi] = a[i0].lerp(a[i1], fr)
		if mark:
			v_tm[bi] = 1
	var scl: Dictionary = b.scl
	for bi in scl:
		var a: PackedVector3Array = scl[bi]
		S[bi] = a[i0].lerp(a[i1], fr)
		if mark:
			v_tm[bi] = 1
	return true

## espelha a pose temporária (T*) e a máscara: lado esquerdo <-> direito
func _mirror_T() -> void:
	var r2 := v_tr.duplicate(); var l2 := v_tl.duplicate(); var s2 := v_ts.duplicate(); var m2 := v_tm.duplicate()
	for i in nb:
		var m := _mir[i] if _mir[i] >= 0 else i
		var r := r2[i]; var l := l2[i]
		v_tr[m] = Vector3(-r.x, -r.y, r.z)
		v_tl[m] = Vector3(l.x, l.y, -l.z)
		v_ts[m] = s2[i]
		v_tm[m] = m2[i]

static func gesto_peso(tg: float, L: float) -> float:
	var a := clampf(tg / 0.25, 0.0, 1.0)
	var b := clampf((L - tg) / 0.3, 0.0, 1.0)
	return a * a * (3.0 - 2.0 * a) * b * b * (3.0 - 2.0 * b)

static func gestos() -> PackedStringArray:
	_load()
	return _gestos

static func duracao(cn: String) -> float:
	_load()
	return float(_raw.get(cn, {}).get("length", 0.0)) if _raw.has(cn) else 0.0

## um quadro. p: amp, phase (0..1), fold, legs (0..2), flare, bank (rad, >0 esquerda), head_yaw (rad), t (s),
## recon (bool), takeoff (bool), gesto (nome ou ""), tg (s dentro do gesto), espelho (bool)
func update(p: Dictionary) -> void:
	if sk == null or nb == 0:
		return
	var fold: float = clampf(float(p.get("fold", 0.0)), 0.0, 1.0)
	var lv: float = clampf(float(p.get("legs", 0.0)), 0.0, 2.0)
	var t: float = float(p.get("t", 0.0))
	var ph: float = float(p.get("phase", 0.0))
	var need_f := fold < 1.0 or lv < 1.0
	var need_p := fold > 0.0 or lv > 1.0
	var gw := 0.0
	var g_head := false
	var dtq := clampf(t - _t_ant, 0.0, 0.1) if _t_ant >= 0.0 else 0.0
	_t_ant = t
	if need_f:
		_reset(v_fr, v_fl, v_fs)
		_soar_w = move_toward(_soar_w, 1.0 if (bool(p.get("recon", false)) and _has("soar")) else 0.0, dtq)
		if _soar_w >= 1.0:
			_sample("soar", t, v_fr, v_fl, v_fs)
		else:
			_sample("glide", t, v_fr, v_fl, v_fs)
			if _soar_w > 0.0:
				_reset(v_tr, v_tl, v_ts)
				_sample("soar", t, v_tr, v_tl, v_ts)
				_mix(v_fr, v_fl, v_fs, v_tr, v_tl, v_ts, _soar_w)
		var amp: float = clampf(float(p.get("amp", 0.0)), 0.0, 1.0)
		if amp > 0.0 and _has("flap"):
			_reset(v_tr, v_tl, v_ts)
			_sample("flap", ph, v_tr, v_tl, v_ts)
			_mix(v_fr, v_fl, v_fs, v_tr, v_tl, v_ts, amp)
		var fl: float = clampf(float(p.get("flare", 0.0)), 0.0, 1.0)
		if fl > 0.0 and _has("flare"):
			_reset(v_tr, v_tl, v_ts)
			_sample("flare", ph, v_tr, v_tl, v_ts)
			_mix(v_fr, v_fl, v_fs, v_tr, v_tl, v_ts, fl)
		var bk: float = float(p.get("bank", 0.0))
		if absf(bk) > 0.001 and _has("turn"):
			_reset(v_tr, v_tl, v_ts)
			_sample("turn", t, v_tr, v_tl, v_ts, true)
			if bk < 0.0:
				_mirror_T()
			var w := minf(1.0, absf(bk) / 0.75)
			var wa := w * (1.0 - 0.7 * amp)        # nas asas a curva deixa a batida aparecer
			for i in nb:
				if v_tm[i]:
					var wi := wa if _asa[i] else w
					v_fr[i] = v_fr[i].lerp(v_tr[i], wi); v_fl[i] = v_fl[i].lerp(v_tl[i], wi); v_fs[i] = v_fs[i].lerp(v_ts[i], wi)
	if need_p:
		_reset(v_pr, v_pl, v_ps)
		_sample("perch", t, v_pr, v_pl, v_ps)
		var gn: String = String(p.get("gesto", ""))
		if gn != "" and _has(gn):
			_reset(v_tr, v_tl, v_ts)
			var tg: float = float(p.get("tg", 0.0))
			_sample(gn, tg, v_tr, v_tl, v_ts, true)
			if bool(p.get("espelho", false)):
				_mirror_T()
			gw = gesto_peso(tg, float(_clipe(gn).len)) * clampf(float(p.get("gk", 1.0)), 0.0, 1.0)   # gk: gesto cortado
			g_head = v_tm[neck1] == 1 or v_tm[neck2] == 1 or v_tm[head] == 1
			for i in nb:
				if v_tm[i]:
					v_pr[i] = v_pr[i].lerp(v_tr[i], gw); v_pl[i] = v_pl[i].lerp(v_tl[i], gw); v_ps[i] = v_ps[i].lerp(v_ts[i], gw)
	# tudo = mistura(voo, pousada, fold)
	for i in nb:
		if fold <= 0.0:
			v_or[i] = v_fr[i]; v_ol[i] = v_fl[i]; v_os[i] = v_fs[i]
		elif fold >= 1.0:
			v_or[i] = v_pr[i]; v_ol[i] = v_pl[i]; v_os[i] = v_ps[i]
		else:
			v_or[i] = v_fr[i].lerp(v_pr[i], fold); v_ol[i] = v_fl[i].lerp(v_pl[i], fold); v_os[i] = v_fs[i].lerp(v_ps[i], fold)
	# asas: voo -> meio dobradas (fold_mid) -> pousada, para a mão da asa não passar na frente do peito no meio da dobra
	if fold > 0.0 and fold < 1.0 and _has("fold_mid"):
		_reset(v_tr, v_tl, v_ts)
		_sample("fold_mid", 0.0, v_tr, v_tl, v_ts, true)
		var k1 := fold * 2.0
		var k2 := (fold - 0.5) * 2.0
		for i in nb:
			if not (_asa[i] and v_tm[i]):
				continue
			if fold <= 0.5:
				v_or[i] = v_fr[i].lerp(v_tr[i], k1); v_ol[i] = v_fl[i].lerp(v_tl[i], k1); v_os[i] = v_fs[i].lerp(v_ts[i], k1)
			else:
				v_or[i] = v_tr[i].lerp(v_pr[i], k2); v_ol[i] = v_tl[i].lerp(v_pl[i], k2); v_os[i] = v_ts[i].lerp(v_ps[i], k2)
	# pernas
	var rn := "legs_push" if (bool(p.get("takeoff", false)) and _has("legs_push")) else "legs_reach"
	var has_r := _has(rn)
	if has_r:
		_reset(v_tr, v_tl, v_ts)
		_sample(rn, 0.0, v_tr, v_tl, v_ts)
	for i in nb:
		if not _leg[i]:
			continue
		var r0: Vector3; var r1: Vector3; var l0: Vector3; var l1: Vector3; var s0: Vector3; var s1: Vector3
		var k: float
		if lv <= 1.0:
			r0 = v_fr[i]; l0 = v_fl[i]; s0 = v_fs[i]
			r1 = v_tr[i] if has_r else v_fr[i]; l1 = v_tl[i] if has_r else v_fl[i]; s1 = v_ts[i] if has_r else v_fs[i]
			k = lv
		else:
			r0 = v_tr[i] if has_r else v_pr[i]; l0 = v_tl[i] if has_r else v_pl[i]; s0 = v_ts[i] if has_r else v_ps[i]
			r1 = v_pr[i]; l1 = v_pl[i]; s1 = v_ps[i]
			k = lv - 1.0
		v_or[i] = r0.lerp(r1, k); v_ol[i] = l0.lerp(l1, k); v_os[i] = s0.lerp(s1, k)
	# olhar
	var hy := rad_to_deg(float(p.get("head_yaw", 0.0)))
	if g_head:
		hy *= 1.0 - gw
	if hy != 0.0:
		v_or[neck1].y += hy * 0.15
		v_or[neck2].y += hy * 0.35
		v_or[head].y += hy * 0.5
	# cabeça nivelada na curva
	var bk2: float = float(p.get("bank", 0.0))
	if absf(bk2) > 0.001:
		var c := rad_to_deg(bk2) * 0.35 * (1.0 - fold)
		v_or[neck2].x += c
		v_or[head].x += c
	_apply()

func _mix(R: PackedVector3Array, Lc: PackedVector3Array, S: PackedVector3Array, R2: PackedVector3Array, L2: PackedVector3Array, S2: PackedVector3Array, w: float) -> void:
	for i in nb:
		R[i] = R[i].lerp(R2[i], w); Lc[i] = Lc[i].lerp(L2[i], w); S[i] = S[i].lerp(S2[i], w)

func _apply() -> void:
	for i in nb:
		var si := _b2s[i]
		if si < 0:
			continue
		var r := v_or[i] * (PI / 180.0)
		sk.set_bone_pose_rotation(si, Basis.from_euler(r).get_rotation_quaternion())
		sk.set_bone_pose_position(si, rest[i] + v_ol[i])
		sk.set_bone_pose_scale(si, v_os[i])

## ponta dos dedos do pé k (0 = esquerdo, 1 = direito) agora, no espaço do esqueleto (= do modelo)
func pe(k: int) -> Vector3:
	var bi := toes[k] if k < toes.size() else -1
	var si := _b2s[bi] if bi >= 0 else -1
	if si < 0:
		return Vector3.ZERO
	return sk.get_bone_global_pose(si) * _toe[k]
