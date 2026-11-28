/* Deadzone · game/training-rush.js
 * TREINAMENTO DO MODO RUSH (dois lugares, cada um numa ilha própria):
 *  1) SALA DE TREINO (onde você entra): galpão fechado com
 *     - ARSENAL (lojinha grátis): chegue perto do balcão e toque em "ARSENAL" para escolher fuzil, escopeta, pistola,
 *       sniper e itens (vem com munição);
 *     - BONECOS de treino parados atrás da faixa (para treinar a capa) e um boneco correndo de um lado para o outro
 *       atrás de uma barreira (só dá para atirar de longe);
 *     - PORTA "VILA DE TREINO": entre nela para carregar e ir para a Vila.
 *  2) VILA DE TREINO: cidadezinha murada (muro de 10 m + parede invisível), galpão, casa de 2 andares com escada,
 *     containers e coberturas. É ONLINE: todo mundo que estiver no treinamento se encontra aqui e troca tiro
 *     (game/training-online.js). Morreu, volta em 3 s. Tem uma porta para voltar à Sala de Treino.
 * Bonecos derrubados levantam sozinhos. Botão Sair volta ao lobby.
 * No modo Realista o treinamento continua sendo o Campo de Treino (game/training.js).
 */
(function () {
  const V = ARENAS.rtrain, HB = ARENAS.rhub, K = window.DZAB; if (!V || !HB || !K) return;
  const H0 = V.h;
  const lin_ = c => new T.Color(c).convertSRGBToLinear();
  const Mt = (c, r, m) => new T.MeshStandardMaterial({ color: lin_(c), roughness: r == null ? .85 : r, metalness: m || 0 });
  const noShadow = m => { m.castShadow = false; return m; };

  // ======================================================================
  // VILA DE TREINO
  // ======================================================================
  const X = V.x, Z = V.z;
  K.pad(V, H0);
  const MASF = Mt(0x3c3f43, .95), MFX = Mt(0xe9e4d6, .7);
  const road = (x0, z0, x1, z1) => { const g = new T.PlaneGeometry(x1 - x0, z1 - z0); g.rotateX(-Math.PI / 2); const m = new T.Mesh(g, MASF); m.position.set((x0 + x1) / 2, H0 + .045, (z0 + z1) / 2); m.receiveShadow = true; sc.add(m); };
  road(X - 4, Z - 50, X + 4, Z + 50); road(X - 50, Z + 8, X + 50, Z + 15);
  for (let z = -46; z < 48; z += 6) { if (z > 4 && z < 18) continue; const g = new T.PlaneGeometry(.25, 2.6); g.rotateX(-Math.PI / 2); const m = new T.Mesh(g, MFX); m.position.set(X, H0 + .05, Z + z); sc.add(m); }
  const WH = 10, MWT = Mt(0xa9a294, .92), MCAP = Mt(0x6d6a62, .8), MSTR = Mt(0xe0b020, .6);
  function bigWall(A, cx, cz, hw, hd) { // muro alto + parede invisível
    for (const [x0, z0, x1, z1] of [[-hw, -hd, hw, -hd], [-hw, hd, hw, hd], [-hw, -hd, -hw, hd], [hw, -hd, hw, hd]]) {
      K.wall(cx + x0, cz + z0, cx + x1, cz + z1, H0, WH, MWT);
      const ax = z0 === z1; K.bx(MCAP, cx + Math.min(x0, x1) - (ax ? 0 : .45), H0 + WH, cz + Math.min(z0, z1) - (ax ? .45 : 0), cx + Math.max(x0, x1) + (ax ? 0 : .45), H0 + WH + .4, cz + Math.max(z0, z1) + (ax ? .45 : 0));
      const L = ax ? hw : hd; for (let k = -L; k <= L; k += 10) { const px = ax ? cx + k : cx + x0, pz = ax ? cz + z0 : cz + k; K.bx(MCAP, px - .55, H0, pz - .55, px + .55, H0 + WH + .2, pz + .55); }
      addBox({ x0: cx + Math.min(x0, x1) - .4, x1: cx + Math.max(x0, x1) + .4, z0: cz + Math.min(z0, z1) - .4, z1: cz + Math.max(z0, z1) + .4, yb: H0 - 1, yt: H0 + 200, w: 1 });
      K.bx(MSTR, cx + Math.min(x0, x1) + (ax ? 0 : (x0 < 0 ? .31 : -.36)), H0, cz + Math.min(z0, z1) + (ax ? (z0 < 0 ? .31 : -.36) : 0), cx + Math.max(x0, x1) + (ax ? 0 : (x0 < 0 ? .36 : -.31)), H0 + .5, cz + Math.max(z0, z1) + (ax ? (z0 < 0 ? .36 : -.31) : 0));
    }
  }
  bigWall(V, X, Z, 50, 50);
  // galpão grande, casas, containers, coberturas
  K.warehouse(X + 28, Z + 30, 30, 22, H0, 8, true);
  const MH = [Mt(0xd8cbb0), Mt(0xb7c4c9), Mt(0xc9a98c), Mt(0xa7b39a)], MWIN = Mt(0x26323b, .3, .2), MRF = Mt(0x7a4032, .8);
  function house(x, z, w, d, h, mi) {
    const x0 = X + x - w / 2, x1 = X + x + w / 2, z0 = Z + z - d / 2, z1 = Z + z + d / 2;
    K.bx(MH[mi % MH.length], x0, H0, z0, x1, H0 + h, z1, 3); K.col(x0, z0, x1, z1, H0 - 1, H0 + h);
    K.bx(MRF, x0 - .3, H0 + h, z0 - .3, x1 + .3, H0 + h + .3, z1 + .3);
    const fl = Math.max(1, Math.round(h / 3.2));
    for (let f = 0; f < fl; f++) { const y = H0 + 1.1 + f * 3.2;
      for (let k = 1; k < Math.round(w / 3); k++) { const wx = x0 + k * w / Math.round(w / 3); for (const zz of [z0 - .04, z1 - .02]) K.bx(MWIN, wx - .55, y, zz, wx + .55, y + 1.2, zz + .06); }
      for (let k = 1; k < Math.round(d / 3); k++) { const wz = z0 + k * d / Math.round(d / 3); for (const xx of [x0 - .04, x1 - .02]) K.bx(MWIN, xx, y, wz - .55, xx + .06, y + 1.2, wz + .55); } }
  }
  house(-36, 42, 10, 8, 9.6, 1); house(-18, 38, 9, 9, 3.6, 2);
  house(-20, -24, 8, 7, 3.6, 0); house(34, -22, 12, 8, 6.4, 1); house(38, -40, 8, 8, 3.6, 2);

  // ---------- CASA DE 2 ANDARES (dá para entrar e subir) ----------
  const FH = 3.2, TW_ = .15;
  function house2(cx, cz, mi, doorSide) {
    const w = 12, d = 9, x0 = X + cx - w / 2, x1 = X + cx + w / 2, z0 = Z + cz - d / 2, z1 = Z + cz + d / 2, top = H0 + 2 * FH, m = MH[mi % MH.length];
    const piece = (ax, f, a0, a1, y0, y1) => { if (a1 - a0 < .05 || y1 - y0 < .05) return; if (ax === 'x') { K.bx(m, a0, y0, f - TW_, a1, y1, f + TW_, 3); K.col(a0, f - TW_, a1, f + TW_, y0 <= H0 ? H0 - 1 : y0, y1); } else { K.bx(m, f - TW_, y0, a0, f + TW_, y1, a1, 3); K.col(f - TW_, a0, f + TW_, a1, y0 <= H0 ? H0 - 1 : y0, y1); } };
    // parede com janelas abertas (dá para atirar por elas) e, se pedir, porta no térreo
    function wallW(ax, f, a0, a1, wins, door) {
      for (let fl = 0; fl < 2; fl++) {
        const b = H0 + fl * FH, holes = (wins || []).map(c => [c - .65, c + .65, 0]);
        if (fl === 0 && door != null) holes.push([door - .8, door + .8, 1]);
        holes.sort((p, q) => p[0] - q[0]);
        piece(ax, f, a0, a1, b + 2.25, b + FH);                                   // faixa de cima
        let s = a0; for (const h of holes) { piece(ax, f, s, h[0], b, b + 2.25); s = h[1]; } piece(ax, f, s, a1, b, b + 2.25); // trechos cheios
        for (const h of holes) if (!h[2]) piece(ax, f, h[0], h[1], b, b + 1.0);  // parapeito embaixo das janelas
      }
    }
    const zDoor = doorSide === 'n' ? z1 : z0;
    wallW('x', z0, x0, x1, [x0 + 3, x1 - 3], doorSide === 's' ? X + cx : null);
    wallW('x', z1, x0, x1, [x0 + 3, x1 - 3], doorSide === 'n' ? X + cx : null);
    wallW('z', x0, z0 + TW_, z1 - TW_, [Z + cz]);
    wallW('z', x1, z0 + TW_, z1 - TW_, [Z + cz + 1.5]);
    // laje do 2º andar (com o vão da escada)
    const sx0 = x1 - 1.6, sz0 = z0 + .4, sz1 = z0 + 5.6, MS_ = Mt(0xc9c4b8, .9); MS_.emissive = lin_(0x6e6a62); // laje/teto claros por baixo
    const slab = (a, b, c, e) => { noShadow(K.bx(MS_, a, H0 + FH - .22, b, c, H0 + FH, e)); K.col(a, b, c, e, H0 + FH - .22, H0 + FH); DZFLR.add({ x0: a, x1: c, z0: b, z1: e, y: H0 + FH }); (window.DZCEIL || []).push({ x0: a, x1: c, z0: b, z1: e, y: H0 + FH - .22 }); };
    slab(x0, z0, sx0, z1); slab(sx0, sz1, x1, z1);
    // escada (rampa com degraus) e guarda-corpo
    DZFLR.add({ x0: sx0 + .1, x1: x1 - .2, z0: sz0, z1: sz1, ax: 'z', a0: sz0, a1: sz1, y0: H0, y1: H0 + FH });
    const MST = Mt(0x6b5644, .8), n = 13; for (let i = 0; i < n; i++) { const za = sz0 + (sz1 - sz0) * i / n, zb = sz0 + (sz1 - sz0) * (i + 1) / n; K.bx(MST, sx0 + .1, H0, za, x1 - .2, H0 + FH * (i + 1) / n, zb); }
    K.bx(MLEG, sx0 - .05, H0 + FH, sz0, sx0 + .05, H0 + FH + 1, sz1); K.col(sx0 - .05, sz0, sx0 + .05, sz1, H0 + FH, H0 + FH + 1);
    // teto
    noShadow(K.bx(MRF, x0 - .3, top, z0 - .3, x1 + .3, top + .3, z1 + .3)); { const cg = new T.PlaneGeometry(x1 - x0, z1 - z0); cg.rotateX(Math.PI / 2); const cm = new T.Mesh(cg, MS_); cm.position.set((x0 + x1) / 2, top - .01, (z0 + z1) / 2); sc.add(cm); } // forro claro (window.DZCEIL || []).push({ x0, x1, z0, z1, y: top });
    K.col(x0, z0, x1, z1, top, top + .3);
  }
  const MLEG = Mt(0x3b4046, .5, .6);
  house2(-34, 22, 0, 's'); house2(-34, -12, 3, 'n');
  // containers (vários, empilhados e coloridos) e coberturas
  K.cont(X - 14, Z + 2, true, H0, 0, 0); K.cont(X - 14, Z + 2, true, H0, 1, 1); K.cont(X + 30, Z + 4, false, H0, 0, 2); K.cont(X + 22, Z - 6, true, H0, 0, 3);
  K.cont(X + 10, Z + 40, true, H0, 0, 5); K.cont(X - 4, Z + 30, false, H0, 0, 1); K.cont(X + 14, Z - 30, false, H0, 0, 4); K.cont(X + 14, Z - 30, false, H0, 1, 0);
  K.cont(X - 8, Z - 36, true, H0, 0, 2); K.cont(X + 40, Z + 2, false, H0, 0, 5); K.cont(X + 40, Z + 2, false, H0, 1, 3); K.cont(X - 44, Z + 2, false, H0, 0, 1);
  for (const [x, z, s] of [[-12, -3, 1.4], [-10.6, -3, 1.4], [14, -2, 1.2], [15.2, -2, 1.2], [-24, 20, 1.4], [20, 20, 1.4], [6, 24, 1.2], [-8, 46, 1.4], [44, 8, 1.4], [-6, -20, 1.4], [8, -44, 1.2]]) K.crate(X + x, Z + z, H0, s);
  for (const [x, z] of [[-14, -8], [-13.2, -8.6], [16, 10], [46, -10], [-46, -30], [24, 44]]) K.barrel(X + x, Z + z, H0);
  for (const [x0, z0, x1, z1] of [[-26, -4, -20, -4], [18, 18, 26, 18], [-8, 20, 0, 20], [8, -14, 16, -14], [-6, -28, 2, -28]]) K.wall(X + x0, Z + z0, X + x1, Z + z1, H0, 1.15);
  // pontos de nascer na Vila (longe uns dos outros)
  const VSP = [[0, -40], [-20, -40], [24, -42], [44, -28], [44, 22], [0, 46], [-44, -44], [-44, 14], [-24, 6], [20, 0], [-34, 22], [-34, -12]];

  // ======================================================================
  // SALA DE TREINO (galpão fechado)
  // ======================================================================
  const HX = HB.x, HZ = HB.z, hw = 18, hd = 30;
  K.pad(HB, H0);
  const MHW = Mt(0x8e96a0, .8, .2), MHR = Mt(0xb8bec4, .7, .1), MFLR = Mt(0x5b6066, .9); MHR.emissive = lin_(0x8a9098); // teto claro por dentro
  { const g = new T.PlaneGeometry(hw * 2, hd * 2); g.rotateX(-Math.PI / 2); const m = new T.Mesh(g, MFLR); m.position.set(HX, H0 + .05, HZ); m.receiveShadow = true; sc.add(m); }
  for (const [x0, z0, x1, z1] of [[-hw, -hd, hw, -hd], [-hw, hd, hw, hd], [-hw, -hd, -hw, hd], [hw, -hd, hw, hd]]) {
    K.wall(HX + x0, HZ + z0, HX + x1, HZ + z1, H0, 7.5, MHW);
    addBox({ x0: HX + Math.min(x0, x1) - .4, x1: HX + Math.max(x0, x1) + .4, z0: HZ + Math.min(z0, z1) - .4, z1: HZ + Math.max(z0, z1) + .4, yb: H0 - 1, yt: H0 + 200, w: 1 });
  }
  // teto com claraboias (não faz sombra: o galpão fica claro por dentro)
  noShadow(K.bx(MHR, HX - hw - .5, H0 + 7.5, HZ - hd - .5, HX + hw + .5, H0 + 7.8, HZ + hd + .5)); // telhado inteiro
  { const MLT = new T.MeshBasicMaterial({ color: 0xe9eef2 }); // luminárias no forro
    for (let k = -hd + 5; k < hd; k += 8) for (const lx of [-8, 8]) { const g = new T.PlaneGeometry(1.2, 5); g.rotateX(Math.PI / 2); const m = new T.Mesh(g, MLT); m.position.set(HX + lx, H0 + 7.48, HZ + k); sc.add(m); } }
  (window.DZCEIL || []).push({ x0: HX - hw, x1: HX + hw, z0: HZ - hd, z1: HZ + hd, y: H0 + 7.5 });
  // faixas amarelas no chão: área do jogador | linha de tiro
  const LINE = HZ - 8;
  K.bx(MSTR, HX - hw, H0 + .05, LINE - .12, HX + hw, H0 + .07, LINE + .12);
  // barreira da linha de tiro: mureta + vidro invisível alto (ninguém passa para o lado dos bonecos)
  K.bx(Mt(0x59616a, .6, .4), HX - hw, H0, LINE + .2, HX + hw, H0 + 1.05, LINE + .5); K.col(HX - hw, LINE + .2, HX + hw, LINE + .5, H0 - 1, H0 + 1.05);
  // sem parede invisível (o tiro passava nela): o jogador é segurado antes da faixa no quadro a quadro
  // barreira de trás (o boneco que corre fica atrás dela)
  const BACK = HZ + 16;
  K.bx(Mt(0xb5402c, .7), HX - hw, H0, BACK - .3, HX + hw, H0 + 1.2, BACK + .3);
  // placas de distância (pintadas no chão)
  const sign = (x, z, txt, sz) => { const c = document.createElement('canvas'); c.width = 256; c.height = 96; const g = c.getContext('2d'); g.fillStyle = '#f2f2ec'; g.font = 'bold 70px system-ui'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText(txt, 128, 52); const t = new T.CanvasTexture(c); const me = new T.Mesh(new T.PlaneGeometry(sz || 2.6, (sz || 2.6) * 96 / 256), new T.MeshBasicMaterial({ map: t, transparent: true, depthWrite: false })); me.rotation.x = -Math.PI / 2; me.rotation.z = Math.PI; me.position.set(x, H0 + .08, z); sc.add(me); return me; };

  // ---------- BONECOS de treino ----------
  const DM = [];
  const MDB = Mt(0xd9822b, .6), MDH = Mt(0xe9d6b0, .6), MDP = Mt(0x3b4046, .5, .6);
  const TGT = (() => { const c = document.createElement('canvas'); c.width = 64; c.height = 64; const g = c.getContext('2d'); g.fillStyle = '#d9822b'; g.fillRect(0, 0, 64, 64); for (const [r, col] of [[26, '#fff'], [19, '#c0392b'], [12, '#fff'], [5, '#c0392b']]) { g.fillStyle = col; g.beginPath(); g.arc(32, 32, r, 0, 7); g.fill(); } const t = new T.CanvasTexture(c); t.encoding = T.sRGBEncoding; return t; })();
  const MDT = new T.MeshStandardMaterial({ map: TGT, roughness: .6 });
  function dummy(x, z, mov) {
    const g = new T.Group(); g.position.set(x, H0, z); sc.add(g);
    const base = new T.Mesh(new T.CylinderGeometry(.35, .4, .08, 16), MDP); base.position.y = .04; g.add(base);
    const piv = new T.Group(); g.add(piv);
    const post = new T.Mesh(new T.CylinderGeometry(.04, .04, .9, 8), MDP); post.position.y = .45; piv.add(post);
    for (const s of [-1, 1]) { const lg = new T.Mesh(new T.BoxGeometry(.16, .82, .16), MDB); lg.position.set(s * .12, .5, 0); piv.add(lg); }
    const tor = new T.Mesh(new T.BoxGeometry(.5, .62, .26), [MDB, MDB, MDB, MDB, MDT, MDB]); tor.position.y = 1.22; tor.rotation.y = Math.PI; piv.add(tor);
    for (const s of [-1, 1]) { const ar = new T.Mesh(new T.BoxGeometry(.13, .58, .13), MDB); ar.position.set(s * .34, 1.2, 0); ar.rotation.z = s * .12; piv.add(ar); }
    const hd_ = new T.Mesh(new T.SphereGeometry(.15, 14, 10), MDH); hd_.position.y = 1.65; piv.add(hd_);
    for (const m of [base, post, tor, hd_]) m.castShadow = true;
    const d = { g, piv, x, z, hx: x, hp: 100, dead: 0, cr: 0, a: 0, ft: 0, mov: !!mov, dir: 1, tm: 1, sp: 4 }; DM.push(d); return d;
  }
  for (const [x, dz] of [[-9, 6], [-3, 10], [3, 7], [9, 12], [0, 20]]) dummy(HX + x, LINE + dz);
  const RUN = dummy(HX, BACK + 5, 1);
  sign(HX - 9, LINE + 3.6, '6 m', 1.8); sign(HX - 3, LINE + 7.6, '10 m', 1.8); sign(HX + 3, LINE + 4.6, '7 m', 1.8); sign(HX + 9, LINE + 9.6, '12 m', 1.8); sign(HX, LINE + 17.6, '20 m', 1.8); sign(HX, BACK + 2.4, '29 m', 1.8);
  // a mira do Rush cola nos bonecos também
  const XT = window.DZXT = window.DZXT || [];
  for (const d of DM) XT.push({ ref: d, bot: 1, dummy: 1 });

  // acerto nos bonecos: o tiro do jogador passa por aqui
  function hitDummies(o, dr, maxT) {
    let best = null, bt = maxT + .2, bh = 0;
    for (const d of DM) { if (d.dead) continue; const t = capT(o, dr, d.x, H0, d.z, 0, maxT + 1, 0); if (t < bt) { bt = t; best = d; bh = capHead; } }
    if (!best) return;
    try { if (blocked(o.x, o.y, o.z, o.x + dr.x * (bt - .3), o.y + dr.y * (bt - .3), o.z + dr.z * (bt - .3))) return; } catch (e) { }
    let dm = 20; try { dm = wDmg(WS[wp].d, bt, bh); } catch (e) { }
    best.hp -= dm; const kill = best.hp <= 0;
    try { hitFx(o.x + dr.x * bt, o.y + dr.y * bt, o.z + dr.z * bt, dm, bh, kill); } catch (e) { }
    try { sfx(bh ? 2600 : 1500, .3, .18, 0); } catch (e) { }
    if (kill) { best.dead = 1; best.ft = performance.now() + 1800; }
  }
  window.addEventListener('load', () => { if (!window.DZW) return; const _s = DZW.shoot; DZW.shoot = function (o, d, maxT) { const r = _s ? _s.apply(this, arguments) : 0; try { if (window.DZRTRAIN && ZONE === 'hub') hitDummies(o, d, maxT || 200); } catch (e) { } return r; }; });

  // ---------- PORTAS (portais) ----------
  function portal(x, z, ry, label) {
    const g = new T.Group(); g.position.set(x, H0, z); g.rotation.y = ry; sc.add(g);
    const MF = Mt(0x2a2f35, .5, .6);
    for (const s of [-1, 1]) { const p = new T.Mesh(new T.BoxGeometry(.3, 3.4, .5), MF); p.position.set(s * 1.65, 1.7, 0); g.add(p); }
    const tp = new T.Mesh(new T.BoxGeometry(3.6, .4, .5), MF); tp.position.y = 3.5; g.add(tp);
    const gm = new T.MeshBasicMaterial({ color: 0xffc933, transparent: true, opacity: .55, side: T.DoubleSide, depthWrite: false });
    const gl = new T.Mesh(new T.PlaneGeometry(3, 3.3), gm); gl.position.y = 1.65; g.add(gl);
    const c = document.createElement('canvas'); c.width = 512; c.height = 96; const x2 = c.getContext('2d'); x2.fillStyle = '#14181c'; x2.fillRect(0, 0, 512, 96); x2.fillStyle = '#ffc933'; x2.font = 'italic 900 52px Impact, Arial Black, sans-serif'; x2.textAlign = 'center'; x2.textBaseline = 'middle'; x2.fillText(label, 256, 50);
    const t = new T.CanvasTexture(c); t.encoding = T.sRGBEncoding; const pl = new T.Mesh(new T.PlaneGeometry(3.4, .64), new T.MeshBasicMaterial({ map: t })); pl.position.set(0, 4.15, .26); g.add(pl);
    const pl2 = pl.clone(); pl2.rotation.y = Math.PI; pl2.position.z = -.26; g.add(pl2);
    return { g, gm, x, z, ry };
  }
  const PH = portal(HX + hw - 1.2, HZ - 20, -Math.PI / 2, 'VILA DE TREINO');   // na parede leste da sala
  const PV = portal(X - 30, Z - 48, 0, 'SALA DE TREINO');                        // na Vila, perto do muro sul
  const inPortal = p => { const dx = P.x - p.x, dz = P.z - p.z, c = Math.cos(p.ry), s = Math.sin(p.ry), lx = dx * c - dz * s, lz = dx * s + dz * c; return Math.abs(lx) < 1.5 && Math.abs(lz) < .9; };

  // ---------- ARSENAL (lojinha grátis) ----------
  const KIOSK = { x: HX - 13, z: HZ - 22 };
  { const MK = Mt(0x2a2f35, .5, .6), MY = Mt(0xffc933, .5);
    K.bx(MK, KIOSK.x - 1.6, H0, KIOSK.z - .6, KIOSK.x + 1.6, H0 + 1.1, KIOSK.z + .6); K.col(KIOSK.x - 1.6, KIOSK.z - .6, KIOSK.x + 1.6, KIOSK.z + .6, H0 - 1, H0 + 1.1);
    K.bx(MY, KIOSK.x - 1.65, H0 + 1.1, KIOSK.z - .65, KIOSK.x + 1.65, H0 + 1.16, KIOSK.z + .65);
    K.bx(MK, KIOSK.x - 2.6, H0, KIOSK.z - 2.6, KIOSK.x + 2.6, H0 + 3.6, KIOSK.z - 2.4); // painel atrás
    const c = document.createElement('canvas'); c.width = 512; c.height = 128; const g = c.getContext('2d'); g.fillStyle = '#14181c'; g.fillRect(0, 0, 512, 128); g.fillStyle = '#ffc933'; g.font = 'italic 900 78px Impact, Arial Black, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText('ARSENAL', 256, 66);
    const t = new T.CanvasTexture(c); t.encoding = T.sRGBEncoding; const pl = new T.Mesh(new T.PlaneGeometry(4.4, 1.1), new T.MeshBasicMaterial({ map: t })); pl.position.set(KIOSK.x, H0 + 2.7, KIOSK.z - 2.38); sc.add(pl);
    // armas expostas no painel (só enfeite)
    try { const sh = ['rifle', 'shotgun', 'sniper', 'pistol']; sh.forEach((w, i) => { const m = mkW(w, 0, 0, 0); m.position.set(KIOSK.x - 1.8 + i * 1.2, H0 + 1.4, KIOSK.z - 2.3); m.rotation.set(0, Math.PI / 2, Math.PI / 2 * 0); m.scale.multiplyScalar(1.1); sc.add(m); }); } catch (e) { } }
  const css = document.createElement('style'); css.textContent = `
#dzArsB{position:fixed;left:50%;bottom:calc(max(10px,env(safe-area-inset-bottom)) + 120px);transform:translateX(-50%);z-index:30;display:none;border:0;border-radius:6px;padding:10px 26px;font:italic 900 18px/1 Impact,Haettenschweiler,"Arial Black",sans-serif;letter-spacing:1px;background:linear-gradient(180deg,#ffd65c,#f0a91c);color:#2a1a00;box-shadow:0 4px 14px rgba(0,0,0,.45)}
#dzArs{position:fixed;inset:0;z-index:2147483000;display:none;background:rgba(6,9,12,.82);font-family:system-ui,sans-serif;color:#fff}
#dzArs .bx{position:absolute;inset:max(10px,4vh) max(14px,env(safe-area-inset-right)) max(10px,4vh) max(14px,env(safe-area-inset-left));display:flex;flex-direction:column;background:linear-gradient(180deg,#1d2329,#101418);border:1px solid rgba(255,201,51,.4);border-radius:8px;overflow:hidden}
#dzArs .hd{display:flex;align-items:center;gap:14px;padding:10px 14px;border-bottom:1px solid rgba(255,255,255,.1)}
#dzArs h3{margin:0;font:italic 900 22px/1 Impact,Haettenschweiler,"Arial Black",sans-serif;letter-spacing:1px}#dzArs h3 span{color:#ffc933}
#dzArs .tb{display:flex;gap:6px;flex:1;overflow-x:auto}#dzArs .tb button{border:0;border-radius:4px;padding:7px 12px;background:rgba(255,255,255,.08);color:#d5dbe0;font:800 12px system-ui;white-space:nowrap}#dzArs .tb button.on{background:#ffc933;color:#2a1a00}
#dzArs .x{border:0;background:rgba(255,255,255,.1);color:#fff;border-radius:4px;width:34px;height:32px;font:900 16px system-ui}
#dzArs .gr{flex:1;overflow-y:auto;display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:8px;padding:10px 14px}
#dzArs .cd{position:relative;height:92px;border-radius:6px;background:linear-gradient(180deg,#2b3239,#1a1f24);border:1px solid rgba(255,255,255,.08);display:flex;flex-direction:column;justify-content:flex-end;padding:6px 8px;overflow:hidden}
#dzArs .cd img{position:absolute;left:8%;top:4px;width:84%;height:62px;object-fit:contain}#dzArs .cd b{position:relative;font:800 13px system-ui}#dzArs .cd small{position:relative;color:#9aa6b0;font:600 10px system-ui}
#dzArs .cd:active,#dzArs .cd.ok{border-color:#ffc933;background:linear-gradient(180deg,#3a3420,#1a1f24)}
#dzLd{position:fixed;inset:0;z-index:2147483600;display:none;background:#05070a center/cover no-repeat url(assets/images/train2.jpg);font-family:system-ui,sans-serif;color:#fff}
#dzLd:before{content:'';position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.3),rgba(0,0,0,0) 40%,rgba(0,0,0,.85))}
#dzLd .t{position:absolute;left:4%;top:8%;font:italic 900 clamp(26px,6vh,44px)/1 Impact,Haettenschweiler,"Arial Black",sans-serif;letter-spacing:1px}#dzLd .t span{color:#ffc933}
#dzLd .ft{position:absolute;left:4%;right:4%;bottom:6%}#dzLd .tp{font:600 13px system-ui;margin-bottom:8px;text-shadow:0 1px 3px #000}
#dzLd .br{height:4px;background:rgba(255,255,255,.18);border-radius:2px;overflow:hidden}#dzLd .br i{display:block;height:100%;width:0;background:linear-gradient(90deg,#e0a52c,#f6cf6a)}`;
  document.head.appendChild(css);
  const AB = document.createElement('button'); AB.id = 'dzArsB'; AB.type = 'button'; AB.textContent = 'ARSENAL'; document.body.appendChild(AB);
  const AP = document.createElement('div'); AP.id = 'dzArs'; AP.innerHTML = '<div class="bx"><div class="hd"><h3>ARSE<span>NAL</span></h3><div class="tb"></div><button class="x" type="button">✕</button></div><div class="gr"></div></div>'; document.body.appendChild(AP);
  const LD = document.createElement('div'); LD.id = 'dzLd'; LD.innerHTML = '<div class="t"></div><div class="ft"><div class="tp"></div><div class="br"><i></i></div></div>'; document.body.appendChild(LD);
  const CATS = [['rifle', 'Fuzis'], ['shotgun', 'Escopetas'], ['sniper', 'Snipers'], ['pistol', 'Pistolas'], ['item', 'Itens']];
  let cat = 'rifle';
  const pic = (t, x) => { try { return window.DZPIC ? DZPIC(t, x) : ''; } catch (e) { return ''; } };
  function give(t, am) { try { mkLoot.y = P.y + .6; mkLoot(t, P.x + (Math.random() - .5) * .4, P.z + (Math.random() - .5) * .4, am || null, 0, 0); mkLoot.y = undefined; const o = loot[loot.length - 1]; if (o && o.t === t) take(o); return o; } catch (e) { mkLoot.y = undefined; } }
  function giveW(t, v) {
    // abre espaço: troca a arma do mesmo tipo de vaga (principal ou pistola)
    const pri = t !== 'pistol', idx = pri ? ((cur === 0 || cur === 1) ? cur : (!slots[0] ? 0 : !slots[1] ? 1 : 0)) : 2;
    if (slots[idx]) { slots[idx] = null; try { drawSlots(); } catch (e) { } }
    give(t, { v });
    try { const c = calOf({ t, v }); if (c) for (let i = 0; i < 3; i++) give('ammo', { cal: c }); } catch (e) { }
    try { const i = slots.findIndex(s => s && s.t === t && s.v === v); if (i >= 0 && cur !== i) selSlot(i); const s = slots[i]; if (s && WS[t]) s.mag = WS[t].mag; } catch (e) { }
  }
  function paintArs() {
    AP.querySelector('.tb').innerHTML = CATS.map(c => '<button type="button" data-c="' + c[0] + '"' + (c[0] === cat ? ' class="on"' : '') + '>' + c[1] + '</button>').join('');
    let L = [];
    if (cat === 'item') L = [['scope1', null, 'Ponto vermelho'], ['scope2', null, 'Mira 2x'], ['scope8', null, 'Luneta 8x'], ['sil', null, 'Silenciador'], ['med', null, 'Kit médico'], ['bandage', { n: 3 }, 'Bandagens'], ['helm', { d: 100 }, 'Capacete'], ['vest', { d: 100 }, 'Colete'], ['gren', null, 'Granada'], ['smoke', null, 'Fumaça']].map(a => ({ t: a[0], am: a[1], n: a[2] }));
    else { try { for (const v of Object.keys(WVAR)) if (WVAR[v].t === cat) L.push({ t: cat, v, n: WVAR[v].n }); } catch (e) { } if (!L.length) L.push({ t: cat, v: null, n: WS[cat] ? WS[cat].n : cat }); }
    AP.querySelector('.gr').innerHTML = L.map((it, i) => { const im = it.v ? pic(it.t, it.v) : pic(it.t); return '<div class="cd" data-i="' + i + '">' + (im ? '<img src="' + im + '" alt="">' : '') + '<b>' + it.n + '</b><small>' + (it.v ? 'com munição' : 'grátis') + '</small></div>'; }).join('');
    AP._L = L;
  }
  AB.addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); paintArs(); AP.style.display = 'block'; });
  AP.querySelector('.x').addEventListener('pointerdown', e => { e.preventDefault(); AP.style.display = 'none'; });
  AP.addEventListener('pointerdown', e => {
    const b = e.target.closest('.tb button'); if (b) { cat = b.dataset.c; paintArs(); return; }
    const c = e.target.closest('.cd'); if (c && AP._L) { const it = AP._L[+c.dataset.i]; if (it.v !== undefined && WS[it.t]) giveW(it.t, it.v); else give(it.t, it.am ? Object.assign({}, it.am) : null); c.classList.add('ok'); setTimeout(() => c.classList.remove('ok'), 300); }
  });

  // ---------- carregar e trocar de lugar ----------
  let ZONE = 'hub', busy = false;
  window.dzTrnZone = () => window.DZRTRAIN ? ZONE : null;
  function load(title, cb) {
    busy = true; LD.querySelector('.t').innerHTML = title; LD.querySelector('.tp').textContent = 'Carregando...'; const bar = LD.querySelector('.br i'); bar.style.width = '0%'; LD.style.display = 'block';
    const t0 = performance.now(), D = 1400; const st = () => { const k = Math.min(1, (performance.now() - t0) / D); bar.style.width = Math.round(k * 100) + '%'; if (k < 1) setTimeout(st, 50); else { try { cb(); } catch (e) { console.warn(e); } setTimeout(() => { LD.style.display = 'none'; busy = false; }, 250); } };
    st();
  }
  function toHub() { ZONE = 'hub'; P.x = HX - 4 + (Math.random() - .5) * 6; P.z = HZ - 26; P.y = GY(P.x, P.z, H0 + 3); P.vy = 0; yaw = 0; pit = .05; hp = 100; try { window.dzTrnNet && dzTrnNet.join('hub'); } catch (e) { } }
  function toVila() { ZONE = 'vila'; const s = VSP[Math.random() * VSP.length | 0]; P.x = X + s[0] + (Math.random() - .5) * 2; P.z = Z + s[1] + (Math.random() - .5) * 2; P.y = GY(P.x, P.z, H0 + 3); P.vy = 0; yaw = Math.atan2(X - P.x, Z - P.z); pit = .05; hp = 100; try { window.dzTrnNet && dzTrnNet.join('vila'); } catch (e) { } }
  window.dzTrnRespawn = () => { const s = VSP[Math.random() * VSP.length | 0]; P.x = X + s[0]; P.z = Z + s[1]; P.y = GY(P.x, P.z, H0 + 3); P.vy = 0; hp = 100; };

  // ---------- começar / sair ----------
  function start() {
    if (window.DZRTRAIN) return; window.DZRTRAIN = 1;
    const fw = window.__dzForceW; window.__dzForceW = 'dia';
    try { startGame(); } catch (e) { console.warn('treino rush', e); }
    window.__dzForceW = fw;
    try { plane.visible = false; canopy.visible = false; } catch (e) { }
    sched.length = 0; for (const b of bots) { b.dead = 1; b.g.visible = false; }
    alive = 2; mode = 'ground'; pl.visible = true; toHub();
    try { setLabel(); } catch (e) { } window.DZAR_ON = 1;
    document.body.classList.add('dztrain'); const bx = document.getElementById('dzTrX'); if (bx) bx.style.display = 'block';
  }
  window.dzRushTraining = start;
  if (typeof window.dzTraining === 'function') { const _t = window.dzTraining; window.dzTraining = function () { try { if (window.dzRushSel && dzRushSel()) return start(); } catch (e) { } return _t.apply(this, arguments); }; }

  // ---------- quadro a quadro ----------
  let lastT = 0;
  const _lb = window.loopBody;
  window.loopBody = function (t) {
    const dt = Math.min(.05, (t - lastT) / 1000 || 0); lastT = t;
    const hp0 = hp; _lb(t);
    if (!window.DZRTRAIN || mode === 'lobby') return;
    try {
      if (ZONE === 'hub') { hp = 100; if (Math.abs(P.x - HX) < hw + 1 && P.z > LINE - .1 && P.z < HZ + hd + 1) { P.z = LINE - .1; } } else if (hp < hp0) hp = hp0;   // sem dano da zona do mapa grande (na Vila só tiro de jogador tira vida)
      { const s_ = cur >= 0 ? slots[cur] : null; if (s_ && WS[s_.t]) { s_._mx = Math.max(s_._mx || 0, s_.mag, WS[s_.t].mag || 0); s_.mag = s_._mx; s_.res = 999; } } // treino: munição infinita
      alive = 2; try { zw.visible = false; } catch (e) { } if (mode === 'dead') { mode = 'ground'; pl.visible = true; }
      sched.length = 0; for (const b of bots) if (!b.dead) { b.dead = 1; b.g.visible = false; }
      const now = performance.now();
      // bonecos: caem quando "morrem", levantam sozinhos; o de trás corre de um lado para o outro
      for (const d of DM) {
        if (d.dead && now > d.ft) { d.dead = 0; d.hp = 100; }
        d.a += ((d.dead ? 1 : 0) - d.a) * Math.min(1, dt * 9); d.piv.rotation.x = -d.a * 1.4;
        if (d.mov && !d.dead) { d.tm -= dt; if (d.tm <= 0) { d.tm = R(.5, 1.6); if (Math.random() < .7) d.dir *= -1; d.sp = R(3, 5.5); } d.x += d.dir * d.sp * dt; if (Math.abs(d.x - d.hx) > 13) { d.dir *= -1; d.x = d.hx + Math.sign(d.x - d.hx) * 13; } d.g.position.x = d.x; }
      }
      PH.gm.opacity = PV.gm.opacity = .45 + .2 * Math.sin(now / 220);
      // arsenal: botão aparece perto do balcão
      const nearK = ZONE === 'hub' && Math.hypot(P.x - KIOSK.x, P.z - KIOSK.z) < 3.6 && mode === 'ground';
      AB.style.display = nearK ? 'block' : 'none'; if (!nearK && AP.style.display === 'block' && ZONE !== 'hub') AP.style.display = 'none';
      // portas
      if (!busy && ZONE === 'hub' && inPortal(PH)) load('VILA DE <span>TREINO</span>', toVila);
      else if (!busy && ZONE === 'vila' && inPortal(PV)) load('SALA DE <span>TREINO</span>', toHub);
    } catch (e) { }
  };
})();
