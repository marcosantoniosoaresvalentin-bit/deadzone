/* Deadzone · features/squad-hud.js
 * Contra Squad e Duelo (Realista e Rush):
 *  - fase de compras de 10 s, com relógio de verdade (não atrasa quando o celular pesa);
 *  - UM timer só, no placar do topo (estilo Free Fire, no visual do Deadzone):
 *      sua equipe | RODADA · tempo | equipe inimiga, com pontos e quem está vivo;
 *  - moedas sempre visíveis no topo, durante toda a partida;
 *  - área de espera com bordas AMARELAS (chão + paredes + faíscas), na altura certa do chão das arenas.
 */
(function () {
  if (typeof sqApply !== 'function' || typeof PD === 'undefined') return;
  const BUY = 10;
  const css = document.createElement('style'); css.textContent = `
body.dzsq #sqh,body.dzsq #dzzone,body.dzsq #dzCmp,body.dzsq #dzCmpV{display:none!important}
#dzSQ{position:fixed;top:calc(env(safe-area-inset-top,0px) + 4px);left:50%;transform:translateX(-50%);z-index:7;display:none;align-items:stretch;pointer-events:none;font-family:system-ui,sans-serif;color:#fff;filter:drop-shadow(0 3px 8px rgba(0,0,0,.45))}
#dzSQ .sd{display:flex;align-items:center;gap:5px;padding:0 8px;min-width:58px;background:linear-gradient(180deg,rgba(18,24,30,.86),rgba(8,12,16,.8))}
#dzSQ .sd.me{clip-path:polygon(7px 0,100% 0,100% 100%,0 100%);justify-content:flex-end;border-bottom:2px solid #4fb3ff}
#dzSQ .sd.op{clip-path:polygon(0 0,calc(100% - 7px) 0,100% 100%,0 100%);border-bottom:2px solid #ff5048}
#dzSQ .sc{font:italic 900 17px/1 Impact,Haettenschweiler,"Arial Black",sans-serif;min-width:13px;text-align:center}
#dzSQ .me .sc{color:#7cc8ff}#dzSQ .op .sc{color:#ff7a70}
#dzSQ .pp{display:flex;gap:2px}#dzSQ .pp i{width:4px;height:10px;border-radius:2px;background:rgba(255,255,255,.18);transform:skewX(-12deg)}
#dzSQ .me .pp i.on{background:#4fb3ff}#dzSQ .op .pp i.on{background:#ff5048}
#dzSQ .md{position:relative;min-width:62px;padding:2px 9px 3px;text-align:center;background:linear-gradient(180deg,#2a2f35,#14181c);border:1px solid rgba(255,201,51,.55);border-top:0;clip-path:polygon(0 0,100% 0,calc(100% - 6px) 100%,6px 100%)}
#dzSQ .rd{font:800 7px/1 system-ui;letter-spacing:.14em;color:#ffc933}
#dzSQ .tm{font:italic 900 17px/1.05 Impact,Haettenschweiler,"Arial Black",sans-serif;letter-spacing:1px;font-variant-numeric:tabular-nums}
#dzSQ .lb{font:800 7px/1 system-ui;letter-spacing:.1em;color:#d7dde3}
#dzSQ.hot .tm{color:#ffc933}#dzSQ.warn .lb{color:#ff6a5a}
#dzSQ .co{position:absolute;left:calc(100% + 6px);top:5px;display:flex;align-items:center;gap:4px;padding:2px 8px 2px 3px;border-radius:11px;background:rgba(8,12,16,.78);border:1px solid rgba(255,201,51,.5);font:900 11px/1 system-ui;color:#ffd65c;white-space:nowrap}
#dzSQ .co b{display:inline-block;width:13px;height:13px;border-radius:50%;background:radial-gradient(circle at 35% 30%,#fff3b0,#ffc933 45%,#c7860c);box-shadow:inset 0 -2px 0 rgba(0,0,0,.25);font:900 8px/13px system-ui;color:#7a4a00;text-align:center}
#dzSQ .co.bump{animation:dzco .5s}@keyframes dzco{40%{transform:scale(1.18)}}`;
  document.head.appendChild(css);
  const H = document.createElement('div'); H.id = 'dzSQ';
  H.innerHTML = '<div class="sd me"><div class="pp"></div><div class="sc">0</div></div><div class="md"><div class="rd">RODADA 1</div><div class="tm">0:10</div><div class="lb">COMPRAS</div></div><div class="sd op"><div class="sc">0</div><div class="pp"></div></div><div class="co"><b>$</b><span>0</span></div>';
  document.body.appendChild(H);
  const q = s => H.querySelector(s);
  const E = { meS: q('.me .sc'), opS: q('.op .sc'), meP: q('.me .pp'), opP: q('.op .pp'), rd: q('.rd'), tm: q('.tm'), lb: q('.lb'), co: q('.co'), cv: q('.co span') };
  const fmt = s => { s = Math.max(0, Math.ceil(s)); return Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0'); };
  const money = n => String(Math.max(0, n | 0)).replace(/\B(?=(\d{3})+(?!\d))/g, '.');

  // ---------- fase de compras de 10 s com relógio real ----------
  const _ap = sqApply;
  sqApply = function (m, fc) {
    if (m && m.st === 'buy' && m.tt > BUY) m.tt = BUY;
    const S = SQ, v0 = S ? S.ver : -1;
    const r = _ap.apply(this, arguments);
    try {
      if (S && (m.st === 'buy' || m.st === 'end')) {
        const nd = Date.now() + Math.max(0, m.tt) * 1000;
        if (S.ver !== v0 || !S.dl || S.dlSt !== m.st || Math.abs(nd - S.dl) > 1500) { S.dl = nd; S.dlSt = m.st; }
      }
    } catch (e) { }
    return r;
  };
  try { const _ss = sqSet; sqSet = function (st, w) { const r = _ss.apply(this, arguments); try { if (st === 'buy' && SQ && SQ.lm) { SQ.lm.tt = Math.min(SQ.lm.tt, BUY); } } catch (e) { } return r; }; } catch (e) { }

  // ---------- área de espera amarela ----------
  const Y = 0xffb800;
  try {
    PD.forEach(g => {
      if (g.userData.dzY) return; g.userData.dzY = 1;
      const fm = new T.MeshBasicMaterial({ color: Y, transparent: true, opacity: .34, depthWrite: false, side: T.DoubleSide, polygonOffset: true, polygonOffsetFactor: -2 });
      g.children[0].material = fm; g.children[0].position.y = .06; g.children[0].visible = false; // sem chão pintado: só as laterais
      g.children[1].visible = false;
      g.children[2].material.color.set(0xffc400); g.children[2].material.blending = T.NormalBlending; g.children[2].material.size = .08; g.children[2].visible = false;
      // faixa forte no chão em volta (borda)
      const em = new T.MeshBasicMaterial({ color: Y, transparent: true, opacity: .95, depthWrite: false, side: T.DoubleSide, polygonOffset: true, polygonOffsetFactor: -3 });
      for (const [w, d, x, z] of [[12.3, .18, 0, -1.5], [12.3, .18, 0, 1.5], [.5, 3, -6.05, 0], [.5, 3, 6.05, 0]]) { const e = new T.Mesh(new T.PlaneGeometry(w, d), em); e.rotation.x = -Math.PI / 2; e.position.set(x, .08, z); g.add(e); }
      // paredes amarelas (mais fortes embaixo, somem em cima)
      const cv = document.createElement('canvas'); cv.width = 4; cv.height = 64; const x2 = cv.getContext('2d'), l = x2.createLinearGradient(0, 0, 0, 64);
      l.addColorStop(0, 'rgba(255,255,255,0)'); l.addColorStop(.55, 'rgba(255,255,255,.35)'); l.addColorStop(1, 'rgba(255,255,255,1)'); x2.fillStyle = l; x2.fillRect(0, 0, 4, 64);
      const wm = new T.MeshBasicMaterial({ color: Y, transparent: true, opacity: .6, depthWrite: false, side: T.DoubleSide, alphaMap: new T.CanvasTexture(cv) });
      for (const [w, x, z, ry] of [[12, 0, -1.5, 0], [12, 0, 1.5, 0], [3, -6, 0, Math.PI / 2], [3, 6, 0, Math.PI / 2]]) {
        const p = new T.Mesh(new T.PlaneGeometry(w, .9), wm); p.position.set(x, .45, z); p.rotation.y = ry; p.frustumCulled = false; g.add(p);
      }
      g.userData.wm = wm;
    });
  } catch (e) { }

  // ---------- laço ----------
  let lastM = null, lt = performance.now();
  setInterval(() => {
    const S = (typeof SQ !== 'undefined') ? SQ : null, on = !!(S && !MPDONE && mode !== 'lobby' && S.st !== 'wait');
    document.body.classList.toggle('dzsq', on); H.style.display = on ? 'flex' : 'none';
    const now = performance.now(), dt = Math.min(.2, (now - lt) / 1000); lt = now;
    if (!on) { lastM = null; return; }
    // relógio real da fase
    if ((S.st === 'buy' || S.st === 'end') && S.dl) S.t = Math.max(0, (S.dl - Date.now()) / 1000);
    // área amarela no chão de verdade + faíscas subindo
    try { for (const g of PD) if (g.visible) { g.position.y = TERH(g.position.x, g.position.z); g.scale.set(.85, 1, 1.4); } if (PD[0].visible || PD[1].visible) { padTick(dt); if (PD[0].userData.wm) PD[0].userData.wm.opacity = PD[1].userData.wm.opacity = .5 + .15 * Math.sin(now / 180); } } catch (e) { }
    // placar
    const mt = S.mt, cap = S.teamCap || 4, a0 = typeof sqAl === 'function' ? sqAl(mt) : 0, a1 = typeof sqAl === 'function' ? sqAl(1 - mt) : 0;
    E.meS.textContent = mt === 0 ? S.rs : S.bs; E.opS.textContent = mt === 0 ? S.bs : S.rs;
    const pips = (el, n) => { if (el.childElementCount !== cap) el.innerHTML = '<i></i>'.repeat(cap); [...el.children].forEach((c, i) => c.classList.toggle('on', i < n)); };
    pips(E.meP, a0); pips(E.opP, a1);
    E.rd.textContent = 'RODADA ' + (S.r || 1);
    let t = 0, lb = '', hot = 0, warn = 0;
    if (S.st === 'buy') { t = S.t; lb = 'COMPRAS'; hot = 1; }
    else if (S.st === 'end') { t = S.t; lb = 'PRÓXIMA RODADA'; }
    else if (S.st === 'live') {
      const e = S.zt0 ? (Date.now() - S.zt0) / 1000 : 0, HOLD = 20, SH = 75;
      if (e < HOLD) { t = HOLD - e; lb = 'ZONA FECHA'; } else if (e < HOLD + SH) { t = HOLD + SH - e; lb = 'ZONA FECHANDO'; hot = 1; } else { t = 0; lb = 'ZONA FINAL'; hot = 1; }
      try { const Z = sqZone(S); if (!S.meDead && Math.hypot(P.x - Z.x, P.z - Z.z) > Z.r) { lb = 'FORA DA ZONA'; warn = 1; } } catch (e) { }
    } else lb = '';
    E.tm.textContent = fmt(t); E.lb.textContent = lb; H.classList.toggle('hot', !!hot); H.classList.toggle('warn', !!warn);
    // moedas
    if (S.m !== lastM) { if (lastM != null && S.m > lastM) { E.co.classList.remove('bump'); void E.co.offsetWidth; E.co.classList.add('bump'); } lastM = S.m; E.cv.textContent = money(S.m); }
  }, 100);
  // o texto "Fase de compras" do centro some (o timer do topo já mostra)
  try { const _s = say; say = function (t, s) { if (/Fase de compras/.test(t || '')) return; return _s.apply(this, arguments); }; } catch (e) { }
})();
