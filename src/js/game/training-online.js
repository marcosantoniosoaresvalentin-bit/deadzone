/* Deadzone · game/training-online.js
 * VILA DE TREINO ONLINE: todo mundo que estiver na Vila de Treino (modo Rush) se encontra e troca tiro.
 *  - cada jogador manda posição/arma 10x por segundo pelo servidor online (MQTT, o mesmo das salas);
 *  - quem acerta manda o dano para quem levou (cabeça conta em dobro); morreu, volta em outro ponto da Vila;
 *  - som do tiro dos outros, contador de jogadores online e aviso de abate.
 * Só vale dentro da Vila de Treino (game/training-rush.js chama join/leave).
 */
(function () {
  const TP = 'dz3d/v1/trn/', ID = Math.random().toString(36).slice(2, 10);
  const nm = () => { try { const u = JSON.parse(localStorage.getItem('deadzone_current_user') || 'null'); return String(localStorage.getItem('deadzone_player_name') || (u && u.name) || 'Jogador').slice(0, 18); } catch (e) { return 'Jogador'; } };
  let c = null, on = false, ROOM = '', sendT = 0, lpx = 0, lpz = 0, kills = 0, deadUntil = 0;
  const ENT = {}; const XT = window.DZXT = window.DZXT || [];
  const css = document.createElement('style'); css.textContent = `
#dzTrnOn{position:fixed;left:max(10px,env(safe-area-inset-left));top:calc(env(safe-area-inset-top,0px) + 46px);z-index:20;display:none;padding:4px 10px;border-radius:5px;background:rgba(8,12,16,.7);border:1px solid rgba(255,201,51,.45);font:800 11px/1.3 system-ui;color:#fff;pointer-events:none}
#dzTrnOn b{color:#7dff8a}#dzTrnOn i{font-style:normal;color:#ffc933}
#dzTrnKO{position:fixed;left:50%;top:30%;transform:translateX(-50%);z-index:21;display:none;padding:8px 18px;border-radius:6px;background:rgba(120,20,20,.75);font:italic 900 18px/1.2 Impact,Haettenschweiler,"Arial Black",sans-serif;color:#fff;text-align:center;pointer-events:none}`;
  document.head.appendChild(css);
  const HUD = document.createElement('div'); HUD.id = 'dzTrnOn'; document.body.appendChild(HUD);
  const KO = document.createElement('div'); KO.id = 'dzTrnKO'; document.body.appendChild(KO);
  const zone = () => (window.dzTrnZone ? dzTrnZone() : null);

  function drop(id) { const e = ENT[id]; if (!e) return; try { sc.remove(e.g); } catch (er) { } const i = XT.findIndex(x => x.ref === e); if (i >= 0) XT.splice(i, 1); delete ENT[id]; }
  function pub(t, m, q) { try { if (c && c.connected) c.publish(TP + t, JSON.stringify(m), { qos: q || 0 }); } catch (e) { } }
  function conn() {
    if (c || !window.mqtt) return;
    c = mqtt.connect('wss://broker.emqx.io:8084/mqtt', { clientId: 'dztrn_' + ID, reconnectPeriod: 2500, keepalive: 20 });
    c.on('connect', () => { if (ROOM) subRoom(ROOM); c.subscribe(TP + 'h/' + ID, { qos: 1 }); c.subscribe(TP + 'k/' + ID, { qos: 1 }); });
    c.on('message', (tp, pl) => { let m; try { m = JSON.parse(pl.toString()); } catch (e) { return; } let k = tp.slice(TP.length); if (ROOM && k.startsWith(ROOM + '/')) k = k.slice(ROOM.length + 1); else if (!/^[hk]\//.test(k)) return; try { rx(k, m); } catch (e) { } });
  }
  function subRoom(r) { try { c.subscribe(TP + r + '/s/+'); c.subscribe(TP + r + '/f/+'); } catch (e) { } }
  function unsubRoom(r) { try { c.unsubscribe(TP + r + '/s/+'); c.unsubscribe(TP + r + '/f/+'); } catch (e) { } }
  const rpub = (t, m, q) => pub(ROOM + '/' + t, m, q);
  function rx(k, m) {
    if (!on || !m) return;
    if (m.n != null) m.n = String(m.n).replace(/[<>&"'`]/g, '').slice(0, 18);
    if (k.startsWith('s/')) {
      const id = k.slice(2); if (id === ID) return;
      if (m.bye) { drop(id); return; }
      let e = ENT[id];
      if (!e) { e = ENT[id] = mkEnt(-1); e.rem = 1; e.id = id; e.x = e.tx = m.x; e.z = e.tz = m.z; XT.push({ ref: e, bot: 0, net: 1 }); }
      e.nm = m.n; e.tx = m.x; e.tz = m.z; e.ty = m.r; e.mv = m.mv; e.py = m.y > TERH(m.x, m.z) + .4 ? m.y : 0; e.gy = m.y; if (m.s != null) e.pst = m.s; e.jy = 0; e.v = m.v; e.last = performance.now();
      try { ghArm(e, m.w || null); } catch (er) { }
      if (m.d && !e.dead) { e.dead = 1; e.dt = 0; } else if (!m.d && e.dead) { e.dead = 0; try { reviveEnt(e); } catch (er) { } }
      return;
    }
    if (k.startsWith('f/')) { const e = ENT[k.slice(2)]; if (!e) return; e.kk = 1; try { const d = Math.hypot(e.x - P.x, e.z - P.z); if (window.gunSnd) gunSnd(m.v || e.v, m.w || e.w, d, typeof panOf === 'function' ? panOf(e.x, e.z) : 0, 0); } catch (er) { } return; }
    if (k === 'h/' + ID) { // levei um tiro
      if (ROOM !== 'vila' || zone() !== 'vila' || performance.now() < deadUntil) return;
      hp -= m.d; try { const e = ENT[m.from]; if (e) pingDir(e.x, e.z, 'hit'); } catch (er) { }
      if (hp <= 0) { // morri: aviso, volto em outro lugar
        hp = 100; deadUntil = performance.now() + 2500; pub('k/' + m.from, { by: ID, n: nm(), h: m.h ? 1 : 0 }, 1);
        KO.innerHTML = 'ABATIDO POR<br>' + String(m.n || 'Jogador').replace(/[<>&]/g, ''); KO.style.display = 'block'; setTimeout(() => KO.style.display = 'none', 2200);
        try { window.dzTrnRespawn && dzTrnRespawn(); } catch (er) { }
      }
      return;
    }
    if (k === 'k/' + ID) { kills++; try { feedKill('Você', String(m.n || 'Jogador'), wp && WS[wp] ? WS[wp].n : ''); } catch (er) { } return; }
  }
  // meu tiro: acerta os outros jogadores da Vila
  window.addEventListener('load', () => {
    if (!window.DZW) return; const _s = DZW.shoot;
    DZW.shoot = function (o, dr, maxT) {
      const r = _s ? _s.apply(this, arguments) : 0;
      try {
        if (on && ROOM === 'hub') { const s_ = cur >= 0 ? slots[cur] : null; rpub('f/' + ID, { w: wp, v: s_ && s_.v }); }
        if (on && ROOM === 'vila' && zone() === 'vila') {
          const s_ = cur >= 0 ? slots[cur] : null; rpub('f/' + ID, { w: wp, v: s_ && s_.v });
          let best = null, bt = (maxT || 200) + .2, bh = 0;
          for (const id in ENT) { const e = ENT[id]; if (e.dead) continue; const t = capT(o, dr, e.x, e.dy != null ? e.dy : TERH(e.x, e.z), e.z, e.cr, (maxT || 200) + 1, 0); if (t < bt) { bt = t; best = e; bh = capHead; } }
          if (best && !blocked(o.x, o.y, o.z, o.x + dr.x * (bt - .3), o.y + dr.y * (bt - .3), o.z + dr.z * (bt - .3))) {
            let dm = 20; try { dm = wDmg(WS[wp].d, bt, bh); } catch (e) { }
            try { hitFx(o.x + dr.x * bt, o.y + dr.y * bt, o.z + dr.z * bt, dm, bh, 0); } catch (e) { }
            pub('h/' + best.id, { from: ID, n: nm(), d: dm, h: bh }, 1);
          }
        }
      } catch (e) { }
      return r;
    };
  });
  window.dzTrnNet = {
    join(r) { r = r || 'vila'; if (on && ROOM === r) return; if (on) this.leave(); ROOM = r; on = true; conn(); if (c && c.connected) subRoom(r); HUD.style.display = 'block'; },
    leave() { if (on) { rpub('s/' + ID, { id: ID, bye: 1 }); if (c) unsubRoom(ROOM); } on = false; ROOM = ''; for (const id in ENT) drop(id); HUD.style.display = 'none'; },
    count: () => Object.keys(ENT).length + 1,
    hit(e, dm, head) { if (!on || ROOM !== 'vila' || !e || !e.id) return; pub('h/' + e.id, { from: ID, n: nm(), d: dm, h: head ? 1 : 0 }, 1); }
  };
  // quadro a quadro: desenha os outros e manda a minha posição
  let lastT = 0;
  const _lb = window.loopBody;
  window.loopBody = function (t) {
    const dt = Math.min(.05, (t - lastT) / 1000 || 0); lastT = t; _lb(t);
    if (!on) return;
    if (!window.DZRTRAIN || mode === 'lobby' || !zone()) { window.dzTrnNet.leave(); return; } if (zone() !== ROOM) { window.dzTrnNet.join(zone()); return; }
    try {
      const now = performance.now();
      for (const id in ENT) { const e = ENT[id]; if (now - (e.last || 0) > 6000) { drop(id); continue; } entDraw(e, dt, Math.hypot(e.x - P.x, e.z - P.z)); }
      if (typeof st !== 'undefined' && st !== window.__trnLst) { window.__trnLst = st; sendT = 0; } sendT -= dt; if (sendT <= 0) { sendT = .1; const mv = Math.hypot(P.x - lpx, P.z - lpz) > .02 ? 1 : 0; lpx = P.x; lpz = P.z; const s_ = cur >= 0 ? slots[cur] : null;
        rpub('s/' + ID, { id: ID, n: nm(), x: +P.x.toFixed(2), y: +P.y.toFixed(2), z: +P.z.toFixed(2), r: +pl.rotation.y.toFixed(2), mv, w: wp || null, v: s_ && s_.v, s: typeof st !== 'undefined' ? st : 0, d: now < deadUntil ? 1 : 0 }); }
      const n = Object.keys(ENT).length + 1;
      HUD.innerHTML = '<b>●</b> ' + (ROOM === 'hub' ? 'SALA DE TREINO' : 'VILA') + ' · ' + n + ' jogador' + (n > 1 ? 'es' : '') + (ROOM === 'vila' ? ' · <i>' + kills + ' abate' + (kills === 1 ? '' : 's') + '</i>' : '');
    } catch (e) { }
  };
})();
