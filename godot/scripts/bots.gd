## Bots de teste: saltam do avião junto com você (cada um na sua hora), caem de barriga, abrem o
## paraquedas e pousam espalhados perto do caminho do avião; depois andam e correm pelo mapa (sem física:
## seguem a altura do chão), com as mesmas animações. Longe da câmera não são desenhados (economiza).
## Levam tiro (dano maior na cabeça) e granada; quando morrem caem e deixam no chão algumas coisas
## (arma com munição, kit ou granada).
## Combate: depois de pousar cada um pega uma arma; procura inimigos por perto (você e os outros bots) e só
## atira se enxerga (raio no mapa); rajadas com recarga, som e traçante; a chance de acertar cai com a
## distância. Vão para a próxima zona e correm quando estão fora dela (fora da zona perdem vida).
## Perto da câmera seguram e apontam a arma com os braços (mesmo ajuste do jogador); longe atualizam menos.
class_name DZBots
extends Node3D

const DZChute = preload("res://scripts/chute.gd")
const DZSteps = preload("res://scripts/steps.gd")
const DZItems = preload("res://scripts/items.gd")
const HOLD = preload("res://scripts/hold.gd")
const DZModels = preload("res://scripts/models.gd")
const NAMES := ["Lobo", "Faísca", "Trovão", "Sombra", "Coruja", "Pantera", "Raio", "Tubarão", "Cobra", "Falcão", "Vulto", "Gavião",
	"Furacão", "Bala", "Fantasma", "Jaguar", "Escorpião", "Tigre", "Corvo", "Lince", "Brasa", "Neblina", "Ferro", "Cacique",
	"Pirata", "Ninja", "Mamba", "Urso", "Vespa", "Zangão", "Fera", "Caçador", "Atirador", "Sniper", "Guerreiro", "Viking"]
const ARMS := ["rifle", "rifle", "rifle", "smg", "smg", "shotgun", "pistol", "sniper"]
const NEAR := 120.0          # até essa distância da câmera: braços na arma e arma na mão (visíveis)
const CHUTE_COLORS := [[Color(0.16, 0.44, 0.82), Color(0.95, 0.95, 0.95)], [Color(0.85, 0.16, 0.14), Color(0.12, 0.12, 0.13)],
	[Color(0.2, 0.62, 0.3), Color(0.94, 0.92, 0.86)], [Color(0.95, 0.78, 0.2), Color(0.16, 0.16, 0.18)],
	[Color(0.55, 0.3, 0.75), Color(0.95, 0.95, 0.95)], [Color(0.91, 0.455, 0.176), Color(0.95, 0.95, 0.95)]]

var world: Node3D
var center := Vector2.ZERO
var list: Array = []
var drop                    # avião (partida começando nele)
var loot                    # itens do chão (o que o bot deixa ao morrer)
var kills := 0              # quantos o jogador derrubou
var alive := 0
var player                  # o jogador (alvo e quem conta abates)
var gun                     # armas do jogador (som e traçante dos tiros dos bots)
var zone                    # zona segura (zone.gd)
var dmg_by_player := 0.0    # dano que o jogador causou (fim de partida)
var on_player_kill: Callable    # (nome) o jogador derrubou alguém
var _frame := 0
var prof_us := 0.0          # tempo gasto pelos bots por quadro (média, microssegundos)

func _make(rng: RandomNumberGenerator) -> Dictionary:
	var b := DZChar.make()
	add_child(b)
	for mi in b.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).visibility_range_end = 160.0
	var ap: AnimationPlayer = b.get_node_or_null("DZAnim")
	var d := {"n": b, "ap": ap, "t": Vector2.ZERO, "wait": rng.randf_range(0, 3), "run": rng.randf() < 0.5, "anim": "",
		"st": "ground", "home": center, "vy": 0.0, "chute": null, "open_h": 160.0, "tj": 0.0, "land": Vector2.ZERO, "gy": 0.0,
		"hp": 100.0, "dead": false, "name": NAMES[rng.randi() % NAMES.size()] + str(rng.randi_range(1, 99)),
		"w": "", "arm_t": rng.randf_range(4.0, 22.0), "mag": 0, "cd": 0.0, "burst": 0, "rl": 0.0, "tgt": null, "scan": rng.randf(),
		"react": 0.0, "skill": rng.randf_range(0.55, 1.0), "acc": 0.0, "hold": null, "wm": null, "aim": Vector3.FORWARD,
		"strafe": 0.0, "angry": 0.0}
	alive += 1
	list.append(d)
	return d

## bots já no chão (teste sem avião)
func spawn(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for k in n:
		var d := _make(rng)
		var p := center + Vector2(rng.randf_range(-60, 60), rng.randf_range(-60, 60))
		(d.n as Node3D).position = Vector3(p.x, world.ground(p.x, p.y), p.y)

## bots dentro do avião: cada um salta numa hora sorteada e escolhe um lugar em terra perto do caminho
func spawn_in_plane(n: int, d) -> void:
	drop = d
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for k in n:
		var b := _make(rng)
		b.st = "plane"
		(b.n as Node3D).visible = false
		var tj := 0.0
		for tries in 20:
			tj = rng.randf_range(0.08, 0.85)
			var tt: float = tj * d.total
			var p: Vector3 = d.pos_at(tt)
			var side := Vector2(-d.dir.y, d.dir.x) * rng.randf_range(-520, 520)
			var fw: Vector2 = d.dir * rng.randf_range(20, 300)
			var land := Vector2(p.x, p.z) + side + fw
			if (DZSteps.code_at(land.x, land.y) & 15) != 12:
				b.tj = tt
				b.land = land
				break
		if b.land == Vector2.ZERO:
			b.tj = rng.randf_range(0.3, 0.6) * d.total
			var p2: Vector3 = d.pos_at(b.tj)
			b.land = Vector2(p2.x, p2.z)
		b.open_h = rng.randf_range(120.0, 220.0)
		b.home = b.land
		b.chute_col = CHUTE_COLORS[k % CHUTE_COLORS.size()]

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_tick(dt)
	prof_us = lerpf(prof_us, float(Time.get_ticks_usec() - t0), 0.05)

func _tick(dt: float) -> void:
	_frame += 1
	var cam := get_viewport().get_camera_3d()
	var cp: Vector3 = cam.global_position if cam else Vector3.ZERO
	for i in list.size():
		var b: Dictionary = list[i]
		if b.dead:
			continue
		var n0: Node3D = b.n
		var dc := n0.global_position.distance_to(cp)
		# longe da câmera: sem animação (não aparece) e pensa a cada 4 quadros
		if b.ap:
			(b.ap as AnimationPlayer).active = dc < 180.0 or b.st != "ground"
		if b.st == "ground" or b.st == "walk":
			b.acc = float(b.acc) + dt
			if dc > 220.0 and (_frame + i) % 4 != 0:
				continue
			var bdt: float = b.acc
			b.acc = 0.0
			_think(b, bdt, dc)
			continue
		match b.st:
			"plane":
				if drop == null or not is_instance_valid(drop):
					b.st = "ground"
					continue
				if drop.t >= b.tj:
					var n: Node3D = b.n
					n.visible = true
					n.position = drop.pos() - drop.forward() * 15.0 + Vector3(0, -4, 0)
					b.vy = -3.0
					b.st = "fall"
					b.gy = world.ground(b.land.x, b.land.y)
					_anim(b, "FreeFall")
			"fall":
				_fall(b, dt)
			"chute":
				_glide(b, dt)
			_:
				_walk(b, dt)

func _fall(b: Dictionary, dt: float) -> void:
	var n: Node3D = b.n
	var p := Vector2(n.position.x, n.position.z)
	var to: Vector2 = b.land - p
	var dist := to.length()
	var hs := minf(30.0, dist * 0.12) if dist > 1.0 else 0.0
	var v := to.normalized() * hs if dist > 1.0 else Vector2.ZERO
	b.vy = lerpf(b.vy, -(45.0 + 18.0 * clampf(hs / 30.0, 0.0, 1.0)), minf(1.0, dt * 1.6))
	n.position += Vector3(v.x, b.vy, v.y) * dt
	if dist > 2.0:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.y), minf(1.0, dt * 2.0))
	_anim(b, "FreeDive" if hs > 22.0 else "FreeFall")
	if n.position.y - b.gy < b.open_h:
		b.st = "chute"
		var c: Node3D = DZChute.new()
		c.scale = Vector3.ONE * 0.82
		add_child(c)
		c.colors(b.chute_col[0], b.chute_col[1])
		c.open(n.rotation.y)
		b.chute = c
		_anim(b, "ChuteHang")

func _glide(b: Dictionary, dt: float) -> void:
	var n: Node3D = b.n
	var p := Vector2(n.position.x, n.position.z)
	var to: Vector2 = b.land - p
	var dist := to.length()
	var v := to.normalized() * minf(10.0, dist * 0.4) if dist > 0.5 else Vector2.ZERO
	b.vy = lerpf(b.vy, -5.5, minf(1.0, dt * 2.6))
	n.position += Vector3(v.x, b.vy, v.y) * dt
	if v.length() > 0.5:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(v.x, v.y), minf(1.0, dt * 2.0))
	var side := clampf(angle_difference(n.rotation.y, atan2(to.x, to.y)) * 0.8, -1.0, 1.0) if dist > 2.0 else 0.0
	_anim(b, "ChuteL" if side < -0.5 else ("ChuteR" if side > 0.5 else "ChuteHang"))
	if b.chute:
		(b.chute as Node3D).call("update", dt, n.position + Vector3(0, 1.55, 0), n.rotation.y, side, 0.0)
	var gy: float = world.ground(n.position.x, n.position.z, n.position.y + 1.0)
	if n.position.y <= gy + 0.02:
		n.position.y = gy
		if b.chute:
			(b.chute as Node3D).call("collapse")
		b.st = "ground"
		b.wait = randf_range(0.5, 2.0)
		_anim(b, "Land")

func _walk(b: Dictionary, dt: float) -> void:
	var n: Node3D = b.n
	var p := Vector2(n.position.x, n.position.z)
	b.wait -= dt
	if b.wait > 0.0:
		if b.anim != "Land" or b.wait < 0.3:
			_anim(b, "Idle")
		if b.ap:
			(b.ap as AnimationPlayer).speed_scale = 1.0
		return
	var out: bool = zone != null and zone.outside(n.global_position)
	if p.distance_to(b.t as Vector2) < 1.5 or b.t == Vector2.ZERO or (out and not b.run):
		b.t = _next_spot(b, p)
		b.run = randf() < 0.6 or out
		b.wait = 0.0 if out else randf_range(0.0, 2.0)
		return
	var tgt: Vector2 = b.t
	var d: Vector2 = (tgt - p).normalized()
	var sp: float = 5.5 if b.run else 1.6
	p += d * sp * dt
	n.position = Vector3(p.x, world.ground(p.x, p.y, n.position.y + 2.0), p.y)
	n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.y), minf(1.0, dt * 8.0))
	_anim(b, "Run" if b.run else "Walk")
	if b.ap:
		(b.ap as AnimationPlayer).speed_scale = sp / (6.2 if b.run else 1.6)   # ritmo dos passos = velocidade

## no chão: zona, arma, procurar inimigo, lutar ou andar
func _think(b: Dictionary, dt: float, dc: float) -> void:
	var n: Node3D = b.n
	# zona: fora dela perde vida
	if zone and zone.outside(n.global_position):
		b.hp = float(b.hp) - zone.dps() * dt
		if b.hp <= 0.0:
			_die(b, null)
			return
	if b.w == "":
		b.arm_t = float(b.arm_t) - dt
		if b.arm_t <= 0.0:
			var L: Array = DZItems.weapons_of(ARMS[randi() % ARMS.size()])
			b.w = L[randi() % L.size()]
			b.mag = int(DZItems.WEAPONS[b.w].mag)
	b.angry = maxf(0.0, float(b.angry) - dt)
	b.scan = float(b.scan) - dt
	if b.scan <= 0.0 and b.w != "":
		b.scan = randf_range(0.45, 0.75)
		var t0 = b.tgt
		b.tgt = _find_target(b)
		if b.tgt != null and not _same(b.tgt, t0):
			b.react = randf_range(0.5, 1.1) / float(b.skill)
	if b.tgt != null and (b.w == "" or not _target_ok(b.tgt)):
		b.tgt = null
	if b.tgt != null:
		_fight(b, dt)
	else:
		_walk(b, dt)
		b.aim = Vector3(sin(n.rotation.y), -0.55, cos(n.rotation.y)).normalized()
	_hold(b, dt, dc, b.tgt != null)

func _same(a, c) -> bool:
	if a == null or c == null:
		return false
	if a is String or c is String:
		return a is String and c is String
	return a == c

func _target_ok(t) -> bool:
	if t is String:
		return player != null and not player.dead and player.air == DZPlayer.Air.NONE
	return not t.dead and (t.st == "ground" or t.st == "walk")

func _tpos(t) -> Vector3:
	if t is String:
		return player.global_position + Vector3(0, [1.25, 0.85, 0.3][player.stance], 0)
	return (t.n as Node3D).global_position + Vector3(0, 1.25, 0)

## inimigo mais perto que dá para ver (raio no mapa sem parede no meio)
func _find_target(b: Dictionary):
	var n: Node3D = b.n
	var p := n.global_position
	var W: Dictionary = DZItems.WEAPONS[b.w]
	var reach: float = minf(float(W.range), 70.0) * (1.4 if b.angry > 0.0 else 1.0)
	var best = null
	var bd := reach
	if player and not player.dead and player.air == DZPlayer.Air.NONE:
		var d0 := p.distance_to(player.global_position)
		if d0 < bd:
			bd = d0
			best = "P"
	for o in list:
		if o == b or o.dead or not (o.st == "ground" or o.st == "walk"):
			continue
		var q: Vector3 = (o.n as Node3D).global_position
		if absf(q.x - p.x) > bd or absf(q.z - p.z) > bd:
			continue
		var d := p.distance_to(q)
		if d < bd:
			bd = d
			best = o
	if best == null:
		return null
	if not _sees(p + Vector3(0, 1.5, 0), _tpos(best)):
		return null
	return best

func _sees(a: Vector3, c: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, c)
	if player:
		q.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## luta: vira para o alvo, anda um pouco de lado, atira em rajadas e recarrega
func _fight(b: Dictionary, dt: float) -> void:
	var n: Node3D = b.n
	var W: Dictionary = DZItems.WEAPONS[b.w]
	var me := n.global_position
	var tp := _tpos(b.tgt)
	var to := tp - (me + Vector3(0, 1.4, 0))
	var dist := to.length()
	if dist < 0.2:
		return
	b.aim = to.normalized()
	n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), minf(1.0, dt * 9.0))
	# longe demais para a arma: chega mais perto; perto: anda de lado
	var mv := Vector3.ZERO
	var anim := "Idle"
	if dist > float(W.range) * 0.8:
		mv = Vector3(to.x, 0, to.z).normalized() * 1.1
		anim = "AimWalkF"
	else:
		b.strafe = float(b.strafe) - dt
		if absf(float(b.strafe)) < 0.05 or float(b.strafe) < -2.0:
			b.strafe = randf_range(0.8, 2.0) * (1.0 if randf() < 0.5 else -1.0)
		if absf(float(b.strafe)) > 0.4:
			var side := Vector3(to.z, 0, -to.x).normalized() * signf(float(b.strafe))
			mv = side * 0.95
			var lm := Vector3(cos(n.rotation.y), 0, -sin(n.rotation.y))
			anim = "AimWalkL" if side.dot(lm) > 0.0 else "AimWalkR"
	if mv != Vector3.ZERO:
		var p := Vector2(me.x, me.z) + Vector2(mv.x, mv.z) * dt
		n.position = Vector3(p.x, world.ground(p.x, p.y, me.y + 2.0), p.y)
	_anim(b, anim)
	# arma
	if b.rl > 0.0:
		b.rl = float(b.rl) - dt
		if b.rl <= 0.0:
			b.mag = int(W.mag)
		return
	b.react = float(b.react) - dt
	b.cd = float(b.cd) - dt
	if b.react > 0.0 or b.cd > 0.0:
		return
	if b.burst <= 0:
		b.burst = randi_range(2, 5) if W.auto else 1
	_shoot(b, W, tp, dist)
	b.mag = int(b.mag) - 1
	b.burst = int(b.burst) - 1
	b.cd = float(W.rate) * randf_range(1.15, 1.6)
	if b.burst <= 0:
		b.cd = randf_range(0.45, 1.2) + (0.6 if W.kind == "sniper" else 0.0)
	if b.mag <= 0:
		b.rl = float(W.reload) * 1.2
		b.burst = 0

func _shoot(b: Dictionary, W: Dictionary, tp: Vector3, dist: float) -> void:
	var n: Node3D = b.n
	var mz: Vector3 = n.global_position + Vector3(0, 1.45, 0) + (b.aim as Vector3) * 0.75
	var wm = b.wm
	if wm != null and (wm as Node3D).visible:
		mz = (wm as Node3D).global_transform * Vector3(0, 0.03, -0.55)
	# chance de acertar: melhor perto, pior longe e com escopeta de longe
	var p: float = clampf(1.05 - dist / float(W.range), 0.05, 0.85) * float(b.skill)
	if b.tgt is String:
		p *= 0.33                              # contra o jogador erram mais (dá tempo de reagir)
		if player.stance == DZPlayer.Stance.PRONE:
			p *= 0.6
		elif player.stance == DZPlayer.Stance.CROUCH:
			p *= 0.8
	else:
		p *= 0.55                              # bot contra bot: lutas mais longas (não acaba tudo no começo)
	if W.kind == "shotgun" and dist > 18.0:
		p *= 0.3
	var hit := randf() < p
	var end := tp
	if not hit:
		end = tp + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.9), randf_range(-1, 1)).normalized() * randf_range(0.7, 2.5)
		end = mz + (end - mz).normalized() * (dist + 30.0)
	# som e traçante só perto de quem está jogando
	if gun and player:
		var dp := mz.distance_to(player.global_position)
		if dp < 420.0:
			gun.remote_shot_sound(mz, b.w)
			if dp < 220.0 and randf() < 0.6:
				gun._tracer(mz, end)
	if not hit:
		return
	var head := randf() < 0.14
	var dmg: float = float(W.dmg) * (1.8 if head else 1.0)
	if W.kind == "shotgun":
		dmg *= 2.2
	if b.tgt is String:
		player.set("killer", String(b.name) + "|" + String(b.w))
		player.hurt(dmg * 0.85, head)
	else:
		var t: Dictionary = b.tgt
		t.angry = 6.0
		if t.tgt == null and t.w != "":
			t.tgt = b
			t.react = randf_range(0.3, 0.8)
		damage(t, dmg, head, b)

## braços na arma e arma na mão (só perto da câmera)
func _hold(b: Dictionary, dt: float, dc: float, aiming: bool) -> void:
	var show: bool = dc < NEAR and b.w != ""
	var wm = b.wm
	if not show:
		if wm != null:
			(wm as Node3D).visible = false
		if b.hold != null:
			(b.hold as Node).set("amount", 0.0)
		return
	var n: Node3D = b.n
	var sk: Skeleton3D = DZAnim.find_skeleton(n)
	if sk == null:
		return
	if b.hold == null:
		var h = HOLD.new()
		sk.add_child(h)
		b.hold = h
	if wm == null or String((wm as Node).get_meta("id", "")) != String(b.w):
		if wm == null:
			wm = Node3D.new()
			add_child(wm)
			var mi := MeshInstance3D.new()
			mi.name = "M"
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(wm as Node3D).add_child(mi)
			b.wm = wm
		var W0: Dictionary = DZItems.WEAPONS[b.w]
		var mi2: MeshInstance3D = (wm as Node).get_node("M")
		mi2.mesh = DZModels.weapon(b.w)
		mi2.position = -_pt(W0.G)
		(wm as Node).set_meta("id", b.w)
	(wm as Node3D).visible = true
	var W: Dictionary = DZItems.WEAPONS[b.w]
	var sh := _bw(sk, "RightArm")
	var shl := _bw(sk, "LeftArm")
	var up := Vector3.UP
	var fwd := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
	var low := (fwd * cos(0.65) - up * sin(0.65)).normalized()
	var av: Vector3 = b.aim
	if av.length() < 0.01 or not av.is_finite():
		av = low
	var dir: Vector3 = low.slerp(av.normalized(), 1.0 if aiming else 0.0).normalized()
	if not dir.is_finite() or absf(dir.y) > 0.98:
		dir = low
	var right := dir.cross(up).normalized()
	var wup := right.cross(dir).normalized()
	var Bm := Basis(right, wup, -dir)
	var G := _pt(W.G)
	var stock: float = clampf(DZModels.weapon(b.w).get_aabb().end.z - G.z, 0.12, 0.45)
	var grip: Vector3
	if W.kind == "pistol":
		grip = (sh + shl) * 0.5 + dir * 0.44 - wup * 0.06 + right * 0.02
	else:
		grip = sh - right * 0.06 - wup * 0.04 + dir * stock - up * (0.0 if aiming else 0.1)
	(wm as Node3D).global_transform = Transform3D(Bm, grip)
	var h = b.hold
	h.rh = (wm as Node3D).global_transform * Vector3(0.022, 0.032, 0.07)
	h.rdir = Bm * Vector3(-0.15, -0.45, -0.88).normalized()
	h.racross = Bm * Vector3(0.0, -0.95, 0.3).normalized()
	h.rpole = right * 0.7 - up
	if W.F != null:
		h.lh = (wm as Node3D).global_transform * (_pt(W.F) - G + Vector3(-0.025, -0.05, 0.045))
		h.ldir = Bm * Vector3(0.55, 0.55, -0.6).normalized()
		h.lacross = Bm * Vector3(0.0, 0.0, 1.0)
	else:
		h.lh = (wm as Node3D).global_transform * Vector3(-0.05, -0.015, 0.06)
		h.ldir = Bm * Vector3(0.45, -0.6, -0.65).normalized()
		h.lacross = Bm * Vector3(0.0, -0.9, 0.4).normalized()
	h.lpole = -right * 0.5 - up
	h.right_on = true
	h.left_on = true
	h.pitch = asin(clampf(dir.y, -1.0, 1.0)) if aiming else 0.0
	h.side = right
	h.amount = move_toward(float(h.amount), 1.0, dt * 6.0)

static func _pt(v) -> Vector3:
	if v == null:
		return Vector3.ZERO
	return Vector3(0, float(v[1]) / 100.0, -float(v[0]) / 100.0)

func _bw(sk: Skeleton3D, nm: String) -> Vector3:
	var i := sk.find_bone(nm)
	return sk.global_transform * sk.get_bone_global_pose(i).origin if i >= 0 else sk.global_position + Vector3(0, 1.4, 0)

## para onde ir: perto de onde pousou no começo; quando a zona vai fechar, um lugar dentro da próxima zona
func _next_spot(b: Dictionary, p: Vector2) -> Vector2:
	# reta final: vai atrás do inimigo mais perto (a partida não fica parada)
	if b.w != "" and zone and (zone.phase >= 3 or alive <= 6):
		var e := _nearest_enemy(b, p)
		if e != Vector2.INF:
			return p + (e - p).limit_length(60.0)
	var tgt := (b.home as Vector2) + Vector2(randf_range(-80, 80), randf_range(-80, 80))
	if zone and zone.t > zone.START - 40.0:
		var c: Vector2 = zone.next_center()
		var r: float = zone.next_radius()
		if p.distance_to(c) > r * 0.75:
			var a := randf() * TAU
			tgt = c + Vector2(cos(a), sin(a)) * r * sqrt(randf()) * 0.6
			# não precisa atravessar tudo de uma vez: vai em etapas de até 250 m
			if tgt.distance_to(p) > 250.0:
				tgt = p + (tgt - p).normalized() * 250.0
		else:
			tgt = p + Vector2(randf_range(-60, 60), randf_range(-60, 60))
			if tgt.distance_to(c) > r * 0.75:
				tgt = c + (tgt - c).normalized() * r * 0.6
	for tries in 6:
		if (DZSteps.code_at(tgt.x, tgt.y) & 15) != 12:
			break
		tgt = p + (tgt - p) * 0.5
	return tgt

func _nearest_enemy(b: Dictionary, p: Vector2) -> Vector2:
	var best := Vector2.INF
	var bd := 1e9
	if player and not player.dead and player.air == DZPlayer.Air.NONE:
		best = Vector2(player.global_position.x, player.global_position.z)
		bd = p.distance_to(best)
	for o in list:
		if o == b or o.dead or o.st != "ground":
			continue
		var q := Vector2((o.n as Node3D).global_position.x, (o.n as Node3D).global_position.z)
		var d := p.distance_to(q)
		if d < bd:
			bd = d
			best = q
	return best

## tiro: o raio (origem o, direção d) acerta algum bot antes de "maxd"? (corpo = cápsula, cabeça no alto)
func ray_hit(o: Vector3, d: Vector3, maxd: float) -> Dictionary:
	var best := {}
	var bd := maxd
	for b in list:
		if b.dead or b.st == "plane":
			continue
		var base: Vector3 = (b.n as Node3D).global_position
		if absf(base.x - o.x) > maxd + 2.0 or absf(base.z - o.z) > maxd + 2.0:
			continue
		var t := _ray_capsule(o, d, base + Vector3(0, 0.25, 0), base + Vector3(0, 1.58, 0), 0.3)
		if t >= 0.0 and t < bd:
			bd = t
			var p := o + d * t
			best = {"bot": b, "point": p, "head": p.y > base.y + 1.47}
	return best

static func _ray_capsule(ro: Vector3, rd: Vector3, pa: Vector3, pb: Vector3, r: float) -> float:
	var ba := pb - pa
	var oa := ro - pa
	var baba := ba.dot(ba)
	var bard := ba.dot(rd)
	var baoa := ba.dot(oa)
	var rdoa := rd.dot(oa)
	var oaoa := oa.dot(oa)
	var a := baba - bard * bard
	var b := baba * rdoa - baoa * bard
	var c := baba * oaoa - baoa * baoa - r * r * baba
	var h := b * b - a * c
	if h >= 0.0 and absf(a) > 1e-6:
		var t := (-b - sqrt(h)) / a
		var y := baoa + t * bard
		if y > 0.0 and y < baba:
			return t
		var oc := oa if y <= 0.0 else ro - pb
		b = rd.dot(oc)
		c = oc.dot(oc) - r * r
		h = b * b - c
		if h > 0.0:
			return -b - sqrt(h)
	return -1.0

## dano no bot: 1 = acertou, 2 = derrubou
## by = "player" (tiro/granada do jogador), outro bot, ou null (zona)
func damage(b: Dictionary, amount: float, head: bool, by = "player") -> int:
	if b.dead:
		return 0
	if by is String:
		dmg_by_player += minf(amount, maxf(float(b.hp), 0.0))
		b.angry = 8.0                      # leva tiro do jogador: vai atrás dele
		if b.w != "" and player and not player.dead:
			b.tgt = "P"
			b.react = maxf(float(b.react), randf_range(0.35, 0.8))
	b.hp = float(b.hp) - amount
	if b.hp <= 0.0:
		_die(b, by)
		return 2
	b.wait = maxf(float(b.wait), 0.5)      # para e procura de onde veio o tiro
	return 1

func _die(b: Dictionary, by = "player") -> void:
	b.dead = true
	alive -= 1
	if by is String:
		kills += 1
		if on_player_kill.is_valid():
			on_player_kill.call(String(b.name))
	if b.hold != null:
		(b.hold as Node).set("amount", 0.0)
	if b.wm != null:
		(b.wm as Node3D).visible = false
	if b.ap:
		(b.ap as AnimationPlayer).active = true
	if b.chute:
		(b.chute as Node3D).call("collapse")
	var n: Node3D = b.n
	if b.st != "ground":
		n.position.y = world.ground(n.position.x, n.position.z, n.position.y + 1.0)
	b.anim = ""
	_anim(b, "Death")
	# deixa coisas no chão (arma com munição, kit, granada)
	if loot:
		var p := n.global_position
		var kinds := ["rifle", "smg", "shotgun", "pistol", "sniper"]
		var L: Array = DZItems.weapons_of(kinds[randi() % kinds.size()])
		var w: String = String(b.w) if b.w != "" else L[randi() % L.size()]
		var cal: String = DZItems.WEAPONS[w].cal
		loot.add(w, 1, p + Vector3(0.6, 0.02, 0.2), randf() * TAU, {"mag": int(DZItems.WEAPONS[w].mag)})
		loot.add("ammo:" + cal, int(DZItems.CAL[cal].box), p + Vector3(-0.5, 0.02, 0.4), randf() * TAU)
		var extra := ["bandagem", "socorros", "granada", "energetico", "colete1", "capacete1"]
		var e: String = extra[randi() % extra.size()]
		loot.add(e, 3 if e == "bandagem" else 1, p + Vector3(0.1, 0.02, -0.6), randf() * TAU)

func _anim(b: Dictionary, a: String) -> void:
	if b.anim == a or b.ap == null:
		return
	b.anim = a
	if (b.ap as AnimationPlayer).has_animation(a):
		(b.ap as AnimationPlayer).speed_scale = 1.0
		(b.ap as AnimationPlayer).play(a, 0.3)
