/* Deadzone · features/rush.js
 * MODO RUSH (estilo Free Fire), separado do modo realista:
 *  - Escolhido na tela de modo (Realista | Rush). Mesmos mapas: Battle Royale (Ranqueada/Normal), Contra Squad e Duelo.
 *  - Mira com ASSISTÊNCIA: ao atirar com um inimigo perto da mira, ela gruda no peito dele.
 *    "DAR CAPA": arrastar o dedo para CIMA enquanto atira leva a mira até a cabeça.
 *  - Recuo menor. Sensibilidade própria (Geral, Ponto vermelho, 2x, AWM/8x, Olhadinha) em Configurações > Modo Rush.
 *  - OLHADINHA: botão do olho — segurando, a câmera gira em volta do personagem sem mudar para onde ele corre/mira.
 *  - Patente separada (pontos do Rush não se misturam com os do modo realista).
 *  - Fila online separada (jogador do Rush só cai com jogador do Rush).
 */
(function () {
  const $ = id => document.getElementById(id);
  const LS = { get: (k, d) => { try { const v = localStorage.getItem(k); return v == null ? d : v; } catch (e) { return d; } }, set: (k, v) => { try { localStorage.setItem(k, v); } catch (e) { } } };
  const rushSel = () => LS.get('dzStyle', 'real') === 'rush';
  window.DZRUSH = false;                       // ligado só DURANTE uma partida do Rush
  window.dzRushSel = rushSel;

  // ---------- configurações (sensibilidade estilo Free Fire) ----------
  const DEF = { g: 70, rd: 60, s2: 55, s8: 40, ol: 80 };
  const RC = () => { if (typeof CFG === 'undefined') return DEF; CFG.rush = Object.assign({}, DEF, CFG.rush || {}); return CFG.rush; };
  const k = v => .25 + v / 100 * 1.75;          // 0..100 -> 0,25x..2x

  // ---------- início/fim de partida ----------
  // liga o Rush ao SAIR do lobby (qualquer forma de começar a partida) e desliga ao voltar
  let lastMode = 'lobby';
  setInterval(() => { try {
    if (lastMode === 'lobby' && mode !== 'lobby') window.DZRUSH = rushSel();
    if (mode === 'lobby') { window.DZRUSH = false; FL.on = 0; FL.y = FL.p = 0; }
    lastMode = mode; } catch (e) { } }, 100);
  // no Rush o botão de atirar NÃO liga a mira sozinho (só o botão de mirar liga); no modo realista continua como configurado
  try { if (typeof CFG !== 'undefined') { let raw = CFG.auto; Object.defineProperty(CFG, 'auto', { configurable: true, enumerable: true, get() { return window.DZRUSH ? 0 : raw; }, set(v) { raw = v; } });
    Object.defineProperty(CFG, 'toJSON', { configurable: true, enumerable: false, value() { const o = {}; for (const k in this) o[k] = this[k]; o.auto = raw; return o; } }); } } catch (e) { }
  // fila online separada
  try { if (typeof queue === 'function') { const _q = queue; queue = function (m, n, d) { if (rushSel()) m = m + '_rush'; return _q(m, n, d); }; } } catch (e) { }

  // ---------- alvos (bots do Battle Royale + inimigos dos modos de equipe/online) ----------
  function targets() { // guarda a REFERÊNCIA do inimigo: a mira segue a posição dele a cada quadro
    const L = [];
    try { for (const b of bots) if (!b.dead && !b.air && b.team !== 1 && b.g && b.g.visible) L.push({ ref: b, bot: 1 }); } catch (e) { }
    try { if (typeof enemies === 'function') for (const e of enemies()) if (!e.dead) L.push({ ref: e, bot: 0 }); } catch (e) { }
    return L;
  }
  const posOf = t => { const r = t.ref; return { x: r.x, z: r.z, y: t.bot ? TERH(r.x, r.z) : (r.dy != null ? r.dy : TERH(r.x, r.z)), cr: r.cr || 0, dead: r.dead }; };
  const wrapA = a => { while (a > Math.PI) a -= 2 * Math.PI; while (a < -Math.PI) a += 2 * Math.PI; return a; };

  // ---------- assistência de mira estilo Free Fire ----------
  // GRUDA: com o inimigo perto do centro da mira, ela é puxada para o CORPO (ou para o PÉ, se você estiver mirando baixo)
  //        e fica mais "pesada" em cima dele (mais fácil de manter). Funciona mirando OU atirando.
  // CAPA:  arrastando o dedo para CIMA, a puxada vertical solta e a mira sobe; ao chegar na cabeça, ela TRAVA na cabeça.
  // Nunca briga com o dedo: a puxada é suave e o movimento do dedo sempre vale.
  const AS = { t: null, ck: 0, upT: 0, head: 0 }; window.DZAS = AS;
  let lastT = 0;
  function aimH(q) { // altura (relativa ao chão do alvo) onde a mira passa na distância do alvo
    const o = cam.position, dr = new T.Vector3(); cam.getWorldDirection(dr); const hz = Math.hypot(q.x - o.x, q.z - o.z), dh = Math.hypot(dr.x, dr.z) || 1e-6;
    return o.y + dr.y / dh * hz - q.y;
  }
  function assist(now) {
    const dt = Math.min(.05, (now - lastT) / 1000 || 0); lastT = now;
    if (!window.DZRUSH || mode !== 'ground' || !wp || wp === 'bow' || FL.on) { AS.t = null; return; }
    const W = WS[wp]; if (!W) return;
    AS.upT = Math.max(0, AS.upT - dt); AS.brk = Math.max(0, (AS.brk || 0) - dt);
    AS.ck -= dt;
    if (AS.ck <= 0) { // alvo: o mais perto do centro da mira (cone ~17°, bem maior de perto), com linha de visão
      AS.ck = .12; const o = cam.position, dr = new T.Vector3(); cam.getWorldDirection(dr); let best = null;
      for (const tq of targets()) { const q = posOf(tq);
        const vx = q.x - o.x, vy = q.y + 1 - o.y, vz = q.z - o.z, d = Math.hypot(vx, vy, vz); if (d < 1 || d > Math.min(W.rg, 160)) continue;
        const ang = Math.acos(Math.max(-1, Math.min(1, (vx * dr.x + vy * dr.y + vz * dr.z) / d))), lim = (AS.t ? .42 : .3) + 2.2 / d;
        if (ang > lim) continue; let blk = false; try { blk = blocked(o.x, o.y, o.z, q.x, q.y + 1.1, q.z); } catch (e) { } if (blk) continue;
        const sc_ = ang / lim; if (!best || sc_ < best.s) best = { q: tq, s: sc_ };
      }
      if (!best || !AS.t || best.q.ref !== AS.t.ref) AS.head = 0;
      AS.t = best ? best.q : null;
    }
    if (!AS.t || AS.brk > 0) return;
    const q = posOf(AS.t); if (q.dead) { AS.t = null; return; }
    const o = cam.position, vx = q.x - o.x, vz = q.z - o.z, hz = Math.hypot(vx, vz) || 1;
    const hHead = q.cr > .5 ? 1.2 : 1.6, hBody = q.cr > .5 ? .7 : 1.05, hFoot = .35;
    // COLA: segue o inimigo na horizontal (praticamente travado)
    yaw += wrapA(Math.atan2(vx, vz) - yaw) * Math.min(1, dt * 22);
    // vertical: corpo/pé; capa = cabeça
    const h = aimH(q); let want;
    if (AS.head) want = hHead; else if (AS.upT > 0) want = null; else want = h < (hBody + hFoot) / 2 ? hFoot : hBody;
    if (want == null && h > hHead - .25) { AS.head = 1; want = hHead; }
    if (want != null) { const wantPit = .12 - Math.atan2(q.y + want - o.y, hz); pit = Math.max(-.25, Math.min(.85, pit + (wantPit - pit) * Math.min(1, dt * 22))); }
  }
  // capa instantânea: leva a mira à cabeça do alvo agora
  function snapHead() { if (!AS.t) return; const q = posOf(AS.t); AS.head = 1; const o = cam.position, vx = q.x - o.x, vz = q.z - o.z, hz = Math.hypot(vx, vz) || 1; yaw += wrapA(Math.atan2(vx, vz) - yaw); pit = Math.max(-.25, Math.min(.85, .12 - Math.atan2(q.y + (q.cr > .5 ? 1.2 : 1.6) - o.y, hz))); }
  // ---------- sensibilidade + capa + olhadinha (entrada do dedo) ----------
  const FL = { on: 0, y: 0, p: 0 }; window.DZFL = FL;
  const _look = look;
  look = function (dx, dy) {
    if (!window.DZRUSH || mode !== 'ground') return _look(dx, dy);
    const C = RC(); let m;
    if (FL.on) { m = k(C.ol); FL.y -= dx * .006 * m * (CFG.sens || 1); FL.p = Math.max(-.5, Math.min(.6, FL.p + dy * .004 * m * (CFG.sens || 1))); return; }
    if (adk > .5) m = k(scp === 3 ? C.s8 : scp === 2 ? C.s2 : C.rd); else m = k(C.g);
    if (AS.t && !AS.brk) {
      if (dy < -2) { AS.upT = .3; if (dy < -6) { snapHead(); capaShot(); } } // puxou para cima = CAPA (cabeça) + tiro
      else if (dy > 6) { AS.upT = 0; AS.head = 0; CG.arm = 1; }        // puxou para baixo = volta para o corpo (e arma outra capa)
      if (Math.abs(dx) > 22) { AS.brk = .35; AS.head = 0; return _look(dx * m, dy * m); } // arrasto forte para o lado: solta a trava e troca de alvo
      return _look(dx * m * .25, dy < 0 ? 0 : dy * m * .25);           // colado: o dedo mexe pouco a mira
    }
    return _look(dx * m, dy * m);
  };
  // capa pelo arrasto da tela: pistola/sniper/escopeta = 1 tiro por puxada; fuzil = puxa e segura, vai atirando até soltar o dedo
  const CG = { arm: 1, auto: 0 };
  function capaShot() {
    if (!CG.arm || firing) return; CG.arm = 0;
    if (wp === 'rifle') { CG.auto = 1; firing = 1; } else { try { relShot(); } catch (e) { } }
  }
  const endTouch = () => { CG.arm = 1; if (CG.auto) { CG.auto = 0; if (PD.id == null) firing = 0; } };
  try { cv.addEventListener('touchend', () => { if (typeof tl === 'undefined' || tl === null) endTouch(); }); cv.addEventListener('touchcancel', () => { if (tl === null) endTouch(); }); } catch (e) { }
  document.addEventListener('mouseup', e => { if (e.target === cv) endTouch(); });
  // com a mira colada, o tiro sai no ponto travado (corpo, pé ou cabeça) e sem dispersão
  const _q0 = new T.Quaternion();
  try { const _fi = fire; fire = function (a, b) {
    if (!window.DZRUSH || !AS.t || mode !== 'ground') return _fi(a, b);
    const q = posOf(AS.t); if (q.dead) return _fi(a, b);
    const h = AS.head ? (q.cr > .5 ? 1.2 : 1.6) : (aimH(q) < .7 ? .35 : (q.cr > .5 ? .7 : 1.05));
    const a0 = ads; ads = 1; _q0.copy(cam.quaternion); cam.lookAt(q.x, q.y + h, q.z);
    try { return _fi(a, b); } finally { cam.quaternion.copy(_q0); ads = a0; }
  }; } catch (e) { }
  // recuo menor no Rush
  try { const _rc = recoil; recoil = function () { const y0 = yaw, p0 = pit; _rc(); if (window.DZRUSH) { yaw = y0 + (yaw - y0) * .4; pit = p0 + (pit - p0) * .45; } }; } catch (e) { }

  // olhadinha: gira a câmera em volta do personagem (só a câmera)
  const _rn = ren.render.bind(ren), piv = new T.Vector3(), off = new T.Vector3();
  ren.render = function (s, c) {
    try {
      if (c === cam && mode === 'ground' && (FL.on || Math.abs(FL.y) > .002 || Math.abs(FL.p) > .002)) {
        if (!FL.on || firing || adk > .3) { FL.y *= .82; FL.p *= .82; if (Math.abs(FL.y) < .002) FL.y = 0; if (Math.abs(FL.p) < .002) FL.p = 0; }
        piv.set(P.x, P.y + 1.5, P.z); off.copy(cam.position).sub(piv);
        off.applyAxisAngle(new T.Vector3(0, 1, 0), FL.y); off.y += FL.p * 2.2;
        cam.position.copy(piv).add(off); cam.lookAt(piv.x - off.x * 6, piv.y - off.y * 2 - .3, piv.z - off.z * 6);
      }
    } catch (e) { }
    return _rn(s, c);
  };
  const eye = document.createElement('button'); eye.id = 'dzEye'; eye.type = 'button'; eye.innerHTML = '<svg viewBox="0 0 24 24" width="26" height="26"><path d="M12 5C6.5 5 2.7 9.4 1.5 12c1.2 2.6 5 7 10.5 7s9.3-4.4 10.5-7C21.3 9.4 17.5 5 12 5zm0 11.5A4.5 4.5 0 1 1 12 7.5a4.5 4.5 0 0 1 0 9zm0-7a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5z" fill="currentColor"/></svg>';
  eye.style.cssText = 'position:fixed;right:calc(max(14px,env(safe-area-inset-right)) + 25vh);bottom:calc(max(10px,env(safe-area-inset-bottom)) + 47vh);width:clamp(44px,10vh,58px);height:clamp(44px,10vh,58px);border-radius:50%;border:2px solid rgba(255,255,255,.55);background:rgba(20,24,28,.45);color:#fff;z-index:12;display:none;align-items:center;justify-content:center;touch-action:none';
  document.body.appendChild(eye);
  const down = e => { e.preventDefault(); e.stopPropagation(); FL.on = 1; eye.style.background = 'rgba(255,201,51,.55)'; };
  const up = e => { if (e) { e.preventDefault(); e.stopPropagation(); } FL.on = 0; eye.style.background = 'rgba(20,24,28,.45)'; };
  eye.addEventListener('pointerdown', down); eye.addEventListener('pointerup', up); eye.addEventListener('pointercancel', up); eye.addEventListener('pointerleave', up);
  // o dedo que segura o olho também arrasta a câmera
  let eyeId = null, ex = 0, ey = 0;
  eye.addEventListener('touchstart', e => { const t = e.changedTouches[0]; eyeId = t.identifier; ex = t.clientX; ey = t.clientY; down(e); }, { passive: false });
  eye.addEventListener('touchmove', e => { for (const t of e.changedTouches) if (t.identifier === eyeId) { look(t.clientX - ex, t.clientY - ey); ex = t.clientX; ey = t.clientY; } e.preventDefault(); }, { passive: false });
  eye.addEventListener('touchend', e => { eyeId = null; up(e); }, { passive: false });
  setInterval(() => { const on = window.DZRUSH && typeof mode !== 'undefined' && mode === 'ground'; eye.style.display = on ? 'flex' : 'none'; if (!on) FL.on = 0; }, 300);

  // botão de tiro no Rush: ao tocar, espera 0,13 s; se o dedo subir nesse tempo, a mira vai na cabeça ANTES do tiro sair
  const FB = () => [document.getElementById('bf'), document.getElementById('bf2')].filter(Boolean);
  const PD = { id: null, y: 0, t: 0, pend: 0, tm: 0 };
  document.addEventListener('pointerdown', e => {
    if (!window.DZRUSH || mode !== 'ground' || !wp || !FB().some(b => b === e.target || b.contains(e.target))) return;
    PD.id = e.pointerId; PD.y = e.clientY; PD.t = performance.now(); PD.pend = 1;
    clearTimeout(PD.tm); PD.tm = setTimeout(() => { if (PD.pend && PD.id === e.pointerId) { PD.pend = 0; firing = 1; } }, 130);
  }, true);
  document.addEventListener('pointerdown', e => { if (PD.pend && PD.id === e.pointerId) firing = 0; }); // depois do botão: segura o tiro um instante
  document.addEventListener('pointermove', e => {
    if (!PD.pend || e.pointerId !== PD.id) return;
    if (PD.y - e.clientY > 9) { PD.pend = 0; clearTimeout(PD.tm); if (AS.t) snapHead(); CG.arm = 0; // puxou para cima: capa + tiro
      if (wp === 'rifle') firing = 1; else { const s_ = slots[cur]; PD.cm = s_ ? s_.mag : -1; PD.capa = 1; try { relShot(); } catch (er) { } } }
  }, true);
  const pUp = e => { if (e.pointerId !== PD.id) return; if (PD.capa) { PD.capa = 0; const s_ = slots[cur]; if (s_ && s_.mag === PD.cm) setTimeout(() => { try { relShot(); } catch (er) { } }, 0); } if (PD.pend) { PD.pend = 0; clearTimeout(PD.tm); try { relShot(); } catch (er) { } } PD.id = null; };
  document.addEventListener('pointerup', pUp, true); document.addEventListener('pointercancel', pUp, true);

  // laço da assistência
  // roda DENTRO do quadro do jogo, antes da câmera ser posicionada
  const _lbR = window.loopBody; window.loopBody = function (t) { try { assist(t); } catch (e) { } return _lbR.apply(this, arguments); };

  // ---------- tela de configurações: seção Modo Rush ----------
  function settings() {
    const qr = $('cQ') && $('cQ').closest('.row'); if (!qr || $('dzRushCfg')) return;
    const box = document.createElement('div'); box.id = 'dzRushCfg';
    box.innerHTML = '<p class="sm" style="margin:12px 0 4px"><b>Modo Rush</b> <span style="opacity:.7">(estilo Free Fire · vale só nas partidas do Rush)</span></p>' +
      [['g', 'Sensibilidade geral'], ['rd', 'Ponto vermelho / holográfica'], ['s2', 'Mira 2x'], ['s8', 'Mira AWM (8x)'], ['ol', 'Olhadinha']].map(([id, l]) =>
        '<div class="row" style="display:flex;align-items:center;gap:10px"><span style="flex:1">' + l + '</span><input type="range" min="0" max="100" step="1" data-rs="' + id + '" style="width:44%;accent-color:#f0a91c"><b data-rv="' + id + '" style="width:34px;text-align:right">0</b></div>').join('') +
      '<button type="button" id="dzRushRst" style="margin-top:6px">Restaurar padrão do Rush</button>';
    // aba própria "Modo Rush" na tela de configurações (abas do lado)
    const tabs = document.querySelector('.dz2 .dzTabs');
    if (tabs) {
      const body = tabs.parentNode, tb = document.createElement('button'), pane = document.createElement('div');
      tb.textContent = 'Modo Rush'; tb.style.color = '#ff7a4a'; pane.className = 'dzPane'; pane.appendChild(box); tabs.appendChild(tb); body.appendChild(pane);
      tb.onclick = () => { for (const b of tabs.children) b.classList.toggle('on', b === tb); for (const pp of body.querySelectorAll('.dzPane')) pp.classList.toggle('on', pp === pane); };
      tabs.addEventListener('click', e => { const b = e.target.closest('button'); if (b && b !== tb) { tb.classList.remove('on'); pane.classList.remove('on'); } });
      box.querySelector('p').style.marginTop = '0';
    } else { const host = qr.parentNode; host.appendChild(box); }
    const C = RC();
    const paint = () => { for (const el of box.querySelectorAll('[data-rs]')) { el.value = C[el.dataset.rs]; box.querySelector('[data-rv="' + el.dataset.rs + '"]').textContent = C[el.dataset.rs]; } };
    box.addEventListener('input', e => { const el = e.target.closest('[data-rs]'); if (!el) return; C[el.dataset.rs] = +el.value; box.querySelector('[data-rv="' + el.dataset.rs + '"]').textContent = el.value; try { saveCfg(); } catch (er) { } });
    $('dzRushRst').addEventListener('click', () => { Object.assign(C, DEF); paint(); try { saveCfg(); } catch (er) { } });
    paint();
  }
  setTimeout(settings, 300); setTimeout(settings, 1800); setTimeout(settings, 4500);
})();
