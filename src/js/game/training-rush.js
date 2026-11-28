/* Deadzone · game/training-rush.js
 * VILA DE TREINO — treinamento do modo RUSH (mapa próprio, numa ilha separada):
 *  - cidadezinha fechada por um muro alto (10 m) com parede invisível por cima (ninguém sai);
 *  - galpão grande, casas, containers, caixotes, barris e muretas;
 *  - ARSENAL na entrada: mesas com todas as armas, munição e miras (o que você pega volta para a mesa);
 *  - 2 bots parados para treinar a capa, e bots correndo de um lado para o outro no pátio;
 *  - bots não atiram; derrubados, somem e voltam em 1,5 s. Você não morre. Botão Sair volta ao lobby.
 * No modo Realista o treinamento continua sendo o Campo de Treino (game/training.js).
 */
(function () {
  const A = ARENAS.rtrain, K = window.DZAB; if (!A || !K) return;
  const H0 = A.h, X = A.x, Z = A.z, M = K.M;
  const lin_ = c => new T.Color(c).convertSRGBToLinear();
  const Mt = (c, r, m) => new T.MeshStandardMaterial({ color: lin_(c), roughness: r == null ? .85 : r, metalness: m || 0 });

  // ---------- chão: concreto + ruas de asfalto ----------
  K.pad(A, H0);
  const MASF = Mt(0x3c3f43, .95), MFX = Mt(0xe9e4d6, .7);
  const road = (x0, z0, x1, z1) => { const g = new T.PlaneGeometry(x1 - x0, z1 - z0); g.rotateX(-Math.PI / 2); const m = new T.Mesh(g, MASF); m.position.set((x0 + x1) / 2, H0 + .045, (z0 + z1) / 2); m.receiveShadow = true; sc.add(m); };
  road(X - 4, Z - 50, X + 4, Z + 50); road(X - 50, Z + 8, X + 50, Z + 15);
  for (let z = -46; z < 48; z += 6) { if (z > 4 && z < 18) continue; const g = new T.PlaneGeometry(.25, 2.6); g.rotateX(-Math.PI / 2); const m = new T.Mesh(g, MFX); m.position.set(X, H0 + .05, Z + z); sc.add(m); }

  // ---------- muro alto com parede invisível ----------
  const WH = 10, MWT = Mt(0xa9a294, .92), MCAP = Mt(0x6d6a62, .8);
  for (const [x0, z0, x1, z1] of [[-50, -50, 50, -50], [-50, 50, 50, 50], [-50, -50, -50, 50], [50, -50, 50, 50]]) {
    K.wall(X + x0, Z + z0, X + x1, Z + z1, H0, WH, MWT);
    const ax = z0 === z1; K.bx(MCAP, X + Math.min(x0, x1) - (ax ? 0 : .45), H0 + WH, Z + Math.min(z0, z1) - (ax ? .45 : 0), X + Math.max(x0, x1) + (ax ? 0 : .45), H0 + WH + .4, Z + Math.max(z0, z1) + (ax ? .45 : 0));
    // pilares a cada 10 m (detalhe)
    for (let k = -50; k <= 50; k += 10) { const px = ax ? X + k : X + x0, pz = ax ? Z + z0 : Z + k; K.bx(MCAP, px - .55, H0, pz - .55, px + .55, H0 + WH + .2, pz + .55); }
    addBox({ x0: X + Math.min(x0, x1) - .4, x1: X + Math.max(x0, x1) + .4, z0: Z + Math.min(z0, z1) - .4, z1: Z + Math.max(z0, z1) + .4, yb: H0 - 1, yt: H0 + 200, w: 1 }); // parede invisível
  }
  // faixa amarela e preta na base do muro
  const MSTR = Mt(0xe0b020, .6);
  for (const [x0, z0, x1, z1] of [[-49.6, -49.7, 49.6, -49.6], [-49.6, 49.6, 49.6, 49.7], [-49.7, -49.6, -49.6, 49.6], [49.6, -49.6, 49.7, 49.6]]) K.bx(MSTR, X + x0, H0, Z + z0, X + x1, H0 + .5, Z + z1);

  // ---------- arsenal (entrada, ao sul) ----------
  const TH = .95, TW = 10, TABLES = [[-9, -40], [9, -40], [-9, -35.5], [9, -35.5]];
  const MTB = Mt(0x5b4636, .8), MLEG = Mt(0x3b4046, .5, .6);
  for (const [x, z] of TABLES) {
    K.bx(MTB, X + x - TW / 2, H0 + TH - .07, Z + z - .6, X + x + TW / 2, H0 + TH, Z + z + .6);
    for (const sx of [-1, 1]) for (const sz of [-1, 1]) K.bx(MLEG, X + x + sx * (TW / 2 - .2) - .05, H0, Z + z + sz * .5 - .05, X + x + sx * (TW / 2 - .2) + .05, H0 + TH - .07, Z + z + sz * .5 + .05);
    K.col(X + x - TW / 2, Z + z - .6, X + x + TW / 2, Z + z + .6, H0 - 1, H0 + TH);
  }
  // ---------- galpão grande (leste) ----------
  K.warehouse(X + 28, Z + 30, 30, 22, H0, 8, true);
  // ---------- casas (oeste) e prédio ----------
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
  house(-36, 28, 12, 9, 6.4, 0); house(-36, 42, 10, 8, 9.6, 1); house(-18, 38, 9, 9, 3.6, 2);
  house(-38, -14, 10, 10, 6.4, 3); house(-20, -24, 8, 7, 3.6, 0); house(34, -22, 12, 8, 6.4, 1); house(38, -40, 8, 8, 3.6, 2);
  // ---------- coberturas: containers, caixotes, barris, muretas ----------
  K.cont(X - 30, Z + 2, true, H0, 0, 0); K.cont(X - 30, Z + 2, true, H0, 1, 1); K.cont(X + 30, Z + 4, false, H0, 0, 2); K.cont(X + 22, Z - 6, true, H0, 0, 3);
  K.cont(X + 10, Z + 40, true, H0, 0, 5); K.cont(X - 4, Z + 30, false, H0, 0, 1);
  for (const [x, z, s] of [[-12, 2, 1.4], [-10.6, 2, 1.4], [-12, 3.4, 1.4], [14, -2, 1.2], [15.2, -2, 1.2], [-24, 20, 1.4], [20, 20, 1.4], [6, 24, 1.2], [-8, 46, 1.4], [44, 8, 1.4], [-44, 8, 1.4]]) K.crate(X + x, Z + z, H0, s);
  for (const [x, z] of [[-14, -6], [-13.2, -6.6], [16, 10], [46, -10], [-46, -30], [24, 44]]) K.barrel(X + x, Z + z, H0);
  for (const [x0, z0, x1, z1] of [[-26, -4, -18, -4], [18, 18, 26, 18], [-8, 20, 0, 20], [8, -14, 16, -14]]) K.wall(X + x0, Z + z0, X + x1, Z + z1, H0, 1.15);
  for (const m of K.ADD) m.matrixAutoUpdate = false;

  // ---------- itens das mesas (voltam para a mesa) ----------
  const SPOTS = [];
  function stock() {
    const L = [];
    try { for (const v of Object.keys(WVAR)) L.push([WVAR[v].t, { v }]); } catch (e) { for (const w of ['rifle', 'shotgun', 'pistol', 'sniper']) L.push([w, null]); }
    for (const c of ['a556', 'a545', 'a762', 'a9', 'a45', 'a12', 'a50']) L.push(['ammo', { cal: c }]);
    for (const t of ['scope1', 'scope2', 'scope8', 'med', 'bandage', 'shield']) L.push([t, null]);
    L.push(['helm', { d: 100 }]); L.push(['vest', { d: 100 }]);
    const per = Math.ceil(L.length / TABLES.length);
    L.forEach((it, i) => { const tb = TABLES[Math.floor(i / per)], k = i % per, x = X + tb[0] - TW / 2 + .6 + k * (TW - 1.2) / Math.max(1, per - 1); SPOTS.push({ t: it[0], am: it[1], x, z: Z + tb[1], o: null, gone: 0 }); });
  }
  function put(s) { try { mkLoot.y = H0 + TH + .05; mkLoot(s.t, s.x, s.z, s.am ? Object.assign({}, s.am) : null, 1, 0); mkLoot.y = undefined; s.o = loot[loot.length - 1]; s.gone = 0; } catch (e) { mkLoot.y = undefined; } }

  // ---------- bots do treino ----------
  // parados: 2 na frente do arsenal (para treinar a capa); correndo de lado: 4 no pátio do meio
  const PLAN = [{ x: -5, z: -22 }, { x: 5, z: -16 }, { x: 0, z: -2, s: 1, w: 14 }, { x: 0, z: 3, s: 1, w: 18 }, { x: -6, z: -7, s: 1, w: 9 }, { x: 8, z: 6, s: 1, w: 10 }];
  const TB = [];
  function mkBots() {
    for (const b of TB) { const i = bots.indexOf(b); if (i >= 0) bots.splice(i, 1); try { sc.remove(b.g); } catch (e) { } }
    TB.length = 0;
    for (const p of PLAN) {
      const b = spawnBot({ x: X + p.x, z: Z + p.z });
      b.air = 0; b.ch = 0; b.cn.visible = false; b.w = null; b.team = 0; b.trn = 1; b.hp = 100; b.dead = 0;
      b.hx = X + p.x; b.hz = Z + p.z; b.x = b.hx; b.z = b.hz; b.str = p.s ? 1 : 0; b.sw = p.w || 0; b.dir = Math.random() < .5 ? -1 : 1; b.tm = R(.5, 1.6); b.sp = R(3.6, 5.2);
      b.y = TERH(b.x, b.z); b.g.position.set(b.x, b.y, b.z); b.g.visible = true; TB.push(b);
    }
  }
  window.dzTrnBot = function (b, dt) {
    if (!window.DZRTRAIN) { b.g.visible = false; return; }
    if (b.hid) { b.g.visible = false; if (performance.now() >= b.hu) { b.hid = 0; b.dead = 0; b.hp = 100; b.x = b.hx; b.z = b.hz; b.g.visible = true; } return; }
    let mv = 0;
    if (b.str) { // corre de um lado para o outro, troca de lado sem aviso
      b.tm -= dt; if (b.tm <= 0) { b.tm = R(.45, 1.7); if (Math.random() < .7) b.dir *= -1; b.sp = R(3.4, 5.4); b.pz = Math.random() < .25 ? R(-.6, .6) : 0; }
      let nx = b.x + b.dir * b.sp * dt; if (Math.abs(nx - b.hx) > b.sw) { b.dir *= -1; nx = b.hx + Math.sign(nx - b.hx) * b.sw; }
      b.x = nx; b.z += ((b.hz + (b.pz || 0) * 3) - b.z) * Math.min(1, dt * 2); mv = 1;
      b.g.rotation.y = b.dir > 0 ? Math.PI / 2 : -Math.PI / 2;
    } else { b.x = b.hx; b.z = b.hz; b.g.rotation.y = Math.atan2(P.x - b.x, P.z - b.z); }
    b.sy = b.g.rotation.y;
    b.g.position.set(b.x, TERH(b.x, b.z), b.z); b.g.visible = true;
    try { animBot(b, dt, mv, Math.hypot(P.x - b.x, P.z - b.z)); } catch (e) { }
  };
  { const _kb = killBot; killBot = function (b, me) { if (b && b.trn) { b.dead = 1; b.hid = 1; b.hu = performance.now() + 1500; b.g.visible = false; try { sfx(1800, .25, .15, 0); } catch (e) { } return; } return _kb.apply(this, arguments); }; }

  // ---------- começar / sair ----------
  function start() {
    if (window.DZRTRAIN) return; window.DZRTRAIN = 1;
    const fw = window.__dzForceW; window.__dzForceW = 'dia';
    try { startGame(); } catch (e) { console.warn('vila de treino', e); }
    window.__dzForceW = fw;
    try { plane.visible = false; canopy.visible = false; } catch (e) { }
    sched.length = 0; for (const b of bots) if (!b.trn) { b.dead = 1; b.g.visible = false; }
    alive = 2; mode = 'ground'; pl.visible = true; P.x = X; P.z = Z - 45; P.y = GY(P.x, P.z, H0 + 3); P.vy = 0; yaw = 0; pit = .05;
    try { setLabel(); } catch (e) { } window.DZAR_ON = 1;
    document.body.classList.add('dztrain'); const bx = document.getElementById('dzTrX'); if (bx) bx.style.display = 'block';
    if (!SPOTS.length) stock(); for (const s of SPOTS) if (!s.o || !loot.includes(s.o)) put(s);
    mkBots();
  }
  window.dzRushTraining = start;
  // no Rush, o treinamento abre a Vila de Treino
  if (typeof window.dzTraining === 'function') { const _t = window.dzTraining; window.dzTraining = function () { try { if (window.dzRushSel && dzRushSel()) return start(); } catch (e) { } return _t.apply(this, arguments); }; }

  // ---------- quadro a quadro ----------
  let lastT = 0, rT = 0;
  const _lb = window.loopBody;
  window.loopBody = function (t) {
    const dt = Math.min(.05, (t - lastT) / 1000 || 0); lastT = t; _lb(t);
    if (!window.DZRTRAIN || mode === 'lobby') return;
    try {
      hp = 100; alive = 2; try { zw.visible = false; } catch (e) { } if (mode === 'dead') { mode = 'ground'; pl.visible = true; }
      sched.length = 0; for (const b of bots) if (!b.trn && !b.dead) { b.dead = 1; b.g.visible = false; }
      rT += dt; if (rT > 1) { rT = 0; const now = performance.now(); for (const s of SPOTS) { if (s.o && !loot.includes(s.o)) { if (!s.gone) s.gone = now; else if (now - s.gone > 4000) put(s); } } }
    } catch (e) { }
  };
})();
