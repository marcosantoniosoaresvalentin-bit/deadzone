/* Deadzone · features/loot-zone.js
 * ZONA DE LOOT MELHOR: a cada partida do Battle Royale, um lugar do mapa (cidade, vila ou local especial) é sorteado
 * e recebe loot de nível alto a mais. Ele aparece em AMARELO no minimapa e no mapa grande.
 * No online todos sorteiam o mesmo lugar (usa a semente da partida).
 */
(function () {
  let LZ = null, seed = null;
  const places = () => {
    const L = [];
    try { for (const t of TOWNS) L.push({ n: t.n, x0: t.x0, x1: t.x1, z0: t.z0, z1: t.z1 }); } catch (e) { }
    try { for (const s of SITES) if (s.id !== 'praia') L.push({ n: s.n, x0: s.x0, x1: s.x1, z0: s.z0, z1: s.z1 }); } catch (e) { }
    return L;
  };
  function pick() {
    const L = places(); if (!L.length) return null;
    let r = Math.random(); if (seed != null) { let s = (seed ^ 0x5bd1e995) >>> 0; s = (s * 1664525 + 1013904223) >>> 0; r = s / 4294967296; }
    const p = L[Math.floor(r * L.length)], x = (p.x0 + p.x1) / 2, z = (p.z0 + p.z1) / 2, rad = Math.max(p.x1 - p.x0, p.z1 - p.z0) / 2 + 25;
    return { n: p.n, x, z, r: rad, p };
  }
  function enrich(Z) { // loot de nível alto a mais nos pontos de loot de dentro do lugar
    let n = 0;
    try { for (const sp of (window.DZLS || LS)) { if (n >= 18) break; if (Math.hypot(sp.x - Z.x, sp.z - Z.z) > Z.r) continue; spawnSpot(Object.assign({}, sp, { rich: 1 })); n++; } } catch (e) { }
    Z.n_ = n;
  }
  // a semente da partida online (todos sorteiam o mesmo lugar)
  for (const f of ['clStart']) if (typeof window[f] === 'function') { const o = window[f]; window[f] = function (ids, mid, sd) { seed = sd >>> 0; return o.apply(this, arguments); }; }
  if (typeof window.startGame === 'function') {
    const _sg = window.startGame;
    window.startGame = function () {
      const r = _sg.apply(this, arguments);
      try { if (!window.DZRTRAIN && !window.DZTRAIN) { LZ = pick(); if (LZ) enrich(LZ); window.DZLOOTZ = LZ; } } catch (e) { }
      seed = null; return r;
    };
  }
  const on = () => LZ && typeof mode !== 'undefined' && mode !== 'lobby' && !window.DZAR_ON;
  // minimapa: círculo amarelo
  const _mm = window.dzMMExtra;
  window.dzMMExtra = function (mx, X, Z, ra) {
    try { if (_mm) _mm.apply(this, arguments); } catch (e) { }
    try { if (!on()) return; const k = X(1) - X(0); mx.save(); mx.fillStyle = 'rgba(255,201,51,.18)'; mx.strokeStyle = 'rgba(255,201,51,.95)'; mx.lineWidth = 2; mx.beginPath(); mx.arc(X(LZ.x), Z(LZ.z), Math.max(6, LZ.r * k), 0, 7); mx.fill(); mx.stroke(); mx.restore(); } catch (e) { }
  };
  // mapa grande: círculo amarelo + nome
  const _wm = window.dzWMExtra;
  window.dzWMExtra = function (g, X, Y, d) {
    try { if (_wm) _wm.apply(this, arguments); } catch (e) { }
    try { if (!on()) return; const k = X(1) - X(0), cx = X(LZ.x), cy = Y(LZ.z), rr = Math.max(10 * d, LZ.r * k);
      g.save(); g.fillStyle = 'rgba(255,201,51,.16)'; g.strokeStyle = '#ffc933'; g.lineWidth = 2.5 * d; g.setLineDash([8 * d, 5 * d]); g.beginPath(); g.arc(cx, cy, rr, 0, 7); g.fill(); g.stroke(); g.setLineDash([]);
      g.font = 'italic 900 ' + Math.round(12 * d) + 'px Impact, Arial Black, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'bottom'; g.lineWidth = 3 * d; g.strokeStyle = 'rgba(0,0,0,.75)'; g.fillStyle = '#ffc933';
      g.strokeText('LOOT MELHOR', cx, cy - rr - 3 * d); g.fillText('LOOT MELHOR', cx, cy - rr - 3 * d); g.restore(); } catch (e) { }
  };
})();
