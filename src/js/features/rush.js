/* Deadzone · features/rush.js
 * MODO RUSH (estilo Free Fire), separado do modo realista:
 *  - Escolhido na tela de modo (Realista | Rush). Mesmos mapas: Battle Royale (Ranqueada/Normal), Contra Squad e Duelo.
 *  - Mira em PONTO. Tocar no tiro perto do inimigo cola a mira no corpo; puxar o botão para cima leva à cabeça (capa)
 *    e para nela. Outro dedo na tela para o lado, ou soltar o tiro, solta.
 *  - Recuo menor. Sensibilidade própria (Geral, Ponto vermelho, 2x, AWM/8x, Olhadinha) em Configurações > Modo Rush.
 *  - OLHADINHA: botão do olho — segurando, a câmera gira em volta do personagem sem mudar para onde ele corre/mira.
 *  - Patente separada (pontos do Rush não se misturam com os do modo realista).
 *  - Fila online separada (jogador do Rush só cai com jogador do Rush).
 */
(function () {
  const $ = id => document.getElementById(id);
  const LS = { get: (k, d) => { try { const v = localStorage.getItem(k); return v == null ? d : v; } catch (e) { return d; } }, set: (k, v) => { try { localStorage.setItem(k, v); } catch (e) { } } };
  // o jogo inteiro agora é no estilo Rush (Free Fire): não existe mais o modo Realista
  const rushSel = () => true; LS.set('dzStyle', 'rush');
  window.DZRUSH = false;                       // ligado só DURANTE uma partida do Rush
  { const st = document.createElement('style'); st.textContent = 'body.dzrush #cross{font-size:0;width:5px;height:5px;border-radius:50%;background:#fff;box-shadow:0 0 0 1px rgba(0,0,0,.55),0 0 3px rgba(0,0,0,.5);text-shadow:none}'; document.head.appendChild(st); } // Rush: mira é um pontinho
  window.dzRushSel = rushSel;

  // ---------- configurações (sensibilidade estilo Free Fire) ----------
  const DEF = { g: 70, rd: 60, s2: 55, s8: 40, ol: 80 };
  const RC = () => { if (typeof CFG === 'undefined') return DEF; if (!CFG.rush || !CFG.rush.__ok) { CFG.rush = Object.assign({}, DEF, CFG.rush || {}); Object.defineProperty(CFG.rush, '__ok', { value: 1, enumerable: false }); } return CFG.rush; }; // um objeto só: o que o controle muda é o que vale
  const k = v => .25 + v / 100 * 1.75;          // 0..100 -> 0,25x..2x

  // ---------- início/fim de partida ----------
  // liga o Rush ao SAIR do lobby (qualquer forma de começar a partida) e desliga ao voltar
  let lastMode = 'lobby';
  setInterval(() => { try {
    if (lastMode === 'lobby' && mode !== 'lobby') window.DZRUSH = rushSel();
    if (mode === 'lobby') { window.DZRUSH = false; FL.on = 0; FL.y = FL.p = 0; }
    document.body.classList.toggle('dzrush', !!window.DZRUSH);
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
    try { for (const x of (window.DZXT || [])) if (!x.ref.dead && (!x.net || (window.dzTrnZone && dzTrnZone() === 'vila'))) L.push(x); } catch (e) { } // bonecos do treino e jogadores da Vila de Treino
    return L;
  }
  const posOf = t => { const r = t.ref; return { x: r.x, z: r.z, y: t.bot ? TERH(r.x, r.z) : (r.dy != null ? r.dy : TERH(r.x, r.z)), cr: r.cr || 0, dead: r.dead }; };
  const wrapA = a => { while (a > Math.PI) a -= 2 * Math.PI; while (a < -Math.PI) a += 2 * Math.PI; return a; };

  // ---------- trava de mira estilo Free Fire ----------
  // Igual ao Free Fire:
  //  - TOCOU NO BOTÃO DE TIRO com a mira perto do inimigo (uns 60 cm do corpo, um pouco mais de longe): a mira COLA no corpo
  //    e segue o inimigo andando, a cada quadro.
  //  - PUXOU O BOTÃO PARA CIMA: a mira sobe e PARA NA CABEÇA (capa) — puxar demais não passa da cabeça — e o tiro sai.
  //    Pistola / sniper / escopeta: 1 tiro por puxada (desça um pouco o dedo e puxe de novo). Fuzil: vai atirando colado.
  //  - O dedo do botão de tiro NÃO tira a mira do inimigo. Para soltar: passar o OUTRO dedo na tela para o lado,
  //    ou soltar o botão de tiro.
  const AS = { t: null, head: 0, sx: 0 }; window.DZAS = AS;
  const NEAR = .6;                                  // raio em metros em volta do corpo do inimigo
  const hHead = q => q.cr > .5 ? 1.2 : 1.6, hBody = q => q.cr > .5 ? .7 : 1.05;
  const _d = new T.Vector3();
  function rayTo(q) { // distância (metros) entre a linha da mira e o corpo do inimigo
    const o = cam.position; cam.getWorldDirection(_d); const dr = _d;
    const hh = Math.hypot(dr.x, dr.z) || 1e-6, d = ((q.x - o.x) * dr.x + (q.z - o.z) * dr.z) / hh; if (d <= 0) return { m: 1e9, d: 0 };
    const lat = Math.hypot(o.x + dr.x / hh * d - q.x, o.z + dr.z / hh * d - q.z);
    const top = q.y + hHead(q) + .2, bot = q.y;
    const yy = o.y + dr.y / hh * d, vy = yy > top ? yy - top : yy < bot ? bot - yy : 0;
    return { m: Math.hypot(lat, vy), d };
  }
  function grab() { // procura o inimigo mais perto da mira; cola no corpo se achar
    let best = null; const W = WS[wp];
    for (const tq of targets()) { const q = posOf(tq); const r = rayTo(q);
      if (r.d < .8 || r.d > Math.min(W ? W.rg : 150, 160)) continue;
      if (r.m > NEAR + r.d * .012) continue;
      let blk = false; try { blk = blocked(cam.position.x, cam.position.y, cam.position.z, q.x, q.y + 1.3, q.z); } catch (e) { } if (blk) continue;
      if (!best || r.m < best.m) best = { q: tq, m: r.m };
    }
    if (best) { AS.t = best.q; AS.head = 0; AS.sx = 0; }
    return !!best;
  }
  function release() { AS.t = null; AS.head = 0; AS.sx = 0; }
  // corrige a mira olhando para onde a câmera REALMENTE aponta (câmera de ombro): fica exatamente em cima do ponto
  function aimAt(k) {
    const q = posOf(AS.t), o = cam.position; cam.getWorldDirection(_d);
    const tx = q.x - o.x, tz = q.z - o.z, ty = q.y + (AS.head ? hHead(q) : hBody(q)) - o.y, hz = Math.hypot(tx, tz) || 1e-6;
    const ey = wrapA(Math.atan2(tx, tz) - Math.atan2(_d.x, _d.z));
    const ep = Math.atan2(ty, hz) - Math.atan2(_d.y, Math.hypot(_d.x, _d.z) || 1e-6);
    yaw += ey * k; pit = Math.max(-.25, Math.min(.85, pit - ep * k));
  }
  let lastT = 0;
  function assist(now) {
    const dt = Math.min(.05, (now - lastT) / 1000 || 0); lastT = now;
    if (!AS.t) return;
    if (!window.DZRUSH || mode !== 'ground' || !wp || FL.on || PD.id == null) { release(); return; }
    const q = posOf(AS.t); if (q.dead) { release(); return; }
    let blk = false; try { blk = blocked(cam.position.x, cam.position.y, cam.position.z, q.x, q.y + 1.3, q.z); } catch (e) { } if (blk) { release(); return; }
    aimAt(Math.min(1, dt * (AS.head ? 28 : 20)));   // colado: segue o inimigo a cada quadro
  }
  // ---------- sensibilidade + olhadinha (entrada do dedo) ----------
  const FL = { on: 0, y: 0, p: 0 }; window.DZFL = FL;
  const _look = look;
  look = function (dx, dy) {
    if (!window.DZRUSH || mode !== 'ground') return _look(dx, dy);
    const C = RC(); let m;
    if (FL.on) { m = k(C.ol); FL.y -= dx * .006 * m * (CFG.sens || 1); FL.p = Math.max(-.5, Math.min(.6, FL.p + dy * .004 * m * (CFG.sens || 1))); return; }
    if (adk > .5) m = k(scp === 3 ? C.s8 : scp === 2 ? C.s2 : C.rd); else m = k(C.g);
    if (AS.t) {
      if (PD.mv) return;                              // dedo do botão de tiro: não tira a mira do inimigo
      AS.sx += Math.abs(dx);                          // outro dedo na tela: passar para o lado solta
      if (Math.abs(dx) > 12 || AS.sx > 22) { release(); return _look(dx * m, dy * m); }
      return;
    }
    if (PD.mv && PD.id != null) {                     // dedo do tiro passando perto do inimigo: cola
      _look(dx * m, dy * m); if (grab()) { PD.vy = 0; } return;
    }
    return _look(dx * m, dy * m);
  };
  // com a mira colada, o tiro sai exatamente no ponto (corpo ou cabeça) e sem dispersão
  const _q0 = new T.Quaternion();
  try { const _fi = fire; fire = function (a, b) {
    if (!window.DZRUSH || !AS.t || mode !== 'ground') return _fi(a, b);
    const q = posOf(AS.t); if (q.dead) return _fi(a, b);
    const a0 = ads; ads = 1; _q0.copy(cam.quaternion); cam.lookAt(q.x, q.y + (AS.head ? hHead(q) : hBody(q)), q.z);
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
  eye.style.cssText = 'position:fixed;right:max(12px,env(safe-area-inset-right));top:calc(env(safe-area-inset-top,0px) + 124px);width:clamp(38px,9vh,46px);height:clamp(38px,9vh,46px);border-radius:50%;border:2px solid rgba(255,255,255,.55);background:rgba(20,24,28,.45);color:#fff;z-index:12;display:none;align-items:center;justify-content:center;touch-action:none';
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

  // botão de tiro no Rush
  const FB = () => [document.getElementById('bf'), document.getElementById('bf2')].filter(Boolean);
  const PD = { id: null, x: 0, y: 0, vy: 0, pend: 0, tm: 0, arm: 1, cm: -1, capa: 0, mv: 0 };
  const semi = () => wp !== 'rifle';
  function capa() { // mira na cabeça + tiro
    PD.arm = 0; PD.pend = 0; clearTimeout(PD.tm); AS.head = 1;
    if (semi()) { const s_ = slots[cur]; PD.cm = s_ ? s_.mag : -1; PD.capa = 1; firing = 0; try { relShot(); } catch (er) { } }
    else firing = 1;
  }
  document.addEventListener('pointerdown', e => {
    if (!FB().some(b => b === e.target || b.contains(e.target))) return;
    if (!window.DZRUSH || mode !== 'ground' || !wp) { PD.pend = 0; PD.id = null; clearTimeout(PD.tm); return; } // sem arma: o botão dá soco normal
    PD.id = e.pointerId; PD.x = e.clientX; PD.y = e.clientY; PD.vy = 0; PD.pend = 1; PD.arm = 1; PD.capa = 0;
    release(); grab();                                 // tocou no tiro perto do inimigo: cola no corpo
    clearTimeout(PD.tm); PD.tm = setTimeout(() => { if (PD.pend && PD.id === e.pointerId) { PD.pend = 0; firing = 1; } }, semi() ? 230 : 0); // pistola/sniper: dá tempo de puxar antes do tiro; fuzil: atira na hora no corpo
  }, true);
  document.addEventListener('pointerdown', e => { if (PD.pend && PD.id === e.pointerId) firing = 0; }); // segura o tiro um instante (dá tempo de puxar)
  document.addEventListener('pointermove', e => {
    if (PD.id == null || e.pointerId !== PD.id) return;
    PD.mv = 1;                                         // o look() desta mexida é do dedo do tiro
    const dy = e.clientY - PD.y; PD.x = e.clientX; PD.y = e.clientY;
    if (!AS.t) { if (PD.pend && dy < -9) { PD.pend = 0; clearTimeout(PD.tm); if (semi()) { PD.arm = 0; try { relShot(); } catch (er) { } } else firing = 1; } return; }
    PD.vy += dy;
    if (PD.arm) { if (PD.vy > 0) PD.vy = 0; if (PD.vy < -9) { PD.vy = 0; capa(); } }       // puxou para cima: capa
    else { if (PD.vy < 0) PD.vy = 0; if (PD.vy > 12) { PD.vy = 0; PD.arm = 1; AS.head = 0; } } // desceu: volta ao corpo, arma outra capa
  }, true);
  document.addEventListener('pointermove', () => { PD.mv = 0; });
  const pUp = e => { if (e.pointerId !== PD.id) return;
    if (PD.capa) { PD.capa = 0; const s_ = slots[cur]; if (s_ && s_.mag === PD.cm) setTimeout(() => { try { relShot(); } catch (er) { } }, 0); }
    if (PD.pend) { PD.pend = 0; clearTimeout(PD.tm); try { relShot(); } catch (er) { } }
    PD.id = null; PD.mv = 0; setTimeout(() => { if (PD.id == null) release(); }, 80); };
  document.addEventListener('pointerup', pUp, true); document.addEventListener('pointercancel', pUp, true);
  // laço da assistência
  // roda DENTRO do quadro do jogo, antes da câmera ser posicionada
  const _lbR = window.loopBody; window.loopBody = function (t) { try { assist(t); } catch (e) { } return _lbR.apply(this, arguments); };

  // ---------- tela de configurações: seção Modo Rush ----------
  function settings() {
    const qr = $('cQ') && $('cQ').closest('.row'); if (!qr || $('dzRushCfg')) return;
    try { const ar = $('cAuto') && $('cAuto').closest('.row'); if (ar) ar.style.display = 'none'; } catch (e) { } // "mirar ao atirar" não existe mais (o botão de tiro não abre a mira)
    const box = document.createElement('div'); box.id = 'dzRushCfg';
    box.innerHTML = '<p class="sm" style="margin:12px 0 4px"><b>Sensibilidade</b> <span style="opacity:.7">(mira, miras e olhadinha)</span></p>' +
      [['g', 'Sensibilidade geral'], ['rd', 'Ponto vermelho / holográfica'], ['s2', 'Mira 2x'], ['s8', 'Mira AWM (8x)'], ['ol', 'Olhadinha']].map(([id, l]) =>
        '<div class="row" style="display:flex;align-items:center;gap:10px"><span style="flex:1">' + l + '</span><input type="range" min="0" max="100" step="1" data-rs="' + id + '" style="width:44%;accent-color:#f0a91c"><b data-rv="' + id + '" style="width:34px;text-align:right">0</b></div>').join('') +
      '<button type="button" id="dzRushRst" style="margin-top:6px">Restaurar padrão</button>';
    // aba própria "Modo Rush" na tela de configurações (abas do lado)
    const tabs = document.querySelector('.dz2 .dzTabs');
    if (tabs) {
      const body = tabs.parentNode, tb = document.createElement('button'), pane = document.createElement('div');
      tb.textContent = 'Sensibilidade'; pane.className = 'dzPane'; pane.appendChild(box); tabs.appendChild(tb); body.appendChild(pane);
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
