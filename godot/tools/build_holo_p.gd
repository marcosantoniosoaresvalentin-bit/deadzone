## Monta a mira 1x COMPACTA da pistola: é a mesma "holo" do catálogo (items.gd), mas no tamanho do ferrolho.
## Desenho próprio, feito só com código, com o kit de tools/dz_kit.gd e os mesmos shaders da holográfica (corpo
## m110dz, vidro holo_vidro, retículo holo_reticulo). Base baixa de alumínio anodizado preto com o pé (sela) que entra
## no ferrolho, emissor atrás, tampa da pilha serrilhada em cima, dois parafusos, um botão de borracha de cada lado e
## o aro da lente na frente, com a lente inclinada. O retículo é só o ponto: o anel da holográfica (1,66 grau) não cabe
## na janela pequena vista com o braço esticado, então "anel" vai para longe (sem anel e sem o brilho dele nos cantos).
##   godot --headless --path . -s res://tools/build_holo_p.gd [-- --no-ao] [--out=caminho.res]
## Saída: assets/items/holodz_p.res. Metas (m, acima da origem): "eye_y" = centro da janela, "top" = topo do aro;
## "ret_z" = z da placa do retículo (para o teste).
## Desenho em cm: x para a frente (0 = traseira da base), y para cima (0 = apoio no ferrolho), s para a direita.
## Modelo: metros, frente para -Z, origem no meio do comprimento, 4 mm ACIMA do apoio: gun.gd sobe toda mira 4 mm
## (R - G + 0,004), então o apoio fica exatamente no "R" da pistola (topo do ferrolho).
extends "res://tools/dz_kit.gd"

const OUT := "res://assets/items/holodz_p.res"
const SH_VIDRO := "res://assets/items/holo_vidro.gdshader"
const SH_RETICULO := "res://assets/items/holo_reticulo.gdshader"

const L := 3.9            # comprimento (cabe entre a alça e a janela de ejeção nas 4 pistolas; na CZ 75 o vão é 3,95)
const OXC := L * 0.5      # origem: meio do comprimento
const OYC := 0.4          # origem 4 mm acima do apoio
const BW := 1.25          # meia largura (2,5 cm, a largura do ferrolho da Makarov; M9 2,84, P320 2,96, CZ 75 2,4)
const BY1 := 0.85         # topo da base
const BEV := 0.18         # quinas da base arredondadas (no ferrolho redondo da Makarov o vão do lado fica pequeno)
const FW := 0.72          # pé (sela) que entra no ferrolho: meia largura
const FY0 := -0.6         # e fundo
const HX0 := 2.85         # aro da lente: traseira e frente
const HX1 := 3.9
const HY0 := 0.6          # fundo do aro (entra na base)
const HY1 := 2.8          # topo do aro
const CH_Y0 := 2.3        # traseira do topo chanfrada: começa nessa altura e anda CH_X para a frente até o topo
const CH_X := 0.35
const IW := 1.0           # janela: meia largura
const IY0 := 0.95         # fundo e topo
const IY1 := 2.45
const WY := (IY0 + IY1) * 0.5   # centro da janela (altura do olho acima do apoio)
const GL_X := 3.45        # lente (inclinada, topo para a frente)
const GL_TILT := 8.0
const RET_X := 3.2        # placa do retículo (atrás da lente)
const PONTO := 0.0042     # raio do ponto (tangente do ângulo: ~0,24 grau; na holográfica 0,0031)

var out_path := OUT

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--no-ao":
			no_ao = true
		if a.begins_with("--out="):
			out_path = a.substr(6)
	_run()

## base: perfil de lado com a traseira chanfrada; quinas arredondadas
func base() -> Part:
	# (o raio dos cantos do perfil tem que ser >= BEV, senão a borda arredondada cruza o perfil e a tampa não fecha)
	var prof := fillet(_pv([Vector2(0.0, 0.0), Vector2(L, 0.0), Vector2(L, BY1), Vector2(0.45, BY1), Vector2(0.0, BY1 - 0.3)]), 0.25, 3)
	return prism(prof, -BW, BW, BEV, BLK, 2, SIDE)

## pé: entra no ferrolho (no redondo da Makarov fica embaixo do meio da base; nos chatos some dentro dele)
func foot() -> Part:
	return prism(rrect(0.4, FY0, L - 0.4, 0.05, 0.12, 2), -FW, FW, 0.08, BLK, 1, SIDE)

## aro da lente: tubo em volta da janela, bordas chanfradas (ali o anodizado gasta); por dentro preto fosco
func hoop() -> Part:
	var xs := [HX0, HX0 + 0.12, HX1 - 0.12, HX1]
	var outer := []
	var inner := []
	for i in xs.size():
		var edge := i == 0 or i == xs.size() - 1
		var co := 0.08 if edge else 0.0
		var ci := 0.07 if edge else 0.0
		outer.append(rr4(-BW + co, HY0, BW - co, HY1 - co, 0.15, 0.55 - co * 0.5, 4))
		inner.append(rr4(-IW - ci, IY0 - ci, IW + ci, IY1 + ci, 0.28 + ci, 0.28 + ci, 4))
	var p := tube(outer, inner, xs, BLK, [true, false, true], MAGS)
	# traseira do topo chanfrada (de lado não fica uma torre de face reta): o contorno de fora dos dois anéis de trás
	# anda para a frente em cima, acima dos cantos da janela; o de dentro fica parado (janela, lente e retículo iguais)
	var dentro := {}
	for i in 2:
		for q in (inner[i] as PackedVector2Array):
			dentro[Vector3(float(xs[i]), q.y, q.x).snapped(Vector3.ONE * 0.0001)] = true
	var vv := p.v
	for k in vv.size():
		var q: Vector3 = vv[k]
		if q.x < HX0 + 0.13 and q.y > CH_Y0 and not dentro.has(q.snapped(Vector3.ONE * 0.0001)):
			q.x += CH_X * clampf((q.y - CH_Y0) / (HY1 - CH_Y0), 0.0, 1.0)
			vv[k] = q
	p.v = vv
	return p

## emissor atrás, em cima da base: caixinha com a lente escura virada para a frente
func emitter() -> Part:
	var p := Part.new()
	p.add(prism(rrect(0.3, BY1 - 0.05, 1.0, BY1 + 0.34, 0.1, 2), -0.45, 0.45, 0.06, BLK, 1, SIDE))
	p.add(prism(rrect(-0.2, BY1 + 0.08, 0.2, BY1 + 0.26, 0.05, 1), 0.99, 1.02, 0.0, DARK, 1, FRONT))
	return p

## tampa da pilha em cima (serrilhada, com a fenda da moeda), parafusos da base e um botão de borracha de cada lado
func details() -> Part:
	var p := Part.new()
	p.add(prism(gear(2.05, 0.0, 0.46, 20, 0.035), BY1 - 0.02, BY1 + 0.09, 0.0, BLK, 1, TOP))
	p.add(prism(rrect(1.78, -0.035, 2.32, 0.035, 0.02, 1), BY1 + 0.085, BY1 + 0.1, 0.0, DARK, 1, TOP))
	for sd in [-1.0, 1.0]:
		p.add(screw(Vector3(1.25, BY1 - 0.02, sd * 0.85), Vector3(1.25, BY1 + 0.05, sd * 0.85), 0.15, STEEL, 10))
		var s0: float = sd * (BW - 0.02)
		var s1: float = sd * (BW + 0.07)
		p.add(prism(rrect(1.75, 0.28, 2.5, 0.6, 0.12, 2), minf(s0, s1), maxf(s0, s1), 0.03, RUBBER, 1, SIDE))
	return p

# ---------------- lente e retículo (superfícies próprias) ----------------
## lente: placa no x = GL_X cobrindo a janela (entra nas paredes do aro), topo inclinado para a frente
func glass_pane(st: SurfaceTool) -> void:
	var hy := (IY1 - IY0) * 0.5 + 0.08
	var hs := IW + 0.08
	var th := 0.1
	var T := Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(-GL_TILT)), Vector3(GL_X, WY, 0))
	var c := []
	for dx in [-th * 0.5, th * 0.5]:
		for dy in [-hy, hy]:
			for ds in [-hs, hs]:
				c.append(model(T * Vector3(dx, dy, ds)))
	var ctr := model(Vector3(GL_X, WY, 0))
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		var q := [c[f[0]], c[f[1]], c[f[2]], c[f[3]]]
		var n: Vector3 = ((q[1] as Vector3) - (q[0] as Vector3)).cross((q[2] as Vector3) - (q[0] as Vector3)).normalized()
		var mid: Vector3 = ((q[0] as Vector3) + (q[2] as Vector3)) * 0.5
		if n.dot(mid - ctr) < 0.0:
			n = -n
			q.reverse()
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n)
			st.add_vertex(q[k])

## placa do retículo: na janela, atrás da lente (o shader desenha o ponto no infinito)
func reticle_quad(st: SurfaceTool) -> void:
	var h := (IY1 - IY0) * 0.5 + 0.03
	var w := IW + 0.03
	var a := model(Vector3(RET_X, WY - h, -w))
	var b := model(Vector3(RET_X, WY - h, w))
	var c := model(Vector3(RET_X, WY + h, w))
	var d := model(Vector3(RET_X, WY + h, -w))
	for v in [a, c, b, a, d, c]:
		st.set_normal(Vector3(0, 0, 1))
		st.add_vertex(v)

func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	ox = OXC
	oy = OYC
	var p := Part.new()
	p.add(base())
	p.add(foot())
	p.add(hoop())
	p.add(emitter())
	p.add(details())
	var am: ArrayMesh = await finish(p, material(), 64.0, 0.15)
	var sg := SurfaceTool.new()
	sg.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass_pane(sg)
	sg.commit(am)
	var gm := ShaderMaterial.new()
	gm.shader = load(SH_VIDRO)
	am.surface_set_material(am.get_surface_count() - 1, gm)
	var sr := SurfaceTool.new()
	sr.begin(Mesh.PRIMITIVE_TRIANGLES)
	reticle_quad(sr)
	sr.commit(am)
	var rm := ShaderMaterial.new()
	rm.shader = load(SH_RETICULO)
	rm.render_priority = 1
	rm.set_shader_parameter("anel", 1.0)      # sem o anel (ficaria fora da janela): só o ponto
	rm.set_shader_parameter("ponto", PONTO)
	am.surface_set_material(am.get_surface_count() - 1, rm)
	am.set_meta("eye_y", (WY - OYC) / 100.0)
	am.set_meta("top", (HY1 - OYC) / 100.0)
	am.set_meta("ret_z", -(RET_X - OXC) / 100.0)
	ResourceSaver.save(am, out_path, ResourceSaver.FLAG_COMPRESS)
	print("HOLO PISTOLA pronta: ", am.get_aabb(), " superfícies ", am.get_surface_count(), " em ", Time.get_ticks_msec() - t0, " ms")
	quit()
